// ============================================================
// talon/wyvern/watch.nut - WATCH state: a wyvern rests on a spire top and watches (mapper 2026-10-07)
//
// Adds methods to Talon.Wyvern (included after perch.nut / pacing.nut, before dragon.nut).
// Spots: Talon.Map.watch = [{ pos, yaw }] - info_target talon_perch_<name> on a spire top, yaw = the
// landing heading (talon_prep_map.py). NOT an attack: no attack slot, no target while it sits.
//   - a patrolling wyvern now and then picks a free spot in reach (WATCH_CHANCE per WATCH_CHECK s,
//     WATCH_MAX_ACTIVE at once, WATCH_GAP between watches); never adds, guardians, or in the bridge rush
//   - approach / landing / take-off are PERCH's (perch.nut, roam 0: no walking about up there)
//   - on the spire: idles, turns to look at humans below, roars now and then
//   - the ambush: pacing allows an attack and a lone human is in view below -> roar (the tell), turn to
//     them, dive off (dive_from_ledge) and attack them (ChooseAndStartAttack)
//   - else it leaves after WATCH_MIN..MAX s; shot (WATCH_SPOOK_SHARE of its retreat threshold): leaves early
// ============================================================

Talon.Wyvern.watchUntil <- 0.0
Talon.Wyvern.watchReadyAt <- 0.0
Talon.Wyvern.watchStrike <- null
Talon.Wyvern.watchStrikeBy <- 0.0
Talon.Wyvern.watchScanAt <- 0.0
Talon.Wyvern.watchRoarAt <- 0.0
Talon.Wyvern.watchLookAt <- null

::Talon.Director.watchNextAt <- 0.0
::Talon.Director.Watchers <- function()
{
    local n = 0
    foreach (w in wyverns) if (w.state == Talon.WyvernState.WATCH) n++
    return n
}

// PATROL: maybe go and watch from a spire. True if it started.
Talon.Wyvern.MaybeWatch <- function(now)
{
    local T = Talon.Tuning
    local U = Talon.Util
    if (!T.WATCH_ON || !("watch" in Talon.Map) || Talon.Map.watch.len() == 0) return false
    if (isAdd || Talon.Bridge.active || (("Dragon" in Talon) && (this instanceof Talon.Dragon))) return false
    if (grudgeIdx >= 0) return false             // holding a grudge: it hunts that player, no watching
    if (now < watchReadyAt || now < Talon.Director.watchNextAt) return false
    watchReadyAt = now + T.WATCH_CHECK                  // one roll per WATCH_CHECK s
    if (Talon.Director.Watchers() >= T.WATCH_MAX_ACTIVE || RandomFloat(0.0, 1.0) >= T.WATCH_CHANCE) return false
    local cands = []
    foreach (i, s in Talon.Map.watch)
    {
        if (!Talon.Director.PerchFree("w" + i) || U.Dist2D(s.pos, body.pos) > T.WATCH_RANGE) continue
        local behind = s.pos - U.YawVector(s.yaw) * (T.PERCH_FINAL + T.LINEUP_DIST)
        if (!InsideBy(behind, T.RUN_FIT_MARGIN)) continue           // the approach line must fit
        cands.append(i)
    }
    if (cands.len() == 0) return false
    BeginWatch(U.PickRandom(cands))
    return true
}

Talon.Wyvern.BeginWatch <- function(i)
{
    local s = Talon.Map.watch[i]
    perchIdx = "w" + i                                   // perch claims share the director's table
    perch = { pos = s.pos, yaw = s.yaw, roam = 0.0 }
    Talon.Director.ClaimPerch(perchIdx, this)
    target = null
    watchStrike = null
    watchLookAt = null
    PerchApproachSetup()
    Talon.Director.watchNextAt = Time() + Talon.Tuning.WATCH_GAP
    SetState(Talon.WyvernState.WATCH)
    if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: heads for spire %d to watch", id, i))
}

// landed (perch.nut UpdatePerch): settle in
Talon.Wyvern.BeginWatchGround <- function(now)
{
    local T = Talon.Tuning
    watchUntil = now + RandomFloat(T.WATCH_MIN, T.WATCH_MAX)
    watchScanAt = now + T.WATCH_SETTLE
    watchRoarAt = now + RandomFloat(T.WATCH_ROAR_MIN, T.WATCH_ROAR_MAX)
    groundSpeed = 0.0
    PlayAct("idle", 0.0)
    if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: watching from %s", id, perchIdx))
}

