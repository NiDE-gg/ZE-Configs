// =============================================================================
// Movement.nut - each class's movement add-on (the rogues have the double
// jump - see cfg.doubleJump in MapManager.nut; everyone else has one of these).
// Included by MapManager.nut; UpdateMovement runs every frame per player, right
// after the jump / double-jump handling in UpdateAnimation.
//
// A class sets it up with `movement = { type = ..., numbers... }` (and names
// it with movementName / movementDesc - the player is told on spawn). Set
// `enabled = false` in a class's table to switch it off for that class (e.g.
// on a map where it lets players skip a section), or turn them all off/on live:
//     ent_fire mapmanager callscriptfunction DC_MovementOff
//     ent_fire mapmanager callscriptfunction DC_MovementOn
//
//   type            class               control                  what it does
//   hover           human/zombie mage   hold Space in the air    float in place for up to `time` s per jump (refills on landing)
//   feather_fall    human_heal_mage     hold Space while falling fall no faster than `maxFall`
//   ground_pound    human_barbarian     crouch while falling     dive down; landing shoves zombies within `radius` away (no damage)
//   momentum        human_knight        keep running             builds up to +`max` speed over `rampTime` s; stopping or attacking resets it
//   disengage       human_ranger        jump while holding S     a big leap backwards
//   war_cry         zombie_warrior      R                        he and zombies within `radius` run x`speed` for `duration` s
//   flight          human_druid_eagle   Space again in the air   fly where they look while Space is held (`time` s a flight, glide down after, `cooldown` s rest)
//   crescendo       human_goth          Space in the air         (2026-12-11) a wave of music, zombies stunned (GothCrescendo - unlockclasses.nut)
//   wall_jump       human_ninja         Space in the air by a wall  (2026-12-10) kick off the wall: up, and away from it - `jumps` before landing
//
// (Grappling hooks are a map-zone feature for everyone now - see Zones.nut.)
//   bone_swap       zombie_necromancer  R                        swap places with his skeleton nearest the crosshair (see StartBoneSwap)
//   play_dead       zombie_minion       R                        collapse into a bone pile (frozen, no knife) for up to `time` s; R again to get up
//   scurry          (unused)            crouch                   moves at full speed while crouched
//
// Sounds are the class's "movement" (and "movementLand") entries in Sounds.nut.
// =============================================================================

DungeonCartoon.MovementOn <- true

::DC_MovementOn  <- function() { DungeonCartoon.MovementOn = true;  ClientPrint(null, DC_PRINT_CHAT, "\x0766FF66Movement add-ons: ON.") }
::DC_MovementOff <- function() { DungeonCartoon.MovementOn = false; ClientPrint(null, DC_PRINT_CHAT, "\x0766FF66Movement add-ons: OFF.") }

function DungeonCartoon::StopMoveFx(data)
{
    if (data.moveFx != null && data.moveFx.IsValid())
        data.moveFx.Kill()
    data.moveFx = null
}

// ------------------------------------------------------------------------------------------------- flight (round 25)
// The Druid's Eagle (the user: "the owl or bird form should be able to fly a bit like noclip just not through objects").
// In the air, press Space again to take off; hold it to keep flying: W / S / A / D fly where they look (up and down too,
// like noclip), Ctrl straight down, nothing pressed - hang in the air. MOVETYPE_FLY while it lasts (no gravity: their
// own game carries the velocity, and the world still blocks them - as a flown grapple pull, Zones.nut), set again only
// when it's off by `resend` (every change is a correction a lagging player feels).
// (round 26 - the user: "once it looses flight allow it to feather fall down ... a client timer for when the drop happens
// and increase flight by 8 seconds but also put a longer cooldown ... and lag compensation")
//   A take-off starts a FLIGHT: `time` s of flapping in all. Letting go of Space glides (falls no faster than
//   `glideFall`; Ctrl: drop) and Space flies again while time is left; when it runs out she glides down. Landing ends
//   the flight and the wings rest `cooldown` s (kept by userid: a form switch doesn't skip it). A bar with the seconds
//   left is on her screen the whole flight.
//   Lag: the server steers her for where she looks, but that reaches her a ping late - so it steers for where she'll be
//   looking by then (her turning speed, as the camera measures it, times her ping - capped at `leadMax` degrees).
DC_Keep("Flying", {})         // entindex -> true while their movetype is the flight's (put back if their class changes mid-flight)
DC_Keep("Climbing", {})       // (round 47) entindex -> true while the Spider's climb has them on MOVETYPE_FLY (put back the same way)
DC_Keep("FlightReadyAt", {})  // userid -> when their wings have rested

function DungeonCartoon::Flight(data, buttons, pressed, onGround, wasOnGround, m, dt)
{
    local h   = data.player
    local now = Time()
    if (!("flyLeft" in data))
    {
        data.flyLeft    <- m.time
        data.flying     <- false
        data.flySession <- false
        data.flyMsgAt   <- 0.0
        data.flyHudAt   <- 0.0
    }
    if (data.flying)
    {
        if (!(buttons & IN_JUMP) || data.flyLeft <= 0.0 || data.hooking || data.dying)
        {
            DungeonCartoon.FlightEnd(data, data.flyLeft <= 0.0)
            return
        }
        if (!("endless" in m))   // (2026-12-10: the Vampire's bat - no limit, it drains health instead)
        {
            data.flyLeft -= dt
            DungeonCartoon.FlightHud(data, m, now)
        }
        DungeonCartoon.FlightSteer(data, buttons, m, dt)
        return
    }
    if (data.flySession)
    {
        if (onGround || data.dying)
        {
            DungeonCartoon.FlightLand(data, m)
            return
        }
        // gliding down (Ctrl: drop)
        local v = h.GetAbsVelocity()
        if (!(buttons & IN_DUCK) && v.z < -m.glideFall)
            h.SetAbsVelocity(Vector(v.x, v.y, -m.glideFall))
        if ((pressed & IN_JUMP) && data.flyLeft >= m.minStart && !data.hooking)
            DungeonCartoon.FlightStart(data, m)
        if (!("endless" in m))
            DungeonCartoon.FlightHud(data, m, now)
        return
    }
    if (onGround)
        return
    if (!wasOnGround && (pressed & IN_JUMP) && !data.hooking)
    {
        local ra = DungeonCartoon.FlightReadyAt
        if ((data.userid in ra) && now < ra[data.userid])
        {
            if (now >= data.flyMsgAt)
            {
                data.flyMsgAt = now + 1.0
                DungeonCartoon.CenterMsg(h, format("Your wings are resting - %ds", (ra[data.userid] - now + 0.99).tointeger()), 1.0)
            }
            return
        }
        data.flySession = true
        data.flyLeft    = m.time
        DungeonCartoon.FlightStart(data, m)
    }
}

function DungeonCartoon::FlightStart(data, m)
{
    local h = data.player
    data.flying = true
    DungeonCartoon.Flying[h.entindex()] <- true
    h.SetMoveType(4, 0) // MOVETYPE_FLY
    local v = h.GetAbsVelocity()
    h.SetAbsVelocity(Vector(v.x, v.y, m.lift)) // (a flap up to start)
    DungeonCartoon.ForceAnimation(h, "jump_start")
    DungeonCartoon.PlayRoleSound(data.cfg, "movement", h)
    if (m.particle != null)
        DungeonCartoon.Fx(h.GetOrigin(), m.particle, 0.5)
}

