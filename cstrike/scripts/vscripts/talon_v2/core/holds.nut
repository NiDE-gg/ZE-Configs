// ============================================================
// talon/core/holds.nut - the map's holds as grab drop points, and the carried-player name for anti-skip filters
//
// Holds (mapper 2026-10-07): prop_dynamic "hold_<n>_prop" blocks a hold; when it opens, the hold's logic fires
//   talon_main -> RunScriptCode -> Talon.Holds.Open(<n>)
// A grabbed human is then carried back to the LAST OPENED hold and set down there (low, over its floor), if that is
// within HOLD_DROP_MAX_DIST and not ahead of the human on the route (a straggler behind the group: the route drop
// as before - never forward). Twin holds (alternative lanes opened by one trigger) share one name: every prop named
// hold_<n>_prop is a spot of hold n, one Open(n) opens them all, a drop takes the spot nearest the grabbed human.
// Landing spot: the nearest info_target "hold_<n>_drop" (optional, any number), else the floor under the prop's origin.
//
// Playerclip-aware release (ReleaseClear): the creatures' traces ignore playerclips, so a drop point is checked with
// CONTENTS_PLAYERCLIP too - no human is ever set down on top of, or inside, a playerclip.
//
// Carried name (CARRIED_NAME, "" = off): a carried human's targetname becomes CARRIED_NAME until CARRIED_NAME_HOLD s
// after the release, then its own name comes back - so the map's anti-skip trigger_teleports can let carried
// humans through (filter_activator_name CARRIED_NAME, Negate). Held names survive re-grabs, deaths and round ends (the
// table is carried over talon_main's re-run). A name changed meanwhile (an item's logic renaming its holder) is left.
// ============================================================

::Talon.Holds <- { list = {}, last = [], lastAt = -100.0, names = ("Holds" in Talon) ? Talon.Holds.names : {} }

::Talon.Holds.PLAYERCLIP <- 0x10000

// "hold_12_prop" -> 12; anything else -> null
::Talon.Holds.PropNumber <- function(s)
{
    if (s.len() < 11 || s.slice(0, 5) != "hold_" || s.slice(s.len() - 5) != "_prop") return null
    local mid = s.slice(5, s.len() - 5)
    foreach (c in mid) if (c < '0' || c > '9') return null
    return mid.tointeger()
}

// Round start: find the holds (hold_<n>_prop, optional hold_<n>_drop), all closed.
::Talon.Holds.Init <- function()
{
    RestoreAllNames()
    list = {}
    last = []
    lastAt = -100.0
    // every prop named hold_<n>_prop is a spot of hold n: twin holds (alternative lanes opened by one trigger) share
    // the name - one Open(n) opens all, a drop takes the nearest spot (mapper 2026-10-08)
    local e = null
    while ((e = Entities.FindByName(e, "hold_*")) != null)
    {
        local n = PropNumber(e.GetName())
        if (n == null) continue
        if (!(n in list)) list[n] <- { n = n, open = false, spots = [] }
        list[n].spots.append({ ent = e, pos = e.GetOrigin(), drop = null, progress = null })
    }
    // the drop points: info_target hold_<n>_drop, authored by the mapper as a valid landing for hold n (2026-10-08: the
    // floor under a twin prop near the NEXT hold sent a grabbed player forward). The ONLY hold landings: a hold without
    // one gives no hold drop (the route drop instead). Several with one name: the nearest to the grabbed player.
    local ndrops = 0
    foreach (n, h in list)
    {
        h.drops <- []
        local d = null
        while ((d = Entities.FindByName(d, "hold_" + n + "_drop")) != null) { h.drops.append({ pos = d.GetOrigin() }); ndrops++ }
        if (h.drops.len() == 0) Talon.Util.Log("hold " + n + ": no hold_" + n + "_drop info_target - no drops at this hold")
    }
    // each spot's route progress, in hold order: an ambiguous spot (the route passes it twice) takes the lowest reading
    // not before the previous hold - holds come in order along the round (twin spots: each its own lane's progress)
    local ns = []
    foreach (n, h in list) ns.append(n)
    ns.sort()
    local prev = -1.0e9
    local nspots = 0
    foreach (n in ns)
    {
        local lowest = null
        foreach (s in list[n].spots)
        {
            nspots++
            if (Talon.Route.pts == null) continue
            local p = s.pos
            local c = Talon.Route.Near(p, Talon.Tuning.ROUTE_SURROUND_NEAR)
            local dmin = 1.0e9
            foreach (x in c) if (x[0] < dmin) dmin = x[0]
            foreach (x in c)
                if (x[0] <= dmin + Talon.Tuning.ROUTE_AMBIG && x[1] >= prev - Talon.Tuning.ROUTE_AMBIG_GAP && (s.progress == null || x[1] < s.progress))
                    s.progress = x[1]
            if (s.progress != null && (lowest == null || s.progress < lowest)) lowest = s.progress
        }
        if (lowest != null) prev = lowest
    }
    if (list.len() > 0) Talon.Util.Log(format("holds: %d (%d hold_<n>_prop, %d hold_<n>_drop)", list.len(), nspots, ndrops))
}

