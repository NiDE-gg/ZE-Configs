// =============================================================================
// Camera.nut - Dungeon Cartoon
//
// Third-person camera (centred behind the player by default; CameraCfg.shoulder
// moves it over a shoulder) for every player that has a
// prop_dynamic model (SetupPlayer in MapManager.nut). Because the real
// player is hidden and their prop is what everyone sees, first person put
// that prop right in the player's face - this moves the view out behind it
// instead.
//
// How it works: each player gets their own point_viewcontrol, and the
// player's view is handed to it with the Enable input. The two known
// point_viewcontrol bugs are worked around exactly as the rest of this
// vscripts tree does (manager.nut's ViewcontrolCreate/_VCenable/_VCdisable,
// which credit ficool for them): Enable clobbers the player's m_takedamage,
// so it's saved and restored around the call, and Disable only works on a
// "living" player, so m_lifeState is forced to 0 for the call and put back.
// spawnflags 8 = hold forever. The player is NOT frozen, so movement, mouse
// look and shooting all keep working; movement stays relative to where the
// player is aiming (their own view angles), the camera simply looks along
// the same direction from behind and to the side.
//
// Two ways of driving the camera (CameraCfg.parented, switchable live with
// DC_CameraParented / DC_CameraServer):
//   parented (default) - the camera is a child of the player, so the client
//     applies the player's view angles to it itself every frame: mouse look
//     is instant at any ping, which is what makes this playable with lag
//     (the server-driven camera trails the mouse by a full round trip - 250ms
//     of fake lag = a quarter second of camera delay). The server only
//     updates the offset (distance, wall pull-in, shoulder) each frame.
//   server-driven - the server sets the camera's absolute position and
//     angles every frame. Simple and exact, but the view trails the mouse by
//     the player's ping. Kept as a fallback.
//
// Every frame (UpdateCameras, a -1-interval think) the camera is placed
//   pivot  = eye + up*height + right*shoulder        (shoulder 0 = dead centre)
//   camera = pivot - forward*distance                (pulled back along the aim)
// and given the player's eye angles, so the crosshair in the centre of the
// screen points down the same direction the player is aiming. Walls:
//   - every wall check is a BOX trace (TraceHull, CameraCfg.lensSize), so the
//     camera always keeps that much clear space around it - a thin line
//     could squeeze past a corner and leave the lens inside the wall, and a
//     camera inside a wall shows the void AND hides other players (the
//     server decides who you can see from where the camera is)
//   - the shoulder offset is shortened if there's a wall right beside the head
//   - the camera is pulled in so it can't end up inside or behind geometry -
//     all the way to the head if it has to (never pushed back out into the
//     wall to keep a minimum distance); it snaps in immediately but eases
//     back out (CameraCfg.recover) so it doesn't pop
//   - the checks are rationed (CameraCfg.checksPerFrame cameras a frame,
//     taking turns), skipped for a player who hasn't moved or looked around
//     since their last one, and look ahead to cover the wait until the next
//
// Aiming: bullets and abilities fire from the player's EYE, but the crosshair
// is where the CAMERA is looking, and the two differ by the shoulder/back
// offset. GetAimDirection() closes that gap for everything this map's scripts
// fire (arrows - see SpawnLinearProjectile): it traces the camera's line of
// sight to find what's under the crosshair (walls and enemy players) and
// returns the direction from the eye to that point. Normal CS:S gun bullets
// are engine-fired from the eye and can't be redirected, so they land
// slightly off at close range - the shoulder offset is kept small for that.
//
// The camera only exists while a player has a model, and is removed by
// TeardownPlayer (death, disconnect, respawn).
//
// It's ON by default (CameraOn below) and stays wherever it was last set
// across rounds. Switch it live with DC_ToggleCamera (flip + chat message),
// DC_FirstPerson or DC_ThirdPerson (or DungeonCartoon.SetCameraEnabled(false/
// true)) - from the console:
//   ent_fire mapmanager callscriptfunction DC_ToggleCamera
// or from a Hammer button (an admin room): func_button (or trigger) output
//   OnPressed -> mapmanager -> CallScriptFunction -> DC_ToggleCamera
// =============================================================================

DungeonCartoon.CameraOn       <- true // master switch - see SetCameraEnabled
DC_EveryRound(function() { DungeonCartoon.CameraThinkEnt <- null }) // (every round)
DC_EveryRound(function() { DungeonCartoon.PlayerManager  <- null }) // cs_player_manager, where per-player ping lives (looked up lazily)

