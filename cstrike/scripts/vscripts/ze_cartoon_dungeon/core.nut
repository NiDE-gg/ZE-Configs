// =============================================================================
// Core.nut - what MapManager.nut used to define itself: the player model
// setup, attacks, projectiles, damage, the shared per-player think... Loaded
// ONCE per map by MapManager.nut (like every other file here) - see the
// "Loaded once per map" note there.
// =============================================================================

// What the model prop is parented to. On a dedicated server the player's own
// entity doesn't carry its facing to the other clients, so a prop parented
// to it stops turning with them (worked fine on a listen server, where the
// local player's angles are predicted). The player's KNIFE is parented to
// the player and follows the model, and is what dsvd_arena.nut parents its
// player hitboxes to for the same reason - so the prop goes on the knife.
//   parent      "knife" (default) or "player" (the old behaviour) - switch live
//               with DC_PropKnife / DC_PropPlayer to compare on a real server
//   cancelPitch whether to cancel the view pitch/roll the prop inherits from
//               its parent (see UpdateAnimation). null = automatic: cancel
//               it when parented to the PLAYER (whose entity carries the
//               view pitch), don't when parented to the KNIFE (which
//               doesn't - cancelling there tilts the model backwards by
//               exactly the amount you look down). true/false force it:
//               DC_PropPitchOn / DC_PropPitchOff / DC_PropPitchAuto.
//   yawToEye    true = also turn the prop to face where the player is AIMING
//               (horizontally), instead of just inheriting the parent's yaw,
//               which is the body's facing - that lags the aim until you
//               turn past a threshold or move. Corrects using the parent's
//               server-side yaw, so it assumes the server and clients agree
//               on that yaw; if the model spins faster than you turn, turn
//               it off again. DC_PropYawEye / DC_PropYawParent.
// -----------------------------------------------------------------------
//   knifeOffsetZ  height added to the prop's local position while it hangs off
//               the KNIFE. The player's own origin is at their feet, but the
//               knife's attachment point is higher up, so a prop parented to
//               it floats above the ground by roughly that much - this pulls
//               it back down (negative = down). Tune it live with
//               DC_PropDown / DC_PropUp (4 units a step) and
//               DC_PropDownMore / DC_PropUpMore (16 a step) until the
//               model's feet sit on its shadow, then set the value here.
//               Not applied when parented to the player.
DungeonCartoon.PropCfg <- {
    parent      = "knife"
    cancelPitch = null
    yawToEye    = false
    knifeOffsetZ = -30.0
}

// -----------------------------------------------------------------------
// Infection death sequence. When a human is switched to the zombie team
// (infected by a zombie's knife, or picked as a mother zombie) they don't get
// their zombie model straight away: they keep their HUMAN model, which plays
// its death animation, while they're frozen (FL_FROZEN - the engine also
// zeroes a frozen player's attack buttons, so a newly infected player can't
// knife anyone and infect them mid-animation; their weapons' next-attack time
// is pushed out as well, as a second lock). When the animation finishes
// they're rebuilt as a zombie exactly like any other zombie spawn.
//   anim     the sequence played once (all the models share the same set)
//   poseAnim looping pose held after it, so the model stays down until the swap
//   duration seconds to freeze for IF the sequence's real length can't be read
//            (normally it's read from the model, so the freeze matches the animation)
//   enabled  false = no sequence, switch to the zombie model at once
//   corpses  what happens on a real DEATH: the player's model is a child of
//            their knife, and the engine removes the knife with the player,
//            taking the model with it - so it used to just vanish. Now a fresh
//            unparented copy of their model is left at the spot, playing anim
//            then holding poseAnim for corpseLifetime seconds, and the
//            engine's own ragdoll is hidden so the two don't overlap.
// -----------------------------------------------------------------------
// -----------------------------------------------------------------------
// Debug drawing (the melee hit volume and the arrow/fireball paths), for
// testing only. OFF by default: these draw for a listen-server host only, and
// on a dedicated server every call logs "UTIL_GetListenServerHost() called
// from a dedicated server or single-player game". With the switch off
// nothing is called at all, so there's no log spam.
//   set DungeonCartoon.DebugDraw to true here, or flip it live from the console:
//     ent_fire mapmanager callscriptfunction DC_DebugDrawOn
//     ent_fire mapmanager callscriptfunction DC_DebugDrawOff
//     ent_fire mapmanager callscriptfunction DC_DebugDrawToggle
// -----------------------------------------------------------------------
DungeonCartoon.DebugDraw <- false  // (2026-10-16 - the user: "UTIL_GetListenServerHost() ... spammed" online - shipped ON by mistake) !dc hitboxes turns it on

function DungeonCartoon::DebugBox(center, mins, maxs, r, g, b, a, seconds)
{
    if (DungeonCartoon.DebugDraw)
        DebugDrawBox(center, mins, maxs, r, g, b, a, seconds)
}

function DungeonCartoon::DebugLine(from, to, r, g, b, noDepth, seconds)
{
    if (DungeonCartoon.DebugDraw)
        DebugDrawLine(from, to, r, g, b, noDepth, seconds)
}

// The outline of a box that runs `length` forward from `start` (yaw only,
// `fwd` is a flat unit vector), `width` to each side and `halfHeight` above
// and below start - the melee hit volume - as 12 debug lines.
function DungeonCartoon::DebugMeleeBox(start, fwd, length, width, halfHeight, r, g, b, seconds)
{
    if (!DungeonCartoon.DebugDraw)
        return

    local side = Vector(-fwd.y, fwd.x, 0)
    local c = []

    foreach (z in [-halfHeight, halfHeight])
    {
        foreach (f in [0.0, length])
        {
            foreach (sd in [-width, width])
                c.append(Vector(start.x + fwd.x * f + side.x * sd, start.y + fwd.y * f + side.y * sd, start.z + z))
        }
    }

    // corners: index = z*4 + f*2 + s
    foreach (e in [[0,1],[2,3],[0,2],[1,3],[4,5],[6,7],[4,6],[5,7],[0,4],[1,5],[2,6],[3,7]])
        DungeonCartoon.DebugLine(c[e[0]], c[e[1]], r, g, b, true, seconds)
}

function DungeonCartoon::SetDebugDraw(on)
{
    DungeonCartoon.DebugDraw = on
    ClientPrint(null, DC_PRINT_CHAT, "\x0766FF66Debug drawing: " + (on ? "ON" : "OFF") + ".")
}

::DC_DebugDrawOn     <- function() { DungeonCartoon.SetDebugDraw(true) }
::DC_DebugDrawOff    <- function() { DungeonCartoon.SetDebugDraw(false) }
::DC_DebugDrawToggle <- function() { DungeonCartoon.SetDebugDraw(!DungeonCartoon.DebugDraw) }

// -----------------------------------------------------------------------
// Map settings - what the MapSettings logic_relay used to do in Hammer, now
// sent from here every round, IN ORDER, and only then do the players get
// their character models (a model hung off a knife that the weapon rules
// then take away, or a zr_class_reload landing on top of it, is how models
// went missing). Sent through the map's point_servercommand ("console" -
// one is made if there isn't one). Each entry is [delay, command]; the
// models go on `settle` seconds after the last one.
// Resend them now with the admin command !dc settings.
// (Remove the MapSettings relay's OnSpawn outputs in Hammer - otherwise
// everything is sent twice.)
// -----------------------------------------------------------------------
DungeonCartoon.MapSettingsCfg <- {
    enabled  = true
    commands = [
        [0.0,  "zr_class_modify humans immunity_mode kill"],
        [0.0,  "mp_roundtime 30"],
        [0.0,  "sm_consolechatmanager_hud 0"],   // (round 47 - the user: the console chat manager's HUD text off on this map)
        [0.0,  "zr_zcleanse_enabled 0"],    // (round 47 - the user: ZR's zombie cleanse off on this map)
        [0.0,  "zr_restrict all"],          // no guns: every weapon off...
        [0.05, "zr_class_reload @ct"],
        [0.05, "zr_unrestrict knife"],      // ...except these
        [0.05, "zr_unrestrict assaultsuit"],   // kevlar + helmet
    ]
    settle   = 0.3
    server   = "console" // the point_servercommand to use
}
DC_EveryRound(function() { DungeonCartoon.MapSettingsReadyAt <- -1.0 }) // this round: -1 = not sent yet, else when the models may go on (this file runs again every round)

// -----------------------------------------------------------------------
// Later(delay, fn): fn() `delay` seconds from now - on the scripts' own timer, never an EntFire. (Round 15: an
// EntFire / AcceptInput parameter - RunScriptCode "...ClearSlow(self, 17345)" - is kept in the server's game string
// pool until the map changes; a new one every time, thousands a fight, fills it - 65k strings - and the server
// crashes, "CUtlRBTree overflow". Code with numbers in it goes through here instead.)
// -----------------------------------------------------------------------
// (round 47 - the server: "FATAL ERROR: CUtlRBTree overflow!" at a boss's death, 64 players, hours in - the string pool
// full) every distinct text the scripts give a game_text / point_worldtext is kept by the engine until the map changes.
// PoolOk(text): true if it may be sent - one already sent always may; a NEW one only while fewer than `budget` distinct
// ones went (the map's own entities, models, sounds and the server's plugins need the rest of the ~65k). Per map (the
// VM starts over on a map change, as the pool does).
DungeonCartoon.PoolCfg <- { budget = 15000 }
DC_Keep("PoolSeen", {})
DC_Keep("PoolFull", false)
function DungeonCartoon::PoolOk(s)
{
    if (s in DungeonCartoon.PoolSeen)
        return true
    if (DungeonCartoon.PoolSeen.len() >= DungeonCartoon.PoolCfg.budget)
    {
        if (!DungeonCartoon.PoolFull)
        {
            DungeonCartoon.PoolFull = true
            printl("[DC] string budget reached (" + DungeonCartoon.PoolCfg.budget + " distinct texts) - no new game_text / world text this map")
        }
        return false
    }
    DungeonCartoon.PoolSeen[s] <- true
    return true
}

DC_Keep("LaterQueue", [])   // [due time, fn] - (a round restart doesn't drop them: each fn checks what it touches)

function DungeonCartoon::Later(delay, fn)
{
    DungeonCartoon.LaterQueue.append([Time() + delay, fn, ("SoundBy" in DungeonCartoon) ? DungeonCartoon.SoundBy : null])   // (round 47: whose it is - atksnd)
    DungeonCartoon.EnsureLaterThink()
}

function DungeonCartoon::EnsureLaterThink()
{
    local e = ("LaterEnt" in DungeonCartoon) ? DungeonCartoon.LaterEnt : null
    if (e != null && e.IsValid())
        return
    e = Entities.FindByName(null, "dungeon_cartoon_later")   // (one that lived through a round restart)
    if (e == null || !e.IsValid())
        e = SpawnEntityFromTable("info_target", { targetname = "dungeon_cartoon_later" })
    if (e == null)
        return
    e.ValidateScriptScope()
    e.GetScriptScope().Think <- DungeonCartoon.LaterThink
    AddThinkToEnt(e, "Think")
    DungeonCartoon.LaterEnt <- e
}

function DungeonCartoon::LaterThink()
{
    local q = DungeonCartoon.LaterQueue
    if (q.len() == 0)
        return 0.1
    local now = Time()
    local due = []
    for (local i = q.len() - 1; i >= 0; i--)
        if (q[i][0] <= now)
        {
            due.append(q[i])
            q.remove(i)
        }
    for (local i = due.len() - 1; i >= 0; i--)   // (in the order they were queued)
    {
        DungeonCartoon.SoundBy = (due[i].len() > 2) ? due[i][2] : null
        try { due[i][1]() }
        catch (err) { printl("[DC] Later: " + err) }
        DungeonCartoon.SoundBy = null
    }
    return -1
}

function DungeonCartoon::ServerCommandEnt()
{
    local cfg = DungeonCartoon.MapSettingsCfg
    for (local e = null; e = Entities.FindByName(e, cfg.server); )
    {
        if (e.GetClassname() == "point_servercommand")
            return e
    }
    local any = Entities.FindByClassname(null, "point_servercommand")
    if (any != null)
        return any
    return SpawnEntityFromTable("point_servercommand", { targetname = "dungeon_cartoon_servercommand" })
}

// Sends this round's map settings (again, with force).
function DungeonCartoon::ApplyMapSettings(force = false)
{
    local cfg = DungeonCartoon.MapSettingsCfg
    if (!cfg.enabled)
        return
    if (DungeonCartoon.MapSettingsReadyAt >= 0.0 && !force)
        return

    local ent = DungeonCartoon.ServerCommandEnt()
    // (2026-10-13 - the user: "zr_zcleanse_enabled" and "sm_consolechatmanager_hud 0" don't take) each command in the
    // console as it's sent: whatever the server answers (unknown command, a filter plugin's refusal) prints next to it
    printl("[DC] map settings -> point_servercommand " + ((ent != null) ? ent.GetName() : "NONE (not sent)") + ": " + cfg.commands.len() + " commands")
    local last = 0.0
    foreach (c in cfg.commands)
    {
        local cmd = c[1]
        if (cmd.find("mp_roundtime") == 0 && ("MarathonOn" in DungeonCartoon) && DungeonCartoon.MarathonOn())
            cmd = "mp_roundtime " + DungeonCartoon.MarathonCfg.roundTime   // (a marathon: the longest round there is)
        printl("[DC]   " + cmd + ((c[0] > 0.0) ? "   (in " + c[0] + " s)" : ""))
        if (ent != null)
            EntFireByHandle(ent, "Command", cmd, c[0], null, null)
        if (c[0] > last)
            last = c[0]
    }
    DungeonCartoon.MapSettingsReadyAt = Time() + last + cfg.settle
}

// Whether the players' models may go on yet this round - sends the settings
// first if nobody has yet.
function DungeonCartoon::MapSettingsReady()
{
    if (!DungeonCartoon.MapSettingsCfg.enabled)
        return true
    if (DungeonCartoon.MapSettingsReadyAt < 0.0)
        DungeonCartoon.ApplyMapSettings()
    return Time() >= DungeonCartoon.MapSettingsReadyAt
}

DungeonCartoon.DeathCfg <- {
    enabled  = true
    anim     = "death_b"
    poseAnim = "death_b_pose"
    duration = 2.7
    corpses        = true  // when a player actually DIES, leave a model that plays the animation where they fell (instead of the model vanishing at once)
    log             = true  // print corpse spawn/skip info to the server console (to diagnose)
    corpseLifetime = 10.0  // seconds before that corpse model is removed (the engine also clears it at round restart)
}

// (2026-12-21) CS:S build 11345315 (2026-12-15) broke NetProps reads of networked ARRAY props by their plain name
// (m_hMyWeapons -> null, m_iPing -> -1; Valve issue Source-1-Games#8554). A server running srcdslab's
// FixVScriptArrayNetProps (the main one) reads them fine; a local game doesn't. The "DataMap." name still reads there, so
// the first read of each prop finds out which name works and every read after uses that one (no extra calls once known).
if (!("ArrayPropName" in DungeonCartoon)) DungeonCartoon.ArrayPropName <- {}
function DungeonCartoon::ArrayEnt(e, prop, i)
{
    local known = DungeonCartoon.ArrayPropName
    local v = null
    if (prop in known)
    {
        try { v = NetProps.GetPropEntityArray(e, known[prop], i) } catch (x) {}
        return v
    }
    try { v = NetProps.GetPropEntityArray(e, prop, i) } catch (x) {}
    if (v != null) { known[prop] <- prop; return v }
    try { v = NetProps.GetPropEntityArray(e, "DataMap." + prop, i) } catch (x) { v = null }
    if (v != null) known[prop] <- "DataMap." + prop
    return v
}
function DungeonCartoon::ArrayInt(e, prop, i, none)
{
    local known = DungeonCartoon.ArrayPropName
    local v = -1
    if (prop in known)
    {
        try { v = NetProps.GetPropIntArray(e, known[prop], i) } catch (x) { v = -1 }
        return (v == null || v < 0) ? none : v
    }
    try { v = NetProps.GetPropIntArray(e, prop, i) } catch (x) { v = -1 }
    if (v != null && v >= 0) { known[prop] <- prop; return v }
    try { v = NetProps.GetPropIntArray(e, "DataMap." + prop, i) } catch (x) { v = -1 }
    if (v != null && v >= 0) { known[prop] <- "DataMap." + prop; return v }
    return none
}

// The player's knife entity, or null. Same m_hMyWeapons walk dsvd_arena.nut uses.
function DungeonCartoon::GetPlayerKnife(hPlayer)
{
    if (hPlayer == null || !hPlayer.IsValid())
        return null

    try
    {
        for (local i = 0; i < 6; i++)
        {
            local w = DungeonCartoon.ArrayEnt(hPlayer, "m_hMyWeapons", i)

            if (w != null && w.IsValid() && w.GetClassname() == "weapon_knife")
                return w
        }
    }
    catch (e) {}

    return null
}

// What a new prop for hPlayer should be parented to right now: their knife
// when PropCfg says so and they have one, otherwise the player themselves.
// (round 35 - the user: "everything thats parented to the eyes etc should be to the knife so it wont float around")
// What an effect on a player hangs on: their model - it rides the knife and only turns left and right - not the player
// (their own frame tilts with their view: a glow on it swings up and down as they look about). No model yet: the knife.
function DungeonCartoon::FxHolder(p)
{
    if (p == null || !p.IsValid() || p.GetClassname() != "player")
        return p
    local d = DungeonCartoon.RecordOf(p)
    if (d != null && ("prop" in d) && d.prop != null && d.prop.IsValid())
        return d.prop
    return DungeonCartoon.GetPropParent(p)
}

function DungeonCartoon::GetPropParent(hPlayer)
{
    if (DungeonCartoon.PropCfg.parent == "knife")
    {
        local knife = DungeonCartoon.GetPlayerKnife(hPlayer)
        if (knife != null)
            return knife
    }

    return hPlayer
}

// -----------------------------------------------------------------------
// Role/class configs (one entry per role in DungeonCartoon.Models) now live
// in separate per-faction files for easier editing - ZombieCharacters.nut
// (also defines DungeonCartoon.ZombieRoles) and HumanCharacters.nut. Both
// just add directly into DungeonCartoon.Models, so it has to be created
// (empty) here first. See either file's header comment for the config
// field reference; TryAttack()/SpawnAttackHitbox()/SpawnHomingProjectile()
// below are what actually read attackType/attackDamage/etc at runtime.
// -----------------------------------------------------------------------
DungeonCartoon.Models <- {}

// Every model / particle / sprite the classes use (once all of them are in).
function DungeonCartoon::PrecacheAll()
{
    foreach (role, cfg in DungeonCartoon.Models)
    {
        PrecacheModel(cfg.model)

        // Every field whose name ends in "particle" (projectileParticle,
        // hitEffectParticle, the right-click special's particles, ...).
        foreach (tbl in [cfg, ("special" in cfg) ? cfg.special : {}, ("summon" in cfg) ? cfg.summon : {},
                         ("passive" in cfg) ? cfg.passive : {}, ("passiveFx" in cfg) ? cfg.passiveFx : {},
                         ("movement" in cfg) ? cfg.movement : {}])
        {
            foreach (k, v in tbl)
            {
                if (typeof k == "string" && typeof v == "string" && k.len() >= 8
                    && k.tolower().slice(k.len() - 8) == "particle")
                    PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = v })
            }
        }

        if ("projectileModel" in cfg)
            PrecacheModel(cfg.projectileModel)

        foreach (k in ["projectileSprite", "projectileTrail", "impactSprite"])
            if (k in cfg)
                PrecacheModel(cfg[k])

        if (("passive" in cfg) && cfg.passive != null && ("glowSprite" in cfg.passive))
            PrecacheModel(cfg.passive.glowSprite)

        if (("movement" in cfg) && cfg.movement != null)
        {
            foreach (k in ["glowSprite"])
                if (k in cfg.movement)
                    PrecacheModel(cfg.movement[k])
        }

        if ("smokeBombModel" in cfg)
            PrecacheModel(cfg.smokeBombModel)

        if ("summon" in cfg)
            PrecacheModel(cfg.summon.model)
    }
}


// -----------------------------------------------------------------------
// How many players currently have `role` (SetupPlayer/TeardownPlayer keep
// counted from the player records as players spawn/die/disconnect/respawn).
// -----------------------------------------------------------------------
function DungeonCartoon::GetRoleCount(role)
{
    // Counted from the live player records every time, rather than a
    // running total kept alongside them - a total can drift (a missed
    // teardown somewhere) and a drifted count makes a class look full, so
    // everyone falls back to the default class.
    local n = 0
    foreach (idx, d in DungeonCartoon.Players)
    {
        if (d.role == role || (("formOf" in d.cfg) && d.cfg.formOf == role))   // (round 24: a Druid in a form is still a Druid)
            n++
    }
    return n
}


// -----------------------------------------------------------------------
// Picks a role from `roles`, preferring any that are under their
// configured maxCount (a role with no maxCount is treated as uncapped).
// Falls back to defaultRole - expected to be uncapped - once everything
// else in the list is full. Faction-agnostic: this is what makes the
// population cap reusable for humans later (see HumanCharacters.nut's
// header comment) rather than being zombie-specific logic.
//
// Roles also have an optional `priority` (absent = 0, higher fills first).
// Only the highest-priority tier that still has room is considered - e.g.
// heal_mage's priority 1 means it's picked over every priority-0 role as
// long as it has a free slot, and only once heal_mage itself is full does
// selection fall through to the normal priority-0 pool.
// -----------------------------------------------------------------------
function DungeonCartoon::PickRole(roles, defaultRole)
{
    local bestPriority = null
    local available    = []
    local defaults     = (typeof defaultRole == "array") ? defaultRole : [defaultRole]

    foreach (role in roles)
    {
        if (defaults.find(role) != null)
            continue // only used as the overflow fallback, handled below

        local cfg = DungeonCartoon.Models[role]
        local cap = ("maxCount" in cfg) ? cfg.maxCount : null

        if (cap != null && DungeonCartoon.GetRoleCount(role) >= cap)
            continue // full

        local priority = ("priority" in cfg) ? cfg.priority : 0

        if (bestPriority == null || priority > bestPriority)
        {
            bestPriority = priority
            available = [role]
        }
        else if (priority == bestPriority)
        {
            available.append(role)
        }
    }

    if (available.len() > 0)
        return available[RandomInt(0, available.len() - 1)]

    // the overflow: the default class with the fewest players (a tie: random)
    local pick = []
    local least = null
    foreach (role in defaults)
    {
        if (roles.find(role) == null && defaults.len() > 1)
            continue
        local n = DungeonCartoon.GetRoleCount(role)
        if (least == null || n < least)
        {
            least = n
            pick = [role]
        }
        else if (n == least)
            pick.append(role)
    }
    if (pick.len() == 0)
        return defaults[0]
    return pick[RandomInt(0, pick.len() - 1)]
}

// -----------------------------------------------------------------------
// Decide which role a player should get, or null if they shouldn't get a
// model at all (spectator/unassigned only now - both zombies and humans
// get the prop_dynamic swap).
// -----------------------------------------------------------------------
function DungeonCartoon::GetRoleForPlayer(hPlayer)
{
    // This map's team indices: 1 = spectator, 2 = zombie (T), 3 = human (CT).
    // OnGameEvent_round_start below has its own cheap copy of this same
    // team check (to filter without actually picking a role) - keep both
    // in sync if this ever changes.
    local team = hPlayer.GetTeam()

    // Their preferred class for that team (Classes.nut) if it has room,
    // otherwise random - and if it isn't their first choice, one plain line
    // saying why ("Mage is full, so...").
    if (team == 2 || team == 3)
        return DungeonCartoon.ChooseRole(hPlayer, team)

    return null // spectator/unassigned
}

// -----------------------------------------------------------------------
// Build (or rebuild) a player's prop_dynamic.
// -----------------------------------------------------------------------
// forcedRole: rebuild with the same class instead of rolling a new one (used
// when only the prop needs recreating - see the checks in the shared think).
// dying: the infection death sequence - the (human) forcedRole model is built
// and plays its death animation while the player is frozen, and nothing else
// about them (health, speed, skin) is touched. See DeathCfg / BeginDeathSequence.
// The shared per-player think (every frame) - see SetupPlayer, which
// creates the entity running it.
DC_Keep("ThinkTick", 0)   // (round 46: PlayerThink's ticks counted - the staggered slow upkeep)

// (round 49 - the user: "make this run super smooth with 64 players") the frame's snapshot: each player's engine answers -
// valid, alive, team, where, the eyes, flags, buttons - asked ONCE a frame by whichever think runs first (the camera's or
// PlayerThink), then read by everything else this frame: the per-player thinks and the "who's near" scans (no entity
// search + a question per player each). A record's fields: sAt (the frame - Snap.at), sOk, sAlive; living: sTeam, sOrg,
// sCz (its centre's height - GetCenter), sAng, sFlags, sBtn, sEyePos (players with a camera, and humans; else null).
// Snap.list / humans / zombies: the living ones. A record made since (a join, a class switch) has no sAt: asked directly.
DC_Keep("Snap", { at = -1.0, list = [], humans = [], zombies = [], ix = {}, all = [] })
function DungeonCartoon::SnapFrame(now)
{
    local sn = DungeonCartoon.Snap
    if (sn.at == now)
        return sn
    sn.at = now
    local list = [], hum = [], zom = []
    // the players that exist are found (one search - it stands in for asking each record "still valid?"); a living one
    // with no record yet (just spawned, set up a moment later) gets a stand-in, so the scans still see it
    local by = {}, ix = {}
    foreach (idx, d in DungeonCartoon.Players)
    {
        d.sAt <- now
        d.sOk <- false
        d.sAlive <- false
        if (d.player != null)
        {
            by[d.player] <- d
            ix[d.player] <- idx   // (IdxOf: a player's slot without asking - it never changes while they're there)
        }
    }
    sn.ix = ix
    local all = []
    for (local h = null; h = Entities.FindByClassname(h, "player"); )
    {
        all.append(h)   // (Snap.all: every player there this frame - dead and spectating too)
        local d = (h in by) ? by[h] : null
        local alive = h.IsAlive()
        if (d != null)
        {
            d.sOk = true
            d.sAlive = alive
        }
        if (!alive)
            continue
        if (d == null)
            d = { player = h, cfg = {}, dying = false, camera = null, standIn = true, sAt = now, sOk = true, sAlive = true }
        local team = h.GetTeam()
        local o = h.GetOrigin()
        local fl = h.GetFlags()
        d.sTeam <- team
        d.sOrg <- o
        d.sFlags <- fl
        d.sCz <- o.z + (((fl & FL_DUCKING) != 0) ? 27.0 : 36.0)   // (a player's GetCenter: the middle of its box - 72 tall, 54 ducked)
        d.sAng <- h.EyeAngles()
        d.sBtn <- NetProps.GetPropInt(h, "m_nButtons")
        d.sEyePos <- (d.camera != null || team == DC_HUMAN_TEAM) ? h.EyePosition() : null
        list.append(d)
        if (team == DC_HUMAN_TEAM)
            hum.append(d)
        else if (team == DC_ZOMBIE_TEAM)
            zom.append(d)
    }
    sn.list = list
    sn.humans = hum
    sn.zombies = zom
    sn.all = all
    return sn
}

// (round 49) a player's record in this frame's snapshot - its answers (sOk, sAlive, sTeam, sOrg...) without asking -
// or null: not a player with a record, or the snapshot isn't this frame's (an event between the thinks)
function DungeonCartoon::SnapRec(h)
{
    local sn = DungeonCartoon.Snap
    if (h == null || !(h in sn.ix) || sn.at != Time())
        return null
    local i = sn.ix[h]
    if (!(i in DungeonCartoon.Players))
        return null
    local d = DungeonCartoon.Players[i]
    return (d.player == h && ("sAt" in d) && d.sAt == sn.at) ? d : null
}

// (round 49) a sound precached once - PrecacheSound again on every play asked the engine each time
DC_Keep("PrecachedSnd", {})
function DungeonCartoon::PrecacheOnce(name)
{
    if (!(name in DungeonCartoon.PrecachedSnd))
    {
        PrecacheSound(name)
        DungeonCartoon.PrecachedSnd[name] <- true
    }
}

// (round 49) a player's slot (entindex) - from the snapshot's map when they have a record, else asked
function DungeonCartoon::IdxOf(h)
{
    local ix = DungeonCartoon.Snap.ix
    return (h in ix) ? ix[h] : h.entindex()
}

