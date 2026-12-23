// =============================================================================
// MapManager.nut - Dungeon Cartoon
//
// Replaces every player's visible model with a prop_dynamic (their assigned
// class/role model), hides the real player model with hPlayer.DisableDraw(),
// and drives the prop's idle/walk/run animation from the player's movement
// buttons every think - the "playermodel swap" trick used in CS:S maps.
//
// Right-click (IN_ATTACK2) triggers the player's class ability (either
// faction - zombie or human), gated by a per-player cooldown: melee roles
// use a cone in front of the player (SpawnAttackHitbox, following
// hob_cv/dagger.nut's GetScriptScope().Think + Entities.FindByClassnameWithin
// + TakeDamage pattern); homing-projectile roles (mage, either side) track
// the nearest enemy (SpawnHomingProjectile, following ze_wow_hogger_raid's
// range_caster.nut); linear-projectile roles (crossbow/bow classes) fire
// straight in the aimed direction instead (SpawnLinearProjectile). Every
// ability's damage funnels through DamageIfEnemy() so only the attacker's
// actual enemy team (GetEnemyTeam()) is ever affected - zombies can't hurt
// zombies, humans can't hurt humans, regardless of which role added it.
//
// No game_ui / logic_relay indirection is used - nothing in the existing
// vscripts library uses game_ui; every map reads m_nButtons directly, so
// this follows that convention instead.
//
// Hammer-side requirements:
//   - worldspawn's "VScripts" keyvalue must include
//     "ze_cartoon_dungeon/MapManager.nut" so this file runs on map spawn.
// =============================================================================

if (!("DungeonCartoon" in getroottable()))
    ::DungeonCartoon <- {}

// -----------------------------------------------------------------------
// This file runs on the "MapManager" logic_script, which CS:S deletes and
// re-creates at EVERY ROUND START - so everything here runs again each round.
// Two things follow from that:
//   - each player's own choices (shoulder side, heal mode, key binds) are
//     only created the first time (DC_Keep) so they last until they leave.
//     The player records themselves are NOT carried into the new round: the
//     end of this file tears the old ones down properly and every player
//     gets a freshly rolled class, as they always have;
//   - CS:S keeps info_target and point_viewcontrol entities through a round
//     restart, so the helper entities the previous run created (the
//     per-frame update loops, cameras nobody owns any more, temporary
//     hitboxes/projectiles) are removed here. Before this, every round added
//     another copy of the per-frame loops - the lag that grew round by round.
// -----------------------------------------------------------------------
// (in the root table, so the IncludeScript'd files can use it too)
::DC_Keep <- function(key, value)
{
    if (!(key in DungeonCartoon))
        DungeonCartoon[key] <- value
}

DC_Keep("Players", {})       // entindex -> the player's record (see SetupPlayer) - cleared for each new round at the end of this file
DC_Keep("UseridToIdx", {})   // userid -> entindex, so disconnect can find the right entry

foreach (name in ["dungeon_cartoon_think", "dungeon_cartoon_camera_think", "dungeon_cartoon_temp"])
{
    for (local e = null; e = Entities.FindByName(e, name); )
        e.Kill()
}

{
    local owned = {}
    foreach (idx, d in DungeonCartoon.Players)
    {
        if (("camera" in d) && d.camera != null && d.camera.IsValid())
            owned[d.camera] <- true
    }
    // (round 47) a camera a film had borrowed - Cutscene.nut's CutsceneRecover hands the view back before it goes
    if (("CutsceneState" in DungeonCartoon) && DungeonCartoon.CutsceneState != null && ("viewers" in DungeonCartoon.CutsceneState))
        foreach (v in DungeonCartoon.CutsceneState.viewers)
            if (("own" in v) && v.cam != null && v.cam.IsValid())
                owned[v.cam] <- true
    for (local c = null; c = Entities.FindByName(c, "dungeon_cartoon_camera"); )
    {
        if (!(c in owned))
            c.Kill()
    }
}

DungeonCartoon.ThinkEnt <- null // (the old one was just removed - recreated by the next SetupPlayer)