DungeonCartoon.CameraCfg <- {
    // "viewcontrol": this file's own camera (a point_viewcontrol per player -
    //   shoulder offset, wall handling, aim correction).
    // "observer": the engine's own third person instead (the player's
    //   m_iObserverMode set to the death cam while they're alive - what the CS:S
    //   third-person plugins do). No point_viewcontrol, so the player stays their
    //   own view entity: voice chat keeps its normal volume (with a
    //   point_viewcontrol the engine plays voices from where the player is, heard
    //   from the camera behind them - much quieter). Centred behind them, the
    //   engine's distance and wall handling, no shoulder offset.
    // Switch live: !dc cammode viewcontrol|observer
    mode            = "viewcontrol"
    pitchLeadDeadzone = 0.05 // seconds of ping IGNORED before any prediction starts (scoreboard ping is jumpy at low values and there's little lag to cancel anyway)
    pitchFilter     = 0.04   // seconds of smoothing on the pitch the server uses (the server hears mouse movement in steps; smoothing turns them into a glide). The delay it adds is added back as lead, so it doesn't cost accuracy
    pitchSmooth     = 0.1    // seconds over which the estimate of the player's mouse speed is smoothed (longer = steadier, a little slower to react)
    pitchLeadMax    = 12.0   // ...but never predict the pitch further ahead than this many degrees (limits the overshoot when they reverse the mouse abruptly)
    pitchStill      = 12.0   // (round 25 - "typing in chat: the camera jumps up and down") below this many degrees a second of up/down look the pitch counts as still: no lead, and the smoothed pitch is the real one - the camera can't drift or bob on a player who isn't moving the mouse
    pingFloor       = 0.08   // every player's ping is taken as at least this (s) - at a near-zero ping the look-ahead below was too short and the camera stuttered near walls; 20ms+ of fake lag played smooth (round 13: 0.03 -> 0.08 - the user still saw it at net_fakelag 0-5: everyone is treated as a lagged player now)
    pitchLead       = 0.6    // parented mode: how much of the player's ping (round trip) to predict their pitch ahead by, to cancel the position wobble on fast up/down looks at high ping. 0 = off
    idleRecheck     = 0.1    // a player standing still and not looking around skips their wall checks, but still gets one this often
    minEvery        = 2      // (round 46) a camera's wall checks at most every this many frames, however few players
    checksPerFrame  = 5      // (round 42: was 8 - "CameraThink ran long") wall checks (3-5 box traces each) for at most this many cameras per frame - with more players they take turns (64 players: each every 8th frame). 0 = every camera every frame
    lagPad          = 0.1    // parented mode: the distance the server sends is what the player's own game uses for about their ping + this long (network smoothing)...
    turnPad         = 6.0    // ...so while they move or turn, the wall check also runs from where they'll be by then, turned this many degrees further
    uncertainMax    = 35.0   // (never more than this many degrees ahead)
    snapNoInterp    = true   // a pull-in reaches the player's screen at once instead of being smoothed over ~0.1s (EF_NOINTERP on that update)
    debug           = false  // DC_CameraDebug: prints each player's camera numbers to their console twice a second
    parented        = true   // true = the camera is parented to the player so their own machine turns it every frame (no lag at any ping); false = the server places it every frame (see the header)
    distance        = 110.0  // how far behind the head the camera sits
    swapButton      = IN_SPEED // DOUBLE-TAP this to swap shoulders: Shift (walk), bound by default for everyone. (Servers block binding keys
                               // for players - point_clientcommand "bind" is FCVAR_SERVER_CAN_EXECUTE-blocked - so only default buttons work.)
    swapTap         = 0.35     // ...both taps within this many seconds
    swapEase        = 14.0    // how quickly the camera glides across when swapping (per second)
    shoulder        = 30.0   // sideways offset: 0 = centred behind the player, positive = over the RIGHT shoulder (Resident Evil style), negative = left
    height          = 18.0   // extra height above the eyes (keeps the model below the crosshair instead of covering it)
    lensSize        = 16.0   // clear space kept around the camera on every side (a box this far out horizontally)...
    lensHeight      = 12.0   // ...and this far up/down. Well over the lens itself, so a little lag in where it really is can't put it in a wall
    margin          = 6.0    // extra gap kept between that box and a wall behind it
    recover         = 3.0    // how quickly it eases back out after a wall pushed it in (higher = faster)
    aimRange        = 4096.0 // how far the camera's line of sight is traced to find the crosshair target
    aimAssistRadius = 28.0   // an enemy this close to the crosshair line is what the shot is aimed at
}

// -----------------------------------------------------------------------
// Enable / disable
// -----------------------------------------------------------------------

// Gives `hPlayer` (whose SetupPlayer record is `data`) a camera. No-op if the
// master switch is off or they already have one.
// reuse: an existing camera to take over instead of a new one (round 47: the one a cutscene borrowed - Cutscene.nut)
function DungeonCartoon::CameraEnable(hPlayer, data, reuse = null)
{
    if (!DungeonCartoon.CameraOn)
        return

    if (hPlayer.entindex() in DungeonCartoon.CameraFirst)
        return // (they chose first person - !dc camera)

    if (data.camera != null && data.camera.IsValid())
        return

    if (DungeonCartoon.IsBot(hPlayer))
        return

    if (("CutsceneOn" in DungeonCartoon) && DungeonCartoon.CutsceneOn)
        return // (Cutscene.nut gives it back when it's over)

    if (("obsCam" in data) && data.obsCam)
        return
    if (DungeonCartoon.CameraCfg.mode == "observer")
    {
        // the engine's own third person - see CameraCfg.mode
        NetProps.SetPropEntity(hPlayer, "m_hObserverTarget", null)
        NetProps.SetPropInt(hPlayer, "m_iObserverMode", 1) // OBS_MODE_DEATHCAM - drawn from behind them, following their aim
        data.obsCam <- true
        return
    }

    local cam = (reuse != null && reuse.IsValid()) ? reuse : SpawnEntityFromTable("point_viewcontrol", { targetname = "dungeon_cartoon_camera", spawnflags = 8 })
    if (cam == null)
        return

    cam.SetMoveType(0, 0)
    cam.SetAbsOrigin(hPlayer.EyePosition())

    if (DungeonCartoon.CameraCfg.parented)
        cam.AcceptInput("SetParent", "!activator", hPlayer, null)

    data.camera    = cam
    data.camDist   = DungeonCartoon.CameraDistanceFor(data)
    data.camWant   = data.camDist
    data.camHH     = DungeonCartoon.CameraCfg.height
    data.camSide      = DungeonCartoon.CameraCfg.shoulder * DungeonCartoon.ShoulderSignOf(hPlayer.entindex())
    data.camSideShown = data.camSide
    data.camTick   = 0 // 0 = the very first update runs the wall traces
    data.camLast   = Time()
    data.pitchPrev = hPlayer.EyeAngles().x
    data.pitchVel  = 0.0
    data.pitchFilt = hPlayer.EyeAngles().x
    data.pingAvg   = DungeonCartoon.GetPing(hPlayer)
    data.camDistSent <- data.camDist // what the player's screen was last given - see snapNoInterp
    data.camSideSent <- data.camSideShown
    data.camLO       <- null  // the local offset last sent (only re-sent when it changes)
    data.camPingAt   <- 0.0   // ping is re-read once a second
    data.camTracePos <- null  // where / how they were looking at their last wall check
    data.camTraceYaw <- 0.0
    data.camTracePitch <- 0.0
    data.camTraceAt  <- 0.0

    // Positioned before the view is handed over, so the first frame the
    // player sees through it is already in the right place.
    DungeonCartoon.UpdateCamera(data)

    // Enable clobbers m_takedamage (players would become invulnerable) -
    // save it and put it straight back.
    if (cam != reuse)   // (a reused one is their view already - no Enable: their view entity never changes)
    {
        local takeDamage = NetProps.GetPropInt(hPlayer, "m_takedamage")
        cam.AcceptInput("Enable", "", hPlayer, hPlayer)
        NetProps.SetPropInt(hPlayer, "m_takedamage", takeDamage)
    }

    DungeonCartoon.EnsureCameraThink()
}

