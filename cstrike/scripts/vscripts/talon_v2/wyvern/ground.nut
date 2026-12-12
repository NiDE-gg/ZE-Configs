// ============================================================
// talon/wyvern/ground.nut - the landed wyvern: a predator, not a turret
//
// Adds methods to Talon.Wyvern (included after perch.nut). perch.nut owns landing, the act player
// (clips + root travel), hits, breath, dodges, flinches and take-off; this file decides WHAT to do.
//
// TERRITORY  it prowls the ground it landed on: up to TERRITORY_RADIUS from the perch, following the
//            real ground height step by step (traces), stopping at ledges, walls and deep water.
// ATTENTION  one focus at a time, kept for at least FOCUS_MIN_SECONDS; re-scored every second
//            (closer, hurting it, alone = better). Someone dealing FOCUS_SHOOTER_DMG in 3 s gets
//            its attention at once - it roars and turns on them (shooter tracking: core/damage.nut).
// TURNING    no snapping: walking / stalking / idling turn gradually toward the focus; in-place turn
//            clips only for big angles; front attacks only start once it is facing its prey.
// MODES      ASSESS   after landing: looks around; a group nearby gets a display (roar, breath flare)
//            STALK    focus far away: slow, low approach (stealth set), heavy breathing as the tell
//            RUSH     run in; at pounce range a sprint_to_jump closes the gap and strikes
//            PRESS    close: a 2-3 hit combo (bites / claws / side hits), then a BEAT - a pause or a step
//                     back - before the next one (never attacks at every chance)
//            BACKOFF  heavy fire or surrounded: backs off facing them (stealth_backwards), covers with
//                     breath, then presses again - or takes off if it is still being hammered
//            IDLE     nobody to fight: walks its territory, looks around, purrs; leaves after a while
// ============================================================

Talon.Wyvern.gMode <- ""
Talon.Wyvern.gModeSince <- 0.0
Talon.Wyvern.focus <- null
Talon.Wyvern.focusSince <- 0.0
Talon.Wyvern.nextFocusCheck <- 0.0
Talon.Wyvern.unreach <- null          // player entindex -> time it may be chosen again (couldn't reach)
Talon.Wyvern.comboLeft <- 0
Talon.Wyvern.beatPending <- false
Talon.Wyvern.beatUntil <- 0.0
Talon.Wyvern.assessUntil <- 0.0
Talon.Wyvern.displayDone <- false
Talon.Wyvern.backoffSteps <- 0
Talon.Wyvern.backoffReadyAt <- 0.0
Talon.Wyvern.terrC <- null
Talon.Wyvern.terrR <- 0.0
Talon.Wyvern.wanderPt <- null
Talon.Wyvern.lastMelee <- ""
Talon.Wyvern.stalkSince <- 0.0
Talon.Wyvern.blockedSince <- 0.0
Talon.Wyvern.guardReadyAt <- 0.0      // movement blocked (ledge / wall / water) since; 0 = moving fine

// acts during which the body turns gradually toward the focus (or the wander point)
::Talon.SteerActs <- {
    idle = 50.0, idle_jitter = 50.0, idle_jitter_2 = 50.0,
    walk_forward = 55.0, run_forward = 45.0, stealth_forward = 40.0, stealth_backwards = 40.0
}

// Landed: set up the territory and start assessing.
Talon.Wyvern.BeginGround <- function(now)
{
    local T = Talon.Tuning
    terrC = perch.pos
    terrR = (perch.roam > 0.0) ? ((perch.roam > T.TERRITORY_RADIUS) ? perch.roam : T.TERRITORY_RADIUS) : 0.0
    gMode = "ASSESS"
    gModeSince = now
    assessUntil = now + RandomFloat(T.ASSESS_MIN, T.ASSESS_MAX)
    focus = null
    nextFocusCheck = 0.0
    unreach = {}
    comboLeft = 0
    beatPending = false
    beatUntil = 0.0
    displayDone = false
    backoffSteps = 0
    wanderPt = null
    lastMelee = ""
    blockedSince = 0.0
    g2LandedAt = now; g2LostSince = 0.0; g2Engaged = false; g2Look = null; g2Pause = false; locoSince = 0.0   // ground2.nut
    g2Goal = null; g2Seen = null; g2SearchUntil = 0.0; g2Warned = {}; g2DisplayAt = 0.0; g2Counter = -1; g2Leaping = false
}

