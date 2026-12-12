// ============================================================
// talon/core/nuke.nut - the end-of-round nuke (mapper 2026-10-11): on a win, everyone outside the safe zone dies
//
// Map: brush entities named talon_nuke_safe (e.g. trigger_multiple, any texture, nothing wired on them). Several may
// share the name; each is read as ONE box (its bounds) - an L-shaped zone = two entities. Fire it:
//     talon_main -> RunScriptCode -> Talon.Nuke.Fire()
// Every living player - humans and zombies - whose feet are not inside a safe box takes NUKE_DAMAGE, again every
// NUKE_EVERY s for NUKE_SECONDS (a late respawn or a teleport out still dies). Each victim's damage filter (the Fire
// Ward's, any of the map's) is cleared first: nothing outside survives it. Generic damage from the world.
// No visuals: the map's own I/O does the flash / sound / shake.
// ============================================================

::Talon.Nuke <- { safe = [], cached = [], until = 0.0, strikes = 0, hit = 0 }

// The safe boxes, remembered once they exist (Items.Tick, every ITEM_INFO_EVERY): a trigger_once removes itself the
// first time anyone touches it - by the nuke there may be nothing left to read
::Talon.Nuke.Remember <- function()
{
    if (cached.len() > 0) return
    cached = Boxes()
    if (cached.len() > 0) Talon.Util.Log(format("Nuke: %d safe box(es) remembered", cached.len()))
}

::Talon.Nuke.Boxes <- function()
{
    local out = []
    local e = null
    while ((e = Entities.FindByName(e, "talon_nuke_safe")) != null)
    {
        local o = e.GetOrigin()
        out.append([o + e.GetBoundingMins(), o + e.GetBoundingMaxs()])
    }
    return out
}

// feet inside a safe box (tested a little above the feet, like the guard zones)
::Talon.Nuke.IsSafe <- function(p)
{
    local q = p.GetOrigin() + Vector(0, 0, 16)
    foreach (b in safe)
        if (q.x >= b[0].x && q.x <= b[1].x && q.y >= b[0].y && q.y <= b[1].y && q.z >= b[0].z && q.z <= b[1].z) return true
    return false
}

::Talon.Nuke.Fire <- function()
{
    local T = Talon.Tuning
    safe = Boxes()
    if (safe.len() == 0 && cached.len() > 0)
    {
        safe = cached
        Talon.Util.Log("Nuke: the talon_nuke_safe volume is gone (a trigger_once deletes itself) - its remembered boxes are used")
    }
    if (safe.len() == 0) Talon.Util.Log("Nuke: WARNING no talon_nuke_safe volume in the map - nobody is safe")
    until = Time() + T.NUKE_SECONDS
    strikes = 0
    hit = 0
    Talon.Util.Log(format("Nuke: fired - %d safe box(es), %.0f damage every %.1f s for %.1f s", safe.len(), T.NUKE_DAMAGE, T.NUKE_EVERY, T.NUKE_SECONDS))
    Strike()
    // the repeats ride the entity I/O queue (no think needed; comma- and quote-free)
    for (local t = T.NUKE_EVERY; t <= T.NUKE_SECONDS + 0.001; t += T.NUKE_EVERY)
        EntFireByHandle(Talon.mainEnt, "RunScriptCode", "Talon.Nuke.Strike()", t, null, null)
}

::Talon.Nuke.Strike <- function()
{
    local T = Talon.Tuning
    if (Time() > until + 0.05) return                  // (a leftover queued strike after the window: nothing)
    strikes++
    local world = Entities.FindByClassname(null, "worldspawn")
    local n = 0, s = 0
    local p = null
    while ((p = Entities.FindByClassname(p, "player")) != null)
    {
        if (!p.IsValid() || NetProps.GetPropInt(p, "m_lifeState") != 0 || (p.GetTeam() != 2 && p.GetTeam() != 3)) continue
        if (IsSafe(p)) { s++; continue }
        // no filter saves them (the Fire Ward's restore sees a foreign filter state and leaves it)
        NetProps.SetPropEntity(p, "m_hDamageFilter", null)
        EntFireByHandle(p, "SetDamageFilter", "", 0.0, null, null)
        p.TakeDamage(T.NUKE_DAMAGE, 0, world)            // 0 = DMG_GENERIC (no hook of ours changes it)
        n++
    }
    hit += n
    Talon.Util.Log(format("Nuke: strike %d - %d hit outside, %d safe", strikes, n, s))
}
