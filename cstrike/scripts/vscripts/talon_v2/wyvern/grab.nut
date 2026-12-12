// ============================================================
// talon/wyvern/grab.nut - GRAB state: swoop on a lone human, carry, drop
//
// Adds methods to Talon.Wyvern (included after brain.nut, before any wyvern exists).
// Phases (`grabPhase`):
//   lineup - scream (the telegraph), line up behind the target
//   dive   - accelerating swoop that tracks the target (it can dodge); catch on contact
//   carry  - player held with MOVETYPE_NONE + position + velocity every tick (proof test:
//            "none_vel"; parenting dropped players into the void - never parent players).
//            Mouse and buttons stay live, so the carried player can still shoot it.
//            Shoot-to-release: GRAB_RELEASE_DAMAGE within 2 s makes it let go.
//   -> released above a drop node from Talon.Map.drops: { pos, lethal, height }
//      Survivable drops are preferred early in the round (lethal only after lethalAfter s).
// Every exit path calls ReleaseCarried(): a player is never left with MOVETYPE_NONE.
// Geometry safety (critic r1 C1): the catch needs line of sight + a clear pull-up path, every
// carry move is traced (feet/waist/head) and a blocked move releases the player where they
// last were - so a player is never placed inside solid. Release-by-shooting only counts
// damage taken after the catch.
// ============================================================

Talon.Wyvern.grabPhase <- ""
Talon.Wyvern.grabOutcome <- null       // how this grab attempt ended (GrabEnd) - null while it runs
Talon.Wyvern.afterDescentGiven <- false // the line-up's extra time after a descent: once per attempt
Talon.Wyvern.diveFeat <- null          // this attempt's grab-net features (TELEMETRY_DIVES), written by GrabEnd
Talon.Wyvern.carryCrouch <- false      // a re-armed dodge window keeps a crouch from the old one (DodgeWindowCheck)
Talon.Wyvern.secondPass <- false       // this grab already came round once after a dodge (GRAB_SECOND_PASS)
Talon.Wyvern.dodgeOpenAt <- 0.0        // when this dive's dodge window opened (the flash) - 0: not yet
Talon.Wyvern.lineupMiss <- null       // line-up check failures by kind (ticks) - for the no-line outcome
Talon.Wyvern.carried <- null
Talon.Wyvern.dropNode <- null
Talon.Wyvern.carryStart <- 0.0
Talon.Wyvern.lastCarryPos <- null
Talon.Wyvern.carryTuck <- 0.0          // the carried player lifted this far up under the belly (CarryTick: a tight spot)
Talon.Wyvern.carryTucks <- 0           // ticks a tuck saved a carry (stats)
Talon.Wyvern.carryResearchAt <- 0.0    // past the set-down deadline: next search for survivable ground
Talon.Wyvern.carryStallSince <- 0.0    // the carried player held in place since (CarryTick stall), 0 = not
Talon.Wyvern.carryStalls <- 0          // stalls that ended with the player back under the claws (stats)
Talon.Wyvern.carryRejoinFrom <- null   // after a stall: pulled back from here...
Talon.Wyvern.carryRejoinAt <- 0.0      // ...starting now
Talon.Wyvern.lastTargetPos <- null
Talon.Wyvern.targetVel <- null
Talon.Wyvern.catchFrom <- null
Talon.Wyvern.carriedIdx <- -1
Talon.Wyvern.losLostSince <- 0.0
Talon.Wyvern.grabClosest <- 1.0e9     // telemetry: the dive's closest pass (claws to target)
Talon.Wyvern.crouchSince <- -1.0       // the target crouched at this time (-1 standing; 0 crouched since before the grab)
Talon.Wyvern.crouchDodged <- false     // the claws were in reach but over a freshly crouched target (a dodge)

// Straight move of a player's origin from a to b clear of world geometry? (feet, waist, head)
// Every grab attempt ends with exactly one outcome (mapper 2026-10-14: why dives miss): telemetry "flight grab <why>".
// caught / no-line (never lined up) / lost-sight / missed closest N (passed or timed out) / target-dead /
// target-infected / target-gone / protect-last / descend-timeout / alarm (the terrain alarm, brain.nut) / other
Talon.Wyvern.GrabEnd <- function(why)
{
    if (grabOutcome != null) return
    grabOutcome = why
    Talon.Pacing.Flight("grab", this, why)
    if (diveFeat != null)
    {
        ::TALON_DIVE_SERIAL <- (("TALON_DIVE_SERIAL" in getroottable()) ? TALON_DIVE_SERIAL : 0) + 1
        local s = format("d %d %d", TALON_DIVE_SERIAL, why.find("caught") == 0 ? 1 : 0)
        foreach (x in diveFeat) s += format(" %.3f", x)
        Talon.Pacing.DiveLine(s + " " + why)
        diveFeat = null
    }
}

// The dodge window (GRAB_DODGE_WINDOW, mapper 2026-10-14): the flash when the claws are the window's length out at the
// dive's top speed (+ the catch distance) - in the dive, or already lining up when flying at the target in sight.
Talon.Wyvern.DodgeWindowCheck <- function(now, lineup)
{
    local T = Talon.Tuning, U = Talon.Util
    if (T.GRAB_DODGE_WINDOW <= 0.0 || target == null || !target.IsValid()) return
    // still lining up when the window has long closed (a slow line-up after an early flash): re-armed - the dive gets a
    // flash of its own. A crouch from the old window still held counts in the new one (they did react).
    if (lineup && dodgeOpenAt > 0.0 && now - dodgeOpenAt > T.GRAB_DODGE_WINDOW + T.GRAB_DODGE_REARM)
    {
        carryCrouch = crouchSince >= dodgeOpenAt && crouchSince <= dodgeOpenAt + T.GRAB_DODGE_WINDOW
        dodgeOpenAt = 0.0
    }
    if (dodgeOpenAt > 0.0) return
    local tp = target.GetOrigin()
    local c0 = body.pos - Vector(0, 0, T.CARRY_HANG)
    if (U.Dist2D(c0, tp) > T.GRAB_DODGE_WINDOW * T.GRAB_DODGE_SPEED + T.GRAB_CATCH_DIST) return
    if (lineup && (descending || fabs(U.AngleDiff(body.yaw, U.YawTo(body.pos, tp))) >= T.GRAB_APPROACH_CONE
        || Talon.Util.Trace(body.pos + Vector(0, 0, 60), tp + Vector(0, 0, 48), hitbox) < 1.0)) return
    dodgeOpenAt = now
    if (carryCrouch && crouchSince > 0.0) crouchSince = now      // (still down from the old window)
    carryCrouch = false
    Talon.Util.SixthSense(target)
    if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: dodge window open (%.1f s, %s) - flash on player %d", id, T.GRAB_DODGE_WINDOW, lineup ? "lining up" : "diving", target.entindex()))
}