// -----------------------------------------------------------------------
// Button bitmask (m_nButtons), same values used across Source engine games
// and matching the constants already used elsewhere in this vscripts tree
// (see jaek/yan/yan.nut for IN_ATTACK2, ze_monkey_mappers3_map/.../
// umamusume_manager.nut for IN_SPEED as the walk/shift modifier).
// -----------------------------------------------------------------------
const IN_ATTACK1   = 1
const IN_JUMP      = 2
const IN_USE       = 32   // E (grapple zones - see Zones.nut)
const IN_DUCK      = 4    // crouch (Ground Pound, Scurry)
const IN_FORWARD   = 8
const IN_BACK      = 16
const IN_MOVELEFT  = 512
const IN_MOVERIGHT = 1024
const IN_ATTACK2   = 2048
const IN_RELOAD    = 8192   // R (Bone Swap, War Cry - zombies only have a knife, so R is free for them)
const IN_SPEED     = 131072 // "+speed" - held = walking (slow); released = running (default)
const IN_ALT2      = 32768  // "+alt2" - NOT bound by default, and servers can't bind keys for players - so unused
const IN_ALT1      = 16384  // "+alt1" - (same)
const IN_WALK      = 262144 // "+walk" - a second, distinct walk-modifier bind some configs use instead of +speed

// Squirrel's "const" only accepts a literal scalar, not an expression
// combining other consts - so these have to be plain globals instead.
::DC_MOVE_MASK  <- IN_FORWARD | IN_BACK | IN_MOVELEFT | IN_MOVERIGHT
// Checked together (not just IN_SPEED) for both walk/run animation and the
// smoke bomb trigger below - Source binds Shift to +speed by convention,
// but +walk exists as a separate bit some configs use instead, and there's
// no way to confirm which one this server's default bind actually sets
// without seeing it live, so this covers either.
::DC_SHIFT_MASK <- IN_SPEED | IN_WALK

const FL_ONGROUND = 1 // player.GetFlags() bit, same constant used in hob_cv/belmont_jump_model.nut
const DC_PLAYER_HEIGHT = 72.0 // standing hull height, for projectile hit tests (a player's origin is at their feet)
const FL_FROZEN   = 64 // player.AddFlag()/RemoveFlag() bit that freezes a player - same 1 << 6 used in berke1/.../item1.nut
const FL_DUCKING  = 2 // player.GetFlags() bit, same constant used in ze_monkey_mappers2_map/berke/monkeymaster1.nut


const DC_ZOMBIE_TEAM = 2
const DC_HUMAN_TEAM  = 3 // GetEnemyTeam() maps each of these to the other - see DamageIfEnemy()
const DC_PRINT_CENTER = 4 // ClientPrint destination - middle of the screen (HUD_PRINTCENTER)
const DC_PRINT_CHAT = 3 // ClientPrint destination - chat area (HUD_PRINTTALK elsewhere in this vscripts tree)
const DC_SUMMON_HIT_PADDING   = 16.0   // body radius added to humans' arrow hit tolerance (Summons.nut)

// Zombie skin families: every zombie model's QC defines $texturegroup
// "skinfamilies" with skin 0 = the default red skeleton, skin 1 = the blue
// one. See SetZombieSkin() below for how these get applied.
const DC_SKIN_DEFAULT = 0
const DC_SKIN_BLUE    = 1

// The skin every zombie player currently uses (new spawns pick it up in
// SetupPlayer, SetZombieSkin() changes it live). Summoned skeletons always
// take the OPPOSITE of this so they stay distinguishable - see Summons.nut.
// Not reset automatically at round start: whatever calls SetZombieSkin()
// owns that state.
DungeonCartoon.ZombieSkin <- DC_SKIN_DEFAULT

// -----------------------------------------------------------------------
// Loaded once per map. This file runs again at every round start (see the
// top), but compiling all ~20,000 lines of the other files every time was
// the "main ran long" hitch (~10-13ms). So they are compiled and run the
// first time only - everything they define lives on in DungeonCartoon -
// and what has to start fresh each round (the bosses alive, this round's
// breakables, the fonts placed, ...) is in DC_EveryRound hooks, which run
// when the file loads and again at the start of every later round.
// Admin switches (!dc sounds off, ...) therefore stay as set across rounds.
// Editing the scripts while testing: !dc reload (re-reads them next round).
// -----------------------------------------------------------------------
::DC_EveryRound <- function(fn) { ::DC_RoundHooks.append(fn); fn() }

// (2026-12-22 - b1 on the server - the user: "vscripts is just per round, so that means we can load new vscript for each
// round that takes place on the server") version.nut names the scripts' build. This file runs every round; a round that
// finds a build other than the one loaded reads every file again (as !dc reload does) - an upload works from the next
// round, no map change. Upload version.nut LAST: it's what tells the next round to read the rest.
::DC_Build <- ""
IncludeScript("ze_cartoon_dungeon/version.nut")
if (("DC_Loaded" in getroottable()) && ::DC_Loaded && ("DC_LoadedBuild" in getroottable()) && ::DC_LoadedBuild != ::DC_Build)
{
    printl("[DC] new scripts: build " + ::DC_Build + " (was " + ::DC_LoadedBuild + ") - every file is read again this round")
    ::DC_Loaded <- false
}

