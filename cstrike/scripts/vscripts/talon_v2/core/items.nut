// ============================================================
// talon/core/items.nut - the humans' items (mapper 2026-10-09)
//
// Each item is a ZE item weapon named talon_item_<kind> (a point_template's &0001 suffix is fine); the seals keep
// talon_seal_<n>. Its use button fires   talon_main -> RunScriptCode -> Talon.Items.Use()   (no arguments: the
// script reads the activator, and the item from the button's parent weapon - else the activator's active weapon).
// Aiming comes from the player's own view (EyePosition / EyeAngles), never a parented box.
//
//   heal       Healing Spring: a ring at the user heals humans in it for ITEM_HEAL_SECONDS and puts out burning
//   horn       Signal Horn: creatures near the user break off their attack runs and hold off ITEM_HORN_SCARE s
//   flare      Flare Gun: a flare thrown along the view; where it lands, wyverns near it circle it for ITEM_FLARE_LURE s
//   harpoon    Harpoon: the creature under the crosshair - a guardian is knocked down (its stun), a wyvern breaks off
//              and can't attack for ITEM_HARPOON_HOLD s; either one carrying someone sets them down first (the shot
//              set-down: never a fatal fall)
//   veil       Sand Veil: a dust cloud at the aim point; nobody inside it can be picked as a target (breath still burns)
//   ward       Fire Ward: the user and humans within ITEM_WARD_RADIUS take no fire damage for ITEM_WARD_SECONDS
//   sandstorm  Sandstorm: zombies in a cone along the view are blown back
//   quicksand  Quicksand: a ring at the aim point slows zombies in it
//   barricade  Barricade: a wall across the view in front of the user for ITEM_WALL_SECONDS - zombies are shoved back
//              out of it, humans walk through; not breakable
//   ammo       Ammo Cache: the user's weapons' reserve ammo refilled
//   seal       (talon_seal_<n>) one use per seal, inside Drake's arena only (outside: nothing happens, the use is
//              kept): an incoming fireball near the holder is sent back into Drake
// Each item: ITEM_COOLDOWN[kind] s between uses, ITEM_USES[kind] uses per round (per weapon). Particles: the
// ITEM_FX table ("" = no visual; the item still works).
// ============================================================

// What the items put on players (slows, the ward's filter, pins) survives talon_main's re-run at a round restart:
// carried over from the old table, so Reset (Director.Init) still undoes it (critic 2026-10-10)
local _keep = ("Items" in Talon) ? Talon.Items : {}
::Talon.Items <- { used = {}, readyAt = {}, springs = [], veils = [], wards = {}, quicks = [], walls = [], flares = [],
                   slowed = ("slowed" in _keep) ? _keep.slowed : {}, lures = {}, pulls = {}, holds = {}, sealsUsed = {},
                   wallSide = {} }

::Talon.Items.KINDS <- ["heal", "horn", "flare", "harpoon", "veil", "ward", "sandstorm", "quicksand", "barricade", "ammo"]

::Talon.Items.Reset <- function()
{
    if ("ClearZombieFx" in Talon.Items) ClearZombieFx()
    foreach (idx, s in slowed) Unslow(s)
    foreach (f in flares) if (f.ent != null && f.ent.IsValid()) f.ent.Kill()
    used = {}; readyAt = {}; springs = []; veils = []; wards = {}; quicks = []; walls = []; flares = []
    slowed = {}; lures = {}; pulls = {}; holds = {}; sealsUsed = {}; wallSide = {}
    holders = {}; watchAt = 0.0; ammoUntil = {}
}

// ---------- which item, who ----------

// The item kind from a weapon name: "talon_item_heal" / "talon_item_heal&0004" -> "heal", "talon_seal_2" -> "seal";
// null = not an item. EXACT: the button / sprite parented to it ("talon_item_heal_button", "talon_seal_2_sprite") is
// not the item (mapper 2026-10-11: items never fired - the pressed button passed as the item, it has no owner, so the
// wielder check refused every press). Only a point_template's "&NNNN" may follow.
::Talon.Items.KindOf <- function(name)
{
    if (name == null) return null
    local nm = name
    local amp = name.find("&")
    if (amp != null) nm = name.slice(0, amp)
    if (nm.find("talon_seal_") == 0)
    {
        local n = nm.slice(11)
        if (n.len() == 0) return null
        foreach (c in n) if (c < '0' || c > '9') return null
        return "seal"
    }
    if (nm.find("talon_item_") != 0) return null
    local rest = nm.slice(11)
    foreach (k in KINDS) if (rest == k) return k
    return null
}

// The item weapon behind this use: the caller (the use button) or one of its parents, else the activator's active
// weapon. [weapon, kind] or null.
::Talon.Items.WeaponOf <- function(p, caller)
{
    local lb = LearnButton(caller)                         // the button names the item, its parent is the weapon
    if (lb != null) return lb
    local e = caller
    for (local i = 0; i < 4 && e != null && e.IsValid(); i++)
    {
        local k = KindOf(e.GetName())
        if (k != null) return [e, k]
        e = e.GetMoveParent()
    }
    // the pair remembered while the button was still parented to its weapon
    if (caller != null && caller.IsValid() && (caller.entindex() in buttonWeapon))
    {
        local bw = buttonWeapon[caller.entindex()]
        if (bw != null && bw.IsValid() && InfoOf(bw) != null) return [bw, InfoOf(bw)[0]]
    }
    // the button's own name: talon_item_heal_button -> the weapon talon_item_heal among the presser's weapons (in game
    // the held weapon is not the button's parent at press time - condump 2026-10-11: "player 1 used something that is no
    // talon item (caller talon_item_heal_button)" - and the item need not be the gun in hand)
    if (caller != null && caller.IsValid())
    {
        local nm = caller.GetName()
        local amp = nm.find("&")
        local tail = (amp != null) ? nm.slice(amp) : ""
        if (amp != null) nm = nm.slice(0, amp)
        foreach (suf in ["_button", "_sprite", "_use"])
            if (nm.len() > suf.len() && nm.slice(nm.len() - suf.len()) == suf) { nm = nm.slice(0, nm.len() - suf.len()); break }
        if (KindOf(nm) != null)
        {
            local best = null
            for (local i = 0; i < 48; i++)
            {
                local w = NetProps.GetPropEntityArray(p, "m_hMyWeapons", i)
                if (w == null || !w.IsValid()) continue
                local wn = w.GetName()
                local wa = wn.find("&")
                if (((wa != null) ? wn.slice(0, wa) : wn) != nm) continue
                if (best == null || (tail != "" && wa != null && wn.slice(wa) == tail)) best = w     // (a template's own copy first)
            }
            if (best != null) return [best, KindOf(best.GetName())]
            // the nearest weapon of that name, at the presser (a held weapon sits at its holder)
            local near = null, nd = Talon.Tuning.ITEM_NEAR_PRESSER
            local w = null
            while ((w = Entities.FindByName(w, nm + "*")) != null)
            {
                if (KindOf(w.GetName()) == null) continue
                local dd = (w.GetOrigin() - p.GetOrigin()).Length()
                if (dd <= nd) { nd = dd; near = w }
            }
            if (near != null) return [near, KindOf(near.GetName())]
        }
    }
    local w = NetProps.GetPropEntity(p, "m_hActiveWeapon")
    if (w != null && w.IsValid()) { local k = KindOf(w.GetName()); if (k != null) return [w, k] }
    return null
}

