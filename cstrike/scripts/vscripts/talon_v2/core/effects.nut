// ============================================================
// talon/core/effects.nut - the mapper's extra particles (2026-10-12, built in talon_pfx.pcf after the suggestions)
//
//   talon_laser_trail       follows the tip of Drake's laser along the floor (arena + last stand)      Follow / End
//   talon_drake_enraged     on Drake in phase 3                                                       Attach / Detach
//   talon_guardian_flee     on a defeated guardian until it is gone                                   Attach / Detach
//   talon_seal_carrier      on every seal carrier while they hold it                                  Attach / Detach
//   talon_hold_open         a burst at a hold's rock as it opens                                      one-shot
//   talon_sand_trickle      now and then off a cliff edge near the humans (a loop: run, then stopped) Timed
//   talon_sea_spray         now and then at the shore under a cliff near the humans                   Timed
//   talon_last_stand_shock  as Drake's blades go in after his last pass                               one-shot
//   talon_last_stand_plume  at the lip he drops over                                                  one-shot
//   talon_dust_devil        now and then on the displacements near the humans (baked spots)          Timed / Dispatch
// Every name is a tuning (FX_*): "" switches that effect off. All of them are looks only - nothing plays on them.
// ============================================================

::Talon.Effects <- { live = {}, trickleAt = 0.0, sprayAt = 0.0, sealAt = 0.0, dustAt = 0.0, dustSpots = null, dustLive = [] }

// A particle stopped, then removed once its last particles have faded
::Talon.Effects.Retire <- function(e, fade = 3.0)
{
    if (e == null || !e.IsValid()) return
    EntFireByHandle(e, "Stop", "", 0.0, null, null)
    EntFireByHandle(e, "Kill", "", fade, null, null)
}

// A looping particle at p for `life` s, then stopped and removed
::Talon.Effects.Timed <- function(name, p, yaw, life, fade = 3.0)
{
    if (name == "") return null
    local e = SpawnEntityFromTable("info_particle_system", { origin = p, angles = format("0 %.1f 0", yaw), effect_name = name, start_active = 1 })
    if (e == null) return null
    EntFireByHandle(e, "Stop", "", life, null, null)
    EntFireByHandle(e, "Kill", "", life + fade, null, null)
    return e
}

// One particle per key riding an entity (parented); a second Attach on the same key and target is a no-op
::Talon.Effects.Attach <- function(key, name, to, offset = null)
{
    if (name == "" || to == null || !to.IsValid()) return
    if (key in live)
    {
        local r = live[key]
        if (r.to == to && r.ent != null && r.ent.IsValid()) return
        Retire(r.ent)
    }
    local p = to.GetOrigin() + ((offset != null) ? offset : Vector(0, 0, 0))
    local e = SpawnEntityFromTable("info_particle_system", { origin = p, effect_name = name, start_active = 1 })
    if (e == null) return
    EntFireByHandle(e, "SetParent", "!activator", 0.0, to, null)
    live[key] <- { ent = e, to = to }
}

::Talon.Effects.Detach <- function(key, fade = 3.0)
{
    if (!(key in live)) return
    Retire(live[key].ent, fade)
    delete live[key]
}

// One particle per key placed at p each call (created on the first); End stops it
::Talon.Effects.Follow <- function(key, name, p)
{
    if (name == "") return
    if (!(key in live) || live[key].ent == null || !live[key].ent.IsValid())
    {
        local e = SpawnEntityFromTable("info_particle_system", { origin = p, effect_name = name, start_active = 1 })
        if (e == null) return
        live[key] <- { ent = e, to = null }
        return
    }
    live[key].ent.SetAbsOrigin(p)
}

::Talon.Effects.End <- function(key, fade = 1.5) { Detach(key, fade) }

// ---------- every Director tick ----------

::Talon.Effects.Tick <- function(now)
{
    local T = Talon.Tuning
    if (Talon.Director.roundOver) return
    // the seal carriers (core/seals.nut Held)
    if (T.FX_SEAL_CARRIER != "" && now >= sealAt)
    {
        sealAt = now + 0.5
        local held = {}
        foreach (x in Talon.Seals.Held()) held[x[1].entindex()] <- x[1]
        foreach (idx, p in held) Attach("seal" + idx, T.FX_SEAL_CARRIER, p, Vector(0, 0, 36))
        local gone = []
        foreach (k, r in live) if (k.find("seal") == 0 && !(k.slice(4).tointeger() in held)) gone.append(k)
        foreach (k in gone) Detach(k)
    }
    if (!Talon.Pacing.released) return
    local hs = Talon.Util.HumansAlive()
    if (hs.len() == 0) return
    if (T.FX_SAND_TRICKLE != "" && now >= trickleAt)
    {
        trickleAt = now + RandomFloat(T.FX_TRICKLE_EVERY * 0.6, T.FX_TRICKLE_EVERY * 1.4)
        local e = CliffLip(hs[RandomInt(0, hs.len() - 1)].GetOrigin(), T.FX_AMBIENT_RADIUS)
        if (e != null) Timed(T.FX_SAND_TRICKLE, e[0], e[1], T.FX_TRICKLE_LIFE)
    }
    if (T.FX_DUST_DEVIL != "" && now >= dustAt)
    {
        dustAt = now + RandomFloat(T.FX_DUST_EVERY * 0.6, T.FX_DUST_EVERY * 1.4)
        DustDevil(hs[RandomInt(0, hs.len() - 1)], now)
    }
    if (T.FX_SEA_SPRAY != "" && now >= sprayAt && ("waterZ" in Talon.Map) && Talon.Map.waterZ != null)
    {
        sprayAt = now + RandomFloat(T.FX_SPRAY_EVERY * 0.6, T.FX_SPRAY_EVERY * 1.4)
        local s = Shore(hs[RandomInt(0, hs.len() - 1)].GetOrigin(), T.FX_AMBIENT_RADIUS * 2.0)
        if (s != null) Timed(T.FX_SEA_SPRAY, s[0], s[1], T.FX_SPRAY_LIFE)
    }
}