// Where she wants to go: W / S / A / D on where she looks - ahead by her ping (see the header) - and Ctrl down.
function DungeonCartoon::FlightSteer(data, buttons, m, dt)
{
    local h   = data.player
    local ang = h.EyeAngles()
    local lag = ("pingAvg" in data) ? DungeonCartoon.CameraPing(data) : 0.0
    local dp  = (("pitchVel" in data) ? data.pitchVel : 0.0) * lag
    local dy  = (("yawVel" in data) ? data.yawVel : 0.0) * lag
    if (dp > m.leadMax) dp = m.leadMax
    else if (dp < -m.leadMax) dp = -m.leadMax
    if (dy > m.leadMax) dy = m.leadMax
    else if (dy < -m.leadMax) dy = -m.leadMax
    local pitch = ang.x + dp
    if (pitch > 89.0) pitch = 89.0
    else if (pitch < -89.0) pitch = -89.0
    local yaw = ang.y + dy
    local f = 0.0
    local s = 0.0
    if (buttons & IN_FORWARD)   f += 1.0
    if (buttons & IN_BACK)      f -= 1.0
    if (buttons & IN_MOVERIGHT) s += 1.0
    if (buttons & IN_MOVELEFT)  s -= 1.0
    local y    = yaw * 0.01745329
    local want = QAngle(pitch, yaw, 0).Forward() * f + Vector(sin(y), -cos(y), 0) * s
    if (buttons & IN_DUCK)
        want.z -= 1.0
    local len = want.Length()
    want = (len > 0.001) ? want * (m.speed / len) : Vector(0, 0, 0)
    local v = h.GetAbsVelocity()
    local k = m.accel * dt
    if (k > 1.0)
        k = 1.0
    local nv = v + (want - v) * k
    if ((want - v).Length() > m.resend)
        h.SetAbsVelocity(nv)
    else if (len <= 0.001 && v.Length() > 1.0)
        h.SetAbsVelocity(Vector(0, 0, 0))   // (hanging still: no slow drift)
}

// Her flight's time on her screen: a bar and the seconds left (a few times a second).
function DungeonCartoon::FlightHud(data, m, now)
{
    if (now < data.flyHudAt)
        return
    data.flyHudAt = now + 0.25
    local n   = (data.flyLeft / m.time * 20.0 + 0.5).tointeger()
    if (n < 0) n = 0
    if (n > 20) n = 20
    local bar = ""
    for (local i = 0; i < 20; i++)
        bar += (i < n) ? "|" : "."
    local left = (data.flyLeft > 0.0) ? (data.flyLeft + 0.99).tointeger() : 0
    local tail = data.flying ? "" : ((left > 0) ? "   gliding - Space: fly" : "   gliding down")
    DungeonCartoon.CenterMsg(data.player, "FLIGHT [" + bar + "] " + left + "s" + tail, 0.5)
}

// Stopped flapping (let go of Space, out of time, a grapple): walking again - still gliding until she lands.
function DungeonCartoon::FlightEnd(data, tired)
{
    data.flying = false
    local h = data.player
    if (h != null && h.IsValid())
    {
        if (h.entindex() in DungeonCartoon.Flying)
            delete DungeonCartoon.Flying[h.entindex()]
        if (!(("grappleFly" in data) && data.grappleFly))
            h.SetMoveType(2, 0) // MOVETYPE_WALK (a grapple's own pull keeps its FLY)
        if (tired)
        {
            data.flyHudAt = Time() + 1.5
            DungeonCartoon.CenterMsg(h, "Your wings are tired - gliding down", 1.5)
        }
    }
}

// Landed: the flight is over - the wings rest.
function DungeonCartoon::FlightLand(data, m)
{
    if (data.flying)
        DungeonCartoon.FlightEnd(data, false)
    data.flySession = false
    data.flyLeft    = m.time
    DungeonCartoon.FlightReadyAt[data.userid] <- Time() + m.cooldown
    local h = data.player
    if (h != null && h.IsValid() && m.cooldown > 0.0)   // (b1, later: the Vampire's bat has no rest - it lands a Vampire)
        DungeonCartoon.CenterMsg(h, "Landed - your wings rest for " + m.cooldown.tointeger() + "s", 1.5)
}

// (round 47 - the user: after the Spider "insane glide movement speed ... the climb stuff attached ... the gravity, noclip
// feeling floating") a class set up with no climb / flight of its own: anything of the last one's put back at once -
// off the wall registry, MOVETYPE_WALK again, its speed not carried on (SetupPlayer calls it)
function DungeonCartoon::MoveReset(h, cfg)
{
    if (h == null || !h.IsValid())
        return
    local k = h.entindex()
    local t = (("movement" in cfg) && cfg.movement != null && ("type" in cfg.movement)) ? cfg.movement.type : null
    local was = false
    if ((k in DungeonCartoon.Climbing) && t != "wall_climb")
    {
        delete DungeonCartoon.Climbing[k]
        was = true
    }
    if ((k in DungeonCartoon.Flying) && t != "flight")
    {
        delete DungeonCartoon.Flying[k]
        was = true
    }
    if (was && h.GetMoveType() == 4)
    {
        h.SetMoveType(2, 0)
        local v = h.GetAbsVelocity()
        h.SetAbsVelocity(Vector(0, 0, (v.z < 0.0) ? v.z : 0.0))
    }
}

function DungeonCartoon::UpdateMovement(data, buttons, pressed, onGround, wasOnGround)
{
    DungeonCartoon.MoveSafety(data)
    local cfg = data.cfg
    if (!DungeonCartoon.MovementOn || !("movement" in cfg) || cfg.movement == null)
        return
    return DungeonCartoon.UpdateMovementOn(data, buttons, pressed, onGround, wasOnGround)
}

// (round 47) every think - PlayerThink runs it with the zombie powers off too: a flight or a climb left behind goes
function DungeonCartoon::MoveSafety(data)
{
    // (round 47 - the user: 11 ms a tick at 64 players - every engine call counts) nobody flying or climbing anywhere:
    // nothing left behind to put back (it asked entindex / IsValid four times a player a tick for this)
    if (DungeonCartoon.Flying.len() == 0 && DungeonCartoon.Climbing.len() == 0)
        return
    // (round 25: a class change mid-flight - a Druid's form switch, infected - leaves the flight's movetype behind)
    if (data.player != null && data.player.IsValid() && (data.player.entindex() in DungeonCartoon.Flying) && !(("flying" in data) && data.flying))
    {
        delete DungeonCartoon.Flying[data.player.entindex()]
        if (!data.hooking)
            data.player.SetMoveType(2, 0)
    }
    // (round 47 - the user: "the spider gives some random gravity, and if you pick a new character you go super fast") the
    // same for the Spider's climb: a class change (or movement add-ons off) mid-climb left its MOVETYPE_FLY and velocity
    if (data.player != null && data.player.IsValid() && (data.player.entindex() in DungeonCartoon.Climbing)
        && !(DungeonCartoon.MovementOn && data.moveActive && ("movement" in data.cfg) && data.cfg.movement != null
             && ("type" in data.cfg.movement) && data.cfg.movement.type == "wall_climb"))
    {
        delete DungeonCartoon.Climbing[data.player.entindex()]
        data.moveActive = false
        if ("climbWant" in data)
            data.climbWant = null   // (a new class's record has none)
        if (!data.hooking && data.player.GetMoveType() == 4)
        {
            data.player.SetMoveType(2, 0)
            local v = data.player.GetAbsVelocity()
            data.player.SetAbsVelocity(Vector(0, 0, (v.z < 0.0) ? v.z : 0.0))   // (the climb's speed doesn't carry on)
        }
    }
}

