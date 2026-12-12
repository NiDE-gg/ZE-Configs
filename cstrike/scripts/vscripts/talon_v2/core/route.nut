// ============================================================
// talon/core/route.nut - the round's route (maps/<map>_route.nut, made by pipeline/talon_route.py from the
// mapper's painted route): every painted point [x, y, z, progress], progress = units along the round.
// Grab drops never go forward (mapper 2026-10-07): a grabbed human lands a short way BACK along the route, or off
// the route beside parts already passed - or in the void (lethal drops, unchanged).
// No route file for the map: nothing changes (grab.nut keeps its map drop nodes).
//
// Where the route passes near itself (plazas visited twice, switchbacks: 12.5% of the points have another stretch
// within 900; 1.7% of spots 150 off the line read the wrong one, up to 40000 apart - critic r4 H2), a position is
// ambiguous. Progress resolves it per human: the reading nearest that human's last known progress (everyone starts at
// 0); readings past the first closed hold (+ HOLD_BOUND_SLACK) are impossible (core/holds.nut); with neither, the
// LOWER reading (never mistakes a human for further along than they are).
// Lookups use a 512-unit grid; "back" drops scan a progress-sorted window (critic r4 M4 / M5).
// ============================================================

::Talon.Route <- { pts = null, total = 0.0, grid = null, cell = 512.0, sorted = null, last = {}, dropProg = null }

::Talon.Route.Load <- function(map)
{
    pts = null
    grid = null
    sorted = null
    last = {}
    dropProg = null
    aheadCache = {}
    if ("TalonRoute" in getroottable()) delete getroottable().TalonRoute
    try { IncludeScript("talon_v2/maps/" + map + "_route.nut") } catch (e) {}
    if (!("TalonRoute" in getroottable())) return
    pts = ::TalonRoute.pts
    total = ::TalonRoute.total
    grid = {}
    foreach (i, q in pts)
    {
        local k = "" + floor(q[0] / cell).tointeger() + "," + floor(q[1] / cell).tointeger()
        if (!(k in grid)) grid[k] <- []
        grid[k].append(i)
    }
    sorted = []
    foreach (i, q in pts) sorted.append(i)
    sorted.sort(function(a, b) { return ::Talon.Route.pts[a][3] <=> ::Talon.Route.pts[b][3] })
    Talon.Util.Log(format("route: %d points, %.0f units of progress", pts.len(), total))
}

// A drop / set-down spot a carrier can actually get to: DROP_BOUNDS_MARGIN inside the flight bounds (the soft walls
// turn a fast wyvern away ~1000 out: a drop at the route's start, outside the bounds, was circled for 17 s, 2026-10-08)
::Talon.Route.Reachable <- function(p)
{
    local m = Talon.Tuning.DROP_BOUNDS_MARGIN
    local b0 = Talon.Map.boundsMins, b1 = Talon.Map.boundsMaxs
    return p.x >= b0.x + m && p.x <= b1.x - m && p.y >= b0.y + m && p.y <= b1.y - m
}

// The furthest progress of any route point within DROP_AHEAD_NEAR of point n (itself included) - where the route
// passes a spot again later, landing there puts a player on the later stretch too. Every drop / set-down landing must
// have this at or behind the grabbed human (2026-10-08: a forward drop at a twin hold near the next one). Cached.
::Talon.Route.aheadCache <- {}
::Talon.Route.AheadAt <- function(n)
{
    if (n in aheadCache) return aheadCache[n]
    local q = pts[n]
    local m = MaxNear(Vector(q[0], q[1], q[2]), Talon.Tuning.DROP_AHEAD_NEAR)
    if (m == null || m < q[3]) m = q[3].tofloat()
    aheadCache[n] <- m
    return m
}

// Round start: every human is back at the start.
::Talon.Route.ResetMemory <- function() { last = {} }

// [ [d, progress], ... ] of every point within `bd` of p (2D distance + 2 x height difference)
::Talon.Route.Near <- function(p, bd)
{
    local out = []
    local i0 = floor((p.x - bd) / cell).tointeger(), i1 = floor((p.x + bd) / cell).tointeger()
    local j0 = floor((p.y - bd) / cell).tointeger(), j1 = floor((p.y + bd) / cell).tointeger()
    for (local i = i0; i <= i1; i++)
        for (local j = j0; j <= j1; j++)
        {
            local k = "" + i + "," + j
            if (!(k in grid)) continue
            foreach (n in grid[k])
            {
                local q = pts[n]
                local dx = q[0] - p.x, dy = q[1] - p.y
                local d = sqrt(dx * dx + dy * dy) + 2.0 * fabs(q[2] - p.z)
                if (d < bd) out.append([d, q[3].tofloat()])
            }
        }
    return out
}

