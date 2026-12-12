// ============================================================
// talon/wyvern/perch.nut - PERCH state: approach, land, maul on the ground, take off
//
// Adds methods to Talon.Wyvern (included after brain.nut, before any wyvern exists).
// Phases (strafePhase-style string `perchPhase`):
//   approach - line up behind the perch along its landing heading (same line-following
//              as the strafe), then a low-speed glide slope down to it
//   land     - body goes kinematic, `land` plays (its root starts ~130 HU up, so the
//              hand-over from flight is seamless) while the last metres slide in
//   ground   - the landed predator: decisions in ground.nut (territory, attention, stalk,
//              pounce, combos, back off, idle life); acts, hits and breath here. Hits land on
//              the strike frames measured from the clips.
//   takeoff  - `takeoff` (or `take_off_fast` when driven off), then back to flight.
// Perches come from Talon.Map.perches: { pos, yaw (landing heading = facing), roam }.
// ============================================================

// strike frames (fraction of the clip), measured from bone motion: jaw closing for
// bites, foot reach for claws, tail speed for swipes, jaw-open window for breath
::Talon.MeleeMoves <- {
    bite_forward    = { hit = 0.56, side = 0,  reach = 300.0, arc = 40.0, dmg = "BITE_DAMAGE",  knock = 150.0 }
    bite_left       = { hit = 0.48, side = 70, reach = 280.0, arc = 45.0, dmg = "BITE_DAMAGE",  knock = 150.0 }
    bite_right      = { hit = 0.48, side = -70, reach = 280.0, arc = 45.0, dmg = "BITE_DAMAGE", knock = 150.0 }
    claw_left       = { hit = 0.60, side = 20, reach = 240.0, arc = 60.0, dmg = "CLAW_DAMAGE",  knock = 250.0 }
    claw_right      = { hit = 0.61, side = -20, reach = 240.0, arc = 60.0, dmg = "CLAW_DAMAGE", knock = 250.0 }
    tailswipe_left  = { hit = 0.51, side = 180, reach = 460.0, arc = 80.0, dmg = "TAIL_DAMAGE", knock = 450.0 }
    tailswipe_right = { hit = 0.50, side = 180, reach = 460.0, arc = 80.0, dmg = "TAIL_DAMAGE", knock = 450.0 }
    // the pounce: a sprint into a leap, striking as it lands (strike frame estimated - check in game)
    sprint_to_jump_1 = { hit = 0.85, side = 0, reach = 320.0, arc = 45.0, dmg = "BITE_DAMAGE", knock = 320.0 }
    sprint_to_jump_2 = { hit = 0.85, side = 0, reach = 320.0, arc = 45.0, dmg = "BITE_DAMAGE", knock = 320.0 }
}
// footfalls (fraction of the clip), measured from the foot bones touching down
::Talon.StepTimes <- {
    walk_forward = [0.41, 0.90], walk_turn_left = [0.38, 0.90], walk_turn_right = [0.41, 0.90]
    run_forward = [0.42], run_turn_left = [0.45], run_turn_right = [0.45]
    turn_90_left = [0.16, 0.59], turn_90_right = [0.18, 0.61]
    turn_90_left_fast = [0.21, 0.48, 0.71, 0.98], turn_90_right_fast = [0.21, 0.48, 0.71, 0.98]
    turn_left_180 = [0.24, 0.60, 0.72, 0.85], turn_right_180 = [0.24, 0.60, 0.72, 0.85]
    land = [0.14], tailswipe_left = [0.31, 0.54, 0.84], tailswipe_right = [0.31, 0.54, 0.84]
    claw_left = [0.12], claw_right = [0.12]
}

::Talon.BreathMoves <- {
    fire_breath_short = { from = 0.25, to = 0.60 }
    fire_breath_long  = { from = 0.12, to = 0.80 }
}

Talon.Wyvern.perchIdx <- -1
Talon.Wyvern.perch <- null
Talon.Wyvern.perchPhase <- ""
Talon.Wyvern.landFrom <- null
Talon.Wyvern.groundUntil <- 0.0
Talon.Wyvern.noTargetSince <- 0.0
Talon.Wyvern.actClip <- ""
Talon.Wyvern.actStart <- 0.0
Talon.Wyvern.actUntil <- 0.0
Talon.Wyvern.actTurnRate <- 0.0
Talon.Wyvern.actMove <- 0.0
Talon.Wyvern.actHitDone <- false
Talon.Wyvern.breathAim <- null
Talon.Wyvern.breathCooldownUntil <- 0.0
Talon.Wyvern.takeoffThenRetreat <- false
Talon.Wyvern.approachTries <- 0
Talon.Wyvern.descending <- false
Talon.Wyvern.actSteps <- null
Talon.Wyvern.groundSpeed <- 0.0
Talon.Wyvern.actDrift <- null      // root travel handed back by the clip (model space HU/s: x fwd, y left)
Talon.Wyvern.dodgeUntil <- 0.0
Talon.Wyvern.dodgeLog <- null
Talon.Wyvern.ledgeDive <- false
Talon.Wyvern.ledgeWalkUntil <- 0.0
Talon.Wyvern.actStepNext <- 0

