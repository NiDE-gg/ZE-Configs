// Manager for the diddle true ending inside ze_simpsons_extreme_xmas.
// Replaces luffaren/manager_patched.nut for the pasted diddle part: only what that part calls, always in
// extreme mode, with the diddle positions moved to where the part sits in this map.
// Also runs the true ending: TrueEndStart() (laser boss died with all 3 secrets) and TrueEndWin().
// COINS 0/300 (coin_timer, starts disabled) only shows after the true ending teleport.
// Entity: logic_script "manager". Nothing here uses "self" (not there when scripts load on this server).

extreme <- true;
ddicktimeout <- 1.20;
ddickdead <- false;
exev_finalboss_laserticking <- false;
exev_finalboss_lasertickrate <- 0.90;
vaginacount <- 0;
vaginaface_limit <- 4;
babycount <- 0;
babylist <- [];
exev_spawnmakers <- [];
TRUEWIN_DONE <- false;

DD_OFF <- Vector(22576, 2864, 3040);            // diddle position + DD_OFF = position in this map
function D(x, y, z) { return Vector(x, y, z) + DD_OFF; }
function Mgr() { return Entities.FindByName(null, "manager"); }
function Later(code, delay) { EntFire("manager", "RunScriptCode", code, delay); }

// ---------------------------------------------------------------- overlays to everybody
HUMANWIN <- [[0.0,1],[4.0,3],[4.1,1],[4.5,2],[4.6,1],[5.0,2],[5.1,3],[5.15,2],[5.3,1],[5.9,3],[6.0,1],
             [6.5,4],[6.55,3],[6.7,2],[6.8,4],[6.85,3],[6.95,4],[6.98,2]];     // santassination "humans win"
function OverlayAll(mat, delay)
{
	local c = Entities.FindByName(null, "client");
	if (c == null)
		return;
	local p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null)
		EntFireByHandle(c, "Command", "r_screenoverlay " + mat, delay, p, p);
}
function HumanWinOverlay(start)
{
	foreach (f in HUMANWIN)
		OverlayAll("luffaren/humanwin_" + f[1], start + f[0]);
	OverlayAll("\"\"", start + 8.0);      // r_screenoverlay "" = clear (like DjinnzClearAll)
}

// ---------------------------------------------------------------- true ending
function TrueEndStart()
{
	// everyone -> the black boxes (humans and zombies in different boxes, so no infecting) with the win overlay
	EntFire("truth_bb_ct", "Enable", "", 0.0);
	EntFire("truth_bb_t", "Enable", "", 0.0);
	EntFire("santa_mode_timer", "RunScriptCode", "SantaNoFarZ()", 0.0);
	EntFire("thanks_timer", "RunScriptCode", "OverlayHoldAll(9.0)", 0.0);   // events.nut: no Djinnz overlay over it
	HumanWinOverlay(0.0);
	foreach (m in ["music_s1_final", "westersand_bossmusic", "santa_truth", "mini_song"])
		EntFire(m, "Volume", "0", 7.5);
	EntFire("santa_truth_loop", "CancelPending", "", 7.5);
	EntFire("truth_bb_ct", "Disable", "", 7.9);
	EntFire("truth_bb_t", "Disable", "", 7.9);
	EntFire("truth_bbout_ct", "Enable", "", 8.0);      // black boxes -> the diddle area
	EntFire("truth_bbout_t", "Enable", "", 8.0);
	EntFire("trueend_tp_ct", "Enable", "", 8.0);       // humans -> finaletd_extra (they stay on for late ones)
	EntFire("trueend_tp_t", "Enable", "", 8.0);        // zombies (and every respawn) -> finaletd_extra_zstart
	EntFire("extra_music_start", "PlaySound", "", 8.0);
	EntFire("coin_text", "Display", "", 8.0);              // coins only show from the teleport on
	EntFire("coin_timer", "Enable", "", 8.0);
	Later("ExtremeEvent(75);", 8.0);
}

