// ============================================================
// talon/wyvern/drake2.nut - Drake, v2 (mapper 2026-10-11, DRAKE_V2; false = drake.nut's fight as before)
//
// Measured before (600 s mock fight, 2026-10-10): he dodged out of his OWN attacks whenever shot during a wind-up
// (10 in phase 1 - the claw finisher never landed, the right claw once in 8 combos); seven breaths in a row; the target
// re-picked as "the nearest human" every tick; a yaw snap between combo hits; his sprint / turn / idle clips unused;
// phase 2 = lasers with 8-12 s of idle hovering between; phase 3 = 47 s, mostly a laser sortie.
//
//   CLEAN      a dodge never cuts his own attack (dodges happen between attacks, away from the heaviest fire); combo
//              swings track the target with a turn rate up to the strike (no snap) and a combo ends when the target
//              got out of reach; hit reacts by the side the fire comes from; in the air fly_hit / fly_dodge_stand
//   FOCUS      a sticky focus re-scored every DRAKE2_FOCUS_CHECK s (near, hurting him); whoever deals
//              DRAKE2_SHOOTER_SWITCH in 3 s gets his attention at once (a roar)
//   VARIETY    attacks weighted by distance, never the same kind three times running; sprint chases (sprint_start /
//              sprint_forward / _left_60 / _right_60 / sprint_end) across the arena; in-place turn clips for big turns;
//              idle variety and a taunt when nobody is in reach
//   PHASE 2    fireball volleys from the air between lasers, lasers in pairs now and then, a shorter hover
//   PHASE 3    he duels on foot DRAKE2_P3_DUEL_FIRST s before the first sortie; bite -> claws chains; sprints from closer
//   CROWD      (2026-10-29) on foot, every DRAKE2_CROWD_EVERY_MIN..MAX s an attack on the arena: the sweeping breath, the
//              fireball barrage at his ranged shooters, the charge at the back line (CrowdAttack)
// ============================================================

::Talon.Drake.focus <- null
::Talon.Drake.focusAt <- 0.0
::Talon.Drake.focusSince <- 0.0     // his focus held at least DRAKE2_FOCUS_HOLD (no twitching)
::Talon.Drake.roarAt <- 0.0
::Talon.Drake.shotLog <- []          // [time, player entindex, damage] (core/damage.nut NoteShooter)
::Talon.Drake.history <- []          // the last attack kinds
::Talon.Drake.sprint <- null         // a sprint chase under way: { until }
::Talon.Drake.sprintReadyAt <- 0.0
::Talon.Drake.volleyAt <- 0.0
::Talon.Drake.p3Ground <- 0.0        // seconds on foot in phase 3 (the first sortie waits for DRAKE2_P3_DUEL_FIRST)
::Talon.Drake.p3Flew <- false        // a phase 3 sortie has really flown (drake.nut's sortieFlown is also set by the
                                     // landing that STARTS phase 3 when it began in the air - it skipped the duel)
::Talon.Drake.reactAt <- 0.0
::Talon.Drake.idleAt <- 0.0
::Talon.Drake.dodgeOwed <- 0.0     // heavy fire during one of his attacks: a dodge right after it
::Talon.Drake.crowdAt <- 0.0       // the next crowd attack on foot (CrowdAttack)
::Talon.Drake.chargeTarget <- null // the charge: whom he sprints at (his focus, pinned)...
::Talon.Drake.chargeUntil <- 0.0   // ...until this (0 = no charge)
::Talon.Drake.chargeRan <- false   // ...its sprint has begun
::Talon.Drake.chargeHit <- {}      // ...humans trampled (once each)

// script Talon.DrakeStats (and the simulator's summary)
if (!("DrakeStats" in Talon)) ::Talon.DrakeStats <- { attacks = {}, maxRepeat = 0, cut = 0, switches = 0, sprints = 0, volleys = 0,
    airReacts = 0, groundDodges = 0, groundHits = 0, turns = 0, p3Duel = -1.0, pairs = 0, taunts = 0 }
::Talon.Drake.Stat <- function(k) { Talon.DrakeStats[k] <- Talon.DrakeStats[k] + 1 }

::Talon.Drake.V2Reset <- function()
{
    focus = null; focusAt = 0.0; focusSince = 0.0; roarAt = 0.0; shotLog = []; history = []; sprint = null; sprintReadyAt = 0.0
    volleyAt = 0.0; p3Ground = 0.0; p3Flew = false; reactAt = 0.0; idleAt = 0.0; dodgeOwed = 0.0
    crowdAt = 0.0; chargeTarget = null; chargeUntil = 0.0; chargeRan = false; chargeHit = {}
}

// core/damage.nut: a human's hit on his hitbox
::Talon.Drake.NoteShooter <- function(idx, dmg)
{
    local now = Time()
    shotLog.append([now, idx, dmg])
    while (shotLog.len() > 0 && now - shotLog[0][0] > 5.0) shotLog.remove(0)
}
::Talon.Drake.ShooterDamage <- function(window)
{
    local sum = {}
    local now = Time()
    foreach (e in shotLog) if (now - e[0] <= window) sum[e[1]] <- ((e[1] in sum) ? sum[e[1]] : 0.0) + e[2]
    return sum
}
// The heaviest shooter of the last `window` s (a player handle) or null
::Talon.Drake.HeaviestShooter <- function(window)
{
    local best = null, bestD = 0.0
    foreach (idx, d in ShooterDamage(window))
    {
        local h = Talon.Util.HumanByIndex(idx)
        if (h != null && d > bestD) { bestD = d; best = h }
    }
    return best
}

// PollDamage's per-act bookkeeping (drake.nut PlayAct): an attack replaced by a reaction before its end = cut
::Talon.Drake.ATTACK_KINDS <- { claw = 1, bite = 1, fireball = 1, breath = 1, dash = 1, lasershot = 1, sweep = 1, barrage = 1 }
::Talon.Drake.StatAct <- function(name, kind)
{
    if (act != null && (act.kind in ATTACK_KINDS) && Time() < act.start + act.dur - 0.05
        && (kind == "dodge" || kind == "flinch" || kind == "airhit")) Stat("cut")
}

// ---------- focus ----------