Talon.Wyvern.IsPerching <- function() { return state == Talon.WyvernState.PERCH }

// The breath particles (the mapper's talon_wyvern_breath / _long; dragons: talon_dragon_breath / _long): one entity per jet
// per creature, parented to the model's `mouth` attachment (head bone, +X out of the mouth - pipeline/talon_attach.py),
// started / stopped with the breath (SetBreath). breathLong (decided when the breath starts) picks the long jet; the
// damage is as long as the jet playing (breathstream.nut StreamLength). Re-created when a round restart removed them.
Talon.Wyvern.breathFx <- null
Talon.Wyvern.breathFxLong <- null
Talon.Wyvern.breathLong <- false
Talon.Wyvern.BreathParticleName <- function(long)
{
    local T = Talon.Tuning
    local dragon = ("Dragon" in Talon) && (this instanceof Talon.Dragon)
    if (long) return dragon ? T.DRAGON_BREATH_PARTICLE_LONG : T.WYVERN_BREATH_PARTICLE_LONG
    return dragon ? T.DRAGON_BREATH_PARTICLE : T.WYVERN_BREATH_PARTICLE
}
Talon.Wyvern.BreathParticle <- function(on)
{
    if (!on)
    {
        foreach (fx in [breathFx, breathFxLong]) if (fx != null && fx.IsValid()) EntFireByHandle(fx, "Stop", "", 0.0, null, null)
        return
    }
    local name = BreathParticleName(breathLong)
    if (name == "") return
    if (breathLong)
    {
        if (breathFxLong == null || !breathFxLong.IsValid()) breathFxLong = Talon.Util.MouthParticle(body.model, name)
        if (breathFxLong != null) EntFireByHandle(breathFxLong, "Start", "", 0.0, null, null)
    }
    else
    {
        if (breathFx == null || !breathFx.IsValid()) breathFx = Talon.Util.MouthParticle(body.model, name)
        if (breathFx != null) EntFireByHandle(breathFx, "Start", "", 0.0, null, null)
    }
}

// Long jet for this breath? The target is farther than BREATH_LONG_FROM of the short jet's reach.
Talon.Wyvern.WantsLongBreath <- function()
{
    local T = Talon.Tuning
    if (BreathParticleName(true) == "" || target == null || !target.IsValid()) return false
    local shortLen = ParticleReach(BreathParticleName(false), StreamLengthDefault())
    return (target.GetOrigin() - MouthPos()).Length() > shortLen * T.BREATH_LONG_FROM
}

// Breath-only perches (roam 0, e.g. a pillar top) breathe further, down onto the ground.
Talon.Wyvern.BreathRange <- function()
{
    // never further than the flame reaches (the damage is the flame since 2026-10-07: breathstream.nut)
    local r = (perch.roam > 0.0) ? Talon.Tuning.GROUND_BREATH_RANGE : Talon.Tuning.PERCH_BREATH_RANGE
    local L = ParticleReach(BreathParticleName(false), StreamLengthDefault())
    local LL = ParticleReach(BreathParticleName(true), 0.0)          // the long jet, where there is one
    if (LL > L) L = LL
    return (L < r) ? L : r
}

