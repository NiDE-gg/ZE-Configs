// ============================================================
// talon/wyvern/body.nut - energy-based flight, steering, animation
//
// The brain sets intent only: SetGoal(point) or SetOrbit(center, radius, dir, climb),
// plus `urgency` (0 = cruise, 1 = sprint). Motion comes out of a small flight model,
// so speed is never "chosen" - it emerges:
//   speed'  = thrust - drag(mode, bank) * v^2 - G * sin(gamma)
//     thrust only while flapping, pulsed per wingbeat (downstroke ~0.6-1.0 of the
//     26-frame flap cycle, measured from the wingtip bones); climbing costs speed,
//     diving gains it; gliding has low drag and settles at a shallow sink.
//   turning: bank toward the target, turn rate = G_TURN * tan(bank) / v
//     (fast = wide arcs, slow = tight), bank builds/relaxes at BANK_RATE.
//   flap/glide: glide while there is speed to spare, flap in whole wingbeats when
//     slow / needing height; glide->flap starts the clip at the top of the stroke.
//
// Terrain (displacements, roofs - anything a trace hits): every TERRAIN_EVERY ticks one trace
// down from the wyvern, two down from points ahead (0.5 and 1.0 x TERRAIN_LOOKAHEAD s of travel)
// and one up (ceiling). Free flight keeps TERRAIN_CLEARANCE above the highest of the down hits
// (rises at once, sinks at TERRAIN_FALL_RATE so bumps don't make it bob); an attack that sets
// its own floorZ only gets a thin hard deck above the ground straight below (+ room for a
// carried player). Below the floor it climbs - steeper the deeper it is - and it is never left
// inside the ground.
//
// Gaps (arches, openings between piers): GapFits() sweeps the wing span (rays at both wing tips and the
// centre, low and high on the body) along a heading; WING_HALF_SPAN x (1 - THREAD_CLIP_TOLERANCE) is the
// span that must clear (a little tip clipping is accepted). Threading = gliding through level: wings
// level, no flapping, feelers off, floor / ceiling shrunk to the opening (THREAD_FLOOR_CLEAR /
// THREAD_HEAD_ROOM) until it is past the far side. Started by the feelers when a gap lies on the way
// (instead of turning away), or by the brain for a mapper-marked gap (talon_gap* info_targets).
//
// Move modes (Talon.Tuning.MOVE_MODE): "origin" (SetAbsOrigin per tick) or
// "velocity" (MOVETYPE_NOCLIP + SetAbsVelocity). Both verified to move in-game.
// ============================================================