::Talon.Drake.PickTarget2 <- function()
{
    local T = Talon.Tuning
    local U = Talon.Util
    local now = Time()
    // the charge: its target is pinned until the charge ends (CrowdAttack)
    if (chargeTarget != null && now < chargeUntil && chargeTarget.IsValid() && chargeTarget.GetTeam() == 3
        && NetProps.GetPropInt(chargeTarget, "m_lifeState") == 0) return chargeTarget
    local valid = focus != null && focus.IsValid() && focus.GetTeam() == 3 && NetProps.GetPropInt(focus, "m_lifeState") == 0
        && InArena(focus.GetOrigin(), -T.DRAKE_HUNT_MARGIN)
    // someone right in front of his claws while his focus is farther off: that one, at once
    if (valid && now - focusSince < T.DRAKE2_FOCUS_HOLD) return focus           // just switched: hold it a moment
    if (valid && U.Dist2D(focus.GetOrigin(), pos) > T.DRAKE2_IN_FACE * 2.0)
        foreach (h in U.HumansAlive())
            if (U.Dist2D(h.GetOrigin(), pos) <= T.DRAKE2_IN_FACE && fabs(h.GetOrigin().z - pos.z) < 120.0) { focus = h; focusSince = now; focusAt = now + T.DRAKE2_FOCUS_CHECK; Stat("switches"); return focus }
    if (valid && now < focusAt) return focus
    focusAt = now + T.DRAKE2_FOCUS_CHECK
    local dmg = ShooterDamage(3.0)
    local best = null, bestS = -1.0e9
    foreach (h in U.HumansAlive())
    {
        local o = h.GetOrigin()
        if (!InArena(o, -T.DRAKE_HUNT_MARGIN)) continue
        local idx = h.entindex()
        // the fire of someone he can reach on foot counts fully; from beyond the arena's edge a tenth (he can't go there:
        // a shooter 1370 out kept him at range all phase 1, 2026-10-11)
        local s = Score(h, dmg) + ((h == focus && valid) ? T.DRAKE2_FOCUS_STICKY : 0.0)
        if (s > bestS) { bestS = s; best = h }
    }
    if (best != focus && best != null)
    {
        local shooter = (best.entindex() in dmg) && dmg[best.entindex()] >= T.DRAKE2_SHOOTER_SWITCH && InArena(best.GetOrigin(), -T.DRAKE2_REACH_MARGIN)
        // (a shooter too must clearly out-score his focus: skipping that for shooters ping-ponged him between two of
        // them, 123 switches in a fight)
        if (valid && bestS < Score(focus, dmg) + T.DRAKE2_FOCUS_STICKY + 0.3) return focus
        Stat("switches")
        if (shooter && now >= roarAt)
        {
            roarAt = now + 6.0
            Talon.Sound.On("roar", model, T.DRAKE_VOICE_PITCH)
            Talon.Util.Log(format("Drake: turns on his shooter (player %d, %.0f damage)", best.entindex(), dmg[best.entindex()]))
        }
    }
    if (best != focus) focusSince = now
    focus = best
    return focus
}

// How much he wants human h: nearer is better; whoever hurts him (fully if he can reach them on foot, a tenth from beyond
// the arena's edge); and anyone at his claws (DRAKE2_IN_FACE) above all - a distant shooter never pulls him off them
// (the two rules fought each other every second: 298 switches in a fight, 2026-10-11)
::Talon.Drake.Score <- function(h, dmg)
{
    local T = Talon.Tuning
    local o = h.GetOrigin()
    local idx = h.entindex()
    local d = Talon.Util.Dist2D(o, pos)
    local crowd = 0
    foreach (q in Talon.Util.HumansAlive()) if (q != h && Talon.Util.Dist2D(q.GetOrigin(), o) <= T.DRAKE2_CROWD_RADIUS) crowd++
    return -d / 1000.0 + ((idx in dmg) ? dmg[idx] / (InArena(o, -T.DRAKE2_REACH_MARGIN) ? 100.0 : 1000.0) : 0.0)
        + ((d <= T.DRAKE2_IN_FACE && fabs(o.z - pos.z) < 120.0) ? T.DRAKE2_IN_FACE_BONUS : 0.0)
        + crowd * T.DRAKE2_CROWD_BONUS                  // (the group, not one runner - ground overhaul 2026-10-12)
}

// ---------- reactions ----------

// The side (relative to his facing) the heaviest fire of the last 2 s comes from: "front" / "left" / "right" / "back"
::Talon.Drake.FireSide <- function()
{
    local h = HeaviestShooter(2.0)
    if (h == null) return "front"
    local e = Talon.Util.AngleDiff(yaw, Talon.Util.YawTo(pos, h.GetOrigin()))     // + = left
    if (fabs(e) <= 45.0) return "front"
    if (fabs(e) >= 135.0) return "back"
    return (e > 0.0) ? "left" : "right"
}

// On the ground, between attacks (act == null): a burst makes him dodge away from the fire, or flinch from its side
::Talon.Drake.GroundReact2 <- function(now, b1)
{
    local T = Talon.Tuning
    flinchReadyAt = now + T.DRAKE_FLINCH_COOLDOWN
    local side = FireSide()
    if (now >= dodgeReadyAt && RandomFloat(0.0, 1.0) < T.DRAKE2_DODGE_SHARE && DodgeAway(now, format("burst %d", b1))) return
    PlayAct("ground_hit_" + side, "flinch")
    Stat("groundHits")
    Talon.Sound.On("pain", model, T.DRAKE_VOICE_PITCH)
}

// A dodge away from the heaviest fire (left -> right, right -> left, ahead -> back or a side), if it stays in the arena
::Talon.Drake.DodgeAway <- function(now, why)
{
    local T = Talon.Tuning
    local side = FireSide()
    local nm = (side == "left") ? "ground_dodge_right" : ((side == "right") ? "ground_dodge_left"
        : ((RandomInt(0, 2) == 0) ? "ground_dodge_back" : ((RandomInt(0, 1) == 0) ? "ground_dodge_left" : "ground_dodge_right")))
    local m = ClipMove(nm)
    if (!InArena(pos + m, T.DRAKE_ARENA_PAD)) return false
    dodgeReadyAt = now + Clip(nm).dur + T.DRAKE_DODGE_COOLDOWN          // (from the dodge's end)
    PlayAct(nm, "dodge", null, null, m, true)
    Stat("groundDodges")
    Talon.Util.Log(format("Drake: dodges (%s, %s from the %s)", nm, why, side))
    return true
}

// In the air, hovering (no act, no laser): a burst makes him flinch to the side it came from, or side-step out of it
::Talon.Drake.AirReact2 <- function(now, b1)
{
    local T = Talon.Tuning
    reactAt = now + T.DRAKE2_AIR_REACT_COOLDOWN
    local side = FireSide()
    local left = side == "left" || (side != "right" && RandomInt(0, 1) == 0)
    if (RandomFloat(0.0, 1.0) < 0.5 || now < dodgeReadyAt)        // (a side-step is a dodge: on its cooldown - else a flinch)
    {
        PlayAct(left ? "fly_hit_left" : "fly_hit_right", "airhit")
        Talon.Sound.On("pain", model, T.DRAKE_VOICE_PITCH)
    }
    else
    {
        // a side-step in the air, away from the fire (the clip has no travel: DRAKE2_AIR_DODGE_STEP is handed to it)
        local away = Talon.Util.YawVector(yaw + (left ? -90.0 : 90.0)) * T.DRAKE2_AIR_DODGE_STEP
        if (!InArena(pos + away, -200.0)) away = away * -1.0
        local nm = left ? "fly_dodge_stand_right" : "fly_dodge_stand_left"
        dodgeReadyAt = now + Clip(nm).dur + T.DRAKE_DODGE_COOLDOWN
        Talon.Util.Log("Drake: side-steps in the air")
        PlayAct(nm, "airdodge", null, null, away, true)
    }
    Stat("airReacts")
}

