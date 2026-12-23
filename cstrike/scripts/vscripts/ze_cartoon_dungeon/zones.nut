// =============================================================================
// Zones.nut - map zones with special abilities. Included by MapManager.nut.
//
// GRAPPLE ZONES: inside one, ANY player (human or zombie) can press E to throw
// a grappling hook at the wall/ledge under their crosshair and get pulled to
// it, with a hop at the end so hooking the lip of a ledge lands them on top.
// While they're in a zone they're reminded of it in the middle of the screen,
// with where they aim checked all the time: a line under the reminder says
// IN RANGE / TOO FAR / TOO CLOSE, and a soft blip (only they hear it) when
// their aim comes into range. Both are theirs alone. (There's also an optional
// marker on the wall - aimMarker - but a map script can't show an entity to
// just one player, so everyone would see everyone's markers: off by default.)
// The look is neutral - a hook with a glow flies out on a rope, sparks and a
// clank where it bites, the rope goes taut and a streak follows the player -
// nothing zombie- or human-specific.
//
// LAG: the pull used to set the player's velocity from the server every tick.
// A player's own game predicts their movement, so each of those corrections
// arrived a ping late and fought what their game had already done - rubber-
// banding, badly at high ping. Now (GrappleCfg.flyPull) the player is switched
// to flying movement for the pull (MOVETYPE_FLY: no gravity, no friction) and
// given the pull velocity ONCE: their own game then flies them along the line
// exactly as the server does, so there's nothing to correct. The server only
// steps in again if they drift off the line (steerAngle), and at the end (the
// hop, back to walking). The same idea as the camera being parented to the
// player (Camera.nut): let their own machine do the moving.
//
// Making zones (any mix):
//   1. Hammer, a trigger_multiple (flag "Clients" on) whose name starts with
//      GrappleCfg.triggerPrefix ("dc_grapple", e.g. dc_grapple_tower). Nothing
//      else to set up - the script hooks its touch outputs itself, every round.
//   2. Hammer, an info_target whose name starts with GrappleCfg.pointPrefix
//      ("dc_grapple_point") - a round zone of GrappleCfg.pointRadius around it.
//   3. In here, GrappleCfg.zones: { center = Vector(x, y, z), radius = r }.
//
// Every zone is marked for everyone to see (GrappleCfg.aura): a glowing, turning ring of runes on its ground with
// a soft column of light - and an info_target named dc_grapple_anchor... gets a glow (the ledge to hook onto).
//
// Switch the whole feature off with GrappleCfg.enabled = false.
// =============================================================================

