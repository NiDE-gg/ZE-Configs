// ============================================================
// talon/wyvern/pack.nut - pack tactics + grudges
//
// PACK PLAYS (PEAK only - the second attacker slot PEAK already allows). One play at a time:
// a LEADER's attack posts an offer, one PARTNER (nearest idle wyvern) gets its next attack
// pulled forward, a preferred target and a score bonus; the partner's slot is kept free for it.
//   flush     - leader strafes / hovers a group; partner grabs whoever is split off from it
//   pincer    - leader strafes a group; partner strafes the same target across it (~90 deg)
//   overwatch - leader lands to maul; partner circles the perch and stoops / hovers on
//               whoever is shooting the leader
// The offer expires after PACK_OFFER_SECONDS (overwatch: when the leader leaves the ground).
//
// GRUDGES. Hits are attributed per shooter (core/damage.nut). A wyvern DRIVEN OFF remembers the
// human who did the most damage to it. When it returns it roars, flies a close pass over them,
// then hunts them first (per-player target cooldown ignored), attacks sooner and needs
// GRUDGE_RETREAT_SCALE more damage to drive off. Ends when an attack lands on them (any hit from
// this wyvern during an attack on them, or a grab), when they die / turn zombie, or after GRUDGE_SECONDS.
// ============================================================

::Talon.Pack <- {
    play = null         // { kind, by, partner, target, pos, yaw, until }
}

::Talon.Pack.Reset <- function() { play = null }

::Talon.Pack.GroupSize <- function(t)
{
    local o = t.GetOrigin()
    local n = 0
    foreach (h in Talon.Util.HumansAlive()) if (h != t && (h.GetOrigin() - o).Length() < Talon.Tuning.GROUP_RADIUS) n++
    return n
}

// A wyvern's attack started (ChooseAndStartAttack): either a partner answering the play, or a
// leader whose attack may open one.
::Talon.Pack.OnAttackStarted <- function(w, kind, t)
{
    if (w.isDragon) return                     // the guardian fights alone (its own rhythm)
    if (play != null && play.partner == w)
    {
        if (PartnerTargets(w).find(t) == null)
        {
            if (Talon.DEBUG) Talon.Util.Log("pack: " + play.kind + " dropped (partner attacked elsewhere)")
            play = null
            return
        }
        local extra = ""
        if (play.kind == "pincer" && kind == "STRAFE")
            extra = format("  crossing %.0f deg", fabs(Talon.Util.AngleDiff(play.yaw, atan2(w.runDir.y, w.runDir.x) * 57.29578)))
        if (Talon.DEBUG) Talon.Util.Log(format("pack: %s executed wyv%d + wyv%d -> %s%s (phase %s)", play.kind, play.by.id, w.id, kind, extra, Talon.Pacing.phase))
        play = null
        return
    }
    if (play != null || Talon.Pacing.phase != "PEAK") return
    if (GroupSize(t) < Talon.Tuning.PACK_MIN_GROUP && (kind == "STRAFE" || kind == "HOVER"))
    {
        if (Talon.DEBUG) Talon.Util.Log("pack: " + kind + " target not in a group - no play")
        return
    }
    if (kind == "STRAFE") Offer((RandomFloat(0.0, 1.0) < Talon.Tuning.PINCER_SHARE) ? "pincer" : "flush", w, t)
    else if (kind == "HOVER") Offer("flush", w, t)
}

// Leader touched down on a perch (perch.nut).
::Talon.Pack.OnGrounded <- function(w)
{
    if (w.isDragon) return
    if (play == null && Talon.Pacing.phase == "PEAK") Offer("overwatch", w, w.target)
}

::Talon.Pack.Offer <- function(kind, w, t)
{
    local T = Talon.Tuning
    if (RandomFloat(0.0, 1.0) > T.PACK_CHANCE) return
    local S = Talon.WyvernState
    local pos = (t != null && t.IsValid()) ? t.GetOrigin() : w.body.pos
    local partner = null
    local bestD = 1.0e9
    foreach (o in Talon.Director.wyverns)
    {
        if (o == w || (o.state != S.PATROL && o.state != S.RECOVER) || o.grudgePass) continue
        local d = (o.body.pos - pos).Length()
        if (d < bestD) { bestD = d; partner = o }
    }
    if (partner == null)
    {
        if (Talon.DEBUG) Talon.Util.Log("pack: no partner free for " + kind + " (wyv" + w.id + ")")
        return
    }
    local now = Time()
    play = { kind = kind, by = w, partner = partner, target = t, pos = pos, until = now + T.PACK_OFFER_SECONDS,
        yaw = (w.runDir != null) ? atan2(w.runDir.y, w.runDir.x) * 57.29578 : 0.0 }
    if (partner.attackReadyAt > now + T.PACK_PARTNER_DELAY) partner.attackReadyAt = now + T.PACK_PARTNER_DELAY
    if (partner.orbitTopZ > 0.0)
    {
        // a soaring climb blocks attacks: break it off
        partner.orbitTopZ = 0.0
        partner.orbitUntil = 0.0
        partner.body.SetGoal(partner.node)
    }
    if (kind == "overwatch" && partner.state == S.PATROL)
    {
        // circle above the perch, ready to punish whoever shoots the leader
        local p = w.perch.pos
        partner.node = Vector(p.x, p.y, Talon.Util.Clamp(p.z + T.OVERWATCH_HEIGHT, Talon.Map.minZ, Talon.Map.maxZ))
        partner.body.SetGoal(partner.node)
        partner.StartOrbit(0.0)
    }
    if (Talon.DEBUG) Talon.Util.Log(format("pack: offer %s wyv%d -> partner wyv%d (phase %s)", kind, w.id, partner.id, Talon.Pacing.phase))
}