// ---------- on foot ----------

// Weighted attack choice by distance, never the same kind three times running (twice: half the weight)
::Talon.Drake.ChooseAttack <- function(d, off)
{
    local T = Talon.Tuning
    local opts = []
    // phase 3 opens with the laser shot on foot, wherever the target stands (it crosses the whole arena) - then by chance
    if (T.FEATURE_DRAKE_LASERSHOT && phase >= 3 && !p3Shot && Time() >= laserShotAt && lasers != null && lasers[0] != null && lasers[1] != null) return "lasershot"
    if (d < T.DRAKE_MELEE_RANGE) { opts.append(["claw", 0.55]); opts.append(["bite", 0.35]); if (off < 20.0) opts.append(["breath", 0.1]) }
    else if (d < T.DRAKE2_LUNGE_FROM)
    {
        // lunge range (ground overhaul 2026-10-12: he circled here instead of attacking): claws / bite carry him in
        opts.append(["claw", 0.5]); opts.append(["bite", 0.3])
        if (d < BreathRange() && off < 20.0) opts.append(["breath", 0.2])
    }
    else
    {
        if (d < BreathRange()) opts.append(["breath", T.DRAKE_BREATH_CHANCE])
        if (T.DRAKE_FIREBALL_PARTICLE != "") opts.append(["fireball", T.DRAKE_FIREBALL_CHANCE])
        if (d >= T.DRAKE_DASH_MIN && Time() >= dashReadyAt) opts.append(["dash", 0.35])
        if (T.DRAKE2_RUN_BREATH > 0.0 && d >= T.DRAKE2_RUN_BREATH_MIN && d <= T.DRAKE2_RUN_BREATH_MAX && off < 20.0)
            opts.append(["runbreath", T.DRAKE2_RUN_BREATH])
        opts.append(["close", 0.12])                     // (0.45 before the ground overhaul: he walked instead of attacking)
        if (T.FEATURE_DRAKE_LASERSHOT && phase >= 3 && d >= T.DRAKE2_LASERSHOT_MIN && Time() >= laserShotAt && lasers != null && lasers[0] != null && lasers[1] != null)
            opts.append(["lasershot", T.DRAKE2_LASERSHOT_CHANCE])      // phase 3: the laser shot (mapper 2026-10-12)
    }
    local n = history.len()
    local total = 0.0
    foreach (o in opts)
    {
        if (o[0] != "close" && n >= 2 && history[n - 1] == o[0] && history[n - 2] == o[0]) o[1] = 0.0
        else if (o[0] != "close" && n >= 1 && history[n - 1] == o[0]) o[1] *= 0.5
        total += o[1]
    }
    if (total <= 0.0) return "close"
    local r = RandomFloat(0.0, total)
    foreach (o in opts) { r -= o[1]; if (r <= 0.0) return o[0] }
    return opts[opts.len() - 1][0]
}

::Talon.Drake.Did <- function(kind)
{
    history.append(kind)
    while (history.len() > 6) history.remove(0)
    local A = Talon.DrakeStats.attacks
    A[kind] <- ((kind in A) ? A[kind] : 0) + 1
    local run = 0
    for (local i = history.len() - 1; i >= 0 && history[i] == kind; i--) run++
    if (run > Talon.DrakeStats.maxRepeat) Talon.DrakeStats.maxRepeat = run
}

::Talon.Drake.ThinkGround2 <- function(now, dt)
{
    local T = Talon.Tuning
    local U = Talon.Util
    pos = Vector(pos.x, pos.y, floorZ)
    if (phase == 3) p3Ground += dt
    if (ult != null) { UpdateUlt(now, dt); return }                // the mega-death beam (drake.nut)
    // phase 3 opens with the laser shot (critic 2026-10-12: a turn / chase / buffet used to come first)
    if (T.FEATURE_DRAKE_LASERSHOT && phase >= 3 && !p3Shot && target != null && target.IsValid() && now >= laserShotAt && lasers != null && lasers[0] != null && lasers[1] != null)
    {
        sprint = null
        if (LaserShot()) { Did("lasershot"); nextAttackAt = now + 1.0; return }
    }
    if (ultPending && phase >= 3) { sprint = null; StartUlt(); return }
    if (phase == 2 && now < diveRecoverUntil) { sprint = null; SetClip("idle_03"); return }     // after the dive bomb: his window
    if (phase == 2 && now >= p2GroundUntil) { sprint = null; p2Passes = 0; TakeOff(); return }
    // phase 3: the first sortie only after a real duel on foot
    if (phase == 3 && now >= sortieAt && (p3Flew || p3Ground >= T.DRAKE2_P3_DUEL_FIRST))
    {
        if (!p3Flew && Talon.DrakeStats.p3Duel < 0.0) Talon.DrakeStats.p3Duel = p3Ground
        p3Flew = true
        sprint = null
        laserQueue = ["jump", "crouch"]
        if (RandomInt(0, 1) == 0) laserQueue.reverse()
        TakeOff()
        return
    }
    // heavy fire during his last attack: the answer now that it has landed (never during it)
    if (dodgeOwed > 0.0)
    {
        local owed = now - dodgeOwed < 1.5 && now >= dodgeReadyAt
        dodgeOwed = 0.0
        if (owed && DodgeAway(now, "fire during his attack")) return
    }
    if (target == null) { sprint = null; IdleLife2(now); return }
    local o = target.GetOrigin()
    local d = U.Dist2D(o, pos)
    if (sprint != null) { SprintTick(now, dt, o, d); return }
    // an attack on the whole arena every DRAKE2_CROWD_EVERY_MIN..MAX s (mapper 2026-10-29: the duel on one focus left the
    // crowd standing back, shooting); nothing fits now: a look again in a second
    if (T.FEATURE_DRAKE_CROWD && T.DRAKE2_CROWD_EVERY_MAX > 0.0)
    {
        if (crowdAt <= 0.0) crowdAt = now + T.DRAKE2_CROWD_FIRST
        if (now >= crowdAt)
        {
            crowdAt = now + RandomFloat(T.DRAKE2_CROWD_EVERY_MIN, T.DRAKE2_CROWD_EVERY_MAX) * ((phase == 3) ? T.DRAKE2_CROWD_P3_SCALE : 1.0) * ClockCool()
            if (CrowdAttack(now)) return
            crowdAt = now + 1.0
        }
    }
    // crowded (humans hugging him): the wing buffet throws them back (mapper 2026-10-12)
    if (T.FEATURE_DRAKE_BUFFET && now >= buffetAt && Crowd(T.DRAKE2_BUFFET_RANGE) >= T.DRAKE2_BUFFET_CROWD) { Buffet(); return }
    if (TailDue()) { TailSweep(); return }                       // someone behind him (mapper 2026-10-13)
    if (RoarDue()) { RoarStagger(); return }                     // a crowd round him, phase 2+
    local off = FaceTowards(o, T.DRAKE_TURN_RATE, dt)
    local enraged = phase == 3
    local cool = (enraged ? T.DRAKE_ENRAGED_COOLDOWN_SCALE : 1.0) * ClockCool()     // (x the enrage clock)
    // facing well away and standing: a real turn (the clip turns him; no spinning on the spot)
    if (off > T.DRAKE2_TURN_CLIP_FROM)
    {
        local err = U.AngleDiff(yaw, U.YawTo(pos, o))
        local nm = (off > 135.0) ? ((err > 0.0) ? "turn_left_180" : "turn_right_180") : ((err > 0.0) ? "turn_left_90" : "turn_right_90")
        PlayAct(nm, "turn", null, null, ClipMove(nm))
        act.turnRate <- Clip(nm).turn / Clip(nm).dur
        Stat("turns")
        return
    }
    // far across the arena: a sprint chase (the dash covers the middle distances)
    foreach (k in ChaseOrder(now, d, off, enraged))
    {
        if (k == "sprint" && StartSprint(now, d)) return
        if (k == "dash" && Dash(d))
        {
            dashReadyAt = now + T.DRAKE_DASH_COOLDOWN
            nextAttackAt = now + 0.3
            Did("dash")
            return
        }
    }
    if (now >= nextAttackAt && off < 25.0)
    {
        local next = now + RandomFloat(T.DRAKE_ATTACK_COOLDOWN_MIN, T.DRAKE_ATTACK_COOLDOWN_MAX) * cool
        local k = ChooseAttack(d, off)
        if (k == "claw") { ClawCombo2(); Did("claw"); nextAttackAt = next; return }
        if (k == "bite") { Bite2(enraged); Did("bite"); nextAttackAt = next; return }
        if (k == "breath") { Breath(); Did("breath"); nextAttackAt = next; return }
        if (k == "fireball") { Fireball(); Did("fireball"); nextAttackAt = next; return }
        if (k == "lasershot" && LaserShot()) { Did("lasershot"); nextAttackAt = next; return }
        if (k == "runbreath") { RunBreath(); Did("runbreath"); nextAttackAt = next; return }
        if (k == "dash" && Dash(d)) { dashReadyAt = now + T.DRAKE_DASH_COOLDOWN; Did("dash"); nextAttackAt = now + 0.3; return }
        nextAttackAt = now + T.DRAKE_RETHINK
    }
    Footwork(now, dt, d, enraged)
}