// The furthest any human can be along the route: the first hold not opened yet - its furthest spot (twin lanes) +
// HOLD_BOUND_SLACK (painting offsets). null = no holds / all open / unknown.
::Talon.Holds.UpperBound <- function()
{
    if (list.len() == 0) return null
    local lowest = null
    foreach (n, h in list) if (!h.open && (lowest == null || n < lowest)) lowest = n
    if (lowest == null) return null
    local far = null
    foreach (s in list[lowest].spots) if (s.progress != null && (far == null || s.progress > far)) far = s.progress
    return (far != null) ? far + Talon.Tuning.HOLD_BOUND_SLACK : null
}

// The map's hold logic: hold n opened (RunScriptCode Talon.Holds.Open(n) on talon_main).
::Talon.Holds.Open <- function(n)
{
    if (!(n in list)) { Talon.Util.Log("Holds.Open(" + n + "): no hold_" + n + "_prop in the map"); return }
    local now = Time()
    if (now - lastAt > 3.0) last = []          // twin holds open together: one group
    if (last.find(n) == null) last.append(n)
    lastAt = now
    list[n].open = true
    Talon.Util.Log("hold " + n + " open")
    foreach (s in list[n].spots)                       // a burst of dust and grit at each of its rocks (FX_HOLD_OPEN)
        if (s.ent != null && s.ent.IsValid()) Talon.Util.OneShotParticle(Talon.Tuning.FX_HOLD_OPEN, s.ent.GetOrigin(), 4.0)
}

// The floor under a drop marker (traced down from a little above it). null = no floor found.
::Talon.Holds.FloorAt <- function(p)
{
    local top = p + Vector(0, 0, 256.0)
    local f = Talon.Util.Trace(top, p - Vector(0, 0, 512.0), null)
    if (f >= 1.0) return null
    return top + (p - Vector(0, 0, 512.0) - top) * f
}

// A human released `height` over `pos` lands on that floor: nothing in between, playerclips included.
::Talon.Holds.ReleaseClear <- function(pos, height)
{
    local top = pos + Vector(0, 0, height + 72.0)
    local bot = pos - Vector(0, 0, 64.0)
    local f = Talon.Util.Trace(top, bot, null)                     // the floor the creatures see
    if (f >= 1.0) return false                                      // no floor there at all
    local tr = Talon.Util.TraceEx(top, bot, Talon.Util.SOLID_MASK | PLAYERCLIP)       // (no fresh Vectors: the leak fix)
    local len = top.z - bot.z
    local zFloor = top.z - f * len
    local zPlayer = tr.hit ? top.z - tr.fraction * len : bot.z
    return zPlayer <= zFloor + 4.0                                  // nothing a player stops on above that floor
}

