IncludeScript("ze_w40k_imperial_fortress_scripts/common.nut")
IncludeScript("ze_w40k_imperial_fortress_scripts/etc/droppods.nut")
IncludeScript("ze_w40k_imperial_fortress_scripts/etc/cathedral_defense.nut")
IncludeScript("ze_w40k_imperial_fortress_scripts/etc/last_zombie_guard.nut")
IncludeScript("ze_w40k_imperial_fortress_scripts/etc/quiz.nut")

// Precaches shared models, sounds, and particle systems used across the map logic.
function Precache()
{
	// --- Cathedral defense ending ---
	PrecacheModel(WARCRAFT_CONST.MODEL_BOSS_BLOODTHIRSTER);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_BLOODTHIRSTER_ATTACK);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_BLOODTHIRSTER_DEATH);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_CATHEDRAL_DOOR_EXPLOSION);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_QUEST_START);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_PHASE1_START);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_VICTORY_HUMANS);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_VICTORY_ZOMBIES);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_BLOODTHIRSTER_SPAWN);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_BLOODTHIRSTER_LOSE);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_BLOODTHIRSTER_HP75);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_BLOODTHIRSTER_HP50);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_BLOODTHIRSTER_HP25);

	// --- Drop pods ---
	PrecacheModel(WARCRAFT_CONST.MODEL_DROP_POD);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_DROP_POD_INCOMING);

	// --- Khorne zombie item (axe is created at runtime) ---
	PrecacheModel(WARCRAFT_CONST.MODEL_KHORNE_AXE);

	// --- Shared ---
	PrecacheModel(WARCRAFT_CONST.MODEL_ITEM);
	PrecacheModel(WARCRAFT_CONST.MODEL_CT_WARRIOR);
	PrecacheModel(WARCRAFT_CONST.MATERIAL_NPC_LOGO);

	// --- Melee NPCs ---
	PrecacheModel(WARCRAFT_CONST.MODEL_NPC_CHOPPABOY);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_CHOPPABOY_ATTACK);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_CHOPPABOY_HIT);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_CHOPPABOY_DEATH);
	PrecacheModel(WARCRAFT_CONST.MODEL_NPC_FLAYED);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_FLAYED_ATTACK);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_FLAYED_HIT);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_FLAYED_DEATH);
	PrecacheModel(WARCRAFT_CONST.MODEL_NPC_WRAITH);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_WRAITH_ATTACK);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_WRAITH_HIT);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_WRAITH_DEATH);
	PrecacheModel(WARCRAFT_CONST.MODEL_NPC_KNARLOC);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_KNARLOC_ATTACK);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_KNARLOC_HIT);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_KNARLOC_DEATH);
	PrecacheModel(WARCRAFT_CONST.MODEL_NPC_KROOT);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_KROOT_ATTACK);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_KROOT_HIT);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_KROOT_LEAP);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_KROOT_DEATH);
	PrecacheModel(WARCRAFT_CONST.MODEL_NPC_DRONE);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_DRONE_DEATH);
	PrecacheModel(WARCRAFT_CONST.MODEL_NPC_VESPID);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_VESPID_DEATH);
	PrecacheModel(WARCRAFT_CONST.MODEL_NPC_GROTBOMB);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_GROTBOMB_ENGINE);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_GROTBOMB_LOCK);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_GROTBOMB_EXPLOSION);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_GROTBOMB_DIVE);
	PrecacheModel(WARCRAFT_CONST.MODEL_NPC_BURNABOY);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_BURNABOY_FLAME);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_BURNABOY_DEATH);

	// --- Ranged NPCs ---
	PrecacheModel(WARCRAFT_CONST.MODEL_NPC_TOMB_SPIDER);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_TOMB_SPIDER_DEATH);
	PrecacheModel(WARCRAFT_CONST.MODEL_NPC_NOBZ);
	foreach (snd in WARCRAFT_CONST.SOUNDS_PLASMA_RIFLE)
		PrecacheSound(snd);
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_NOBZ_DEATH);
	PrecacheModel("sprites/laserbeam.vmt");
	PrecacheModel("sprites/lgtning.vmt");
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_DAGGER_HIT_FLESH);

	// --- Music (tracks are listed with the music functions at the bottom) ---
	foreach (track in ::WARCRAFT_MUSIC_TRACKS)
		PrecacheSound(track.file);

	// --- Experience system ---
	WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_LEVELUP);

	// --- Particles ---
	try {
		PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = WARCRAFT_CONST.PARTICLE_EXPLOSION_HUGE_G });
		PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = WARCRAFT_CONST.PARTICLE_EXPLOSION_HUGE_H });
		PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = WARCRAFT_CONST.PARTICLE_EXPLOSION_HUGE_J });
	}
	catch (e) {
	}
}

if (!("WARCRAFTAfkTeleportNoticeLocks" in getroottable())) {
	::WARCRAFTAfkTeleportNoticeLocks <- {};
}

