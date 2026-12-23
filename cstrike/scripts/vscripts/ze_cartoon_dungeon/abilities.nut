// =============================================================================
// Abilities.nut - every class's RIGHT-CLICK special (the "secondaryType" in
// HumanCharacters.nut / ZombieCharacters.nut), except the two older ones that
// live elsewhere: smoke_bomb (SpawnSmokeBomb in MapManager.nut) and
// summon_skeletons (Summons.nut). Included by MapManager.nut.
//
// Every class: LEFT click = its basic attack (attackType), RIGHT click = its
// special, on its own, longer cooldown (secondaryCooldown). The numbers for
// each special are in that class's `special = { ... }` table, and its sounds in
// Sounds.nut ("secondary" when it's used, "impact" for an explosion/landing,
// "specialHit" - or "hit" if a class has none - for each enemy struck).
//
//   type            class              what it does
//   fire_nova       human_mage         explosion around the mage: damage, knockback, sets zombies on fire
//   arrow_fan       human_rogue        fires `count` arrows spread across `spread` degrees, `volleys` times, `volleyInterval` apart
//   leap_slam       human_barbarian    leaps toward where they aim; landing slams zombies around (damage + slow + pop up)
//   shield_charge   human_knight       dashes forward; every zombie in the way is hit and knocked flying
//   arrow_rain      human_ranger       volleys of arrows fall on the spot they aim at
//   heal            human_heal_mage    heals every human around (SpawnHealPulse in MapManager.nut)
//   ground_slam     zombie_warrior     shockwave around the warrior: damage + slow + pop up
//   hex_bolts       zombie_mage        homing poison bolts at up to `count` different humans (damage + slow)
//   pounce          zombie_rogue       leaps forward and strikes the first human it reaches
//   frenzy          zombie_minion      attacks twice as fast for a few seconds
//
// Zombie damage goes through DamageIfEnemy like every other ability, so it
// hurts humans without counting as an infecting knife hit.
// =============================================================================

// -----------------------------------------------------------------------
// Shared helpers
// -----------------------------------------------------------------------

// (2026-10-18 - the user: "healing zones only work upwards I also want this to work downwards so people below the zone also
// gets healed and same goes for buff effects from all human classes") one rule for the humans' zones and auras - the Holy
// Font, Consecrate, Blessed Ground, Rejuvenation, Sparkle Burst, Starlight, the wolf's Howl, Blessed Aura, Devotion: a
// player is in when they stand inside its ring and no further above OR below its floor than ZoneReach (its radius, or
// minHeight for a small one). They were spheres round a point above the floor, measured to the feet - a step up was in, a
// step down out.
if (!("ZoneReachCfg" in DungeonCartoon))
    DungeonCartoon.ZoneReachCfg <- { minHeight = 200.0 }   // (a floor below / a ledge above: in - a zone's reach up and down, at least)

// how far up and down a zone `radius` across reaches
function DungeonCartoon::ZoneReach(radius)
{
    local m = DungeonCartoon.ZoneReachCfg.minHeight
    return (radius > m) ? radius : m
}

// the radius to search players in (FindByClassnameWithin round its floor) to find everyone ZoneHas may take
function DungeonCartoon::ZoneSearch(radius)
{
    local h = DungeonCartoon.ZoneReach(radius)
    return sqrt(radius * radius + h * h) + 1.0
}

// a player standing at `o` (their feet): inside the zone on the floor at `pos`, `radius` across - up and down the same
function DungeonCartoon::ZoneHas(o, pos, radius)
{
    local dx = o.x - pos.x, dy = o.y - pos.y
    if (dx * dx + dy * dy > radius * radius)
        return false
    return fabs(o.z - pos.z) <= DungeonCartoon.ZoneReach(radius)
}

// Living enemies of hCaster whose centre is within `radius` (horizontally)
// and `halfHeight` (vertically) of `center`.
function DungeonCartoon::EnemiesNear(hCaster, center, radius, halfHeight)
{
    local out = []
    local enemyTeam = DungeonCartoon.GetEnemyTeam(hCaster.GetTeam())
    if (enemyTeam == null)
        return out

    if (DungeonCartoon.SnapFresh())
    {
        // (round 49) this frame's snapshot - no search, no questions each
        local reach = radius + halfHeight + 72.0
        foreach (dd in DungeonCartoon.SnapTeam(enemyTeam))
        {
            if (DungeonCartoon.SnapDist2(dd, center) > reach * reach)
                continue
            local c = Vector(dd.sOrg.x, dd.sOrg.y, dd.sCz)
            local d = c - center
            if (d.x * d.x + d.y * d.y > radius * radius || fabs(d.z) > halfHeight)
                continue
            if (!DungeonCartoon.ClearShot(center + Vector(0, 0, 4), c))
                continue // (a wall between: a blast doesn't reach round it)
            out.append(dd.player)
        }
        return out
    }

    for (local h = null; h = Entities.FindByClassnameWithin(h, "player", center, radius + halfHeight + 72.0); )
    {
        if (!h.IsValid() || !h.IsAlive() || h.GetTeam() != enemyTeam)
            continue

        local d = h.GetCenter() - center
        if (d.x * d.x + d.y * d.y > radius * radius || fabs(d.z) > halfHeight)
            continue
        if (!DungeonCartoon.ClearShot(center + Vector(0, 0, 4), h.GetCenter()))
            continue // (a wall between: a blast doesn't reach round it)

        out.append(h)
    }

    return out
}

// Area damage on the necromancer's skeletons (for human specials). Returns
// how many were hit.
function DungeonCartoon::DamageSummonsInRadius(center, radius, halfHeight, damage, attacker = null)
{
    local n = 0

    foreach (idx, entry in DungeonCartoon.Summons)
    {
        local h = entry.prop
        if (h == null || !h.IsValid())
            continue

        local pad  = ("pad" in entry) ? entry.pad : 0.0
        local hpad = ("hpad" in entry) ? entry.hpad : 0.0
        local d = DungeonCartoon.SummonHitCenter(entry) - center
        if (d.x * d.x + d.y * d.y > (radius + pad) * (radius + pad) || fabs(d.z) > halfHeight + hpad)
            continue
        if (!DungeonCartoon.ClearShot(center + Vector(0, 0, 4), DungeonCartoon.SummonHitCenter(entry)))
            continue

        DungeonCartoon.DamageSummon(h, damage, attacker)
        n++
    }

    return n
}

// Whether a special cast by `hCaster` may hurt skeletons (only humans' do).
function DungeonCartoon::HitsSummons(hCaster)
{
    return DungeonCartoon.GetEnemyTeam(hCaster.GetTeam()) == DC_ZOMBIE_TEAM
}

// (round 47 - edicts: a full server's bursts) at most CosmeticCfg.max purely cosmetic entities (particles, visual-only
// props) alive at once - past it a new one is skipped. Gameplay entities never count and are never held back.
DungeonCartoon.CosmeticCfg <- { max = 60 }
DC_EveryRound(function() { DungeonCartoon.CosmeticLive <- [] })

// room for one more cosmetic entity? (the list pruned of the gone ones as it's asked)
function DungeonCartoon::CosmeticRoom()
{
    if (("EdictsHigh" in DungeonCartoon) && DungeonCartoon.EdictsHigh)
        return false   // (round 45: near the edict limit - a cosmetic one held back)
    // (round 49 - the user: lag when everyone stacks - a heal on 48 players made 48 effects in one tick) at most perTick
    // cosmetic effects made a tick; the rest of a burst held back
    local now = Time()
    if (!("CosmeticTickAt" in DungeonCartoon) || DungeonCartoon.CosmeticTickAt != now)
    {
        DungeonCartoon.CosmeticTickAt <- now
        DungeonCartoon.CosmeticTickN <- 0
    }
    if (DungeonCartoon.CosmeticTickN >= (("perTick" in DungeonCartoon.CosmeticCfg) ? DungeonCartoon.CosmeticCfg.perTick : 16))
        return false
    local live = DungeonCartoon.CosmeticLive
    // (round 49 - a crowd: once full, EVERY request checked every live effect - 5000 checks in a tick) once a tick
    if (live.len() >= DungeonCartoon.CosmeticCfg.max && (!("CosmeticPrunedAt" in DungeonCartoon) || DungeonCartoon.CosmeticPrunedAt != now))
    {
        DungeonCartoon.CosmeticPrunedAt <- now
        local keep = []
        foreach (e in live)
            if (e != null && e.IsValid())
                keep.append(e)
        DungeonCartoon.CosmeticLive = keep
    }
    if (DungeonCartoon.CosmeticLive.len() >= DungeonCartoon.CosmeticCfg.max)
        return false
    DungeonCartoon.CosmeticTickN++   // (one more made this tick - the caller makes it now)
    return true
}

function DungeonCartoon::CosmeticAdd(e)
{
    if (e != null)
        DungeonCartoon.CosmeticLive.append(e)
    return e
}