if (!("DC_Loaded" in getroottable()) || !::DC_Loaded)
{
    ::DC_RoundHooks <- []
    // Every file name lowercase (a Linux server's files are case-sensitive, and many upload tools lowercase everything).
    // One plain IncludeScript line per file, nothing else on it: Compile Pal's packer reads these lines to find the
    // scripts to pack in the BSP.
    IncludeScript("ze_cartoon_dungeon/core.nut")
    IncludeScript("ze_cartoon_dungeon/zombiecharacters.nut")
    IncludeScript("ze_cartoon_dungeon/humancharacters.nut")
    IncludeScript("ze_cartoon_dungeon/heroes.nut")
    IncludeScript("ze_cartoon_dungeon/summons.nut")
    IncludeScript("ze_cartoon_dungeon/camera.nut")
    IncludeScript("ze_cartoon_dungeon/abilities.nut")
    IncludeScript("ze_cartoon_dungeon/passives.nut")
    IncludeScript("ze_cartoon_dungeon/movement.nut")
    IncludeScript("ze_cartoon_dungeon/sounds.nut")
    IncludeScript("ze_cartoon_dungeon/zones.nut")
    IncludeScript("ze_cartoon_dungeon/classes.nut")
    IncludeScript("ze_cartoon_dungeon/prefs.nut")
    IncludeScript("ze_cartoon_dungeon/admin.nut")
    IncludeScript("ze_cartoon_dungeon/bosses.nut")
    IncludeScript("ze_cartoon_dungeon/bosses2.nut")
    IncludeScript("ze_cartoon_dungeon/bosses3.nut")
    IncludeScript("ze_cartoon_dungeon/bosses4.nut")
    IncludeScript("ze_cartoon_dungeon/stages.nut")
    IncludeScript("ze_cartoon_dungeon/breakables.nut")
    IncludeScript("ze_cartoon_dungeon/combat.nut")
    IncludeScript("ze_cartoon_dungeon/guide.nut")
    IncludeScript("ze_cartoon_dungeon/cutscene.nut")
    IncludeScript("ze_cartoon_dungeon/music.nut")
    IncludeScript("ze_cartoon_dungeon/journey.nut")
    IncludeScript("ze_cartoon_dungeon/mapdata.nut")
    IncludeScript("ze_cartoon_dungeon/stats.nut")
    IncludeScript("ze_cartoon_dungeon/playtesters.nut")
    IncludeScript("ze_cartoon_dungeon/achievements.nut")
    IncludeScript("ze_cartoon_dungeon/unlockclasses.nut")
    IncludeScript("ze_cartoon_dungeon/hotbar.nut")
    IncludeScript("ze_cartoon_dungeon/npcs.nut")
    // ...and which loaded, in the server's console: each file's first function (the class files: a class; mapdata: its
    // rooms) - a missing or broken one is named, not just the first call that fails ("the index 'DC_StageSpawn' does not
    // exist")
    local failed = []
    foreach (fs in [["core", "DebugBox"], ["zombiecharacters", "zombie_warrior"], ["humancharacters", "human_knight"], ["heroes", "HeroSkinOf"], ["summons", "CountSummons"], ["camera", "CameraEnable"], ["abilities", "EnemiesNear"], ["passives", "ShowPassive"], ["movement", "StopMoveFx"], ["sounds", "PickSound"], ["zones", "SetupGrappleZones"], ["classes", "ClassTeamOf"], ["prefs", "SteamIdOf"], ["admin", "AdminKey"], ["bosses", "PowersOn"], ["bosses2", "BossZap"], ["bosses3", "DemonWave"], ["bosses4", "SecretBossChain"], ["stages", "StageId"], ["breakables", "SetupBreakables"], ["combat", "UsesCharge"], ["guide", "ScreenText"], ["cutscene", "CutsceneFor"], ["music", "MusicListNow"], ["journey", "JourneyFresh"], ["mapdata", "rooms"], ["stats", "StatsFresh"], ["playtesters", "Playtesters"], ["achievements", "AchList"], ["unlockclasses", "Special_turret"], ["hotbar", "HotbarSlots"], ["npcs", "MobSpawn"]])
        if (!(fs[1] in DungeonCartoon) && !(("Models" in DungeonCartoon) && (fs[1] in DungeonCartoon.Models))
            && !(fs[1] == "rooms" && ("JourneyCfg" in DungeonCartoon) && DungeonCartoon.JourneyCfg.rooms.len() > 0))
            failed.append(fs[0])
    printl("[DC] Dungeon Cartoon scripts (scripts/vscripts/ze_cartoon_dungeon/, build " + ::DC_Build + "): " + (32 - failed.len()) + " of 32 loaded"
        + ((failed.len() > 0) ? " - FAILED: " + failed.reduce(function(a, b) { return a + ", " + b }) + " (scripts/vscripts/ze_cartoon_dungeon/ - packed in the BSP or on the server, all lowercase?)" : ""))
    DungeonCartoon.PrecacheAll()
    ::DC_Loaded <- true
    ::DC_LoadedBuild <- ::DC_Build
}
else
{
    foreach (fn in ::DC_RoundHooks)
        fn()
}

