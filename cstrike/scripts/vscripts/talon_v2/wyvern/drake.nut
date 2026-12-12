// ============================================================
// talon/wyvern/drake.nut - Drake the Dragonkin, the end boss (the one you can kill)
//
// A two-legged dragon-man: a duelist on the ground, a hoverer in the air. Same family rules as the wyverns
// and guardians (roar = fire, immune during attacks, focused fire knocks him out of the air), but he walks
// and strafes like a player, he lands, and he dies.
//
// Map hooks (all optional except the entities):
//   start   logic_relay -> talon_main RunScriptCode "Talon.Drake.Start()"
//   relays  relay_drake_intro (Start: his arrival begins), relay_drake_phase1 (his first impact on the arena),
//           relay_drake_phase2 / relay_drake_phase3 (Trigger at 66% / 33% health), talon_drake_dead (on death)
//   entities drake_model (prop_dynamic, models/talon/drake.mdl), drake_hitbox (func_breakable, parented),
//            drake_laser_l / drake_laser_r (func_brush, effects/laserplane, never solid, start disabled)
//   Talon.Map.arena = { pos (floor centre), radius, laserLen, band }  (talon_prep_map.py: talon_arena marker)
//
// ADDS: phase 2 starts with two wyverns (taken from the pool), phase 3 with one dragon (drake_add_dragon_model /
// _hitbox, a Talon.Dragon guarding the arena). Their health (scaled per human) only counts while they fly over
// the VOID (no ground within DRAKE_ADD_VOID_DEPTH below): over the arena or the cliffs they shrug it off. Killed,
// they fall out of view and are gone for the round. When Drake dies the survivors flee.
// Health: DRAKE_HP_BASE + DRAKE_HP_PER_HUMAN x living humans at Start(), on a game_text bar. Damage comes
// from the hitbox health poll (like the wyverns) and counts unless he is immune (in an attack).
// Phases: 1 (100-66%) the duel on foot; 2 (66-33%) in the air with the brood and the wing laser; a stun
// crashes him to the floor (down = his damage window); 3 (33-0%) enraged on foot, with laser sorties.
//
// THE WING LASER (air dash). Two brushes in a V (point leading, arms swept back DRAKE_LASER_SWEEP deg from
// straight across) cross the whole arena. Its altitude tells the counter: skimming low = a JUMP laser (band
// from the floor to DRAKE_LASER_BAND), flying high = a CROUCH laser (band starting DRAKE_LASER_CROUCH_BOTTOM
// up). Hits are decided by the script, not by touch: each tick, the volume each arm swept since the last
// tick is tested against every living human's real collision box (GetBoundingMins/Maxs: crouched or
// standing that tick, feet where they are) - overlap = death, no overlap = alive. No tunnelling at any
// speed, no touch-timing luck. Humans only.
// ============================================================

::Talon.Drake <- {
    model = null, hitbox = null, lasers = null, hud = null
    present = false       // the map has him
    active = false        // the fight is on
    dead = false
    phase = 1
    hp = 0.0, hpMax = 1.0
    sealMult = 1.0       // health x this: the seals missing from the arena at Start() (core/seals.nut)
    sealsIn = 0          // seals counted in the arena at Start()
    mode = "ground"       // ground | air | fall | down | dead
    pos = null, yaw = 0.0
    floorZ = 0.0
    act = null            // the one-shot clip being played: { name, kind, start, dur, events, onEnd, move, from, immune }
    curClip = ""
    target = null
    nextAttackAt = 0.0
    strafeSide = 1.0, strafeUntil = 0.0
    dmgLog = null         // [time, counting damage]
    immuneLog = null
    dodgeReadyAt = 0.0
    flinchReadyAt = 0.0
    downUntil = 0.0
    hover = null          // air: { angle, height }
    laser = null          // the wing laser in flight (see BeginLaser)
    laserQueue = null     // P3 sortie: laser kinds still to fly, e.g. ["jump", "crouch"]
    sortieAt = 0.0
    sortieFlown = false   // P3: the first sortie has flown (until then, getting up keeps it SORTIE_FIRST away, not EVERY)
    dashReadyAt = 0.0     // the gap-closing dash's cooldown
    lastThink = 0.0
    nextHud = 0.0
    fallVz = 0.0
    fallTarget = null
    breathKey = 0
    adds = null           // the living adds (wyverns / the dragon)
    falling = null        // killed adds falling out of view: [{ w, vz, start, z0 }]
    addDragon = null      // the phase 3 dragon (built at Init when the map has its entities)
}

// ---------- set-up ----------

::Talon.Drake.Init <- function()
{
    present = false
    active = false
    dead = false
    model = Entities.FindByName(null, "drake_model")
    hitbox = Entities.FindByName(null, "drake_hitbox")
    spawnOrigin = (model != null) ? model.GetOrigin() : null          // drake_model's spot in the VMF: the cinematic drop starts there
    hitboxGround = hitbox
    hitboxAir = Entities.FindByName(null, "drake_hitbox_air")        // (the prep since 2026-10-11; null = one box)
    lasers = [Entities.FindByName(null, "drake_laser_l"), Entities.FindByName(null, "drake_laser_r")]
    if (model == null || hitbox == null || !("arena" in Talon.Map))
    {
        if (model != null || ("arena" in Talon.Map)) Talon.Util.Log("Drake: needs drake_model + drake_hitbox and Talon.Map.arena - off")
        return
    }
    present = true
    ApplyScale()
    adds = []
    falling = []
    InitAddDragon()
    hitbox.SetCollisionGroup(1)                       // players pass through, bullets hit
    hitbox.SetHealth(Talon.Tuning.HITBOX_HEALTH)
    if (hitboxAir != null) { hitboxAir.SetCollisionGroup(1); hitboxAir.SetHealth(Talon.Tuning.HITBOX_HEALTH) }
    // until his fight both boxes are parked far below (critic 2026-10-11: they sat invisible at drake_model's spot)
    hitState = {}
    Talon.ParkHitbox(hitState, hitbox)
    if (hitboxAir != null) Talon.ParkHitbox({}, hitboxAir)
    model.SetDrawEnabled(false)
    foreach (l in lasers) if (l != null) EntFireByHandle(l, "Disable", "", 0.0, null, null)
    dmgLog = []
    immuneLog = []
    if (lasers[0] == null || lasers[1] == null) Talon.Util.Log("Drake: no drake_laser_l / _r brushes - the wing laser is off")
    Talon.Util.Log(format("Drake: ready (arena r %.0f at %s) - start with Talon.Drake.Start()", Talon.Map.arena.radius, Talon.Map.arena.pos.tostring()))
    CheckArenaFlat()
}

// The laser's heights are only fair on a flat floor: report any spot in the arena that is not at the floor.
::Talon.Drake.CheckArenaFlat <- function()
{
    local a = Talon.Map.arena
    local bad = 0
    local worst = 0.0
    for (local r = 0.0; r <= a.radius; r += 128.0)
        for (local k = 0; k < ((r == 0.0) ? 1 : 16); k++)
        {
            local p = a.pos + Talon.Util.YawVector(k * 22.5) * r
            local z = Talon.Fire.GroundZ(Vector(p.x, p.y, a.pos.z + 200.0))
            if (fabs(z - a.pos.z) > 2.0) { bad++; if (fabs(z - a.pos.z) > fabs(worst)) worst = z - a.pos.z }
        }
    if (bad > 0) Talon.Util.Log(format("Drake: WARNING arena floor not flat at %d sample(s) (worst %+.0f) - the laser heights assume a flat floor", bad, worst))
}

::Talon.Drake.Start <- function()
{
    local T = Talon.Tuning
    if (!present || active || dead) return
    p2Passes = 0                // (phase 2's ground spells: drake2.nut)
    p2GroundUntil = 0.0
    if ("V2Reset" in Talon.Drake) V2Reset()         // drake2.nut
    retreat = null
    ult = null
    ultDone = false
    ultPending = false
    p3Shot = false                                  // (critic 2026-10-12: it was never reset - no opener from round 2)
    impactAt = 0.0                                  // (phase 1's minimum counts from this round's landing)
    phaseAt = 0.0
    fightAt = 0.0
    clockOn = false
    cracks = []
    crackAt = 0.0
    tailAt = 0.0
    roarStagAt = 0.0
    dive = null
    pitch = 0.0
    EntFire("relay_drake_intro", "Trigger", "", 0.0, null)   // his arrival begins (the mapper's rumble; with or without the cutscene)
    phase1Fired = false
    cineDropped = false
    local a = Talon.Map.arena
    floorZ = a.pos.z
    active = true
    phase = 1
    local n = Talon.Util.HumansAlive().len()
    // the seals carried into the arena weaken him: tuned for all of them, +DRAKE_SEAL_HP_STEP per missing one
    local seals = Talon.Seals.CountInArena()
    local missing = T.SEALS_TOTAL - seals
    if (missing < 0) missing = 0
    sealMult = 1.0 + T.DRAKE_SEAL_HP_STEP * missing
    sealsIn = seals
    hpMax = (T.DRAKE_HP_BASE + T.DRAKE_HP_PER_HUMAN * n) * sealMult
    if (T.DRAKE_V2) hpMax *= T.DRAKE2_HP_SCALE      // v2 spends less time in immune attacks: same fight length (mapper 2026-10-11)
    Talon.Util.Log(format("Drake: %d of %d seals in the arena - health x%.2f (%.0f)", seals, T.SEALS_TOTAL, sealMult, hpMax))
    hp = hpMax
    dmgLog = []
    immuneLog = []
    laser = null
    laserQueue = null
    Talon.Moments.EmbersOn(a.pos)                     // embers through the arena until he falls (moments.nut)
    // arrives from above the arena centre and lands (land_inplace drops its body: the origin starts that high)
    ApplyScale()
    pos = Vector(a.pos.x, a.pos.y, floorZ - Clip("land_inplace").rise * T.DRAKE_CLIP_SCALE + T.DRAKE_ENTRY_HEIGHT)
    yaw = Talon.Util.YawTo(pos, Talon.Util.NearestHuman(pos) != null ? Talon.Util.NearestHuman(pos).GetOrigin() : a.pos + Vector(1, 0, 0))
    mode = "air"
    hover = { angle = 0.0, height = floorZ - Clip("land_inplace").rise * T.DRAKE_CLIP_SCALE }
    act = null
    // the entrance (mapper 2026-10-08): from far out on the arena's open side - a dive in, a low roaring pass over the
    // centre, one circle, then the landing. No clear side: the drop from above the centre (above).
    entrance = null
    local side = T.DRAKE_ENTRY_FLYIN ? OpenSide(Talon.Cine.DrakeFarCam()) : null
    if (side != null)
    {
        entrance = BuildEntrance(side)
        pos = EntryPoint(side)
        yaw = Talon.Util.YawTo(pos, entrance.pts[0])
    }
    Place()
    model.SetDrawEnabled(true)
    SetClip((entrance != null) ? "glide_forward_100" : "fly_idle_1")
    hud = SpawnEntityFromTable("game_text", { targetname = "talon_drake_hp", message = "", x = -1, y = 0.05,
        effect = 0, color = "255 90 40", color2 = "255 90 40", fadein = 0.0, fadeout = 0.3, holdtime = 1.2, channel = 3, spawnflags = 1 })
    Talon.Sound.On("roar", model, T.DRAKE_VOICE_PITCH)
    Talon.Director.SetBeat("quiet")                   // phase 1 is the duel: the brood holds off
    model.ValidateScriptScope()
    model.GetScriptScope().TalonDrakeThink <- function() { return Talon.Drake.Think() }
    AddThinkToEnt(model, "TalonDrakeThink")
    lastThink = Time()
    Talon.Util.Log(format("Drake: the fight starts (%d humans, %.0f health)", n, hpMax))
    // phase 1 opens on foot: descend, land (after the fly-in when there is one: UpdateEntrance)
    if (entrance == null) StartLanding()
    Talon.Cine.PlayDrake()                            // his arrival, filmed (cine.nut; needs the recorded "drake" shots)
}

::Talon.Drake.Clip <- function(name) { return Talon.DrakeClips[name] }
::Talon.Drake.IsLoco <- function(name)
{
    foreach (pre in ["walk", "run_", "sprint", "strafe"]) if (name.find(pre) == 0) return true
    return false
}

// ---------- per tick ----------

::Talon.Drake.errors <- 0
::Talon.Drake.Think <- function()
{
    try { return ThinkInner() }
    catch (e)
    {
        errors++
        if (errors <= 3) Talon.Util.Log("SCRIPT ERROR Drake: " + e)
        try { HideLasers() } catch (e2) {}
        laser = null
        act = null
        return 0.1
    }
}

::Talon.Drake.ThinkInner <- function()
{
    local now = Time()
    local dt = Talon.Util.Clamp(now - lastThink, 0.0, 0.1)
    lastThink = now
    if (!active) return 1.0
    PollDamage(now)
    if (mode == "dead")
    {
        if (act != null) UpdateAct(now, dt)
        else model.SetCycle(0.999)                  // the corpse holds the death clip's last pose
        Place()
        return -1
    }
    if (now >= nextHud) { nextHud = now + 0.5; ShowHud() }
    target = PickTarget()
    if (laser != null) UpdateLaser(now, dt)
    else if (act != null) UpdateAct(now, dt)
    else if (mode == "ground") ThinkGround(now, dt)
    else if (mode == "air") ThinkAir(now, dt)
    else if (mode == "down") ThinkDown(now, dt)
    else if (mode == "fall") ThinkFall(now, dt)
    if (chargeUntil > 0.0) ChargeTick(now)                   // drake2.nut: the charge tramples (its sprint is acts and ticks)
    Place()
    return -1
}

::Talon.Drake.Place <- function()
{
    model.SetAbsOrigin(pos)
    model.SetAbsAngles(QAngle(pitch, yaw, 0))                    // (pitch: nose down in the dive bomb)
    // his animation advanced from here every tick (mapper 2026-10-11: none of his loops looped - the prop's own animation
    // think can stop after a clip ends). StudioFrameAdvance wraps a looping clip; a second call in the same tick is a no-op.
    if ("StudioFrameAdvance" in model) model.StudioFrameAdvance()
    // in the air his box is twice the size (mapper 2026-10-11: a small target at that distance): the two boxes swap -
    // `hitbox` is always the active one (traces ignore it), the other is parked far below the map
    if (hitboxAir != null && hitboxGround != null)
    {
        local want = (mode == "air" || mode == "fall" || laser != null || (mode == "retreat" && retreat != null && retreat.phase == "fly")) ? hitboxAir : hitboxGround
        if (want != hitbox && want.IsValid())
        {
            if (hitbox != null && hitbox.IsValid())
            {
                EntFireByHandle(hitbox, "ClearParent", "", 0.0, null, null)
                hitbox.SetAbsOrigin(Vector(pos.x, pos.y, -15000.0))
            }
            hitbox = want
            hitState = {}
        }
    }
    Talon.PlaceHitbox(hitState, model, hitbox)                     // where players see him (lag rewind)
    LaserFinish()
}
::Talon.Drake.hitState <- {}
::Talon.Drake.hitboxGround <- null
::Talon.Drake.hitboxAir <- null

// his size (mapper 2026-10-11: "a bit too large" -> 75%); his clip travel scales with it (DRAKE_CLIP_SCALE)
::Talon.Drake.ApplyScale <- function()
{
    if (model != null && model.IsValid() && ("SetModelScale" in model)) model.SetModelScale(Talon.Tuning.DRAKE_MODEL_SCALE, 0.0)
}

::Talon.Drake.SetClip <- function(name)
{
    if (name == curClip) return
    local seq = model.LookupSequence(name)
    if (seq < 0) { Talon.Util.Log("Drake: missing sequence '" + name + "'"); return }
    // one locomotion loop to another keeps the stride's phase (ground overhaul 2026-10-12: every strafe-direction change
    // restarted the clip - the feet stuttered)
    local keep = (curClip != "" && (curClip in Talon.DrakeClips) && Clip(curClip).loop && IsLoco(curClip)
        && Clip(name).loop && IsLoco(name) && ("GetCycle" in model)) ? model.GetCycle() : 0.0
    model.ResetSequence(seq)
    model.SetCycle(keep)
    curClip = name
    // his locomotion loops play DRAKE_GROUND_SPEED faster - their travel is scaled the same (mapper 2026-10-11: +25%)
    if ("SetPlaybackRate" in model)
        model.SetPlaybackRate((Clip(name).loop && Talon.Drake.IsLoco(name)) ? Talon.Tuning.DRAKE_GROUND_SPEED : 1.0)
}

// A one-shot clip with events at clip fractions: events = [[fraction, function], ...]; move = world vector
// covered linearly over the clip (root travel handed back); immune = damage counts toward nothing.
::Talon.Drake.PlayAct <- function(name, kind, events = null, onEnd = null, move = null, immune = false)
{
    if (Talon.Tuning.DRAKE_V2) StatAct(name, kind)    // drake2.nut: an attack cut by a reaction is counted
    if (kind != "breath") BreathFx(false)           // any other act (a dodge, a stun) cuts the flame
    local c = Clip(name)
    curClip = ""
    SetClip(name)
    act = { name = name, kind = kind, start = Time(), dur = c.dur, events = (events != null) ? events : [], fired = 0,
            onEnd = onEnd, move = move, immune = immune }
}