// RunScriptCode Talon.Items.Use() on talon_main. The engine sets activator / caller only during talon_main's
// InputRunScriptCode hook (talon_main.nut keeps them in ::TalonInput), not inside this code (condump008 2026-10-11:
// read from the scope, every press had no player). The scope is still read as a fallback.
::Talon.Items.Use <- function()
{
    local p = null, c = null
    if (("TalonInput" in getroottable()) && ::TalonInput != null && (!("at" in ::TalonInput) || ::TalonInput.at == Time()))   // (this input's)
    {
        p = ::TalonInput.activator
        c = ::TalonInput.caller
        ::TalonInput <- null                       // one press, one use
    }
    else
    {
        local sc = ("mainEnt" in Talon && Talon.mainEnt != null && Talon.mainEnt.IsValid()) ? Talon.mainEnt.GetScriptScope() : null
        p = (sc != null && ("activator" in sc)) ? sc.activator : null
        c = (sc != null && ("caller" in sc)) ? sc.caller : null
    }
    UseBy(p, c)
}

::Talon.Items.UseBy <- function(p, caller)
{
    local T = Talon.Tuning
    // every press and every refusal says why in the console (mapper 2026-10-11: "items still not working" - the
    // refusals were silent; presses are rare, so always on)
    local cn = (caller != null && caller.IsValid()) ? caller.GetName() : "-"
    if (p == null || !p.IsValid() || !p.IsPlayer()) { Talon.Util.Log("item: a press with no player as the activator (caller " + cn + ")"); return }
    if (p.GetTeam() != 3) { Talon.Util.Log(format("item: player %d pressed %s but is not a human (team %d) - humans only", p.entindex(), cn, p.GetTeam())); return }
    if (NetProps.GetPropInt(p, "m_lifeState") != 0) { Talon.Util.Log(format("item: player %d pressed %s while dead", p.entindex(), cn)); return }
    if (Talon.Director.roundOver) { Talon.Util.Log("item: pressed after the round ended - nothing until the next round"); return }
    local wk = WeaponOf(p, caller)
    if (wk == null)
    {
        local list = ""
        for (local i = 0; i < 48; i++)
        {
            local w = NetProps.GetPropEntityArray(p, "m_hMyWeapons", i)
            if (w != null && w.IsValid()) list += format(" %s'%s'", w.GetClassname(), w.GetName())
        }
        local act = NetProps.GetPropEntity(p, "m_hActiveWeapon")
        local par = (caller != null && caller.IsValid()) ? caller.GetMoveParent() : null
        Talon.Util.Log("item: player " + p.entindex() + " used something that is no talon item (caller " + cn + "; its parent "
            + ((par != null && par.IsValid()) ? "'" + par.GetName() + "'" : "none") + "; weapons:" + ((list == "") ? " none read" : list)
            + "; active " + ((act != null && act.IsValid()) ? "'" + act.GetName() + "'" : "none") + ")")
        return
    }
    local wep = wk[0], kind = wk[1]
    if (Talon.Cine.playing) { Talon.Util.Log("item: pressed during a cinematic - locked"); return }
    // only the one holding it: the weapon's owner must be the presser (a teammate pressing E on the parented button
    // does nothing; nor does pressing a dropped item - it has no owner). Mapper 2026-10-10.
    local own = Owner(wep)
    if (own == null && (wep.GetOrigin() - p.GetOrigin()).Length() <= Talon.Tuning.ITEM_NEAR_PRESSER)
        own = p                                         // (no holder the scripts can read, but it is at the presser: theirs)
    if (own != p)
    {
        local o = own
        Talon.Util.Log(format("item: player %d pressed %s but doesn't hold it (held by %s)", p.entindex(), Label(wep), (o != null) ? "player " + o.entindex() : "nobody"))
        return
    }
    local key = wep.entindex()
    local now = Time()
    if (kind == "seal") { Talon.Util.Log(format("item: seal %s by player %d", Label(wep), p.entindex())); Seal(p, wep); return }
    if ((key in readyAt) && now < readyAt[key]) { Talon.Util.Log(format("item: %s cooling down (%.0f s left)", kind, readyAt[key] - now)); return }
    local n = (key in used) ? used[key] : 0
    local cap = (kind in T.ITEM_USES) ? T.ITEM_USES[kind] : 1
    // (mapper 2026-10-11: no use limit on the items - only their cooldown; the seals keep their one use)
    if (!T.ITEM_UNLIMITED && n >= cap) { Talon.Util.Log(format("item: %s used up this round (%d of %d)", kind, n, cap)); return }
    local ok = this[Fn(kind)](p)
    if (ok == false) { Talon.Util.Log(format("item: %s by player %d - nothing to do there (not spent)", kind, p.entindex())); return }
    used[key] <- n + 1
    readyAt[key] <- now + ((kind in T.ITEM_COOLDOWN) ? T.ITEM_COOLDOWN[kind] : 30.0)
    Sound(kind, p.GetOrigin())
    Talon.Util.Log(T.ITEM_UNLIMITED ? format("item: %s by player %d (use %d)", kind, p.entindex(), n + 1)
        : format("item: %s by player %d (%d of %d)", kind, p.entindex(), n + 1, cap))
}

// Who holds a weapon: the living player whose weapon list (m_hMyWeapons) has it - in game a held item's GetOwner()
// is not its holder (mapper 2026-10-11: no pickup was ever told, the seal never counted for Drake); then the weapon's
// m_hOwner, GetOwner(), its parent. null on the ground.
::Talon.Items._held <- {}
::Talon.Items._heldAt <- -1.0
::Talon.Items.HeldMap <- function()
{
    local now = Time()
    if (now == _heldAt) return _held
    _heldAt = now
    local m = {}
    local p = null
    while ((p = Entities.FindByClassname(p, "player")) != null)
    {
        if (NetProps.GetPropInt(p, "m_lifeState") != 0) continue
        for (local i = 0; i < 48; i++)
        {
            local w = NetProps.GetPropEntityArray(p, "m_hMyWeapons", i)
            if (w != null && w.IsValid()) m[w.entindex()] <- p
        }
    }
    _held = m
    return m
}
::Talon.Items.Owner <- function(wep)
{
    if (wep == null || !wep.IsValid()) return null
    local m = HeldMap()
    if (wep.entindex() in m) return m[wep.entindex()]
    local o = NetProps.GetPropEntity(wep, "m_hOwner")
    if (o == null || !o.IsValid() || !o.IsPlayer()) o = wep.GetOwner()
    if (o == null || !o.IsValid()) o = wep.GetMoveParent()
    return (o != null && o.IsValid() && o.IsPlayer()) ? o : null
}

::Talon.Items.Fn <- function(kind) { return "Do" + kind.slice(0, 1).toupper() + kind.slice(1) }

// ---------- helpers ----------

::Talon.Items.Fx <- function(kind) { local t = Talon.Tuning.ITEM_FX; return (kind in t) ? t[kind] : "" }

::Talon.Items.Sound <- function(kind, pos)
{
    local t = Talon.Tuning.ITEM_SOUNDS
    if ((kind in t) && t[kind] != "") EmitSoundEx({ sound_name = t[kind], origin = pos, sound_level = 90, volume = 1 })
}

::Talon.Items.Particle <- function(kind, pos, yaw, life, parent = null)
{
    local name = Fx(kind)
    if (name == "") return null
    local e = SpawnEntityFromTable("info_particle_system", { origin = pos, angles = format("0 %.1f 0", yaw), effect_name = name, start_active = 1 })
    if (e == null) return null
    if (parent != null) EntFireByHandle(e, "SetParent", "!activator", 0.0, parent, null)
    // life > 0: stopped then removed; 0: a one-shot, removed after ITEM_ONESHOT_LIFE (they used to stay forever - an
    // edict leak, found 2026-10-10); < 0: the caller removes it (the flare)
    if (life > 0.0) { EntFireByHandle(e, "Stop", "", life, null, null); EntFireByHandle(e, "Kill", "", life + 3.0, null, null) }
    else if (life == 0.0) EntFireByHandle(e, "Kill", "", Talon.Tuning.ITEM_ONESHOT_LIFE, null, null)
    return e
}