DungeonCartoon.GrappleCfg <- {
    enabled       = true
    key           = IN_USE              // E
    triggerPrefix = "dc_grapple"        // trigger_multiple names starting with this are zones
    pointPrefix   = "dc_grapple_point"  // info_target names starting with this are round zones...
    pointRadius   = 256.0               // ...this big
    zones         = []                  // extra round zones: { center = Vector(0, 0, 0), radius = 300.0 }

    cooldown      = 4.0
    range         = 700.0   // furthest wall/ledge it reaches
    minRange      = 96.0    // closer than this isn't worth a hook
    throwSpeed    = 2200.0  // the hook flying out
    pullSpeed     = 950.0   // the player being pulled along the line
    flyPull       = true    // the pull is flown by the player's own game - smooth at any ping (see the header). false = the server steers them every tick (the old way)
    steerAngle    = 18.0    // flying: re-aimed only when their course is this many degrees off the hook...
    steerEvery    = 0.2     // ...checked this often
    stuckTime     = 0.5     // no closer to the hook for this long (something in the way): they let go
    arriveDist    = 48.0    // this close to the spot counts as there
    hopUp         = 380.0   // the hop at the end (~90 units up)...
    hopForward    = 180.0   // ...and forward
    ledgeProbe    = 96.0    // hooked the EDGE of a platform? looks for a floor up to this far above the hook point...
    ledgeClearance = 28.0   // ...and then hops high enough to get their feet this far above that floor...
    ledgeForward  = 260.0   // ...pushing them on this much further onto it
    ledgeMaxUp    = 650.0   // (never more than this - ~260 units up)
    gravity       = 800.0   // sv_gravity, for working out that hop

    headSprite    = "sprites/light_glow02_add.vmt" // the glow on the hook head (base game)
    headModel     = "models/props_junk/meathook001a.mdl" // the hook itself, point first (HL2 content every CS:S has) - null: just the glow
    headScale     = 0.6
    trail         = "sprites/laserbeam.vmt"        // the streak behind the player, and the rope
    color         = "190 190 200"                  // neutral grey
    ropeColor     = "150 118 80"                   // rope brown
    ropeWidth     = 2.5
    ropeWobble    = 5.0     // how loose the rope looks while the hook flies out (taut once it bites)
    handHeight    = 46.0    // where the rope leaves the player (above their feet)
    soundThrow    = DC_Sfx("rope_throw")
    soundBite     = DC_Sfx("hook_bite", 2)
    soundPull     = DC_Sfx("rope_pull")          // the whoosh as the pull starts
    soundRelease  = DC_Sfx("rope_release")       // letting go

    hint          = "Grapple zone - press E to hook onto a wall or ledge"
    hintEvery     = 2.5     // re-shown this often while they're in a zone (centre text fades)
    // Aim check while in a zone: the marker and the IN RANGE / TOO FAR line
    aimEvery      = 0.1     // checked this often
    aimSound      = DC_Sfx("aim_blip") // the blip when their aim comes into range (only they hear it; null = none)
    aimMarker     = false   // a marker on the wall where the hook would bite - EVERYONE sees it (entities can't be per player), so off
    markerSprite  = "sprites/glow01.vmt"
    markerScale   = 0.25
    markerIn      = "80 255 80"    // in range
    markerFar     = "255 70 50"    // a wall there, but too far
    markerWait    = "150 150 150"  // in range, cooling down
    // every zone marked for everyone (GrappleAuras): a ring of runes and a column of light, its size
    aura = {
        enabled      = true
        model        = "models/dungeon_cartoon_models/fx/grapple_aura.mdl" // (claude_tools/fx_build.py)
        baseRadius   = 50.0     // the model's radius at scale 1
        fill         = 0.9      // the ring this much of the zone's radius (just inside its edge)
        minRadius    = 96.0
        painted      = "dc_grapple_r" // zones the map marks itself (an outline + chevrons on the floor - world_build):
                                       // no ring on these (the old rings + light columns were too much to look at)
        anchorPrefix = "dc_grapple_anchor" // info_targets: a glow there (the ledge to hook)
        anchorSprite = "sprites/light_glow02_add.vmt"
        anchorColor  = "120 230 255"
        anchorScale  = 0.4
    }
}
PrecacheModel(DungeonCartoon.GrappleCfg.aura.model)

DC_EveryRound(function() { DungeonCartoon.GrappleTouch  <- {} }) // entindex -> { trigger entindex -> true } - which zone triggers they're inside
DC_EveryRound(function() { DungeonCartoon.GrapplePoints <- [] }) // this round's info_target round zones
DC_EveryRound(function() { DungeonCartoon.GrappleCount  <- 0 }) // (unique names for each throw's rope ends)

// Finds this round's zone entities and hooks up the triggers (every round:
// the map re-creates its triggers at a round restart, and this file runs again).
function DungeonCartoon::SetupGrappleZones()
{
    local gc = DungeonCartoon.GrappleCfg
    DungeonCartoon.GrappleTouch  = {}
    DungeonCartoon.GrapplePoints = []

    for (local t = null; t = Entities.FindByClassname(t, "trigger_multiple"); )
    {
        if (t.GetName().find(gc.triggerPrefix) != 0)
            continue

        t.ValidateScriptScope()
        local sc = t.GetScriptScope()
        sc.DC_GrappleEnter <- function() { DungeonCartoon.GrappleZoneEnter(activator, self) }
        sc.DC_GrappleLeave <- function() { DungeonCartoon.GrappleZoneLeave(activator, self) }
        EntityOutputs.AddOutput(t, "OnStartTouch", "!self", "CallScriptFunction", "DC_GrappleEnter", 0.0, -1)
        EntityOutputs.AddOutput(t, "OnEndTouch", "!self", "CallScriptFunction", "DC_GrappleLeave", 0.0, -1)
    }

    // (by name, whatever they are: the map's markers are logic_relays - no edict - or info_targets)
    for (local p = null; p = Entities.FindByName(p, gc.pointPrefix + "*"); )
        DungeonCartoon.GrapplePoints.append(p)
    DungeonCartoon.GrappleAuras()
}