// How far (u) the claws must still be from the catch when a dive starts, so they can't come before the window closes:
// the window's length at top speed - or what is left of it, once it is open.
Talon.Wyvern.DodgeTimeLeft <- function(now)
{
    local T = Talon.Tuning
    local left = (dodgeOpenAt > 0.0) ? T.GRAB_DODGE_WINDOW - (now - dodgeOpenAt) : T.GRAB_DODGE_WINDOW
    return (left > 0.0) ? left * T.GRAB_DODGE_SPEED : 0.0
}

// After a dodge (mapper 2026-10-14): round once more at the same player - a new line from where it is, the scream, and a
// whole new dodge window. Still crouched from the first = seen: they stand and crouch again in the new window.
// A new attempt in the outcomes (its own GrabEnd). False: no line from here - it recovers as before.
Talon.Wyvern.SecondPass <- function(now)
{
    local T = Talon.Tuning
    if (target == null || !target.IsValid()) return false
    local tp = target.GetOrigin()
    local nOpen = GrabCandidates(tp).len()
    local line = GrabLine(tp, null)
    if (line == null) return false
    SetGrabLine(line, tp)
    secondPass = true
    grabPhase = "lineup"
    grabOutcome = null
    lineupMiss = {}
    dodgeOpenAt = 0.0
    afterDescentGiven = false
    carryCrouch = false
    crouchDodged = false
    crouchSince = (target.GetBoundingMaxs().z < T.GRAB_CROUCH_HEIGHT) ? 0.0 : -1.0     // still down: seen
    descending = false
    reanchorAt = now + T.GRAB_REANCHOR_EVERY
    strafeUntil = now + T.GRAB_SECOND_PASS_TIME
    lastTargetPos = null
    targetVel = null
    body.softWalls = true                     // (the dive had them off)
    body.avoid = true
    body.floorZ = null
    body.agility = 1.0
    body.urgency = T.LINEUP_URGENCY
    body.SetGoal(lineupPt)
    diveFeat = (T.TELEMETRY_DIVES && T.TELEMETRY) ? GrabFeatures(line, target, tp, nOpen) : null
    Talon.Sound.On("scream", body.model, voicePitch)
    if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: dodged - coming round at player %d", id, target.entindex()))
    return true
}

Talon.Wyvern.PlayerPathClear <- function(a, b)
{
    foreach (zoff in [8.0, 36.0, 66.0])
    {
        local o = Vector(0, 0, zoff)
        if (Talon.Util.Trace(a + o, b + o, hitbox) < 1.0) return false
    }
    return true
}

// Hang point under the claws for the carried player.
Talon.Wyvern.HangPoint <- function()
{
    return body.pos - Vector(0, 0, Talon.Tuning.CARRY_HANG) + Talon.Util.YawVector(body.yaw) * Talon.Tuning.CARRY_FORWARD
}

// Damage taken since the catch, within the last 2 s (shoot-to-release).
Talon.Wyvern.CarryDamage <- function(now)
{
    local sum = 0
    foreach (e in dmgLog) if (e[0] >= carryStart && now - e[0] <= 2.0) sum += e[1]
    return sum
}

// Living CT with no other living CT within GRAB_LONE_RADIUS, not already carried.
Talon.Wyvern.IsLone <- function(t)
{
    local o = t.GetOrigin()
    foreach (h in Talon.Util.HumansAlive())
    {
        if (h == t) continue
        if ((h.GetOrigin() - o).Length() < (Talon.Bridge.active ? Talon.Tuning.BRIDGE_LONE_RADIUS : Talon.Tuning.GRAB_LONE_RADIUS)) return false
    }
    return !Talon.Director.IsCarried(t)
}

// Drop node for this target, honouring the "survivable early" rule. null if none.
Talon.Wyvern.senseAt <- 0.0     // a grab dive's sixth-sense flash, due on the next think (0 = none)

Talon.Wyvern.PickDrop <- function(t)
{
    if (Talon.Bridge.active) { local bd = Talon.Bridge.Drop(t); if (bd != null) return bd }     // off the bridge, into the void
    local T = Talon.Tuning
    local o = t.GetOrigin()
    local lethalOk = ("lethalAfter" in Talon.Map) && Time() - Talon.Director.roundStart >= Talon.Map.lethalAfter
        && !Talon.Director.Protects(T.LETHAL_PROTECT_LAST)                        // no lethal drops near the end
    local wantLethal = lethalOk && RandomFloat(0.0, 1.0) < Talon.Map.lethalChance
    // breadcrumbs (core/crumbs.nut, mapper 2026-10-09): back to where this human stood ~CRUMB_BACK s ago under open
    // sky; no crumb = no survivable grab
    if (!wantLethal && T.CRUMB_DROPS) return Talon.Crumbs.Drop(t)
    // a map with a route: survivable drops never go forward along the round (core/route.nut; none fits = no grab)
    local sp = Talon.Route.Progress(o, null, t)
    if (sp == null && Talon.Route.pts != null) sp = Talon.Route.Progress(o, T.ROUTE_SURROUND_NEAR, t)     // a ledge / rim off the line
    // the map's holds (core/holds.nut): back to the last opened hold, within reach and never ahead of the human
    if (!wantLethal) { local hd = Talon.Holds.Drop(o, sp); if (hd != null) return hd }
    if (!wantLethal && sp != null) return Talon.Route.Drop(sp, o, T.GRAB_DROP_MIN, T.GRAB_DROP_MAX)
    // a map with a route, but this human is nowhere near it: its progress is unknown, so no survivable drop can be
    // shown not to be forward - no grab (critic r4 H1: the old nearest-node fallback could drop them ahead)
    if (!wantLethal && Talon.Route.pts != null) return null
    if (!("drops" in Talon.Map)) return null
    local best = null
    local bestD = 1.0e9
    foreach (d in Talon.Map.drops)
    {
        if (d.lethal != wantLethal) continue
        local dist = Talon.Util.Dist2D(d.pos, o)
        if (dist < T.GRAB_DROP_MIN || dist > T.GRAB_DROP_MAX) continue
        if (dist < bestD) { bestD = dist; best = d }
    }
    return best
}

Talon.Wyvern.anchorPos <- null
Talon.Wyvern.reanchorAt <- 0.0