::Talon.Items.Eye <- function(p) { return p.EyePosition() }
::Talon.Items.Aim <- function(p) { return p.EyeAngles().Forward() }

// Where the view meets the world within `range`, and the ground under that. Looking at the sky (mapper 2026-10-12:
// "sometimes they don't work") - the view line meets nothing in range, or a sky face: `range` ahead along the facing
// instead (stopped by a wall), on the ground there; no ground within ITEM_AIM_DROP below the feet there (a cliff, the
// void) - pulled back towards the player until there is.
::Talon.Items.AimGround <- function(p, range)
{
    local eye = Eye(p), dir = Aim(p)
    local tr = Talon.Util.TraceEx(eye, eye + dir * range, Talon.Util.SOLID_MASK, p)       // (no fresh Vectors: the leak fix)
    local sky = tr.hit && ("surface_flags" in tr) && (tr.surface_flags & 4) != 0
    if (tr.hit && !sky)
    {
        local f = Talon.Util.Trace(eye, eye + dir * range, p)
        local at = eye + dir * (range * f) - dir * 16.0
        return Vector(at.x, at.y, Talon.Fire.GroundZ(at + Vector(0, 0, 32)))
    }
    local flat = Facing(p)
    local feet = p.GetOrigin()
    local f = Talon.Util.Trace(eye, eye + flat * range, p)
    local reach = range * f - 16.0
    for (local d = reach; d > 0.0; d -= 48.0)
    {
        local q = eye + flat * d
        local gz = Talon.Fire.GroundZ(q)
        if (gz >= feet.z - Talon.Tuning.ITEM_AIM_DROP && gz <= eye.z) return Vector(q.x, q.y, gz)
    }
    return feet
}

// The way the player faces, flat (their view's yaw: never zero, even looking straight up or down)
::Talon.Items.Facing <- function(p)
{
    local dir = Aim(p)
    local flat = Vector(dir.x, dir.y, 0.0)
    if (flat.Length() >= 0.1) return flat * (1.0 / flat.Length())
    return Talon.Util.YawVector(p.EyeAngles().y)
}

::Talon.Items.Zombies <- function()
{
    local out = []
    local p = null
    while ((p = Entities.FindByClassname(p, "player")) != null)
        if (p.GetTeam() == 2 && NetProps.GetPropInt(p, "m_lifeState") == 0) out.append(p)
    return out
}

::Talon.Items.Creatures <- function()
{
    local out = []
    foreach (w in Talon.Director.wyverns) out.append(w)
    if ("Guardians" in Talon) foreach (d in Talon.Guardians.dragons) out.append(d)
    return out
}

::Talon.Items.Carrying <- function(w)
{
    if (w.carried != null && w.grabPhase == "carry") return true
    return ("swept" in w) && w.swept.len() > 0 && w.state == Talon.WyvernState.SWEEP
}

::Talon.Items.Attacking <- function(w)
{
    local S = Talon.WyvernState
    return w.state == S.GRAB || w.state == S.STOOP || w.state == S.STRAFE || w.state == S.HOVER || w.state == S.SWEEP || w.state == S.PERCH
}

// A creature told to hold off until `until`: its attack run ends (unless it carries someone - that carry finishes
// as it would), and no new one starts before then.
::Talon.Items.HoldOff <- function(w, until)
{
    local now = Time()
    if (Attacking(w) && !Carrying(w)) BreakOff(w, now)
    if (w.attackReadyAt < until) w.attackReadyAt = until
    holds[w.id] <- until
}

// An attack run ends: in the air, a recovery; on a perch's ground, a normal take-off (critic 2026-10-10: StartRecover
// there switched a landed creature straight to flight); landing / taking off: it finishes that first.
::Talon.Items.BreakOff <- function(w, now)
{
    if (w.state == Talon.WyvernState.PERCH)
    {
        if (w.perchPhase == "ground") w.StartTakeoff(false)
        else if (w.perchPhase == "approach" || w.perchPhase == "final") w.StartRecover(now)
        return
    }
    w.StartRecover(now)
}

// Slowed zombies: scaled, restored only if the value is still ours (as the seals do).
::Talon.Items.Slow <- function(z, mult, until)
{
    local idx = z.entindex()
    // already slowed: the strongest slow wins (a zombie in both quicksand and a veil gets the quicksand's); a weaker
    // one takes over only once the stronger has stopped being renewed
    if (idx in slowed)
    {
        local s = slowed[idx]
        if (mult == s.mult || (mult > s.mult && s.until >= until - 0.05)) { if (until > s.until) s.until = until; return }
        Unslow(s)
        delete slowed[idx]
    }
    local v = NetProps.GetPropFloat(z, "m_flLaggedMovementValue")
    NetProps.SetPropFloat(z, "m_flLaggedMovementValue", v * mult)
    slowed[idx] <- { p = z, set = v * mult, mult = mult, until = until }
}
::Talon.Items.Unslow <- function(s)
{
    if (s.p == null || !s.p.IsValid()) return
    local v = NetProps.GetPropFloat(s.p, "m_flLaggedMovementValue")
    if (fabs(v - s.set) < 0.0005) NetProps.SetPropFloat(s.p, "m_flLaggedMovementValue", v / s.mult)
}

// ---------- the items ----------

::Talon.Items.DoHeal <- function(p)
{
    local T = Talon.Tuning
    local o = p.GetOrigin()
    springs.append({ pos = o, until = Time() + T.ITEM_HEAL_SECONDS + 0.2, next = 0.0, seen = {},
        left = (T.ITEM_HEAL_SECONDS / T.ITEM_HEAL_EVERY + 0.5).tointeger() })        // (exactly this many heals)
    Particle("heal", o + Vector(0, 0, 4), 0.0, T.ITEM_HEAL_SECONDS)
    return true
}

// Burning out: the engine's fire on a player is an entityflame in m_hEffectEntity; removing it clears the burning.
::Talon.Items.Extinguish <- function(h)
{
    local f = NetProps.GetPropEntity(h, "m_hEffectEntity")
    if (f != null && f.IsValid() && f.GetClassname() == "entityflame") { f.Kill(); return true }
    return false
}

::Talon.Items.DoHorn <- function(p)
{
    local T = Talon.Tuning
    local o = p.GetOrigin()
    local until = Time() + T.ITEM_HORN_SCARE
    local n = 0
    foreach (w in Creatures())
        if (!w.isAdd && (w.body.pos - o).Length() <= T.ITEM_HORN_RADIUS) { HoldOff(w, until); n++ }
    // zombies: a shockwave - pushed back, and "deafened" (slowed) a moment
    local nz = 0
    foreach (z in Zombies())
    {
        local d = z.GetOrigin() - o
        d = Vector(d.x, d.y, 0.0)
        local L = d.Length()
        if (L > T.ITEM_HORN_ZOMBIE_RADIUS) continue
        local away = (L > 1.0) ? d * (1.0 / L) : Vector(1, 0, 0)
        z.SetAbsVelocity(away * T.ITEM_HORN_PUSH + Vector(0, 0, 150.0))
        Slow(z, T.ITEM_HORN_SLOW, Time() + T.ITEM_HORN_SLOW_SECONDS)
        nz++
    }
    Particle("horn", o + Vector(0, 0, 4), 0.0, 0.0)
    if (Talon.DEBUG) Talon.Util.Log(format("item: horn - %d creature(s) break off, %d zombie(s) pushed", n, nz))
    return true
}