// ---------- the wing buffet (on foot, mapper 2026-10-12) ----------
// DRAKE2_BUFFET_CROWD humans within DRAKE2_BUFFET_RANGE: takeoff_inplace_1's crouch, slowed (DRAKE2_BUFFET_RATE - the
// warning, a roar), the downbeat throws everyone within DRAKE2_BUFFET_RADIUS back and up; cut before his feet leave the floor.
::Talon.Drake.buffetAt <- 0.0
::Talon.Drake.Crowd <- function(r)
{
    local n = 0
    foreach (h in Talon.Util.HumansAlive())
    {
        local o = h.GetOrigin()
        if (Talon.Util.Dist2D(o, pos) <= r && fabs(o.z - pos.z) < 150.0) n++
    }
    return n
}

::Talon.Drake.Buffet <- function()
{
    local T = Talon.Tuning
    buffetAt = Time() + T.DRAKE2_BUFFET_COOLDOWN
    sprint = null
    Talon.Util.Log(format("Drake: wing buffet (%d round him)", Crowd(T.DRAKE2_BUFFET_RANGE)))
    Talon.Sound.On("roar", model, T.DRAKE_VOICE_PITCH)
    PlayAct("takeoff_inplace_1", "buffet", [[T.DRAKE2_BUFFET_AT, function() { Talon.Drake.BuffetBlast() }],
        [T.DRAKE2_BUFFET_CUT, function() {
            local D = Talon.Drake
            D.act = null
            D.curClip = ""
            D.pos = Vector(D.pos.x, D.pos.y, D.floorZ)
            D.nextAttackAt = Time() + 0.6
        }]], null, null, true)
    act.dur = Clip("takeoff_inplace_1").dur / T.DRAKE2_BUFFET_RATE
    if ("SetPlaybackRate" in model) model.SetPlaybackRate(T.DRAKE2_BUFFET_RATE)
    Did("buffet")
}

::Talon.Drake.BuffetBlast <- function()
{
    local T = Talon.Tuning
    local c = Vector(pos.x, pos.y, floorZ)
    local n = 0
    foreach (h in Talon.Util.HumansAlive())
    {
        local o = h.GetOrigin()
        local d = Talon.Util.Dist2D(o, c)
        if (d > T.DRAKE2_BUFFET_RADIUS || fabs(o.z - floorZ) > 150.0) continue
        local away = Vector(o.x - c.x, o.y - c.y, 0.0)
        local l = away.Length()
        away = (l > 1.0) ? away * (1.0 / l) : Talon.Util.YawVector(yaw)
        local push = T.DRAKE2_BUFFET_PUSH * (1.0 - 0.5 * d / T.DRAKE2_BUFFET_RADIUS)
        h.SetAbsVelocity(EdgeSafe(o, away, push, T.DRAKE2_BUFFET_LIFT))      // (never over the arena's edge)
        h.TakeDamage(T.DRAKE2_BUFFET_DAMAGE * Enraged(), 128, model)
        n++
    }
    Talon.Util.Log(format("Drake: the buffet throws %d back", n))
    Talon.Util.Shake(pos, T.SHAKE_DRAKE_TAKEOFF)
    Talon.Util.OneShotParticle(T.ROAR_BLAST_PARTICLE, c, 3.0)
    Talon.Util.OneShotParticle(T.WASH_PARTICLE_DRAKE, c, 1.5)
}

