// ============================================================
// talon/wyvern/dragon.nut - the guardian dragon (Unka): an air-only boss guarding a zone
//
// Talon.Dragon extends Talon.Wyvern (included last, so it inherits every wyvern method: flight body,
// terrain, feelers, gaps, strafe / hover / stoop, flinch, drive-off, grudges). Differences:
//   - air only: never perches or walks; no single grab. Its grab is the SWEEP: a low pass through a group,
//     up to SWEEP_MAX humans caught by the claws, carried and dropped together (see "the sweep" below)
//   - guard VOLUMES (mapper brushes, any brush entity - e.g. trigger_multiple - one or more boxes per name):
//       talon_guard_<name>_zone  the area it guards: humans inside wake it, it hunts only them
//       talon_guard_<name>_top   the tower top: while a human stands in it the dragon flies at the top's height
//                                (DRAGON_TOP_HEIGHT over the top's floor, circling DRAGON_TOP_RING round it) and
//                                targets the humans up there first (the top counts as part of the zone too)
//     Read as axis-aligned boxes (origin + bounds) - no outputs to wire, deaths / disconnects can't leave stale
//     state. Without a _zone volume the zone is the marker's circle (pos + radius, as before).
//   - a guard zone (Talon.Map.guards, from mapper markers): at round start it circles high over its zone,
//     passive. Humans entering the zone wake it (roar). It hunts humans in / near the zone, and goes back
//     to guarding DRAGON_SLEEP_SECONDS after the last one has left. Driven off: it leaves, and returns
//     after DRAGON_RETURN_SECONDS. Talon.Guardians.Release(name) (the seal is taken): it leaves for good.
//   - its own boss rhythm, not the pacing director: short cooldowns, attacks chained back to back, and a
//     recovery window (it climbs away, open to fire) after every DRAGON_CHAIN_MAX attacks
//   - bigger: wider breath, harder hits, a drive-off threshold that grows with the number of humans
//   - breath from the model's real "mouth" attachment, with the open-jaw (_maw) clips while breathing
//   - immune during its attack runs (heavy fire then makes it roll: a dodge); focused fire outside them
//     stuns it: it free-falls to just above the terrain, recovers, and climbs into its recovery window
// Map entities: dragonN_model (prop_dynamic, models/talon/unka.mdl) + dragonN_hitbox (func_breakable,
// parented), N = the guard zone's index (1-based, the order of Talon.Map.guards).
// ============================================================

// Driven off by the players' fire: nothing for a wyvern (it just retreats); a guardian overrides it below.
Talon.Wyvern.Defeated <- function() {}

