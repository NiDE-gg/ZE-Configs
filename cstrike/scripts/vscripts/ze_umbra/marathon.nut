// marathon.nut - marathon mode (gold button in the admin room)

for (local e = null; (e = Entities.FindByName(e, "mara_manager")) != null; ) e.Kill();

::MARA <- {

	CHECKPOINT    = false    // true = restart from stage 2 once it was reached
	ZOMBIE_DELAY  = 10.0    // head start of the humans in stage 2 (s)
	ROUND_MINUTES = 60    // round time (minutes)

	T_CLEAN = 0.2
	T_ITEMS = 1.0
	T_RELAY = 1.7
	T_MUSIC = 4.0
	T_TP    = 7.6

	active = false
	stage  = 0
	moving = false
	perm   = {}
	hooks  = {}
	keep   = {}
	zm_free = []
	mgr    = null
};
if (!("MARA_CHECK" in getroottable())) ::MARA_CHECK <- false;

::MARA.HUMAN <- [
	["human_icemagic_"], ["human_firemagic_"], ["human_thundermagic_"], ["human_holyheal_"], ["item_wind_", "werty_wind_"],
	["item_spear_"], ["ice_bow_"], ["r_bow_"], ["bow_exp_"], ["barrel_"], ["tghyuj_nade_"], ["hegrenade"],
	["potion_speed_"], ["potion_heal_"], ["ammo_potion", "potion_ammo_", "ammo_equip", "ammo_timer", "ammo_supply"] ];

::MARA.ZM <- [
	{ id = "zombie_firemagic",   tpl = "template_zombie_firemagic",   parts = ["counter", "filter", "text", "p_start"] }
	{ id = "zombie_icemagic",    tpl = "zombie_icemagic_itemtemp",    parts = ["counter", "filter", "text"] }
	{ id = "zombie_poisonmagic", tpl = "zombie_poisonmagic_itemtemp", parts = ["counter", "filter", "text"] }
	{ id = "zombie_freezemagic", tpl = "zombie_freezemagic_itemtemp", parts = ["filter"] }
	{ id = "zombie_mistmagic",   tpl = "zombie_mistmagic_itemtemp",   parts = ["filter"] } ];

::MARA.KEEP <- [ "npcr_", "hpb", "mara_", "extr_" ];

::MARA_Say <- function(txt) { ClientPrint(null, 3, "\x07DFCE34[MARATHON]\x07FFFFFF " + txt); }

::MARA_In <- function(delay, code) { EntFireByHandle(::MARA.mgr, "RunScriptCode", code, delay, null, null); }

::MARA_Players <- function()
{
	local out = [], p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null) if (p.IsValid() && p.IsAlive() && p.GetHealth() > 1) out.push(p);
	return out;
}

::MARA_Name <- function(e) { return NetProps.GetPropString(e, "m_iName"); }

::MARA_KillName <- function(name) { EntFire(name, "Kill"); }

::MARA_IsOurs <- function(n)
{
	foreach (pre in ::MARA.KEEP) if (n.find(pre) == 0) return true;
	return false;
}

::MARA_Wire <- function(ent, output, outs)
{
	foreach (o in outs) EntityOutputs.AddOutput(ent, output, o[0], o[1], o[2], o[3], 1);
}

::MARA_Unwire <- function(ent, output, targets)
{
	for (local i = EntityOutputs.GetNumElements(ent, output) - 1; i >= 0; i--)
	{
		local t = {};
		EntityOutputs.GetOutputTable(ent, output, t, i);
		foreach (name in targets)
			if (t.target == name) { EntityOutputs.RemoveOutput(ent, output, t.target, t.input, t.parameter); break; }
	}
}