// (round 49) this frame's snapshot is there (a think took it) - a scan may read it instead of asking the engine
function DungeonCartoon::SnapFresh()
{
    return DungeonCartoon.Snap.at == Time()
}

// (round 49) the living players of a team, from the snapshot ([] for no team)
function DungeonCartoon::SnapTeam(team)
{
    return (team == DC_HUMAN_TEAM) ? DungeonCartoon.Snap.humans : ((team == DC_ZOMBIE_TEAM) ? DungeonCartoon.Snap.zombies : [])
}

// (round 49) how far point c is from a snapshot player's box, squared - as Entities.FindByClassnameWithin measures it (to
// the nearest point of the box: 32 wide, 72 tall - 54 ducked - from the feet; 0 inside)
function DungeonCartoon::SnapDist2(d, c)
{
    local o = d.sOrg
    local dx = c.x - o.x, dy = c.y - o.y, dz = c.z - o.z
    local top = (d.sCz - o.z) * 2.0
    dx = (dx > 16.0) ? dx - 16.0 : ((dx < -16.0) ? -dx - 16.0 : 0.0)
    dy = (dy > 16.0) ? dy - 16.0 : ((dy < -16.0) ? -dy - 16.0 : 0.0)
    dz = (dz > top) ? dz - top : ((dz < 0.0) ? -dz : 0.0)
    return dx * dx + dy * dy + dz * dz
}
function DungeonCartoon::PlayerThink()
{
    // Backstop alongside OnGameEvent_player_death: if a player's real
    // entity is dead or gone but their prop is still hanging around
    // (event didn't fire, timing edge case, whatever), tear it down
    // within one think instead of leaving it stuck on the corpse.
    // Deletions are collected and applied after the loop, not during
    // it - mutating DungeonCartoon.Players mid-foreach isn't safe.
    // (round 46 - the user's SCRIPT PERF WARNINGs: "PlayerThink ran long" didn't say what) the map-wide work runs in its own
    // named thinks - TickWorld / TickRecords / TickHud / TickJourney (EnsurePlayerThink) - so a warning names the part;
    // this one is the players' own

    // (round 46 - the user: "we overall need to optimize our code") the cosmetic per-player upkeep (the Tavern's quick feet,
    // the hurt glow, the guide's tips) once every `slowEvery` ticks per player - staggered by player, so it's spread
    DungeonCartoon.ThinkTick++
    DungeonCartoon.MeleeBoxTick(Time())   // (round 47: the swings' boxes - no entity each now)
    local slowEvery = 4
    local toTeardown = []
    local toRefresh  = [] // team changed: rebuild as a fresh class for the new team
    local toRebuild  = [] // prop lost / knife replaced: rebuild the SAME class
    local toFinish   = [] // death animation over: become a zombie
    local now        = Time()
    DungeonCartoon.SnapFrame(now)   // (round 49: this frame's engine answers - unless the camera's think took them already)

    foreach (idx, data in DungeonCartoon.Players)
    {
        // (round 47 - the user: 11 ms a tick at 64 players) each engine question once a player a tick - IsValid was asked
        // twice here, the eye angles here, in UpdateAnimation and in the camera
        local hp_ = data.player
        local sn_ = ("sAt" in data) && data.sAt == now   // (round 49: in this frame's snapshot - SnapFrame)
        local ok_ = hp_ != null && (sn_ ? data.sOk : hp_.IsValid())
        local alive_ = ok_ && (sn_ ? data.sAlive : hp_.IsAlive())
        DungeonCartoon.SoundBy = ok_ ? hp_ : null   // (round 47: whose sounds - atksnd)
        // the class menu (Classes.nut) goes when they die, turn or leave - before their record does
        if (DungeonCartoon.ClassMenuIsOpen(data) && (!alive_ || (sn_ ? data.sTeam : hp_.GetTeam()) != data.team || data.dying))
            DungeonCartoon.ClassMenuClose(data)

        if (!alive_)
        {
            toTeardown.append(idx)
            continue
        }

        // (the camera's think may have read them already this frame - shared, whichever runs first)
        data.lastPos = sn_ ? data.sOrg : ((("lastPosAt" in data) && data.lastPosAt == now) ? data.lastPos : hp_.GetOrigin())
        data.lastPosAt <- now
        local eye_ = sn_ ? data.sAng : ((("lastEyeAt" in data) && data.lastEyeAt == now) ? data.lastEye : hp_.EyeAngles())
        data.lastYaw = eye_.y
        data.lastEye <- eye_                 // (UpdateAnimation's this tick; the camera's if it's the same frame)
        data.lastEyeTick <- DungeonCartoon.ThinkTick
        data.lastEyeAt <- now
        local slow = ((DungeonCartoon.ThinkTick + idx) % slowEvery) == 0   // (round 46: this player's turn for the slow upkeep)
        if (slow)
            DungeonCartoon.TavernSpeedCheck(data, true) // quick feet in the Tavern - off the moment they leave (Journey.nut)

        // Infection (mother zombies included) switches a human to the
        // zombie team WITHOUT respawning them, so no spawn event fires and
        // they'd keep their human model for the rest of the round.
        // Polling the team catches it however the switch happened.
        if ((sn_ ? data.sTeam : hp_.GetTeam()) != data.team)
        {
            toRefresh.append(idx)
            continue
        }

        // Mid death animation: nothing else about them is updated (no
        // abilities, no animation logic) until it's over.
        if (data.dying)
        {
            if (now >= data.dyingUntil)
                toFinish.append(idx)
            continue
        }

        // A parent that gets removed takes its children with it: if the
        // knife is replaced (weapons stripped on infection, etc) the prop
        // dies with it. Checked a few times a second, and never more
        // than once a second per player so a stubborn case can't thrash.
        if (now >= data.nextCheck)
        {
            data.nextCheck = now + 0.3

            local lost = (data.prop == null || !data.prop.IsValid())
            local moved = false

            if (!lost && DungeonCartoon.PropCfg.parent == "knife" && data.parentEnt != data.player)
                moved = (data.parentEnt == null || !data.parentEnt.IsValid())

            if (!lost && DungeonCartoon.PropCfg.parent == "knife" && data.parentEnt == data.player
                && DungeonCartoon.GetPlayerKnife(data.player) != null)
                moved = true // was parented to the player because they had no knife yet - they do now

            if (lost || moved)
            {
                data.nextCheck = now + 1.0
                toRebuild.append(idx)
                continue
            }
        }

        if (data.team == DC_ZOMBIE_TEAM)   // (round 47: only a zombie's counts - MaxHealthOf; a human's max is its class's)
        {
            local hpNow = hp_.GetHealth().tofloat()
            if (hpNow > data.peakHealth)
                data.peakHealth = hpNow // (a zombie's max health - healing caps there)
        }
        if (DungeonCartoon.PowersOn(data)) // (zombie powers sealed while a boss lives - Bosses.nut)
            DungeonCartoon.UpdatePassives(data, now)
        if (slow)
            DungeonCartoon.HurtGlowUpdate(data)
        DungeonCartoon.UpdateSkeletonHud(data, now) // necromancer's skeleton status (Summons.nut)
        DungeonCartoon.CheckSpecialReady(data, now)
        DungeonCartoon.CheckFirebombReady(data, now)
        if (slow)
            DungeonCartoon.GuideUpdate(data, now) // the welcome and first-time tips (Guide.nut)
        DungeonCartoon.HeroUpdate(data, now)  // blessings / tonics running out, Renewal (Heroes.nut)
        DungeonCartoon.UpdateAnimation(data)
    }
    DungeonCartoon.SoundBy = null   // (round 47: nobody's - atksnd)

    foreach (idx in toTeardown)
    {
        // Dead (health gone) but the death event never reached us: still
        // leave the corpse. (Not for a disconnect - the player is gone -
        // or a live player moved to spectator, whose health isn't 0.)
        if (idx in DungeonCartoon.Players)
        {
            local d = DungeonCartoon.Players[idx]
            if (DungeonCartoon.DeathCfg.log)
            {
                local ok = (d.player != null && d.player.IsValid())
                printl("[DC] backstop teardown idx " + idx + ": valid=" + ok +
                    (ok ? (" alive=" + d.player.IsAlive() + " team=" + d.player.GetTeam() + " health=" + d.player.GetHealth()) : ""))
            }
            if (d.player != null && d.player.IsValid() && !d.player.IsAlive() && d.player.GetTeam() != 1)
                DungeonCartoon.SpawnCorpse(d)
        }

        DungeonCartoon.TeardownPlayer(idx)
    }

    foreach (idx in toRefresh)
    {
        if (idx in DungeonCartoon.Players)
        {
            local d = DungeonCartoon.Players[idx]
            DungeonCartoon.OnTeamChanged(d.player, d)
        }
    }

    foreach (idx in toFinish)
    {
        if (idx in DungeonCartoon.Players)
        {
            local d = DungeonCartoon.Players[idx]
            DungeonCartoon.SetupPlayer(d.player, d.userid) // fresh zombie class + the current zombie skin
        }
    }

    foreach (idx in toRebuild)
    {
        if (idx in DungeonCartoon.Players)
        {
            local d = DungeonCartoon.Players[idx]
            DungeonCartoon.SetupPlayer(d.player, d.userid, d.role)
        }
    }

    // Every frame (like the camera think), not on a timer: buttons are read
    // here, and a one-tick key press - scroll-wheel jump, a quick double
    // tap - lasts a single server tick, so a 30ms poll could miss it (the
    // double jump would randomly not fire).
    return -1
}

function DungeonCartoon::SetupPlayer(hPlayer, userid, forcedRole = null, dying = false)
{
    if (hPlayer == null || !hPlayer.IsValid())
        return

    // The map settings (weapon rules, ZR class) go first each round - the
    // model goes on once they've gone through (see MapSettingsCfg).
    if (forcedRole == null && !dying && !DungeonCartoon.MapSettingsReady())
    {
        local wait = DungeonCartoon.MapSettingsReadyAt - Time() + 0.05
        EntFireByHandle(hPlayer, "RunScriptCode", format("DungeonCartoon.SetupPlayer(self, %d)", userid), (wait > 0.05) ? wait : 0.05, hPlayer, hPlayer)
        return
    }

    local idx = hPlayer.entindex()

    // A class menu (Classes.nut) never outlives a rebuild: closed on the old record, and no overlay left over.
    if ((idx in DungeonCartoon.Players) && DungeonCartoon.ClassMenuIsOpen(DungeonCartoon.Players[idx]))
        DungeonCartoon.ClassMenuClose(DungeonCartoon.Players[idx])
    else
        hPlayer.SetScriptOverlayMaterial("")

    // A rebuild of the same class keeps a zombie's class-switch window (Classes.nut).
    local pickUntil = (forcedRole != null && (idx in DungeonCartoon.Players)) ? DungeonCartoon.Players[idx].classPickUntil : 0.0
    // (round 22 - the user: the Skeleton Rogue's Pounce was spammed) ...and its cooldowns: a rebuild (the knife it hangs
    // on replaced, the prop lost) used to start them all at 0 - a free right click every time
    local kept = null
    local fam = ("RoleFamily" in DungeonCartoon) ? DungeonCartoon.RoleFamily : function(r) { return r }
    // (round 45 - the user: "when reloading a round used abilities are still on a cooldown - they should be refreshed") only
    // within the round: a round restart takes every model away, and the rebuild that followed kept them
    if (forcedRole != null && (idx in DungeonCartoon.Players) && fam(DungeonCartoon.Players[idx].role) == fam(forcedRole)   // (round 24: a Druid's forms too)
        && ("round" in DungeonCartoon.Players[idx]) && DungeonCartoon.Players[idx].round == DungeonCartoon.RoundNow())
    {
        local o = DungeonCartoon.Players[idx]
        kept = { nextAttackTime = o.nextAttackTime, nextSecondaryTime = o.nextSecondaryTime, moveReadyAt = o.moveReadyAt }
        foreach (k in ["chargesLeft", "chargesBackAt", "ankhUsed", "fbCharges", "firebombAt"])   // (round 40: the Mummy's Ankh - once a LIFE, not once a rebuild; round 47: the firebombs left)
            if (k in o)
                kept[k] <- o[k]
    }

    // Their saved settings from earlier sessions (once per connection - Prefs.nut).
    DungeonCartoon.LoadPrefs(hPlayer)

    // Respawns call this again - tear down whatever was there before.
    DungeonCartoon.TeardownPlayer(idx)

    local role = (forcedRole != null) ? forcedRole : DungeonCartoon.GetRoleForPlayer(hPlayer)
    if (role == null)
        return // spectator - leave them alone
    if (!dying && ("RestrictedRole" in DungeonCartoon))
    {
        local r_ = DungeonCartoon.RestrictedRole(hPlayer, role)   // (round 47: !dc restrict - the team's default class only: admin.nut)
        if (r_ != role)
            DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666You're restricted by an admin - only the default class until the map changes.")
        role = r_
    }
    if ("StatClass" in DungeonCartoon)
        DungeonCartoon.StatClass(hPlayer, role)   // (the Tavern's records - Stats.nut)

    local cfg = DungeonCartoon.Models[role]
    if ("MoveReset" in DungeonCartoon)
        DungeonCartoon.MoveReset(hPlayer, cfg)   // (round 47 - the user: off the Spider, still flying / gliding - put back now)

    local hProp = SpawnEntityFromTable("prop_dynamic", {
        origin = hPlayer.GetOrigin()
        angles = hPlayer.GetAngles()
        model  = cfg.model
        solid  = 0 // SOLID_NONE - the real (hidden) player keeps collision
    })

    if (hProp == null)
        return
    if ("propScale" in cfg)
        hProp.SetModelScale(cfg.propScale, 0.0)   // (round 47: the LOTR mode's originals - their own size: unlockclasses.nut)

    // Parent to the player for tight, frame-accurate position tracking
    // (manual per-think SetAbsOrigin still lags behind due to client-side
    // entity interpolation - parenting is resolved client-side every render
    // frame instead). No SetParentAttachment call here - passing "" to
    // clear it actually makes this build look up a literal attachment named
    // "" and log "no attachment named ." every time, so it's just left
    // unset (SetParent alone already carries the player's full view pitch/
    // roll into the prop's rotation - that gets cancelled back out every
    // think in UpdateAnimation() below regardless of attachment state).
    // The dying model hangs off the player, not the knife: their weapons get
    // replaced by the infection, and a prop on the old knife would die with it.
    local parentEnt = dying ? hPlayer : DungeonCartoon.GetPropParent(hPlayer)
    hProp.AcceptInput("SetParent", "!activator", parentEnt, null)

    // "DefaultAnim" also isn't a real spawn keyvalue - nowhere else in this
    // vscripts tree sets the initial animation that way, it's always fired
    // as a SetAnimation/SetDefaultAnimation input after spawn.
    hProp.AcceptInput("SetDefaultAnimation", DungeonCartoon.PropAnim(cfg, cfg.idleAnim), null, null)
    hProp.AcceptInput("SetAnimation", DungeonCartoon.PropAnim(cfg, cfg.idleAnim), null, null)

    // Their look: a two-look class's A/B (Heroes.nut), the zombie team's
    // red/blue (SetZombieSkin below). (dying = still in their HUMAN model,
    // playing the infection)
    DungeonCartoon.ApplySkin(hProp, DungeonCartoon.LookSkin(hPlayer, cfg, dying ? DC_HUMAN_TEAM : hPlayer.GetTeam()))
    if (("lookBody" in cfg) && ("HeroSkinOf" in DungeonCartoon))
        DungeonCartoon.SetBodygroup(hProp, cfg.lookBody, DungeonCartoon.HeroSkinOf(hPlayer, cfg))   // (round 47: 4GTN's two looks - a body each)
    hPlayer.DisableDraw()

    // Optional per-role tankiness (barbarian/knight) - runs after the
    // engine's own spawn-time health assignment (this whole function is
    // already reached via a 0.1s post-player_spawn delay), so this sticks
    // instead of getting overwritten.
    // Only for a fresh class: a rebuild of the same one (forcedRole - knife
    // swapped, prop lost, admin model commands) keeps the health they had,
    // instead of handing out a free full heal.
    if (!dying && "maxHealth" in cfg)
    {
        hPlayer.SetMaxHealth(cfg.maxHealth)
        if (forcedRole == null)
            hPlayer.SetHealth(cfg.maxHealth)
    }
    if (!dying && forcedRole == null && ("ZombieHealthApply" in DungeonCartoon))
        DungeonCartoon.ZombieHealthApply(hPlayer, role)   // (round 47: a fresh zombie's ZR health raised - zombiecharacters.nut)

    // Optional per-role movement speed (rogues slightly faster, barbarian
    // slightly slower) via m_flLaggedMovementValue - same netprop the
    // pasted Pasas global_functions.nut GetPlayerSpeedProp/SetPlayerSpeedProp
    // helpers use. Reset to 1.0 in TeardownPlayer so it can't linger onto a
    // different role (or the real player) after this one ends.
    if (!dying)
        NetProps.SetPropFloat(hPlayer, "m_flLaggedMovementValue", ("speedMultiplier" in cfg) ? cfg.speedMultiplier : 1.0)

    local data = {
        player         = hPlayer
        prop           = hProp
        role           = role
        cfg            = cfg
        forced         = false
        curAnim        = cfg.idleAnim
        lastButtons    = 0
        nextAttackTime = 0.0
        nextSecondaryTime = 0.0 // secondary ability (smoke bomb, etc) - see TrySecondaryAbility
        onGround       = true // assume grounded at spawn
        hasDoubleJumped = false // consumed mid-air, refilled on landing - see UpdateAnimation
        ducking        = false
        userid         = userid
        forcedGen      = 0
        team           = hPlayer.GetTeam() // to notice when they're infected / switched mid-life - see the shared think
        parentEnt      = parentEnt // what the prop hangs off (their knife, or the player)
        nextCheck      = 0.0 // throttle for the knife / lost-prop checks in the shared think
        dying          = dying // playing the infection death animation, frozen - see BeginDeathSequence
        dyingUntil     = 0.0
        hasteUntil     = 0.0 // zombie_minion's Frenzy: attacks recharge faster until then...
        hasteMult      = 1.0 // ...by this factor (see Frenzy in Abilities.nut)
        nextPassive    = 0.0    // passives (Passives.nut) are checked a few times a second
        nextAura       = 0.0    // Blessed Aura's next heal tick
        raging         = false  // Rage is on
        rageFx         = null   // Rage's glow sprite while raging
        hurtFx         = null   // the "needs healing" glow on a human below half health (Passives.nut: HurtGlowUpdate)
        auraShown      = false  // Blessed Aura's "who you're healing" line is on the heal mage's screen
        lastPassiveFx  = -100.0 // when the passive was last shown (particle + sound) - see ShowPassive
        moveLastT      = Time() // movement add-ons (Movement.nut)
        moveActive     = false  // hovering / feather-falling / diving
        moveFx         = null   // particle shown while hovering / feather-falling
        moveReadyAt    = 0.0    // add-on cooldown (ground pound, disengage, bone swap)
        hoverLeft      = (("movement" in cfg) && cfg.movement != null && ("time" in cfg.movement)) ? cfg.movement.time : 0.0 // starts full (spawning in mid-air too)
        momentumT      = 0.0
        momentum       = 0.0    // Momentum's current speed bonus
        scurrying      = false
        playingDead    = false  // minion's Play Dead (Movement.nut)
        playDeadAt     = 0.0
        playDeadUntil  = 0.0
        swapping       = false  // Bone Swap channel in progress
        hooking        = false  // grapple hook (Zones.nut) in flight / pulling
        grappleReadyAt = 0.0
        inZone         = false  // inside a grapple zone (checked a few times a second)
        zoneCheckAt    = 0.0
        zoneHintAt     = 0.0    // when the "press E" reminder is next shown
        peakHealth     = 0.0    // the most health they've had (a zombie's max - see MaxHealthOf)
        rallyUntil     = 0.0    // War Cry: running faster until then...
        rallyMult      = 1.0    // ...by this much
        swarmBonus     = 0.0    // Swarm's current speed bonus
        shotCount      = 0      // Steady Aim's shot counter
        lastAttackAt   = -100.0 // Ambush: when they last attacked
        classPickUntil = pickUntil // zombies: can still switch class until then (Classes.nut)
        nextOrderAt    = 0.0    // necromancer: when he can give his skeletons another order (Summons.nut)
        lastSwapTap    = -100.0 // the first Shift tap of a double-tap (shoulder swap)
        grappleCancel  = false  // E pressed again mid-grapple: let go (Zones.nut)
        skelHud        = false  // necromancer: his skeletons' status is on his screen (Summons.nut)...
        skelHudNext    = 0.0    // ...next re-sent then
        hudMsg         = null   // his latest centre message, shown above the status...
        hudMsgUntil    = 0.0    // ...until then
        readyPending   = false  // right-click used: say so in chat when it's ready again
        lastCdMsg      = -100.0 // when the last left-click "on cooldown" message was shown (they're throttled); far in the past so the first one always shows
        lastPos        = hPlayer.GetOrigin() // refreshed every think while alive: where a corpse goes if they die (the dead entity's own values can't be trusted)
        lastYaw        = hPlayer.EyeAngles().y
        camera         = null // per-player point_viewcontrol - see Camera.nut
        camDist        = 0.0
        camLast        = 0.0
        camPos         = null // where the camera currently is / looks, for GetAimDirection
        camFwd         = null
        pitchPrev      = 0.0 // parented camera: pitch and its smoothed speed, for the ping lead
        pitchVel       = 0.0
        pitchFilt      = 0.0
        yawPrev        = hPlayer.EyeAngles().y // turning speed, for the camera's wall check (see UpdateCamera)
        yawVel         = 0.0
        camDebugAt     = 0.0
        camTick        = 0 // camera wall-trace scheduling and cached results - see UpdateCamera
        camHH          = 0.0
        camSide        = 0.0
        camSideShown   = 0.0 // the side offset actually applied - eases toward camSide so swapping shoulders glides across instead of jumping
        camWant        = 0.0
        pingAvg        = 0.0 // smoothed ping in seconds, for the same
    }

    if (kept != null)
        foreach (k, v in kept)
            data[k] <- v
    data.round <- DungeonCartoon.RoundNow()   // (round 45: which round it was made in - a rebuild keeps cooldowns only within it)
    DungeonCartoon.Players[idx] <- data
    DungeonCartoon.ApplyLocalOffset(data)

    // Move the view out behind the model (third person) - see Camera.nut.
    // A no-op if the camera switch is off.
    DungeonCartoon.CameraEnable(hPlayer, data)
    if ("AchLook" in DungeonCartoon)
        DungeonCartoon.AchLook(data)   // (their trail, glow, hat, eyes... - achievements.nut)
    if ("RadarGive" in DungeonCartoon)
        DungeonCartoon.RadarGive(hPlayer)   // (their copy of the radar's brush - Journey.nut)

    // A fresh class (not a rebuild of the same one): tell them their buttons.
    if (!dying && forcedRole == null)
    {
        // Zombies turn at different times, so each gets their own window to switch.
        if (hPlayer.GetTeam() == DC_ZOMBIE_TEAM && DungeonCartoon.ClassCfg.enabled)
            data.classPickUntil = Time() + DungeonCartoon.ClassCfg.pickTime
        DungeonCartoon.ShowClassIntro(hPlayer, cfg)
        DungeonCartoon.PromptClassPick(hPlayer) // no preferred class and still time to switch: pick one (Classes.nut)
    }

    if (dying)
        DungeonCartoon.BeginDeathSequence(hPlayer, data)

    // Release the forced-animation lock (attack swing, landing pose) as
    // soon as the sequence actually finishes playing, instead of guessing a
    // fixed duration - a guessed duration shorter than the real sequence
    // (e.g. "throw") cuts it off early when movement anims take back over.
    // OnAnimationDone only fires for non-looping sequences (confirmed via
    // the QC: throw/jump_land aren't "loop", idle/walk/run are), so this
    // never fires spuriously off a movement animation.
    // Neither ConnectOutput() nor entity.AddOutput() exist on this build
    // (same class of issue as GameEventCallbacks/AddThinkToEnt/SetParent) -
    // EntityOutputs.AddOutput() is the wiring used everywhere else in this
    // vscripts tree instead (manager.nut, monkeymappers3/pasas_boss.nut,
    // gsb_mm3.nut, ...) and, unlike CollectEventsInScope, is never locally
    // redefined anywhere, so it's a real native on this build.
    hProp.ValidateScriptScope()
    hProp.GetScriptScope().OnAnimationDone <- function()
    {
        data.forced = false
    }
    EntityOutputs.AddOutput(hProp, "OnAnimationDone", "!self", "CallScriptFunction", "OnAnimationDone", 0.0, -1)

    DungeonCartoon.UseridToIdx[userid] <- idx
    DungeonCartoon.EnsurePlayerThink()
}

// (round 46) the map-wide work, in four named thinks (a SCRIPT PERF WARNING names which) - each every frame, as PlayerThink
function DungeonCartoon::TickWorld()
{
    local now = Time()
    DungeonCartoon.CheckClassLock(now) // the class pick window closing (Classes.nut)
    DungeonCartoon.CheckBossSeal(now)  // a boss that vanished without dying (Bosses.nut)
    if (DungeonCartoon.CutsceneOn)
        DungeonCartoon.CutsceneWatch(now) // (Cutscene.nut)
    DungeonCartoon.MusicUpdate(now)       // (Music.nut)
    DungeonCartoon.EdictWatch(now)        // (round 45: cosmetic effects held back near the limit)
    if ("RadarThink" in DungeonCartoon)
        DungeonCartoon.RadarThink(now)    // the radar's frame - the layer the round is on (Journey.nut)
    return -1
}

function DungeonCartoon::TickRecords()
{
    local now = Time()
    if ("StatsThink" in DungeonCartoon)
        DungeonCartoon.StatsThink(now)    // the Tavern's records (Stats.nut)
    if ("AchThink" in DungeonCartoon)
        DungeonCartoon.AchThink(now)      // achievement popups, their progress saved (achievements.nut)
    return -1
}

function DungeonCartoon::TickHud()
{
    local now = Time()
    if ("InteractThink" in DungeonCartoon)
        DungeonCartoon.InteractThink(now)   // braziers / kegs / chests / levers / fountains: hints, fuses, burning patches (Breakables.nut)
    if (DungeonCartoon.Holds.len() > 0)
        DungeonCartoon.HoldThink(now)     // a stage's hold countdowns (Stages.nut)
    if ("UnlockThink" in DungeonCartoon)
        DungeonCartoon.UnlockThink(now)   // the Tiefling's Hellborn (unlockclasses.nut)
    if ("HotbarThink" in DungeonCartoon)
        DungeonCartoon.HotbarThink(now)   // everyone's ability bar (hotbar.nut)
    return -1
}

function DungeonCartoon::TickJourney()
{
    if (DungeonCartoon.Journey.phase != "off" || DungeonCartoon.Journey.warmAt >= 0.0)
        DungeonCartoon.JourneyThink(Time())  // the lobby, the send-off, the AFK zombies, the spectators, the end (Journey.nut)
    return -1
}

DC_Keep("TickEnts", {})
function DungeonCartoon::EnsureTicks()
{
    foreach (name in ["TickWorld", "TickRecords", "TickHud", "TickJourney"])
    {
        if ((name in DungeonCartoon.TickEnts) && DungeonCartoon.TickEnts[name] != null && DungeonCartoon.TickEnts[name].IsValid())
            continue
        local e = SpawnEntityFromTable("info_target", { targetname = "dungeon_cartoon_tick" })
        e.ValidateScriptScope()
        e.GetScriptScope().Think <- DungeonCartoon[name]   // (named - the warning says which)
        AddThinkToEnt(e, "Think")
        DungeonCartoon.TickEnts[name] <- e
    }
}

// The shared think (PlayerThink): made with the first player set up.
function DungeonCartoon::EnsurePlayerThink()
{
    DungeonCartoon.EnsureTicks()   // (round 46: the map-wide ones beside it)
    if (DungeonCartoon.ThinkEnt != null && DungeonCartoon.ThinkEnt.IsValid())
        return

    // Also (re)created if a round-restart or map cleanup killed the
    // previous one, since a stale handle here would silently stop the
    // whole per-player animation/attack/jump loop from running.
    //
    // The think function has to live in the entity's own script scope, not
    // as a bare global - AddThinkToEnt doesn't fall back to global lookup
    // on this build, same as the GameEventCallbacks issue earlier. Matches
    // hob_cv/dagger.nut's GetScriptScope().Think <- function(){...} pattern.
    DungeonCartoon.ThinkEnt = SpawnEntityFromTable("info_target", { targetname = "dungeon_cartoon_think" })
    DungeonCartoon.ThinkEnt.ValidateScriptScope()
    // A named function (not an inline one) so a SCRIPT PERF WARNING names it.
    DungeonCartoon.ThinkEnt.GetScriptScope().Think <- DungeonCartoon.PlayerThink
    AddThinkToEnt(DungeonCartoon.ThinkEnt, "Think")
}