::Talon.Items.DoFlare <- function(p)
{
    local T = Talon.Tuning
    local eye = Eye(p), dir = Aim(p)
    local e = Particle("flare", eye + dir * 32.0, 0.0, -1.0)    // removed by FlareLand
    flares.append({ p = eye + dir * 32.0, v = dir * T.ITEM_FLARE_SPEED, ent = e, landed = false, until = Time() + T.ITEM_FLARE_FLIGHT })
    return true
}

::Talon.Items.FlareLand <- function(f)
{
    local T = Talon.Tuning
    // the glare: zombies within ITEM_FLARE_GLARE_RADIUS looking toward it (and seeing it) get a white flash
    foreach (z in Zombies())
    {
        local eye = z.EyePosition()
        local d = f.p - eye
        local L = d.Length()
        if (L > T.ITEM_FLARE_GLARE_RADIUS || L < 1.0) continue
        if (z.EyeAngles().Forward().Dot(d * (1.0 / L)) < cos(T.ITEM_FLARE_GLARE_ANGLE / 57.29578)) continue
        if (Talon.Util.Trace(eye, f.p, z) < 0.97) continue
        Flash(z, "255 255 255", 255, T.ITEM_FLARE_GLARE_SECONDS, 0.2, true, false)
    }
    f.landed = true
    f.until = Time() + T.ITEM_FLARE_LURE
    local n = 0
    foreach (w in Talon.Director.wyverns)
        if (!w.isAdd && (w.body.pos - f.p).Length() <= T.ITEM_FLARE_RADIUS)
        {
            HoldOff(w, f.until)
            lures[w.id] <- { pos = f.p, until = f.until }
            // only one in free flight turns to it now (perched / watching / entering / leaving: it finishes that first)
            if (!Carrying(w) && (w.state == Talon.WyvernState.PATROL || w.state == Talon.WyvernState.RECOVER)) w.PickNextNode()
            n++
        }
    if (f.ent != null && f.ent.IsValid()) { EntFireByHandle(f.ent, "Stop", "", T.ITEM_FLARE_LURE, null, null); EntFireByHandle(f.ent, "Kill", "", T.ITEM_FLARE_LURE + 3.0, null, null) }
    if (Talon.DEBUG) Talon.Util.Log(format("item: flare landed at %s - %d wyvern(s) drawn to it", f.p.tostring(), n))
}

// The creature a lure is drawing (PickNextNode asks): a point circling it, or null.
::Talon.Items.LureNode <- function(w)
{
    if (!(w.id in lures)) return null
    local l = lures[w.id]
    if (Time() >= l.until) { delete lures[w.id]; return null }
    local a = RandomFloat(0.0, 360.0)
    local q = l.pos + Talon.Util.YawVector(a) * Talon.Tuning.ITEM_FLARE_CIRCLE
    return Vector(q.x, q.y, Talon.Util.Clamp(l.pos.z + Talon.Tuning.ITEM_FLARE_HEIGHT, Talon.Map.minZ, Talon.Map.maxZ - 200.0))
}

::Talon.Items.DoHarpoon <- function(p)
{
    local T = Talon.Tuning
    local eye = Eye(p), dir = Aim(p)
    local best = null, bestT = 1.0e9
    foreach (w in Creatures())
    {
        if (w.state == Talon.WyvernState.OFFSCREEN || w.state == Talon.WyvernState.RETREAT) continue
        local c = w.body.pos + Vector(0, 0, 40.0)
        local t = (c - eye).Dot(dir)
        if (t <= 0.0 || t > T.ITEM_HARPOON_RANGE) continue
        local miss = (c - (eye + dir * t)).Length()
        local r = (w.isDragon ? T.ITEM_HARPOON_RADIUS_DRAGON : T.ITEM_HARPOON_RADIUS) + t * T.ITEM_AIM_SLACK
        if (miss > r || t >= bestT) continue
        if (Talon.Util.Trace(eye, c, w.hitbox) < 0.97) continue
        best = w; bestT = t
    }
    local bz = null, bzT = bestT
    foreach (z in Zombies())
    {
        local c = z.GetOrigin() + Vector(0, 0, 36.0)
        local t = (c - eye).Dot(dir)
        if (t <= 0.0 || t > T.ITEM_HARPOON_RANGE || t >= bzT) continue
        if ((c - (eye + dir * t)).Length() > T.ITEM_HARPOON_RADIUS_ZOMBIE + t * T.ITEM_AIM_SLACK * 0.5) continue
        if (Talon.Util.Trace(eye, c, p) < 0.97) continue
        bz = z; bzT = t
    }
    if (bz != null)
    {
        Particle("harpoon_trail", eye, Talon.Util.YawTo(eye, bz.GetOrigin()), 1.0)
        Particle("harpoon_hit", bz.GetOrigin() + Vector(0, 0, 36.0), 0.0, T.ITEM_HARPOON_PIN, bz)
        Pin(bz, T.ITEM_HARPOON_PIN)
        Sound("harpoon_hit", bz.GetOrigin())
        if (Talon.DEBUG) Talon.Util.Log(format("item: harpoon pins zombie %d at %.0f", bz.entindex(), bzT))
        return true
    }
    local hitAt = (best != null) ? best.body.pos : eye + dir * T.ITEM_HARPOON_RANGE
    local tr = Particle("harpoon_trail", eye, Talon.Util.YawTo(eye, hitAt), 1.0)
    if (best == null) return true                                                         // a miss still spends it
    local now = Time()
    local until = now + T.ITEM_HARPOON_HOLD
    if (Carrying(best)) pulls[best.id] <- now                    // the carry sets them down (asked for ITEM_PULL_TTL s)
    else if (best.isDragon && ("BeginStun" in best) && best.state != Talon.WyvernState.STUN && !best.body.kinematic) best.BeginStun(now, 0)
    else if (!best.body.kinematic)
    {
        local P = best.body.profile
        if ("flinchHeavy" in P) best.body.PlayClip(P.flinchHeavy, P.clips[P.flinchHeavy].dur)
    }
    HoldOff(best, until)
    Sound("harpoon_hit", best.body.pos)
    Particle("harpoon_hit", best.body.pos, 0.0, T.ITEM_HARPOON_HOLD, best.body.model)
    Talon.Sound.On("pain", best.body.model, best.voicePitch)
    if (Talon.DEBUG) Talon.Util.Log(format("item: harpoon hits wyv%d at %.0f%s", best.id, bestT, Carrying(best) ? " - setting its catch down" : ""))
    return true
}

// The carry asks once per think (grab.nut / dragon.nut): a harpoon hit since? Then it sets down like a shot one.
Talon.Wyvern.TakeHarpoonPull <- function()
{
    if (!(id in Talon.Items.pulls)) return false
    local at = Talon.Items.pulls[id]
    delete Talon.Items.pulls[id]
    return Time() - at <= Talon.Tuning.ITEM_PULL_TTL         // (an old one would drop its NEXT catch at once)
}

::Talon.Items.DoVeil <- function(p)
{
    local T = Talon.Tuning
    local at = AimGround(p, T.ITEM_VEIL_RANGE)
    veils.append({ pos = at, until = Time() + T.ITEM_VEIL_SECONDS })
    Particle("veil", at + Vector(0, 0, 4), 0.0, T.ITEM_VEIL_SECONDS)
    return true
}

// Inside a sand veil: no creature picks this human as a target (director / dragon target choice).
::Talon.Items.Hidden <- function(h)
{
    if (veils.len() == 0) return false
    local o = h.GetOrigin()
    foreach (v in veils) if (Talon.Util.Dist2D(o, v.pos) <= Talon.Tuning.ITEM_VEIL_RADIUS && fabs(o.z - v.pos.z) < 300.0) return true
    return false
}