// A dive line onto tp: [dir, start]. Tries `prefer` (a direction, e.g. the current line's), then the side the wyvern
// comes from, turned +-45/90/135, the reverse. The dive start must SEE tp and the line-up point the dive start:
// among walkways and bridges an unchecked line put the dive behind geometry and it aborted at once (real map,
// 2026-10-07). null = no clear line.
Talon.Wyvern.GrabLine <- function(tp, prefer)
{
    local T = Talon.Tuning
    local U = Talon.Util
    local tz = tp + Vector(0, 0, 48)
    local hz = tp.z + T.CARRY_HANG + 20.0 + T.GRAB_LINEUP_HEIGHT
    local yaw0 = U.YawTo(body.pos, tp)
    local dirs = []
    if (prefer != null) dirs.append(prefer)
    foreach (da in [0.0, 45.0, -45.0, 90.0, -90.0, 135.0, -135.0, 180.0]) dirs.append(U.YawVector(yaw0 + da))
    foreach (dir in dirs)
    {
        local a = tp - dir * T.GRAB_LEAD
        if (!InsideBy(a, T.RUN_FIT_MARGIN)) continue
        local la = Vector(a.x, a.y, hz)
        if (Talon.Util.Trace(la, tz, hitbox) < 1.0) continue
        local lp = a - dir * T.LINEUP_DIST
        if (Talon.Util.Trace(Vector(lp.x, lp.y, hz), la, hitbox) < 1.0) continue
        return [dir, a]
    }
    return null
}

Talon.Wyvern.SetGrabLine <- function(line, tp)
{
    local T = Talon.Tuning
    runDir = line[0]
    runA = line[1]
    runLen = T.GRAB_LEAD
    runZ = tp.z + T.CARRY_HANG + 20.0
    lineupPt = runA - runDir * T.LINEUP_DIST
    lineupPt = Vector(lineupPt.x, lineupPt.y, Talon.Util.Clamp(runZ + T.GRAB_LINEUP_HEIGHT, Talon.Map.minZ, Talon.Map.maxZ))
    anchorPos = tp
}

// Lining up on a MOVING target: the line follows where it will be when the wyvern gets there (route walkers move
// on ~240 u/s; a line fixed where they stood timed out lining up on empty bridge - 0 of 6 on bridges, 2026-10-07)
Talon.Wyvern.ReanchorGrabLine <- function(now)
{
    local T = Talon.Tuning
    local U = Talon.Util
    local tp = target.GetOrigin()
    local dt = FrameTime()
    if (lastTargetPos != null && dt > 0.0)
    {
        local v = (tp - lastTargetPos) * (1.0 / dt)
        targetVel = (targetVel == null) ? v : targetVel + (v - targetVel) * 0.2
    }
    lastTargetPos = tp
    if (now < reanchorAt || targetVel == null) return
    reanchorAt = now + T.GRAB_REANCHOR_EVERY
    if (T.GRAB_LINEUP_V2 && grabPhase == "lineup" && !descending && RunLateral() >= T.LINEUP_LATERAL * 2.0)
    {
        // far off the line: if it is flying at the target from far enough out, the line from here (it is on it)
        local d = U.Dist2D(body.pos, tp)
        local toYaw = U.YawTo(body.pos, tp)
        if (d >= T.GRAB_LEAD - T.GRAB_LEAD * 0.6 + T.LINEUP_LATEST_BEFORE_TARGET && fabs(U.AngleDiff(body.yaw, toYaw)) < T.GRAB_APPROACH_CONE)
        {
            local line = GrabLine(tp, U.YawVector(toYaw))
            if (line != null) { SetGrabLine(line, tp); return }
        }
    }
    local eta = U.Clamp(((runA - body.pos).Length() + runLen) / ((body.speed > 1.0) ? body.speed : 1.0), 0.0, T.GRAB_REANCHOR_MAX_LEAD)
    local pred = tp + Vector(targetVel.x, targetVel.y, 0.0) * eta
    if (U.Dist2D(pred, anchorPos) < T.GRAB_REANCHOR_MOVE) return
    // the predicted spot must be standing room the target can see from here (not over the bridge's edge)
    if (Talon.Util.Trace(tp + Vector(0, 0, 48), pred + Vector(0, 0, 48), hitbox) < 1.0) pred = tp
    local line = GrabLine(pred, runDir)
    if (line != null) SetGrabLine(line, pred)
}

Talon.Wyvern.BeginGrab <- function(t)
{
    local T = Talon.Tuning
    local U = Talon.Util
    if (Talon.Director.grabsActive() >= T.GRAB_MAX_ACTIVE) return false
    // a front-runner draws strafes / hovers, not grabs (mapper 2026-10-14): the grab goes to another human in sight - a
    // loner first, then the farthest out of the crowd - or, nobody, this wyvern attacks the front-runner another way
    if (T.ATTACK_FRONTRUNNER_WEIGHT != 1.0 && Talon.Director.IsFrontRunner(t) && t.entindex() != grudgeIdx)
    {
        local eye = body.pos + Vector(0, 0, 60)
        local hs = U.HumansAlive()
        local best = null, bs = -1.0
        foreach (h in hs)
        {
            if (h == t || Talon.Director.IsFrontRunner(h) || Talon.Director.IsCarried(h) || Talon.Items.Hidden(h)
                || (!isAdd && Talon.Drake.FightNear(h.GetOrigin()))) continue
            local hp = h.GetOrigin() + Vector(0, 0, 48)
            if ((hp - eye).Length() > T.ATTACK_RANGE) continue
            local near = 1.0e9
            foreach (o in hs) if (o != h) { local d = (o.GetOrigin() - h.GetOrigin()).Length(); if (d < near) near = d }
            if (near > bs && Talon.Util.Trace(eye, hp, hitbox) >= 0.97) { bs = near; best = h }
        }
        if (best == null) return false
        t = best
    }
    // a target with company: take the one on the group's edge (farthest from its centre, in sight) - peeling a
    // human off the group breaks it up (mapper 2026-10-07)
    if (!IsLone(t) && t.entindex() != grudgeIdx)          // (never swaps away a grudge target)
    {
        local grp = []
        local c = Vector(0, 0, 0)
        foreach (h in U.HumansAlive())
            if ((h.GetOrigin() - t.GetOrigin()).Length() < T.GROUP_RADIUS && !Talon.Director.IsCarried(h)) { grp.append(h); c += h.GetOrigin() }
        if (grp.len() > 1)
        {
            c = c * (1.0 / grp.len())
            local best = t
            local bd = -1.0
            foreach (h in grp)
            {
                local d = U.Dist2D(h.GetOrigin(), c)
                if (d > bd && Talon.Util.Trace(body.pos + Vector(0, 0, 60), h.GetOrigin() + Vector(0, 0, 48), hitbox) >= 0.97) { bd = d; best = h }
            }
            t = best
        }
    }
    if (Talon.Director.Protects(T.GRAB_PROTECT_LAST)) return false               // never grab one of the last humans
    local drop = PickDrop(t)
    if (drop == null) return false
    local tp = t.GetOrigin()
    // boxed in (walls / roofs round them): few clear dive lines - another attack instead (pacing.nut tries the next)
    local nOpen = (T.GRAB_MIN_OPEN_LINES > 0 || (T.TELEMETRY_DIVES && T.TELEMETRY)) ? GrabCandidates(tp).len() : 8
    if (nOpen < T.GRAB_MIN_OPEN_LINES) return false
    local line = PickGrabLine(t, tp)                 // grablearn.nut: GrabLine as before unless exploring / the net
    // (debug: is the target up on a bridge / walkway - open air under the feet?)
    local raised = Talon.DEBUG ? (Talon.Util.Trace(tp - Vector(0, 0, 24), tp - Vector(0, 0, 324), hitbox) >= 1.0) : false
    if (line == null)
    {
        if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: no clear grab line on player %d at %s%s", id, t.entindex(), tp.tostring(), raised ? " (on a bridge)" : ""))
        return false
    }
    if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: grab line on player %d at %s%s", id, t.entindex(), tp.tostring(), raised ? " (on a bridge)" : ""))
    SetGrabLine(line, tp)
    diveFeat = null
    if (Talon.Tuning.TELEMETRY_DIVES && Talon.Tuning.TELEMETRY) diveFeat = GrabFeatures(line, t, tp, nOpen)   // (grablearn.nut)
    target = t
    dropNode = drop
    lastTargetPos = null
    targetVel = null
    crouchSince = (t.GetBoundingMaxs().z < T.GRAB_CROUCH_HEIGHT) ? 0.0 : -1.0     // crouched already: seen
    crouchDodged = false
    reanchorAt = Time() + T.GRAB_REANCHOR_EVERY
    grabPhase = "lineup"
    grabOutcome = null
    lineupMiss = {}
    dodgeOpenAt = 0.0
    afterDescentGiven = false
    secondPass = false
    carryCrouch = false
    strafeUntil = Time() + T.GRAB_TIMEOUT
    descending = false
    orbitUntil = 0.0
    orbitTopZ = 0.0
    body.SetGoal(lineupPt)
    body.urgency = T.LINEUP_URGENCY
    body.speedHold = true
    body.wander = false
    Talon.Sound.On("scream", body.model, voicePitch)      // grab telegraph: a scream, not the attack roar
    SetState(Talon.WyvernState.GRAB)
    return true
}

