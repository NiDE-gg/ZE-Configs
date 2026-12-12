// ============================================================
// talon/core/crumbs.nut - grab drops at a player's own past position (mapper 2026-10-09: "we do it safe")
//
// Every living human leaves breadcrumbs: every CRUMB_EVERY s their position is saved - only if they stand on the WORLD
// (not a lift / moving brush / prop), are not carried, not in water, AND a trace straight up from them reaches the sky
// (open sky = outdoors = a carrier can reach it). No sky: the next try is CRUMB_RETRY s later (not every tick).
// The last CRUMB_KEEP s are kept. A survivable grab carries the human back to their own crumb from about CRUMB_BACK s
// ago (the newest one at least that old that still checks out; else older ones) - a place they stood themselves:
// never forward, never the void, never a playerclip roof. No crumb fits: no survivable grab (lethal drops unchanged).
// A move faster than CRUMB_TELEPORT_SPEED between two Director ticks (a map teleport; watched every tick, roof or not):
// the crumbs before it are dropped (never sent back through a teleport). Trails cleared on death / infection / round start.
// ============================================================

::Talon.Crumbs <- { trail = {}, nextAt = {}, stats = {}, seen = {}, tickAt = 0.0 }  // player entindex -> [[time, Vector], ...] (oldest first) / next try

// stats: saved / why not (script Talon.Crumbs.stats in the console)
::Talon.Crumbs.Reset <- function() { trail = {}; nextAt = {}; seen = {}; tickAt = 0.0; stats = { saved = 0, notWorld = 0, water = 0, noSky = 0, teleport = 0, dropOk = 0, dropNoTrail = 0, dropNone = 0, dropUnreach = 0, dropClip = 0, dropHere = 0, dropOther = 0 } }
Talon.Crumbs.Reset()
::Talon.Crumbs.Count <- function(k) { stats[k] <- stats[k] + 1 }

// Standing on the world? (FL_ONGROUND and the ground entity is worldspawn)
::Talon.Crumbs.OnWorld <- function(p)
{
    if ((p.GetFlags() & 1) == 0) return false
    local g = NetProps.GetPropEntity(p, "m_hGroundEntity")
    return g != null && g.IsValid() && g.GetClassname() == "worldspawn"
}

// Open sky straight up from o: clear to the flight ceiling, or the first thing hit is a sky face (SURF_SKY 0x4).
::Talon.Crumbs.SkyAbove <- function(o, who)
{
    local a = o + Vector(0, 0, 72.0)
    local top = Vector(a.x, a.y, Talon.Map.maxZ)
    if (top.z <= a.z || Talon.Util.Trace(a, top, who) >= 1.0) return true
    local tr = Talon.Util.TraceEx(a, Vector(a.x, a.y, a.z + 65536.0), Talon.Util.SOLID_MASK, who)    // (no fresh Vectors: the leak fix)
    return tr.hit && ("surface_flags" in tr) && (tr.surface_flags & 4) != 0
}

