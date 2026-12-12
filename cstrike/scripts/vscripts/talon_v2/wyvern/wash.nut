// ============================================================
// talon/wyvern/wash.nut - wing wash (rotor wash): the mapper's ground ring under a low flyer (2026-10-08)
//
// Particles + screen shake only, no push (mapper 2026-10-07). One info_particle_system per creature, put on the ground
// (or the water surface) straight under it every WASH_EVERY s while it flies lower than its WASH_BELOW_* over that
// ground, stopped above it / on the ground / offscreen. talon_wash_wyvern / _dragon / _drake (rings ~200 / 350 / 500).
// The ground comes from the ground grid where it can (core/ground.nut), else one trace down.
// ============================================================

::Talon.Wash <- { fx = {} }       // creature key -> { ent, on, next }

::Talon.Wash.GroundUnder <- function(p)
{
    local g = null
    local top = (Talon.Tuning.GROUND_GRID && p.z <= Talon.Map.maxZ) ? Talon.Ground.FlatTop(p.x, p.y) : null
    if (top != null && p.z >= top) g = (top == Talon.Ground.NO_GROUND) ? null : top
    else
    {
        local f = Talon.Util.Trace(p, p - Vector(0, 0, 4000.0), null)
        if (f < 1.0) g = p.z - f * 4000.0
    }
    local w = ("waterZ" in Talon.Map) ? Talon.Map.waterZ : null
    if (w != null && p.z > w && (g == null || g < w)) g = w             // over water: the ring on the surface
    return g
}

// Every think of a flying creature: key (unique), its position, the particle name and its active height.
::Talon.Wash.Update <- function(key, p, name, below)
{
    if (name == "") return
    local now = Time()
    local w = (key in fx) ? fx[key] : null
    if (w != null && now < w.next) return
    if (w == null) { w = { ent = null, on = false, next = 0.0 }; fx[key] <- w }
    w.next = now + Talon.Tuning.WASH_EVERY
    local g = GroundUnder(p)
    if (g != null && p.z - g <= below)
    {
        local at = Vector(p.x, p.y, g + 4.0)
        // over the sea: spray instead of dust (WASH_PARTICLE_WATER); crossing the shore swaps the creature's ring
        local wz = ("waterZ" in Talon.Map) ? Talon.Map.waterZ : null
        // (g <= wz + 8: the fake water's surface is solid - the ground reads the surface itself, 2026-10-11)
        if (wz != null && g <= wz + 8.0 && Talon.Tuning.WASH_PARTICLE_WATER != "") name = Talon.Tuning.WASH_PARTICLE_WATER
        if (w.ent != null && w.ent.IsValid() && ("name" in w) && w.name != name)
        {
            EntFireByHandle(w.ent, "Stop", "", 0.0, null, null)
            EntFireByHandle(w.ent, "Kill", "", 2.0, null, null)      // the old ring fades out where it was
            w.ent = null
        }
        if (w.ent == null || !w.ent.IsValid())
        {
            w.ent = SpawnEntityFromTable("info_particle_system", { origin = at, effect_name = name, start_active = 0 })
            w.on = false
            w.name <- name
            if (w.ent == null) return
        }
        w.ent.SetAbsOrigin(at)
        if (!w.on) { EntFireByHandle(w.ent, "Start", "", 0.0, null, null); w.on = true }
    }
    else Off(key)
}

::Talon.Wash.Off <- function(key)
{
    if (!(key in fx)) return
    local w = fx[key]
    if (w.on && w.ent != null && w.ent.IsValid()) EntFireByHandle(w.ent, "Stop", "", 0.0, null, null)
    w.on = false
}