// Fire Ward (mapper 2026-10-10): for ITEM_WARD_SECONDS the user and every human within ITEM_WARD_RADIUS of them take
// no fire damage AND can't be hurt (so infected) by zombies - a damage filter, on while they are in the radius, off
// the moment they leave it or the ward ends (UpdateAuras, every tick).
::Talon.Items.DoWard <- function(p)
{
    local T = Talon.Tuning
    auras.append({ p = p, until = Time() + T.ITEM_WARD_SECONDS })
    Particle("ward", p.GetOrigin() + Vector(0, 0, 36), 0.0, T.ITEM_WARD_SECONDS, p)
    UpdateAuras()                                             // on at once, not a tick later
    return true
}

::Talon.Items.Warded <- function(h) { local i = h.entindex(); return (i in wards) && Time() < wards[i] }

::Talon.Items.DoSandstorm <- function(p)
{
    local T = Talon.Tuning
    local eye = Eye(p)
    local flat = Facing(p)                                  // (looking straight up / down: the way they face)
    local cosHalf = cos(T.ITEM_STORM_HALF_ANGLE / 57.29578)
    local n = 0
    foreach (z in Zombies())
    {
        local d = z.GetOrigin() + Vector(0, 0, 36) - eye
        local len = d.Length()
        if (len > T.ITEM_STORM_RANGE || len < 1.0) continue
        local d2 = Vector(d.x, d.y, 0.0)
        if (d2.Length() < 1.0 || d2.Dot(flat) / d2.Length() < cosHalf) continue
        if (Talon.Util.Trace(eye, z.GetOrigin() + Vector(0, 0, 36), p) < 0.97) continue
        z.SetAbsVelocity(flat * T.ITEM_STORM_PUSH + Vector(0, 0, T.ITEM_STORM_LIFT))
        n++
    }
    Particle("sandstorm", p.GetOrigin() + Vector(0, 0, 40), Talon.Util.YawTo(eye, eye + flat), 0.0)
    if (Talon.DEBUG) Talon.Util.Log(format("item: sandstorm blows back %d zombie(s)", n))
    return true
}

::Talon.Items.DoQuicksand <- function(p)
{
    local T = Talon.Tuning
    local at = AimGround(p, T.ITEM_QUICK_RANGE)
    quicks.append({ pos = at, until = Time() + T.ITEM_QUICK_SECONDS })
    Particle("quicksand", at + Vector(0, 0, 4), 0.0, T.ITEM_QUICK_SECONDS)
    return true
}

::Talon.Items.DoBarricade <- function(p)
{
    local T = Talon.Tuning
    local flat = Facing(p)                                  // (looking straight up / down: the way they face)
    local c = p.GetOrigin() + flat * T.ITEM_WALL_AHEAD
    c = Vector(c.x, c.y, Talon.Fire.GroundZ(c + Vector(0, 0, 64)))
    local along = Vector(-flat.y, flat.x, 0.0)
    walls.append({ c = c, n = flat, along = along, until = Time() + T.ITEM_WALL_SECONDS, id = UniqueString() })
    Particle("barricade", c + Vector(0, 0, 4), Talon.Util.YawTo(c, c + along), T.ITEM_WALL_SECONDS)
    return true
}

// Ammo Cache (mapper 2026-10-10: "infinite ammo for 3 seconds - keep shooting without having to reload"): the user
// and humans within ITEM_AMMO_RADIUS get ITEM_AMMO_SECONDS of it - every tick (0.1 s) the gun in hand is topped up
// to a full magazine (so it never empties, never reloads) and the reserve to ITEM_AMMO_FILL.
::Talon.Items.DoAmmo <- function(p)
{
    local T = Talon.Tuning
    local until = Time() + T.ITEM_AMMO_SECONDS
    local o = p.GetOrigin()
    foreach (h in Talon.Util.HumansAlive())
        if (h == p || (T.ITEM_AMMO_RADIUS > 0.0 && (h.GetOrigin() - o).Length() <= T.ITEM_AMMO_RADIUS))
        {
            ammoUntil[h.entindex()] <- [h, until]
            Refill(h)
        }
    Particle("ammo", o + Vector(0, 0, 40), 0.0, 0.0)
    if (Talon.DEBUG) Talon.Util.Log(format("item: ammo - %.0f s of infinite ammo", T.ITEM_AMMO_SECONDS))
    return true
}

::Talon.Items.ammoUntil <- {}
// The gun in hand: a full magazine; every weapon held: the reserve topped up.
::Talon.Items.Refill <- function(p)
{
    local T = Talon.Tuning
    local w = NetProps.GetPropEntity(p, "m_hActiveWeapon")
    if (w != null && w.IsValid())
    {
        local mx = w.GetMaxClip1()
        if (mx > 0 && NetProps.GetPropInt(w, "m_iClip1") < mx) NetProps.SetPropInt(w, "m_iClip1", mx)
    }
    OldRefill(p)
}

::Talon.Items.OldRefill <- function(p)
{
    local T = Talon.Tuning
    local n = 0
    for (local i = 0; i < 48; i++)
    {
        local w = NetProps.GetPropEntityArray(p, "m_hMyWeapons", i)
        if (w == null || !w.IsValid()) continue
        local t = w.GetPrimaryAmmoType()
        if (t < 0) continue
        // grenades keep their count in m_iAmmo too: never topped up (critic 2026-10-10: 200 HE grenades)
        local cn = w.GetClassname()
        if (cn.find("grenade") != null || cn == "weapon_flashbang" || cn == "weapon_c4") continue
        if (NetProps.GetPropIntArray(p, "m_iAmmo", t) < T.ITEM_AMMO_FILL) NetProps.SetPropIntArray(p, "m_iAmmo", T.ITEM_AMMO_FILL, t)
        n++
    }
    return n
}

// The seal's one use: inside Drake's arena only (outside nothing happens and it is kept). Spent on the press - a
// fireball within ITEM_SEAL_REACH coming at the holder goes back into Drake; none: a dud.
::Talon.Items.Seal <- function(p, wep)
{
    local T = Talon.Tuning
    local D = Talon.Drake
    local key = Label(wep)                              // (talon_seal_<n> - by its button where the weapon has no name)
    if (key in sealsUsed) return
    if (!D.present || !D.active || D.dead || !D.InArena(p.GetOrigin(), 0.0)) return
    sealsUsed[key] <- true
    local eye = p.GetOrigin() + Vector(0, 0, 48)
    local best = null, bestD = T.ITEM_SEAL_REACH
    foreach (b in D.fireballs)
    {
        if ("reflected" in b) continue
        local to = eye - b.p
        local d = to.Length()
        if (d > bestD || b.dir.Dot(to) <= 0.0) continue                                // only one coming at them
        best = b; bestD = d
    }
    if (best == null)
    {
        Particle("seal_fizzle", eye, 0.0, 0.0)
        Sound("seal_dud", eye)
        Talon.Util.Log(format("seal: %s pressed with no fireball close - spent", key))
        return
    }
    if (D.pos == null) return                       // (no Drake in the fight: nothing to send it at)
    best.reflected <- true
    local aim = D.pos + Vector(0, 0, T.ITEM_SEAL_AIM_Z) - best.p
    best.dir = aim * (1.0 / aim.Length())
    best.until = Time() + 4.0
    if (Fx("seal_fireball") != "" && best.ent != null && best.ent.IsValid())
    {
        EntFireByHandle(best.ent, "Stop", "", 0.0, null, null)
        EntFireByHandle(best.ent, "Kill", "", 2.0, null, null)
        best.ent = SpawnEntityFromTable("info_particle_system", { origin = best.p, effect_name = Fx("seal_fireball"), start_active = 1 })
    }
    Particle("seal_reflect", eye, 0.0, 0.0)
    Sound("seal", eye)
    Talon.Util.Log(format("seal: %s reflects a fireball (%.0f away) back at Drake", key, bestD))
}

// ---------- every Director tick (0.1 s) ----------