// -----------------------------------------------------------------------
// Extinguishes any "cs_ragdoll" (the corpse entity CS:S spawns on player
// death, separate from the player entity itself) near where hPlayer died.
// Not verified against this specific engine build - "cs_ragdoll" is the
// standard CS:S corpse classname, but if the ragdoll still burns after
// this, that classname (or the radius/delay) is the first thing to check.
// -----------------------------------------------------------------------
function DungeonCartoon::ExtinguishNearbyRagdoll(hPlayer)
{
    if (hPlayer == null || !hPlayer.IsValid())
        return

    local pos = hPlayer.GetOrigin()
    for (local r = null; r = Entities.FindByClassnameWithin(r, "cs_ragdoll", pos, 128); )
        EntFireByHandle(r, "Extinguish", "", 0.0, null, null)
}

// -----------------------------------------------------------------------
// Local-space offset applied to the prop relative to the (parented)
// player: pulled back along the player's facing so the camera isn't
// looking straight into the back of the model's head/hood, plus the
// crouch height drop while ducking.
// -----------------------------------------------------------------------
function DungeonCartoon::ApplyLocalOffset(data)
{
    local z = data.ducking ? data.cfg.duckOffset : 0

    // The knife's attachment point is higher than the player's feet - see PropCfg.knifeOffsetZ.
    if (data.parentEnt != data.player)
        z += DungeonCartoon.PropCfg.knifeOffsetZ

    data.prop.SetLocalOrigin(Vector(-data.cfg.viewOffset, 0, z))
}

// -----------------------------------------------------------------------
// Remove a player's prop_dynamic and restore their real model.
// -----------------------------------------------------------------------
function DungeonCartoon::TeardownPlayer(idx)
{
    if (!(idx in DungeonCartoon.Players))
        return

    local data = DungeonCartoon.Players[idx]
    DungeonCartoon.GrappleMarkerOff(data) // (the grapple's aim marker - Zones.nut)

    // Ending a death sequence early (round restart, disconnect, or it simply
    // finished and this is the hand-over to the zombie model) must never
    // leave the player frozen or their weapons locked.
    if (data.dying && data.player != null && data.player.IsValid())
    {
        data.player.RemoveFlag(FL_FROZEN)
        DungeonCartoon.SetWeaponsNextAttack(data.player, 0.0)
    }

    if (data.prop != null && data.prop.IsValid())
        data.prop.Kill()

    DungeonCartoon.EndImmunity(data.player)
    DungeonCartoon.EndRageFx(data)
    DungeonCartoon.HurtGlowOff(data)
    if ("AchLookOff" in DungeonCartoon)
        DungeonCartoon.AchLookOff(data)   // (their trail, glow, hat... - achievements.nut)
    DungeonCartoon.StopMoveFx(data)
    if (data.swapping && data.player != null && data.player.IsValid() && !data.dying)
        data.player.RemoveFlag(FL_FROZEN)
    if (data.playingDead && data.player != null && data.player.IsValid())
    {
        data.player.RemoveFlag(FL_FROZEN) // (the next life / class must never start frozen)
        DungeonCartoon.SetWeaponsNextAttack(data.player, 0.0)
        data.playingDead = false
    }

    if (data.player != null && data.player.IsValid())
    {
        data.player.EnableDraw()
        NetProps.SetPropFloat(data.player, "m_flLaggedMovementValue", 1.0) // undo any speedMultiplier from SetupPlayer
    }


    // Anything this player summoned (necromancer skeletons) collapses along
    // with them - covers death, disconnect and respawn/round-start rebuilds,
    // since every one of those funnels through here.
    DungeonCartoon.DespawnSummonsOf(idx)

    // Give the view back to the player and remove their camera.
    DungeonCartoon.CameraDisable(data)

    delete DungeonCartoon.Players[idx]
}

// The tracked record's key (entindex) for an event's userid, or null. Setup
// paths don't all get the userid from the same place (the spawn event's value
// vs the m_iUserID netprop), so the userid map alone can miss a player who
// very much is tracked - look at the player entity's own record too, then
// fall back to scanning the records.
function DungeonCartoon::FindPlayerIdx(userid, hPlayer)
{
    if (hPlayer != null && hPlayer.IsValid() && (hPlayer.entindex() in DungeonCartoon.Players))
        return hPlayer.entindex()

    if (userid in DungeonCartoon.UseridToIdx)
        return DungeonCartoon.UseridToIdx[userid]

    foreach (idx, data in DungeonCartoon.Players)
    {
        if (data.userid == userid)
            return idx
    }

    return null
}

// Leaves a model at the spot where a player died, playing the death animation
// and then holding the fallen pose, and hides the engine's ragdoll. See
// DeathCfg.corpses. `data` is the player's tracked record (still intact when
// this is called); it isn't touched - TeardownPlayer removes the old model as
// usual, and this fresh, unparented one takes its place in the same frame.
function DungeonCartoon::SpawnCorpse(data)
{
    local dc = DungeonCartoon.DeathCfg
    if (!dc.corpses)
    {
        if (dc.log) printl("[DC] corpse skipped: DeathCfg.corpses is false")
        return
    }

    local hPlayer = data.player
    if (hPlayer == null || !hPlayer.IsValid())
    {
        if (dc.log) printl("[DC] corpse skipped: player entity invalid")
        return
    }

    // Where they last stood while alive (see the shared think), not whatever a
    // freshly dead entity reports.
    local hCorpse = SpawnEntityFromTable("prop_dynamic", {
        origin = data.lastPos
        angles = Vector(("propPitch" in data.cfg) ? data.cfg.propPitch : 0, data.lastYaw, 0)
        model  = data.cfg.model
        solid  = 0
    })

    if (hCorpse == null)
    {
        if (dc.log) printl("[DC] corpse skipped: SpawnEntityFromTable returned null")
        return
    }
    if (dc.log) printl("[DC] corpse spawned: " + data.cfg.model + " at " + data.lastPos)
    if ("propScale" in data.cfg)
        hCorpse.SetModelScale(data.cfg.propScale, 0.0)   // (round 47: the size it was alive)

    // A corpse wears the look they had.
    if (data.player != null && data.player.IsValid())
        DungeonCartoon.ApplySkin(hCorpse, DungeonCartoon.LookSkin(data.player, data.cfg, data.dying ? DC_HUMAN_TEAM : data.team))

    hCorpse.AcceptInput("SetDefaultAnimation", DungeonCartoon.PropAnim(data.cfg, dc.poseAnim), null, null)
    hCorpse.AcceptInput("SetAnimation", DungeonCartoon.PropAnim(data.cfg, dc.anim), null, null)
    EntFireByHandle(hCorpse, "Kill", "", dc.corpseLifetime, null, null)

    // The ragdoll doesn't necessarily exist yet on this exact tick, so sweep
    // for it a few times over the next second.
    foreach (delay in [0.05, 0.2, 0.5, 1.0])
        EntFireByHandle(hCorpse, "RunScriptCode", "DungeonCartoon.HideNearbyRagdoll(self)", delay, null, null)
}

// Hides any "cs_ragdoll" (the engine's own corpse for a dead player) around a
// corpse model. Same classname / sweep as ExtinguishNearbyRagdoll; if that
// classname isn't what this build uses, this quietly finds nothing.
function DungeonCartoon::HideNearbyRagdoll(hCorpse)
{
    if (hCorpse == null || !hCorpse.IsValid())
        return

    local pos = hCorpse.GetOrigin()
    for (local r = null; r = Entities.FindByClassnameWithin(r, "cs_ragdoll", pos, 128); )
        r.DisableDraw()
}

// Pushes every weapon's next primary/secondary attack out to `until` (an
// absolute Time(); 0 clears the lock) - the "can't knife" lock during a death
// sequence, on top of FL_FROZEN. Same netprops jaek/lvl.nut and
// hob_cv/medusahead.nut use to stop weapons firing.
// (round 49 - 64 players: six slots read every call, a few times a tick) a player's weapons read once every 0.5 s
DC_EveryRound(function() { DungeonCartoon.WeaponsSeen <- {} })
function DungeonCartoon::SetWeaponsNextAttack(hPlayer, until)
{
    try
    {
        local now = Time()
        local seen = (hPlayer in DungeonCartoon.WeaponsSeen) ? DungeonCartoon.WeaponsSeen[hPlayer] : null
        if (seen == null || now >= seen[0])
        {
            local ws = []
            for (local i = 0; i < 6; i++)
            {
                local w = DungeonCartoon.ArrayEnt(hPlayer, "m_hMyWeapons", i)
                if (w != null)
                    ws.append(w)
            }
            // (round 49: 2 s - a gone one fails the set below: read again at once next time; staggered by slot, so a whole
            // crowd's lists don't all run out on the same tick)
            seen = [now + 2.0 + (DungeonCartoon.IdxOf(hPlayer) % 8) * 0.125, ws]
            DungeonCartoon.WeaponsSeen[hPlayer] <- seen
        }
        foreach (w in seen[1])
        {
            NetProps.SetPropFloat(w, "m_flNextPrimaryAttack", until)
            NetProps.SetPropFloat(w, "m_flNextSecondaryAttack", until)
        }
    }
    catch (e)
    {
        // (round 49) a weapon gone since (stripped, replaced): forget the list - read again on the next call
        if (("WeaponsSeen" in DungeonCartoon) && (hPlayer in DungeonCartoon.WeaponsSeen))
            delete DungeonCartoon.WeaponsSeen[hPlayer]
    }
}

// Starts the death animation on an already-built "dying" record (see SetupPlayer):
// plays it, holds the last pose, freezes the player and locks their weapons
// for exactly as long as the animation is (read from the model itself, with
// DeathCfg.duration as the fallback).
function DungeonCartoon::BeginDeathSequence(hPlayer, data)
{
    local dc       = DungeonCartoon.DeathCfg
    local duration = dc.duration

    DungeonCartoon.PlayEventSound("infected", hPlayer)
    if ("StatInfected" in DungeonCartoon)
        DungeonCartoon.StatInfected()

    try
    {
        local seq = data.prop.LookupSequence(dc.anim)
        if (seq >= 0)
        {
            local d = data.prop.GetSequenceDuration(seq)
            if (d > 0.3 && d < 15.0)
                duration = d
        }
    }
    catch (e) {}

    data.prop.AcceptInput("SetDefaultAnimation", DungeonCartoon.PropAnim(data.cfg, dc.poseAnim), null, null)
    data.prop.AcceptInput("SetAnimation", DungeonCartoon.PropAnim(data.cfg, dc.anim), null, null)
    data.curAnim    = dc.anim
    data.dyingUntil = Time() + duration

    hPlayer.AddFlag(FL_FROZEN)
    DungeonCartoon.SetWeaponsNextAttack(hPlayer, Time() + duration + 0.25)
}

// A tracked player's team changed under us. Human -> zombie is an infection:
// the death sequence, in the model they had. Anything else (zombie -> human at
// a round reset, to/from spectator) just rebuilds them for the new team.
// Everyone is told in chat when a human is infected - in their class's
// colour, with how many humans are left:
//     INFECTED  Bob the Knight - 5 humans left
DungeonCartoon.InfectionMsgCfg <- {
    enabled = true
}

function DungeonCartoon::AnnounceInfection(hPlayer, data)
{
    if (!DungeonCartoon.InfectionMsgCfg.enabled)
        return

    local left = 0
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
    {
        if (p != hPlayer && p.IsValid() && p.IsAlive() && p.GetTeam() == DC_HUMAN_TEAM)
            left++
    }

    local cfg   = data.cfg
    local col   = ("chatColor" in cfg) ? cfg.chatColor : "FFFFFF"
    local name  = DungeonCartoon.PlayerName(hPlayer)
    if (name.len() > 32)
        name = name.slice(0, 32)

    local tail = (left == 0) ? "\x07FF4444 - no humans left!"
               : (left == 1) ? "\x07FFD700 - 1 human left: the last one standing!"
               : "\x07AAAAAA - " + left + " humans left"

    DungeonCartoon.Print(null, DC_PRINT_CHAT, "\x07FF4444INFECTED  \x07FFFFFF" + name + "\x07AAAAAA the \x07" + col
        + DungeonCartoon.ClassName(data.role) + tail)
}

function DungeonCartoon::OnTeamChanged(hPlayer, data)
{
    local newTeam = hPlayer.GetTeam()

    // A living human turned zombie: infected (or picked as a mother zombie).
    if (!data.dying && data.team == DC_HUMAN_TEAM && newTeam == DC_ZOMBIE_TEAM && hPlayer.IsAlive())
        DungeonCartoon.AnnounceInfection(hPlayer, data)

    local infected = !data.dying && data.team == DC_HUMAN_TEAM && newTeam == DC_ZOMBIE_TEAM && hPlayer.IsAlive()
    if (DungeonCartoon.DeathCfg.enabled && !data.dying && data.team == DC_HUMAN_TEAM && newTeam == DC_ZOMBIE_TEAM)
        DungeonCartoon.SetupPlayer(hPlayer, data.userid, ("formOf" in data.cfg) ? data.cfg.formOf : data.role, true)   // (a Druid in a form: she dies as herself)
    else
        DungeonCartoon.SetupPlayer(hPlayer, data.userid)
    if (infected)
        DungeonCartoon.Tip(hPlayer, "infected") // (Guide.nut)
    if (infected && ("StatInfectedBy" in DungeonCartoon))
    {
        local by = DungeonCartoon.StatInfectedBy(hPlayer)  // (the zombie that did it - Stats.nut)
        if (by != null && ("OnZombieInfected" in DungeonCartoon))
            DungeonCartoon.OnZombieInfected(by)            // (the Werewolf's Bloodlust - unlockclasses.nut)
        if ("AchInfected" in DungeonCartoon)
            DungeonCartoon.AchInfected(hPlayer, by)        // (Patient Zero, Mother of Monsters - achievements.nut)
    }
}

// Rebuilds a tracked player as a fresh class if their team changed since their
// model was set up (infection, mother zombie, admin switch) - or sets up an
// alive player who isn't tracked at all. No-op otherwise.
function DungeonCartoon::RefreshTeam(hPlayer)
{
    if (hPlayer == null || !hPlayer.IsValid() || !hPlayer.IsAlive())
        return

    local idx  = hPlayer.entindex()
    local team = hPlayer.GetTeam()

    if (idx in DungeonCartoon.Players)
    {
        if (DungeonCartoon.Players[idx].team != team)
            DungeonCartoon.OnTeamChanged(hPlayer, DungeonCartoon.Players[idx])
        return
    }

    if (team == DC_ZOMBIE_TEAM || team == DC_HUMAN_TEAM)
        DungeonCartoon.SetupPlayer(hPlayer, NetProps.GetPropInt(hPlayer, "m_iUserID"))
}

// Switches what the props hang off / whether the pitch is cancelled, live,
// rebuilding everyone's prop (same classes) so it takes effect at once.
function DungeonCartoon::SetPropParent(mode)
{
    DungeonCartoon.PropCfg.parent = mode
    DungeonCartoon.RebuildAllProps()
    ClientPrint(null, DC_PRINT_CHAT, "\x0766FF66Model parent: " + mode + ".")
}

function DungeonCartoon::SetPropPitchCancel(on)
{
    DungeonCartoon.PropCfg.cancelPitch = on
    ClientPrint(null, DC_PRINT_CHAT, "\x0766FF66Model pitch cancel: " + ((on == null) ? "AUTO" : (on ? "ON" : "OFF")) + ".")
}

// Moves every model up/down by dz (for tuning knifeOffsetZ live) and says where it ended up.
function DungeonCartoon::NudgePropOffset(dz)
{
    DungeonCartoon.PropCfg.knifeOffsetZ += dz

    foreach (idx, data in DungeonCartoon.Players)
    {
        if (data.prop != null && data.prop.IsValid())
            DungeonCartoon.ApplyLocalOffset(data)
    }

    ClientPrint(null, DC_PRINT_CHAT, format("\x0766FF66Model height offset (knife parent): %.0f", DungeonCartoon.PropCfg.knifeOffsetZ))
}

function DungeonCartoon::SetPropYawEye(on)
{
    DungeonCartoon.PropCfg.yawToEye = on
    ClientPrint(null, DC_PRINT_CHAT, "\x0766FF66Model faces aim direction: " + (on ? "ON" : "OFF") + ".")
}

function DungeonCartoon::RebuildAllProps()
{
    local list = []
    foreach (idx, data in DungeonCartoon.Players)
        list.append([data.player, data.userid, data.role])

    foreach (e in list)
    {
        if (e[0] != null && e[0].IsValid() && e[0].IsAlive())
            DungeonCartoon.SetupPlayer(e[0], e[1], e[2])
    }
}

// Debug: what each tracked player's model hangs off.
//   ent_fire mapmanager callscriptfunction DC_PropInfo
::DC_PropKnife     <- function() { DungeonCartoon.SetPropParent("knife") }
::DC_PropPlayer    <- function() { DungeonCartoon.SetPropParent("player") }
::DC_PropPitchOn   <- function() { DungeonCartoon.SetPropPitchCancel(true) }
::DC_PropPitchOff  <- function() { DungeonCartoon.SetPropPitchCancel(false) }
::DC_PropPitchAuto <- function() { DungeonCartoon.SetPropPitchCancel(null) }
::DC_PropDown      <- function() { DungeonCartoon.NudgePropOffset(-4.0) }
::DC_PropUp        <- function() { DungeonCartoon.NudgePropOffset(4.0) }
::DC_PropDownMore  <- function() { DungeonCartoon.NudgePropOffset(-16.0) }
::DC_PropUpMore    <- function() { DungeonCartoon.NudgePropOffset(16.0) }
::DC_PropYawEye    <- function() { DungeonCartoon.SetPropYawEye(true) }
::DC_PropYawParent <- function() { DungeonCartoon.SetPropYawEye(false) }
::DC_PropInfo      <- function()
{
    foreach (idx, d in DungeonCartoon.Players)
    {
        local pe   = d.parentEnt
        local pl   = d.player.GetAngles()
        local ppa  = (pe != null && pe.IsValid()) ? pe.GetAngles() : null
        local pra  = (d.prop != null && d.prop.IsValid()) ? d.prop.GetAngles() : null
        local text = format("[prop] player %d (team %d, %s): parent %s, prop %s | server angles pitch/yaw: player %.0f/%.0f, parent %s, prop %s",
            idx, d.team, d.role, (pe != null && pe.IsValid()) ? pe.GetClassname() : "NONE", (d.prop != null && d.prop.IsValid()) ? "ok" : "MISSING",
            pl.x, pl.y,
            (ppa != null) ? format("%.0f/%.0f", ppa.x, ppa.y) : "-",
            (pra != null) ? format("%.0f/%.0f", pra.x, pra.y) : "-")
        ClientPrint(null, DC_PRINT_CHAT, text)
        printl(text)
    }
}

// -----------------------------------------------------------------------
// Zombie skins. The zombie models carry two skin families (0 = default red,
// 1 = blue), switched with the prop's native "Skin" input - the same input
// luffaren_mm3/manager.nut and manager.nut use elsewhere in this vscripts
// tree. Callable from anywhere, including Hammer I/O via RunScriptCode:
//
//   DungeonCartoon.SetZombieSkinBlue()        every zombie turns blue
//   DungeonCartoon.SetZombieSkinDefault()     every zombie back to red
//   DungeonCartoon.SetZombieSkin(DC_SKIN_BLUE)   same thing, by value
//   DungeonCartoon.SetPlayerSkin(activator, DC_SKIN_BLUE)   just one player
//
// The team-wide versions also change what NEW zombie spawns start with (see
// SetupPlayer) and re-skin any live necromancer skeletons to the opposite
// colour. That state stays put until something calls one of these again -
// it is NOT reset at round start, so call SetZombieSkinDefault() from your
// round-start logic if the map should always begin red.
// -----------------------------------------------------------------------
function DungeonCartoon::GetInverseSkin(skin)
{
    return (skin == DC_SKIN_DEFAULT) ? DC_SKIN_BLUE : DC_SKIN_DEFAULT
}

// A player's skin as `cfg` on `team`: the zombie team's current red/blue, or
// a two-look class's A/B (HeroSkinOf - Heroes.nut; 0 for everyone else).
function DungeonCartoon::LookSkin(p, cfg, team)
{
    if (team == DC_ZOMBIE_TEAM)
        return DungeonCartoon.ZombieSkin
    local look = DungeonCartoon.HeroSkinOf(p, cfg)
    return ("AchSkinFor" in DungeonCartoon) ? DungeonCartoon.AchSkinFor(p, cfg, look) : look   // (a boss's skin set they wear - achievements.nut)
}

function DungeonCartoon::ApplySkin(hProp, skin)
{
    if (hProp == null || !hProp.IsValid())
        return

    hProp.AcceptInput("Skin", skin.tostring(), null, null)
}

// One player's prop only; doesn't touch the team-wide state, so it won't
// carry over to their next spawn.
function DungeonCartoon::SetPlayerSkin(hPlayer, skin)
{
    if (hPlayer == null || !hPlayer.IsValid())
        return

    local idx = hPlayer.entindex()
    if (!(idx in DungeonCartoon.Players))
        return

    DungeonCartoon.ApplySkin(DungeonCartoon.Players[idx].prop, skin)
}

function DungeonCartoon::SetZombieSkin(skin)
{
    DungeonCartoon.ZombieSkin = skin

    foreach (idx, data in DungeonCartoon.Players)
    {
        // (a player still playing their infection death animation is wearing
        // their HUMAN model, which has no skin families - they get the current
        // zombie skin when the animation ends, in SetupPlayer)
        if (data.player != null && data.player.IsValid() && data.player.GetTeam() == DC_ZOMBIE_TEAM && !data.dying)
            DungeonCartoon.ApplySkin(data.prop, skin)
    }

    DungeonCartoon.ApplySummonSkins()
}

function DungeonCartoon::SetZombieSkinDefault()
{
    DungeonCartoon.SetZombieSkin(DC_SKIN_DEFAULT)
}

function DungeonCartoon::SetZombieSkinBlue()
{
    DungeonCartoon.SetZombieSkin(DC_SKIN_BLUE)
}

// Bracket-free root-level wrappers for the console, where ent_fire mangles
// parentheses and dots:
//   ent_fire mapmanager callscriptfunction DC_Blue
//   ent_fire mapmanager callscriptfunction DC_Red
::DC_Blue <- function() { DungeonCartoon.SetZombieSkinBlue() }
::DC_Red  <- function() { DungeonCartoon.SetZombieSkinDefault() }

// -----------------------------------------------------------------------
// Lock a player's prop onto a specific animation (e.g. the attack swing or
// landing pose). Normally released by the prop's own OnAnimationDone output
// (wired in SetupPlayer) firing the instant the sequence actually finishes.
// maxDuration is only a safety net in case that output doesn't fire for some
// reason (interrupted sequence, death mid-animation, etc.) - without it,
// "forced" could get stuck true and freeze the model on this pose forever.
// -----------------------------------------------------------------------
// (round 42) the sequence a class's model really plays for `name`: a list - one of them at random; a model with
// sequences of its own (the original Cloud / Sephiroth) maps the names the scripts use onto its own (cfg.animMap)
function DungeonCartoon::PropAnim(cfg, name)
{
    if (typeof name == "array")
        name = name[RandomInt(0, name.len() - 1)]
    if (cfg != null && ("animMap" in cfg) && (name in cfg.animMap))
    {
        local m = cfg.animMap[name]
        return (typeof m == "array") ? m[RandomInt(0, m.len() - 1)] : m
    }
    // (round 47: the LOTR mode's originals - a name their model hasn't got (a borrowed kit's "cast", "swing"...): this one)
    if (cfg != null && ("animFallback" in cfg))
        return cfg.animFallback
    return name
}

function DungeonCartoon::ForceAnimation(hPlayer, animName, maxDuration = 3.0)
{
    if (hPlayer == null || !hPlayer.IsValid())
        return

    local idx = hPlayer.entindex()
    if (!(idx in DungeonCartoon.Players))
        return

    local data = DungeonCartoon.Players[idx]
    data.forced    = true
    data.curAnim   = animName
    data.forcedGen = data.forcedGen + 1
    local gen      = data.forcedGen

    data.prop.AcceptInput("SetAnimation", DungeonCartoon.PropAnim(data.cfg, animName), null, null)
    // (round 47: a class can cut a long sequence short - cfg.animTimes[name]: Gandalf's left click is only the start of his
    // one long move, then back to his stance)
    if (typeof animName == "string" && ("animTimes" in data.cfg) && (animName in data.cfg.animTimes))
        maxDuration = data.cfg.animTimes[animName]

    // (on the scripts' timer - an EntFire with the numbers in its text would fill the game string pool: Later)
    DungeonCartoon.Later(maxDuration, function() {
        if ((idx in DungeonCartoon.Players) && DungeonCartoon.Players[idx] == data)
            DungeonCartoon.ClearForcedAnimation(idx, gen)
    })
}

// gen guards against clearing a newer forced animation that started after
// this fallback was scheduled (e.g. attacking again before the old timer fires).
function DungeonCartoon::ClearForcedAnimation(idx, gen = null)
{
    if (!(idx in DungeonCartoon.Players))
        return

    local data = DungeonCartoon.Players[idx]
    if (gen != null && data.forcedGen != gen)
        return

    data.forced = false
}

