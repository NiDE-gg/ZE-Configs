// extreme.nut - extreme mode (red button in the admin room)

for (local e = null; (e = Entities.FindByName(e, "extr_manager")) != null; ) e.Kill();

::EXTR <- {

	NPC_HP    = 1.25    // NPC health
	BOSS_HP   = 1.15    // boss health
	DAMAGE    = 1.2    // NPC and boss damage

	FOGS = [    // dist = fog distance, bloom = brightness
		{ map = [185, 180, 155], color = [190, 175, 140], dist = 1600.0, bloom = 1.2 }
		{ map = [108, 103, 103], color = [60, 70, 85],    dist = 1600.0, bloom = 0.0 }
		{ map = [170, 111, 123], color = [60, 70, 85],    dist = 1600.0, bloom = 0.0 }
		{ map = [42, 42, 47],    color = [42, 42, 47],    dist = 0.0,    bloom = 1.0 } ]
	FOG_DRAGONS = 8000.0
	FOG_DIST  = 0.65
	FOG_FARZ  = 20000.0
	BLOOM_MAP = 1.4    // brightness when bloom = 0
	TICK      = 0.2

	NPCS = [ "knight_hitbox", "basalisk_hitbox", "mimic_hitbox", "black_knife_hitbox", "massofsouls_hitbox", "beast_hitbox",
	         "serpentman_hitbox", "monster_physbox" ]

	BOSSES = [
		{ hitbox = "gundyr_Hitbox",         trigger = "t_s1_once_addhp_gundyr" }
		{ hitbox = "vermisanguis_Hitbox",   trigger = "s2_boss_health_add" }
		{ hitbox = "drowned_warden_Hitbox", trigger = "t_s2_boss_health_add" }
		{ hitbox = "x_dragon_Hitbox",       trigger = "t_s2_x_dragon_health_add" } ]

	COUNTERS = [ "s1_skeleton_addhp", "phase2_sk_add_hp", "s1_multiple_andre" ]

	HURTS = [ "knight_", "basalisk_", "qdg_", "mimic_", "black_knife_", "andre_", "massofsouls_", "beast_", "serpentman_", "monster_",
	          "skeleton_guardian_", "phase2_sk_", "xcv_sword_", "hjk_ring_", "jhg_ring_", "mlk_redbeam_", "pwx_", "bmz_beam_", "bhu_skull_",
	          "zmb_beam_", "ankoij_fireblade_", "vermisanguis_", "sdm_vermisanguis_", "gundyr_", "wxc_gundyr_", "drowned_warden_",
	          "mqapwn_drowned_", "x_dragon_", "bone_dragon_", "y_bone_poison_" ]

	mgr  = null
	done = {}
	boss = {}
	dragons = false
	fog  = null
};
if (!("EXTR_SKY" in getroottable())) ::EXTR_SKY <- false;
if (!("EXTR_ON" in getroottable())) ::EXTR_ON <- false;

::EXTR_Say <- function(txt) { ClientPrint(null, 3, "\x07E03C3C[EXTREME]\x07FFFFFF " + txt); }
::EXTR_Name <- function(e) { return NetProps.GetPropString(e, "m_iName"); }

::EXTR_Toggle <- function()
{
	::EXTR_ON = !::EXTR_ON;
	EntFire("cmd", "Command", "say *** ADMIN TURNED EXTREME MODE " + (::EXTR_ON ? "ON" : "OFF") + " ***");
	EntFire("Level_Counter", "SetValue", "1", 0.04);
}

::EXTR_Intro <- function()
{
	local t = SpawnEntityFromTable("game_text", { targetname = "extr_title", message = "E X T R E M E    M O D E",
		x = -1, y = 0.32, color = "224 60 60", color2 = "255 255 255", effect = 0, channel = 4,
		fadein = 0.6, fadeout = 1.5, holdtime = 4, fxtime = 0.1, spawnflags = 1 });
	EntFireByHandle(t, "Display", "", 0.0, null, null);
	EntFireByHandle(t, "Kill", "", 8.0, null, null);
	::EXTR_Say("Enemies and bosses have more health and hit harder");
	::EXTR_Say("The fog is much thicker: stay together!");
	::EXTR_Say("Enemies give\x0740FF3D +50%\x07FFFFFF money, and bosses reward everyone who fought them");
}