function DungeonCartoon::UpdateMovementOn(data, buttons, pressed, onGround, wasOnGround)
{
    local cfg = data.cfg

    local m = cfg.movement
    if (("enabled" in m) && !m.enabled)
        return

    local h   = data.player
    local now = Time()
    local dt  = now - data.moveLastT
    data.moveLastT = now
    if (dt > 0.1)
        dt = 0.1
    else if (dt < 0.0)
        dt = 0.0

    local t = m.type

    // (round 36 - the Wraith: "permanent floating") `slowFall`: in the air it never falls faster than this - it drifts
    // down, so it never takes fall damage - whatever else its movement does (its Space hover too)
    if (("slowFall" in m) && !onGround && !data.hooking)
    {
        local fv = h.GetAbsVelocity()
        if (fv.z < -m.slowFall)
            h.SetAbsVelocity(Vector(fv.x, fv.y, -m.slowFall))
    }

    // (round 46) the Spider's Wall Climb
    if (t == "wall_climb")
    {
        DungeonCartoon.SpiderClimb(data, buttons, pressed, onGround, m, dt, now)
        return
    }

    // the Plant Warrior's Pole Vault (Heroes.nut)
    if (t == "pole_vault")
    {
        DungeonCartoon.PoleVault(data, buttons, pressed, onGround, wasOnGround, m)
        return
    }

    // the Avian's wings (Heroes.nut)
    if (t == "wings")
    {
        DungeonCartoon.HeroWings(data, buttons, pressed, onGround, wasOnGround, m)
        return
    }

    // (2026-12-11) Nightshade's Crescendo: Space in the air (GothCrescendo - unlockclasses.nut)
    if (t == "crescendo")
    {
        if (!onGround && !wasOnGround && (pressed & IN_JUMP) && !data.hooking)
            DungeonCartoon.GothCrescendo(data, m)
        return
    }

    // (2026-12-10) the Magical Girl's Sparkle Step: Space in the air - a blink forward (MagicalStep - unlockclasses.nut)
    if (t == "sparkle_step")
    {
        if (!onGround && !wasOnGround && (pressed & IN_JUMP) && !data.hooking)
            DungeonCartoon.MagicalStep(data, m)
        return
    }

    // ...and the Ninja's Wall Jump: Space in the air with a wall within `reach` (where he moves, then ahead, the sides,
    // behind) - up, and pushed off along the wall's face
    if (t == "wall_jump")
    {
        if (onGround)
        {
            data.wallJumps <- m.jumps
            return
        }
        if (wasOnGround || !(pressed & IN_JUMP) || data.hooking)
            return
        if (!("wallJumps" in data))
            data.wallJumps <- m.jumps
        if (data.wallJumps <= 0)
            return
        local o = h.GetOrigin()
        local v = h.GetAbsVelocity()
        local yaw = h.EyeAngles().y * 0.01745329
        local f = Vector(cos(yaw), sin(yaw), 0), r = Vector(sin(yaw), -cos(yaw), 0)
        local dirs = [f, r, f * -1.0, r * -1.0]
        local mv = Vector(v.x, v.y, 0)
        if (mv.Length() > 60.0)
        {
            mv.Norm()
            dirs.insert(0, mv)
        }
        local n = null
        foreach (dv in dirs)
        {
            n = DungeonCartoon.ClimbWall(h, o, dv, 36.0, 16.0 + m.reach)   // (the Spider's wall look - its face's normal)
            if (n != null)
                break
        }
        if (n == null)
            return
        data.wallJumps--
        h.SetAbsVelocity(Vector(n.x * m.push + v.x * 0.4, n.y * m.push + v.y * 0.4, m.up))
        DungeonCartoon.ForceAnimation(h, "jump_start")
        DungeonCartoon.PlayRoleSound(data.cfg, "movement", h)
        DungeonCartoon.Fx(o + Vector(0, 0, 36) - n * 16.0, m.particle, 0.5)
        return
    }

    // the Druid's Eagle (round 25)
    if (t == "flight")
    {
        DungeonCartoon.Flight(data, buttons, pressed, onGround, wasOnGround, m, dt)
        return
    }

    // ------------------------------------------------------ forced march
    // Faster while no zombie is near (checked a few times a second).
    if (t == "forced_march")
    {
        if (!("marchCheckAt" in data))
        {
            data.marchCheckAt <- 0.0
            data.marching     <- false
            data.marchMult    <- m.speed
        }
        if (now < data.marchCheckAt)
            return
        data.marchCheckAt = now + m.check
        local clear = true
        local sd = DungeonCartoon.SnapRec(h)   // (round 49: the zombies near from this frame's snapshot)
        if (sd != null && sd.sAlive)
        {
            local r2 = m.radius * m.radius
            foreach (d in DungeonCartoon.Snap.zombies)
                if (DungeonCartoon.SnapDist2(d, sd.sOrg) <= r2)
                {
                    clear = false
                    break
                }
        }
        else for (local o = null; o = Entities.FindByClassnameWithin(o, "player", h.GetOrigin(), m.radius); )
        {
            if (o.IsAlive() && o.GetTeam() == DC_ZOMBIE_TEAM)
            {
                clear = false
                break
            }
        }
        if (clear != data.marching)
        {
            data.marching  = clear
            data.marchMult = m.speed
            DungeonCartoon.RefreshBaseSpeed(data)
            if (clear)
            {
                DungeonCartoon.Fx(h.GetOrigin() + Vector(0, 0, 4), m.particle, 0.8)
                DungeonCartoon.PlayRoleSound(cfg, "movement", h)
            }
        }
        return
    }

    // ------------------------------------------------------------ hover
    if (t == "hover")
    {
        // One hover (up to `time` s), then `cooldown` s before the next - no
        // floating forever by jumping again and again.
        local now = Time()
        if (!("hoverReadyAt" in data))
            data.hoverReadyAt <- 0.0
        if (onGround)
        {
            data.hoverLeft = m.time
            if (data.moveActive)
            {
                data.moveActive = false
                DungeonCartoon.StopMoveFx(data)
                data.hoverReadyAt = now + (("cooldown" in m) ? m.cooldown : 0.0)
            }
            return
        }

        local v = h.GetAbsVelocity()
        if (!data.moveActive && now < data.hoverReadyAt)
        {
            if ((pressed & IN_JUMP) && (!("hoverMsgAt" in data) || now >= data.hoverMsgAt))
            {
                data.hoverMsgAt <- now + 1.0
                DungeonCartoon.CenterMsg(h, format("Hover recharging (%.0fs)", ceil(data.hoverReadyAt - now)), 1.0)
            }
            return
        }
        if ((buttons & IN_JUMP) && data.hoverLeft > 0.0 && v.z <= 0.0)
        {
            if (!data.moveActive)
            {
                data.moveActive = true
                data.moveFx     = DungeonCartoon.FxOn(h, m.particle, 30.0)
                DungeonCartoon.PlayRoleSound(cfg, "movement", h)
            }

            h.SetAbsVelocity(Vector(v.x, v.y, 0.0))
            data.hoverLeft -= dt
        }
        else if (data.moveActive)
        {
            data.moveActive = false
            DungeonCartoon.StopMoveFx(data)
            data.hoverReadyAt = now + (("cooldown" in m) ? m.cooldown : 0.0)
            data.hoverLeft = 0.0 // (used - the rest of this jump's float is gone)
        }
        return
    }

    // ------------------------------------------------------- the eagles (round 47: the LOTR mode's Gandalf - Space in the air)
    // (the user: "Gandalf space ... something more unique to LOTR") Space in the air: a great eagle swoops him up and
    // forward (a white flash of its wings), then he glides down slowly for `glide` s; `cooldown` s to the next.
    if (t == "eagle_lift")
    {
        if (!("eagleReadyAt" in data))
        {
            data.eagleReadyAt <- 0.0
            data.eagleGlideUntil <- 0.0
        }
        if (onGround)
        {
            data.eagleGlideUntil = 0.0
            return
        }
        local v = h.GetAbsVelocity()
        if (now < data.eagleGlideUntil)
        {
            if (v.z < -m.glideFall)
                h.SetAbsVelocity(Vector(v.x, v.y, -m.glideFall))
            return
        }
        if (!(pressed & IN_JUMP))
            return
        if (now < data.eagleReadyAt)
        {
            if (!("eagleMsgAt" in data) || now >= data.eagleMsgAt)
            {
                data.eagleMsgAt <- now + 1.0
                DungeonCartoon.CenterMsg(h, format("The Eagles: %ds", (data.eagleReadyAt - now + 0.99).tointeger()), 1.0)
            }
            return
        }
        data.eagleReadyAt = now + m.cooldown
        data.eagleGlideUntil = now + m.glide
        local f = QAngle(0, h.EyeAngles().y, 0).Forward()
        h.SetAbsVelocity(Vector(f.x * m.speed, f.y * m.speed, m.up))
        DungeonCartoon.Fx(h.GetOrigin() + Vector(0, 0, 40), m.particle, 1.0)
        if ("BossGlow" in DungeonCartoon)
            DungeonCartoon.BossGlow(h.GetOrigin() + Vector(0, 0, 90), m.color, 1.6, 0.4, 200)
        DungeonCartoon.PlayRoleSound(cfg, "movement", h)
        DungeonCartoon.CenterMsg(h, "THE EAGLES!", 1.0)
        return
    }

    // ------------------------------------------------------- feather fall
    if (t == "feather_fall")
    {
        local v = h.GetAbsVelocity()
        if (!onGround && (buttons & IN_JUMP) && v.z < -m.maxFall)
        {
            h.SetAbsVelocity(Vector(v.x, v.y, -m.maxFall))
            if (!data.moveActive)
            {
                data.moveActive = true
                data.moveFx     = DungeonCartoon.FxOn(h, m.particle, 30.0)
                DungeonCartoon.PlayRoleSound(cfg, "movement", h)
            }
        }
        else if (data.moveActive && (onGround || !(buttons & IN_JUMP)))
        {
            data.moveActive = false
            DungeonCartoon.StopMoveFx(data)
        }
        return
    }

    // ------------------------------------------------------- ground pound
    if (t == "ground_pound")
    {
        if (onGround)
        {
            if (data.moveActive)
            {
                data.moveActive = false
                DungeonCartoon.GroundPoundLand(h, cfg, m)
            }
            return
        }

        local v = h.GetAbsVelocity()

        if (data.moveActive)
        {
            // Keep diving - but brake just before the floor, so the landing
            // stays under CS's fall-damage speed (~580).
            local o    = h.GetOrigin()
            local near = DC_TraceLine(o + Vector(0, 0, 4), o - Vector(0, 0, 96), h) < 1.0
            local want = near ? -m.safeSpeed : -m.diveSpeed
            if (v.z != want)
                h.SetAbsVelocity(Vector(v.x, v.y, want))
            return
        }

        // Only a crouch pressed while FALLING, well above the ground - so an
        // ordinary crouch-jump onto a ledge never sets it off.
        if ((pressed & IN_DUCK) && v.z <= 0.0 && now >= data.moveReadyAt)
        {
            local o = h.GetOrigin()
            if (DC_TraceLine(o + Vector(0, 0, 4), o - Vector(0, 0, m.minHeight), h) >= 1.0)
            {
                data.moveActive  = true
                data.moveReadyAt = now + m.cooldown
                h.SetAbsVelocity(Vector(v.x * 0.3, v.y * 0.3, -m.diveSpeed))
                DungeonCartoon.PlayRoleSound(cfg, "movement", h)
            }
        }
        return
    }

    // ----------------------------------------------------------- momentum
    if (t == "momentum")
    {
        local v  = h.GetAbsVelocity()
        local sp = sqrt(v.x * v.x + v.y * v.y)

        if ((onGround && sp < m.minSpeed) || now - data.lastAttackAt < 0.2)
            data.momentumT = 0.0
        else
            data.momentumT += dt

        local frac  = data.momentumT / m.rampTime
        if (frac > 1.0)
            frac = 1.0
        local bonus = (frac * m.max * 50.0).tointeger() / 50.0 // in 2% steps

        if (bonus != data.momentum)
        {
            local was = data.momentum
            data.momentum = bonus
            DungeonCartoon.RefreshBaseSpeed(data)

            if (bonus >= m.max - 0.0001 && was < m.max - 0.0001)
            {
                if ("particle" in m)
                    DungeonCartoon.Fx(h.GetOrigin() + Vector(0, 0, 8), m.particle, 0.5)
                if (("sparks" in m) && m.sparks)
                    DungeonCartoon.FxSparks(h.GetCenter())
                DungeonCartoon.PlayRoleSound(cfg, "movement", h)
            }
        }
        return
    }

    // ---------------------------------------------------------- disengage
    if (t == "disengage")
    {
        if ((pressed & IN_JUMP) && (onGround || wasOnGround) && (buttons & IN_BACK) && !(buttons & IN_FORWARD)
            && now >= data.moveReadyAt)
        {
            data.moveReadyAt = now + m.cooldown
            local f = QAngle(0, h.EyeAngles().y, 0).Forward()
            h.SetAbsVelocity(Vector(-f.x * m.backSpeed, -f.y * m.backSpeed, m.upSpeed))
            DungeonCartoon.Fx(h.GetOrigin() + Vector(0, 0, 4), m.particle, 1.0)
            DungeonCartoon.PlayRoleSound(cfg, "movement", h)
        }
        return
    }

    // ------------------------------------------------------------ war cry
    if (t == "war_cry")
    {
        if (!(pressed & IN_RELOAD))
            return

        if (now < data.moveReadyAt)
        {
            DungeonCartoon.CenterMsg(h, format("War Cry: %ds", (data.moveReadyAt - now + 0.99).tointeger()))
            return
        }

        data.moveReadyAt = now + m.cooldown
        DungeonCartoon.Fx(h.GetOrigin() + Vector(0, 0, 8), m.particle, 1.5)
        DungeonCartoon.PlayRoleSound(cfg, "movement", h)
        if (DungeonCartoon.AoeWanted(h))   // (a zombie's buff: no mark)
            DungeonCartoon.AoeFlash(h, h.GetOrigin(), m.radius, m)   // (round 42: who it reaches)

        // He and every zombie around him run a little faster for a while
        // (see RefreshBaseSpeed - it doesn't stack with Swarm, they get the
        // bigger of the two), and glow so everyone can see the push coming.
        local n = 0
        for (local o = null; o = Entities.FindByClassnameWithin(o, "player", h.GetOrigin(), m.radius); )
        {
            if (!o.IsAlive() || o.GetTeam() != DC_ZOMBIE_TEAM)
                continue
            local od = DungeonCartoon.RecordOf(o)
            if (od == null || od.dying)
                continue

            od.rallyUntil = now + m.duration
            od.rallyMult  = m.speed
            DungeonCartoon.RefreshBaseSpeed(od)
            DungeonCartoon.GlowOn(o, m.glowSprite, m.glowColor, m.glowScale, m.duration)
            if (o != h)
                n++
        }

        DungeonCartoon.CenterMsg(h, (n > 0) ? format("War Cry! %d zombie%s rallied", n, (n == 1) ? "" : "s") : "War Cry!")
        return
    }

    // ---------------------------------------------------------- bone swap
    // ------------------------------------------------------------ wing leap (round 47: the LOTR mode's Balrog - R)
    // One beat of his wings: thrown forward and up where he faces, a burst of flame behind him. From the ground only.
    if (t == "wing_leap")
    {
        if (!(pressed & IN_RELOAD))
            return
        if (now < data.moveReadyAt)
        {
            DungeonCartoon.CenterMsg(h, format("Wings of Shadow: %ds", (data.moveReadyAt - now + 0.99).tointeger()))
            return
        }
        if (!onGround)
        {
            DungeonCartoon.CenterMsg(h, "Wings of Shadow: from the ground", 1.0)
            return
        }
        data.moveReadyAt = now + m.cooldown
        local f = QAngle(0, h.EyeAngles().y, 0).Forward()
        h.SetAbsVelocity(Vector(f.x * m.speed, f.y * m.speed, m.up))
        DungeonCartoon.Fx(h.GetOrigin() + Vector(0, 0, 8), m.particle, 1.0)
        DungeonCartoon.PlayRoleSound(cfg, "movement", h)
        DungeonCartoon.ForceAnimation(h, "jump_start", 0.6)
        return
    }

    if (t == "bone_swap")
    {
        if (!(pressed & IN_RELOAD) || data.swapping)
            return

        if (now < data.moveReadyAt)
        {
            DungeonCartoon.CenterMsg(h, format("Bone Swap: %ds", (data.moveReadyAt - now + 0.99).tointeger()))
            return
        }

        local pick = DungeonCartoon.PickSwapSkeleton(h, m)
        if (typeof pick == "string")
        {
            DungeonCartoon.CenterMsg(h, pick) // why not - no cooldown spent
            return
        }

        DungeonCartoon.StartBoneSwap(data, pick, m)
        return
    }

    // ---------------------------------------------------------- play dead
    // An ambush, not a speed trick: the minion drops into its death pose
    // and lies still (frozen, knife and abilities locked) until R is pressed
    // again or `time` runs out. Standing up takes a moment (getUp) before
    // the knife works, so it can't pop up and infect in the same instant.
    if (t == "play_dead")
    {
        if (data.playingDead)
        {
            if (!h.IsAlive())
                return
            if (now >= data.playDeadUntil || ((pressed & IN_RELOAD) && now >= data.playDeadAt + m.minTime))
                DungeonCartoon.StopPlayDead(data, m)
            else
                DungeonCartoon.PlayDeadHold(h)   // (2026-10-25: still - without FL_FROZEN, so R is heard)
            return
        }

        if (!(pressed & IN_RELOAD))
            return

        if (now < data.moveReadyAt)
        {
            DungeonCartoon.CenterMsg(h, format("Play Dead: %ds", (data.moveReadyAt - now + 0.99).tointeger()))
            return
        }
        if (!onGround)
            return

        data.playingDead   = true
        data.playDeadAt    = now
        data.playDeadUntil = now + m.time
        // (2026-10-25 - the user: "Pressing R again while in the chest mode does not allow you to spring out") not FL_FROZEN:
        // the engine drops a frozen player's buttons - R to spring out never came. Held still by PlayDeadHold instead.
        DungeonCartoon.PlayDeadHold(h)
        h.SetAbsVelocity(Vector(0, 0, 0))

        local lockUntil = data.playDeadUntil + m.getUp
        DungeonCartoon.SetWeaponsNextAttack(h, lockUntil)
        if (data.nextAttackTime < lockUntil)
            data.nextAttackTime = lockUntil
        if (data.nextSecondaryTime < lockUntil)
            data.nextSecondaryTime = lockUntil

        // The collapse, then the fallen pose held (the pose loops, so the
        // normal animation logic is told to leave the model alone - see
        // UpdateAnimation).
        local sm = DungeonCartoon.Models.zombie_necromancer.summon // the same skeleton model's death sequences
        local mv = data.cfg.movement   // (round 47: a class's own - the Mimic shuts its lid and sits still, a chest)
        local da = ("deathAnim" in mv) ? mv.deathAnim : sm.deathAnim
        local dp = ("deathPoseAnim" in mv) ? mv.deathPoseAnim : sm.deathPoseAnim
        data.prop.AcceptInput("SetDefaultAnimation", dp, null, null)
        data.prop.AcceptInput("SetAnimation", da, null, null)
        data.curAnim = da
        DungeonCartoon.PlayRoleSound(cfg, "movement", h)
        DungeonCartoon.CenterMsg(h, ("playMsg" in mv) ? mv.playMsg : "Playing dead - R to get up")
        return
    }

    // ------------------------------------------------------------- scurry
    if (t == "scurry")
    {
        local sc = onGround && (h.GetFlags() & FL_DUCKING) != 0
        if (sc != data.scurrying)
        {
            data.scurrying = sc
            DungeonCartoon.RefreshBaseSpeed(data)
        }
        return
    }
}

