// ============================================================
// talon/wyvern/ground2.nut - the landed wyvern, v2 (mapper 2026-10-10: "the spring / walk only play for less than a
// second... it needs to be reactive and feel real. The flying is great")
//
// Same senses as ground.nut (territory, attention, candidates, combos, back-off, assess); what changes is how it moves,
// how it idles and what may interrupt what. Measured before (mock, 2026-10-10): every walk / run lasted one clip cycle
// (median 1.2 s) because the brain re-chose from scratch at each cycle's end; half of all ground acts were idle jitters
// and in-place 90 degree turns; dodges cut its own bites and breath 0.02 s in.
//
//   MOVE     walking / running / stalking COMMIT: the gait loops while it steers to its goal, and only changes on an
//            event - pounce or bite range and lined up, arrived, blocked, the focus lost or switched. Gait by distance:
//            stalk far, run from GROUND2_RUN_FROM, walk closer; the speed ramps between them (perch.nut GROUND_ACCEL).
//   TURNS    on the move it curves: small angles are steered (SteerActs), bigger ones take the walk / run / stealth turn
//            clips (~60 degrees while travelling on). Standing and facing well away: an in-place turn.
//   ATTACKS  a bite, claw, tail, breath or pounce is never cut by a dodge or a flinch (perch.nut AttackLocked).
//   REACT    a flinch is short (GROUND2_FLINCH_CUT s of the hit react); being shot turns it on the shooter (UpdateFocus).
//   IDLE     prowls its territory: chained walking legs that curve, short pauses looking at the nearest human, purrs.
//   STAY     fighting keeps it down (GROUND2_ENGAGED_EXTEND per decision, up to GROUND2_MAX_STAY after landing); everyone
//            out of its reach for GROUND2_LOST_LEAVE s after a fight: it takes off, to come at them from the air.
// GROUND_V2 = false: ground.nut's brain exactly as before.
// ============================================================

Talon.Wyvern.g2LandedAt <- 0.0
Talon.Wyvern.g2LostSince <- 0.0
Talon.Wyvern.g2Engaged <- false
Talon.Wyvern.g2Look <- null
Talon.Wyvern.g2Pause <- false
Talon.Wyvern.locoSince <- 0.0
Talon.Wyvern.g2Goal <- null          // where it is heading / looking this decision (FacePoint), when not its focus
Talon.Wyvern.g2Seen <- null          // [pos, time, entindex]: its prey, last seen
Talon.Wyvern.g2SearchUntil <- 0.0
Talon.Wyvern.g2Warned <- null        // entindex -> true: warned this landing
Talon.Wyvern.g2DisplayAt <- 0.0
Talon.Wyvern.g2Counter <- -1         // after a guard: the shooter it charges
Talon.Wyvern.g2Leaping <- false
Talon.Wyvern.g2WasFlank <- false
Talon.Wyvern.g2LeapFrom <- null
Talon.Wyvern.g2LeapTo <- null

// moving acts (a committed gait) / in-place turns (for the stats and the rules)
::Talon.Ground2Loco <- { walk_forward = 1, run_forward = 1, stealth_forward = 1, walk_turn_left = 1, walk_turn_right = 1,
                         run_turn_left = 1, run_turn_right = 1, stealth_turn_left = 1, stealth_turn_right = 1 }
::Talon.Ground2InPlace <- { turn_90_left = 1, turn_90_right = 1, turn_90_left_fast = 1, turn_90_right_fast = 1,
                            turn_left_180 = 1, turn_right_180 = 1 }
// script Talon.GroundStats (and the simulator's summary): acts, in-place turns, movement streak lengths, attacks cut
// (aimless = moving toward prey, then an idle / an in-place turn for no reason: the old one-cycle walks)
if (!("GroundStats" in Talon)) ::Talon.GroundStats <- { acts = 0, inPlace = 0, streaks = [], cut = 0, aimless = 0 }
foreach (k in ["search", "guard", "display", "ledge", "flank", "leap", "shake"]) if (!(k in Talon.GroundStats)) Talon.GroundStats[k] <- 0
::Talon.Ground2Count <- function(k) { Talon.GroundStats[k] <- Talon.GroundStats[k] + 1 }