::MARA_Start <- function()
{
	local M = ::MARA;
	if (M.active) return;
	M.active = true;
	M.mgr = SpawnEntityFromTable("info_target", { targetname = "mara_manager" });
	M.mgr.ValidateScriptScope();
	M.mgr.GetScriptScope().MARA_Tick <- function() { return ::MARA_Think(); };
	for (local e = Entities.First(); e != null; e = Entities.Next(e)) M.perm[e] <- true;
	AddThinkToEnt(M.mgr, "MARA_Tick");
	::MARA_In(1.0, "::MARA_Time()");

	::MARA_In(1.5, "::MARA_Intro()");
	if (M.CHECKPOINT && ::MARA_CHECK)
	{
		M.stage = 2; M.moving = true;
		EntFire("level2_relay", "Trigger");
		::MARA_In(9.0, "::MARA_Say(\"Checkpoint: Stage 2\")");
	}
	else
	{
		M.stage = 1;
		EntFire("level1_relay", "Trigger");

		EntFire("template_relay_true_ending_s1", "ForceSpawn", "", 1.0);
		EntFire("s1_trueend_counter", "Kill", "", 1.0);
	}
}

::MARA.INTRO <- [
	"Play the whole map in one single round:\x07DFCE34 Stage 1\x07FFFFFF >\x07DFCE34 Secret Ending 1\x07FFFFFF >\x07DFCE34 Stage 2\x07FFFFFF >\x07DFCE34 Secret Ending 2",
	"No need to pick up the books or the dragon relics: both secret endings unlock by themselves",
	"Human items do not respawn in Stage 2: keep yours alive until the end!",
	"Enemies give\x0740FF3D +50%\x07FFFFFF money in this mode, and bosses reward everyone who fought them" ];
::MARA_Intro <- function()
{
	local t = SpawnEntityFromTable("game_text", { targetname = "mara_title", message = "M A R A T H O N    M O D E",
		x = -1, y = 0.25, color = "223 206 52", color2 = "255 255 255", effect = 0, channel = 3,
		fadein = 0.6, fadeout = 1.5, holdtime = 4, fxtime = 0.1, spawnflags = 1 });
	EntFireByHandle(t, "Display", "", 0.0, null, null);
	EntFireByHandle(t, "Kill", "", 8.0, null, null);
	for (local i = 0; i < ::MARA.INTRO.len(); i++) ::MARA_In(0.5 + i * 1.0, "::MARA_Say(::MARA.INTRO[" + i + "])");
}

::MARA_Think <- function()
{
	local M = ::MARA;
	if (M.stage == 1)
	{
		foreach (n in ["s1_once_book01", "s1_once_book02", "s1_once_book03", "s1_sprite_book01", "s1_sprite_book02", "s1_sprite_book03"])
			if (Entities.FindByName(null, n) != null) ::MARA_KillName(n);

		local e = Entities.FindByName(null, "t_s1_once_human_win");
		if (e != null && !("s1win" in M.hooks))
		{
			M.hooks.s1win <- true;
			::MARA_Unwire(e, "OnStartTouch", ["Level_Counter", "t_s1_nuke", "t_s1_score"]);
			::MARA_Wire(e, "OnStartTouch", [["mara_manager", "RunScriptCode", "::MARA_Next()", 0.0], ["t_s1_once_zm_win", "Kill", "", 0.0], ["t_s1_nuke", "Kill", "", 0.0]]);
		}
	}
	else if (M.stage == 2)
	{
		foreach (n in ["s2_once_stone01", "s2_once_amber02", "s2_once_flower03", "s2_once_heart04",
		               "s2_sprite_book01", "s2_sprite_book02", "s2_sprite_book03", "s2_sprite_book04"])
			if (Entities.FindByName(null, n) != null) ::MARA_KillName(n);

		local e = Entities.FindByName(null, "s2_once_elevator_end");
		if (e != null && !("s2end" in M.hooks))
		{
			M.hooks.s2end <- true;
			::MARA_Wire(e, "OnStartTouch", [
				["s2_once_win", "Kill", "", 0.0],
				["template_trueending_spawner_s2", "ForceSpawn", "", 45.0],
				["trueend_s2_start_relay", "Trigger", "", 45.04],
				["cmd", "Command", "say ** DRAGONLORDS RUINS AREA UNLOCKED **", 47.0] ]);
		}

		e = Entities.FindByName(null, "t_s2_once_secretwin");
		if (e != null && !("s2win" in M.hooks))
		{
			M.hooks.s2win <- true;
			::MARA_Unwire(e, "OnStartTouch", ["Level_Counter"]);
			::MARA_Wire(e, "OnStartTouch", [["mara_manager", "RunScriptCode", "::MARA_Win()", 1.0]]);
		}
	}
	return 0.5;
}