// the dive off the spire (an ambush, or just leaving)
Talon.Wyvern.WatchLaunch <- function(now)
{
    takeoffThenRetreat = false
    SetBreath(false)
    perchPhase = "takeoff"
    ledgeDive = false
    if (LedgeAhead(Talon.Tuning.LEDGE_DIVE_FROM) != null)
    {
        ledgeDive = true
        ledgeWalkUntil = now + Talon.Tuning.LEDGE_WALK_MAX_SECONDS
        PlayAct("dive_from_ledge", 0.0)
    }
    else PlayAct("take_off_fast", 0.0)
}

// on the spire (perch.nut UpdatePerch, ground phase)
Talon.Wyvern.UpdateWatchGround <- function(now)
{
    local T = Talon.Tuning
    local U = Talon.Util
    // the bridge rush started: no watching (nor ambushing from up here) during it - it leaves for the rush (critic r4 L1)
    if (Talon.Bridge.active)
    {
        if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: leaves the spire for the bridge rush", id))
        watchStrike = null
        StartTakeoff(false)
        return
    }
    // shot at up there: spooked, it leaves (heavy fire: ThinkInner's retreat takes it first)
    if (RecentDamage() >= RetreatThreshold() * T.WATCH_SPOOK_SHARE)
    {
        if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: spooked off the spire", id))
        watchStrike = null
        StartTakeoff(false)
        return
    }
    if (watchStrike != null)
    {
        local h = watchStrike
        if (!h.IsValid() || h.GetTeam() != 3 || NetProps.GetPropInt(h, "m_lifeState") != 0 || Talon.Director.IsCarried(h))
            watchStrike = null
        else
        {
            watchLookAt = h.GetOrigin()                  // the steer (perch.nut) turns it at WATCH_STRIKE_TURN
            if (fabs(U.AngleDiff(body.yaw, U.YawTo(body.pos, watchLookAt))) <= T.WATCH_STRIKE_AIM || now >= watchStrikeBy)
            {
                if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: strikes from the spire at player %d", id, h.entindex()))
                WatchLaunch(now)
                return
            }
            if (now >= actUntil) PlayAct("idle", 0.0)
            return
        }
    }
    if (now >= watchUntil)
    {
        if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: leaves the spire", id))
        StartTakeoff(false)
        return
    }
    if (now >= watchScanAt)
    {
        watchScanAt = now + T.WATCH_SCAN
        // look at the nearest human below in view; a lone one is the ambush
        local look = null
        local lookD = 1.0e9
        local prey = null
        local preyD = 1.0e9
        foreach (h in U.HumansAlive())
        {
            local o = h.GetOrigin()
            if (body.pos.z - o.z < T.WATCH_BELOW) continue
            local d = U.Dist2D(o, body.pos)
            if (d > T.WATCH_STRIKE_RANGE) continue
            // it leans over the edge to look down: from the centre of a spire top the view ray clips the top's own edge
            local eye = body.pos + U.YawVector(U.YawTo(body.pos, o)) * T.WATCH_EYE_FWD + Vector(0, 0, T.WATCH_EYE_UP)
            if (Talon.Util.Trace(eye, o + Vector(0, 0, 48), hitbox) < 0.97) continue
            if (d < lookD) { lookD = d; look = h }
            if (d < preyD && IsLone(h)) { preyD = d; prey = h }
        }
        watchLookAt = (look != null) ? look.GetOrigin() : null
        if (prey != null && now >= attackReadyAt && Talon.Director.MayAttack(this))
        {
            Talon.Director.targetCooldown[prey.entindex()] <- now + T.TARGET_COOLDOWN
            watchStrike = prey
            watchStrikeBy = now + T.WATCH_STRIKE_TURN_MAX
            Talon.Sound.On("roar", body.model, voicePitch)          // the tell
            return
        }
    }
    if (now >= watchRoarAt)
    {
        watchRoarAt = now + RandomFloat(T.WATCH_ROAR_MIN, T.WATCH_ROAR_MAX)
        Talon.Sound.On("roar", body.model, voicePitch, 0.8)
    }
    if (now >= actUntil)
        PlayAct((RandomFloat(0.0, 1.0) < T.WATCH_JITTER_CHANCE) ? ((RandomInt(0, 1) == 0) ? "idle_jitter" : "idle_jitter_2") : "idle", 0.0)
}

// off the spire (perch.nut FinishTakeoff): the ambush goes on as an attack on that human
Talon.Wyvern.WatchTakeoffDone <- function(now)
{
    local h = watchStrike
    watchStrike = null
    watchLookAt = null
    if (h != null && h.IsValid() && h.GetTeam() == 3 && NetProps.GetPropInt(h, "m_lifeState") == 0 && !Talon.Director.IsCarried(h)
        && Talon.Director.MayAttack(this)             // (re-checked: the slot was free when it decided, 2-3 s ago)
        && ChooseAndStartAttack(h))
        return
    StartRecover(now)
}
