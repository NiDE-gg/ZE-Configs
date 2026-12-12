// ============================================================
// talon/wyvern/airattacks.nut - HOVER (breath from a hover) and STOOP (steep dive strike)
//
// Adds methods to Talon.Wyvern (included after brain.nut, before any wyvern exists).
//
// HOVER  (`airPhase`: approach -> settle -> breathe):
//   fly to a standoff point (HOVER_DIST out from the target, HOVER_HEIGHT up, line of sight),
//   brake into a hover on fly_up (flaps in place: its climb was removed at export - the
//   mapper's idea), face the target, roar, HOVER_WINDUP s, then sweep the breath across the
//   target for HOVER_BREATH_SECONDS: fire from the mouth, burning line on the ground.
//   The body is kinematic while hovering (the flight model can't stop in the air).
// STOOP  (`airPhase`: fold -> stoop -> pullup):
//   from high above (STOOP_MIN_HEIGHT), fold the wings (dive_forward), dive steeply at the
//   target's predicted spot, claw strike as it passes (knockback), then pull up.
// Both need line of sight; losing it aborts. Flinch / drive-off interrupt both.
// ============================================================

Talon.Wyvern.airPhase <- ""
Talon.Wyvern.airStart <- 0.0
Talon.Wyvern.hoverPt <- null
Talon.Wyvern.hoverVel <- null
Talon.Wyvern.sweepA <- null
Talon.Wyvern.sweepB <- null
Talon.Wyvern.stoopStruck <- false
Talon.Wyvern.stoopMin <- 1.0e9

// A dive along the straight line a -> b stays DIVE_PATH_CLEAR above the ground (the body lags the
// line by a little on the way down), ignoring the last `skipEnd` units (the target's own ground).
Talon.Wyvern.DivePathClear <- function(a, b, margin, skipEnd)
{
    local len = Talon.Util.Dist2D(a, b)
    if (len <= skipEnd) return true
    local n = 10
    for (local i = 1; i <= n; i++)
    {
        local f = (len - skipEnd) * i / (n * len)
        local p = a + (b - a) * f
        local g = body.GroundBelow(Vector(p.x, p.y, p.z + 600.0))
        if (g != null && p.z - g < margin) return false
    }
    return true
}

// Highest ground (or water) under a turning circle around p: a flyer can only get down to p if
// this is a free-flight clearance below it.
Talon.Wyvern.AirspaceTop <- function(p, radius)
{
    local top = -1.0e9
    for (local k = 0; k <= 8; k++)
    {
        local q = (k == 8) ? p : p + Talon.Util.YawVector(k * 45.0) * radius
        local g = body.GroundBelow(Vector(q.x, q.y, Talon.Map.maxZ))
        if (g != null && g > top) top = g
    }
    return top
}

// A stoop pulls out PAST its prey: the ground beyond it along the dive heading must stay low for
// the length of the pull-out (no stooping at someone standing in front of a cliff).
Talon.Wyvern.StoopRunwayClear <- function(tp)
{
    local T = Talon.Tuning
    local yaw = Talon.Util.YawTo(body.pos, tp)
    foreach (off in [0.0, 25.0, -25.0])         // a fan: the dive curves a little (lead, turning prey)
        if (PathMaxGround(tp, tp + Talon.Util.YawVector(yaw + off) * T.STOOP_RUNWAY) >= tp.z + T.STOOP_RUNWAY_RISE) return false
    return true
}

// ---------- HOVER ----------