::Talon.Drake.UpdateAct <- function(now, dt)
{
    local a = act
    local f = (now - a.start) / a.dur
    if (phase == 3 && mode == "ground" && Talon.Tuning.DRAKE_V2) p3Ground += dt      // (the phase 3 duel clock runs in his acts too)
    if (a.move != null && dt > 0.0)
    {
        local step = a.move * (dt / a.dur)
        if (mode == "ground" || mode == "down") step = Vector(step.x, step.y, 0.0)
        local next = pos + step
        if (mode == "ground" && !InArena(next, Talon.Tuning.DRAKE_ARENA_PAD)) next = pos      // never walks out of the arena
        pos = next
    }
    // a ground clip's vertical drift (mapper 2026-10-11: "floating above ground or embedded"): the dodges and the dash are
    // leaps that end off the floor (ground_dodge_left's pelvis +73, ground_dodge_right's -78), the deaths sink - his origin
    // moves against the clip's rise over its length, so he ends on the floor (take-off / landings correct for it themselves)
    if ((mode == "ground" || mode == "down" || mode == "dead") && a.kind != "takeoff" && a.kind != "land" && a.kind != "crashland" && a.kind != "diveland" && a.kind != "buffet")
    {
        local rise = Clip(a.name).rise
        if (fabs(rise) >= 3.0) pos = Vector(pos.x, pos.y, floorZ - rise * Talon.Tuning.DRAKE_CLIP_SCALE * Talon.Util.Clamp(f, 0.0, 1.0))
    }
    if ("turnRate" in a) yaw += a.turnRate * dt                   // a turn clip (drake2.nut)
    if (("faceYaw" in a) && f < a.faceUntil)                      // turning to a set yaw in the wind-up (drake2.nut crowd attacks)
    {
        local e = Talon.Util.AngleDiff(yaw, a.faceYaw)
        local st = Talon.Tuning.DRAKE_TURN_RATE * dt
        yaw += (fabs(e) <= st) ? e : ((e > 0.0) ? st : -st)
    }
    if (("fwdSpeed" in a) && dt > 0.0 && !(target != null && target.IsValid() && Talon.Util.Dist2D(target.GetOrigin(), pos) < Talon.Tuning.DRAKE_MELEE_RANGE))
    {
        // advancing along his facing as he turns (the running breath, drake2.nut); never out of the arena, never onto them
        local nx = pos + Talon.Util.YawVector(yaw) * (a.fwdSpeed * dt)
        if (InArena(nx, Talon.Tuning.DRAKE_ARENA_PAD)) pos = Vector(nx.x, nx.y, floorZ)
    }
    if (("track" in a) && f < a.track && target != null && target.IsValid())     // a swing tracks its target to the strike
        FaceTowards(target.GetOrigin(), Talon.Tuning.DRAKE2_TRACK_RATE, dt)
    while (a.fired < a.events.len() && f >= a.events[a.fired][0])
    {
        local fn = a.events[a.fired][1]
        a.fired++
        fn()
        if (act != a) return                      // the event started something else
    }
    if (f >= 1.0)
    {
        act = null
        if (mode == "ground" || mode == "down") pos = Vector(pos.x, pos.y, floorZ)     // (back on the floor for the next clip)
        if (a.onEnd != null) a.onEnd()
    }
}

::Talon.Drake.Immune <- function() { return (act != null && act.immune) || laser != null || entrance != null || (drop != null && dropHoldUntil > Time()) || ult != null }   // (+ the cinematic hang: no knock-down)

::Talon.Drake.InArena <- function(p, pad = 0.0) { return ArenaDist(p) >= pad }

// Drake's fight keeps the wild wyverns away (mapper 2026-10-12): while it is on, p in his arena or within
// DRAKE_WILD_MARGIN of its edge (at about the arena's height) belongs to him - no wild attacks there, no patrol points
::Talon.Drake.FightNear <- function(p)
{
    if (!present || !active || dead || !("arena" in Talon.Map)) return false
    if (fabs(p.z - Talon.Map.arena.pos.z) > Talon.Tuning.DRAKE_WILD_HEIGHT) return false
    return ArenaDist(p) > -Talon.Tuning.DRAKE_WILD_MARGIN
}

// How far p is inside the arena's edge (2D; - = outside). With arena.mask (drake_arena_bounds, any shape - mapper
// 2026-10-11; pipeline/talon_arena_mask.py): the signed distance grid, bilinear in its cell centres, -10000 beyond it;
// without: the circle (pos, radius).
::Talon.Drake.ArenaDist <- function(p)
{
    local a = Talon.Map.arena
    if (!("mask" in a)) return a.radius - Talon.Util.Dist2D(p, a.pos)
    local m = a.mask
    if (!("arr" in m))
    {
        m.arr <- []
        foreach (s in split(m.d, " ")) m.arr.append(s.tointeger())
    }
    local fx = (p.x - m.x0) / m.cell - 0.5, fy = (p.y - m.y0) / m.cell - 0.5
    local ix = floor(fx).tointeger(), iy = floor(fy).tointeger()
    if (ix < 0 || iy < 0 || ix >= m.nx - 1 || iy >= m.ny - 1) return -10000.0
    local tx = fx - ix, ty = fy - iy
    local A = m.arr, n = m.nx
    local v00 = A[iy * n + ix], v10 = A[iy * n + ix + 1], v01 = A[(iy + 1) * n + ix], v11 = A[(iy + 1) * n + ix + 1]
    return (v00 * (1.0 - tx) + v10 * tx) * (1.0 - ty) + (v01 * (1.0 - tx) + v11 * tx) * ty
}

// p if it is at least `keep` inside the edge, else the first point that is, on the way from p to the marker (the
// arena's centre, always inside); 2D (z 0)
::Talon.Drake.InwardSpot <- function(p, keep)
{
    local c = Talon.Map.arena.pos
    if (ArenaDist(p) >= keep) return Vector(p.x, p.y, 0.0)
    local d = Vector(c.x - p.x, c.y - p.y, 0.0)
    local L = d.Length()
    if (L < 1.0) return Vector(c.x, c.y, 0.0)
    for (local s = 32.0; s < L; s += 32.0)
    {
        local q = p + d * (s / L)
        if (ArenaDist(q) >= keep) return Vector(q.x, q.y, 0.0)
    }
    return Vector(c.x, c.y, 0.0)
}

// his target: v2 a sticky focus (drake2.nut PickTarget2); v1 the nearest living human in (or near) the arena
::Talon.Drake.PickTarget <- function() { return Talon.Tuning.DRAKE_V2 ? PickTarget2() : PickTargetNearest() }
::Talon.Drake.PickTargetNearest <- function()
{
    local best = null
    local bestD = 1.0e9
    foreach (h in Talon.Util.HumansAlive())
    {
        local o = h.GetOrigin()
        if (!InArena(o, -Talon.Tuning.DRAKE_HUNT_MARGIN)) continue
        local d = Talon.Util.Dist2D(o, pos)
        if (d < bestD) { bestD = d; best = h }
    }
    return best
}

::Talon.Drake.FaceTowards <- function(p, rate, dt)
{
    local want = Talon.Util.YawTo(pos, p)
    local d = Talon.Util.AngleDiff(yaw, want)
    local step = rate * dt
    yaw += (fabs(d) <= step) ? d : ((d > 0.0) ? step : -step)
    return fabs(d)
}

// ---------- damage, health, phases ----------

::Talon.Drake.PollDamage <- function(now)
{
    local T = Talon.Tuning
    local full = T.HITBOX_HEALTH
    local got = full - hitbox.GetHealth()
    local other = (hitbox == hitboxAir) ? hitboxGround : hitboxAir
    if (other != null && other.IsValid() && other.GetHealth() < full) { got += full - other.GetHealth(); other.SetHealth(full) }
    if (got <= 0) return
    hitbox.SetHealth(full)
    if (dead || !active) return
    if (Immune())
    {
        immuneLog.append([now, got])
        while (immuneLog.len() > 0 && now - immuneLog[0][0] > 1.0) immuneLog.remove(0)
        local b = 0
        foreach (e in immuneLog) b += e[1]
        if (b >= T.DRAKE_DODGE_BURST && now >= dodgeReadyAt && !T.DRAKE_V2) TryDodge(now, b)    // (v2: never out of his own attack...
        if (b >= T.DRAKE_DODGE_BURST && T.DRAKE_V2 && mode == "ground" && laser == null) dodgeOwed = now      // ...but right after it)
        // (mapper 2026-10-11: no immunity - hits in his attacks and his arrival count ATTACK_DAMAGE_SHARE)
        if (T.ATTACK_DAMAGE_SHARE > 0.0 && ult == null)        // (the ultimate: nothing counts at all - mapper 2026-10-12)
        {
            hp -= got * T.ATTACK_DAMAGE_SHARE * ((mode == "down") ? T.DRAKE_DOWN_DAMAGE_SCALE : ((mode == "air") ? T.DRAKE_AIR_DAMAGE_SCALE : 1.0))
            UltGuard()
            if (hp <= 0.0) { Die(); return }
            local pa = (hp / hpMax <= T.DRAKE_PHASE3_AT) ? 3 : ((hp / hpMax <= T.DRAKE_PHASE2_AT) ? 2 : 1)
            if (pa > phase) SetPhase(pa)
        }
        return
    }
    // health: more while down (his window), less in the air (hard to hurt up there); reactions use the raw fire
    local amount = got * ((mode == "down") ? T.DRAKE_DOWN_DAMAGE_SCALE : ((mode == "air") ? T.DRAKE_AIR_DAMAGE_SCALE : 1.0))
    hp -= amount
    dmgLog.append([now, got])
    while (dmgLog.len() > 0 && now - dmgLog[0][0] > 3.0) dmgLog.remove(0)
    UltGuard()
    if (hp <= 0.0) { Die(); return }
    local p = (hp / hpMax <= T.DRAKE_PHASE3_AT) ? 3 : ((hp / hpMax <= T.DRAKE_PHASE2_AT) ? 2 : 1)
    if (p > phase) SetPhase(p)
    // reactions: knocked out of the air (stun), or a flinch on the ground
    local b3 = 0
    local b1 = 0
    foreach (e in dmgLog) { b3 += e[1]; if (now - e[0] <= 1.0) b1 += e[1] }
    // (v2: his air volleys / flinches / side-steps fill ~40% of the hover - focused fire still knocks him down in them)
    local crashable = act == null || (T.DRAKE_V2 && laser == null && (act.kind == "volley" || act.kind == "rain" || act.kind == "airhit" || act.kind == "airdodge"))
    // (the knock-down takes the same focused fire as before v2's health scale: x1.35 health must not raise it)
    if (mode == "air" && crashable && b3 >= T.DRAKE_STUN_SHARE * hpMax / (T.DRAKE_V2 ? T.DRAKE2_HP_SCALE : 1.0)) { Crash(b3); return }
    if (T.DRAKE_V2 && mode == "air" && act == null && laser == null && !descent && dive == null && b1 >= T.DRAKE2_AIR_REACT_BURST && now >= reactAt) { AirReact2(now, b1); return }
    if (T.DRAKE_V2 && mode == "ground" && act == null && sprint == null && b1 >= T.DRAKE_FLINCH_BURST && now >= flinchReadyAt) { GroundReact2(now, b1); return }
    if (mode == "ground" && act == null && b1 >= T.DRAKE_FLINCH_BURST && now >= flinchReadyAt)
    {
        flinchReadyAt = now + T.DRAKE_FLINCH_COOLDOWN
        local hits = ["ground_hit_front", "ground_hit_left", "ground_hit_right", "ground_hit_back"]
        PlayAct(hits[RandomInt(0, 3)], "flinch")
        Talon.Sound.On("pain", model, T.DRAKE_VOICE_PITCH)
    }
}

::Talon.Drake.SetPhase <- function(p)
{
    phase = p
    phaseAt = Time()
    Talon.Util.Log(format("Drake: phase %d (%.0f%%)", p, 100.0 * hp / hpMax))
    EntFire("relay_drake_phase" + p, "Trigger", "", 0.0, null)     // the mapper's music / map logic
    if (p >= 3) { dive = null; pitch = 0.0; laserQueue = null }     // (critic 2026-10-12: no stale dive bomb, no queued wing laser before the laser shot)
    if (p >= 3) Talon.Effects.Attach("drake_enraged", Talon.Tuning.FX_DRAKE_ENRAGED, model)      // enraged: embers, heat, smoke
    Talon.Sound.On("roar", model, Talon.Tuning.DRAKE_VOICE_PITCH)
    Talon.Moments.LedgeDust(Vector(pos.x, pos.y, floorZ))      // his roar shakes the arena's edges
    if (p == 2) { Talon.Director.SetBeat("peak"); SummonAdds("wyverns") }     // the brood joins him; two wyverns answer his call
    if (p == 3) SummonAdds("dragon")
    if (p == 3) { p3Ground = 0.0; p3Flew = false }             // drake2.nut: the duel before the first sortie
    if (p == 3) { Talon.Director.SetBeat("auto"); sortieFlown = false; sortieAt = Time() + Talon.Tuning.DRAKE_SORTIE_FIRST }
}

::Talon.Drake.ShowHud <- function()
{
    if (hud == null || !hud.IsValid()) return
    local n = 24
    local fill = (hp / hpMax * n + 0.999).tointeger()
    if (fill < 0) fill = 0
    local bar = ""
    for (local i = 0; i < n; i++) bar += (i < fill) ? "|" : "."
    local addTxt = ""
    foreach (w in adds) addTxt += format("\n%s %d%%", w.isDragon ? "DRAGON" : "WYVERN", (100.0 * w.addHp / w.addHpMax + 0.5).tointeger())
    hud.__KeyValueFromString("message", format("DRAKE THE DRAGONKIN - seals %d/%d\n[%s] %d%%%s", sealsIn, Talon.Tuning.SEALS_TOTAL,
        bar, (100.0 * hp / hpMax + 0.5).tointeger(), addTxt))
    EntFireByHandle(hud, "Display", "", 0.0, null, null)
}

::Talon.Drake.TryDodge <- function(now, b)
{
    local T = Talon.Tuning
    // only in a wind-up (the first third of a strike) - a committed strike or the laser just takes it
    if (act == null || laser != null || (now - act.start) / act.dur > 0.33) return
    if (act.kind != "claw" && act.kind != "bite" && act.kind != "fireball") return
    dodgeReadyAt = now + T.DRAKE_DODGE_COOLDOWN
    immuneLog.clear()
    local opts = (mode == "air") ? ["fly_dodge_left", "fly_dodge_right", "fly_dodge_back"] : ["ground_dodge_left", "ground_dodge_right", "ground_dodge_back"]
    local nm = opts[RandomInt(0, 2)]
    PlayAct(nm, "dodge", null, null, ClipMove(nm), true)
    Talon.Util.Log(format("Drake: dodges (%s, immune burst %d)", nm, b))
}

// a clip's removed root travel as a world move (clip space: +x forward, +y left)
::Talon.Drake.ClipMove <- function(name)
{
    local c = Clip(name)
    local f = Talon.Util.YawVector(yaw)
    local l = Talon.Util.YawVector(yaw + 90.0)
    return f * (c.dx * Talon.Tuning.DRAKE_CLIP_SCALE) + l * (c.dy * Talon.Tuning.DRAKE_CLIP_SCALE)
}

// ---------- phase 1 / 3: on foot ----------

::Talon.Drake.ThinkGround <- function(now, dt)
{
    local T = Talon.Tuning
    if (T.DRAKE_V2) { ThinkGround2(now, dt); return }         // drake2.nut
    pos = Vector(pos.x, pos.y, floorZ)
    // phase changes that move him into the air
    if (phase == 2) { TakeOff(); return }
    if (phase == 3 && now >= sortieAt) { laserQueue = ["jump", "crouch"]; if (RandomInt(0, 1) == 0) laserQueue.reverse(); TakeOff(); return }
    if (target == null) { SetClip("idle_01_improved"); return }
    local o = target.GetOrigin()
    local d = Talon.Util.Dist2D(o, pos)
    local off = FaceTowards(o, T.DRAKE_TURN_RATE, dt)
    local enraged = phase == 3
    local cool = enraged ? T.DRAKE_ENRAGED_COOLDOWN_SCALE : 1.0
    // the dash is his gap-closer: a target well out of reach and he is facing it - dash in rather than jog
    // (running in to close made the attack-window dash nearly never happen: 0 in two 600 s fights, 2026-10-07)
    if (d >= T.DRAKE_DASH_MIN * T.DRAKE_DASH_GAP_SCALE && now >= dashReadyAt && off < 25.0 && Dash(d))
    {
        dashReadyAt = now + T.DRAKE_DASH_COOLDOWN
        nextAttackAt = now + 0.3          // then the melee
        return
    }
    if (now >= nextAttackAt && off < 25.0)
    {
        // one decision per attack window (a failed roll waits, it does not re-roll every tick)
        local next = now + RandomFloat(T.DRAKE_ATTACK_COOLDOWN_MIN, T.DRAKE_ATTACK_COOLDOWN_MAX) * cool
        local r = RandomFloat(0.0, 1.0)
        if (d < T.DRAKE_MELEE_RANGE) { if (r < 0.6) ClawCombo(); else Bite(); nextAttackAt = next; return }
        if (d >= T.DRAKE_DASH_MIN && r < 0.5 && Dash(d)) { nextAttackAt = now + 0.3; return }       // then the melee
        if (d < BreathRange() && r < T.DRAKE_BREATH_CHANCE) { Breath(); nextAttackAt = next; return }
        if (T.DRAKE_FIREBALL_PARTICLE != "" && r > 1.0 - T.DRAKE_FIREBALL_CHANCE) { Fireball(); nextAttackAt = next; return }
        nextAttackAt = now + T.DRAKE_RETHINK      // nothing this time: close in (melee next)
    }
    // footwork: close in, keep a duel distance and circle-strafe, back off when crowded
    local fwd = Talon.Util.YawVector(yaw)
    local side = Talon.Util.YawVector(yaw + 90.0 * strafeSide)
    if (now >= strafeUntil) { strafeSide = -strafeSide; strafeUntil = now + RandomFloat(1.5, 3.5) }
    local v = null
    local run = enraged
    local closing = now >= nextAttackAt - T.DRAKE_RETHINK      // his next attack is due: go for melee range
    // closing in for a due attack: RUN (walking 136 u/s, he could never catch a player moving at ~250)
    if (d > T.DRAKE_DUEL_FAR || (closing && d > T.DRAKE_MELEE_RANGE * 0.8)) { v = fwd; run = run || closing || d > T.DRAKE_DUEL_FAR * 2.0 }
    else if (d < T.DRAKE_DUEL_NEAR) v = fwd * -1.0 + side * 0.5
    else v = side + fwd * 0.3
    local spd = (run ? Clip("strafe_run_n").spd : Clip("strafe_walk_n").spd) * Talon.Tuning.DRAKE_CLIP_SCALE * Talon.Tuning.DRAKE_GROUND_SPEED
    local l = v.Length()
    v = v * (spd / ((l > 0.01) ? l : 1.0))                 // (spd is scaled already - critic 2026-10-11: x0.75 twice = a moonwalk)
    local next = pos + v * dt
    if (!InArena(next, T.DRAKE_ARENA_PAD)) { v = (Talon.Map.arena.pos - pos); v = Vector(v.x, v.y, 0.0); v = v * (spd / v.Length()); next = pos + v * dt }
    pos = Vector(next.x, next.y, floorZ)
    SetClip(StrafeClip(v, run))
}

