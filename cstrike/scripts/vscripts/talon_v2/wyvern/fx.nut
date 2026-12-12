// ============================================================
// talon/wyvern/fx.nut - fire and sounds for wyvern attacks
//
// Fire patches: env_fire purely as the visual (damagescale 0). Damage is done
// here, to living CTs only (humans-only decision), so zombies never burn.
// Talon.Fire.Tick() is driven by the director's think.
//
// Damage per attack is capped: every burn (the stream, its patches, a ground breath) carries the key of
// the attack (or breath) that made it, and one key may take at most `cap` health from one player
// (BREATH_DAMAGE_CAP; the dragon x its damage scale). Overlapping patches of one attack burn a player once
// per tick, not once per patch (they used to stack: up to ~110 from one strafe).
// ============================================================

::Talon.Fire <- {
    patches = []        // { pos, until, ent, snd, key, cap }
    dealt = {}          // "attack key|player entindex" -> [health taken so far, last time]
    nextTick = 0.0
    patchCount = 0
}

::Talon.Fire.Precache <- function()
{
    // (the mouth glow sprite and the strafe markers are gone: nothing to precache here; env_fire needs none)
}

::Talon.Fire.Reset <- function()
{
    patches = []
    dealt = {}
}

// How much of `dmg` attack `key` may still take from player h (cap per player per attack); records it.
::Talon.Fire.Charge <- function(key, h, dmg, cap)
{
    if (key == null) return dmg
    local k = key + "|" + h.entindex()
    local used = (k in dealt) ? dealt[k][0] : 0.0
    local allow = (cap - used < dmg) ? cap - used : dmg
    if (allow <= 0.0) return 0.0
    dealt[k] <- [used + allow, Time()]
    return allow
}

// Ground height under a point (straight down trace).
::Talon.Fire.GroundZ <- function(p)
{
    local top = Vector(p.x, p.y, p.z + 64.0)
    local bot = Vector(p.x, p.y, p.z - 6000.0)
    local f = Talon.Util.Trace(top, bot, null)
    return top.z + (bot.z - top.z) * f
}

::Talon.Fire.SpawnPatch <- function(groundPos, life, key = null, cap = 0.0)
{
    if (("waterZ" in Talon.Map) && Talon.Map.waterZ != null && groundPos.z < Talon.Map.waterZ) return    // no fire on / under water
    // entity budget: past MAX_FIRE_ENTS live fires a patch still burns (damage below) but gets no env_fire
    local live = 0
    foreach (p in patches) if (p.ent != null) live++
    // the mapper's fire_patch particle (FIRE_PATCH_PARTICLE): stopped when the patch ends (the flames die out), then
    // removed; env_fire below only while no particle is set
    local pfx = Talon.Tuning.FIRE_PATCH_PARTICLE
    if (pfx != "")
    {
        local pe = (live >= Talon.Tuning.MAX_FIRE_ENTS) ? null
            : SpawnEntityFromTable("info_particle_system", { origin = groundPos, effect_name = pfx, start_active = 1 })
        if (pe != null)
        {
            EntFireByHandle(pe, "Stop", "", life, null, null)
            EntFireByHandle(pe, "Kill", "", life + Talon.Tuning.PATCH_FIRE_OVERLAP + 1.5, null, null)
        }
        patchCount++
        patches.append({ pos = groundPos, until = Time() + life, ent = pe, snd = null, key = key, cap = cap })
        return
    }
    local ent = (live >= Talon.Tuning.MAX_FIRE_ENTS) ? null : SpawnEntityFromTable("env_fire", {
        origin = groundPos
        // the fire outlives the patch: its loop is stopped at `life`, and a stop sent to an entity that
        // already deleted itself ("delete when out") is lost - the loop would play on forever
        health = life + Talon.Tuning.PATCH_FIRE_OVERLAP
        firesize = Talon.Tuning.PATCH_FIRE_SIZE
        fireattack = 0.3
        firetype = 0
        damagescale = 0.0
        spawnflags = 2 + 128       // smokeless, delete when out
    })
    if (ent != null)
    {
        EntFireByHandle(ent, "StartFire", "", 0.0, null, null)
        EntFireByHandle(ent, "Kill", "", life + Talon.Tuning.PATCH_FIRE_OVERLAP + 1.5, null, null)
    }
    // every Nth patch carries a fire loop, attached to its env_fire (positional, stops with it)
    local snd = null
    patchCount++
    // (no burning loop on patches any more - mapper 2026-10-05: not needed, and loops can outlive their entity)
    patches.append({ pos = groundPos, until = Time() + life, ent = ent, snd = snd, key = key, cap = cap })
}