Talon.Wyvern.Catch <- function(now)
{
    GrabLearnOutcome(true)                       // grablearn.nut (a logged grab: caught)
    GrabEnd((dodgeOpenAt > 0.0) ? format("caught %.1fs after the flash", now - dodgeOpenAt) : "caught")
    carried = target
    carriedIdx = target.entindex()
    if (carriedIdx == grudgeIdx) grudgeLanded = true
    carryStart = now
    carryTuck = 0.0
    carryStallSince = 0.0
    carryRejoinFrom = null
    lastCarryPos = body.pos
    catchFrom = carried.GetOrigin()          // pulled up to the claws over CATCH_BLEND s, not teleported
    carried.SetMoveType(0, 0)                    // MOVETYPE_NONE: held, mouse/buttons still live
    body.deckExtra = Talon.Tuning.CARRY_HANG + 40.0  // the carried player never scrapes the ground
    grabPhase = "carry"
    body.softWalls = true
    body.avoid = true
    body.floorZ = null
    local d = dropNode
    body.SetGoal(Vector(d.pos.x, d.pos.y, d.pos.z + d.height + Talon.Tuning.CARRY_HANG))
    body.urgency = Talon.Tuning.CARRY_URGENCY
    Talon.Director.SetCarried(carriedIdx, true, carried)
    Talon.Sound.On("roar", body.model, voicePitch)
    if (Talon.DEBUG) Talon.Util.Log("wyv" + id + ": grabbed " + carried + " -> drop " + d.pos + (d.lethal ? " (lethal)" : "") + (("bridge" in d) ? " - thrown off the bridge" : "")
        + (("hold" in d) ? " - back to hold " + d.hold : "")
        + (("crumb" in d) ? format(" - back to its crumb from %.1f s ago", d.crumb) : "")
        + (("route" in d) ? format(" - route %.0f -> %s", d.from, (d.route >= 0.0) ? format("%.0f (back %.0f)", d.route, d.from - d.route) : "off the route") : ""))
}

// Let go of the carried player (if any): movement back on, falls with some of the momentum.
Talon.Wyvern.ReleaseCarried <- function(why)
{
    if (carried == null) return
    local p = carried
    carried = null
    Talon.Director.SetCarried(carriedIdx, false, p)  // by index: safe if the player disconnected
    carriedIdx = -1
    if (p.IsValid())
    {
        p.SetMoveType(2, 0)                      // MOVETYPE_WALK
        local v = (lastCarryPos != null) ? (body.pos - lastCarryPos) * (1.0 / FrameTime()) : Vector(0, 0, 0)
        p.SetAbsVelocity(v * Talon.Tuning.DROP_MOMENTUM)
        if (why != "turned zombie" && !LethalCrush(p, dropNode, catchFrom, why))
            Talon.Crumbs.Snap(p, dropNode, why)     // away from the crumb: back on it
    }
    if (Talon.DEBUG)
    {
        local fall = p.IsValid() ? p.GetOrigin().z - Talon.Fire.GroundZ(p.GetOrigin() + Vector(0, 0, 32)) : -1.0
        Talon.Util.Log(format("wyv%d: released (%s) - falls %.0f%s", id, why, fall, (dropNode != null && dropNode.lethal) ? " LETHAL-DROP" : ""))
    }
}

