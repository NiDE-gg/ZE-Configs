// =====================================================================================================================
// extreme.nut — mode extrême de ze_umbra (100 % VScript + Stripper, rien de recompilé, rien à télécharger).
//
// La map normale, en plus dur : NPC et boss avec plus de vie, coups un peu plus forts, brouillard beaucoup plus dense.
// Activation : bouton rouge de la salle admin (un appui = activé, un autre appui = désactivé). Le mode reste actif d'une
// manche à l'autre, sur les deux stages et les true endings ; il peut aussi se combiner au mode marathon.
// Mode coupé : ce script ne fait rien du tout.
//
// Aucun dégât n'est donné par le script : les NPC blessent toujours avec les trigger_hurt de la map, dont on augmente la
// valeur. La vie des boss reste calculée par la map selon le nombre d'humains, puis multipliée.
// =====================================================================================================================

// le moteur garde les info_target d'une manche à l'autre : on supprime le gestionnaire de la manche d'avant, sinon sa
// boucle continue (mode impossible à couper, un gestionnaire de plus à chaque manche)
for (local e = null; (e = Entities.FindByName(e, "extr_manager")) != null; ) e.Kill();

::EXTR <- {
	// ------------------------------------------------ réglages ------------------------------------------------
	NPC_HP    = 1.25          // vie des NPC
	BOSS_HP   = 1.15          // vie des boss et d'Andre
	DAMAGE    = 1.2           // dégâts des NPC et des boss (pièges de la map inchangés)
	// brouillard : reconnu à la couleur que la map vient de poser, remplacé par la nôtre ; opaque à « dist »
	FOGS = [
		{ map = [185, 180, 155], color = [190, 175, 140], dist = 1400.0, bloom = 2.0 }    // stage 1 : brume dorée
		{ map = [108, 103, 103], color = [60, 70, 85],    dist = 1300.0, bloom = 0.0 }    // stage 2 : brume froide
		{ map = [170, 111, 123], color = [60, 70, 85],    dist = 1300.0, bloom = 0.0 }    // stage 2 sous la tombe, true ending 2
		{ map = [42, 42, 47],    color = [42, 42, 47],    dist = 0.0,    bloom = 1.5 } ]  // true ending 1, boss et fin : brouillard noir de la map, inchangé (dist 0)
	FOG_DRAGONS = 8000.0      // combat des deux dragons (true ending 2) : taille de la salle, d'un coin à l'autre (7072 x 3776)
	FOG_DIST  = 0.5           // couleur inconnue : on garde celle de la map, à la moitié de sa distance
	FOG_FARZ  = 20000.0       // la map ne dessine rien après 4000 à 9000 : on voyait le ciel à travers les murs lointains
	BLOOM_MAP = 5.0           // bloom = 0 : brillance des manches normales au stage 2 (map_tone dans le Stripper)
	TICK      = 0.2
	// ------------------------------------------------ entités de la map ---------------------------------------
	// hitbox des NPC (le nom peut être suivi de &0001) : vie multipliée à l'apparition
	NPCS = [ "knight_hitbox", "basalisk_hitbox", "mimic_hitbox", "black_knife_hitbox", "massofsouls_hitbox", "beast_hitbox",
	         "serpentman_hitbox", "monster_physbox" ]
	// boss à hitbox : vie multipliée une fois que la map a ajouté celle de chaque humain (son trigger_once disparaît)
	BOSSES = [
		{ hitbox = "gundyr_Hitbox",         trigger = "t_s1_once_addhp_gundyr" }
		{ hitbox = "vermisanguis_Hitbox",   trigger = "s2_boss_health_add" }
		{ hitbox = "drowned_warden_Hitbox", trigger = "t_s2_boss_health_add" }
		{ hitbox = "x_dragon_Hitbox",       trigger = "t_s2_x_dragon_health_add" } ]
	// le dragon squelette (bone_dragon) et son orbe gardent la vie de la map
	// boss à compteur : on multiplie la vie ajoutée par humain
	COUNTERS = [ "s1_skeleton_addhp", "phase2_sk_add_hp", "s1_multiple_andre" ]
	// trigger_hurt des NPC et des boss (début du nom)
	HURTS = [ "knight_", "basalisk_", "qdg_", "mimic_", "black_knife_", "andre_", "massofsouls_", "beast_", "serpentman_", "monster_",
	          "skeleton_guardian_", "phase2_sk_", "xcv_sword_", "hjk_ring_", "jhg_ring_", "mlk_redbeam_", "pwx_", "bmz_beam_", "bhu_skull_",
	          "zmb_beam_", "ankoij_fireblade_", "vermisanguis_", "sdm_vermisanguis_", "gundyr_", "wxc_gundyr_", "drowned_warden_",
	          "mqapwn_drowned_", "x_dragon_", "bone_dragon_", "y_bone_poison_" ]
	// ------------------------------------------------ état (remis à zéro à chaque manche) ---------------------
	mgr  = null
	done = {}                 // entités déjà renforcées
	boss = {}                 // hitbox de boss -> heure à laquelle sa vie est complète
	dragons = false           // combat des deux dragons commencé
	fog  = null               // dernières valeurs posées par le script
};
if (!("EXTR_SKY" in getroottable())) ::EXTR_SKY <- false;          // brouillard du décor lointain changé sur les joueurs
if (!("EXTR_ON" in getroottable())) ::EXTR_ON <- false;            // survit aux manches, remis à false au changement de map

