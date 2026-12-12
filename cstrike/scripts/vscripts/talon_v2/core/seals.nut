// ============================================================
// talon/core/seals.nut - the guardians' seals (mapper 2026-10-08)
//
// The seals no longer unlock the final fight (a dead carrier with nobody to pick it up wiped the round). Instead:
//   - Drake: every seal carried into his arena when his fight starts weakens him. His health is tuned for all four;
//     each missing seal adds DRAKE_SEAL_HP_STEP (25%): none = 200% (drake.nut Start, CountInArena).
//   - Carrying a seal: SEAL_SPEED (85%) movement speed, and no fall damage (core/damage.nut).
// Map: each seal is a ZE item weapon named talon_seal_<n> (1..SEALS_TOTAL); its holder = the weapon's owner. Nothing
// to wire. Without seal weapons in the map: no slowdown, and Drake counts all of them missing.
// ============================================================

// The players slowed survive talon_main's re-run at a round restart (carried over from the old table), so Reset
// (Director.Init) still undoes them (critic 2026-10-10: a slow re-applied after round_end outlived the restart).
::Talon.Seals <- { holders = {}, slowed = ("Seals" in Talon) ? Talon.Seals.slowed : {}, nextTick = 0.0 }

// [ [seal weapon, holder], ... ] for every seal held by a living human
::Talon.Seals.Held <- function()
{
    local out = []
    // every seal weapon, by its name or by its button (a server strips the weapons' names - 2026-10-12)
    foreach (e in Talon.Items.ItemWeapons("seal"))
    {
        local o = Talon.Items.Owner(e)              // (the holder's weapon list: GetOwner() is not the holder in game)
        if (o == null || !o.IsValid() || !o.IsPlayer() || o.GetTeam() != 3 || NetProps.GetPropInt(o, "m_lifeState") != 0) continue
        out.append([e, o])
    }
    return out
}

::Talon.Seals.IsHolder <- function(p) { return p != null && p.IsValid() && (p.entindex() in holders) }

// Director tick (every SEAL_TICK s): holders slowed to SEAL_SPEED, ex-holders back. The speed is scaled, not set, so a
// speed change the map makes meanwhile survives.
::Talon.Seals.Tick <- function()
{
    local T = Talon.Tuning
    local now = Time()
    if (now < nextTick) return
    nextTick = now + T.SEAL_TICK
    local cur = {}
    foreach (x in Held()) cur[x[1].entindex()] <- x[1]
    holders = cur
    foreach (idx, p in cur)
        if (!(idx in slowed))
        {
            local v = NetProps.GetPropFloat(p, "m_flLaggedMovementValue")
            local set = v * T.SEAL_SPEED
            NetProps.SetPropFloat(p, "m_flLaggedMovementValue", set)
            slowed[idx] <- { p = p, set = set }
            if (Talon.DEBUG) Talon.Util.Log(format("seal: player %d carries one - speed x%.2f, no fall damage", idx, T.SEAL_SPEED))
        }
    local back = []
    foreach (idx, s in slowed) if (!(idx in cur)) back.append(idx)
    foreach (idx in back) { Unslow(slowed[idx]); delete slowed[idx] }
}

// Back to full speed - only if the value is still the one we set (a respawn / the map changed it meanwhile: then
// dividing would be a speed BOOST; leave theirs alone).
::Talon.Seals.Unslow <- function(s)
{
    local p = s.p
    if (p == null || !p.IsValid()) return
    local v = NetProps.GetPropFloat(p, "m_flLaggedMovementValue")
    if (fabs(v - s.set) < 0.0005) NetProps.SetPropFloat(p, "m_flLaggedMovementValue", v / Talon.Tuning.SEAL_SPEED)
}

// Round end / restart: everyone back to full speed.
::Talon.Seals.Reset <- function()
{
    foreach (idx, s in slowed) Unslow(s)
    slowed = {}
    holders = {}
    nextTick = 0.0
}

// Seals carried by living humans inside Drake's arena (radius, within SEAL_ARENA_DZ of its floor).
::Talon.Seals.CountInArena <- function()
{
    if (!("arena" in Talon.Map)) return 0
    local a = Talon.Map.arena
    local n = 0
    foreach (x in Held())
    {
        local o = x[1].GetOrigin()
        // (the arena's real shape when the map has drake_arena_bounds: drake.nut ArenaDist)
        local inside = ("ArenaDist" in Talon.Drake) ? Talon.Drake.ArenaDist(o) >= 0.0 : Talon.Util.Dist2D(o, a.pos) <= a.radius
        if (inside && fabs(o.z - a.pos.z) <= Talon.Tuning.SEAL_ARENA_DZ) n++
    }
    return n
}