::EXTR_Scale <- function(e, k)
{
	local hp = e.GetHealth();
	if (hp > 0) e.SetHealth((hp * k + 0.5).tointeger());
}

::EXTR_Npcs <- function(cls)
{
	local X = ::EXTR, e = null;
	while ((e = Entities.FindByClassname(e, cls)) != null)
	{
		if (e in X.done) continue;
		X.done[e] <- true;
		local n = ::EXTR_Name(e).tolower();
		foreach (pre in X.NPCS) if (n.find(pre) == 0) { ::EXTR_Scale(e, X.NPC_HP); break; }
	}
}

::EXTR_Bosses <- function()
{
	local X = ::EXTR, now = Time();
	foreach (b in X.BOSSES)
	{
		local e = Entities.FindByName(null, b.hitbox);
		if (e == null || (e in X.boss && X.boss[e] < 0.0)) continue;
		if (Entities.FindByName(null, b.trigger) != null) continue;
		if (!(e in X.boss)) X.boss[e] <- now + 0.5;
		else if (now >= X.boss[e]) { ::EXTR_Scale(e, X.BOSS_HP); X.boss[e] = -1.0; }
	}
	foreach (name in X.COUNTERS)
	{
		local e = null;
		while ((e = Entities.FindByName(e, name)) != null)
		{
			if (e in X.done) continue;
			X.done[e] <- true;
			local outs = [];
			for (local i = EntityOutputs.GetNumElements(e, "OnStartTouch") - 1; i >= 0; i--)
			{
				local t = {};
				EntityOutputs.GetOutputTable(e, "OnStartTouch", t, i);
				if (t.input == "Add") outs.push(t);
			}
			foreach (t in outs)
			{
				EntityOutputs.RemoveOutput(e, "OnStartTouch", t.target, t.input, t.parameter);
				EntityOutputs.AddOutput(e, "OnStartTouch", t.target, t.input, (t.parameter.tofloat() * X.BOSS_HP + 0.5).tointeger().tostring(), t.delay, t.times_to_fire);
			}
		}
	}
}

::EXTR_Hurts <- function()
{
	local X = ::EXTR, e = null;
	while ((e = Entities.FindByClassname(e, "trigger_hurt")) != null)
	{
		if (e in X.done) continue;
		X.done[e] <- true;
		local d = NetProps.GetPropFloat(e, "m_flDamage");
		if (d < 5.0 || d > 500.0) continue;
		local n = ::EXTR_Name(e).tolower();
		foreach (pre in X.HURTS) if (n.find(pre) == 0)
		{
			NetProps.SetPropFloat(e, "m_flDamage", d * X.DAMAGE);
			NetProps.SetPropFloat(e, "m_flOriginalDamage", d * X.DAMAGE);
			break;
		}
	}
}

::EXTR_Rgb <- function(c) { return c[0] | (c[1] << 8) | (c[2] << 16); }

::EXTR_SetFog <- function(f, c1, c2, dist)
{
	local W = ::EXTR.fog;
	W.s = 0.0; W.e = dist.tointeger().tofloat(); W.c1 = c1; W.c2 = c2;
	EntFireByHandle(f, "SetStartDist", "0", 0.0, null, null);
	EntFireByHandle(f, "SetEndDist", W.e.tointeger().tostring(), 0.0, null, null);
	EntFireByHandle(f, "SetColor", (c1 & 255) + " " + ((c1 >> 8) & 255) + " " + ((c1 >> 16) & 255), 0.0, null, null);
	EntFireByHandle(f, "SetColorSecondary", (c2 & 255) + " " + ((c2 >> 8) & 255) + " " + ((c2 >> 16) & 255), 0.0, null, null);
}