// (round 47 - the user: the Bone Colossus's "crazy large fog" - overlapping dust clouds) the heavy particles - big fog / smoke
// clouds every client draws - at most this many of each alive at once, map-wide; past it, skipped
DungeonCartoon.FxCfg <- { heavy = { shockwave = 3, shockwave_b = 4 } }
DC_EveryRound(function() { DungeonCartoon.FxHeavyLive <- {} })

// A one-off particle at a position (nothing happens if `name` is null).
function DungeonCartoon::Fx(pos, name, duration)
{
    if (name == null || name == "" || !DungeonCartoon.CosmeticRoom())
        return
    local cap = (name in DungeonCartoon.FxCfg.heavy) ? DungeonCartoon.FxCfg.heavy[name] : null
    if (cap != null)
    {
        local live = []
        if (name in DungeonCartoon.FxHeavyLive)
            foreach (e in DungeonCartoon.FxHeavyLive[name])
                if (e != null && e.IsValid())
                    live.append(e)
        DungeonCartoon.FxHeavyLive[name] <- live
        if (live.len() >= cap)
            return
    }
    local e = DungeonCartoon.CosmeticAdd(DungeonCartoon.SpawnAreaEffect(pos, name, duration))
    if (cap != null && e != null)
        DungeonCartoon.FxHeavyLive[name].append(e)
}

// (round 47 - the server's crash, "CUtlRBTree overflow": every entity a script spawns pools its script ID until the map
// changes - a thousand particles a minute with 64 players) a few of each kind kept each round and reused: PoolTake(key,
// busyFor) - a free one (its time up) of that kind, now busy for busyFor s - else null (spawn one, then PoolAdd it: kept,
// if there's room). One left idle a while goes (its edict back).
DungeonCartoon.EntPoolCfg <- { max = 6, idle = 20.0 }   // (each kind: at most `max` kept)
DC_EveryRound(function() { DungeonCartoon.EntPools <- {} })   // key -> [{ e, until }] - a round restart takes the entities

function DungeonCartoon::PoolTake(key, busyFor)
{
    if (!(key in DungeonCartoon.EntPools))
        return null
    local now = Time()
    local pool = DungeonCartoon.EntPools[key]
    local got = null
    for (local i = pool.len() - 1; i >= 0; i--)
    {
        local sl = pool[i]
        if (sl.until > now)
            continue   // (round 49: a busy one isn't asked - only the free ones, below)
        if (!sl.e.IsValid())
        {
            pool.remove(i)
            continue
        }
        if (got == null)
        {
            got = sl
            continue
        }
        if (now - sl.until > DungeonCartoon.EntPoolCfg.idle)
        {
            sl.e.Kill()
            pool.remove(i)
        }
    }
    if (got == null)
        return null
    got.until = now + busyFor
    return got.e
}

// true: kept for reuse (busy for busyFor s) - false: the kind's pool is full (the caller removes it as before)
function DungeonCartoon::PoolAdd(key, e, busyFor)
{
    if (e == null)
        return false
    if (!(key in DungeonCartoon.EntPools))
        DungeonCartoon.EntPools[key] <- []
    local pool = DungeonCartoon.EntPools[key]
    if (pool.len() >= DungeonCartoon.EntPoolCfg.max)
        return false
    pool.append({ e = e, until = Time() + busyFor })
    return true
}

// A particle at a position that EMITS for `emitFor` seconds and is then
// stopped, so what it already made can fade out naturally, and is removed at
// `total`. For effects that emit continuously (like the fire ring), which
// would otherwise either keep going or vanish abruptly when removed.
// (round 47: kept and reused after `total` - PoolTake)
function DungeonCartoon::FxTimed(pos, name, emitFor, total)
{
    if (name == null || name == "" || !DungeonCartoon.CosmeticRoom())
        return

    local key = "fx|" + name
    local hFx = DungeonCartoon.PoolTake(key, total)
    if (hFx != null)
    {
        hFx.SetAbsOrigin(pos)
        hFx.AcceptInput("Start", null, null, null)
        EntFireByHandle(hFx, "Stop", "", emitFor, null, null)
        return
    }
    hFx = DungeonCartoon.CosmeticAdd(SpawnEntityFromTable("info_particle_system", {
        origin       = pos
        effect_name  = name
        start_active = false
    }))

    if (hFx == null)
        return

    hFx.AcceptInput("Start", null, null, null)
    NetProps.SetPropBool(hFx, "m_bForcePurgeFixedupStrings", true)
    EntFireByHandle(hFx, "Stop", "", emitFor, null, null)
    if (!DungeonCartoon.PoolAdd(key, hFx, total))
        EntFireByHandle(hFx, "Kill", "", total, null, null)
}

// A particle that follows an entity for `duration` seconds.
function DungeonCartoon::FxOn(ent, name, duration)
{
    if (name == null || name == "" || ent == null || !ent.IsValid() || !DungeonCartoon.CosmeticRoom())
        return null

    // (round 47: kept and reused - PoolTake: stopped and let go of `ent` after `duration`, free a moment later)
    local key = "fxon|" + name
    local hFx = DungeonCartoon.PoolTake(key, duration + 1.0)
    if (hFx == null)
    {
        hFx = DungeonCartoon.CosmeticAdd(SpawnEntityFromTable("info_particle_system", {
            origin       = ent.GetCenter()
            effect_name  = name
            start_active = false
        }))
        if (hFx == null)
            return null
        NetProps.SetPropBool(hFx, "m_bForcePurgeFixedupStrings", true)
        if (!DungeonCartoon.PoolAdd(key, hFx, duration + 1.0))
        {
            hFx.AcceptInput("SetParent", "!activator", ent, null)
            hFx.AcceptInput("Start", null, null, null)
            EntFireByHandle(hFx, "Kill", "", duration, null, null)   // (the kind's pool full: as before)
            return hFx
        }
    }
    else
        hFx.SetAbsOrigin(ent.GetCenter())

    hFx.AcceptInput("SetParent", "!activator", ent, null)
    hFx.AcceptInput("Start", null, null, null)
    EntFireByHandle(hFx, "Stop", "", duration, null, null)
    EntFireByHandle(hFx, "ClearParent", "", duration, null, null)
    return hFx
}

// Per-enemy hit sound for a special: the class's "specialHit" if it has
// one, otherwise its ordinary "hit".
// (round 47: !dc atksnd) `ent` is the one it reached - whose sound it is: `by`, else the player whose think is running
// (SoundBy) - never the one it hit
function DungeonCartoon::PlaySpecialHit(cfg, ent, by = null)
{
    local ev = ("sounds" in cfg && cfg.sounds != null && "specialHit" in cfg.sounds) ? "specialHit" : "hit"
    if (by == null && ("SoundBy" in DungeonCartoon))
        by = DungeonCartoon.SoundBy
    DungeonCartoon.PlayRoleSound(cfg, ev, ent, null, by)
}

// Where the player is aiming, flattened to the ground plane (unit vector).
function DungeonCartoon::FlatAim(hPlayer)
{
    local d = DungeonCartoon.GetAimDirection(hPlayer)
    local f = Vector(d.x, d.y, 0)

    if (f.LengthSqr() < 0.0001)
        f = QAngle(0, hPlayer.EyeAngles().y, 0).Forward()

    f.Norm()
    return f
}

// `v` turned `degrees` around the vertical axis.
function DungeonCartoon::RotateYaw(v, degrees)
{
    local a = degrees * 0.01745329
    local c = cos(a)
    local s = sin(a)
    return Vector(v.x * c - v.y * s, v.x * s + v.y * c, v.z)
}

// The spot on the ground under the crosshair, at most `range` away (stops
// short of a wall it would hit, then drops to the floor below).
function DungeonCartoon::GetAimPoint(hPlayer, range)
{
    local eye = hPlayer.EyePosition()
    local dir = DungeonCartoon.GetAimDirection(hPlayer)
    dir.Norm()

    local frac = DC_TraceLine(eye, eye + dir * range, hPlayer)
    local p    = eye + dir * (range * frac - 8.0)

    local down = DC_TraceLine(p, p - Vector(0, 0, 2048), hPlayer)
    return p - Vector(0, 0, 2048 * down)
}

// RunOverTime's think (`this` is the info_target's scope).
function DungeonCartoon::EffectThink()
{
    DungeonCartoon.SoundBy = ("_soundBy" in this) ? _soundBy : null   // (round 47: its sounds are its maker's - atksnd)
    local go = step(this)
    DungeonCartoon.SoundBy = null
    if (!go)
    {
        self.Kill()
        return null
    }
    return 0.03
}