Talon.Wyvern.BeginHover <- function(t)
{
    local T = Talon.Tuning
    local U = Talon.Util
    local tp = t.GetOrigin()
    local baseYaw = U.YawTo(tp, body.pos)          // standoff on the side the wyvern comes from
    foreach (off in [0.0, 45.0, -45.0, 90.0, -90.0, 135.0, -135.0])
    {
        local d = U.YawVector(baseYaw + off)
        local hp = tp + d * T.HOVER_DIST + Vector(0, 0, T.HOVER_HEIGHT)
        if (!InsideBy(hp, T.HOVER_FIT_MARGIN)) continue
        // airspace: a flyer can only get down to the point if the ground around it (a turning circle)
        // is low enough - else hover higher (within HOVER_MAX_HEIGHT of the target) or not here
        local need = AirspaceTop(hp, T.HOVER_AIRSPACE) + T.TERRAIN_CLEARANCE + 60.0
        if (need > hp.z) hp = Vector(hp.x, hp.y, need)
        if (hp.z - tp.z > T.HOVER_MAX_HEIGHT) continue
        if (hp.z > Talon.Map.maxZ) continue
        local gz = body.GroundBelow(hp + Vector(0, 0, 400))
        if (gz != null && hp.z - gz < T.HOVER_MIN_CLEAR) continue                 // not in / just over a hillside
        if (!DivePathClear(hp, tp + Vector(0, 0, 60), 120.0, 300.0)) continue     // breath reaches the target over open air
        if (Talon.Util.Trace(hp, tp + Vector(0, 0, 48), hitbox) < 1.0) continue      // must see the target from there
        hoverPt = hp
        target = t
        airPhase = "approach"
        airStart = Time()
        strafeUntil = Time() + T.HOVER_TIMEOUT
        descending = false
        orbitUntil = 0.0
        orbitTopZ = 0.0
        body.SetGoal(hoverPt)
        body.urgency = T.LINEUP_URGENCY
        body.speedHold = true
        body.wander = false
        Talon.Sound.On("roar", body.model, voicePitch)
        SetState(Talon.WyvernState.HOVER)
        return true
    }
    return false
}

Talon.Wyvern.EndHoverBody <- function(now)
{
    // back to flight: flapping out of the hover
    local T = Talon.Tuning
    body.kinematic = false
    body.speed = T.MIN_SPEED * body.SpeedScale() * 1.2
    body.gamma = T.CLIMB_CLIP_ANGLE
    body.flapping = true
    body.beatPhase = T.BEAT_TOP
    body.beatsThisBurst = 0
    body.curClip = ""
}

Talon.Wyvern.UpdateHover <- function(now, dt)
{
    local T = Talon.Tuning
    local U = Talon.Util
    local alive = target != null && target.IsValid() && NetProps.GetPropInt(target, "m_lifeState") == 0 && target.GetTeam() == 3
    if (airPhase == "approach")
    {
        if (!alive || now >= strafeUntil) { StartRecover(now); return }
        if (DescendFirst(hoverPt)) return          // far above it: circle down first (approaches only dive gently)
        if ((hoverPt - body.pos).Length() < T.HOVER_ENTER_DIST)
        {
            // brake into the hover: keep the flight velocity and let it decay
            airPhase = "settle"
            airStart = now
            local cg = cos(body.gamma * 0.0174533)
            hoverVel = U.YawVector(body.yaw) * (body.speed * cg) + Vector(0, 0, body.speed * sin(body.gamma * 0.0174533))
            body.kinematic = true
            body.ForceClip(body.profile.hover, body.beatPhase)
            SetWings(true)
        }
        return
    }
    // ---- kinematic hover: decelerate, spring toward the hover point, bob with the wingbeat ----
    hoverVel = hoverVel * exp(-T.HOVER_BRAKE * dt) + (hoverPt - body.pos) * (T.HOVER_SPRING * dt)
    local p = body.pos + hoverVel * dt
    local bob = sin(6.28318 * (now - airStart) / T.BEAT_SECONDS) * T.HOVER_BOB
    local aim = (airPhase == "breathe") ? SweepPoint(now) : (alive ? target.GetOrigin() : p)
    local yaw = body.yaw + U.Clamp(U.AngleDiff(body.yaw, U.YawTo(p, aim)), -T.HOVER_TURN_RATE * dt, T.HOVER_TURN_RATE * dt)
    body.pos = p
    body.yaw = yaw
    SetWings(true)
    body.model.SetAbsOrigin(p + Vector(0, 0, bob))
    body.model.SetAbsAngles(QAngle(0, yaw, 0))
    if (airPhase == "settle")
    {
        if (!alive) { LeaveHover(now); return }
        if (now - airStart >= T.HOVER_WINDUP && hoverVel.Length() < T.HOVER_STILL_SPEED)
        {
            // sweep line across the target, perpendicular to the line of fire
            local tp = target.GetOrigin()
            local side = U.YawVector(U.YawTo(p, tp) + 90.0)
            sweepA = tp - side * T.HOVER_SWEEP
            sweepB = tp + side * T.HOVER_SWEEP
            airPhase = "breathe"
            airStart = now
            lastPatch = null
            if (Talon.DEBUG) Talon.Util.Log("wyv" + id + ": hover breath")
        }
        return
    }
    if (airPhase == "breathe")
    {
        if (now - airStart >= T.HOVER_BREATH_SECONDS) { LeaveHover(now); return }
        SetBreath(true)
        local mouth = MouthPos()
        if (now < nextBurn) return
        nextBurn = now + T.FIRE_TICK
        StreamBurn(BreathKey(), BreathCap(), T.BREATH_DPS * dmgScale)      // the visible flame (breathstream.nut)
    }
}