function TrueEndWin()
{
	if (TRUEWIN_DONE)
		return;
	TRUEWIN_DONE = true;
	// the leap of faith teleport puts the humans in the white box (no overlay there), no fog in it
	EntFire("santa_fog", "TurnOff", "", 0.0);
	EntFire("mini_omg", "PlaySound", "", 0.05);
	foreach (m in ["extra_music_win", "extra_music_start", "extra_music_ddbattle", "extra_music_ddstart"])
		EntFire(m, "Volume", "0", 0.0);
	EntFire("music_truth_win", "PlaySound", "", 0.1);        // santassination's truth win song
	EntFire("music_mini_win", "PlaySound", "", 0.1);         // mini win song too
	EntFire("extreme_timer", "RunScriptCode", "ExtremeUnlock()", 0.0);   // beating it counts as beating normal
	Later("TrueWinNuke();", 3.0);
	DisplayServerWinChat();
}
// the humans won: only the zombies die, and again every second (ZR respawns them) until the round is over
TRUEWIN_NUKES <- 0;
function TrueWinNuke()
{
	KillAllT();
	// a trigger_hurt as big as the map (the model of trueend_tp_t), zombies only
	if (TRUEWIN_NUKES == 0 && ("SpawnEntityFromTable" in getroottable()))
	{
		local t = Entities.FindByName(null, "trueend_tp_t");
		if (t != null)
		{
			local o = t.GetOrigin();
			local h = SpawnEntityFromTable("trigger_hurt", { targetname = "trueend_nuke", model = t.GetModelName(),
				origin = o.x + " " + o.y + " " + o.z, spawnflags = "1", damage = "99999", damagecap = "99999", damagetype = "0",
				damagemodel = "0", nodmgforce = "1", filtername = "filter_t", StartDisabled = "1" });
			if (h != null)
				EntFireByHandle(h, "Enable", "", 0.1, null, null);
		}
	}
	TRUEWIN_NUKES++;
	if (TRUEWIN_NUKES < 60)
		Later("TrueWinNuke();", 1.0);
}

// ---------------------------------------------------------------- what the pasted diddle entities call
function DiddleDickBossInit()
{
	ddicktimeout = 1.20;
	ddickdead = false;
	DiddleDickBossTick();
}
function DiddleDickBossTick()
{
	if (ddickdead)
		return;
	EntFire("manager", "CallScriptFunction", "DiddleDickBossTick", 0.10);
	ddicktimeout -= 0.05;
	if (ddicktimeout <= 0)
	{
		EntFire("dd_timer", "Enable", "", 0.00);
		ddicktimeout = 1.20;
	}
	local dc = Entities.FindByName(null, "dd_case");
	if (dc == null || !dc.IsValid())
	{
		foreach (n in ["dd_case_2", "dd_case_3", "dd_case_4"])
			if (Entities.FindByName(null, n) != null)
			{
				EntFire(n, "AddOutput", "targetname dd_case", 0.00);
				break;
			}
	}
}
function DiddleDickBossInitHP()
{
	EntFire("dd_hp", "RunScriptCode", " AddHP(15000,2250); ", 0.00);      // diddle extreme values
}
function DisplayServerWinChat()
{
	foreach (d in [0.00, 0.01, 0.02])
		EntFire("thanks_timer", "RunScriptCode", "MapSay(45)", d);
	foreach (d in [1.00, 1.01, 1.02])
		EntFire("thanks_timer", "RunScriptCode", "MapSay(46)", d);
}
// extra_endpush calls this 27 s after the win: it killed the humans too, so the winners got slain. Zombies only now.
function KillAllButton()
{
	KillAllT();
}
function KillAllT()
{
	local p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null)
		if (p.IsValid() && p.GetTeam() == 2 && p.GetHealth() > 0)
			EntFireByHandle(p, "SetHealth", "-69", 0.00, null, null);
}
function RecodeMeLaserHurt()
{
	if (caller == null || !caller.IsValid())
		return;
	caller.ValidateScriptScope();
	caller.GetScriptScope().Hurt <- function()
	{
		if (activator.GetClassname() != "player")
			return;
		local newhp = (activator.GetHealth() - (fadevalue / 25)).tointeger();
		if (newhp <= 0)
			EntFireByHandle(activator, "SetHealth", "-1", 0.00, null, null);
		else
			EntFireByHandle(activator, "AddOutput", "health " + newhp.tostring(), 0.00, null, null);
	}
}
function TickFinaleTPMover()
{
	EntFire("manager", "CallScriptFunction", "TickFinaleTPMover", 1.00);
	local tp = Entities.FindByName(null, "finaletd_extra_zstart");
	local plat = Entities.FindByName(null, "extra_zombieplatform");
	if (tp != null && plat != null)
		tp.SetOrigin(plat.GetOrigin() + Vector(0, 0, 10));
}
function GiveScoreToMapWinners(amount) {}
function ResetMapBase(x = true) {}
function AddPlayerShopBias(amount, p = null) {}
function DiddleFriendPostCheck() {}
function CurseWallBreakTick() {}                  // breaks diddle shield items; there are none here
function YellowLaserSpawned() {}
function KillShrekFinalRun() { EntFire("X69Xluff_npc_phys2gg*", "Break", "", 0.10); }