// Each perch's way out, checked at round start (mapper 2026-10-10: a wyvern took off from a spire-top perch into a
// pocket under an overhang and circled there for the rest of the round): open sky PERCH_EXIT_UP straight above it, and
// a clear climbing line (clearance field: PERCH_EXIT_CLEAR of room from 40% of the way on - right beside the spire the
// room is always small) PERCH_EXIT_OUT out and PERCH_EXIT_RISE up in at least PERCH_EXIT_MIN_OPEN of
// 12 directions, inside the flight bounds. A perch failing either is logged and never used.
::Talon.PerchExits <- { blocked = 0 }
::Talon.PerchExits.LineClear <- function(a, b)
{
    local d = b - a
    local n = (d.Length() / Talon.Field.F.cell).tointeger() + 1
    local lo = 1.0e9
    for (local i = 0; i <= n; i++) { local c = Talon.Field.Clearance(a + d * (i.tofloat() / n)); if (c < lo) lo = c }
    return lo
}
::Talon.PerchExits.Check <- function()
{
    local T = Talon.Tuning
    blocked = 0
    if (!("perches" in Talon.Map)) return
    foreach (i, p in Talon.Map.perches)
    {
        local o = p.pos + Vector(0, 0, 200.0)
        local up = Talon.Util.Trace(o, o + Vector(0, 0, T.PERCH_EXIT_UP), null)
        local open = 0
        if (Talon.Field.F == null) open = 12
        else
            for (local k = 0; k < 12; k++)
            {
                local q = o + Talon.Util.YawVector(k * 30.0) * T.PERCH_EXIT_OUT + Vector(0, 0, T.PERCH_EXIT_RISE)
                if (!Talon.Util.InBounds(q, Talon.Map.boundsMins, Talon.Map.boundsMaxs)) continue
                // from 40% out: beside the spire top the room is always small (the take-off clip climbs that part)
                if (LineClear(o + (q - o) * 0.4, q) >= T.PERCH_EXIT_CLEAR) open++
            }
        p.exitOk <- up >= 1.0 && open >= T.PERCH_EXIT_MIN_OPEN
        if (!p.exitOk) blocked++
        Talon.Util.Log(format("perch %d at %s: %s (%s, %d of 12 ways out)", i, p.pos.tostring(), p.exitOk ? "ok" : "NO WAY OUT - not used",
            (up >= 1.0) ? "open above" : format("a ceiling %.0f above", up * T.PERCH_EXIT_UP), open))
    }
}

// Free perch near the target whose approach line fits the room. Returns an index or -1.
Talon.Wyvern.FindPerch <- function(t)
{
    local T = Talon.Tuning
    local U = Talon.Util
    if (!("perches" in Talon.Map)) return -1
    local tp = t.GetOrigin()
    local best = -1
    local bestD = 1.0e9
    foreach (i, p in Talon.Map.perches)
    {
        if (!Talon.Director.PerchFree(i)) continue
        if (("exitOk" in p) && !p.exitOk) continue          // no way out (PerchExits.Check)
        local d = U.Dist2D(p.pos, tp)
        if (d > T.PERCH_RANGE) continue
        local dir = U.YawVector(p.yaw)
        local behind = p.pos - dir * (T.PERCH_FINAL + T.LINEUP_DIST)
        if (!InsideBy(behind, T.RUN_FIT_MARGIN)) continue
        if (d < bestD) { bestD = d; best = i }
    }
    return best
}

Talon.Wyvern.BeginPerch <- function(idx, t)
{
    local T = Talon.Tuning
    local U = Talon.Util
    perchIdx = idx
    perch = Talon.Map.perches[idx]
    Talon.Director.ClaimPerch(idx, this)
    target = t
    PerchApproachSetup()
    Talon.Sound.On("roar", body.model, voicePitch)
    SetState(Talon.WyvernState.PERCH)
}

// the line-up + final approach onto `perch` (PERCH and the spire WATCH, watch.nut)
Talon.Wyvern.PerchApproachSetup <- function()
{
    local T = Talon.Tuning
    local U = Talon.Util
    runDir = U.YawVector(perch.yaw)
    runA = perch.pos - runDir * T.PERCH_FINAL        // start of the final approach
    runLen = T.PERCH_FINAL
    runZ = perch.pos.z + T.LAND_HOVER
    lineupPt = runA - runDir * T.LINEUP_DIST
    lineupPt = Vector(lineupPt.x, lineupPt.y, U.Clamp(runZ + T.PERCH_FINAL * T.APPROACH_SLOPE + 150.0, Talon.Map.minZ, Talon.Map.maxZ))
    perchPhase = "approach"
    approachTries = 0
    descending = false
    takeoffThenRetreat = false
    strafeUntil = Time() + T.PERCH_APPROACH_TIMEOUT
    orbitUntil = 0.0
    orbitTopZ = 0.0
    body.SetGoal(lineupPt)
    body.urgency = T.LINEUP_URGENCY      // cruise while lining up; the swoop comes on the final
    body.speedHold = true
    body.wander = false
}

// ---------- approach + landing ----------