::Talon.Items.Tick <- function(dt)
{
    local T = Talon.Tuning
    local now = Time()
    WatchPickups()                                            // a new holder is told what the item does
    if ("Nuke" in Talon) Talon.Nuke.Remember()              // the nuke's safe boxes, while they exist
    if (aurasAt != now) UpdateAuras()                         // Fire Ward (the Director runs it first, on its own)
    TickZombies()                                             // harpoon pins running out, veils slowing / tinting
    if (ammoUntil.len() > 0)
    {
        local gone = []
        foreach (idx, a in ammoUntil)
        {
            if (now >= a[1] || !a[0].IsValid() || a[0].GetTeam() != 3) { gone.append(idx); continue }
            Refill(a[0])
        }
        foreach (idx in gone) delete ammoUntil[idx]
    }
    // healing springs: heal + put out burning, every ITEM_HEAL_EVERY
    local i = 0
    while (i < springs.len())
    {
        local s = springs[i]
        if (now >= s.until) { springs.remove(i); continue }
        i++
        if (now < s.next || s.left <= 0) continue
        s.left--
        s.next = now + T.ITEM_HEAL_EVERY - 0.05             // (a tick early rather than late: 0.1 s ticks drift)
        foreach (h in Talon.Util.HumansAlive())
        {
            if ((h.GetOrigin() - s.pos).Length() > T.ITEM_HEAL_RADIUS) continue
            local mx = T.ITEM_HEAL_MAX          // (the map's maximum, over the player's normal 100)
            local hp = h.GetHealth()
            if (hp < mx) h.SetHealth((hp + T.ITEM_HEAL_AMOUNT < mx) ? hp + T.ITEM_HEAL_AMOUNT : mx)
            Extinguish(h)
            local idx = h.entindex()
            if (!(idx in s.seen)) { s.seen[idx] <- true; Particle("heal_player", h.GetOrigin() + Vector(0, 0, 36), 0.0, 0.0) }
        }
    }
    // flares in flight
    i = 0
    while (i < flares.len())
    {
        local f = flares[i]
        if (f.landed) { if (now >= f.until) { flares.remove(i); continue } i++; continue }
        f.v = f.v - Vector(0, 0, T.ITEM_FLARE_GRAVITY * dt)
        local next = f.p + f.v * dt
        local fr = Talon.Util.Trace(f.p, next, null)
        local seg = next - f.p, segL = seg.Length()
        if (segL > 0.1)
            foreach (z in Zombies())
            {
                local c = z.GetOrigin() + Vector(0, 0, 36.0)
                local t = (c - f.p).Dot(seg) / (segL * segL)
                if (t < 0.0 || t > fr) continue
                if ((c - (f.p + seg * t)).Length() > T.ITEM_FLARE_HIT) continue
                EntFireByHandle(z, "IgniteLifetime", T.ITEM_FLARE_BURN.tostring(), 0.0, null, null)
                local dir = seg * (1.0 / segL)
                z.SetAbsVelocity(Vector(dir.x, dir.y, 0.0) * T.ITEM_FLARE_KNOCK + Vector(0, 0, 120.0))
                fr = t
                if (Talon.DEBUG) Talon.Util.Log("item: flare hits zombie " + z.entindex())
                break
            }
        f.p = f.p + (next - f.p) * fr
        if (f.ent != null && f.ent.IsValid()) f.ent.SetAbsOrigin(f.p)
        if (fr < 1.0 || now >= f.until) FlareLand(f)
        i++
    }
    // the veils
    i = 0
    while (i < veils.len()) { if (now >= veils[i].until) veils.remove(i); else i++ }
    // ...a creature diving at someone now inside one breaks off (not a carry)
    if (veils.len() > 0)
        foreach (w in Creatures())
            if (w.target != null && w.target.IsValid() && !Carrying(w) && Hidden(w.target)
                && (w.state == Talon.WyvernState.GRAB || w.state == Talon.WyvernState.STOOP || w.state == Talon.WyvernState.SWEEP))
                w.StartRecover(now)
    // quicksand: zombies in a ring slowed while inside
    i = 0
    while (i < quicks.len()) { if (now >= quicks[i].until) quicks.remove(i); else i++ }
    if (quicks.len() > 0)
        foreach (z in Zombies())
            foreach (q in quicks)
            {
                local o = z.GetOrigin()
                if (Talon.Util.Dist2D(o, q.pos) <= T.ITEM_QUICK_RADIUS && fabs(o.z - q.pos.z) < 100.0) { Slow(z, T.ITEM_QUICK_SLOW, now + 0.3); break }
            }
    local back = []
    foreach (idx, s in slowed) if (now >= s.until || !s.p.IsValid() || s.p.GetTeam() != 2) back.append(idx)
    foreach (idx in back) { Unslow(slowed[idx]); delete slowed[idx] }
    // barricades: a zombie inside the wall's slab, or one that crossed it since the last tick, goes back out on the
    // side it came from
    i = 0
    while (i < walls.len()) { if (now >= walls[i].until) walls.remove(i); else i++ }
    if (walls.len() > 0)
        foreach (z in Zombies())
            foreach (w in walls)
            {
                local d = z.GetOrigin() - w.c
                local a = d.Dot(w.along), n = d.Dot(w.n)
                local k = w.id + ":" + z.entindex()
                if (fabs(a) > T.ITEM_WALL_HALF_LENGTH + 16.0 || d.z < -64.0 || d.z > T.ITEM_WALL_HEIGHT || fabs(n) > 400.0)
                { if (k in wallSide) delete wallSide[k]; continue }
                local side = (k in wallSide) ? wallSide[k] : ((n >= 0.0) ? 1.0 : -1.0)
                local inside = fabs(n) < T.ITEM_WALL_HALF_THICK
                local crossed = (n >= 0.0 ? 1.0 : -1.0) != side
                if (inside || crossed)
                {
                    local zo = z.GetOrigin()
                    local out = w.c + w.along * a + w.n * (side * (T.ITEM_WALL_HALF_THICK + 20.0))
                    out = Vector(out.x, out.y, zo.z)
                    // put back only where a player fits and stands (critic 2026-10-10: a barricade against a wall or a
                    // cliff put zombies inside it / over the edge); else the shove alone
                    if (FitsAt(z, zo, out, w.n * side)) z.SetAbsOrigin(out)
                    z.SetAbsVelocity(w.n * (side * T.ITEM_WALL_PUSH) + Vector(0, 0, 120.0))
                    Particle("barricade_push", out + Vector(0, 0, 36.0), 0.0, 0.0)
                }
                else wallSide[k] <- side
            }
    // the horn / harpoon holds lapse on their own (attackReadyAt); forget stale entries
    local gone = []
    foreach (id, u in holds) if (now >= u) gone.append(id)
    foreach (id in gone) delete holds[id]
    gone = []
    foreach (idx, u in wards) if (now >= u) gone.append(idx)
    foreach (idx in gone) delete wards[idx]
    gone = []
    foreach (id, at in pulls) if (now - at > T.ITEM_PULL_TTL) gone.append(id)
    foreach (id in gone) delete pulls[id]
}

// A zombie moved from `from` to `to` (back across a barricade): clear on the way at the feet, waist and head (a hull's
// half width past `to` along `dir`), and ground within a step or two under `to`.
::Talon.Items.FitsAt <- function(z, from, to, dir)
{
    local past = to + dir * 16.0
    foreach (h in [10.0, 36.0, 66.0])
        if (Talon.Util.Trace(from + Vector(0, 0, h), past + Vector(0, 0, h), z) < 1.0) return false
    return from.z - Talon.Fire.GroundZ(to + Vector(0, 0, 32.0)) <= 48.0
}