// -----------------------------------------------------------------------
// Right-click attack: dispatches to the melee cone, homing projectile,
// linear projectile, or heal pulse depending on the role's attackType,
// gated by a per-player cooldown.
// -----------------------------------------------------------------------
// charge: a human's left click (see ChargeCfg in Combat.nut) - 0 a tap, 1 fully
// charged. null: the plain version (zombies).
function DungeonCartoon::TryAttack(data, charge = null)
{
    local hPlayer = data.player
    local cfg     = DungeonCartoon.AttackCfgOf(data) // (her stance's attack - the Plant Warrior, Heroes.nut)
    local charged = charge != null

    if (Time() < data.nextAttackTime)
    {
        if (charged)
            return // (tapped faster than the quick-hit cooldown - nothing, and no message about it)
        // Left click is also the knife, so it gets clicked a lot - only say
        // so once every couple of seconds instead of on every click.
        if (Time() - data.lastCdMsg >= 2.0)
        {
            data.lastCdMsg = Time()
            DungeonCartoon.NotifyCooldown(hPlayer, data.nextAttackTime - Time())
        }
        return
    }

    local cooldown = (charged ? DungeonCartoon.ChargeCfg.tapCooldown : cfg.attackCooldown) * DungeonCartoon.PassiveAttackRate(data)
    if (Time() < data.hasteUntil)
        cooldown *= data.hasteMult

    data.nextAttackTime = Time() + cooldown

    // Steady Aim / Ambush can make this one hit harder (see Passives.nut).
    local pa = DungeonCartoon.PassiveAttack(data)
    data.lastAttackAt = Time()
    DungeonCartoon.ComboAttack(data, pa.msg != null) // (every 3rd landed hit is a power hit - Combat.nut)

    // How hard: a tap is light, a full charge heavy (Combat.nut) - its damage, and its shove
    local mult = charged ? DungeonCartoon.ChargeMults(cfg, charge) : [1.0, 1.0]
    data.leftPush <- mult[1]
    local damage = pa.damage * mult[0]
    local full   = charged && charge >= 1.0
    // (2026-12-21) the Ninja: a tap is his katana, a full charge throws a shuriken instead (cfg.chargeThrow)
    local thrown = full && ("chargeThrow" in cfg)

    DungeonCartoon.ForceAnimation(hPlayer, thrown ? cfg.chargeThrow.anim : cfg.attackAnim)
    local healing = cfg.attackType == "projectile" && ("healBolt" in cfg) && DungeonCartoon.IsHealMode(hPlayer)
    if (thrown)
        DungeonCartoon.PlayRoleSound(cfg, "toss", hPlayer)   // ("throw" is a Squirrel word)
    else if (("riff" in cfg) && ("GothRiffNote" in DungeonCartoon))
        DungeonCartoon.GothRiffNote(data)   // (b1, later: Nightshade's swing plays her riff's next note - unlockclasses.nut)
    else
        DungeonCartoon.PlayRoleSound(cfg, (healing && ("sounds" in cfg) && cfg.sounds != null && ("healCast" in cfg.sounds)) ? "healCast" : "attack", hPlayer)
    if (full)
    {
        DungeonCartoon.ClassSound(DungeonCartoon.EventSounds.chargeRelease, hPlayer)
        if (!thrown)
            DungeonCartoon.Fx(hPlayer.GetCenter() + QAngle(0, hPlayer.EyeAngles().y, 0).Forward() * 40.0, "sword_impact", 0.4)
    }

    if (healing)
    {
        // Heal mode: nobody hurt in range -> nothing fired, ready again shortly.
        if (!DungeonCartoon.FireHealBolt(hPlayer, cfg, charged ? DungeonCartoon.ChargeHealMult(cfg, charge) : 1.0))   // (its own curve - Combat.nut)
        {
            data.nextAttackTime = Time() + 0.3
            DungeonCartoon.CenterMsg(hPlayer, "No one nearby needs healing")
        }
    }
    else if (thrown)
        DungeonCartoon.SpawnHomingProjectile(hPlayer, cfg, { damage = damage * cfg.chargeThrow.mult, radius = cfg.chargeThrow.radius,
            speed = cfg.projectileSpeed * DungeonCartoon.ChargeCfg.fullSpeed })
    else if (cfg.attackType == "projectile")
    {
        if (charged)
            DungeonCartoon.SpawnHomingProjectile(hPlayer, cfg, { damage = damage, speed = cfg.projectileSpeed * (full ? DungeonCartoon.ChargeCfg.fullSpeed : 1.0) })
        else
            DungeonCartoon.SpawnHomingProjectile(hPlayer, cfg)
    }
    else if (cfg.attackType == "linear_projectile")
    {
        DungeonCartoon.SpawnLinearProjectile(hPlayer, cfg, null, damage, pa.msg)
        if ("throwsWeapon" in cfg)
            DungeonCartoon.WeaponThrown(data, cfg.throwsWeapon) // (her spear - it grows back)
    }
    else if (cfg.attackType == "heal")
        DungeonCartoon.SpawnHealPulse(hPlayer, cfg)
    else if (!(full && ("smite" in cfg) && DungeonCartoon.CastSmite(data))) // (the Cleric's Smite - Heroes.nut)
    {
        DungeonCartoon.SpawnAttackHitbox(hPlayer, cfg, damage, pa.msg)
        if (hPlayer.GetTeam() == DC_HUMAN_TEAM)
            DungeonCartoon.ShowSwingReach(hPlayer, cfg) // how far it reaches (Combat.nut)
    }
}

// -----------------------------------------------------------------------
// Secondary ability (rogue_hooded's smoke bomb, zombie_necromancer's
// skeleton summon) - fires on whatever data.cfg.secondaryTrigger is set to
// for this role (defaults to DC_SHIFT_MASK/shift if the role doesn't
// override it, but rogue_hooded and zombie_necromancer both override this
// to IN_ATTACK2/right-click, with attackTrigger overridden to
// IN_ATTACK1/left-click - see those roles in HumanCharacters.nut /
// ZombieCharacters.nut). Independent cooldown from
// TryAttack()'s, gated on cfg.secondaryType being present at all (most
// roles don't have one, so this is a cheap no-op for them). Notifies on
// cooldown the same way TryAttack does, plus a one-line confirmation on an
// actual successful use, so it's never ambiguous whether it fired.
// Note: for any role still on the shift default, shift is also the walk
// modifier, so this check also runs on every tap-to-walk press - harmless
// once off cooldown, but it does mean an incidental shift-tap while just
// walking around can "use up" the ability the moment it comes off
// cooldown, without the player deliberately aiming for it. Roles like
// rogue_hooded that override secondaryTrigger to a mouse button don't have
// this quirk.
// -----------------------------------------------------------------------
function DungeonCartoon::TrySecondaryAbility(data)
{
    local cfg = data.cfg
    if (!("secondaryType" in cfg))
        return

    local hPlayer = data.player

    if (Time() < data.nextSecondaryTime)
    {
        DungeonCartoon.NotifyCooldown(hPlayer, data.nextSecondaryTime - Time())
        return
    }

    // secondaryCharges: that many uses (secondaryGap apart), then the
    // cooldown - counted from the first, so they all come back together.
    local charges = ("secondaryCharges" in cfg) ? cfg.secondaryCharges : 1
    if (charges > 1)
    {
        if (!("chargesLeft" in data) || data.chargesLeft <= 0 || Time() >= data.chargesBackAt)
        {
            data.chargesLeft   <- charges
            data.chargesBackAt <- Time() + cfg.secondaryCooldown
        }
        data.chargesLeft--
        data.nextSecondaryTime = (data.chargesLeft > 0) ? Time() + cfg.secondaryGap : data.chargesBackAt
        data.readyPending      = data.chargesLeft <= 0 // ("ready!" once they're all back, not between them)
    }
    else
    {
        data.nextSecondaryTime = Time() + cfg.secondaryCooldown
        data.readyPending      = true // cleared without a message if the cast is refunded (nextSecondaryTime back to 0)
    }
    data.specialAt <- Time() // its hits break a boss's posture (Bosses.nut)
    if ("quietSpecial" in cfg)
        data.readyPending = false // (a stance switch: no "...is ready!")

    if (cfg.secondaryType != "smoke_bomb" && cfg.secondaryType != "summon_skeletons")
    {
        // Everything else - see Abilities.nut.
        if (!DungeonCartoon.UseSpecial(data))
        {
            data.nextSecondaryTime = 0.0 // nothing happened (e.g. no target) - no cooldown for it
            if (charges > 1)
                data.chargesLeft++
            return
        }

        if ("secondaryAnim" in cfg)
            DungeonCartoon.ForceAnimation(hPlayer, cfg.secondaryAnim)

        DungeonCartoon.PlayRoleSound(cfg, "secondary", hPlayer)
        if (!("quietSpecial" in cfg))
            ClientPrint(hPlayer, DC_PRINT_CHAT, "\x0766FF66" + (("secondaryName" in cfg) ? cfg.secondaryName : "Special") + "!")
        return
    }

    if (cfg.secondaryType == "smoke_bomb")
    {
        DungeonCartoon.SpawnSmokeBomb(hPlayer, cfg)
        DungeonCartoon.PlayRoleSound(cfg, "secondary", null, hPlayer.GetOrigin()) // where it lands, not following the rogue
        DungeonCartoon.PlayRoleSound(cfg, "smoke", null, hPlayer.GetOrigin() + Vector(0, 0, 16)) // ...and it hisses
        ClientPrint(hPlayer, DC_PRINT_CHAT, "\x0766FF66Smoke bomb deployed.")
    }
    else if (cfg.secondaryType == "summon_skeletons")
    {
        local summoned = DungeonCartoon.SummonSkeletons(hPlayer, cfg)

        if (summoned > 0)
        {
            if ("secondaryAnim" in cfg)
                DungeonCartoon.ForceAnimation(hPlayer, cfg.secondaryAnim)

            DungeonCartoon.PlayRoleSound(cfg, "secondary", hPlayer)

            ClientPrint(hPlayer, DC_PRINT_CHAT, format("\x0766FF66Summoned %d skeleton%s.", summoned, (summoned == 1) ? "" : "s"))
        }
        else
        {
            // Already at the alive-cap - nothing happened, so don't make
            // them sit out the whole cooldown for it.
            data.nextSecondaryTime = 0.0
            ClientPrint(hPlayer, DC_PRINT_CHAT, "\x07FF6666Your skeletons are still out - summon more once some fall.")
        }
    }
}

// -----------------------------------------------------------------------
// Tells the player their attack is still on cooldown. point_clientcommand's
// "Command" input always executes its value as a literal client console
// command, which has to already exist client-side (an alias, a plugin) or
// it just errors "Unknown command" - ClientPrint needs none of that and is
// the same technique frost_mage.nut/gnoll_thrower.nut use for this exact
// "on cooldown" message elsewhere in this vscripts tree.
// -----------------------------------------------------------------------
// ClientPrint, but never over the engine's size limit for one message (255
// bytes - a longer one is refused outright): anything longer is cut short.
// (round 47 - the user: a player at 1176x664 saw centre text cut off - the boss bar, the Cleric's blessing line, the
// grapple hint: tall blocks of lines; a server can't see anyone's resolution) !dc hud (Guide.nut): their centre text
// on ONE line - the lines with something on them, "|" between
// (round 47 - the user's video: the one line ran off a narrow screen) long wordings get their short form
// (CompactWords - Guide.nut), "  |  " between the parts. (The user: "can we put some on a new line so not all is 1
// line?") at most `maxLines` lines - no empty ones; what doesn't fit goes on the last
function DungeonCartoon::CenterFlat(msg, maxLines = 1)
{
    local ls = []
    foreach (l in split(msg, "\n"))
    {
        local t = DungeonCartoon.TrimText(l)
        if (("CompactWords" in DungeonCartoon) && (t in DungeonCartoon.CompactWords))
            t = DungeonCartoon.CompactWords[t]
        if (t == "")
            continue
        if (ls.len() < maxLines)
            ls.append(t)
        else
            ls[ls.len() - 1] += "  |  " + t
    }
    if (ls.len() == 0)
        return " "
    local out = ls[0]
    for (local i = 1; i < ls.len(); i++)
        out += "\n" + ls[i]
    return out
}

// is `p` on compact centre text (!dc hud)
function DungeonCartoon::HudCompactFor(p)
{
    return DungeonCartoon.HudLinesFor(p) > 0
}

// their compact centre text's lines (!dc hud): 2, 1 - or 0, normal
function DungeonCartoon::HudLinesFor(p)
{
    if (!("HudCompact" in DungeonCartoon) || p == null || !p.IsValid() || !(p.entindex() in DungeonCartoon.HudCompact))
        return 0
    local n = DungeonCartoon.HudCompact[p.entindex()]
    return (n == 1) ? 1 : 2
}

function DungeonCartoon::Print(hPlayer, dest, msg)
{
    if (msg.len() > 240)
        msg = msg.slice(0, 237) + "..."
    if (dest == DC_PRINT_CENTER)
    {
        // (centre text never lands on an open class menu - Classes.nut)
        local menu = "MenuOpenFor" in DungeonCartoon
        local flat = ("HudCompact" in DungeonCartoon) && DungeonCartoon.HudCompact.len() > 0
        if (hPlayer != null)
        {
            if (menu && DungeonCartoon.MenuOpenFor(hPlayer))
                return
            if (flat && DungeonCartoon.HudLinesFor(hPlayer) > 0)
                msg = DungeonCartoon.CenterFlat(msg, DungeonCartoon.HudLinesFor(hPlayer))
        }
        else if ((menu && DungeonCartoon.AnyMenuOpen()) || flat)
        {
            local fm = {}   // lines -> the message laid out so
            for (local q = null; q = Entities.FindByClassname(q, "player"); )
            {
                if (!q.IsValid() || (menu && DungeonCartoon.MenuOpenFor(q)))
                    continue
                local n = flat ? DungeonCartoon.HudLinesFor(q) : 0
                if (n > 0)
                {
                    if (!(n in fm))
                        fm[n] <- DungeonCartoon.CenterFlat(msg, n)
                    ClientPrint(q, dest, fm[n])
                }
                else
                    ClientPrint(q, dest, msg)
            }
            return
        }
    }
    ClientPrint(hPlayer, dest, msg)
}

// A message in the middle of a player's screen (immunity timer, skeleton
// health, RAGE!, ...) - every centre message goes through here. `seconds` is
// accepted for callers that say how long it matters, but centre text fades on
// its own.
function DungeonCartoon::CenterMsg(hPlayer, msg, seconds = null)
{
    // A necromancer with his skeleton status on screen: the message goes on
    // the line above it instead of replacing it (see UpdateSkeletonHud).
    if (hPlayer != null && hPlayer.IsValid())
    {
        local idx = hPlayer.entindex()
        if (idx in DungeonCartoon.Players)
        {
            local d = DungeonCartoon.Players[idx]
            if (d.skelHud && d.player == hPlayer)
            {
                d.hudMsg      = msg
                d.hudMsgUntil = Time() + ((seconds != null) ? seconds : 2.0)
                d.skelHudNext = 0.0
                DungeonCartoon.UpdateSkeletonHud(d, Time())
                if (d.skelHud)
                    return
            }
        }
    }

    DungeonCartoon.Print(hPlayer, DC_PRINT_CENTER, msg)
}

// (round 47 - the user: "class info is a bit hard to read with a default chat box") the chat box wrapped the long lines
// mid-sentence - an ability's second line looked like the next ability. Each one now starts with its KEY in gold, its
// name in white and what it does in grey, wrapped here at `width` characters (the default chat box) - the rest of it
// on indented lines.
DungeonCartoon.ClassIntroCfg <- {
    width  = 58          // characters on a line before it's wrapped (the default chat box fits ~60)
    indent = "      "    // in front of a wrapped line
    key    = "FFD700"    // LEFT CLICK, RIGHT CLICK, PASSIVE...
    name   = "FFFFFF"    // the ability's name
    text   = "C8C8C8"    // what it does
}

// `s` cut at spaces into lines of at most `first` characters (the first) / `rest` (the others)
function DungeonCartoon::WrapWords(s, first, rest)
{
    local out = []
    local line = ""
    local cap = first
    foreach (w in split(s, " "))
    {
        if (w == "")
            continue
        if (line != "" && line.len() + 1 + w.len() > cap)
        {
            out.append(line)
            line = ""
            cap = rest
        }
        line += ((line == "") ? "" : " ") + w
    }
    if (line != "")
        out.append(line)
    return out
}

// One ability: "KEY  Name - what it does", wrapped.
function DungeonCartoon::PrintAbility(hPlayer, key, name, desc)
{
    local c = DungeonCartoon.ClassIntroCfg
    local br = key.find("(")   // ("Shift + E (or !dc mode)": the key in capitals, the command as it's typed)
    local head = ((br != null) ? key.slice(0, br).toupper() + key.slice(br) : key.toupper()) + "  "
    local lines = DungeonCartoon.WrapWords(((name != "") ? name + ((desc != "") ? " - " : "") : "") + desc,
        c.width - head.len(), c.width - c.indent.len())
    if (lines.len() == 0)
        lines.append("")
    // the first line: the key, then the name in white and the rest in grey
    local l0 = lines[0]
    local first = "\x07" + c.key + head
    if (name != "" && l0.len() >= name.len() && l0.slice(0, name.len()) == name)
        first += "\x07" + c.name + name + "\x07" + c.text + l0.slice(name.len())
    else
        first += "\x07" + c.text + l0
    DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, first)
    for (local i = 1; i < lines.len(); i++)
        DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x07" + c.text + c.indent + lines[i])
}

// (round 47) A help line: `head` (a command) in `hc`, then `text` in `tc` - wrapped at ClassIntroCfg.width, the rest
// on indented lines (a head too long to share its line: the text below it).
function DungeonCartoon::PrintEntry(hPlayer, head, text, hc = "FFFFFF", tc = "AAAAAA")
{
    local c = DungeonCartoon.ClassIntroCfg
    if (text == "")
        return DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x07" + hc + head)
    local room = c.width - head.len() - 2
    local lines = (room >= 16) ? DungeonCartoon.WrapWords(text, room, c.width - c.indent.len()) : []
    if (room >= 16 && lines.len() > 0)
        DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x07" + hc + head + "  \x07" + tc + lines[0])
    else
    {
        DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x07" + hc + head)
        lines = DungeonCartoon.WrapWords(text, c.width - c.indent.len(), c.width - c.indent.len())
        if (lines.len() > 0)
            DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x07" + tc + c.indent + lines[0])
    }
    for (local i = 1; i < lines.len(); i++)
        DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x07" + tc + c.indent + lines[i])
}

// A hint line "Shift + E: Divine Shield - ..." (a class's modeHint) as abilities - its parts split at "|".
function DungeonCartoon::PrintHint(hPlayer, hint)
{
    foreach (part in split(hint, "|"))
    {
        local s = strip(part)
        if (s == "")
            continue
        local at = s.find(": ")
        local eq = s.find(" = ")
        if (eq != null && (at == null || eq < at) && eq <= 30)
        {
            // "Shift + E = command skeletons: on a human = ..." - the key, then what it does as the name
            local nm = (at != null) ? s.slice(eq + 3, at) : s.slice(eq + 3)
            DungeonCartoon.PrintAbility(hPlayer, s.slice(0, eq), nm, (at != null) ? s.slice(at + 2) : "")
        }
        else if (at != null && at <= 30)
        {
            local rest = s.slice(at + 2)
            local dash = rest.find(" - ")
            if (dash != null && dash <= 30)
                DungeonCartoon.PrintAbility(hPlayer, s.slice(0, at), rest.slice(0, dash), rest.slice(dash + 3))
            else
                DungeonCartoon.PrintAbility(hPlayer, s.slice(0, at), "", rest)
        }
        else
            DungeonCartoon.PrintAbility(hPlayer, "", "", s)
    }
}

// The class's buttons, sent to the player when they get a class (and on !dc help game). Uses displayName / attackName /
// secondaryName / ...Desc from the class config.
function DungeonCartoon::ShowClassIntro(hPlayer, cfg)
{
    if (!("displayName" in cfg))
        return

    local d = DungeonCartoon
    d.Print(hPlayer, DC_PRINT_CHAT, "\x07FFD700" + cfg.displayName.toupper() + "\x07AAAAAA - your abilities:")
    local cd = ("secondaryType" in cfg) ? " (" + cfg.secondaryCooldown.tointeger() + "s"
        + ((("secondaryCharges" in cfg) && cfg.secondaryCharges > 1) ? ", x" + cfg.secondaryCharges : "") + ")" : ""
    d.PrintAbility(hPlayer, "Left click", ("attackName" in cfg) ? cfg.attackName : "Attack", ("attackDesc" in cfg) ? cfg.attackDesc : "")
    if ("secondaryType" in cfg)
        d.PrintAbility(hPlayer, "Right click", (("secondaryName" in cfg) ? cfg.secondaryName : "Special") + cd,
            ("secondaryDesc" in cfg) ? cfg.secondaryDesc : "")
    if ("passiveName" in cfg)
        d.PrintAbility(hPlayer, "Passive", cfg.passiveName, ("passiveDesc" in cfg) ? cfg.passiveDesc : "")
    if ("movementName" in cfg)
        d.PrintAbility(hPlayer, "Movement", cfg.movementName, ("movementDesc" in cfg) ? cfg.movementDesc : "")
    if ("modeHint" in cfg)
        d.PrintHint(hPlayer, cfg.modeHint)
    if ("rAbility" in cfg)
        d.PrintAbility(hPlayer, "R", cfg.rName + " (" + (("rCooldown" in cfg) ? cfg.rCooldown : cfg.font.cooldown).tointeger() + "s)", cfg.rDesc)
    else if (hPlayer.GetTeam() == DC_HUMAN_TEAM && d.FirebombCfg.enabled)
        d.PrintAbility(hPlayer, "R", "Firebomb", "a flask that slows and burns zombies (you carry " + d.FirebombMaxOf(cfg)
            + (d.FirebombRefills() ? ", each back in " + d.FirebombCfg.cooldown.tointeger() + "s)" : " - that's all you get)"))

    if (d.ClassCfg.enabled && !d.HasClassPref(hPlayer))
        d.Print(hPlayer, DC_PRINT_CHAT, "\x07AAAAAAType \x07FFFFFF!dc class\x07AAAAAA to choose your preferred class")
}

// "<special> is ready!" in chat once a used right-click ability's cooldown
// has run out (however it ran out - Kindling shortens Fire Nova's). A cast
// that was refunded (nothing to target, skeletons at the cap) says nothing.
function DungeonCartoon::CheckSpecialReady(data, now)
{
    if (!data.readyPending || now < data.nextSecondaryTime)
        return

    data.readyPending = false
    if (data.nextSecondaryTime <= 0.0)
        return // refunded

    local name = ("secondaryName" in data.cfg) ? data.cfg.secondaryName : "Your special"
    ClientPrint(data.player, DC_PRINT_CHAT, "66FF66" + name + " is ready!")
}

function DungeonCartoon::NotifyCooldown(hPlayer, secondsRemaining)
{
    local secs = (secondsRemaining + 0.99).tointeger() // round up, same as gnoll_thrower.nut
    ClientPrint(hPlayer, DC_PRINT_CHAT, format("\x07FF6666On cooldown - %ds remaining.", secs))
}

// -----------------------------------------------------------------------
// The team an attacker on `attackerTeam` is allowed to damage, or null if
// that team doesn't have one (spectator/unassigned). Zombies only ever hurt
// humans and vice versa - this is what makes DamageIfEnemy/FindNearestEnemy
// below work for both factions' abilities instead of needing a separate
// DamageIfHuman/DamageIfZombie pair.
// -----------------------------------------------------------------------
function DungeonCartoon::GetEnemyTeam(attackerTeam)
{
    if (attackerTeam == DC_ZOMBIE_TEAM)
        return DC_HUMAN_TEAM

    if (attackerTeam == DC_HUMAN_TEAM)
        return DC_ZOMBIE_TEAM

    return null
}

// Every wall check in the scripts goes through this, not TraceLine (round 11 -
// shots went through every wall). TraceLine's own mask (MASK_NPCWORLDSTATIC)
// leaves out CONTENTS_MOVEABLE, and the engine counts every brush entity as
// movable - so it never saw the rooms' walls (a solid func_brush each), the
// Tavern's, the gates. This traces against CONTENTS_SOLID | WINDOW | GRATE |
// MOVEABLE (MASK_SOLID_BRUSHONLY, 16395): the world, static props, brush
// entities - still never players or prop_dynamics (CONTENTS_MONSTER isn't in
// it), so a body in the way doesn't count. A barricade's blocker (the
// func_brush over its crates: it stops jumping, not shots) is passed through.
// (round 48 - the server's crash: out of memory in Squirrel's RefTable, from Script_TraceLineEx -> GetValue -> AddRef)
// TraceLineEx / TraceHull read their table's objects (start, end, the hull's corners, ignore) with a reference that is
// never let go: a NEW table and new Vectors every trace - hundreds a tick - kept every one of them alive for good, until
// the server ran out of memory. Every trace goes through here instead: ONE table and the same four Vectors, their x/y/z
// set in place - asking for the same objects again only counts up, nothing new is kept. The table's results (fraction,
// endpos, enthit...) are read straight after - the next trace clears them.
::DC_TR <- { t = {}, s = Vector(0, 0, 0), e = Vector(0, 0, 0), mn = Vector(0, 0, 0), mx = Vector(0, 0, 0) }
::DC_TraceRun <- function(start, end, mask, ignore = null, hullmin = null, hullmax = null)
{
    local r = ::DC_TR
    local t = r.t
    t.clear()
    local v = r.s
    v.x = start.x; v.y = start.y; v.z = start.z
    v = r.e
    v.x = end.x; v.y = end.y; v.z = end.z
    t.start <- r.s
    t.end <- r.e
    t.mask <- mask
    if (ignore != null)
        t.ignore <- ignore
    if (hullmin != null)
    {
        v = r.mn
        v.x = hullmin.x; v.y = hullmin.y; v.z = hullmin.z
        v = r.mx
        v.x = hullmax.x; v.y = hullmax.y; v.z = hullmax.z
        t.hullmin <- r.mn
        t.hullmax <- r.mx
        TraceHull(t)
    }
    else
        TraceLineEx(t)
    return t
}

// Returns the fraction of the way it got, as TraceLine does.
::DC_TraceLine <- function(from, to, ignore = null)
{
    if (!("TraceLineEx" in getroottable()))
        return TraceLine(from, to, ignore)
    local total = (to - from).Length()
    if (total < 0.01)
        return 1.0
    local start = from
    for (local k = 0; k < 4; k++)
    {
        local t = DC_TraceRun(start, to, 16395, ignore)   // (round 48: the one reused table - see DC_TraceRun)
        local f = ("fraction" in t) ? t.fraction : 1.0
        if (f >= 1.0)
            return 1.0
        local hit = ("endpos" in t) ? t.endpos : start + (to - start) * f
        local e = ("enthit" in t) ? t.enthit : null
        local n = (e != null && e.IsValid()) ? e.GetName() : ""
        if (n.find("dc_over_") == 0 || (n.find("dc_room_") == 0 && n.find("_over") != null))
        {
            start = hit + (to - from) * (1.0 / total)   // (on through it)
            ignore = e
            continue
        }
        return (hit - from).Length() / total
    }
    return 1.0
}

// Nothing solid between `from` and `to`? Every swing, blast, charge and
// projectile asks this before it hurts anyone, so none of them reach through
// a wall (DC_TraceLine: the world, static props and brush entities - never
// players or prop_dynamics, so a body in the way doesn't count). (A few units
// of slack at the far end: the target's centre may sit just past a corner it's
// touching.)
function DungeonCartoon::ClearShot(from, to, ignore = null)
{
    local len = (to - from).Length()
    if (len < 8.0)
        return true
    return DC_TraceLine(from, to, ignore) * len >= len - 6.0
}

// -----------------------------------------------------------------------
// Single choke point for every ability's damage: only the attacker's actual
// enemy team ever takes damage, full stop - not the attacker's own team,
// not the caster, nothing else. Every ability routes through this instead
// of each doing its own team check, so that rule can't drift out of sync.
// -----------------------------------------------------------------------
// The round is over: everything the scripts made for the round goes now - not when CS:S restarts it. The restart
// deletes every map entity and makes them all again at once, and an edict freed then can't be used again for a second:
// with ours still about, a full server ran out ("no free edicts" on round restarts - a tester's idea). Kept: the players'
// own models and cameras (they're rebuilt as each player spawns).
DungeonCartoon.CleanupClasses <- ["env_sprite", "env_beam", "env_spritetrail", "info_particle_system", "env_spark", "light_dynamic",
                                  "env_shake", "env_fade", "prop_dynamic_override"]
DungeonCartoon.CleanupNames <- ["dungeon_cartoon_temp", "dc_waypoint", "dc_grapple_aura", "dc_text_", "dc_boss_"]
function DungeonCartoon::RoundEndCleanup()
{
    try { DungeonCartoon.KillBosses() } catch (e) {}
    try { DungeonCartoon.KillAllSummons() } catch (e) {}
    local doomed = []
    foreach (cls in DungeonCartoon.CleanupClasses)
        for (local e = null; e = Entities.FindByClassname(e, cls); )
            if (e.IsValid())
                doomed.append(e)
    foreach (pre in DungeonCartoon.CleanupNames)
        for (local e = null; e = Entities.FindByName(e, pre + "*"); )
            if (e.IsValid() && e.GetClassname() != "player")
                doomed.append(e)
    local n = 0
    foreach (e in doomed)
        if (e.IsValid())
        {
            e.Kill()
            n++
        }
    return n
}

// (2026-10-30 - the user: "zombies cannot damage or knife the human thats inside the boss cage during the boss fight") a zombie's
// hit on a human: no attacker, so it never infects - marked (ZombieHurting), so SafeZoneDamage can tell it from a boss's on a
// boss fight's balcony
DungeonCartoon.ZombieHurting <- false
function DungeonCartoon::ZombieHurt(target, amount)
{
    DungeonCartoon.ZombieHurting = true
    try
    {
        target.TakeDamage(amount, 0, null)
    }
    catch (e) {}
    DungeonCartoon.ZombieHurting = false
}