// Play Dead is over (R pressed, time up, or torn down): unfrozen, and the
// knife and abilities come back after a short getUp.
// (2026-10-25) a player playing dead / shut tight: held still - no movement at all (its speed 0), no drift - but their
// buttons still come in (FL_FROZEN threw them away: R to get up never arrived). Every tick while it lasts.
function DungeonCartoon::PlayDeadHold(h)
{
    if (h == null || !h.IsValid())
        return
    NetProps.SetPropFloat(h, "m_flLaggedMovementValue", 0.0)
    local v = h.GetAbsVelocity()
    if (v.x != 0.0 || v.y != 0.0)
        h.SetAbsVelocity(Vector(0, 0, (v.z > 0.0) ? 0.0 : v.z))
}

function DungeonCartoon::StopPlayDead(data, m = null)
{
    if (!data.playingDead)
        return

    data.playingDead = false
    local h   = data.player
    local now = Time()

    if (h != null && h.IsValid())
    {
        h.RemoveFlag(FL_FROZEN)   // (an older one's - this map holds them still with PlayDeadHold now)
        // (2026-10-25) moving again: their own speed back (a slow on them when they shut: its end restores that speed too)
        DungeonCartoon.RefreshBaseSpeed(data)
        h.ValidateScriptScope()
        local sc = h.GetScriptScope()
        if (("dcSlowGen" in sc) && sc.dcSlowGen != 0)
            NetProps.SetPropFloat(h, "m_flLaggedMovementValue", sc.dcSlowOriginal)
        if (m != null)
        {
            local until = now + m.getUp
            DungeonCartoon.SetWeaponsNextAttack(h, until)
            data.nextAttackTime    = until
            data.nextSecondaryTime = (data.nextSecondaryTime > until && data.nextSecondaryTime < data.playDeadUntil + m.getUp) ? until : data.nextSecondaryTime
            data.moveReadyAt       = now + m.cooldown
        }
    }

    if (data.prop != null && data.prop.IsValid())
    {
        data.prop.AcceptInput("SetDefaultAnimation", DungeonCartoon.PropAnim(data.cfg, data.cfg.idleAnim), null, null)
        data.prop.AcceptInput("SetAnimation", DungeonCartoon.PropAnim(data.cfg, data.cfg.idleAnim), null, null)
    }
    data.curAnim = data.cfg.idleAnim
    data.forced  = false
}