// Hands the view back and removes the camera. Safe on a dead or already
// disconnected player - that's the usual way in (TeardownPlayer).
function DungeonCartoon::CameraDisable(data)
{
    if (("obsCam" in data) && data.obsCam)
    {
        data.obsCam = false
        local p = data.player
        if (p != null && p.IsValid() && p.IsAlive()) // (a dead one's observer mode is the engine's - spectating)
            NetProps.SetPropInt(p, "m_iObserverMode", 0)
    }

    local cam = data.camera

    data.camera = null
    data.camPos = null
    data.camFwd = null

    if (cam == null)
        return

    if (cam.IsValid())
    {
        local hPlayer = data.player

        if (hPlayer != null && hPlayer.IsValid())
        {
            // Disable only takes effect on a "living" player, so fake that
            // for the call (a dead player's m_lifeState is non-zero), and
            // point the camera back at the player first.
            local takeDamage = NetProps.GetPropInt(hPlayer, "m_takedamage")
            local lifeState  = NetProps.GetPropInt(hPlayer, "m_lifeState")

            NetProps.SetPropInt(hPlayer, "m_lifeState", 0)
            NetProps.SetPropEntity(cam, "m_hPlayer", hPlayer)
            cam.AcceptInput("Disable", "", hPlayer, hPlayer)
            NetProps.SetPropInt(hPlayer, "m_lifeState", lifeState)
            NetProps.SetPropInt(hPlayer, "m_takedamage", takeDamage)
        }

        cam.Kill()
    }
}

// Turns the third-person camera on or off for everyone, live. New spawns
// follow the setting too.
function DungeonCartoon::SetCameraEnabled(on)
{
    DungeonCartoon.CameraOn = on

    foreach (idx, data in DungeonCartoon.Players)
    {
        if (data.player == null || !data.player.IsValid())
            continue

        if (on)
            DungeonCartoon.CameraEnable(data.player, data)
        else
            DungeonCartoon.CameraDisable(data)
    }
}

// Switches between the parented (client-driven, no lag) and server-driven
// camera live - the two only differ in who turns the camera, so this is for
// comparing them (DC_CameraParented / DC_CameraServer).
function DungeonCartoon::SetCameraParented(on)
{
    if (DungeonCartoon.CameraCfg.parented == on)
        return

    DungeonCartoon.CameraCfg.parented = on

    foreach (idx, data in DungeonCartoon.Players)
    {
        if (data.player == null || !data.player.IsValid() || data.camera == null)
            continue

        DungeonCartoon.CameraDisable(data)
        DungeonCartoon.CameraEnable(data.player, data)
    }

    ClientPrint(null, DC_PRINT_CHAT, on ? "\x0766FF66Camera mode: parented (client-driven)." : "\x0766FF66Camera mode: server-driven.")
}

// "viewcontrol" or "observer" (see CameraCfg.mode), for everyone, live.
function DungeonCartoon::SetCameraMode(mode)
{
    if (mode != "viewcontrol" && mode != "observer")
        return false
    DungeonCartoon.CameraCfg.mode = mode
    foreach (idx, data in DungeonCartoon.Players)
    {
        if (data.player == null || !data.player.IsValid())
            continue
        DungeonCartoon.CameraDisable(data)
        DungeonCartoon.CameraEnable(data.player, data)
    }
    return true
}

// Flips it and tells everyone which way it went - meant for the admin room
// button (see the header comment).
function DungeonCartoon::ToggleCamera()
{
    DungeonCartoon.SetCameraEnabled(!DungeonCartoon.CameraOn)

    ClientPrint(null, DC_PRINT_CHAT, DungeonCartoon.CameraOn
        ? "66FF66Third-person camera turned ON."
        : "FF6666Third-person camera turned OFF (first person).")
}

// Bracket-free wrappers for the console and for Hammer (ent_fire mangles
// parentheses; CallScriptFunction takes a plain function name).
::DC_FirstPerson  <- function() { DungeonCartoon.SetCameraEnabled(false) }
::DC_ThirdPerson  <- function() { DungeonCartoon.SetCameraEnabled(true) }
// -----------------------------------------------------------------------
// Shoulder swap. Each player picks their own side (right by default), kept
// while they're connected - through deaths and rounds. Pressing the swap key
// (X, bound to +alt1 - see CameraCfg) flips it; the camera glides across.
// Fallbacks: type !dc shoulder (or !dc swap) in chat, or, testing locally,
//   ent_fire mapmanager callscriptfunction DC_SwapShoulders     (everyone)
// -----------------------------------------------------------------------
DC_Keep("ShoulderSign", {}) // entindex -> 1 (right) / -1 (left); absent = right - kept across rounds

function DungeonCartoon::ShoulderSignOf(idx)
{
    return (idx in DungeonCartoon.ShoulderSign) ? DungeonCartoon.ShoulderSign[idx] : 1.0
}

function DungeonCartoon::SetShoulderSign(idx, sign)
{
    DungeonCartoon.ShoulderSign[idx] <- sign

    // Re-place the camera on the new side with the next frame's traces.
    if (idx in DungeonCartoon.Players)
        DungeonCartoon.Players[idx].camTick = 0
}

function DungeonCartoon::SwapShoulder(data)
{
    if (data.player == null || !data.player.IsValid())
        return

    local idx  = data.player.entindex()
    local sign = -DungeonCartoon.ShoulderSignOf(idx)

    DungeonCartoon.SetShoulderSign(idx, sign)
    ClientPrint(data.player, DC_PRINT_CHAT, "\x0766FF66Camera: " + ((sign > 0) ? "right" : "left") + " shoulder.")
    DungeonCartoon.SavePrefs(data.player) // remembered for next time (Prefs.nut)
}

function DungeonCartoon::ForgetShoulderPrefs(idx)
{
    if (idx in DungeonCartoon.ShoulderSign)
        delete DungeonCartoon.ShoulderSign[idx]
}

// -----------------------------------------------------------------------
// Each player's own camera (round 17 - the user: some get motion sick in third person). !dc camera switches between third
// and first person for them alone, saved with their settings (Prefs.nut). Third person stays everyone's default, and
// the admin switch (CameraOn) still turns it off for all.
// -----------------------------------------------------------------------
DC_Keep("CameraFirst", {}) // entindex -> true: they chose first person - kept across rounds

function DungeonCartoon::ToggleOwnCamera(hPlayer)
{
    local idx = hPlayer.entindex()
    local first = !(idx in DungeonCartoon.CameraFirst)
    if (first)
        DungeonCartoon.CameraFirst[idx] <- true
    else
        delete DungeonCartoon.CameraFirst[idx]
    local data = (idx in DungeonCartoon.Players) ? DungeonCartoon.Players[idx] : null
    if (data != null && data.player == hPlayer)
    {
        if (first)
            DungeonCartoon.CameraDisable(data)
        else if (hPlayer.IsAlive())
            DungeonCartoon.CameraEnable(hPlayer, data)
    }
    ClientPrint(hPlayer, DC_PRINT_CHAT, first ? "\x0766FF66Camera: first person. \x07AAAAAA(yours only - !dc camera to go back to third person)"
        : (DungeonCartoon.CameraOn ? "\x0766FF66Camera: third person." : "\x0766FF66Camera: third person \x07AAAAAA(an admin has it off for everyone right now)"))
    DungeonCartoon.SavePrefs(hPlayer) // remembered for next time (Prefs.nut)
    return first
}