function DungeonCartoon::DamageIfEnemy(target, damage, attacker)
{
    // (round 49 - a crowd: every hit asked both players' valid / alive / team) from this frame's snapshot when they're in it
    local td = DungeonCartoon.SnapRec(target), ad = DungeonCartoon.SnapRec(attacker)
    if (target == null || !((td != null) ? td.sAlive : (target.IsValid() && target.IsAlive())))
        return false

    if (attacker == null || !((ad != null) ? ad.sOk : attacker.IsValid()))
        return false

    local aTeam = (ad != null && ad.sAlive) ? ad.sTeam : attacker.GetTeam()
    local enemyTeam = DungeonCartoon.GetEnemyTeam(aTeam)
    if (enemyTeam == null || ((td != null) ? td.sTeam : target.GetTeam()) != enemyTeam)
        return false

    if (DungeonCartoon.InSafeZone(target) || DungeonCartoon.InSafeZone(attacker))
        return false   // (the Tavern: nobody hurt in there, nobody hurts from there - Journey.nut)

    // This server infects a human on ANY hit that comes from a zombie
    // player, so ability damage attributed to a zombie infects instead of
    // hurting. The same problem warcraft/common.nut's
    // WARCRAFTDealTeamSafeDamage solves ("preventing non-lethal direct T->CT
    // attacker attribution"): the damage is dealt with NO attacker - it still
    // hurts (and can kill, after which they respawn as a zombie like any
    // death) but never registers as a knife hit by a zombie. A trigger_hurt
    // would do the same job but needs a brush placed in Hammer; this doesn't.
    // Human -> zombie damage keeps the human as the ATTACKER (kill credit,
    // damage-given tracking) but not as the inflictor: with the player as
    // the inflictor the engine counts it as a hit from whatever they're
    // holding - usually the knife. So the inflictor is the map's own script
    // entity and there's no weapon: it's an ability hit, not a knife hit.
    // Zombies have thousands of health on this server (about 10k, 20k for a
    // mother zombie), so human abilities hit that much harder
    // (DamageCfg.humanVsZombie) - skeletons and humans aren't affected.
    local combo = [1.0, 1.0] // a power hit's [damage x, push x] (Combat.nut)
    if (aTeam == DC_HUMAN_TEAM)
    {
        local dc = DungeonCartoon.DamageCfg
        damage *= dc.humanVsZombie
        combo = DungeonCartoon.ComboOnHit(attacker, target)
        damage *= combo[0]
        local aidx = DungeonCartoon.IdxOf(attacker)   // (round 49: IdxOf)
        if ((aidx in DungeonCartoon.Players) && (DungeonCartoon.Players[aidx].role in dc.classBonus))
            damage *= dc.classBonus[DungeonCartoon.Players[aidx].role]
        damage *= DungeonCartoon.HeroDamageMult(attacker) // Might, Aerial Ace (Heroes.nut)
        damage *= DungeonCartoon.HeroTargetMult(attacker, target)   // (b1) the Spy's backstab / Laser Watch mark
        DungeonCartoon.HeroOnHit(attacker, target)        // Faith, Entangle
    }

    damage = DungeonCartoon.ArmoredDamage(target, damage) // Plate Armor / Bone Armor

    if (aTeam == DC_ZOMBIE_TEAM)
    {
        damage *= DungeonCartoon.DamageCfg.zombieVsHuman   // (round 47 - the user: lower)
        DungeonCartoon.ZombieHurt(target, damage) // 0 = DMG_GENERIC, so it doesn't read as a slash/knife either
    }
    else
    {
        local inflictor = DungeonCartoon.ThinkEnt
        if (inflictor == null || !inflictor.IsValid())
            inflictor = Entities.First() // worldspawn
        // (2026-10-24 - the user: "it still does not apply the critical hit strikes right trough the KB resistance") a zombie
        // fresh through a portal: the server's own knockback (Zombie Reloaded's - by the damage: a power hit's is big) lands
        // during the hit, before ours, and went straight through - ApplyKnockback added to it. Its run from before the hit
        // put back; our reduced push (KnockbackTaken - PortalArrivalCfg.taken) on top, below
        local fresh = target.GetTeam() == DC_ZOMBIE_TEAM && ("JustArrived" in DungeonCartoon) && DungeonCartoon.JustArrived(DungeonCartoon.RecordOf(target))
        local v0 = null
        if (fresh)
        {
            local v = target.GetAbsVelocity()
            v0 = Vector(v.x, v.y, v.z)   // (a copy - not the one the hit changes)
        }
        try
        {
            target.TakeDamageEx(inflictor, attacker, null, Vector(0, 0, 0), (td != null) ? td.sOrg : target.GetOrigin(), damage, 0) // DMG_GENERIC
        }
        catch (e)
        {
            target.TakeDamage(damage, 0, null) // (no TakeDamageEx on this build: no attacker at all rather than the knife)
        }
        if (fresh && target.IsValid() && target.IsAlive())
            target.SetAbsVelocity(v0)

        // ...and every human hit throws the zombie back - no guns on this
        // map, so this is what holds them off (see PushCfg).
        if (DungeonCartoon.PushCfg.enabled && target.IsAlive())
            DungeonCartoon.ApplyKnockback(attacker, target, DungeonCartoon.PushOf(attacker) * combo[1])
        if (combo[1] > 1.0)
            DungeonCartoon.ComboStagger(target) // (a power hit)
    }
    DungeonCartoon.HitNumber(attacker, damage)   // (round 45: what they hit for - Combat.nut)

    return true
}

// How hard human abilities hit ZOMBIE PLAYERS (not skeletons - those keep
// the base numbers): every human ability's damage x humanVsZombie, and x the
// class's classBonus on top for classes whose hits are small or slow - so
// every class does roughly 110-160 a second to a single zombie with its left
// click (zombies have ~10k health, 20k for a mother zombie):
//     Rogue 160, Scout 149, Barbarian 145 (to everything it hits),
//     Knight 133, Mage 132 (+ burning), Ranger 126, Heal Mage 112
// Their right clicks get the same bonus.
DungeonCartoon.DamageCfg <- {
    humanVsZombie = 12.0 // (was 8 - zombie reloaded regenerates zombies, so it has to outpace that)
    zombieVsHuman = 0.75 // (round 47 - the user: "lower the damage zombies do to the humans as their character") every
                         // zombie class's hit on a human (DamageIfEnemy) - bosses and creatures have their own numbers
    classBonus    = {
        human_mage      = 1.5   // fireball: 22 x 12 = 264 every 2s
        human_ranger    = 2.25  // arrow:    14 x 18 = 252 every 2s
        human_heal_mage = 1.5   // bolt:     14 x 12 = 168 every 1.5s (she's the healer)
        human_rogue     = 1.3   // Scout's bolt: 20 x 10.4 = 208 every 1.5s (round 45 - the balance pass, the user: 1.4 -> 1.3)
        human_wand_witch = 1.25 // (round 45 - the balance pass, the user: her sparkle a little less pointless - 10 x 15 = 115 a 1.3s)
        human_druid     = 1.5   // Thorn Bolt: 14 x 18 = 252 every 1.4s (round 24)
    }
}

// (round 45 - the third session's 64-player edict audit: a full server's busiest moment comes near the 2048 limit)
// once a second the live entities are counted; over `high`, DungeonCartoon.EdictsHigh - the purely cosmetic spawners
// (Fx / FxTimed / FxOn particles, GlowOn sprites, projectile trails, set-piece rings past their cap) hold back until
// it's under `low` again. Gameplay entities are never held back.
// (round 46 - the user's SCRIPT PERF WARNINGs: walking every entity in one think was a spike a second) the edict slots
// counted `per` a think (EntIndexToHScript - the networked ones, what the limit is about): a whole count every few ticks
// (2026-12-22 hotfix - the server's WatchDog: 1900 edicts at the Demon Lord, its soft protocol at 1900) the estimate
// (mapBase + the scripts' spawns) missed b1's own entities; now also the edict slot each new spawn is given - the engine
// gives the LOWEST free one, so a new entity at #1650 means nearly every slot under it is taken (idxHold: how long one
// such reading counts). high / low read either; on sooner (were 1700 / 1550)
DungeonCartoon.EdictCfg <- { every = 1.0, high = 1600, low = 1450, per = 16, max = 2048, mapBase = 1300, idxHold = 3.0 }   // (round 49: per 16 - was 64)   // (round 47: on sooner - was 1850 / 1700;
     // mapBase: the map's own edicts with a full server - the WatchDog's 1312 - the scripts' spawns counted on top)
// (round 47 - edicts) real projectiles (arrows, thrown spears) alive at once: past this the OLDEST goes - a shot that
// missed and is still flying away - so every new shot still flies
DungeonCartoon.ProjectileCfg <- { max = 40 }
DC_EveryRound(function() { DungeonCartoon.ProjectileLive <- [] })
// (round 47 - the server: "CUtlRBTree overflow" from CBaseEntity::GetScriptInstance() <- SpawnEntityFromTable - every
// script-spawned entity has a unique script-ID string, pooled until the map changes) every spawn: the purge flag if it
// has no targetname (its strings freed when it goes - what the particles already did; a shared name could be freed
// while another entity still has it, so named ones are left alone), and kept in SpawnLive for EdictWatch
if (!("DC_SpawnRaw" in getroottable()))
    ::DC_SpawnRaw <- ::SpawnEntityFromTable
::SpawnEntityFromTable <- function(cls, tbl)
{
    local e = ::DC_SpawnRaw(cls, tbl)
    if (e != null)
    {
        if (!("targetname" in tbl) || tbl.targetname == "")
        {
            try { NetProps.SetPropBool(e, "m_bForcePurgeFixedupStrings", true) } catch (x) {}
        }
        if ("SpawnLive" in DungeonCartoon)
            DungeonCartoon.SpawnLive.append(e)
        if ("EdictNewTop" in DungeonCartoon)
        {
            local ix = e.entindex()   // (2026-12-22: the slot it was given - EdictWatch)
            if (ix > DungeonCartoon.EdictNewTop)
                DungeonCartoon.EdictNewTop = ix
        }
    }
    return e
}
DC_EveryRound(function() { DungeonCartoon.SpawnLive <- [] })

// (round 47 - the string-pool crash) a LOCAL test: does m_bForcePurgeFixedupStrings free a spawned entity's script ID?
// In a local server's console (sv_cheats 1):  script DC_PoolTest(80000, true)
// It spawns and kills `n` info_targets, 500 a tick, the flag on each when `purge` - and prints its progress. Still running
// at 80000 (past the pool's ~65k): the flag frees them. DC_PoolTest(80000, false) is the control - it should crash.
::DC_PoolTest <- function(n = 80000, purge = true)
{
    local st = { left = n, done = 0, purge = purge }
    printl("[DC] pool test: " + n + " spawns, purge flag " + (purge ? "ON" : "OFF"))
    st.step <- function() {   // (kept in st: a table the closure holds - not a local it refers to itself by)
        for (local i = 0; i < 500 && st.left > 0; i++)
        {
            local e = ::DC_SpawnRaw("info_target", { origin = Vector(0, 0, -16000) })
            if (e != null)
            {
                if (st.purge)
                    NetProps.SetPropBool(e, "m_bForcePurgeFixedupStrings", true)
                e.Kill()
            }
            st.left--
            st.done++
        }
        if (st.done % 5000 < 500)
            printl("[DC] pool test: " + st.done + " spawned and removed")
        if (st.left > 0)
            DungeonCartoon.Later(0.0, st.step)
        else
            printl("[DC] pool test DONE: " + st.done + " - no crash" + (st.purge ? " (the purge flag frees the script IDs)" : ""))
    }
    DungeonCartoon.Later(0.0, st.step)
}
// (round 48) the TraceLineEx memory leak, on a LOCAL server: `script DC_TraceTest(300000, false)` - new tables and Vectors
// a trace, as before (srcds's memory in the Task Manager climbs and stays up); `script DC_TraceTest(300000, true)` - the
// one reused table (DC_TraceRun: it stays flat).
::DC_TraceTest <- function(n = 300000, reuse = true)
{
    local st = { left = n, done = 0, reuse = reuse }
    printl("[DC] trace test: " + n + " traces, " + (reuse ? "ONE reused table (DC_TraceRun)" : "a NEW table + Vectors each (the old way)"))
    st.step <- function() {
        for (local i = 0; i < 2000 && st.left > 0; i++)
        {
            local a = Vector(RandomFloat(-64, 64), RandomFloat(-64, 64), -15000)
            if (st.reuse)
                DC_TraceRun(a, a + Vector(0, 0, -64), 16395)
            else
                TraceLineEx({ start = a, end = a + Vector(0, 0, -64), mask = 16395 })
            st.left--
            st.done++
        }
        if (st.done % 50000 < 2000)
            printl("[DC] trace test: " + st.done)
        if (st.left > 0)
            DungeonCartoon.Later(0.0, st.step)
        else
            printl("[DC] trace test DONE: " + st.done + " - compare srcds's memory before / after")
    }
    DungeonCartoon.Later(0.0, st.step)
}
DC_EveryRound(function() { DungeonCartoon.EdictsHigh <- false; DungeonCartoon.EdictAt <- 0.0; DungeonCartoon.EdictCount <- 0
                           DungeonCartoon.EdictScan <- 0; DungeonCartoon.EdictRun <- 0
                           DungeonCartoon.EdictNewTop <- 0; DungeonCartoon.EdictIdx <- 0; DungeonCartoon.EdictIdxAt <- -100.0 })
// (round 47 - the server crashed: "CUtlRBTree overflow" - the string pool) it counted the edicts with EntIndexToHScript
// over every slot: a script handle - and so a pooled script-ID string - for EVERY entity on the server, every round. Now
// it counts what the scripts made (SpawnLive - the SpawnEntityFromTable wrapper), pruned `per` a think (handles it
// already holds), on top of the map's own: EdictCfg.mapBase.
function DungeonCartoon::EdictWatch(now)
{
    local c = DungeonCartoon.EdictCfg
    local L = DungeonCartoon.SpawnLive
    local i = DungeonCartoon.EdictScan
    local per = (c.per < L.len()) ? c.per : L.len()   // (round 49: a short list - each of them once, not round and round)
    for (local k = 0; k < per && L.len() > 0; k++)
    {
        if (i >= L.len())
            i = 0
        local e = L[i]
        if (e == null || !e.IsValid())
        {
            L[i] = L[L.len() - 1]
            L.pop()
        }
        else
            i++
    }
    DungeonCartoon.EdictScan = i
    if (now < DungeonCartoon.EdictAt)
        return
    DungeonCartoon.EdictAt = now + c.every
    local n = c.mapBase + L.len()
    if ("EdictNewTop" in DungeonCartoon)
    {
        // (2026-12-22) the highest slot a new spawn got this last second - held idxHold s (a quiet second has no reading)
        if (DungeonCartoon.EdictNewTop > 0)
        {
            DungeonCartoon.EdictIdx = DungeonCartoon.EdictNewTop
            DungeonCartoon.EdictIdxAt = now
            DungeonCartoon.EdictNewTop = 0
        }
        else if (now > DungeonCartoon.EdictIdxAt + ("idxHold" in c ? c.idxHold : 3.0))
            DungeonCartoon.EdictIdx = 0
        if (DungeonCartoon.EdictIdx > n)
            n = DungeonCartoon.EdictIdx
    }
    DungeonCartoon.EdictCount = n
    if (!DungeonCartoon.EdictsHigh && n > c.high)
    {
        DungeonCartoon.EdictsHigh = true
        printl("[DC] edicts high (~" + n + "): cosmetic effects held back")
    }
    else if (DungeonCartoon.EdictsHigh && n < c.low)
        DungeonCartoon.EdictsHigh = false
}

// Classes with something on the command key (Shift + E).
function DungeonCartoon::HasCommandKey(cfg)
{
    return ("healBolt" in cfg) || (("summon" in cfg) && ("orders" in cfg.summon)) || ("blessings" in cfg) || ("commandKey" in cfg)
}

// Aimed bolts (Mage, Heal Mage - both teams): a bolt goes for what you AIM at.
//   - what's within `cone` degrees of your crosshair (and in sight) - the one
//     closest to the crosshair - and homes on it;
//   - nothing there: it flies straight where you aimed, and locks onto
//     something that comes within `acquireCone` of its path, `acquireRange` ahead.
// Heal mode aims the same way, at hurt teammates.
DungeonCartoon.AimCfg <- {
    cone         = 30.0
    acquireCone  = 25.0
    acquireRange = 350.0
}

// What a bolt from `team` can go for: [entity, where to aim, its Summons entry or null].
// heal: hurt teammates (not `exclude`); otherwise enemy players, and for humans
// skeletons and bosses too.
function DungeonCartoon::AimCandidates(team, exclude, heal, near = null, range = 0.0)
{
    local out = []
    local enemyTeam = DungeonCartoon.GetEnemyTeam(team)
    if (DungeonCartoon.SnapFresh())
    {
        // (round 49) the players from this frame's snapshot - no search, no questions each
        local r2 = range * range
        foreach (d in DungeonCartoon.SnapTeam(heal ? team : enemyTeam))
        {
            local p = d.player
            if (p == exclude || (near != null && DungeonCartoon.SnapDist2(d, near) > r2))
                continue
            if (heal && (d.dying || p.GetHealth() >= DungeonCartoon.MaxHealthOf(d)))
                continue
            out.append([p, Vector(d.sOrg.x, d.sOrg.y, d.sCz), null])
        }
    }
    else for (local p = null; p = (near != null) ? Entities.FindByClassnameWithin(p, "player", near, range) : Entities.FindByClassname(p, "player"); )
    {
        if (p == exclude || !p.IsValid() || !p.IsAlive())
            continue
        if (heal)
        {
            if (p.GetTeam() != team)
                continue
            local od = DungeonCartoon.RecordOf(p)
            if (od != null && od.dying)
                continue
            if (p.GetHealth() >= ((od != null) ? DungeonCartoon.MaxHealthOf(od) : 100.0))
                continue
        }
        else if (enemyTeam == null || p.GetTeam() != enemyTeam)
            continue
        out.append([p, p.GetCenter(), null])
    }
    // (round 22: a human's heal goes for the Hall's training dummies too - its readout shows the healing)
    if (enemyTeam == DC_ZOMBIE_TEAM)
    {
        foreach (idx, entry in DungeonCartoon.Summons)
        {
            local h = entry.prop
            if (h == null || !h.IsValid() || (heal && !("dummy" in entry)))
                continue
            if (near != null)   // (round 46: far off - no need to look closer)
            {
                local far = range + (("hpad" in entry) ? entry.hpad : 0.0) + 100.0
                if ((h.GetOrigin() - near).LengthSqr() > far * far)
                    continue
            }
            local sc = h.GetScriptScope()
            if (sc == null || ("dying" in sc && sc.dying) || ("dead" in sc && sc.dead))
                continue
            local c = DungeonCartoon.SummonHitCenter(entry)
            if (near != null && (c - near).LengthSqr() > range * range)
                continue
            out.append([h, c, entry])
        }
    }
    // breakable props this team can break right now (Breakables.nut)
    if (!heal && DungeonCartoon.Breakables.len() > 0)
    {
        foreach (idx, rec in DungeonCartoon.Breakables)
        {
            if ((near != null && !DungeonCartoon.BreakNear(rec, near, range)) || !DungeonCartoon.BreakAlive(rec) || !DungeonCartoon.BreakTeamCan(rec, team))
                continue   // (round 29: a homing bolt looks every tick - the far ones skipped at once)
            DungeonCartoon.BreakBox(rec)
            local c = DungeonCartoon.BreakMid(rec)
            if (near != null && DungeonCartoon.BreakGap(rec, near)[0] > range)
                continue
            out.append([rec.h, c, { breakable = rec, pad = DungeonCartoon.BreakPad(rec) }])
        }
    }
    return out
}

// What hPlayer is aiming at (see AimCfg): the candidate within the cone
// closest to the crosshair, in sight, within maxRange. null: nothing.
function DungeonCartoon::FindAimTarget(hPlayer, maxRange, heal = false)
{
    local eye  = hPlayer.EyePosition()
    local fwd  = hPlayer.EyeAngles().Forward()
    local cosC = cos(DungeonCartoon.AimCfg.cone * 0.01745329)
    local best = null
    local bs   = -1.0
    // (round 46 - the user: "we overall need to optimize our code") only what's near enough to count (the pads - a boss's,
    // a breakable's - under the 400 over): not every player and every breakable on the map checked, each aimed attack
    foreach (c in DungeonCartoon.AimCandidates(hPlayer.GetTeam(), hPlayer, heal, eye, maxRange + 400.0))
    {
        local d = c[1] - eye
        local l = d.Length()
        local pad = (c[2] != null) ? (("pad" in c[2]) ? c[2].pad : DC_SUMMON_HIT_PADDING) : 0.0
        if (l > maxRange + pad || l < 1.0)
            continue
        local dot = (d.x * fwd.x + d.y * fwd.y + d.z * fwd.z) / l
        if (dot < cosC)
            continue
        local fr = DC_TraceLine(eye, c[1], hPlayer)
        if (fr < 0.97 && l > 64.0)
        {
            if (c[2] == null || !("breakable" in c[2]) || DungeonCartoon.BreakGap(c[2].breakable, eye + d * fr)[0] > 24.0)
                continue // behind a wall
        }
        local score = dot - 0.02 * l / maxRange // closest to the crosshair; a hair nearer wins a tie
        if (score > bs)
        {
            bs   = score
            best = c[0]
        }
    }
    return best
}

// The nearest thing a human's homing bolt can go for: an enemy player, a
// necromancer's skeleton, or a boss - whichever is closest within maxRange.
function DungeonCartoon::FindNearestTarget(hPlayer, maxRange)
{
    local best = DungeonCartoon.FindNearestEnemy(hPlayer, maxRange)
    local eye  = hPlayer.EyePosition()
    local bd   = (best != null) ? (best.GetCenter() - eye).Length() : maxRange

    foreach (idx, entry in DungeonCartoon.Summons)
    {
        local h = entry.prop
        if (h == null || !h.IsValid())
            continue
        local sc = h.GetScriptScope()
        if (sc == null || ("dying" in sc && sc.dying) || ("dead" in sc && sc.dead))
            continue
        local d = (DungeonCartoon.SummonHitCenter(entry) - eye).Length()
        if (d < bd)
        {
            bd   = d
            best = h
        }
    }
    return best
}

// -----------------------------------------------------------------------
// Nearest living enemy of hPlayer within maxRange, or null. Used to acquire
// the mage's projectile target (either faction) - deliberately simple
// (nearest, not aim-based) per "don't go crazy".
// -----------------------------------------------------------------------
function DungeonCartoon::FindNearestEnemy(hPlayer, maxRange)
{
    local enemyTeam = DungeonCartoon.GetEnemyTeam(hPlayer.GetTeam())
    if (enemyTeam == null)
        return null

    local origin      = hPlayer.GetOrigin()
    local best        = null
    local bestDistSqr = maxRange * maxRange

    for (local h = null; h = Entities.FindByClassname(h, "player"); )
    {
        if (!h.IsValid() || !h.IsAlive() || h.GetTeam() != enemyTeam)
            continue

        local distSqr = (h.GetOrigin() - origin).LengthSqr()
        if (distSqr > bestDistSqr)
            continue

        best        = h
        bestDistSqr = distSqr
    }

    return best
}

// -----------------------------------------------------------------------
// Temporary movement slow via m_flLaggedMovementValue (same netprop the
// Pasas global_functions.nut GetPlayerSpeedProp/SetPlayerSpeedProp helpers
// use). Captures the target's TRUE baseline speed once (on the first slow
// applied while not already slowed) and restores exactly that afterward,
// so it composes correctly with whatever speedMultiplier their own role
// config already applies. Uses the same generation-counter guard as
// ForceAnimation/ClearForcedAnimation above: a target can be re-slowed
// repeatedly before the first slow expires (e.g. the smoke bomb refreshing
// every tick a zombie stands in the cloud) - without the guard, each
// refresh would re-read the netprop while it's still sitting at the
// slowed value and schedule a restore back to THAT instead of the real
// baseline, so the target's speed would never actually come back. Only
// the latest scheduled restore is allowed to fire; every earlier one
// no-ops as stale.
// -----------------------------------------------------------------------
// (round 47) A hard slow on a human (under `hard`) guards them: until it ends + `grace` seconds, the next hard slow
// only takes them to `floor` for `timeMult` of its time - a few zombies can't keep one human locked in place.
DungeonCartoon.SlowGuardCfg <- {
    hard     = 0.5
    floor    = 0.65
    timeMult = 0.5
    grace    = 2.0
}

// (2026-12-22 - the user: "I do not want the speed from all the classes that zombie have to stack ... so they become super
// fast and they just end up breaking the round") a zombie's speed never goes over max (1.3 = 30% faster than normal) -
// whatever stacks: its class, War Cry, Momentum, Bloodlust, Howl, Burrow... Applied wherever a speed is set (ApplySlow,
// SetBaseSpeed - passives.nut). Humans aren't capped here.
DungeonCartoon.ZombieSpeedCfg <- { max = 1.3 }
function DungeonCartoon::SpeedCapped(target, v)
{
    if (v > DungeonCartoon.ZombieSpeedCfg.max && target != null && target.IsValid() && target.GetTeam() == DC_ZOMBIE_TEAM)
        return DungeonCartoon.ZombieSpeedCfg.max
    return v
}

// fromZombie: a zombie player's ability did it (the slow guard - SlowGuardCfg - only softens those; a boss's hold, a
// creature's or a trap's slow always lands in full)
function DungeonCartoon::ApplySlow(target, multiplier, duration, fromZombie = false)
{
    if (target == null || !target.IsValid())
        return

    // Passive "Slippery" (cfg.slowImmune - human_rogue_hooded): slows don't
    // stick to her. Only slows - a multiplier above 1 is a speed boost.
    if (multiplier < 1.0 && DungeonCartoon.IsSlowImmune(target))
    {
        DungeonCartoon.ShowPassive(target, DungeonCartoon.Players[target.entindex()].cfg, target)
        return
    }

    // (round 42 - the user: "steadfast on the paladin barely does anything") a momentum with `steady`, built up to full
    // (the Paladin's Steadfast): slows don't take hold
    if (multiplier < 1.0 && DungeonCartoon.IsSteadfast(target))
        return

    // (2026-12-22 hotfix) a zombie fresh through a door: no slow / stun (passives.nut PortalArrivalCfg)
    if (multiplier < 1.0 && ("ArrivalUnslowable" in DungeonCartoon) && DungeonCartoon.ArrivalUnslowable(target))
        return

    multiplier = DungeonCartoon.SlowResisted(target, multiplier) // Heavy Load (Heroes.nut)
    multiplier = DungeonCartoon.SpeedCapped(target, multiplier)   // (2026-12-22: a zombie's boosts capped - ZombieSpeedCfg)
    if (multiplier < 1.0 && ("SlowTimeMult" in DungeonCartoon))
        duration *= DungeonCartoon.SlowTimeMult(target)   // Thick Skull (unlockclasses.nut)

    target.ValidateScriptScope()
    local scope = target.GetScriptScope()

    if (!("dcSlowGen" in scope))
    {
        scope.dcSlowGen      <- 0
        scope.dcSlowOriginal <- 1.0
    }

    // (round 47 - the user: "the whole point is that humans defend against the zombies so they don't get overrun") a
    // human's hard slows don't chain: right after one (web, chains, snare...) the next is softened (SlowGuardCfg)
    local sg = DungeonCartoon.SlowGuardCfg
    if (fromZombie && multiplier < sg.hard && target.GetTeam() == DC_HUMAN_TEAM)
    {
        if (!("dcSlowGuard" in scope))
            scope.dcSlowGuard <- 0.0
        if (Time() < scope.dcSlowGuard)
        {
            multiplier = sg.floor
            duration *= sg.timeMult
        }
        // (every one - softened too - keeps the guard up: a chain of them stays soft, never back to a full lock)
        local until = Time() + duration + sg.grace
        if (until > scope.dcSlowGuard)
            scope.dcSlowGuard = until
    }

    if (scope.dcSlowGen == 0)
        scope.dcSlowOriginal = NetProps.GetPropFloat(target, "m_flLaggedMovementValue")

    scope.dcSlowGen += 1
    local gen = scope.dcSlowGen

    NetProps.SetPropFloat(target, "m_flLaggedMovementValue", multiplier)
    DungeonCartoon.Later(duration, function() { DungeonCartoon.ClearSlow(target, gen) })   // (not an EntFire - see Later)
}

// Whether this player's class has the Slippery passive (cfg.slowImmune).
function DungeonCartoon::IsSlowImmune(target)
{
    local idx = target.entindex()
    if (!(idx in DungeonCartoon.Players))
        return false

    local cfg = DungeonCartoon.Players[idx].cfg
    return ("slowImmune" in cfg) && cfg.slowImmune
}

// (round 42) at full momentum with movement.steady (the Paladin's Steadfast)?
function DungeonCartoon::IsSteadfast(target)
{
    local idx = target.entindex()
    if (!(idx in DungeonCartoon.Players))
        return false
    local d = DungeonCartoon.Players[idx]
    local m = ("movement" in d.cfg) ? d.cfg.movement : null
    return m != null && typeof m == "table" && ("steady" in m) && m.steady && ("momentum" in d) && d.momentum >= m.max - 0.0001
}

