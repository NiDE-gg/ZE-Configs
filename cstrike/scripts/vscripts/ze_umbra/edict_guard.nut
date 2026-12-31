// edict_guard.nut - fixes "ED_Alloc: no free edicts" on round restart (engine limit: 2048).
// A freed slot stays locked for 1 s, so the map is cleaned just before the restart instead of during it.

LEAD <- 1.6;       // cleanup, seconds before the restart
DONE <- false;

// kept by the game between rounds, teleports and cameras: never removed
KEEP <- {};
foreach (c in ["worldspawn", "player", "viewmodel", "predicted_viewmodel", "cs_gamerules", "cs_team_manager", "cs_player_manager",
	"ai_network", "ai_hint", "info_node", "info_node_hint", "soundent", "scene_manager",
	"info_target", "info_player_terrorist", "info_player_counterterrorist", "info_map_parameters", "info_ladder",
	"infodecal", "info_projecteddecal", "move_rope", "keyframe_rope", "func_brush", "func_wall", "func_illusionary", "func_buyzone",
	"trigger_teleport", "info_teleport_destination", "point_viewcontrol", "point_camera", "point_devshot_camera",
	"env_soundscape", "env_soundscape_proxy", "env_soundscape_triggerable", "trigger_soundscape", "env_sun", "env_wind",
	"env_fog_controller", "env_tonemap_controller", "shadow_control", "sky_camera"]) KEEP[c] <- true;

// carried by a player, or attached to something kept
function Kept(e)
{
	for (local p = e; p != null; p = p.GetMoveParent())
	{
		if (p.GetClassname() in KEEP) return true;
		local o = p.GetOwner();
		if (o != null && o.IsValid() && o.GetClassname() == "player") return true;
	}
	return false;
}

function Sweep()
{
	if (DONE) return;
	DONE = true;
	local junk = [];
	for (local e = Entities.First(); e != null; e = Entities.Next(e))
	{
		local i = e.entindex();
		if (i > 0 && i < 2048 && e != self && !Kept(e)) junk.push(e);
	}
	foreach (e in junk) if (e.IsValid()) e.Kill();
}

function Plan(delay)
{
	local t = delay - LEAD;
	EntFireByHandle(self, "RunScriptCode", "Sweep()", t > 0.0 ? t : 0.0, null, null);
}

// one listener per map, aimed at the guard of the current round
::UMBRA_GUARD <- self;
::UMBRA_GuardPlan <- function(delay) { if (::UMBRA_GUARD != null && ::UMBRA_GUARD.IsValid()) ::UMBRA_GUARD.GetScriptScope().Plan(delay); }
if (!("UMBRA_GUARD_EV" in getroottable()))
{
	::UMBRA_GUARD_EV <- {
		OnGameEvent_round_end = function(params)
		{
			local d = Convars.GetFloat("mp_round_restart_delay");
			::UMBRA_GuardPlan(d == null ? 5.0 : d);
		}
		OnGameEvent_server_cvar = function(params)
		{
			if (params.cvarname == "mp_restartgame" && params.cvarvalue.tofloat() > 0.0) ::UMBRA_GuardPlan(params.cvarvalue.tofloat());
		}
	};
	__CollectGameEventCallbacks(::UMBRA_GUARD_EV);
}