// `fn(v)` every tick until it returns false (or `maxLife` seconds pass) - v: `vars` plus `started` (when it began). Used
// for anything that plays out over time (leaps, charges, arrow rain).
// (round 47 - the server's crash: "CUtlRBTree overflow" - every entity a script spawns pools its script ID for good, and
// this spawned an info_target for EVERY call - a thousand a minute with 64 players) script-side now: a list stepped by
// ONE think (OverTimeThink, on a single info_target kept across rounds). Its return: the task - t.IsValid() (still
// running), t.Kill() (stop it), as the info_target's were. Its maker's sounds as before (atksnd: _soundBy).
DC_Keep("OverTimeHost", null)
DC_EveryRound(function() { DungeonCartoon.OverTime <- [] })   // (a new round: nothing carried over - the old info_targets were)

function DungeonCartoon::RunOverTime(pos, maxLife, vars, fn)
{
    local h = DungeonCartoon.OverTimeHost
    if (h == null || !h.IsValid())
    {
        h = SpawnEntityFromTable("info_target", { origin = Vector(0, 0, 0), targetname = "dungeon_cartoon_overtime" })
        if (h == null)
            return null
        h.ValidateScriptScope()
        h.GetScriptScope().Think <- DungeonCartoon.OverTimeThink   // (named, so a SCRIPT PERF WARNING says which think it was)
        AddThinkToEnt(h, "Think")
        DungeonCartoon.OverTimeHost = h
        DungeonCartoon.OverTime.clear()   // (a new host: what was left had none to run it)
    }
    else if (h.GetScriptScope().Think != DungeonCartoon.OverTimeThink)
        h.GetScriptScope().Think <- DungeonCartoon.OverTimeThink   // (the scripts loaded again - a new round, a hotfix: its think the new one)
    local t = {}
    foreach (k, v in vars)
        t[k] <- v
    t.started <- Time()
    t._dcStep <- fn
    t._dcLife <- maxLife
    t._dcAlive <- true
    t._soundBy <- ("SoundBy" in DungeonCartoon) ? DungeonCartoon.SoundBy : null   // (round 47: whose it is - atksnd)
    t.IsValid <- function() { return _dcAlive }
    t.Kill <- function() { _dcAlive = false }
    DungeonCartoon.OverTime.append(t)
    return t
}

// every running RunOverTime, a step each (one made this tick waits for the next - as a new info_target's first think did);
// one that errors is dropped (alone - the rest go on)
function DungeonCartoon::OverTimeThink()
{
    local now = Time()
    local list = DungeonCartoon.OverTime
    local i = 0
    while (i < list.len())
    {
        local t = list[i]
        if (t._dcAlive && t.started >= now)
        {
            i++
            continue
        }
        local go = t._dcAlive && now - t.started < t._dcLife
        if (go)
        {
            DungeonCartoon.SoundBy = t._soundBy
            try { go = t._dcStep(t) } catch (err) { printl("[DC] RunOverTime step: " + err); go = false }
            DungeonCartoon.SoundBy = null
        }
        if (go)
            i++
        else
        {
            t._dcAlive = false
            if (i < list.len() && list[i] == t)
                list.remove(i)
            else
            {
                local j = list.find(t)
                if (j != null)
                    list.remove(j)
            }
        }
    }
    return 0.03
}

// The two "slam" specials (barbarian landing, warrior ground slam).
function DungeonCartoon::DoSlam(hCaster, cfg, sp)
{
    local feet   = hCaster.GetOrigin()
    local center = feet + Vector(0, 0, 36)

    DungeonCartoon.Fx(feet + Vector(0, 0, 8), sp.particle, 1.5)
    DungeonCartoon.AoeFlash(hCaster, feet, sp.radius, sp)   // (round 42: the area, as a ring - core.nut)
    DungeonCartoon.PlayRoleSound(cfg, "impact", null, center)

    foreach (e in DungeonCartoon.EnemiesNear(hCaster, center, sp.radius, sp.height * 0.5))
    {
        if (!DungeonCartoon.DamageIfEnemy(e, sp.damage, hCaster))
            continue

        DungeonCartoon.ApplySlow(e, sp.slowMultiplier, sp.slowDuration, true)

        if (!DungeonCartoon.IsKnockbackImmune(e))
        {
            local v = e.GetAbsVelocity()
            e.SetAbsVelocity(Vector(v.x, v.y, v.z + sp.pop))
        }
        DungeonCartoon.PlaySpecialHit(cfg, e)
    }

    if (DungeonCartoon.HitsSummons(hCaster))
        DungeonCartoon.DamageSummonsInRadius(center, sp.radius, sp.height * 0.5, sp.damage, hCaster)
    DungeonCartoon.BreakHitRadius(center, sp.radius, sp.height * 0.5, sp.damage, hCaster) // breakable props (Breakables.nut)
}

// -----------------------------------------------------------------------
// Immunity: the player takes NO damage at all for `seconds` - zombie knives
// (so no infection either), abilities, map hazards, items, everything - via
// m_takedamage = 0 (DAMAGE_NO: the engine skips the damage entirely, before
// anything that hooks it gets a say). A countdown shows in the middle of
// their screen. Casting it again while immune just extends it.
// -----------------------------------------------------------------------
function DungeonCartoon::GrantImmunity(hPlayer, seconds)
{
    if (hPlayer == null || !hPlayer.IsValid() || seconds <= 0.0)
        return

    hPlayer.ValidateScriptScope()
    local sc = hPlayer.GetScriptScope()

    if (!("dcImmuneGen" in sc))
    {
        sc.dcImmuneGen  <- 0
        sc.dcImmuneSave <- 2   // DAMAGE_YES
        sc.dcImmune     <- false
    }

    if (!sc.dcImmune)
    {
        local cur = NetProps.GetPropInt(hPlayer, "m_takedamage")
        sc.dcImmuneSave = (cur != 0) ? cur : 2
        sc.dcImmune     = true
    }

    sc.dcImmuneGen++
    NetProps.SetPropInt(hPlayer, "m_takedamage", 0)

    DungeonCartoon.RunOverTime(hPlayer.GetOrigin(), seconds + 1.0, { owner = hPlayer, sc = sc, gen = sc.dcImmuneGen, untilT = Time() + seconds, lastPrint = -10.0 }, function(s)
    {
        if (!s.owner.IsValid())
            return false
        if (s.sc.dcImmuneGen != s.gen)
            return false // extended by a newer cast - that one takes over

        local left = s.untilT - Time()
        if (left <= 0.0 || !s.owner.IsAlive())
        {
            DungeonCartoon.EndImmunity(s.owner)
            if (s.owner.IsAlive())
                DungeonCartoon.CenterMsg(s.owner, "Immunity over")
            return false
        }

        if (Time() - s.lastPrint >= 0.25)
        {
            s.lastPrint = Time()
            DungeonCartoon.CenterMsg(s.owner, format("IMMUNE  %.1fs", left), 0.5)
        }
        return true
    })
}

function DungeonCartoon::EndImmunity(hPlayer)
{
    if (hPlayer == null || !hPlayer.IsValid())
        return

    local sc = hPlayer.GetScriptScope()
    if (sc == null || !("dcImmune" in sc) || !sc.dcImmune)
        return

    sc.dcImmune = false
    sc.dcImmuneGen++   // (2026-10-13: ended early - setting out, a re-setup - its "IMMUNE x s" countdown stops too, not runs on)
    NetProps.SetPropInt(hPlayer, "m_takedamage", sc.dcImmuneSave)
}

function DungeonCartoon::IsImmune(hPlayer)
{
    local sc = (hPlayer != null && hPlayer.IsValid()) ? hPlayer.GetScriptScope() : null
    return sc != null && ("dcImmune" in sc) && sc.dcImmune
}

// -----------------------------------------------------------------------
// Heal Mage's Holy Bolt modes. Her left click either DAMAGES zombies (white
// bolt, nearest zombie) or HEALS humans (cfg.healBolt: green bolt, homes on
// the lowest-health hurt teammate in range). She switches with the command
// key - hold Shift and press E (see UpdateAnimation) - or by typing !dc mode.
// Her choice is kept (and saved - Prefs.nut).
// -----------------------------------------------------------------------
DC_Keep("HealModeOn", {})   // entindex -> true while her bolt heals - kept across rounds

function DungeonCartoon::IsHealMode(hPlayer)
{
    local idx = hPlayer.entindex()
    return (idx in DungeonCartoon.HealModeOn) && DungeonCartoon.HealModeOn[idx]
}

function DungeonCartoon::ToggleHealMode(data)
{
    if (!("healBolt" in data.cfg))
        return

    local h  = data.player
    local on = !DungeonCartoon.IsHealMode(h)
    DungeonCartoon.HealModeOn[h.entindex()] <- on

    local bolt = ("attackName" in data.cfg) ? data.cfg.attackName : "Bolt"
    DungeonCartoon.CenterMsg(h, bolt + (on ? ": HEAL allies" : (h.GetTeam() == DC_ZOMBIE_TEAM ? ": DAMAGE humans" : ": DAMAGE zombies")))
    DungeonCartoon.PlayRoleSound(data.cfg, "mode", h)
    DungeonCartoon.SavePrefs(h) // remembered for next time (Prefs.nut)
}