// Director tick: each human's next crumb when due.
::Talon.Crumbs.Tick <- function()
{
    local T = Talon.Tuning
    if (!T.CRUMB_DROPS) return
    local now = Time()
    // (2026-10-29, the live server's SCRIPT PERF warnings: this was 43% of the director's time at 0.1 s; a crumb is saved
    // every CRUMB_EVERY anyway, and the teleport check scales with the time passed)
    if (now < tickAt) return
    tickAt = now + T.CRUMB_TICK
    local alive = {}
    foreach (h in Talon.Util.HumansAlive())
    {
        local idx = h.entindex()
        alive[idx] <- true
        local o = h.GetOrigin()
        // a map teleport, watched every tick wherever they are (critic 2026-10-10: compared crumb to crumb, the limit grew
        // with every second under a roof - 12 s in a cave let a 5000-unit teleport through). Carried: we move them.
        local carried = Talon.Director.IsCarried(h)
        if ((idx in seen) && !carried && (idx in trail) && trail[idx].len() > 0)
        {
            local s = seen[idx]
            local dt = now - s[0]
            if ((o - s[1]).Length() > T.CRUMB_TELEPORT_SPEED * (dt > 0.1 ? dt : 0.1)) { trail[idx].clear(); Count("teleport") }
        }
        seen[idx] <- [now, o]
        if ((idx in nextAt) && now < nextAt[idx]) continue
        if (carried) { nextAt[idx] <- now + T.CRUMB_EVERY; continue }
        // mid-jump / on a prop or lift / in water: no trace spent, the next tick looks again
        if (!OnWorld(h)) { Count("notWorld"); continue }
        // the sea is fake water (a water-surfaceprop brush at the map table's waterZ, mapper 2026-10-09): feet at or
        // below it = in / on the sea; GetWaterLevel for any real water
        local wz = ("waterZ" in Talon.Map) ? Talon.Map.waterZ : null
        if ((wz != null && o.z <= wz + 2.0) || h.GetWaterLevel() > 0) { Count("water"); continue }
        if (!SkyAbove(o, h))
        {
            Count("noSky")
            nextAt[idx] <- now + T.CRUMB_RETRY             // under a roof: the next try in CRUMB_RETRY s, not every tick
            continue
        }
        nextAt[idx] <- now + T.CRUMB_EVERY
        if (!(idx in trail)) trail[idx] <- []
        local tr = trail[idx]
        tr.append([now, o])
        Count("saved")
        while (tr.len() > 0 && now - tr[0][0] > T.CRUMB_KEEP) tr.remove(0)
    }
    // the dead / infected / gone leave no trail
    local gone = []
    foreach (idx, tr in trail) if (!(idx in alive)) gone.append(idx)
    foreach (idx in gone) { delete trail[idx]; if (idx in nextAt) delete nextAt[idx] }
    gone = []
    foreach (idx, s in seen) if (!(idx in alive)) gone.append(idx)
    foreach (idx in gone) delete seen[idx]
}

// The drop for human p: its own crumb from about CRUMB_BACK s ago (`back` overrides), the newest at least that old
// that still checks out (reachable for a carrier, nothing a player stops on above it), else older ones. null = none.
::Talon.Crumbs.Drop <- function(p, back = null)
{
    local T = Talon.Tuning
    if (p == null || !p.IsValid()) return null
    local idx = p.entindex()
    if (!(idx in trail)) { Count("dropNoTrail"); return null }
    local tr = trail[idx]
    local now = Time()
    local age = (back != null) ? back : T.CRUMB_BACK
    local why = "dropNone"                                          // (no crumb in the age window)
    for (local i = tr.len() - 1; i >= 0; i--)
    {
        local c = tr[i]
        if (now - c[0] < age) continue
        if (now - c[0] > T.CRUMB_KEEP) break                       // (kept while no new crumb comes; too old now)
        local pos = c[1]
        // somewhere else than where they stand now (2026-10-13, demo replay: a player holding still was "carried back" to
        // their own feet - the grab lifted them and put them straight down)
        if (Talon.Util.Dist2D(pos, p.GetOrigin()) < T.CRUMB_MIN_MOVE) { why = "dropHere"; continue }
        if (!Talon.Route.Reachable(pos)) { why = "dropUnreach"; continue }
        if (!Talon.Holds.ReleaseClear(pos, T.ROUTE_DROP_HEIGHT)) { why = "dropClip"; continue }
        Count("dropOk")
        return { pos = pos, lethal = false, height = T.ROUTE_DROP_HEIGHT, crumb = now - c[0] }
    }
    // none of their own: a crumb another human left CRUMB_MIN_MOVE..CRUMB_OTHER_MAX away (a spot a player stood on - as
    // safe), the one farthest back along the route (never forward)
    local other = OtherCrumb(p, T.CRUMB_MIN_MOVE, T.CRUMB_OTHER_MAX)
    if (other != null) { Count("dropOther"); return other }
    Count(why)
    return null
}