function DungeonCartoon::ForgetCameraPrefs(idx)
{
    if (idx in DungeonCartoon.CameraFirst)
        delete DungeonCartoon.CameraFirst[idx]
}

::DC_SwapShoulders <- function()
{
    foreach (idx, data in DungeonCartoon.Players)
        DungeonCartoon.SwapShoulder(data)
}

::DC_ToggleCamera <- function() { DungeonCartoon.ToggleCamera() }
::DC_CameraParented <- function() { DungeonCartoon.SetCameraParented(true) }
::DC_CameraServer   <- function() { DungeonCartoon.SetCameraParented(false) }

// -----------------------------------------------------------------------
// Per-frame update
// -----------------------------------------------------------------------

function DungeonCartoon::CameraThink()
{
    DungeonCartoon.UpdateCameras()
    return -1 // every frame - same convention as hob_cv/skullpet.nut
}

function DungeonCartoon::EnsureCameraThink()
{
    if (DungeonCartoon.CameraThinkEnt != null && DungeonCartoon.CameraThinkEnt.IsValid())
        return

    local ent = SpawnEntityFromTable("info_target", { targetname = "dungeon_cartoon_camera_think" })
    ent.ValidateScriptScope()
    ent.GetScriptScope().Think <- DungeonCartoon.CameraThink // named, so a SCRIPT PERF WARNING says which think it was
    AddThinkToEnt(ent, "Think")

    DungeonCartoon.CameraThinkEnt = ent
}

// Every frame: every camera's position, but the wall checks (the costly
// part) for at most CameraCfg.checksPerFrame of them - they take turns, so
// on a full server each camera is checked every few frames (and its
// look-ahead covers the frames until its next turn), and the cost per frame
// stays the same however many players there are.
function DungeonCartoon::UpdateCameras()
{
    local per   = DungeonCartoon.CameraCfg.checksPerFrame
    local n     = DungeonCartoon.CamCount
    local every = (per > 0 && n > per) ? (n + per - 1) / per : 1
    if (every < DungeonCartoon.CameraCfg.minEvery)
        every = DungeonCartoon.CameraCfg.minEvery   // (round 46 - the user: "CameraThink ran long" with one player - every camera at most every 2nd frame; the look-ahead covers the frame between)
    local frame = ++DungeonCartoon.CamFrame
    local i     = 0
    DungeonCartoon.SnapFrame(Time())   // (round 49: this frame's engine answers, for the cameras and PlayerThink after)

    foreach (idx, data in DungeonCartoon.Players)
    {
        if (data.camera == null)
            continue

        // The engine removed it (round cleanup, etc) - nothing to update.
        // SetupPlayer builds a fresh one on the next spawn.
        // (round 49) every 32nd frame a camera, not every frame: it's parented to its player - while they're there (asked
        // every frame - the snapshot) only our own code removes it, and that clears data.camera
        if (((frame + idx) & 31) == 0 && !data.camera.IsValid())
        {
            data.camera = null
            data.camPos = null
            data.camFwd = null
            continue
        }

        DungeonCartoon.UpdateCamera(data, ((frame + i) % every) == 0, every, true)   // (round 47: its camera checked just now)
        i++
    }

    DungeonCartoon.CamCount = i
    DungeonCartoon.SpecFree(Time())   // (2026-10-25: the dead spectate freely)
}

// (2026-10-25 - the user: "when in spectate trying to click left click or right click you cannot swap to someone because
// of the point_camera??") the engine's spectating (left / right click: the next player) only works while the dead player's
// view is their own: a camera left as their view entity - or the "frozen" / "no controls" flags a camera sets - held them
// on one spot. Once a second, every dead player (not a bot, not while a film plays - the dead watch it on purpose): any
// view entity but their own cleared, those flags off. A few engine calls a second for each dead player.
if (!("SpecFreeCfg" in DungeonCartoon))
    DungeonCartoon.SpecFreeCfg <- { on = true, every = 1.0 }
if (!("SpecFreeAt" in DungeonCartoon))
    DungeonCartoon.SpecFreeAt <- 0.0
if (!("show" in DungeonCartoon.SpecFreeCfg))
    DungeonCartoon.SpecFreeCfg.show <- true   // (2026-10-30: SpecShow - lasts the map)
function DungeonCartoon::SpecFree(now)
{
    local c = DungeonCartoon.SpecFreeCfg
    if (!c.on || now < DungeonCartoon.SpecFreeAt)
        return
    DungeonCartoon.SpecFreeAt = now + c.every
    local film = ("CutsceneOn" in DungeonCartoon) && DungeonCartoon.CutsceneOn
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
    {
        if (!p.IsValid())
            continue
        if (p.IsAlive())
        {
            DungeonCartoon.SpecShow(p)
            continue
        }
        if (film || DungeonCartoon.IsBot(p))
            continue
        local v = NetProps.GetPropEntity(p, "m_hViewEntity")
        if (v != null && v != p)
            NetProps.SetPropEntity(p, "m_hViewEntity", null)
        local f = NetProps.GetPropInt(p, "m_fFlags")
        if (f & 96)   // (FL_FROZEN 32, FL_ATCONTROLS 64)
            NetProps.SetPropInt(p, "m_fFlags", f & ~96)
    }
}

// (2026-10-30 - the user: "I still cannot swap to another player in spectate") the engine never lets anyone spectate an EF_NODRAW
// player (CBasePlayer::IsValidObserverTarget: "don't watch invisible players") - and SetupPlayer hides every player that way, their
// class's model in their place. So here a living player is hidden by render mode instead (kRenderNone: the client draws them just
// as little), EF_NODRAW taken off once that's set. ZR may put the render mode back: seen to at the next pass. !dc specview off: as shipped
function DungeonCartoon::SpecShow(p)
{
    local mode = NetProps.GetPropInt(p, "m_nRenderMode")
    local nodraw = (NetProps.GetPropInt(p, "m_fEffects") & 32) != 0
    local d = DungeonCartoon.RecordOf(p)
    local body = d != null && ("prop" in d) && d.prop != null && d.prop.IsValid()
    if (!DungeonCartoon.SpecFreeCfg.show)
    {
        if (mode == 10)
        {
            NetProps.SetPropInt(p, "m_nRenderMode", 0)
            if (body)
                p.DisableDraw()
        }
        return
    }
    if (body && (nodraw || mode != 10))
    {
        NetProps.SetPropInt(p, "m_nRenderMode", 10)
        if (nodraw)
            p.EnableDraw()
    }
    else if (!body && mode == 10)
        NetProps.SetPropInt(p, "m_nRenderMode", 0)
}