// 8-way strafe clip for velocity v relative to his facing
::Talon.Drake.StrafeClip <- function(v, run)
{
    local rel = Talon.Util.AngleDiff(yaw, atan2(v.y, v.x) * 57.29578)     // + = to his left
    local dirs = ["n", "nw", "w", "sw", "s", "se", "e", "ne"]
    local i = (((rel + 360.0 + 22.5) % 360.0) / 45.0).tointeger() % 8
    // (hysteresis - ground overhaul 2026-10-12: the clip flipped between two sectors every tick at a boundary)
    foreach (j, dn in dirs)
        if (curClip == (run ? "strafe_run_" : "strafe_walk_") + dn && fabs(Talon.Util.AngleDiff(j * 45.0, rel)) <= 22.5 + 15.0) { i = j; break }
    local nm = (run ? "strafe_run_" : "strafe_walk_") + dirs[i]
    return (nm in Talon.DrakeClips) ? nm : (run ? "strafe_run_n" : "strafe_walk_n")
}

// humans in a cone in front of him, with line of sight from his chest
::Talon.Drake.StrikeCone <- function(range, halfAngle, dmg, what)
{
    local hit = 0
    local eye = pos + Vector(0, 0, 110)
    foreach (h in Talon.Util.HumansAlive())
    {
        local o = h.GetOrigin()
        if (Talon.Util.Dist2D(o, pos) > range || fabs(o.z - pos.z) > 120.0) continue
        if (fabs(Talon.Util.AngleDiff(yaw, Talon.Util.YawTo(pos, o))) > halfAngle) continue
        if (Talon.Util.Trace(eye, o + Vector(0, 0, 40), hitbox) < 1.0) continue
        h.TakeDamage(dmg * Enraged(), 128, model)       // 128 = DMG_CLUB (phase 3: x DRAKE_ENRAGED_DAMAGE)
        hit++
    }
    if (hit > 0) Talon.Util.Log(format("Drake: %s hits %d", what, hit))
}

::Talon.Drake.ClawCombo <- function()
{
    local T = Talon.Tuning
    Talon.Util.Log("Drake: claw combo")
    PlayAct("attack_left_claw", "claw", [[T.DRAKE_CLAW_HIT_AT, function() { Talon.Drake.StrikeCone(T.DRAKE_MELEE_REACH, 55.0, T.DRAKE_CLAW_DAMAGE, "left claw") }]],
        function() {
            local D = Talon.Drake
            if (D.target != null) D.yaw = Talon.Util.YawTo(D.pos, D.target.GetOrigin())
            D.PlayAct("attack_right_claw", "claw", [[T.DRAKE_CLAW_HIT_AT, function() { Talon.Drake.StrikeCone(T.DRAKE_MELEE_REACH, 55.0, T.DRAKE_CLAW_DAMAGE, "right claw") }]],
                function() {
                    local D2 = Talon.Drake
                    if (D2.target != null) D2.yaw = Talon.Util.YawTo(D2.pos, D2.target.GetOrigin())
                    D2.PlayAct("attack_claws", "claw", [[T.DRAKE_CLAW_HIT_AT, function() { Talon.Drake.StrikeCone(T.DRAKE_MELEE_REACH + 20.0, 70.0, T.DRAKE_CLAW_FINISH_DAMAGE, "claw finisher") }]], null, null, true)
                }, null, true)
        }, null, true)
}

::Talon.Drake.Bite <- function()
{
    local T = Talon.Tuning
    Talon.Util.Log("Drake: bite")
    PlayAct("attack_bite_front", "bite", [[T.DRAKE_BITE_HIT_AT, function() { Talon.Drake.StrikeCone(T.DRAKE_MELEE_REACH, 35.0, T.DRAKE_BITE_DAMAGE, "bite") }]], null, null, true)
}

// a gap closer straight at the target: the clip's travel, shortened to stop short of the target (not under
// half the clip's own travel), if it stays in the arena
::Talon.Drake.Dash <- function(d)
{
    local full = ClipMove("ground_dash")
    local want = d - Talon.Tuning.DRAKE_MELEE_RANGE * 0.7
    local k = Talon.Util.Clamp(want / full.Length(), 0.5, 1.0)
    local m = full * k
    if (!InArena(pos + m, Talon.Tuning.DRAKE_ARENA_PAD)) return false
    Talon.Util.Log("Drake: ground dash")
    PlayAct("ground_dash", "dash", null, null, m, true)
    return true
}

// standing fire breath that sweeps across in front of him; burns from the mouth, leaves fire patches
::Talon.Drake.Breath <- function()
{
    local T = Talon.Tuning
    breathKey++
    local key = "drake:" + breathKey
    local y0 = yaw - T.DRAKE_BREATH_SWEEP * 0.5
    Talon.Util.Log("Drake: fire breath sweep")
    Talon.Sound.On("roar", model, T.DRAKE_VOICE_PITCH)
    local events = [[T.DRAKE_BREATH_FROM, function() { Talon.Drake.BreathFx(true) }]]      // the flame on his mouth
    local n = 24
    for (local i = 0; i <= n; i++)
    {
        local fr = T.DRAKE_BREATH_FROM + (T.DRAKE_BREATH_TO - T.DRAKE_BREATH_FROM) * i / n
        local ya = y0 + T.DRAKE_BREATH_SWEEP * i / n
        events.append([fr, function() { Talon.Drake.BreathTick(ya, key) }.bindenv({ ya = ya, key = key })])
    }
    events.append([T.DRAKE_BREATH_TO, function() { Talon.Drake.BreathFx(false) }])
    if (phase >= 3 && T.FEATURE_DRAKE_BURN)  // phase 3: three strips of burning ground across the sweep (mapper 2026-10-12)
    {
        local bk = "drakeburn:" + breathKey
        foreach (fr in [0.0, 0.5, 1.0])
        {
            local sy = y0 + T.DRAKE_BREATH_SWEEP * fr          // (a local: the closure captures it - a bindenv table is held weakly)
            events.append([T.DRAKE_BREATH_FROM + (T.DRAKE_BREATH_TO - T.DRAKE_BREATH_FROM) * fr, function() { Talon.Drake.BurnStrip(sy, bk) }])
        }
        SortEvents(events)
    }
    PlayAct("firebreath_grounded", "breath", events, function() { Talon.Drake.BreathFx(false) }, null, true)
}

// act events in clip order (UpdateAct fires them in array order)
::Talon.Drake.SortEvents <- function(events)
{
    events.sort(function(a, b) { return (a[0] > b[0]) ? 1 : ((a[0] < b[0]) ? -1 : 0) })
}

// Phase 3: a strip of burning ground from in front of him to his breath's reach along yaw ya (fire patches,
// DRAKE_P3_BURN_LIFE; one breath's strips share key: at most DRAKE_P3_BURN_CAP from a player)
::Talon.Drake.BurnStrip <- function(ya, key)
{
    local T = Talon.Tuning
    local f = Talon.Util.YawVector(ya)
    for (local d = 140.0; d <= BreathRange(); d += T.PATCH_SPACING)
    {
        local g = pos + f * d
        if (!InArena(g, -50.0)) break
        Talon.Fire.SpawnPatch(Vector(g.x, g.y, Talon.Fire.GroundZ(g)), T.DRAKE_P3_BURN_LIFE, key, T.DRAKE_P3_BURN_CAP)
    }
}

// His breath particle (talon_drake_breath) on the mouth attachment; his breath cone is as long as it (particle_reach).
::Talon.Drake.breathFx <- null
::Talon.Drake.BreathFx <- function(on)
{
    local name = Talon.Tuning.DRAKE_BREATH_PARTICLE
    if (name == "") return
    if (!on) { if (breathFx != null && breathFx.IsValid()) EntFireByHandle(breathFx, "Stop", "", 0.0, null, null); return }
    if (breathFx == null || !breathFx.IsValid()) breathFx = Talon.Util.MouthParticle(model, name)
    if (breathFx != null) EntFireByHandle(breathFx, "Start", "", 0.0, null, null)
}
::Talon.Drake.BreathRange <- function()
{
    local name = Talon.Tuning.DRAKE_BREATH_PARTICLE
    if (name != "" && ("TalonParticleReach" in getroottable()) && (name in ::TalonParticleReach)) return ::TalonParticleReach[name].reach
    return Talon.Tuning.DRAKE_BREATH_FALLBACK
}

::Talon.Drake.BreathTick <- function(ya, key)
{
    local T = Talon.Tuning
    yaw = ya
    local i = model.LookupAttachment("mouth")
    local mouth = (i > 0) ? model.GetAttachmentOrigin(i) : pos + Talon.Util.YawVector(yaw) * 60.0 + Vector(0, 0, 150)
    local cap = T.BREATH_DAMAGE_CAP * T.DRAKE_BREATH_DAMAGE_SCALE
    foreach (h in Talon.Util.HumansAlive())
    {
        local o = h.GetOrigin()
        local d = Talon.Util.Dist2D(o, pos)
        if (d > BreathRange() || fabs(o.z - pos.z) > 160.0) continue
        if (fabs(Talon.Util.AngleDiff(yaw, Talon.Util.YawTo(pos, o))) > T.DRAKE_BREATH_HALF_ANGLE) continue
        // ignore his own hitbox: the mouth bone sits inside it, and a trace starting in solid reads 0 (critic r3 H2)
        if (Talon.Util.Trace(mouth, o + Vector(0, 0, 40), hitbox) < 1.0) continue
        local dmg = Talon.Fire.Charge(key, h, T.DRAKE_BREATH_TICK_DAMAGE * Enraged(), cap * Enraged())
        if (dmg > 0.0) { h.TakeDamage(dmg, 8, model); Talon.Fire.Ignite(h) }
    }
    if ((breathKey + (ya * 10.0).tointeger()) % 3 == 0)
    {
        local g = pos + Talon.Util.YawVector(yaw) * RandomFloat(160.0, BreathRange())
        Talon.Fire.SpawnPatch(Vector(g.x, g.y, Talon.Fire.GroundZ(g)), T.PATCH_LIFE, key, cap)
    }
}

// a thrown fireball - needs its particle (DRAKE_FIREBALL_PARTICLE): it is never chosen without one
::Talon.Drake.Fireball <- function()
{
    local T = Talon.Tuning
    local t = target
    if (t == null) return
    Talon.Util.Log("Drake: fireball")
    PlayAct("attack_ground_fireball", "fireball", [[T.DRAKE_FIREBALL_RELEASE_AT, function() { Talon.Drake.LaunchFireball(t) }.bindenv({ t = t })]], null, null, true)
}

::Talon.Drake.fireballs <- []
::Talon.Drake.LaunchFireball <- function(t, spread = true)
{
    local T = Talon.Tuning
    if (t == null || !t.IsValid()) return
    local i = model.LookupAttachment("hand_r")
    local from = (i > 0) ? model.GetAttachmentOrigin(i) : pos + Vector(0, 0, 120)
    local to = t.GetOrigin() + Vector(0, 0, 32)
    local dir = to - from
    local len = dir.Length()
    dir = dir * (1.0 / ((len > 1.0) ? len : 1.0))
    local dirs = [dir]
    if (phase >= 3 && spread)                           // enraged: a volley of three (mapper 2026-10-12; not in the barrage)
        foreach (sg in [-1.0, 1.0])
        {
            local r = sg * T.DRAKE_P3_VOLLEY_SPREAD * 0.0174533
            dirs.append(Vector(dir.x * cos(r) - dir.y * sin(r), dir.x * sin(r) + dir.y * cos(r), dir.z))
        }
    foreach (dv in dirs)
    {
        local fx = SpawnEntityFromTable("info_particle_system", { origin = from, effect_name = T.DRAKE_FIREBALL_PARTICLE, start_active = 1 })
        fireballs.append({ p = from, dir = dv, ent = fx, until = Time() + 4.0, key = "drakefb:" + (breathKey++) })
    }
}

// ---------- the dive bomb (phase 2, mapper 2026-10-12) ----------
// He climbs to a perch DRAKE2_DIVE_BACK back from his target and DRAKE2_DIVE_HEIGHT up, folds his wings (air_dash_start,
// a roar) following them DRAKE2_DIVE_AIM s, holds the spot DRAKE2_DIVE_LOCK s, then dives onto it nose down
// (air_dash_loop): a quake, the dust, humans close by hurt and thrown out; fall_land_hard and DRAKE2_DIVE_RECOVER s on the
// floor (his damage window), then he takes off again.
::Talon.Drake.dive <- null
::Talon.Drake.diveAt <- 0.0
::Talon.Drake.diveRecoverUntil <- 0.0
::Talon.Drake.pitch <- 0.0
::Talon.Drake.StartDive <- function()
{
    local T = Talon.Tuning
    if (target == null || !target.IsValid() || !InArena(target.GetOrigin(), 0.0)) return false
    local s = InwardSpot(target.GetOrigin(), T.DRAKE_ARENA_PAD + 60.0)
    dive = { phase = "climb", start = Time(), spot = Vector(s.x, s.y, floorZ) }
    diveAt = Time() + T.DRAKE2_DIVE_COOLDOWN
    Did("dive")
    Talon.Util.Log(format("Drake: dive bomb at player %d", target.entindex()))
    return true
}

// where he dives from: back from the spot towards where he is now, DRAKE2_DIVE_HEIGHT up
::Talon.Drake.DivePerch <- function(spot)
{
    local T = Talon.Tuning
    local away = Vector(pos.x - spot.x, pos.y - spot.y, 0.0)
    local l = away.Length()
    away = (l > 1.0) ? away * (1.0 / l) : Talon.Util.YawVector(yaw + 180.0)
    return Vector(spot.x + away.x * T.DRAKE2_DIVE_BACK, spot.y + away.y * T.DRAKE2_DIVE_BACK, floorZ + T.DRAKE2_DIVE_HEIGHT)
}

::Talon.Drake.UpdateDive <- function(now, dt)
{
    local T = Talon.Tuning
    local D = dive
    local landZ = floorZ  // (feet on the floor from the clip's first frames - only his body sinks: mapper 2026-10-12, he landed floating)
    // the spot follows the target until the lock
    if ((D.phase == "climb" || (D.phase == "aim" && now - D.start < T.DRAKE2_DIVE_AIM)) && target != null && target.IsValid())
    {
        local s = InwardSpot(target.GetOrigin(), T.DRAKE_ARENA_PAD + 60.0)
        D.spot = Vector(s.x, s.y, floorZ)
    }
    if (D.phase == "climb" || D.phase == "aim")
    {
        local perch = DivePerch(D.spot)
        local to = perch - pos
        local l = to.Length()
        local spd = (D.phase == "climb") ? T.DRAKE_LASER_APPROACH_SPEED : T.DRAKE_HOVER_SPEED
        if (l > 1.0) pos = pos + to * (((l < spd * dt) ? l : spd * dt) / l)
        FaceTowards(D.spot, T.DRAKE_TURN_RATE * 2.0, dt)
        if (D.phase == "climb")
        {
            SetClip(FlyClip(to))
            if (l < 24.0 || now - D.start > T.DRAKE2_DIVE_CLIMB_MAX)
            {
                D.phase = "aim"
                D.start = now
                curClip = ""
                SetClip("air_dash_start")
                if ("SetPlaybackRate" in model) model.SetPlaybackRate(Clip("air_dash_start").dur / (T.DRAKE2_DIVE_AIM + T.DRAKE2_DIVE_LOCK))
                Talon.Sound.On("roar", model, T.DRAKE_VOICE_PITCH)
            }
            return
        }
        if (now - D.start >= T.DRAKE2_DIVE_AIM + T.DRAKE2_DIVE_LOCK)
        {
            D.phase = "dive"
            yaw = Talon.Util.YawTo(pos, D.spot)
            curClip = ""
            SetClip("air_dash_loop")
            Talon.Util.Log("Drake: dives")
        }
        return
    }
    // the dive: straight at the spot, nose down
    local goal = Vector(D.spot.x, D.spot.y, landZ)
    local to = goal - pos
    local l = to.Length()
    pitch = atan2(-to.z, Talon.Util.Dist2D(goal, pos) + 0.01) * 57.29578
    if (l > T.DRAKE2_DIVE_SPEED * dt) { pos = pos + to * (T.DRAKE2_DIVE_SPEED * dt / l); return }
    pos = goal
    DiveImpact()
}

::Talon.Drake.DiveImpact <- function()
{
    local T = Talon.Tuning
    local c = Vector(pos.x, pos.y, floorZ)
    dive = null
    pitch = 0.0
    mode = "ground"
    local n = 0
    foreach (h in Talon.Util.HumansAlive())
    {
        local o = h.GetOrigin()
        if (Talon.Util.Dist2D(o, c) > T.DRAKE2_DIVE_RADIUS || fabs(o.z - floorZ) > 150.0) continue
        local away = Vector(o.x - c.x, o.y - c.y, 0.0)
        local l = away.Length()
        away = (l > 1.0) ? away * (1.0 / l) : Talon.Util.YawVector(yaw)
        h.TakeDamage(T.DRAKE2_DIVE_DAMAGE, 128, model)
        h.SetAbsVelocity(EdgeSafe(o, away, T.DRAKE2_DIVE_PUSH, 220.0))
        n++
    }
    Talon.Util.Log(format("Drake: dive impact (%d hit)", n))
    Talon.Sound.On("quake", model, 100)
    Talon.Util.Shake(pos, T.SHAKE_DRAKE_CRASH)
    Talon.Util.OneShotParticle(T.DRAKE_LAND_DUST_PARTICLE, c)
    Talon.Util.OneShotParticle(T.FX_LAST_STAND_SHOCK, c, 3.0)
    Talon.Moments.LedgeDust(c)
    diveRecoverUntil = Time() + Clip("fall_land_hard").dur + T.DRAKE2_DIVE_RECOVER
    PlayAct("fall_land_hard", "diveland", null, function() {
        local D = Talon.Drake
        D.pos = Vector(D.pos.x, D.pos.y, D.floorZ)
        D.curClip = ""
    })
}