::EXTR_Fog <- function()
{
	local X = ::EXTR, f = Entities.FindByName(null, "fog");
	if (f == null) return;
	if (NetProps.GetPropFloat(f, "m_fog.farz") != X.FOG_FARZ) EntFireByHandle(f, "SetFarZ", X.FOG_FARZ.tointeger().tostring(), 0.0, null, null);
	local s = NetProps.GetPropFloat(f, "m_fog.start"), e = NetProps.GetPropFloat(f, "m_fog.end");
	local c1 = NetProps.GetPropInt(f, "m_fog.colorPrimary") & 0xFFFFFF, c2 = NetProps.GetPropInt(f, "m_fog.colorSecondary") & 0xFFFFFF;
	if (X.fog == null) X.fog = { s = -1.0, e = -1.0, c1 = -1, c2 = -1 };
	local W = X.fog;
	if (s != W.s || e != W.e || c1 != W.c1 || c2 != W.c2)
	{
		local look = null;
		foreach (t in X.FOGS) if (look == null && (c1 == ::EXTR_Rgb(t.map) || c1 == ::EXTR_Rgb(t.color))) look = t;
		if (look != null && look.dist == 0.0) { W.s = s; W.e = e; W.c1 = c1; W.c2 = c2; }
		else if (look != null) ::EXTR_SetFog(f, ::EXTR_Rgb(look.color), ::EXTR_Rgb(look.color), look.dist);
		else ::EXTR_SetFog(f, c1, c2, e * X.FOG_DIST);
		::EXTR_Bloom(look != null ? look.bloom : 0.0);
	}
	else if (!X.dragons && Entities.FindByName(null, "x_dragon_Hitbox") != null)
	{
		X.dragons = true;
		::EXTR_SetFog(f, W.c1, W.c2, X.FOG_DRAGONS);
	}

	::EXTR_SKY = true;
	local p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null) ::EXTR_SkyFog(p, W.s, W.e, W.c1, W.c2);
}

::EXTR_SkyFog <- function(p, s, e, c1, c2)
{
	local k = "m_Local.m_skybox3d.fog.";
	if (NetProps.GetPropFloat(p, k + "end") == e && NetProps.GetPropInt(p, k + "colorPrimary") == c1) return;
	NetProps.SetPropFloat(p, k + "start", s);
	NetProps.SetPropFloat(p, k + "end", e);
	NetProps.SetPropFloat(p, k + "maxdensity", 1.0);
	NetProps.SetPropInt(p, k + "colorPrimary", c1);
	NetProps.SetPropInt(p, k + "colorSecondary", c2);
}

::EXTR_Bloom <- function(scale)
{
	EntFire("map_tone", "SetBloomScale", (scale > 0.0 ? scale : ::EXTR.BLOOM_MAP).tostring());
}

::EXTR_Think <- function()
{
	::EXTR_Npcs("func_physbox");
	::EXTR_Npcs("func_physbox_multiplayer");
	::EXTR_Bosses();
	::EXTR_Hurts();
	::EXTR_Fog();
	return ::EXTR.TICK;
}

::EXTR_Start <- function()
{
	if (!::EXTR_ON && ::EXTR_SKY)
	{
		::EXTR_SKY = false;
		local p = null;
		while ((p = Entities.FindByClassname(p, "player")) != null) ::EXTR_SkyFog(p, 4750.0, 8750.0, 185 | (180 << 8) | (155 << 16), 155 | (150 << 8) | (125 << 16));
	}
	if (!::EXTR_ON || ::EXTR.mgr != null) return;
	EntFire("extr_sky", "TurnOn");
	::EXTR.mgr = SpawnEntityFromTable("info_target", { targetname = "extr_manager" });
	::EXTR.mgr.ValidateScriptScope();
	::EXTR.mgr.GetScriptScope().EXTR_Tick <- function() { return ::EXTR_Think(); };
	AddThinkToEnt(::EXTR.mgr, "EXTR_Tick");
	EntFireByHandle(::EXTR.mgr, "RunScriptCode", "::EXTR_Intro()", 1.5, null, null);
}

EntFireByHandle(self, "RunScriptCode", "::EXTR_Start()", 0.1, null, null);