// drake.nut's footwork (close in / duel distance / circle-strafe / back off), unchanged
::Talon.Drake.Footwork <- function(now, dt, d, enraged)
{
    local T = Talon.Tuning
    local fwd = Talon.Util.YawVector(yaw)
    local side = Talon.Util.YawVector(yaw + 90.0 * strafeSide)
    if (now >= strafeUntil) { strafeSide = -strafeSide; strafeUntil = now + RandomFloat(1.5, 3.5) }
    local v = null
    local run = enraged
    // (ground overhaul 2026-10-12: he kept a duel distance and circled - now he comes straight in, running, and only
    // sidesteps round his target while he is in claw range waiting for the next swing)
    if (d > T.DRAKE_MELEE_RANGE * 0.8) { v = fwd; run = true }
    else v = side + fwd * 0.2
    local spd = (run ? Clip("strafe_run_n").spd : Clip("strafe_walk_n").spd) * T.DRAKE_CLIP_SCALE * T.DRAKE_GROUND_SPEED
    local l = v.Length()
    v = v * (spd / ((l > 0.01) ? l : 1.0))                 // (spd is scaled already - critic 2026-10-11: x0.75 twice = a moonwalk)
    local next = pos + v * dt
    if (!InArena(next, T.DRAKE_ARENA_PAD)) { v = (Talon.Map.arena.pos - pos); v = Vector(v.x, v.y, 0.0); v = v * (spd / v.Length()); next = pos + v * dt }
    pos = Vector(next.x, next.y, floorZ)
    SetClip(StrafeClip(v, run))
}

// A sprint chase: sprint_start (its travel, shortened to fit), the sprint loop steering at him, sprint_end into melee
// A chase: the moves he may open it with, in the order he tries them - the sprint (far) and the ground dash (middle
// distances); when both are ready the dash goes first DRAKE2_DASH_OPENER of the time (mapper 2026-10-11: with +25% ground
// speed the sprint always came first and the dash all but vanished)
::Talon.Drake.ChaseOrder <- function(now, d, off, enraged)
{
    local T = Talon.Tuning
    local sprintFrom = enraged ? T.DRAKE2_SPRINT_FROM_P3 : T.DRAKE2_SPRINT_FROM
    local canSprint = d >= sprintFrom && now >= sprintReadyAt && off < 30.0
    local canDash = d >= T.DRAKE_DASH_MIN * T.DRAKE_DASH_GAP_SCALE && now >= dashReadyAt && off < 25.0
    if (canDash && canSprint) return (RandomFloat(0.0, 1.0) < T.DRAKE2_DASH_OPENER) ? ["dash", "sprint"] : ["sprint", "dash"]
    if (canSprint) return ["sprint"]
    if (canDash) return ["dash"]
    return []
}

::Talon.Drake.StartSprint <- function(now, d)
{
    local T = Talon.Tuning
    local full = ClipMove("sprint_start")
    local k = Talon.Util.Clamp((d - T.DRAKE_MELEE_RANGE - 300.0) * 0.5 / full.Length(), 0.5, 1.0)
    local m = full * k
    if (!InArena(pos + m, T.DRAKE_ARENA_PAD)) return false
    sprintReadyAt = now + T.DRAKE2_SPRINT_COOLDOWN
    Talon.Util.Log(format("Drake: sprints at player %d (%.0f away)", target.entindex(), d))
    Talon.Sound.On("roar", model, T.DRAKE_VOICE_PITCH, 0.8)
    Stat("sprints")
    PlayAct("sprint_start", "sprint", null, function() { Talon.Drake.sprint = { until = Time() + 4.0 }; Talon.Drake.curClip = "" }, m)
    return true
}

::Talon.Drake.SprintTick <- function(now, dt, o, d)
{
    local T = Talon.Tuning
    local U = Talon.Util
    local endLen = Clip("sprint_end").dx * T.DRAKE_CLIP_SCALE
    // close enough for the stop to carry him into melee range (or out of time / out of room): sprint_end
    local stopAt = d - T.DRAKE_MELEE_RANGE * 0.7
    if (stopAt <= endLen || now >= sprint.until)
    {
        sprint = null
        local f = U.YawVector(yaw)
        local len = U.Clamp(stopAt, endLen * 0.5, endLen)
        local m = f * len
        if (!InArena(pos + m, T.DRAKE_ARENA_PAD)) m = f * (endLen * 0.5)
        if (!InArena(pos + m, T.DRAKE_ARENA_PAD)) m = null
        PlayAct("sprint_end", "sprint", null, function() { Talon.Drake.nextAttackAt = Time(); Talon.Drake.curClip = "" }, m)
        return
    }
    local err = U.AngleDiff(yaw, U.YawTo(pos, o))
    FaceTowards(o, T.DRAKE2_SPRINT_TURN, dt)
    local spd = Clip("sprint_forward").spd * T.DRAKE_CLIP_SCALE * T.DRAKE_GROUND_SPEED
    local next = pos + U.YawVector(yaw) * (spd * dt)
    if (!InArena(next, T.DRAKE_ARENA_PAD)) { sprint.until = 0.0; return }       // the arena's edge: the stop, next tick
    pos = Vector(next.x, next.y, floorZ)
    SetClip((err > 20.0) ? "sprint_left_60" : ((err < -20.0) ? "sprint_right_60" : "sprint_forward"))
}

// Nobody in reach: idles in turn (each to its end), now and then a taunt (a roar, looking round)
::Talon.Drake.IdleLife2 <- function(now)
{
    if (now < idleAt) return
    local T = Talon.Tuning
    local idles = ["idle_01_improved", "idle_02", "idle_02_look_right", "idle_04"]
    local nm = idles[RandomInt(0, idles.len() - 1)]
    curClip = ""
    SetClip(nm)
    idleAt = now + Clip(nm).dur
    if (RandomFloat(0.0, 1.0) < T.DRAKE2_TAUNT_CHANCE)
    {
        Talon.Sound.On("roar", model, T.DRAKE_VOICE_PITCH)
        Stat("taunts")
    }
}

// Claws, each swing tracking the target until its strike; the next swing only if the target is still in reach
::Talon.Drake.ClawCombo2 <- function()
{
    local T = Talon.Tuning
    Talon.Util.Log("Drake: claw combo")
    ClawSwing("attack_left_claw", "left claw", T.DRAKE_CLAW_DAMAGE, T.DRAKE_MELEE_REACH, 55.0, function() {
        if (!Talon.Drake.StillInReach()) return
        Talon.Drake.ClawSwing("attack_right_claw", "right claw", T.DRAKE_CLAW_DAMAGE, T.DRAKE_MELEE_REACH, 55.0, function() {
            if (!Talon.Drake.StillInReach()) return
            Talon.Drake.ClawSwing("attack_claws", "claw finisher", T.DRAKE_CLAW_FINISH_DAMAGE, T.DRAKE_MELEE_REACH + 20.0, 70.0, null)
        }.bindenv({ T = T }))
    }.bindenv({ T = T }))
}
::Talon.Drake.ClawSwing <- function(clip, what, dmg, reach, arc, onEnd)
{
    PlayAct(clip, "claw", [[Talon.Tuning.DRAKE_CLAW_HIT_AT, function() { Talon.Drake.StrikeCone(reach, arc, dmg, what) }.bindenv({ reach = reach, arc = arc, dmg = dmg, what = what })]],
        onEnd, null, true)
    act.track <- Talon.Tuning.DRAKE_CLAW_HIT_AT
    Lunge()
}