// Every zone is marked where everyone can see it (GrappleCfg.aura): a glowing ring of runes on its ground with a
// column of light rising from it, the zone's own size - and a glow on each info_target named anchorPrefix... (the
// ledge to hook onto). Made each round (a round restart removes them with everything else the script made).
function DungeonCartoon::GrappleAuras()
{
    local a = DungeonCartoon.GrappleCfg.aura
    if (!a.enabled)
        return 0
    local n = 0
    local ring = function(pos, radius)
    {
        local e = SpawnEntityFromTable("prop_dynamic", { targetname = "dc_grapple_aura", model = a.model, solid = 0, disableshadows = 1,
                                                          origin = pos, angles = Vector(0, 0, 0), DefaultAnim = "idle" })
        if (e != null)
        {
            e.SetModelScale(radius * a.fill / a.baseRadius, 0.0)
            n++
        }
    }
    local gc = DungeonCartoon.GrappleCfg
    for (local t = null; t = Entities.FindByClassname(t, "trigger_multiple"); )
    {
        if (t.GetName().find(gc.triggerPrefix) != 0 || t.GetName().find(a.painted) == 0)
            continue
        // a long zone: a row of rings along it, each covering its piece (one ring the narrow side's size left most of it bare)
        local mn = t.GetBoundingMins(), mx = t.GetBoundingMaxs(), o = t.GetOrigin()
        local lx = mx.x - mn.x, ly = mx.y - mn.y
        local alongX = lx >= ly
        local len = alongX ? lx : ly, wid = alongX ? ly : lx
        local count = (len / ((wid > 1.0) ? wid : 1.0) + 0.5).tointeger()
        if (count < 1) count = 1
        local piece = len / count
        local r = ((piece > wid) ? piece : wid) * 0.5 / a.fill
        for (local k = 0; k < count; k++)
        {
            local u = (alongX ? mn.x : mn.y) + (k + 0.5) * piece
            local c = alongX ? Vector(o.x + u, o.y + (mn.y + mx.y) * 0.5, o.z + mn.z) : Vector(o.x + (mn.x + mx.x) * 0.5, o.y + u, o.z + mn.z)
            ring(c, (r > a.minRadius) ? r : a.minRadius)
        }
    }
    foreach (p in DungeonCartoon.GrapplePoints)
        ring(p.GetOrigin(), gc.pointRadius)
    foreach (z in gc.zones)
        ring(z.center, z.radius)
    for (local p = null; p = Entities.FindByName(p, a.anchorPrefix + "*"); )
    {
        local s = SpawnEntityFromTable("env_sprite", { targetname = "dc_grapple_aura", model = a.anchorSprite, rendermode = 9, rendercolor = a.anchorColor,
                                                       renderamt = 255, scale = a.anchorScale, spawnflags = 1, GlowProxySize = 16, origin = p.GetOrigin() })
        if (s != null)
            n++
    }
    return n
}

function DungeonCartoon::GrappleZoneEnter(hPlayer, hTrigger)
{
    if (hPlayer == null || !hPlayer.IsValid() || hPlayer.GetClassname() != "player")
        return
    local idx = hPlayer.entindex()
    if (!(idx in DungeonCartoon.GrappleTouch))
        DungeonCartoon.GrappleTouch[idx] <- {}
    DungeonCartoon.GrappleTouch[idx][hTrigger.entindex()] <- hTrigger
}

function DungeonCartoon::GrappleZoneLeave(hPlayer, hTrigger)
{
    if (hPlayer == null || !hPlayer.IsValid())
        return
    local idx = hPlayer.entindex()
    if ((idx in DungeonCartoon.GrappleTouch) && (hTrigger.entindex() in DungeonCartoon.GrappleTouch[idx]))
        delete DungeonCartoon.GrappleTouch[idx][hTrigger.entindex()]
}

