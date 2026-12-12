// ============================================================
// talon/wyvern/drake_stand.nut - Drake's last stand (mapper 2026-10-11): the end of the map
//
// No health, no fight. The map calls Talon.Drake.LastStand() (a relay at the final part of the map). He flies in
// from behind drake_stand_a, dashes the wing laser A -> B, brakes, comes round, dashes it back B -> A with the
// other kind (jump / crouch, random order), keeps going past A with the blades in and falls out of sight.
//
//   markers  info_target drake_stand_a / drake_stand_b, ON the floor the humans stand on: the laser bands sit on the
//            ground under the markers (a slope between them is followed: the floor at the tip is A's to B's, linearly)
//   relays   relay_drake_stand_fall (he starts to fall), relay_drake_stand_end (out of sight: the map's ending)
//   uses     drake_model / drake_hitbox / drake_laser_l / _r (the arena fight's), the arena's laser length
//
// Nothing is killed: at the end the model is hidden (SetDrawEnabled), the think idles. The laser kills exactly as in
// the arena (LaserSweep: the swept volume against each human's real box). Bullets do nothing (no health).
// ============================================================

::Talon.Drake.stand <- null

// Debug / mapper test: Talon.Drake.LastStand()
::Talon.Drake.LastStand <- function()
{
    local T = Talon.Tuning
    if (stand != null && stand.phase != "gone") { Talon.Util.Log("Drake: the last stand is already on"); return }
    if (model == null || !model.IsValid()) model = Entities.FindByName(null, "drake_model")
    if (hitbox == null || !hitbox.IsValid()) hitbox = Entities.FindByName(null, "drake_hitbox")
    if (lasers == null) lasers = [Entities.FindByName(null, "drake_laser_l"), Entities.FindByName(null, "drake_laser_r")]
    local ma = Entities.FindByName(null, "drake_stand_a"), mb = Entities.FindByName(null, "drake_stand_b")
    if (model == null || lasers[0] == null || lasers[1] == null || ma == null || mb == null)
    {
        Talon.Util.Log("Drake: the last stand needs drake_model, drake_laser_l / _r and the markers drake_stand_a / drake_stand_b - off")
        return
    }
    // the arena fight still on (the map moved on without killing him): it ends here, quietly (no talon_drake_dead)
    if (active && !dead)
    {
        Talon.Util.Log("Drake: the last stand while the arena fight was still on - the fight ends")
        dead = true
        foreach (w in adds) { w.isAdd = false; if (w.IsActive() && w.state != Talon.WyvernState.RETREAT) w.Retreat() }
        adds = []
        Talon.Moments.EmbersOff()
        Talon.Director.SetBeat("auto")
    }
    HideLasers()
    Talon.Effects.Detach("drake_enraged")
    Talon.Effects.Detach("drake_flee")
    retreat = null                                  // (still flying off from the arena: the last stand takes him)
    if (ult != null) EndUlt(true)
    ultPending = false
    dive = null                                     // (critic 2026-10-12: no nose-down last stand after a dive)
    pitch = 0.0
    drop = null
    dropHoldUntil = 0.0
    laser = null
    laserQueue = null
    act = null
    descent = false
    entrance = null
    local a = StandFloor(ma.GetOrigin()), b = StandFloor(mb.GetOrigin())
    local span = Talon.Util.Dist2D(a, b)
    if (span < 100.0) { Talon.Util.Log("Drake: drake_stand_a and _b are on top of each other - off"); return }
    local fwd = Vector(b.x - a.x, b.y - a.y, 0.0)
    fwd = fwd * (1.0 / fwd.Length())
    local kinds = ["jump", "crouch"]
    if (RandomInt(0, 1) == 0) kinds.reverse()
    local len = (("arena" in Talon.Map) && ("laserLen" in Talon.Map.arena)) ? Talon.Map.arena.laserLen : T.DRAKE_STAND_LASER_LEN
    stand = { a = a, b = b, span = span, fwd = fwd, kinds = kinds, pass = 0, phase = "approach", phaseStart = Time(),
              len = len, travelled = 0.0, tip = null, start = Time(), kills = 0, fallAt = null, vz = 0.0, runout = 0.0 }
    // he comes in from behind A (beyond the far end of pass 1), high, and lines up
    local e = a - fwd * T.DRAKE_STAND_RUNIN
    pos = Vector(e.x, e.y, a.z + T.DRAKE_STAND_ENTRY_ALT)
    yaw = atan2(fwd.y, fwd.x) * 57.29578
    mode = "air"
    curClip = ""
    SetClip("glide_forward_100")
    Place()
    model.SetDrawEnabled(true)
    ApplyScale()
    if (hitbox != null) hitbox.SetHealth(T.HITBOX_HEALTH)
    Talon.Util.Log(format("Drake: the last stand - %.0f units A -> B and back (%s then %s), arms reach %.0f to each side",
        span, kinds[0], kinds[1], len * cos(T.DRAKE_LASER_SWEEP * 0.0174533)))
    EntFire("relay_drake_stand", "Trigger", "", 0.0, null)         // (after the log line: the gate splits the fight off there)
    Talon.Sound.On("roar", model, T.DRAKE_VOICE_PITCH)
    model.ValidateScriptScope()
    model.GetScriptScope().TalonDrakeThink <- function() { return Talon.Drake.Think() }
    AddThinkToEnt(model, "TalonDrakeThink")
    lastThink = Time()
}