// Registers game event callbacks in this script scope and auto-cleans invalid instances.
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
	__CollectGameEventCallbacks(events_table);
}

// -----------------------------------------------------------------------
// CT Armor — per-class damage reduction for item holders, applied to every hit
// (OnTakeDamage hook below and ::_HurtPlayer). The item scripts register their
// holder's class in WARCRAFT_PLAYER_ARMOR_CLASS on pickup.
//   cloth = 15 %  (Confessor)
//   plate = 35 %  (Terminator, Grey Knight)
// -----------------------------------------------------------------------

local _spawnHpRelay = self;

CollectEventsInScope({
	// Handles mid-round respawns safely
	OnGameEvent_player_spawn = function(params) {
		local foundPlayer = null;
		if ("GetPlayerFromUserID" in this) {
			foundPlayer = GetPlayerFromUserID(params.userid);
		}

		if (foundPlayer == null || !foundPlayer.IsValid()) {
			local player = null;
			while (player = Entities.FindByClassname(player, "player")) {
				if (player && player.IsValid() && "GetPlayerUserId" in player && player.GetPlayerUserId() == params.userid) {
					foundPlayer = player;
					break;
				}
			}
		}

		if (foundPlayer == null || !foundPlayer.IsValid()) return;

		// Spawning resets health, so any Prayer of Fortitude buff is gone.
		local spawnIdx = foundPlayer.entindex();
		if (spawnIdx in ::WARCRAFT_FORTITUDE_BUFFS) delete ::WARCRAFT_FORTITUDE_BUFFS[spawnIdx];

		// Cathedral defense: a respawned zombie gets the Khorne item and scaled HP again.
		if ("CathedralOnPlayerSpawn" in getroottable()) ::CathedralOnPlayerSpawn(foundPlayer);

		if (foundPlayer.GetTeam() != 3) return; // Team 3 is CT

		local idx = foundPlayer.entindex();
		if (!(idx in ::WARCRAFT_PLAYER_LEVEL)) return;

		local level = ::WARCRAFT_PLAYER_LEVEL[idx];
		if (level <= 0) return;

		local newMaxHp = 100 + level * 10;

		// Apply immediately for mid-round spawns
		try {
			foundPlayer.SetMaxHealth(newMaxHp);
			foundPlayer.SetHealth(newMaxHp);
		} catch(e) {
			NetProps.SetPropInt(foundPlayer, "m_iMaxHealth", newMaxHp);
			foundPlayer.SetHealth(newMaxHp);
		}

		// Delayed backup check to catch spawning frame dips
		EntFireByHandle(_spawnHpRelay, "RunScriptCode",
			format("local target = activator; if(target && target.IsValid() && target.GetHealth() > 0) { try { target.SetMaxHealth(%d); } catch(e) { NetProps.SetPropInt(target, 'm_iMaxHealth', %d); } target.SetHealth(%d); }", newMaxHp, newMaxHp, newMaxHp),
			0.75, foundPlayer, null);
	}
});

CollectEventsInScope({
	// FIX: Overrides the base CS:S health reset when a brand new round begins!
	OnGameEvent_round_start = function(params) {
		// Prayer of Fortitude lasts one round.
		::WARCRAFT_FORTITUDE_BUFFS <- {};
		// We delay the application by 0.5 seconds to let the engine finish resetting everyone to 100 HP first
		EntFireByHandle(_spawnHpRelay, "RunScriptCode", "WARCRAFT_RestoreRoundStartHP()", 0.5, null, null);
	}
});

// Every hit before it lands: no fall damage anywhere on the map, and CT item
// holders take less damage from everything else (armor, see WARCRAFT_ARMOR_TABLE).
CollectEventsInScope({
	OnScriptHook_OnTakeDamage = function(params) {
		if (params.damage_type & WARCRAFT_CONST.DMG_FALL) {
			params.damage = 0;
			return;
		}
		local victim = params.const_entity;

		// A zombie knifing a CT item holder doesn't infect them: the hit is
		// cancelled and replaced by armor-piercing damage right after
		// (WARCRAFTItemHolderKnifed in common.nut).
		if (::WARCRAFTIsZombieKnifeOnItemHolder(victim, params.attacker, params.inflictor)) {
			params.damage = 0;
			EntFireByHandle(victim, "RunScriptCode", "::WARCRAFTItemHolderKnifed(self, activator)", 0.0, params.attacker, params.attacker);
			return;
		}

		// Scripted hits were already reduced by the damage helpers. SetHealth
		// inputs (forced kills like ::HurtPlayer(p, true), map kill relays) arrive
		// as damage the player deals to themselves: armor never reduces those.
		if (!::WARCRAFT_ARMOR_PREAPPLIED && params.attacker != victim)
			params.damage = ::WARCRAFTApplyArmor(victim, params.damage);
	}
});

