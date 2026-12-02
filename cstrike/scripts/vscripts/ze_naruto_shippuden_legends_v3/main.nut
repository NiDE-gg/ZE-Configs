if (!("NarutoNideCommonLoaded" in getroottable())) IncludeScript("ze_naruto_shippuden_legends_v3/common.nut");

// Precaches shared models, sounds, and particle systems used across Thunder map logic.
function Precache()
{
	PrecacheModel(NARUTO_CONST.MODEL_ANBU);
	PrecacheModel(NARUTO_CONST.MODEL_PLAYER_SAMURAI);
	PrecacheModel(NARUTO_CONST.MODEL_NPC_NINJA1);
	PrecacheModel(NARUTO_CONST.MODEL_NPC_NINJA2);
	PrecacheModel(NARUTO_CONST.MODEL_NPC_NINJA3);
	PrecacheModel(NARUTO_CONST.MODEL_NPC_NINJA5);
	PrecacheModel(NARUTO_CONST.MODEL_NPC_BOAR);
	PrecacheModel(NARUTO_CONST.MODEL_NPC_CENTIPEDE);
	PrecacheModel(NARUTO_CONST.MODEL_NPC_MACAQUE);
	PrecacheModel(NARUTO_CONST.MODEL_MACAQUE_ROCK);
	PrecacheModel(NARUTO_CONST.MODEL_TENTEN_BOMB);
	PrecacheModel(NARUTO_CONST.MATERIAL_NPC_LOGO);
	PrecacheModel(NARUTO_CONST.MATERIAL_KAKASHI_MS);
	PrecacheModel(NARUTO_CONST.MODEL_ITEM);
	PrecacheModel(NARUTO_CONST.MODEL_PLAYER_ASUMA);
	PrecacheModel(NARUTO_CONST.MODEL_PLAYER_IRUKA);
	PrecacheModel(NARUTO_CONST.MODEL_PLAYER_MEI);
	PrecacheModel(NARUTO_CONST.MODEL_PLAYER_JIRAIYA);
	PrecacheModel(NARUTO_CONST.MODEL_PLAYER_MINATO);
	PrecacheModel(NARUTO_CONST.MODEL_PLAYER_RAIKAGE);

	PrecacheSound(NARUTO_CONST.SOUND_ATTACK_HINATA);
	PrecacheSound(NARUTO_CONST.SOUND_ATTACK_NEJI);
	PrecacheSound(NARUTO_CONST.SOUND_ATTACK_SHIKAMARU);
	PrecacheSound(NARUTO_CONST.SOUND_REND_TARGET);
	PrecacheSound(NARUTO_CONST.SOUND_PAIN_JUMP);
	PrecacheSound(NARUTO_CONST.SOUND_PAIN_ATTACK);
	PrecacheSound(NARUTO_CONST.SOUND_SASUKE_ATTACK);
	PrecacheSound(NARUTO_CONST.SOUND_CHIDORI_NAGASHI);
	PrecacheSound(NARUTO_CONST.SOUND_TOBI_KATON);
	PrecacheSound(NARUTO_CONST.SOUND_KATON_FIREBALL);
	PrecacheSound(NARUTO_CONST.SOUND_NINJA1_DEATH);
	PrecacheSound(NARUTO_CONST.SOUND_DAGGER_HIT_FLESH);
	PrecacheSound(NARUTO_CONST.SOUND_NINJA1_ATTACK);
	PrecacheSound(NARUTO_CONST.SOUND_NINJA2_DEATH);
	PrecacheSound(NARUTO_CONST.SOUND_UNARMED_ATTACK_SMALL);
	PrecacheSound(NARUTO_CONST.SOUND_NINJA2_ATTACK);
	PrecacheSound(NARUTO_CONST.SOUND_NINJA3_ATTACK);
	PrecacheSound(NARUTO_CONST.SOUND_NINJA3_DEATH);
	PrecacheSound(NARUTO_CONST.SOUND_WILD_BOAR_AGGRO);
	PrecacheSound(NARUTO_CONST.SOUND_HEROIC_LEAP);
	PrecacheSound(NARUTO_CONST.SOUND_WILD_BOAR_ATTACK);
	PrecacheSound(NARUTO_CONST.SOUND_WILD_BOAR_DEATH);
	PrecacheSound(NARUTO_CONST.SOUND_GORILLA_AGGRO);
	PrecacheSound(NARUTO_CONST.SOUND_GORILLA_ATTACK);
	PrecacheSound(NARUTO_CONST.SOUND_GORILLA_DEATH);
	PrecacheSound(NARUTO_CONST.SOUND_BURROW_WORM_PRECAST);
	PrecacheSound(NARUTO_CONST.SOUND_GENERIC_EXPLOSION);
	PrecacheSound(NARUTO_CONST.SOUND_TENTEN_SCROLL);
	PrecacheSound(NARUTO_CONST.SOUND_MANGEKYO_SHARINGAN_START);
	PrecacheSound(NARUTO_CONST.SOUND_MANGEKYO_SHARINGAN_END);
	PrecacheSound(NARUTO_CONST.SOUND_TEMARI_JUTSU);
	PrecacheSound(NARUTO_CONST.SOUND_ROCKLEE_WHIRLWIND);
	PrecacheSound(NARUTO_CONST.SOUND_WHIRLWIND_LOOP);
	PrecacheSound(NARUTO_CONST.SOUND_SASUKE_IMPACT_EFFECT);
	PrecacheSound(NARUTO_CONST.SOUND_SASUKE_AMATERASU_FIRE_EFFECT);
	PrecacheSound(NARUTO_CONST.SOUND_SASUKE_S_EFFECT);
	PrecacheSound(NARUTO_CONST.SOUND_SASUKE_KIRIN);
	PrecacheSound(NARUTO_CONST.SOUND_SASUKE_AMATERASU);
	PrecacheSound(NARUTO_CONST.SOUND_SASUKE_CM_MODE);
	PrecacheSound(NARUTO_CONST.SOUND_SASUKE_MS_MODE);
	PrecacheSound(NARUTO_CONST.SOUND_SASUKE_SUSANOO_START);
	PrecacheSound(NARUTO_CONST.SOUND_SASUKE_S);
	PrecacheSound(NARUTO_CONST.SOUND_SASUKE_MS);
	PrecacheSound(NARUTO_CONST.SOUND_SASUKE_RAIKA);
	PrecacheSound(NARUTO_CONST.SOUND_SASUKE_PAIN1);
	PrecacheSound(NARUTO_CONST.SOUND_SASUKE_PAIN2);
	PrecacheSound(NARUTO_CONST.SOUND_SASUKE_PAIN3);
	PrecacheSound(NARUTO_CONST.SOUND_SASUKE_INFERNO_STYLE);
	PrecacheSound(NARUTO_CONST.SOUND_SASUKE_EARTH_WOUND);
	PrecacheSound(NARUTO_CONST.SOUND_RAID_WARNING);

	try {
		PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = NARUTO_CONST.PARTICLE_EXPLOSION_HUGE_G });
		PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = NARUTO_CONST.PARTICLE_EXPLOSION_HUGE_H });
		PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = NARUTO_CONST.PARTICLE_EXPLOSION_HUGE_J });
		PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = NARUTO_CONST.PARTICLE_TEMARI_WIND });
		PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = NARUTO_CONST.PARTICLE_ROCKLEE_WIND });
		PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = NARUTO_CONST.PARTICLE_CHIDORI });
	}
	catch (e) {
	}
}