function DungeonCartoon::ForgetModePrefs(idx)
{
    if (idx in DungeonCartoon.HealModeOn)
        delete DungeonCartoon.HealModeOn[idx]
}

// The teammate with the lowest health (who isn't already full) within
// `range` - not the caster herself. null if nobody needs it.
function DungeonCartoon::LowestHealthAlly(h, range)
{
    local best = null
    local bestHp = 0
    local team = h.GetTeam()

    for (local o = null; o = Entities.FindByClassname(o, "player"); )
    {
        if (o == h || !o.IsAlive() || o.GetTeam() != team)
            continue
        if ((o.GetOrigin() - h.GetOrigin()).LengthSqr() > range * range)
            continue

        local od = DungeonCartoon.RecordOf(o)
        if (od != null && od.dying)
            continue

        local max = (od != null) ? DungeonCartoon.MaxHealthOf(od) : 100.0
        local hp  = o.GetHealth()
        if (hp >= max)
            continue

        if (best == null || hp < bestHp)
        {
            best   = o
            bestHp = hp
        }
    }

    return best
}

// Heals up to `amount`, never above their max. Returns how much it healed.
function DungeonCartoon::HealPlayer(target, amount)
{
    local od  = DungeonCartoon.RecordOf(target)
    local max = (od != null) ? DungeonCartoon.MaxHealthOf(od) : 100.0
    local hp  = target.GetHealth()
    local to  = (hp + amount < max) ? hp + amount : max

    if (to > hp)
        target.SetHealth(to)
    return to - hp
}

// Heal-mode Holy Bolt: goes for the hurt teammate she aims at (or flies
// straight and heals the first hurt one it passes - AimCfg, MapManager.nut).
// false = nobody near is hurt at all (nothing fired).
function DungeonCartoon::FireHealBolt(h, cfg, mult = 1.0)
{
    if (DungeonCartoon.LowestHealthAlly(h, cfg.attackRange) == null && DungeonCartoon.FindAimTarget(h, cfg.attackRange, true) == null)
        return false   // (round 22: a training dummy aimed at counts - its readout shows the healing)

    // (mult: a quick tap heals less, a full charge more - ChargeCfg in Combat.nut)
    local col = ("AchHealColor" in DungeonCartoon) ? DungeonCartoon.AchHealColor(h, cfg.healBolt.color) : cfg.healBolt.color   // (Field Medic: gold)
    DungeonCartoon.SpawnHomingProjectile(h, cfg, { heal = cfg.healBolt.amount * mult, color = col })
    return true
}

// -----------------------------------------------------------------------
// Dispatcher - called by TrySecondaryAbility for every type not handled
// there. Returns true if the special went off (false = nothing happened,
// e.g. no target, and the cooldown is refunded).
// -----------------------------------------------------------------------
function DungeonCartoon::UseSpecial(data)
{
    local h   = data.player
    local cfg = data.cfg
    local t   = cfg.secondaryType
    local sp  = ("special" in cfg) ? cfg.special : {}

    if (t == "fire_nova")     return DungeonCartoon.FireNova(h, cfg, sp)
    if (t == "arrow_fan")     return DungeonCartoon.ArrowFan(h, cfg, sp)
    if (t == "leap_slam")     return DungeonCartoon.LeapSlam(h, cfg, sp)
    if (t == "shield_charge") return DungeonCartoon.ShieldCharge(h, cfg, sp)
    if (t == "arrow_rain")    return DungeonCartoon.ArrowRain(h, cfg, sp)
    if (t == "ground_slam")   { DungeonCartoon.DoSlam(h, cfg, sp); return true }
    if (t == "hex_bolts")     return DungeonCartoon.HexBolts(h, cfg, sp)
    if (t == "pounce")        return DungeonCartoon.Pounce(h, cfg, sp)
    if (t == "frenzy")        return DungeonCartoon.Frenzy(data, cfg, sp)
    if (t == "bola")          return DungeonCartoon.Bola(data, cfg, sp)
    if (t == "gale_dash")     return DungeonCartoon.GaleDash(data, cfg, sp)   // (Heroes.nut)
    if (t == "bless")         return DungeonCartoon.CastBlessing(data, cfg)
    if (t == "rummage")       return DungeonCartoon.Rummage(data, cfg)
    if (t == "stance")        return DungeonCartoon.SwitchStance(data, cfg)    // (Heroes.nut)

    if (t == "heal")
    {
        DungeonCartoon.SpawnHealPulse(h, cfg)
        return true
    }
    if (("Special_" + t) in DungeonCartoon)
        return DungeonCartoon["Special_" + t](data, cfg, sp)   // (round 24: the unlockable classes' - unlockclasses.nut)

    return false
}

// -----------------------------------------------------------------------
// Humans
// -----------------------------------------------------------------------

// Soldier's Bola: thrown along the crosshair (not homing), stops at walls.
// The first zombie it passes close to is wrapped up: a little damage, slowed,
// and can't jump for a moment.
function DungeonCartoon::Bola(data, cfg, sp)
{
    local h     = data.player
    local start = h.EyePosition()
    local dir   = DungeonCartoon.GetAimDirection(h)
    if (dir.LengthSqr() < 0.01)
        dir = h.EyeAngles().Forward()
    dir.Norm()
    local orb = DungeonCartoon.SpawnGlowOrb(start, sp)
    local life = sp.range / sp.speed
    DungeonCartoon.RunOverTime(start, life + 0.2, { owner = h, team = h.GetTeam(), dir = dir, from = start, last = start, orb = orb, sp = sp, cfg = cfg }, function(v) {
        local sp  = v.sp
        local t   = Time() - v.started
        local pos = v.from + v.dir * (sp.speed * ((t < sp.range / sp.speed) ? t : sp.range / sp.speed))
        local bp  = v.owner.IsValid() ? DungeonCartoon.BreakHitSegment(v.last, pos, sp.radius, sp.damage, v.owner) : null
        if (bp != null)
        {
            DungeonCartoon.Fx(bp, sp.hitParticle, 0.4)
            if (v.orb != null && v.orb.IsValid())
                v.orb.Kill()
            return false
        }
        local f   = DC_TraceLine(v.last, pos, v.owner.IsValid() ? v.owner : null)
        local end = v.last + (pos - v.last) * f
        // a skeleton or a boss on the way: it wraps round them (damage only - they don't slow)
        if (v.owner.IsValid() && v.team == DC_HUMAN_TEAM)
        {
            local d = end - v.last
            local n = ceil(d.Length() / 16.0)
            if (n < 1) n = 1
            for (local i = 1; i <= n; i++)
            {
                local q = v.last + d * (i.tofloat() / n)
                if (DungeonCartoon.DamageSummonAt(q, sp.radius, sp.damage, v.owner))
                {
                    DungeonCartoon.Fx(q, sp.hitParticle, 0.5)
                    DungeonCartoon.PlayRoleSound(v.cfg, "specialHit", null, q)
                    if (v.orb != null && v.orb.IsValid())
                        v.orb.Kill()
                    return false
                }
            }
        }
        // anyone it passed this tick (the whole stretch, their whole height)
        local enemy = DungeonCartoon.GetEnemyTeam(v.team)
        local seg   = end - v.last
        local segL  = seg.Length()
        local mid   = v.last + seg * 0.5
        local steps = ceil(segL / 16.0)
        if (steps < 1) steps = 1
        for (local p = null; p = Entities.FindByClassnameWithin(p, "player", mid, segL * 0.5 + sp.radius + DC_PLAYER_HEIGHT + 16.0); )
        {
            if (!p.IsAlive() || p.GetTeam() != enemy)
                continue
            local o = p.GetOrigin()
            for (local i = 1; i <= steps; i++)
            {
                local q = v.last + seg * (i.tofloat() / steps)
                local dx = q.x - o.x, dy = q.y - o.y
                if (dx * dx + dy * dy > sp.radius * sp.radius || q.z < o.z - 8.0 || q.z > o.z + DC_PLAYER_HEIGHT + 8.0)
                    continue
                DungeonCartoon.BolaHit(v.owner, p, sp, v.cfg, q)
                if (v.orb != null && v.orb.IsValid())
                    v.orb.Kill()
                return false
            }
        }
        if (v.orb != null && v.orb.IsValid())
            v.orb.SetAbsOrigin(end)
        v.last = end
        if (f < 1.0 || t >= sp.range / sp.speed)
        {
            if (f < 1.0)
                DungeonCartoon.Fx(end, sp.hitParticle, 0.4) // hit a wall
            if (v.orb != null && v.orb.IsValid())
                v.orb.Kill()
            return false
        }
        return true
    })
    return true
}