// ---------- what an item does, told to whoever picks it up (mapper 2026-10-10) ----------
// No map output needed: every ITEM_INFO_EVERY s the item weapons' holders are looked at; a new holder gets one chat
// line, theirs alone - the item's name in its sprite colour, what it does, and (grey) its uses / cooldown / how.
// Chat colours: \x07RRGGBB (as the reference camera script on this engine branch).
::Talon.Items.INFO <- {
    heal = ["00FF42", "Healing Spring", "Heals everyone near you over 5 s, up to 200 health, and puts out burning."]
    horn = ["FFFFFF", "Signal Horn", "Wyverns and guardians near you break off their attacks for 6 s; zombies nearby are pushed back and slowed."]
    flare = ["FF1E14", "Flare Gun", "Fires a flare where you look - wyverns circle it for 6 s; a zombie it hits catches fire, and zombies looking at it are dazzled."]
    harpoon = ["00DCFF", "Harpoon", "Hits what's under your crosshair: a creature breaks off (and drops anyone it carries safely); a zombie is pinned in place 1.5 s."]
    veil = ["BEAF96", "Sand Veil", "A dust cloud where you look for 8 s - creatures can't target anyone inside; zombies in it are slowed and half-blinded."]
    ward = ["508CFF", "Fire Ward", "For 6 s you and the humans right next to you take no fire damage and can't be infected - stay close to the holder."]
    sandstorm = ["E68C1E", "Sandstorm", "Blows the zombies in front of you back."]
    quicksand = ["A03CFF", "Quicksand", "A patch where you look slows zombies in it for 4 s."]
    barricade = ["FF50B4", "Barricade", "A wall in front of you for 15 s - zombies can't pass, humans walk through."]
    ammo = ["FFFF00", "Ammo Cache", "Infinite ammo for 3 s for you and the humans right next to you - keep shooting, no reloading."]
    seal = ["FFBE28", "Seal", "Carry it into Drake's arena: each seal there weakens him. In the fight, press E as a fireball comes at you to send it back at him (once). You move 15% slower and take no fall damage while holding it."]
}
::Talon.Items.holders <- {}       // weapon entindex -> its holder's entindex (-1 = nobody)
::Talon.Items.buttonWeapon <- {}  // use button entindex -> its item weapon (seen while still parented)
::Talon.Items.weaponInfo <- {}    // item weapon entindex -> { w, kind, label } (known by its button: a server strips the weapons' names)
::Talon.Items.watchAt <- 0.0

::Talon.Items.Tell <- function(p, wep, kind, label = null)
{
    local T = Talon.Tuning
    if (!(kind in INFO) || !("ClientPrint" in getroottable())) return
    local i = INFO[kind]
    local name = i[1]
    if (kind == "seal") { local m = (label != null) ? label : Label(wep); local n = m.find("talon_seal_"); if (n == 0 && m.len() > 11) name = "Seal " + m.slice(11, 12) }
    local cd = ((kind in T.ITEM_COOLDOWN) ? T.ITEM_COOLDOWN[kind] : 30.0).tointeger()
    local how = (kind == "seal") ? "press E (use)" : (T.ITEM_UNLIMITED ? format("%d s cooldown, press E (use)", cd)
        : format("%d use(s), %d s cooldown, press E (use)", (kind in T.ITEM_USES) ? T.ITEM_USES[kind] : 1, cd))
    ClientPrint(p, 3, format("\x07%s[%s]\x07FFFFFF %s \x07AAAAAA(%s)", i[0], name, i[2], how))
    Talon.Util.Log(format("item: told player %d about %s (chat)", p.entindex(), kind))
}

// Items.Tick: a new holder of an item weapon is told what it does.
::Talon.Items.WatchPickups <- function()
{
    local now = Time()
    if (now < watchAt) return
    watchAt = now + Talon.Tuning.ITEM_INFO_EVERY
    foreach (pat in ["talon_item_*", "talon_seal_*"])        // learn every button's weapon (the weapons may be nameless)
    {
        local e = null
        while ((e = Entities.FindByName(e, pat)) != null) LearnButton(e)
    }
    foreach (w in ItemWeapons())
    {
        local info = InfoOf(w)
        if (info == null) continue
        local o = Owner(w)
        local idx = w.entindex()
        local was = (idx in holders) ? holders[idx] : -1
        local now_ = (o != null) ? o.entindex() : -1
        if (now_ != was)
            Talon.Util.Log(format("item: %s now held by %s", info[1], (o != null) ? format("player %d (team %d)", o.entindex(), o.GetTeam()) : "nobody"))
        if (now_ != was && o != null && o.GetTeam() == 3) Tell(o, w, info[0], info[1])
        holders[idx] <- now_
    }
}

// A use button's item: its own name gives the kind (talon_item_heal_button -> heal, talon_seal_2_button -> seal), its
// parent is the weapon - remembered, since the weapon itself may have no name on a server. [weapon, kind] or null.
::Talon.Items.LearnButton <- function(btn)
{
    if (btn == null || !btn.IsValid()) return null
    local en = btn.GetName()
    local amp = en.find("&")
    if (amp != null) en = en.slice(0, amp)
    if (en.len() <= 7 || en.slice(en.len() - 7) != "_button") return null
    local stem = en.slice(0, en.len() - 7)
    local kind = KindOf(stem)
    if (kind == null) return null
    local par = btn.GetMoveParent()
    if (par == null || !par.IsValid() || par.GetClassname().find("weapon_") != 0) return null
    weaponInfo[par.entindex()] <- { w = par, kind = kind, label = stem }
    buttonWeapon[btn.entindex()] <- par
    return [par, kind]
}

// An item weapon's [kind, label]: by its own name, else by its button (LearnButton); null = not an item
::Talon.Items.InfoOf <- function(w)
{
    if (w == null || !w.IsValid()) return null
    local n = w.GetName()
    local k = KindOf(n)
    if (k != null) { local a = n.find("&"); return [k, (a != null) ? n.slice(0, a) : n] }
    local i = w.entindex()
    if ((i in weaponInfo) && weaponInfo[i].w == w) return [weaponInfo[i].kind, weaponInfo[i].label]
    return null
}
::Talon.Items.Label <- function(w) { local i = InfoOf(w); return (i != null) ? i[1] : w.GetName() }

// Every item weapon (named, or known by its button), optionally of one kind
::Talon.Items.ItemWeapons <- function(kind = null)
{
    local out = [], seen = {}
    foreach (pat in ["talon_item_*", "talon_seal_*"])
    {
        local e = null
        while ((e = Entities.FindByName(e, pat)) != null)
        {
            local k = KindOf(e.GetName())
            if (k == null || (kind != null && k != kind) || (e.entindex() in seen)) continue
            seen[e.entindex()] <- true
            out.append(e)
        }
    }
    foreach (idx, r in weaponInfo)
        if (r.w != null && r.w.IsValid() && !(idx in seen) && (kind == null || r.kind == kind)) { seen[idx] <- true; out.append(r.w) }
    return out
}

// ---------- the items' effects on zombies (mapper 2026-10-10: "items that only affect the NPCs will be a point of
// strife") - weaker than the zombie items (sandstorm, quicksand, barricade); none makes a human untouchable except
// the Fire Ward's filter, which only lasts while they stay in its radius ----------
::Talon.Items.pins <- ("pins" in _keep) ? _keep.pins : {}              // zombie entindex -> [zombie, until, frozen before]
::Talon.Items.tinted <- {}        // zombie entindex -> [zombie, next renewal] (inside a sand veil: screen tinted)
::Talon.Items.auras <- []         // Fire Ward: [{ p, until }]
::Talon.Items.aurasAt <- -1.0     // UpdateAuras' last run (once per tick)
::Talon.Items.filtered <- ("filtered" in _keep) ? _keep.filtered : {}  // human entindex -> { p, prev } (the ward's filter
                                                                       // is on them; prev = their own before it)

