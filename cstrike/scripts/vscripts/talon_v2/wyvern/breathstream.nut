// ============================================================
// talon/wyvern/breathstream.nut - breath damage that follows the visible flame (mapper 2026-10-07)
//
// The breath particle (perch.nut BreathParticle) is parented to the `mouth` attachment and fires along its +X. The damage
// is the same stream: a cone from the mouth along the attachment's facing, STREAM length long (the particle's reach:
// pipeline/talon_particles.py reads it from the .pcf into particle_reach.nut), STREAM_RADIUS_MOUTH wide at the lips
// growing to STREAM_RADIUS_TIP at the end (x the dragon's breathScale), cut short where it hits geometry (the particle
// collides too). A human inside the cone with a clear line from the mouth burns; a fire patch is left only where the
// stream touches the ground. Before this, strafes burned a circle on the ground under the wyvern (~400 below it)
// that the flame never reached.
//
// In game the attachment's own origin + angles are used every tick (the head's real pose in every clip). Without
// them (the mock: no animation) the rest pose: the snout WYVERN_SNOUT_PITCH / DRAGON_SNOUT_PITCH below the body's
// heading, plus the body's flight-path pitch.
// ============================================================

Talon.Wyvern.mouthAttach <- -2         // -2 not looked up yet, 0 none
Talon.Wyvern.streamHits <- 0           // breath ticks whose stream reached a human (mock stats)
Talon.Wyvern.streamTicks <- 0

Talon.Wyvern.IsDragonBreath <- function() { return ("Dragon" in Talon) && (this instanceof Talon.Dragon) }

// The stream's length for this creature: the particle's measured reach, else the tuning default.
// The measured reach of a particle system (particle_reach.nut, talon_particles.py), else `fallback`.
Talon.Wyvern.ParticleReach <- function(name, fallback)
{
    if (name != "" && ("TalonParticleReach" in getroottable()) && (name in ::TalonParticleReach)) return ::TalonParticleReach[name].reach
    return fallback
}
Talon.Wyvern.StreamLengthDefault <- function()
{
    return IsDragonBreath() ? Talon.Tuning.DRAGON_STREAM_LENGTH : Talon.Tuning.WYVERN_STREAM_LENGTH
}
// The playing jet's length: the long one when this breath chose it (perch.nut WantsLongBreath)
Talon.Wyvern.StreamLength <- function()
{
    return ParticleReach(BreathParticleName(breathLong), StreamLengthDefault())
}

// { m = mouth, dir = unit facing, len }. groundPose: the fallback pitch of a breath standing on the ground.
::Talon.streamModeLogged <- false
::Talon.streamStats <- {}
Talon.Wyvern.BreathStream <- function(groundPose = false)
{
    local T = Talon.Tuning
    local mdl = body.model
    if (mouthAttach == -2)
    {
        mouthAttach = ("LookupAttachment" in mdl) ? mdl.LookupAttachment("mouth") : 0
        if (!Talon.streamModeLogged)
        {
            ::Talon.streamModeLogged <- true
            Talon.Util.Log("breath stream: " + ((mouthAttach > 0 && ("GetAttachmentAngles" in mdl))
                ? "the mouth attachment's pose (the head's real angle in every clip)"
                : "REST-POSE FALLBACK (no mouth attachment angles) - the damage cone ignores the head's animation"))
        }
    }
    local m = null, dir = null
    if (mouthAttach > 0 && ("GetAttachmentAngles" in mdl))
    {
        m = mdl.GetAttachmentOrigin(mouthAttach)
        local a = mdl.GetAttachmentAngles(mouthAttach)          // QAngle: x pitch (down +), y yaw
        local p = a.x * 0.0174533, y = a.y * 0.0174533
        dir = Vector(cos(p) * cos(y), cos(p) * sin(y), -sin(p))
    }
    else
    {
        m = MouthPos()
        local rest = groundPose ? T.GROUND_SNOUT_PITCH : (IsDragonBreath() ? T.DRAGON_SNOUT_PITCH : T.WYVERN_SNOUT_PITCH)
        // the mock: the playing clip's measured mouth pose (pipeline/talon_breath_pose.py), as the game would see it
        if ("MOCK_BREATH_POSE" in getroottable())
        {
            local mp = ::MOCK_BREATH_POSE[IsDragonBreath() ? "unka" : "irval"]
            if (body.curClip in mp)
            {
                local c = mp[body.curClip]
                local pitch = c[0], up = c[1], fwd = c[2]
                // a timed act (ground / spire breath): the pose at the act's progress through the clip (11 samples)
                if (groundPose && c.len() > 5)
                {
                    local k = (Talon.Util.Clamp(ActFrac(Time()), 0.0, 1.0) * 10.0 + 0.5).tointeger()
                    pitch = c[3][k]; up = c[4][k]; fwd = c[5][k]
                }
                rest = pitch
                m = body.pos + Talon.Util.YawVector(body.yaw) * fwd + Vector(0, 0, up)
            }
        }
        local pd = (rest - body.gamma + body.noseVis) * 0.0174533
        local y = body.yaw * 0.0174533
        dir = Vector(cos(pd) * cos(y), cos(pd) * sin(y), -sin(pd))
    }
    return { m = m, dir = dir, len = StreamLength() }
}