::Talon.WyvernBody <- class
{
    model = null
    hitbox = null
    pos = null           // flight position (feet); the model also gets the heave offset
    yaw = 0.0            // heading, deg
    gamma = 0.0          // flight path angle, deg, + = climbing
    speed = 0.0          // along the flight path
    bank = 0.0           // deg, + = banked left (turning left / yaw increasing)
    turnRate = 0.0
    urgency = 0.0
    // intent
    goal = null
    orbitCenter = null
    orbitRadius = 0.0
    orbitDir = 1.0
    orbitClimb = 0.0
    avoid = true
    clampToBounds = true
    softWalls = true     // off during a strafe run (the run line already fits the room)
    speedHold = false    // attack approach: shallow dives + airbrake above cruise (tight, controlled turns)
    wander = true        // off while attacking: an exact line matters more than a natural path
    kinematic = false    // grounded: the brain places pos/yaw directly, no flight model, no auto clips
    floorZ = null        // lowest allowed flight height; null = Talon.Map.minZ (lowered to land on a perch)
    agility = 1.0        // turn-rate multiplier (grab swoop: a raptor strike turns harder)
    maxDive = null       // steepest descent override in deg (stoop); null = normal limits
    avoidTick = 0
    tickPhase = 0        // per body: staggers its probe ticks against the other creatures' (constructor)
    shellEscapes = 0     // terrain ticks spent climbing out of a displacement shell (SenseTerrain)
    noseDown = 0.0       // wanted visual nose-down (deg) on top of the flight path (the strafe's fire pass)...
    noseVis = 0.0        // ...and the current one (eased: NOSE_DOWN_RATE)
    forceGlide = false   // wings spread, no flapping (the strafe's fire pass: the glide pose aims the head lower)
    carryLookahead = false   // carrying far from the drop: the flight floor uses the whole look-ahead (grab.nut sets it)
    // terrain (see header)
    terrainZ = null      // smoothed highest ground below / ahead; null = nothing hit (Talon.Map.minZ rules)
    terrainWant = null   // latest sample
    groundUnder = null   // ground straight below (latest sample)
    attackGround = null  // ground below + ahead, but only up to the goal (an attack's own floor + hard deck)
    terrainAlarm = false // ground close ahead (<= half the look-ahead) at / above the wyvern: about to hit it
    alarmZ = null        // the highest ground that raised the alarm (a perch landing tells its own top from a wall)
    alarmNear = 0.0      // how far ahead the nearest alarming probe was (a grab dive ignores ground past its target)
    ceilZ = null         // ceiling straight above, within TERRAIN_CEIL_LOOK
    terrainTick = 0
    deckExtra = 0.0      // extra hard deck (a carried player hangs below)
    threadEnd = null     // threading a gap: the point past it (null = not threading)
    fieldEscape = false  // escaping a face the clearance field saw ahead (held until there is room: UpdateAvoidance)
    sweepHits = 0        // steps the step sweep blocked (Update)
    threadDir = null
    threadUntil = 0.0
    threadLine = null    // a point on the gap's centre line (steering follows the line, not a straight dash)
    // wings
    flapping = true
    beatPhase = 0.0      // 0..1 through the flap clip
    beatsThisBurst = 0
    glideSince = 0.0
    heave = 0.0
    // animation
    curClip = ""
    ledgeDiving = false  // just dived off a ledge (perch.nut FinishTakeoff): the dive plays profile.ledgeDive
    clipLockUntil = 0.0
    // avoidance
    avoidYaw = 0.0
    avoidUntil = 0.0
    avoidClimb = false
    modeApplied = ""
    wanderSeed = 0.0
    profile = null       // creature data (profiles.nut): clip per flight role, wingbeat timing
    mouthOpen = false    // breathing: clips with a <name>_maw variant play that (open jaw)
    curBase = ""         // the clip asked for (curClip may be its _maw variant)

    constructor(modelEnt, hitboxEnt, prof = null)
    {
        model = modelEnt
        hitbox = hitboxEnt
        profile = (prof != null) ? prof : Talon.Profiles.irval
        pos = model.GetOrigin()
        goal = pos
        wanderSeed = RandomFloat(0.0, 100.0)
        tickPhase = Talon.Tuning.PROBE_STAGGER ? model.entindex() % 6 : 0   // deterministic: no random draw
        ResetProbeTicks()
    }

    // tickPhase (PROBE_STAGGER, off) would spread the creatures' probe ticks (terrain, feelers) over the server ticks.
    // Cadence and alignment are load-bearing - measured 2026-10-07: feelers every 3rd tick 18/31 grab dives caught
    // (every 2nd: 45/56); terrain every 4th 37/51 and a wyvern 199 into the ground; the stagger cost stoops 44/66 -> 34/66.
    function ResetProbeTicks()
    {
        terrainTick = tickPhase
        avoidTick = tickPhase
    }

    function Teleport(p, yawDeg)
    {
        pos = p
        yaw = yawDeg
        gamma = 0.0
        bank = 0.0
        heave = 0.0
        model.SetAbsVelocity(Vector(0, 0, 0))
        model.SetAbsOrigin(p)
        model.SetAbsAngles(QAngle(0, yawDeg, 0))
        terrainZ = null
        terrainWant = null
        groundUnder = null
        attackGround = null
        ceilZ = null
        ResetProbeTicks()
        threadEnd = null
        fieldEscape = false
    }

    function SetGoal(p)
    {
        goal = p
        orbitCenter = null
    }

    // Circle `center` (dir +1 = counter-clockwise / left turns), drifting up by `climb` u/s.
    function SetOrbit(center, radius, dir, climb)
    {
        orbitCenter = center
        orbitRadius = radius
        orbitDir = dir
        orbitClimb = climb
    }

    // Flight speed scale: SPEED_SCALE for all, x DRAGON_SPEED_SCALE for the dragons (Unka) - every speed, acceleration,
    // turn radius and margin goes through this (mapper 2026-10-11: the guardians +25%)
    function SpeedScale()
    {
        local T = Talon.Tuning
        return T.SPEED_SCALE * ((profile == Talon.Profiles.unka) ? T.DRAGON_SPEED_SCALE : 1.0)
    }

    // Force a one-off clip (e.g. a roll on retreat) for `lockSeconds`.
    function PlayClip(name, lockSeconds)
    {
        SetClip(name, 0.0)
        clipLockUntil = Time() + lockSeconds
    }

    function SetClip(name, cycle)
    {
        local play = (mouthOpen && ((name + "_maw") in profile.clips)) ? name + "_maw" : name
        if (play == curClip) return
        local seq = model.LookupSequence(play)
        if (seq < 0) { Talon.Util.Log("missing sequence '" + play + "'"); return }
        model.ResetSequence(seq)
        model.SetCycle(cycle)
        curClip = play
        curBase = name
    }

    // Open / close the mouth: the current clip switches to / from its _maw variant at the same cycle
    // (the sequence crossfade animates the jaw).
    function SetMouth(open)
    {
        if (open == mouthOpen) return
        mouthOpen = open
        if (curBase == "" || !((curBase + "_maw") in profile.clips)) return
        local c = ("GetCycle" in model) ? model.GetCycle() : 0.0
        curClip = ""
        SetClip(curBase, c)
    }

    // Lowest allowed height: free flight = map floor / terrain + clearance; an attack's own floorZ
    // = that floor / ground straight below + the hard deck.
    function MinZ()
    {
        local T = Talon.Tuning
        if (threadEnd != null && floorZ == null)       // through a gap: just clear of the ground / water below
            return (groundUnder != null) ? groundUnder + T.THREAD_FLOOR_CLEAR : Talon.Map.minZ
        if (floorZ != null)
        {
            // carrying (deckExtra): the whole look-ahead counts, not just the ground right below - a hanging player
            // met rising ground the near probe saw too late ("released (blocked)", 2026-10-08)
            local ag = attackGround
            // (only while far from the goal: near the drop the far probes see the neighbouring mesas / spires and held
            // it hundreds of units over the release height - it could not get down)
            // (and never while setting down: circling near the spot, the far probes pointed at the mesas around and
            // held it ~1600 over it until the watchdog, 2026-10-08 - grab.nut sets carryLookahead)
            if (deckExtra > 0.0 && carryLookahead && terrainWant != null && (ag == null || terrainWant > ag)) ag = terrainWant
            if (ag == null) return floorZ
            local deck = ag + T.TERRAIN_HARD_DECK + deckExtra
            return (deck > floorZ) ? deck : floorZ
        }
        if (terrainZ == null) return Talon.Map.minZ
        local tz = terrainZ + T.TERRAIN_CLEARANCE
        return (tz > Talon.Map.minZ) ? tz : Talon.Map.minZ
    }

    function MaxZ()
    {
        if (ceilZ == null) return Talon.Map.maxZ
        if (threadEnd != null) return ceilZ - Talon.Tuning.THREAD_HEAD_ROOM      // under the lintel
        local c = ceilZ - Talon.Tuning.TERRAIN_CEIL_CLEAR
        return (c < Talon.Map.maxZ) ? c : Talon.Map.maxZ
    }

    // Does the wing span (minus the clipping slack) clear `length` along `yawDeg` from `from` (feet)?
    function GapFits(from, yawDeg, length)
    {
        local T = Talon.Tuning
        local d = Talon.Util.YawVector(yawDeg)
        local side = Talon.Util.YawVector(yawDeg + 90.0)
        local w = T.WING_HALF_SPAN * (1.0 - T.THREAD_CLIP_TOLERANCE)
        foreach (h in [T.THREAD_RAY_LOW, T.THREAD_RAY_HIGH])
            foreach (s in [-w, 0.0, w])
            {
                local a = from + side * s + Vector(0, 0, h)
                if (Talon.Util.Trace(a, a + d * length, hitbox) < 1.0) return false
            }
        return true
    }

    // Glide through to endPt. linePt (optional) = a point on the gap's centre line: the wyvern is
    // steered onto that line (a carrot along it) so an off-centre entry doesn't aim it into a pier.
    function StartThread(endPt, linePt = null)
    {
        local d = Vector(endPt.x - pos.x, endPt.y - pos.y, 0.0)
        local l = d.Length()
        if (l < 1.0) return
        threadDir = d * (1.0 / l)
        threadLine = linePt
        threadEnd = endPt
        threadUntil = Time() + l / ((speed > 300.0) ? speed : 300.0) + 2.0
        flapping = false              // glide through, wings spread level
        glideSince = Time()
        avoidUntil = 0.0
    }

    function Threading() { return threadEnd != null }

    // Highest surface below `start` (a trace straight down), or null. A start inside solid gives start.z.
    function GroundBelow(start)
    {
        local depth = Talon.Tuning.TERRAIN_DEPTH
        local g = null
        // the baked ground grid first (core/ground.nut): from at / above a flat cell's top the trace would hit that
        // cell's surface - the grid has it (high by <= GROUND_FLAT). Else (steep, under an overhang, no grid): trace.
        local top = (Talon.Tuning.GROUND_GRID && start.z <= Talon.Map.maxZ) ? Talon.Ground.FlatTop(start.x, start.y) : null
        if (top != null && start.z >= top)
            g = (top == Talon.Ground.NO_GROUND || top < start.z - depth) ? null : top
        else
        {
            local f = Talon.Util.Trace(start, start - Vector(0, 0, depth), hitbox)
            g = (f < 1.0) ? start.z - f * depth : null
        }
        // above the flight ceiling is the sky box shell, never ground: an entering wyvern climbed onto the lid
        // (z 12160) from outside the map and flew above it until the ENTER watchdog (new Wyrmspire, 2026-10-07)
        if (g != null && g > Talon.Map.maxZ) g = null
        // traces pass through water: the water surface is the ground for a flyer
        local w = ("waterZ" in Talon.Map) ? Talon.Map.waterZ : null
        if (w != null && start.z > w && (g == null || g < w)) g = w
        return g
    }

    function SenseTerrain(dt)
    {
        local T = Talon.Tuning
        terrainTick++
        if (terrainWant == null || terrainTick % T.TERRAIN_EVERY == 0)
        {
            local top = pos + Vector(0, 0, 60)
            local up = Talon.Util.Trace(top, top + Vector(0, 0, T.TERRAIN_CEIL_LOOK), hitbox)
            ceilZ = (up < 1.0) ? top.z + up * T.TERRAIN_CEIL_LOOK : null
            groundUnder = GroundBelow(top)
            // ahead: probe down from well above (sees a cliff top before the wyvern is level with it),
            // but from below a ceiling (under a roof the roof is not the ground)
            local probeZ = pos.z + T.TERRAIN_AHEAD_UP
            if (probeZ > Talon.Map.maxZ) probeZ = Talon.Map.maxZ
            if (ceilZ != null && probeZ > ceilZ - 10.0) probeZ = ceilZ - 10.0
            if (probeZ < top.z) probeZ = top.z
            local want = groundUnder
            local atk = groundUnder
            local look = Talon.Util.Clamp(speed * T.TERRAIN_LOOKAHEAD, 300.0, 1600.0)
            // an attack's deck looks ahead only up to its goal (the ground beyond a perch / target
            // must not hold it up)
            local toGoal = (goal != null && orbitCenter == null) ? Talon.Util.Dist2D(pos, goal) - 150.0 : look
            local fwd = Talon.Util.YawVector(yaw)
            terrainAlarm = false
            alarmZ = null
            alarmNear = 1.0e9
            local wallAhead = false
            foreach (f in [0.2, 0.5, 1.0])
            {
                local p = pos + fwd * (look * f)
                local g = GroundBelow(Vector(p.x, p.y, probeZ))
                if (g == null) continue
                if (g > pos.z + T.TERRAIN_CLIMBABLE) { wallAhead = true; continue }     // a spire / cliff face: turn
                local close = f <= 0.5 && g > pos.z - T.TERRAIN_ALARM_BELOW
                if (close) { terrainAlarm = true; if (alarmZ == null || g > alarmZ) alarmZ = g; if (look * f < alarmNear) alarmNear = look * f }
                // ground past the goal doesn't count (it turns or lands before getting there),
                // unless it is right ahead and as high as the wyvern
                if (!close && look * f > toGoal) continue
                if (want == null || g > want) want = g
                // an attack's hard deck uses only the near probe: further probes follow the curving
                // flight path and land on tops beside the dive line (which was checked clear)
                if ((f <= 0.2 || close) && (atk == null || g > atk)) atk = g
            }
            // inside a mesa's displacement shell (entered from the side / a ledge dive): every trace down from in there
            // sees only the floor far below, so it flew on level inside the rock (mock 2026-10-07: 423 ticks, one
            // episode). The baked data tell: the column's top is above it, the field says solid, the trace says air.
            // The floor goes to the column's top - it climbs out.
            if (T.SHELL_ESCAPE && Talon.Field.F != null && (groundUnder == null || groundUnder < pos.z - 150.0))
            {
                local ct = Talon.Ground.CellTop(pos.x, pos.y)
                if (ct != null && ct != Talon.Ground.NO_GROUND && ct > pos.z + 20.0 && Talon.Field.Clearance(pos) <= 0.0)
                {
                    if (want == null || ct > want) want = ct
                    if (atk == null || ct > atk) atk = ct
                    shellEscapes++
                }
            }
            terrainWant = want
            attackGround = atk
            if ((terrainAlarm || wallAhead) && avoid && threadEnd == null)
            {
                // turn toward the more open side (level traces); only climb if it is low enough to clear
                local now = Time()
                local start = pos + Vector(0, 0, 60)
                local lf = Talon.Util.Trace(start, start + Talon.Util.YawVector(yaw + 50.0) * look, hitbox)
                local rf = Talon.Util.Trace(start, start + Talon.Util.YawVector(yaw - 50.0) * look, hitbox)
                avoidYaw = yaw + ((lf >= rf) ? T.TERRAIN_SIDESTEP : -T.TERRAIN_SIDESTEP)
                avoidUntil = now + 0.8
                avoidClimb = !wallAhead
            }
        }
        if (terrainWant == null) terrainZ = null
        else if (terrainZ == null || terrainWant > terrainZ) terrainZ = terrainWant
        else terrainZ = Talon.Util.Approach(terrainZ, terrainWant, T.TERRAIN_FALL_RATE * dt)
    }

    // Restart a clip even if it is already playing (e.g. two bites in a row).
    function ForceClip(name, cycle)
    {
        curClip = ""
        SetClip(name, cycle)
    }

    // Grounded pose, placed by the brain. Pitch/roll level.
    function SetGround(p, yawDeg)
    {
        pos = p
        yaw = yawDeg
        gamma = 0.0
        bank = 0.0
        heave = 0.0
        model.SetAbsOrigin(p)
        model.SetAbsAngles(QAngle(0, yawDeg, 0))
    }

    function ApplyMoveMode()
    {
        local mode = Talon.Tuning.MOVE_MODE
        if (mode == modeApplied) return
        if (mode == "velocity") model.SetMoveType(8, 0)   // MOVETYPE_NOCLIP
        else { model.SetMoveType(0, 0); model.SetAbsVelocity(Vector(0, 0, 0)) }
        modeApplied = mode
    }

    // Where to steer this tick: orbit point, or goal + slow wander so legs aren't ruler-straight.
    function SteerTarget(now)
    {
        local T = Talon.Tuning
        if (threadEnd != null)
        {
            if (threadLine == null) return threadEnd
            // carrot on the centre line, THREAD_CARROT ahead of where the wyvern is along it
            local v = pos - threadLine
            local s = v.x * threadDir.x + v.y * threadDir.y + Talon.Tuning.THREAD_CARROT
            return Vector(threadLine.x + threadDir.x * s, threadLine.y + threadDir.y * s, threadEnd.z)
        }
        if (orbitCenter != null)
        {
            local a = atan2(pos.y - orbitCenter.y, pos.x - orbitCenter.x) + orbitDir * 0.7  // lead ~40 deg
            orbitCenter = orbitCenter + Vector(0, 0, orbitClimb * FrameTime())
            return Vector(orbitCenter.x + cos(a) * orbitRadius, orbitCenter.y + sin(a) * orbitRadius, orbitCenter.z)
        }
        if (!wander) return goal
        local to = goal - pos
        local side = Vector(-to.y, to.x, 0.0)
        local l = side.Length()
        if (l > 1.0) side = side * (1.0 / l)
        local w = sin(now * 0.21 + wanderSeed) * T.WANDER_SIDE
        return goal + side * w + Vector(0, 0, sin(now * 0.17 + wanderSeed * 2.0) * T.WANDER_UP)
    }

    function UpdateAvoidance(now)
    {
        if (!avoid || threadEnd != null) return
        local U = Talon.Util
        local fwd = U.YawVector(yaw)
        if (clampToBounds && softWalls)
        {
            local m = Talon.Tuning.WALL_MARGIN * SpeedScale()
            local b0 = Talon.Map.boundsMins
            local b1 = Talon.Map.boundsMaxs
            // look ahead by reaction distance + current turning radius (wide at dive speeds)
            local radius = speed * speed / (Talon.Tuning.G_TURN * SpeedScale() * tan(Talon.Tuning.MAX_BANK * 0.0174533))
            local ahead = pos + fwd * (speed * 0.6 + radius)
            if (ahead.x < b0.x + m || ahead.x > b1.x - m || ahead.y < b0.y + m || ahead.y > b1.y - m)
            {
                avoidYaw = U.YawTo(pos, Vector((b0.x + b1.x) * 0.5, (b0.y + b1.y) * 0.5, pos.z))
                avoidUntil = now + 0.5
                avoidClimb = false
                return
            }
        }
        // the baked clearance field (core/field.nut), every tick: room half a second ahead on the real flight path.
        // Too little, with the open side SIDEWAYS (a wall / cliff face / spire, not ground below - the terrain floor
        // handles that): turn toward the open side. Catches faces rising faster than it can climb, which the
        // level / flight-path feelers see too late.
        // An escape, once started, is held until there is room both ahead AND on the way back toward the goal
        // (recorded episodes: a 0.6 s nudge let the goal pull it straight back into the same rising slope).
        if (Talon.Tuning.FIELD_STEER && Talon.Field.F != null)
        {
            local T = Talon.Tuning
            local look = speed * T.FIELD_LOOK_SECONDS
            local vdir = fwd * cos(gamma * 0.0174533) + Vector(0, 0, sin(gamma * 0.0174533))
            local ahead = pos + vdir * look
            local c = Talon.Field.Clearance(ahead)
            if (!fieldEscape && c < T.FIELD_SAFE)
            {
                local g0 = Talon.Field.Open(ahead)
                if (g0 != null && fabs(g0.z) < T.FIELD_WALL_MAX_UP) fieldEscape = true
            }
            if (fieldEscape)
            {
                local toGoal = (goal != null) ? goal - pos : fwd
                toGoal = Vector(toGoal.x, toGoal.y, 0.0)
                local gl = toGoal.Length()
                local back = pos + ((gl > 1.0) ? toGoal * (look / gl) : fwd * look)
                if (c >= T.FIELD_RELEASE && Talon.Field.Clearance(back) >= T.FIELD_RELEASE) fieldEscape = false
                else
                {
                    local g = Talon.Field.Open((c > 0.0) ? ahead : pos)
                    if (g != null && Vector(g.x, g.y, 0.0).Length() > 0.15) avoidYaw = U.YawTo(pos, pos + Vector(g.x, g.y, 0.0))
                    avoidUntil = now + 0.3
                    avoidClimb = g != null && g.z > 0.5          // the open side is up: climb out
                }
            }
        }
        // traces are the expensive part: every AVOID_EVERY-th tick (the result holds for 0.8 s anyway)
        avoidTick++
        if (avoidTick % Talon.Tuning.AVOID_EVERY != 0) return
        local look = U.Clamp(speed * Talon.Tuning.LOOKAHEAD_SECONDS, 300.0, 1800.0)
        // nothing past the goal matters (it turns / lands before getting there) - e.g. a perch
        // platform or a canyon rim it is approaching on purpose
        if (goal != null && orbitCenter == null)
        {
            local toGoal = (goal - pos).Length() - 150.0
            if (toGoal < look) look = (toGoal > 150.0) ? toGoal : 150.0
        }
        local start = pos + Vector(0, 0, 60)
        local dir = fwd * cos(gamma * 0.0174533) + Vector(0, 0, sin(gamma * 0.0174533))
        // the flight-path ray, a level ray (a diving / climbing ray passes under or over a spire's
        // side) and two narrow side rays (a 384-wide pillar slips between rays further apart)
        local hit = Talon.Util.Trace(start, start + dir * look, hitbox) < 1.0
        if (!hit) hit = Talon.Util.Trace(start, start + fwd * look, hitbox) < 1.0
        if (!hit) hit = Talon.Util.Trace(start, start + U.YawVector(yaw + 12.0) * look, hitbox) < 1.0
            || Talon.Util.Trace(start, start + U.YawVector(yaw - 12.0) * look, hitbox) < 1.0
        // carrying (deckExtra = hang + 40): the hanging player's waist height too - a wall the body clears met the
        // player ("released (blocked)" 576 up, 2026-10-08)
        if (!hit && deckExtra > 0.0 && Talon.Tuning.CARRY_FEELER)
        {
            local low = pos - Vector(0, 0, deckExtra - 76.0)
            hit = Talon.Util.Trace(low, low + fwd * look, hitbox) < 1.0
        }
        if (!hit) return
        // a gap it fits through, on (or near) the way it is going: thread it instead of turning away
        local gyaw = (goal != null) ? U.YawTo(pos, goal) : yaw
        if (Talon.Tuning.THREAD_OPPORTUNISTIC) foreach (o in [0.0, 8.0, -8.0, 16.0, -16.0])
        {
            local yy = yaw + o
            if (fabs(U.AngleDiff(yy, gyaw)) > Talon.Tuning.THREAD_MAX_OFF_GOAL) continue
            if (!GapFits(pos, yy, look)) continue
            local e = pos + U.YawVector(yy) * look
            StartThread(Vector(e.x, e.y, pos.z))
            if (Talon.DEBUG) Talon.Util.Log(format("%s: threads a gap ahead (%.0f)", model.GetName(), look))
            return
        }
        local l = Talon.Util.Trace(start, start + U.YawVector(yaw + 45.0) * look, hitbox)
        local r = Talon.Util.Trace(start, start + U.YawVector(yaw - 45.0) * look, hitbox)
        avoidYaw = yaw + ((l >= r) ? 75.0 : -75.0)
        avoidUntil = now + 0.8
        // climb over only with room to spare (clear well above, within half the look-ahead); else turn round it
        local up = start + Vector(0, 0, Talon.Tuning.CLIMB_OVER_CLEAR)
        avoidClimb = Talon.Util.Trace(up, up + U.YawVector(yaw) * (look * 0.5), hitbox) >= 1.0
    }

    function Update(dt, now)
    {
        if (dt <= 0.0) return
        ApplyMoveMode()
        if (kinematic)
        {
            if (Talon.Tuning.MOVE_MODE == "velocity") model.SetAbsVelocity(Vector(0, 0, 0))
            return      // the brain places the model (SetGround) and picks the clips
        }
        local T = Talon.Tuning
        local U = Talon.Util
        if (T.MOVE_MODE == "velocity") pos = model.GetOrigin() - Vector(0, 0, heave)
        if (threadEnd != null)
        {
            // through once past the far point (or out of time)
            local past = (pos.x - threadEnd.x) * threadDir.x + (pos.y - threadEnd.y) * threadDir.y
            if (past > 0.0 || now > threadUntil) threadEnd = null
        }
        SenseTerrain(dt)
        UpdateAvoidance(now)
        local minZ = MinZ()
        local maxZ = MaxZ()

        local target = SteerTarget(now)
        // SPEED_SCALE: speeds and accelerations x S, drag / S -> same flight, S times faster
        local S = SpeedScale()
        local cruise = (T.CRUISE_SPEED + urgency * (T.SPRINT_SPEED - T.CRUISE_SPEED)) * S
        local dz = target.z - pos.z
        local dist = U.Dist2D(pos, target)

        // ---- wings: decide flapping (bursts end on whole beats) ----
        local soaring = orbitCenter != null
        local wantClimb = (!soaring && dz > T.FLAP_CLIMB_DZ) || (now < avoidUntil && avoidClimb) || pos.z < minZ
        if (forceGlide && flapping && !wantClimb) { flapping = false; glideSince = now }     // a fire pass: wings spread
        if (flapping)
        {
            local prev = beatPhase
            beatPhase += dt / profile.beatSeconds
            if (beatPhase >= 1.0)
            {
                beatPhase -= 1.0
                beatsThisBurst++
                // soaring climbs never reach cruise: there, "enough" is just comfortable speed
                local fastEnough = soaring ? speed > cruise * T.FLAP_BELOW : speed > cruise * 1.02
                local enough = fastEnough && !wantClimb && beatsThisBurst >= T.MIN_BEATS && urgency < 0.5
                if (enough) { flapping = false; glideSince = now }
            }
        }
        else if ((!forceGlide || wantClimb) && threadEnd == null && (speed < cruise * T.FLAP_BELOW || wantClimb || (!soaring && now - glideSince > T.GLIDE_MAX_SECONDS) || urgency >= 0.5))
        {
            flapping = true
            beatsThisBurst = 0
            beatPhase = profile.beatTop     // start at the top of the stroke: first motion is a downstroke
        }

        // ---- flight path angle ----
        local wantGamma = atan2(dz, U.Clamp(dist, 400.0, 3000.0)) * 57.29578
        if (flapping) wantGamma = U.Clamp(wantGamma, -T.MAX_DIVE_FLAP, T.MAX_CLIMB_ANGLE)
        else
        {
            local zoom = speed > cruise * 1.15                       // spare speed: may zoom-climb
            local hi = zoom ? T.MAX_CLIMB_ANGLE : (soaring ? T.SOAR_CLIMB_ANGLE : -T.GLIDE_SLOPE)
            wantGamma = U.Clamp(wantGamma, -T.MAX_DIVE_GLIDE, hi)
        }
        local dodgingWall = now < avoidUntil && !avoidClimb
        if (now < avoidUntil && avoidClimb) wantGamma = T.MAX_CLIMB_ANGLE
        if (dodgingWall && wantGamma < 0.0) wantGamma = 0.0
        if (speedHold && wantGamma < -T.HOLD_MAX_DIVE) wantGamma = -T.HOLD_MAX_DIVE
        if (maxDive != null) wantGamma = U.Clamp(atan2(dz, U.Clamp(dist, 200.0, 3000.0)) * 57.29578, -maxDive, T.MAX_CLIMB_ANGLE)
        if (wantGamma > 0.0)
            wantGamma *= U.Clamp((speed - T.STALL_SPEED * S) / (cruise - T.STALL_SPEED * S), 0.0, 1.0)
        if (pos.z < minZ + 150.0 && wantGamma < 0.0) wantGamma = 0.0
        // dive safety: level off in time - the pull-out arc (radius = speed / pitch rate) loses
        // R * (1 - cos(dive angle)) of height; start it with that much (+ margin) left above the floor
        local pulling = false
        if (gamma < 0.0)
        {
            local R = speed / (T.TERRAIN_PITCH_RATE * 0.0174533)
            if (pos.z - minZ < R * (1.0 - cos(gamma * 0.0174533)) + T.PULLOUT_MARGIN)
            {
                pulling = true
                if (wantGamma < 0.0) wantGamma = 0.0
            }
        }
        if (pos.z < minZ)
        {
            // below the floor (low perch take-off, terrain rising ahead): climb, harder the deeper
            local climb = U.Clamp(T.CLIMB_CLIP_ANGLE + (minZ - pos.z) / T.TERRAIN_CLIMB_PER, T.CLIMB_CLIP_ANGLE, T.TERRAIN_CLIMB_ANGLE)
            if (wantGamma < climb) wantGamma = climb
        }
        if (pos.z > maxZ - 150.0 && wantGamma > 0.0) wantGamma = 0.0
        gamma = U.Approach(gamma, wantGamma, ((pos.z < minZ || pulling) ? T.TERRAIN_PITCH_RATE : T.PITCH_RATE) * dt)

        // ---- heading: bank toward the target, coordinated turn ----
        local wantYaw = (now < avoidUntil) ? avoidYaw : U.YawTo(pos, target)
        local err = U.AngleDiff(yaw, wantYaw)
        local maxBank = (threadEnd != null) ? T.THREAD_MAX_BANK : T.MAX_BANK      // wings level through a gap
        local wantBank = U.Clamp(err * T.BANK_PER_DEG, -maxBank, maxBank)
        local boost = dodgingWall ? T.WALL_TURN_BOOST : 1.0      // dodging a wall: rolls in faster, turns tighter
        bank = U.Approach(bank, wantBank, T.BANK_RATE * boost * dt)
        local v = (speed > 1.0) ? speed : 1.0
        turnRate = T.G_TURN * S * agility * boost * tan(bank * 0.0174533) / v * 57.29578
        yaw += turnRate * dt
        if (yaw > 180.0) yaw -= 360.0
        if (yaw < -180.0) yaw += 360.0

        // ---- speed from energy ----
        local thrust = 0.0
        if (flapping)
        {
            local pulse = 1.0 + T.BEAT_PULSE * cos(6.28318 * (beatPhase - profile.beatPeak))
            local u = (pos.z < minZ) ? 1.0 : urgency       // under the floor: full-power wingbeats
            thrust = T.FLAP_THRUST * S * (1.0 + u * 0.8) * pulse
        }
        local k = (flapping ? T.FLAP_THRUST / (T.CRUISE_SPEED * T.CRUISE_SPEED) : T.GLIDE_DRAG) / S
        local bankDrag = 1.0 / U.Clamp(cos(bank * 0.0174533), 0.5, 1.0)
        if (dodgingWall && speed > T.CRUISE_SPEED * S) bankDrag *= T.AIRBRAKE      // flare to tighten the turn
        if (speedHold && speed > cruise * 1.05) bankDrag *= T.HOLD_AIRBRAKE
        local accel = thrust - k * bankDrag * speed * speed - T.G * S * sin(gamma * 0.0174533)
        if (soaring && !flapping) accel += T.THERMAL_LIFT * S     // rising air pays for the gentle climb
        speed = U.Clamp(speed + accel * dt, T.MIN_SPEED * S, T.MAX_SPEED * S)

        // ---- integrate ----
        local cg = cos(gamma * 0.0174533)
        local vel = U.YawVector(yaw) * (speed * cg) + Vector(0, 0, speed * sin(gamma * 0.0174533))
        // heave: body lifts on the downstroke, settles on the upstroke
        local wantHeave = flapping ? T.HEAVE * sin(6.28318 * (beatPhase - profile.beatPeak)) : 0.0
        heave = U.Approach(heave, wantHeave, 120.0 * dt)
        if (T.MOVE_MODE == "velocity")
        {
            model.SetAbsVelocity(vel)
        }
        else
        {
            local old = pos
            local next = pos + vel * dt
            if (clampToBounds && next.z > Talon.Map.maxZ) next.z = Talon.Map.maxZ   // floor: by climbing, never a snap
            // last resort: never inside the ground (the climb above should make this rare)
            if (groundUnder != null && next.z < groundUnder + T.TERRAIN_SOLID_PAD)
                next.z = U.Approach(next.z, groundUnder + T.TERRAIN_SOLID_PAD, T.TERRAIN_PUSH_RATE * dt)
            // step sweep: the step itself must not pass through anything (thin pillars / spire pieces slip between
            // the feelers at speed - 709 of 759 real-map clips, 2026-10-06). Blocked: slide along it (the first axis
            // move that is clear), and turn toward the freer side. A start already inside (fraction 0) moves on:
            // blocking it would trap the wyvern; the push above carries it out.
            // (inside the map only: entering / leaving goes through the sky box walls on purpose - clampToBounds is off then)
            if (T.STEP_SWEEP && clampToBounds && (next - old).Length() > 0.01)
            {
                local f = Talon.Util.Trace(old, next, hitbox)
                // already under the terrain sheet (the ground probe finds the surface ABOVE the origin): never block -
                // the way out crosses the sheet (a 1.5-unit dip under a slope otherwise pinned it there for good)
                local underGround = groundUnder != null && old.z < groundUnder - 0.5
                if (f < 1.0 && f > 0.0 && !underGround)
                {
                    sweepHits++
                    local moved = false
                    // (fraction 0 = starts on / in a surface: allowed, as for the step itself - else a wyvern resting
                    // on a slope rejects every slide, even straight up, and stays pinned)
                    foreach (c in [Vector(next.x, old.y, next.z), Vector(old.x, next.y, next.z), Vector(old.x, old.y, next.z), Vector(next.x, next.y, old.z)])
                    {
                        local cf = Talon.Util.Trace(old, c, hitbox)
                        if (cf >= 1.0 || cf <= 0.0) { next = c; moved = true; break }
                    }
                    if (!moved) next = old
                    if (avoid && threadEnd == null && now >= avoidUntil)
                    {
                        local start = old + Vector(0, 0, 60)
                        local probe = U.Clamp(speed, 300.0, 900.0)
                        local l = Talon.Util.Trace(start, start + U.YawVector(yaw + 60.0) * probe, hitbox)
                        local r = Talon.Util.Trace(start, start + U.YawVector(yaw - 60.0) * probe, hitbox)
                        avoidYaw = yaw + ((l >= r) ? 80.0 : -80.0)
                        avoidUntil = now + 0.8
                        avoidClimb = false
                    }
                }
            }
            pos = next
            model.SetAbsOrigin(pos + Vector(0, 0, heave))
        }

        // ---- attitude ----
        // noseDown: a visual pitch on top of the flight path (the strafe's fire pass aims the head, and so the
        // breath, at the ground ahead - breathstream.nut) without diving into it
        noseVis = U.Approach(noseVis, noseDown, T.NOSE_DOWN_RATE * dt)
        model.SetAbsAngles(QAngle(-gamma + noseVis, yaw, -bank * T.ROLL_VISUAL))
        PickClip(now)
    }

    function PickClip(now)
    {
        // the dive-off hands straight over to dive_loop (FinishTakeoff clears curClip); any other clip in
        // between (a locked flinch / attack clip) ends it - a later dive is a plain dive (1 case per 2 h, 10-07)
        if (ledgeDiving && curClip != "" && "ledgeDive" in profile && curClip != profile.ledgeDive) ledgeDiving = false
        if (now < clipLockUntil) return
        local T = Talon.Tuning
        local side = (bank > 0.0) ? "left" : "right"
        local banked = fabs(bank) > ((curClip.find("bank") != null) ? T.BANK_CLIP_OFF : T.BANK_CLIP_ON)
        local clip
        local P = profile
        local left = bank > 0.0
        if (gamma < -T.DIVE_CLIP_ANGLE) clip = (ledgeDiving && "ledgeDive" in P) ? P.ledgeDive : P.dive
        else if (flapping)
        {
            if (gamma > T.CLIMB_CLIP_ANGLE) clip = P.climb
            else clip = banked ? (left ? P.flapBankLeft : P.flapBankRight) : P.flap
        }
        else if (speed > T.FAST_GLIDE_SPEED * SpeedScale()) clip = banked ? (left ? P.glideFastBankLeft : P.glideFastBankRight) : P.glideFast
        else clip = banked ? (left ? P.glideBankLeft : P.glideBankRight) : P.glide
        if (gamma >= -T.DIVE_CLIP_ANGLE) ledgeDiving = false      // out of the dive-off: later dives are plain dives
        // flap clips share one wingbeat: keep the stroke phase across switches
        SetClip(clip, IsFlapClip(clip) ? beatPhase : 0.0)
    }

    function IsFlapClip(name)
    {
        if ("flapSet" in profile) return name in profile.flapSet
        return name.find(profile.flapPrefix) == 0
    }

    function Show(on)
    {
        model.SetDrawEnabled(on)
    }
}