Talon.Wyvern.Moving <- function() { return (actClip in Talon.Ground2Loco) && Time() < actUntil + 0.2 }

// Called by perch.nut PlayAct for every ground act: the stats above.
Talon.Wyvern.GroundStat <- function(name, now)
{
    local G = Talon.GroundStats
    local att = (actClip in Talon.MeleeMoves) || (actClip in Talon.BreathMoves)
    if (att && now < actUntil - 0.05 && name != actClip) G.cut++
    G.acts++
    if (name in Talon.Ground2InPlace) G.inPlace++
    local was = (actClip in Talon.Ground2Loco) && locoSince > 0.0
    local is = name in Talon.Ground2Loco
    if (is && !was) locoSince = now
    if (!is && was)
    {
        G.streaks.append(now - locoSince)
        locoSince = 0.0
        // (lining up at bite range - PRESS - is a reason to stop; a stalk / rush stopping for nothing is not)
        if (focus != null && (gMode == "STALK" || gMode == "RUSH") && ((name in Talon.Ground2InPlace) || name.find("idle") == 0)) G.aimless++
    }
}

// ---------- the brain ----------

Talon.Wyvern.ChooseGroundAct2 <- function(now)
{
    local T = Talon.Tuning
    local U = Talon.Util
    if (g2Leaping) { g2Leaping = false; body.SetGround(Vector(body.pos.x, body.pos.y, Talon.Fire.GroundZ(body.pos + Vector(0, 0, 40))), body.yaw) }
    g2Goal = null
    if (now >= groundUntil) { StartTakeoff(false); return }
    UpdateFocus(now)
    // after a guard: it charges the one who hurt it most
    if (g2Counter >= 0)
    {
        local h = U.HumanByIndex(g2Counter)
        g2Counter = -1
        if (h != null) { focus = h; focusSince = now; SetMode("RUSH", now); stalkSince = now }
    }
    target = focus
    if (focus != null) { g2Seen = [focus.GetOrigin(), now, focus.entindex()]; g2SearchUntil = 0.0 }
    if (beatPending) { beatPending = false; beatUntil = now + RandomFloat(T.BEAT_MIN, T.BEAT_MAX) }

    // blocked toward the focus: a curve around it first; still no way: unreachable from here
    if (focus != null && blockedSince > 0.0 && now - blockedSince > T.GROUND_BLOCKED_SECONDS && gMode != "IDLE")
    {
        if (Leap(focus.GetOrigin()) || Detour(focus.GetOrigin())) return
        unreach[focus.entindex()] <- now + T.UNREACH_SECONDS
        if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: can't reach player %d from here", id, focus.entindex()))
        blockedSince = 0.0
        focus = null
        nextFocusCheck = 0.0
        UpdateFocus(now)
        target = focus
    }

    if (gMode == "ASSESS") { Assess(now); return }
    if (focus == null)
    {
        // prey below its ledge, out of reach: to the edge, and fire down at them
        local below = PreyBelow()
        if (below != null) { LedgeBreath(now, below); return }
        // prey that ducked out of sight: to where it was last seen, and a look around
        if (g2Seen != null && now - g2Seen[1] < T.GROUND2_MEMORY) { Search(now); return }
        g2Seen = null
        // everyone it fought got out of its reach: up, to come at them from the air
        if (g2Engaged)
        {
            if (g2LostSince == 0.0) g2LostSince = now
            if (now - g2LostSince > T.GROUND2_LOST_LEAVE)
            {
                if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: its prey left its ground - takes off after them", id))
                StartTakeoff(false)
                return
            }
        }
        Prowl(now)
        return
    }
    g2LostSince = 0.0
    g2Engaged = true
    g2Look = null
    // fighting keeps it down (never past GROUND2_MAX_STAY after landing)
    local cap = g2LandedAt + T.GROUND2_MAX_STAY
    local ext = now + T.GROUND2_ENGAGED_EXTEND
    if (ext > cap) ext = cap
    if (groundUntil < ext) groundUntil = ext
    noTargetSince = 0.0
    wanderPt = null
    if (gMode == "IDLE") SetMode("STALK", now)

    local o = focus.GetOrigin()
    local dist = U.Dist2D(o, body.pos)
    local err = U.AngleDiff(body.yaw, U.YawTo(body.pos, o))   // + = on the left
    local ae = fabs(err)
    local moving = Moving()

    if (gMode == "BACKOFF") { ContinueBackoff(now, dist); return }
    local struck = beatPending || now < beatUntil
    if (now >= backoffReadyAt && terrR > 0.0 && (burst2 >= T.BACKOFF_DAMAGE || (struck && HumansNear(T.SURROUND_RADIUS) >= T.SURROUND_COUNT)))
    {
        StartBackoff(now)
        return
    }
    // someone close behind: tail swipe instead of turning round (never twice in a row)
    if (ae >= T.TAIL_ARC_FROM && dist < T.TAIL_START_RANGE && actClip.find("tailswipe") == null)
    {
        PlayAct((err > 0.0) ? "tailswipe_left" : "tailswipe_right", 0.0)
        beatPending = true
        return
    }
    if (now < beatUntil) { Beat2(now, dist, err); return }

    // standing and facing well away: turn in place (moving, it curves instead - below)
    if (!moving && ae > T.GROUND2_INPLACE_FROM)
    {
        PlayAct((ae > 150.0) ? ((err > 0.0) ? "turn_90_left_fast" : "turn_90_right_fast") : ((err > 0.0) ? "turn_90_left" : "turn_90_right"), 0.0)
        return
    }
    // close and to the side: a side bite / claw (part of the combo)
    if (ae > 35.0 && ae <= 110.0 && dist < T.SIDE_START_RANGE)
    {
        local left = err > 0.0
        PlayCombo((RandomInt(0, 1) == 0) ? (left ? "bite_left" : "bite_right") : (left ? "claw_left" : "claw_right"), now)
        return
    }
    // far: stalk in (unless pressed for time / under fire) - then rush
    if (dist > T.STALK_FROM && gMode != "RUSH")
    {
        if (gMode != "STALK") { SetMode("STALK", now); stalkSince = now; Talon.Sound.On("breath", body.model, voicePitch, 0.8) }
        if (now - stalkSince > T.STALK_MAX_SECONDS || burst2 >= T.STALK_BREAK_DAMAGE) SetMode("RUSH", now)
        else
        {
            if (ae > T.GROUND2_TURN_CLIP_FROM && TurnClipFits("stealth_turn_" + ((err > 0.0) ? "left" : "right")))
                PlayAct("stealth_turn_" + ((err > 0.0) ? "left" : "right"), 0.0)
            else PlayAct("stealth_forward", T.STEALTH_SPEED)
            return
        }
    }
    if (dist <= T.STALK_FROM && gMode == "STALK") SetMode("RUSH", now)
    // the first time a human comes close: a warning first - wings spread, a roar (at most every GROUND2_DISPLAY_EVERY s)
    if (g2Warned != null && !(focus.entindex() in g2Warned) && dist < T.GROUND2_WARN_RANGE && ae <= 60.0
        && now >= g2DisplayAt)
    {
        g2Warned[focus.entindex()] <- true
        g2DisplayAt = now + T.GROUND2_DISPLAY_EVERY
        Talon.Sound.On("roar", body.model, voicePitch)
        PlayAct((err > 0.0) ? "guard_left" : "guard_right", 0.0)
        actUntil = actStart + T.GROUND2_DISPLAY_CUT
        Talon.Ground2Count("display")
        if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: threat display at player %d (%.0f away)", id, focus.entindex(), dist))
        return
    }

    // pounce: at the right range and lined up, a sprint into a leap that ends in a strike
    if (ae <= T.GROUND_ATTACK_ALIGN && dist >= T.POUNCE_MIN && dist <= T.POUNCE_MAX && terrR > 0.0)
    {
        local clip = (dist > (T.POUNCE_MIN + T.POUNCE_MAX) * 0.5) ? "sprint_to_jump_2" : "sprint_to_jump_1"
        local c = Talon.IrvalClips[clip]
        if (PathWalkable(body.pos, body.pos + U.YawVector(body.yaw) * c.dx) != null)
        {
            if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: pounce (%s, %.0f away)", id, clip, dist))
            Talon.Sound.On("roar", body.model, voicePitch, 0.9)
            PlayAct(clip, 0.0)
            SetMode("PRESS", now)
            comboLeft = RandomInt(1, 2)
            return
        }
    }
    // mid range: breath (lined up, off cooldown) or keep closing in - on the move
    if (dist > T.BITE_START_RANGE)
    {
        local canBreath = dist < BreathRange() && now >= breathCooldownUntil && ae <= T.GROUND_BREATH_ARC
        if (canBreath && RandomFloat(0.0, 1.0) < T.GROUND_BREATH_CHANCE)
        {
            breathCooldownUntil = now + T.GROUND_BREATH_COOLDOWN
            lastPatch = null
            local long = HumansInBreathCone() >= 2 || dist > BreathRange() * T.LONG_BREATH_FROM
            PlayAct(long ? "fire_breath_long" : "fire_breath_short", 0.0)
            beatPending = true
            return
        }
        if (terrR <= 0.0) { IdleSlice(now, 0.8); return }        // can't move (pillar top): wait for the breath
        if (dist > T.GROUND2_RUN_FROM) SetMode("RUSH", now)
        local gait = (gMode == "RUSH" && dist > T.GROUND2_WALK_UNDER) ? "run" : "walk"
        // another landed wyvern already going for this one, and nearer: round to the side instead (a flank)
        local fp = FlankPoint(o)
        if (fp != null && !g2WasFlank) Talon.Ground2Count("flank")      // (counted as it starts)
        g2WasFlank = fp != null
        if (fp != null && U.Dist2D(body.pos, fp) > 200.0)
        {
            g2Goal = fp
            Locomote(gait, U.AngleDiff(body.yaw, U.YawTo(body.pos, fp)))
            return
        }
        Locomote(gait, err)
        return
    }
    // close: line up (a curving step if it is still moving), then a combo
    SetMode("PRESS", now)
    if (ae > T.GROUND_ATTACK_ALIGN)
    {
        if (moving && TurnClipFits("walk_turn_" + ((err > 0.0) ? "left" : "right"))) PlayAct("walk_turn_" + ((err > 0.0) ? "left" : "right"), 0.0)
        else IdleSlice(now, 0.4)
        return
    }
    local r = RandomInt(0, 2)
    PlayCombo((r == 0) ? "bite_forward" : ((r == 1) ? "claw_left" : "claw_right"), now)
}