// Ground Pound's landing: zombies around are shoved away (no damage).
// (round 46 - the user: "the spider one should be able to climb on walls and use her web to climb") the Spider's Wall
// Climb: walking into a wall (W), it climbs it - up `speed` a second, `time` seconds a go (full again back on the ground);
// W let go on the wall: it clings, sliding down slowly; Space on the wall: it leaps off, away from it; over the wall's
// top (its feet against it, its head clear): a hop up onto it. (Its Web Line - Shift + E, unlockclasses.nut - pulls it up
// to where it aims, and it can climb on from there.)
function DungeonCartoon::SpiderClimb(data, buttons, pressed, onGround, m, dt, now)
{
    // (round 46 - the user: "wall climbing kinda lags - can we compensate that") on the wall it's MOVETYPE_FLY, as the Eagle's
    // flight (Flight): no gravity, so the player's own game carries the climb's velocity as the server does - it's set once
    // and sent again only when it changes (or drifts by `resend`), not every think (each one a correction a lagging player
    // feels as a stutter). The wall is checked `check` times a second, not every think.
    // (round 47 - the user: "works super bad - make it a lot better") it holds the WALL (its face, climbN), not the view:
    // W up, S down, A / D along it, nothing - it clings (a slow slide); Space leaps off; the top edge: onto it.
    local h = data.player
    if (!("climbLeft" in data))
    {
        data.climbLeft  <- m.time
        data.climbAt    <- 0.0
        data.climbLow   <- false
        data.climbHigh  <- false
        data.climbWant  <- null
        data.climbN     <- null
        data.climbRoof  <- false
        data.climbFloor <- false
    }
    if (onGround && !data.moveActive)
        data.climbLeft = m.time
    local a = h.EyeAngles().y * 0.01745329
    local f = Vector(cos(a), sin(a), 0)
    local o = h.GetOrigin()
    if (!data.moveActive)
    {
        // on: walking (or jumping) into a wall - W held, facing it
        if (!(buttons & IN_FORWARD) || (m.time > 0.0 && data.climbLeft <= 0.0) || data.hooking || data.dying)   // (time 0: no limit)
            return
        if (now < data.climbAt && !(pressed & IN_FORWARD))
            return
        data.climbAt = now + 1.0 / m.check
        local w = DungeonCartoon.ClimbWall(h, o, f, 30.0, m.reach)
        if (w == null)
            w = DungeonCartoon.ClimbWall(h, o, f, 56.0, m.reach)
        if (w == null || -(w.x * f.x + w.y * f.y) < 0.45)   // (a wall in front, not one it's walking along)
            return
        data.moveActive = true
        data.climbN = w
        data.climbLow = true
        data.climbHigh = true
        data.climbRoof = false
        data.climbFloor = false
        data.climbWant = null
        h.SetMoveType(4, 0)   // MOVETYPE_FLY - no gravity on the wall
        DungeonCartoon.Climbing[h.entindex()] <- true
        DungeonCartoon.PlayRoleSound(data.cfg, "movement", h)
    }
    local n = data.climbN
    local into = Vector(-n.x, -n.y, 0)
    if (now >= data.climbAt)
    {
        data.climbAt = now + 1.0 / m.check
        local lo = DungeonCartoon.ClimbWall(h, o, into, 18.0, m.reach + 10.0)
        local hi = DungeonCartoon.ClimbWall(h, o, into, 60.0, m.reach + 10.0)
        data.climbLow = lo != null
        data.climbHigh = hi != null
        // (round a corner / along a curve: the face it's on now)
        local nn = (hi != null) ? hi : lo
        // (round 47 - the user: "still feels super scuffed, laggy") only a real turn of the wall (a corner, past ~20
        // degrees) moves it to the new face - every small re-aim was a new velocity, a correction the player feels
        if (nn != null && nn.x * data.climbN.x + nn.y * data.climbN.y < 0.94)
            data.climbN = nn
        data.climbRoof = DC_TraceLine(o + Vector(0, 0, 70), o + Vector(0, 0, 70 + m.roof), h) < 1.0
        data.climbFloor = DC_TraceLine(o + Vector(0, 0, 2), o + Vector(0, 0, -6), h) < 1.0   // (round 47: down at the floor)
    }
    n = data.climbN
    into = Vector(-n.x, -n.y, 0)
    local low = data.climbLow, high = data.climbHigh
    local off = null
    if (data.hooking || data.dying)
        off = h.GetAbsVelocity()
    else if (pressed & IN_JUMP)
    {
        // off the wall: where it looks if that's away from the wall, else straight off it
        local away = (f.x * n.x + f.y * n.y > 0.2) ? f : Vector(n.x, n.y, 0)
        off = away * m.leap + Vector(0, 0, m.leapUp)
    }
    else if (low && !high)
        off = into * m.over + Vector(0, 0, m.overUp)    // (over the top edge: onto it)
    else if (!low && !high)
        off = (buttons & IN_FORWARD) ? into * m.over + Vector(0, 0, m.overUp) : h.GetAbsVelocity()   // (the wall ended)
    else if (data.climbFloor && !(buttons & IN_FORWARD))
        off = Vector(0, 0, 0)                            // (round 47: at the floor, not climbing up - it lets go and walks)
    else if (m.time > 0.0 && data.climbLeft <= 0.0)   // (round 47: time 0 - no limit, it never tires)
        off = Vector(n.x * 60.0, n.y * 60.0, 0)          // (tired: it lets go)
    if (off != null)
    {
        DungeonCartoon.SpiderClimbEnd(data, off)
        return
    }
    // on the wall: W up, S down, A / D along it (to the view's left / right), nothing - cling
    local up = (buttons & IN_FORWARD) ? m.speed : ((buttons & IN_BACK) ? -m.down : -m.slide)
    if (up > 0.0 && data.climbRoof)
        up = 0.0
    // (round 47 - the user: "sideways follows the camera") A / D as on a ladder: to the left / right of someone FACING
    // the wall - the camera has no say in it
    local side = Vector(into.y, -into.x, 0)              // (the wall-facer's right)
    local sv = ((buttons & IN_MOVERIGHT) ? 1.0 : 0.0) - ((buttons & IN_MOVELEFT) ? 1.0 : 0.0)
    data.climbLeft -= dt * ((up > 0.0 || sv != 0.0) ? 1.0 : 0.5)   // (clinging tires it half as fast)
    local want = into * 20.0 + side * (sv * m.side) + Vector(0, 0, up)
    if (data.climbWant == null || (want - data.climbWant).Length() > 1.0 || (h.GetAbsVelocity() - want).Length() > m.resend)
    {
        data.climbWant = want
        h.SetAbsVelocity(want)
    }
}