// Director tick: drop a play that can no longer happen.
::Talon.Pack.Tick <- function(now)
{
    if (play == null) return
    local why = ""
    if (now > play.until) why = "timed out"
    else if (!play.partner.IsActive() || play.partner.state == Talon.WyvernState.RETREAT) why = "partner left"
    else if (play.kind == "overwatch" && (play.by.state != Talon.WyvernState.PERCH || !play.by.body.kinematic)) why = "leader took off"
    else if (Talon.Pacing.phase != "PEAK") why = "peak over"
    if (why == "") return
    if (Talon.DEBUG) Talon.Util.Log("pack: " + play.kind + " dropped (" + why + ")")
    play = null
}

// While a play waits for its partner, nobody else may take the last attacker slot.
::Talon.Pack.ReservesSlot <- function(w) { return play != null && play.partner != w }

// A flush / overwatch partner holds its attack for the play's target (someone split off, the
// leader's shooter) instead of spending it elsewhere while the offer lasts.
::Talon.Pack.PartnerWaits <- function(w) { return play != null && play.partner == w && play.kind != "pincer" }

// Preferred targets for the play's partner, best first.
::Talon.Pack.PartnerTargets <- function(w)
{
    if (play == null || play.partner != w) return []
    local out = []
    if (play.kind == "flush")
    {
        // whoever got split off from the group
        local best = null
        local bestD = Talon.Tuning.FLUSH_RADIUS
        foreach (h in Talon.Util.HumansAlive())
        {
            local d = Talon.Util.Dist2D(h.GetOrigin(), play.pos)
            if (d < bestD && w.IsLone(h)) { bestD = d; best = h }
        }
        if (best != null) out.append(best)
    }
    else if (play.kind == "pincer")
    {
        local t = play.target
        if (t != null && t.IsValid() && t.GetTeam() == 3 && NetProps.GetPropInt(t, "m_lifeState") == 0) out.append(t)
    }
    else if (play.kind == "overwatch")
    {
        local h = Talon.Util.HumanByIndex(play.by.TopShooter(Talon.Tuning.OVERWATCH_WINDOW))
        if (h != null) out.append(h)
    }
    return out
}

// The partner's attack on a play target: boost the play's attack (only if it can start).
::Talon.Pack.ScoreBonus <- function(w, t, s)
{
    if (play == null || play.partner != w || PartnerTargets(w).find(t) == null) return
    local b = Talon.Tuning.PACK_SCORE_BONUS
    local keys = (play.kind == "flush") ? ["GRAB"] : (play.kind == "pincer") ? ["STRAFE"] : ["STOOP", "HOVER"]
    foreach (k in keys) if (s[k] > 0.05) s[k] = s[k] + b
    // a pincer IS a crossing strafe; overwatch stays airborne (perching next to the leader isn't cover)
    if (play.kind == "pincer") foreach (k, v in s) { if (k != "STRAFE") s[k] = 0.0 }
    if (play.kind == "overwatch") s.PERCH = 0.0
}

// Pincer partner: run across the leader's line (whichever crossing suits its approach).
::Talon.Pack.PincerYaw <- function(w, t)
{
    if (play == null || play.partner != w || play.kind != "pincer" || play.target != t) return null
    local U = Talon.Util
    local app = U.YawTo(w.body.pos, t.GetOrigin())
    local a = play.yaw + 90.0
    local b = play.yaw - 90.0
    return (fabs(U.AngleDiff(app, a)) <= fabs(U.AngleDiff(app, b))) ? a : b
}

// ---------- shooters + grudges (Talon.Wyvern methods) ----------

Talon.Wyvern.shooters <- null      // shooter entindex -> damage since this wyvern entered
Talon.Wyvern.shotLog <- null       // [time, entindex, damage], last OVERWATCH_WINDOW s
Talon.Wyvern.grudgeIdx <- -1
Talon.Wyvern.grudgeUntil <- 0.0
Talon.Wyvern.grudgePass <- false
Talon.Wyvern.grudgeAttackOn <- false
Talon.Wyvern.grudgeLanded <- false
Talon.Wyvern.angry <- false

// From the damage hook.
Talon.Wyvern.NoteShooter <- function(idx, dmg)
{
    if (state == Talon.WyvernState.OFFSCREEN) return
    if (shooters == null) { shooters = {}; shotLog = [] }
    shooters[idx] <- ((idx in shooters) ? shooters[idx] : 0.0) + dmg
    local now = Time()
    shotLog.append([now, idx, dmg])
    while (shotLog.len() > 0 && now - shotLog[0][0] > Talon.Tuning.OVERWATCH_WINDOW) shotLog.remove(0)
}