// Per-round cooldown table for chat-triggered laser message reactions.
if (!("NarutoLaserRegistry" in getroottable())){ //create only once
	::NarutoLaserRegistry <- {};
}

if (!("NarutoSamuraiSecretUnlocks" in getroottable())) {
	::NarutoSamuraiSecretUnlocks <- {};
}

if (!("NarutoAfkTeleportNoticeLocks" in getroottable())) {
	::NarutoAfkTeleportNoticeLocks <- {};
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

::NarutoGetPlayerSteamId <- function(player) {
	if (!NarutoIsValidEntity(player) || !player.IsPlayer()) {
		return "";
	}

	local steamid = NetProps.GetPropString(player, "m_szNetworkIDString");
	return steamid != null ? steamid : "";
};

// Checks if the player currently owns a HE grenade entity.
::NarutoHasHeGrenade <- function(player) {
	if (!NarutoIsAlivePlayer(player)) {
		return false;
	}

	local weapon = null;
	while (weapon = Entities.FindByClassname(weapon, "weapon_hegrenade")) {
		if (!NarutoIsValidEntity(weapon)) {
			continue;
		}

		local owner = null;
		try {
			owner = NetProps.GetPropEntity(weapon, "m_hOwnerEntity");
		}
		catch (e) {
			owner = null;
		}

		if (owner == player) {
			return true;
		}
	}

	return false;
};

// Detects whether the player currently has the hidden card prop parented to their viewmodel.
::NarutoPlayerHasParentedCard <- function(player) {
	if (!NarutoIsAlivePlayer(player)) {
		return false;
	}

	local prop = null;
	while (prop = Entities.FindByClassname(prop, "prop_dynamic")) {
		if (!NarutoIsValidEntity(prop)) {
			continue;
		}

		local model_name = "";
		try {
			model_name = NetProps.GetPropString(prop, "m_ModelName");
		}
		catch (e) {
			model_name = "";
		}

		if (model_name != NARUTO_CONST.MODEL_CARD) {
			continue;
		}

		local parent = null;
		try {
			parent = prop.GetMoveParent();
		}
		catch (e) {
			parent = null;
		}

		if (parent == null || !parent.IsValid()) {
			continue;
		}

		local parent_owner = null;
		try {
			parent_owner = NetProps.GetPropEntity(parent, "m_hOwnerEntity");
		}
		catch (e) {
			parent_owner = null;
		}

		if (parent_owner == player) {
			return true;
		}
	}

	return false;
};

::NarutoApplySecretSamuraiState <- function(player) {
	if (!NarutoIsAlivePlayer(player) || !NarutoIsCT(player)) {
		return false;
	}

	local steamid = NarutoGetPlayerSteamId(player);
	if (steamid == "" || !(steamid in NarutoSamuraiSecretUnlocks)) {
		return false;
	}

	player.SetModel(NARUTO_CONST.MODEL_PLAYER_SAMURAI);
	player.SetMaxHealth(150);
	player.SetHealth(150);
	return true;
};

::NarutoApplySpawnModel <- function(player) {
	if (!NarutoIsAlivePlayer(player) || !NarutoIsCT(player)) {
		return false;
	}

	if (NarutoApplySecretSamuraiState(player)) {
		return true;
	}

	player.SetModel(NARUTO_CONST.MODEL_ANBU);
	return true;
};

// Unlocks the samurai spawn secret when required inventory/prop conditions are met.
::CheckSamuraiSecret <- function() {
	local player = null;
	while (player = Entities.FindByClassname(player, "player")) {
		if (!NarutoIsCT(player)) {
			continue;
		}

		if (!NarutoHasHeGrenade(player) || !NarutoPlayerHasParentedCard(player)) {
			continue;
		}

		local steamid = NarutoGetPlayerSteamId(player);
		if (steamid == "") {
			continue;
		}

		if (!(steamid in NarutoSamuraiSecretUnlocks)) {
			NarutoSamuraiSecretUnlocks[steamid] <- true;
			ClientPrintSafe(player, "^FFCC00You found a secret.^C0C0C0 Future rounds will spawn you as ^B22222samurai^C0C0C0 with ^FFCC00150 HP^C0C0C0.");
		}
	}
};

// Prints a throttled global warning before the AFK teleport executes.
::NarutoNotifyAfkTeleportSoon <- function(seconds_left = 10.0) {
	local safe_seconds = seconds_left.tofloat();
	if (safe_seconds < 0.0) {
		safe_seconds = 0.0;
	}

	local shown_seconds = safe_seconds.tointeger();
	if (shown_seconds < 0) {
		shown_seconds = 0;
	}

	local now = Time();
	local next_allowed = "global" in NarutoAfkTeleportNoticeLocks ? NarutoAfkTeleportNoticeLocks.global : 0.0;
	if (now < next_allowed) {
		return;
	}

	NarutoAfkTeleportNoticeLocks.global <- now + 1.0;
	ClientPrintSafe(null, "^FFAA00[AFK]^C0C0C0 Teleport activates in ^FF0000" + shown_seconds + "^C0C0C0 seconds");
};

// Runs one AFK warning step and schedules the next warning tick.
::NarutoAfkTeleportNoticeStep <- function(seconds_left, step_seconds) {
	NarutoNotifyAfkTeleportSoon(seconds_left);

	local next_seconds = seconds_left - step_seconds;
	if (next_seconds <= 0.0) {
		return;
	}

	local code = format("NarutoAfkTeleportNoticeStep(%f,%f)", next_seconds, step_seconds);
	EntFireByHandle(self, "RunScriptCode", code, step_seconds, null, null);
};

// Starts the AFK warning sequence with sanitized total/step durations.
::NarutoScheduleAfkTeleportNotice <- function(total_seconds = 10.0, step_seconds = 5.0) {
	local safe_total = total_seconds.tofloat();
	if (safe_total < 0.0) {
		safe_total = 0.0;
	}

	local safe_step = step_seconds.tofloat();
	if (safe_step <= 0.0) {
		safe_step = 5.0;
	}

	NarutoAfkTeleportNoticeStep(safe_total, safe_step);
};

// Plays staged Madara subtitle lines for the scripted intro sequence.
::NarutoPlayMadaraSubtitles <- function() {
	local lines = [
		{ delay = 1.8,  text = "I want to sever the fate of this world." },
		{ delay = 7.4,  text = "A world of only ^FF0000Victors^C0C0C0..." },
		{ delay = 10.2,  text = "A world of only ^FF0000Peace^C0C0C0..." },
		{ delay = 13.1, text = "A world of only ^FF0000Love^C0C0C0..." },
		{ delay = 16.4, text = "I will create such a World." },
		{ delay = 21.3, text = "I am..." },
		{ delay = 23.2, text = "the Ghost of the Uchiha..." },
		{ delay = 26.3, text = "Uchiha Madara." },
	];

	foreach (line in lines) {
		local code = format("ClientPrintSafe(null, \"^8B0000[Madara] ^C0C0C0%s\")", line.text);
		EntFireByHandle(self, "RunScriptCode", code, line.delay, null, null);
	}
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
    foreach (i, t in splittext)
        formatted += format("\x07%s", t)
    
    //print formatted string
    ClientPrint(player, 3, formatted)
}

function ApplyModel()
{
    local player = null;
    while (player = Entities.FindByClassname(player, "player")) {
        NarutoApplySpawnModel(player);
    }
}

if (!("NarutoNinjaSpawnCounter" in getroottable())) {
	::NarutoNinjaSpawnCounter <- 0;
}

// Finds a usable spawn anchor by targetname.
::NarutoFindSpawnAnchor <- function(anchor_name) {
	if (anchor_name == null || anchor_name == "") {
		return null;
	}

	local anchor = null;
	while (anchor = Entities.FindByName(anchor, anchor_name)) {
		if (!NarutoIsValidEntity(anchor)) {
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
::NarutoResolveGroundSpawnOrigin <- function(anchor_origin) {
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

// Spawns and initializes a scripted NPC at a named anchor or entity reference.
::NarutoSpawnNinjaAtAnchor <- function(anchor_ref, model_path = NARUTO_CONST.MODEL_NPC_NINJA1, profile = "MaleKunaiNinja", display_name = "Melee Ninja", script_path = "ze_naruto_shippuden_legends_v3/npcs/ninja_melee.nut") {
	local anchor = null;

	if (NarutoIsValidEntity(anchor_ref)) {
		anchor = anchor_ref;
	}
	else {
		anchor = NarutoFindSpawnAnchor(anchor_ref);
	}

	if (!NarutoIsValidEntity(anchor)) {
		printl(format("[Thunder] NarutoSpawnNinjaAtAnchor failed: anchor '%s' not found", anchor_ref));
		return null;
	}

	if (model_path == null || model_path == "") {
		model_path = NARUTO_CONST.MODEL_NPC_NINJA1;
	}

	local spawn_engine_health_proxy = 100000;

	NarutoNinjaSpawnCounter++;
	local ninja_name = format("naruto_spawned_ninja_%d", NarutoNinjaSpawnCounter);
	local marker_name = ninja_name + "_marker";

	local ninja = Entities.CreateByClassname("prop_dynamic_override");
	if (!NarutoIsValidEntity(ninja)) {
		printl("[Thunder] NarutoSpawnNinjaAtAnchor failed: could not create prop_dynamic_override");
		return null;
	}

	ninja.KeyValueFromString("targetname", ninja_name);
	ninja.KeyValueFromString("model", model_path);
	ninja.KeyValueFromString("DefaultAnim", "stand");
	// BBox solid is more reliable for hitscan bullet damage than vphysics mode here.
	ninja.KeyValueFromInt("solid", 2);
	// Keep macaque bone followers enabled for attachment-driven held rock behavior.
	local needs_bone_followers = (script_path == "ze_naruto_shippuden_legends_v3/npcs/wildlife_macaque.nut");
	ninja.KeyValueFromInt("DisableBoneFollowers", needs_bone_followers ? 0 : 1);
	ninja.KeyValueFromInt("disablereceiveshadows", 1);
	ninja.KeyValueFromInt("disableshadows", 1);
	ninja.KeyValueFromInt("spawnflags", 0);
	ninja.DispatchSpawn();

	local spawn_origin = NarutoResolveGroundSpawnOrigin(anchor.GetOrigin());
	ninja.SetAbsOrigin(spawn_origin);
	ninja.SetAbsAngles(anchor.GetAbsAngles());

	local npc_marker = Entities.CreateByClassname("env_sprite");
	if (NarutoIsValidEntity(npc_marker)) {
		npc_marker.KeyValueFromString("targetname", marker_name);
		npc_marker.KeyValueFromString("model", NARUTO_CONST.MATERIAL_NPC_LOGO);
		npc_marker.KeyValueFromInt("spawnflags", 1);
		npc_marker.DispatchSpawn();

		npc_marker.SetAbsOrigin(ninja.GetCenter() + Vector(0, 0, 85.0));
		EntFireByHandle(npc_marker, "SetParent", ninja_name, 0.0, ninja, ninja);
	}

	// Do not block player movement, but keep it traceable for hitscan damage.
	NetProps.SetPropInt(ninja, "m_CollisionGroup", 2);

	NetProps.SetPropInt(ninja, "m_takedamage", 2);
	NetProps.SetPropInt(ninja, "m_iHealth", spawn_engine_health_proxy);
	ninja.SetHealth(spawn_engine_health_proxy);
	// NiDE: the script was also set as the "vscripts" keyvalue, which DispatchSpawn runs as well
	// (CBaseEntity::RunVScripts), so a spawn could compile and run it twice. This input is now the
	// only place that runs it, after the setup above, like the last run did before.
	ninja.AcceptInput("RunScriptFile", script_path, null, null);

	local escaped_profile = profile == null ? "MaleKunaiNinja" : profile;
	local escaped_name = display_name == null ? "Melee Ninja" : display_name;

	// Defer script setup/start into the NPC script context to keep main spawn path light.
	local setup_code =
		"if (\"SetProfile\" in this) SetProfile(\"" + escaped_profile + "\");" +
		"if (\"SetNpcName\" in this) SetNpcName(\"" + escaped_name + "\");" +
		"if (\"SetMarkerName\" in this) SetMarkerName(\"" + marker_name + "\");" +
		"if (\"Start\" in this) Start();";
	local start_delay = RandomFloat(0.0, 0.12);
	EntFireByHandle(ninja, "RunScriptCode", setup_code, start_delay, null, null);

	if (NARUTO_CONST.NPC_LIFETIME_SECONDS > 0.0) {
		EntFireByHandle(ninja, "Kill", "", NARUTO_CONST.NPC_LIFETIME_SECONDS, null, null);
	}

	return ninja;
};

::NarutoSpawnKunaiNinja <- function(anchor_ref, display_name = "Kunai Ninja", model_path = NARUTO_CONST.MODEL_NPC_NINJA1) {
	return NarutoSpawnNinjaAtAnchor(anchor_ref, model_path, "MaleKunaiNinja", display_name);
};

::NarutoSpawnFistNinja <- function(anchor_ref, display_name = "Fist Ninja", model_path = NARUTO_CONST.MODEL_NPC_NINJA2) {
	return NarutoSpawnNinjaAtAnchor(anchor_ref, model_path, "MaleFistNinja", display_name);
};

::NarutoSpawnSlideNinja <- function(anchor_ref, display_name = "Slide Ninja", model_path = NARUTO_CONST.MODEL_NPC_NINJA3) {
	return NarutoSpawnNinjaAtAnchor(anchor_ref, model_path, "FemaleSlideNinja", display_name);
};

::NarutoSpawnKamaNinja <- function(anchor_ref, display_name = "Kama Ninja", model_path = NARUTO_CONST.MODEL_NPC_NINJA5) {
	return NarutoSpawnNinjaAtAnchor(anchor_ref, model_path, "KamaNinja", display_name);
};

::NarutoSpawnBoar <- function(anchor_ref, display_name = "Boar", model_path = NARUTO_CONST.MODEL_NPC_BOAR) {
	return NarutoSpawnNinjaAtAnchor(anchor_ref, model_path, "Boar", display_name);
};

::NarutoSpawnCentipede <- function(anchor_ref, display_name = "Centipede", model_path = NARUTO_CONST.MODEL_NPC_CENTIPEDE) {
	return NarutoSpawnNinjaAtAnchor(anchor_ref, model_path, "Centipede", display_name, "ze_naruto_shippuden_legends_v3/npcs/wildlife_centipede.nut");
};

::NarutoSpawnMacaque <- function(anchor_ref, display_name = "Macaque", model_path = NARUTO_CONST.MODEL_NPC_MACAQUE) {
	return NarutoSpawnNinjaAtAnchor(anchor_ref, model_path, "Macaque", display_name, "ze_naruto_shippuden_legends_v3/npcs/wildlife_macaque.nut");
};

// Normalizes optional spawn-mode arguments to one of: ninja, wildlife, all.
::NarutoNormalizeRandomSpawnMode <- function(mode) {
	if (mode == null || mode == false || mode == 0) {
		return "ninja";
	}

	local string_mode = mode.tostring().tolower();
	if (string_mode == "false" || string_mode == "0" || string_mode == "ninja") {
		return "ninja";
	}

	if (string_mode == "wildlife") {
		return "wildlife";
	}

	if (string_mode == "macaque") {
		return "macaque";
	}

	return "all";
};

// Spawns a random NPC based on the selected mode.
::NarutoSpawnRandomNinja <- function(anchor_ref, mode = false) {
	local spawn_mode = NarutoNormalizeRandomSpawnMode(mode);

	if (spawn_mode == "macaque") {
		return NarutoSpawnMacaque(anchor_ref);
	}

	if (spawn_mode == "wildlife") {
		local wildlife_roll = RandomInt(0, 2);
		if (wildlife_roll == 0) {
			return NarutoSpawnBoar(anchor_ref);
		}

		if (wildlife_roll == 1) {
			return NarutoSpawnCentipede(anchor_ref);
		}

		return NarutoSpawnMacaque(anchor_ref);
	}

	local max_roll = spawn_mode == "all" ? 6 : 3;
	local roll = RandomInt(0, max_roll);

	if (roll == 0) {
		return NarutoSpawnKunaiNinja(anchor_ref);
	}

	if (roll == 1) {
		return NarutoSpawnFistNinja(anchor_ref);
	}

	if (roll == 2) {
		return NarutoSpawnSlideNinja(anchor_ref);
	}

	if (roll == 3) {
		return NarutoSpawnKamaNinja(anchor_ref);
	}

	if (roll == 4) {
		return NarutoSpawnBoar(anchor_ref);
	}

	if (roll == 5) {
		return NarutoSpawnCentipede(anchor_ref);
	}

	if (roll == 6) {
		return NarutoSpawnMacaque(anchor_ref);
	}

	return NarutoSpawnSlideNinja(anchor_ref);
};

::NarutoSpawnRandomMacaque <- function(anchor_ref) {
	return NarutoSpawnRandomNinja(anchor_ref, "macaque");
};

::NarutoSpawnRandomWildlife <- function(anchor_ref) {
	return NarutoSpawnRandomNinja(anchor_ref, "wildlife");
};

::NarutoSpawnRandomAll <- function(anchor_ref) {
	return NarutoSpawnRandomNinja(anchor_ref, "all");
};