function DungeonCartoon::InGrappleZone(h)
{
    local idx = DungeonCartoon.IdxOf(h)   // (round 49: its slot from the snapshot's map)
    local d0  = (idx in DungeonCartoon.Players) ? DungeonCartoon.Players[idx] : null
    local o   = (d0 != null && d0.player == h && ("sAt" in d0) && d0.sAt == DungeonCartoon.Snap.at && d0.sAlive && DungeonCartoon.SnapFresh())
                ? d0.sOrg : h.GetOrigin()   // (round 49: where they are, from this frame's snapshot)
    if (idx in DungeonCartoon.GrappleTouch)
    {
        // (a touch whose end never came - a teleport, a respawn, a pull out of it - would leave them "in" it forever:
        // each one is checked against where the zone really is, and dropped once they're out of it)
        local stale = []
        foreach (ti, t in DungeonCartoon.GrappleTouch[idx])
        {
            if (typeof t != "instance" || !t.IsValid())
            {
                stale.append(ti)
                continue
            }
            local mn = t.GetBoundingMins(), mx = t.GetBoundingMaxs()
            if (mx.x - mn.x < 1.0)
                continue   // (no size to check against: trust the touch)
            local to = t.GetOrigin()
            if (o.x < to.x + mn.x - 24.0 || o.x > to.x + mx.x + 24.0 || o.y < to.y + mn.y - 24.0 || o.y > to.y + mx.y + 24.0
                || o.z < to.z + mn.z - 40.0 || o.z > to.z + mx.z + 8.0)
                stale.append(ti)
        }
        foreach (ti in stale)
            delete DungeonCartoon.GrappleTouch[idx][ti]
        if (DungeonCartoon.GrappleTouch[idx].len() > 0)
            return true
    }

    local gc = DungeonCartoon.GrappleCfg

    foreach (p in DungeonCartoon.GrapplePoints)
    {
        if (p.IsValid() && (p.GetOrigin() - o).LengthSqr() <= gc.pointRadius * gc.pointRadius)
            return true
    }

    foreach (z in gc.zones)
    {
        if ((z.center - o).LengthSqr() <= z.radius * z.radius)
            return true
    }

    return false
}

// Per player, every frame (from UpdateAnimation).
function DungeonCartoon::UpdateGrapple(data, pressed)
{
    local gc = DungeonCartoon.GrappleCfg
    if (!gc.enabled)
        return

    local h   = data.player
    local now = Time()

    // (a pull that ended without cleaning up - never leave them flying)
    if (!data.hooking && ("grappleFly" in data) && data.grappleFly)
        DungeonCartoon.GrappleLand(data, h)

    // E again while hooked (flying out or being pulled): let go - they keep
    // the speed they have, no hop at the end. Works outside the zone too
    // (a pull can carry them out of it).
    if (data.hooking)
    {
        if ((pressed & gc.key) && !data.grappleCancel)
            data.grappleCancel = true
        return
    }

    if (now >= data.zoneCheckAt)
    {
        data.zoneCheckAt = now + 0.2
        local inZone = DungeonCartoon.InGrappleZone(h)
        if (!inZone)
        {
            data.zoneHintAt = 0.0 // next time they walk in, tell them straight away
            DungeonCartoon.GrappleMarkerOff(data)
        }
        data.inZone = inZone
    }

    if (!data.inZone)
        return

    // Where they aim: can the hook reach it? (the marker, and the line under the reminder)
    if (!("aimAt" in data))
    {
        data.aimAt    <- 0.0
        data.aimState <- ""
        data.aimSaid  <- 0.0
    }
    if (now >= data.aimAt)
    {
        data.aimAt = now + gc.aimEvery
        local st = DungeonCartoon.GrappleAimState(data, now)
        if (st != data.aimState && now - data.aimSaid >= 0.25)
        {
            if (st == "in" && now >= data.grappleReadyAt)
                DungeonCartoon.SoundToPlayer(gc.aimSound, h, 0.6)
            data.aimState   = st
            data.zoneHintAt = 0.0 // (said at once)
        }
    }

    if (now >= data.zoneHintAt && !data.hooking)
    {
        data.zoneHintAt = now + gc.hintEvery
        data.aimSaid    = now
        DungeonCartoon.CenterMsg(h, gc.hint + "\n" + DungeonCartoon.GrappleAimLine(data.aimState, data, now))
    }

    if (!(pressed & gc.key))
        return

    // Shift + E is the heal mage's / necromancer's command key, not a grapple.
    if ((NetProps.GetPropInt(h, "m_nButtons") & IN_SPEED) && DungeonCartoon.HasCommandKey(data.cfg))
        return

    // (a message from pressing E stays up a moment before the aim line comes back)
    data.aimSaid    = now + 0.75
    data.zoneHintAt = now + 1.0

    if (now < data.grappleReadyAt)
    {
        DungeonCartoon.CenterMsg(h, format("Grapple: %ds", (data.grappleReadyAt - now + 0.99).tointeger()))
        return
    }

    local eye = h.EyePosition()
    local dir = DungeonCartoon.GetAimDirection(h)
    dir.Norm()
    local frac = DC_TraceLine(eye, eye + dir * gc.range, h)
    local dist = gc.range * frac

    // No cooldown spent unless it actually bites into something.
    if (frac >= 1.0)
    {
        DungeonCartoon.CenterMsg(h, "Nothing to hook onto - aim at a wall or ledge")
        return
    }
    if (dist < gc.minRange)
    {
        DungeonCartoon.CenterMsg(h, "Too close to hook")
        return
    }

    data.grappleReadyAt = now + gc.cooldown
    data.zoneHintAt     = now + gc.hintEvery + 2.0 // no reminder in the middle of a grapple
    DungeonCartoon.GrappleMarkerOff(data)
    DungeonCartoon.StartGrapple(data, eye, eye + dir * (dist - 4.0), dir)
}