// One cycle of a gait toward the side `err` points to: steered (SteerActs) for small angles, a turn clip for big ones
Talon.Wyvern.Locomote <- function(gait, err)
{
    local T = Talon.Tuning
    local turn = gait + "_turn_" + ((err > 0.0) ? "left" : "right")
    if (fabs(err) > T.GROUND2_TURN_CLIP_FROM && TurnClipFits(turn)) { PlayAct(turn, 0.0); return }
    PlayAct(gait + "_forward", (gait == "run") ? T.RUN_GROUND_SPEED : T.WALK_GROUND_SPEED)
}

// A turn-while-moving clip carries the body along an arc: only where that arc is walkable
Talon.Wyvern.TurnClipFits <- function(clip)
{
    local c = Talon.IrvalClips[clip]
    local U = Talon.Util
    local mid = body.pos + U.YawVector(body.yaw + c.turn * 0.25) * (c.dx * 0.5) + U.YawVector(body.yaw + 90.0) * (c.dy * 0.25)
    local end = body.pos + U.YawVector(body.yaw) * c.dx + U.YawVector(body.yaw + 90.0) * c.dy
    local m = PathWalkable(body.pos, mid)
    return m != null && PathWalkable(m, end) != null
}

// Blocked on the way to `to`: the walking curve to the side that is walkable and faces closer to it. true = taken.
Talon.Wyvern.Detour <- function(to)
{
    local U = Talon.Util
    local want = U.YawTo(body.pos, to)
    local best = null, bestE = 1.0e9
    foreach (clip in ["walk_turn_left", "walk_turn_right"])
    {
        if (!TurnClipFits(clip)) continue
        local e = fabs(U.AngleDiff(body.yaw + Talon.IrvalClips[clip].turn, want))
        if (e < bestE) { bestE = e; best = clip }
    }
    if (best == null) return false
    blockedSince = 0.0
    PlayAct(best, 0.0)
    if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: blocked - curves around (%s)", id, best))
    return true
}