// A player's round-trip ping in seconds (what the scoreboard shows), read
// from cs_player_manager the same way manager.nut reads m_iUserID. 0 if it
// can't be read - the prediction below then simply does nothing.
function DungeonCartoon::GetPing(hPlayer)
{
    local mgr = DungeonCartoon.PlayerManager

    if (mgr == null || !mgr.IsValid())
    {
        mgr = Entities.FindByClassname(null, "cs_player_manager")
        DungeonCartoon.PlayerManager = mgr
    }

    if (mgr == null)
        return 0.0

    local ms = 0
    try
    {
        ms = DungeonCartoon.ArrayInt(mgr, "m_iPing", hPlayer.entindex(), 0)   // (core.nut: the 2026-12 array-prop break)
    }
    catch (e)
    {
        ms = 0
    }

    return ms.tofloat() / 1000.0
}

// Their ping as the camera uses it: never below CameraCfg.pingFloor.
function DungeonCartoon::CameraPing(data)
{
    local f = DungeonCartoon.CameraCfg.pingFloor
    return (data.pingAvg > f) ? data.pingAvg : f
}

// How far back this player's camera wants to be: CameraCfg.distance plus
// their role's optional cameraExtraDistance (tall hats, big helmets - see the
// mage roles in HumanCharacters.nut / ZombieCharacters.nut).
function DungeonCartoon::CameraDistanceFor(data)
{
    local d = DungeonCartoon.CameraCfg.distance

    if ("cameraExtraDistance" in data.cfg)
        d += data.cfg.cameraExtraDistance

    return d
}

// Solid-world contents the camera must stay out of: CONTENTS_SOLID |
// CONTENTS_WINDOW | CONTENTS_GRATE | CONTENTS_MOVEABLE (MASK_SOLID_BRUSHONLY) -
// players and their models don't count.
const DC_CAM_MASK = 16395

DC_EveryRound(function() { DungeonCartoon.CamHullMin <- null }) // (every round)
DC_EveryRound(function() { DungeonCartoon.CamFrame   <- 0 }) // frames counted, for taking turns (see UpdateCameras)
DC_EveryRound(function() { DungeonCartoon.CamCount   <- 0 }) // cameras last frame
DC_EveryRound(function() { DungeonCartoon.CamHullMax <- null }) // (every round)

// Bots never look through a camera - they don't get one (it would only cost
// wall traces every frame).
// (round 47 - the user: 11 ms a tick at 64 players) three engine calls, ~18 times a tick - a bot stays a bot: kept by
// entindex, with the handle it was for (a new player in that slot is asked again)
DC_Keep("BotSeen", {})
function DungeonCartoon::IsBot(hPlayer)
{
    local k = DungeonCartoon.IdxOf(hPlayer)   // (round 49: its slot from the snapshot's map)
    if ((k in DungeonCartoon.BotSeen) && DungeonCartoon.BotSeen[k][0] == hPlayer)
        return DungeonCartoon.BotSeen[k][1]
    local r = false
    if (hPlayer.GetFlags() & 512) // FL_FAKECLIENT on this engine branch (see ze_peak_map/global_functions.nut)
        r = true
    else if (NetProps.GetPropString(hPlayer, "m_szNetworkIDString") == "BOT")
        r = true
    else
    {
        try { r = hPlayer.IsFakeClient() } catch (e) { r = false }
    }
    if (NetProps.GetPropString(hPlayer, "m_szNetworkIDString") != "STEAM_ID_PENDING")   // (not until it knows who they are)
        DungeonCartoon.BotSeen[k] <- [hPlayer, r]
    return r
}

// How far along a -> b a box the size of the camera's clear space gets
// before touching a wall (0..1). Starting inside a wall counts as 0.
function DungeonCartoon::CameraSweep(a, b, hPlayer)
{
    local cc = DungeonCartoon.CameraCfg

    // No TraceHull on this build: the box is approximated by lines through
    // its middle and edges.
    if (!("TraceHull" in getroottable()))
    {
        local best = 1.0
        foreach (off in [Vector(0, 0, 0), Vector(cc.lensSize, 0, 0), Vector(-cc.lensSize, 0, 0), Vector(0, cc.lensSize, 0),
                         Vector(0, -cc.lensSize, 0), Vector(0, 0, cc.lensHeight), Vector(0, 0, -cc.lensHeight)])
        {
            local f = DC_TraceLine(a + off, b + off, hPlayer)
            if (f < best)
                best = f
        }
        return best
    }

    // The box's corners are made once (and again only if the size changes).
    if (DungeonCartoon.CamHullMax == null || DungeonCartoon.CamHullMax.x != cc.lensSize || DungeonCartoon.CamHullMax.z != cc.lensHeight)
    {
        DungeonCartoon.CamHullMin = Vector(-cc.lensSize, -cc.lensSize, -cc.lensHeight)
        DungeonCartoon.CamHullMax = Vector(cc.lensSize, cc.lensSize, cc.lensHeight)
    }

    local t = DC_TraceRun(a, b, DC_CAM_MASK, hPlayer, DungeonCartoon.CamHullMin, DungeonCartoon.CamHullMax)   // (round 48: the one reused table - see DC_TraceRun)

    if ((("startsolid" in t) && t.startsolid) || (("allsolid" in t) && t.allsolid))
        return 0.0
    if ("fraction" in t)
        return t.fraction

    // Only an end position given: work the fraction out from it.
    if ("endpos" in t)
    {
        local full = (b - a).Length()
        return (full > 0.001) ? (t.endpos - a).Length() / full : 1.0
    }
    if (("hit" in t) && t.hit)
        return 0.0
    return 1.0
}

::DC_CameraDebug <- function()
{
    DungeonCartoon.CameraCfg.debug = !DungeonCartoon.CameraCfg.debug
    ClientPrint(null, DC_PRINT_CHAT, "Camera debug " + (DungeonCartoon.CameraCfg.debug ? "ON - numbers in your console" : "OFF"))
}