Talon.Wyvern.SetMode <- function(m, now)
{
    if (m == gMode) return
    if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: ground %s -> %s", id, gMode, m))
    gMode = m
    gModeSince = now
}

// ---------- territory ----------

// One step of ground movement p -> next: the new position on the real ground, or null if it would
// leave the territory, climb / drop too steeply (wall, ledge) or wade too deep.
Talon.Wyvern.GroundStep <- function(p, next)
{
    local T = Talon.Tuning
    local U = Talon.Util
    if (terrR <= 0.0 || U.Dist2D(next, terrC) > terrR) return null
    local run = U.Dist2D(p, next)
    // traced from above the highest rise a step may make (from p.z + 20 a step up a slope found a lower surface: a
    // guard's sideways drift sank a wyvern 25 into the slope, 2026-10-10)
    local gz = Talon.Fire.GroundZ(Vector(next.x, next.y, p.z + T.GROUND_STEP + run * T.GROUND_MAX_SLOPE + 24.0))
    local dz = gz - p.z
    if (dz > T.GROUND_STEP + run * T.GROUND_MAX_SLOPE) return null       // a wall / too steep up
    if (-dz > T.GROUND_STEP + run * T.GROUND_MAX_SLOPE) return null      // a ledge
    if (("waterZ" in Talon.Map) && Talon.Map.waterZ != null && gz < Talon.Map.waterZ - T.GROUND_MAX_WADE) return null
    return Vector(next.x, next.y, gz)
}

// Can it walk the straight line from -> to (in GROUND_PROBE steps)? End position or null.
Talon.Wyvern.PathWalkable <- function(from, to)
{
    local d = Talon.Util.Dist2D(from, to)
    local n = (d / Talon.Tuning.GROUND_PROBE).tointeger() + 1
    local p = from
    for (local i = 1; i <= n; i++)
    {
        local q = from + (to - from) * (i.tofloat() / n)
        p = GroundStep(p, Vector(q.x, q.y, p.z))
        if (p == null) return null
    }
    return p
}

// ---------- attention ----------

// Damage per shooter (entindex) in the last `window` s.
Talon.Wyvern.ShooterDamage <- function(window)
{
    local sum = {}
    if (shotLog == null) return sum
    local now = Time()
    foreach (e in shotLog) if (now - e[0] <= window) sum[e[1]] <- ((e[1] in sum) ? sum[e[1]] : 0.0) + e[2]
    return sum
}

// Humans it could fight from its territory (height band, reach, line of sight).
Talon.Wyvern.GroundCandidates <- function()
{
    local T = Talon.Tuning
    local U = Talon.Util
    local out = []
    local eye = body.pos + Vector(0, 0, 90)
    local now = Time()
    foreach (h in U.HumansAlive())
    {
        local idx = h.entindex()
        if ((idx in unreach) && now < unreach[idx]) continue
        if (Talon.Director.IsCarried(h)) continue
        local o = h.GetOrigin()
        local below = body.pos.z - o.z
        if (terrR > 0.0 ? fabs(below) > T.MAUL_HEIGHT_RANGE : (below < -T.MAUL_HEIGHT_RANGE || below > T.PERCH_BREATH_DROP)) continue
        local reach = (terrR > 0.0) ? U.Dist2D(o, terrC) <= terrR + T.MAUL_REACH : U.Dist2D(o, body.pos) <= BreathRange()
        if (!reach) continue
        if (Talon.Util.Trace(eye, o + Vector(0, 0, 48), hitbox) < 0.97) continue
        out.append(h)
    }
    return out
}