Talon.Wyvern.UpdateGrab <- function(now)
{
    local T = Talon.Tuning
    local U = Talon.Util
    if (grabPhase == "lineup" || grabPhase == "dive")
    {
        if (target == null || !target.IsValid() || NetProps.GetPropInt(target, "m_lifeState") != 0 || target.GetTeam() != 3)
        {
            GrabEnd((target == null || !target.IsValid()) ? "target-gone" : (NetProps.GetPropInt(target, "m_lifeState") != 0) ? "target-dead" : "target-infected")
            StartRecover(now); return
        }     // dead, gone, or infected (zombies are never grabbed)
        // humans lost since the commit: the target is now one of the last - no grab (critic r2 m2)
        if (Talon.Director.Protects(T.GRAB_PROTECT_LAST)) { GrabEnd("protect-last"); StartRecover(now); return }
        // crouch dodge (mapper 2026-10-07): when the target crouched (its collision box, as the Drake's lasers read it)
        if (target.GetBoundingMaxs().z < T.GRAB_CROUCH_HEIGHT) { if (crouchSince < 0.0) crouchSince = now }
        else crouchSince = -1.0
    }
    if (grabPhase == "lineup")
    {
        ReanchorGrabLine(now)                                         // a moving target: the line moves with it
        local wasDescending = descending
        if (DescendFirst(lineupPt)) { if (now >= strafeUntil) { GrabEnd("descend-timeout"); StartRecover(now) } return }
        if (wasDescending && T.GRAB_LINEUP_V2 && !afterDescentGiven)
        {
            afterDescentGiven = true
            if (strafeUntil < now + T.GRAB_AFTER_DESCENT) strafeUntil = now + T.GRAB_AFTER_DESCENT
        }
        DodgeWindowCheck(now, true)                              // flying at the target close enough: the flash
        body.urgency = T.LINEUP_URGENCY
        if (now >= strafeUntil)                                       // never got lined up (found by the watchdog)
        {
            // which line-up check held it back most (ticks): past / side / heading / steep / sight (2026-10-14)
            local top = "", topN = 0, tot = 0
            foreach (k, n in lineupMiss) { tot += n; if (n > topN) { top = k; topN = n } }
            GrabEnd(format("no-line %s %d/%d", top == "" ? "none" : top, topN, tot))
            StartRecover(now); return
        }
        local s = RunProgress()
        local lat = RunLateral()
        local headErr = fabs(U.AngleDiff(body.yaw, atan2(runDir.y, runDir.x) * 57.29578))
        // ...and low enough to get down to the claws' height before it is overhead (a hunting wyvern
        // joins the line close in and high: those dives passed 300-500 units over the target)
        local steepOk = body.pos.z - runZ <= (runLen - s) * T.GRAB_DIVE_MAX_SLOPE
        // ...and far enough out that the target gets the whole dodge window (mapper 2026-10-14: 1.5 s from the flash)
        local windowOk = T.GRAB_DODGE_WINDOW <= 0.0 || DodgeTimeLeft(now) <= U.Dist2D(body.pos, target.GetOrigin()) - T.GRAB_CATCH_DIST
        // ...and with the target in sight (a dive started blind lost it at once and aborted)
        local joinBy = T.GRAB_LINEUP_V2 ? runLen - T.LINEUP_LATEST_BEFORE_TARGET : runLen * 0.6
        local miss = (s >= joinBy) ? "past" : (lat >= T.LINEUP_LATERAL) ? "side" : (headErr >= T.LINEUP_HEADING) ? "heading"
            : !steepOk ? "steep" : !windowOk ? "close" : (Talon.Util.Trace(body.pos + Vector(0, 0, 60), target.GetOrigin() + Vector(0, 0, 48), hitbox) < 1.0) ? "sight" : null
        if (miss != null) lineupMiss[miss] <- ((miss in lineupMiss) ? lineupMiss[miss] : 0) + 1
        if (miss == null)
        {
            grabPhase = "dive"
            senseAt = Time()                    // the flash on the next think, if the dive is still on (the terrain
                                                // alarm can break a dive off the moment it starts: no false warning)
            grabClosest = 1.0e9
            losLostSince = 0.0
            body.softWalls = false
            body.avoid = false            // the dive aims low on purpose
            body.floorZ = runZ - T.CARRY_HANG - 50.0
        }
        else if (s < joinBy && lat < T.LINEUP_LATERAL * 3.0)
        {
            local c = runA + runDir * (s + Carrot())
            body.SetGoal(Vector(c.x, c.y, lineupPt.z))
        }
        else body.SetGoal(lineupPt)
    }
    if (grabPhase == "dive")
    {
        if (T.GRAB_DODGE_WINDOW > 0.0)
        {
            senseAt = 0.0
            DodgeWindowCheck(now, false)
        }
        else if (senseAt > 0.0 && Time() > senseAt) { senseAt = 0.0; Talon.Util.SixthSense(target) }   // the target feels it coming
        // lead the moving target: aim where it will be when the claws arrive
        local tp = target.GetOrigin()
        local dt = FrameTime()
        if (lastTargetPos != null && dt > 0.0)
        {
            local v = (tp - lastTargetPos) * (1.0 / dt)
            targetVel = (targetVel == null) ? v : targetVel + (v - targetVel) * 0.2   // smoothed
        }
        lastTargetPos = tp
        local tti = U.Clamp(U.Dist2D(body.pos, tp) / (body.speed > 1.0 ? body.speed : 1.0), 0.0, T.GRAB_LEAD_MAX_SECONDS)
        local lead = (targetVel != null) ? Vector(targetVel.x, targetVel.y, 0.0) * tti : Vector(0, 0, 0)
        if (T.GRAB_LEAD_MODE > 0)
        {
            // (2026-10-13) the last 0.2 s velocity, or the net trained on real players: where they'll be at impact
            local t2 = U.Clamp(U.Dist2D(body.pos, tp) / (body.speed > 1.0 ? body.speed : 1.0), 0.2, T.GRAB_LEAD_MAX_LEARNED)
            local ml = Talon.Move.Lead(target, t2, T.GRAB_LEAD_MODE)
            if (ml != null) lead = ml
        }
        body.SetGoal(tp + lead + Vector(0, 0, T.CARRY_HANG))
        body.urgency = T.GRAB_DIVE_URGENCY
        body.agility = T.GRAB_DIVE_AGILITY
        // no chasing into buildings / through geometry: lose sight for a moment = give up
        if (Talon.Util.Trace(body.pos + Vector(0, 0, 60), tp + Vector(0, 0, 48), hitbox) < 1.0)
        {
            if (losLostSince == 0.0) losLostSince = now
            if (now - losLostSince > T.GRAB_LOS_GRACE)
            {
                if (Talon.DEBUG) Talon.Util.Log("wyv" + id + ": grab aborted (lost sight of target)")
                GrabEnd("lost-sight")
                StartRecover(now)
                return
            }
        }
        else losLostSince = 0.0
        // catch zone: the claws reach out (being alone decided the commit, not the contact)
        local claws = body.pos - Vector(0, 0, T.CARRY_HANG)
        local cdist = (claws - tp).Length()
        if (cdist < grabClosest) grabClosest = cdist                 // (telemetry: the closest pass)
        // a crouch in the last GRAB_CROUCH_READ s: the claws must come right down to it (a normal pass goes over);
        // crouched longer, the wyvern saw it coming and reaches as usual - only a timed crouch dodges
        local vwin = T.GRAB_CATCH_VERTICAL
        local dodging = (T.GRAB_DODGE_WINDOW > 0.0)
            ? (dodgeOpenAt > 0.0 && crouchSince >= dodgeOpenAt && crouchSince <= dodgeOpenAt + T.GRAB_DODGE_WINDOW)
            : (crouchSince > 0.0 && now - crouchSince < T.GRAB_CROUCH_READ)
        if (dodging)
        {
            // (the dodge window: a crouch in it always dodges - the claws close on air whatever their height)
            vwin = (T.GRAB_DODGE_WINDOW > 0.0) ? 0.0 : T.GRAB_CROUCH_VERTICAL
            if (U.Dist2D(claws, tp) < T.GRAB_CATCH_DIST && fabs(claws.z - tp.z) < T.GRAB_CATCH_VERTICAL && fabs(claws.z - tp.z) >= vwin)
            {
                // the claws close on air over the crouched player: the pass is spent (it would have caught a
                // standing one here) - a miss now, not a hover over them until the crouch reads as seen
                crouchDodged = true
                if (Talon.DEBUG) Talon.Util.Log("wyv" + id + ": grab missed (crouch dodge)")
                GrabEnd(format("missed closest %.0f crouch-dodged %.1fs after the flash%s", grabClosest, now - dodgeOpenAt,
                    (T.GRAB_SECOND_PASS && !secondPass) ? " - coming round" : ""))
                if (T.GRAB_SECOND_PASS && !secondPass && SecondPass(now)) return
                StartRecover(now)
                return
            }
        }
        if (U.Dist2D(claws, tp) < T.GRAB_CATCH_DIST && fabs(claws.z - tp.z) < vwin && !Talon.Director.IsCarried(target)
            && Talon.Util.Trace(claws + Vector(0, 0, 40), tp + Vector(0, 0, 48), hitbox) >= 1.0     // line of sight (no grabs through roofs)
            && PlayerPathClear(tp, HangPoint()))                                             // the pull-up path is open
        { Catch(now); return }
        // passed it or lost it: a miss
        local toT = tp - body.pos
        if ((toT.x * U.YawVector(body.yaw).x + toT.y * U.YawVector(body.yaw).y) < -150.0 || now >= strafeUntil)
        {
            if (Talon.DEBUG) Talon.Util.Log("wyv" + id + ": grab missed" + (crouchDodged ? " (crouch dodge)" : ""))
            GrabEnd(format("missed closest %.0f%s%s", grabClosest, (now >= strafeUntil) ? " timeout" : "", crouchDodged ? " crouch-dodged" : ""))
            StartRecover(now)
        }
        return
    }
    if (grabPhase == "carry")
    {
        if (carried == null || !carried.IsValid() || NetProps.GetPropInt(carried, "m_lifeState") != 0) { StartRecover(now); return }
        if (carried.GetTeam() != 3) { ReleaseCarried("turned zombie"); StartRecover(now); return }
        // shoot-to-release (mapper 2026-10-08: "flinch and set down"): shot hard enough it lets go at once over
        // survivable ground; over a chasm it screams, turns for the nearest survivable ground and lets go there (or
        // as soon as the ground under the player is survivable on the way) - shooting never kills the friend
        local hp0 = carried.GetOrigin()          // the player where they really are (a stall holds them off the hang point)
        local fall0 = hp0.z - Talon.Fire.GroundZ(hp0 + Vector(0, 0, 32))
        if ("shot" in dropNode)
        {
            if (fall0 <= T.CARRY_SAFE_FALL) { ReleaseCarried("shot, set down"); StartRecover(now); return }
            if (now > dropNode.until) { ReleaseCarried("shot"); StartRecover(now); return }
        }
        else if (CarryDamage(now) >= T.GRAB_RELEASE_DAMAGE || TakeHarpoonPull())        // shot, or harpooned (items.nut)
        {
            local sd = (fall0 > T.CARRY_SAFE_FALL) ? FindSetDown(T.SHOT_SETDOWN_REACH) : null
            if (sd == null) { ReleaseCarried("shot"); StartRecover(now); return }
            sd.shot <- true
            sd.until <- now + T.SHOT_SETDOWN_SECONDS
            dropNode = sd
            body.urgency = T.SHOT_SETDOWN_URGENCY
            Talon.Sound.On("scream", body.model, voicePitch)
            if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: shot while carrying %.0f over the ground - setting down at %s", id, fall0, sd.pos.tostring()))
        }
        // a lethal drop, but the carried human became one of the last since the commit: survivable instead
        if (dropNode.lethal && Talon.Director.Protects(T.LETHAL_PROTECT_LAST)) SwitchToSurvivableDrop()
        local d = dropNode
        local rel = Vector(d.pos.x, d.pos.y, d.pos.z + d.height + T.CARRY_HANG)
        // carry low until close to the drop (an early release should usually be survivable),
        // then climb to the release height
        local far = U.Dist2D(body.pos, d.pos) > T.CARRY_LOW_UNTIL
        body.carryLookahead = T.CARRY_FULL_LOOKAHEAD && far && !("setDown" in d)
        // "low" = above the ground under the carrier (not above the pinned player, which follows it)
        local lowZ = Talon.Fire.GroundZ(body.pos) + T.CARRY_HANG + T.CARRY_LOW_HEIGHT
        local goalZ = (far && !d.lethal) ? lowZ : rel.z
        body.SetGoal(Vector(rel.x, rel.y, goalZ))
        // allow going below the patrol floor to reach a low ledge / carry low
        body.floorZ = ((goalZ < rel.z) ? goalZ : rel.z) - 150.0
        // lethal (here: a high fall; in the real map: over the chasm) - high enough is enough
        // a survivable drop lets go only over ground the player survives: the fall under the PLAYER (not the drop
        // point - near a mesa edge the ground below can be a chasm) at most CARRY_SAFE_FALL (2026-10-08: drops fell
        // 330-990, blocked / timed-out carries over the chasms 700-2800)
        local hp = carried.GetOrigin()
        local fall = hp.z - Talon.Fire.GroundZ(hp + Vector(0, 0, 32))
        // a lethal drop lets go only where the fall under the PLAYER kills (LETHAL_MIN_FALL): a lethal node next to a
        // bridge dropped the mapper 556 onto it, alive and stranded off the route (2026-10-09)
        local highEnough = d.lethal ? body.pos.z - T.CARRY_HANG >= d.pos.z + d.height * T.LETHAL_RELEASE_SHARE && fall >= T.LETHAL_MIN_FALL
                                    : fabs(body.pos.z - rel.z) < 220.0 && fall <= T.CARRY_SAFE_FALL
        // out of time on a survivable carry, high up: never let go there - set down at the nearest survivable route
        // point behind the catch (mesa tops / walkways), else on the ground just ahead; CARRY_SETDOWN_SECONDS more
        local over = now - carryStart > T.CARRY_MAX_SECONDS
        if (over && !d.lethal && !("setDown" in d) && fall > T.CARRY_SAFE_FALL)
        {
            local sd = FindSetDown(T.CARRY_SETDOWN_REACH)
            if (sd != null)
            {
                if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: carry out of time, %.0f over the ground - setting down at %s%s", id, fall, sd.pos.tostring(),
                    ("crumb" in sd) ? format(" (its crumb from %.1f s ago)", sd.crumb)
                        : (("route" in sd) ? format(" (route %.0f)", sd.route) : " (the ground ahead)")))
                dropNode = sd
                return
            }
        }
        // the set-down deadline passed but the fall here would still kill: keep carrying, look again (wider) every 2 s,
        // until CARRY_ABSOLUTE_MAX (deadline releases over the chasms fell 1355-2444, 2026-10-08)
        local hard = now - carryStart > T.CARRY_MAX_SECONDS + T.CARRY_SETDOWN_SECONDS
        // (the absolute end also stays inside the GRAB state's own limit: the watchdog would end it anywhere)
        local absEnd = now - carryStart >= T.CARRY_ABSOLUTE_MAX
            || ((Talon.WyvernState.GRAB in T.STATE_LIMITS) && now - stateStart >= T.STATE_LIMITS[Talon.WyvernState.GRAB] - 2.0)
        // a lethal carry out of time with no killing fall under the player: survivable instead (their crumb)
        if (hard && d.lethal && fall < T.LETHAL_MIN_FALL && !absEnd) { SwitchToSurvivableDrop(); return }
        if (hard && !d.lethal && fall > T.CARRY_SAFE_FALL && !absEnd)
        {
            if (now >= carryResearchAt)
            {
                carryResearchAt = now + 2.0
                local sd = FindSetDown(T.CARRY_SETDOWN_REACH * 2.0)
                if (sd != null) dropNode = sd
            }
            hard = false
        }
        if ((U.Dist2D(body.pos, d.pos) < T.DROP_REACHED && highEnough) || (over && ((d.lethal && fall >= T.LETHAL_MIN_FALL) || fall <= T.CARRY_SAFE_FALL))
            || hard || absEnd)
        {
            if (Talon.DEBUG && over)
            {
                local g = Talon.Fire.GroundZ(body.pos)
                Talon.Util.Log(format("wyv%d: CARRY TIMEOUT: %.0f from the drop (2D), carrier %.0f over the ground, %.0f over the release height, "
                    + "tuck %.0f, gamma %.0f speed %.0f, drop %s%s", id, U.Dist2D(body.pos, d.pos), body.pos.z - g, body.pos.z - rel.z,
                    carryTuck, body.gamma, body.speed, d.pos.tostring(), ("hold" in d) ? " (hold " + d.hold + ")" : ""))
            }
            ReleaseCarried(("setDown" in d && U.Dist2D(body.pos, d.pos) < T.DROP_REACHED && highEnough) ? "set down"
                : (over ? "timeout" : "drop"))
            StartRecover(now)
        }
    }
}

