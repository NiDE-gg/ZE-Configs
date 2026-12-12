// ============================================================
// talon/wyvern/brain.nut - one wyvern's behaviour state machine
//
// States: OFFSCREEN -> ENTER -> PATROL <-> (STRAFE | PERCH -> RECOVER) ... -> RETREAT -> OFFSCREEN
// PERCH (approach, land, maul, takeoff) lives in perch.nut; GRAB (swoop, carry, drop) in grab.nut;
// HOVER (hover breath) and STOOP (steep dive strike) in airattacks.nut.
// FLINCH is a reaction, not a state: air stagger (rebalance clips), ground hit react /
// guard (perch.nut), and burst damage can abort a strafe run. See CheckFlinch().
// States only set goals on the body; the body handles motion and clips.
//
// Damage ("driven off"): the parented func_breakable hitbox keeps a huge
// health pool. Each tick the loss since last tick is logged and the health
// refilled. If the damage inside RETREAT_WINDOW reaches the threshold, the
// wyvern retreats from any state, hides, and returns after a cooldown.
//
// STRAFE (breath run), granted by the director:
//   commit  - run line through the target's spot (rotated to fit the room),
//             a roar = the telegraph (ground markers removed 2026-10-05)
//   lineup  - fly to a point behind the line start
//   run     - follow a carrot along the line; fire from the mouth, burning
//             patches left on the ground (damage: living CTs only)
//   -> RECOVER: climb out, cooldown, back to PATROL
// ============================================================

::Talon.WyvernState <- {
    OFFSCREEN = "OFFSCREEN"
    ENTER = "ENTER"
    PATROL = "PATROL"
    STRAFE = "STRAFE"
    PERCH = "PERCH"
    WATCH = "WATCH"     // resting on a spire top, watching (watch.nut) - not an attack
    GRAB = "GRAB"
    SWEEP = "SWEEP"     // the guardian dragon's multi-grab (dragon.nut)
    STUN = "STUN"       // the guardian dragon knocked out of the air (dragon.nut)
    HOVER = "HOVER"
    STOOP = "STOOP"
    RECOVER = "RECOVER"
    RETREAT = "RETREAT"
}