// Progress at p: the nearest painted point within `near`; null = off the route. Ambiguous spots (readings within
// ROUTE_AMBIG of the nearest, more than ROUTE_AMBIG_GAP apart in progress) resolved as in the header. `who`: the human
// (remembers its reading); null = no memory (the lower reading).
::Talon.Route.Progress <- function(p, near = null, who = null)
{
    if (pts == null) return null
    local T = Talon.Tuning
    local c = Near(p, (near != null) ? near : T.ROUTE_NEAR)
    if (c.len() == 0) return null
    local b = c[0]
    foreach (x in c) if (x[0] < b[0]) b = x
    // the readings as good as the nearest, one per stretch
    local alts = [b[1]]
    foreach (x in c)
    {
        if (x[0] > b[0] + T.ROUTE_AMBIG) continue
        local fresh = true
        foreach (a in alts) if (fabs(a - x[1]) <= T.ROUTE_AMBIG_GAP) { fresh = false; break }
        if (fresh) alts.append(x[1])
    }
    local pr = b[1]
    if (alts.len() > 1)
    {
        local ub = Talon.Holds.UpperBound()
        if (ub != null)
        {
            local ok = []
            foreach (a in alts) if (a <= ub) ok.append(a)
            if (ok.len() > 0) alts = ok
        }
        local key = (who != null && who.IsValid()) ? who.entindex() : null
        if (key != null && (key in last))
        {
            local lp = last[key]
            pr = alts[0]
            foreach (a in alts) if (fabs(a - lp) < fabs(pr - lp)) pr = a
        }
        else
        {
            pr = alts[0]
            foreach (a in alts) if (a < pr) pr = a
        }
    }
    if (who != null && who.IsValid()) last[who.entindex()] <- pr
    return pr
}

// The highest progress of any route part near p (within `bd`): an off-route drop node is "beside" this much of the
// round at most - conservative for never-forward (critic r4 M1: none near = unknown = not usable).
::Talon.Route.MaxNear <- function(p, bd)
{
    local c = Near(p, bd)
    if (c.len() == 0) return null
    local m = c[0][1]
    foreach (x in c) if (x[1] > m) m = x[1]
    return m
}

// A survivable drop for a human at route progress `sp`, carried from `from` (2D range dmin..dmax): a point
// ROUTE_BACK_MIN..MAX back along the route, or a survivable map drop off the route whose route parts nearby are all
// not ahead of sp - ROUTE_BACK_MIN (a node with no route part near is never used). Never forward. null = none fits.
::Talon.Route.Drop <- function(sp, from, dmin, dmax)
{
    local T = Talon.Tuning
    local U = Talon.Util
    local back = []
    // the progress window [sp - MAX, sp - MIN] of the sorted points (binary search for its start)
    local lo = 0, hi = sorted.len()
    local want = sp - T.ROUTE_BACK_MAX
    while (lo < hi) { local m = (lo + hi) / 2; if (pts[sorted[m]][3] < want) lo = m + 1; else hi = m }
    for (local i = lo; i < sorted.len(); i++)
    {
        local q = pts[sorted[i]]
        if (q[3] > sp - T.ROUTE_BACK_MIN) break
        local d = U.Dist2D(Vector(q[0], q[1], 0.0), from)
        if (d >= dmin && d <= dmax && Reachable(Vector(q[0], q[1], q[2])) && AheadAt(sorted[i]) <= sp) back.append(q)
    }
    local side = []
    if ("drops" in Talon.Map)
    {
        if (dropProg == null)
        {
            dropProg = []
            foreach (dn in Talon.Map.drops) dropProg.append(MaxNear(dn.pos, T.ROUTE_SURROUND_NEAR))
        }
        foreach (n, dn in Talon.Map.drops)
        {
            if (dn.lethal) continue
            local d = U.Dist2D(dn.pos, from)
            if (d < dmin || d > dmax) continue
            local s = dropProg[n]
            if (s == null || s > sp - T.ROUTE_BACK_MIN) continue         // unknown, or beside a part ahead (or this one)
            if (Reachable(dn.pos)) side.append(dn)
        }
    }
    // every pick is checked with playerclips too (core/holds.nut ReleaseClear: the creatures' traces ignore them - no
    // human set down on top of or inside one); up to 4 picks of each kind
    local tryBack = back.len() > 0 && (side.len() == 0 || RandomFloat(0.0, 1.0) < T.ROUTE_BACK_SHARE)
    foreach (kind in (tryBack ? ["back", "side"] : ["side", "back"]))
    {
        local pool = (kind == "back") ? back : side
        for (local k = 0; k < 4 && pool.len() > 0; k++)
        {
            local i = RandomInt(0, pool.len() - 1)
            local c = pool[i]
            local d = (kind == "back")
                ? { pos = Vector(c[0], c[1], c[2]), lethal = false, height = T.ROUTE_DROP_HEIGHT, route = c[3].tofloat(), from = sp }
                : { pos = c.pos, lethal = false, height = c.height, route = -1.0, from = sp }      // off the route
            if (Talon.Holds.ReleaseClear(d.pos, d.height)) return d
            pool.remove(i)
        }
    }
    return null
}

