// ============================================================
// talon/core/ground.nut - the baked ground grid (pipeline/talon_ground.py -> maps/<map>_ground.nut)
//
// The highest surface below the flight ceiling in every cell x cell column, and how much it varies inside the cell.
// body.nut GroundBelow asks it first: a probe starting at or above a FLAT cell's top (span <= GROUND_FLAT) hits that
// cell's surface, which lies at most `span` under the stored top - no trace needed. Steep cells, cliff edges, probes
// from under an overhang / bridge, cells a dynamic prop touches and anything off the grid still trace.
// Traces down were most of the scripts' cost in game (condumps 2026-10-07). Rebaked after every recompile.
//
//   Talon.Ground.FlatTop(x, y)  -> the column's top (errs high by <= GROUND_FLAT), NO_GROUND, or null = trace
// ============================================================

::Talon.Ground <- { G = null, NO_GROUND = -1.0e9 }

::Talon.Ground.Load <- function(mapName)
{
    G = null
    // Same as Talon.Field.Load: the grid already in the root table belongs to this map (the VM restarts at every
    // map), keep it instead of recompiling the 220 KB file at every round start.
    if (("TalonGround" in getroottable()) && ("TalonGroundMap" in getroottable()) && ::TalonGroundMap == mapName)
    {
        G = TalonGround
        return
    }
    if ("TalonGround" in getroottable()) delete getroottable().TalonGround
    try { IncludeScript("talon_v2/maps/" + mapName + "_ground.nut") } catch (e) {}
    ::TalonGroundMap <- mapName
    if (!("TalonGround" in getroottable())) { Talon.Util.Log("no ground grid (maps/" + mapName + "_ground.nut) - traces only"); return }
    G = TalonGround
    Talon.Util.Log(format("ground grid: %d x %d cells of %.0f units", G.nx, G.ny, G.cell))
}

// The highest surface anywhere in the column's cell, steep or not (null = off the grid / a dynamic prop's cell: trace).
// For "the highest ground under this line" questions (brain.nut PathMaxGround): it errs high by up to the cell's span.
::Talon.Ground.CellTop <- function(x, y)
{
    if (G == null) return null
    local i = floor((x - G.ox) / G.cell).tointeger(), j = floor((y - G.oy) / G.cell).tointeger()
    if (i < 0 || j < 0 || i >= G.nx || j >= G.ny) return null
    local r = G.rows[j], k = 3 * i
    if (r[k + 2] == 126) return null       // span 90 (code 35 + 90 + 1): a dynamic prop's cell / partly no ground
    local a = r[k], b = r[k + 1]
    local h = (a - 35 - ((a > 92) ? 1 : 0)) * 91 + (b - 35 - ((b > 92) ? 1 : 0))
    return (h == 0) ? NO_GROUND : G.zbase + (h - 1) * G.zstep
}

::Talon.Ground.FlatTop <- function(x, y)
{
    if (G == null) return null
    local i = floor((x - G.ox) / G.cell).tointeger(), j = floor((y - G.oy) / G.cell).tointeger()
    if (i < 0 || j < 0 || i >= G.nx || j >= G.ny) return null
    local r = G.rows[j], k = 3 * i
    local c = r[k + 2]
    local span = c - 35 - ((c > 92) ? 1 : 0)
    if (span * G.sstep > Talon.Tuning.GROUND_FLAT) return null      // steep (or 90: always trace)
    local a = r[k], b = r[k + 1]
    local h = (a - 35 - ((a > 92) ? 1 : 0)) * 91 + (b - 35 - ((b > 92) ? 1 : 0))
    return (h == 0) ? NO_GROUND : G.zbase + (h - 1) * G.zstep
}