Talon.Wyvern.UpdatePerchApproach <- function(now)
{
    local T = Talon.Tuning
    local U = Talon.Util
    local s = RunProgress()
    local lat = RunLateral()
    local runYaw = atan2(runDir.y, runDir.x) * 57.29578
    local headErr = fabs(U.AngleDiff(body.yaw, runYaw))
    if (perchPhase == "approach")
    {
        if (DescendFirst(lineupPt))
        {
            if (now >= strafeUntil) AbortPerch(now)
            return
        }
        // set every tick: a go-round from a botched final must not keep the landing-flare speed
        body.urgency = T.LINEUP_URGENCY
        // ...and not under the glide path: from below, a spire top is met side-on (the terrain alarm broke off
        // every such final); it climbs along the line-up first
        local onPath = body.pos.z >= runZ + U.Clamp(runLen - s, 0.0, runLen) * T.APPROACH_SLOPE - T.PERCH_FINAL_BELOW_PATH
        if (s < runLen * 0.5 && lat < T.LINEUP_LATERAL && headErr < T.LINEUP_HEADING && onPath)
        {
            perchPhase = "final"
            body.softWalls = false
            body.avoid = false            // the final glide aims at the ground on purpose
            body.floorZ = perch.pos.z - 50.0
        }
        else if (s < runLen * 0.5 && lat < T.LINEUP_LATERAL * 3.0)
        {
            local c = runA + runDir * (s + Carrot())
            body.SetGoal(Vector(c.x, c.y, lineupPt.z))
        }
        else body.SetGoal(lineupPt)
    }
    if (perchPhase == "final")
    {
        // carrot along the line, height on a glide slope down to just above the perch
        local c = runA + runDir * (s + Carrot())
        local z = runZ + U.Clamp(runLen - s, 0.0, runLen) * T.APPROACH_SLOPE
        body.SetGoal(Vector(c.x, c.y, z))
        // swoop in fast, flare hard (wings as airbrakes) close to the perch
        body.urgency = (U.Dist2D(body.pos, perch.pos) < T.PERCH_FLARE_DIST) ? T.PERCH_FLARE_URGENCY : T.PERCH_URGENCY
        if (U.Dist2D(body.pos, perch.pos) < T.TOUCHDOWN_DIST && body.pos.z < perch.pos.z + T.LAND_HOVER + 160.0)
        {
            Touchdown(now)
            return
        }
        if (s > runLen + 250.0 || lat > T.LINEUP_LATERAL * 2.5)
        {
            // botched final: go round once, then give up
            approachTries++
            body.floorZ = null
            body.avoid = true
            body.softWalls = true
            if (approachTries >= 2) { AbortPerch(now); return }
            body.urgency = T.LINEUP_URGENCY
            perchPhase = "approach"
            body.SetGoal(lineupPt)
        }
    }
    if (now >= strafeUntil) AbortPerch(now)
}

Talon.Wyvern.Touchdown <- function(now)
{
    Talon.Pacing.Flight("land", this, (state == Talon.WyvernState.WATCH) ? "spire" : "perch")
    TouchdownInner(now)
}
Talon.Wyvern.TouchdownInner <- function(now)
{
    body.kinematic = true
    landFrom = body.pos
    perchPhase = "land"
    PlayAct("land", 0.0)
}

Talon.Wyvern.AbortPerch <- function(now)
{
    Talon.Pacing.Flight("land", this, "aborted")
    AbortPerchInner(now)
}
Talon.Wyvern.AbortPerchInner <- function(now)
{
    LeavePerchCleanup()
    StartRecover(now)
}

Talon.Wyvern.LeavePerchCleanup <- function()
{
    if (perchIdx != -1) Talon.Director.ReleasePerch(perchIdx)     // (an index, or "w<i>" for a spire: watch.nut)
    perchIdx = -1
    perchPhase = ""
    body.kinematic = false
    body.floorZ = null
    body.avoid = true
    body.softWalls = true
}

// ---------- acts (one clip at a time on the ground) ----------

Talon.Wyvern.PlayAct <- function(name, moveSpeed)
{
    local c = Talon.IrvalClips[name]
    local now = Time()
    if (perchPhase == "ground" && state != Talon.WyvernState.WATCH) GroundStat(name, now)     // ground2.nut stats
    if (name == actClip && c.loop && now <= actUntil + 0.2)
    {
        // same looping clip already playing (idle, walk, run): carry on seamlessly instead of
        // restarting at frame 0 - only the act timing moves on by one cycle
        actStart = (now >= actUntil) ? actUntil : actStart
    }
    else
    {
        body.ForceClip(name, 0.0)
        actStart = now
    }
    actClip = name
    actUntil = actStart + c.dur
    actTurnRate = c.turn / c.dur        // in-place turn clips: the entity rotates instead
    // root travel removed at export is handed back here (model space, per second)
    local hasDrift = fabs(c.dx) + fabs(c.dy) > 1.0
    actDrift = hasDrift ? Vector(c.dx / c.dur, c.dy / c.dur, 0.0) : null
    actMove = hasDrift ? 0.0 : moveSpeed
    actHitDone = false
    actSteps = (name in Talon.StepTimes) ? Talon.StepTimes[name] : null
    actStepNext = 0
    ActAudio(name)
}