// The drop at the last opened hold for a human at `from` (route progress sp, null off the route), or null.
::Talon.Holds.Drop <- function(from, sp)
{
    local T = Talon.Tuning
    if (last.len() == 0) return null
    // a human off the painted route: its progress from the wider surroundings radius (never-forward needs one)
    if (sp == null) sp = Talon.Route.Progress(from, T.ROUTE_SURROUND_NEAR)
    if (sp == null && Talon.Route.pts != null) return null      // progress unknown: never-forward can't be shown (critic r4 H1)
    // the nearest authored drop point of the last opened hold(s) (hold_<n>_drop)
    local best = null, bestD = 1.0e9, bestN = -1
    foreach (n in last)
        foreach (dm in list[n].drops)
        {
            local d = Talon.Util.Dist2D(dm.pos, from)
            if (d < bestD) { bestD = d; best = dm; bestN = n }
        }
    if (best == null || bestD < T.HOLD_DROP_MIN_DIST || bestD > T.HOLD_DROP_MAX_DIST) return null
    // its landing, once (PickDrop runs while scoring attacks)
    if (!("floorDone" in best))
    {
        best.floorDone <- true
        best.floor <- FloorAt(best.pos)
        best.floorOk <- best.floor != null && Talon.Route.Reachable(best.floor) && ReleaseClear(best.floor, T.HOLD_DROP_HEIGHT)
        // the furthest any route part near it reaches: a later stretch passing close counts (conservative)
        best.ahead <- (best.floor != null) ? Talon.Route.MaxNear(best.floor, T.DROP_AHEAD_NEAR) : null
        if (!best.floorOk) Talon.Util.Log("hold " + bestN + ": hold_" + bestN + "_drop at " + best.pos + " has no clear landing (floor "
            + best.floor + ") - route drops instead")
    }
    if (!best.floorOk) return null
    // NEVER forward (2026-10-08, a twin hold near the next one moved a player forward): every route part within
    // DROP_AHEAD_NEAR of the landing must be at or behind the grabbed human - a later stretch passing close
    // makes it unusable until the human is past that too. No route near it on a route map: never used.
    if (Talon.Route.pts != null)
    {
        if (best.ahead == null || sp == null || best.ahead > sp)
        {
            if (!("warned" in best) && best.ahead != null && sp != null)
            {
                best.warned <- true
                Talon.Util.Log(format("hold %d: hold_%d_drop at %s is near a later part of the route (progress %.0f, the human at %.0f) - "
                    + "not used for anyone before that part", bestN, bestN, best.pos.tostring(), best.ahead, sp))
            }
            return null
        }
    }
    return { pos = best.floor, lethal = false, height = T.HOLD_DROP_HEIGHT, hold = bestN,
             route = (best.ahead != null) ? best.ahead : -1.0, from = (sp != null) ? sp : -1.0 }
}

// ---------- carried name (anti-skip teleport filters) ----------

::Talon.Holds.MarkCarried <- function(p)
{
    local T = Talon.Tuning
    if (T.CARRIED_NAME == "" || p == null || !p.IsValid()) return
    if (Talon.Director.roundOver) return            // the round is over: no new name (the restart would keep it)
    local idx = p.entindex()
    // re-grabbed before its name came back: keep the true original
    local orig = (idx in names) ? names[idx].name : p.GetName()
    names[idx] <- { ent = p, name = orig, at = -1.0 }
    p.__KeyValueFromString("targetname", T.CARRIED_NAME)
}

::Talon.Holds.UnmarkCarried <- function(p)
{
    if (p == null) return
    foreach (idx, r in names) if (r.ent == p) { r.at = Time() + Talon.Tuning.CARRIED_NAME_HOLD; r.released <- Time() }
}