// The beat after a combo: a step back facing them, a curve round them, or a growl in place
Talon.Wyvern.Beat2 <- function(now, dist, err)
{
    local T = Talon.Tuning
    local r = RandomFloat(0.0, 1.0)
    local back = body.pos - Talon.Util.YawVector(body.yaw) * 170.0
    if (r < 0.35 && dist < 320.0 && terrR > 0.0 && PathWalkable(body.pos, back) != null)
    {
        PlayAct("stealth_backwards", -T.STEALTH_SPEED)
        actUntil = actStart + Talon.IrvalClips.stealth_backwards.dur
        beatUntil = 0.0
        return
    }
    if (r < 0.7 && terrR > 0.0)
    {
        // circles its prey: a walking curve to the side it is already turned toward
        local clip = "walk_turn_" + ((err > 0.0) ? "right" : "left")
        if (TurnClipFits(clip)) { PlayAct(clip, 0.0); beatUntil = 0.0; return }
    }
    if (RandomFloat(0.0, 1.0) < 0.4) Talon.Sound.On("breath", body.model, voicePitch, 0.7)
    IdleSlice(now, (beatUntil - now > 0.3) ? beatUntil - now : 0.3)
}

// ---------- idle: prowling its ground ----------

Talon.Wyvern.Prowl <- function(now)
{
    local T = Talon.Tuning
    local U = Talon.Util
    SetMode("IDLE", now)
    if (noTargetSince == 0.0) noTargetSince = now
    if (now - noTargetSince > T.GROUND2_IDLE_SECONDS) { StartTakeoff(false); return }
    // a pause: it stands, looks toward the nearest human it can see (else around), may purr
    if (g2Pause || terrR <= 0.0)
    {
        g2Pause = false
        local h = U.NearestHuman(body.pos)
        g2Look = (h != null && U.Dist2D(h.GetOrigin(), body.pos) < T.GROUND2_LOOK_RANGE) ? h.GetOrigin() : null
        wanderPt = null
        if (RandomFloat(0.0, 1.0) < 0.4) Talon.Sound.On("purr", body.model, voicePitch, 0.8)
        local c = RandomInt(0, 2)
        PlayAct((c == 0) ? "idle" : ((c == 1) ? "idle_jitter" : "idle_jitter_2"), 0.0)
        actUntil = now + RandomFloat(T.GROUND2_PAUSE_MIN, T.GROUND2_PAUSE_MAX)
        return
    }
    if (wanderPt == null || U.Dist2D(body.pos, wanderPt) < 150.0 || blockedSince > 0.0)
    {
        local arrived = wanderPt != null && blockedSince == 0.0
        wanderPt = ProwlPoint()
        blockedSince = 0.0
        if (wanderPt == null || (arrived && RandomFloat(0.0, 1.0) < T.GROUND2_PAUSE_CHANCE)) { g2Pause = true; Prowl(now); return }
    }
    g2Look = null
    local err = U.AngleDiff(body.yaw, U.YawTo(body.pos, wanderPt))
    if (!Moving() && fabs(err) > T.GROUND2_INPLACE_FROM)
    {
        PlayAct((err > 0.0) ? "turn_90_left" : "turn_90_right", 0.0)
        return
    }
    Locomote("walk", err)
}