::MARA_Win <- function()
{
	::MARA_CHECK = false;
	::MARA_Say("Marathon completed!");
}

::MARA_Next <- function()
{
	local M = ::MARA;
	if (M.moving) return;
	M.moving = true;
	::MARA_CHECK = true;

	EntFire("s1_tp_spawn", "Kill");
	EntFire("t_s1_tp_spawn", "Kill");
	::MARA_In(M.T_CLEAN, "::MARA_Clean(false)");
	::MARA_In(M.T_ITEMS, "::MARA_Refresh()");
	::MARA_In(M.T_RELAY, "::MARA_Stage2()");
	for (local i = 0; i < 4; i++) ::MARA_In(M.T_MUSIC + i, "::MARA_Music(" + (6 - i * 2) + ")");
	::MARA_In(M.T_TP, "::MARA_Humans()");
	::MARA_In(M.T_TP + M.ZOMBIE_DELAY, "::MARA_Zombies()");
	::MARA_In(M.T_TP + M.ZOMBIE_DELAY + 2.0, "::MARA_Clean(true)");
}

::MARA_ItemOf <- function(n)
{
	local i = n.find("&"), suf = "";
	if (i != null) { suf = n.slice(i); n = n.slice(0, i); }
	foreach (k, pres in ::MARA.HUMAN) foreach (pre in pres) if (n.find(pre) == 0) return "h" + k + suf;
	foreach (z in ::MARA.ZM) if (n.find(z.id + "_") == 0) return z.id;
	return null;
}

::MARA_ItemOfWeapon <- function(w)
{
	local k = ::MARA_ItemOf(::MARA_Name(w));
	for (local c = w.FirstMoveChild(); k == null && c != null; c = c.NextMovePeer()) k = ::MARA_ItemOf(::MARA_Name(c));
	return k;
}

::MARA_Weapons <- function(p)
{
	local out = [];
	for (local i = 0; i < 48; i++)
	{
		local w = NetProps.GetPropEntityArray(p, "m_hMyWeapons", i);
		if (w != null && w.IsValid()) out.push(w);
	}
	return out;
}

::MARA_Inventory <- function()
{
	local M = ::MARA;
	M.keep = {}; M.zm_free = [];
	foreach (p in ::MARA_Players())
	{
		local holder = false;
		foreach (w in ::MARA_Weapons(p))
		{
			local k = ::MARA_ItemOfWeapon(w);
			if (k == null) continue;
			if (k.find("zombie_") == 0 && (p.GetTeam() != 2 || Entities.FindByName(null, k + "_filter") == null)) continue;
			M.keep[k] <- true;
			holder = true;
		}

		if (!holder) EntFireByHandle(p, "AddOutput", "targetname Defaultname", 0.1, null, null);
		EntFireByHandle(p, "AddOutput", "gravity 1", 0.1, null, null);
		EntFireByHandle(p, "SetDamageFilter", "", 0.1, null, null);
	}
	foreach (z in M.ZM) if (!(z.id in M.keep)) M.zm_free.push(z);
}