// gen guards against a stale/earlier ApplySlow() restoring the target to
// the slowed value instead of the true baseline - see ApplySlow() above.
function DungeonCartoon::ClearSlow(target, gen)
{
    if (target == null || !target.IsValid())
        return

    target.ValidateScriptScope()
    local scope = target.GetScriptScope()

    if (!("dcSlowGen" in scope) || scope.dcSlowGen != gen)
        return

    NetProps.SetPropFloat(target, "m_flLaggedMovementValue", scope.dcSlowOriginal)
    scope.dcSlowGen = 0
}

// -----------------------------------------------------------------------
// Push back. There are no guns on this map: the only thing keeping zombies
// off the humans is their abilities, so EVERY human hit on a zombie throws
// it back (DamageIfEnemy does it - the class's pushBack, or PushCfg.normal).
// -----------------------------------------------------------------------
DungeonCartoon.PushCfg <- {
    enabled = true
    humans  = 1.15  // every push a human gives a zombie (hits, specials, the smoke bomb...) x this
    normal  = 250.0 // for a class without its own pushBack
    lift    = 0.35  // they're lifted this x the push (between minLift and maxLift) - off the ground, so
    minLift = 145.0 //   the floor's friction doesn't eat the push (over ~140 up the engine lets go of the ground)
    maxLift = 190.0
}

// Throws target away from `from` (the attacker's position if not given) at
// `force` units/sec. It REPLACES their speed toward/away from it rather than
// adding to it - a zombie running in at full speed still goes flying back -
// and a second push in the same moment only counts if it's stronger (hits
// from several arrows / abilities don't stack into a launch). Only lifted
// when on the ground, so they can't be juggled higher and higher. Bone Armor
// halves it.
function DungeonCartoon::ApplyKnockback(attacker, target, force, from = null)
{
    if (target == null || !target.IsValid() || !target.IsAlive())
        return

    force *= DungeonCartoon.KnockbackTaken(target) // Bone Armor
    if (attacker != null && attacker.IsValid() && attacker.GetClassname() == "player" && attacker.GetTeam() == DC_HUMAN_TEAM
        && target.GetTeam() == DC_ZOMBIE_TEAM)
    {
        force *= DungeonCartoon.PushCfg.humans
        if (("JustArrived" in DungeonCartoon) && DungeonCartoon.JustArrived(DungeonCartoon.RecordOf(target)))
        {
            // (2026-10-16) the human who pushed one fresh through a portal: why it hardly moved (once every tellEvery s)
            local ad = DungeonCartoon.RecordOf(attacker)
            if (ad != null && !("standIn" in ad) && (!("arriveTold" in ad) || Time() >= ad.arriveTold))
            {
                ad.arriveTold <- Time() + DungeonCartoon.PortalArrivalCfg.tellEvery
                DungeonCartoon.CenterMsg(attacker, "Fresh through the door - it can't be pushed or slowed for " + DungeonCartoon.TuneSecs(DungeonCartoon.PortalArrivalCfg.time) + "s!", 1.5)
            }
        }
    }
    if (force <= 0.0)
        return
    // (round 47) Comedy Gold - the Clown's unlock: a human's hit sends a zombie player flying
    if (attacker != null && attacker.IsValid() && attacker.GetClassname() == "player" && attacker.GetTeam() == DC_HUMAN_TEAM
        && target.GetClassname() == "player" && target.GetTeam() == DC_ZOMBIE_TEAM && ("AchAdd" in DungeonCartoon))
        DungeonCartoon.AchAdd(attacker, "bonks", 1)

    if (from == null)
        from = attacker.GetOrigin()

    local o   = target.GetOrigin()
    local dir = Vector(o.x - from.x, o.y - from.y, 0)
    if (dir.LengthSqr() > 1.0)
        dir.Norm()
    else
    {
        local f = attacker.EyeAngles().Forward()
        dir = Vector(f.x, f.y, 0)
        if (dir.LengthSqr() < 0.0001)
            dir = Vector(1, 0, 0)
        dir.Norm()
    }

    // (2026-10-18 - the user: "!dc portal kb 0.1 did not really do much") a zombie fresh through a portal: the push is ADDED
    // to its own run - a hit otherwise SETS its speed (below), so however small the push it stopped dead, its sideways
    // run gone too - and it isn't lifted off the ground (every grounded hit lifted it minLift at least: it couldn't run on)
    if (target.GetTeam() == DC_ZOMBIE_TEAM && ("JustArrived" in DungeonCartoon) && DungeonCartoon.JustArrived(DungeonCartoon.RecordOf(target)))
    {
        local v0 = target.GetAbsVelocity()
        target.SetAbsVelocity(Vector(v0.x + dir.x * force, v0.y + dir.y * force, v0.z))
        return
    }

    local vel   = target.GetAbsVelocity()
    local along = vel.x * dir.x + vel.y * dir.y
    local speed = (along > force) ? along : force // already flying away faster: keep that
    local vz    = vel.z

    if (target.GetFlags() & FL_ONGROUND)
    {
        local pc   = DungeonCartoon.PushCfg
        local lift = force * pc.lift
        if (lift < pc.minLift) lift = pc.minLift
        if (lift > pc.maxLift) lift = pc.maxLift
        if (vz < lift)
            vz = lift
    }

    target.SetAbsVelocity(Vector(dir.x * speed, dir.y * speed, vz))
}

// How hard this human's hits push (their class's pushBack).
function DungeonCartoon::PushOf(attacker)
{
    local data = DungeonCartoon.RecordOf(attacker)
    if (data != null && ("pushBack" in data.cfg))
        return data.cfg.pushBack
    return DungeonCartoon.PushCfg.normal
}

// Whether `diff` (a point relative to the attacker's centre) is inside the
// melee box: 0..length along `fwd`, within `width` to either side, within
// `halfHeight` vertically.
function DungeonCartoon::InMeleeBox(diff, fwd, length, width, halfHeight)
{
    local along = diff.x * fwd.x + diff.y * fwd.y
    if (along < 0.0 || along > length)
        return false

    local across = diff.x * -fwd.y + diff.y * fwd.x
    if (fabs(across) > width)
        return false

    return fabs(diff.z) <= halfHeight
}

// -----------------------------------------------------------------------
// Melee cone: any melee role, either faction. Short-lived hitbox in front
// of the player that damages enemies within it. Same GetScriptScope().Think
// + Entities.FindByClassnameWithin pattern as hob_cv/dagger.nut. Placement
// uses yaw only (pitch stripped, same QAngle(0, yaw, 0).Forward() trick as
// ze_monkey_mappers2_map/berke/monkeymaster1.nut) so looking up/down
// doesn't drag the check point into the ground or up into the air - it
// always sits at the attacker's body-center height. The check itself is a
// cylinder (independent horizontal width and vertical height) around that
// point, not a sphere, so width and height can be tuned separately.
// DebugBox visualizes the hit volume (and DebugLine the arrow/fireball
// paths) while DungeonCartoon.DebugDraw is on - see the switch near the top.
//
// slowMultiplier/slowDuration (barbarian) and knockbackForce (knight) are
// optional per-role on-hit extras, applied via ApplySlow()/ApplyKnockback()
// after DamageIfEnemy() - absent (null) for roles that don't use them.
// -----------------------------------------------------------------------
// damageOverride / bonusMsg: a passive's stronger hit (Ambush) - the damage
// it deals, and what the attacker is told if it lands.
// (round 47 - the server: "CUtlRBTree overflow" - every script-spawned entity's script ID is pooled until the map changes,
// and this spawned an info_target for EVERY swing) the swing's box is a plain record now (MeleeBoxes): checked at once and
// every 0.05 s by PlayerThink (MeleeBoxTick) until attackDuration is up - the same box, the same hits, no entity.
DC_EveryRound(function() { DungeonCartoon.MeleeBoxes <- [] })
function DungeonCartoon::SpawnAttackHitbox(hPlayer, cfg, damageOverride = null, bonusMsg = null)
{
    local attackerCenter = hPlayer.GetCenter()
    local forward         = QAngle(0, hPlayer.EyeAngles().y, 0).Forward()

    // The volume is a box from the attacker out to the far edge of the swing
    // (attackDistance is where the swing is centred, attackRadius how far it
    // reaches past that), so anything between the player and the tip is hit
    // too - not just what's inside a circle floating out in front.
    local length = cfg.attackDistance + cfg.attackRadius
    local mid    = Vector(
        attackerCenter.x + forward.x * length * 0.5,
        attackerCenter.y + forward.y * length * 0.5,
        attackerCenter.z)

    local half = cfg.attackHeight * 0.5
    local box = {
        owner          = hPlayer
        cfg            = cfg
        damage         = (damageOverride != null) ? damageOverride : cfg.attackDamage
        bonusMsg       = bonusMsg
        center         = mid
        start          = attackerCenter
        fwd            = Vector(forward.x, forward.y, 0)
        length         = length
        width          = cfg.attackRadius   // horizontal reach to each side
        halfHeight     = half
        searchRadius   = sqrt(length * length * 0.25 + cfg.attackRadius * cfg.attackRadius + half * half)
        touchers       = {}
        slowMultiplier = ("slowMultiplier" in cfg) ? cfg.slowMultiplier : null
        slowDuration   = ("slowDuration" in cfg) ? cfg.slowDuration : null
        knockbackForce = ("knockbackForce" in cfg) ? cfg.knockbackForce : null
        hitsSummons    = (DungeonCartoon.GetEnemyTeam(hPlayer.GetTeam()) == DC_ZOMBIE_TEAM) // humans can cut down necromancer skeletons - see Summons.nut
        endAt          = Time() + cfg.attackDuration
        next           = 0.0
    }
    DungeonCartoon.MeleeBoxes.append(box)
    DungeonCartoon.MeleeBoxStep(box)   // (at once - as the entity's first think did)
}

// One look of a swing's box: who's in it now (once each).
function DungeonCartoon::MeleeBoxStep(b)
{
    b.next = Time() + 0.05
    local owner = b.owner
    if (owner == null || !owner.IsValid())
        return
    local cfg = b.cfg
    // (b1, later - the user: Nightshade's mic "not AOE") a single-target swing: the nearest enemy in the box only, once
    local single = ("meleeSingle" in cfg) && cfg.meleeSingle
    if (single && ("landed" in b))
        return
    DungeonCartoon.DebugMeleeBox(b.start, b.fwd, b.length, b.width, b.halfHeight, 255, 0, 0, 0.1)

    // (round 49 - a crowd: each swing searched and asked every player near) the players from this frame's snapshot
    local near = []
    if (DungeonCartoon.SnapFresh())
    {
        local r2 = b.searchRadius * b.searchRadius
        foreach (d in DungeonCartoon.Snap.list)
            if (d.player != owner && !(d.player in b.touchers) && DungeonCartoon.SnapDist2(d, b.center) <= r2)
                near.append([d.player, Vector(d.sOrg.x, d.sOrg.y, d.sCz)])
    }
    else for (local h; h = Entities.FindByClassnameWithin(h, "player", b.center, b.searchRadius); )
        if (h != owner && !(h in b.touchers))
            near.append([h, h.GetCenter()])

    if (single && near.len() > 1)
        near.sort(function(x, y) {
            local a = (x[1] - b.start).LengthSqr(), c = (y[1] - b.start).LengthSqr()
            return (a < c) ? -1 : ((a > c) ? 1 : 0)
        })
    foreach (hc in near)
    {
        local h = hc[0]
        if (h in b.touchers)
            continue

        if (!DungeonCartoon.InMeleeBox(hc[1] - b.start, b.fwd, b.length, b.width, b.halfHeight))
            continue
        if (!DungeonCartoon.ClearShot(b.start, hc[1]))
            continue // (behind a wall: the swing doesn't reach them)

        b.touchers[h] <- true

        // Teammates caught in the swing are skipped entirely - no
        // damage, and no knockback or slow either.
        if (!DungeonCartoon.DamageIfEnemy(h, b.damage, owner))
            continue
        if (single)
            b.landed <- true

        DungeonCartoon.PlayRoleSound(cfg, "hit", h, null, owner)
        if (b.bonusMsg != null)
        {
            DungeonCartoon.CenterMsg(owner, b.bonusMsg)
            DungeonCartoon.ShowPassive(owner, cfg, h) // Ambush
        }

        if (b.slowMultiplier != null)
            DungeonCartoon.ApplySlow(h, b.slowMultiplier, b.slowDuration, true)   // (an enemy hit: on a human, a zombie's)

        if ("meleeBurn" in cfg)
            EntFireByHandle(h, "IgniteLifeTime", cfg.meleeBurn.tostring(), 0.0, null, null)   // (the Tiefling's Hellfire Slash)

        if (b.knockbackForce != null)
            DungeonCartoon.ApplyKnockback(owner, h, b.knockbackForce)
        if (single)
            break   // (one zombie a swing)
    }

    if (b.hitsSummons && !(single && ("landed" in b)))
    {
        local struck = DungeonCartoon.DamageSummonsInBox(b.start, b.fwd, b.length, b.width, b.halfHeight, b.damage, b.touchers, owner)
        if (struck != null)
            DungeonCartoon.PlayRoleSound(cfg, "hit", struck, null, owner)
    }

    // breakable props (Breakables.nut) - both teams
    if (DungeonCartoon.Breakables.len() > 0 && owner.IsValid())
        DungeonCartoon.BreakHitBox(b.start, b.fwd, b.length, b.width, b.halfHeight, b.damage, b.touchers, owner)
}

// Every think (PlayerThink): each swing's box looked at every 0.05 s until its attackDuration is over.
function DungeonCartoon::MeleeBoxTick(now)
{
    if (DungeonCartoon.MeleeBoxes.len() == 0)
        return
    local keep = []
    foreach (b in DungeonCartoon.MeleeBoxes)
    {
        if (now > b.endAt)
            continue
        if (now >= b.next)
        {
            try { DungeonCartoon.MeleeBoxStep(b) }
            catch (e) { printl("[DC] melee box: " + e) }
        }
        if (now <= b.endAt)
            keep.append(b)
    }
    DungeonCartoon.MeleeBoxes = keep
}

// -----------------------------------------------------------------------
// Brief one-shot particle flash at the target's position, plus actually
// igniting them for the same duration via the "IgniteLifeTime" input - a
// real CBaseAnimating input (sets the entity's genuine burning state, not
// just a cosmetic particle), same convention manager.nut uses throughout
// this vscripts tree for fire traps/explosive barrels/etc. Short-lived
// enough (0.1-0.2s) that the particle doesn't need to track the target's
// movement like the projectile's fx does; it just spawns, plays, and gets
// killed a moment later.
// -----------------------------------------------------------------------
function DungeonCartoon::SpawnHitEffect(target, particle, duration)
{
    // (round 47 - edicts: on a busy server the spark is skipped - never the burning below, that's gameplay)
    local room = !("CosmeticRoom" in DungeonCartoon) || DungeonCartoon.CosmeticRoom()
    local hFx = !room ? null : SpawnEntityFromTable("info_particle_system", {
        origin       = target.GetCenter()
        effect_name  = particle
        start_active = false
    })

    if (hFx != null && ("CosmeticAdd" in DungeonCartoon))
        DungeonCartoon.CosmeticAdd(hFx)
    if (hFx != null)
    {
        hFx.ValidateScriptScope()
        hFx.AcceptInput("Start", null, null, null)
        NetProps.SetPropBool(hFx, "m_bForcePurgeFixedupStrings", true)
        EntFireByHandle(hFx, "Kill", "", duration, null, null)
    }

    EntFireByHandle(target, "IgniteLifeTime", duration.tostring(), 0.0, null, null)
}

// -----------------------------------------------------------------------
// Area marks (round 42 - the user: the glows were lost on the frost floors - "make the outline be a prop so its clear to
// see"; "something a lot better for each of the classes for AOE affects so a prop spawns"; "some cool icon in the
// middle ... to indicate who is who - Zombie, Boss, Human"): a flat ring model (claude_tools/aoe_marker_build.py) - a
// band in the colour between two black outlines, a faint fill, the side's icon in the middle - unlit, so it reads the
// same on snow, lava or stone; one entity where a ring of glows was 15-29. Lines: bars end to end. The bosses' and the
// creatures' warnings (bosses.nut BossRing / BossLine / ...) and the classes' areas all use them.
// (round 43c - the user: "bosses have full rings so you easily can tell the difference between a human and a boss attack"
// and to fit how the map looks: a boss's / creature's mark is its own model - a thick two-tone band in a warm ink, spikes
// pointing in, a strong fill (see-through in the middle, solid toward the edge); a class's stays thin with a faint fill)
// -----------------------------------------------------------------------
DungeonCartoon.AoeCfg <- {
    enabled  = true
    ring     = "models/dungeon_cartoon_models/fx/aoe_ring.mdl"        // (its band ~10% of the radius)
    wide     = "models/dungeon_cartoon_models/fx/aoe_ring_wide.mdl"   // (~5% - the big areas)
    bar      = "models/dungeon_cartoon_models/fx/aoe_bar.mdl"         // (100 long, 40 wide - the bosses' lines)
    ringBoss = "models/dungeon_cartoon_models/fx/aoe_ring_boss.mdl"   // (round 43c) a boss's / creature's: thick band, spikes, strong fill
    wideBoss = "models/dungeon_cartoon_models/fx/aoe_ring_boss_wide.mdl"
    wideFrom = 280.0     // the thin one from this radius
    size     = 100.0     // the rings' radius at scale 1
    bigFrom  = 450.0     // (2026-12-21) past this radius no spikes, no icon (scaled up they stand as walls)
    barLen   = 100.0
    barTurn  = -90.0     // (round 45 - the user: the red lines "facing the wrong way", across the attack: the compiled bar lies
                         // along its +Y in game, not the +X it's built along - turned back a quarter)
    maxBars  = 14
    lift     = 8.0       // above the ground (the floor props stand up to ~7 over the collision floor under them: planks 2 + 2.4, dirt 2 + 5.2)
    liftTop  = 13.0      // (round 42 - the user: the boss's attacks always on top of what the humans put down) the bosses' and
                         // creatures' marks - over any class's, their band and icon covering it where they meet
    // (round 43f - the user: black lines flickering on the rings when moving: two marks that overlap at the very same
    // height z-fight) each new mark a step higher than the one before, `layers` steps, then round again - a class's
    // highest (lift + 0.6 * 6 = 11.6) still under a boss's lowest (13)
    layerStep = 0.6
    layers    = 7
    skins    = { human = 0, zombie = 1, boss = 2, creature = 3, human_help = 0 }   // the icon in the middle (human_help: a human's)
    max      = 60        // the classes' marks alive at once (the bosses' and creatures' warnings always go up)
    colors   = { human = "90 190 255", zombie = "140 235 70", human_help = "90 190 255" }   // a class's mark when its ability has no colour of its own
    flash    = 0.8       // an instant area's mark
    // (2026-10-13 - the user: "hard to tell weather its a boss attack or a human heal or buff zone" in boss fights)
    quietInBoss = true   // while a boss is alive a player's mark is quiet: the thin band, no fill, no icon...
    quietDim    = 0.5    // (unused since 2026-10-14 - quietColor)
    quietColor  = "110 110 110" // ...(2026-10-14 - the user: "still kinda lit up") a player's damage mark this one dim grey (2026-10-20: was steel blue "60 95 120" - blue is a heal now)
    // (2026-10-14 - the user: "Some zones are really important like cleric for green healing") a zone that helps teammates
    // (side "human_help" - AoeSideHelp) keeps its colour and icon, thin; one in the boss's red / orange turns this instead
    helpColorSafe = "235 235 255"
    quietFx     = 1.0    // a player zone's ground particles: at most this long (QuietFx)
    pulse       = true   // a danger warning (a boss's / creature's / a trap's) pulses before it hits: bright, back, bright...
    pulseAt     = [0.30, 0.18, 0.08]   // ...this long before its end (each one flips it)
    pulseMin    = 0.5    // only a warning lasting at least this...
    pulseMax    = 3.5    // ...and at most this (a lasting hazard - lava, a burning floor - doesn't)
    pulseWhite  = 0.55   // its bright: this much of the way to white
    pulseGrow   = 1.06   // and this much bigger
    // (2026-10-20 - the user: "Consistent colours: red means get out, yellow means stand in or share, green means safe, blue
    // means a human heal") in a boss fight every mark on the floor is one of these four (AoeTeleColor): a boss's / creature's
    // mark red unless its colour is the yellow or green; a human's heal / buff blue; a player's other marks quietColor grey
    palRed    = "255 50 30"     // get out (= BossCfg.warnColor)
    palYellow = "255 220 40"    // stand in it / share it
    palGreen  = "60 255 60"     // a safe spot inside a danger
    palBlue   = "50 130 255"    // a human's heal or buff
    palMap    = { ["255 205 40"] = "255 220 40" }   // a boss mark's colour that isn't red: the Mimic King's Jackpot chest ring (stand by it)
    palKeep   = { ["130 40 200"] = true }           // a boss mark kept as it is: the Dark Standard's ward (the boss's, not a hit)
}
foreach (m in [DungeonCartoon.AoeCfg.ring, DungeonCartoon.AoeCfg.wide, DungeonCartoon.AoeCfg.bar, DungeonCartoon.AoeCfg.ringBoss, DungeonCartoon.AoeCfg.wideBoss])
    PrecacheModel(m)
DC_Keep("AoeLive", [])
DC_EveryRound(function() { DungeonCartoon.AoeLive = [] })

// (round 45 - the user: "when reloading a round used abilities are still on a cooldown they should be refreshed") the
// class abilities whose cooldowns are kept by userid (so a model rebuild can't reset them) start every round ready
DungeonCartoon.RoundCooldownTables <- ["MummyAt", "FlightReadyAt", "DruidBloomAt", "PaladinAt", "TeleReadyAt", "WraithAt"]
DC_EveryRound(function() {
    foreach (k in DungeonCartoon.RoundCooldownTables)
        if ((k in DungeonCartoon) && typeof DungeonCartoon[k] == "table")
            DungeonCartoon[k].clear()
})
function DungeonCartoon::RoundNow()
{
    return ("RoundSerial" in DungeonCartoon) ? DungeonCartoon.RoundSerial : 0
}
DungeonCartoon.AoeLayerN <- 0

// (2026-10-13) a boss alive right now (its marks the loud ones - a player's quiet: AoeRing)
function DungeonCartoon::BossFightOn()
{
    if (!("Bosses" in DungeonCartoon))
        return false
    foreach (idx, s in DungeonCartoon.Bosses)
        if (!("dead" in s) || !s.dead)
            return true
    return false
}

// (2026-10-14) the side of a zone that helps teammates (a heal, a shield, a buff): "human_help" - in a boss fight it keeps
// its colour and icon (AoeRing); a zombie's stays "zombie"
function DungeonCartoon::AoeSideHelp(h)
{
    local s = DungeonCartoon.AoeSide(h)
    return (s == "human") ? "human_help" : s
}

// (2026-10-14) a colour in the bosses' red / orange (their warnings' - only theirs in a boss fight)
function DungeonCartoon::AoeIsDanger(color)
{
    local c = DungeonCartoon.AoeRgb(color)
    return c[0] >= 170 && c[1] <= c[0] * 0.72 && c[2] <= c[0] * 0.5
}

// (2026-10-20 - the user: "Consistent colours: red means get out, yellow means stand in or share, green means safe, blue means
// a human heal") a boss's / creature's mark's colour in a boss fight: the key's yellow or green as it is (a soak, a safe
// spot), palMap's own, palKeep's kept (and the bright warnings' edge) - anything else is a hit coming: red
function DungeonCartoon::AoeTeleColor(color)
{
    local c = DungeonCartoon.AoeCfg
    if (!("palRed" in c) || color == c.palRed || color == c.palYellow || color == c.palGreen)
        return color
    if (color in c.palMap)
        return c.palMap[color]
    if ((color in c.palKeep) || (("BossCfg" in DungeonCartoon) && ("warnEdge" in DungeonCartoon.BossCfg) && color == DungeonCartoon.BossCfg.warnEdge))
        return color
    return c.palRed
}

// (2026-10-14 - the user: "Zones are still kinda lit up for cleric and other humans") a player zone's ground particle in a
// boss fight: at most quietFx - [stop, kill] for FxTimed
function DungeonCartoon::QuietFx(stop, kill)
{
    local c = DungeonCartoon.AoeCfg
    if (!(("quietInBoss" in c) && c.quietInBoss) || !DungeonCartoon.BossFightOn())
        return [stop, kill]
    local q = ("quietFx" in c) ? c.quietFx : 1.0
    return [(stop < q - 0.2) ? stop : q - 0.2, (kill < q) ? kill : q]
}

// (2026-10-13) "r g b" -> [r, g, b] (kept - a handful of colours)
DC_Keep("AoeRgbSeen", {})
function DungeonCartoon::AoeRgb(color)
{
    if (color in DungeonCartoon.AoeRgbSeen)
        return DungeonCartoon.AoeRgbSeen[color]
    local out = [255, 255, 255]
    try
    {
        local parts = split(color, " ")
        for (local i = 0; i < 3 && i < parts.len(); i++)
            out[i] = parts[i].tointeger()
    }
    catch (e) {}
    DungeonCartoon.AoeRgbSeen[color] <- out
    return out
}

// (2026-10-13) a player's mark in a boss fight: its colour at quietDim (the strings kept - a handful of colours)
DC_Keep("AoeDimSeen", {})
function DungeonCartoon::AoeDim(color)
{
    if (color in DungeonCartoon.AoeDimSeen)
        return DungeonCartoon.AoeDimSeen[color]
    local k = DungeonCartoon.AoeCfg.quietDim
    local c = DungeonCartoon.AoeRgb(color)
    local out = (c[0] * k).tointeger() + " " + (c[1] * k).tointeger() + " " + (c[2] * k).tointeger()
    DungeonCartoon.AoeDimSeen[color] <- out
    return out
}

// (2026-10-13) a danger warning's pulse before it hits: at each pulseAt before its end it flips - bright (pulseWhite of the
// way to white, pulseGrow bigger) / back. Its colour set as a number (m_clrRender), no string - nothing pooled.
function DungeonCartoon::AoePulse(e, life, color, scale)
{
    local c = DungeonCartoon.AoeCfg
    if (!c.pulse || e == null || life < c.pulseMin || life > c.pulseMax)
        return
    local rgb = DungeonCartoon.AoeRgb(color)
    local w = c.pulseWhite
    local hi = DungeonCartoon.AoePack((rgb[0] + (255 - rgb[0]) * w).tointeger(), (rgb[1] + (255 - rgb[1]) * w).tointeger(),
                                      (rgb[2] + (255 - rgb[2]) * w).tointeger())
    local lo = DungeonCartoon.AoePack(rgb[0], rgb[1], rgb[2])
    foreach (i, before in c.pulseAt)
        DungeonCartoon.AoePulseAt(e, life - before, (i % 2 == 0) ? hi : lo, (i % 2 == 0) ? scale * c.pulseGrow : scale)
}

// (one flip - its own call, so each queued one keeps its own values)
function DungeonCartoon::AoePulseAt(e, at, clr, scale)
{
    DungeonCartoon.Later(at, function() {
        if (e.IsValid())
        {
            NetProps.SetPropInt(e, "m_clrRender", clr)
            e.SetModelScale(scale, 0.05)
        }
    })
}

// a colour as the engine keeps it (m_clrRender: r, g, b, alpha 255)
function DungeonCartoon::AoePack(r, g, b)
{
    return (r & 255) | ((g & 255) << 8) | ((b & 255) << 16) | (255 << 24)
}

// the next mark's height over its base (lift / liftTop): a step above the last one (round 43f - no two at one height)
function DungeonCartoon::AoeNextLayer()
{
    local c = DungeonCartoon.AoeCfg
    DungeonCartoon.AoeLayerN = (DungeonCartoon.AoeLayerN + 1) % c.layers
    return DungeonCartoon.AoeLayerN * c.layerStep
}

// (round 42 - the user: "We dont really care about zombies AOE when it is regarding buffs only if it does damage to
// humans") a zombie's area gets a mark only when it hurts humans: true for a human's (every one), false for a zombie's
// buff / push / slow - War Cry, Howl, the Mummy's tomb burst, Soul Chains
function DungeonCartoon::AoeWanted(h)
{
    return DungeonCartoon.AoeSide(h) == "human"
}