// Damage living CTs within `radius` (2D) of `pos`, at most `dz` above/below it.
::Talon.Fire.InReach <- function(pos, radius, dz, h, o = null)
{
    if (o == null) o = h.GetOrigin()
    if (fabs(o.z - pos.z) > dz || Talon.Util.Dist2D(o, pos) > radius) return false
    return Talon.Util.Trace(pos + Vector(0, 0, 32), o + Vector(0, 0, 40), h) >= 1.0      // no burning through a wall
}

::Talon.Fire.Burn <- function(pos, radius, dz, damage, attacker, key = null, cap = 0.0)
{
    foreach (h in Talon.Util.HumansAlive())
    {
        if (!InReach(pos, radius, dz, h)) continue
        local d = Charge(key, h, damage, cap)
        if (d <= 0.0) continue
        h.TakeDamage(d, 8, (attacker != null) ? attacker : Talon.Util.World())   // 8 = DMG_BURN (never a null attacker)
        Ignite(h)                      // the breath sets them alight
        Talon.Pack.NoteHit(h, attacker)
    }
}

::Talon.Fire.Tick <- function()
{
    local now = Time()
    if (now < nextTick) return
    local dt = Talon.Tuning.FIRE_TICK
    nextTick = now + dt
    local i = 0
    while (i < patches.len())
    {
        local p = patches[i]
        if (now >= p.until)
        {
            Talon.Sound.Stop(p.snd, p.ent, "fire_loop")
            if (p.ent != null) Talon.Moments.Smoulder(p.pos)           // a visible fire burned out: it smokes on
            patches.remove(i)
            continue
        }
        i++
    }
    // a player standing in several patches of one attack burns once per tick (not once per patch)
    local hit = {}
    if (patches.len() > 0)
    foreach (h in Talon.Util.HumansAlive())
    {
        local o = h.GetOrigin()
        local idx = h.entindex()
        foreach (pi, p in patches)
        {
            local k = ((p.key != null) ? p.key : "patch" + pi) + "|" + idx
            if ((k in hit) || !InReach(p.pos, Talon.Tuning.PATCH_RADIUS, 80.0, h, o)) continue
            hit[k] <- true
            local d = Charge(p.key, h, Talon.Tuning.PATCH_DPS * dt, p.cap)
            if (d > 0.0) h.TakeDamage(d, 8, Talon.Util.World())     // never a null attacker (a damage filter reads its team)
        }
    }
    // forget finished attacks
    if (dealt.len() > 0 && (now * 0.2).tointeger() != ((now - dt) * 0.2).tointeger())
    {
        local old = []
        foreach (k, v in dealt) if (now - v[1] > 15.0) old.append(k)
        foreach (k in old) delete dealt[k]
    }
}

// Round end: silence every patch loop while their fires still exist (the restart deletes them).
::Talon.Fire.StopAll <- function()
{
    foreach (p in patches) { Talon.Sound.Stop(p.snd, p.ent, "fire_loop"); p.snd = null }
}

::Talon.Fire.Sound <- function(name, pos, level)
{
    EmitSoundEx({ sound_name = name, origin = pos, sound_level = level, volume = 1 })
}

// A human hit by fire BREATH catches fire (mapper 2026-10-07: "IgniteTime 4" - the CS:S input is IgniteLifetime,
// seconds). At most once per IGNITE_EVERY per player (breath ticks every 0.1 s); humans only. The engine's burning
// does its own small damage on top of the breath (outside BREATH_DAMAGE_CAP).
::Talon.Fire.igniteAt <- {}
::Talon.Fire.Ignite <- function(h)
{
    local T = Talon.Tuning
    if (T.IGNITE_SECONDS <= 0.0 || h == null || !h.IsValid() || h.GetTeam() != 3 || Talon.Items.Warded(h)) return
    local idx = h.entindex()
    local now = Time()
    if ((idx in igniteAt) && now < igniteAt[idx]) return
    igniteAt[idx] <- now + T.IGNITE_EVERY
    EntFireByHandle(h, "IgniteLifetime", T.IGNITE_SECONDS.tostring(), 0.0, null, null)
}
