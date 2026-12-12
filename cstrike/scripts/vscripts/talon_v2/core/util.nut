// ============================================================
// talon/core/util.nut - shared helpers for the Talon codebase
// ============================================================

::Talon.Util <- {}

::Talon.Util.Log <- function(msg)
{
    printl("[Talon] " + msg)
}

// ---------- the hitbox where players SEE the creature (mapper 2026-10-11: "hits not always taking") ----------
// A brush hitbox is not lag-compensated: a player shoots at the model their screen draws (interpolated ~HITBOX_LAG s in
// the past), the server tests the box where the creature is NOW - 100+ units ahead at flight speed. The hitbox is let go of
// its parent and placed each think at the model's pose, pushed back along its measured velocity by HITBOX_LAG s (capped at
// HITBOX_LAG_MAX: a teleport - entering, a perch - never flings it).
::Talon.PlaceHitbox <- function(st, model, hitbox)
{
    local T = Talon.Tuning
    if (hitbox == null || !hitbox.IsValid() || model == null || !model.IsValid()) return
    if (!("freed" in st)) { st.freed <- true; EntFireByHandle(hitbox, "ClearParent", "", 0.0, null, null); st.prev <- null; st.prevT <- 0.0 }
    st.parked <- false
    local now = Time()
    local o = model.GetOrigin()
    local back = Vector(0, 0, 0)
    if (st.prev != null && now > st.prevT)
    {
        local v = (o - st.prev) * (1.0 / (now - st.prevT))
        back = v * T.HITBOX_LAG
        local l = back.Length()
        if (l > T.HITBOX_LAG_MAX) back = back * (T.HITBOX_LAG_MAX / l)
    }
    if (now > st.prevT) { st.prev = o; st.prevT = now }
    hitbox.SetAbsOrigin(o - back)
    local a = model.GetAngles()                    // (a Vector in this engine - SetAbsAngles wants a QAngle: condump 2026-10-11)
    hitbox.SetAbsAngles(QAngle(a.x, a.y, a.z))
}

// A hitbox nobody is using (its creature offscreen / dead and falling, Drake before his fight): far below the map, once.
// Unparented hitboxes no longer follow their model (critic 2026-10-11: a killed add's box hung by the arena all round).
::Talon.ParkHitbox <- function(st, hitbox)
{
    if (hitbox == null || !hitbox.IsValid() || (("parked" in st) && st.parked)) return
    if (!("freed" in st)) { st.freed <- true; EntFireByHandle(hitbox, "ClearParent", "", 0.0, null, null) }
    st.parked <- true
    st.prev <- null
    st.prevT <- 0.0
    local o = hitbox.GetOrigin()
    hitbox.SetAbsOrigin(Vector(o.x, o.y, -15000.0))
}

::Talon.Util.Clamp <- function(v, lo, hi)
{
    if (v < lo) return lo
    if (v > hi) return hi
    return v
}

// Move `cur` toward `target` by at most `step`.
::Talon.Util.Approach <- function(cur, target, step)
{
    if (cur < target) return (cur + step > target) ? target : cur + step
    return (cur - step < target) ? target : cur - step
}

// Signed shortest difference b - a in degrees, in (-180, 180].
::Talon.Util.AngleDiff <- function(a, b)
{
    local d = b - a
    while (d > 180.0) d -= 360.0
    while (d <= -180.0) d += 360.0
    return d
}

::Talon.Util.YawTo <- function(from, to)
{
    return atan2(to.y - from.y, to.x - from.x) * 57.29578
}

::Talon.Util.Dist2D <- function(a, b)
{
    local dx = b.x - a.x
    local dy = b.y - a.y
    return sqrt(dx * dx + dy * dy)
}

// Unit vector on the XY plane for a yaw in degrees.
::Talon.Util.YawVector <- function(yawDeg)
{
    local r = yawDeg * 0.0174533
    return Vector(cos(r), sin(r), 0.0)
}

::Talon.Util.InBounds <- function(p, mins, maxs)
{
    return p.x >= mins.x && p.x <= maxs.x && p.y >= mins.y && p.y <= maxs.y && p.z >= mins.z && p.z <= maxs.z
}

::Talon.Util.PickRandom <- function(arr)
{
    return arr[RandomInt(0, arr.len() - 1)]
}