// ---------- the fire rain (phase 2, mapper 2026-10-12) ----------
// From the hover: DRAKE2_RAIN_COUNT fireballs thrown up, each over its own spot - one at each human in the arena, the rest
// round them - then dropping straight down (DRAKE2_RAIN_FALL_SPEED: the falling fireball is the warning). The spots are
// fixed at the throw: keep moving.
::Talon.Drake.rainAt <- 0.0
::Talon.Drake.FireRain <- function()
{
    local T = Talon.Tuning
    local who = []
    foreach (h in Talon.Util.HumansAlive()) if (InArena(h.GetOrigin(), 0.0)) who.append(h)
    if (who.len() == 0) return false
    for (local i = who.len() - 1; i > 0; i--) { local j = RandomInt(0, i); local t = who[i]; who[i] = who[j]; who[j] = t }
    local spots = []
    foreach (h in who) if (spots.len() < T.DRAKE2_RAIN_COUNT) spots.append(h.GetOrigin())
    local tries = 0
    while (spots.len() < T.DRAKE2_RAIN_COUNT && tries++ < 40)
    {
        local q = who[RandomInt(0, who.len() - 1)].GetOrigin() + Talon.Util.YawVector(RandomFloat(0.0, 360.0)) * RandomFloat(150.0, 380.0)
        if (InArena(q, 60.0)) spots.append(q)
    }
    rainAt = Time() + T.DRAKE2_RAIN_COOLDOWN
    local n = spots.len()
    local events = []
    for (local i = 0; i < n; i++)
    {
        local s = spots[i]                                      // (a local: the closure captures it)
        events.append([(0.2 + i * T.DRAKE2_RAIN_GAP) / (0.4 + n * T.DRAKE2_RAIN_GAP), function() { Talon.Drake.LaunchRain(s) }])
    }
    Talon.Sound.On("roar", model, T.DRAKE_VOICE_PITCH)
    Talon.Util.Log(format("Drake: fire rain (%d)", n))
    PlayAct("fly_idle_1", "rain", events)
    act.dur = 0.4 + n * T.DRAKE2_RAIN_GAP
    Did("rain")
    return true
}

::Talon.Drake.LaunchRain <- function(s)
{
    local T = Talon.Tuning
    local i = model.LookupAttachment("hand_r")
    local from = (i > 0) ? model.GetAttachmentOrigin(i) : pos + Vector(0, 0, 120)
    local apex = Vector(s.x, s.y, floorZ + T.DRAKE2_RAIN_HEIGHT)
    if (apex.z < from.z + 150.0) apex = Vector(apex.x, apex.y, from.z + 150.0)
    local dir = apex - from
    dir = dir * (1.0 / dir.Length())
    local fx = SpawnEntityFromTable("info_particle_system", { origin = from, effect_name = T.DRAKE_FIREBALL_PARTICLE, start_active = 1 })
    fireballs.append({ p = from, dir = dir, ent = fx, until = Time() + 8.0, key = "drakefb:" + (breathKey++),
        apex = apex, spd = T.DRAKE_FIREBALL_SPEED * 1.6, dmg = T.DRAKE2_RAIN_DAMAGE })
}

// phase 3 hits harder (DRAKE_ENRAGED_DAMAGE)
::Talon.Drake.Enraged <- function() { return ((phase >= 3) ? Talon.Tuning.DRAKE_ENRAGED_DAMAGE : 1.0) * (clockOn ? Talon.Tuning.DRAKE_ENRAGE_DAMAGE : 1.0) }

// ---------- the laser shot (phase 3, mapper 2026-10-12: "shoot the lasers forward without having to travel with them") ----------
// He stands, faces his target and winds up (the scream; the beams already showing in front of him, at the kind's height),
// then the V leaves him and crosses the arena on its own at DRAKE_LASER_SPEED - the same kill test as the wing laser.
::Talon.Drake.laserShotAt <- 0.0
::Talon.Drake.p3Shot <- false          // phase 3's opening laser shot is done
::Talon.Drake.LaserShot <- function()
{
    local T = Talon.Tuning
    if (lasers == null || lasers[0] == null || lasers[1] == null || target == null || !target.IsValid()) return false
    local a = Talon.Map.arena
    local kind = (RandomInt(0, 1) == 0) ? "jump" : "crouch"
    local fy = Talon.Util.YawTo(pos, target.GetOrigin())
    local fwd = Talon.Util.YawVector(fy)
    local len = ("laserLen" in a) ? a.laserLen : (a.radius + 200.0) / cos(T.DRAKE_LASER_SWEEP * 0.0174533)
    local back = len * sin(T.DRAKE_LASER_SWEEP * 0.0174533)
    local band = LaserBand(kind)
    local start = Vector(pos.x + fwd.x * T.DRAKE2_LASERSHOT_FROM, pos.y + fwd.y * T.DRAKE2_LASERSHOT_FROM, band[0])
    local total = Talon.Util.Dist2D(pos, a.pos) + a.radius + back + T.DRAKE_LASER_MARGIN     // the whole V past the far edge
    laser = { kind = kind, phase = "windup", shot = true, yaw = fy, fwd = fwd, start = start, len = len, band = band, total = total,
              travelled = 0.0, tip = null, fly = pos.z, phaseStart = Time(), kills = 0, killed = {} }
    laserShotAt = Time() + T.DRAKE2_LASERSHOT_COOLDOWN
    p3Shot = true
    yaw = fy
    act = null
    curClip = ""
    SetClip("attack_ground_fireball")
    if ("SetPlaybackRate" in model) model.SetPlaybackRate(Clip("attack_ground_fireball").dur * T.DRAKE_FIREBALL_RELEASE_AT / T.DRAKE2_LASERSHOT_WINDUP)
    PlaceLasers(start)
    foreach (b in lasers) EntFireByHandle(b, "Enable", "", 0.0, null, null)
    Talon.Sound.On("scream", model, T.DRAKE_VOICE_PITCH)
    Talon.Util.Log(format("Drake: laser shot (%s) - from where he stands, at yaw %.0f", kind, fy))
    return true
}

::Talon.Drake.UpdateLaserShot <- function(now, dt)
{
    local T = Talon.Tuning
    local L = laser
    if (L.phase == "windup")
    {
        yaw = L.yaw
        if (now - L.phaseStart >= T.DRAKE2_LASERSHOT_WINDUP)
        {
            L.phase = "dash"
            L.tip = L.start
            if ("SetPlaybackRate" in model) model.SetPlaybackRate(1.0)
            if (T.DRAKE_LASER_SOUND != "") EmitSoundEx({ sound_name = T.DRAKE_LASER_SOUND, entity = model, sound_level = 100, volume = 1 })
        }
        return
    }
    local step = T.DRAKE_LASER_SPEED * dt
    if (L.travelled + step > L.total) step = L.total - L.travelled
    local t0 = L.tip
    local t1 = t0 + L.fwd * step
    L.travelled += step
    L.tip = t1
    PlaceLasers(t1)
    LaserSweep(t0, t1)
    Talon.Effects.Follow("laser", T.FX_LASER_TRAIL, Vector(t1.x, t1.y, floorZ))
    if (L.travelled >= L.total)
    {
        HideLasers()
        Talon.Util.Log(format("Drake: laser shot done (%s, %d killed)", L.kind, L.kills))
        laser = null
        curClip = ""
        nextAttackAt = now + 0.5
    }
}

::Talon.Drake.TickFireballs <- function(dt)
{
    local T = Talon.Tuning
    local i = 0
    while (i < fireballs.len())
    {
        local b = fireballs[i]
        local next = b.p + b.dir * ((("spd" in b) ? b.spd : T.DRAKE_FIREBALL_SPEED) * dt)
        // the fire rain: climbs to its apex over its spot (hurting nobody on the way), then drops straight down
        if (("apex" in b) && b.apex != null && !("reflected" in b))
        {
            if ((next - b.p).Length() >= (b.apex - b.p).Length())
            {
                b.p = b.apex
                b.apex = null
                b.dir = Vector(0, 0, -1)
                b.spd = T.DRAKE2_RAIN_FALL_SPEED
            }
            else if (Talon.Util.Trace(b.p, next, hitbox) >= 1.0) b.p = next
            else b.apex = null                          // something overhead: it falls from here
            if (b.ent != null && b.ent.IsValid()) b.ent.SetAbsOrigin(b.p)
            i++
            continue
        }
        local f = Talon.Util.Trace(b.p, next, hitbox)
        // sent back by a seal (core/items.nut): flies at Drake, hurts only him, no fire patch
        if ("reflected" in b)
        {
            local body = pos + Vector(0, 0, T.ITEM_SEAL_AIM_Z)
            local hitDrake = (next - body).Length() < T.ITEM_SEAL_HIT
            if (hitDrake || f < 1.0 || Time() > b.until)
            {
                local at = hitDrake ? next : b.p + (next - b.p) * f
                if (hitDrake) ReflectHit(T.ITEM_SEAL_DAMAGE_SHARE * hpMax)
                if (b.ent != null && b.ent.IsValid()) { b.ent.SetAbsOrigin(at); EntFireByHandle(b.ent, "Stop", "", 0.0, null, null); EntFireByHandle(b.ent, "Kill", "", 2.0, null, null) }
                Talon.Util.OneShotParticle(T.DRAKE_FIREBALL_IMPACT_PARTICLE, at, 4.0)
                fireballs.remove(i)
                continue
            }
            b.dir = (body - next) * (1.0 / (body - next).Length())             // homes in: he moves
            b.p = next
            if (b.ent != null && b.ent.IsValid()) b.ent.SetAbsOrigin(next)
            i++
            continue
        }
        local hitHuman = null
        foreach (h in Talon.Util.HumansAlive())
            if ((h.GetOrigin() + Vector(0, 0, 36) - next).Length() < T.DRAKE_FIREBALL_RADIUS) { hitHuman = h; break }
        if (f < 1.0 || hitHuman != null || Time() > b.until)
        {
            local at = b.p + (next - b.p) * f
            foreach (h in Talon.Util.HumansAlive())
                if ((h.GetOrigin() + Vector(0, 0, 36) - at).Length() < T.DRAKE_FIREBALL_SPLASH) h.TakeDamage(((("dmg" in b) ? b.dmg : T.DRAKE_FIREBALL_DAMAGE)) * Enraged(), 8, model)
            Talon.Fire.SpawnPatch(Vector(at.x, at.y, Talon.Fire.GroundZ(at)), T.PATCH_LIFE, b.key, T.BREATH_DAMAGE_CAP)
            if (b.ent != null && b.ent.IsValid())
            {
                // stop emitting, remove later: the world-space flame tail and smoke fade out instead of vanishing
                b.ent.SetAbsOrigin(at)
                EntFireByHandle(b.ent, "Stop", "", 0.0, null, null)
                EntFireByHandle(b.ent, "Kill", "", 2.0, null, null)
            }
            Talon.Util.OneShotParticle(T.DRAKE_FIREBALL_IMPACT_PARTICLE, at, 4.0)
            fireballs.remove(i)
            continue
        }
        b.p = next
        if (b.ent != null && b.ent.IsValid()) b.ent.SetAbsOrigin(next)
        i++
    }
}

// ---------- air (phase 2, phase 3 sorties) ----------

::Talon.Drake.TakeOff <- function()
{
    local T = Talon.Tuning
    Talon.Util.Log("Drake: takes off")
    Talon.Util.Shake(pos, T.SHAKE_DRAKE_TAKEOFF)
    PlayAct("takeoff_inplace_1", "takeoff", null, function() {
        local D = Talon.Drake
        D.pos = D.pos + Vector(0, 0, D.Clip("takeoff_inplace_1").rise * T.DRAKE_CLIP_SCALE)   // the clip lifted the body
        D.mode = "air"
        D.curClip = ""
        D.hover = { angle = Talon.Util.YawTo(Talon.Map.arena.pos, D.pos), height = D.floorZ + T.DRAKE_HOVER_HEIGHT }
        D.nextAttackAt = Time() + RandomFloat(1.5, 3.0)
    }, null, true)
}