// Chat answers for the lore quiz (etc/quiz.nut).
CollectEventsInScope({
	OnGameEvent_player_say = function(params) {
		if (!("WARCRAFTQuizOnChat" in getroottable())) return;
		local p = GetPlayerFromUserID(params.userid);
		if (p != null) ::WARCRAFTQuizOnChat(p, params.text);
	}
});

// Helper function called by the round_start delay timer
::WARCRAFT_RestoreRoundStartHP <- function() {
	local player = null;
	while (player = Entities.FindByClassname(player, "player")) {
		if (player && player.IsValid() && player.GetHealth() > 0 && player.GetTeam() == 3) {
			local idx = player.entindex();
			if (idx in ::WARCRAFT_PLAYER_LEVEL) {
				local level = ::WARCRAFT_PLAYER_LEVEL[idx];
				if (level > 0) {
					local newMaxHp = 100 + level * 10;
					try {
						player.SetMaxHealth(newMaxHp);
						player.SetHealth(newMaxHp);
					} catch(e) {
						NetProps.SetPropInt(player, "m_iMaxHealth", newMaxHp);
						player.SetHealth(newMaxHp);
					}
				}
			}
		}
	}
};

::WARCRAFTApplySpawnModel <- function(player) {
	if (!WARCRAFTIsAlivePlayer(player) || !WARCRAFTIsCT(player)) {
		return false;
	}

	player.SetModel(WARCRAFT_CONST.MODEL_CT_WARRIOR);
	return true;
};

// Prints a throttled global warning before the AFK teleport executes.
::WARCRAFTNotifyAfkTeleportSoon <- function(seconds_left = 10.0) {
	local safe_seconds = seconds_left.tofloat();
	if (safe_seconds < 0.0) {
		safe_seconds = 0.0;
	}

	local shown_seconds = safe_seconds.tointeger();
	if (shown_seconds < 0) {
		shown_seconds = 0;
	}

	local now = Time();
	local next_allowed = "global" in WARCRAFTAfkTeleportNoticeLocks ? WARCRAFTAfkTeleportNoticeLocks.global : 0.0;
	if (now < next_allowed) {
		return;
	}

	WARCRAFTAfkTeleportNoticeLocks.global <- now + 1.0;
	ClientPrintSafe(null, "^FFAA00[AFK]^C0C0C0 Teleport activates in ^FF0000" + shown_seconds + "^C0C0C0 seconds");
};

// Runs one AFK warning step and schedules the next warning tick.
::WARCRAFTAfkTeleportNoticeStep <- function(seconds_left, step_seconds) {
	WARCRAFTNotifyAfkTeleportSoon(seconds_left);

	local next_seconds = seconds_left - step_seconds;
	if (next_seconds <= 0.0) {
		return;
	}

	local code = format("WARCRAFTAfkTeleportNoticeStep(%f,%f)", next_seconds, step_seconds);
	EntFireByHandle(self, "RunScriptCode", code, step_seconds, null, null);
};

// Starts the AFK warning sequence with sanitized total/step durations.
::WARCRAFTScheduleAfkTeleportNotice <- function(total_seconds = 10.0, step_seconds = 5.0) {
	local safe_total = total_seconds.tofloat();
	if (safe_total < 0.0) {
		safe_total = 0.0;
	}

	local safe_step = step_seconds.tofloat();
	if (safe_step <= 0.0) {
		safe_step = 5.0;
	}

	WARCRAFTAfkTeleportNoticeStep(safe_total, safe_step);
};

//print colored text within hammer
// Prints color-coded text using ^-style color tags converted at runtime.
::ClientPrintSafe <- function(player, text)
{
	//replace ^ with \x07 at run-time
	local escape = "^"

	//just use the normal print function if there's no escape character
	if (text.find(escape) == null)
	{
		ClientPrint(player, 3, text)
		return
	}

	//split text at the escape character
	local splittext = split(text, escape, true)

	//format into new string
	local formatted = ""
	foreach (_i, t in splittext)
		formatted += format("\x07%s", t)

	//print formatted string
	ClientPrint(player, 3, formatted)
}

function ApplyModel()
{
	local player = null;
	while (player = Entities.FindByClassname(player, "player")) {
		WARCRAFTApplySpawnModel(player);
	}
}

if (!("WARCRAFTMeleeNPCSpawnCounter" in getroottable())) {
	::WARCRAFTMeleeNPCSpawnCounter <- 0;
}

// Finds a usable spawn anchor by targetname.
::WARCRAFTFindSpawnAnchor <- function(anchor_name) {
	if (anchor_name == null || anchor_name == "") {
		return null;
	}

	local anchor = null;
	while (anchor = Entities.FindByName(anchor, anchor_name)) {
		if (!WARCRAFTIsValidEntity(anchor)) {
			continue;
		}

		local classname = anchor.GetClassname();
		if (classname == "logic_relay" || classname == "info_target" || classname == "info_teleport_destination") {
			return anchor;
		}

		return anchor;
	}

	return null;
};