function DungeonCartoon::BolaHit(owner, z, sp, cfg, at)
{
    if (owner.IsValid())
        DungeonCartoon.DamageIfEnemy(z, sp.damage, owner)
    DungeonCartoon.ApplySlow(z, sp.slowMultiplier, sp.slowDuration)
    DungeonCartoon.NoJump(z, sp.noJump)
    DungeonCartoon.Fx(at, sp.hitParticle, 0.5)
    DungeonCartoon.PlayRoleSound(cfg, "specialHit", z, null, owner)   // (round 47: atksnd - the thrower's, not the tangled one's)
    DungeonCartoon.CenterMsg(z, format("TANGLED! Slowed and can't jump (%ds)", sp.noJump.tointeger()), sp.noJump)
    if (owner.IsValid())
        DungeonCartoon.CenterMsg(owner, "Bola hit!", 1.0)
}

// `p` can't jump for `seconds`: a jump's upward push is taken straight back off.
function DungeonCartoon::NoJump(p, seconds)
{
    if (("ArrivalUnslowable" in DungeonCartoon) && DungeonCartoon.ArrivalUnslowable(p))
        return   // (2026-12-22 hotfix: a zombie fresh through a door - passives.nut PortalArrivalCfg)
    local d = DungeonCartoon.RecordOf(p)
    if (d != null)
    {
        local until = Time() + seconds
        if (("noJumpUntil" in d) && d.noJumpUntil > Time())
        {
            if (until > d.noJumpUntil)
                d.noJumpUntil = until
            return // (already held down - just longer)
        }
        d.noJumpUntil <- until
    }
    DungeonCartoon.RunOverTime(p.GetOrigin(), seconds + 0.2, { p = p, d = d, seconds = seconds }, function(v) {
        local p = v.p
        if (!p.IsValid() || !p.IsAlive())
            return false
        if (Time() >= ((v.d != null) ? v.d.noJumpUntil : v.started + v.seconds))
            return false
        local vel = p.GetAbsVelocity()
        if ((NetProps.GetPropInt(p, "m_nButtons") & IN_JUMP) && vel.z > 0.0)
            p.SetAbsVelocity(Vector(vel.x, vel.y, 0.0))
        return true
    })
}

function DungeonCartoon::FireNova(h, cfg, sp)
{
    local feet   = h.GetOrigin()
    local center = feet + Vector(0, 0, 36)

    // A ring of flames on the ground around the mage (fire_Lv3 draws its
    // flames on a flat circle of radius 380 - special.radius matches it),
    // plus a flare at the mage's feet.
    DungeonCartoon.FxTimed(feet + Vector(0, 0, 4), sp.particle, sp.ringTime, sp.ringTime + 1.5)
    DungeonCartoon.AoeFlash(h, feet, sp.radius, sp)   // (round 42)
    DungeonCartoon.Fx(feet + Vector(0, 0, 24), sp.coreParticle, 1.5)
    DungeonCartoon.PlayRoleSound(cfg, "impact", null, center)

    foreach (e in DungeonCartoon.EnemiesNear(h, center, sp.radius, sp.height * 0.5))
    {
        if (!DungeonCartoon.DamageIfEnemy(e, sp.damage, h))
            continue

        DungeonCartoon.ApplyKnockback(h, e, sp.knockback)
        EntFireByHandle(e, "IgniteLifeTime", sp.burnTime.tostring(), 0.0, null, null)
        DungeonCartoon.PlaySpecialHit(cfg, e)
    }

    if (DungeonCartoon.HitsSummons(h))
        DungeonCartoon.DamageSummonsInRadius(center, sp.radius, sp.height * 0.5, sp.damage, h)
    DungeonCartoon.BreakHitRadius(center, sp.radius, sp.height * 0.5, sp.damage, h)

    return true
}

function DungeonCartoon::ArrowFan(h, cfg, sp)
{
    DungeonCartoon.FireArrowFan(h, cfg, sp)

    // More volleys, `volleyInterval` apart - each aimed wherever the rogue is
    // looking by then, from wherever they've moved to.
    local volleys = ("volleys" in sp) ? sp.volleys : 1
    if (volleys > 1)
    {
        local gap = ("volleyInterval" in sp) ? sp.volleyInterval : 0.3
        DungeonCartoon.RunOverTime(h.GetOrigin(), gap * volleys + 1.0, { owner = h, cfg = cfg, sp = sp, team = h.GetTeam(), fired = 1, total = volleys, gap = gap }, function(s)
        {
            if (!s.owner.IsValid() || !s.owner.IsAlive() || s.owner.GetTeam() != s.team)
                return false

            if (Time() - s.started >= s.gap * s.fired)
            {
                DungeonCartoon.ForceAnimation(s.owner, s.cfg.attackAnim)
                DungeonCartoon.PlayRoleSound(s.cfg, "secondary", s.owner)
                DungeonCartoon.FireArrowFan(s.owner, s.cfg, s.sp)
                s.fired++
            }

            return s.fired < s.total
        })
    }

    return true
}

// One fan: `count` arrows spread evenly across `spread` degrees.
function DungeonCartoon::FireArrowFan(h, cfg, sp)
{
    local aim = DungeonCartoon.GetAimDirection(h)
    aim.Norm()

    for (local i = 0; i < sp.count; i++)
    {
        local a = (sp.count > 1) ? (-sp.spread * 0.5 + sp.spread * i / (sp.count - 1)) : 0.0
        local d = DungeonCartoon.RotateYaw(aim, a)
        d.Norm()
        DungeonCartoon.SpawnLinearProjectile(h, cfg, d, sp.damage)
    }
}

function DungeonCartoon::LeapSlam(h, cfg, sp)
{
    if ("immuneTime" in sp)
        DungeonCartoon.GrantImmunity(h, sp.immuneTime)

    local f = DungeonCartoon.FlatAim(h)
    h.SetAbsVelocity(Vector(f.x * sp.forwardSpeed, f.y * sp.forwardSpeed, sp.upSpeed))
    DungeonCartoon.ForceAnimation(h, "jump_start")

    // Slam the moment they land (after at least minAir, so the ground they
    // took off from doesn't count), or at maxAir whatever happens.
    DungeonCartoon.RunOverTime(h.GetOrigin(), sp.maxAir + 1.0, { owner = h, cfg = cfg, sp = sp, team = h.GetTeam() }, function(s)
    {
        if (!s.owner.IsValid() || !s.owner.IsAlive() || s.owner.GetTeam() != s.team)
            return false

        local t = Time() - s.started
        local grounded = (s.owner.GetFlags() & FL_ONGROUND) != 0

        if ((t >= s.sp.minAir && grounded) || t >= s.sp.maxAir)
        {
            DungeonCartoon.DoSlam(s.owner, s.cfg, s.sp)
            return false
        }

        return true
    })

    return true
}

function DungeonCartoon::ShieldCharge(h, cfg, sp)
{
    if ("immuneTime" in sp)
        DungeonCartoon.GrantImmunity(h, sp.immuneTime)

    local f = DungeonCartoon.FlatAim(h)

    DungeonCartoon.ForceAnimation(h, cfg.attackAnim)
    DungeonCartoon.Fx(h.GetOrigin() + Vector(0, 0, 32), sp.startParticle, 1.0)

    DungeonCartoon.RunOverTime(h.GetOrigin(), sp.duration + 1.0, { owner = h, cfg = cfg, sp = sp, dir = f, touchers = {}, team = h.GetTeam() }, function(s)
    {
        if (!s.owner.IsValid() || !s.owner.IsAlive() || s.owner.GetTeam() != s.team)
            return false

        if (Time() - s.started >= s.sp.duration)
            return false

        // Driven every tick so ground friction can't slow the charge.
        local v = s.owner.GetAbsVelocity()
        s.owner.SetAbsVelocity(Vector(s.dir.x * s.sp.speed, s.dir.y * s.sp.speed, v.z))

        local c = s.owner.GetCenter()
        local enemyTeam = DungeonCartoon.GetEnemyTeam(s.team)

        for (local e = null; e = Entities.FindByClassnameWithin(e, "player", c, s.sp.reach + s.sp.width + s.sp.height); )
        {
            if (e == s.owner || e in s.touchers || !e.IsAlive() || e.GetTeam() != enemyTeam)
                continue
            if (!DungeonCartoon.InMeleeBox(e.GetCenter() - c, s.dir, s.sp.reach, s.sp.width, s.sp.height * 0.5))
                continue
            if (!DungeonCartoon.ClearShot(c, e.GetCenter()))
                continue

            s.touchers[e] <- true
            if (DungeonCartoon.DamageIfEnemy(e, s.sp.damage, s.owner))
            {
                DungeonCartoon.ApplyKnockback(s.owner, e, s.sp.knockback)
                DungeonCartoon.Fx(e.GetCenter(), s.sp.hitParticle, 0.5)
                DungeonCartoon.PlaySpecialHit(s.cfg, e)
            }
        }

        if (DungeonCartoon.HitsSummons(s.owner))
            DungeonCartoon.DamageSummonsInBox(c, s.dir, s.sp.reach, s.sp.width, s.sp.height * 0.5, s.sp.damage, s.touchers, s.owner)
        DungeonCartoon.BreakHitBox(c, s.dir, s.sp.reach, s.sp.width, s.sp.height * 0.5, s.sp.damage, s.touchers, s.owner)

        return true
    })

    return true
}