Talon.Wyvern.SweepPoint <- function(now)
{
    local f = Talon.Util.Clamp((now - airStart) / Talon.Tuning.HOVER_BREATH_SECONDS, 0.0, 1.0)
    f = f * f * (3.0 - 2.0 * f)
    return sweepA + (sweepB - sweepA) * f
}

Talon.Wyvern.LeaveHover <- function(now)
{
    SetBreath(false)
    EndHoverBody(now)
    StartRecover(now)
}

// ---------- STOOP ----------

Talon.Wyvern.BeginStoop <- function(t)
{
    local T = Talon.Tuning
    local U = Talon.Util
    local tp = t.GetOrigin()
    local above = body.pos.z - tp.z
    local dist = U.Dist2D(body.pos, tp)
    if (above < T.STOOP_MIN_HEIGHT || dist < T.STOOP_MIN_DIST || dist > T.STOOP_MAX_DIST) return false
    if (Talon.Util.Trace(body.pos + Vector(0, 0, 60), tp + Vector(0, 0, 48), hitbox) < 1.0) return false
    target = t
    stoopMin = 1.0e9
    airPhase = "align"          // turn toward the prey at height first; fold once it is ahead
    airStart = Time()
    stoopStruck = false
    lastTargetPos = null
    targetVel = null
    losLostSince = 0.0
    orbitUntil = 0.0
    orbitTopZ = 0.0
    body.speedHold = false
    body.wander = false
    body.SetGoal(Vector(tp.x, tp.y, body.pos.z))
    Talon.Sound.On("roar", body.model, voicePitch)
    SetState(Talon.WyvernState.STOOP)
    return true
}