// a marker's floor: the ground right under it (a marker a little above the floor still counts)
::Talon.Drake.StandFloor <- function(p)
{
    local z = Talon.Fire.GroundZ(Vector(p.x, p.y, p.z + 16.0))
    return Vector(p.x, p.y, (fabs(z - p.z) <= 96.0) ? z : p.z)
}

// one pass: from -> to (pass 0 = A -> B, pass 1 = B -> A)
::Talon.Drake.StandEnds <- function(S)
{
    return (S.pass == 0) ? [S.a, S.b, S.fwd] : [S.b, S.a, S.fwd * -1.0]
}

// the floor under the tip, d along the pass: the two markers' floors, linearly
::Talon.Drake.StandFloorAt <- function(S, d)
{
    local e = StandEnds(S)
    local f = Talon.Util.Clamp(d / S.span, 0.0, 1.0)
    return e[0].z + (e[1].z - e[0].z) * f
}

// the wind-up of a pass: the laser armed at its start (the scream, the beams on); rate = the clip's playback speed
::Talon.Drake.StandWindup <- function(S, e, kind, pyaw, rate)
{
    local T = Talon.Tuning
    local band = LaserBand(kind)
    laser = { kind = kind, phase = "windup", yaw = pyaw, fwd = e[2], len = S.len, band = band, kills = 0, killed = {}, stand = true }
    S.tip = Vector(e[0].x, e[0].y, band[0])
    curClip = ""
    SetClip("air_dash_start")
    if ("SetPlaybackRate" in model) model.SetPlaybackRate(rate)
    PlaceLasers(S.tip)
    foreach (b in lasers) EntFireByHandle(b, "Enable", "", 0.0, null, null)
    Talon.Sound.On("scream", model, T.DRAKE_VOICE_PITCH)
}

// the dash of a pass starts: the blades sound as he starts flying
::Talon.Drake.StandDash <- function(S)
{
    local T = Talon.Tuning
    S.phase = "dash"
    S.travelled = 0.0
    laser.phase = "dash"
    curClip = ""
    SetClip("air_dash_loop")
    if (T.DRAKE_LASER_SOUND != "") EmitSoundEx({ sound_name = T.DRAKE_LASER_SOUND, entity = model, sound_level = 100, volume = 1 })
}