Talon.Wyvern.UpdateFocus <- function(now)
{
    local T = Talon.Tuning
    local U = Talon.Util
    local valid = focus != null && focus.IsValid() && focus.GetTeam() == 3 && NetProps.GetPropInt(focus, "m_lifeState") == 0
    if (valid && now < nextFocusCheck) return
    nextFocusCheck = now + T.FOCUS_CHECK
    local cands = GroundCandidates()
    local dmg = ShooterDamage(3.0)
    local best = null
    local bestS = -1.0e9
    local curS = null
    foreach (h in cands)
    {
        local idx = h.entindex()
        local s = -U.Dist2D(h.GetOrigin(), body.pos) / 1000.0 + ((idx in dmg) ? dmg[idx] / 100.0 : 0.0)
            + (IsLone(h) ? T.FOCUS_LONE_BONUS : 0.0)
        if (h == focus) { s += T.FOCUS_STICKY; curS = s }
        if (s > bestS) { bestS = s; best = h }
    }
    if (best == null) { focus = null; return }
    if (curS == null) { focus = best; focusSince = now; return }      // lost the old one (or had none)
    if (best == focus) return
    local bidx = best.entindex()
    local shooter = (bidx in dmg) && dmg[bidx] >= T.FOCUS_SHOOTER_DMG
    if (!shooter && now - focusSince < T.FOCUS_MIN_SECONDS) return
    if (bestS < curS + (shooter ? 0.0 : T.FOCUS_SWITCH_MARGIN)) return
    focus = best
    focusSince = now
    if (shooter)
    {
        // it turns on whoever is hurting it: a roar, and the current combo is dropped
        Talon.Sound.On("roar", body.model, voicePitch)
        comboLeft = 0
        beatPending = false
        beatUntil = 0.0
        if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: turns on its shooter (player %d, %.0f damage)", id, bidx, dmg[bidx]))
    }
    else if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: focus -> player %d", id, bidx))
}

// The point the body should turn toward this tick (null = keep heading).
Talon.Wyvern.FacePoint <- function()
{
    if (g2Goal != null) return g2Goal                                   // ground2.nut: a flank / edge / search point
    if (gMode == "IDLE" && wanderPt != null) return wanderPt
    if (gMode == "IDLE" && g2Look != null) return g2Look            // ground2.nut: a pause, looking at someone
    if (focus != null && focus.IsValid()) return focus.GetOrigin()
    return null
}

// ---------- the ground brain (called whenever the current act ends) ----------

Talon.Wyvern.ChooseGroundAct <- function(now)
{
    local T = Talon.Tuning
    local U = Talon.Util
    if (T.GROUND_V2) { ChooseGroundAct2(now); return }          // ground2.nut: committed movement, clean attacks
    if (now >= groundUntil) { StartTakeoff(false); return }
    UpdateFocus(now)
    target = focus
    if (beatPending) { beatPending = false; beatUntil = now + RandomFloat(T.BEAT_MIN, T.BEAT_MAX) }

    // movement kept getting blocked toward the focus: it can't get there from here
    if (focus != null && blockedSince > 0.0 && now - blockedSince > T.GROUND_BLOCKED_SECONDS && gMode != "IDLE")
    {
        unreach[focus.entindex()] <- now + T.UNREACH_SECONDS
        if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: can't reach player %d from here", id, focus.entindex()))
        blockedSince = 0.0
        focus = null
        nextFocusCheck = 0.0
        UpdateFocus(now)
        target = focus
    }

    if (gMode == "ASSESS") { Assess(now); return }
    if (focus == null) { IdleLife(now); return }
    noTargetSince = 0.0
    wanderPt = null
    if (gMode == "IDLE") SetMode("STALK", now)

    local o = focus.GetOrigin()
    local dist = U.Dist2D(o, body.pos)
    local err = U.AngleDiff(body.yaw, U.YawTo(body.pos, o))   // + = on the left
    local ae = fabs(err)

    // backing off: heavy fire, or surrounded
    if (gMode == "BACKOFF") { ContinueBackoff(now, dist); return }
    // (surrounded only counts after it has struck: it presses into a group, hits, then gives ground)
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

    // the beat after a combo: a breath of air - a pause, a step back, a growl
    if (now < beatUntil) { Beat(now, dist); return }

    // big angles: turn in place (small ones are steered while moving / idling)
    if (ae > 135.0) { PlayAct((err > 0.0) ? "turn_90_left_fast" : "turn_90_right_fast", 0.0); return }
    if (ae > 65.0 && !(ae <= 110.0 && dist < T.SIDE_START_RANGE))
    {
        PlayAct((err > 0.0) ? "turn_90_left" : "turn_90_right", 0.0)
        return
    }

    // close and to the side: a side bite / claw (part of the combo)
    if (ae > 35.0 && dist < T.SIDE_START_RANGE)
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
            if (ae > 30.0) PlayAct((err > 0.0) ? "stealth_turn_left" : "stealth_turn_right", 0.0)
            else PlayAct("stealth_forward", T.STEALTH_SPEED)
            return
        }
    }
    if (dist <= T.STALK_FROM && gMode == "STALK") SetMode("RUSH", now)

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
            comboLeft = RandomInt(1, 2)            // the pounce opens a combo
            return
        }
    }

    // mid range: breath (lined up, off cooldown) or close in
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
        if (dist > 520.0) { SetMode("RUSH", now); PlayAct("run_forward", T.RUN_GROUND_SPEED) }
        else PlayAct("walk_forward", T.WALK_GROUND_SPEED)
        return
    }

    // close: line up, then a combo
    SetMode("PRESS", now)
    if (ae > T.GROUND_ATTACK_ALIGN) { IdleSlice(now, 0.5); return }      // a short settle while it turns to face
    local r = RandomInt(0, 2)
    PlayCombo((r == 0) ? "bite_forward" : ((r == 1) ? "claw_left" : "claw_right"), now)
}