::Talon.Wyvern <- class
{
    id = 0
    body = null
    hitbox = null
    hitState = null      // Talon.PlaceHitbox's state (the lag rewind)
    state = ""
    stateStart = 0.0
    readyAt = 0.0
    node = null
    recentNodes = null
    exitPoint = null
    retreatLimit = 0.0  // this retreat's watchdog limit (s): grows with the way out (Retreat)
    orbitUntil = 0.0
    orbitTopZ = 0.0
    dmgLog = null
    lastThink = 0.0
    nextDebug = 0.0
    // attacks
    attackReadyAt = 0.0
    target = null
    runA = null
    runB = null
    runDir = null
    runLen = 0.0
    runZ = 0.0
    lineupPt = null
    strafePhase = ""
    strafeUntil = 0.0
    lastPatch = null
    nextBurn = 0.0
    breathing = false
    // audio (core/sound.nut): all attached to the model -> positional, follows the wyvern
    voicePitch = 100
    wingsSnd = null
    wingsUntil = 0.0
    fireLoopSnd = null
    nextCall = 0.0
    painUntil = 0.0
    flinchUntil = 0.0
    lastAttackKind = ""
    failCache = null    // "KIND|entindex" -> time: that attack found no line / spot on that player (pacing.nut)
    isDragon = false    // the guardian dragon (dragon.nut) extends this class
    isAdd = false       // summoned by Drake (drake.nut): hunts his arena, has health, dies only over the void
    addHp = 0.0
    addHpMax = 1.0
    breathScale = 1.0   // breath burn radius x this (dragon: wider)
    dmgScale = 1.0      // breath / strike damage x this
    attackSerial = 0    // counts attacks: the fire of one attack shares a damage cap (fx.nut)
    gapPass = null      // flying through a mapper-marked gap: { gap, pre, entry, exit, dir, phase, until }
    gapReadyAt = 0.0
    runYawPref = null
    lastFlinch = ""
    lastFlinchAt = 0.0
    burst1 = 0      // damage in the last 1 s
    burst2 = 0      // damage in the last 2 s

    constructor(idx, modelEnt, hitboxEnt)
    {
        id = idx
        hitbox = hitboxEnt
        body = Talon.WyvernBody(modelEnt, hitboxEnt)
        recentNodes = []
        dmgLog = []
        voicePitch = RandomInt(Talon.Tuning.VOICE_PITCH_MIN, Talon.Tuning.VOICE_PITCH_MAX)   // each wyvern sounds a bit different
        hitbox.SetHealth(Talon.Tuning.HITBOX_HEALTH)
        GoOffscreen(Time() + RandomFloat(0.5, 3.0))
    }

    // Exit hook: leaving an attack state ALWAYS runs the full attack cleanup (idempotent), whatever
    // the path - no frozen player, claimed perch, kinematic body, steering override or fire loop can
    // outlive the attack. Transitions therefore call SetState BEFORE setting up the new state.
    function SetState(s)
    {
        if (Talon.DEBUG) Talon.Util.Log("wyv" + id + ": " + state + " -> " + s)
        local old = state
        state = s
        stateStart = Time()
        if (gapPass != null && s != Talon.WyvernState.PATROL) EndGapPass("")
        if (IsAttackState(old) && !IsAttackState(s)) EndAttack()
    }

    function IsAttackState(s)
    {
        local S = Talon.WyvernState
        return s == S.STRAFE || s == S.PERCH || s == S.GRAB || s == S.HOVER || s == S.STOOP || s == S.SWEEP
    }

    function IsActive() { return state != Talon.WyvernState.OFFSCREEN }
    function IsReady() { return state == Talon.WyvernState.OFFSCREEN && Time() >= readyAt }
    function IsAttacking() { return IsAttackState(state) }

    // ---------- transitions ----------

    function GoOffscreen(readyTime)
    {
        EndAttack()
        SetWings(false)
        SetState(Talon.WyvernState.OFFSCREEN)
        readyAt = readyTime
        body.Show(false)
        body.urgency = 0.0
        body.Teleport(Talon.Util.PickRandom(Talon.Map.entries), 0.0)
        dmgLog.clear()
        hitbox.SetHealth(Talon.Tuning.HITBOX_HEALTH)
    }

    function Enter()
    {
        local from = Talon.Util.PickRandom(Talon.Map.entries)
        node = Talon.Util.PickRandom(Talon.Map.sky)
        // entries near the action (mapper 2026-10-10): after the release, one of the ENTRY_NEAREST entries closest to the
        // humans, and straight on to a point near them (the long flight in from a far edge was dead time)
        if (!isDragon && !isAdd && Talon.Tuning.HUNT_PATROL && Talon.Pacing.released && Talon.Map.entries.len() > 1)
        {
            local near = EntryNear()
            if (near != null)
            {
                from = near
                body.Teleport(from, Talon.Util.YawTo(from, node))       // (there first: the hunt point's checks start here)
                local hn = HuntNode()
                if (hn != null) node = hn
            }
        }
        body.Teleport(from, Talon.Util.YawTo(from, node))
        body.speed = Talon.Tuning.ENTER_SPEED * body.SpeedScale()
        body.flapping = false         // glide in from the sky
        body.glideSince = Time()
        body.urgency = 0.0
        body.avoid = false            // entries are outside the walls: no avoidance until inside
        body.clampToBounds = false
        body.SetGoal(node)
        body.Show(true)
        Talon.Sound.On("roar", body.model, voicePitch)
        nextCall = Time() + RandomFloat(Talon.Tuning.CALL_MIN_SECONDS, Talon.Tuning.CALL_MAX_SECONDS)
        SetState(Talon.WyvernState.ENTER)
        OnEnterGrudge()             // pack.nut: a remembered grudge becomes active
    }

    function Retreat()
    {
        EndAttack()
        SetState(Talon.WyvernState.RETREAT)     // first: the exit hook must not undo the set-up below
        if (gapPass != null) EndGapPass("")
        // leave by an exit far from the nearest human whose straight way out clears the terrain
        // (critic r2 M1: the farthest exit sent it across the map, through the central spire)
        local h = Talon.Util.NearestHuman(body.pos)
        local ref = (h != null) ? h.GetOrigin() : body.pos
        local b0 = Talon.Map.boundsMins
        local b1 = Talon.Map.boundsMaxs
        local U = Talon.Util
        local best = null
        local bestS = -1.0e9
        foreach (e in Talon.Map.exits)
        {
            local edge = Vector(U.Clamp(e.x, b0.x, b1.x), U.Clamp(e.y, b0.y, b1.y), e.z)     // (outside the walls: no terrain)
            local climb = PathMaxGround(body.pos, edge) + Talon.Tuning.TERRAIN_CLEARANCE - body.pos.z
            local sc = (e - ref).Length() - Talon.Tuning.RETREAT_CLIMB_COST * ((climb > 0.0) ? climb : 0.0)
            if (sc > bestS) { bestS = sc; best = e }
        }
        exitPoint = best
        // a long way out is not a stuck one: 10 s + the distance at RETREAT_LIMIT_SPEED (never under the fixed limit)
        retreatLimit = 10.0 + (exitPoint - body.pos).Length() / Talon.Tuning.RETREAT_LIMIT_SPEED
        if (retreatLimit < Talon.Tuning.STATE_LIMITS.RETREAT) retreatLimit = Talon.Tuning.STATE_LIMITS.RETREAT
        body.avoid = true             // feelers + terrain side-step stay on (off only near the exit, ThinkInner)
        body.clampToBounds = false
        body.softWalls = true
        body.SetGoal(exitPoint)
        body.urgency = 1.0
        local roll = (RandomInt(0, 1) == 0) ? body.profile.rollLeft : body.profile.rollRight
        body.PlayClip(roll, body.profile.clips[roll].dur)
        Talon.Sound.On("scream", body.model, voicePitch)
    }

    // Highest ground under the straight line a -> b (traces down from the ceiling). With the ground grid: the highest
    // surface in each sample's cell (errs high by up to a cell's span - steep cells too; no trace).
    function PathMaxGround(a, b)
    {
        local hi = -1.0e9
        local top = Talon.Map.maxZ
        local grid = Talon.Tuning.GROUND_GRID
        local water = ("waterZ" in Talon.Map) ? Talon.Map.waterZ : null
        for (local i = 0; i <= 8; i++)
        {
            local p = a + (b - a) * (i / 8.0)
            local g = grid ? Talon.Ground.CellTop(p.x, p.y) : null
            if (g != null)
            {
                if (g == Talon.Ground.NO_GROUND) g = null
                if (water != null && (g == null || g < water)) g = water      // as GroundBelow: water is ground
            }
            else g = body.GroundBelow(Vector(p.x, p.y, top))
            if (g != null && g > hi) hi = g
        }
        return hi
    }

    // Height the straight flight to `n` needs (terrain clearance over the highest ground on the way).
    function PathNeedZ(n)
    {
        return PathMaxGround(body.pos, n) + Talon.Tuning.TERRAIN_CLEARANCE + 150.0
    }

    // PathNeedZ for picking: from the node it is about to leave (cached per node pair, shared by all
    // wyverns) when it is near that node, else from here. ~9 traces per sky node otherwise (critic r2 m9).
    function NodePathNeedZ(n)
    {
        if (node == null || (node - body.pos).Length() > Talon.Tuning.NODE_SWITCH * 2.0) return PathNeedZ(n)
        local c = Talon.Director.pathCache
        local k = node.tostring() + "|" + n.tostring()
        if (!(k in c)) c[k] <- PathMaxGround(node, n)
        return c[k] + Talon.Tuning.TERRAIN_CLEARANCE + 150.0
    }

    // A patrol point near a random living human: HUNT_MIN..HUNT_MAX out, at patrol height over the ground there,
    // inside the flight bounds (and with room, where the map has a clearance field). null if none fits.
    function HuntNode()
    {
        local T = Talon.Tuning
        local S = Talon.HuntStats      // (2026-10-29: why patrols stay far - counted, cheap)
        S.ask++
        local hs = WildHumans()
        if (hs.len() == 0) { S.nohuman++; return null }
        local hp = hs[RandomInt(0, hs.len() - 1)]
        local h = hp.GetOrigin()
        // where they will be: humans keep moving along the route while the wyvern flies there
        local v = hp.GetAbsVelocity()       // (GetVelocity is legacy: the engine warns every call)
        local lead = Vector(v.x, v.y, 0.0) * T.HUNT_LEAD
        local L = lead.Length()
        if (L > T.HUNT_LEAD_MAX) lead = lead * (T.HUNT_LEAD_MAX / L)
        h = h + lead
        local b0 = Talon.Map.boundsMins, b1 = Talon.Map.boundsMaxs
        for (local k = 0; k < 12; k++)                        // (12: tight terrain fails many - then roaming took over)
        {
            local p = h + Talon.Util.YawVector(RandomFloat(0.0, 360.0)) * RandomFloat(T.HUNT_MIN, T.HUNT_MAX)
            if (p.x < b0.x + 800.0 || p.x > b1.x - 800.0 || p.y < b0.y + 800.0 || p.y > b1.y - 800.0) { S.bounds++; continue }
            local g = body.GroundBelow(Vector(p.x, p.y, Talon.Map.maxZ))
            local z = ((g != null) ? g : h.z) + T.TERRAIN_CLEARANCE + RandomFloat(T.HUNT_HEIGHT_MIN, T.HUNT_HEIGHT_MAX)
            if (T.HUNT_ABOVE_HUMAN_MAX > 0.0)
            {
                // (2026-10-29, the 10-28 demo: patrols sat 2.1 km over the humans - a point's height came from the
                // ground under it, often a mesa top over their canyon) over low ground first: never far above them...
                if (g != null && g > h.z + T.HUNT_GROUND_ABOVE_MAX && k < 8) { S.high++; continue }
                // ...at their height plus HUNT_ABOVE_HUMAN, with the normal clearance over the ground there
                local zh = h.z + RandomFloat(T.HUNT_ABOVE_HUMAN_MIN, T.HUNT_ABOVE_HUMAN_MAX)
                local zg = ((g != null) ? g : h.z) + T.TERRAIN_CLEARANCE + 150.0
                z = (zh > zg) ? zh : zg
            }
            if (z > Talon.Map.maxZ - 200.0) z = Talon.Map.maxZ - 200.0
            local n = Vector(p.x, p.y, z)
            // too little room there: lifted (HUNT_LIFT_STEP at a time, up to HUNT_LIFT_MAX) rather than thrown away -
            // near the humans the ground is rough, and 2026-10-29's real rounds lost half their hunt points here
            if (Talon.Field.F != null && Talon.Field.Clearance(n) < T.HUNT_FIELD_MIN)
            {
                local lifted = false
                for (local up = T.HUNT_LIFT_STEP; T.HUNT_LIFT_MAX > 0.0 && up <= T.HUNT_LIFT_MAX && n.z + T.HUNT_LIFT_STEP < Talon.Map.maxZ - 200.0; up += T.HUNT_LIFT_STEP)
                {
                    n = Vector(n.x, n.y, n.z + T.HUNT_LIFT_STEP)
                    if (Talon.Field.Clearance(n) >= T.HUNT_FIELD_MIN) { lifted = true; break }
                }
                if (!lifted) { S.field++; continue }
                S.lifted++
            }
            // not on top of another wyvern's patrol point (no bunching; the last tries take it anyway)
            if (k < 9 && CrowdedAt(n)) { S.crowded++; continue }
            // no ridge in the way it would have to climb over (the roaming nodes' rule; mapper 2026-10-10: a hunt
            // point behind an overhang kept a wyvern circling under it all round) - the costliest check, last
            if (PathNeedZ(n) > ((body.pos.z < n.z) ? body.pos.z : n.z) + 250.0) { S.ridge++; continue }
            S.found++
            return n
        }
        S.none++
        return null
    }

    // A spectator's point at Drake's fight: on a ring DRAKE_WATCH_DIST beyond the arena's edge, DRAKE_WATCH_ALT_MIN..MAX
    // over its floor; DRAKE_WATCH_OVERHEAD of the time high over the arena itself (DRAKE_WATCH_HIGH) - always well above
    // and away from Drake and his adds. null if none fits.
    function WatchNode()
    {
        local T = Talon.Tuning
        local a = Talon.Map.arena
        local b0 = Talon.Map.boundsMins, b1 = Talon.Map.boundsMaxs
        for (local k = 0; k < 10; k++)
        {
            local n = null
            if (RandomFloat(0.0, 1.0) < T.DRAKE_WATCH_OVERHEAD)
            {
                local p = a.pos + Talon.Util.YawVector(RandomFloat(0.0, 360.0)) * RandomFloat(0.0, a.radius * 0.6)
                n = Vector(p.x, p.y, a.pos.z + T.DRAKE_WATCH_HIGH)
            }
            else
            {
                local p = a.pos + Talon.Util.YawVector(RandomFloat(0.0, 360.0)) * (a.radius + T.DRAKE_WATCH_DIST + RandomFloat(-300.0, 300.0))
                n = Vector(p.x, p.y, a.pos.z + RandomFloat(T.DRAKE_WATCH_ALT_MIN, T.DRAKE_WATCH_ALT_MAX))
            }
            if (n.z > Talon.Map.maxZ - 200.0) n = Vector(n.x, n.y, Talon.Map.maxZ - 200.0)
            if (n.x < b0.x + 600.0 || n.x > b1.x - 600.0 || n.y < b0.y + 600.0 || n.y > b1.y - 600.0) continue
            if (Talon.Field.F != null && Talon.Field.Clearance(n) < T.HUNT_FIELD_MIN) continue
            if (k < 8 && CrowdedAt(n)) continue
            if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: watches Drake's fight from %.0f over the floor", id, n.z - a.pos.z))
            return n
        }
        return null
    }

    // the living humans a wild creature may go after: not those in Drake's fight (mapper 2026-10-12); his adds: all
    function WildHumans()
    {
        local hs = Talon.Util.HumansAlive()
        if (isAdd || !("FightNear" in Talon.Drake)) return hs
        local out = []
        foreach (h in hs) if (!Talon.Drake.FightNear(h.GetOrigin())) out.append(h)
        return out
    }

    // 2D distance from p to the nearest living human (1e9: none)
    function NearestHuman2D(p, hs = null)
    {
        if (hs == null) hs = Talon.Util.HumansAlive()
        local best = 1.0e9
        foreach (h in hs) { local d = Talon.Util.Dist2D(h.GetOrigin(), p); if (d < best) best = d }
        return best
    }

    // One of the ENTRY_NEAREST entries closest to the living humans (null: nobody alive)
    function EntryNear()
    {
        local hs = Talon.Util.HumansAlive()
        if (hs.len() == 0) return null
        local byD = []
        foreach (e in Talon.Map.entries) byD.append([NearestHuman2D(e, hs), e])
        byD.sort(function(a, b) { return a[0] <=> b[0] })
        local m = (byD.len() < Talon.Tuning.ENTRY_NEAREST) ? byD.len() : Talon.Tuning.ENTRY_NEAREST
        return byD[RandomInt(0, m - 1)][1]
    }

    // Another active wyvern's patrol point within PATROL_SPREAD (2D) of p?
    // The escort's fallback (2026-10-29): over a random living human - ESCORT_RADIUS out at most, ESCORT_ABOVE over them,
    // the normal clearance over the ground there, lifted for room (ESCORT_LIFT). null: nobody, or no room at all.
    function OverheadNode()
    {
        local T = Talon.Tuning
        local hs = WildHumans()
        if (hs.len() == 0) return null
        local h = hs[RandomInt(0, hs.len() - 1)].GetOrigin()
        local b0 = Talon.Map.boundsMins, b1 = Talon.Map.boundsMaxs
        local p = h + Talon.Util.YawVector(RandomFloat(0.0, 360.0)) * RandomFloat(0.0, T.ESCORT_RADIUS)
        p = Vector(Talon.Util.Clamp(p.x, b0.x + 800.0, b1.x - 800.0), Talon.Util.Clamp(p.y, b0.y + 800.0, b1.y - 800.0), p.z)
        local g = body.GroundBelow(Vector(p.x, p.y, Talon.Map.maxZ))
        local zh = h.z + RandomFloat(T.ESCORT_ABOVE_MIN, T.ESCORT_ABOVE_MAX)
        local zg = ((g != null) ? g : h.z) + T.TERRAIN_CLEARANCE + 150.0
        local n = Vector(p.x, p.y, Talon.Util.Clamp((zh > zg) ? zh : zg, Talon.Map.minZ, Talon.Map.maxZ - 200.0))
        if (Talon.Field.F != null)
        {
            local up = 0.0
            while (Talon.Field.Clearance(n) < T.HUNT_FIELD_MIN)
            {
                up += T.HUNT_LIFT_STEP
                if (up > T.ESCORT_LIFT || n.z + T.HUNT_LIFT_STEP > Talon.Map.maxZ - 200.0) { Talon.HuntStats.overheadNone++; return null }
                n = Vector(n.x, n.y, n.z + T.HUNT_LIFT_STEP)
            }
        }
        Talon.HuntStats.overhead++
        return n
    }

    function CrowdedAt(p)
    {
        foreach (o in Talon.Director.wyverns)
            if (o != this && o.node != null && o.IsActive() && Talon.Util.Dist2D(o.node, p)
                < (Talon.Tuning.ESCORT_PATROL ? Talon.Tuning.ESCORT_SPREAD : Talon.Tuning.PATROL_SPREAD)) return true
        return false
    }

    // Patrolling near the humans (hunting on, after the release): roaming / re-planning keep to them
    function HuntsNear() { return !isDragon && !isAdd && Talon.Tuning.HUNT_PATROL && Talon.Pacing.released
            && !Talon.Bridge.active && !(id in Talon.Items.lures) }

    // An attack begun from behind its target (more than ATTACK_BEHIND_ANGLE off their view): a screech first - heard
    // by everyone, from the creature (mapper 2026-10-10: attacks from behind should be fair)
    function WarnIfBehind(t)
    {
        if (!Talon.Tuning.ATTACK_BEHIND_SCREECH || t == null || !t.IsValid()) return
        if (Talon.Director.InFront(t, body.pos, Talon.Tuning.ATTACK_BEHIND_ANGLE)) return
        behindWarns++
        Talon.Sound.On("scream", body.model, voicePitch)
        if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: attack from behind player %d - screech", id, t.entindex()))
    }

    // Least room along the straight line a -> b in the clearance field (core/field.nut), a sample per field cell;
    // a big number without a field.
    function PathMinClearance(a, b)
    {
        if (Talon.Field.F == null) return 1.0e9
        local d = b - a
        local n = (d.Length() / Talon.Field.F.cell).tointeger() + 1
        local lo = 1.0e9
        for (local i = 0; i <= n; i++)
        {
            local c = Talon.Field.Clearance(a + d * (i.tofloat() / n))
            if (c < lo) lo = c
        }
        return lo
    }

    function PickNextNode()
    {
        if (!isDragon && !isAdd) Talon.HuntStats.picks++
        if (isAdd) { node = Talon.Drake.AddNode(this); body.SetGoal(node); orbitUntil = 0.0; orbitTopZ = 0.0; return }    // Drake's add: round his arena
        if (!isDragon) { local ln = Talon.Items.LureNode(this); if (ln != null) { node = ln; body.SetGoal(node); orbitUntil = 0.0; orbitTopZ = 0.0; return } }   // a flare (items.nut)
        if (Talon.Bridge.active && !isDragon) { node = Talon.Bridge.Node(this); body.SetGoal(node); orbitUntil = 0.0; orbitTopZ = 0.0; return }   // the rush
        // Drake's fight with every human in it: the wild ones watch from a distance - round it, now and then high over it
        if (!isDragon && Talon.Drake.present && Talon.Drake.active && !Talon.Drake.dead && WildHumans().len() == 0)
        {
            local wn = WatchNode()
            if (wn != null) { node = wn; body.SetGoal(node); orbitUntil = 0.0; orbitTopZ = 0.0; return }
        }
        // hunting patrol: mostly a point near a living human (real maps are far bigger than ATTACK_RANGE - on
        // Wyrmspire 70% of attack requests found nobody in range while roaming the map-wide sky nodes)
        if (!isDragon && Talon.Tuning.HUNT_PATROL && Talon.Pacing.released && Time() >= noHuntUntil
            && RandomFloat(0.0, 1.0) < ((Talon.Pacing.phase == "RELAX") ? Talon.Tuning.HUNT_SHARE_RELAX : Talon.Tuning.HUNT_SHARE))
        {
            local hn = HuntNode()
            if (hn == null && Talon.Tuning.ESCORT_PATROL) hn = OverheadNode()     // (escort: over the group, never the far sky nodes)
            if (hn != null)
            {
                node = hn
                body.SetGoal(node)
                orbitUntil = 0.0
                orbitTopZ = 0.0
                local need = PathNeedZ(node)
                if (need > body.pos.z + 150.0) ClimbHere(Talon.Util.Clamp(need, Talon.Map.minZ, Talon.Map.maxZ - 100.0))
                return
            }
        }
        if (("gaps" in Talon.Map) && Talon.Map.gaps.len() > 0 && Time() >= gapReadyAt
            && RandomFloat(0.0, 1.0) < Talon.Tuning.GAP_CHANCE && TryGapPass()) return
        local choices = []
        // after the release, roaming stays near the group: sky nodes within ROAM_NEAR of a living human (none: all)
        local pool = Talon.Map.sky
        if (HuntsNear())
        {
            local hs = WildHumans()
            local near = []
            if (hs.len() > 0) foreach (n in Talon.Map.sky) if (NearestHuman2D(n, hs) <= Talon.Tuning.ROAM_NEAR && (isAdd || !Talon.Drake.FightNear(n))) near.append(n)
            if (near.len() >= 2) pool = near
            else if (hs.len() > 0)
            {
                // no sky nodes that near (a canyon / cave stretch): the few closest to the humans, never the whole map
                local byD = []
                foreach (n in Talon.Map.sky) byD.append([NearestHuman2D(n, hs), n])
                byD.sort(function(a, b) { return a[0] <=> b[0] })
                pool = []
                for (local i = 0; i < byD.len() && i < 4; i++) pool.append(byD[i][1])
            }
        }
        if (pool.len() > 2)
        {
            local apart = []
            foreach (n in pool) if (!CrowdedAt(n)) apart.append(n)
            if (apart.len() >= 2) pool = apart
        }
        foreach (n in pool)
        {
            if (recentNodes.find(n) != null) continue
            if (NodePathNeedZ(n) > ((body.pos.z < n.z) ? body.pos.z : n.z) + 250.0) continue     // a ridge in the way
            if (Talon.Tuning.FIELD_PATHS && PathMinClearance(body.pos, n) < Talon.Tuning.FIELD_PATH_CLEAR) continue   // tight on the way (field)
            local d = (n - body.pos).Length()
            if (d <= Talon.Tuning.NODE_MIN_HOP || d >= Talon.Tuning.NODE_MAX_HOP) continue
            // flyers flow: prefer nodes roughly ahead over hairpins
            local turn = fabs(Talon.Util.AngleDiff(body.yaw, Talon.Util.YawTo(body.pos, n)))
            if (turn < Talon.Tuning.NODE_MAX_TURN) choices.append(n)
        }
        if (choices.len() == 0)
        {
            foreach (n in pool)
                if (recentNodes.find(n) == null && (n - body.pos).Length() > Talon.Tuning.NODE_MIN_HOP) choices.append(n)
        }
        if (choices.len() == 0) choices = pool
        if (!isDragon && !isAdd) Talon.HuntStats.sky++
        node = Talon.Util.PickRandom(choices)
        recentNodes.append(node)
        if (recentNodes.len() > 3) recentNodes.remove(0)
        body.SetGoal(node)
        orbitUntil = 0.0
        orbitTopZ = 0.0
        // a ridge in the way: circle-climb right here to the height the crossing needs first
        local need = PathNeedZ(node)
        if (need > body.pos.z + 150.0)
        {
            ClimbHere(Talon.Util.Clamp(need, Talon.Map.minZ, Talon.Map.maxZ - 100.0))
            return
        }
        if (node.z - body.pos.z > Talon.Tuning.SOAR_FOR_DZ && RandomFloat(0.0, 1.0) < Talon.Tuning.SOAR_CHANCE)
            StartOrbit(node.z)
    }

    // ---------- gap passes (mapper-marked openings: talon_gap* info_targets, director.nut) ----------

    // Head for a marked gap within reach: a point well before it (to arrive lined up), the entry, then
    // glide through to the far side. Flies it from whichever side it is on.
    function TryGapPass()
    {
        local T = Talon.Tuning
        local U = Talon.Util
        local order = []
        foreach (g in Talon.Map.gaps) if (g.fits && U.Dist2D(body.pos, g.pos) < T.GAP_MAX_DIST) order.append(g)
        if (order.len() == 0) return false
        local g = U.PickRandom(order)
        local ax = U.YawVector(g.yaw)
        local toMe = body.pos - g.pos
        local dir = (toMe.x * ax.x + toMe.y * ax.y > 0.0) ? ax * -1.0 : ax      // through, away from my side
        local entry = g.pos - dir * T.GAP_APPROACH
        local pre = entry - dir * T.GAP_PRE
        local exit = g.pos + dir * T.GAP_APPROACH
        foreach (p in [pre, entry, exit]) if (!U.InBounds(Vector(p.x, p.y, g.pos.z), Talon.Map.boundsMins, Talon.Map.boundsMaxs)) return false
        gapPass = { gap = g, pre = Vector(pre.x, pre.y, g.pos.z), entry = Vector(entry.x, entry.y, g.pos.z),
            exit = Vector(exit.x, exit.y, g.pos.z), dir = dir, phase = "pre", until = Time() + T.GAP_PASS_SECONDS }
        orbitUntil = 0.0
        orbitTopZ = 0.0
        body.floorZ = g.pos.z - T.GAP_APPROACH_DROP     // allowed down to the opening's height on the way in
        body.SetGoal(gapPass.pre)
        if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: heads for gap %s", id, g.name))
        return true
    }

    function UpdateGapPass(now)
    {
        local T = Talon.Tuning
        local U = Talon.Util
        local gp = gapPass
        if (now > gp.until) { EndGapPass("timed out"); return }
        if (gp.phase == "pre")
        {
            if (DescendFirst(gp.pre)) return          // far above the opening: circle down first
            if (U.Dist2D(body.pos, gp.pre) < T.GAP_ENTRY_RADIUS) { gp.phase = "entry"; body.SetGoal(gp.entry) }
            return
        }
        if (gp.phase == "entry")
        {
            // run in along the gap's centre line (a carrot on it), so it arrives centred and lined up
            local v = body.pos - gp.gap.pos
            local along = v.x * gp.dir.x + v.y * gp.dir.y
            local c = along + T.THREAD_CARROT
            if (c > -T.GAP_APPROACH) c = -T.GAP_APPROACH         // never past the entry
            body.SetGoal(Vector(gp.gap.pos.x + gp.dir.x * c, gp.gap.pos.y + gp.dir.y * c, gp.entry.z))
            local head = fabs(U.AngleDiff(body.yaw, atan2(gp.dir.y, gp.dir.x) * 57.29578))
            if (U.Dist2D(body.pos, gp.entry) < T.GAP_ENTRY_RADIUS)
            {
                // lined up and at the opening's height: through; else go round to the pre point again
                local v = body.pos - gp.gap.pos
                local lateral = fabs(v.x * -gp.dir.y + v.y * gp.dir.x)
                if (head < T.GAP_ALIGN && lateral < T.GAP_LATERAL && fabs(body.pos.z - gp.entry.z) < T.GAP_HEIGHT_SLACK)
                {
                    gp.phase = "through"
                    body.StartThread(gp.exit, gp.gap.pos)
                    if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: threads gap %s", id, gp.gap.name))
                }
                else { gp.phase = "pre"; body.SetGoal(gp.pre) }
            }
            return
        }
        if (!body.Threading()) EndGapPass("through")
    }

    function EndGapPass(why)
    {
        if (why != "" && Talon.DEBUG) Talon.Util.Log(format("wyv%d: gap %s %s", id, gapPass.gap.name, why))
        gapPass = null
        gapReadyAt = Time() + Talon.Tuning.GAP_COOLDOWN
        body.floorZ = null
        body.maxDive = null
        descending = false
        body.threadEnd = null
        if (why != "") PickNextNode()
    }

    // Soaring climb in a circle around (roughly) where it is now, up to topZ; then on to `node`.
    function ClimbHere(topZ)
    {
        local T = Talon.Tuning
        local r = T.ORBIT_MIN_RADIUS
        local turnR = body.speed * body.speed / (T.G_TURN * body.SpeedScale() * tan(T.MAX_BANK * 0.0174533))
        local m = r + T.WALL_MARGIN + ((turnR > 150.0) ? turnR : 150.0)
        local b0 = Talon.Map.boundsMins
        local b1 = Talon.Map.boundsMaxs
        // where to circle: not blindly ahead (recorded episodes: the circle next to the slope it climbs to clear
        // swung into it) - a centre whose whole circle is open air from here up, preferring low ground under it
        local c = null
        local best = 1.0e9
        if (T.CLIMB_HERE_SEARCH)
            foreach (dist in [r, r * 2.0, r * 3.0])
                for (local k = 0; k < 8; k++)
                {
                    local p = body.pos + Talon.Util.YawVector(body.yaw + k * 45.0) * dist
                    p = Vector(Talon.Util.Clamp(p.x, b0.x + m, b1.x - m), Talon.Util.Clamp(p.y, b0.y + m, b1.y - m), topZ)
                    local top = AirspaceTop(Vector(p.x, p.y, body.pos.z), r + T.CLIMB_HERE_MARGIN)
                    // clear circle = its highest ground well below the wyvern; nearer + lower is better
                    local score = top + dist * 0.25 + ((top + T.TERRAIN_CLEARANCE < body.pos.z) ? 0.0 : 100000.0)
                    if (score < best) { best = score; c = p }
                }
        if (c == null)
        {
            local ahead = body.pos + Talon.Util.YawVector(body.yaw) * r
            c = Vector(Talon.Util.Clamp(ahead.x, b0.x + m, b1.x - m), Talon.Util.Clamp(ahead.y, b0.y + m, b1.y - m), topZ)
        }
        orbitTopZ = topZ
        orbitUntil = Time() + T.CLIMB_HERE_MAX_SECONDS
        body.SetOrbit(c, r, (RandomInt(0, 1) == 0) ? 1.0 : -1.0, 0.0)
        if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: ridge ahead - climbing to %.0f first", id, topZ))
    }

    // Circle near the node, gliding on rising air. `topZ` > 0 = a soaring climb that ends
    // at that height; otherwise a timed circle. The circle is shifted inward to fit the room.
    function StartOrbit(topZ)
    {
        local T = Talon.Tuning
        local b0 = Talon.Map.boundsMins
        local b1 = Talon.Map.boundsMaxs
        local r = RandomFloat(T.ORBIT_MIN_RADIUS, T.ORBIT_MAX_RADIUS)
        // joining the circle off-tangent swings out by up to a turning radius (513 at cruise, max bank)
        local turnR = body.speed * body.speed / (T.G_TURN * body.SpeedScale() * tan(T.MAX_BANK * 0.0174533))
        local m = r + T.WALL_MARGIN + ((turnR > 150.0) ? turnR : 150.0)
        local half = (b1.x - b0.x) * 0.5
        if (m > half) { r = half - T.WALL_MARGIN - 150.0; m = half }
        if (r < 350.0) { PickNextNode(); return }
        local c = Vector(Talon.Util.Clamp(node.x, b0.x + m, b1.x - m), Talon.Util.Clamp(node.y, b0.y + m, b1.y - m), node.z)
        local dir = (RandomInt(0, 1) == 0) ? 1.0 : -1.0
        orbitTopZ = topZ
        orbitUntil = Time() + ((topZ > 0.0) ? T.SOAR_MAX_SECONDS : RandomFloat(T.ORBIT_MIN_SECONDS, T.ORBIT_MAX_SECONDS))
        if (topZ > 0.0) c.z = topZ
        body.SetOrbit(c, r, dir, (topZ > 0.0) ? 0.0 : T.ORBIT_CLIMB)
    }

    // ---------- STRAFE ----------

    function InsideBy(p, margin)
    {
        local b0 = Talon.Map.boundsMins
        local b1 = Talon.Map.boundsMaxs
        return p.x > b0.x + margin && p.x < b1.x - margin && p.y > b0.y + margin && p.y < b1.y - margin
    }

    // Lay out a run line through the target's current spot. Tries the approach direction
    // first, then rotations, until line-up point, start and end all fit the room.
    function BeginStrafe(t)
    {
        local T = Talon.Tuning
        local U = Talon.Util
        local tp = t.GetOrigin()
        local ground = Vector(tp.x, tp.y, Talon.Fire.GroundZ(tp + Vector(0, 0, 32)))
        local baseYaw = (runYawPref != null) ? runYawPref : U.YawTo(body.pos, ground)     // pincer partner: across the leader's run
        local pincer = runYawPref != null
        runYawPref = null
        // full exit first, then a shortened one (target near a wall)
        foreach (exitLen in [T.RUN_EXIT, T.RUN_EXIT * 0.5])
        foreach (off in [0.0, 30.0, -30.0, 60.0, -60.0, 90.0, -90.0, 120.0, -120.0, 150.0, -150.0, 180.0])
        {
            if (pincer && fabs(off) > 30.0) continue      // a pincer stays a crossing (>= 60 deg off the leader's run)
            local d = U.YawVector(baseYaw + off)
            local a = ground - d * T.RUN_LEAD
            local b = ground + d * exitLen
            local l = a - d * T.LINEUP_DIST
            if (!InsideBy(a, T.RUN_FIT_MARGIN) || !InsideBy(l, T.RUN_FIT_MARGIN) || !InsideBy(b, T.RUN_END_MARGIN)) continue
            // terrain: line-up leg and run in open air (the ground along them well below the run height)
            local rz = U.Clamp(ground.z + T.RUN_HEIGHT, Talon.Map.minZ, Talon.Map.maxZ)
            // the turn onto the line needs a turning circle of open air at line-up height: in a canyon,
            // run higher (breath still reaches the ground) - within RUN_MAX_HEIGHT of the target's ground
            local need = AirspaceTop(l, T.HOVER_AIRSPACE) + T.TERRAIN_CLEARANCE + 60.0 - T.LINEUP_EXTRA_HEIGHT
            if (need > rz) rz = need
            if (rz - ground.z > T.RUN_MAX_HEIGHT || rz > Talon.Map.maxZ) continue
            if (!DivePathClear(Vector(l.x, l.y, rz), Vector(a.x, a.y, rz), T.RUN_TERRAIN_CLEAR, 0.0)
                || !DivePathClear(Vector(a.x, a.y, rz), Vector(b.x, b.y, rz), T.RUN_TERRAIN_CLEAR, 0.0)) continue
            runDir = d
            runA = a
            runB = b
            runLen = T.RUN_LEAD + exitLen
            runZ = rz
            lineupPt = Vector(l.x, l.y, U.Clamp(runZ + T.LINEUP_EXTRA_HEIGHT, Talon.Map.minZ, Talon.Map.maxZ))
            target = t
            strafePhase = "lineup"
            strafeUntil = Time() + T.STRAFE_TIMEOUT
            lastPatch = null
            orbitUntil = 0.0
            orbitTopZ = 0.0
            descending = false
            body.SetGoal(lineupPt)
            body.urgency = T.LINEUP_URGENCY      // slower = tighter turns while lining up
            body.speedHold = true
            body.wander = false
            Talon.Sound.On("roar", body.model, voicePitch)
            SetState(Talon.WyvernState.STRAFE)
            return true
        }
        if (Talon.DEBUG) Talon.Util.Log("wyv" + id + ": no strafe line fits around " + ground)
        return false
    }

    // Signed distance of the body along the run line from its start.
    function RunProgress()
    {
        local v = body.pos - runA
        return v.x * runDir.x + v.y * runDir.y
    }

    // Whom to attack now (null = not now). Wyverns ask the director (pacing caps, cooldowns); the
    // dragon overrides this with its own boss rhythm.
    function RequestTarget() { return isAdd ? Talon.Drake.AddTarget(this) : Talon.Director.RequestAttack(this) }

    // Damage-cap key + cap for this attack's fire (fx.nut Charge).
    function BreathKey() { return id + ":" + attackSerial }
    function BreathCap() { return Talon.Tuning.BREATH_DAMAGE_CAP * dmgScale }

    function MouthPos()
    {
        local T = Talon.Tuning
        local cg = cos(body.gamma * 0.0174533)
        local fwd = Talon.Util.YawVector(body.yaw) * cg + Vector(0, 0, sin(body.gamma * 0.0174533))
        return body.pos + fwd * T.MOUTH_FWD + Vector(0, 0, T.MOUTH_UP)
    }

    function SetBreath(on)
    {
        if (on == breathing) return
        breathing = on
        if (on) breathLong = WantsLongBreath()     // perch.nut: the long jet for a far target (and the damage with it)
        body.SetMouth(on)               // open-jaw clip variants where the model has them (the dragon)
        BreathParticle(on)              // perch.nut: the mapper's breath particle on the mouth attachment
        if (on)
        {
            Talon.Sound.On("fire_blow", body.model, voicePitch)      // one-shot only: no looping fire sound (mapper 2026-10-05)
        }
        else
        {
            Talon.Sound.Stop(fireLoopSnd, body.model, "fire_loop")
            fireLoopSnd = null
        }
    }

    // Far above `pt`: circle down over it (attack approaches only descend at HOLD_MAX_DIVE,
    // so a straight approach from patrol height arrives far too high). True while circling.
    function DescendFirst(pt)
    {
        local T = Talon.Tuning
        local U = Talon.Util
        // (stops where the terrain floor stops it: the attack goes on from there)
        if (body.pos.z > pt.z + T.PERCH_DESCEND_MARGIN && body.pos.z > body.MinZ() + T.DESCEND_FLOOR_SLACK)
        {
            if (!descending)
            {
                descending = true
                local b0 = Talon.Map.boundsMins
                local b1 = Talon.Map.boundsMaxs
                local m = T.PERCH_DESCEND_RADIUS + T.WALL_MARGIN * body.SpeedScale()
                local c = Vector(U.Clamp(pt.x, b0.x + m, b1.x - m), U.Clamp(pt.y, b0.y + m, b1.y - m), pt.z)
                body.SetOrbit(c, T.PERCH_DESCEND_RADIUS, (RandomInt(0, 1) == 0) ? 1.0 : -1.0, 0.0)
                body.maxDive = T.DESCEND_MAX_DIVE     // spiral down steeper than the attack approach (airbrakes hold the speed)
            }
            return true
        }
        if (descending) { descending = false; body.maxDive = null; body.SetGoal(pt) }
        return false
    }

    // Line-following look-ahead grows with speed (faster = wider turns = look further).
    function Carrot()
    {
        local c = body.speed * Talon.Tuning.RUN_CARROT_PER_SPEED
        return (c > Talon.Tuning.RUN_CARROT) ? c : Talon.Tuning.RUN_CARROT
    }

    // Sideways distance of the body from the run line.
    function RunLateral()
    {
        local v = body.pos - runA
        return fabs(v.x * -runDir.y + v.y * runDir.x)
    }

    function UpdateStrafe(now)
    {
        local T = Talon.Tuning
        local U = Talon.Util
        local s = RunProgress()
        local lat = RunLateral()
        local runYaw = atan2(runDir.y, runDir.x) * 57.29578
        local headErr = fabs(U.AngleDiff(body.yaw, runYaw))
        if (strafePhase == "lineup" && DescendFirst(lineupPt))
        {
            if (now >= strafeUntil) StartRecover(now)
            return
        }
        if (strafePhase == "lineup")
        {
            // may join the line late, as long as the target spot (at RUN_LEAD) is still ahead
            local latestJoin = T.RUN_LEAD - T.LINEUP_LATEST_BEFORE_TARGET
            if (s < latestJoin && lat < T.LINEUP_LATERAL && headErr < T.LINEUP_HEADING)
            {
                strafePhase = "run"
                body.softWalls = false    // the run line already fits the room
            }
            else if (s < latestJoin && lat < T.LINEUP_LATERAL * 3.0)
            {
                // behind the start and near the line: ease onto it with a carrot
                local c = runA + runDir * (s + Carrot())
                body.SetGoal(Vector(c.x, c.y, lineupPt.z))
            }
            else body.SetGoal(lineupPt)       // elsewhere: go round to the line-up point first
        }
        if (strafePhase == "run")
        {
            // carrot along the line keeps the flight path on the telegraphed line
            // carrot along the line, never far past its end (soft walls are off on the run)
            local cs = s + Carrot()
            if (cs > runLen + 200.0) cs = runLen + 200.0
            local c = runA + runDir * cs
            body.SetGoal(Vector(c.x, c.y, runZ))
            // accelerate into the attack: cruise at the join, full sprint after RUN_ACCEL_SHARE of the line;
            // once the fire stops, ease off and let the soft walls back in (a sprint overshoots the room)
            local endZone = s > runLen - T.BREATH_STOP_BEFORE_END
            body.urgency = endZone ? 0.0 : T.RUN_URGENCY * U.Clamp((s + T.LINEUP_DIST * 0.5) / (runLen * T.RUN_ACCEL_SHARE), 0.0, 1.0)
            body.softWalls = endZone
            local onLine = lat < T.BREATH_MAX_LATERAL && headErr < T.BREATH_MAX_HEADING
            local fire = onLine && s > -T.BREATH_EARLY && s < runLen - T.BREATH_STOP_BEFORE_END
            SetBreath(fire)
            // the fire pass (mapper 2026-10-07): wings spread (the glide pose holds the head lower) and the nose down a
            // little, so the visible flame - and with it the damage - lands on the line ahead
            body.forceGlide = fire
            if (!fire) body.noseDown = 0.0
            else if (now >= nextBurn) AimFlameAt((target != null && target.IsValid()) ? target.GetOrigin().z : body.pos.z - T.RUN_HEIGHT)
            if (fire && now >= nextBurn)
            {
                nextBurn = now + T.FIRE_TICK
                // the damage is the visible flame (breathstream.nut), not a circle on the ground under the wyvern
                StreamBurn(BreathKey(), BreathCap(), T.BREATH_DPS * dmgScale)
            }
            if (s >= runLen) StartRecover(now)
        }
        if (state == Talon.WyvernState.STRAFE && now >= strafeUntil) StartRecover(now)   // never got lined up
    }

    // Clears every attack side effect; safe to call from any state.
    function EndAttack()
    {
        ReleaseCarried("attack ended")   // grab.nut; first: never leave a player frozen (critic r2 m3)
        GrabLearnOutcome(false)          // grablearn.nut: a logged grab that ended without a catch
        GrudgeAttackEnd()            // pack.nut; before the target state is cleared
        SetBreath(false)
        grabPhase = ""
        airPhase = ""
        body.maxDive = null
        descending = false           // a half-done DescendFirst spiral (critic r2 m1)
        body.threadEnd = null
        LeavePerchCleanup()          // perch.nut; harmless when not perching (also ends a hover's kinematic body)
        target = null
        strafePhase = ""
        body.softWalls = true
        body.speedHold = false
        body.wander = true
        body.agility = 1.0
        body.deckExtra = 0.0
        body.noseDown = 0.0          // the strafe's fire pass attitude (eases back)
        body.forceGlide = false
    }

    function StartRecover(now)
    {
        if (state == Talon.WyvernState.GRAB && grabPhase != "carry" && grabOutcome == null) GrabEnd("other")   // (grab.nut: one outcome each)
        EndAttack()
        attackReadyAt = now + RandomFloat(Talon.Tuning.ATTACK_COOLDOWN_MIN, Talon.Tuning.ATTACK_COOLDOWN_MAX) * Talon.Pacing.CooldownScale()
        body.urgency = 0.2
        SetState(Talon.WyvernState.RECOVER)
        PickNextNode()
    }

    // ---------- damage ----------

    function PollDamage(now)
    {
        local hp = hitbox.GetHealth()
        local full = Talon.Tuning.HITBOX_HEALTH
        if (hp < full)
        {
            // guarding (grounded): only part of the damage counts toward the drive-off
            local amount = full - hp
            if (body.kinematic && actClip.find("guard_") == 0) amount = (amount * Talon.Tuning.GUARD_FACTOR).tointeger()
            dmgLog.append([now, amount])
            hitbox.SetHealth(full)
            if (isAdd) Talon.Drake.AddHit(this, amount)      // its health: only over the void (drake.nut)
            // audible feedback that shooting it works: pain on a burst, with a cooldown
            local burst = 0
            foreach (e in dmgLog) if (now - e[0] <= 1.0) burst += e[1]
            if (burst >= Talon.Tuning.PAIN_BURST_DAMAGE && now >= painUntil && state != Talon.WyvernState.RETREAT)
            {
                painUntil = now + Talon.Tuning.PAIN_COOLDOWN
                Talon.Sound.On("pain", body.model, voicePitch)
            }
        }
        while (dmgLog.len() > 0 && now - dmgLog[0][0] > Talon.Tuning.RETREAT_WINDOW) dmgLog.remove(0)
        burst1 = 0
        burst2 = 0
        foreach (e in dmgLog)
        {
            if (now - e[0] <= 1.0) burst1 += e[1]
            if (now - e[0] <= 2.0) burst2 += e[1]
        }
    }

    // ---------- FLINCH ----------

    // Burst damage makes it react: stagger in the air (and abort a strafe run), hit react or
    // guard on the ground. Cooldown so focused fire can't stun-lock it.
    function CheckFlinch(now)
    {
        local T = Talon.Tuning
        local S = Talon.WyvernState
        // focused fire breaks a strafe run at any moment of it (independent of the flinch cooldown)
        if (state == S.STRAFE && strafePhase == "run" && burst1 >= T.STRAFE_INTERRUPT_BURST)
        {
            if (Talon.DEBUG) Talon.Util.Log("wyv" + id + ": strafe run broken, burst " + burst1)
            if (lastFlinch != "heavy") AirFlinch(true)
            flinchUntil = now + T.FLINCH_COOLDOWN
            StartRecover(now)
            return
        }
        // damage arrives tick by tick, so a burst always crosses the short threshold first:
        // upgrade a fresh short stagger to the heavy one if the burst keeps climbing
        // a burst knocks it out of a hover (into a stagger)
        if (state == S.HOVER && body.kinematic && now >= flinchUntil && burst1 >= T.AIR_FLINCH_BURST)
        {
            flinchUntil = now + T.FLINCH_COOLDOWN
            LeaveHover(now)
            AirFlinch(burst1 >= T.AIR_FLINCH_HEAVY)
            return
        }
        if (now < flinchUntil)
        {
            if (lastFlinch == "light" && now - lastFlinchAt < T.AIR_FLINCH_UPGRADE_WINDOW
                && burst1 >= T.AIR_FLINCH_HEAVY && !body.kinematic) AirFlinch(true)
            return
        }
        if (body.kinematic)
        {
            if (state == S.PERCH && perchPhase == "ground" && GroundFlinch(now)) flinchUntil = now + T.FLINCH_COOLDOWN
            return
        }
        local airborne = state == S.PATROL || state == S.RECOVER || state == S.STRAFE || state == S.PERCH || state == S.GRAB || state == S.STOOP
            || state == S.SWEEP
        if (!airborne || burst1 < T.AIR_FLINCH_BURST) return
        flinchUntil = now + T.FLINCH_COOLDOWN
        AirFlinch(burst1 >= T.AIR_FLINCH_HEAVY)
    }

    function AirFlinch(heavy)
    {
        local T = Talon.Tuning
        local clip = heavy ? body.profile.flinchHeavy : body.profile.flinchLight     // wyvern: 2.9 s heavy stagger / 1.0 s short one
        lastFlinch = heavy ? "heavy" : "light"
        lastFlinchAt = Time()
        body.PlayClip(clip, body.profile.clips[clip].dur)
        body.speed *= T.AIR_FLINCH_SPEED_KEEP
        body.bank = Talon.Util.Clamp(body.bank + ((RandomInt(0, 1) == 0) ? T.AIR_FLINCH_BANK : -T.AIR_FLINCH_BANK), -T.MAX_BANK, T.MAX_BANK)
        body.gamma -= T.AIR_FLINCH_DIP
        if (Talon.DEBUG) Talon.Util.Log("wyv" + id + ": flinch (" + clip + ") burst " + burst1)
    }

    function RecentDamage()
    {
        local sum = 0
        foreach (e in dmgLog) sum += e[1]
        return sum
    }

    // Drive-off threshold grows with the number of living humans.
    function RetreatThreshold()
    {
        if (isAdd) return 1000000000            // Drake's adds are killed, not driven off
        local thr = Talon.Map.retreatDamage + Talon.Map.retreatDamagePerHuman * Talon.Util.HumansAlive().len()
        return angry ? (thr * Talon.Tuning.GRUDGE_RETREAT_SCALE).tointeger() : thr
    }

    // ---------- per-tick ----------

    function PatrolNodes(now)
    {
        // the humans moved on: a leg (or a timed circle) whose point is far from all of them is re-planned - never a
        // soaring climb (orbitTopZ: the height a crossing needs)
        // no headway: a leg that gets no closer for PATROL_STUCK_SECONDS (a hunt point behind a ridge it can't climb here -
        // circled a whole round on Wyrmspire, 2026-10-10): given up, the next picks are the checked sky nodes for a while
        if (node != stuckNode) { stuckNode = node; stuckBest = (node - body.pos).Length(); stuckAt = now }
        else if (orbitUntil == 0.0 || orbitTopZ > 0.0)
        {
            local dn = (node - body.pos).Length()
            if (dn < stuckBest - 300.0) { stuckBest = dn; stuckAt = now }
            else if (now - stuckAt > Talon.Tuning.PATROL_STUCK_SECONDS)
            {
                stuckSkips++
                stuckRun++
                if (Talon.DEBUG) Talon.Util.Log(format("wyv%d: no headway to its patrol point for %.0f s (%.0f away) - another", id, now - stuckAt, dn))
                // no headway to ANY point (trapped in a pocket - after a perch take-off, a whole round on Wyrmspire): out
                // of the humans' sight it leaves and the director brings it back in by a normal entry
                if (stuckRun >= Talon.Tuning.PATROL_TRAPPED_AFTER && NearestHuman2D(body.pos) > Talon.Tuning.PATROL_TRAPPED_UNSEEN)
                {
                    stuckRun = 0
                    trappedExits++
                    Talon.Util.Log(format("wyv%d: trapped at %s (no headway to %d points) - leaves, re-enters later", id, body.pos.tostring(), Talon.Tuning.PATROL_TRAPPED_AFTER))
                    GoOffscreen(now + 5.0)
                    return
                }
                noHuntUntil = now + Talon.Tuning.PATROL_STUCK_NOHUNT
                orbitUntil = 0.0; orbitTopZ = 0.0
                PickNextNode()
                return
            }
        }
        if (now >= replanAt && orbitTopZ == 0.0 && HuntsNear())
        {
            replanAt = now + Talon.Tuning.HUNT_REPLAN_EVERY
            local hs = Talon.Util.HumansAlive()
            if (hs.len() > 0 && NearestHuman2D(node, hs) > Talon.Tuning.HUNT_REPLAN_FAR)
            {
                replans++
                PickNextNode()
                return
            }
        }
        if (orbitUntil > 0.0)
        {
            if (now >= orbitUntil || (orbitTopZ > 0.0 && body.pos.z >= orbitTopZ - 80.0))
            {
                // done circling: carry on to the node (or a new one after a timed circle)
                if (orbitTopZ > 0.0) { orbitUntil = 0.0; orbitTopZ = 0.0; body.SetGoal(node) }
                else PickNextNode()
            }
        }
        else if ((node - body.pos).Length() < Talon.Tuning.NODE_SWITCH)
        {
            stuckRun = 0                                       // got there: not trapped
            // switch before arriving so legs curve into each other
            if (RandomFloat(0.0, 1.0) < Talon.Tuning.ORBIT_CHANCE) StartOrbit(0.0)
            else PickNextNode()
        }
    }

    // Per-tick entry. A script error is caught, logged (first few) and recovered from by sending
    // the wyvern offscreen, so one bad tick can't kill this wyvern's think for the round.
    replanAt = 0.0
    replans = 0
    stuckNode = null
    stuckBest = 0.0
    stuckAt = 0.0
    stuckSkips = 0
    stuckRun = 0
    trappedExits = 0
    behindWarns = 0
    noHuntUntil = 0.0
    errorCount = 0
    function Think()
    {
        try { return ThinkInner() }
        catch (e)
        {
            errorCount++
            if (errorCount <= 3) Talon.Util.Log("SCRIPT ERROR wyv" + id + " in " + state + ": " + e)
            try { ReleaseCarried("script error") } catch (e3) {}      // on its own: never left frozen
            try { EndAttack(); GoOffscreen(Time() + 5.0) } catch (e2) {}
            return 0.25
        }
    }

    // Watchdog: no state may last longer than its limit (a softlock becomes a retreat / despawn).
    function Watchdog(now)
    {
        local lim = Talon.Tuning.STATE_LIMITS
        local limit = (state == Talon.WyvernState.RETREAT && retreatLimit > 0.0) ? retreatLimit : ((state in lim) ? lim[state] : 0.0)
        if (limit <= 0.0 || now - stateStart <= limit) return
        Talon.Util.Log("watchdog: wyv" + id + " stuck in " + state + " for " + (now - stateStart).tointeger() + " s")
        Talon.Pacing.Flight("watchdog", this, state)
        local S = Talon.WyvernState
        if (state == S.RETREAT || state == S.ENTER) GoOffscreen(now + Talon.Map.returnCooldown)
        else Retreat()
    }

    function ThinkInner()
    {
        local now = Time()
        local dt = Talon.Util.Clamp(now - lastThink, 0.0, 0.1)
        lastThink = now
        if (hitState == null) hitState = {}
        if (Talon.Cine.Owns(id)) { Talon.PlaceHitbox(hitState, body.model, hitbox); return 0.1 }    // flown by the intro's flyby
        if (state == Talon.WyvernState.OFFSCREEN) { Talon.ParkHitbox(hitState, hitbox); Talon.Wash.Off("w" + id); return 0.25 }
        // wing wash under it while it flies low (wash.nut); not on the ground (wings folded)
        if (body.kinematic) Talon.Wash.Off("w" + id)
        else Talon.Wash.Update("w" + id, body.pos, isDragon ? Talon.Tuning.WASH_PARTICLE_DRAGON : Talon.Tuning.WASH_PARTICLE_WYVERN,
            isDragon ? Talon.Tuning.WASH_BELOW_DRAGON : Talon.Tuning.WASH_BELOW_WYVERN)
        if (!body.kinematic) Talon.Moments.PassGust("w" + id, body.pos, body.yaw, body.speed)     // sand in its wake (moments.nut)

        PollDamage(now)
        CheckFlinch(now)
        local S = Talon.WyvernState
        local T = Talon.Tuning
        local fightable = state == S.PATROL || state == S.STRAFE || state == S.RECOVER || state == S.PERCH || state == S.WATCH || state == S.GRAB || state == S.SWEEP
            || state == S.STUN
            || state == S.HOVER || state == S.STOOP

        if (state == S.ENTER)
        {
            if (Talon.Util.InBounds(body.pos, Talon.Map.boundsMins, Talon.Map.boundsMaxs))
            {
                body.avoid = true
                body.clampToBounds = true
                attackReadyAt = now + RandomFloat(T.ATTACK_FIRST_MIN, T.ATTACK_FIRST_MAX)
                SetState(S.PATROL)
                PickNextNode()
            }
        }
        else if (state == S.PATROL)
        {
            if (grudgePass) UpdateGrudgePass(now)
            else if (gapPass != null) UpdateGapPass(now)
            else PatrolNodes(now)
            if (!grudgePass && gapPass == null && now >= attackReadyAt && orbitTopZ == 0.0)
            {
                local t = RequestTarget()
                // the attack is chosen from the target's situation (pacing.nut)
                local started = (t != null) && ChooseAndStartAttack(t)
                if (started) WarnIfBehind(t)
                if (!started) attackReadyAt = now + T.ATTACK_RETRY
            }
            if (state == S.PATROL && !grudgePass && gapPass == null && orbitTopZ == 0.0) MaybeWatch(now)     // watch.nut
        }
        else if (state == S.STRAFE)
        {
            UpdateStrafe(now)
        }
        else if (state == S.PERCH || state == S.WATCH)
        {
            UpdatePerch(now, dt)
        }
        else if (state == S.GRAB)
        {
            UpdateGrab(now)
        }
        else if (state == S.SWEEP)
        {
            UpdateSweep(now)              // dragons only (dragon.nut)
        }
        else if (state == S.STUN)
        {
            UpdateStun(now, dt)           // dragons only (dragon.nut)
        }
        else if (state == S.HOVER)
        {
            UpdateHover(now, dt)
        }
        else if (state == S.STOOP)
        {
            UpdateStoop(now)
        }
        else if (state == S.RECOVER)
        {
            PatrolNodes(now)
            if (now - stateStart >= T.RECOVER_SECONDS) { body.urgency = 0.0; SetState(S.PATROL) }
        }
        else if (state == S.RETREAT)
        {
            // done once it is out of the room (at sprint speed it turns too wide to hit the exit point)
            local pad = Vector(300, 300, 300)
            // near the exit the walls are the map's sky brushes: stop avoiding them to slip out
            if (body.avoid && Talon.Util.Dist2D(body.pos, exitPoint) < T.RETREAT_AVOID_OFF) body.avoid = false
            if ((exitPoint - body.pos).Length() < T.NODE_REACHED
                || !Talon.Util.InBounds(body.pos, Talon.Map.boundsMins - pad, Talon.Map.boundsMaxs + pad))
                GoOffscreen(now + Talon.Map.returnCooldown)
        }

        // terrain alarm: an attack flying low on purpose (own floor, feelers off) is about to hit the
        // ground ahead - break it off and let the normal flight floor + feelers take over
        if (body.terrainAlarm && body.floorZ != null && !body.kinematic)
        {
            local why = ""
            if (state == S.STOOP && airPhase != "pullup") { why = "stoop"; PullUp(now) }
            // (a grab dive meets the deck its target stands on - a bridge, a walkway: no higher than the target's
            // feet + GRAB_ALARM_SLACK with the wyvern still above it is the dive's own ground, not a wall)
            // (...or ground beyond the target: a wall behind it is met after the catch, when the carry climbs)
            else if (state == S.GRAB && grabPhase == "dive"
                && !(target != null && target.IsValid() && body.alarmZ != null
                     && ((body.alarmZ <= target.GetOrigin().z + T.GRAB_ALARM_SLACK && body.pos.z > target.GetOrigin().z)
                         || body.alarmNear > Talon.Util.Dist2D(body.pos, target.GetOrigin()) + 100.0)))
            {
                if (Talon.DEBUG && target != null && target.IsValid())
                {
                    local tq = target.GetOrigin()
                    Talon.Util.Log(format("wyv%d: grab dive alarm: ground %+.0f, wyvern %+.0f (from the target's feet), %.0f from the target, %.0f to the line's end",
                        id, ((body.alarmZ != null) ? body.alarmZ : 0.0) - tq.z, body.pos.z - tq.z, Talon.Util.Dist2D(body.pos, tq), runLen - RunProgress()))
                }
                why = "grab dive"; GrabEnd("alarm"); StartRecover(now)
            }
            else if (state == S.SWEEP && grabPhase == "dive") { why = "sweep dive"; StartRecover(now) }
            // (a landing glide meets its own perch top: ground no higher than the spot, wyvern still above it)
            else if ((state == S.PERCH || state == S.WATCH) && perchPhase == "final"
                && !(body.alarmZ != null && body.alarmZ <= perch.pos.z + T.PERCH_ALARM_SLACK && body.pos.z > perch.pos.z))
            { why = "perch final"; AbortPerch(now) }
            if (why != "") Talon.Pacing.Flight("alarm", this, why)        // telemetry
            if (why != "" && Talon.DEBUG)
            {
                local tz = (target != null && target.IsValid()) ? target.GetOrigin().z : body.pos.z
                Talon.Util.Log("wyv" + id + ": terrain ahead - " + why + " broken off" + format(" (alarm ground %+.0f, wyvern %+.0f, from the target's feet; %.0f away)",
                    (body.alarmZ != null) ? body.alarmZ - tz : 0.0, body.pos.z - tz,
                    (target != null && target.IsValid()) ? Talon.Util.Dist2D(body.pos, target.GetOrigin()) : 0.0))
            }
        }

        if (fightable && state != S.RETREAT && RecentDamage() >= RetreatThreshold())
        {
            FormGrudge()                // pack.nut
            Defeated()                  // a guardian driven off is defeated (dragon.nut); a wyvern: nothing
            // grounded: take off first (fast), then retreat; airborne: retreat now
            if ((state == S.PERCH || state == S.WATCH) && body.kinematic) { if (perchPhase != "takeoff") StartTakeoff(true) }
            else Retreat()
        }

        Watchdog(now)
        if (IsActive()) { body.Update(dt, now); CarryTick(); UpdateAudio(now) }
        Talon.PlaceHitbox(hitState, body.model, hitbox)          // where players see it (lag rewind)
        if (Talon.DEBUG && now >= nextDebug) DrawDebug(now)
        return -1
    }

    // ---------- audio ----------

    function SetWings(on)
    {
        if (on)
        {
            if (wingsSnd == null || Time() >= wingsUntil)
            {
                wingsSnd = Talon.Sound.On("wings", body.model, voicePitch)
                wingsUntil = Time() + Talon.Tuning.WINGS_RETRIGGER   // files are ~7 s: retrigger before the end
            }
        }
        else if (wingsSnd != null)
        {
            Talon.Sound.Stop(wingsSnd, body.model, "wings")
            wingsSnd = null
        }
    }

    function UpdateAudio(now)
    {
        local S = Talon.WyvernState
        // wings while flapping in the air (grounded acts handle takeoff/land themselves)
        if (!body.kinematic) SetWings(body.flapping)
        // occasional distant calls while cruising, spaced across all wyverns
        if ((state == S.PATROL || state == S.RECOVER) && now >= nextCall)
        {
            nextCall = now + RandomFloat(Talon.Tuning.CALL_MIN_SECONDS, Talon.Tuning.CALL_MAX_SECONDS)
            if (Talon.Director.MayCall())
                Talon.Sound.On((RandomFloat(0.0, 1.0) < Talon.Tuning.CALL_SCREAM_CHANCE) ? "scream" : "roar", body.model, voicePitch, 0.85)
        }
    }

    function DrawDebug(now)
    {
        nextDebug = now + 0.2
        local p = body.pos
        local tag = ""
        if (orbitUntil > 0.0) tag = (orbitTopZ > 0.0) ? " (soar)" : " (orbit)"
        if (strafePhase != "") tag = " (" + strafePhase + ")"
        if (grabPhase != "") tag = " (" + grabPhase + ")"
        if (airPhase != "") tag = " (" + airPhase + ")"
        if (perchPhase != "") tag = " (" + perchPhase + (actClip != "" && body.kinematic ? ": " + actClip : "") + ")"
        local txt = "wyv" + id + " " + state + tag + "  " + body.curClip
            + "  spd " + body.speed.tointeger() + "  bank " + body.bank.tointeger() + "  pitch " + body.gamma.tointeger()
            + "  dmg " + RecentDamage() + "/" + RetreatThreshold()
            + ((grudgeIdx >= 0) ? "  GRUDGE p" + grudgeIdx + (grudgePass ? " (pass)" : "") : "")
        DebugDrawText(p + Vector(0, 0, 150), txt, false, 0.25)
        if (body.goal != null) DebugDrawLine(p, body.goal, 255, 200, 0, true, 0.25)
        if (now < body.avoidUntil) DebugDrawLine(p, p + Talon.Util.YawVector(body.avoidYaw) * 400.0, 255, 0, 0, true, 0.25)
        if (runA != null && state == Talon.WyvernState.STRAFE)
            DebugDrawLine(Vector(runA.x, runA.y, runZ), Vector(runB.x, runB.y, runZ), 255, 60, 0, true, 0.25)
    }
}