// Living counter-terrorists (the human team in ZE). m_lifeState 0 = alive.
// Built once per tick and shared (it is asked for in many places every tick). Callers must not
// modify the returned array.
::Talon.Util._humans <- []
::Talon.Util._humansAt <- -1.0
::Talon.Util.HumansAlive <- function()
{
    local now = Time()
    if (now == _humansAt) return _humans
    _humansAt = now
    local out = []
    local p = null
    while ((p = Entities.FindByClassname(p, "player")) != null)
    {
        if (p.GetTeam() == 3 && NetProps.GetPropInt(p, "m_lifeState") == 0)
            out.append(p)
    }
    _humans = out
    return out
}

// Living Ts (zombies), cached per tick like HumansAlive.
::Talon.Util._zombies <- []
::Talon.Util._zombiesAt <- -1.0
::Talon.Util.ZombiesAlive <- function()
{
    local now = Time()
    if (now == _zombiesAt) return _zombies
    _zombiesAt = now
    local out = []
    local p = null
    while ((p = Entities.FindByClassname(p, "player")) != null)
        if (p.GetTeam() == 2 && NetProps.GetPropInt(p, "m_lifeState") == 0) out.append(p)
    _zombies = out
    return out
}

// Living human with this entindex, or null (dead, zombie, disconnected).
::Talon.Util.HumanByIndex <- function(idx)
{
    if (idx < 0) return null
    foreach (h in Talon.Util.HumansAlive()) if (h.entindex() == idx) return h
    return null
}

::Talon.Util.NearestHuman <- function(pos)
{
    local best = null
    local bestD = 1.0e9
    foreach (h in Talon.Util.HumansAlive())
    {
        local d = (h.GetOrigin() - pos).Length()
        if (d < bestD) { bestD = d; best = h }
    }
    return best
}

// Solid trace for every creature decision (flight feelers, terrain, paths, line of sight, carry/catch).
// TraceLine is MASK_NPCWORLDSTATIC, and its filter skips prop_dynamic and MOVETYPE_PUSH brush entities:
// the map's dynamic rock-cliff holds and its doors / func_brush / func_movelinear were invisible to the
// creatures (critic r2 C1). This mask adds CONTENTS_MOVEABLE (pushers) and CONTENTS_MONSTER (non-brush
// models), so those are seen wherever they are now. That also makes players, dropped weapons and Talon's
// own hitboxes (func_breakable) solid - those are stepped through (up to 6, then world-only TraceLine).
// Returns the hit fraction a -> b, like TraceLine. Mask: SOLID|WINDOW|GRATE|MONSTERCLIP|MOVEABLE|MONSTER.
::Talon.Util.SOLID_MASK <- 0x1 | 0x2 | 0x8 | 0x20000 | 0x4000 | 0x2000000
// LIVE SERVER CRASH 2026-10-12 (out of memory in vscript RefTable::AddRef under Script_TraceLineEx): the engine's
// TraceLineEx reads start / end / ignore from the table and never releases them - every NEW object passed in stays
// referenced for good (source-sdk-2013 game/server/vscript_server.cpp Script_TraceLineEx: one ScriptVariant_t, no
// release). Squirrel's ref table only grows for objects it has not seen: so every TraceLineEx here gets the SAME two
// Vectors (start / end, overwritten in place) through TraceEx - the leak stays bounded. Never pass fresh Vectors.
::Talon.Util._tr <- { start = Vector(0, 0, 0), end = Vector(0, 0, 0) }
::Talon.Util._ex <- { start = Vector(0, 0, 0), end = Vector(0, 0, 0) }
::Talon.Util.TraceEx <- function(a, b, mask, ignore = null, tr = null)
{
    if (tr == null) tr = _ex
    tr.start.x = a.x; tr.start.y = a.y; tr.start.z = a.z
    tr.end.x = b.x; tr.end.y = b.y; tr.end.z = b.z
    tr.mask <- mask
    if (ignore != null) tr.ignore <- ignore; else if ("ignore" in tr) delete tr.ignore
    foreach (k in ["enthit", "startsolid", "allsolid", "surface_flags", "hit", "fraction", "pos"]) if (k in tr) delete tr[k]
    TraceLineEx(tr)
    return tr
}
::Talon.Util.PassThrough <- function(e)
{
    if (e.GetClassname() == "player" || e.GetClassname().find("weapon_") == 0) return true
    local n = e.GetName()
    return (n.find("wyv") == 0 || n.find("dragon") == 0 || n.find("drake_") == 0) && (n.find("_hitbox") != null || n.find("_model") != null)
}
::Talon.Util.Trace <- function(a, b, ignore)
{
    local total = (b - a).Length()
    if (total < 0.001) return 1.0
    local tr = _tr
    local from = a, skip = ignore
    for (local pass = 0; pass < 6; pass++)
    {
        TraceEx(from, b, SOLID_MASK, skip, tr)            // (the same two Vectors every call - the leak fix above)
        if (!tr.hit) return 1.0
        local e = ("enthit" in tr) ? tr.enthit : null
        if (e == null || !PassThrough(e))
        {
            // started inside solid: 0, not the engine's fraction (critic r2 M1/m8: a probe from inside a
            // spire read as low ground)
            if ("startsolid" in tr) return (pass == 0) ? 0.0 : (from - a).Length() / total
            return (tr.pos - a).Length() / total
        }
        from = tr.pos
        skip = e
    }
    // a crowd in the way: the rest of the line against the world only
    local f = TraceLine(from, b, skip)
    return (from + (b - from) * f - a).Length() / total
}