// What their aim says right now: "in" (the hook reaches it), "far" (a wall,
// but out of reach), "close" (too close), "none" (nothing there) - and moves
// the marker to the spot.
function DungeonCartoon::GrappleAimState(data, now)
{
    local gc  = DungeonCartoon.GrappleCfg
    local h   = data.player
    local eye = h.EyePosition()
    local dir = DungeonCartoon.GetAimDirection(h)
    dir.Norm()
    local look = gc.range * 2.0
    local frac = DC_TraceLine(eye, eye + dir * look, h)
    local dist = look * frac
    local st = "none"
    if (frac < 1.0)
        st = (dist < gc.minRange) ? "close" : ((dist <= gc.range) ? "in" : "far")

    if (gc.aimMarker && (st == "in" || st == "far"))
    {
        local m = ("grappleMark" in data) ? data.grappleMark : null
        if (m == null || !m.IsValid())
        {
            m = SpawnEntityFromTable("env_sprite", { origin = eye, model = gc.markerSprite, rendermode = 5, rendercolor = gc.markerIn,
                renderamt = 255, scale = gc.markerScale, spawnflags = 1, targetname = "dungeon_cartoon_temp" })
            data.grappleMark <- m
            data.markColor   <- ""
        }
        if (m != null)
        {
            m.SetAbsOrigin(eye + dir * (dist - 6.0)) // (just off the wall)
            local c = (st == "far") ? gc.markerFar : ((now < data.grappleReadyAt) ? gc.markerWait : gc.markerIn)
            if (c != data.markColor)
            {
                data.markColor = c
                m.AcceptInput("Color", c, null, null)
                m.AcceptInput("ShowSprite", "", null, null)
            }
        }
    }
    else
        DungeonCartoon.GrappleMarkerOff(data, false)
    return st
}

// A sound only `p` hears (it follows them).
function DungeonCartoon::SoundToPlayer(name, p, volume = 1.0, pitch = 100)
{
    name = DungeonCartoon.PickSound(name) // (one file, or one of a list)
    local sd = DungeonCartoon.SnapRec(p)   // (round 49: valid and where from this frame's snapshot - asked on every hit)
    if (name == null || !DungeonCartoon.SoundCfg.enabled || p == null || !((sd != null) ? sd.sOk : p.IsValid()))
        return
    if ("MusicChanName" in DungeonCartoon)
    {
        name = DungeonCartoon.MusicChanName(name)   // (round 47: on the music volume - voices excepted)
        DungeonCartoon.PrecacheOnce(name)   // (round 49: once a name)
    }
    EmitSoundEx({ sound_name = name, volume = volume, pitch = pitch, channel = 0, entity = p, origin = (sd != null && sd.sAlive) ? sd.sOrg : p.GetOrigin(), filter_type = 4 }) // RECIPIENT_FILTER_SINGLE_PLAYER
}

// The line under the zone reminder.
function DungeonCartoon::GrappleAimLine(st, data, now)
{
    if (now < data.grappleReadyAt)
        return format("[ grapple ready in %ds ]", (data.grappleReadyAt - now + 0.99).tointeger())
    if (st == "in")
        return "[ IN RANGE - press E ]"
    if (st == "far")
        return "[ TOO FAR - get closer ]"
    if (st == "close")
        return "[ TOO CLOSE ]"
    return "[ aim at a wall or ledge ]"
}