// A dust devil for human h (mapper 2026-10-12): a baked spot on the displacements (maps/*.nut `dust`, the prep's) -
// FX_DUST_MIN..MAX away, in front of them, about their height, in sight - picked at random; at most FX_DUST_LIVE at once
::Talon.Effects.DustDevil <- function(h, now)
{
    local T = Talon.Tuning
    if (dustSpots == null)
    {
        dustSpots = []
        if ("dust" in Talon.Map)
        {
            local n = split(Talon.Map.dust, " ")
            for (local i = 0; i + 2 < n.len(); i += 3) dustSpots.append(Vector(n[i].tofloat(), n[i + 1].tofloat(), n[i + 2].tofloat()))
        }
    }
    if (dustSpots.len() == 0) return
    while (dustLive.len() > 0 && dustLive[0] <= now) dustLive.remove(0)
    if (dustLive.len() >= T.FX_DUST_LIVE) return
    local eye = h.EyePosition()
    local f = h.EyeAngles().Forward()
    local flat = Vector(f.x, f.y, 0.0)
    if (flat.Length() < 0.1) return
    flat = flat * (1.0 / flat.Length())
    local fits = []
    foreach (p in dustSpots)
    {
        local d = Vector(p.x - eye.x, p.y - eye.y, 0.0)
        local L = d.Length()
        if (L < T.FX_DUST_MIN || L > T.FX_DUST_MAX || fabs(p.z - h.GetOrigin().z) > T.FX_DUST_HEIGHT) continue
        if (d.Dot(flat) / L < T.FX_DUST_VIEW) continue
        fits.append(p)
    }
    // a few tries for one in sight (a trace each)
    for (local k = 0; k < 4 && fits.len() > 0; k++)
    {
        local i = RandomInt(0, fits.len() - 1)
        local p = fits[i]
        fits.remove(i)
        if (Talon.Util.Trace(eye, p + Vector(0, 0, 96), h) < 0.98) continue
        local yaw = RandomFloat(0.0, 360.0)
        if (T.FX_DUST_ONESHOT && ("DispatchParticleEffect" in getroottable()))
            DispatchParticleEffect(T.FX_DUST_DEVIL, p, Vector(0, yaw, 0))
        else
            Timed(T.FX_DUST_DEVIL, p, yaw, T.FX_DUST_LIFE)
        dustLive.append(now + T.FX_DUST_LIFE)
        dustLive.sort()
        if (Talon.DEBUG) Talon.Util.Log(format("fx: dust devil at %s (for player %d)", p.tostring(), h.entindex()))
        return
    }
}

// A cliff lip within r of c (walking out from c: the first spot where the ground drops FX_LIP_DROP+): [pos, yaw out]
::Talon.Effects.CliffLip <- function(c, r)
{
    local T = Talon.Tuning
    local a0 = RandomFloat(0.0, 360.0)
    for (local k = 0; k < 8; k++)
    {
        local yaw = a0 + k * 45.0
        local dir = Talon.Util.YawVector(yaw)
        local prev = null
        for (local d = 160.0; d <= r; d += 160.0)
        {
            local q = c + dir * d
            local g = Talon.Wash.GroundUnder(Vector(q.x, q.y, c.z + 1500.0))
            if (prev != null && (g == null || prev - g >= T.FX_LIP_DROP))
            {
                local e = c + dir * (d - 80.0)
                return [Vector(e.x, e.y, prev), yaw]
            }
            prev = g
            if (g == null) break
        }
    }
    return null
}

// The shore under a cliff within r of c: the first sea point (ground at the water line) right after high ground
// (FX_LIP_DROP+ above the water): [pos on the water, yaw toward the land]
::Talon.Effects.Shore <- function(c, r)
{
    local T = Talon.Tuning
    local wz = Talon.Map.waterZ
    local a0 = RandomFloat(0.0, 360.0)
    for (local k = 0; k < 8; k++)
    {
        local yaw = a0 + k * 45.0
        local dir = Talon.Util.YawVector(yaw)
        local prevHigh = false
        for (local d = 200.0; d <= r; d += 200.0)
        {
            local q = c + dir * d
            local g = Talon.Wash.GroundUnder(Vector(q.x, q.y, ((c.z > wz) ? c.z : wz) + 1500.0))
            if (g == null) break
            if (g <= wz + 8.0)
            {
                if (prevHigh) return [Vector(q.x, q.y, wz), yaw + 180.0]
                break
            }
            prevHigh = g >= wz + T.FX_LIP_DROP
        }
    }
    return null
}