// ---------- the batch of 2026-10-10 late: memory, guard, leaps, display, shake, ledges, flank ----------

// Prey that ducked out of sight: walk to where it was last seen, look around there, then forget it
Talon.Wyvern.Search <- function(now)
{
    local T = Talon.Tuning
    local U = Talon.Util
    if (gMode != "SEARCH") { SetMode("SEARCH", now); Talon.Ground2Count("search") }
    noTargetSince = 0.0
    local sp = g2Seen[0]
    if (g2SearchUntil == 0.0)
    {
        if (U.Dist2D(body.pos, sp) > 180.0 && blockedSince == 0.0 && U.Dist2D(sp, terrC) <= terrR)
        {
            g2Goal = sp
            Locomote("walk", U.AngleDiff(body.yaw, U.YawTo(body.pos, sp)))
            return
        }
        blockedSince = 0.0
        g2SearchUntil = now + T.GROUND2_SEARCH_LOOK
        Talon.Sound.On("breath", body.model, voicePitch, 0.8)        // sniffing the air
    }
    if (now < g2SearchUntil)
    {
        g2Goal = body.pos + U.YawVector(body.yaw + RandomFloat(-120.0, 120.0)) * 500.0     // looks around
        IdleSlice(now, 1.0)
        return
    }
    if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: lost player %d - gives up the search", id, g2Seen[2]))
    g2Seen = null
    g2SearchUntil = 0.0
    Prowl(now)
}

