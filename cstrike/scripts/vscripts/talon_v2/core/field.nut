// ============================================================
// talon/core/field.nut - the baked clearance field (pipeline/talon_field.py -> maps/<map>_field.nut)
//
// How far a point is from the nearest solid (brushes, terrain, prop boxes; the water surface counts as ground),
// sampled every `cell` units over the map table's flight volume and stored conservatively (it never promises more
// room than there is; it reads ~100-150 units under the truth). Rebaked after every recompile.
//
//   Talon.Field.Clearance(p)  -> units of room at p (trilinear between samples; 0 inside solid), or null without a field
//   Talon.Field.Open(p)       -> unit Vector toward more room (the field's gradient), or null
// Without a field file (a map not baked yet) both return null and callers keep using traces.
// ============================================================

::Talon.Field <- { F = null }

::Talon.Field.Load <- function(mapName)
{
    F = null
    // talon_main.nut runs again at every round start. The VScript VM restarts at every map, so a field already in the
    // root table was baked for this map: keep it instead of recompiling the 1.3 MB file each round (NiDE log audit
    // 13/12/2026: one 40-48 ms "main" SCRIPT PERF WARNING per round on ze_wyrmspire_a3).
    if (("TalonField" in getroottable()) && ("TalonFieldMap" in getroottable()) && ::TalonFieldMap == mapName)
    {
        F = TalonField
        return
    }
    if ("TalonField" in getroottable()) delete getroottable().TalonField
    try { IncludeScript("talon_v2/maps/" + mapName + "_field.nut") } catch (e) {}
    ::TalonFieldMap <- mapName
    if (!("TalonField" in getroottable())) { Talon.Util.Log("no clearance field (maps/" + mapName + "_field.nut) - traces only"); return }
    F = TalonField
    Talon.Util.Log(format("clearance field: %d x %d x %d samples every %.0f units", F.nx, F.ny, F.nz, F.cell))
}

// one stored sample (grid indices clamped), in units
::Talon.Field.At <- function(i, j, k)
{
    local c = F.layers[k][j * F.nx + i]
    return (c - 35 - ((c > 92) ? 1 : 0)) * F.step
}

::Talon.Field.Clearance <- function(p)
{
    if (F == null) return null
    local fx = (p.x - F.ox) / F.cell, fy = (p.y - F.oy) / F.cell, fz = (p.z - F.oz) / F.cell
    local i = floor(fx).tointeger(), j = floor(fy).tointeger(), k = floor(fz).tointeger()
    if (i < 0) i = 0; if (i > F.nx - 2) i = F.nx - 2
    if (j < 0) j = 0; if (j > F.ny - 2) j = F.ny - 2
    if (k < 0) k = 0; if (k > F.nz - 2) k = F.nz - 2
    local tx = Talon.Util.Clamp(fx - i, 0.0, 1.0), ty = Talon.Util.Clamp(fy - j, 0.0, 1.0), tz = Talon.Util.Clamp(fz - k, 0.0, 1.0)
    local c00 = At(i, j, k) * (1.0 - tx) + At(i + 1, j, k) * tx
    local c10 = At(i, j + 1, k) * (1.0 - tx) + At(i + 1, j + 1, k) * tx
    local c01 = At(i, j, k + 1) * (1.0 - tx) + At(i + 1, j, k + 1) * tx
    local c11 = At(i, j + 1, k + 1) * (1.0 - tx) + At(i + 1, j + 1, k + 1) * tx
    return (c00 * (1.0 - ty) + c10 * ty) * (1.0 - tz) + (c01 * (1.0 - ty) + c11 * ty) * tz
}

::Talon.Field.Open <- function(p)
{
    if (F == null) return null
    local h = F.cell
    local g = Vector(Clearance(p + Vector(h, 0, 0)) - Clearance(p - Vector(h, 0, 0)),
                     Clearance(p + Vector(0, h, 0)) - Clearance(p - Vector(0, h, 0)),
                     Clearance(p + Vector(0, 0, h)) - Clearance(p - Vector(0, 0, h)))
    local l = g.Length()
    return (l > 0.001) ? g * (1.0 / l) : null
}