function DungeonCartoon::ArrowRain(h, cfg, sp)
{
    local p = DungeonCartoon.GetAimPoint(h, sp.range)
    local total = sp.delay + sp.interval * (sp.volleys - 1)

    DungeonCartoon.Fx(p + Vector(0, 0, 4), sp.markerParticle, total + 0.3)

    DungeonCartoon.AoeFlash(h, p, sp.radius, sp, total)   // (round 42: where the arrows fall, for the whole rain)
    DungeonCartoon.RunOverTime(p, total + 1.0, { owner = h, cfg = cfg, sp = sp, pos = p, team = h.GetTeam(), spawned = 0, landed = 0 }, function(s)
    {
        local t = Time() - s.started

        // Each volley's arrows are released fallTime before it lands.
        while (s.spawned < s.sp.volleys && t >= s.sp.delay + s.sp.interval * s.spawned - s.sp.fallTime)
        {
            DungeonCartoon.DropArrows(s.cfg, s.sp, s.pos)
            s.spawned++
        }

        while (s.landed < s.sp.volleys && t >= s.sp.delay + s.sp.interval * s.landed)
        {
            s.landed++

            // The ranger left (or was turned into a zombie) - the rest of
            // the rain still falls, but hurts no one.
            if (!s.owner.IsValid() || s.owner.GetTeam() != s.team)
                continue

            local center = s.pos + Vector(0, 0, 36)
            DungeonCartoon.PlayRoleSound(s.cfg, "impact", null, center)

            foreach (e in DungeonCartoon.EnemiesNear(s.owner, center, s.sp.radius, s.sp.height * 0.5))
            {
                if (DungeonCartoon.DamageIfEnemy(e, s.sp.damage, s.owner))
                    DungeonCartoon.PlaySpecialHit(s.cfg, e)
            }

            if (DungeonCartoon.HitsSummons(s.owner))
                DungeonCartoon.DamageSummonsInRadius(center, s.sp.radius, s.sp.height * 0.5, s.sp.damage, s.owner)
            DungeonCartoon.BreakHitRadius(center, s.sp.radius, s.sp.height * 0.5, s.sp.damage, s.owner)
        }

        return s.landed < s.sp.volleys
    })

    return true
}

// (round 47) a function that hides `e` (a pooled prop - its own closure: not a loop's shared local)
function DungeonCartoon::HideLater(e)
{
    return function() { if (e.IsValid()) e.DisableDraw() }
}

// The falling arrows you see in an arrow rain volley (visual only - the
// damage is dealt by ArrowRain when the volley lands).
// (round 47 - edicts: each arrow had its own mover - two entities an arrow) one mover for the whole volley; the arrows are
// cosmetic (CosmeticRoom: on a busy server fewer of them fall - the volley's damage is the same)
function DungeonCartoon::DropArrows(cfg, sp, pos)
{
    local arrows = []
    for (local i = 0; i < sp.arrowsPerVolley; i++)
    {
        if (!DungeonCartoon.CosmeticRoom())
            break
        local a = RandomFloat(0.0, 6.2831853)
        local r = sp.radius * sqrt(RandomFloat(0.0, 1.0))
        local ground = Vector(pos.x + cos(a) * r, pos.y + sin(a) * r, pos.z)

        // Start high, but under any ceiling.
        local up    = 400.0 * DC_TraceLine(ground + Vector(0, 0, 8), ground + Vector(0, 0, 408), null)
        local start = ground + Vector(0, 0, up)

        // (round 47 - the string pool: kept and reused - PoolTake - shown while it falls and sticks, hidden after)
        local akey = "arrow|" + cfg.projectileModel
        local hA = DungeonCartoon.PoolTake(akey, sp.fallTime + 2.6)
        local pooled = hA != null
        if (pooled)
        {
            hA.SetAbsOrigin(start)
            hA.EnableDraw()
        }
        else
        {
            hA = DungeonCartoon.CosmeticAdd(SpawnEntityFromTable("prop_dynamic_override", {
                origin                = start
                model                 = cfg.projectileModel
                solid                 = 0
                disableshadows        = 1
                disablereceiveshadows = 1
            }))
            if (hA == null)
                continue
            pooled = DungeonCartoon.PoolAdd(akey, hA, sp.fallTime + 2.6)
        }

        hA.SetForwardVector(Vector(0, 0, -1))
        if (!pooled)
            EntFireByHandle(hA, "Kill", "", sp.fallTime + 2.5, null, null)   // (a safety net: gone whatever happens)
        arrows.append({ arrow = hA, ground = ground, speed = up / sp.fallTime, down = false, pooled = pooled })
    }
    if (arrows.len() == 0)
        return
    foreach (a in arrows)
        if (a.pooled)
            DungeonCartoon.Later(sp.fallTime + 2.5, DungeonCartoon.HideLater(a.arrow))   // (whatever happens - as the safety net was)
    DungeonCartoon.RunOverTime(pos, sp.fallTime + 1.5, { arrows = arrows, particle = sp.impactParticle }, function(s)
    {
        local any = false
        foreach (a in s.arrows)
        {
            if (a.down || !a.arrow.IsValid())
                continue
            local z = a.arrow.GetOrigin().z - a.speed * 0.03
            if (z <= a.ground.z)
            {
                a.down = true
                a.arrow.SetAbsOrigin(a.ground)
                DungeonCartoon.Fx(a.ground + Vector(0, 0, 4), s.particle, 0.5)
                if (a.pooled)
                    DungeonCartoon.Later(1.0, DungeonCartoon.HideLater(a.arrow))   // sticks in the ground for a moment
                else
                    EntFireByHandle(a.arrow, "Kill", "", 1.0, null, null) // sticks in the ground for a moment
                continue
            }
            a.arrow.SetAbsOrigin(Vector(a.ground.x, a.ground.y, z))
            any = true
        }
        return any
    })
}

// -----------------------------------------------------------------------
// Zombies
// -----------------------------------------------------------------------

function DungeonCartoon::HexBolts(h, cfg, sp)
{
    local enemyTeam = DungeonCartoon.GetEnemyTeam(h.GetTeam())
    local origin    = h.GetOrigin()
    local eye       = h.EyePosition()
    local fwd       = h.EyeAngles().Forward()
    local cands     = []

    for (local e = null; e = Entities.FindByClassname(e, "player"); )
    {
        if (!e.IsValid() || !e.IsAlive() || e.GetTeam() != enemyTeam)
            continue

        local d = (e.GetOrigin() - origin).LengthSqr()
        if (d > sp.range * sp.range)
            continue
        // the ones nearest the crosshair first (then the nearest)
        local to  = e.GetCenter() - eye
        local l   = to.Length()
        local dot = (l > 1.0) ? (to.x * fwd.x + to.y * fwd.y + to.z * fwd.z) / l : 1.0
        cands.append([(1.0 - dot) * 100000.0 + sqrt(d), e])
    }

    if (cands.len() == 0)
    {
        ClientPrint(h, DC_PRINT_CHAT, "\x07FF6666No humans in range.")
        return false
    }

    cands.sort(function(a, b) { return (a[0] < b[0]) ? -1 : ((a[0] > b[0]) ? 1 : 0) })

    // Nearest the crosshair first, one bolt each; with fewer humans than
    // bolts, the extra bolts go round again.
    for (local i = 0; i < sp.count; i++)
    {
        DungeonCartoon.SpawnHomingProjectile(h, cfg, {
            target         = cands[i % cands.len()][1]
            particle       = sp.particle
            impactParticle = sp.impactParticle
            damage         = sp.damage
            speed          = sp.speed
            slowMultiplier = sp.slowMultiplier
            slowDuration   = sp.slowDuration
            ignite         = false
            special        = true
            side           = (i - (sp.count - 1) * 0.5) * 20.0 // fan the bolts out as they leave
        })
    }

    return true
}