// (round 47 - the user: "it follows the camera you are attached to") on the wall the Spider's model grips it: facing
// the wall, nose up, belly on it - whatever the camera does. Its prop is parented (core.nut UpdateAnimation sets LOCAL
// angles), so this is the wall's rotation seen from the parent's: L = P^T W - as [pitch, yaw, roll], or null (not climbing).
function DungeonCartoon::ClimbPropAngles(data)
{
    local m = ("movement" in data.cfg) ? data.cfg.movement : null
    if (!data.moveActive || m == null || !("type" in m) || m.type != "wall_climb" || !("climbN" in data) || data.climbN == null
        || data.parentEnt == null || !data.parentEnt.IsValid())
        return null
    local n = data.climbN
    local pa = data.parentEnt.GetAngles()
    local P = DungeonCartoon.AngMatrix(pa.x, pa.y, pa.z)
    local W = DungeonCartoon.AngMatrix(("climbPitch" in m) ? m.climbPitch : -78.0, atan2(-n.y, -n.x) * 57.29578, 0.0)
    // L = P^T W (rows of P^T = P's columns)
    local L = [[0.0, 0.0, 0.0], [0.0, 0.0, 0.0], [0.0, 0.0, 0.0]]
    for (local i = 0; i < 3; i++)
        for (local j = 0; j < 3; j++)
            L[i][j] = P[0][i] * W[0][j] + P[1][i] * W[1][j] + P[2][i] * W[2][j]
    return DungeonCartoon.MatrixAng(L)
}