// One-off sounds when an act starts. Footsteps are timed in StepAudio.
Talon.Wyvern.ActAudio <- function(name)
{
    local T = Talon.Tuning
    local m = body.model
    if (name in Talon.MeleeMoves) { if (RandomFloat(0.0, 1.0) < T.MELEE_ROAR_CHANCE) Talon.Sound.On("roar", m, voicePitch, 0.9) }
    else if (name in Talon.BreathMoves) Talon.Sound.On("breath", m, voicePitch)          // inhale before the fire
    else if (name == "idle" || name == "idle_jitter") { if (RandomFloat(0.0, 1.0) < T.PURR_CHANCE) Talon.Sound.On("purr", m, voicePitch) }
    else if (name == "takeoff") { SetWings(true) }
    else if (name == "take_off_fast") { SetWings(true); Talon.Sound.On("scream", m, voicePitch) }
    else if (name == "land") { SetWings(true) }
}

Talon.Wyvern.StepAudio <- function(now)
{
    if (actSteps == null) return
    local f = ActFrac(now)
    while (actStepNext < actSteps.len() && f >= actSteps[actStepNext])
    {
        if (actClip == "land")
        {
            SetWings(false)
            Talon.Sound.On("quake", body.model)        // touchdown impact
        }
        Talon.Sound.On("step", body.model)
        // running footfalls shake the ground near players (GROUND_V2; a shake costs nothing to look at)
        if (Talon.Tuning.GROUND_V2 && (actClip == "run_forward" || actClip == "run_turn_left" || actClip == "run_turn_right"))
        {
            local h = Talon.Util.NearestHuman(body.pos)
            if (h != null && (h.GetOrigin() - body.pos).Length() < Talon.Tuning.GROUND2_RUN_SHAKE[3])
            { Talon.Util.Shake(body.pos, Talon.Tuning.GROUND2_RUN_SHAKE); Talon.Ground2Count("shake") }
        }
        actStepNext++
    }
}

Talon.Wyvern.ActFrac <- function(now)
{
    local d = actUntil - actStart
    return (d > 0.0) ? (now - actStart) / d : 1.0
}

// ---------- ground (maul) ----------

Talon.Wyvern.Melee <- function(move)
{
    local T = Talon.Tuning
    local U = Talon.Util
    local facing = body.yaw + move.side
    local dmg = T[move.dmg]
    foreach (h in U.HumansAlive())
    {
        local o = h.GetOrigin()
        if (fabs(o.z - body.pos.z) > 160.0) continue
        if (U.Dist2D(o, body.pos) > move.reach) continue
        if (fabs(U.AngleDiff(facing, U.YawTo(body.pos, o))) > move.arc) continue
        if (Talon.Util.Trace(body.pos + Vector(0, 0, 60), o + Vector(0, 0, 40), hitbox) < 1.0) continue   // no hits through walls
        h.TakeDamage(dmg, 128, body.model)        // 128 = DMG_CLUB
        Talon.Pack.NoteHit(h, body.model)
        local away = U.YawVector(U.YawTo(body.pos, o))
        h.SetAbsVelocity(away * move.knock + Vector(0, 0, move.knock * 0.5))
    }
}

Talon.Wyvern.GroundBreath <- function(now, move)
{
    local T = Talon.Tuning
    local U = Talon.Util
    local f = ActFrac(now)
    local on = f >= move.from && f <= move.to
    SetBreath(on)
    if (!on || now < nextBurn) return
    nextBurn = now + T.FIRE_TICK
    // the visible flame (breathstream.nut); its front grows over the breath window
    local front = U.Clamp((f - move.from) / (move.to - move.from) * 1.6, 0.15, 1.0)
    StreamBurn(id + ":g" + actStart, BreathCap(), T.GROUND_BREATH_DPS, front, true)      // per breath act
}

// Living CTs inside the forward breath cone and range.
Talon.Wyvern.HumansInBreathCone <- function()
{
    local U = Talon.Util
    local n = 0
    foreach (h in U.HumansAlive())
    {
        local o = h.GetOrigin()
        if (U.Dist2D(o, body.pos) > BreathRange()) continue
        if (fabs(U.AngleDiff(body.yaw, U.YawTo(body.pos, o))) <= Talon.Tuning.GROUND_BREATH_ARC * 1.5) n++
    }
    return n
}

// ---------- dodges (jump_1 = hop left 559, jump_2 = hop right 559, measured) ----------