// Screen shake around `pos`: s = [amplitude (0-16), frequency, duration s, radius] (Tuning SHAKE_*). An env_shake
// (stock CS:S), started at once and removed after it ends; flag 4 = players in the air shake too. (Wing wash is a
// particle + this - the mapper 2026-10-07: no push.)
// An info_particle_system on a model's `mouth` attachment (follows the head: +X out of the mouth), not started.
::Talon.Util.MouthParticle <- function(model, name)
{
    local fx = SpawnEntityFromTable("info_particle_system", { origin = model.GetOrigin(), effect_name = name, start_active = 0 })
    if (fx == null) return null
    EntFireByHandle(fx, "SetParent", "!activator", 0.0, model, null)
    EntFireByHandle(fx, "SetParentAttachment", "mouth", 0.0, null, null)
    return fx
}

// A one-shot particle at p (removed after `life` s).
::Talon.Util.OneShotParticle <- function(name, p, life = 4.0)
{
    if (name == "") return
    local fx = SpawnEntityFromTable("info_particle_system", { origin = p, effect_name = name, start_active = 1 })
    if (fx != null) EntFireByHandle(fx, "Kill", "", life, null, null)
}

// "Sixth sense" (mapper 2026-10-08): the player a wyvern / dragon just committed its grab dive to feels it - a brief
// SENSE_COLOR flash at SENSE_ALPHA that fades out over SENSE_FADE s. env_fade: Fade From (1) + triggering player only (4),
// fired with the target as activator, so nobody else sees it. A one-shot entity, removed after.
::Talon.Util.SixthSense <- function(p)
{
    local T = Talon.Tuning
    if (!T.SENSE_ON || p == null || !p.IsValid() || !p.IsPlayer()) return
    local f = SpawnEntityFromTable("env_fade", { targetname = "talon_sense", rendercolor = T.SENSE_COLOR, renderamt = T.SENSE_ALPHA,
        duration = T.SENSE_FADE, holdtime = 0.0, spawnflags = 1 | 4 })
    if (f == null) return
    EntFireByHandle(f, "Fade", "", 0.0, p, p)
    EntFireByHandle(f, "Kill", "", T.SENSE_FADE + 1.0, null, null)
    if (Talon.DEBUG) Talon.Util.Log(format("sixth sense: player %d", p.entindex()))
}

::Talon.Util.Shake <- function(pos, s)
{
    if (s == null || s[0] <= 0.0) return
    if (Talon.DEBUG) Talon.Util.Log(format("screen shake %.0f at %s (radius %.0f)", s[0], pos.tostring(), s[3]))
    local e = SpawnEntityFromTable("env_shake", { origin = pos, amplitude = s[0], frequency = s[1], duration = s[2], radius = s[3], spawnflags = 4 })
    if (e == null) return
    EntFireByHandle(e, "StartShake", "", 0.0, null, null)
    EntFireByHandle(e, "Kill", "", s[2] + 0.5, null, null)
}

// worldspawn: the attacker for damage with no creature behind it (a null attacker would crash a damage filter's team
// check - the Fire Ward's filter_activator_team; critic 2026-10-10)
::Talon.Util.World <- function() { return Entities.FindByClassname(null, "worldspawn") }