function DungeonCartoon::Pounce(h, cfg, sp)
{
    local f = DungeonCartoon.FlatAim(h)
    h.SetAbsVelocity(Vector(f.x * sp.forwardSpeed, f.y * sp.forwardSpeed, sp.upSpeed))
    DungeonCartoon.ForceAnimation(h, "jump_start")
    DungeonCartoon.Fx(h.GetOrigin() + Vector(0, 0, 16), sp.particle, 1.0)

    DungeonCartoon.RunOverTime(h.GetOrigin(), sp.duration + 1.0, { owner = h, cfg = cfg, sp = sp, team = h.GetTeam() }, function(s)
    {
        if (!s.owner.IsValid() || !s.owner.IsAlive() || s.owner.GetTeam() != s.team)
            return false

        local t = Time() - s.started
        if (t >= s.sp.duration || (t >= s.sp.minAir && (s.owner.GetFlags() & FL_ONGROUND) != 0))
            return false

        // Strikes the first human it reaches, then the pounce is spent.
        foreach (e in DungeonCartoon.EnemiesNear(s.owner, s.owner.GetCenter(), s.sp.radius, 60.0))
        {
            if (DungeonCartoon.DamageIfEnemy(e, s.sp.damage, s.owner))
            {
                DungeonCartoon.Fx(e.GetCenter(), s.sp.hitParticle, 0.5)
                DungeonCartoon.PlaySpecialHit(s.cfg, e)
                return false
            }
        }

        return true
    })

    return true
}

function DungeonCartoon::Frenzy(data, cfg, sp)
{
    local h = data.player

    // ApplySlow is simply "this speed for this long, then back to normal",
    // so a multiplier above 1 makes it a speed boost (the minion's Frenzy
    // has none any more - attacks only).
    if (("speedMultiplier" in sp) && sp.speedMultiplier != 1.0)
        DungeonCartoon.ApplySlow(h, sp.speedMultiplier, sp.duration)
    data.hasteUntil = Time() + sp.duration
    data.hasteMult  = sp.attackRateMultiplier
    DungeonCartoon.FxOn(h, sp.particle, sp.duration)
    return true
}

// MUMMY - Bandage Snare (round 40): a roll of bandages thrown down the crosshair (straight; stops at walls), tumbling,
// its streamer trailing. The first human it reaches is wrapped (BandageWrap).
function DungeonCartoon::Special_bandage_snare(data, cfg, sp)
{
    local h = data.player
    if (("tombUntil" in data) && Time() < data.tombUntil)
        return false   // (shut in his sarcophagus - no cooldown spent)
    local eye = h.EyePosition()
    local dir = DungeonCartoon.GetAimDirection(h)
    dir.Norm()
    local yaw = atan2(dir.y, dir.x) * 180.0 / PI - 90.0   // (the roll's streamer is its -Y: trailing behind it)
    local at  = eye + dir * 30.0
    local roll = SpawnEntityFromTable("prop_dynamic_override", { origin = at, angles = QAngle(0, yaw, 0), model = sp.model, solid = 0, disableshadows = 1 })
    if (roll != null)
        EntFireByHandle(roll, "Kill", "", sp.maxTime + 0.5, null, null)   // (gone whatever happens to the flight)
    DungeonCartoon.RunOverTime(eye, sp.maxTime + 0.3, { owner = h, team = h.GetTeam(), pos = at, vel = dir * sp.speed, roll = roll, yaw = yaw,
                                                       sp = sp, cfg = cfg, last = Time() }, function(v) {
        local now = Time()
        local dt = now - v.last
        v.last = now
        local np = v.pos + v.vel * dt
        local f = DC_TraceLine(v.pos, np, v.owner.IsValid() ? v.owner : null)
        local caught = null
        if (f >= 1.0 && v.owner.IsValid() && v.owner.GetTeam() == v.team)
            foreach (z in DungeonCartoon.EnemiesNear(v.owner, np, v.sp.radius, 60.0))
                if (!DungeonCartoon.IsImmune(z))
                {
                    caught = z
                    break
                }
        if (f >= 1.0 && caught == null && now - v.started < v.sp.maxTime)
        {
            v.pos = np
            if (v.roll != null && v.roll.IsValid())
            {
                v.roll.SetAbsOrigin(np)
                v.roll.SetLocalAngles(QAngle(0, v.yaw, (now - v.started) * 900.0))   // (tumbling end over end)
            }
            return true
        }
        if (v.roll != null && v.roll.IsValid())
            v.roll.Kill()
        if (caught != null && v.owner.IsValid() && v.owner.GetTeam() == v.team)
            DungeonCartoon.BandageWrap(v.owner, caught, v.cfg, v.sp)
        else
            DungeonCartoon.Fx(v.pos, v.sp.particle, 0.5)
        return false
    })
    return true
}

// ...wrapped: a little damage (never infects - no knife), slowed hard and no jumping for `time`, and pulled toward the
// Mummy for `pullTime` - never closer than `pullStop` (it holds them; his knife still has to reach them).
function DungeonCartoon::BandageWrap(owner, z, cfg, sp)
{
    DungeonCartoon.NotALeftClick++
    DungeonCartoon.DamageIfEnemy(z, sp.damage, owner)
    DungeonCartoon.NotALeftClick--
    DungeonCartoon.ApplySlow(z, sp.slow, sp.time, true)
    DungeonCartoon.NoJump(z, sp.time)
    DungeonCartoon.SoulChainLine(owner.GetCenter() + Vector(0, 0, 10), z.GetCenter(), sp.color)   // (the streamer: unlockclasses.nut)
    DungeonCartoon.PlayRoleSound(cfg, "specialHit", null, z.GetOrigin())
    DungeonCartoon.CenterMsg(z, "WRAPPED - the Mummy's bandages hold you!", sp.time)
    DungeonCartoon.CenterMsg(owner, "BANDAGE SNARE - they're wrapped", 1.5)
    if (DungeonCartoon.IsKnockbackImmune(z))
        return
    DungeonCartoon.RunOverTime(z.GetOrigin(), sp.pullTime + 0.2, { owner = owner, z = z, sp = sp }, function(v) {
        if (!v.z.IsValid() || !v.z.IsAlive() || !v.owner.IsValid() || !v.owner.IsAlive() || Time() - v.started >= v.sp.pullTime)
            return false
        local d = v.owner.GetOrigin() - v.z.GetOrigin()
        d.z = 0.0
        if (d.Length() <= v.sp.pullStop)
            return false
        d.Norm()
        v.z.SetAbsVelocity(Vector(d.x * v.sp.pull, d.y * v.sp.pull, v.z.GetAbsVelocity().z))
        return true
    })
}

// MUMMY - the Sarcophagus (Shift + E - core.nut's command key): shut in for `time` s - untouchable, rooted, no swings -
// regaining `heal` of his health; then it bursts open in a sand blast that throws the humans round him back.
DC_Keep("MummyAt", {})   // userid -> when the Sarcophagus is ready again
function DungeonCartoon::MummyTomb(data)
{
    local h   = data.player
    local c   = data.cfg.tomb
    local now = Time()
    if (h == null || !h.IsValid() || !h.IsAlive() || data.dying)
        return
    local ready = (data.userid in DungeonCartoon.MummyAt) ? DungeonCartoon.MummyAt[data.userid] : 0.0
    if (now < ready && ready - now <= c.cooldown)   // (a clock gone back - a new map: ready)
    {
        DungeonCartoon.CenterMsg(h, format("Sarcophagus: %ds", (ready - now + 0.99).tointeger()), 1.0)
        return
    }
    DungeonCartoon.MummyAt[data.userid] <- now + c.cooldown
    data.tombUntil <- now + c.time
    if (data.nextAttackTime < now + c.time)
        data.nextAttackTime = now + c.time
    DungeonCartoon.GrantImmunity(h, c.time)
    DungeonCartoon.ApplySlow(h, 0.01, c.time)
    DungeonCartoon.NoJump(h, c.time)
    local mx = DungeonCartoon.MaxHealthOf(data)
    local hp = h.GetHealth() + (mx * c.heal).tointeger()
    h.SetHealth((hp < mx) ? hp : mx.tointeger())
    // the sarcophagus lying on the ground over him, its lid up (round 42 - the user: "the lid should be facing upwards";
    // the model lies on its back, its length along its y: turned to run the way he faces)
    local yaw = h.EyeAngles().y
    local box = SpawnEntityFromTable("prop_dynamic_override", { origin = h.GetOrigin(), angles = QAngle(0, yaw + 90.0, 0), model = c.model,
                                                                solid = 0, modelscale = c.scale })
    if (box != null)
        EntFireByHandle(box, "Kill", "", c.time + 1.0, null, null)
    if (("prop" in data) && data.prop != null && data.prop.IsValid())
        data.prop.DisableDraw()
    DungeonCartoon.Fx(h.GetOrigin() + Vector(0, 0, 8), c.particle, 0.8)
    DungeonCartoon.PlayRoleSound(data.cfg, "tomb", null, h.GetOrigin())
    DungeonCartoon.CenterMsg(h, "SARCOPHAGUS - untouchable, healing", c.time)
    DungeonCartoon.RunOverTime(h.GetOrigin(), c.time + 0.5, { data = data, h = h, box = box, c = c, until = now + c.time }, function(v) {
        local alive = v.h.IsValid() && v.h.IsAlive() && v.h.GetTeam() == DC_ZOMBIE_TEAM
        if (alive && Time() < v.until)
            return true
        if (v.box != null && v.box.IsValid())
            v.box.Kill()
        if (("prop" in v.data) && v.data.prop != null && v.data.prop.IsValid())
            v.data.prop.EnableDraw()
        if (!alive)
            return false
        // bursting out: the sand blast
        local at = v.h.GetOrigin()
        DungeonCartoon.Fx(at + Vector(0, 0, 8), v.c.particle, 1.2)
        if (DungeonCartoon.AoeWanted(v.h))   // (a zombie's push, no damage: no mark - core.nut)
            DungeonCartoon.BossRing(at, v.c.radius, 0.6, v.c.color, 14, DungeonCartoon.AoeSide(v.h))
        DungeonCartoon.PlayRoleSound(v.data.cfg, "tombOpen", null, at)
        local n = 0
        foreach (z in DungeonCartoon.EnemiesNear(v.h, v.h.GetCenter(), v.c.radius, 90.0))
        {
            DungeonCartoon.ApplyKnockback(v.h, z, v.c.push, at)
            DungeonCartoon.ApplySlow(z, v.c.slow, v.c.slowTime)
            n++
        }
        DungeonCartoon.CenterMsg(v.h, (n > 0) ? "THE SAND BLAST - " + n + " thrown back" : "Out of the sarcophagus", 1.5)
        return false
    })
}