// Where to set a carried human down now (out of time, shot): the nearest survivable route point not ahead of the
// catch within `reach` (mesa tops / walkways), else the ground just ahead / below - playerclip-checked. null = none.
Talon.Wyvern.FindSetDown <- function(reach)
{
    local T = Talon.Tuning
    local U = Talon.Util
    // breadcrumbs first: the nearest place the carried human stood themselves (core/crumbs.nut)
    local sd = T.CRUMB_DROPS ? Talon.Crumbs.Nearest(CrumbWho(), body.pos, reach) : null
    if (sd == null && T.CRUMB_DROPS) sd = Talon.Crumbs.Nearest(CrumbWho(), body.pos, 1.0e9)    // farther, but safe
    local sp = (sd == null && catchFrom != null) ? Talon.Route.Progress(catchFrom, T.ROUTE_SURROUND_NEAR, carried) : null
    if (sp != null) sd = Talon.Route.NearestBack(sp, body.pos, reach)
    if (sd == null)
        foreach (ahead in [400.0, 0.0])
        {
            local p = body.pos + U.YawVector(body.yaw) * ahead
            local q = Vector(p.x, p.y, Talon.Fire.GroundZ(p))
            // not the floor of a chasm far below (it can't get down there in time: a 2259 fall at the deadline, 10-08)
            if (body.pos.z - q.z > T.CARRY_SETDOWN_MAX_DROP || !Talon.Route.Reachable(q)) continue
            if (Talon.Holds.ReleaseClear(q, T.ROUTE_DROP_HEIGHT)) { sd = { pos = q, lethal = false, height = T.ROUTE_DROP_HEIGHT }; break }
        }
    if (sd != null) sd.setDown <- true
    return sd
}