::Talon.Drake.StandThink <- function(now, dt)
{
    local T = Talon.Tuning
    local S = stand
    if (S.phase == "gone") return 5.0
    if (hitbox != null && hitbox.IsValid()) hitbox.SetHealth(T.HITBOX_HEALTH)     // no health: never breaks
    if (S.phase != "fall") Talon.Wash.Update("drake", pos, T.WASH_PARTICLE_DRAKE, T.WASH_BELOW_DRAKE)
    else Talon.Wash.Off("drake")
    local e = StandEnds(S)
    local kind = S.kinds[S.pass]
    local pyaw = atan2(e[2].y, e[2].x) * 57.29578
    if (S.phase == "approach")
    {
        // to the start of the pass at the kind's altitude, facing along it (pass 2: brakes past B, comes round)
        floorZ = e[0].z
        local fly = floorZ + ((kind == "crouch") ? T.DRAKE_LASER_FLY_HIGH : T.DRAKE_LASER_FLY_LOW)
        local goal = Vector(e[0].x, e[0].y, fly) - e[2] * T.DRAKE_LASER_BODY_BEHIND
        local to = goal - pos
        local l = to.Length()
        FaceYaw(pyaw, T.DRAKE_TURN_RATE, dt)
        if (l < 10.0 && fabs(Talon.Util.AngleDiff(yaw, pyaw)) < 5.0)
        {
            pos = goal
            yaw = pyaw
            S.phase = "windup"
            S.phaseStart = now
            StandWindup(S, e, kind, pyaw, T.DRAKE_LASER_WINDUP_RATE)                     // (a quicker wind-up)
            return -1
        }
        local spd = T.DRAKE_LASER_APPROACH_SPEED
        if (l > 0.0) pos = pos + to * (((l < spd * dt) ? l : spd * dt) / l)
        SetClip(FlyClip(to))
        return -1
    }
    if (S.phase == "windup")
    {
        yaw = pyaw
        if (now - S.phaseStart >= Clip("air_dash_start").dur / Talon.Tuning.DRAKE_LASER_WINDUP_RATE) StandDash(S)
        return -1
    }
    if (S.phase == "dash")
    {
        // (a script error cleared the laser - Think's catch: the pass ends here)
        if (laser == null) { HideLasers(); S.phase = (S.pass == 0) ? "brake" : "runout"; S.phaseStart = now; S.runout = 0.0; return -1 }
        // the tip runs the whole pass; the floor (and with it the band and his height) follows the markers' slope
        local step = T.DRAKE_STAND_SPEED * dt
        if (S.travelled + step > S.span) step = S.span - S.travelled
        S.travelled += step
        floorZ = StandFloorAt(S, S.travelled)
        laser.band = LaserBand(kind)
        local t0 = S.tip
        local t1 = Vector(t0.x + e[2].x * step, t0.y + e[2].y * step, laser.band[0])
        S.tip = t1
        local fly = floorZ + ((kind == "crouch") ? T.DRAKE_LASER_FLY_HIGH : T.DRAKE_LASER_FLY_LOW)
        pos = Vector(t1.x, t1.y, fly) - e[2] * T.DRAKE_LASER_BODY_BEHIND
        PlaceLasers(t1)
        LaserSweep(t0, t1)
        Talon.Effects.Follow("laser", T.FX_LASER_TRAIL, Vector(t1.x, t1.y, floorZ))      // sand kicked up under the tip
        if (S.travelled >= S.span)
        {
            HideLasers()
            S.kills += laser.kills
            Talon.Util.Log(format("Drake: last stand pass %d done (%s, %d killed)", S.pass + 1, kind, laser.kills))
            laser = null
            S.phaseStart = now
            curClip = ""
            if (S.pass == 0)
            {
                S.pass = 1
                S.phase = "turn"
                S.turnFrom <- Vector(pos.x, pos.y, pos.z)
                S.turnYaw0 <- yaw
                S.turnWound <- false
                SetClip("air_dash_stop")
                if ("SetPlaybackRate" in model) model.SetPlaybackRate(Clip("air_dash_stop").dur / (T.DRAKE_STAND_TURN * 0.5))
            }
            else
            {
                S.phase = "runout"; S.runout = 0.0; SetClip("glide_forward_100")      // blades in, keeps going
                Talon.Util.OneShotParticle(T.FX_LAST_STAND_SHOCK, Vector(pos.x, pos.y, pos.z), 3.0)    // the shockwave as they go in
            }
        }
        return -1
    }
    if (S.phase == "turn")
    {
        // round and back to B (first half), the wind-up (second half), then the dash - DRAKE_STAND_TURN s in all
        local f = (now - S.phaseStart) / T.DRAKE_STAND_TURN
        floorZ = e[0].z
        local fly = floorZ + ((kind == "crouch") ? T.DRAKE_LASER_FLY_HIGH : T.DRAKE_LASER_FLY_LOW)
        local goal = Vector(e[0].x, e[0].y, fly) - e[2] * T.DRAKE_LASER_BODY_BEHIND
        local h = Talon.Util.Clamp(f * 2.0, 0.0, 1.0)
        local k = h * h * (3.0 - 2.0 * h)
        local side = Talon.Util.YawVector(pyaw + 90.0)
        pos = S.turnFrom + (goal - S.turnFrom) * k + side * (sin(h * 3.14159) * T.DRAKE_STAND_TURN_ARC)
        yaw = S.turnYaw0 + Talon.Util.AngleDiff(S.turnYaw0, pyaw) * k
        if (f >= 0.5 && !S.turnWound)
        {
            S.turnWound = true
            pos = goal
            yaw = pyaw
            StandWindup(S, e, kind, pyaw, Clip("air_dash_start").dur / (T.DRAKE_STAND_TURN * 0.5))
        }
        if (f >= 1.0) { pos = goal; yaw = pyaw; StandDash(S) }
        return -1
    }
    if (S.phase == "brake")
    {
        local f = (now - S.phaseStart) / Clip("air_dash_stop").dur
        pos = pos + e[2] * (T.DRAKE_STAND_SPEED * dt * Talon.Util.Clamp(1.0 - f * 2.0, 0.0, 1.0))
        if (f >= 1.0) { S.pass = 1; S.phase = "approach"; S.phaseStart = now; curClip = "" }
        return -1
    }
    if (S.phase == "runout")
    {
        // past A at full speed, sinking a little, then the death hit
        local step = T.DRAKE_STAND_SPEED * dt
        S.runout += step
        pos = pos + e[2] * step - Vector(0, 0, T.DRAKE_STAND_SINK * dt)
        if (S.runout >= T.DRAKE_STAND_RUNOUT)
        {
            S.phase = "fall"
            S.phaseStart = now
            S.vz = 0.0
            S.fallAt = Vector(pos.x, pos.y, pos.z)
            curClip = ""
            SetClip("fall_death_hit")
            Talon.Sound.On("pain", model, T.DRAKE_VOICE_PITCH - 10)
            EntFire("relay_drake_stand_fall", "Trigger", "", 0.0, null)
            // the dust plume at the lip he went over: from A out along his run, the first spot the ground falls away
            local lip = null
            for (local dd = 0.0; dd <= T.DRAKE_STAND_RUNOUT + 400.0; dd += 64.0)
            {
                local q = S.a + e[2] * dd
                local g = Talon.Fire.GroundZ(Vector(q.x, q.y, S.a.z + 64.0))
                if (S.a.z - g > T.FX_LIP_DROP) { lip = Vector(q.x, q.y, S.a.z); break }
            }
            if (lip != null) Talon.Util.OneShotParticle(T.FX_LAST_STAND_PLUME, lip, 5.0)
            local g = Talon.Fire.GroundZ(pos)
            if (pos.z - g < T.DRAKE_STAND_FALL_DEPTH)
                Talon.Util.Log(format("Drake: WARNING the last stand's fall lands on ground %.0f below him (not out of sight) - put drake_stand_a nearer the edge", pos.z - g))
            Talon.Util.Log("Drake: the last stand ends - he falls")
        }
        return -1
    }
    if (S.phase == "fall")
    {
        // forward momentum dying away, gravity: out of sight below A's floor
        if (now - S.phaseStart >= Clip("fall_death_hit").dur && curClip == "fall_death_hit") SetClip("fall_death_loop")
        local keep = Talon.Util.Clamp(1.0 - (now - S.phaseStart) / 3.0, 0.0, 1.0)
        S.vz += T.DRAKE_FALL_GRAVITY * dt
        pos = pos + e[2] * (T.DRAKE_STAND_SPEED * keep * dt) - Vector(0, 0, S.vz * dt)
        yaw += 25.0 * dt                                // a slow roll of the body as he goes
        if (pos.z < S.a.z - T.DRAKE_STAND_FALL_DEPTH || now - S.phaseStart > 12.0)
        {
            S.phase = "gone"
            model.SetDrawEnabled(false)                // hidden, never killed
            Talon.Wash.Off("drake")
            EntFire("relay_drake_stand_end", "Trigger", "", 0.0, null)
            Talon.Util.Log(format("Drake: the last stand is over (%.1f s, %d killed)", now - S.start, S.kills))
        }
        return -1
    }
    return -1
}

// the stand owns him while it runs (outermost: after drake.nut / drake2.nut)
::Talon.Drake._ThinkInnerPreStand <- Talon.Drake.ThinkInner
::Talon.Drake.ThinkInner <- function()
{
    if (stand == null) return _ThinkInnerPreStand()
    local now = Time()
    local dt = Talon.Util.Clamp(now - lastThink, 0.0, 0.1)
    lastThink = now
    if (fireballs.len() > 0) TickFireballs(dt)            // (critic 2026-10-11: in-flight fireballs / falling adds froze)
    if (falling != null && falling.len() > 0) TickFalling(now, dt)
    local r = StandThink(now, dt)
    Place()
    return r
}