// -----------------------------------------------------------------------
// Game event hooks.
//
// This CS:S vscript build doesn't dispatch bare global OnGameEvent_* +
// RegisterScriptGameEventListener() (that throws "the index
// 'GameEventCallbacks' does not exist" here) - event callbacks instead have
// to be registered into the engine's __CollectGameEventCallbacks table from
// a valid entity's script scope. CollectEventsInScope() below is the exact
// helper copy-pasted across this vscripts tree for that (see manager.nut,
// ze_peak_map/player_script.nut, monkeymappers3/pasas_boss.nut, etc.) - it
// isn't provided anywhere centrally, so it's reproduced here too. Since this
// file runs via worldspawn's VScripts keyvalue, "self" at file scope is
// worldspawn, which is what Instance.IsValid() checks against.
// -----------------------------------------------------------------------
if (!("CollectEventsInScope" in getroottable()))
{
    function CollectEventsInScope(events)
    {
        local events_id = UniqueString()
        getroottable()[events_id] <- events
        local events_table = getroottable()[events_id]
        local Instance = self
        foreach (name, callback in events)
        {
            local callback_binded = callback.bindenv(this)
            events_table[name] = @(params) Instance.IsValid() ? callback_binded(params) : delete getroottable()[events_id]
        }
        __CollectGameEventCallbacks(events_table)
    }
}