::MARA_Clean <- function(all)
{
	local M = ::MARA, dead = [];
	if (!all) ::MARA_Inventory();
	for (local e = Entities.First(); e != null; e = Entities.Next(e))
	{
		if (e in M.perm) continue;
		local n = ::MARA_Name(e), cl = e.GetClassname();
		if (cl == "player") continue;
		if (cl.find("weapon_") == 0)
		{

			local o = e.GetOwner();
			if (o != null && o.IsValid() && o.GetClassname() == "player") continue;
			if (!all && ::MARA_ItemOfWeapon(e) != null) dead.push(e);
			continue;
		}
		if (n == "" || ::MARA_IsOurs(n)) continue;
		if (all ? n.find("t_s1") != 0 : n.find("t_s1") == 0) continue;
		local k = ::MARA_ItemOf(n);
		if (k != null && (k in M.keep)) continue;
		dead.push(e);
	}
	if (!all)
		foreach (z in M.zm_free) foreach (b in z.parts)
		{
			local e = null;
			while ((e = Entities.FindByName(e, z.id + "_" + b)) != null) if (e in M.perm) dead.push(e);
		}
	foreach (e in dead)
	{
		if (e.GetClassname() == "ambient_generic") EntFireByHandle(e, "StopSound", "", 0.0, null, null);
		EntFireByHandle(e, "Kill", "", 0.05, null, null);
	}
	if (all) return;
	EntFire("cmd", "Command", "sv_enablebunnyhopping 1");
	::MARA_In(0.3, "::MARA_Knives()");
}

::MARA_Knives <- function()
{
	foreach (p in ::MARA_Players())
	{
		local ok = false;
		foreach (w in ::MARA_Weapons(p)) if (w.GetClassname() == "weapon_knife") { ok = true; break; }
		if (!ok) SpawnEntityFromTable("weapon_knife", { origin = p.GetOrigin() + Vector(0, 0, 8) });
	}
}

::MARA_Refresh <- function()
{
	foreach (z in ::MARA.zm_free) EntFire("mara_" + z.id, "ForceSpawn");
}

::MARA_ZmItems <- function()
{
	foreach (i, z in ::MARA.zm_free)
	{
		EntFire("item_maker", "AddOutput", "EntityTemplate " + z.tpl, i * 0.1);
		EntFire("s2_location_case_zm", "PickRandomShuffle", "", i * 0.1 + 0.03);
	}
}

::MARA_Music <- function(v)
{
	foreach (n in ["t_s1_end_music", "t_s1_boss_music", "t_s1_music01"]) EntFire(n, "Volume", v.tostring());
}

::MARA_Stage2 <- function()
{
	::MARA.stage = 2;
	EntFire("level2_relay", "Trigger");

	EntFire("s2_tp_spawn", "AddOutput", "targetname mara_tp_spawn", 0.2);

	EntFire("s2_item_relay_humans", "Kill", "", 0.2);
	EntFire("s2_item_relay_zm", "Kill", "", 0.2);
	::MARA_In(5.5, "::MARA_ZmItems()");
}

::MARA_Time <- function()
{
	local g = Entities.FindByClassname(null, "cs_gamerules");
	if (g == null) return;
	local t = (Time() - NetProps.GetPropFloat(g, "cs_gamerules_data.m_fRoundStartTime")).tointeger();
	NetProps.SetPropInt(g, "cs_gamerules_data.m_iRoundTime", (t > 0 ? t : 0) + ::MARA.ROUND_MINUTES * 60);
}

::MARA_Humans <- function()
{
	local M = ::MARA;
	local d = Entities.FindByName(null, "stage2_dest_spawn");
	if (d == null) return;
	foreach (p in ::MARA_Players())
		if (p.GetTeam() == 3) p.Teleport(true, d.GetOrigin(), true, d.GetAbsAngles(), true, Vector(0, 0, 0));
	::MARA_Time();
}

::MARA_Zombies <- function()
{
	EntFire("mara_tp_zm", "Enable");
	EntFire("mara_tp_spawn", "Enable");
	::MARA_In(1.0, "::MARA_Late()");
}

::MARA_Late <- function()
{
	local d = Entities.FindByName(null, "stage2_dest_spawn");
	if (d == null) return;
	foreach (p in ::MARA_Players())
		if (p.GetTeam() == 2 && (p.GetOrigin() - d.GetOrigin()).Length() > 5000.0)
			p.Teleport(true, d.GetOrigin(), true, d.GetAbsAngles(), true, Vector(0, 0, 0));
}