// Hop away from `threat` if a hop lands inside the perch, on level ground, with nothing in the way.
Talon.Wyvern.GroundDodge <- function(threat, why)
{
    local T = Talon.Tuning
    local U = Talon.Util
    if (terrR <= 0.0) return false
    local best = null
    local bestScore = -1.0e9
    foreach (clip in ["jump_1", "jump_2"])
    {
        local c = Talon.IrvalClips[clip]
        local land = body.pos + U.YawVector(body.yaw) * c.dx + U.YawVector(body.yaw + 90.0) * c.dy
        if (Talon.Util.Trace(body.pos + Vector(0, 0, 60), land + Vector(0, 0, 60), hitbox) < 1.0) continue
        if (PathWalkable(body.pos, land) == null) continue      // lands on walkable ground in the territory
        local score = (threat != null) ? (land - threat).Length() : RandomFloat(0.0, 1.0)
        if (score > bestScore) { bestScore = score; best = clip }
    }
    if (best == null) return false
    SetBreath(false)
    PlayAct(best, 0.0)
    dodgeUntil = Time() + T.DODGE_COOLDOWN
    if (dodgeLog == null) dodgeLog = []
    dodgeLog.append(Time())
    if (Talon.DEBUG) Talon.Util.Log("wyv" + id + ": dodge " + best + " (" + why + ")")
    return true
}

// Crowding humans, zombies at the perch, or a grenade: hop away (zombies twice in a row: leave).
Talon.Wyvern.CheckDodgeThreats <- function(now)
{
    local T = Talon.Tuning
    local U = Talon.Util
    if (terrR <= 0.0) return false
    local crowd = 0
    local cx = 0.0
    local cy = 0.0
    local zombie = null
    foreach (h in U.HumansAlive())          // (shared per-tick lists, not a player scan per wyvern: r2 m9)
    {
        local o = h.GetOrigin()
        if (fabs(o.z - body.pos.z) > 150.0 || U.Dist2D(o, body.pos) >= T.CROWD_RADIUS) continue
        crowd++; cx += o.x; cy += o.y
    }
    foreach (z in U.ZombiesAlive())
    {
        local o = z.GetOrigin()
        if (fabs(o.z - body.pos.z) <= 150.0 && U.Dist2D(o, body.pos) < T.ZOMBIE_DODGE_RADIUS) zombie = o
    }
    local nade = Entities.FindByClassnameWithin(null, "hegrenade_projectile", body.pos, T.GRENADE_DODGE_RADIUS)
    if (nade != null) return GroundDodge(nade.GetOrigin(), "grenade")
    if (zombie != null)
    {
        // second zombie scare within a few seconds: the perch is overrun - leave
        local recent = 0
        if (dodgeLog != null) foreach (t in dodgeLog) if (now - t < T.DODGE_LEAVE_WINDOW) recent++
        if (recent >= 2) { StartTakeoff(false); return true }
        return GroundDodge(zombie, "zombies")
    }
    // a group is normal in ZE: hop out of it only after it has struck (ground.nut beat), or under heavy fire
    if (crowd >= T.CROWD_COUNT && ((beatPending || now < beatUntil) && burst2 >= T.CROWD_DODGE_DAMAGE || burst2 >= T.BACKOFF_DAMAGE)) return GroundDodge(Vector(cx / crowd, cy / crowd, body.pos.z), "crowded")
    return false
}

// GROUND_V2: a bite / claw / tail / breath / pounce under way is never cut by a dodge or a flinch (mapper 2026-10-10:
// dodges cut its own attacks 0.02 s in)
Talon.Wyvern.AttackLocked <- function()
{
    return Talon.Tuning.GROUND_V2 && ((actClip in Talon.MeleeMoves) || (actClip in Talon.BreathMoves)) && Time() < actUntil
}

// Ground reaction to damage: a burst interrupts the current act with a hit react (an attack
// cut before its strike frame never lands); sustained fire may make it guard toward the
// nearest human instead. Returns true if it reacted.
Talon.Wyvern.GroundFlinch <- function(now)
{
    local T = Talon.Tuning
    local U = Talon.Util
    if (AttackLocked()) return false                     // a strike under way is never cut (it reacts once it lands)
    local reacting = actClip.find("hitreact") != null || actClip.find("hit_react") != null || actClip.find("guard_") == 0
        || actClip == "jump_1" || actClip == "jump_2"
    if (reacting) return false
    if (burst1 >= T.GROUND_FLINCH_BURST)
    {
        local h = Talon.Util.NearestHuman(body.pos)
        if (now >= dodgeUntil && RandomFloat(0.0, 1.0) < T.DODGE_ON_BURST_CHANCE
            && GroundDodge((h != null) ? h.GetOrigin() : null, "burst " + burst1)) return true
        SetBreath(false)
        PlayAct((RandomInt(0, 1) == 0) ? "hitreact_1" : "hit_react_2", 0.0)
        if (T.GROUND_V2) actUntil = actStart + T.GROUND2_FLINCH_CUT       // a flinch, not a 3 s stagger
        if (Talon.DEBUG) Talon.Util.Log("wyv" + id + ": hit react, burst " + burst1)
        return true
    }
    if (T.GROUND_V2) return GuardFront(now)              // ground2.nut: a guard with a reason, then a charge
    // guarding is occasional: never mid-rush or mid-combo, and not again for GUARD_COOLDOWN
    // (steady fire otherwise feeds the predator's answers: turning on the shooter, backing off)
    if (burst2 >= T.GUARD_TRIGGER && now >= guardReadyAt && gMode != "PRESS" && gMode != "RUSH"
        && RandomFloat(0.0, 1.0) < T.GUARD_CHANCE && !(actClip in Talon.MeleeMoves))
    {
        guardReadyAt = now + T.GUARD_COOLDOWN
        local h = Talon.Util.NearestHuman(body.pos)
        local left = (h != null) && U.AngleDiff(body.yaw, U.YawTo(body.pos, h.GetOrigin())) > 0.0
        SetBreath(false)
        PlayAct(left ? "guard_left" : "guard_right", 0.0)
        if (Talon.DEBUG) Talon.Util.Log("wyv" + id + ": guard, 2 s damage " + burst2)
        return true
    }
    return false
}