// Source's AngleMatrix: columns forward, left, up (rows x, y, z) for pitch / yaw / roll in degrees
function DungeonCartoon::AngMatrix(p, y, r)
{
    local k = 0.01745329
    local sp = sin(p * k), cp = cos(p * k), sy = sin(y * k), cy = cos(y * k), sr = sin(r * k), cr = cos(r * k)
    return [[cp * cy, sr * sp * cy - cr * sy, cr * sp * cy + sr * sy],
            [cp * sy, sr * sp * sy + cr * cy, cr * sp * sy - sr * cy],
            [-sp,     sr * cp,                cr * cp]]
}

// ...and back (Source's MatrixAngles): [pitch, yaw, roll] in degrees
function DungeonCartoon::MatrixAng(M)
{
    local d = 57.29578
    local xy = sqrt(M[0][0] * M[0][0] + M[1][0] * M[1][0])
    if (xy > 0.001)
        return [atan2(-M[2][0], xy) * d, atan2(M[1][0], M[0][0]) * d, atan2(M[2][1], M[2][2]) * d]
    return [atan2(-M[2][0], xy) * d, atan2(-M[0][1], M[1][1]) * d, 0.0]
}

// (round 47) a wall from `o` + height along `dir` within `reach`: its face's normal (flat, unit), or null - none, or not
// a wall (a slope, a floor). TraceLineEx gives the face; without it (the offline tests) the wall faces back along `dir`.
function DungeonCartoon::ClimbWall(h, o, dir, height, reach)
{
    local from = o + Vector(0, 0, height)
    local to = from + dir * reach
    if ("TraceLineEx" in getroottable())
    {
        local t = DC_TraceRun(from, to, 16395, h)   // (round 48: the one reused table - see DC_TraceRun)
        if (!("fraction" in t) || t.fraction >= 1.0 || ("startsolid" in t && t.startsolid))
            return null
        local pn = ("plane_normal" in t) ? t.plane_normal : null
        if (pn == null)
            return Vector(-dir.x, -dir.y, 0)
        if (fabs(pn.z) > 0.6)
            return null
        local l = sqrt(pn.x * pn.x + pn.y * pn.y)
        return (l > 0.01) ? Vector(pn.x / l, pn.y / l, 0) : null
    }
    return (DC_TraceLine(from, to, h) < 1.0) ? Vector(-dir.x, -dir.y, 0) : null
}

// Off the wall: walking (gravity) again, with this velocity.
function DungeonCartoon::SpiderClimbEnd(data, vel)
{
    data.moveActive = false
    data.climbWant = null
    local h = data.player
    if (h == null || !h.IsValid())
        return
    if (h.entindex() in DungeonCartoon.Climbing)
        delete DungeonCartoon.Climbing[h.entindex()]
    if (h.GetMoveType() == 4 && !data.hooking)
        h.SetMoveType(2, 0)   // MOVETYPE_WALK
    h.SetAbsVelocity(vel)
}

function DungeonCartoon::GroundPoundLand(h, cfg, m)
{
    local feet = h.GetOrigin()
    DungeonCartoon.Fx(feet + Vector(0, 0, 8), m.particle, 1.5)
    DungeonCartoon.AoeFlash(h, feet, m.radius, m)   // (round 42)
    DungeonCartoon.PlayRoleSound(cfg, "movementLand", null, feet + Vector(0, 0, 36))

    foreach (e in DungeonCartoon.EnemiesNear(h, feet + Vector(0, 0, 36), m.radius, 60.0))
        DungeonCartoon.ApplyKnockback(h, e, m.push) // Bone Armor still holds
}

// -----------------------------------------------------------------------
// Bone Swap (necromancer). He's a zombie, so landing him right beside a
// human with his knife ready would be an instant infection - so it's kept
// fair three ways:
//   1. a warning: `channel` seconds rooted in place first, with a burst of
//      dark magic on him AND on the skeleton he's going to (and a sound),
//   2. never into someone's face: a skeleton with a human within
//      `safeRadius` can't be picked - checked when he starts AND again at
//      the moment of the swap (a human who steps in cancels it, cooldown
//      refunded),
//   3. dazed on arrival: knife and abilities locked for `daze` seconds.
// -----------------------------------------------------------------------