// Traces downward from an anchor point to resolve a safe ground spawn origin.
::WARCRAFTResolveGroundSpawnOrigin <- function(anchor_origin) {
	local trace = {
		start = Vector(anchor_origin.x, anchor_origin.y, anchor_origin.z + 64)
		end = Vector(anchor_origin.x, anchor_origin.y, anchor_origin.z - 2048)
		mask = 16513
	};

	TraceLineEx(trace);
	if (trace.hit) {
		return trace.endpos + Vector(0, 0, 2);
	}

	return anchor_origin;
};

// Spawns and initializes a scripted melee NPC at a named anchor or entity reference.
// snap_to_ground = false spawns exactly at the anchor (e.g. flying NPCs placed in the sky).
// height_offset lifts the spawn point that far above the anchor (kept 64 units
// under any ceiling), e.g. to spawn flyers from a floor anchor.
::WARCRAFTSpawnMeleeNPCAtAnchor <- function(anchor_ref, model_path = WARCRAFT_CONST.MODEL_NPC_CHOPPABOY, profile = "ChoppaBoy", display_name = "Melee NPC", script_path = "ze_w40k_imperial_fortress_scripts/npcs/melee_npc.nut", snap_to_ground = true, height_offset = 0.0) {
	local anchor = null;

	if (WARCRAFTIsValidEntity(anchor_ref)) {
		anchor = anchor_ref;
	}
	else {
		anchor = WARCRAFTFindSpawnAnchor(anchor_ref);
	}

	if (!WARCRAFTIsValidEntity(anchor)) {
		printl(format("[NPC spawn] WARCRAFTSpawnMeleeNPCAtAnchor failed: anchor '%s' not found", anchor_ref));
		return null;
	}

	if (model_path == null || model_path == "") {
		model_path = WARCRAFT_CONST.MODEL_NPC_CHOPPABOY;
	}

	local spawn_engine_health_proxy = 100000;

	WARCRAFTMeleeNPCSpawnCounter++;
	local npc_name = format("WARCRAFT_spawned_npc_%d", WARCRAFTMeleeNPCSpawnCounter);
	local marker_name = npc_name + "_marker";

	local npc = Entities.CreateByClassname("prop_dynamic_override");
	if (!WARCRAFTIsValidEntity(npc)) {
		printl("[NPC spawn] WARCRAFTSpawnMeleeNPCAtAnchor failed: could not create prop_dynamic_override");
		return null;
	}

	npc.KeyValueFromString("targetname", npc_name);
	npc.KeyValueFromString("model", model_path);
	npc.KeyValueFromString("DefaultAnim", "stand");
	npc.KeyValueFromString("vscripts", script_path);
	// BBox solid is more reliable for hitscan bullet damage than vphysics mode here.
	npc.KeyValueFromInt("solid", 2);
	npc.KeyValueFromInt("DisableBoneFollowers", 1);
	npc.KeyValueFromInt("disablereceiveshadows", 1);
	npc.KeyValueFromInt("disableshadows", 1);
	npc.KeyValueFromInt("spawnflags", 0);
	// Placeholder engine health until the script sets the real (proxy) health.
	npc.KeyValueFromInt("health", ::WARCRAFT_NPC_PLACEHOLDER_HEALTH);
	npc.DispatchSpawn();

	// Spawned in place without taking damage; made damageable and started a
	// moment later (see WARCRAFTStageNpc in common.nut).
	local spawn_origin = snap_to_ground ? WARCRAFTResolveGroundSpawnOrigin(anchor.GetOrigin()) : anchor.GetOrigin();
	if (height_offset > 0.0) {
		local up = { start = spawn_origin + Vector(0, 0, 16), end = spawn_origin + Vector(0, 0, height_offset), mask = 16513 };
		TraceLineEx(up);
		spawn_origin = up.hit ? Vector(spawn_origin.x, spawn_origin.y, WARCRAFTMaxValue(spawn_origin.z, up.endpos.z - 64.0))
		                      : spawn_origin + Vector(0, 0, height_offset);
	}
	local spawn_angles = anchor.GetAbsAngles();
	npc.SetAbsAngles(spawn_angles);
	npc.SetAbsOrigin(spawn_origin);

	// The marker is parented, so it moves along with the NPC. Flyers tilt (pitch/
	// roll), which would swing a parented logo sideways, so theirs isn't parented:
	// their think loop keeps it straight above them (WARCRAFTFollowEnemyLogo).
	local is_flyer = profile == "Vespid" || profile == "Drone" || profile == "GrotBomb";
	local npc_marker = Entities.CreateByClassname("env_sprite");
	if (WARCRAFTIsValidEntity(npc_marker)) {
		npc_marker.KeyValueFromString("targetname", marker_name);
		npc_marker.KeyValueFromString("model", WARCRAFT_CONST.MATERIAL_NPC_LOGO);
		npc_marker.KeyValueFromInt("spawnflags", 1);
		WARCRAFTApplyEnemyLogoScale(npc_marker, WARCRAFTEnemyLogoScale(npc)); // bigger logo on big models
		npc_marker.DispatchSpawn();

		local logo_height = WARCRAFTEnemyLogoHeight(npc);
		npc_marker.SetAbsOrigin(npc.GetOrigin() + Vector(0, 0, logo_height));
		if (!is_flyer)
			EntFireByHandle(npc_marker, "SetParent", npc_name, 0.0, npc, npc);
		// The Terminator's mark goes on this logo (only enemies with a logo can be marked).
		WARCRAFTRegisterEnemyLogo(npc, npc_marker, is_flyer ? logo_height : null);
	}

	// Do not block player movement, but keep it traceable for hitscan damage.
	NetProps.SetPropInt(npc, "m_CollisionGroup", 2);

	NetProps.SetPropInt(npc, "m_iHealth", spawn_engine_health_proxy);
	npc.SetHealth(spawn_engine_health_proxy);
	npc.AcceptInput("RunScriptFile", script_path, null, null);

	local escaped_profile = profile == null ? "Default" : profile;
	local escaped_name = display_name == null ? "Melee NPC" : display_name;

	// Setup/start runs in the NPC script context once it has been activated,
	// so health is applied (and scaled with alive CTs) before it can be hit.
	local setup_code =
		"if (\"SetProfile\" in this) SetProfile(\"" + escaped_profile + "\");" +
		"if (\"SetNpcName\" in this) SetNpcName(\"" + escaped_name + "\");" +
		"if (\"SetMarkerName\" in this) SetMarkerName(\"" + marker_name + "\");" +
		"if (\"Start\" in this) Start();";
	WARCRAFTStageNpc(npc, spawn_origin, spawn_angles, function(activated) {
		activated.AcceptInput("RunScriptCode", setup_code, null, null);
	});

	if (WARCRAFT_CONST.NPC_LIFETIME_SECONDS > 0.0) {
		EntFireByHandle(npc, "Kill", "", WARCRAFT_CONST.NPC_LIFETIME_SECONDS, null, null);
		// A flyer's logo isn't parented, so it has to go at the same time.
		if (WARCRAFTIsValidEntity(npc_marker))
			EntFireByHandle(npc_marker, "Kill", "", WARCRAFT_CONST.NPC_LIFETIME_SECONDS, null, null);
	}

	return npc;
};