// Entindex of whoever did the most damage in the last `window` s; -1 if nobody.
Talon.Wyvern.TopShooter <- function(window)
{
    if (shotLog == null) return -1
    local now = Time()
    local sum = {}
    foreach (e in shotLog) if (now - e[0] <= window) sum[e[1]] <- ((e[1] in sum) ? sum[e[1]] : 0.0) + e[2]
    local best = -1
    local bestD = 0.0
    foreach (k, v in sum) if (v > bestD) { bestD = v; best = k }
    return best
}

// Driven off: remember the top damage dealer of this visit.
Talon.Wyvern.FormGrudge <- function()
{
    if (shooters == null) return
    local best = -1
    local bestD = Talon.Tuning.GRUDGE_MIN_DAMAGE
    foreach (k, v in shooters) if (v >= bestD) { bestD = v; best = k }
    if (best < 0 || best == grudgeIdx) return
    grudgeIdx = best
    grudgeUntil = 0.0       // the clock starts when it returns
    if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: grudge on player %d (%.0f damage)", id, best, bestD))
}

// Enter(): clear the shooter log; a remembered grudge becomes active.
Talon.Wyvern.OnEnterGrudge <- function()
{
    shooters = {}
    shotLog = []
    grudgeAttackOn = false
    if (grudgeIdx < 0) return
    if (Talon.Util.HumanByIndex(grudgeIdx) == null) { EndGrudge("target gone"); return }
    angry = true
    grudgePass = true
    grudgeUntil = Time() + Talon.Tuning.GRUDGE_SECONDS
    if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: returns with a grudge on player %d", id, grudgeIdx))
}

Talon.Wyvern.EndGrudge <- function(why)
{
    if (grudgeIdx < 0) return
    if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: grudge on player %d ended (%s)", id, grudgeIdx, why))
    grudgeIdx = -1
    angry = false
    grudgePass = false
    grudgeAttackOn = false
}

// The grudge target to hunt now, or null (none / not yet / gone).
Talon.Wyvern.GrudgeTarget <- function()
{
    if (grudgeIdx < 0 || !angry || grudgePass) return null
    if (Time() > grudgeUntil) { EndGrudge("expired"); return null }
    local h = Talon.Util.HumanByIndex(grudgeIdx)
    if (h == null) EndGrudge("target gone")
    return h
}

// PATROL right after a grudge return: a close, low pass over the target (the tell), then a roar.
Talon.Wyvern.UpdateGrudgePass <- function(now)
{
    local T = Talon.Tuning
    local h = Talon.Util.HumanByIndex(grudgeIdx)
    if (h == null) { EndGrudge("target gone"); body.urgency = 0.0; PickNextNode(); return }
    local o = h.GetOrigin()
    local d = Talon.Util.Dist2D(body.pos, o)
    if (d < T.GRUDGE_PASS_DIST || now - stateStart > T.GRUDGE_PASS_SECONDS)
    {
        grudgePass = false
        body.urgency = 0.0
        Talon.Sound.On("roar", body.model, voicePitch)
        attackReadyAt = now + RandomFloat(T.GRUDGE_FIRST_MIN, T.GRUDGE_FIRST_MAX)
        if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: grudge pass over player %d at %.0f", id, grudgeIdx, d))
        PickNextNode()
        return
    }
    body.SetGoal(Vector(o.x, o.y, Talon.Util.Clamp(o.z + T.GRUDGE_PASS_HEIGHT, Talon.Map.minZ, Talon.Map.maxZ)))
    body.urgency = T.GRUDGE_PASS_URGENCY
}

// A wyvern's attack hurt a human (every TakeDamage site calls this with the wyvern's model).
// Recorded at the hit itself: a health comparison at the end of the attack misses kills and heals.
::Talon.Pack.NoteHit <- function(h, model)
{
    if (model == null) return
    local all = [Talon.Director.wyverns, ("Guardians" in Talon) ? Talon.Guardians.dragons : []]   // dragons too (critic r2 m5)
    foreach (list in all)
        foreach (w in list)
            if (w.body.model == model)
            {
                if (w.grudgeAttackOn && h.entindex() == w.grudgeIdx) w.grudgeLanded = true
                return
            }
}

// An attack on the grudge target started / ended (ChooseAndStartAttack / EndAttack).
Talon.Wyvern.GrudgeAttackStart <- function(t)
{
    if (grudgeIdx < 0 || t.entindex() != grudgeIdx) return
    grudgeAttackOn = true
    grudgeLanded = false
}

Talon.Wyvern.GrudgeAttackEnd <- function()
{
    if (!grudgeAttackOn) return
    grudgeAttackOn = false
    local h = Talon.Util.HumanByIndex(grudgeIdx)
    if (grudgeLanded) EndGrudge("satisfied")
    else if (h == null) EndGrudge("target gone")
}