// One hit of a combo; the last one schedules the beat.
Talon.Wyvern.PlayCombo <- function(clip, now)
{
    if (clip == lastMelee && clip == "bite_forward") clip = (RandomInt(0, 1) == 0) ? "claw_left" : "claw_right"     // vary it
    if (comboLeft <= 0) comboLeft = RandomInt(Talon.Tuning.COMBO_MIN, Talon.Tuning.COMBO_MAX)
    comboLeft--
    lastMelee = clip
    PlayAct(clip, 0.0)
    if (comboLeft <= 0) beatPending = true
}

// A short idle while the body steers (no attack this slice).
Talon.Wyvern.IdleSlice <- function(now, seconds)
{
    PlayAct((RandomInt(0, 1) == 0) ? "idle_jitter" : "idle_jitter_2", 0.0)
    actUntil = now + seconds
}

Talon.Wyvern.Beat <- function(now, dist)
{
    local T = Talon.Tuning
    local back = body.pos - Talon.Util.YawVector(body.yaw) * 170.0
    if (dist < 300.0 && terrR > 0.0 && RandomFloat(0.0, 1.0) < 0.5 && PathWalkable(body.pos, back) != null)
    {
        PlayAct("stealth_backwards", -T.STEALTH_SPEED)        // a step back, still facing them
        actUntil = actStart + Talon.IrvalClips.stealth_backwards.dur
        beatUntil = 0.0
        return
    }
    if (RandomFloat(0.0, 1.0) < 0.3) Talon.Sound.On("breath", body.model, voicePitch, 0.7)
    IdleSlice(now, (beatUntil - now > 0.3) ? beatUntil - now : 0.3)
}

Talon.Wyvern.HumansNear <- function(radius)
{
    local n = 0
    foreach (h in Talon.Util.HumansAlive())
    {
        local o = h.GetOrigin()
        if (fabs(o.z - body.pos.z) < 150.0 && Talon.Util.Dist2D(o, body.pos) < radius) n++
    }
    return n
}

// ---------- assess / display ----------

Talon.Wyvern.Assess <- function(now)
{
    local T = Talon.Tuning
    if (!displayDone && HumansNear(T.DISPLAY_RADIUS) >= T.DISPLAY_GROUP)
    {
        // a group in front of it: a threat display - a roar, and a breath flare if nobody is in reach
        displayDone = true
        Talon.Sound.On("roar", body.model, voicePitch)
        if (Talon.DEBUG) Talon.Util.Log("wyv" + id + ": threat display")
        local close = false
        foreach (h in Talon.Util.HumansAlive()) if (Talon.Util.Dist2D(h.GetOrigin(), body.pos) < BreathRange()) close = true
        if (!close && now >= breathCooldownUntil)
        {
            breathCooldownUntil = now + T.GROUND_BREATH_COOLDOWN * 0.5
            lastPatch = null
            PlayAct("fire_breath_short", 0.0)
            return
        }
        PlayAct("idle_jitter_2", 0.0)
        return
    }
    if (now < assessUntil)
    {
        IdleSlice(now, (assessUntil - now < 1.2) ? assessUntil - now + 0.05 : 1.2)
        return
    }
    SetMode((focus != null) ? "STALK" : "IDLE", now)
    stalkSince = now
    ChooseGroundAct(now)
}