// -----------------------------------------------------------------------
// Melee NPC spawners
// -----------------------------------------------------------------------

// Map call: RunScriptCode on main_script -> WARCRAFTSpawnChoppaBoy(anchor_name)
::WARCRAFTSpawnChoppaBoy <- function(anchor_ref, display_name = "Choppa Boy", model_path = WARCRAFT_CONST.MODEL_NPC_CHOPPABOY) {
	return WARCRAFTSpawnMeleeNPCAtAnchor(anchor_ref, model_path, "ChoppaBoy", display_name);
};

// Map call: RunScriptCode on main_script -> WARCRAFTSpawnFlayed(anchor_name)
::WARCRAFTSpawnFlayed <- function(anchor_ref, display_name = "Flayed One", model_path = WARCRAFT_CONST.MODEL_NPC_FLAYED) {
	return WARCRAFTSpawnMeleeNPCAtAnchor(anchor_ref, model_path, "Flayed", display_name);
};

// Map call: RunScriptCode on main_script -> WARCRAFTSpawnWraith(anchor_name)
::WARCRAFTSpawnWraith <- function(anchor_ref, display_name = "Canoptek Wraith", model_path = WARCRAFT_CONST.MODEL_NPC_WRAITH) {
	return WARCRAFTSpawnMeleeNPCAtAnchor(anchor_ref, model_path, "Wraith", display_name);
};

// Map call: RunScriptCode on main_script -> WARCRAFTSpawnKnarloc(anchor_name)
::WARCRAFTSpawnKnarloc <- function(anchor_ref, display_name = "Knarloc", model_path = WARCRAFT_CONST.MODEL_NPC_KNARLOC) {
	return WARCRAFTSpawnMeleeNPCAtAnchor(anchor_ref, model_path, "Knarloc", display_name);
};

// Map call: RunScriptCode on main_script -> WARCRAFTSpawnVespid(anchor_name)
// Spawns at the anchor (put the info_target in the air), or height_offset above it; hovers around there.
::WARCRAFTSpawnVespid <- function(anchor_ref, display_name = "Vespid", model_path = WARCRAFT_CONST.MODEL_NPC_VESPID, height_offset = 0.0) {
	return WARCRAFTSpawnMeleeNPCAtAnchor(anchor_ref, model_path, "Vespid", display_name,
		"ze_w40k_imperial_fortress_scripts/npcs/vespid.nut", false, height_offset);
};