// The swing carries him in to claw range (ground overhaul 2026-10-12): forward at DRAKE2_LUNGE_SPEED x his run while the
// target is out of reach (UpdateAct's fwdSpeed: it stops at claw range, never out of the arena)
::Talon.Drake.Lunge <- function()
{
    local T = Talon.Tuning
    if (act != null && target != null && target.IsValid() && Talon.Util.Dist2D(target.GetOrigin(), pos) > T.DRAKE_MELEE_RANGE * 0.8)
        act.fwdSpeed <- Clip("strafe_run_n").spd * T.DRAKE_CLIP_SCALE * T.DRAKE_GROUND_SPEED * T.DRAKE2_LUNGE_SPEED
}
::Talon.Drake.StillInReach <- function()
{
    return target != null && target.IsValid() && Talon.Util.Dist2D(target.GetOrigin(), pos) <= Talon.Tuning.DRAKE_MELEE_REACH * 1.5
}

// A bite tracking the target; enraged (phase 3), a bite that lands in reach often flows into the claws
::Talon.Drake.Bite2 <- function(enraged)
{
    local T = Talon.Tuning
    Talon.Util.Log("Drake: bite")
    PlayAct("attack_bite_front", "bite", [[T.DRAKE_BITE_HIT_AT, function() { Talon.Drake.StrikeCone(T.DRAKE_MELEE_REACH, 35.0, T.DRAKE_BITE_DAMAGE, "bite") }.bindenv({ T = T })]],
        enraged ? function() {
            local D = Talon.Drake
            if (D.StillInReach() && RandomFloat(0.0, 1.0) < Talon.Tuning.DRAKE2_P3_CHAIN) { D.Did("claw"); D.ClawCombo2() }
        } : null, null, true)
    act.track <- T.DRAKE_BITE_HIT_AT
    Lunge()
}

// The running fire breath (mapper 2026-10-11: run_firebreath = firebreath_grounded's upper body over run_forward's legs,
// pipeline/talon_anim_merge.py): he charges at his focus breathing straight ahead, tracking them as he runs; the flame
// and its damage are the standing breath's ticks, aimed where he faces (no sweep). Stops advancing at claw range.
::Talon.Drake.RunBreath <- function()
{
    local T = Talon.Tuning
    breathKey++
    local key = "drake:" + breathKey
    Talon.Util.Log("Drake: running fire breath")
    Talon.Sound.On("roar", model, T.DRAKE_VOICE_PITCH)
    local events = [[T.DRAKE_BREATH_FROM, function() { Talon.Drake.BreathFx(true) }]]
    local n = 24
    for (local i = 0; i <= n; i++)
        events.append([T.DRAKE_BREATH_FROM + (T.DRAKE_BREATH_TO - T.DRAKE_BREATH_FROM) * i / n,
            function() { Talon.Drake.BreathTick(Talon.Drake.yaw, key) }.bindenv({ key = key })])
    events.append([T.DRAKE_BREATH_TO, function() { Talon.Drake.BreathFx(false) }])
    if (phase >= 3 && T.FEATURE_DRAKE_BURN)  // phase 3: a trail of burning ground where he ran (mapper 2026-10-12)
    {
        local bk = "drakeburn:" + breathKey
        for (local i = 0; i <= 8; i++)
            events.append([T.DRAKE_BREATH_FROM + (T.DRAKE_BREATH_TO - T.DRAKE_BREATH_FROM) * i / 8, function() {
                local D = Talon.Drake
                local g = D.pos + Talon.Util.YawVector(D.yaw) * 120.0
                Talon.Fire.SpawnPatch(Vector(g.x, g.y, Talon.Fire.GroundZ(g)), Talon.Tuning.DRAKE_P3_BURN_LIFE, bk, Talon.Tuning.DRAKE_P3_BURN_CAP)
            }])
        SortEvents(events)
    }
    PlayAct("run_firebreath", "breath", events, function() { Talon.Drake.BreathFx(false) }, null, true)
    act.track <- T.DRAKE_BREATH_TO
    act.fwdSpeed <- Clip("run_forward").spd * T.DRAKE_CLIP_SCALE * T.DRAKE2_RUN_BREATH_SPEED
}

// ---------- crowd attacks on foot (mapper 2026-10-29) ----------
// Every DRAKE2_CROWD_EVERY_MIN..MAX s on foot one attack on the arena, not on his focus - never the same one twice running
// when another fits:
//   SWEEP    the densest group in his breath's reach: he turns to one side of it in the inhale (the warning), then breathes
//            across DRAKE2_SWEEP_ARC deg - get behind him or out of reach
//   BARRAGE  one throw, DRAKE2_BARRAGE_COUNT fireballs at his heaviest shooters, then the farthest humans - standing still
//            at range is no longer safe
//   CHARGE   his heaviest shooter (else the farthest human) DRAKE2_CHARGE_MIN or more off: a roar, a turn to them, the
//            sprint chase - anyone in his path trampled aside; at the end the melee as always
::Talon.Drake.lastCrowd <- ""
::Talon.Drake.CrowdAttack <- function(now)
{
    local T = Talon.Tuning
    local U = Talon.Util
    local opts = []
    local g = DensestGroup(BreathRange() * 0.9)
    if (g != null && g.n >= T.DRAKE2_SWEEP_GROUP && fabs(U.AngleDiff(yaw, U.YawTo(pos, g.pos))) <= T.DRAKE2_SWEEP_MAX_TURN) opts.append("sweep")
    local far = (T.DRAKE_FIREBALL_PARTICLE != "") ? BarrageTargets() : []
    if (far.len() >= 2) opts.append("barrage")
    local c = ChargeTarget()
    if (c != null && now >= sprintReadyAt) opts.append("charge")
    if (opts.len() == 0) return false
    local avail = ""
    foreach (o in opts) avail += " " + o
    if (opts.len() > 1 && opts.find(lastCrowd) != null) opts.remove(opts.find(lastCrowd))
    local k = opts[RandomInt(0, opts.len() - 1)]
    Talon.Util.Log(format("Drake: crowd attack %s (could:%s)", k, avail))
    sprint = null
    if (k == "sweep") SweepBreath(g.pos)
    else if (k == "barrage") Barrage(far)
    else if (!StartCharge(c, now)) return false
    lastCrowd = k
    Did(k)
    return true
}

// The densest group of humans on his floor within `reach`: { pos (its centre), n } or null
::Talon.Drake.DensestGroup <- function(reach)
{
    local T = Talon.Tuning
    local U = Talon.Util
    local hs = []
    foreach (h in U.HumansAlive())
    {
        local o = h.GetOrigin()
        if (fabs(o.z - floorZ) < 160.0 && U.Dist2D(o, pos) <= reach) hs.append(o)
    }
    local best = null
    foreach (a in hs)
    {
        local n = 0, sx = 0.0, sy = 0.0
        foreach (b in hs) if (U.Dist2D(a, b) <= T.DRAKE2_CROWD_RADIUS) { n++; sx += b.x; sy += b.y }
        if (best == null || n > best.n) best = { pos = Vector(sx / n, sy / n, floorZ), n = n }
    }
    return best
}