Talon.Wyvern.UpdateStoop <- function(now)
{
    local T = Talon.Tuning
    local U = Talon.Util
    if (airPhase == "pullup")
    {
        if (now - airStart >= T.STOOP_PULLUP_SECONDS) StartRecover(now)
        return
    }
    local alive = target != null && target.IsValid() && NetProps.GetPropInt(target, "m_lifeState") == 0 && target.GetTeam() == 3
    if (!alive || now - airStart > T.STOOP_TIMEOUT) { PullUp(now); return }
    local tp = target.GetOrigin()
    if (airPhase == "align")
    {
        // circle round until the prey is ahead (and still far enough below); too high for the room
        // there is (a dive steeper than STOOP_COMMIT_ANGLE would pass over it): spiral down first
        local drop = body.pos.z - tp.z - T.STOOP_PASS_HEIGHT
        local steep = atan2(drop, U.Dist2D(body.pos, tp) + 1.0) * 57.29578 > T.STOOP_COMMIT_ANGLE
        local lowest = tp.z + T.STOOP_MIN_HEIGHT * 0.9
        body.SetGoal(Vector(tp.x, tp.y, steep ? ((body.pos.z - 800.0 > lowest) ? body.pos.z - 800.0 : lowest) : body.pos.z))
        if (body.pos.z - tp.z < T.STOOP_MIN_HEIGHT * 0.6) { PullUp(now); return }
        if (!steep && fabs(U.AngleDiff(body.yaw, U.YawTo(body.pos, tp))) <= T.STOOP_MAX_ANGLE_OFF)
        {
            // committing to the dive: recheck the pull-out runway on the bearing it will actually dive
            if (!StoopRunwayClear(tp)) { PullUp(now); return }
            airPhase = "fold"
            airStart = now
            body.PlayClip(body.profile.stoopFold, T.STOOP_FOLD_SECONDS)       // folding the wings into the dive
        }
        return
    }
    // lead the target (same as the grab dive)
    local dt = FrameTime()
    if (lastTargetPos != null && dt > 0.0)
    {
        local v = (tp - lastTargetPos) * (1.0 / dt)
        targetVel = (targetVel == null) ? v : targetVel + (v - targetVel) * 0.2
    }
    lastTargetPos = tp
    local tti = U.Clamp(U.Dist2D(body.pos, tp) / (body.speed > 1.0 ? body.speed : 1.0), 0.0, 1.5)
    local lead = (targetVel != null) ? Vector(targetVel.x, targetVel.y, 0.0) * tti : Vector(0, 0, 0)
    body.SetGoal(tp + lead + Vector(0, 0, T.STOOP_PASS_HEIGHT + T.CARRY_HANG))
    body.urgency = 1.0
    body.agility = T.GRAB_DIVE_AGILITY
    body.maxDive = T.STOOP_MAX_DIVE
    body.avoid = false
    body.softWalls = false
    body.floorZ = tp.z + T.STOOP_PASS_HEIGHT
    if (airPhase == "fold" && now - airStart >= T.STOOP_FOLD_SECONDS) airPhase = "stoop"
    // no stooping through geometry: lose sight for a moment = pull up
    if (Talon.Util.Trace(body.pos + Vector(0, 0, 60), tp + Vector(0, 0, 48), hitbox) < 1.0)
    {
        if (losLostSince == 0.0) losLostSince = now
        if (now - losLostSince > T.GRAB_LOS_GRACE) { PullUp(now); return }
    }
    else losLostSince = 0.0
    // the strike: claws pass close
    local claws = body.pos - Vector(0, 0, T.CARRY_HANG)
    if (!stoopStruck && U.Dist2D(claws, tp) < T.STOOP_HIT_RADIUS && fabs(claws.z - tp.z) < T.STOOP_HIT_VERTICAL)
    {
        stoopStruck = true
        foreach (h in U.HumansAlive())
        {
            local o = h.GetOrigin()
            if (U.Dist2D(o, claws) > T.STOOP_HIT_RADIUS || fabs(o.z - claws.z) > T.STOOP_HIT_VERTICAL) continue
            if (Talon.Util.Trace(claws + Vector(0, 0, 30), o + Vector(0, 0, 40), hitbox) < 1.0) continue
            h.TakeDamage(T.STOOP_DAMAGE * dmgScale, 128, body.model)
            Talon.Pack.NoteHit(h, body.model)
            h.SetAbsVelocity(U.YawVector(body.yaw) * T.STOOP_KNOCK + Vector(0, 0, T.STOOP_KNOCK * 0.4))
        }
        Talon.Sound.On("roar", body.model, voicePitch, 0.9)
        if (Talon.DEBUG) Talon.Util.Log("wyv" + id + ": stoop strike")
        PullUp(now)
        return
    }
    // the prey slipped well off the nose: no turning in a dive - pull up
    if (airPhase == "stoop" && fabs(U.AngleDiff(body.yaw, U.YawTo(body.pos, tp))) > T.STOOP_ABORT_ANGLE_OFF
        && U.Dist2D(claws, tp) > T.STOOP_HIT_RADIUS * 3.0)        // (right over it the bearing swings - not a miss)
    {
        PullUp(now)
        return
    }
    // bottomed out on the floor without reaching it: no chasing it round at ground level
    if (!stoopStruck && body.pos.z < body.MinZ() + 60.0 && U.Dist2D(claws, tp) > T.STOOP_HIT_RADIUS * T.STOOP_CHASE_RADII)
    {
        PullUp(now)
        return
    }
    // passed it: it got close, and the distance is growing again
    local d3 = (claws - tp).Length()
    if (d3 < stoopMin) stoopMin = d3
    if (stoopMin < T.STOOP_PASSED_NEAR && d3 > stoopMin + 250.0) PullUp(now)
}

Talon.Wyvern.PullUp <- function(now)
{
    local T = Talon.Tuning
    if (Talon.DEBUG && !stoopStruck) Talon.Util.Log("wyv" + id + ": stoop missed/aborted")
    airPhase = "pullup"
    airStart = now
    body.maxDive = null
    body.agility = 1.0
    body.avoid = true
    body.softWalls = true
    body.floorZ = null
    body.urgency = 0.5
    // climb out over the lowest ground near the current heading (not into a cliff)
    local best = null
    local bestG = 1.0e9
    foreach (off in [0.0, 30.0, -30.0, 60.0, -60.0, 90.0, -90.0])
    {
        local d = Talon.Util.YawVector(body.yaw + off)
        local g = PathMaxGround(body.pos, body.pos + d * 1500.0)
        if (g < body.pos.z - 150.0) { best = d; break }
        if (g < bestG) { bestG = g; best = d }
    }
    body.SetGoal(body.pos + best * 1500.0 + Vector(0, 0, T.STOOP_PULLUP_CLIMB))
}