// Map call: RunScriptCode on main_script -> WARCRAFTSpawnDrone(anchor_name)
// Spawns at the anchor (put the info_target in the air), or height_offset above it; hunts CTs it spots.
::WARCRAFTSpawnDrone <- function(anchor_ref, display_name = "Gun Drone", model_path = WARCRAFT_CONST.MODEL_NPC_DRONE, height_offset = 0.0) {
	return WARCRAFTSpawnMeleeNPCAtAnchor(anchor_ref, model_path, "Drone", display_name,
		"ze_w40k_imperial_fortress_scripts/npcs/drone.nut", false, height_offset);
};

// Map call: RunScriptCode on main_script -> WARCRAFTSpawnGrotBomb(anchor_name)
// Spawns at the anchor (put the info_target in the sky), or height_offset above it; circles around there.
::WARCRAFTSpawnGrotBomb <- function(anchor_ref, display_name = "Grot Bomb", model_path = WARCRAFT_CONST.MODEL_NPC_GROTBOMB, height_offset = 0.0) {
	return WARCRAFTSpawnMeleeNPCAtAnchor(anchor_ref, model_path, "GrotBomb", display_name,
		"ze_w40k_imperial_fortress_scripts/npcs/grotbomb.nut", false, height_offset);
};

// Map call: RunScriptCode on main_script -> WARCRAFTSpawnKroot(anchor_name)
// Melee NPC with leap attack and ranged mode (see the Kroot profile).
::WARCRAFTSpawnKroot <- function(anchor_ref, display_name = "Kroot", model_path = WARCRAFT_CONST.MODEL_NPC_KROOT) {
	return WARCRAFTSpawnMeleeNPCAtAnchor(anchor_ref, model_path, "Kroot", display_name);
};

// Map call: RunScriptCode on main_script -> WARCRAFTSpawnBurnaboy(anchor_name)
// Flamethrower variant of the melee NPC (attackType "flame" in its profile).
::WARCRAFTSpawnBurnaboy <- function(anchor_ref, display_name = "Burna Boy", model_path = WARCRAFT_CONST.MODEL_NPC_BURNABOY) {
	return WARCRAFTSpawnMeleeNPCAtAnchor(anchor_ref, model_path, "Burnaboy", display_name);
};

// -----------------------------------------------------------------------
// Stationary ranged NPC spawners
// -----------------------------------------------------------------------

// These use the shared NPC spawner (health proxy, marker, lifetime) with the
// ranged NPC script; the profile picks tuning and beam look
// (npcs/profiles/ranged_npc_profiles.nut).
local RANGED_NPC_SCRIPT = "ze_w40k_imperial_fortress_scripts/npcs/ranged_npc.nut";

// Map call: RunScriptCode on main_script -> WARCRAFTSpawnTombSpider(anchor_name)
::WARCRAFTSpawnTombSpider <- function(anchor_ref, display_name = "Tomb Spider", model_path = WARCRAFT_CONST.MODEL_NPC_TOMB_SPIDER) {
	return WARCRAFTSpawnMeleeNPCAtAnchor(anchor_ref, model_path, "TombSpider", display_name, RANGED_NPC_SCRIPT);
};

// Map call: RunScriptCode on main_script -> WARCRAFTSpawnNobz(anchor_name)
::WARCRAFTSpawnNobz <- function(anchor_ref, display_name = "Nobz", model_path = WARCRAFT_CONST.MODEL_NPC_NOBZ) {
	return WARCRAFTSpawnMeleeNPCAtAnchor(anchor_ref, model_path, "Nobz", display_name, RANGED_NPC_SCRIPT);
};

// -----------------------------------------------------------------------
// Random faction spawners (for floor anchors)
// -----------------------------------------------------------------------
//
// Each spawns one random NPC of the faction at the anchor. From Hammer (no
// quotes allowed in outputs), send the output to the anchor info_target itself:
//   <anchor> RunScriptCode WARCRAFTSpawnRandomOrk(self)
// Several info_targets sharing one name each spawn their own NPC.
// From scripts: WARCRAFTSpawnRandomOrk("anchor_name") or an entity handle.
// Flyers (Vespid, Gun Drone, Grot Bomb) spawn RANDOM_FLYER_HEIGHT above the
// anchor (or just under the ceiling if that is lower).
local RANDOM_FLYER_HEIGHT = 600.0;

// Each random spawner call only spawns an NPC this often (0.75 = 3 out of 4).
local RANDOM_SPAWN_CHANCE = 0.75;
local RandomSpawnRoll = function() {
	return RandomFloat(0.0, 1.0) < RANDOM_SPAWN_CHANCE;
};