::Talon.Dragon <- class extends ::Talon.Wyvern
{
    zone = null          // { name, pos, radius }
    awake = false
    released = false
    lastHumanAt = 0.0    // a human was in the zone at this time
    chain = 0            // attacks since the last recovery window
    entered = false      // has been in the air this round (then going offscreen = driven off / released)
    swept = null         // the humans in the claws: [{ p, idx, slot, from }]
    zoneBoxes = null     // [[mins, maxs], ...] from talon_guard_<name>_zone (empty = the marker circle)
    topBoxes = null      // ... from talon_guard_<name>_top
    topFloor = 0.0       // lowest point of the top volume (its floor)
    topCentre = null
    topActive = false    // a human is on the tower top (Guardians.Tick)
    immuneLog = null     // [time, damage] taken while immune (last 1 s): the dodge
    dodgeReadyAt = 0.0
    dodgedRun = false    // rolled in this attack run already (one roll per run, mapper 2026-10-11)
    stunPhase = ""       // "" | begin | fall | down | exit
    stunPhaseUntil = 0.0
    stunVz = 0.0
    stunDrift = null
    stunReadyAt = 0.0
    zoneAt = 0.0         // the zone / tower-top counts: next due then (GUARD_ZONE_EVERY)...
    zoneCount = 0        // ...humans in its zone...
    topCount = 0         // ...and on its tower top
    sweepMax = 0         // how many this pass may take
    pool = 0             // DRAGON_HP_POOL: all its counting damage since it (re)entered - the drive-off (mapper 2026-10-11:
                         // "damage on dragons kept resetting" - the wyverns' 6 s window dropped every older hit)
    poolFrac = 0.0       // the pool as a share of the drive-off threshold, added hit by hit at that moment's threshold (critic
                         // 2026-10-11: infections lowered the threshold under the pool - a defeat without a shot)
    hud = null           // its health bar (game_text, shown to the humans in its zone while it is awake)
    hudAt = 0.0

    constructor(idx, modelEnt, hitboxEnt, zoneT)
    {
        base.constructor(100 + idx, modelEnt, hitboxEnt)     // ids 101.. in the logs (wyverns are 1..16)
        isDragon = true
        zone = zoneT
        body.profile = Talon.Profiles.unka
        breathScale = Talon.Tuning.DRAGON_BREATH_SCALE
        dmgScale = Talon.Tuning.DRAGON_DAMAGE_SCALE
        swept = []
        immuneLog = []
        LoadVolumes()
    }

    function Boxes(name)
    {
        local out = []
        local e = null
        while ((e = Entities.FindByName(e, name)) != null)
        {
            local o = e.GetOrigin()
            out.append([o + e.GetBoundingMins(), o + e.GetBoundingMaxs()])
        }
        return out
    }

    function LoadVolumes()
    {
        zoneBoxes = Boxes("talon_guard_" + zone.name + "_zone")
        topBoxes = Boxes("talon_guard_" + zone.name + "_top")
        if (topBoxes.len() > 0)
        {
            local x = 0.0, y = 0.0
            topFloor = 1.0e9
            foreach (b in topBoxes)
            {
                x += (b[0].x + b[1].x) * 0.5
                y += (b[0].y + b[1].y) * 0.5
                if (b[0].z < topFloor) topFloor = b[0].z
            }
            topCentre = Vector(x / topBoxes.len(), y / topBoxes.len(), topFloor)
        }
    }

    // a player's origin (feet) inside one of the boxes (tested a little above the feet)
    function InBoxes(boxes, p)
    {
        local q = p + Vector(0, 0, 16)
        foreach (b in boxes)
            if (q.x >= b[0].x && q.x <= b[1].x && q.y >= b[0].y && q.y <= b[1].y && q.z >= b[0].z && q.z <= b[1].z) return true
        return false
    }

    function OnTop(p) { return topBoxes.len() > 0 && InBoxes(topBoxes, p) }

    function isAddDead() { return readyAt >= 1.0e8 }      // Drake's add, killed this round

    // a guardian keeps its grudge (target first, angrier) but makes no low pass over the target
    // anywhere on the map: it stays on its zone (critic r2 m5)
    function OnEnterGrudge() { base.OnEnterGrudge(); grudgePass = false }

    function InZone(p, extra = 0.0)
    {
        if (zoneBoxes.len() > 0) return InBoxes(zoneBoxes, p) || OnTop(p)        // volumes: exact, no margin
        return Talon.Util.Dist2D(p, zone.pos) <= zone.radius + extra || OnTop(p)
    }

    function HumansInZone()
    {
        local n = 0
        foreach (h in Talon.Util.HumansAlive()) if (InZone(h.GetOrigin())) n++
        return n
    }

    // ---------- arrival: from the sky edge nearest the zone, to circle over it ----------
    // Driven off: back after DRAGON_RETURN_SECONDS (the first, round-start appearance is immediate).
    function GoOffscreen(readyTime)
    {
        base.GoOffscreen(entered ? Time() + Talon.Tuning.DRAGON_RETURN_SECONDS : readyTime)
    }

    function Enter()
    {
        entered = true
        base.Enter()
        local best = null
        local bestD = 1.0e9
        foreach (e in Talon.Map.entries)
        {
            local d = Talon.Util.Dist2D(e, zone.pos)
            if (d < bestD) { bestD = d; best = e }
        }
        node = GuardPoint()
        body.Teleport(best, Talon.Util.YawTo(best, node))
        body.SetGoal(node)
    }

    // A point on the guard circle over the zone (high above it).
    function GuardPoint()
    {
        local T = Talon.Tuning
        local a = RandomFloat(0.0, 360.0)
        local r = zone.radius * T.DRAGON_GUARD_RING
        local p = zone.pos + Talon.Util.YawVector(a) * r
        local z = Talon.Util.Clamp(zone.pos.z + T.DRAGON_GUARD_HEIGHT, Talon.Map.minZ, Talon.Map.maxZ - 200.0)
        if (topActive && topCentre != null)
        {
            // someone is on the tower top: circle the top, that high up
            p = topCentre + Talon.Util.YawVector(a) * T.DRAGON_TOP_RING
            z = Talon.Util.Clamp(topFloor + T.DRAGON_TOP_HEIGHT, Talon.Map.minZ, Talon.Map.maxZ - 200.0)
        }
        return Vector(Talon.Util.Clamp(p.x, Talon.Map.boundsMins.x + 600.0, Talon.Map.boundsMaxs.x - 600.0),
                      Talon.Util.Clamp(p.y, Talon.Map.boundsMins.y + 600.0, Talon.Map.boundsMaxs.y - 600.0), z)
    }

    // patrol = circling its zone (never the map-wide sky nodes; no gap passes)
    function PickNextNode()
    {
        node = GuardPoint()
        body.SetGoal(node)
        orbitUntil = 0.0
        orbitTopZ = 0.0
    }

    // ---------- the boss rhythm ----------
    function RequestTarget()
    {
        local T = Talon.Tuning
        if (Talon.Director.roundOver || (Talon.Cine.playing && !Talon.Cine.preview)) return null   // round over / a cinematic
        if (isAdd) return Talon.Drake.AddTarget(this)                         // summoned by Drake: hunts his arena
        if (!awake || released || Talon.Pacing.beat == "quiet") return null      // a map's quiet beat holds it too (r2 m6)
        if (Talon.Director.warmup) return null                                    // the warm-up round: stale
        local eye = body.pos + Vector(0, 0, 60)
        local g = GrudgeTarget()
        // someone on the tower top: only the top counts - a grudge too; nobody below. Not in sight yet (it circles low,
        // its own tower in the way): no attack - it climbs to the top's height (GuardPoint) and picks again
        if (topActive)
        {
            local up = []
            foreach (h in Talon.Util.HumansAlive())
            {
                if (!OnTop(h.GetOrigin()) || Talon.Director.IsCarried(h) || Talon.Items.Hidden(h)) continue
                local hp = h.GetOrigin() + Vector(0, 0, 48)
                if ((hp - eye).Length() > T.ATTACK_RANGE || Talon.Util.Trace(eye, hp, hitbox) < 0.97) continue
                if (h == g) return h
                up.append(h)
            }
            return (up.len() > 0) ? Talon.Util.PickRandom(up) : null
        }
        local choices = []
        local top = []
        foreach (h in Talon.Util.HumansAlive())
        {
            if (!InZone(h.GetOrigin(), T.DRAGON_HUNT_MARGIN) || Talon.Director.IsCarried(h) || Talon.Items.Hidden(h)) continue
            local hp = h.GetOrigin() + Vector(0, 0, 48)
            if ((hp - eye).Length() > T.ATTACK_RANGE || Talon.Util.Trace(eye, hp, hitbox) < 0.97) continue
            if (h == g) return h                              // a grudge comes first
            if (OnTop(h.GetOrigin())) top.append(h)           // then whoever is on the tower top
            choices.append(h)
        }
        if (top.len() > 0) return Talon.Util.PickRandom(top)
        return (choices.len() > 0) ? Talon.Util.PickRandom(choices) : null
    }

    // After an attack: chain straight into the next one, or (every DRAGON_CHAIN_MAX) a recovery window.
    function StartRecover(now)
    {
        local T = Talon.Tuning
        EndAttack()
        chain++
        if (chain < T.DRAGON_CHAIN_MAX && RandomFloat(0.0, 1.0) < T.DRAGON_CHAIN_CHANCE)
        {
            attackReadyAt = now + RandomFloat(T.DRAGON_CHAIN_MIN, T.DRAGON_CHAIN_MAX_DELAY)
            body.urgency = 0.4
            SetState(Talon.WyvernState.PATROL)
            PickNextNode()
            if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: chains into the next attack", id))
            return
        }
        OpenWindow(now)
    }

    function OpenWindow(now)
    {
        local T = Talon.Tuning
        chain = 0
        attackReadyAt = now + RandomFloat(T.DRAGON_WINDOW_MIN, T.DRAGON_WINDOW_MAX)
        body.urgency = 0.2
        SetState(Talon.WyvernState.RECOVER)
        node = GuardPoint()
        body.SetGoal(Vector(node.x, node.y, node.z + 400.0))        // climbs away: the window to hit it back
        if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: recovery window", id))
    }

    // ---------- immunity + dodge, stun ----------

    // Lining up / executing an attack (carrying swept players is not: shoot-to-release must work).
    function Immune() { return IsAttacking() && !(state == Talon.WyvernState.SWEEP && grabPhase == "carry") }

    function PollDamage(now)
    {
        local T = Talon.Tuning
        local full = T.HITBOX_HEALTH
        local hp = hitbox.GetHealth()
        // not engaged yet (asleep: nobody has come into its zone since the release) - nothing counts at all: no pool,
        // no stun, no flinch, no pain (mapper 2026-10-12: they took damage before the fight). Drake's add is always in it.
        if (!awake && !isAdd)
        {
            if (hp < full) hitbox.SetHealth(full)
            return
        }
        if (hp < full && Immune())
        {
            hitbox.SetHealth(full)             // no stun, no flinch - but ATTACK_DAMAGE_SHARE of it counts toward the pool
            local share = ((full - hp) * T.ATTACK_DAMAGE_SHARE).tointeger()     // (mapper 2026-10-11: was nothing)
            AddPool(share)
            if (isAdd && share > 0) Talon.Drake.AddHit(this, share)        // (Drake's add: its health too - critic 2026-10-11)
            immuneLog.append([now, full - hp])
            while (immuneLog.len() > 0 && now - immuneLog[0][0] > 1.0) immuneLog.remove(0)
            local b = 0
            foreach (e in immuneLog) b += e[1]
            if (b >= T.DRAGON_DODGE_BURST && now >= dodgeReadyAt && !dodgedRun) Dodge(now, b)
        }
        local hp2 = hitbox.GetHealth()
        if (hp2 < full)                                     // (immune damage was put back above)
        {
            local amt = full - hp2
            if (body.kinematic && actClip.find("guard_") == 0) amt = (amt * T.GUARD_FACTOR).tointeger()     // (as the drive-off log)
            AddPool(amt)
        }
        base.PollDamage(now)
    }

    function AddPool(amt)
    {
        pool += amt
        local thr = RetreatThreshold()
        poolFrac += amt.tofloat() / ((thr > 0) ? thr : 1)
    }

    // the drive-off reads this: a guardian's whole pool (DRAGON_HP_POOL), a wyvern's last RETREAT_WINDOW s
    function RecentDamage() { return Talon.Tuning.DRAGON_HP_POOL ? (poolFrac * RetreatThreshold()).tointeger() : base.RecentDamage() }

    // its health bar for the humans in its zone (and the margin it hunts in), while it is awake
    function ShowHud(now)
    {
        local T = Talon.Tuning
        if (!T.DRAGON_HUD || now < hudAt) return
        hudAt = now + T.DRAGON_HUD_EVERY
        if (hud == null || !hud.IsValid())
            hud = SpawnEntityFromTable("game_text", { targetname = "talon_guard_hp_" + id, message = "", x = -1, y = 0.09, effect = 0,
                color = "230 170 60", color2 = "230 170 60", fadein = 0.0, fadeout = 0.2, holdtime = T.DRAGON_HUD_EVERY + 0.3, channel = 4, spawnflags = 0 })
        if (hud == null) return
        local thr = RetreatThreshold()
        local left = 1.0 - poolFrac
        if (left < 0.0) left = 0.0
        local n = 24, fill = (left * n + 0.999).tointeger(), bar = ""
        for (local i = 0; i < n; i++) bar += (i < fill) ? "|" : "."
        local nm = zone.name
        local u = nm.find("_")
        if (u != null && u < 3) nm = nm.slice(u + 1)
        hud.__KeyValueFromString("message", format("%s GUARDIAN\n[%s] %d%%", nm.toupper(), bar, (100.0 * left + 0.5).tointeger()))
        foreach (h in Talon.Util.HumansAlive())
            if (InZone(h.GetOrigin(), T.DRAGON_HUNT_MARGIN)) EntFireByHandle(hud, "Display", "", 0.0, h, null)
    }

    function Dodge(now, b)
    {
        local T = Talon.Tuning
        immuneLog.clear()
        local left = RandomInt(0, 1) == 0
        local clip = left ? body.profile.rollLeft : body.profile.rollRight
        dodgedRun = true
        dodgeReadyAt = now + body.profile.clips[clip].dur + T.DRAGON_DODGE_COOLDOWN     // (from the roll's end: no chains)
        body.PlayClip(clip, body.profile.clips[clip].dur)
        if (!body.kinematic)
            body.bank = Talon.Util.Clamp(body.bank + (left ? T.AIR_FLINCH_BANK : -T.AIR_FLINCH_BANK), -T.MAX_BANK, T.MAX_BANK)
        if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: dodges (%s, immune burst %d)", id, clip, b))
    }

    // Driven off = defeated (mapper 2026-10-10): relay_guardian_N fires once (N = its guard zone's number, as in
    // ReleaseN / dragonN_model) for the map's own logic, and it leaves for good (released: never returns).
    function Defeated()
    {
        if (released || isAdd || zone == null || !Talon.Tuning.GUARDIAN_DEFEAT_FOR_GOOD) return   // (Drake's summoned dragon is no guardian)
        released = true
        EntFire("relay_guardian_" + (id - 100), "Trigger", "", 0.0, null)
        Talon.Effects.Attach("flee" + id, Talon.Tuning.FX_GUARDIAN_FLEE, body.model)       // smoke and embers as it leaves
        Talon.Util.Log(format("guardian %d (%s) defeated - driven off for good", id - 100, zone.name))
    }

    function CheckFlinch(now)
    {
        local T = Talon.Tuning
        local S = Talon.WyvernState
        if (state == S.STUN) return
        if (state != S.RETREAT && state != S.ENTER && !Immune() && !body.kinematic && now >= stunReadyAt)
        {
            local b = 0
            foreach (e in dmgLog) if (now - e[0] <= T.DRAGON_STUN_WINDOW) b += e[1]
            // (the threshold without the zone factor: more humans in the zone make it harder to drive off, not to stun)
            if (b >= T.DRAGON_STUN_SHARE * BaseThreshold()) { BeginStun(now, b); return }
        }
        base.CheckFlinch(now)
    }

    function BeginStun(now, b)
    {
        local P = body.profile
        EndAttack()                            // lets go of anyone in the claws, ends a hover, breath off
        SetState(Talon.WyvernState.STUN)
        stunPhase = "begin"
        stunPhaseUntil = now + P.clips[P.stunBegin].dur
        stunVz = 0.0
        stunDrift = Talon.Util.YawVector(body.yaw) * (body.speed * 0.5)
        body.kinematic = true
        body.PlayClip(P.stunBegin, P.clips[P.stunBegin].dur)
        Talon.Sound.On("pain", body.model, voicePitch - 8)
        if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: stunned (burst %d in %.0f s) - falls", id, b, Talon.Tuning.DRAGON_STUN_WINDOW))
    }

    function UpdateStun(now, dt)
    {
        local T = Talon.Tuning
        local P = body.profile
        local p = body.pos
        local x = p.x, y = p.y, z = p.z
        // some of its momentum carries it on, fading; a wall stops it
        if (stunDrift != null)
        {
            local step = stunDrift * dt
            local eye = Vector(x, y, z + 60.0)
            if (Talon.Util.Trace(eye, eye + step * 10.0, hitbox) < 1.0) stunDrift = null
            else { x += step.x; y += step.y; stunDrift = stunDrift * (1.0 - 0.8 * dt) }
        }
        local g = body.GroundBelow(Vector(x, y, z + 60.0))
        local floor = ((g != null) ? g : Talon.Map.minZ) + T.DRAGON_STUN_CLEAR
        if (stunPhase == "begin")
        {
            if (now >= stunPhaseUntil)
            {
                z += P.clips[P.stunBegin].rise          // the clip dropped the body: the origin follows (no pop)
                stunPhase = "fall"
                stunPhaseUntil = now + T.DRAGON_STUN_FALL_MAX
                body.PlayClip(P.stunLoop, 0.0)
            }
        }
        else if (stunPhase == "fall")
        {
            stunVz = (stunVz + T.DRAGON_STUN_GRAVITY * dt < T.DRAGON_STUN_MAX_VZ) ? stunVz + T.DRAGON_STUN_GRAVITY * dt : T.DRAGON_STUN_MAX_VZ
            z -= stunVz * dt
            if (z <= floor || now >= stunPhaseUntil)
            {
                if (z <= floor) Talon.Util.Shake(body.pos, T.SHAKE_DRAGON_CRASH)     // hit the ground (not the fall timeout)
                stunPhase = "down"
                stunPhaseUntil = now + T.DRAGON_STUN_HOLD
                stunDrift = null
                if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: down near the ground (%.0f above it)", id, (g != null) ? z - g : -1.0))
            }
        }
        else if (stunPhase == "down")
        {
            if (now >= stunPhaseUntil)
            {
                stunPhase = "exit"
                stunPhaseUntil = now + P.clips[P.stunExit].dur
                body.PlayClip(P.stunExit, P.clips[P.stunExit].dur)
            }
        }
        else if (stunPhase == "exit" && now >= stunPhaseUntil)
        {
            z += P.clips[P.stunExit].rise               // the clip lifted the body: the origin follows
            body.SetGround(Vector(x, y, z), body.yaw)
            EndStun(now)
            return
        }
        if (stunPhase != "begin" && z < floor) z = floor     // never into the ground
        body.SetGround(Vector(x, y, z), body.yaw)
    }

    // Back to flight (from any exit: the stun ending, drive-off, despawn, the watchdog).
    function EndStunBody()
    {
        if (stunPhase == "") return
        local T = Talon.Tuning
        stunPhase = ""
        stunDrift = null
        body.kinematic = false
        body.speed = T.MIN_SPEED * body.SpeedScale() * 1.2
        body.gamma = T.CLIMB_CLIP_ANGLE
        body.flapping = true
        body.beatPhase = T.BEAT_TOP
        body.beatsThisBurst = 0
        body.curClip = ""
        body.clipLockUntil = 0.0
    }

    function EndStun(now)
    {
        EndStunBody()
        stunReadyAt = now + Talon.Tuning.DRAGON_STUN_COOLDOWN
        if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: recovers from the stun", id))
        OpenWindow(now)
    }

    function EndAttack()
    {
        base.EndAttack()
        EndStunBody()
        dodgedRun = false                      // the next attack run may roll once (after the cooldown)
    }

    // the drive-off threshold before the zone factor: base + per living human (the stun is a share of this)
    function BaseThreshold()
    {
        local T = Talon.Tuning
        return T.DRAGON_RETREAT_DAMAGE + T.DRAGON_RETREAT_PER_HUMAN * Talon.Util.HumansAlive().len()
    }

    function RetreatThreshold()
    {
        local T = Talon.Tuning
        if (isAdd) return 1000000000            // Drake's add: killed, not driven off
        local thr = BaseThreshold()
        // x (1 + DRAGON_ZONE_HP_SHARE per human in its zone) (mapper 2026-10-12: tougher the more of them come at it; the
        // pool counts shares of the threshold at each hit, so people leaving or arriving never undo damage done)
        thr = (thr * (1.0 + T.DRAGON_ZONE_HP_SHARE * HumansInZone())).tointeger()
        return angry ? (thr * T.GRUDGE_RETREAT_SCALE).tointeger() : thr
    }

    // ---------- attacks: air only ----------
    function ScoreAttacks(t)
    {
        local T = Talon.Tuning
        local U = Talon.Util
        local o = t.GetOrigin()
        local group = 0
        foreach (h in U.HumansAlive()) if (h != t && (h.GetOrigin() - o).Length() < T.GROUP_RADIUS) group++
        local openSky = Talon.Util.Trace(o + Vector(0, 0, 64), o + Vector(0, 0, T.OPEN_SKY_CHECK), null) >= 1.0
        local above = body.pos.z - o.z
        local d2 = U.Dist2D(body.pos, o)
        local canStoop = above >= T.STOOP_MIN_HEIGHT && d2 >= T.STOOP_MIN_DIST && d2 <= T.STOOP_MAX_DIST
            && atan2(above - T.STOOP_PASS_HEIGHT, d2) * 57.29578 <= T.STOOP_COMMIT_ANGLE
            && Talon.Util.Trace(body.pos + Vector(0, 0, 60), o + Vector(0, 0, 48), hitbox) >= 1.0
            && DivePathClear(body.pos, o + Vector(0, 0, T.STOOP_PASS_HEIGHT), T.DIVE_PATH_CLEAR, T.DIVE_PATH_SKIP_END)
            && StoopRunwayClear(o)
        local s = { GRAB = 0.0, PERCH = 0.0 }
        local near = SweepGroup(t).len() - 1
        s.SWEEP <- (openSky && near >= 1 && CanSweep(t)) ? T.DRAGON_SCORE_SWEEP + T.SWEEP_SCORE_PER_GROUP * (near < 3 ? near : 3) : 0.0
        s.STRAFE <- openSky ? T.DRAGON_SCORE_STRAFE + T.SCORE_STRAFE_PER_GROUP * (group < 4 ? group : 4) : 0.0
        s.HOVER <- T.DRAGON_SCORE_HOVER + (Talon.Pacing.IsDugIn(t) ? T.SCORE_HOVER_DUGIN : 0.0) + (group >= 2 ? 0.8 : 0.0)
        s.STOOP <- (openSky && canStoop) ? T.DRAGON_SCORE_STOOP : 0.0
        foreach (k, v in s) if (v > 0.0 && k == lastAttackKind) s[k] = v - T.REPEAT_PENALTY_SELF
        return s
    }

    // ---------- the sweep: lineup (scream) -> dive (a low straight pass through the group) -> carry -> drop ----------
    // Every exit path goes through EndAttack -> ReleaseCarried (overridden below): nobody is left frozen.

    // The target and the living, uncarried humans around it.
    function SweepGroup(t)
    {
        local o = t.GetOrigin()
        local out = []
        foreach (h in Talon.Util.HumansAlive())
            if (!Talon.Director.IsCarried(h) && Talon.Util.Dist2D(h.GetOrigin(), o) < Talon.Tuning.SWEEP_GROUP_RADIUS
                && fabs(h.GetOrigin().z - o.z) < 200.0) out.append(h)
        return out
    }

    // How many one pass may take: SWEEP_MAX, always leaving one human free, and never into the last-humans
    // protection (GRAB_PROTECT_LAST, rounds that started with more players).
    function SweepLimit()
    {
        local T = Talon.Tuning
        local alive = Talon.Util.HumansAlive().len()
        local n = T.SWEEP_MAX
        if (n > alive - 1) n = alive - 1
        if (Talon.Director.roundPlayers > T.GRAB_PROTECT_LAST + 2 && n > alive - T.GRAB_PROTECT_LAST - 1) n = alive - T.GRAB_PROTECT_LAST - 1
        return n
    }

    // A lethal drop of n humans is allowed only if more than LETHAL_PROTECT_LAST stay alive after it.
    function SweepLethalOk(n)
    {
        local T = Talon.Tuning
        return !(Talon.Director.roundPlayers > T.LETHAL_PROTECT_LAST + 2 && Talon.Util.HumansAlive().len() - n <= T.LETHAL_PROTECT_LAST)
    }

    function CanSweep(t)
    {
        return Talon.Director.grabsActive() < Talon.Tuning.GRAB_MAX_ACTIVE && SweepLimit() >= 1 && PickDrop(t) != null
    }

    function SweepCentre(group)
    {
        local c = Vector(0, 0, 0)
        foreach (h in group) c = c + h.GetOrigin()
        return c * (1.0 / group.len())
    }

    function BeginSweep(t)
    {
        local T = Talon.Tuning
        local U = Talon.Util
        if (!CanSweep(t)) return false
        local group = SweepGroup(t)
        if (group.len() < 2) return false
        local drop = PickDrop(t)
        // (PickDrop rolls lethal / survivable again - CanSweep's call found one, this one may not: a real round's players
        // under cover had no breadcrumb - "the index 'lethal' does not exist", found by the demo replay 2026-10-13)
        if (drop == null) return false
        if (drop.lethal && !SweepLethalOk(group.len() < T.SWEEP_MAX ? group.len() : T.SWEEP_MAX)) return false
        local c = SweepCentre(group)
        runDir = U.YawVector(U.YawTo(body.pos, c))
        runA = c - runDir * T.SWEEP_LEAD
        if (!InsideBy(runA, T.RUN_FIT_MARGIN))
        {
            runDir = runDir * -1.0
            runA = c - runDir * T.SWEEP_LEAD
            if (!InsideBy(runA, T.RUN_FIT_MARGIN)) return false
        }
        runLen = T.SWEEP_LEAD
        runZ = c.z + T.SWEEP_HANG + 20.0
        lineupPt = runA - runDir * T.LINEUP_DIST
        lineupPt = Vector(lineupPt.x, lineupPt.y, U.Clamp(runZ + T.SWEEP_LINEUP_HEIGHT, Talon.Map.minZ, Talon.Map.maxZ))
        // the pass and the way in must be open air (no sweeping through a spire)
        if (!DivePathClear(Vector(lineupPt.x, lineupPt.y, lineupPt.z), Vector(runA.x, runA.y, runZ + 200.0), T.RUN_TERRAIN_CLEAR, 0.0))
            return false
        target = t
        dropNode = drop
        swept = []
        sweepMax = SweepLimit()
        grabPhase = "lineup"
        strafeUntil = Time() + T.SWEEP_TIMEOUT
        descending = false
        orbitUntil = 0.0
        orbitTopZ = 0.0
        body.SetGoal(lineupPt)
        body.urgency = T.LINEUP_URGENCY
        body.speedHold = true
        body.wander = false
        Talon.Sound.On("scream", body.model, voicePitch - 8)      // the telegraph
        SetState(Talon.WyvernState.SWEEP)
        if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: sweep on a group of %d (takes up to %d)%s", id, group.len(), sweepMax, drop.lethal ? " (lethal drop)" : ""))
        return true
    }

    function SlotPoint(slot)
    {
        local T = Talon.Tuning
        local fwd = Talon.Util.YawVector(body.yaw)
        local side = Vector(-fwd.y, fwd.x, 0.0)
        local off = (slot == 0) ? 0.0 : ((slot == 1) ? T.SWEEP_SLOT_SIDE : -T.SWEEP_SLOT_SIDE)
        return body.pos - Vector(0, 0, T.SWEEP_HANG) + fwd * T.SWEEP_FORWARD + side * off
    }

    function UpdateSweep(now)
    {
        local T = Talon.Tuning
        local U = Talon.Util
        // the carried: dead, gone or turned - let that one go
        local i = 0
        while (i < swept.len())
        {
            local e = swept[i]
            if (!e.p.IsValid() || NetProps.GetPropInt(e.p, "m_lifeState") != 0 || e.p.GetTeam() != 3) ReleaseOne(i, "lost one")
            else i++
        }
        if (grabPhase == "lineup")
        {
            if (DescendFirst(lineupPt)) { if (now >= strafeUntil) StartRecover(now); return }
            if (now >= strafeUntil) { StartRecover(now); return }
            local group = (target != null && target.IsValid() && target.GetTeam() == 3) ? SweepGroup(target) : []
            if (group.len() < 2 || Talon.Director.Protects(T.GRAB_PROTECT_LAST)) { StartRecover(now); return }   // the group broke up
            body.urgency = T.LINEUP_URGENCY
            local s = RunProgress()
            local lat = RunLateral()
            local headErr = fabs(U.AngleDiff(body.yaw, atan2(runDir.y, runDir.x) * 57.29578))
            if (s < runLen * 0.6 && lat < T.LINEUP_LATERAL && headErr < T.LINEUP_HEADING)
            {
                grabPhase = "dive"
                Talon.Util.SixthSense(target)   // the sweep's target feels it coming (util.nut)
                body.softWalls = false
                body.avoid = false            // the pass aims low on purpose (the terrain alarm still breaks it off)
                body.floorZ = runZ - T.SWEEP_HANG - 50.0
            }
            else if (s < runLen * 0.6 && lat < T.LINEUP_LATERAL * 3.0)
            {
                local c = runA + runDir * (s + Carrot())
                body.SetGoal(Vector(c.x, c.y, lineupPt.z))
            }
            else body.SetGoal(lineupPt)
            return
        }
        if (grabPhase == "dive")
        {
            // straight through the group's (current) centre, claws at their height
            local group = (target != null && target.IsValid() && target.GetTeam() == 3) ? SweepGroup(target) : []
            local c = (group.len() > 0) ? SweepCentre(group) : runA + runDir * runLen
            body.SetGoal(Vector(c.x, c.y, c.z + T.SWEEP_HANG) + runDir * 500.0)
            body.urgency = T.SWEEP_DIVE_URGENCY
            body.agility = T.GRAB_DIVE_AGILITY
            // catch whoever the claws reach
            if (swept.len() < sweepMax)
            {
                local claws = body.pos - Vector(0, 0, T.SWEEP_HANG)
                foreach (h in Talon.Util.HumansAlive())
                {
                    if (swept.len() >= sweepMax) break
                    if (Talon.Director.IsCarried(h)) continue
                    local o = h.GetOrigin()
                    if (U.Dist2D(claws, o) >= T.SWEEP_CATCH_DIST || fabs(claws.z - o.z) >= T.SWEEP_CATCH_VERTICAL) continue
                    local slot = FreeSlot()
                    if (Talon.Util.Trace(claws + Vector(0, 0, 40), o + Vector(0, 0, 48), hitbox) < 1.0) continue   // no grabs through roofs
                    if (!PlayerPathClear(o, SlotPoint(slot))) continue                                   // the pull-up path is open
                    SweepCatch(h, slot, now)      // (a lethal drop that no longer fits is switched in carry)
                }
            }
            local along = (body.pos - c).x * runDir.x + (body.pos - c).y * runDir.y
            if (along > T.SWEEP_PASS || now >= strafeUntil)
            {
                if (swept.len() == 0)
                {
                    if (Talon.DEBUG) Talon.Util.Log("wyv" + id + ": sweep missed")
                    StartRecover(now)
                    return
                }
                grabPhase = "carry"
                body.softWalls = true
                body.avoid = true
                body.floorZ = null
                body.urgency = T.CARRY_URGENCY
                Talon.Sound.On("roar", body.model, voicePitch - 8)
                if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: sweep caught %d -> drop %s%s", id, swept.len(), dropNode.pos.tostring(), dropNode.lethal ? " (lethal)" : ""))
            }
            return
        }
        if (grabPhase == "carry")
        {
            if (swept.len() == 0) { StartRecover(now); return }
            // the same safety as the wyvern's carry (grab.nut, 2026-10-08): the fall under the claws decides
            local fall = body.pos.z - T.SWEEP_HANG - Talon.Fire.GroundZ(body.pos)
            if ("shot" in dropNode)
            {
                if (fall <= T.CARRY_SAFE_FALL) { ReleaseCarried("shot, set down"); StartRecover(now); return }
                if (now > dropNode.until) { ReleaseCarried("shot"); StartRecover(now); return }
            }
            else if (CarryDamage(now) >= T.SWEEP_RELEASE_DAMAGE || TakeHarpoonPull())      // shot, or harpooned (items.nut)
            {
                // shot: lets go at once over survivable ground, else sets them down at the nearest (never a fatal fall)
                local sd = (fall > T.CARRY_SAFE_FALL) ? FindSetDown(T.SHOT_SETDOWN_REACH) : null
                if (sd == null) { ReleaseCarried("shot"); StartRecover(now); return }
                sd.shot <- true
                sd.until <- now + T.SHOT_SETDOWN_SECONDS
                dropNode = sd
                body.urgency = T.SHOT_SETDOWN_URGENCY
                Talon.Sound.On("scream", body.model, voicePitch)
            }
            // humans lost since: a lethal drop of these would leave too few - survivable instead
            if (dropNode.lethal && !SweepLethalOk(swept.len())) SwitchToSurvivableDrop()
            local d = dropNode
            local rel = Vector(d.pos.x, d.pos.y, d.pos.z + d.height + T.SWEEP_HANG)
            local far = U.Dist2D(body.pos, d.pos) > T.CARRY_LOW_UNTIL
            local lowZ = Talon.Fire.GroundZ(body.pos) + T.SWEEP_HANG + T.CARRY_LOW_HEIGHT
            local goalZ = (far && !d.lethal) ? lowZ : rel.z
            body.SetGoal(Vector(rel.x, rel.y, goalZ))
            body.floorZ = ((goalZ < rel.z) ? goalZ : rel.z) - 150.0
            local highEnough = d.lethal ? body.pos.z - T.SWEEP_HANG >= d.pos.z + d.height * T.LETHAL_RELEASE_SHARE && fall >= T.LETHAL_MIN_FALL
                                        : fabs(body.pos.z - rel.z) < 220.0 && fall <= T.CARRY_SAFE_FALL
            local over = now - carryStart > T.CARRY_MAX_SECONDS
            if (over && !d.lethal && !("setDown" in d) && fall > T.CARRY_SAFE_FALL)
            {
                local sd = FindSetDown(T.CARRY_SETDOWN_REACH)
                if (sd != null) { dropNode = sd; return }
            }
            if ((U.Dist2D(body.pos, d.pos) < T.DROP_REACHED && highEnough) || (over && ((d.lethal && fall >= T.LETHAL_MIN_FALL) || fall <= T.CARRY_SAFE_FALL || (!d.lethal && !("setDown" in d))))
                || now - carryStart > T.CARRY_MAX_SECONDS + T.CARRY_SETDOWN_SECONDS)
            {
                // a lethal sweep out of time with no killing fall below: survivable instead (the crumbs)
                if (d.lethal && fall < T.LETHAL_MIN_FALL && !("lethalSwitched" in d)) { SwitchToSurvivableDrop(); dropNode.lethalSwitched <- true; return }
                ReleaseCarried(over ? "timeout" : "drop")
                StartRecover(now)
            }
        }
    }

    function FreeSlot()
    {
        foreach (slot in [0, 1, 2])
        {
            local used = false
            foreach (e in swept) if (e.slot == slot) used = true
            if (!used) return slot
        }
        return 0
    }

    function SweepCatch(h, slot, now)
    {
        local idx = h.entindex()
        if (swept.len() == 0)
        {
            carryStart = now                 // shoot-to-release counts damage from the first catch
            lastCarryPos = body.pos
            body.deckExtra = Talon.Tuning.SWEEP_HANG + 40.0     // the carried never scrape the ground
        }
        swept.append({ p = h, idx = idx, slot = slot, from = h.GetOrigin(), at = now })
        h.SetMoveType(0, 0)                  // MOVETYPE_NONE: held, mouse/buttons still live (never parented)
        Talon.Director.SetCarried(idx, true, h)
        if (idx == grudgeIdx) grudgeLanded = true
        Talon.Pack.NoteHit(h, body.model)
        if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: sweep grabbed player %d (slot %d, %d in the claws)", id, idx, slot, swept.len()))
    }

    // Let one go: movement back on, falls with some of the momentum.
    function ReleaseOne(i, why)
    {
        local e = swept[i]
        swept.remove(i)
        Talon.Director.SetCarried(e.idx, false, e.p) // by index: safe if the player disconnected
        if (e.p.IsValid())
        {
            e.p.SetMoveType(2, 0)                    // MOVETYPE_WALK
            local v = (lastCarryPos != null) ? (body.pos - lastCarryPos) * (1.0 / FrameTime()) : Vector(0, 0, 0)
            e.p.SetAbsVelocity(v * Talon.Tuning.DROP_MOMENTUM)
            if (why != "gone" && why != "turned zombie" && !LethalCrush(e.p, dropNode, ("from" in e) ? e.from : null, why))
                Talon.Crumbs.Snap(e.p, (e.p == target) ? dropNode : null, why)   // each back on their OWN crumb
            // (dropNode is the target's crumb - only the target's; anyone else caught: their own - critic 2026-10-10)
        }
        if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: sweep released player %d (%s)", id, e.idx, why))
    }

    function ReleaseCarried(why)
    {
        base.ReleaseCarried(why)
        if (swept == null) return
        while (swept.len() > 0) ReleaseOne(swept.len() - 1, why)
    }

    // After body.Update: pin everyone in the claws to their slot (position + velocity); a blocked move
    // lets that one go where they are (never into solid).
    function CarryTick()
    {
        base.CarryTick()
        QuickRise()
        if (swept == null || swept.len() == 0) return
        local v = (lastCarryPos != null) ? (body.pos - lastCarryPos) * (1.0 / FrameTime()) : Vector(0, 0, 0)
        lastCarryPos = body.pos
        local i = 0
        while (i < swept.len())
        {
            local e = swept[i]
            if (!e.p.IsValid()) { ReleaseOne(i, "gone"); continue }
            local hang = SlotPoint(e.slot)
            local f = Talon.Util.Clamp((Time() - e.at) / Talon.Tuning.CATCH_BLEND, 0.0, 1.0)
            if (f < 1.0) hang = e.from + (hang - e.from) * (f * f * (3.0 - 2.0 * f))     // smoothstep pull-up
            if (!PlayerPathClear(e.p.GetOrigin(), hang)) { ReleaseOne(i, "blocked"); continue }
            e.p.SetAbsOrigin(hang)
            e.p.SetAbsVelocity(v)
            i++
        }
    }

    // The quick rise (mapper 2026-10-12): a guardian well below the circle it is heading for (its zone's guard height,
    // the tower top's) is lifted straight up DRAGON_RISE_SPEED on top of its flight - never into anything above it.
    // Not while attacking, stunned, grounded, leaving, or as Drake's add.
    function QuickRise()
    {
        local T = Talon.Tuning
        local S = Talon.WyvernState
        if (isAdd || node == null || body.kinematic || IsAttacking()) return
        if (state != S.PATROL && state != S.RECOVER && state != S.ENTER) return
        local dz = node.z - body.pos.z
        if (dz <= T.DRAGON_RISE_FROM) return
        local step = T.DRAGON_RISE_SPEED * FrameTime()
        if (step > dz - 100.0) step = dz - 100.0
        if (step <= 0.0) return
        local up = body.pos + Vector(0, 0, step)
        if (Talon.Util.Trace(body.pos + Vector(0, 0, 60), up + Vector(0, 0, 160), hitbox) < 1.0) return      // something overhead
        body.pos = up
    }

    // breath from the real mouth (the model's "mouth" attachment), else the body estimate
    function MouthPos()
    {
        local m = body.model
        if ("LookupAttachment" in m)
        {
            local i = m.LookupAttachment("mouth")
            if (i > 0) return m.GetAttachmentOrigin(i)
        }
        local T = Talon.Tuning
        local cg = cos(body.gamma * 0.0174533)
        local fwd = Talon.Util.YawVector(body.yaw) * cg + Vector(0, 0, sin(body.gamma * 0.0174533))
        return body.pos + fwd * T.DRAGON_MOUTH_FWD + Vector(0, 0, T.DRAGON_MOUTH_UP)
    }
}