// The skeleton to swap with - his own, within `range`, nearest the crosshair
// (inside `aimCone` degrees), with room for him to stand and no human close
// by. Returns the skeleton, or a string saying why there isn't one.
function DungeonCartoon::PickSwapSkeleton(h, m)
{
    local idx  = h.entindex()
    local eye  = h.EyePosition()
    local aim  = DungeonCartoon.GetAimDirection(h)
    aim.Norm()
    local minCos = cos(m.aimCone * 0.01745329)

    local mine = 0, blocked = 0
    local best = null, bestCos = -2.0

    foreach (ridx, entry in DungeonCartoon.Summons)
    {
        local sk = entry.prop
        if (entry.ownerIdx != idx || sk == null || !sk.IsValid())
            continue
        local ss = sk.GetScriptScope()
        if (ss == null || ss.dying)
            continue

        mine++
        local to   = sk.GetCenter() - eye
        local dist = to.Length()
        if (dist > m.range || dist < 1.0)
            continue

        local c = (to.x * aim.x + to.y * aim.y + to.z * aim.z) / dist
        if (c < minCos)
            continue

        if (!DungeonCartoon.SwapSpotSafe(h, sk, m))
        {
            blocked++
            continue
        }

        if (c > bestCos)
        {
            best    = sk
            bestCos = c
        }
    }

    if (best != null)
        return best
    if (mine == 0)
        return "No skeletons to swap with"
    if (blocked > 0)
        return "Too close to the humans - pick another skeleton"
    return "Aim at one of your skeletons"
}

// No human within safeRadius of it, and head room for a player (the
// skeleton is shorter than a player hull).
function DungeonCartoon::SwapSpotSafe(h, sk, m)
{
    local feet = sk.GetOrigin()
    if (DungeonCartoon.EnemiesNear(h, feet + Vector(0, 0, 36), m.safeRadius, 100.0).len() > 0)
        return false
    return DC_TraceLine(feet + Vector(0, 0, 4), feet + Vector(0, 0, 76), sk) >= 1.0
}

function DungeonCartoon::StartBoneSwap(data, sk, m)
{
    local h   = data.player
    local now = Time()

    data.moveReadyAt = now + m.cooldown
    data.swapping    = true
    h.AddFlag(FL_FROZEN)

    // The warning: magic on both ends while he channels.
    DungeonCartoon.FxTimed(h.GetOrigin() + Vector(0, 0, 8), m.particle, m.channel, m.channel + 1.5)
    DungeonCartoon.FxTimed(sk.GetOrigin() + Vector(0, 0, 8), m.particle, m.channel, m.channel + 1.5)
    DungeonCartoon.PlayRoleSound(data.cfg, "movement", h)
    DungeonCartoon.PlayRoleSound(data.cfg, "movement", sk)
    DungeonCartoon.CenterMsg(h, "Bone Swap...", m.channel + 0.2)

    DungeonCartoon.RunOverTime(h.GetOrigin(), m.channel + 1.0, { owner = h, sk = sk, m = m, data = data, team = h.GetTeam() }, function(s)
    {
        local o = s.owner
        local gone = !o.IsValid() || !o.IsAlive() || o.GetTeam() != s.team

        if (!gone && Time() - s.started < s.m.channel)
            return true

        s.data.swapping = false
        if (!o.IsValid())
            return false
        o.RemoveFlag(FL_FROZEN)
        if (gone)
            return false

        local sk  = s.sk
        local ss  = (sk != null && sk.IsValid()) ? sk.GetScriptScope() : null
        if (ss == null || ss.dying)
        {
            s.data.moveReadyAt = Time() + 1.0 // (almost) refunded
            DungeonCartoon.CenterMsg(o, "Your skeleton fell - Bone Swap cancelled")
            return false
        }
        if (!DungeonCartoon.SwapSpotSafe(o, sk, s.m))
        {
            s.data.moveReadyAt = Time() + 1.0
            DungeonCartoon.CenterMsg(o, "Humans too close - Bone Swap cancelled")
            return false
        }

        // Swap.
        local a = o.GetOrigin()
        local b = sk.GetOrigin()
        o.SetAbsOrigin(b)
        o.SetAbsVelocity(Vector(0, 0, 0))
        sk.SetAbsOrigin(a)
        ss.path   = null // it re-plans its route from where it is now
        ss.search = null
        ss.onPath = false

        DungeonCartoon.Fx(b + Vector(0, 0, 8), s.m.particle, 1.5)
        DungeonCartoon.Fx(a + Vector(0, 0, 8), s.m.particle, 1.5)
        DungeonCartoon.PlayRoleSound(s.data.cfg, "movementLand", o)

        // Dazed: no knife (no infection) and no abilities for a moment.
        local until = Time() + s.m.daze
        DungeonCartoon.SetWeaponsNextAttack(o, until)
        if (s.data.nextAttackTime < until)
            s.data.nextAttackTime = until
        if (s.data.nextSecondaryTime < until)
            s.data.nextSecondaryTime = until
        DungeonCartoon.CenterMsg(o, format("Swapped - dazed %.1fs", s.m.daze))
        return false
    })
}

// A glow sprite that follows `ent` for `duration` seconds.
function DungeonCartoon::GlowOn(ent, sprite, color, scale, duration)
{
    if (sprite == null || ent == null || !ent.IsValid() || (("EdictsHigh" in DungeonCartoon) && DungeonCartoon.EdictsHigh))
        return

    local g = SpawnEntityFromTable("env_sprite", {
        origin      = ent.GetCenter() + Vector(0, 0, 10)
        model       = sprite
        rendermode  = 5
        rendercolor = color
        renderamt   = 200
        scale       = scale
        spawnflags  = 1
    })

    if (g == null)
        return
    g.AcceptInput("SetParent", "!activator", DungeonCartoon.FxHolder(ent), null)
    EntFireByHandle(g, "Kill", "", duration, null, null)
    // (round 45 - the user: "floating sprites after I have killed a boss" - a glow on a boss (its phase glow lasts 9999s)
    // stays where it was when the boss's body goes: the engine unparents children, it doesn't remove them) kept by the
    // thing it's on, so its death takes them (GlowsOff)
    if (ent.GetClassname() != "player")
    {
        local k = ent.entindex()
        if (!(k in DungeonCartoon.EntGlows))
            DungeonCartoon.EntGlows[k] <- []
        DungeonCartoon.EntGlows[k].append(g)
    }
    return g
}
DC_EveryRound(function() { DungeonCartoon.EntGlows <- {} })

function DungeonCartoon::GlowsOff(ent)
{
    if (ent == null || !ent.IsValid())
        return
    local k = ent.entindex()
    if (!(k in DungeonCartoon.EntGlows))
        return
    foreach (g in DungeonCartoon.EntGlows[k])
        if (g != null && g.IsValid())
            g.Kill()
    delete DungeonCartoon.EntGlows[k]
}