// Tau — Kroot (twice as often), Knarloc, Vespid, Gun Drone
::WARCRAFTSpawnRandomTau <- function(anchor_ref) {
	if (!RandomSpawnRoll()) { return null; } // spawns only RANDOM_SPAWN_CHANCE of the time
	local roll = RandomInt(0, 4);
	if (roll <= 1) { return WARCRAFTSpawnKroot(anchor_ref); }
	if (roll == 2) { return WARCRAFTSpawnKnarloc(anchor_ref); }
	if (roll == 3) { return WARCRAFTSpawnVespid(anchor_ref, "Vespid", WARCRAFT_CONST.MODEL_NPC_VESPID, RANDOM_FLYER_HEIGHT); }
	return WARCRAFTSpawnDrone(anchor_ref, "Gun Drone", WARCRAFT_CONST.MODEL_NPC_DRONE, RANDOM_FLYER_HEIGHT);
};

// Ork — Choppa Boy, Burna Boy, Nobz, Grot Bomb
::WARCRAFTSpawnRandomOrk <- function(anchor_ref) {
	if (!RandomSpawnRoll()) { return null; } // spawns only RANDOM_SPAWN_CHANCE of the time
	local roll = RandomInt(0, 3);
	if (roll == 0) { return WARCRAFTSpawnChoppaBoy(anchor_ref); }
	if (roll == 1) { return WARCRAFTSpawnBurnaboy(anchor_ref); }
	if (roll == 2) { return WARCRAFTSpawnNobz(anchor_ref); }
	return WARCRAFTSpawnGrotBomb(anchor_ref, "Grot Bomb", WARCRAFT_CONST.MODEL_NPC_GROTBOMB, RANDOM_FLYER_HEIGHT);
};

// Necron — Flayed One, Canoptek Wraith, Tomb Spider
::WARCRAFTSpawnRandomNecron <- function(anchor_ref) {
	if (!RandomSpawnRoll()) { return null; } // spawns only RANDOM_SPAWN_CHANCE of the time
	local roll = RandomInt(0, 2);
	if (roll == 0) { return WARCRAFTSpawnFlayed(anchor_ref); }
	if (roll == 1) { return WARCRAFTSpawnWraith(anchor_ref); }
	return WARCRAFTSpawnTombSpider(anchor_ref);
};

// Awards the touching CT player 30 % of their current level's EXP threshold.
// Call from trigger_once OnStartTouch → main_script RunScriptCode → WARCRAFTChestCollect()
if (!("WARCRAFTChestCollect" in getroottable())) {
	::WARCRAFTChestCollect <- function() {
		local player = activator;
		if (!WARCRAFTIsAlivePlayer(player) || player.GetTeam() != WARCRAFT_TEAM.CT) { return; }

		local idx       = player.GetEntityIndex();
		local level     = (idx in ::WARCRAFT_PLAYER_LEVEL) ? ::WARCRAFT_PLAYER_LEVEL[idx] : 0;
		local threshold = ::WARCRAFTGetExpThreshold(level);
		local amount    = (threshold.tofloat() * 0.3).tointeger();
		if (amount < 1) { amount = 1; }

		ClientPrint(player, WARCRAFT_CONST.HUD_PRINTTALK,
			"\x07FFD700[Treasure Chest] \x07FFFFFFYou found a treasure chest and received \x0700FF00+" + amount + " EXP\x07FFFFFF!");

		::WARCRAFTAwardExp(player, amount, false);
	};
}

// -----------------------------------------------------------------------
// Music — one track at a time on the music channel (the "#" prefix makes the
// client play it at snd_musicvolume).
//
// Hammer (RunScriptCode on main_script, no parameters):
//   WARCRAFTMusicHuman()  WARCRAFTMusicOrk()        WARCRAFTMusicTau()
//   WARCRAFTMusicNecron() WARCRAFTMusicCathedral()  WARCRAFTMusicDefense()
//   WARCRAFTMusicStop()
// Scripts: WARCRAFTPlayMusic("Ork")
//
// A group keeps playing until another group starts or the music is stopped:
// when a track ends the next one begins. Faction groups pick a random track
// (never the same one twice in a row); ordered groups play their list once and
// then loop the last track. Calling the group that is already playing does
// nothing, so triggers can fire it repeatedly. Every new round starts silent.
// -----------------------------------------------------------------------

// Track lengths in seconds (measured with ffprobe), used to start the next track.
::WARCRAFT_MUSIC_TRACKS <- {
	imperial_guard  = { file = "#music_imperial_guard_theme.mp3",   length = 184.8 },
	spacemarines    = { file = "#music_theme_spacemarines_01.mp3",  length = 217.3 },
	ork             = { file = "#music_ork_theme.mp3",              length = 141.4 },
	coming_of_chaos = { file = "#music_coming_of_chaos.mp3",        length = 180.0 },
	urban_wasteland = { file = "#music_urban_wasteland.mp3",        length = 195.6 },
	evil_isador     = { file = "#music_evil_isador_theme.mp3",      length = 168.9 },
	eldar           = { file = "#music_eldartheme.mp3",             length = 141.2 },
	eldar_v2        = { file = "#music_eldarthemev2.mp3",           length = 145.0 },
	chant           = { file = "#music_chant.mp3",                  length = 219.2 },
	force_commander = { file = "#music_force_commander_theme.mp3",  length = 202.9 }
};