// ============================================================
// Talon.Guardians - the dragons and their zones
// ============================================================
::Talon.Guardians <- {
    dragons = []
}

::Talon.Guardians.Init <- function()
{
    dragons = []
    local guards = ("guards" in Talon.Map) ? Talon.Map.guards : []
    foreach (i, z in guards)
    {
        local n = i + 1
        local model = Entities.FindByName(null, "dragon" + n + "_model")
        local hitbox = Entities.FindByName(null, "dragon" + n + "_hitbox")
        if (model == null || hitbox == null)
        {
            Talon.Util.Log("guard zone " + z.name + ": no dragon" + n + "_model / _hitbox in the map - skipped")
            continue
        }
        hitbox.SetCollisionGroup(1)     // like the wyverns: players pass through, bullets hit
        local d = Talon.Dragon(n, model, hitbox, z)
        dragons.append(d)
        model.ValidateScriptScope()
        model.GetScriptScope().TalonWyvern <- d
        model.GetScriptScope().TalonThink <- function() { return TalonWyvern.Think() }
        AddThinkToEnt(model, "TalonThink")
        Talon.Util.Log(format("guardian %s: dragon%d, zone %s, tower top %s", z.name, n,
            (d.zoneBoxes.len() > 0) ? d.zoneBoxes.len() + " box(es) (talon_guard_" + z.name + "_zone)" : format("r %.0f at %s (no _zone volume)", z.radius, z.pos.tostring()),
            (d.topBoxes.len() > 0) ? format("%d box(es), floor %.0f", d.topBoxes.len(), d.topFloor) : "none (no _top volume)"))
    }
}