// Places one player's camera (see the header for the layout). doTraces:
// whether it's this camera's turn for the wall checks (see UpdateCameras) -
// `every` is how many frames apart its turns are.
function DungeonCartoon::UpdateCamera(data, doTraces = true, every = 1, camChecked = false)
{
    local cam     = data.camera
    local hPlayer = data.player

    local now = Time()
    local sn_ = ("sAt" in data) && data.sAt == now   // (round 49: this frame's snapshot - SnapFrame)
    if (cam == null || (!camChecked && !cam.IsValid()) || hPlayer == null || !(sn_ ? data.sOk : hPlayer.IsValid())
        || !(sn_ ? data.sAlive : hPlayer.IsAlive()))
        return
    data.validAt <- now   // (round 47: PlayerThink's, if it runs later this frame)

    local cc  = DungeonCartoon.CameraCfg
    local dt  = now - data.camLast
    data.camLast = now
    if (dt > 0.1)
        dt = 0.1

    // (round 47 - the user: 11 ms a tick at 64 players) PlayerThink's read of the eye angles, if it was this same frame
    local ang      = sn_ ? data.sAng : ((("lastEyeAt" in data) && data.lastEyeAt == now) ? data.lastEye : hPlayer.EyeAngles())
    data.lastEye <- ang   // (PlayerThink's too, if it runs later this frame)
    data.lastEyeAt <- now
    local pitchDeg = ang.x

    // How fast they're turning and looking up/down (smoothed; the mouse
    // arrives in steps) - for the look-ahead wall check and the pitch lead.
    if (dt > 0.001)
    {
        local sk = dt / cc.pitchSmooth
        if (sk > 1.0)
            sk = 1.0

        local dyaw = ang.y - data.yawPrev
        while (dyaw > 180.0) dyaw -= 360.0
        while (dyaw < -180.0) dyaw += 360.0
        data.yawVel   += (dyaw / dt - data.yawVel) * sk
        data.pitchVel += ((pitchDeg - data.pitchPrev) / dt - data.pitchVel) * sk

        local fk = (cc.pitchFilter > 0.0001) ? dt / cc.pitchFilter : 1.0
        if (fk > 1.0)
            fk = 1.0
        data.pitchFilt += (pitchDeg - data.pitchFilt) * fk
    }
    data.yawPrev   = ang.y
    data.pitchPrev = pitchDeg

    // The scoreboard ping changes slowly and in steps - read once a second.
    if (now >= data.camPingAt)
    {
        data.camPingAt = now + 1.0
        data.pingAvg  += (DungeonCartoon.GetPing(hPlayer) - data.pingAvg) * 0.5
    }

    local eyePos = (sn_ && data.sEyePos != null) ? data.sEyePos : hPlayer.EyePosition()

    // A new camera (or a shoulder swap) always gets its checks at once.
    if (data.camTick == 0)
        doTraces = true
    data.camTick++

    // Standing still and not looking around since its last check: that
    // result still holds - no traces needed (but re-checked every
    // idleRecheck seconds anyway, for a door or platform moving in on them).
    if (doTraces && data.camTick > 1 && data.camTracePos != null && now - data.camTraceAt < cc.idleRecheck)
    {
        local lp = data.camTracePos
        if (fabs(eyePos.x - lp.x) + fabs(eyePos.y - lp.y) + fabs(eyePos.z - lp.z) < 0.5
            && fabs(ang.y - data.camTraceYaw) < 0.3 && fabs(pitchDeg - data.camTracePitch) < 0.3)
            doTraces = false
    }

    local p   = pitchDeg * 0.01745329
    local y   = ang.y * 0.01745329
    local cp  = cos(p)
    local cy  = cos(y)
    local sy  = sin(y)
    local fwd   = Vector(cp * cy, cp * sy, -sin(p))
    local right = Vector(sy, -cy, 0)

    if (doTraces)
    {
        data.camTracePos   = eyePos
        data.camTraceAt    = now
        data.camTraceYaw   = ang.y
        data.camTracePitch = pitchDeg

        local want = DungeonCartoon.CameraDistanceFor(data)

        // Every step is a box sweep starting from the eye, which is inside
        // the player's own collision box - so it always starts in open
        // space, and wherever a sweep stops still has the full clear space.

        // 1. Raised head: in a low corridor the extra height can put the
        // camera pivot INSIDE the ceiling, which shows nothing but void.
        local hf   = DungeonCartoon.CameraSweep(eyePos, eyePos + Vector(0, 0, cc.height), hPlayer)
        local hh   = cc.height * hf
        local head = eyePos + Vector(0, 0, hh)

        // 2. Over the shoulder - but not through a wall standing right beside them.
        local shoulder = cc.shoulder * DungeonCartoon.ShoulderSignOf(DungeonCartoon.IdxOf(hPlayer))   // (round 49: IdxOf)
        local sideEff  = shoulder
        local pivot    = head + right * sideEff
        if (shoulder != 0.0)
        {
            local sf = DungeonCartoon.CameraSweep(head, pivot, hPlayer)
            if (sf < 1.0)
            {
                sideEff = shoulder * sf
                pivot   = head + right * sideEff
            }
        }

        // 3. Pull back along the aim, as far as the box fits.
        local frac = DungeonCartoon.CameraSweep(pivot, pivot - fwd * want, hPlayer)

        // 4. The distance worked out now is what the player's own game uses
        // until this camera's next check AND for their ping + network
        // smoothing after that, while their own movement and mouse are
        // instant - that's how rounding a corner or turning fast pushed it
        // through a wall. So while they move or turn, the same check also
        // runs from where they'll be by then, looking where they'll be
        // looking (a little further round, for a mouse still speeding up).
        // Standing still and not turning: nothing extra.
        local turnP = 0.0
        local turnY = 0.0
        if (cc.parented && frac > 0.0)
        {
            local lag = DungeonCartoon.CameraPing(data) + cc.lagPad + every * FrameTime()
            local vel = hPlayer.GetAbsVelocity()
            local mx  = vel.x * lag
            local my  = vel.y * lag
            local mz  = vel.z * lag
            local moving = mx * mx + my * my + mz * mz > 16.0

            if (fabs(data.yawVel) > 5.0)
                turnY = data.yawVel * lag + ((data.yawVel > 0.0) ? cc.turnPad : -cc.turnPad)
            if (fabs(data.pitchVel) > 5.0)
                turnP = data.pitchVel * lag + ((data.pitchVel > 0.0) ? cc.turnPad : -cc.turnPad)
            if (turnY > cc.uncertainMax) turnY = cc.uncertainMax
            else if (turnY < -cc.uncertainMax) turnY = -cc.uncertainMax
            if (turnP > cc.uncertainMax) turnP = cc.uncertainMax
            else if (turnP < -cc.uncertainMax) turnP = -cc.uncertainMax

            if (moving || turnY != 0.0 || turnP != 0.0)
            {
                local p2 = p + turnP * 0.01745329
                if (p2 > 1.553)
                    p2 = 1.553 // 89 degrees - past straight up/down would point it backwards
                else if (p2 < -1.553)
                    p2 = -1.553
                local y2   = y + turnY * 0.01745329
                local fwd2 = Vector(cos(p2) * cos(y2), cos(p2) * sin(y2), -sin(p2))

                // Where the pivot will be (only as far as the box can get -
                // running into a wall stops them there too).
                local ahead = pivot
                if (moving)
                {
                    local move = Vector(mx, my, mz)
                    ahead = pivot + move * DungeonCartoon.CameraSweep(pivot, pivot + move, hPlayer)
                }

                local f = DungeonCartoon.CameraSweep(ahead, ahead - fwd2 * want, hPlayer)
                if (f < frac)
                    frac = f
            }
        }

        // Full distance when nothing is in the way; only when a wall was hit
        // does it back off by the margin. Never less than 0 (at the head) -
        // and never pushed back out into the wall to keep some distance: a
        // close camera just shows more of the model, one in a wall shows void.
        local dist = (frac < 1.0) ? want * frac - cc.margin : want
        if (dist < 0.0)
            dist = 0.0

        data.camHH   = hh
        data.camSide = sideEff
        data.camWant = dist

        if (cc.debug && now >= data.camDebugAt)
        {
            data.camDebugAt = now + 0.5
            ClientPrint(hPlayer, 2, format("[DC cam] dist %.0f/%.0f  hit %.2f  side %.0f  head %.0f  ahead: pitch %.0f yaw %.0f  ping %.0fms  checked every %d frames  hull %s\n",
                dist, want, frac, sideEff, hh, turnP, turnY, data.pingAvg * 1000.0, every, ("TraceHull" in getroottable()) ? "yes" : "NO"))
        }
    }

    // Glide to the (possibly just swapped) shoulder instead of jumping.
    local sk = cc.swapEase * dt
    if (sk > 1.0)
        sk = 1.0
    data.camSideShown += (data.camSide - data.camSideShown) * sk

    // ...but a wall squeezing the shoulder in is obeyed at once - gliding
    // would leave the camera in the wall for a few frames.
    if (data.camSideShown * data.camSide >= 0.0 && fabs(data.camSideShown) > fabs(data.camSide))
        data.camSideShown = data.camSide

    // Snap in at once (never show the inside of a wall), ease back out.
    local dist = data.camWant
    if (dist < data.camDist)
    {
        data.camDist = dist
    }
    else if (dist > data.camDist)
    {
        local k = cc.recover * dt
        if (k > 1.0)
            k = 1.0
        data.camDist += (dist - data.camDist) * k
        if (dist - data.camDist < 0.05)
            data.camDist = dist
    }

    local headZ = eyePos.z + data.camHH
    local pos   = Vector(eyePos.x + right.x * data.camSideShown - fwd.x * data.camDist,
                         eyePos.y + right.y * data.camSideShown - fwd.y * data.camDist,
                         headZ - fwd.z * data.camDist)

    if (cc.parented)
    {
        // The engine turns and moves the camera from the player's OWN
        // transform every frame (so mouse look has no server round trip),
        // which means all that's set here is a LOCAL offset, in the player's
        // frame (x forward, y left, z up - and that frame is pitched along
        // with the player's view). Yaw needs no correction at all (turning
        // about the vertical axis through the player is exactly what the
        // camera should do). Pitch is the awkward one: the pivot is
        // `headUp` above the player's feet in WORLD terms, so that
        // world-up offset has to be un-pitched into the local frame -
        // hence the sin/cos terms. If the server's pitch is a moment behind
        // the player's real one (fast mouse, high ping) the camera position
        // wobbles slightly until it catches up; its direction never lags.
        //
        // To shrink that wobble at high ping, the pitch used here is
        // PREDICTED ahead by (ping * pitchLead): by the time this offset
        // reaches the player their real pitch has moved on by about
        // (pitch speed * ping), so it's computed for where the pitch is
        // heading rather than where the server last saw it. The pitch speed
        // is smoothed (usercmds arrive in steps) and the lead is capped, and
        // at low ping the lead is ~0 so nothing changes.
        local lead = (DungeonCartoon.CameraPing(data) - cc.pitchLeadDeadzone) * cc.pitchLead
        if (lead < 0.0)
            lead = 0.0
        if (lead > 0.3)
            lead = 0.3

        local dp = data.pitchVel * (lead + cc.pitchFilter) // + the delay the smoothing itself adds
        if (fabs(data.pitchVel) < cc.pitchStill)
        {
            dp = 0.0
            data.pitchFilt = pitchDeg
        }
        if (dp > cc.pitchLeadMax)
            dp = cc.pitchLeadMax
        else if (dp < -cc.pitchLeadMax)
            dp = -cc.pitchLeadMax

        local pu = data.pitchFilt + dp
        if (pu > 89.0)
            pu = 89.0
        else if (pu < -89.0)
            pu = -89.0

        local pr     = pu * 0.01745329
        if (!(("lastPosAt" in data) && data.lastPosAt == now))
        {
            data.lastPos = sn_ ? data.sOrg : hPlayer.GetOrigin()   // (round 47: shared with PlayerThink - whichever reads it first this frame)
            data.lastPosAt <- now
        }
        local headUp = headZ - data.lastPos.z
        local lx     = -data.camDist - headUp * sin(pr)
        local ly     = -data.camSideShown
        local lz     = headUp * cos(pr)

        // Only when it actually changed (most frames it doesn't, for a
        // player not moving the mouse up/down near nothing).
        local lo = data.camLO
        if (lo == null || fabs(lx - lo.x) > 0.05 || fabs(ly - lo.y) > 0.05 || fabs(lz - lo.z) > 0.05)
        {
            local v = Vector(lx, ly, lz)
            cam.SetLocalOrigin(v)
            data.camLO = v

            // Pulled in (a wall): the player's game normally smooths the
            // camera's position over ~0.1s - long enough to show the inside
            // of the wall - so this update is marked "don't smooth"
            // (EF_NOINTERP, which the engine clears again after sending it).
            // Everything else (easing back out, looking up/down) stays smooth.
            if (cc.snapNoInterp && (data.camDist < data.camDistSent - 1.0 || fabs(data.camSideShown) < fabs(data.camSideSent) - 1.0))
                NetProps.SetPropInt(cam, "m_fEffects", NetProps.GetPropInt(cam, "m_fEffects") | 8)
            data.camDistSent = data.camDist
            data.camSideSent = data.camSideShown
        }

        if (doTraces)
            cam.SetLocalAngles(QAngle(0, 0, 0))
    }
    else
    {
        cam.SetAbsOrigin(pos)
        cam.SetLocalAngles(QAngle(ang.x, ang.y, 0))
    }

    data.camPos = pos
    data.camFwd = fwd
}