// Whose crumbs a set-down follows: the carried human, or a sweep's first caught (they were all near the target).
Talon.Wyvern.CrumbWho <- function()
{
    if (carried != null && carried.IsValid()) return carried
    // (a sweep's entries are { p, slot, ... } - the player is .p: 2026-10-13, found by the demo replays)
    if (("swept" in this) && swept.len() > 0 && swept[0].p.IsValid()) return swept[0].p
    return null
}

// A LETHAL carry let go short of its killing fall (blocked, out of time, shot with no set-down spot): where the player
// would land (the ground under them) is AHEAD of where they were caught (more than LETHAL_CRUSH_SLACK further along the
// route) or OFF the route (outside the playable area) - crushed there instead of living on (mapper 2026-10-10). Behind
// them on the route: they live, as before. A fall that kills anyway, a shot set-down (non-lethal by then), a map with no
// route (ahead can't be told): untouched. true = crushed.
Talon.Wyvern.LethalCrush <- function(p, node, from, why)
{
    local T = Talon.Tuning
    if (!T.LETHAL_CRUSH || node == null || !node.lethal || Talon.Route.pts == null) return false
    if (p == null || !p.IsValid() || p.GetTeam() != 3 || NetProps.GetPropInt(p, "m_lifeState") != 0) return false
    local o = p.GetOrigin()
    local gz = Talon.Fire.GroundZ(o + Vector(0, 0, 32))
    if (o.z - gz >= T.LETHAL_MIN_FALL) return false                         // the fall kills: the drop as meant
    local land = Vector(o.x, o.y, gz)
    local at = Talon.Route.Progress(land, T.ROUTE_NEAR, p)
    local where = null
    if (at == null) where = "off the route"
    else if (from != null)
    {
        local sp = Talon.Route.Progress(from, T.ROUTE_NEAR, null)
        if (sp == null) sp = Talon.Route.Progress(from, T.ROUTE_SURROUND_NEAR, null)
        if (sp != null && at > sp + T.LETHAL_CRUSH_SLACK) where = format("ahead (route %.0f, caught at %.0f)", at, sp)
    }
    if (where == null) return false
    p.TakeDamage(100000.0, 1, body.model)                                   // 1 = DMG_CRUSH
    Talon.Util.Log(format("wyv%d: lethal carry let go (%s) %.0f over the ground, %s - crushed", id, why, o.z - gz, where))
    return true
}