// =============================================================================
// (round 47 - the user: "lots of the characters slow and bind for the zombies - it feels like a mess, too similar") the
// secret bosses' zombie classes each get a right click nobody else has - none of them slows or binds, none deals damage:
// they move the zombie or the humans. (The Mimic's Treasure Trap and the Drowned's Whirlpool: unlockclasses.nut.)
// =============================================================================

// SOUL DASH (the Hollow): a burst straight ahead through anyone in the way - the humans it passes are shoved aside.
function DungeonCartoon::Special_soul_dash(data, cfg, sp)
{
    local h = data.player
    local f = QAngle(0, h.EyeAngles().y, 0).Forward()
    f = Vector(f.x, f.y, 0)
    f.Norm()
    DungeonCartoon.Fx(h.GetOrigin() + Vector(0, 0, 30), sp.particle, 0.8)
    DungeonCartoon.PlayRoleSound(cfg, "secondary", h)
    DungeonCartoon.RunOverTime(h.GetOrigin(), sp.time + 0.3, { h = h, f = f, hit = {} }, function(v) {
        if (!v.h.IsValid() || !v.h.IsAlive() || Time() - v.started > sp.time)
            return false
        local vel = v.h.GetAbsVelocity()
        v.h.SetAbsVelocity(Vector(v.f.x * sp.speed, v.f.y * sp.speed, (vel.z > 0.0) ? vel.z : 0.0))
        local here = v.h.GetOrigin()
        for (local p = null; p = Entities.FindByClassnameWithin(p, "player", here, sp.radius + 30.0); )
        {
            if (!p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM || (p in v.hit) || DungeonCartoon.IsImmune(p) || DungeonCartoon.InSafeZone(p))
                continue
            v.hit[p] <- true
            // aside - whichever side of the dash they stand on
            local o = p.GetOrigin() - here
            local side = Vector(-v.f.y, v.f.x, 0)
            if (o.x * side.x + o.y * side.y < 0.0)
                side = side * -1.0
            p.SetAbsVelocity(Vector(side.x * sp.shove, side.y * sp.shove, 180.0))
            DungeonCartoon.Fx(p.GetOrigin() + Vector(0, 0, 40), sp.particle, 0.5)
            DungeonCartoon.CenterMsg(p, "SHOVED ASIDE by the " + cfg.displayName + "'s " + cfg.secondaryName, 1.0)   // (round 47: the Troll's too)
        }
        return true
    })
    DungeonCartoon.CenterMsg(h, cfg.secondaryName.toupper(), 0.8)   // (round 47 - the user: the Troll's says "Troll Charge")
    return true
}

// BURROW (the Ember Crawler): under the floor - unseen, faster, no attacks - then out: everyone round it thrown up.
function DungeonCartoon::Special_burrow(data, cfg, sp)
{
    local h = data.player
    if (!(h.GetFlags() & FL_ONGROUND))
    {
        DungeonCartoon.CenterMsg(h, "Burrow from the ground", 1.0)
        return false   // (no cooldown spent)
    }
    local now = Time()
    if (data.nextAttackTime < now + sp.time)
        data.nextAttackTime = now + sp.time   // (no bites from under the floor)
    DungeonCartoon.ApplySlow(h, sp.speed, sp.time)   // (above 1: faster)
    if (data.prop != null && data.prop.IsValid())
        data.prop.DisableDraw()
    DungeonCartoon.Fx(h.GetOrigin() + Vector(0, 0, 8), sp.particle, 1.0)
    DungeonCartoon.PlayRoleSound(cfg, "secondary", h)
    DungeonCartoon.CenterMsg(h, "BURROWED - you come up in " + sp.time.tointeger() + "s", sp.time)
    DungeonCartoon.RunOverTime(h.GetOrigin(), sp.time + 0.5, { h = h, d = data, next = 0.0 }, function(v) {
        local alive = v.h.IsValid() && v.h.IsAlive() && v.d.player == v.h
        local t = Time() - v.started
        if (alive && t < sp.time)
        {
            if (Time() >= v.next)
            {
                v.next = Time() + 0.35
                DungeonCartoon.Fx(v.h.GetOrigin() + Vector(0, 0, 4), "dc_dust_puff", 0.5)   // (the ground heaving where it goes)
            }
            return true
        }
        if (v.d.prop != null && v.d.prop.IsValid())
            v.d.prop.EnableDraw()
        if (!alive)
            return false
        // out: a burst - everyone round it thrown up (no damage)
        local here = v.h.GetOrigin()
        DungeonCartoon.Fx(here + Vector(0, 0, 8), sp.particle, 1.2)
        DungeonCartoon.Fx(here + Vector(0, 0, 8), "shockwave_b", 0.8)
        local n = 0
        for (local p = null; p = Entities.FindByClassnameWithin(p, "player", here, sp.radius); )
        {
            if (!p.IsValid() || !p.IsAlive() || p.GetTeam() != DC_HUMAN_TEAM || DungeonCartoon.IsImmune(p) || DungeonCartoon.InSafeZone(p))
                continue
            local vel = p.GetAbsVelocity()
            p.SetAbsVelocity(Vector(vel.x * 0.3, vel.y * 0.3, sp.pop))
            n++
        }
        DungeonCartoon.CenterMsg(v.h, (n > 0) ? "BURST OUT - " + n + " thrown up" : "Burst out", 1.2)
        return false
    })
    return true
}

// ICE WALL (the Ice Wraith): a short wall of ice across where it aims - it blocks the way for a few seconds. No block
// where a player stands (nobody shut inside it).
function DungeonCartoon::Special_ice_wall(data, cfg, sp)
{
    local h = data.player
    local eye = h.EyePosition()
    local dir = h.EyeAngles().Forward()
    local at = eye + dir * (sp.range * DC_TraceLine(eye, eye + dir * sp.range, h) - 40.0)
    local gz = DungeonCartoon.SummonGroundZ(h, at.x, at.y, at.z + 20.0, 600.0)
    if (gz == null)
    {
        DungeonCartoon.CenterMsg(h, "No ground there for the wall", 1.0)
        return false
    }
    local f = Vector(dir.x, dir.y, 0)
    if (f.LengthSqr() < 0.01)
        f = Vector(1, 0, 0)
    f.Norm()
    local side = Vector(-f.y, f.x, 0)
    local made = 0
    for (local k = 0; k < sp.count; k++)
    {
        local off = (k - (sp.count - 1) * 0.5) * sp.spacing
        local spot = Vector(at.x + side.x * off, at.y + side.y * off, gz)
        local blocked = false
        for (local p = null; p = Entities.FindByClassnameWithin(p, "player", spot + Vector(0, 0, 36), 52.0); )
            if (p.IsValid() && p.IsAlive())
                blocked = true
        if (blocked)
            continue
        local e = SpawnEntityFromTable("prop_dynamic_override", { origin = spot, angles = Vector(0, RandomFloat(0.0, 360.0), 0), model = sp.model, solid = 6,
                                                                rendermode = 1, renderamt = 235, rendercolor = "200 235 255" })
        if (e == null)
            continue
        try { e.SetModelScale(sp.scale, 0.0) } catch (ex) {}
        EntFireByHandle(e, "Kill", "", sp.life, null, null)
        DungeonCartoon.Fx(spot + Vector(0, 0, 20), "frostbolt_impact", 0.7)
        made++
    }
    if (made == 0)
    {
        DungeonCartoon.CenterMsg(h, "No room for the wall there", 1.0)
        return false
    }
    DungeonCartoon.PlayRoleSound(cfg, "secondary", h)
    DungeonCartoon.CenterMsg(h, "ICE WALL", 1.0)
    return true
}