// A screen fade on one player only (env_fade 4 = activator only): fromColor (1) fades out of `color`, else to it and
// holds `hold` s. stay (8) keeps it - but a one-player fade is never purged, so nothing ever clears it: unused (critic
// 2026-10-10). env_fade has no edict and is removed after.
::Talon.Items.Flash <- function(p, color, alpha, dur, hold, fromColor, stay)
{
    local fl = 4 | (fromColor ? 1 : 0) | (stay ? 8 : 0)
    local f = SpawnEntityFromTable("env_fade", { targetname = "talon_item_fade", rendercolor = color, renderamt = alpha,
        duration = dur, holdtime = hold, spawnflags = fl })
    if (f == null) return
    EntFireByHandle(f, "Fade", "", 0.0, p, p)
    EntFireByHandle(f, "Kill", "", dur + hold + 1.0, null, null)
}

// Harpoon on a zombie: held in place (FL_FROZEN) for ITEM_HARPOON_PIN s - no pull toward the user
::Talon.Items.Pin <- function(z, secs)
{
    local idx = z.entindex()
    // frozen before (the map's / a plugin's freeze): it stays frozen after (critic 2026-10-10); pinned again: as it was
    local pre = (idx in pins) ? pins[idx][2] : ((z.GetFlags() & Talon.Tuning.CINE_FL_FROZEN) != 0)
    pins[idx] <- [z, Time() + secs, pre]
    z.AddFlag(Talon.Tuning.CINE_FL_FROZEN)
    z.SetAbsVelocity(Vector(0, 0, 0))
}
::Talon.Items.Unpin <- function(pz)
{
    local z = pz[0]
    if (z != null && z.IsValid() && !pz[2] && !(Talon.Cine.playing && (z.entindex() in Talon.Cine.locked))) z.RemoveFlag(Talon.Tuning.CINE_FL_FROZEN)
}

// The Fire Ward's damage filter: refuses damage whose attacker is on the zombie team (2). Checked by the engine
// before anything else sees the hit, so the zombie plugin never gets it - no infection. One, made when first needed.
::Talon.Items.WardFilter <- function()
{
    local f = Entities.FindByName(null, "talon_ward_filter")
    if (f == null) f = SpawnEntityFromTable("filter_activator_team", { targetname = "talon_ward_filter", filterteam = 2, Negated = "1" })
    return f
}
::Talon.Items.FilterOn <- function(h)
{
    local f = WardFilter()
    local cur = NetProps.GetPropEntity(h, "m_hDamageFilter")
    // the filter they had (the map's / a plugin's) is kept and goes back on after (critic 2026-10-10)
    filtered[h.entindex()] <- { p = h, prev = (cur != null && cur.IsValid() && cur != f) ? cur : null }
    SetFilter(h, f)
}
// The ward's filter off: theirs from before back on - unless another went on meanwhile (that one stays)
::Talon.Items.FilterOff <- function(r)
{
    local h = r.p
    if (h == null || !h.IsValid()) return
    local cur = NetProps.GetPropEntity(h, "m_hDamageFilter")
    if (cur != null && cur.IsValid() && cur != Entities.FindByName(null, "talon_ward_filter")) return
    SetFilter(h, (r.prev != null && r.prev.IsValid()) ? r.prev : null)
}
::Talon.Items.SetFilter <- function(h, f)
{
    local name = (f != null) ? f.GetName() : ""
    if (f == null || name != "") EntFireByHandle(h, "SetDamageFilter", name, 0.0, null, null)     // the engine's own way
    NetProps.SetPropEntity(h, "m_hDamageFilter", f)                                                // ...and at once
    // an unnamed filter of theirs only goes back through the netprop; if it didn't take, ours comes off regardless
    if (f != null && name == "" && NetProps.GetPropEntity(h, "m_hDamageFilter") != f) EntFireByHandle(h, "SetDamageFilter", "", 0.0, null, null)
}

// Every tick: who stands in an active ward (the user + humans within ITEM_WARD_RADIUS of them): fire immunity and
// the filter on; anyone out of every ward, or the ward over (time, its user dead / infected): the filter off at once.
::Talon.Items.UpdateAuras <- function()
{
    local T = Talon.Tuning
    local now = Time()
    aurasAt = now
    local i = 0
    while (i < auras.len())
    {
        local a = auras[i]
        if (now >= a.until || a.p == null || !a.p.IsValid() || a.p.GetTeam() != 3 || NetProps.GetPropInt(a.p, "m_lifeState") != 0) auras.remove(i)
        else i++
    }
    local inside = {}
    foreach (a in auras)
    {
        local o = a.p.GetOrigin()
        foreach (h in Talon.Util.HumansAlive())
            if (h == a.p || (h.GetOrigin() - o).Length() <= T.ITEM_WARD_RADIUS) inside[h.entindex()] <- h
    }
    foreach (idx, h in inside)
    {
        wards[idx] <- now + 0.25                                  // fire immunity (damage.nut / Fire.Ignite read it)
        if (!(idx in filtered)) FilterOn(h)
    }
    local out = []
    foreach (idx, h in filtered) if (!(idx in inside)) out.append(idx)
    foreach (idx in out) { FilterOff(filtered[idx]); delete filtered[idx] }
}

// Zombie effects that run on the tick: pins running out, veils slowing and tinting
::Talon.Items.TickZombies <- function()
{
    local T = Talon.Tuning
    local now = Time()
    local gone = []
    foreach (idx, pz in pins) if (now >= pz[1] || !pz[0].IsValid()) gone.append(idx)
    foreach (idx in gone) { Unpin(pins[idx]); delete pins[idx] }
    local inVeil = {}
    if (veils.len() > 0)
        foreach (z in Zombies())
        {
            local o = z.GetOrigin()
            foreach (v in veils)
                if (Talon.Util.Dist2D(o, v.pos) <= T.ITEM_VEIL_RADIUS && fabs(o.z - v.pos.z) < 300.0)
                {
                    inVeil[z.entindex()] <- z
                    Slow(z, T.ITEM_VEIL_SLOW, now + 0.3)
                    break
                }
        }
    // the tint: no stay-out fade (a one-player fade is never purged - critic 2026-10-10: it stayed after leaving) but one
    // that holds, renewed while inside (in: eases to it; then held); out: one fade back from it
    foreach (idx, z in inVeil)
        if (!(idx in tinted) || now >= tinted[idx][1])
        {
            Flash(z, T.ITEM_VEIL_TINT_COLOR, T.ITEM_VEIL_TINT_ALPHA, (idx in tinted) ? 0.05 : 0.4, 0.5, false, false)
            tinted[idx] <- [z, now + ((idx in tinted) ? 0.4 : 0.8)]
        }
    gone = []
    foreach (idx, t in tinted) if (!(idx in inVeil)) gone.append(idx)
    foreach (idx in gone) { local z = tinted[idx][0]; delete tinted[idx]; if (z.IsValid()) Flash(z, T.ITEM_VEIL_TINT_COLOR, T.ITEM_VEIL_TINT_ALPHA, 0.4, 0.0, true, false) }
}

// Round end / restart: nobody keeps a filter, a pin or a tint
::Talon.Items.ClearZombieFx <- function()
{
    foreach (idx, r in filtered) FilterOff(r)
    foreach (idx, pz in pins) Unpin(pz)
    foreach (idx, t in tinted) if (t[0].IsValid()) Flash(t[0], Talon.Tuning.ITEM_VEIL_TINT_COLOR, Talon.Tuning.ITEM_VEIL_TINT_ALPHA, 0.2, 0.0, true, false)
    filtered = {}; pins = {}; tinted = {}; auras = []
}
