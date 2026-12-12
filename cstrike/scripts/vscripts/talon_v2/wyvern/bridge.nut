// ============================================================
// talon/wyvern/bridge.nut - the bridge rush: after the fourth seal, every wyvern goes for the long bridge
//
// Map: brush entities named `talon_bridge` (e.g. trigger_multiple, one or more axis-aligned boxes) covering the
// bridge deck (from the deck up ~200). Start: logic_relay -> talon_main RunScriptCode "Talon.Director.BridgeRush(true)".
// It ends by itself once humans have been on the bridge and nobody has been on it for BRIDGE_EMPTY_SECONDS (or if
// nobody steps on within BRIDGE_ARRIVE_MAX); then a logic_relay named talon_bridge_rush_end is triggered.
// (Talon.Director.BridgeRush(false) ends it by hand.)
//
// During the rush:
//   - waves by the LEAD human's progress across the bridge: BRIDGE_WAVE1 wyverns, BRIDGE_WAVE2 past a third,
//     the whole pool past two thirds (waves only grow; the normal population rules are suspended)
//   - beat "peak" (no breathers); patrol nodes beside the bridge, just ahead of the lead human
//   - targets: humans on the bridge first, then humans near it (BRIDGE_NEARBY), nobody else
//   - grabs: a straggler (no other human within BRIDGE_LONE_RADIUS) is carried off the nearer side and dropped into
//     the void beside the deck (lethal; last-humans protection still makes it survivable)
// The bridge is read as straight: its long axis is the union box's longer horizontal side.
// ============================================================

::Talon.Bridge <- {
    present = false
    boxes = null
    lo = null, hi = null
    axis = 0             // 0 = along x, 1 = along y
    len = 1.0
    width = 0.0
    deckZ = 0.0
    dir = 1.0            // +1: humans cross from the min end, -1: from the max end
    active = false
    armed = false        // a human has been on the bridge this rush
    emptySince = null
    startAt = 0.0
    wave = 1
    lead = 0.0           // 0..1 progress of the furthest human on the bridge
}

::Talon.Bridge.Init <- function()
{
    present = false
    active = false
    boxes = []
    local e = null
    while ((e = Entities.FindByName(e, "talon_bridge")) != null)
    {
        local o = e.GetOrigin()
        boxes.append([o + e.GetBoundingMins(), o + e.GetBoundingMaxs()])
    }
    if (boxes.len() == 0) return
    lo = Vector(boxes[0][0].x, boxes[0][0].y, boxes[0][0].z)
    hi = Vector(boxes[0][1].x, boxes[0][1].y, boxes[0][1].z)
    foreach (b in boxes)
    {
        lo = Vector((b[0].x < lo.x) ? b[0].x : lo.x, (b[0].y < lo.y) ? b[0].y : lo.y, (b[0].z < lo.z) ? b[0].z : lo.z)
        hi = Vector((b[1].x > hi.x) ? b[1].x : hi.x, (b[1].y > hi.y) ? b[1].y : hi.y, (b[1].z > hi.z) ? b[1].z : hi.z)
    }
    axis = (hi.x - lo.x >= hi.y - lo.y) ? 0 : 1
    len = (axis == 0) ? hi.x - lo.x : hi.y - lo.y
    width = (axis == 0) ? hi.y - lo.y : hi.x - lo.x
    deckZ = lo.z
    present = true
    Talon.Util.Log(format("bridge: %d box(es), %.0f long along %s, %.0f wide, deck at %.0f - start the rush with Talon.Director.BridgeRush(true)",
        boxes.len(), len, (axis == 0) ? "x" : "y", width, deckZ))
}

::Talon.Bridge.OnBridge <- function(p)
{
    local q = p + Vector(0, 0, 16)
    foreach (b in boxes)
        if (q.x >= b[0].x && q.x <= b[1].x && q.y >= b[0].y && q.y <= b[1].y && q.z >= b[0].z && q.z <= b[1].z) return true
    return false
}

// 0 at the end humans start from, 1 at the far end
::Talon.Bridge.Progress <- function(p)
{
    local c = (axis == 0) ? p.x : p.y
    local a = (axis == 0) ? lo.x : lo.y
    local t = (c - a) / len
    return (dir > 0.0) ? t : 1.0 - t
}

// the point on the bridge's centre line at progress t, at deck height
::Talon.Bridge.Along <- function(t)
{
    local f = (dir > 0.0) ? t : 1.0 - t
    local cx = (lo.x + hi.x) * 0.5, cy = (lo.y + hi.y) * 0.5
    return (axis == 0) ? Vector(lo.x + f * len, cy, deckZ) : Vector(cx, lo.y + f * len, deckZ)
}

::Talon.Bridge.Side <- function() { return (axis == 0) ? Vector(0, 1, 0) : Vector(1, 0, 0) }

::Talon.Bridge.Start <- function()
{
    if (!present) { Talon.Util.Log("bridge rush: no talon_bridge volume in the map"); return }
    if (active) return
    // the humans start from the end nearer to them
    local n = 0, cx = 0.0, cy = 0.0
    foreach (h in Talon.Util.HumansAlive()) { cx += h.GetOrigin().x; cy += h.GetOrigin().y; n++ }
    local c = (n > 0) ? ((axis == 0) ? cx / n : cy / n) : ((axis == 0) ? lo.x : lo.y)
    local mid = (axis == 0) ? (lo.x + hi.x) * 0.5 : (lo.y + hi.y) * 0.5
    dir = (c <= mid) ? 1.0 : -1.0
    active = true
    armed = false
    emptySince = null
    startAt = Time()
    wave = 1
    lead = 0.0
    Talon.Director.SetBeat("peak")
    Talon.Util.Log(format("bridge rush starts: wave 1 (%d wyverns)", Population()))
}