// ---------- back off ----------

Talon.Wyvern.StartBackoff <- function(now)
{
    local T = Talon.Tuning
    SetMode("BACKOFF", now)
    backoffSteps = RandomInt(1, 2)
    backoffReadyAt = now + T.BACKOFF_COOLDOWN
    comboLeft = 0
    if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: backs off (2 s damage %d, %d close)", id, burst2, HumansNear(T.SURROUND_RADIUS)))
    BackoffStep(now)
}

Talon.Wyvern.BackoffStep <- function(now)
{
    local T = Talon.Tuning
    local back = body.pos - Talon.Util.YawVector(body.yaw) * 170.0
    if (backoffSteps > 0 && PathWalkable(body.pos, back) != null)
    {
        backoffSteps--
        PlayAct("stealth_backwards", -T.STEALTH_SPEED)
        actUntil = actStart + Talon.IrvalClips.stealth_backwards.dur
        return true
    }
    backoffSteps = 0
    return false
}

Talon.Wyvern.ContinueBackoff <- function(now, dist)
{
    local T = Talon.Tuning
    if (BackoffStep(now)) return
    // backed off: cover with breath if it can, else press again; still hammered = leave
    if (burst2 >= T.BACKOFF_LEAVE_DAMAGE) { StartTakeoff(false); return }
    SetMode("PRESS", now)
    if (dist < BreathRange() && now >= breathCooldownUntil)
    {
        breathCooldownUntil = now + T.GROUND_BREATH_COOLDOWN
        lastPatch = null
        PlayAct("fire_breath_short", 0.0)
        beatPending = true
        return
    }
    IdleSlice(now, 0.6)
}

// ---------- idle life ----------

Talon.Wyvern.IdleLife <- function(now)
{
    local T = Talon.Tuning
    local U = Talon.Util
    SetMode("IDLE", now)
    if (noTargetSince == 0.0) noTargetSince = now
    if (now - noTargetSince > T.MAUL_NO_TARGET_SECONDS) { StartTakeoff(false); return }
    // walking somewhere in its territory
    if (wanderPt != null)
    {
        local d = U.Dist2D(body.pos, wanderPt)
        if (d > 120.0 && blockedSince == 0.0)
        {
            local err = U.AngleDiff(body.yaw, U.YawTo(body.pos, wanderPt))
            if (fabs(err) > 70.0) PlayAct((err > 0.0) ? "turn_90_left" : "turn_90_right", 0.0)
            else PlayAct("walk_forward", T.WALK_GROUND_SPEED)
            return
        }
        wanderPt = null
    }
    local r = RandomFloat(0.0, 1.0)
    if (terrR > 0.0 && r < 0.4)
    {
        // pick a walkable spot in the territory
        for (local k = 0; k < 4; k++)
        {
            local a = RandomFloat(0.0, 360.0)
            local p = terrC + U.YawVector(a) * RandomFloat(150.0, terrR * 0.7)
            if (U.Dist2D(p, body.pos) > 250.0 && PathWalkable(body.pos, p) != null) { wanderPt = p; break }
        }
        if (wanderPt != null) { IdleLife(now); return }
    }
    if (r < 0.6)
    {
        PlayAct((RandomInt(0, 1) == 0) ? "turn_90_left" : "turn_90_right", 0.0)     // looks around
        return
    }
    if (RandomFloat(0.0, 1.0) < 0.35) Talon.Sound.On("purr", body.model, voicePitch, 0.8)
    local c = RandomInt(0, 2)
    PlayAct((c == 0) ? "idle" : ((c == 1) ? "idle_jitter" : "idle_jitter_2"), 0.0)
    actUntil = now + RandomFloat(1.5, 3.0)
}