function AddVagina()
{
	vaginacount++;
	if (vaginacount > vaginaface_limit && activator != null)
		EntFireByHandle(activator, "FireUser2", "", 0.00, null, null);
}
function RemoveVagina() { vaginacount--; }
function OverrideVaginaFaceHP()
{
	if (caller == null || !caller.IsValid())
		return;
	local add = 0;
	local p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null)
		if (p.GetTeam() == 3)
			add += 10;
	EntFireByHandle(caller, "SetHealth", "" + (100 + add), 0.00, null, null);
}
function SpawnBaby()
{
	babycount++;
	babylist.insert(0, caller);
	EntFire("manager", "CallScriptFunction", "CheckMaxBabies", RandomFloat(0.00, 0.50));
}
function RemoveBaby()
{
	for (local i = 0; i < babylist.len(); i++)
		if (caller == babylist[i])
		{
			babylist.remove(i);
			babycount--;
			break;
		}
}
function CheckMaxBabies()
{
	if (babycount > 4 && babylist.len() > 0 && babylist.top() != null && babylist.top().IsValid())
		EntFireByHandle(babylist.top(), "FireUser3", "", 0.00, null, null);
}
function OverrideBabyFaceHP()
{
	if (caller != null && caller.IsValid())
		EntFireByHandle(caller, "RunScriptCode", "HP_ADD = 5;", 0.00, null, null);
}

// ---------------------------------------------------------------- spawning the NPC templates
function ExevSpawn(template, pos, rot = null, time = 0.0)
{
	if (rot == null)
		rot = Vector(0, 0, 0);
	if (time > 0.0)
	{
		Later(format("ExevSpawn(\"%s\",Vector(%f,%f,%f),Vector(%f,%f,%f));", template, pos.x, pos.y, pos.z, rot.x, rot.y, rot.z), time);
		return;
	}
	local spawner = null;
	foreach (sm in exev_spawnmakers)
		if (sm[0] == template)
			spawner = sm[1];
	if (spawner == null || !spawner.IsValid())
	{
		local tem = Entities.FindByName(null, template);
		if (tem == null || !tem.IsValid() || tem.GetClassname() != "point_template")
			return;
		spawner = Entities.CreateByClassname("env_entity_maker");
		spawner.KeyValueFromString("EntityTemplate", template);
		exev_spawnmakers.push([template, spawner]);
	}
	spawner.SpawnEntityAtLocation(pos, rot);
	try { NetProps.SetPropBool(spawner, "m_bForcePurgeFixedupStrings", true); } catch (e) {}
}

function ExevTickFinalbossLaser()
{
	if (!exev_finalboss_laserticking)
		return;
	EntFire("manager", "CallScriptFunction", "ExevTickFinalbossLaser", exev_finalboss_lasertickrate);
	if (RandomInt(0, 4) == 1)
		EntFire("dd_attack_slash_spawn", "PickRandom", "", 0.00);
	else
		EntFire("dd_attack_upslash_spawn", "PickRandom", "", 0.00);
}

function MoveSlashers()
{
	foreach (n in ["dd_attack_upslash_*", "dd_attack_highslash", "dd_attack_lowslash"])
	{
		local e = null;
		while ((e = Entities.FindByName(e, n)) != null)
		{
			e.SetOrigin(e.GetOrigin() + Vector(0, 3200, 0));
			EntFireByHandle(e, "AddOutput", "angles 0 180 0", 0.00, null, null);
		}
	}
}

// diddle's extreme events for the final part (74/80 do nothing here)
function ExtremeEvent(index)
{
	switch (index)
	{
	case 75:    // entering diddle heaven
		ExevSpawn("s_vaginaface", D(-9190, -7682, 1360));
		break;
	case 76:    // chapel exit doors
		foreach (p in [[-11942,-7746,1660], [-14019,-6677,2872], [-14794,-8486,1784], [-15138,-9941,2765], [-12206,-9837,2128]])
			ExevSpawn("s_vaginaface", D(p[0], p[1], p[2]));
		ExevSpawn("X69Xluff_shrekspawn", D(-14598, -10906, 2631), null, 40.0);
		EntFire("X69Xluff_npc_phys2gg*", "RunScriptCode", " AddHP(15,7); ", 40.55);
		ExevSpawn("blobblaser_tem1", D(-11291, -7753, 1731), null, 17.0);
		break;
	case 77:    // diddledick boss gate
		ExevSpawn("s_curse", D(-14592, -12032, 2592), Vector(0, 90, 0), 30.0);
		break;
	case 78:    // zombies teleport in front of the boss
		for (local i = 1; i <= 6; i++)
			EntFire("dd_hp", "CallScriptFunction", "SpawnZombie", 0.10 * i);
		break;
	case 79:    // boss died: slashes turn around and keep coming until the jump
		MoveSlashers();
		exev_finalboss_laserticking = true;
		EntFire("manager", "CallScriptFunction", "ExevTickFinalbossLaser", 7.00);
		Later("exev_finalboss_laserticking = false;", 25.0);
		for (local s = 19.0; s <= 23.0; s += 1.0)
			ExevSpawn("blobblaser_tem1", D(-14592, -15360, 2048), null, s);
		break;
	}
}