// -----------------------------------------------------------------------
// Aiming
// -----------------------------------------------------------------------

// The direction (unit vector) a shot from hPlayer's eye should travel so it
// lands on whatever is under the crosshair. Without a camera (first person)
// that's simply where they're looking. With one, the camera's line of sight
// is traced: TraceLine finds walls/floor but not players, so the nearest
// enemy close to that line is looked for separately, and wins if it's in
// front of whatever the line hits.
function DungeonCartoon::GetAimDirection(hPlayer)
{
    local fwd = hPlayer.EyeAngles().Forward()
    local idx = hPlayer.entindex()

    if (!(idx in DungeonCartoon.Players))
        return fwd

    local data = DungeonCartoon.Players[idx]
    if (data.camPos == null)
        return fwd

    local cc    = DungeonCartoon.CameraCfg
    local cp    = data.camPos
    local cf    = data.camFwd
    local hitT  = cc.aimRange * DC_TraceLine(cp, cp + cf * cc.aimRange, hPlayer)
    local bestT = hitT
    local aimAt = null

    local enemyTeam = DungeonCartoon.GetEnemyTeam(hPlayer.GetTeam())
    local radSqr    = cc.aimAssistRadius * cc.aimAssistRadius

    // (round 49) the enemies from this frame's snapshot - no search over every player, no questions each
    local cands = []
    if (DungeonCartoon.SnapFresh())
    {
        foreach (d in DungeonCartoon.SnapTeam(enemyTeam))
            if (d.player != hPlayer)
                cands.append(d.sOrg)
    }
    else for (local h = null; h = Entities.FindByClassname(h, "player"); )
    {
        if (h != hPlayer && h.IsValid() && h.IsAlive() && h.GetTeam() == enemyTeam)
            cands.append(h.GetOrigin())
    }

    foreach (o in cands)
    {
        // Is the crosshair line passing through this player's body? Measured
        // against their vertical axis: where the line comes closest to it
        // horizontally (t), it must be within aimAssistRadius sideways and
        // between their feet and head vertically. (A point-at-the-centre test
        // would miss a crosshair resting on a head or a pair of feet.)
        local rx = o.x - cp.x
        local ry = o.y - cp.y
        local s2 = cf.x * cf.x + cf.y * cf.y

        if (s2 < 0.0001)
            continue // looking straight up/down

        local t = (rx * cf.x + ry * cf.y) / s2
        if (t < 0.0 || t >= bestT)
            continue

        local ox = rx - cf.x * t
        local oy = ry - cf.y * t
        if (ox * ox + oy * oy > radSqr)
            continue

        local qz = cp.z + cf.z * t
        if (qz < o.z - 4.0 || qz > o.z + 76.0)
            continue

        bestT = t
        aimAt = Vector(o.x, o.y, (qz < o.z + 8.0) ? o.z + 8.0 : ((qz > o.z + 64.0) ? o.z + 64.0 : qz)) // the body point nearest the crosshair
    }

    // Summoned skeletons are zombie-team, so they're targets for a human's
    // aim too - same body test as for players above.
    if (enemyTeam == DC_ZOMBIE_TEAM)
    {
        foreach (idx, entry in DungeonCartoon.Summons)
        {
            local sp = entry.prop
            if (sp == null || !sp.IsValid())
                continue

            local so  = sp.GetOrigin()
            local srx = so.x - cp.x
            local sry = so.y - cp.y
            local ss2 = cf.x * cf.x + cf.y * cf.y

            if (ss2 < 0.0001)
                continue

            local st = (srx * cf.x + sry * cf.y) / ss2
            if (st < 0.0 || st >= bestT)
                continue

            local sox = srx - cf.x * st
            local soy = sry - cf.y * st
            if (sox * sox + soy * soy > radSqr)
                continue

            local sqz = cp.z + cf.z * st
            if (sqz < so.z - 4.0 || sqz > so.z + 76.0)
                continue

            bestT = st
            aimAt = Vector(so.x, so.y, (sqz < so.z + 8.0) ? so.z + 8.0 : ((sqz > so.z + 64.0) ? so.z + 64.0 : sqz))
        }
    }

    if (aimAt == null)
        aimAt = cp + cf * hitT

    local dir = aimAt - hPlayer.EyePosition()

    // Aim point right on top of the player - the direction would be wild.
    if (dir.LengthSqr() < 64.0 * 64.0)
        return fwd

    dir.Norm()
    return dir
}