// the side a player's marks show
function DungeonCartoon::AoeSide(h)
{
    return (h != null && h.IsValid() && h.GetTeam() == DC_ZOMBIE_TEAM) ? "zombie" : "human"
}

function DungeonCartoon::AoeColor(side, color = null)
{
    if (color != null)
        return color
    local c = DungeonCartoon.AoeCfg.colors
    return (side in c) ? c[side] : "255 50 30"
}

// A ring on the ground. center: the ground under it; color "r g b"; life: seconds (it removes itself; 0 = kept);
// side: "human" / "zombie" / "boss" / "creature" - its icon (null: none); fill: the faint inside; wide: null = by size.
function DungeonCartoon::AoeRing(center, radius, color, life, side = "boss", fill = true, wide = null)
{
    local c = DungeonCartoon.AoeCfg
    if (!c.enabled || radius <= 0.0)
        return null
    local player = side == "human" || side == "zombie" || side == "human_help"
    if (player)
    {
        local live = []
        foreach (e in DungeonCartoon.AoeLive)
            if (e.IsValid())
                live.append(e)
        DungeonCartoon.AoeLive = live
        if (live.len() >= c.max)
            return null
    }
    // (2026-10-13 - the user: in a boss fight "hard to tell" a boss attack from a heal or buff) a player's mark quiet then:
    // the thin band, no fill, no icon, its colour at quietDim - the boss's warnings the loud ones on the floor
    local fight = (!player || c.quietInBoss) && DungeonCartoon.BossFightOn()
    local quiet = player && fight
    local helps = side == "human_help"
    local calm = false
    if (quiet)
    {
        wide = true
        fill = false
        if (helps)
            color = ("palBlue" in c) ? c.palBlue : "50 130 255"   // (2026-10-20: a heal / shield / buff - the key's BLUE, whatever its own colour)
        else
            color = ("quietColor" in c) ? c.quietColor : DungeonCartoon.AoeDim(DungeonCartoon.AoeColor(side, color))   // (2026-10-14: one dim grey)
    }
    else if (fight && !player)
    {
        // (2026-10-20 - the user: "Consistent colours") a boss's / creature's mark in a boss fight: red, yellow or green
        // (AoeTeleColor); a yellow or green one calm - no teeth, no boss icon - so it doesn't read as a hit coming
        color = DungeonCartoon.AoeTeleColor(DungeonCartoon.AoeColor(side, color))
        calm = color == c.palYellow || color == c.palGreen
    }
    if (wide == null)
        wide = radius >= c.wideFrom
    // (2026-12-21 - the user's screenshot: the Clockwork's 820 rings) the model scales evenly, so a huge ring's spikes and
    // icon stand as tall walls: past bigFrom a ring is the flat band (and its fill) only
    local big = radius > (("bigFrom" in c) ? c.bigFrom : 450.0)
    local icon = !big && !calm && (!quiet || helps) && side != null && (side in c.skins)
    local model = player ? (wide ? c.wide : c.ring) : (wide ? c.wideBoss : c.ringBoss)   // (a boss's / creature's: its own)
    local dz = DungeonCartoon.AoeNextLayer()
    local e = SpawnEntityFromTable("prop_dynamic", { origin = center + Vector(0, 0, (player ? c.lift : c.liftTop) + dz), model = model, solid = 0,
        rendercolor = DungeonCartoon.AoeColor(side, color), disableshadows = 1, DisableBoneFollowers = 1, skin = icon ? c.skins[side] : 0 })
    if (e == null)
        return null
    e.ValidateScriptScope()
    e.GetScriptScope().aoeDz <- dz   // (its own height step - kept when it moves)
    e.SetModelScale(radius / c.size, 0.0)
    NetProps.SetPropInt(e, "m_nBody", (icon ? 0 : 1) + (fill ? 0 : 2) + ((player || (fill && !calm && !big)) ? 0 : 4))   // (bodygroups: icon, fill; a boss's spikes go with its fill - none on a calm one)
    if (life > 0.0)
        EntFireByHandle(e, "Kill", "", life, null, null)
    if (player)
        DungeonCartoon.AoeLive.append(e)
    else
        DungeonCartoon.AoePulse(e, life, DungeonCartoon.AoeColor(side, color), radius / c.size)   // (2026-10-13: a warning pulses before it hits)
    return e
}

// moved / resized (a mark that follows someone, a wave that grows)
function DungeonCartoon::AoeRingSet(e, center, radius = null)
{
    if (e == null || !e.IsValid())
        return
    local c = DungeonCartoon.AoeCfg
    local sc = e.GetScriptScope()
    local dz = (sc != null && ("aoeDz" in sc)) ? sc.aoeDz : 0.0
    e.SetAbsOrigin(center + Vector(0, 0, ((DungeonCartoon.AoeLive.find(e) != null) ? c.lift : c.liftTop) + dz))   // (a class's low, a boss's on top)
    if (radius != null)
        e.SetModelScale(((radius > 1.0) ? radius : 1.0) / DungeonCartoon.AoeCfg.size, 0.0)
}

// A line on the ground from start along dir (flat), length long: bars end to end (spread out past maxBars). Returns them.
function DungeonCartoon::AoeBar(start, dir, length, color, life, maxN = null)
{
    local c = DungeonCartoon.AoeCfg
    local out = []
    local d = Vector(dir.x, dir.y, 0)
    local L = d.Length()
    if (!c.enabled || L < 0.01 || length <= 0.0)
        return out
    d = d * (1.0 / L)
    local yaw = atan2(d.y, d.x) * 57.29578
    local n = ceil(length / c.barLen).tointeger()
    local cap = (maxN != null) ? maxN : c.maxBars   // (2026-12-21: Earthshatter's wall-to-wall cracks ask for more)
    if (n > cap)
        n = cap
    local scale = (length < c.barLen) ? length / c.barLen : 1.0
    local step = (n > 1) ? (length - c.barLen) / (n - 1) : 0.0
    local dz = DungeonCartoon.AoeNextLayer()   // (a line's own height - one crossing it doesn't flicker)
    for (local i = 0; i < n; i++)
    {
        local e = SpawnEntityFromTable("prop_dynamic", { origin = start + d * (i * step) + Vector(0, 0, c.liftTop + dz), model = c.bar, solid = 0,
            rendercolor = color, disableshadows = 1, DisableBoneFollowers = 1 })
        if (e == null)
            continue
        e.SetLocalAngles(QAngle(0, yaw + c.barTurn, 0))
        if (scale < 1.0)
            e.SetModelScale(scale, 0.0)
        NetProps.SetPropInt(e, "m_nBody", 1)   // (no icon)
        if (life > 0.0)
            EntFireByHandle(e, "Kill", "", life, null, null)
        DungeonCartoon.AoePulse(e, life, color, scale)   // (2026-10-13: a warning pulses before it hits)
        out.append(e)
    }
    return out
}

// A class's area, for a moment (or `life`): its ability's colour if it has one, else its side's.
function DungeonCartoon::AoeFlash(h, pos, radius, cfg = null, life = null)
{
    // (2026-10-14) an ability that helps teammates (its cfg's helpful) - its mark keeps colour and icon in a boss fight
    local side = (cfg != null && ("helpful" in cfg) && cfg.helpful) ? DungeonCartoon.AoeSideHelp(h) : DungeonCartoon.AoeSide(h)
    local color = (cfg != null && ("color" in cfg) && typeof cfg.color == "string") ? cfg.color : null
    return DungeonCartoon.AoeRing(pos, radius, DungeonCartoon.AoeColor(side, color), (life != null) ? life : DungeonCartoon.AoeCfg.flash, side)
}

// -----------------------------------------------------------------------
// Generic one-shot particle at a fixed world position (not tied to any
// entity) - same spawn/Start/kill sequence as SpawnHitEffect, just without
// a target to center on. Used for heal_mage's cast pulse.
// -----------------------------------------------------------------------
function DungeonCartoon::SpawnAreaEffect(pos, particle, duration)
{
    local hFx = SpawnEntityFromTable("info_particle_system", {
        origin       = pos
        effect_name  = particle
        start_active = false
    })

    if (hFx == null)
        return

    hFx.ValidateScriptScope()
    hFx.AcceptInput("Start", null, null, null)
    NetProps.SetPropBool(hFx, "m_bForcePurgeFixedupStrings", true)
    EntFireByHandle(hFx, "Kill", "", duration, null, null)
    return hFx   // (round 47: Fx counts it - CosmeticCfg)
}

// -----------------------------------------------------------------------
// Heal mage's ability: heals every living teammate within healRadius of the
// caster - including the caster themselves now (dropped the "others only"
// exclusion; with no other human nearby to test on, that made the ability
// look completely broken even when it wasn't) - by healAmount, instantly,
// via SetHealth(). Went back to this from a negative-TakeDamage() attempt:
// "negative damage heals" is specifically trigger_hurt's own documented
// behavior, not a general property of TakeDamage() itself, so a direct
// script call probably wasn't actually healing anyone - SetHealth() is a
// plainly proven method throughout this vscripts tree (monkeymaster1.nut,
// mpet.nut, etc) and isn't relying on that assumption. Clamped to each
// target's own maxHealth if their role sets one (looked up via
// DungeonCartoon.Players), falling back to the CS:S default of 100 for
// anyone untracked. healEffectParticle is intentionally optional - omit it
// entirely (not null) until a real area-heal particle exists; the heal
// still works without one, just silently skips the visual. Precache for it
// is automatic via the top-level precache loop once it's added.
// -----------------------------------------------------------------------
function DungeonCartoon::SpawnHealPulse(hPlayer, cfg)
{
    local origin = hPlayer.GetOrigin()
    local team   = hPlayer.GetTeam()

    for (local h = null; h = Entities.FindByClassname(h, "player"); )
    {
        if (!h.IsValid() || !h.IsAlive() || h.GetTeam() != team)
            continue

        if ((h.GetOrigin() - origin).LengthSqr() > cfg.healRadius * cfg.healRadius)
            continue

        local targetMax = 100.0
        local targetIdx = h.entindex()
        if (targetIdx in DungeonCartoon.Players)
            targetMax = DungeonCartoon.MaxHealthOf(DungeonCartoon.Players[targetIdx])

        local newHealth = h.GetHealth() + cfg.healAmount
        if (newHealth > targetMax)
            newHealth = targetMax

        if (newHealth > h.GetHealth())
        {
            DungeonCartoon.StatHealBy(hPlayer, newHealth - h.GetHealth(), h)   // (the round's MVP - Stats.nut)
            DungeonCartoon.PlayRoleSound(cfg, "heal", h, null, hPlayer) // only when it actually healed them (round 47: atksnd - the healer's)
            if ("healTargetParticle" in cfg)
                DungeonCartoon.FxOn(h, cfg.healTargetParticle, 1.0)
        }

        h.SetHealth(newHealth)
    }

    if (team == DC_HUMAN_TEAM)
        foreach (d in DungeonCartoon.DummiesNear(origin, cfg.healRadius))
            DungeonCartoon.DummyHeal(d, cfg.healAmount, hPlayer)   // (round 22: the Hall's training dummies)

    if ("healEffectParticle" in cfg)
        DungeonCartoon.SpawnAreaEffect(origin, cfg.healEffectParticle, ("healEffectDuration" in cfg) ? cfg.healEffectDuration : 1.5)

    if ("healPillarParticle" in cfg)
        DungeonCartoon.FxTimed(origin, cfg.healPillarParticle, 1.0, 2.5)
}

// -----------------------------------------------------------------------
// Mage's ranged ability: acquires the nearest human within attackRange and
// fires a projectile that steers toward them each think, using the same
// projectile-as-carrier-entity approach as ze_wow_hogger_raid's
// range_caster.nut (there it's a prop_dynamic_override model; here it's a
// bare info_target, since no projectile model exists yet - see the note on
// projectileParticle in DungeonCartoon.Models).
//
// The visual is ONE info_particle_system, spawned once and started once,
// whose origin gets copied to the same position the carrier just moved to
// every think - the same "spawn once, move the entity every think" pattern
// as the AttachParticleToEntity() helper (Pasas' global_functions.nut).
// Earlier this called DispatchParticleEffect() repeatedly along the path
// instead, which fires a brand new one-shot burst instance each time (hence
// looking repeated/spammy) with no guaranteed relationship to when it
// visually reached the target. Now the exact same position value drives
// both the particle and the hit check in the same tick, so "the particle
// visually reaches the target" and "damage applies" are the same moment.
// -----------------------------------------------------------------------
// `opts` (optional - the zombie mage's Hex Bolts uses it) overrides: target,
// particle, impactParticle, damage, speed, slowMultiplier/slowDuration (slow
// on hit), ignite (false = no fire on hit), special (true = "specialHit"
// sound), side (start this far to the caster's right, so several bolts fan out).
function DungeonCartoon::SpawnHomingProjectile(hPlayer, cfg, opts = null)
{
    if (opts == null)
        opts = {}

    // It goes for what the caster AIMS at (AimCfg): an enemy player - and for a
    // human, a skeleton or a boss (Summons.nut / Bosses.nut) - or in heal
    // mode a hurt teammate. Nothing there: it flies straight where they aimed.
    local healing = ("heal" in opts) && opts.heal > 0.0
    local target = ("target" in opts) ? opts.target : DungeonCartoon.FindAimTarget(hPlayer, cfg.attackRange, healing)

    local startPos = hPlayer.EyePosition()
    if ("side" in opts)
        startPos += QAngle(0, hPlayer.EyeAngles().y - 90.0, 0).Forward() * opts.side

    local hProj = SpawnEntityFromTable("info_target", { origin = startPos })   // (round 47: unnamed - the purge flag; its think ends it)
    if (hProj == null)
        return

    // start_active must be an actual Squirrel bool (false), not an integer
    // 0 - matches Pasas' AttachParticleToEntity() exactly; SpawnEntityFromTable
    // picks the underlying KeyValue setter by the value's Squirrel type, and
    // an int here apparently doesn't set the boolean field correctly (this
    // silently produced a particle system that never actually started).
    // The visual: a particle system (fireball, felball, ...) or, for
    // projectileSprite, a glowing sprite with a trail (the heal mage's white
    // bolt) - either way `fx` is moved along with the carrier every think.
    local particleName = ("particle" in opts) ? opts.particle : (("projectileParticle" in cfg) ? cfg.projectileParticle : null)
    local hFx = null

    if (particleName == null && ("projectileSprite" in cfg))
        hFx = DungeonCartoon.SpawnGlowOrb(startPos, cfg, ("color" in opts) ? opts.color : null)
    else if (particleName != null)
        hFx = SpawnEntityFromTable("info_particle_system", {
            origin       = startPos
            effect_name  = particleName
            start_active = false
        })

    if (hFx != null && hFx.GetClassname() == "info_particle_system")
    {
        hFx.ValidateScriptScope()
        hFx.AcceptInput("Start", null, null, null)
        NetProps.SetPropBool(hFx, "m_bForcePurgeFixedupStrings", true)
        EntFireByHandle(hFx, "Kill", "", cfg.projectileLifetime + 0.5, null, null) // safety net alongside the carrier's
    }

    hProj.ValidateScriptScope()
    local scope = hProj.GetScriptScope()
    scope.owner             <- hPlayer
    scope.cfg               <- cfg
    scope.fx                <- hFx
    scope.target            <- target
    scope.speed             <- ("speed" in opts) ? opts.speed : cfg.projectileSpeed
    scope.damage            <- ("damage" in opts) ? opts.damage : cfg.attackDamage
    scope.hitRadius         <- ("radius" in opts) ? opts.radius : cfg.attackRadius   // (a melee class's thrown one: its own)
    scope.lifeLeft          <- cfg.projectileLifetime
    scope.tickInterval      <- 0.03
    scope.hitEffectParticle <- ("impactParticle" in opts) ? opts.impactParticle : (("hitEffectParticle" in cfg) ? cfg.hitEffectParticle : null)
    scope.hitEffectDuration <- ("hitEffectDuration" in cfg) ? cfg.hitEffectDuration : 0.15
    scope.ignite            <- ("ignite" in opts) ? opts.ignite : (("projectileIgnites" in cfg) ? cfg.projectileIgnites : true)
    scope.impactSprite      <- ("impactSprite" in cfg) ? cfg.impactSprite : null
    scope.slowMultiplier    <- ("slowMultiplier" in opts) ? opts.slowMultiplier : null
    scope.slowDuration      <- ("slowDuration" in opts) ? opts.slowDuration : 0.0
    scope.special           <- ("special" in opts) ? opts.special : false
    scope.heal              <- ("heal" in opts) ? opts.heal : 0.0     // > 0: a heal-mode Holy Bolt - heals its (friendly) target instead
    scope.orbColor          <- ("color" in opts) ? opts.color : (("projectileColor" in cfg) ? cfg.projectileColor : "255 255 255")
    scope.casterTeam        <- hPlayer.GetTeam()
    scope.npc               <- (target != null) && target.GetClassname() != "player" // a skeleton or a boss
    scope.dir               <- hPlayer.EyeAngles().Forward() // (no target: straight along this)
    scope.flown             <- 0.0
    scope.range             <- cfg.attackRange

    scope.Body <- function()
    {
        lifeLeft -= tickInterval

        // Fired at nothing: straight on, until something comes near its path.
        if (target == null)
        {
            local pos = self.GetOrigin()
            local ac  = DungeonCartoon.AimCfg
            local cosA = cos(ac.acquireCone * 0.01745329)
            local bs = -1.0
            foreach (c in DungeonCartoon.AimCandidates(casterTeam, owner, heal > 0.0, pos, ac.acquireRange + 100.0))
            {
                local d = c[1] - pos
                local l = d.Length()
                local pad = (c[2] != null) ? (("pad" in c[2]) ? c[2].pad : DC_SUMMON_HIT_PADDING) : 0.0
                local dot = (l > 1.0) ? (d.x * dir.x + d.y * dir.y + d.z * dir.z) / l : 1.0
                if (l > hitRadius + pad && (l > ac.acquireRange || dot < cosA))
                    continue
                if (!DungeonCartoon.ClearShot(pos, c[1]))
                    continue // (never one behind a wall)
                if (dot > bs)
                {
                    bs = dot
                    target = c[0]
                }
            }
            if (target != null)
                npc = target.GetClassname() != "player"
            else
            {
                local newPos = pos + dir * (speed * tickInterval)
                // a breakable prop in the way (Breakables.nut): it hits that
                local bp = (heal <= 0.0 && owner.IsValid()) ? DungeonCartoon.BreakHitSegment(pos, newPos, hitRadius, damage, owner) : null
                if (bp != null)
                {
                    DungeonCartoon.Fx(bp, hitEffectParticle, 0.5)
                    if (fx != null && fx.IsValid())
                        fx.Kill()
                    self.Kill()
                    return null
                }
                local f = DC_TraceLine(pos, newPos, owner.IsValid() ? owner : null)
                flown += speed * tickInterval
                if (lifeLeft <= 0 || f < 1.0 || flown > range)
                {
                    if (f < 1.0)
                        DungeonCartoon.Fx(pos + (newPos - pos) * f, hitEffectParticle, 0.5) // hit a wall
                    if (fx != null && fx.IsValid())
                        fx.Kill()
                    self.Kill()
                    return null
                }
                self.SetAbsOrigin(newPos)
                if (fx != null && fx.IsValid())
                    fx.SetAbsOrigin(newPos)
                DungeonCartoon.DebugLine(pos, newPos, 0, 255, 255, true, 0.5)
                return tickInterval
            }
        }

        // A skeleton / boss: it's in the NPC list while it's alive - aim at
        // its body (a boss is big: its middle, and hits count at its size).
        local entry = null
        local brk   = null
        if (npc && target.IsValid())
        {
            local ti = target.entindex()
            brk = DungeonCartoon.BreakRecOf(target)
            if (brk != null)
            {
                if (!DungeonCartoon.BreakAlive(brk))
                    lifeLeft = 0 // broken on the way
            }
            else if (ti in DungeonCartoon.Summons)
                entry = DungeonCartoon.Summons[ti]
            else
                lifeLeft = 0 // it died on the way
        }

        if (lifeLeft <= 0 || !target.IsValid() || (!npc && !target.IsAlive()))
        {
            if (fx != null && fx.IsValid())
                fx.Kill()
            self.Kill()
            return null
        }

        local pos       = self.GetOrigin()
        local aimAt     = (entry != null) ? DungeonCartoon.SummonHitCenter(entry) : ((brk != null) ? DungeonCartoon.BreakMid(brk) : target.GetCenter())
        local toTarget  = aimAt - pos
        local dist      = toTarget.Length()
        // (close enough - but a wall between: no hit; it flies on into the wall below and bursts there)
        if (dist <= hitRadius + 200.0 && !DungeonCartoon.ClearShot(pos, aimAt))
            dist = 999999.0

        // a breakable: it hits the moment it touches its box
        if (brk != null)
        {
            local g = DungeonCartoon.BreakGap(brk, pos)
            if (g[0] * g[0] + g[1] * g[1] <= hitRadius * hitRadius)
            {
                DungeonCartoon.DamageBreakable(brk, damage, owner, false, pos)
                DungeonCartoon.Fx(pos, hitEffectParticle, 0.5)
                if (impactSprite != null)
                    DungeonCartoon.FlashSprite(pos, impactSprite, 1.2, 0.15, orbColor)
                if (fx != null && fx.IsValid())
                    fx.Kill()
                self.Kill()
                return null
            }
        }

        if (entry != null && heal > 0.0 && dist <= hitRadius + (("pad" in entry) ? entry.pad : DC_SUMMON_HIT_PADDING))
        {
            // (heal mode: only a training dummy is ever its target - it shows the healing)
            if ("dummy" in entry)
            {
                DungeonCartoon.DummyHeal(target, heal, owner)
                DungeonCartoon.PlayRoleSound(cfg, "heal", target, null, owner)
            }
            if (fx != null && fx.IsValid())
                fx.Kill()
            self.Kill()
            return null
        }

        if (entry != null && dist <= hitRadius + (("pad" in entry) ? entry.pad : DC_SUMMON_HIT_PADDING))
        {
            DungeonCartoon.DamageSummon(target, damage, owner)
            if (special)
                DungeonCartoon.PlaySpecialHit(cfg, target, owner)
            else
            {
                DungeonCartoon.PlayRoleSound(cfg, "hit", target, null, owner)
                DungeonCartoon.OnBoltHit(owner, cfg) // Kindling / Arcane Echo
            }
            DungeonCartoon.Fx(aimAt, hitEffectParticle, 0.5)
            if (impactSprite != null)
                DungeonCartoon.FlashSprite(aimAt, impactSprite, 1.2, 0.15, orbColor)
            if (fx != null && fx.IsValid())
                fx.Kill()
            self.Kill()
            return null
        }

        if (dist <= hitRadius && heal > 0.0)
        {
            // Heal mode - only if they're still on her team (not infected mid-flight).
            if (target.GetTeam() == casterTeam && DungeonCartoon.StatHealBy(owner, DungeonCartoon.HealPlayer(target, heal), target) > 0)
            {
                DungeonCartoon.PlayRoleSound(cfg, "heal", target, null, owner)   // (round 47: atksnd - the healer's)
                if ("healBolt" in cfg && "particle" in cfg.healBolt)
                    DungeonCartoon.FxTimed(target.GetCenter(), cfg.healBolt.particle, 0.3, 1.5)
            }
            if (impactSprite != null)
                DungeonCartoon.FlashSprite(target.GetCenter(), impactSprite, 1.2, 0.15, orbColor)
            if (fx != null && fx.IsValid())
                fx.Kill()
            self.Kill()
            return null
        }

        if (dist <= hitRadius)
        {
            if (DungeonCartoon.DamageIfEnemy(target, damage, owner))
            {
                if (special)
                    DungeonCartoon.PlaySpecialHit(cfg, target, owner)
                else
                {
                    DungeonCartoon.PlayRoleSound(cfg, "hit", target, null, owner)
                    DungeonCartoon.OnBoltHit(owner, cfg) // Kindling / Arcane Echo
                }

                if (slowMultiplier != null)
                    DungeonCartoon.ApplySlow(target, slowMultiplier, slowDuration, true)
            }

            if (ignite)
                DungeonCartoon.SpawnHitEffect(target, hitEffectParticle, hitEffectDuration) // flash + sets them on fire
            else
                DungeonCartoon.Fx(target.GetCenter(), hitEffectParticle, 0.5)

            if (impactSprite != null)
                DungeonCartoon.FlashSprite(target.GetCenter(), impactSprite, 1.2, 0.15, orbColor)
            if (fx != null && fx.IsValid())
                fx.Kill()
            self.Kill()
            return null
        }

        toTarget.Norm()
        // (round 22: a bolt with cfg.homingTurn steers at most that many degrees a second - dodgeable - the Skeleton
        // Heal Mage's at the humans; the rest turn straight at their target)
        if (("homingTurn" in cfg) && heal <= 0.0)
        {
            local dot = dir.x * toTarget.x + dir.y * toTarget.y + dir.z * toTarget.z
            local a = acos((dot > 1.0) ? 1.0 : ((dot < -1.0) ? -1.0 : dot))
            local maxA = cfg.homingTurn * 0.01745329 * tickInterval
            if (a > maxA)
            {
                local f = maxA / a
                toTarget = Vector(dir.x + (toTarget.x - dir.x) * f, dir.y + (toTarget.y - dir.y) * f, dir.z + (toTarget.z - dir.z) * f)
                toTarget.Norm()
            }
            dir = toTarget
        }
        local step   = toTarget * (speed * tickInterval)
        local newPos = pos + step
        // a wall on the way: it bursts on it (it never flies through to them)
        local wf = DC_TraceLine(pos, newPos, owner.IsValid() ? owner : null)
        if (wf < 1.0)
        {
            DungeonCartoon.Fx(pos + step * wf, hitEffectParticle, 0.5)
            if (fx != null && fx.IsValid())
                fx.Kill()
            self.Kill()
            return null
        }
        self.SetAbsOrigin(newPos)

        if (fx != null && fx.IsValid())
            fx.SetAbsOrigin(newPos)

        DungeonCartoon.DebugLine(pos, newPos, 0, 255, 255, true, 0.5)

        return tickInterval
    }

    scope.Think <- DungeonCartoon.ProjectileThink   // (round 29: a named think, so a SCRIPT PERF WARNING says which - it runs Body)
    AddThinkToEnt(hProj, "Think")
    EntFireByHandle(hProj, "Kill", "", cfg.projectileLifetime + 0.5, null, null) // hard cap in case Think stops
}

// A glowing orb (env_sprite, cfg.projectileSprite) with a fading trail
// (env_spritetrail, cfg.projectileTrail) behind it - the trail is parented to
// the orb, so moving the orb draws it. Colour/size from projectileColor /
// projectileSpriteScale. Returns the orb.
function DungeonCartoon::SpawnGlowOrb(pos, cfg, colorOverride = null)
{
    local color = (colorOverride != null) ? colorOverride : (("projectileColor" in cfg) ? cfg.projectileColor : "255 255 255")

    local hOrb = SpawnEntityFromTable("env_sprite", {
        origin      = pos
        model       = cfg.projectileSprite
        rendermode  = 5 // additive - a glow
        rendercolor = color
        renderamt   = 255
        scale       = ("projectileSpriteScale" in cfg) ? cfg.projectileSpriteScale : 0.4
        spawnflags  = 1 // start on
    })

    if (hOrb == null)
        return null

    if (("projectileTrail" in cfg) && !DungeonCartoon.EdictsHigh)   // (round 45: no trail near the edict limit)
    {
        local hTrail = SpawnEntityFromTable("env_spritetrail", {
            origin      = pos
            spritename  = cfg.projectileTrail
            lifetime    = 0.25
            startwidth  = 12.0
            endwidth    = 1.0
            rendermode  = 5
            rendercolor = color
            renderamt   = 200
        })

        if (hTrail != null)
            hTrail.AcceptInput("SetParent", "!activator", hOrb, null)
    }

    return hOrb
}

// A brief bright sprite at `pos` (an impact flash).
function DungeonCartoon::FlashSprite(pos, sprite, scale, duration, color = "255 255 255")
{
    local h = SpawnEntityFromTable("env_sprite", {
        origin      = pos
        model       = sprite
        rendermode  = 5
        rendercolor = color
        renderamt   = 255
        scale       = scale
        spawnflags  = 1
    })

    if (h != null)
        EntFireByHandle(h, "Kill", "", duration, null, null)
}