// Distance to a drop of LEDGE_MIN_DROP or more straight ahead (null if none within `maxDist`).
Talon.Wyvern.LedgeAhead <- function(maxDist)
{
    local T = Talon.Tuning
    local fwd = Talon.Util.YawVector(body.yaw)
    for (local d = 60.0; d <= maxDist; d += 40.0)
    {
        local q = body.pos + fwd * d
        if (Talon.Util.Trace(body.pos + Vector(0, 0, 60), q + Vector(0, 0, 60), hitbox) < 1.0) return null   // wall first
        if (body.pos.z - Talon.Fire.GroundZ(q + Vector(0, 0, 60)) >= T.LEDGE_MIN_DROP) return d
    }
    return null
}

Talon.Wyvern.StartTakeoff <- function(retreat)
{
    local T = Talon.Tuning
    takeoffThenRetreat = retreat
    SetBreath(false)
    perchPhase = "takeoff"
    ledgeDive = false
    // a rooftop / ledge in front: walk to the edge and dive off instead of a standing take-off
    local edge = (RandomFloat(0.0, 1.0) < T.LEDGE_DIVE_CHANCE) ? LedgeAhead(perch.roam + T.LEDGE_DIVE_FROM) : null
    if (edge != null)
    {
        ledgeDive = true
        ledgeWalkUntil = Time() + T.LEDGE_WALK_MAX_SECONDS
        if (edge <= T.LEDGE_DIVE_FROM) PlayAct("dive_from_ledge", 0.0)
        else PlayAct(retreat ? "run_forward" : "walk_forward", retreat ? T.RUN_GROUND_SPEED : T.WALK_GROUND_SPEED)
        if (Talon.DEBUG) Talon.Util.Log("wyv" + id + ": ledge dive-off (edge " + edge.tointeger() + " ahead)")
        return
    }
    PlayAct(retreat ? "take_off_fast" : "takeoff", 0.0)
}

Talon.Wyvern.FinishTakeoff <- function(now)
{
    local T = Talon.Tuning
    local dived = actClip == "dive_from_ledge"
    local rise = Talon.IrvalClips[actClip].rise          // root height change the clip ends with
    local start = body.pos + Vector(0, 0, rise)
    LeavePerchCleanup()
    ledgeDive = false
    body.pos = start
    body.speed = (dived ? T.LEDGE_DIVE_SPEED : T.TAKEOFF_SPEED) * body.SpeedScale()
    body.gamma = dived ? -T.LEDGE_DIVE_ANGLE : T.CLIMB_CLIP_ANGLE
    body.flapping = !dived                                // a dive-off glides out of the drop
    body.ledgeDiving = dived                              // ...on dive_loop, which only follows dive_from_ledge
    body.beatPhase = T.BEAT_TOP
    body.beatsThisBurst = 0
    body.curClip = ""
    body.model.SetAbsOrigin(start)
    if (takeoffThenRetreat) Retreat()
    else if (state == Talon.WyvernState.WATCH) WatchTakeoffDone(now)      // watch.nut: the ambush, or on its way
    else StartRecover(now)
}