::EXTR_Say <- function(txt) { ClientPrint(null, 3, "\x07E03C3C[EXTREME]\x07FFFFFF " + txt); }
::EXTR_Name <- function(e) { return NetProps.GetPropString(e, "m_iName"); }      // GetName() renvoie la classe pour les entités sans nom

// bouton admin : change de mode et relance la manche au stage 1 (la sortie du bouton tue les joueurs, comme les autres)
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

// --------------------------------------------------------------------------------------------------------- vie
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
		if (Entities.FindByName(null, b.trigger) != null) continue;      // la map n'a pas encore compté les humains
		if (!(e in X.boss)) X.boss[e] <- now + 0.5;                      // laisse passer ses SetHealth / AddHealth différés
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

// --------------------------------------------------------------------------------------------------------- dégâts
::EXTR_Hurts <- function()
{
	local X = ::EXTR, e = null;
	while ((e = Entities.FindByClassname(e, "trigger_hurt")) != null)
	{
		if (e in X.done) continue;
		X.done[e] <- true;
		local d = NetProps.GetPropFloat(e, "m_flDamage");
		if (d < 5.0 || d > 500.0) continue;                              // ni soins, ni morts instantanées
		local n = ::EXTR_Name(e).tolower();
		foreach (pre in X.HURTS) if (n.find(pre) == 0)
		{
			NetProps.SetPropFloat(e, "m_flDamage", d * X.DAMAGE);
			NetProps.SetPropFloat(e, "m_flOriginalDamage", d * X.DAMAGE);
			break;
		}
	}
}

// --------------------------------------------------------------------------------------------------------- brouillard
::EXTR_Rgb <- function(c) { return c[0] | (c[1] << 8) | (c[2] << 16); }

::EXTR_SetFog <- function(f, c1, c2, dist)
{
	local W = ::EXTR.fog;
	W.s = 0.0; W.e = dist.tointeger().tofloat(); W.c1 = c1; W.c2 = c2;
	EntFireByHandle(f, "SetStartDist", "0", 0.0, null, null);                 // commence dès les yeux du joueur
	EntFireByHandle(f, "SetEndDist", W.e.tointeger().tostring(), 0.0, null, null);
	EntFireByHandle(f, "SetColor", (c1 & 255) + " " + ((c1 >> 8) & 255) + " " + ((c1 >> 16) & 255), 0.0, null, null);
	EntFireByHandle(f, "SetColorSecondary", (c2 & 255) + " " + ((c2 >> 8) & 255) + " " + ((c2 >> 16) & 255), 0.0, null, null);
}