// -----------------------------------------------------------------------
// Crossbow/bow roles (rogue, ranger): fires a real prop_dynamic_override
// (cfg.projectileModel - the arrow) in a straight line along wherever the
// player is currently aiming, no homing/tracking. SetForwardVector (a real
// method, confirmed via hob_cv/dagger.nut's identical
// holder.EyeAngles().Forward()*-1 usage) orients it once at spawn since the
// direction never changes afterward. Only stops (and only damages) on an
// actual enemy hit - passes through the attacker's own team without
// stopping, so it doesn't feel buggy when it grazes a teammate.
// -----------------------------------------------------------------------
// dirOverride / damageOverride: used by the rogue's Arrow Fan (several
// arrows in a spread, at their own damage).
function DungeonCartoon::SpawnLinearProjectile(hPlayer, cfg, dirOverride = null, damageOverride = null, bonusMsg = null)
{
    local startPos = hPlayer.EyePosition()
    local dir       = (dirOverride != null) ? dirOverride : DungeonCartoon.GetAimDirection(hPlayer) // lands on the crosshair even with the third-person camera offset

    if (dir.LengthSqr() > 0.01)
        dir.Norm()
    else
        dir = Vector(1, 0, 0)

    // (round 47: ProjectileCfg - at most max in the air: the oldest one makes room)
    local live = []
    foreach (e in DungeonCartoon.ProjectileLive)
        if (e != null && e.IsValid())
            live.append(e)
    while (live.len() >= DungeonCartoon.ProjectileCfg.max)
    {
        local old = live.remove(0)
        old.Kill()
    }
    DungeonCartoon.ProjectileLive = live

    local hProj = SpawnEntityFromTable("prop_dynamic_override", {
        origin                = startPos
        model                 = cfg.projectileModel
        solid                 = 0
        disableshadows        = 1
        disablereceiveshadows = 1
    })

    if (hProj == null)
        return
    DungeonCartoon.ProjectileLive.append(hProj)

    hProj.SetForwardVector(dir)
    if (("projectileLooks" in cfg) && cfg.projectileLooks)
        hProj.AcceptInput("Skin", DungeonCartoon.HeroSkinOf(hPlayer, cfg).tostring(), null, null) // (the thrower's look - her spear)

    hProj.ValidateScriptScope()
    local scope = hProj.GetScriptScope()
    scope.owner        <- hPlayer
    scope.cfg          <- cfg
    scope.enemyTeam    <- DungeonCartoon.GetEnemyTeam(hPlayer.GetTeam())
    scope.dir          <- dir
    scope.speed        <- cfg.projectileSpeed
    scope.damage       <- (damageOverride != null) ? damageOverride : cfg.attackDamage
    scope.impactFx     <- ("impactParticle" in cfg) ? cfg.impactParticle : null
    scope.bonusMsg     <- bonusMsg // Steady Aim
    scope.startPos     <- Vector(startPos.x, startPos.y, startPos.z) // for Eagle Eye's distance
    scope.hitRadius    <- cfg.attackRadius
    scope.lifeLeft     <- cfg.projectileLifetime
    scope.tickInterval <- 0.03
    scope.touchers     <- {}
    scope.hitsSummons  <- (DungeonCartoon.GetEnemyTeam(hPlayer.GetTeam()) == DC_ZOMBIE_TEAM) // humans' arrows can hit necromancer skeletons - see Summons.nut

    scope.Body <- function()
    {
        lifeLeft -= tickInterval

        if (lifeLeft <= 0)
        {
            self.Kill()
            return null
        }

        local pos    = self.GetOrigin()
        local newPos = pos + dir * (speed * tickInterval)
        // a wall: it flies only as far as the wall this tick, then stops there (below)
        local wallF  = DC_TraceLine(pos, newPos, owner.IsValid() ? owner : null)
        if (wallF < 1.0)
            newPos = pos + (newPos - pos) * wallF
        self.SetAbsOrigin(newPos)

        DungeonCartoon.DebugLine(pos, newPos, 255, 255, 0, true, 0.5)

        // Sweep the whole path travelled this tick, not just where the arrow
        // ended up: it moves tens of units a tick (1500/s * 0.03s = 45), which
        // is more than a player is wide, so testing only the end point let it
        // skip clean through. The test is against the player's whole standing
        // height too - a player's origin is at their FEET, so a radius around
        // the arrow measured to the origin (what FindByClassnameWithin does)
        // only ever hit when the arrow was down at foot level.
        local segLen = (newPos - pos).Length()
        local steps  = ceil(segLen / 16.0)
        if (steps < 1)
            steps = 1

        if (enemyTeam != null)
        {
            local mid = Vector((pos.x + newPos.x) * 0.5, (pos.y + newPos.y) * 0.5, (pos.z + newPos.z) * 0.5)

            for (local h; h = Entities.FindByClassnameWithin(h, "player", mid, segLen * 0.5 + hitRadius + DC_PLAYER_HEIGHT + 16.0); )
            {
                if (h == owner || h in touchers || !h.IsAlive() || h.GetTeam() != enemyTeam)
                    continue

                local o = h.GetOrigin()

                for (local i = 1; i <= steps; i++)
                {
                    local t  = i.tofloat() / steps
                    local px = pos.x + (newPos.x - pos.x) * t
                    local py = pos.y + (newPos.y - pos.y) * t
                    local pz = pos.z + (newPos.z - pos.z) * t

                    local dx = px - o.x
                    local dy = py - o.y
                    if (dx * dx + dy * dy > hitRadius * hitRadius)
                        continue
                    if (pz < o.z - 8.0 || pz > o.z + DC_PLAYER_HEIGHT + 8.0)
                        continue

                    touchers[h] <- true

                    // Eagle Eye: a long shot hits harder.
                    local hitAt = Vector(px, py, pz)
                    local range = DungeonCartoon.ArrowRangeBonus(owner, cfg, (hitAt - startPos).Length())

                    if (DungeonCartoon.DamageIfEnemy(h, damage * range, owner))
                    {
                        DungeonCartoon.PlayRoleSound(cfg, "hit", h, null, owner)
                        if (bonusMsg != null)
                            DungeonCartoon.CenterMsg(owner, bonusMsg)
                        else if (range > 1.0)
                            DungeonCartoon.CenterMsg(owner, "Long shot!")

                        if (bonusMsg != null || range > 1.0)
                            DungeonCartoon.ShowPassive(owner, cfg, h) // Steady Aim / Eagle Eye
                    }
                    DungeonCartoon.Fx(Vector(px, py, pz), impactFx, 0.5)
                    self.Kill()
                    return null
                }
            }
        }

        if (hitsSummons && DungeonCartoon.SummonsNear((pos + newPos) * 0.5, segLen * 0.5 + hitRadius + DC_SUMMON_HIT_PADDING + 80.0))   // (round 46: none near - nothing to test)
        {
            for (local i = 1; i <= steps; i++)
            {
                local t = i.tofloat() / steps
                local p = Vector(pos.x + (newPos.x - pos.x) * t, pos.y + (newPos.y - pos.y) * t, pos.z + (newPos.z - pos.z) * t)

                if (DungeonCartoon.DamageSummonAt(p, hitRadius, damage, owner))
                {
                    DungeonCartoon.PlayRoleSound(cfg, "hit", null, p, owner)
                    DungeonCartoon.Fx(p, impactFx, 0.5)
                    self.Kill()
                    return null
                }
            }
        }

        // breakable props (Breakables.nut) - both teams' arrows stop on them
        if (DungeonCartoon.Breakables.len() > 0 && owner.IsValid())
        {
            local bp = DungeonCartoon.BreakHitSegment(pos, newPos, hitRadius, damage, owner)
            if (bp != null)
            {
                DungeonCartoon.PlayRoleSound(cfg, "hit", null, bp, owner)
                DungeonCartoon.Fx(bp, impactFx, 0.5)
                self.Kill()
                return null
            }
        }

        if (wallF < 1.0)
        {
            DungeonCartoon.Fx(newPos, impactFx, 0.5) // stuck in the wall
            self.Kill()
            return null
        }

        return tickInterval
    }

    scope.Think <- DungeonCartoon.ArrowThink   // (round 29: a named think, so a SCRIPT PERF WARNING says which - it runs Body)
    AddThinkToEnt(hProj, "Think")
    EntFireByHandle(hProj, "Kill", "", cfg.projectileLifetime + 0.5, null, null) // hard cap in case Think stops
}

// -----------------------------------------------------------------------
// Rogue_hooded's secondary ability (right-click - see human_rogue_hooded's
// secondaryTrigger in HumanCharacters.nut): drops a stationary prop at the
// caster's feet that periodically (every 0.5s, not every think -
// slowDuration is meant to comfortably outlast that gap) re-applies
// ApplySlow() to any enemy standing within smokeBombRadius, for
// smokeBombLifetime seconds total.
// -----------------------------------------------------------------------
function DungeonCartoon::SpawnSmokeBomb(hPlayer, cfg)
{
    local hBomb = SpawnEntityFromTable("prop_dynamic_override", {
        origin                = hPlayer.GetOrigin()
        model                 = cfg.smokeBombModel
        solid                 = 0
        disableshadows        = 1
        disablereceiveshadows = 1
    })

    if (hBomb == null)
        return

    hBomb.ValidateScriptScope()
    local scope = hBomb.GetScriptScope()
    scope.enemyTeam      <- DungeonCartoon.GetEnemyTeam(hPlayer.GetTeam())
    scope.radius         <- cfg.smokeBombRadius
    scope.slowMultiplier <- cfg.smokeBombSlowMultiplier
    scope.slowDuration   <- cfg.smokeBombSlowDuration
    scope.lifeLeft       <- cfg.smokeBombLifetime
    scope.tickInterval   <- 0.5
    scope.cloud          <- ("smokeBombParticle" in cfg) ? cfg.smokeBombParticle : null
    scope.cloudEvery     <- ("smokeBombParticleEvery" in cfg) ? cfg.smokeBombParticleEvery : 0.0
    scope.cloudTimer     <- scope.cloudEvery
    scope.bombCfg        <- cfg
    scope.bombBy         <- hPlayer   // (round 47: atksnd - its hiss is the rogue's)

    scope.Body <- function()
    {
        lifeLeft -= tickInterval

        if (lifeLeft <= 0)
        {
            self.Kill()
            return null
        }

        // Keep the cloud going - but not in the last couple of seconds, so
        // it thins out as the bomb runs out instead of outliving it.
        if (cloud != null && cloudEvery > 0.0)
        {
            cloudTimer -= tickInterval
            if (cloudTimer <= 0.0 && lifeLeft > 2.0)
            {
                cloudTimer = cloudEvery
                DungeonCartoon.SpawnAreaEffect(self.GetOrigin() + Vector(0, 0, 8), cloud, 5.0)
                DungeonCartoon.PlayRoleSound(bombCfg, "smoke", null, self.GetOrigin() + Vector(0, 0, 16), bombBy) // (it keeps hissing)
            }
        }

        if (enemyTeam != null)
        {
            local pos = self.GetOrigin()
            for (local h; h = Entities.FindByClassnameWithin(h, "player", pos, radius); )
            {
                if (!h.IsValid() || !h.IsAlive() || h.GetTeam() != enemyTeam)
                    continue

                DungeonCartoon.ApplySlow(h, slowMultiplier, slowDuration, true)
            }
        }

        return tickInterval
    }

    scope.Think <- DungeonCartoon.SmokeBombThink   // (round 29: a named think, so a SCRIPT PERF WARNING says which - it runs Body)
    AddThinkToEnt(hBomb, "Think")
    EntFireByHandle(hBomb, "Kill", "", cfg.smokeBombLifetime + 0.5, null, null) // hard cap in case Think stops

    // The visuals, all optional: a burst when it goes off, then the cloud.
    // With smokeBombParticleEvery the cloud is a one-off effect set off again
    // on that interval (from the Think above); without it, one instance plays
    // for the bomb's full lifetime.
    local pos = hBomb.GetOrigin() + Vector(0, 0, 8)

    if ("smokeBombBurstParticle" in cfg)
        DungeonCartoon.SpawnAreaEffect(pos, cfg.smokeBombBurstParticle, 3.0)

    // It goes off with a blast: zombies close by are thrown back from it.
    if ("smokeBombPush" in cfg && DungeonCartoon.PushCfg.enabled)
    {
        foreach (e in DungeonCartoon.EnemiesNear(hPlayer, pos + Vector(0, 0, 36), cfg.smokeBombRadius, 60.0))
            DungeonCartoon.ApplyKnockback(hPlayer, e, cfg.smokeBombPush, pos)
    }

    if ("smokeBombParticle" in cfg)
        DungeonCartoon.SpawnAreaEffect(pos, cfg.smokeBombParticle, (scope.cloudEvery > 0.0) ? 5.0 : cfg.smokeBombLifetime)
}

// -----------------------------------------------------------------------
// Per-player think: cancel out the pitch/roll the prop inherits from being
// parented to the player, update animation from movement input, handle the
// crouch height offset, and check for a right-click attack. Position/yaw
// tracking is handled by native parenting (see SetupPlayer); only pitch/
// roll need correcting here.
// -----------------------------------------------------------------------
function DungeonCartoon::UpdateAnimation(data)
{
    local hPlayer = data.player
    local hProp   = data.prop

    // (round 47: PlayerThink - the only caller - checked the player this tick: not asked again)
    local checked_ = ("lastEyeTick" in data) && data.lastEyeTick == DungeonCartoon.ThinkTick
    if (hPlayer == null || (!checked_ && !hPlayer.IsValid()) || hProp == null || !hProp.IsValid())
        return

    // Parenting (even with SetParentAttachment cleared) still carries the
    // player's full view pitch/roll into the prop's world rotation, so it
    // tips forward/back as the player looks up/down. SetAngles on a
    // parented entity sets LOCAL angles, which the engine adds on top of
    // the parent's own angles - so setting local pitch/roll to the negative
    // of the player's eye pitch/roll cancels it back out to 0, while
    // leaving local yaw at 0 so the inherited (correct) body yaw is
    // untouched.
    local pc     = DungeonCartoon.PropCfg
    local cancel = (pc.cancelPitch == null) ? (data.parentEnt == hPlayer) : pc.cancelPitch
    local eye    = (("lastEyeTick" in data) && data.lastEyeTick == DungeonCartoon.ThinkTick) ? data.lastEye : hPlayer.EyeAngles()   // (round 47: PlayerThink's, this tick)

    local localYaw = 0.0
    if (pc.yawToEye && data.parentEnt != null && data.parentEnt.IsValid())
    {
        localYaw = eye.y - data.parentEnt.GetAngles().y
        while (localYaw > 180.0)
            localYaw -= 360.0
        while (localYaw < -180.0)
            localYaw += 360.0
    }

    local pitch0 = ("propPitch" in data.cfg) ? data.cfg.propPitch : 0.0   // (round 42: stood up - cfg.propPitch)
    local ax = (cancel ? -eye.x : 0) + pitch0, az = cancel ? -eye.z : 0
    // (round 47) the Spider on a wall: its model grips the wall, not the camera (movement.nut ClimbPropAngles)
    if (data.moveActive && ("ClimbPropAngles" in DungeonCartoon))
    {
        local ca = DungeonCartoon.ClimbPropAngles(data)
        if (ca != null)
        {
            ax = ca[0]
            localYaw = ca[1]
            az = ca[2]
        }
    }
    // (round 46 - the user's perf warnings: set only when it's turned - every set is an engine call and a network change,
    // 64 props every tick)
    if (!("propAng" in data) || data.propAng.prop != hProp || fabs(data.propAng.x - ax) > 0.5 || fabs(data.propAng.y - localYaw) > 0.5
        || fabs(data.propAng.z - az) > 0.5)
    {
        data.propAng <- { prop = hProp, x = ax, y = localYaw, z = az }
        hProp.SetLocalAngles(QAngle(ax, localYaw, az))
    }

    // The prop's own hitbox is cosmetic only - the real (hidden) player is
    // what actually takes the shot - but while ducking, the player's
    // collision hull shrinks and drops below where a standing-height model
    // visually reads, so it lowers here too. No dedicated crouch animation
    // exists on these models (checked the QC - no crouch/duck sequence), so
    // this is a straight local position offset instead, same technique (and
    // the same -40 value) as manager.nut uses elsewhere in this vscripts
    // tree "against getting stuck while crouching".
    local sn_     = ("sAt" in data) && data.sAt == DungeonCartoon.Snap.at && data.sAlive   // (round 49: this frame's snapshot)
    local flags_  = sn_ ? data.sFlags : hPlayer.GetFlags()   // (round 47: once a tick - FL_ONGROUND below too)
    local ducking = (flags_ & FL_DUCKING) != 0
    if (ducking != data.ducking)
    {
        data.ducking = ducking
        DungeonCartoon.ApplyLocalOffset(data)
    }

    local buttons       = sn_ ? data.sBtn : NetProps.GetPropInt(hPlayer, "m_nButtons")
    local buttonsPressed = (data.lastButtons ^ buttons) & buttons
    data.lastButtons     = buttons

    // (round 47 - the user: "sometimes the spider just gets stuck on the wall") the climb's code runs only with its powers:
    // a boss rising (zombie powers sealed), a cutscene or the class menu mid-climb left it on MOVETYPE_FLY, hanging there.
    // Then it lets go - walking (gravity) again.
    if (!("eidx" in data))
        data.eidx <- hPlayer.entindex()   // (round 47: a record's player never changes - asked once)
    if (data.moveActive && ("Climbing" in DungeonCartoon) && (data.eidx in DungeonCartoon.Climbing)
        && (DungeonCartoon.ClassMenuIsOpen(data) || DungeonCartoon.CutsceneOn || !DungeonCartoon.PowersOn(data)))
        DungeonCartoon.SpiderClimbEnd(data, Vector(0, 0, 0))

    // The class booth's menu is open (Classes.nut): the buttons drive it, nothing else.
    if (DungeonCartoon.ClassMenuIsOpen(data))
    {
        DungeonCartoon.ClassMenuThink(data, buttons, buttonsPressed)
        // (round 47 - the user's console: "Accessed null instance" here) closing it with a class picked switches the class
        // right then - a new record and prop, this one's killed: the rest is the new record's, next think
        if (!hProp.IsValid() || !hPlayer.IsValid() || DungeonCartoon.RecordOf(hPlayer) != data)
            return
        buttons        = 0
        buttonsPressed = 0
        if (data.hooking)
            data.grappleCancel = true
    }

    // A boss cutscene is playing (Cutscene.nut): no attacks, abilities,
    // movement add-ons or grapple - they're frozen and watching.
    local watching = DungeonCartoon.CutsceneOn
    if (watching)
    {
        buttons        = 0
        buttonsPressed = 0
        if (data.hooking)
            data.grappleCancel = true
    }

    // (b1 - the user: "a button that is not used can open up a menu for the character they are playing") SHIFT + R: your
    // class's info board (classes.nut InfoBoardToggle) - the R itself does nothing then (no firebomb, no R power)
    if (!watching && (buttonsPressed & IN_RELOAD) && (buttons & DC_SHIFT_MASK) && ("InfoBoardToggle" in DungeonCartoon))
    {
        DungeonCartoon.InfoBoardToggle(data)
        buttonsPressed = buttonsPressed & ~IN_RELOAD
    }
    // (b1, later - the user: SHIFT + R in the Tavern said "Single-use ability - you can't use it in the Tavern": the R landed a
    // tick before the Shift, so it was a plain R - the firebomb) a lone R waits `rHold` s: Shift down in that time makes it the
    // info board after all; otherwise the R goes through then (firebomb, R powers, a zombie's R)
    else if (!watching && (buttonsPressed & IN_RELOAD) && ("InfoBoardToggle" in DungeonCartoon))
    {
        data.rHeldAt <- Time()
        buttonsPressed = buttonsPressed & ~IN_RELOAD
    }
    if (("rHeldAt" in data) && data.rHeldAt > 0.0)
    {
        if (watching)
            data.rHeldAt = 0.0
        else if (buttons & DC_SHIFT_MASK)
        {
            data.rHeldAt = 0.0
            DungeonCartoon.InfoBoardToggle(data)
        }
        else if (Time() - data.rHeldAt >= DungeonCartoon.InfoBoardCfg.rHold)
        {
            data.rHeldAt = 0.0
            buttonsPressed = buttonsPressed | IN_RELOAD
        }
    }

    // Only buttons everyone has bound by default can be used - a server
    // can't bind keys for players (point_clientcommand "bind" is blocked).
    //
    // Shoulder swap: double-tap Shift (walk).
    if (buttonsPressed & DungeonCartoon.CameraCfg.swapButton)
    {
        local tnow = Time()
        if (tnow - data.lastSwapTap <= DungeonCartoon.CameraCfg.swapTap)
        {
            DungeonCartoon.SwapShoulder(data)
            data.lastSwapTap = -100.0
        }
        else
        {
            data.lastSwapTap = tnow
        }
    }

    // The command key - hold Shift and press E: the heal mage's Holy Bolt
    // heal / damage mode, the necromancer's orders to his skeletons.
    local powers = !watching && DungeonCartoon.PowersOn(data) // a zombie's class powers are sealed while a boss lives (Bosses.nut)
    if (powers && ("hexedUntil" in data) && Time() < data.hexedUntil)
        powers = false   // (2026-12-10: gift-wrapped, a rat - unlockclasses.nut Hex)

    if (powers && (buttonsPressed & IN_USE) && (buttons & IN_SPEED) && DungeonCartoon.HasCommandKey(data.cfg))
    {
        DungeonCartoon.ToggleHealMode(data)
        DungeonCartoon.CommandSkeletons(data)
        DungeonCartoon.CycleBlessing(data) // (Heroes.nut)
        if ("commandKey" in data.cfg)
            DungeonCartoon[data.cfg.commandKey](data)   // (round 24: the Engineer's turret pickup - unlockclasses.nut)
    }

    // Every class: LEFT click = basic attack, RIGHT click = special (its
    // secondaryType, on the longer secondaryCooldown). A class can still
    // override either with attackTrigger / secondaryTrigger.
    local attackTrigger    = ("attackTrigger" in data.cfg) ? data.cfg.attackTrigger : IN_ATTACK1
    local secondaryTrigger = ("secondaryTrigger" in data.cfg) ? data.cfg.secondaryTrigger : IN_ATTACK2

    // Humans: tap for a quick hit, HOLD to charge a strong one (Combat.nut).
    if (powers && DungeonCartoon.UsesCharge(data))
        DungeonCartoon.UpdateCharge(data, buttons, buttonsPressed, attackTrigger)
    else if (powers && (buttonsPressed & attackTrigger))
        DungeonCartoon.TryAttack(data)

    if (powers && (buttonsPressed & secondaryTrigger))
        DungeonCartoon.TrySecondaryAbility(data)
    DungeonCartoon.HitNumberFlush(data.eidx, Time())   // (round 45: a damage number held back - Combat.nut)

    // Humans: no knife, R = Firebomb, the melee reach tick (Combat.nut)
    if (!watching)
        DungeonCartoon.UpdateCombat(data, buttons, buttonsPressed, powers)

    // Ground-state transition, same detection used by hob_cv/belmont_jump_model.nut
    // and ze_wow_hogger_raid/models/modelanimation.nut elsewhere in this vscripts tree.
    local wasOnGround = data.onGround
    local onGround     = (flags_ & FL_ONGROUND) != 0
    data.onGround       = onGround

    if (wasOnGround && !onGround)
    {
        // Just left the ground. If it was a real JUMP (jump held, moving up),
        // override the vertical velocity to get an exact, per-role tunable
        // jump height instead of whatever the engine's default jump impulse
        // gives. Walking off an edge (not moving up) is left alone, and so is
        // anything else that launched them (grapple hop, leaps, knockback).
        local vel = hPlayer.GetAbsVelocity()
        if (powers && (buttons & IN_JUMP) && vel.z > 0.0 && !data.hooking)
            hPlayer.SetAbsVelocity(Vector(vel.x, vel.y, data.cfg.jumpVelocity))
    }
    else if (!wasOnGround && onGround && !data.forced)
    {
        // Just landed - brief landing pose; OnAnimationDone clears "forced"
        // when it finishes and movement anims resume next think.
        DungeonCartoon.ForceAnimation(hPlayer, data.cfg.landAnim)
    }

    if (onGround)
    {
        // Refill on landing, regardless of role - harmless for roles that
        // never check cfg.doubleJump in the first place.
        data.hasDoubleJumped = false
    }
    else if (powers && !wasOnGround && (buttonsPressed & IN_JUMP)
        && ("doubleJump" in data.cfg) && data.cfg.doubleJump && !data.hasDoubleJumped)
    {
        // Double jump: !wasOnGround (already airborne, not the initial
        // jump/fall-off-ledge tick that the block above handles) + a fresh
        // jump press + the role has it + not already used this air time.
        data.hasDoubleJumped = true
        local vel = hPlayer.GetAbsVelocity()
        hPlayer.SetAbsVelocity(Vector(vel.x, vel.y, data.cfg.jumpVelocity))
        DungeonCartoon.ForceAnimation(hPlayer, "jump_start")
        DungeonCartoon.PlayRoleSound(data.cfg, "doubleJump", hPlayer)
    }

    // Every other class's movement add-on (hover, ground pound, ...).
    if (powers)
        DungeonCartoon.UpdateMovement(data, buttons, buttonsPressed, onGround, wasOnGround)
    else
        DungeonCartoon.MoveSafety(data)   // (round 47: powers sealed - a climb / flight left behind still goes)

    // Grapple zones - anyone (Zones.nut).
    if (!watching)
    {
        if ((buttonsPressed & IN_USE) && !(buttons & IN_SPEED) && ("InteractUse" in DungeonCartoon) && DungeonCartoon.InteractUse(data))
            buttonsPressed = buttonsPressed & ~IN_USE // (round 45: used a brazier / keg / chest / lever / fountain - Breakables.nut, not a grapple)
        if ((buttonsPressed & IN_USE) && !(buttons & IN_SPEED) && DungeonCartoon.Fonts.len() > 0 && DungeonCartoon.HeroUse(data))
            buttonsPressed = buttonsPressed & ~IN_USE // (drank from a Holy Font - Heroes.nut - not a grapple)
        if ((buttonsPressed & IN_USE) && !(buttons & IN_SPEED) && ("FFMode" in DungeonCartoon) && DungeonCartoon.FFMode && DungeonCartoon.FFUse(data))
            buttonsPressed = buttonsPressed & ~IN_USE // (round 41: the Final Fantasy mode's secret table - unlockclasses.nut)
        if ((buttonsPressed & IN_USE) && !(buttons & IN_SPEED) && ("LOTRMode" in DungeonCartoon) && DungeonCartoon.LOTRMode && DungeonCartoon.LOTRUse(data))
            buttonsPressed = buttonsPressed & ~IN_USE // (round 47: the Lord of the Rings mode's table)
        DungeonCartoon.UpdateGrapple(data, buttonsPressed)
    }

    if (data.forced || data.playingDead)
        return

    local wantAnim = ("stanceIdle" in data) ? data.stanceIdle : data.cfg.idleAnim

    if (!onGround)
    {
        wantAnim = (("flyAnim" in data.cfg) && ("flying" in data) && data.flying) ? data.cfg.flyAnim : data.cfg.airAnim   // (round 25: the Eagle flapping)
    }
    else
    {
        local isMoving = (buttons & DC_MOVE_MASK) != 0
        if (isMoving)
            wantAnim = (buttons & DC_SHIFT_MASK) ? data.cfg.walkAnim : data.cfg.runAnim
    }

    if (data.curAnim == wantAnim)
        return

    data.curAnim = wantAnim

    local real = DungeonCartoon.PropAnim(data.cfg, wantAnim)
    if (!hProp.IsValid())
        return   // (round 47: gone during this think - a class switch)
    hProp.AcceptInput("SetDefaultAnimation", real, null, null)
    hProp.AcceptInput("SetAnimation", real, null, null)
}

// (round 29) the named thinks of the melee hitboxes, projectiles and smoke bombs - each just runs its scope's Body (the
// closure made where it's spawned): a SCRIPT PERF WARNING then says which kind it was, not "<lambda or free run script>".
function DungeonCartoon::MeleeHitThink() { return Body() }
function DungeonCartoon::ProjectileThink() { return Body() }
function DungeonCartoon::ArrowThink() { return Body() }
function DungeonCartoon::SmokeBombThink() { return Body() }