// Debug: prints, for every player, how far the camera and the model sit to
// the right of / behind the player's own position (0.0 right = centred).
//   ent_fire mapmanager callscriptfunction DC_CameraInfo
::DC_CameraInfo <- function()
{
    foreach (idx, d in DungeonCartoon.Players)
    {
        local p = d.player
        if (p == null || !p.IsValid())
            continue

        local y      = p.EyeAngles().y * 0.01745329
        local fx     = cos(y)
        local fy     = sin(y)
        local po     = p.GetOrigin()
        local text   = format("[camera %s] player %d:", DungeonCartoon.CameraCfg.parented ? "parented" : "server", idx)

        if (d.camera != null && d.camera.IsValid())
        {
            local c = d.camera.GetOrigin() - po
            text += format(" camera %.1f right, %.1f behind, %.1f up;", c.x * fy - c.y * fx, -(c.x * fx + c.y * fy), c.z)
        }
        else
        {
            text += " NO camera;"
        }

        if (d.prop != null && d.prop.IsValid())
        {
            local m = d.prop.GetOrigin() - po
            text += format(" model %.1f right, %.1f behind, %.1f up", m.x * fy - m.y * fx, -(m.x * fx + m.y * fy), m.z)
        }

        ClientPrint(null, DC_PRINT_CHAT, text)
        printl(text)
    }
}