// Hides the marker (kill: removes it).
function DungeonCartoon::GrappleMarkerOff(data, kill = true)
{
    if (!("grappleMark" in data) || data.grappleMark == null)
        return
    local m = data.grappleMark
    if (!m.IsValid())
    {
        data.grappleMark = null
        return
    }
    if (kill)
    {
        m.Kill()
        data.grappleMark = null
    }
    else if (data.markColor != "hidden")
    {
        m.AcceptInput("HideSprite", "", null, null)
        data.markColor = "hidden"
    }
}

// The hook flies out on its rope; when it bites, the player is pulled along
// the line to it (flying - see the header) with a streak behind them, and
// gets a hop at the end. Stops early - and cleans up - if they die, change
// team, let go (E), or something stops them.
function DungeonCartoon::StartGrapple(data, from, to, dir)
{
    local gc = DungeonCartoon.GrappleCfg
    local h  = data.player
    data.hooking       = true
    data.grappleCancel = false

    DungeonCartoon.GrappleCount++
    // (names from a short cycle: a new one every grapple would fill the server's string pool - 64 at once is plenty)
    local nm   = "dc_grapple_" + (DungeonCartoon.GrappleCount % 64)
    if ("AchAdd" in DungeonCartoon)
        DungeonCartoon.AchAdd(h, "hooks", 1)   // (Hookshot - achievements.nut)
    local rope = ("AchRopeColor" in DungeonCartoon) ? DungeonCartoon.AchRopeColor(h, gc.ropeColor) : gc.ropeColor
    local ents = []

    // the hook head: a glow (seen from far) and the hook itself, point first
    local hHead = SpawnEntityFromTable("env_sprite", {
        origin      = from
        model       = gc.headSprite
        rendermode  = 5
        rendercolor = gc.color
        renderamt   = 255
        scale       = 0.25
        spawnflags  = 1
        targetname  = nm + "_head"
    })
    local hHook = null
    if (gc.headModel != null)
    {
        hHook = SpawnEntityFromTable("prop_dynamic_override", { origin = from, angles = DungeonCartoon.GrappleHookAngles(dir), model = gc.headModel,
            solid = 0, disableshadows = 1, disablereceiveshadows = 1 })
        if (hHook != null)
            try { hHook.SetModelScale(gc.headScale, 0.0) } catch (e) {}
    }

    // the rope, from their hand to the head (a beam follows both by itself)
    local hHand = SpawnEntityFromTable("env_sprite", { origin = h.GetOrigin() + Vector(0, 0, gc.handHeight), model = gc.trail, rendermode = 5,
        rendercolor = rope, renderamt = 1, scale = 0.05, spawnflags = 1, targetname = nm + "_hand" })
    if (hHand != null)
        hHand.AcceptInput("SetParent", "!activator", h, null)
    local hRope = SpawnEntityFromTable("env_beam", { origin = from, LightningStart = nm + "_hand", LightningEnd = nm + "_head",
        texture = gc.trail, rendercolor = rope, renderamt = 255, BoltWidth = gc.ropeWidth, NoiseAmplitude = gc.ropeWobble, life = 0.0, spawnflags = 1 })
    if (hRope != null)
        hRope.AcceptInput("TurnOn", "", null, null)

    foreach (e in [hHook, hHand, hRope])
        if (e != null)
            ents.append(e)

    DungeonCartoon.ClassSound(gc.soundThrow, h, null, h)   // (round 47: !dc atksnd - the grapple's sounds by the mode: the grappler's)

    local total = (to - from).Length()
    local life  = total / gc.throwSpeed + total / gc.pullSpeed + 1.5

    DungeonCartoon.RunOverTime(from, life, { owner = h, data = data, head = hHead, hook = hHook, rope = hRope, ents = ents, trail = null,
        from = from, to = to, dir = dir, total = total, pulling = false, pullStart = 0.0, team = h.GetTeam(),
        best = 999999.0, bestAt = 0.0, steerAt = 0.0 }, function(s)
    {
        local gc = DungeonCartoon.GrappleCfg
        local o  = s.owner
        local done = !o.IsValid() || !o.IsAlive() || o.GetTeam() != s.team
        local hop  = false

        // Let go (E pressed again): straight to the clean-up below - their
        // velocity is left exactly as it is, so they fly on with the pull's
        // momentum instead of stopping or getting the end hop.
        if (!done && s.data.grappleCancel)
        {
            done = true
            DungeonCartoon.CenterMsg(o, "Grapple released")
            DungeonCartoon.ClassSound(gc.soundRelease, o, null, o)
        }

        if (!done && !s.pulling)
        {
            // The throw: the hook flies out.
            local t = (Time() - s.started) * gc.throwSpeed
            if (t < s.total)
            {
                local p = s.from + s.dir * t
                if (s.head != null && s.head.IsValid())
                    s.head.SetAbsOrigin(p)
                if (s.hook != null && s.hook.IsValid())
                    s.hook.SetAbsOrigin(p)
                return true
            }

            // It bites.
            if (s.head != null && s.head.IsValid())
                s.head.SetAbsOrigin(s.to)
            if (s.hook != null && s.hook.IsValid())
                s.hook.SetAbsOrigin(s.to)
            if (s.rope != null && s.rope.IsValid())
                s.rope.AcceptInput("Amplitude", "0", null, null) // taut
            DungeonCartoon.FxSparks(s.to)
            DungeonCartoon.Fx(s.to, "sword_impact", 0.4)
            DungeonCartoon.ClassSound(gc.soundBite, null, s.to, o)
            DungeonCartoon.ClassSound(gc.soundPull, o, null, o)
            s.pulling   = true
            s.pullStart = Time()
            s.bestAt    = Time()

            s.trail = SpawnEntityFromTable("env_spritetrail", {
                origin      = o.GetCenter()
                spritename  = gc.trail
                lifetime    = 0.4
                startwidth  = 10.0
                endwidth    = 2.0
                rendermode  = 5
                rendercolor = gc.color
                renderamt   = 200
            })
            if (s.trail != null)
                s.trail.AcceptInput("SetParent", "!activator", o, null)

            if (gc.flyPull)
            {
                o.SetMoveType(4, 0) // MOVETYPE_FLY - their own game flies them now
                s.data.grappleFly <- true
            }
            DungeonCartoon.GrappleSteer(s, o, true)
        }

        if (!done)
        {
            // The pull: straight at a point just off the wall.
            local anchor = s.to - s.dir * 24.0
            local d      = anchor - o.GetCenter()
            local dist   = d.Length()
            local now    = Time()
            if (dist < s.best - 16.0)
            {
                s.best   = dist
                s.bestAt = now
            }
            local passed  = dist > s.best + 40.0 // (steered past it)
            local timeout = now - s.pullStart >= s.total / gc.pullSpeed + 0.8

            if (dist > gc.arriveDist && !passed && !timeout)
            {
                if (!gc.flyPull)
                {
                    d.Norm()
                    o.SetAbsVelocity(d * gc.pullSpeed)
                    return true
                }
                // something in the way (no closer for a while): let go
                if (now - s.bestAt >= gc.stuckTime)
                    done = true
                if (!done)
                {
                    if (now >= s.steerAt)
                    {
                        s.steerAt = now + gc.steerEvery
                        DungeonCartoon.GrappleSteer(s, o, false)
                    }
                    return true
                }
            }
            else
                hop = true
        }

        if (hop)
        {
            // Arrived: a hop up and forward onto whatever they hooked. If
            // they hooked the edge of a platform (see FindLedgeTop), the hop is
            // sized to lift their feet over the top of it, and pushes them on
            // further - otherwise they'd hang level with the edge and drop.
            local f = Vector(s.dir.x, s.dir.y, 0)
            if (f.LengthSqr() > 0.0001)
                f.Norm()

            local up  = gc.hopUp
            local fwd = gc.hopForward
            local top = DungeonCartoon.FindLedgeTop(o, s.to, f)
            if (top != null)
            {
                local climb = top - o.GetOrigin().z + gc.ledgeClearance
                if (climb > 0.0)
                {
                    local need = sqrt(2.0 * gc.gravity * climb)
                    if (need > up)
                        up = (need < gc.ledgeMaxUp) ? need : gc.ledgeMaxUp
                }
                fwd = gc.ledgeForward
            }
            DungeonCartoon.GrappleLand(s.data, o)
            o.SetAbsVelocity(Vector(f.x * fwd, f.y * fwd, up))
        }

        // Clean up (arrived, let go, stopped, died, or switched team).
        if (s.head != null && s.head.IsValid())
            s.head.Kill()
        if (s.trail != null && s.trail.IsValid())
            s.trail.Kill()
        foreach (e in s.ents)
            if (e.IsValid())
                e.Kill()
        DungeonCartoon.GrappleLand(s.data, o)
        s.data.hooking = false
        if ("aimState" in s.data)
            s.data.aimState = "" // (the aim line comes back as soon as it's over)
        return false
    })
}