::Talon.Crumbs.OtherCrumb <- function(p, dmin, dmax)
{
    local T = Talon.Tuning
    local o = p.GetOrigin()
    local now = Time()
    local mine = ("Route" in Talon && Talon.Route.pts != null) ? Talon.Route.Progress(o, null) : null
    local best = null, bestS = 1.0e9
    foreach (idx, tr in trail)
    {
        if (idx == p.entindex()) continue
        foreach (c in tr)
        {
            if (now - c[0] > T.CRUMB_KEEP) continue
            local d = Talon.Util.Dist2D(c[1], o)
            if (d < dmin || d > dmax) continue
            local s = (mine != null) ? Talon.Route.Progress(c[1], null) : null
            if (mine != null && (s == null || s > mine)) continue           // (not forward along the route)
            local score = (s != null) ? s : d
            if (score >= bestS || !Talon.Route.Reachable(c[1]) || !Talon.Holds.ReleaseClear(c[1], T.ROUTE_DROP_HEIGHT)) continue
            best = c; bestS = score
        }
    }
    if (best == null) return null
    return { pos = best[1], lethal = false, height = T.ROUTE_DROP_HEIGHT, crumb = now - best[0] }
}

// A set-down spot now (carry out of time, shot): of human p's crumbs (any age), the nearest to `from` within `reach`
// that still checks out. null = none.
::Talon.Crumbs.Nearest <- function(p, from, reach)
{
    local T = Talon.Tuning
    if (p == null || !p.IsValid()) return null
    local idx = p.entindex()
    if (!(idx in trail)) return null
    local now = Time()
    local best = null, bestD = reach
    foreach (c in trail[idx])
    {
        local d = Talon.Util.Dist2D(c[1], from)
        if (d >= bestD || !Talon.Route.Reachable(c[1]) || !Talon.Holds.ReleaseClear(c[1], T.ROUTE_DROP_HEIGHT)) continue
        best = c; bestD = d
    }
    if (best == null) return null
    return { pos = best[1], lethal = false, height = T.ROUTE_DROP_HEIGHT, crumb = now - best[0] }
}

// After a survivable carry lets go (any reason: the drop, a timeout, blocked, shot, the attack ending): a human who is
// not at their crumb is put back on it - "we just return there" (mapper 2026-10-09). A timeout let go 711 from the crumb
// over a 222 fall, in front of where the player belonged (condump007, 2026-10-10). `node`: the carry's drop node (the
// carried human's own crumb) or null (a sweep's other humans: their own newest crumb at least CRUMB_BACK old).
::Talon.Crumbs.Snap <- function(p, node, why)
{
    local T = Talon.Tuning
    if (!T.CRUMB_DROPS || p == null || !p.IsValid() || p.GetTeam() != 3 || NetProps.GetPropInt(p, "m_lifeState") != 0) return   // (never a body)
    if (node != null && node.lethal) return
    local target = (node != null && ("crumb" in node)) ? node.pos : null
    if (target == null) { local d = Drop(p); if (d != null) target = d.pos }
    if (target == null) return
    local o = p.GetOrigin()
    local fall = o.z - Talon.Fire.GroundZ(o + Vector(0, 0, 32))
    if (Talon.Util.Dist2D(o, target) <= T.CRUMB_SNAP_DIST && fall <= T.CARRY_SAFE_FALL) return
    p.SetAbsOrigin(target + Vector(0, 0, 4))
    p.SetAbsVelocity(Vector(0, 0, 0))
    seen[p.entindex()] <- [Time(), target + Vector(0, 0, 4)]           // our own move: not a teleport
    Talon.Util.Log(format("crumbs: player %d put back on their crumb (released %s %.0f away, %.0f over the ground)", p.entindex(), why,
        Talon.Util.Dist2D(o, target), fall))
}