// A human below its ledge (out of bite reach, within breath drop), in sight: the nearest, or null
Talon.Wyvern.PreyBelow <- function()
{
    local T = Talon.Tuning
    local U = Talon.Util
    if (terrR <= 0.0) return null
    local eye = body.pos + Vector(0, 0, 90)
    local best = null, bestD = 1.0e9
    foreach (h in U.HumansAlive())
    {
        if (Talon.Director.IsCarried(h)) continue
        local o = h.GetOrigin()
        local below = body.pos.z - o.z
        if (below < T.MAUL_HEIGHT_RANGE || below > T.PERCH_BREATH_DROP) continue
        local d = U.Dist2D(o, body.pos)
        if (d > T.GROUND2_LEDGE_REACH + terrR || d >= bestD) continue
        if (U.Trace(eye, o + Vector(0, 0, 48), hitbox) < 0.97) continue
        best = h; bestD = d
    }
    return best
}

// The farthest point it can walk straight toward `o` (its ground's edge on that side)
Talon.Wyvern.EdgeToward <- function(o)
{
    local d = Talon.Util.Dist2D(body.pos, o)
    local n = (d / Talon.Tuning.GROUND_PROBE).tointeger() + 1
    local last = body.pos
    for (local i = 1; i <= n; i++)
    {
        local q = body.pos + (o - body.pos) * (i.tofloat() / n)
        local s = GroundStep(last, Vector(q.x, q.y, last.z))
        if (s == null) break
        last = s
    }
    return last
}

// Prey below: to the edge facing them, then a long breath down (the damage is the visible flame, as always)
Talon.Wyvern.LedgeBreath <- function(now, h)
{
    local T = Talon.Tuning
    local U = Talon.Util
    if (gMode != "LEDGE") { SetMode("LEDGE", now); Talon.Ground2Count("ledge") }
    noTargetSince = 0.0
    target = h
    local o = h.GetOrigin()
    local edge = EdgeToward(o)
    if (U.Dist2D(body.pos, edge) > 120.0 && blockedSince == 0.0)
    {
        g2Goal = edge
        Locomote((U.Dist2D(body.pos, edge) > T.GROUND2_RUN_FROM) ? "run" : "walk", U.AngleDiff(body.yaw, U.YawTo(body.pos, edge)))
        return
    }
    blockedSince = 0.0
    g2Goal = o
    local err = U.AngleDiff(body.yaw, U.YawTo(body.pos, o))
    if (fabs(err) > 30.0) { IdleSlice(now, 0.5); return }       // turning to face them over the edge (steered)
    if (now >= breathCooldownUntil)
    {
        breathCooldownUntil = now + T.GROUND_BREATH_COOLDOWN
        lastPatch = null
        PlayAct("fire_breath_long", 0.0)
        if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: breathes down off its ledge at player %d", id, h.entindex()))
        return
    }
    if (RandomFloat(0.0, 1.0) < 0.3) Talon.Sound.On("breath", body.model, voicePitch, 0.7)
    IdleSlice(now, 0.8)
}

// Another landed wyvern on the same prey and nearer it: a point GROUND2_FLANK_DIST out to the prey's side, walkable;
// null = go straight in
Talon.Wyvern.FlankPoint <- function(o)
{
    local T = Talon.Tuning
    local U = Talon.Util
    local me = U.Dist2D(body.pos, o)
    foreach (w in Talon.Director.wyverns)
    {
        if (w == this || w.state != Talon.WyvernState.PERCH || w.perchPhase != "ground" || w.focus != focus) continue
        if (U.Dist2D(w.body.pos, o) >= me) continue
        local from = U.YawTo(o, w.body.pos)
        local mine = U.YawTo(o, body.pos)
        local side = (U.AngleDiff(from, mine) >= 0.0) ? 1.0 : -1.0       // the side it is already on
        foreach (s in [side, -side])
        {
            local p = o + U.YawVector(from + s * 110.0) * T.GROUND2_FLANK_DIST
            if (PathWalkable(body.pos, p) != null) return p
        }
    }
    return null
}