// Back to walking after a flown pull (their velocity is kept).
function DungeonCartoon::GrappleLand(data, h)
{
    if (!("grappleFly" in data) || !data.grappleFly)
        return
    data.grappleFly = false
    if (h != null && h.IsValid())
        h.SetMoveType(2, 0) // MOVETYPE_WALK
}

// Aims the pull at the hook: at once (force), or only if they've drifted off
// course / slowed down - every change is a correction a lagging player feels,
// so it's kept to the ones that matter.
function DungeonCartoon::GrappleSteer(s, o, force)
{
    local gc = DungeonCartoon.GrappleCfg
    local d  = (s.to - s.dir * 24.0) - o.GetCenter()
    if (d.LengthSqr() < 1.0)
        return
    d.Norm()
    local want = d * gc.pullSpeed
    // off the floor at the start (flying along the ground can catch on it)
    if (gc.flyPull && (o.GetFlags() & FL_ONGROUND) && want.z < 60.0)
        want = Vector(want.x, want.y, 60.0)
    if (!force)
    {
        local v = o.GetAbsVelocity()
        local l = v.Length()
        if (l >= gc.pullSpeed * 0.7 && (v.x * d.x + v.y * d.y + v.z * d.z) / l >= cos(gc.steerAngle * 0.01745329))
            return // on course
    }
    o.SetAbsVelocity(want)
}

