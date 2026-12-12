// ============================================================
// talon/wyvern/moments.nut - the mapper's atmosphere particles the scripts place (2026-10-09 desert set)
//
//   talon_pass_gust     a wyvern / guardian sweeps low and fast over a human: sand whipped along its flight (+X = yaw)
//   talon_ledge_dust    a big roar / landing shakes sand off the cliff edges nearby (spawned ON the edge, falls)
//   talon_roar_blast    a guardian wakes: dust ring + grit off its tower top (Z up)
//   talon_smoulder      a burned-out fire patch smokes on for SMOULDER_SECONDS
//   talon_wash_water    the wing wash over the sea (wash.nut picks it)
//   talon_arena_embers  embers through Drake's arena from Talon.Drake.Start until he falls
// Visual only. "" for a name = that effect off. The ground comes from the ground grid (Wash.GroundUnder).
// ============================================================

::Talon.Moments <- { gustAt = {}, gustNext = {}, ledgeAt = -100.0, smoulders = [], embers = null }

::Talon.Moments.Reset <- function()
{
    gustAt = {}; gustNext = {}; ledgeAt = -100.0; smoulders = []
    embers = null
}

// A one-shot facing `yaw` (the effect is authored along local +X).
::Talon.Moments.Spawn <- function(name, p, yaw, life)
{
    if (name == "") return null
    local fx = SpawnEntityFromTable("info_particle_system", { origin = p, angles = format("0 %.1f 0", yaw), effect_name = name, start_active = 1 })
    if (fx != null) EntFireByHandle(fx, "Kill", "", life, null, null)
    return fx
}

// Every think of a flying creature (throttled here): a low fast pass over a human leaves a gust in its wake.
::Talon.Moments.PassGust <- function(key, p, yaw, speed)
{
    local T = Talon.Tuning
    if (T.PASS_GUST_PARTICLE == "" || speed < T.PASS_GUST_SPEED) return
    local now = Time()
    if ((key in gustNext) && now < gustNext[key]) return
    gustNext[key] <- now + 0.25                                        // looked at 4x a second
    if ((key in gustAt) && now - gustAt[key] < T.PASS_GUST_EVERY) return
    local g = Talon.Wash.GroundUnder(p)
    if (g == null || p.z - g > T.PASS_GUST_HEIGHT) return
    if (("waterZ" in Talon.Map) && Talon.Map.waterZ != null && g <= Talon.Map.waterZ) return     // sand, not sea
    foreach (h in Talon.Util.HumansAlive())
    {
        local o = h.GetOrigin()
        if (fabs(o.z - g) > 120.0 || Talon.Util.Dist2D(o, p) > T.PASS_GUST_NEAR) continue
        gustAt[key] <- now
        Spawn(T.PASS_GUST_PARTICLE, Vector(p.x, p.y, g + 8.0), yaw, 3.0)
        if (Talon.DEBUG) Talon.Util.Log(format("pass gust: %s %.0f over the ground at %.0f u/s", key, p.z - g, speed))
        return
    }
}

// Sand off the cliff edges around `c` (a roar, a landing): up to LEDGE_DUST_MAX edges within LEDGE_DUST_RADIUS, an
// edge = the ground drops LEDGE_DUST_DROP+ within one step outward. Spread over the directions; at most once per
// LEDGE_DUST_EVERY map-wide.
::Talon.Moments.LedgeDust <- function(c)
{
    local T = Talon.Tuning
    if (T.LEDGE_DUST_PARTICLE == "") return
    local now = Time()
    if (now - ledgeAt < T.LEDGE_DUST_EVERY) return
    ledgeAt = now
    local found = []
    local a0 = RandomFloat(0.0, 360.0)
    local step = 160.0
    for (local k = 0; k < 12 && found.len() < T.LEDGE_DUST_MAX; k++)
    {
        local dir = Talon.Util.YawVector(a0 + k * 30.0)
        local prev = null
        for (local r = step; r <= T.LEDGE_DUST_RADIUS; r += step)
        {
            local q = c + dir * r
            local g = Talon.Wash.GroundUnder(Vector(q.x, q.y, c.z + 1500.0))
            if (prev != null && (g == null || prev - g >= T.LEDGE_DUST_DROP))
            {
                local e = c + dir * (r - step * 0.5)                     // halfway: the lip
                found.append([Vector(e.x, e.y, prev), a0 + k * 30.0])
                k++                                                      // not the same edge twice in a row
                break
            }
            prev = g
            if (g == null) break
        }
    }
    foreach (f in found) Spawn(T.LEDGE_DUST_PARTICLE, f[0], f[1], 4.0)
    if (Talon.DEBUG) Talon.Util.Log(format("ledge dust: %d edge(s) around %s", found.len(), c.tostring()))
}

// A guardian wakes: the blast on its tower top (or under it with no top volume), plus its cliffs shedding sand.
::Talon.Moments.RoarBlast <- function(d)
{
    local T = Talon.Tuning
    local at = (d.topBoxes != null && d.topBoxes.len() > 0 && d.topCentre != null) ? d.topCentre : null
    if (at == null) { local g = Talon.Wash.GroundUnder(d.body.pos); if (g != null) at = Vector(d.body.pos.x, d.body.pos.y, g) }
    if (at == null) return
    Spawn(T.ROAR_BLAST_PARTICLE, at + Vector(0, 0, 4.0), 0.0, 4.0)
    LedgeDust(at)
}

// A fire patch burned out: smoke wisps there for SMOULDER_SECONDS (one per SMOULDER_SPACING; a strafe's row of
// patches smoulders in a few spots, not dozens).
::Talon.Moments.Smoulder <- function(p)
{
    local T = Talon.Tuning
    if (T.SMOULDER_PARTICLE == "") return
    local now = Time()
    local i = 0
    while (i < smoulders.len()) { if (now >= smoulders[i][1]) smoulders.remove(i); else i++ }
    foreach (s in smoulders) if (Talon.Util.Dist2D(s[0], p) < T.SMOULDER_SPACING) return
    if (smoulders.len() >= T.SMOULDER_MAX) return
    local fx = SpawnEntityFromTable("info_particle_system", { origin = p, effect_name = T.SMOULDER_PARTICLE, start_active = 1 })
    if (fx == null) return
    EntFireByHandle(fx, "Stop", "", T.SMOULDER_SECONDS, null, null)
    EntFireByHandle(fx, "Kill", "", T.SMOULDER_SECONDS + 6.0, null, null)          // the last wisps rise out
    smoulders.append([p, now + T.SMOULDER_SECONDS])
}

// Drake's arena: embers from Start until he falls (stopped, the last ones drift out, then removed).
::Talon.Moments.EmbersOn <- function(p)
{
    local T = Talon.Tuning
    if (T.ARENA_EMBERS_PARTICLE == "" || (embers != null && embers.IsValid())) return
    embers = SpawnEntityFromTable("info_particle_system", { origin = p, effect_name = T.ARENA_EMBERS_PARTICLE, start_active = 1 })
}
::Talon.Moments.EmbersOff <- function()
{
    if (embers == null || !embers.IsValid()) { embers = null; return }
    EntFireByHandle(embers, "Stop", "", 0.0, null, null)
    EntFireByHandle(embers, "Kill", "", 8.0, null, null)
    embers = null
}