// Blocked toward its prey by a gap at about its own level: a leap across (the pounce clip, striking as it lands).
// true = leaping.
Talon.Wyvern.Leap <- function(o)
{
    local T = Talon.Tuning
    local U = Talon.Util
    if (!T.GROUND2_LEAP || terrR <= 0.0) return false
    if (fabs(U.AngleDiff(body.yaw, U.YawTo(body.pos, o))) > 25.0) return false        // lined up only
    foreach (clip in ["sprint_to_jump_1", "sprint_to_jump_2"])
    {
        local c = Talon.IrvalClips[clip]
        local land = body.pos + U.YawVector(body.yaw) * c.dx
        if (U.Dist2D(land, terrC) > terrR) continue
        local gz = Talon.Fire.GroundZ(Vector(land.x, land.y, body.pos.z + 200.0))
        if (fabs(gz - body.pos.z) > T.GROUND2_LEAP_DZ) continue
        if (("waterZ" in Talon.Map) && Talon.Map.waterZ != null && gz < Talon.Map.waterZ + 2.0) continue
        local to = Vector(land.x, land.y, gz)
        if (U.Trace(body.pos + Vector(0, 0, 80), to + Vector(0, 0, 80), hitbox) < 1.0) continue       // nothing in the way
        if (PathWalkable(body.pos, to) != null) continue          // it could walk: no leap needed
        g2Leaping = true
        g2LeapFrom = body.pos
        g2LeapTo = to
        blockedSince = 0.0
        Talon.Sound.On("roar", body.model, voicePitch, 0.9)
        PlayAct(clip, 0.0)
        SetMode("PRESS", Time())
        Talon.Ground2Count("leap")
        if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: leaps the gap (%s, %.0f)", id, clip, c.dx))
        return true
    }
    return false
}

// Heavy fire mostly from the front (GROUND2_GUARD_ARC): the wing toward the shooters, cut short, then a charge at the
// heaviest of them. Called by perch.nut GroundFlinch (GROUND_V2). true = guarding.
Talon.Wyvern.GuardFront <- function(now)
{
    local T = Talon.Tuning
    local U = Talon.Util
    if (burst2 < T.GUARD_TRIGGER || now < guardReadyAt || (actClip in Talon.MeleeMoves)) return false
    local dmg = ShooterDamage(2.0)
    local total = 0.0, front = 0.0, side = 0.0, heavy = -1, heavyD = 0.0
    foreach (idx, d in dmg)
    {
        local h = U.HumanByIndex(idx)
        if (h == null) continue
        total += d
        local e = U.AngleDiff(body.yaw, U.YawTo(body.pos, h.GetOrigin()))
        if (fabs(e) <= T.GROUND2_GUARD_ARC) { front += d; side += e * d }
        if (d > heavyD) { heavyD = d; heavy = idx }
    }
    if (total <= 0.0 || front < total * 0.6) return false
    guardReadyAt = now + T.GROUND2_GUARD_COOLDOWN
    SetBreath(false)
    PlayAct((side >= 0.0) ? "guard_left" : "guard_right", 0.0)
    actUntil = actStart + T.GROUND2_GUARD_CUT
    g2Counter = heavy
    Talon.Ground2Count("guard")
    if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: guards against fire from the front (%.0f in 2 s), then charges player %d", id, total, heavy))
    return true
}

// The next leg of a prowl: a walkable point 300-700 away inside its ground, ahead of it if it can (legs flow on)
Talon.Wyvern.ProwlPoint <- function()
{
    local U = Talon.Util
    for (local k = 0; k < 8; k++)
    {
        local a = (k < 5) ? body.yaw + RandomFloat(-100.0, 100.0) : RandomFloat(0.0, 360.0)
        local p = body.pos + U.YawVector(a) * RandomFloat(300.0, 700.0)
        if (U.Dist2D(p, terrC) > terrR * 0.85) continue
        if (PathWalkable(body.pos, p) != null) return p
    }
    return null
}