// A lethal carry becomes survivable (the last humans): back along the route from where the grab began (never
// forward), else the nearest survivable ground (FindSetDown) - not "the ground right here", which on the way to a
// lethal drop is usually the void (critic r4 M2); only with nothing at all, the ground below as before.
Talon.Wyvern.SwitchToSurvivableDrop <- function()
{
    local T = Talon.Tuning
    local best = null
    local bestD = 1.0e9
    local who = (carried != null && carried.IsValid()) ? carried : null
    local sp = (catchFrom != null) ? Talon.Route.Progress(catchFrom, null, who) : null
    if (sp == null && catchFrom != null) sp = Talon.Route.Progress(catchFrom, T.ROUTE_SURROUND_NEAR, who)
    // breadcrumbs: the human's own crumb, as a survivable grab would pick (none: FindSetDown below)
    if (T.CRUMB_DROPS) best = Talon.Crumbs.Drop(CrumbWho())
    else if (sp != null) best = Talon.Route.Drop(sp, body.pos, 0.0, T.GRAB_DROP_MAX)
    else if (Talon.Route.pts == null && ("drops" in Talon.Map))
        foreach (d in Talon.Map.drops)
        {
            if (d.lethal) continue
            local dist = Talon.Util.Dist2D(d.pos, body.pos)
            if (dist < bestD) { bestD = dist; best = d }
        }
    if (best == null) best = FindSetDown(T.CARRY_SETDOWN_REACH)
    if (best == null)
        best = { pos = Vector(body.pos.x, body.pos.y, Talon.Fire.GroundZ(body.pos)), height = 0.0, lethal = false }
    dropNode = best
    if (Talon.DEBUG) Talon.Util.Log("wyv" + id + ": last humans - the lethal drop becomes survivable")
}

// After body.Update: pin the carried player under the wyvern (position + velocity).
Talon.Wyvern.CarryTick <- function()
{
    if (carried == null || grabPhase != "carry") return
    local v = (lastCarryPos != null) ? (body.pos - lastCarryPos) * (1.0 / FrameTime()) : Vector(0, 0, 0)
    lastCarryPos = body.pos
    if (!carried.IsValid()) return
    local hang = HangPoint()
    local f = Talon.Util.Clamp((Time() - carryStart) / Talon.Tuning.CATCH_BLEND, 0.0, 1.0)
    if (f < 1.0 && catchFrom != null) hang = catchFrom + (hang - catchFrom) * (f * f * (3.0 - 2.0 * f))   // smoothstep pull-up
    // back from a stall (below): pulled back under the claws over CARRY_REJOIN s, not snapped
    if (carryRejoinFrom != null)
    {
        local g = Talon.Util.Clamp((Time() - carryRejoinAt) / Talon.Tuning.CARRY_REJOIN, 0.0, 1.0)
        if (g >= 1.0) carryRejoinFrom = null
        else hang = carryRejoinFrom + (hang - carryRejoinFrom) * (g * g * (3.0 - 2.0 * g))
    }
    // never move the player into geometry: a blocked move drops them where they are (clear by construction)
    // tuck (2026-10-08): the player is lifted up under the belly while the way at the hanging height is blocked, and
    // the carrier climbs; the tuck eases back out once there is room. Released only when no tucked position is clear.
    local po0 = carried.GetOrigin()
    local T = Talon.Tuning
    if (carryTuck > 0.0)
    {
        local lower = carryTuck - T.CARRY_TUCK_RATE * FrameTime()
        if (lower < 0.0) lower = 0.0
        if (PlayerPathClear(po0, hang + Vector(0, 0, lower))) carryTuck = lower
    }
    hang = hang + Vector(0, 0, carryTuck)
    if (!PlayerPathClear(po0, hang) && T.CARRY_TUCK_MAX > 0.0)
    {
        foreach (step in [24.0, 48.0, 72.0])
        {
            local k = carryTuck + step
            if (k > T.CARRY_TUCK_MAX) k = T.CARRY_TUCK_MAX
            local h2 = hang + Vector(0, 0, k - carryTuck)
            if (PlayerPathClear(po0, h2))
            {
                carryTuck = k
                hang = h2
                carryTucks++
                body.avoidClimb = true                 // and climb out of it, on the same heading
                body.avoidYaw = body.yaw
                body.avoidUntil = Time() + 0.5
                break
            }
            if (k >= T.CARRY_TUCK_MAX) break
        }
    }
    if (!PlayerPathClear(po0, hang))
    {
        // stall: still blocked and the fall here would hurt - hold the player where they are (CARRY_STALL_MAX s) while
        // the carrier climbs; free again, they are pulled back under it (a 462 release near a rising slope, 10-08)
        local fallP = po0.z - Talon.Fire.GroundZ(po0 + Vector(0, 0, 32))
        if (fallP > T.CARRY_SAFE_FALL && T.CARRY_STALL_MAX > 0.0)
        {
            if (carryStallSince <= 0.0) carryStallSince = Time()
            if (Time() - carryStallSince <= T.CARRY_STALL_MAX)
            {
                carried.SetAbsVelocity(Vector(0, 0, 0))
                body.avoidClimb = true
                body.avoidYaw = body.yaw
                body.avoidUntil = Time() + 0.5
                carryRejoinFrom = po0
                carryRejoinAt = Time()
                return
            }
        }
        if (Talon.DEBUG)
        {
            // what blocked it (carry tuning): where on the player's path, how high everything is over the ground
            local po = carried.GetOrigin()
            local hit = 1.0, hz = 0.0
            foreach (zoff in [8.0, 36.0, 66.0])
            {
                local f = Talon.Util.Trace(po + Vector(0, 0, zoff), hang + Vector(0, 0, zoff), hitbox)
                if (f < hit) { hit = f; hz = zoff }
            }
            local g = Talon.Fire.GroundZ(po + Vector(0, 0, 32))
            Talon.Util.Log(format("wyv%d: CARRY BLOCKED %.1fs in: player %.0f over the ground, carrier %.0f over it, gamma %.0f speed %.0f, step %.0f, "
                + "hit at %.2f of the step at +%.0f, floor %s ground ahead %s, dist to drop %.0f", id, Time() - carryStart, po.z - g,
                body.pos.z - g, body.gamma, body.speed, (hang - po).Length(), hit, hz,
                (body.terrainWant != null) ? format("%.0f", body.terrainWant - g) : "-", (body.attackGround != null) ? format("%.0f", body.attackGround - g) : "-",
                (dropNode != null) ? Talon.Util.Dist2D(body.pos, dropNode.pos) : -1.0))
        }
        ReleaseCarried("blocked")
        StartRecover(Time())
        return
    }
    if (carryStallSince > 0.0) { carryStallSince = 0.0; carryStalls++ }
    carried.SetAbsOrigin(hang)
    carried.SetAbsVelocity(v)
}