// Director tick: names whose hold time is over come back.
::Talon.Holds.Tick <- function()
{
    if (names.len() == 0) return
    local now = Time()
    local done = []
    foreach (idx, r in names)
    {
        if (r.at < 0.0 || now < r.at) continue
        // not yet on SOLID ground: keep the name - the anti-skip teleports stay off them - up to CARRIED_NAME_MAX after
        // the release. Solid = the world under their feet, a playerclip does not count (mapper 2026-10-11: a grab still
        // ended in a skip - "until they hit solid ground, not player clips"; condump007: back after 1.5 s mid-fall)
        if (r.ent.IsValid() && NetProps.GetPropInt(r.ent, "m_lifeState") == 0 && !OnSolidGround(r.ent)
            && ("released" in r) && now < r.released + Talon.Tuning.CARRIED_NAME_MAX)
        { r.at = now + 0.25; continue }
        if (r.ent.IsValid() && r.ent.GetName() == Talon.Tuning.CARRIED_NAME) r.ent.__KeyValueFromString("targetname", r.name)
        done.append(idx)
    }
    foreach (idx in done) delete names[idx]
}

// Standing on solid ground: on the ground (FL_ONGROUND) and world geometry right under the player's feet - traced
// without CONTENTS_PLAYERCLIP, at the centre and the four corners of their box (one hit is enough: an edge counts)
::Talon.Holds.OnSolidGround <- function(p)
{
    if ((p.GetFlags() & 1) == 0) return false
    local o = p.GetOrigin()
    foreach (dx in [[0.0, 0.0], [14.0, 14.0], [-14.0, 14.0], [14.0, -14.0], [-14.0, -14.0]])
    {
        local a = Vector(o.x + dx[0], o.y + dx[1], o.z + 4.0)
        if (Talon.Util.Trace(a, a - Vector(0, 0, 24.0), p) < 1.0) return true
    }
    return false
}

::Talon.Holds.RestoreAllNames <- function()
{
    foreach (idx, r in names)
        if (r.ent.IsValid() && r.ent.GetName() == Talon.Tuning.CARRIED_NAME) r.ent.__KeyValueFromString("targetname", r.name)
    names = {}
}

//   script Talon.CarriedNameTest(10)
//     Gives the first living human (you, on a listen server) the carried name for that many seconds, then the old one
//     back - walk into an anti-skip trigger_teleport meanwhile: with its filter right (filter_activator_name
//     "talon_carried", Disallow entities that match criteria) it must NOT teleport you. Prints the name before / during.
::Talon.CarriedNameTest <- function(seconds = 10.0)
{
    local hs = Talon.Util.HumansAlive()
    if (hs.len() == 0) { printl("[Talon] CarriedNameTest: no living human"); return }
    local p = hs[0]
    local before = p.GetName()
    Talon.Holds.MarkCarried(p)
    if (p.entindex() in Talon.Holds.names) Talon.Holds.names[p.entindex()].at = Time() + seconds
    printl(format("[Talon] CarriedNameTest: player %d '%s' -> '%s' for %.0f s (Talon.Tuning.CARRIED_NAME '%s')",
        p.entindex(), before, p.GetName(), seconds, Talon.Tuning.CARRIED_NAME))
}

// Map-placed lethal drops (mapper 2026-10-09): info_target talon_lethal_<n>, in the air over the sea / a deep chasm
// where a wyvern should let go. Any present replace the prep tool's auto-placed lethal nodes (one of those sat beside
// the bridge: a 556 fall onto it, alive and off the route). Released only over a fall >= LETHAL_MIN_FALL either way.
::Talon.Holds.LoadLethal <- function()
{
    if (!("drops" in Talon.Map)) return
    if (!("dropsAuto" in Talon.Map)) Talon.Map.dropsAuto <- Talon.Map.drops
    local marks = []
    local e = null
    while ((e = Entities.FindByName(e, "talon_lethal_*")) != null) marks.append(e.GetOrigin())
    if (marks.len() == 0) { Talon.Map.drops = Talon.Map.dropsAuto; return }
    local out = []
    foreach (d in Talon.Map.dropsAuto) if (!d.lethal) out.append(d)
    foreach (m in marks) out.append({ pos = m, lethal = true, height = 0.0, marker = true })
    Talon.Map.drops = out
    Talon.Util.Log(format("lethal drops: %d talon_lethal marker(s) replace the auto-placed ones", marks.len()))
}