::Talon.Drake.ThinkAir <- function(now, dt)
{
    local T = Talon.Tuning
    if (T.DRAKE_V2) { ThinkAir2(now, dt); return }            // drake2.nut
    local a = Talon.Map.arena
    // land: phase 3 between sorties (nothing queued)
    if (phase == 3 && (laserQueue == null || laserQueue.len() == 0)) { StartLanding(); return }
    if (laserQueue != null && laserQueue.len() > 0 && now >= nextAttackAt) { BeginLaser(laserQueue.remove(0)); return }
    if (phase == 2 && now >= nextAttackAt && lasers[0] != null)
    {
        BeginLaser((RandomInt(0, 1) == 0) ? "jump" : "crouch")
        return
    }
    // hover: drift round the arena edge, facing the target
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

::Talon.Drake.FlyClip <- function(v)
{
    if (Vector(v.x, v.y, 0.0).Length() < 40.0) return "fly_idle_1"
    local rel = Talon.Util.AngleDiff(yaw, atan2(v.y, v.x) * 57.29578)
    if (fabs(rel) < 45.0) return "fly_strafe_forward"
    if (fabs(rel) > 135.0) return "fly_back"
    return (rel > 0.0) ? "fly_strafe_left" : "fly_strafe_right"
}

// descend over the arena and land (land_inplace lowers the body by its rise: start that high)
::Talon.Drake.StartLanding <- function()
{
    local T = Talon.Tuning
    mode = "air"
    local start = floorZ - Clip("land_inplace").rise * T.DRAKE_CLIP_SCALE
    act = null
    laserQueue = null
    dive = null                                     // (critic 2026-10-12: a dive cut short by the landing never resumes)
    pitch = 0.0
    hover = { angle = 0.0, height = start }
    descent = true                                  // UpdateDescent flies him down to `start`, then land_inplace
    // his arrival (the first landing): the superhero drop instead - up over the spot, straight down, fall_land_soft
    drop = (T.DRAKE_SUPER_DROP && !phase1Fired) ? "rise" : null
    dropSpot = null
    dropGravity = T.DRAKE_FALL_GRAVITY
}
::Talon.Drake.descent <- false
::Talon.Drake.dropHoldUntil <- 0.0     // the cinematic drop: climbing over the spot until then...
::Talon.Drake.dropClimb <- 0.0         // ...at this speed
::Talon.Drake.drop <- null            // the superhero drop (mapper 2026-10-11): "rise" over the landing spot, then "fall"
::Talon.Drake.dropSpot <- null

::Talon.Drake.UpdateDrop <- function(now, dt)
{
    local T = Talon.Tuning
    if (dropSpot == null) dropSpot = InwardSpot(pos, T.DRAKE_ARENA_PAD + 100.0)
    local landZ = floorZ  // (feet on the floor from the clip's first frames - only his body sinks: mapper 2026-10-12, he landed floating)
    if (drop == "rise")
    {
        local goal = Vector(dropSpot.x, dropSpot.y, floorZ + T.DRAKE_DROP_HEIGHT)
        local to = goal - pos
        local l = to.Length()
        if (target != null && target.IsValid()) FaceTowards(target.GetOrigin(), T.DRAKE_TURN_RATE, dt)
        if (l < 16.0)
        {
            pos = goal
            drop = "fall"
            fallVz = 0.0
            curClip = ""
            SetClip("fall_high")
            Talon.Sound.On("roar", model, T.DRAKE_VOICE_PITCH)
            Talon.Util.Log("Drake: the drop")
            return
        }
        local spd = T.DRAKE_LASER_APPROACH_SPEED
        pos = pos + to * (((l < spd * dt) ? l : spd * dt) / l)
        SetClip(FlyClip(to))
        return
    }
    // the cinematic's climb: wings beating, rising over the spot, then the plunge
    if (now < dropHoldUntil)
    {
        pos = Vector(dropSpot.x, dropSpot.y, pos.z + dropClimb * dt)
        if (target != null && target.IsValid()) FaceTowards(target.GetOrigin(), T.DRAKE_TURN_RATE, dt)
        SetClip("fly_idle_1")
        return
    }
    if (dropHoldUntil > 0.0)
    {
        dropHoldUntil = 0.0
        curClip = ""
        SetClip("fall_high")
        Talon.Sound.On("roar", model, T.DRAKE_VOICE_PITCH)
        Talon.Util.Log(format("Drake: the plunge (from %.0f over the floor)", pos.z - floorZ))
    }
    // falling straight down
    fallVz += dropGravity * dt
    local z = pos.z - fallVz * dt
    if (target != null && target.IsValid()) FaceTowards(target.GetOrigin(), T.DRAKE_TURN_RATE, dt)
    // his first touchdown: relay_drake_phase1 DRAKE_PHASE1_LEAD s ahead of it (the map's music)
    if (!phase1Fired && z > landZ)
    {
        local tLeft = (-fallVz + sqrt(fallVz * fallVz + 2.0 * dropGravity * (z - landZ))) / dropGravity
        if (tLeft <= T.DRAKE_PHASE1_LEAD)
        {
            phase1Fired = true
            phaseAt = Time() + tLeft                    // (phase 1's clock: from the touchdown itself)
            fightAt = phaseAt
            EntFire("relay_drake_phase1", "Trigger", "", 0.0, null)
            Talon.Util.Log(format("Drake: relay_drake_phase1 (%.1f s before the touchdown)", tLeft))
        }
    }
    if (z > landZ) { pos = Vector(dropSpot.x, dropSpot.y, z); return }
    pos = Vector(dropSpot.x, dropSpot.y, landZ)
    drop = null
    descent = false
    Talon.Util.Log("Drake: lands")
    Impact()                                       // the relay + quake at the touchdown, not when the landing clip ends
    PlayAct("fall_land_hard", "land", null, function() { Talon.Drake.OnLanded(false) }, null, true)     // (fall_land_soft until 2026-10-12)
}

// The cinematic's third shot (Talon.Cine, short mode): the fly-in is cut short; he is at drake_model's spot from the VMF
// (pulled inside the arena) and plunges straight down - DRAKE_CINE_DROP_SPEED to start, DRAKE_CINE_DROP_GRAVITY on top
::Talon.Drake.spawnOrigin <- null
::Talon.Drake.cineDropped <- false
::Talon.Drake.dropGravity <- 900.0
::Talon.Drake.impactAt <- 0.0
::Talon.Drake.CineDrop <- function()
{
    local T = Talon.Tuning
    if (!active || dead || cineDropped || mode != "air") return
    cineDropped = true
    local flying = entrance != null
    entrance = null
    local top = (spawnOrigin != null) ? spawnOrigin : Vector(Talon.Map.arena.pos.x, Talon.Map.arena.pos.y, floorZ + T.DRAKE_DROP_HEIGHT)
    local spot = InwardSpot(top, T.DRAKE_ARENA_PAD + 100.0)
    pos = Vector(spot.x, spot.y, (top.z > floorZ + 300.0) ? top.z : floorZ + T.DRAKE_DROP_HEIGHT)
    mode = "air"
    act = null
    laser = null
    descent = true
    drop = "fall"
    dropSpot = spot
    fallVz = T.DRAKE_CINE_DROP_SPEED
    dropGravity = T.DRAKE_CINE_DROP_GRAVITY
    local h = Talon.Util.NearestHuman(pos)
    if (h != null) yaw = Talon.Util.YawTo(pos, h.GetOrigin())
    curClip = ""
    // the drop shot fills the cinematic (mapper 2026-10-12: 10 s): he hangs over the spot, then plunges for
    // CINE_DRAKE_PLUNGE s, touching down just as the end fade starts (CINE_DRAKE_MAX - CINE_END_FADE after its start)
    dropHoldUntil = 0.0
    if (Talon.Cine.playing && Talon.Cine.mode == "drake")
    {
        local left = Talon.Cine.start + T.CINE_DRAKE_MAX - T.CINE_END_FADE - 0.2 - Time()
        local plunge = (left < T.CINE_DRAKE_PLUNGE) ? left : T.CINE_DRAKE_PLUNGE
        if (plunge > 0.3)
        {
            // the climb before it: CINE_DRAKE_CLIMB u/s (kept under the flight ceiling), then the plunge from that height
            // (the shot cuts to him here: he starts that much lower and climbs up to his drop height - over it is the
            // flight ceiling; never under 800 over the floor)
            local hold = left - plunge
            local top = pos.z
            local low = top - T.CINE_DRAKE_CLIMB * hold
            if (low < floorZ + 800.0) low = (top > floorZ + 800.0) ? floorZ + 800.0 : top
            pos = Vector(pos.x, pos.y, low)
            dropClimb = (top - low) / hold
            local fall = top - floorZ
            fallVz = 0.0                                                            // (it starts from the top of the climb)
            dropGravity = 2.0 * fall / (plunge * plunge)                             // h = g t^2 / 2
            dropHoldUntil = Time() + hold
        }
    }
    if (dropHoldUntil > Time()) SetClip("fly_idle_1")
    else SetClip("fall_high")
    Talon.Sound.On("roar", model, T.DRAKE_VOICE_PITCH)
    Talon.Util.Log(format("Drake: %sthe cinematic drop from %.0f over the floor", flying ? "the fly-in is done - " : "", pos.z - floorZ))
    Talon.Util.Log("Drake: the drop")
    Place()
}

// his feet hit the floor: relay_drake_phase1 (the first time), the quake, the dust ring, the shake, the ledges shed sand
::Talon.Drake.Impact <- function()
{
    impactAt = Time()
    if (!phase1Fired) { phase1Fired = true; phaseAt = Time(); fightAt = phaseAt; EntFire("relay_drake_phase1", "Trigger", "", 0.0, null) }   // his first impact (the mapper's music)
    Talon.Sound.On("quake", model, 100)
    Talon.Util.OneShotParticle(Talon.Tuning.DRAKE_LAND_DUST_PARTICLE, Vector(pos.x, pos.y, floorZ))     // the dust ring
    Talon.Util.Shake(pos, Talon.Tuning.SHAKE_DRAKE_LAND)
    Talon.Moments.LedgeDust(Vector(pos.x, pos.y, floorZ))   // the arena's cliff edges shed sand
}

// a landing clip ended: on his feet, the duel (again). impact = the touchdown effects still to play (land_inplace: its
// end is the impact; the drop played them at the touchdown already)
::Talon.Drake.OnLanded <- function(impact = true)
{
    local D = Talon.Drake
    D.pos = Vector(D.pos.x, D.pos.y, D.floorZ)
    D.mode = "ground"
    D.curClip = ""
    if (impact) D.Impact()
    D.nextAttackAt = Time() + RandomFloat(1.0, 2.0)
    if (D.phase == 3) { D.sortieFlown = true; D.sortieAt = Time() + Talon.Tuning.DRAKE_SORTIE_EVERY }
    if (D.phase == 3 && Talon.Tuning.DRAKE_V2 && !D.p3Flew) D.sortieAt = Time()     // v2: after DRAKE2_P3_DUEL_FIRST on foot
}
::Talon.Drake.phase1Fired <- false        // relay_drake_phase1 fires on the first landing only

::Talon.Drake.UpdateDescent <- function(now, dt)
{
    local T = Talon.Tuning
    if (drop != null) { UpdateDrop(now, dt); return }
    local start = floorZ - Clip("land_inplace").rise * T.DRAKE_CLIP_SCALE
    local p = pos
    // to the landing spot: where he is, pulled inside the arena
    local flat = InwardSpot(p, T.DRAKE_ARENA_PAD + 100.0)             // (any arena shape: drake_arena_bounds)
    local goal = Vector(flat.x, flat.y, start)
    local to = goal - p
    local l = to.Length()
    if (l < 8.0)
    {
        descent = false
        pos = goal
        Talon.Util.Log("Drake: lands")
        PlayAct("land_inplace", "land", null, function() { Talon.Drake.OnLanded() }, null, true)
        return
    }
    local spd = T.DRAKE_DESCENT_SPEED
    pos = p + to * (((l < spd * dt) ? l : spd * dt) / l)
    SetClip("fly_idle_1")
    if (target != null) FaceTowards(target.GetOrigin(), T.DRAKE_TURN_RATE, dt)
}

// ---------- the wing laser ----------

// V arms: unit directions from the point, swept back from straight across
::Talon.Drake.LaserArms <- function(fwdYaw)
{
    local s = Talon.Tuning.DRAKE_LASER_SWEEP
    return [Talon.Util.YawVector(fwdYaw + 90.0 + s), Talon.Util.YawVector(fwdYaw - 90.0 - s)]
}

// Did one arm (segment from the point along dir, length len, band zb..zt) sweep through this hull while the
// point moved t0 -> t1? Separating axes: the swept parallelogram (2D) vs the box grown by half the beam
// width; then the height bands must overlap. Pure: unit-tested by the mock.
::Talon.Drake.LaserArmHit <- function(t0, t1, dir, len, zb, zt, o, mins, maxs)
{
    if (o.z + mins.z >= zt || o.z + maxs.z <= zb) return false
    local w = Talon.Tuning.DRAKE_LASER_HALF_WIDTH
    local bx0 = o.x + mins.x - w, bx1 = o.x + maxs.x + w
    local by0 = o.y + mins.y - w, by1 = o.y + maxs.y + w
    local poly = [[t0.x, t0.y], [t0.x + dir.x * len, t0.y + dir.y * len], [t1.x + dir.x * len, t1.y + dir.y * len], [t1.x, t1.y]]
    local box = [[bx0, by0], [bx1, by0], [bx1, by1], [bx0, by1]]
    local axes = [[1.0, 0.0], [0.0, 1.0], [-dir.y, dir.x]]
    local mv = [t1.x - t0.x, t1.y - t0.y]
    if (fabs(mv[0]) + fabs(mv[1]) > 0.0001) axes.append([-mv[1], mv[0]])
    foreach (ax in axes)
    {
        local pmin = 1.0e18, pmax = -1.0e18, qmin = 1.0e18, qmax = -1.0e18
        foreach (v in poly) { local d = v[0] * ax[0] + v[1] * ax[1]; if (d < pmin) pmin = d; if (d > pmax) pmax = d }
        foreach (v in box) { local d = v[0] * ax[0] + v[1] * ax[1]; if (d < qmin) qmin = d; if (d > qmax) qmax = d }
        if (pmax < qmin || qmax < pmin) return false
    }
    return true
}

// the laser's height band for a kind
::Talon.Drake.LaserBand <- function(kind)
{
    local T = Talon.Tuning
    local band = (("arena" in Talon.Map) && ("band" in Talon.Map.arena)) ? Talon.Map.arena.band : T.DRAKE_LASER_BAND
    local zb = floorZ + ((kind == "crouch") ? T.DRAKE_LASER_CROUCH_BOTTOM : 0.0)
    return [zb, zb + band]
}

::Talon.Drake.p2Passes <- 0          // phase 2's laser passes since he last landed (drake2.nut: a ground spell after DRAKE2_P2_PASSES)
::Talon.Drake.p2GroundUntil <- 0.0   // phase 2's ground spell: on foot until then
::Talon.Drake.BeginLaser <- function(kind)
{
    if (phase == 2) p2Passes++
    local T = Talon.Tuning
    local a = Talon.Map.arena
    if (lasers[0] == null || lasers[1] == null) return
    // straight across the arena centre, from a random side (the V covers the whole arena either way)
    local fy = RandomFloat(0.0, 360.0)
    local fwd = Talon.Util.YawVector(fy)
    local len = ("laserLen" in a) ? a.laserLen : (a.radius + 200.0) / cos(T.DRAKE_LASER_SWEEP * 0.0174533)
    local back = len * sin(T.DRAKE_LASER_SWEEP * 0.0174533)          // how far the arms trail behind the point
    // start: the whole V outside the arena on the near side; end: all of it past the far side
    local startTip = a.pos + fwd * (-a.radius - T.DRAKE_LASER_MARGIN)
    local total = 2.0 * a.radius + back + 2.0 * T.DRAKE_LASER_MARGIN
    local band = LaserBand(kind)
    local fly = floorZ + ((kind == "crouch") ? T.DRAKE_LASER_FLY_HIGH : T.DRAKE_LASER_FLY_LOW)
    laser = { kind = kind, phase = "approach", yaw = fy, fwd = fwd, start = Vector(startTip.x, startTip.y, band[0]), len = len,
              band = band, total = total, travelled = 0.0, tip = null, fly = fly, phaseStart = Time(), kills = 0, killed = {} }
    Talon.Util.Log(format("Drake: wing laser (%s) - from yaw %.0f, band %.0f..%.0f above the floor", kind, fy, band[0] - floorZ, band[1] - floorZ))
}

::Talon.Drake.HideLasers <- function()
{
    foreach (l in lasers) if (l != null && l.IsValid()) EntFireByHandle(l, "Disable", "", 0.0, null, null)
    Talon.Effects.End("laser")                          // the trail under the tip (FX_LASER_TRAIL)
}

::Talon.Drake.PlaceLasers <- function(tip)
{
    local arms = LaserArms(laser.yaw)
    foreach (k, l in lasers)
    {
        l.SetAbsOrigin(tip)
        l.SetAbsAngles(QAngle(0, atan2(arms[k].y, arms[k].x) * 57.29578, 0))
    }
}

::Talon.Drake.UpdateLaser <- function(now, dt)
{
    local T = Talon.Tuning
    local L = laser
    if ("shot" in L) { UpdateLaserShot(now, dt); return }     // phase 3: fired from where he stands
    if (L.phase == "approach")
    {
        // fly to the start (behind the point), at the laser's altitude, facing along the dash
        local goal = Vector(L.start.x, L.start.y, L.fly) - L.fwd * T.DRAKE_LASER_BODY_BEHIND
        local to = goal - pos
        local l = to.Length()
        FaceYaw(L.yaw, T.DRAKE_TURN_RATE, dt)
        if (l < 10.0)
        {
            pos = goal
            L.phase = "windup"
            L.phaseStart = now
            curClip = ""
            SetClip("air_dash_start")
            if ("SetPlaybackRate" in model) model.SetPlaybackRate(Talon.Tuning.DRAKE_LASER_WINDUP_RATE)     // (a quicker wind-up)
            PlaceLasers(L.start)
            foreach (b in lasers) EntFireByHandle(b, "Enable", "", 0.0, null, null)
            Talon.Sound.On("scream", model, T.DRAKE_VOICE_PITCH)
            return
        }
        local spd = T.DRAKE_LASER_APPROACH_SPEED
        pos = pos + to * (((l < spd * dt) ? l : spd * dt) / l)
        SetClip(FlyClip(to))
        return
    }
    if (L.phase == "windup")
    {
        yaw = L.yaw
        if (now - L.phaseStart >= Clip("air_dash_start").dur / Talon.Tuning.DRAKE_LASER_WINDUP_RATE)
        {
            L.phase = "dash"
            L.tip = L.start
            curClip = ""
            SetClip("air_dash_loop")
            if (T.DRAKE_LASER_SOUND != "") EmitSoundEx({ sound_name = T.DRAKE_LASER_SOUND, entity = model, sound_level = 100, volume = 1 })   // the blades - as he starts flying
        }
        return
    }
    if (L.phase == "dash")
    {
        local step = T.DRAKE_LASER_SPEED * dt
        if (L.travelled + step > L.total) step = L.total - L.travelled
        local t0 = L.tip
        local t1 = t0 + L.fwd * step
        L.travelled += step
        L.tip = t1
        pos = pos + L.fwd * step
        PlaceLasers(t1)
        LaserSweep(t0, t1)
        Talon.Effects.Follow("laser", Talon.Tuning.FX_LASER_TRAIL, Vector(t1.x, t1.y, floorZ))     // sand kicked up under the tip
        if (L.travelled >= L.total)
        {
            HideLasers()
            L.phase = "stop"
            L.phaseStart = now
            curClip = ""
            SetClip("air_dash_stop")
        }
        return
    }
    if (L.phase == "stop")
    {
        local f = (now - L.phaseStart) / Clip("air_dash_stop").dur
        pos = pos + L.fwd * (T.DRAKE_LASER_SPEED * dt * Talon.Util.Clamp(1.0 - f * 2.0, 0.0, 1.0))      // brakes
        if (f >= 1.0)
        {
            Talon.Util.Log(format("Drake: laser done (%s, %d killed)", L.kind, L.kills))
            laser = null
            curClip = ""
            nextAttackAt = now + RandomFloat(T.DRAKE_LASER_COOLDOWN_MIN, T.DRAKE_LASER_COOLDOWN_MAX) * ((phase == 3) ? 0.3 : (T.DRAKE_V2 ? T.DRAKE2_P2_LASER_SCALE : 1.0))
            if (T.DRAKE_V2 && phase == 2 && laserQueue != null && laserQueue.len() > 0) nextAttackAt = now + T.DRAKE2_PAIR_GAP     // a pair
            if (hover != null) hover.angle = Talon.Util.YawTo(Talon.Map.arena.pos, pos)
        }
    }
}

::Talon.Drake.FaceYaw <- function(want, rate, dt)
{
    local d = Talon.Util.AngleDiff(yaw, want)
    local step = rate * dt
    yaw += (fabs(d) <= step) ? d : ((d > 0.0) ? step : -step)
}

// kill every living human whose hull either arm swept through this tick
// A laser victim still alive a tick later is finished: generic damage from the world, up to 3 times (Place(), every tick)
::Talon.Drake.laserPending <- {}
::Talon.Drake.LaserFinish <- function()
{
    if (laserPending.len() == 0) return
    local now = Time()
    local done = []
    foreach (idx, r in laserPending)
    {
        if (now < r.at) continue
        local h = r.h
        if (h == null || !h.IsValid() || NetProps.GetPropInt(h, "m_lifeState") != 0 || h.GetTeam() != 3 || r.tries >= 3) { done.append(idx); continue }
        r.tries++
        r.at = now + 0.05
        Talon.Util.Log(format("Drake: player %d survived the laser hit (%d health) - finished (try %d)", idx, h.GetHealth(), r.tries))
        NetProps.SetPropEntity(h, "m_hDamageFilter", null)
        EntFireByHandle(h, "SetDamageFilter", "", 0.0, null, null)
        h.TakeDamage(1000000.0, 0, Entities.FindByClassname(null, "worldspawn"))
    }
    foreach (idx in done) delete laserPending[idx]
}

::Talon.Drake.LaserSweep <- function(t0, t1)
{
    local L = laser
    local arms = LaserArms(L.yaw)
    foreach (h in Talon.Util.HumansAlive())
    {
        if (h.entindex() in L.killed) continue          // once per pass (the death lands next tick)
        local o = h.GetOrigin()
        local mins = h.GetBoundingMins()
        local maxs = h.GetBoundingMaxs()
        foreach (dir in arms)
        {
            if (!LaserArmHit(t0, t1, dir, L.len, L.band[0], L.band[1], o, mins, maxs)) continue
            L.kills++
            L.killed[h.entindex()] <- true
            Talon.Util.Log(format("Drake: laser (%s) kills player %d (feet %+.0f, top %+.0f above the floor)", L.kind, h.entindex(), o.z + mins.z - floorZ, o.z + maxs.z - floorZ))
            // nothing survives it (mapper 2026-10-11): no damage filter saves them (the Fire Ward's, the map's), and a
            // survivor (armor, a plugin, ...) is hit again next tick - LaserFinish, up to 3 times
            NetProps.SetPropEntity(h, "m_hDamageFilter", null)
            EntFireByHandle(h, "SetDamageFilter", "", 0.0, null, null)
            h.TakeDamage(Talon.Tuning.DRAKE_LASER_DAMAGE, 1024, model)       // 1024 = DMG_ENERGYBEAM
            laserPending[h.entindex()] <- { h = h, tries = 0, at = Time() + 0.05 }
            LaserDeathHit()
            break
        }
    }
}

// ---------- stun: knocked out of the air -> down (his damage window) -> up again ----------

::Talon.Drake.Crash <- function(b)
{
    local T = Talon.Tuning
    Talon.Util.Log(format("Drake: knocked out of the air (burst %.0f in 3 s)", b))
    dmgLog.clear()
    act = null
    laserQueue = null
    descent = false       // a crash mid-landing: the fall owns him now (critic r3 M1: idle pose, a sortie with no lasers)
    drop = null           // (critic 2026-10-11: a crash during his arrival / drop ends the arrival)
    entrance = null
    dive = null
    pitch = 0.0
    mode = "fall"
    fallVz = 0.0
    fallTarget = LandingSpot()
    curClip = ""
    SetClip("fall_high")
    Talon.Sound.On("pain", model, T.DRAKE_VOICE_PITCH)
}

// where a fall comes down: straight below if that is inside the arena, else pulled in from the edge
::Talon.Drake.LandingSpot <- function()
{
    return InwardSpot(pos, Talon.Tuning.DRAKE_ARENA_PAD + 100.0)       // (any arena shape: drake_arena_bounds)
}

// horizontal drift for a fall to `land` z: arrives over fallTarget as he reaches it (ThinkFall, UpdateDeathFall)
::Talon.Drake.FallDrift <- function(land, dt)
{
    local p = pos
    local d = Vector(fallTarget.x - p.x, fallTarget.y - p.y, 0.0)
    local dl = d.Length()
    if (dl <= 1.0) return p
    // time to the floor: g/2 t^2 + vz t - h = 0
    local g = Talon.Tuning.DRAKE_FALL_GRAVITY
    local tLeft = (-fallVz + sqrt(fallVz * fallVz + 2.0 * g * ((pos.z - land > 0.0) ? pos.z - land : 0.0))) / g
    local spd = dl / ((tLeft > 0.05) ? tLeft : 0.05)
    return p + d * (((spd * dt < dl) ? spd * dt : dl) / dl)
}

::Talon.Drake.ThinkFall <- function(now, dt)
{
    local T = Talon.Tuning
    local landAt = floorZ  // (feet on the floor from the clip's first frames - only his body sinks: mapper 2026-10-12, he landed floating)
    fallVz += T.DRAKE_FALL_GRAVITY * dt
    local z = pos.z - fallVz * dt
    // drifts to the landing spot so he arrives as he hits the floor (never lands outside the arena)
    local p = FallDrift(landAt, dt)
    if (z <= landAt)
    {
        pos = Vector(fallTarget.x, fallTarget.y, landAt)       // (on the landing spot, inside the arena)
        Talon.Sound.On("quake", model, 100)
        Talon.Util.Shake(pos, T.SHAKE_DRAKE_CRASH)
        Talon.Util.OneShotParticle(T.DRAKE_LAND_DUST_PARTICLE, pos)        // the dust ring of the crash
        if (!phase1Fired) { phase1Fired = true; impactAt = Time(); phaseAt = Time(); fightAt = phaseAt; EntFire("relay_drake_phase1", "Trigger", "", 0.0, null) }   // (crashed on arrival: this is his first impact)
        PlayAct("fall_land_hard", "crashland", null, function() {
            local D = Talon.Drake
            D.pos = Vector(D.pos.x, D.pos.y, D.floorZ)
            D.mode = "down"
            D.curClip = ""
            D.downUntil = Time() + Talon.Tuning.DRAKE_DOWN_SECONDS
            Talon.Util.Log("Drake: down - his damage window")
        })
        return
    }
    pos = Vector(p.x, p.y, z)
}

::Talon.Drake.ThinkDown <- function(now, dt)
{
    SetClip("idle_03")
    if (ultPending && phase >= 3) { mode = "ground"; nextAttackAt = now; return }      // up for his ultimate
    if (now < downUntil) return
    // phase 1 is the duel on foot (critic 2026-10-11: a crash during his arrival used to send him back up, idle, to 66%)
    if (phase == 1) { mode = "ground"; nextAttackAt = now + 0.5; return }
    // (the phase-3 knock-down used to push the first sortie 22 s out - past his death in a fast fight)
    if (phase >= 3)
    {
        mode = "ground"; nextAttackAt = now + 0.5; sortieAt = now + (sortieFlown ? Talon.Tuning.DRAKE_SORTIE_EVERY : Talon.Tuning.DRAKE_SORTIE_FIRST)
        if (Talon.Tuning.DRAKE_V2 && !p3Flew) sortieAt = now          // v2: the first sortie after DRAKE2_P3_DUEL_FIRST on foot
        return
    }
    TakeOff()
    mode = "down"
}

// A seal's reflected fireball hit him (core/items.nut): straight off his health, phases as usual.
::Talon.Drake.ReflectHit <- function(amount)
{
    if (dead || !active) return
    if (ult != null) { Talon.Util.Log("Drake: a reflected fireball - nothing (the ultimate: immune)"); return }
    // only his entrance shields him: his attack animations / laser sweeps do not (the seal is a timed one-use skill)
    if (entrance != null) amount = amount * Talon.Tuning.ATTACK_DAMAGE_SHARE     // (no immunity: his entrance only nerfs it)
    hp -= amount
    Talon.Util.Log(format("Drake: hit by his own fireball (a seal) - %.0f (%.0f%% left)", amount, 100.0 * hp / hpMax))
    Talon.Sound.On("pain", model, Talon.Tuning.DRAKE_VOICE_PITCH)
    UltGuard()
    if (hp <= 0.0) { Die(); return }
    local T = Talon.Tuning
    local p = (hp / hpMax <= T.DRAKE_PHASE3_AT) ? 3 : ((hp / hpMax <= T.DRAKE_PHASE2_AT) ? 2 : 1)
    if (p > phase) SetPhase(p)
}

// (NiDE) A human killed by his laser or ultimate: one human's share of his health comes off (no immunity check - the
// lasers are his immune attacks); phases, the ultimate guard and the phase minimums as for any other damage
::Talon.Drake.LaserDeathHit <- function()
{
    local T = Talon.Tuning
    if (dead || !active) return
    local share = ("DRAKE_LASER_DEATH_HP_SHARE" in T) ? T.DRAKE_LASER_DEATH_HP_SHARE : 1.0
    local amount = T.DRAKE_HP_PER_HUMAN * sealMult * (T.DRAKE_V2 ? T.DRAKE2_HP_SCALE : 1.0) * share
    if (amount <= 0.0) return
    hp -= amount
    Talon.Util.Log(format("Drake: a human died to his laser - %.0f off (%.0f%% left)", amount, 100.0 * hp / hpMax))
    UltGuard()
    if (hp <= 0.0) { Die(); return }
    local p = (hp / hpMax <= T.DRAKE_PHASE3_AT) ? 3 : ((hp / hpMax <= T.DRAKE_PHASE2_AT) ? 2 : 1)
    if (p > phase) SetPhase(p)
}

// ---------- death ----------

::Talon.Drake.Die <- function()
{
    local T = Talon.Tuning
    if (dead) return
    dead = true
    hp = 0.0
    if (ult != null) EndUlt(true)
    TickSlowed(Time(), true)
    cracks = []
    ultPending = false
    dive = null
    pitch = 0.0
    HideLasers()
    laser = null
    laserQueue = null
    Talon.Util.Log("Drake: slain")
    Talon.Effects.Detach("drake_enraged")
    Talon.Moments.EmbersOff()
    EntFire("talon_drake_dead", "Trigger", "", 0.0, null)
    Talon.Director.SetBeat("auto")
    if (hud != null && hud.IsValid())
    {
        hud.__KeyValueFromString("message", T.DRAKE_RETREAT_ON_DEFEAT ? "DRAKE THE DRAGONKIN RETREATS" : "DRAKE THE DRAGONKIN IS SLAIN")
        EntFireByHandle(hud, "Display", "", 0.0, null, null)
    }
    Talon.Sound.On("pain", model, T.DRAKE_VOICE_PITCH - 10)
    // his adds flee (back into the pool / gone)
    foreach (w in adds) { w.isAdd = false; if (w.IsActive() && w.state != Talon.WyvernState.RETREAT) w.Retreat() }
    if (adds.len() > 0) Talon.Util.Log(format("Drake: his %d add(s) flee", adds.len()))
    adds = []
    local wasAir = mode == "air" || mode == "fall"
    if (T.DRAKE_RETREAT_ON_DEFEAT) { Retreat(wasAir); return }
    mode = "dead"
    act = null
    descent = false       // (critic r3 H3: a death mid-landing could finish the landing and stand him back up)
    if (wasAir)
    {
        fallTarget = LandingSpot()      // killed past the edge (after a laser dash): the body falls back onto the arena (M2)
        // hit in the air: the death fall, to the floor
        PlayAct("fall_death_hit", "death", null, function() {
            local D = Talon.Drake
            D.curClip = ""
            D.SetClip("fall_death_loop")
            D.act = { name = "fall_death_loop", kind = "deathfall", start = Time(), dur = 1.0e9, events = [], fired = 0, onEnd = null, move = null, immune = true }
            D.fallVz = 0.0
        })
    }
    else
    {
        local dies = ["die1", "die2", "die3", "die4", "die5"]
        PlayAct(dies[RandomInt(0, 4)], "death")
    }
}

// ---------- the mega-death beam, his ultimate (mapper 2026-10-12) ----------
// Once, at DRAKE_ULT_AT of his health (phase 3), on his feet: he runs to the arena's centre, channels DRAKE_ULT_CHANNEL s
// (firebreath_grounded's inhale stretched over it, the charge particle on his mouth, relay_drake_ultimate), fires at
// DRAKE_ULT_RELEASE and spins in place, the beam sweeping round the arena at one height - jump (low) or crouch (high),
// the laser's bands and kill - until DRAKE_ULT_END, then fights on. Immune throughout (nothing counts).
// OFF until the beam particle exists (DRAKE_ULT_BEAM_PARTICLE): the mapper makes it - a straight flame along +X of the
// info_particle_system, DRAKE_ULT length (the arena laser's, ~1450 u), locked to its control point's orientation (the
// entity turns every tick).
::Talon.Drake.ult <- null
::Talon.Drake.ultDone <- false
::Talon.Drake.ultPending <- false
// The ultimate is never skipped (critic 2026-10-12): at DRAKE_ULT_AT it is due; until it has run he cannot die (his
// health stays at 1) - at most DRAKE_ULT_GUARD s, so a fight never hangs on it
::Talon.Drake.ultDueAt <- 0.0
::Talon.Drake.phaseAt <- 0.0     // when the current phase began (phase 1: his landing)
// The phase minimums (DRAKE_PHASE_MIN, mapper 2026-10-13: the fight lasts at least 4 minutes): before a phase has lasted
// its minimum, his health stays above the next phase's mark (phase 3: above 1) - the damage past it is lost
::Talon.Drake.PhaseHold <- function()
{
    local T = Talon.Tuning
    if (!("DRAKE_PHASE_MIN" in T) || phase < 1 || phase > 3) return
    local start = (phase == 1 && !phase1Fired) ? Time() : phaseAt     // (phase 1: from his first touchdown - not landed yet: held)
    if (Time() - start >= T.DRAKE_PHASE_MIN[phase]) return
    local floorHp = (phase == 1) ? T.DRAKE_PHASE2_AT * hpMax + 1.0 : ((phase == 2) ? T.DRAKE_PHASE3_AT * hpMax + 1.0 : 1.0)
    if (hp < floorHp) hp = floorHp
}

::Talon.Drake.UltGuard <- function()
{
    local T = Talon.Tuning
    PhaseHold()
    if (ultDone || !UltOn()) return
    if (!ultPending && hp / hpMax <= T.DRAKE_ULT_AT)
    {
        ultPending = true
        ultDueAt = Time()
        Talon.Util.Log(format("Drake: the ultimate is due (%.0f%%)", 100.0 * hp / hpMax))
    }
    if (ultPending && hp < 1.0 && Time() - ultDueAt < T.DRAKE_ULT_GUARD) hp = 1.0
}

// A throw (knock-back) that never carries a player over the arena's edge: where it would land (about lift / 400 s in the
// air at sv_gravity 800) is checked; over the edge -> only the lift (critic 2026-10-12)
::Talon.Drake.EdgeSafe <- function(o, away, push, lift)
{
    if (!InArena(o + away * (push * lift / 400.0 + 32.0), 0.0)) return Vector(0, 0, lift)
    return away * push + Vector(0, 0, lift)
}

::Talon.Drake.UltOn <- function()
{
    local T = Talon.Tuning
    return T.FEATURE_DRAKE_ULT && (T.DRAKE_ULT_BEAM_PARTICLE != "" || T.DRAKE_ULT_FORCE != 0.0) && lasers != null
}

::Talon.Drake.StartUlt <- function()
{
    local T = Talon.Tuning
    ultPending = false
    ultDone = true
    sprint = null
    local kind = "crouch"           // crouch only (mapper 2026-10-12) - his mouth is at the crouch band (~77 u) in the breath pose
    local a = Talon.Map.arena
    local len = ("laserLen" in a) ? a.laserLen : a.radius + 200.0
    ult = { phase = "move", start = Time(), kind = kind, band = LaserBand(kind), len = len, spin = 0.0,
            dir = (RandomInt(0, 1) == 0) ? 1.0 : -1.0, beam = null, charge = null, kills = 0, killed = {}, snd = null }
    Talon.Sound.On("roar", model, T.DRAKE_VOICE_PITCH)
    Talon.Util.Log(format("Drake: THE ULTIMATE - the mega-death beam (%s), to the centre", kind))
}

::Talon.Drake.UpdateUlt <- function(now, dt)
{
    local T = Talon.Tuning
    local U = ult
    local c = Talon.Map.arena.pos
    if (U.phase == "move")
    {
        local to = Vector(c.x - pos.x, c.y - pos.y, 0.0)
        local l = to.Length()
        if (l < 40.0 || now - U.start >= T.DRAKE_ULT_MOVE_MAX)
        {
            U.phase = "channel"
            U.start = now
            if (target != null && target.IsValid()) yaw = Talon.Util.YawTo(pos, target.GetOrigin())
            curClip = ""
            SetClip("firebreath_grounded")
            local c0 = Clip("firebreath_grounded")
            if ("SetPlaybackRate" in model) model.SetPlaybackRate(c0.dur * T.DRAKE_BREATH_FROM / T.DRAKE_ULT_RELEASE)   // the inhale fills the channel
            if (T.DRAKE_ULT_CHARGE_PARTICLE != "")
            {
                U.charge = Talon.Util.MouthParticle(model, T.DRAKE_ULT_CHARGE_PARTICLE)
                if (U.charge != null) EntFireByHandle(U.charge, "Start", "", 0.0, null, null)
            }
            // the beam particle has its own channel built in (mapper 2026-10-12): it starts with the channel, on his mouth
            if (T.DRAKE_ULT_BEAM_PARTICLE != "")
                U.beam = SpawnEntityFromTable("info_particle_system", { origin = UltMouth(), angles = format("0 %.1f 0", yaw),
                    effect_name = T.DRAKE_ULT_BEAM_PARTICLE, start_active = 1 })
            EntFire("relay_drake_ultimate", "Trigger", "", 0.0, null)
            U.snd = Talon.Sound.On("ult", model)          // the whole ultimate: build-up, the release at ~4 s, the torrent, its fade
            Talon.Util.Shake(pos, T.SHAKE_DRAKE_TAKEOFF)
            Talon.Util.Log("Drake: the ultimate - channelling")
            return
        }
        local spd = Clip("strafe_run_n").spd * T.DRAKE_CLIP_SCALE * T.DRAKE_GROUND_SPEED * 1.3
        FaceTowards(c, T.DRAKE_TURN_RATE * 2.0, dt)
        local step = (spd * dt < l) ? spd * dt : l
        pos = Vector(pos.x + to.x / l * step, pos.y + to.y / l * step, floorZ)
        SetClip("strafe_run_n")
        return
    }
    local t = now - U.start
    if (U.phase == "channel")
    {
        if (U.beam != null && U.beam.IsValid()) { U.beam.SetAbsOrigin(UltMouth()); U.beam.SetAbsAngles(QAngle(0, yaw, 0)) }
        if (t < T.DRAKE_ULT_RELEASE) return
        U.phase = "beam"
        if ("SetPlaybackRate" in model) model.SetPlaybackRate(0.0)                 // holds the breath's pose
        if (U.charge != null && U.charge.IsValid()) { EntFireByHandle(U.charge, "Stop", "", 0.0, null, null); EntFireByHandle(U.charge, "Kill", "", 3.0, null, null) }
        U.charge = null
        Talon.Util.Shake(pos, T.SHAKE_DRAKE_CRASH)
        Talon.Util.Log(format("Drake: the ultimate - the beam (%s)", U.kind))
        return
    }
    // the beam: spinning in place
    if (t >= T.DRAKE_ULT_END) { EndUlt(); return }
    local ramp = Talon.Util.Clamp((t - T.DRAKE_ULT_RELEASE) / T.DRAKE_ULT_RAMP, 0.0, 1.0)
    local y0 = yaw
    yaw += U.dir * T.DRAKE_ULT_SPIN * ramp * dt
    if (U.beam != null && U.beam.IsValid())
    {
        U.beam.SetAbsOrigin(UltMouth())                     // out of his mouth (mapper 2026-10-12), turning with him
        U.beam.SetAbsAngles(QAngle(0, yaw, 0))
    }
    UltSweep(y0, yaw)
}

// where the beam leaves him: his mouth (at ~77 u, the crouch band, in the held breath pose); no attachment: ~100 u in
// front of him at the band's middle
::Talon.Drake.UltMouth <- function()
{
    local i = model.LookupAttachment("mouth")
    if (i > 0) return model.GetAttachmentOrigin(i)
    local f = Talon.Util.YawVector(yaw)
    return Vector(pos.x + f.x * 100.0, pos.y + f.y * 100.0, (ult.band[0] + ult.band[1]) * 0.5)
}

// the beam swept from yaw y0 to y1 round his centre: a human in the band, within DRAKE_ULT_FROM..len of him and inside
// the swept angle (their box's angular width plus the beam's half width included) dies - as the laser kills
::Talon.Drake.UltSweep <- function(y0, y1)
{
    local T = Talon.Tuning
    local U = ult
    local lo = (y0 < y1) ? y0 : y1, span = fabs(y1 - y0)
    foreach (h in Talon.Util.HumansAlive())
    {
        if (h.entindex() in U.killed) continue
        local o = h.GetOrigin()
        local mins = h.GetBoundingMins(), maxs = h.GetBoundingMaxs()
        if (o.z + mins.z >= U.band[1] || o.z + maxs.z <= U.band[0]) continue          // jumped over / crouched under
        local cx = o.x + (mins.x + maxs.x) * 0.5, cy = o.y + (mins.y + maxs.y) * 0.5
        local r = Talon.Util.Dist2D(Vector(cx, cy, 0), pos)
        local half = (maxs.x - mins.x) * 0.7071 + T.DRAKE_LASER_HALF_WIDTH
        if (r + half < T.DRAKE_ULT_FROM || r - half > U.len) continue
        if (!InArena(Vector(cx, cy, 0), -48.0)) continue          // (only in the arena - not past its edge; critic 2026-10-12)
        local ang = (r > half) ? asin(half / r) * 57.29578 : 180.0
        local d = Talon.Util.AngleDiff(lo, Talon.Util.YawTo(pos, Vector(cx, cy, 0)))     // + = past lo the positive way
        if (d < -ang || d > span + ang) continue
        U.kills++
        U.killed[h.entindex()] <- true
        Talon.Util.Log(format("Drake: the ultimate (%s) kills player %d", U.kind, h.entindex()))
        NetProps.SetPropEntity(h, "m_hDamageFilter", null)
        EntFireByHandle(h, "SetDamageFilter", "", 0.0, null, null)
        h.TakeDamage(T.DRAKE_LASER_DAMAGE, 1024, model)
        laserPending[h.entindex()] <- { h = h, tries = 0, at = Time() + 0.05 }
        LaserDeathHit()
    }
}

::Talon.Drake.EndUlt <- function(early = false)
{
    local U = ult
    if (U == null) return
    if (early) Talon.Sound.Stop(U.snd, model, "ult")          // cut short (the last stand): its sound too
    if (U.beam != null && U.beam.IsValid()) { EntFireByHandle(U.beam, "Stop", "", 0.0, null, null); EntFireByHandle(U.beam, "Kill", "", 3.0, null, null) }
    if (U.charge != null && U.charge.IsValid()) { EntFireByHandle(U.charge, "Stop", "", 0.0, null, null); EntFireByHandle(U.charge, "Kill", "", 3.0, null, null) }
    if ("SetPlaybackRate" in model) model.SetPlaybackRate(1.0)
    curClip = ""
    Talon.Util.Log(format("Drake: the ultimate ends (%d killed)", U.kills))
    ult = null
    nextAttackAt = Time() + 1.5
}

// ---------- new mechanics (mapper 2026-10-13) ----------

// ENRAGE CLOCK: DRAKE_ENRAGE_AFTER s after his first touchdown he speeds up (attack cooldowns x DRAKE_ENRAGE_COOLDOWN) and
// hits harder (x DRAKE_ENRAGE_DAMAGE): a soft ceiling on a weak server's fight
::Talon.Drake.fightAt <- 0.0
::Talon.Drake.clockOn <- false
::Talon.Drake.ClockTick <- function(now)
{
    local T = Talon.Tuning
    if (!T.FEATURE_DRAKE_ENRAGE || clockOn || fightAt <= 0.0 || now - fightAt < T.DRAKE_ENRAGE_AFTER) return
    clockOn = true
    Talon.Util.Log(format("Drake: ENRAGED - the fight has lasted %.0f s", now - fightAt))
    Talon.Sound.On("roar", model, T.DRAKE_VOICE_PITCH - 15)
    Talon.Effects.Attach("drake_enraged", T.FX_DRAKE_ENRAGED, model)
    Talon.Util.Shake(pos, T.SHAKE_DRAKE_LAND)
}
::Talon.Drake.ClockCool <- function() { return clockOn ? Talon.Tuning.DRAKE_ENRAGE_COOLDOWN : 1.0 }

// TAIL SWEEP (on foot): someone behind him - a growl and the slow start of a turn (the warning), then the tail sweeps low
// round behind him: humans on the ground in reach are hit and thrown out (EdgeSafe); jumping clears it (the jump laser's rule)
::Talon.Drake.tailAt <- 0.0
::Talon.Drake.TailDue <- function()
{
    local T = Talon.Tuning
    if (!T.FEATURE_DRAKE_TAIL || Time() < tailAt) return false
    foreach (h in Talon.Util.HumansAlive())
    {
        local o = h.GetOrigin()
        if (Talon.Util.Dist2D(o, pos) <= T.DRAKE_TAIL_RANGE && fabs(o.z - floorZ) < 120.0
            && fabs(Talon.Util.AngleDiff(yaw, Talon.Util.YawTo(pos, o))) >= T.DRAKE_TAIL_BEHIND) return true
    }
    return false
}
::Talon.Drake.TailSweep <- function()
{
    local T = Talon.Tuning
    tailAt = Time() + T.DRAKE_TAIL_COOLDOWN
    sprint = null
    local startYaw = yaw
    local nm = (RandomInt(0, 1) == 0) ? "turn_right_180" : "turn_left_180"
    local c = Clip(nm)
    local dur = T.DRAKE_TAIL_WINDUP + 0.45
    Talon.Sound.On("purr", model, T.DRAKE_VOICE_PITCH - 20)
    Talon.Util.Log("Drake: tail sweep")
    PlayAct(nm, "tail", [[T.DRAKE_TAIL_WINDUP / dur + 0.15, function() { Talon.Drake.TailStrike(startYaw) }]], null, null, true)
    act.dur = dur
    act.turnRate <- c.turn / dur
    if ("SetPlaybackRate" in model) model.SetPlaybackRate(c.dur / dur)
    Did("tail")
}
::Talon.Drake.TailStrike <- function(startYaw)
{
    local T = Talon.Tuning
    local n = 0
    foreach (h in Talon.Util.HumansAlive())
    {
        local o = h.GetOrigin()
        if (Talon.Util.Dist2D(o, pos) > T.DRAKE_TAIL_RANGE + 40.0 || fabs(o.z - floorZ) > 120.0) continue
        if (fabs(Talon.Util.AngleDiff(startYaw, Talon.Util.YawTo(pos, o))) < 90.0) continue     // (behind where he stood)
        if (o.z - Talon.Fire.GroundZ(o + Vector(0, 0, 8)) > T.DRAKE_TAIL_JUMP) continue            // jumped it
        local away = Vector(o.x - pos.x, o.y - pos.y, 0.0)
        local l = away.Length()
        away = (l > 1.0) ? away * (1.0 / l) : Talon.Util.YawVector(startYaw + 180.0)
        h.TakeDamage(T.DRAKE_TAIL_DAMAGE * Enraged(), 128, model)
        h.SetAbsVelocity(EdgeSafe(o, away, T.DRAKE_TAIL_PUSH, 200.0))
        n++
    }
    Talon.Util.Shake(pos, T.SHAKE_DRAKE_TAKEOFF)
    Talon.Util.OneShotParticle(T.DRAKE_LAND_DUST_PARTICLE, Vector(pos.x, pos.y, floorZ))
    if (n > 0) Talon.Util.Log(format("Drake: the tail sweep hits %d", n))
}

// ROAR STAGGER (phase 2+, on foot): a crowd round him - he rears up (the breath's inhale, DRAKE_ROAR_WINDUP), then a roar
// shoves everyone within DRAKE_ROAR_RANGE back and slows them (DRAKE_ROAR_SLOW for DRAKE_ROAR_SLOW_TIME s). No damage.
::Talon.Drake.roarStagAt <- 0.0
::Talon.Drake.slowed <- {}            // player entindex -> [player, until]
::Talon.Drake.RoarDue <- function()
{
    local T = Talon.Tuning
    if (!T.FEATURE_DRAKE_ROAR || phase < 2 || Time() < roarStagAt) return false
    local n = 0
    foreach (h in Talon.Util.HumansAlive())
        if (Talon.Util.Dist2D(h.GetOrigin(), pos) <= T.DRAKE_ROAR_RANGE && fabs(h.GetOrigin().z - floorZ) < 200.0) n++
    return n >= T.DRAKE_ROAR_CROWD
}
::Talon.Drake.RoarStagger <- function()
{
    local T = Talon.Tuning
    roarStagAt = Time() + T.DRAKE_ROAR_COOLDOWN
    sprint = null
    local c = Clip("firebreath_grounded")
    Talon.Util.Log("Drake: roar stagger")
    PlayAct("firebreath_grounded", "roar", [[T.DRAKE_BREATH_FROM, function() {
        local D = Talon.Drake
        D.RoarBlast()
        D.act = null
        D.curClip = ""
        if ("SetPlaybackRate" in D.model) D.model.SetPlaybackRate(1.0)
    }]], null, null, true)
    act.dur = T.DRAKE_ROAR_WINDUP / T.DRAKE_BREATH_FROM
    if ("SetPlaybackRate" in model) model.SetPlaybackRate(c.dur / act.dur)
    Did("roar")
}
::Talon.Drake.RoarBlast <- function()
{
    local T = Talon.Tuning
    local now = Time()
    Talon.Sound.On("roar", model, T.DRAKE_VOICE_PITCH - 10)
    Talon.Util.OneShotParticle(T.DRAKE_ROAR_FX, Vector(pos.x, pos.y, floorZ), 3.0)
    Talon.Util.Shake(pos, T.SHAKE_DRAKE_LAND)
    local n = 0
    foreach (h in Talon.Util.HumansAlive())
    {
        local o = h.GetOrigin()
        if (Talon.Util.Dist2D(o, pos) > T.DRAKE_ROAR_RANGE || fabs(o.z - floorZ) > 200.0) continue
        local away = Vector(o.x - pos.x, o.y - pos.y, 0.0)
        local l = away.Length()
        away = (l > 1.0) ? away * (1.0 / l) : Talon.Util.YawVector(yaw)
        h.SetAbsVelocity(EdgeSafe(o, away, T.DRAKE_ROAR_PUSH, 120.0))
        local idx = h.entindex()
        if (!(idx in slowed)) NetProps.SetPropFloat(h, "m_flLaggedMovementValue", T.DRAKE_ROAR_SLOW)
        slowed[idx] <- [h, now + T.DRAKE_ROAR_SLOW_TIME]
        n++
    }
    Talon.Util.Log(format("Drake: the roar staggers %d", n))
}
// speed back: when the time is up, or at once when the fight / round ends (only if it is still our slow)
::Talon.Drake.TickSlowed <- function(now, all = false)
{
    if (slowed.len() == 0) return
    local gone = []
    foreach (idx, e in slowed)
    {
        if (!all && now < e[1] && active && !dead) continue
        if (e[0] != null && e[0].IsValid() && fabs(NetProps.GetPropFloat(e[0], "m_flLaggedMovementValue") - Talon.Tuning.DRAKE_ROAR_SLOW) < 0.001)
            NetProps.SetPropFloat(e[0], "m_flLaggedMovementValue", 1.0)
        gone.append(idx)
    }
    foreach (idx in gone) delete slowed[idx]
}

// CRACKING FLOOR (phase 2 and 3): every DRAKE_CRACK_EVERY s, DRAKE_CRACK_SPOTS spots under / near humans in the arena smoke
// (DRAKE_CRACK_WARN_FX) for DRAKE_CRACK_WARN s, then burst (DRAKE_CRACK_BURST_FX): DRAKE_CRACK_BURST damage within
// DRAKE_CRACK_RADIUS and burning ground for DRAKE_CRACK_BURN s. The arena keeps them moving.
::Talon.Drake.cracks <- []
::Talon.Drake.crackAt <- 0.0
::Talon.Drake.crackKey <- 0
::Talon.Drake.TickCracks <- function(now)
{
    local T = Talon.Tuning
    // the bursts due
    local i = 0
    while (i < cracks.len())
    {
        local c = cracks[i]
        if (now < c.at) { i++; continue }
        cracks.remove(i)
        Talon.Util.OneShotParticle(T.DRAKE_CRACK_BURST_FX, c.p, 4.0)
        Talon.Sound.On("quake", model, 120)
        local key = "crack:" + (crackKey++)
        foreach (h in Talon.Util.HumansAlive())
        {
            local o = h.GetOrigin()
            if (Talon.Util.Dist2D(o, c.p) <= T.DRAKE_CRACK_RADIUS && fabs(o.z - c.p.z) < 100.0)
                h.TakeDamage(T.DRAKE_CRACK_BURST * Enraged(), 8, model)
        }
        Talon.Fire.SpawnPatch(c.p, T.DRAKE_CRACK_BURN, key, T.DRAKE_CRACK_CAP)
        for (local k = 0; k < 4; k++)
        {
            local q = c.p + Talon.Util.YawVector(k * 90.0 + 45.0) * (T.DRAKE_CRACK_RADIUS * 0.6)
            if (InArena(q, 0.0)) Talon.Fire.SpawnPatch(Vector(q.x, q.y, Talon.Fire.GroundZ(q + Vector(0, 0, 32))), T.DRAKE_CRACK_BURN, key, T.DRAKE_CRACK_CAP)
        }
    }
    // new ones
    if (!T.FEATURE_DRAKE_CRACKS || phase < 2 || now < crackAt || ult != null || retreat != null || (Talon.Cine.playing && !Talon.Cine.preview)) return
    crackAt = now + T.DRAKE_CRACK_EVERY
    local who = []
    foreach (h in Talon.Util.HumansAlive()) if (InArena(h.GetOrigin(), 0.0)) who.append(h)
    if (who.len() == 0) return
    for (local k = 0; k < T.DRAKE_CRACK_SPOTS; k++)
    {
        local o = who[RandomInt(0, who.len() - 1)].GetOrigin()
        local q = o + Talon.Util.YawVector(RandomFloat(0.0, 360.0)) * RandomFloat(0.0, 120.0)
        if (!InArena(q, 40.0)) q = o
        local g = Vector(q.x, q.y, Talon.Fire.GroundZ(q + Vector(0, 0, 32)))
        Talon.Effects.Timed(T.DRAKE_CRACK_WARN_FX, g, 0.0, T.DRAKE_CRACK_WARN)
        cracks.append({ p = g, at = now + T.DRAKE_CRACK_WARN })
    }
    Talon.Util.Log(format("Drake: the floor cracks (%d spots)", T.DRAKE_CRACK_SPOTS))
}

// ---------- the retreat (mapper 2026-10-12: beaten in the arena he flies off; the last stand is his end) ----------
// A flinch and a pained roar (on foot: ground_hit_front then takeoff_inplace_1; in the air: fly_hit; mid-fall he
// recovers at once), then away from the humans, climbing, with the beaten guardians' smoke (FX_GUARDIAN_FLEE);
// DRAKE_RETREAT_SECONDS into the flight he is hidden - never killed (the last stand shows him again) - and
// relay talon_drake_gone fires. talon_drake_dead fired as he was beaten (Die).
::Talon.Drake.retreat <- null
::Talon.Drake.Retreat <- function(wasAir)
{
    local T = Talon.Tuning
    Talon.Util.Log("Drake: beaten - he retreats")
    descent = false
    drop = null
    entrance = null
    sprint = null
    // away from the humans: from their middle through him (none: the way he faces, turned round)
    local c = Vector(0, 0, 0), n = 0
    foreach (h in Talon.Util.HumansAlive()) { c = c + h.GetOrigin(); n++ }
    local away = (n > 0) ? Vector(pos.x - c.x / n, pos.y - c.y / n, 0.0) : Vector(0, 0, 0)
    if (away.Length() < 50.0) away = Talon.Util.YawVector(yaw + 180.0)
    away = away * (1.0 / away.Length())
    retreat = { phase = "hurt", dir = away, spd = 0.0, flyStart = 0.0 }
    Talon.Effects.Attach("drake_flee", T.FX_GUARDIAN_FLEE, model)
    local wasFall = mode == "fall"
    mode = "retreat"
    act = null
    curClip = ""
    if (wasFall) { RetreatFly(); return }             // knocked out of the air: he recovers and goes
    if (wasAir)
    {
        PlayAct("fly_hit_left", "retreat", null, function() { Talon.Drake.RetreatFly() })
        return
    }
    pos = Vector(pos.x, pos.y, floorZ)
    PlayAct("ground_hit_front", "retreat", null, function() {
        local D = Talon.Drake
        D.pos = Vector(D.pos.x, D.pos.y, D.floorZ)
        D.yaw = atan2(D.retreat.dir.y, D.retreat.dir.x) * 57.29578      // (turned away to go)
        Talon.Util.Shake(D.pos, Talon.Tuning.SHAKE_DRAKE_TAKEOFF)
        D.PlayAct("takeoff_inplace_1", "takeoff", null, function() {
            local D2 = Talon.Drake
            D2.pos = D2.pos + Vector(0, 0, D2.Clip("takeoff_inplace_1").rise * Talon.Tuning.DRAKE_CLIP_SCALE)   // the clip lifted the body
            D2.RetreatFly()
        }, null, true)
    })
}

::Talon.Drake.RetreatFly <- function()
{
    if (retreat == null) return
    retreat.phase = "fly"
    retreat.flyStart = Time()
    retreat.spd = 300.0
    curClip = ""
    SetClip("fly_forward")
}

::Talon.Drake.UpdateRetreat <- function(now, dt)
{
    local T = Talon.Tuning
    local R = retreat
    if (R.phase == "gone") return
    if (act != null) { UpdateAct(now, dt); return }
    if (R.phase != "fly") return
    R.spd = Talon.Util.Clamp(R.spd + 700.0 * dt, 0.0, T.DRAKE_RETREAT_SPEED)
    pos = pos + R.dir * (R.spd * dt) + Vector(0, 0, R.spd * T.DRAKE_RETREAT_CLIMB * dt)
    FaceTowards(pos + R.dir * 1000.0, 180.0, dt)
    SetClip("fly_forward")
    if (now - R.flyStart < T.DRAKE_RETREAT_SECONDS) return
    // out of sight: hidden, never killed (the point_viewcontrol rule - and the last stand shows him again)
    R.phase = "gone"
    model.SetDrawEnabled(false)
    Talon.ParkHitbox(hitState, hitbox)
    if (hitboxAir != null && hitboxAir != hitbox) Talon.ParkHitbox({}, hitboxAir)
    if (hitboxGround != null && hitboxGround != hitbox) Talon.ParkHitbox({}, hitboxGround)
    Talon.Effects.Detach("drake_flee")
    EntFire("talon_drake_gone", "Trigger", "", 0.0, null)
    Talon.Util.Log("Drake: gone from sight (talon_drake_gone)")
}

// the death fall (dead, still in the air): drop to the floor, then the ground impact clip
::Talon.Drake.UpdateDeathFall <- function(dt)
{
    local T = Talon.Tuning
    fallVz += T.DRAKE_FALL_GRAVITY * dt
    local z = pos.z - fallVz * dt
    local p = FallDrift(floorZ, dt)
    if (z <= floorZ)
    {
        pos = Vector(fallTarget.x, fallTarget.y, floorZ)
        Talon.Sound.On("quake", model, 90)
        Talon.Util.Shake(pos, T.SHAKE_DRAKE_DEATH)
        PlayAct((RandomInt(0, 1) == 0) ? "fall_death_ground_l" : "fall_death_ground_r", "death")
        return
    }
    pos = Vector(p.x, p.y, z)
}

// (hooked into ThinkInner for the descent / death fall / fireballs)
::Talon.Drake._ThinkInner <- Talon.Drake.ThinkInner
::Talon.Drake.ThinkInner <- function()
{
    local now = Time()
    local dt = Talon.Util.Clamp(now - lastThink, 0.0, 0.1)
    if (active && fireballs.len() > 0) TickFireballs(dt)
    TickSlowed(now)                                  // (roar stagger: speed back, whatever happens)
    if (active && !dead) { TickCracks(now); ClockTick(now) }
    // wing wash under him while he flies low (wash.nut)
    if (present && active && !dead && mode == "air") Talon.Wash.Update("drake", pos, Talon.Tuning.WASH_PARTICLE_DRAKE, Talon.Tuning.WASH_BELOW_DRAKE)
    else Talon.Wash.Off("drake")
    if (present && falling.len() > 0) TickFalling(now, dt)
    if (active && !dead && adds.len() > 0) KeepAdds()
    if (active && mode == "dead" && act != null && act.kind == "deathfall")
    {
        lastThink = now
        PollDamage(now)
        UpdateDeathFall(dt)
        Place()
        return -1
    }
    if (active && !dead && entrance != null && mode == "air")
    {
        lastThink = now
        PollDamage(now)                                // (immune: nothing counts until he lands)
        if (now >= nextHud) { nextHud = now + 0.5; ShowHud() }
        UpdateEntrance(now, dt)
        Place()
        return -1
    }
    if (active && mode == "retreat" && retreat != null)
    {
        lastThink = now
        PollDamage(now)                                // (keeps his boxes full; nothing counts)
        UpdateRetreat(now, dt)
        if (retreat.phase == "gone") return 0.5
        Place()
        return -1
    }
    if (active && !dead && descent && act == null && laser == null && mode == "air")
    {
        lastThink = now
        PollDamage(now)
        if (now >= nextHud) { nextHud = now + 0.5; ShowHud() }
        target = PickTarget()
        if (descent && !dead && mode == "air") UpdateDescent(now, dt)      // (PollDamage may just have killed or crashed him)
        Place()
        return -1
    }
    return _ThinkInner()
}

// ---------- adds ----------

::Talon.Drake.InitAddDragon <- function()
{
    local m = Entities.FindByName(null, "drake_add_dragon_model")
    local hb = Entities.FindByName(null, "drake_add_dragon_hitbox")
    if (m == null || hb == null) { Talon.Util.Log("Drake: no drake_add_dragon_model / _hitbox - phase 3 summons wyverns instead"); return }
    hb.SetCollisionGroup(1)
    local a = Talon.Map.arena
    // its guard circle (DRAGON_GUARD_RING x radius, DRAGON_GUARD_HEIGHT up) placed over the drop at add height
    local T = Talon.Tuning
    local zone = { name = "drake_arena", pos = Vector(a.pos.x, a.pos.y, a.pos.z + T.DRAKE_ADD_HEIGHT - T.DRAGON_GUARD_HEIGHT),
                   radius = (a.radius + T.DRAKE_ADD_RING_OUT) / T.DRAGON_GUARD_RING }
    addDragon = Talon.Dragon(9, m, hb, zone)    // logs as wyv109
    addDragon.isAdd = true
    addDragon.stunReadyAt = 1.0e9                     // no stun fall for the add (it would vanish under the arena)
    m.ValidateScriptScope()
    m.GetScriptScope().TalonWyvern <- addDragon
    m.GetScriptScope().TalonThink <- function() { return TalonWyvern.Think() }
    AddThinkToEnt(m, "TalonThink")
}

::Talon.Drake.SummonAdds <- function(kind)
{
    local T = Talon.Tuning
    local n = Talon.Util.HumansAlive().len()
    if (kind == "dragon" && addDragon != null && addDragon.state == Talon.WyvernState.OFFSCREEN && !addDragon.isAddDead())
    {
        local d = addDragon
        d.addHpMax = T.DRAKE_ADD_DRAGON_HP_BASE + T.DRAKE_ADD_DRAGON_HP_PER_HUMAN * n
        d.addHp = d.addHpMax
        d.awake = true
        d.readyAt = 0.0
        d.Enter()
        adds.append(d)
        Talon.Sound.On("roar", model, Talon.Tuning.DRAKE_VOICE_PITCH)
        Talon.Util.Log(format("Drake: summons a dragon (%.0f health)", d.addHpMax))
        return
    }
    // two wyverns from the pool: off-screen ones first, else patrolling ones
    local picked = []
    foreach (want in [Talon.WyvernState.OFFSCREEN, Talon.WyvernState.PATROL])
        foreach (w in Talon.Director.wyverns)
            if (picked.len() < 2 && !w.isAdd && w.state == want && w.readyAt < 1.0e8) picked.append(w)
    local a = Talon.Map.arena
    foreach (k, w in picked)
    {
        w.isAdd = true
        w.EndGrudge("answers Drake's call")      // no grudge pass across the map first (critic r3 L7)
        w.addHpMax = T.DRAKE_ADD_WYVERN_HP_BASE + T.DRAKE_ADD_WYVERN_HP_PER_HUMAN * n
        w.addHp = w.addHpMax
        if (w.state == Talon.WyvernState.OFFSCREEN)
        {
            w.Enter()
            // arrive from the arena's side of the sky, already high
            local dir = Talon.Util.YawVector(Talon.Util.YawTo(a.pos, pos) + ((k == 0) ? 60.0 : -60.0))
            local from = a.pos + dir * (a.radius + 2500.0)
            from = Vector(Talon.Util.Clamp(from.x, Talon.Map.boundsMins.x, Talon.Map.boundsMaxs.x),
                          Talon.Util.Clamp(from.y, Talon.Map.boundsMins.y, Talon.Map.boundsMaxs.y), a.pos.z + T.DRAKE_ADD_HEIGHT + 600.0)
            w.body.Teleport(from, Talon.Util.YawTo(from, a.pos))
        }
        w.PickNextNode()
        adds.append(w)
    }
    Talon.Sound.On("roar", model, Talon.Tuning.DRAKE_VOICE_PITCH)
    local ids = ""
    foreach (w in picked) ids += ((ids == "") ? "" : ", ") + "wyv" + w.id
    Talon.Util.Log(format("Drake: summons %d wyvern(s) [%s] (%.0f health each)", picked.len(), ids, picked.len() > 0 ? picked[0].addHpMax : 0.0))
}

// an add that left (watchdog retreat, caught script error) comes back when ready: adds stay until killed or
// Drake dies, and the director leaves them to him (critic r3 M4 - the dragon add never returned, its HUD line stayed)
::Talon.Drake.KeepAdds <- function()
{
    foreach (w in adds)
        if (w.addHp > 0.0 && w.IsReady())
        {
            Talon.Util.Log(format("Drake: add wyv%d returns to the fight", w.id))
            w.Enter()
        }
}

// next patrol point for a wyvern add: a ring just outside the arena edge (over the drop), at add height
::Talon.Drake.AddNode <- function(w)
{
    local T = Talon.Tuning
    local a = Talon.Map.arena
    local ang = Talon.Util.YawTo(a.pos, w.body.pos) + RandomFloat(50.0, 110.0) * ((w.id % 2 == 0) ? 1.0 : -1.0)
    local p = a.pos + Talon.Util.YawVector(ang) * (a.radius + T.DRAKE_ADD_RING_OUT)
    return Vector(Talon.Util.Clamp(p.x, Talon.Map.boundsMins.x + 600.0, Talon.Map.boundsMaxs.x - 600.0),
                  Talon.Util.Clamp(p.y, Talon.Map.boundsMins.y + 600.0, Talon.Map.boundsMaxs.y - 600.0),
                  Talon.Util.Clamp(a.pos.z + T.DRAKE_ADD_HEIGHT, Talon.Map.minZ, Talon.Map.maxZ - 200.0))
}

// an add's target: a human in (or near) the arena it can see; no pacing, no caps
::Talon.Drake.AddTarget <- function(w)
{
    local T = Talon.Tuning
    if (dead) return null
    local eye = w.body.pos + Vector(0, 0, 60)
    local out = []
    foreach (h in Talon.Util.HumansAlive())
    {
        local o = h.GetOrigin()
        if (!InArena(o, -T.DRAKE_ADD_HUNT_MARGIN) || Talon.Director.IsCarried(h)) continue
        local hp = o + Vector(0, 0, 48)
        if ((hp - eye).Length() > T.ATTACK_RANGE || Talon.Util.Trace(eye, hp, w.hitbox) < 0.97) continue
        out.append(h)
    }
    return (out.len() > 0) ? Talon.Util.PickRandom(out) : null
}

// over the void: no ground (world, props, brushes) within DRAKE_ADD_VOID_DEPTH below
::Talon.Drake.OverVoid <- function(p)
{
    return Talon.Util.Trace(p, p - Vector(0, 0, Talon.Tuning.DRAKE_ADD_VOID_DEPTH), null) >= 1.0
}

::Talon.Drake.addImmuneLogAt <- 0.0
::Talon.Drake.AddHit <- function(w, amount)
{
    if (!w.isAdd || w.addHp <= 0.0) return
    if (!OverVoid(w.body.pos))
    {
        if (Talon.DEBUG && Time() >= addImmuneLogAt) { addImmuneLogAt = Time() + 2.0; Talon.Util.Log(format("Drake: add wyv%d shrugs off %d (ground below it)", w.id, amount)) }
        return
    }
    w.addHp -= amount
    if (w.addHp <= 0.0) AddDie(w)
}

::Talon.Drake.AddDie <- function(w)
{
    Talon.Util.Log(format("Drake: add wyv%d killed over the void at %s - it falls out of view", w.id, w.body.pos.tostring()))
    local i = adds.find(w)
    if (i != null) adds.remove(i)
    w.addHp = 0.0
    w.EndGrudge("killed as Drake's add")    // parked for the round: a grudge would hold the pool's slot (critic r3 H1)
    w.ReleaseCarried("killed")
    w.EndAttack()
    w.SetState(Talon.WyvernState.OFFSCREEN)          // no brain any more: the fall below moves it
    w.readyAt = 1.0e9                                 // gone for the round (the director never brings it back)
    w.body.kinematic = true
    local P = w.body.profile
    local clip = ("stunLoop" in P) ? P.stunLoop : P.flinchHeavy
    w.body.PlayClip(clip, 1.0e6)
    Talon.Sound.On("pain", w.body.model, w.voicePitch)
    falling.append({ w = w, vz = 0.0, start = Time(), z0 = w.body.pos.z })
}

::Talon.Drake.TickFalling <- function(now, dt)
{
    local T = Talon.Tuning
    local i = 0
    while (i < falling.len())
    {
        local f = falling[i]
        f.vz += T.DRAKE_ADD_FALL_GRAVITY * dt
        local p = f.w.body.pos
        f.w.body.pos = Vector(p.x, p.y, p.z - f.vz * dt)
        f.w.body.model.SetAbsOrigin(f.w.body.pos)
        if (f.z0 - f.w.body.pos.z >= T.DRAKE_ADD_FALL_DEPTH || now - f.start >= T.DRAKE_ADD_FALL_SECONDS)
        {
            f.w.body.Show(false)
            f.w.body.kinematic = false
            falling.remove(i)
            continue
        }
        i++
    }
}

// Debug / mapper test: fly one laser now (fight must be on). Talon.Drake.TestLaser("crouch")
::Talon.Drake.TestLaser <- function(kind = "jump")
{
    if (!active || dead) { Talon.Util.Log("Drake: start the fight first (Talon.Drake.Start())"); return }
    if (mode != "air") { TakeOff(); laserQueue = [kind]; return }
    BeginLaser(kind)
}

// ---------- the entrance (mapper 2026-10-08: "fly in from the sky", from the arena's open side) ----------
// Start() picks the open side, places him far out on it (DRAKE_ENTRY_DIST, DRAKE_ENTRY_ALT up: out of the arena's
// view where the map allows) and hands him these waypoints: the arena edge, a low pass over the centre (roar + a light
// shake), out the far side, one circle round the arena (DRAKE_ENTRY_RING out; skipped where it isn't clear), then the
// normal landing (StartLanding: descent, land_inplace, the quake). Immune all the way: the duel starts at touchdown.

::Talon.Drake.entrance <- null        // { pts = [Vector, ...], i = next waypoint, passAt = index of the centre pass }

// From the arena centre: the spawn point far out along direction d.
::Talon.Drake.EntryPoint <- function(d)
{
    local T = Talon.Tuning
    local a = Talon.Map.arena
    local U = Talon.Util
    local e = a.pos + d * T.DRAKE_ENTRY_DIST
    local b0 = Talon.Map.boundsMins, b1 = Talon.Map.boundsMaxs
    return Vector(U.Clamp(e.x, b0.x + 300.0, b1.x - 300.0), U.Clamp(e.y, b0.y + 300.0, b1.y - 300.0),
        U.Clamp(floorZ + T.DRAKE_ENTRY_ALT, Talon.Map.minZ, Talon.Map.maxZ - 100.0))
}

// The open side: of 24 directions, the one whose low pass across the whole arena and run-in from the spawn point are
// clear (ties: the longest clear view outward). null = none fully clear.
::Talon.Drake.OpenSide <- function(farCam = null)
{
    local T = Talon.Tuning
    local a = Talon.Map.arena
    local U = Talon.Util
    local c = Vector(a.pos.x, a.pos.y, floorZ + T.DRAKE_ENTRY_PASS_ALT)
    local best = null, bestS = -1.0, bestAny = null, bestAnyS = -1.0
    for (local k = 0; k < 24; k++)
    {
        local d = U.YawVector(k * 15.0)
        local p1 = c + d * (a.radius + T.DRAKE_ENTRY_EDGE)
        local p2 = c - d * (a.radius + T.DRAKE_ENTRY_EDGE)
        local s = U.Trace(c, p1, hitbox) + U.Trace(c, p2, hitbox) + U.Trace(EntryPoint(d), p1, hitbox)
        if (s < 2.999) continue
        s += U.Trace(c, c + d * 6000.0 + Vector(0, 0, 600.0), hitbox)          // tie-break: the most open sky that way
        if (s > bestAnyS) { bestAnyS = s; bestAny = d }
        // the cinematic's far shot sees him cross RIGHT TO LEFT (mapper 2026-10-11): his first leg's motion against the
        // camera's right (yaw - 90) must be negative
        if (farCam != null)
        {
            local e = EntryPoint(d)
            local v = (c + d * (a.radius + T.DRAKE_ENTRY_EDGE)) - e
            local f = (e + v * T.CINE_DRAKE_FAR_AIM) - farCam
            local r = U.YawVector(atan2(f.y, f.x) * 57.29578 - 90.0)
            if (v.x * r.x + v.y * r.y >= 0.0) continue
        }
        if (s > bestS) { bestS = s; best = d }
    }
    if (best == null && bestAny != null)
    {
        best = bestAny
        Talon.Util.Log("Drake: no clear side crosses the far shot right to left - the clearest side instead")
    }
    else if (best != null && farCam != null) Talon.Util.Log("Drake: the far shot sees him cross right to left")
    if (best == null) Talon.Util.Log("Drake: no clear side for the fly-in - he drops in from above the centre")
    return best
}

::Talon.Drake.BuildEntrance <- function(d)
{
    local T = Talon.Tuning
    local a = Talon.Map.arena
    local U = Talon.Util
    local c = Vector(a.pos.x, a.pos.y, floorZ + T.DRAKE_ENTRY_PASS_ALT)
    local pts = [c + d * (a.radius + T.DRAKE_ENTRY_EDGE), c, c - d * (a.radius + T.DRAKE_ENTRY_EDGE)]
    // one circle round the arena from the far side, back to the pass's start - only if every leg of it is clear
    local r = a.radius + T.DRAKE_ENTRY_RING
    local z = floorZ + T.DRAKE_ENTRY_RING_ALT
    local a0 = atan2(-d.y, -d.x)
    local ring = []
    local prev = pts[2]
    local ok = true
    for (local k = 1; k <= 11 && ok; k++)
    {
        local ang = a0 + k * 0.5236                   // 30 deg steps, counter-clockwise
        local p = Vector(a.pos.x + cos(ang) * r, a.pos.y + sin(ang) * r, z)
        if (U.Trace(prev, p, hitbox) < 1.0) ok = false
        ring.append(p)
        prev = p
    }
    if (ok) pts.extend(ring)
    Talon.Util.Log(format("Drake: flies in from yaw %.0f%s", atan2(d.y, d.x) * 57.29578, ok ? ", circles the arena once" : " (no clear ring: straight to the landing)"))
    return { pts = pts, i = 0, passAt = 1 }
}

::Talon.Drake.UpdateEntrance <- function(now, dt)
{
    local T = Talon.Tuning
    local U = Talon.Util
    local e = entrance
    local tgt = e.pts[e.i]
    local to = tgt - pos
    local l = to.Length()
    local step = T.DRAKE_ENTRY_SPEED * dt
    if (T.CINE_DRAKE_SHORT && ("Cine" in Talon) && Talon.Cine.playing) step *= T.CINE_DRAKE_FLY_SCALE      // (the short cinematic: faster)
    if (l <= step)
    {
        pos = tgt
        if (e.i == e.passAt)
        {
            Talon.Sound.On("roar", model, T.DRAKE_VOICE_PITCH)        // right over their heads
            U.Shake(Vector(pos.x, pos.y, floorZ), T.SHAKE_DRAKE_TAKEOFF)
        }
        e.i++
        if (e.i >= e.pts.len())
        {
            entrance = null
            Talon.Util.Log("Drake: the fly-in is done - landing")
            StartLanding()
        }
        return
    }
    pos = pos + to * (step / l)
    local err = U.AngleDiff(yaw, U.YawTo(pos, tgt))
    FaceTowards(tgt, T.DRAKE_ENTRY_TURN, dt)
    if (err > 20.0) SetClip("glide_left_100")                       // banking round (AngleDiff > 0: turning left)
    else if (err < -20.0) SetClip("glide_right_100")
    else SetClip((to.z < -0.25 * l) ? "glide_forward_100" : "fly_forward")
}