local MUSIC_GROUPS = {
	Human     = { tracks = ["imperial_guard", "spacemarines"],             ordered = false },
	Ork       = { tracks = ["ork", "coming_of_chaos"],                     ordered = false },
	Tau       = { tracks = ["urban_wasteland", "evil_isador"],             ordered = false },
	Necron    = { tracks = ["eldar", "eldar_v2"],                          ordered = false },
	Cathedral = { tracks = ["chant"],                                      ordered = false },
	// Force Commander, then the Space Marines theme, then the chant on a loop.
	Defense   = { tracks = ["force_commander", "spacemarines", "chant"],   ordered = true  }
};

local MUSIC_CHANNEL  = 6; // CHAN_STATIC: one fixed channel so the track can be stopped
local SND_STOP       = 4;
local MUSIC_HOST     = self;

// Survives round restarts so the previous round's track can still be stopped.
if (!("WARCRAFT_MUSIC" in getroottable()))
	::WARCRAFT_MUSIC <- { file = null, group = null, index = -1, token = 0 };

local MusicSource = function() {
	return Entities.FindByClassname(null, "worldspawn");
};

local StopCurrentTrack = function() {
	local m = ::WARCRAFT_MUSIC;
	m.token++; // cancels the pending "next track" call
	if (m.file == null)
		return;
	EmitSoundEx({
		sound_name  = m.file,
		channel     = MUSIC_CHANNEL,
		entity      = MusicSource(),
		flags       = SND_STOP,
		filter_type = WARCRAFT_CONST.RECIPIENT_FILTER_GLOBAL
	});
	m.file = null;
};

local StartTrack = function(index) {
	local m = ::WARCRAFT_MUSIC;
	local track = ::WARCRAFT_MUSIC_TRACKS[MUSIC_GROUPS[m.group].tracks[index]];
	m.index = index;
	m.file = track.file;
	EmitSoundEx({
		sound_name  = track.file,
		channel     = MUSIC_CHANNEL,
		entity      = MusicSource(),
		sound_level = WARCRAFT_CONST.SOUND_LEVEL_GLOBAL,
		volume      = 1.0,
		filter_type = WARCRAFT_CONST.RECIPIENT_FILTER_GLOBAL
	});
	EntFireByHandle(MUSIC_HOST, "RunScriptCode", "::WARCRAFTMusicNext(" + m.token + ")", track.length, null, null);
};

// Index of the track to play after `current` (-1 = nothing played yet).
local NextTrackIndex = function(group, current) {
	local count = group.tracks.len();
	if (group.ordered)
		return current + 1 < count ? current + 1 : count - 1;
	if (current < 0 || count == 1)
		return RandomInt(0, count - 1);
	local pick = RandomInt(0, count - 2);
	return pick >= current ? pick + 1 : pick;
};

::WARCRAFTPlayMusic <- function(groupName) {
	if (!(groupName in MUSIC_GROUPS)) {
		printl("[Music] Unknown group: " + groupName);
		return;
	}
	local m = ::WARCRAFT_MUSIC;
	if (m.group == groupName && m.file != null)
		return;
	StopCurrentTrack();
	m.group = groupName;
	StartTrack(NextTrackIndex(MUSIC_GROUPS[groupName], -1));
};

::WARCRAFTMusicNext <- function(token) {
	local m = ::WARCRAFT_MUSIC;
	if (token != m.token || m.group == null)
		return; // stale: the music was changed or stopped since
	local next = NextTrackIndex(MUSIC_GROUPS[m.group], m.index);
	StopCurrentTrack();
	StartTrack(next);
};

::WARCRAFTMusicStop <- function() {
	StopCurrentTrack();
	::WARCRAFT_MUSIC.group = null;
	::WARCRAFT_MUSIC.index = -1;
};

::WARCRAFTMusicHuman     <- function() { WARCRAFTPlayMusic("Human"); };
::WARCRAFTMusicOrk       <- function() { WARCRAFTPlayMusic("Ork"); };
::WARCRAFTMusicTau       <- function() { WARCRAFTPlayMusic("Tau"); };
::WARCRAFTMusicNecron    <- function() { WARCRAFTPlayMusic("Necron"); };
::WARCRAFTMusicCathedral <- function() { WARCRAFTPlayMusic("Cathedral"); };
::WARCRAFTMusicDefense   <- function() { WARCRAFTPlayMusic("Defense"); };

// main.nut runs again every round: end whatever the last round was playing.
WARCRAFTMusicStop();
