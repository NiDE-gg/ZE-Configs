// edict_guard.nut - keeps edicts low (limit 2048: "ED_Alloc: no free edicts" crash). Normal and extreme mode.
// Obelisk boss: the next map attack waits and extra attacks are skipped when edicts are high.
// Round end: attacks, dropped weapons, ragdolls and everything spawned during the round are removed
// before the map restarts.

CAP         <- 1400;     // extra attacks are skipped above
MAP_CAP     <- 1450;     // next map attack waits above
MAP_WAIT    <- 8.0;      // longest wait (s)
CLEAN_EVERY <- 5.0;      // dropped weapons removed (boss fight)
BASE_DELAY  <- 5.0;      // round start: entities alive at this time are kept at round end

N_EDICT    <- 0;         // living edicts
EFF        <- 0;         // living + freed in the last second (a freed edict is locked for 1 s)
RESERVED   <- 0;
LAST_CLEAN <- 0.0;
ACTIVE     <- false;
EXTREME    <- false;
PREV       <- {};
NEWS       <- [0, 0, 0, 0];
TICKN      <- 0;
WAIT_T     <- 0.0;
BASE       <- null;      // entindex -> handle at round start
OVER       <- false;
OVER_N     <- 0;

COST <- { over1 = 110, over2 = 110, over3 = 110, ring = 70, tornado = 32, tornado2 = 64, rez = 32, npc = 12 };

// boss attacks and NPCs, removed by name at round end
ATTACKS <- ["kml", "try", "fsq", "pads", "rez", "jlk", "hze", "hwx", "abxz", "sklm", "mze", "bry", "brpz", "stack", "nvb",
	"zx_", "laser_", "wq_", "golem_", "urkul_", "extr_fb_", "extr_vl_"];

// never removed: kept by the game between rounds (map progress), teleports, players
KEEP <- {};
foreach (c in ["player", "predicted_viewmodel", "viewmodel", "trigger_teleport", "info_teleport_destination", "info_target",
	"func_brush", "func_wall", "func_illusionary", "func_buyzone", "info_player_terrorist", "info_player_counterterrorist",
	"info_map_parameters", "info_ladder", "infodecal", "info_projecteddecal", "move_rope", "keyframe_rope", "point_viewcontrol",
	"env_soundscape", "env_soundscape_proxy", "env_soundscape_triggerable", "trigger_soundscape", "env_sun", "env_wind",
	"env_fog_controller", "shadow_control", "sky_camera", "soundent", "scene_manager", "worldspawn", "cs_gamerules",
	"cs_team_manager", "cs_player_manager"]) KEEP[c] <- true;

function Start()      { ACTIVE = true; PREV = {}; Count(); NEWS = [0, 0, 0, 0]; RESERVED = 0; LAST_CLEAN = 0.0; }
function SetExtreme() { EXTREME = true; }

function Edict(e) { local i = e.entindex(); return i > 0 && i < 2048; }

function Snapshot()
{
	BASE = {};
	for (local e = Entities.First(); e != null; e = Entities.Next(e)) if (Edict(e)) BASE[e.entindex()] <- e;
}

function Count()
{
	local n = 0, freed = 0, cur = {}, junk = [];
	local clean = (Time() - LAST_CLEAN >= CLEAN_EVERY);
	for (local e = Entities.First(); e != null; e = Entities.Next(e))
	{
		if (!Edict(e)) continue;
		n++;
		cur[e.entindex()] <- e;
		// plain weapon on the ground. Items have a button or a sprite attached: never touched
		if (clean && e.GetClassname().find("weapon_") == 0 && e.GetOwner() == null && e.GetMoveParent() == null
			&& e.FirstMoveChild() == null) junk.push(e);
	}
	foreach (i, h in PREV) if (!(i in cur) || cur[i] != h) freed++;
	PREV = cur;
	NEWS[TICKN % 4] = freed;
	TICKN++;
	N_EDICT = n;
	EFF = n + NEWS[0] + NEWS[1] + NEWS[2] + NEWS[3];
	if (clean)
	{
		LAST_CLEAN = Time();
		foreach (w in junk) if (w.IsValid()) w.Kill();
	}
}

function RoundEnd()
{
	if (OVER) return;
	OVER = true;
	Count();
	EntFire("extr_timer_over*", "Disable");
	Sweep();
}