// The strafe's fire pass aims the flame: the nose goes down (a visual pitch, body.nose*) until the flame meets the
// ground at height groundZ STRAFE_FLAME_LAND of its length out. The flame's current angle is the attachment's (live
// in game) - so the aim holds for any run height, clip and particle length. Called every FIRE_TICK while firing.
Talon.Wyvern.AimFlameAt <- function(groundZ)
{
    local T = Talon.Tuning
    local s = BreathStream()
    local cur = asin(Talon.Util.Clamp(-s.dir.z, -1.0, 1.0)) * 57.29578
    local h = s.m.z - groundZ
    local want = asin(Talon.Util.Clamp(h / (T.STRAFE_FLAME_LAND * s.len), -1.0, 1.0)) * 57.29578
    body.noseDown = Talon.Util.Clamp(body.noseDown + (want - cur) * 0.5, 0.0, T.STRAFE_NOSE_MAX)
}

// One breath tick (every FIRE_TICK): burn humans in the stream, leave a patch where it touches the ground.
// lenScale: a growing fire front (ground breath). Returns the point the stream hit, or null (it ended in the air).
Talon.Wyvern.StreamBurn <- function(key, cap, dps, lenScale = 1.0, groundPose = false)
{
    local T = Talon.Tuning
    local U = Talon.Util
    local s = BreathStream(groundPose)
    local L = s.len * lenScale
    if (L < 1.0) return null
    local f = U.Trace(s.m, s.m + s.dir * L, hitbox)
    local reach = L * f
    local r0 = T.STREAM_RADIUS_MOUTH * breathScale, r1 = T.STREAM_RADIUS_TIP * breathScale
    streamTicks++
    local any = false
    foreach (h in U.HumansAlive())
    {
        local o = h.GetOrigin()
        local inside = null
        foreach (zoff in [8.0, 36.0, 64.0])                    // feet, waist, head
        {
            local c = o + Vector(0, 0, zoff)
            local v = c - s.m
            local t = v.x * s.dir.x + v.y * s.dir.y + v.z * s.dir.z
            if (t < 0.0 || t > reach) continue
            local q = s.m + s.dir * t
            local r = r0 + (r1 - r0) * (t / s.len) + 16.0        // + the player's half width
            if ((c - q).Length() <= r) { inside = c; break }
        }
        if (inside == null) continue
        if (U.Trace(s.m, inside, hitbox) < 0.999) continue        // the flame does not pass through walls
        local d = Talon.Fire.Charge(key, h, dps * T.FIRE_TICK, cap)
        if (d <= 0.0) continue
        h.TakeDamage(d, 8, body.model)    // DMG_BURN
        Talon.Fire.Ignite(h)
        Talon.Pack.NoteHit(h, body.model)
        any = true
    }
    if (any) streamHits++
    // per attack state: [breath ticks, ticks that burned someone, ticks the flame reached the ground] (tuning stats)
    if (!(state in Talon.streamStats)) Talon.streamStats[state] <- [0, 0, 0]
    local st = Talon.streamStats[state]
    st[0]++; if (any) st[1]++; if (f < 1.0) st[2]++
    if ("MOCK_BREATH_POSE" in getroottable())       // the mock only (an extra trace): mouth height over the ground + pitch
    {
        if (st.len() < 6) st.extend([0.0, 0.0, 0.0])
        st[3] += s.m.z - Talon.Fire.GroundZ(s.m); st[4] += asin(-s.dir.z) * 57.29578; st[5] += 1.0
    }
    if (f >= 1.0) return null
    local e = s.m + s.dir * reach
    // a patch only on ground the stream reached (pointing down at what it hit; not on a wall it splashed against)
    if (s.dir.z < -0.15 && (lastPatch == null || U.Dist2D(e, lastPatch) >= T.PATCH_SPACING))
    {
        Talon.Fire.SpawnPatch(e, T.PATCH_LIFE, key, cap)
        lastPatch = e
    }
    return e
}