// The hook model's angles for flying along `dir`, point first (the model
// hangs upright, its hook at the bottom).
function DungeonCartoon::GrappleHookAngles(dir)
{
    local flat = sqrt(dir.x * dir.x + dir.y * dir.y)
    local pitch = -atan2(dir.z, flat) * 57.29578
    local yaw   = atan2(dir.y, dir.x) * 57.29578
    return Vector(pitch - 90.0, yaw, 0)
}

// Did the hook bite the EDGE of something they can stand on? Looks just past
// the hook point (flat direction `f`) for a floor at or above the hook's
// height, within ledgeProbe, with room for a player on it. Returns that
// floor's height, or null (a plain wall).
function DungeonCartoon::FindLedgeTop(h, hookPos, f)
{
    local gc    = DungeonCartoon.GrappleCfg
    local probe = hookPos + f * 24.0 + Vector(0, 0, gc.ledgeProbe)

    // Starting inside solid means the wall goes on up - no top within reach.
    local down = DC_TraceLine(probe, probe - Vector(0, 0, gc.ledgeProbe + 16.0), h)
    if (down <= 0.0 || down >= 1.0)
        return null

    local top = probe.z - (gc.ledgeProbe + 16.0) * down
    if (top < hookPos.z - 8.0)
        return null

    // Head room for a player standing there.
    if (DC_TraceLine(Vector(probe.x, probe.y, top + 4.0), Vector(probe.x, probe.y, top + 76.0), h) < 1.0)
        return null

    return top
}

// ------------------------------------------------------------ precache
PrecacheModel(DungeonCartoon.GrappleCfg.headSprite)
PrecacheModel(DungeonCartoon.GrappleCfg.trail)
PrecacheModel(DungeonCartoon.GrappleCfg.markerSprite)
DungeonCartoon.PrecacheSoundEntry(DungeonCartoon.GrappleCfg.aimSound)
if (DungeonCartoon.GrappleCfg.headModel != null)
    PrecacheModel(DungeonCartoon.GrappleCfg.headModel)
DungeonCartoon.PrecacheSoundEntry(DungeonCartoon.GrappleCfg.soundThrow)
DungeonCartoon.PrecacheSoundEntry(DungeonCartoon.GrappleCfg.soundBite)
DungeonCartoon.PrecacheSoundEntry(DungeonCartoon.GrappleCfg.soundPull)
DungeonCartoon.PrecacheSoundEntry(DungeonCartoon.GrappleCfg.soundRelease)