// now, then every second until the restart
function Sweep()
{
	EntFire("phase3_att*", "CancelPending");
	EntFire("extr_a_*", "CancelPending");
	foreach (a in ATTACKS) EntFire(a + "*", "Kill");
	local junk = [];
	for (local e = Entities.First(); e != null; e = Entities.Next(e))
	{
		if (!Edict(e)) continue;
		local c = e.GetClassname();
		if (c == "cs_ragdoll") { junk.push(e); continue; }
		if (c.find("weapon_") == 0)
		{
			if (e.GetOwner() == null && e.GetMoveParent() == null && e.FirstMoveChild() == null) junk.push(e);
			continue;
		}
		// spawned during the round, with a name (map entity), not kept by the game, not carried by a player
		if (BASE == null || e.GetName() == "" || (c in KEEP)) continue;
		local i = e.entindex();
		if ((i in BASE) && BASE[i] == e) continue;
		local r = e;
		for (local p = r.GetMoveParent(); p != null; p = r.GetMoveParent()) r = p;
		if (r.GetClassname() == "player" || r.GetOwner() != null || e.GetOwner() != null) continue;
		junk.push(e);
	}
	foreach (e in junk) if (e.IsValid()) e.Kill();
	if (OVER_N++ < 15) EntFireByHandle(self, "RunScriptCode", "Sweep()", 1.0, null, null);
}

function Think()
{
	if (OVER || !ACTIVE) return 1.0;
	if (Entities.FindByName(null, "phase3_hitbox") == null && TICKN > 40) { ACTIVE = false; return 1.0; }
	Count();
	RESERVED = 0;
	return 0.25;
}

// next map attack (extreme: extr_pick_case, 3 out of 4 from the map list)
function MapNext()
{
	if (OVER) return;
	if (ACTIVE && EFF > MAP_CAP)
	{
		if (WAIT_T == 0.0) WAIT_T = Time();
		if (Time() - WAIT_T < MAP_WAIT)
		{
			EntFireByHandle(self, "RunScriptCode", "MapNext()", 0.5, null, null);
			return;
		}
	}
	WAIT_T = 0.0;
	EntFire(EXTREME ? "extr_pick_case" : "phase3_attack_list", "PickRandomShuffle");
}

function Can(what)
{
	if (OVER) return false;
	local c = COST[what];
	if (EFF + RESERVED + c > CAP) return false;
	RESERVED += c;
	return true;
}

function Over1()    { if (Can("over1"))    EntFire("extr_case_over1", "PickRandomShuffle"); }
function Over2()    { if (Can("over2"))    EntFire("extr_case_over2", "PickRandomShuffle"); }
function Over3()    { if (Can("over3"))    EntFire("extr_case_over3", "PickRandomShuffle"); }
function Ring()     { if (Can("ring"))     EntFire("extr_ring_over", "Trigger"); }
function Tornado()  { if (Can("tornado"))  EntFire("extr_a_tornado", "Trigger"); }
function Tornado2() { if (Can("tornado2")) EntFire("extr_a_tornado2", "Trigger"); }
function Rez()      { if (Can("rez"))      EntFire("phase3_rez_maker*", "ForceSpawn"); }

// fireballs: as many as there is room for, 10 at most (3 edicts each)
function Fireball()
{
	if (OVER) return;
	local n = (CAP - EFF - RESERVED) / 3;
	if (n > 10) n = 10;
	if (n < 1) return;
	RESERVED += n * 3;
	EntFire("extr_fireball", "RunScriptCode", "Wave(" + n + ")");
}

// small random wave during the fight
function FireballRandom()
{
	if (OVER) return;
	local n = RandomInt(5, 8), room = (CAP - EFF - RESERVED) / 3;
	if (n > room) n = room;
	if (n < 1) return;
	RESERVED += n * 3;
	EntFire("extr_fireball", "RunScriptCode", "Wave(" + n + ")");
}

// golem or urkul from the map spawn points of the boss
function Npc(n)
{
	for (local i = 0; i < n; i++)
		if (Can("npc")) EntFire("phase3_npc_maker" + (i % 2 + 1), "ForceSpawn", "", i * 1.5);
}

// one listener per map, aimed at the guard of the current round
::EDICT_GUARD <- self;
if (!("EDICT_GUARD_EV" in getroottable()))
{
	::EDICT_GUARD_EV <- { OnGameEvent_round_end = function(params) {
		if (::EDICT_GUARD != null && ::EDICT_GUARD.IsValid()) ::EDICT_GUARD.GetScriptScope().RoundEnd();
	} };
	__CollectGameEventCallbacks(::EDICT_GUARD_EV);
}

EntFireByHandle(self, "RunScriptCode", "Snapshot()", BASE_DELAY, null, null);
AddThinkToEnt(self, "Think");