// Director tick: wake / calm / bring back each dragon.
::Talon.Guardians.Tick <- function(now)
{
    local T = Talon.Tuning
    local S = Talon.WyvernState
    foreach (d in dragons)
    {
        if (d.released)
        {
            if (d.state != S.OFFSCREEN && d.state != S.RETREAT) d.Retreat()
            if (d.state == S.OFFSCREEN) { d.readyAt = 1.0e9; Talon.Effects.Detach("flee" + d.id) }
            continue
        }
        if (d.state == S.OFFSCREEN)
        {
            if (now >= d.readyAt) { d.awake = false; d.chain = 0; d.pool = 0; d.poolFrac = 0.0; d.Enter() }     // back to guarding its zone (full health)
            continue
        }
        // (2026-10-29, server load: the zone / tower-top counts went over every human for every guardian each 0.1 s -
        // 30% of the director's time; GUARD_ZONE_EVERY is plenty for waking, settling and the tower top)
        if (now >= d.zoneAt)
        {
            d.zoneAt = now + T.GUARD_ZONE_EVERY
            d.zoneCount = d.HumansInZone()
            d.topCount = 0
            if (d.topBoxes.len() > 0) foreach (h in Talon.Util.HumansAlive()) if (d.OnTop(h.GetOrigin())) d.topCount++
        }
        local inZone = d.zoneCount
        if (inZone > 0) d.lastHumanAt = now
        // the tower top: someone up there pulls the dragon up to that height (re-picks its circle at once)
        local onTop = d.topCount
        if ((onTop > 0) != d.topActive)
        {
            d.topActive = onTop > 0
            if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: the tower top is %s", d.id, d.topActive ? format("taken (%d humans) - up to it", onTop) : "empty again"))
            // the top just got taken: an attack on someone below is called off (not with players in its claws)
            if (d.topActive && d.IsAttacking() && !(d.state == S.SWEEP && d.grabPhase == "carry")
                && d.target != null && d.target.IsValid() && !d.OnTop(d.target.GetOrigin()))
            {
                d.EndAttack()
                d.SetState(S.PATROL)
                d.attackReadyAt = now + 0.5
                Talon.Util.Log(format("wyv%d: the tower top is taken - the attack below is called off", d.id))
            }
            if (d.state == S.PATROL || d.state == S.RECOVER) d.PickNextNode()
        }
        if (!d.awake && inZone > 0 && Talon.Pacing.released && d.state != S.ENTER && d.state != S.RETREAT)
        {
            d.awake = true
            d.attackReadyAt = now + T.DRAGON_WAKE_DELAY
            Talon.Sound.On("roar", d.body.model, d.voicePitch - 8)
            Talon.Moments.RoarBlast(d)                      // dust ring off its tower top + its cliffs shed sand
            if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: the guardian wakes (%d humans in its zone)", d.id, inZone))
        }
        else if (d.awake && now - d.lastHumanAt > T.DRAGON_SLEEP_SECONDS)
        {
            d.awake = false
            if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: the guardian settles (zone empty)", d.id))
        }
        if (d.awake && d.state != S.RETREAT) d.ShowHud(now)
    }
}

// Map logic: the seal is taken - the guardian leaves for good.  RunScriptCode Talon.Guardians.Release("name")
::Talon.Guardians.Release <- function(name)
{
    foreach (d in dragons) if (d.zone.name == name) { d.released = true; Talon.Util.Log("guardian " + name + " released") }
}

// The same by number (Hammer outputs can't hold quotes): RunScriptCode Talon.Guardians.ReleaseN(1) = dragon1, the
// guard zone first in name order (talon_guard_1_west -> 1 when the names start with their number).
::Talon.Guardians.ReleaseN <- function(n)
{
    local guards = ("guards" in Talon.Map) ? Talon.Map.guards : []
    if (n < 1 || n > guards.len()) { Talon.Util.Log("Guardians.ReleaseN(" + n + "): no guard zone " + n); return }
    Release(guards[n - 1].name)
}