// The nearest survivable route point not ahead of `sp` (progress <= sp), within `reach` (2D) of `from` - a carry out
// of time / shot sets down there (grab.nut). Checked with playerclips (Holds.ReleaseClear); the 6 nearest tried.
::Talon.Route.NearestBack <- function(sp, from, reach)
{
    if (pts == null) return null
    local T = Talon.Tuning
    local c = []
    local i0 = floor((from.x - reach) / cell).tointeger(), i1 = floor((from.x + reach) / cell).tointeger()
    local j0 = floor((from.y - reach) / cell).tointeger(), j1 = floor((from.y + reach) / cell).tointeger()
    for (local i = i0; i <= i1; i++)
        for (local j = j0; j <= j1; j++)
        {
            local k = "" + i + "," + j
            if (!(k in grid)) continue
            foreach (n in grid[k])
            {
                local q = pts[n]
                if (q[3] > sp) continue
                local dx = q[0] - from.x, dy = q[1] - from.y
                local d = sqrt(dx * dx + dy * dy)
                if (d <= reach && Reachable(Vector(q[0], q[1], q[2])) && AheadAt(n) <= sp) c.append([d, q])
            }
        }
    c.sort(function(a, b) { return a[0] <=> b[0] })
    for (local i = 0; i < c.len() && i < 6; i++)
    {
        local q = c[i][1]
        local p = Vector(q[0], q[1], q[2])
        if (Talon.Holds.ReleaseClear(p, T.ROUTE_DROP_HEIGHT))
            return { pos = p, lethal = false, height = T.ROUTE_DROP_HEIGHT, route = q[3].tofloat(), from = sp }
    }
    return null
}

// Self-test (mock / console): n random catch spots up to 200 off painted points, judged against the TRUE progress of
// the point (critic r4: judging with Progress itself proved only self-consistency). The human's last known progress
// is simulated 0..800 behind the truth (it is sampled every 30 s and on every attack decision). Returns
// { n, onRoute, back, side, none, forward, misread, misreadNoMemory }: forward = drops ahead of the human (the TRUE progress); short = behind it, but less than ROUTE_BACK_MIN
// (projection error of a spot off the line); misread = readings more than ROUTE_AMBIG_GAP off the truth (with / without memory).
::Talon.Route.SelfTest <- function(n)
{
    local T = Talon.Tuning
    local r = { n = n, onRoute = 0, back = 0, side = 0, none = 0, forward = 0, forwardBack = 0, forwardSide = 0, short = 0, misread = 0, misreadNoMemory = 0 }
    if (pts == null) return r
    local fake = { idx = -77, function IsValid() { return true }, function entindex() { return idx } }
    local keep = last
    for (local k = 0; k < n; k++)
    {
        local q = pts[RandomInt(0, pts.len() - 1)]
        local truth = q[3].tofloat()
        local o = Vector(q[0] + RandomFloat(-200.0, 200.0), q[1] + RandomFloat(-200.0, 200.0), q[2])
        local spNo = Progress(o)
        if (spNo != null && spNo > truth + T.ROUTE_AMBIG_GAP) r.misreadNoMemory++
        last = {}
        last[fake.idx] <- truth - RandomFloat(0.0, 800.0)
        local sp = Progress(o, null, fake)
        if (sp == null) continue
        r.onRoute++
        if (fabs(sp - truth) > T.ROUTE_AMBIG_GAP) r.misread++
        local d = Drop(sp, o, T.GRAB_DROP_MIN, T.GRAB_DROP_MAX)
        if (d == null) { r.none++; continue }
        if (d.route >= 0.0)
        {
            // strict: the furthest route part within DROP_AHEAD_NEAR of where they land (a later stretch passing there
            // counts as forward - 2026-10-08)
            r.back++
            local far = MaxNear(d.pos, T.DROP_AHEAD_NEAR)
            if (far == null) far = d.route
            if (far > truth + 0.5) { r.forward++; r.forwardBack++ } else if (d.route > truth - T.ROUTE_BACK_MIN + 0.5) r.short++
        }
        else
        {
            r.side++
            local s = MaxNear(d.pos, T.ROUTE_SURROUND_NEAR)
            if (s == null || s > truth + 0.5) { r.forward++; r.forwardSide++ } else if (s > truth - T.ROUTE_BACK_MIN + 0.5) r.short++
        }
    }
    last = keep
    return r
}