Talon.Wyvern.UpdatePerch <- function(now, dt)
{
    local T = Talon.Tuning
    local U = Talon.Util
    if (perchPhase == "approach" || perchPhase == "final") { UpdatePerchApproach(now); return }

    // ---- kinematic phases ----
    StepAudio(now)
    if (perchPhase == "land")
    {
        local f = U.Clamp((now - actStart) / T.LAND_SLIDE, 0.0, 1.0)
        local p = landFrom + (Vector(perch.pos.x, perch.pos.y, landFrom.z) - landFrom) * f
        body.SetGround(Vector(p.x, p.y, perch.pos.z), body.yaw + U.AngleDiff(body.yaw, perch.yaw) * f)
        if (now >= actUntil && state == Talon.WyvernState.WATCH)
        {
            perchPhase = "ground"
            BeginWatchGround(now)           // watch.nut: a spire top, not a hunting ground
            return
        }
        if (now >= actUntil)
        {
            perchPhase = "ground"
            BeginGround(now)                // ground.nut: territory, attention, assess
            Talon.Pack.OnGrounded(this)     // PEAK: a partner may come to overwatch
            groundSpeed = 0.0
            groundUntil = now + RandomFloat(T.MAUL_MIN_SECONDS, T.MAUL_MAX_SECONDS)
            noTargetSince = 0.0
            ChooseGroundAct(now)
        }
        return
    }

    // rotation + travel baked out of the clips are applied to the entity here
    local yaw = body.yaw + actTurnRate * dt
    local p = body.pos
    // no snapping: walking / stalking / idling turn gradually toward the focus (ground.nut)
    if (perchPhase == "ground" && (actClip in Talon.SteerActs))
    {
        local watching = state == Talon.WyvernState.WATCH
        local fp = watching ? watchLookAt : FacePoint()
        if (fp != null)
        {
            local r = ((watching && watchStrike != null) ? T.WATCH_STRIKE_TURN : Talon.SteerActs[actClip]) * dt
            yaw += U.Clamp(U.AngleDiff(yaw, U.YawTo(p, fp)), -r, r)
        }
    }
    // ground speed ramps (no instant stop/start between run, walk and attacks)
    groundSpeed = U.Approach(groundSpeed, actMove, T.GROUND_ACCEL * dt)
    local fwd = U.YawVector(yaw)
    local step = fwd * (groundSpeed * dt)
    if (actDrift != null)
    {
        local left = U.YawVector(yaw + 90.0)
        step = step + fwd * (actDrift.x * dt) + left * (actDrift.y * dt)
    }
    if (step.x != 0.0 || step.y != 0.0)
    {
        local next = p + step
        if (actClip == "dive_from_ledge" || ledgeDive) p = next      // to / off the edge on purpose
        else if (g2Leaping && (actClip == "sprint_to_jump_1" || actClip == "sprint_to_jump_2"))
        {
            // a gap leap (ground2.nut Leap): across in an arc, onto the far side's ground at the end
            local f = ActFrac(now)
            p = Vector(next.x, next.y, g2LeapFrom.z + (g2LeapTo.z - g2LeapFrom.z) * f + sin(f * 3.14159) * T.GROUND2_LEAP_ARC)
        }
        else
        {
            // on the real ground, inside the territory, no walking off ledges or up walls
            local q = GroundStep(p, next)
            if (q == null && (actClip == "jump_1" || actClip == "jump_2"))       // hops were path-checked
                q = Vector(next.x, next.y, Talon.Fire.GroundZ(Vector(next.x, next.y, p.z + 20.0)))
            if (q != null) { p = q; blockedSince = 0.0 }
            else
            {
                groundSpeed = 0.0
                if (blockedSince == 0.0) blockedSince = now
            }
        }
    }
    else blockedSince = 0.0
    body.SetGround(p, yaw)

    if (perchPhase == "takeoff")
    {
        if (ledgeDive && actClip != "dive_from_ledge")
        {
            // walking to the edge: dive once it is close (or give up after a while)
            local edge = LedgeAhead(T.LEDGE_DIVE_FROM)
            if (edge != null) PlayAct("dive_from_ledge", 0.0)
            else if (now >= ledgeWalkUntil) { ledgeDive = false; PlayAct(takeoffThenRetreat ? "take_off_fast" : "takeoff", 0.0) }
            else if (now >= actUntil) PlayAct(actClip, actMove)
            return
        }
        if (now >= actUntil) FinishTakeoff(now)
        return
    }

    if (state == Talon.WyvernState.WATCH) { UpdateWatchGround(now); return }     // watch.nut

    // ground: dodge out of a crowd / away from zombies or a grenade
    if (now >= dodgeUntil && actClip != "jump_1" && actClip != "jump_2" && !AttackLocked() && CheckDodgeThreats(now)) return

    // ground: strikes, breath, next act
    if (actClip in Talon.MeleeMoves)
    {
        local m = Talon.MeleeMoves[actClip]
        if (!actHitDone && ActFrac(now) >= m.hit) { actHitDone = true; Melee(m) }
    }
    else if (actClip in Talon.BreathMoves) GroundBreath(now, Talon.BreathMoves[actClip])
    else SetBreath(false)

    if (now >= actUntil) ChooseGroundAct(now)
}