// The sweeping breath: firebreath_grounded slowed to DRAKE2_SWEEP_RATE; the inhale turns him to the sweep's start, the
// flame crosses the group (the standing breath's ticks and patches; phase 3 its burning strips)
::Talon.Drake.SweepBreath <- function(centre)
{
    local T = Talon.Tuning
    breathKey++
    local key = "drake:" + breathKey
    local side = (RandomInt(0, 1) == 0) ? 1.0 : -1.0
    local y0 = Talon.Util.YawTo(pos, centre) - side * T.DRAKE2_SWEEP_ARC * 0.5
    Talon.Util.Log(format("Drake: sweeping breath (%.0f deg)", T.DRAKE2_SWEEP_ARC))
    Talon.Sound.On("roar", model, T.DRAKE_VOICE_PITCH)
    local events = [[T.DRAKE_BREATH_FROM, function() { Talon.Drake.BreathFx(true) }]]
    local n = 32
    for (local i = 0; i <= n; i++)
    {
        local fr = T.DRAKE_BREATH_FROM + (T.DRAKE_BREATH_TO - T.DRAKE_BREATH_FROM) * i / n
        local ya = y0 + side * T.DRAKE2_SWEEP_ARC * i / n
        events.append([fr, function() { Talon.Drake.BreathTick(ya, key) }.bindenv({ ya = ya, key = key })])
    }
    events.append([T.DRAKE_BREATH_TO, function() { Talon.Drake.BreathFx(false) }])
    if (phase >= 3 && T.FEATURE_DRAKE_BURN)
    {
        local bk = "drakeburn:" + breathKey
        foreach (fr in [0.0, 0.5, 1.0])
        {
            local sy = y0 + side * T.DRAKE2_SWEEP_ARC * fr
            events.append([T.DRAKE_BREATH_FROM + (T.DRAKE_BREATH_TO - T.DRAKE_BREATH_FROM) * fr, function() { Talon.Drake.BurnStrip(sy, bk) }])
        }
        SortEvents(events)
    }
    PlayAct("firebreath_grounded", "sweep", events, function() { Talon.Drake.BreathFx(false) }, null, true)
    act.dur = Clip("firebreath_grounded").dur / T.DRAKE2_SWEEP_RATE
    if ("SetPlaybackRate" in model) model.SetPlaybackRate(T.DRAKE2_SWEEP_RATE)
    act.faceYaw <- y0
    act.faceUntil <- T.DRAKE_BREATH_FROM
}

// The barrage's targets (handles, at most DRAKE2_BARRAGE_COUNT): humans DRAKE2_BARRAGE_MIN or more off in (or near) the
// arena - his heaviest shooters of the last 5 s first, then the farthest
::Talon.Drake.BarrageTargets <- function()
{
    local T = Talon.Tuning
    local dmg = ShooterDamage(5.0)
    local c = []
    foreach (h in Talon.Util.HumansAlive())
    {
        local o = h.GetOrigin()
        local d = Talon.Util.Dist2D(o, pos)
        if (d < T.DRAKE2_BARRAGE_MIN || !InArena(o, -T.DRAKE_HUNT_MARGIN)) continue
        local idx = h.entindex()
        c.append([((idx in dmg) ? 100000.0 + dmg[idx] : 0.0) + d, h])
    }
    c.sort(function(a, b) { return (a[0] < b[0]) ? 1 : ((a[0] > b[0]) ? -1 : 0) })
    local out = []
    foreach (e in c) { if (out.len() >= T.DRAKE2_BARRAGE_COUNT) break; out.append(e[1]) }
    return out
}

::Talon.Drake.Barrage <- function(who)
{
    local T = Talon.Tuning
    local events = []
    local n = who.len()
    local sx = 0.0, sy = 0.0
    foreach (i, t in who)
    {
        local o = t.GetOrigin()
        sx += o.x; sy += o.y
        // (the release spread over the throw: the first at its release, the last 0.3 of the clip later)
        events.append([T.DRAKE_FIREBALL_RELEASE_AT - 0.08 + 0.3 * i / ((n > 1) ? (n - 1) : 1),
            function() { Talon.Drake.LaunchFireball(t, false) }.bindenv({ t = t })])
    }
    Talon.Util.Log(format("Drake: fireball barrage (%d at his shooters)", n))
    Talon.Sound.On("roar", model, T.DRAKE_VOICE_PITCH)
    PlayAct("attack_ground_fireball", "barrage", events, null, null, true)
    act.dur = Clip("attack_ground_fireball").dur / T.DRAKE2_BARRAGE_RATE
    if ("SetPlaybackRate" in model) model.SetPlaybackRate(T.DRAKE2_BARRAGE_RATE)
    act.faceYaw <- Talon.Util.YawTo(pos, Vector(sx / n, sy / n, pos.z))
    act.faceUntil <- T.DRAKE_FIREBALL_RELEASE_AT - 0.08
}

// The charge's target: his heaviest shooter of the last 5 s DRAKE2_CHARGE_MIN or more off and on his floor inside the
// arena (he can reach them), else the farthest such human; null = none
::Talon.Drake.ChargeTarget <- function()
{
    local T = Talon.Tuning
    local dmg = ShooterDamage(5.0)
    local best = null, bestS = -1.0
    foreach (h in Talon.Util.HumansAlive())
    {
        local o = h.GetOrigin()
        local d = Talon.Util.Dist2D(o, pos)
        if (d < T.DRAKE2_CHARGE_MIN || fabs(o.z - floorZ) > 160.0 || !InArena(o, T.DRAKE_ARENA_PAD)) continue
        local idx = h.entindex()
        local s = ((idx in dmg) ? 100000.0 + dmg[idx] : 0.0) + d
        if (s > bestS) { bestS = s; best = h }
    }
    return best
}

// A roar, a turn clip when they are well off his facing, then the sprint (StartSprint); ChargeTick tramples
::Talon.Drake.StartCharge <- function(h, now)
{
    local T = Talon.Tuning
    local U = Talon.Util
    chargeTarget = h; chargeUntil = now + 8.0; chargeRan = false; chargeHit = {}
    focus = h; focusSince = now; target = h
    Talon.Sound.On("roar", model, T.DRAKE_VOICE_PITCH - 10)
    Talon.Util.Log(format("Drake: charges at player %d (%.0f away)", h.entindex(), U.Dist2D(h.GetOrigin(), pos)))
    local off = U.AngleDiff(yaw, U.YawTo(pos, h.GetOrigin()))
    if (fabs(off) <= 45.0) return ChargeSprint()
    local nm = (fabs(off) > 135.0) ? ((off > 0.0) ? "turn_left_180" : "turn_right_180") : ((off > 0.0) ? "turn_left_90" : "turn_right_90")
    PlayAct(nm, "turn", null, function() { Talon.Drake.ChargeSprint() }, ClipMove(nm), true)
    act.turnRate <- Clip(nm).turn / Clip(nm).dur
    return true
}
::Talon.Drake.ChargeSprint <- function()
{
    local h = chargeTarget
    if (h == null || !h.IsValid() || NetProps.GetPropInt(h, "m_lifeState") != 0 || !StartSprint(Time(), Talon.Util.Dist2D(h.GetOrigin(), pos)))
    {
        chargeUntil = 0.0; chargeTarget = null
        return false
    }
    chargeRan = true
    return true
}