CollectEventsInScope({
    // the safe zones (the Tavern - Journey.nut): any damage to or from a player inside one stopped before it lands -
    // no hurt, no infection
    OnScriptHook_OnTakeDamage = function(dt)
    {
        if (("NukeDamage" in DungeonCartoon) && DungeonCartoon.NukeDamage(dt))   // (round 47: the stage won - every zombie dies, nothing stops it: Stages.nut)
            return
        if ("ArrivalKnifeDamage" in DungeonCartoon)
            DungeonCartoon.ArrivalKnifeDamage(dt)   // (2026-12-20: a zombie fresh into a room - a knife slash barely moves it: passives.nut)
        if (DungeonCartoon.GodDamage(dt))   // (!dc god - Admin.nut)
            return
        if (DungeonCartoon.SafeZoneDamage(dt))
            return
        if (("BubbleDamage" in DungeonCartoon) && DungeonCartoon.BubbleDamage(dt))   // (round 45: the Wand Witch's Bubble - unlockclasses.nut)
            return
        if (("KnifeWoundDamage" in DungeonCartoon) && DungeonCartoon.KnifeWoundDamage(dt))   // (2026-10-16: a zombie's hit costs a share of health first - combat.nut)
            return
        DungeonCartoon.AnkhDamage(dt)     // (round 40: the Mummy's Ankh - a killing blow leaves him at 1 health: passives.nut)
        DungeonCartoon.StatZombieHit(dt)   // (who infected whom - the round's recap: Stats.nut)
    }

    OnGameEvent_player_spawn = function(params)
    {
        local userid  = params.userid
        local hPlayer = GetPlayerFromUserID(userid)

        if (hPlayer == null)
            return

        // Delay slightly so the engine finishes its own spawn/model setup
        // before we hide the player and parent the prop on top of them.
        EntFireByHandle(hPlayer, "RunScriptCode", format("DungeonCartoon.SetupPlayer(self, %d)", userid), 0.1, hPlayer, hPlayer)
    }

    // A switch to the other team (infection) - handled promptly here, with the
    // polling in the shared think as the backstop if this event doesn't fire
    // for a script-driven switch. A player joining a team from spectator is
    // picked up here too (they aren't tracked yet, so player_spawn does the
    // rest; this only covers ones already alive).
    OnGameEvent_player_team = function(params)
    {
        local hPlayer = GetPlayerFromUserID(params.userid)
        if (hPlayer == null)
            return

        EntFireByHandle(hPlayer, "RunScriptCode", "DungeonCartoon.RefreshTeam(self)", 0.2, hPlayer, hPlayer)
    }

    // Bullets can't be relied on to hit a summoned skeleton (see
    // Summons.nut), so every gunshot a human fires is also checked against
    // them by script.
    OnGameEvent_weapon_fire = function(params)
    {
        local hPlayer = GetPlayerFromUserID(params.userid)
        if (hPlayer == null)
            return

        DungeonCartoon.FireHitscan(hPlayer, params.weapon)
    }

    OnGameEvent_player_death = function(params)
    {
        local userid = params.userid

        // Force-clear any lingering fire (from either mage's IgniteLifeTime -
        // zombie_mage burns humans, human_mage burns zombies) so it doesn't
        // keep burning on the ragdoll - a dying entity stops updating
        // normally before respawn, so its own internal fire countdown
        // doesn't reliably finish on its own; has to be done explicitly
        // here instead. Kept ahead of the UseridToIdx check below (which
        // both factions are in now) so it always runs regardless of role.
        local hPlayer = GetPlayerFromUserID(userid)
        if (hPlayer != null)
        {
            EntFireByHandle(hPlayer, "Extinguish", "", 0.0, null, null)

            // The visible corpse is a separate "cs_ragdoll" entity spawned
            // fresh at death, not the player entity - extinguishing the
            // player alone doesn't touch it, which is why it kept burning.
            // It isn't guaranteed to exist on this exact tick yet, so wait
            // a moment then sweep for one near the death position.
            EntFireByHandle(hPlayer, "RunScriptCode", "DungeonCartoon.ExtinguishNearbyRagdoll(self)", 0.2, hPlayer, hPlayer)
        }

        local deadIdx = DungeonCartoon.FindPlayerIdx(userid, hPlayer)
        if (deadIdx == null)
        {
            if (DungeonCartoon.DeathCfg.log) printl("[DC] player_death: userid " + userid + " has no record (already torn down?)")
            return
        }

        // Leave the death-animation model behind first (the record - and the
        // player's position/model - are still intact here), then tear down;
        // OnGameEvent_player_spawn rebuilds the prop setup on respawn.
        if (deadIdx in DungeonCartoon.Players)
        {
            DungeonCartoon.OnPlayerDied(DungeonCartoon.Players[deadIdx]) // Bone Shards (Passives.nut)
            DungeonCartoon.SpawnCorpse(DungeonCartoon.Players[deadIdx])
        }

        DungeonCartoon.TeardownPlayer(deadIdx)
    }

    // Chat commands - every one is "!dc <word>" (round 19 - the user: a server's plugins may own !dc help, !dc class,
    // !dc camera...): the players' own and the admins' (Admin.nut OnDcCommand sorts them).
    OnGameEvent_player_say = function(params)
    {
        if (!("text" in params))
            return
        local text = params.text.tolower()
        if (text != "!dc" && text.find("!dc ") != 0)
            return
        local hp = GetPlayerFromUserID(params.userid)
        if (hp == null)
            return
        local words = []
        foreach (w in split(text, " "))
            if (w != "" && w != "!dc")
                words.append(w)
        DungeonCartoon.OnDcCommand(hp, words, params.userid)
    }

    OnGameEvent_player_disconnect = function(params)
    {
        local userid = params.userid
        local idx = DungeonCartoon.FindPlayerIdx(userid, GetPlayerFromUserID(userid))
        if (idx == null)
            return

        DungeonCartoon.ForgetShoulderPrefs(idx)
        DungeonCartoon.ForgetCameraPrefs(idx)
        DungeonCartoon.ForgetDisplayPrefs(idx)
        DungeonCartoon.ForgetGod(idx)
        DungeonCartoon.ForgetRadar(idx)
        DungeonCartoon.ForgetModePrefs(idx)
        DungeonCartoon.ForgetClassPrefs(idx)
        DungeonCartoon.ForgetPrefsLoaded(idx) // (their settings are on disk - read again when they come back)
        DungeonCartoon.AchForget(idx)         // (their achievements too - achievements.nut)
        DungeonCartoon.ForgetGuide(idx)
        DungeonCartoon.ForgetMusic(idx)
        DungeonCartoon.TeardownPlayer(idx)
        if (userid in DungeonCartoon.UseridToIdx)
            delete DungeonCartoon.UseridToIdx[userid]
    }

    // CS:S doesn't re-fire player_spawn for players who survive a round -
    // only for ones who died and respawn. Their prop_dynamic gets cleaned
    // up by the round transition either way, so without this, survivors
    // would be stuck invisible (no player, no prop) from round 2 onward.
    // Re-running setup for everyone here is redundant for fresh spawns but
    // harmless (SetupPlayer already tears down before rebuilding).
    // The round is over: a cutscene still playing hands everyone's view back
    // now, before CS:S restarts the round (Cutscene.nut).
    OnGameEvent_round_end = function(params)
    {
        DungeonCartoon.RoundEnding = true   // (round 26: a death film cut short here - its boss's relays don't fire)
        if (DungeonCartoon.CutsceneState != null)
            DungeonCartoon.CutsceneEnd(false)
        DungeonCartoon.RoundSummary(("winner" in params) ? params.winner : null)   // (how it went - in chat: Stats.nut)
        DungeonCartoon.MarathonRoundEnd()  // (a marathon run that ended here goes in the records)
        DungeonCartoon.RoundEndCleanup()   // (their edicts free again before the restart re-creates the map's)
    }

    OnGameEvent_round_start = function(params)
    {
        DungeonCartoon.ApplyMapSettings() // weapon rules etc. first (once a round) - models after (MapSettingsCfg)
        DungeonCartoon.KillAllSummons() // stale skeletons from the previous round
        DungeonCartoon.SetupGrappleZones() // this round's zone triggers (they're re-created every round)
        DungeonCartoon.SetupBreakables()   // this round's dc_break_* props (Breakables.nut)
        DungeonCartoon.StageRoundStart()   // this round's stage relays (Stages.nut)
        DungeonCartoon.StartClassPick()    // humans have ClassCfg.pickTime to switch class (Classes.nut)

        for (local h = null; h = Entities.FindByClassname(h, "player"); )
        {
            // Team check only, not GetRoleForPlayer(h) == null - that
            // would actually run PickRole()'s random pick just to throw
            // the result away (SetupPlayer below calls GetRoleForPlayer
            // itself and picks again), which is wasted work now that
            // picking a role means real selection logic. Mirrors
            // GetRoleForPlayer's own team check - keep both in sync.
            local team = h.GetTeam()
            if (!h.IsValid() || (team != 2 && team != 3))
                continue // spectator - leave them alone

            local userid = NetProps.GetPropInt(h, "m_iUserID")
            EntFireByHandle(h, "RunScriptCode", format("DungeonCartoon.SetupPlayer(self, %d)", userid), 0.1, h, h)
        }
    }
})