// La map change son brouillard à chaque zone : dès qu'une valeur n'est plus celle qu'on a posée, c'est elle qui vient de
// la changer, et on la remplace à nouveau. Même brouillard pour le décor lointain (skybox 3D).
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
		local look = null;                                               // l'entité garde notre couleur d'une manche à l'autre
		foreach (t in X.FOGS) if (look == null && (c1 == ::EXTR_Rgb(t.map) || c1 == ::EXTR_Rgb(t.color))) look = t;
		if (look != null && look.dist == 0.0) { W.s = s; W.e = e; W.c1 = c1; W.c2 = c2; }      // on ne touche à rien
		else if (look != null) ::EXTR_SetFog(f, ::EXTR_Rgb(look.color), ::EXTR_Rgb(look.color), look.dist);
		else ::EXTR_SetFog(f, c1, c2, e * X.FOG_DIST);
		::EXTR_Bloom(look != null ? look.bloom : 0.0);
	}
	else if (!X.dragons && Entities.FindByName(null, "x_dragon_Hitbox") != null)      // la map ne change pas son brouillard ici
	{
		X.dragons = true;
		::EXTR_SetFog(f, W.c1, W.c2, X.FOG_DRAGONS);
	}
	// décor lointain (skybox 3D) : réglé sur chaque joueur, le moteur le recopie sur lui à son apparition
	::EXTR_SKY = true;
	local p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null) ::EXTR_SkyFog(p, W.s, W.e, W.c1, W.c2);
}

// brouillard du décor lointain d'un joueur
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

// brillance : entité map_tone du Stripper ; scale 0 = BLOOM_MAP
::EXTR_Bloom <- function(scale)
{
	EntFire("map_tone", "SetBloomScale", (scale > 0.0 ? scale : ::EXTR.BLOOM_MAP).tostring());
}

// réglage en direct dans la console : script ::EXTR_Test(rouge, vert, bleu, distance, brillance)
::EXTR_Test <- function(r, g, b, dist, bloom = 0.0)
{
	local f = Entities.FindByName(null, "fog"), c = ::EXTR_Rgb([r, g, b]);
	if (::EXTR.fog == null) return;
	::EXTR_SetFog(f, c, c, dist.tofloat());
	::EXTR_Bloom(bloom.tofloat());
}

// --------------------------------------------------------------------------------------------------------- boucle
::EXTR_Think <- function()
{
	::EXTR_Npcs("func_physbox");                                         // FindByClassname : nom exact
	::EXTR_Npcs("func_physbox_multiplayer");
	::EXTR_Bosses();
	::EXTR_Hurts();
	::EXTR_Fog();
	return ::EXTR.TICK;
}

// lancé par logic_auto à chaque début de manche
::EXTR_Start <- function()
{
	if (!::EXTR_ON && ::EXTR_SKY)                                        // mode coupé : valeurs de la sky_camera de la map
	{
		::EXTR_SKY = false;
		local p = null;
		while ((p = Entities.FindByClassname(p, "player")) != null) ::EXTR_SkyFog(p, 4750.0, 8750.0, 185 | (180 << 8) | (155 << 16), 155 | (150 << 8) | (125 << 16));
	}
	if (!::EXTR_ON || ::EXTR.mgr != null) return;
	EntFire("extr_sky", "TurnOn");                                       // cache les nuages : le brouillard ne peut pas les couvrir
	::EXTR.mgr = SpawnEntityFromTable("info_target", { targetname = "extr_manager" });
	::EXTR.mgr.ValidateScriptScope();
	::EXTR.mgr.GetScriptScope().EXTR_Tick <- function() { return ::EXTR_Think(); };
	AddThinkToEnt(::EXTR.mgr, "EXTR_Tick");
	EntFireByHandle(::EXTR.mgr, "RunScriptCode", "::EXTR_Intro()", 1.5, null, null);
}

EntFireByHandle(self, "RunScriptCode", "::EXTR_Start()", 0.1, null, null);
printl("[extreme] pret, mode " + (::EXTR_ON ? "ACTIF" : "coupe"));