::Talon.Bridge.Stop <- function(why)
{
    if (!active) return
    active = false
    Talon.Director.SetBeat("auto")
    Talon.Director.SetStage(Talon.Director.stage)           // the normal population again
    EntFire("talon_bridge_rush_end", "Trigger", "", 0.0, null)
    Talon.Util.Log("bridge rush ends (" + why + ")")
}

::Talon.Bridge.Population <- function()
{
    local T = Talon.Tuning
    local pool = 0
    foreach (w in Talon.Director.wyverns) if (!w.isAdd && w.readyAt < 1.0e8) pool++
    local want = (wave >= 3) ? pool : ((wave == 2) ? T.BRIDGE_WAVE2 : T.BRIDGE_WAVE1)
    return (want < pool) ? want : pool
}

::Talon.Bridge.Tick <- function(now)
{
    if (!active) return
    local T = Talon.Tuning
    local on = 0
    local best = -1.0
    foreach (h in Talon.Util.HumansAlive())
    {
        local o = h.GetOrigin()
        if (!OnBridge(o)) continue
        on++
        local p = Progress(o)
        if (p > best) best = p
    }
    if (on > 0)
    {
        armed = true
        emptySince = null
        lead = Talon.Util.Clamp(best, 0.0, 1.0)
        local w = (lead >= 2.0 / 3.0) ? 3 : ((lead >= 1.0 / 3.0) ? 2 : 1)
        if (w > wave)
        {
            wave = w
            Talon.Util.Log(format("bridge rush: wave %d (%d wyverns) - the lead human is %.0f%% across", wave, Population(), lead * 100.0))
        }
    }
    else if (armed)
    {
        if (emptySince == null) emptySince = now
        if (now - emptySince >= T.BRIDGE_EMPTY_SECONDS) Stop("bridge empty")
    }
    else if (now - startAt >= T.BRIDGE_ARRIVE_MAX) Stop("nobody stepped on the bridge")
}

// patrol: beside the bridge, just ahead of the lead human
::Talon.Bridge.Node <- function(w)
{
    local T = Talon.Tuning
    local f = Talon.Util.Clamp(lead + RandomFloat(-0.1, 0.35), 0.05, 0.95)
    local side = Side() * (((RandomInt(0, 1) == 0) ? 1.0 : -1.0) * (width * 0.5 + T.BRIDGE_RING_OUT))
    local p = Along(f) + side
    local b0 = Talon.Map.boundsMins, b1 = Talon.Map.boundsMaxs
    return Vector(Talon.Util.Clamp(p.x, b0.x + 600.0, b1.x - 600.0), Talon.Util.Clamp(p.y, b0.y + 600.0, b1.y - 600.0),
        Talon.Util.Clamp(deckZ + RandomFloat(T.BRIDGE_HEIGHT_MIN, T.BRIDGE_HEIGHT_MAX), Talon.Map.minZ, Talon.Map.maxZ - 200.0))
}

// distance (2D) from p to the bridge's union box
::Talon.Bridge.DistTo <- function(p)
{
    local dx = (p.x < lo.x) ? lo.x - p.x : ((p.x > hi.x) ? p.x - hi.x : 0.0)
    local dy = (p.y < lo.y) ? lo.y - p.y : ((p.y > hi.y) ? p.y - hi.y : 0.0)
    return sqrt(dx * dx + dy * dy)
}

// a target for wyvern w: humans on the bridge first, then near it; nobody else during the rush
::Talon.Bridge.Target <- function(w, eye)
{
    local T = Talon.Tuning
    local on = [], near = []
    foreach (h in Talon.Util.HumansAlive())
    {
        if (Talon.Director.IsCarried(h)) continue
        local o = h.GetOrigin()
        local hp = o + Vector(0, 0, 48)
        if ((hp - eye).Length() > T.ATTACK_RANGE || Talon.Util.Trace(eye, hp, w.hitbox) < 0.97) continue
        if (OnBridge(o)) on.append(h)
        else if (DistTo(o) <= T.BRIDGE_NEARBY) near.append(h)
    }
    if (on.len() > 0) return Talon.Util.PickRandom(on)
    if (near.len() > 0) return Talon.Util.PickRandom(near)
    return null
}

// a grab on the bridge: off the nearer side, dropped into the void beside the deck (lethal unless the last humans)
::Talon.Bridge.Drop <- function(t)
{
    local o = t.GetOrigin()
    if (!OnBridge(o) || Talon.Director.Protects(Talon.Tuning.LETHAL_PROTECT_LAST)) return null
    local c = Along(Progress(o))
    local s = Side()
    local lat = (o.x - c.x) * s.x + (o.y - c.y) * s.y
    local p = c + s * (((lat >= 0.0) ? 1.0 : -1.0) * (width * 0.5 + Talon.Tuning.BRIDGE_THROW_OUT))
    return { pos = Vector(p.x, p.y, deckZ), lethal = true, height = 0.0, bridge = true }
}