// -----------------------------------------------------------------------
// A new round (this file just ran again - see the top): nobody carries last
// round's class into it. The previous round's records are torn down
// properly (cameras switched off, speed/visibility restored) and cleared;
// the round_start / player_spawn setups then roll everyone a new class.
// On the first load of the map there's nothing to do here.
// -----------------------------------------------------------------------
function DungeonCartoon::StartFreshRound()
{
    local previous = []
    foreach (idx, d in DungeonCartoon.Players)
        previous.append(idx)

    foreach (idx in previous)
    {
        try
        {
            DungeonCartoon.TeardownPlayer(idx)
        }
        catch (err)
        {
            // never let one odd record stop the round from starting
        }
    }

    DungeonCartoon.Players = {}
}

DungeonCartoon.StartFreshRound();

// Grapple zones: the zone entities may not all exist yet while the map is
// still spawning (this runs as the MapManager entity is created), so set them
// up a moment later - and again at every round_start.
{
    local world = Entities.FindByClassname(null, "worldspawn")
    if (world != null)
    {
        EntFireByHandle(world, "RunScriptCode", "DungeonCartoon.SetupGrappleZones()", 0.5, null, null)
        EntFireByHandle(world, "RunScriptCode", "DungeonCartoon.SetupBreakables()", 0.5, null, null)
        EntFireByHandle(world, "RunScriptCode", "DungeonCartoon.StageRoundStart()", 0.5, null, null) // (round_start does it too - only once a round)
        EntFireByHandle(world, "RunScriptCode", "DungeonCartoon.ApplyMapSettings()", 0.05, null, null) // (round_start sends them too - only once a round)
    }
}