// While the charge's sprint runs (sprint_start, the loop, sprint_end): humans close to him on his floor are hit once and
// thrown aside (never over the arena's edge)
::Talon.Drake.ChargeTick <- function(now)
{
    local T = Talon.Tuning
    local running = mode == "ground" && (sprint != null || (act != null && act.kind == "sprint"))
    if (now >= chargeUntil || (chargeRan && !running) || (!chargeRan && act == null))
    {
        chargeUntil = 0.0; chargeTarget = null
        return
    }
    if (!running) return
    local f = Talon.Util.YawVector(yaw)
    foreach (h in Talon.Util.HumansAlive())
    {
        local idx = h.entindex()
        if (idx in chargeHit) continue
        local o = h.GetOrigin()
        if (Talon.Util.Dist2D(o, pos) > T.DRAKE2_TRAMPLE_RADIUS || fabs(o.z - floorZ) > 120.0) continue
        chargeHit[idx] <- true
        // aside: to whichever side of his path they stand
        local rel = Vector(o.x - pos.x, o.y - pos.y, 0.0)
        local left = Talon.Util.YawVector(yaw + 90.0)
        local away = ((rel.x * left.x + rel.y * left.y >= 0.0) ? left : left * -1.0) + f * 0.5
        away = away * (1.0 / away.Length())
        h.TakeDamage(T.DRAKE2_TRAMPLE_DAMAGE * Enraged(), 128, model)
        h.SetAbsVelocity(EdgeSafe(o, away, T.DRAKE2_TRAMPLE_PUSH, 220.0))
        Talon.Util.Log(format("Drake: tramples player %d", idx))
    }
}

// ---------- in the air ----------

::Talon.Drake.ThinkAir2 <- function(now, dt)
{
    local T = Talon.Tuning
    local a = Talon.Map.arena
    crowdAt = now + T.DRAKE2_CROWD_FIRST + 3.0                  // (his first crowd attack after he lands: + the descent)
    if (phase == 3 && (laserQueue == null || laserQueue.len() == 0)) { StartLanding(); return }
    if (laserQueue != null && laserQueue.len() > 0 && now >= nextAttackAt) { BeginLaser(laserQueue.remove(0)); return }
    if (dive != null) { UpdateDive(now, dt); return }            // the dive bomb (drake.nut)
    if (ultPending && phase >= 3) { laserQueue = null; StartLanding(); return }      // down for his ultimate
    if (phase == 2 && T.DRAKE2_P2_PASSES > 0 && p2Passes >= T.DRAKE2_P2_PASSES && dive == null
        && (laserQueue == null || laserQueue.len() == 0) && now >= nextAttackAt - 2.0)
    {
        p2GroundUntil = now + T.DRAKE2_P2_GROUND + 3.0        // (+ the descent and land_inplace)
        p2Passes = 0
        Talon.Util.Log(format("Drake: phase 2 ground spell (%.0f s on foot)", T.DRAKE2_P2_GROUND))
        StartLanding()
        return
    }
    if (phase == 2 && now >= nextAttackAt && lasers[0] != null)
    {
        if (T.FEATURE_DRAKE_DIVE && now >= diveAt && RandomFloat(0.0, 1.0) < T.DRAKE2_DIVE_CHANCE && StartDive()) return
        local kind = (RandomInt(0, 1) == 0) ? "jump" : "crouch"
        // now and then a pair: the other kind right after (DRAKE2_PAIR_GAP)
        if (RandomFloat(0.0, 1.0) < T.DRAKE2_PAIR_CHANCE) { laserQueue = [(kind == "jump") ? "crouch" : "jump"]; Stat("pairs") }
        BeginLaser(kind)
        return
    }
    // between lasers: a fireball volley now and then (thrown from the hand at the humans in the arena)
    if (phase == 2 && T.DRAKE_FIREBALL_PARTICLE != "" && now >= volleyAt && now < nextAttackAt - 1.8 && target != null)
    {
        volleyAt = now + RandomFloat(T.DRAKE2_VOLLEY_MIN, T.DRAKE2_VOLLEY_MAX)
        if (!(T.FEATURE_DRAKE_RAIN && now >= rainAt && RandomFloat(0.0, 1.0) < T.DRAKE2_RAIN_SHARE && FireRain())) Volley()
        return
    }
    hover.angle += T.DRAKE_HOVER_ORBIT * dt
    local goal = a.pos + Talon.Util.YawVector(hover.angle) * (a.radius * T.DRAKE_HOVER_RING)
    goal = Vector(goal.x, goal.y, hover.height)
    local to = goal - pos
    local l = to.Length()
    local spd = T.DRAKE_HOVER_SPEED
    local v = (l > 1.0) ? to * (((l < spd) ? l : spd) / l) : Vector(0, 0, 0)
    pos = pos + v * dt
    if (target != null) FaceTowards(target.GetOrigin(), T.DRAKE_TURN_RATE, dt)
    SetClip(FlyClip(v))
}

// DRAKE2_VOLLEY_COUNT fireballs, DRAKE2_VOLLEY_GAP s apart: the first at his focus, the rest at other humans in reach
::Talon.Drake.Volley <- function()
{
    local T = Talon.Tuning
    local who = [target]
    foreach (h in Talon.Util.HumansAlive()) if (h != target && InArena(h.GetOrigin(), -T.DRAKE_HUNT_MARGIN)) who.append(h)
    local events = []
    for (local i = 0; i < T.DRAKE2_VOLLEY_COUNT; i++)
    {
        local t = (i == 0 || who.len() < 2) ? who[0] : who[RandomInt(1, who.len() - 1)]
        events.append([(0.15 + i * T.DRAKE2_VOLLEY_GAP) / (0.3 + T.DRAKE2_VOLLEY_COUNT * T.DRAKE2_VOLLEY_GAP),
            function() { Talon.Drake.LaunchFireball(t) }.bindenv({ t = t })])
    }
    Talon.Sound.On("roar", model, T.DRAKE_VOICE_PITCH)
    Talon.Util.Log(format("Drake: fireball volley (%d)", T.DRAKE2_VOLLEY_COUNT))
    PlayAct("fly_idle_1", "volley", events)
    act.dur = 0.3 + T.DRAKE2_VOLLEY_COUNT * T.DRAKE2_VOLLEY_GAP
    Stat("volleys")
}
