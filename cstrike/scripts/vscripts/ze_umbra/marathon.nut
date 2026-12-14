// =====================================================================================================================
// marathon.nut — mode marathon de ze_umbra (100 % VScript + Stripper, rien de recompilé, rien à télécharger).
//
// Une seule manche enchaîne : stage 1 -> sa true ending -> stage 2 -> sa true ending. Les livres et les reliques
// n'existent plus : les deux true endings s'ouvrent toutes seules.
//
// Activation : Level_Counter = 5 (le compteur de stage de la map, qui survit aux manches). Il passe à 5 avec le 5e
// bouton de la salle admin, ou dès la première manche si on met "startvalue" "5" dans le Stripper. Les 4 boutons
// d'origine remettent les stages normaux. Hors marathon, ce script ne fait rien du tout.
//
// Passage du stage 1 au stage 2 (MARA_Next) : la map finit normalement un stage en tuant tout le monde. Ici on garde la
// manche, et on remet la map dans l'état d'un début de manche : tout ce que le stage 1 a fait apparaître est supprimé
// (NPC, décor mobile, objets posés), les objets portés sont gardés avec leurs charges, puis le relais d'origine level2_relay démarre le stage 2 comme d'habitude.
// Aucun dégât, aucune sortie de la map modifiée en dehors du marathon.
// =====================================================================================================================

// le moteur garde les info_target d'une manche à l'autre : on supprime le gestionnaire de la manche d'avant
for (local e = null; (e = Entities.FindByName(e, "mara_manager")) != null; ) e.Kill();

::MARA <- {
	// ------------------------------------------------ réglages ------------------------------------------------
	CHECKPOINT    = false     // false : une défaite au stage 2 fait tout recommencer ; true : on reprend au stage 2
	ZOMBIE_DELAY  = 10.0      // avance des humains : les zombies arrivent au stage 2 après ce délai (s)
	ROUND_MINUTES = 60        // temps de manche au départ du marathon, remis à plein à l'arrivée au stage 2 (minutes)
	// ------------------------------------------------ chronologie du passage (s) ------------------------------
	T_CLEAN = 0.2             // suppression du stage 1
	T_ITEMS = 1.0             // pièces des magies zombies refaites à neuf
	T_RELAY = 1.7             // level2_relay ; plus d'une seconde après la suppression : le moteur réutilise les places libérées
	T_MUSIC = 4.0             // la musique du stage 1 baisse (3 s)
	T_TP    = 7.6             // téléportation des humains, juste après level_fade (écran noir), que level2_relay lance à 7,5 s
	// ------------------------------------------------ état (remis à zéro à chaque manche) ---------------------
	active = false
	stage  = 0
	moving = false            // passage en cours ou déjà fait dans cette manche
	perm   = {}               // entités présentes avant le stage 1 : jamais supprimées
	hooks  = {}
	keep   = {}               // objets portés au moment du passage : « n° d'objet + suffixe du template » -> true
	zm_free = []              // magies zombies à faire réapparaître au stage 2
	mgr    = null
};
if (!("MARA_CHECK" in getroottable())) ::MARA_CHECK <- false;      // stage 2 atteint (pour CHECKPOINT, survit aux manches)

// Objets : début des noms de leurs entités. Un objet porté garde toutes ses pièces au passage du stage 2.
::MARA.HUMAN <- [
	["human_icemagic_"], ["human_firemagic_"], ["human_thundermagic_"], ["human_holyheal_"], ["item_wind_", "werty_wind_"],
	["item_spear_"], ["ice_bow_"], ["r_bow_"], ["bow_exp_"], ["barrel_"], ["tghyuj_nade_"], ["hegrenade"],
	["potion_speed_"], ["potion_heal_"], ["ammo_potion", "potion_ammo_", "ammo_equip", "ammo_timer", "ammo_supply"] ];
// Magies zombies : tpl = template de la map ; parts = pièces permanentes, refaites par le point_template mara_<id> du Stripper
::MARA.ZM <- [
	{ id = "zombie_firemagic",   tpl = "template_zombie_firemagic",   parts = ["counter", "filter", "text", "p_start"] }
	{ id = "zombie_icemagic",    tpl = "zombie_icemagic_itemtemp",    parts = ["counter", "filter", "text"] }
	{ id = "zombie_poisonmagic", tpl = "zombie_poisonmagic_itemtemp", parts = ["counter", "filter", "text"] }
	{ id = "zombie_freezemagic", tpl = "zombie_freezemagic_itemtemp", parts = ["filter"] }
	{ id = "zombie_mistmagic",   tpl = "zombie_mistmagic_itemtemp",   parts = ["filter"] } ];
// entités de nos scripts (barres de vie, récompenses, marathon, extrême)
::MARA.KEEP <- [ "npcr_", "hpb", "mara_", "extr_" ];

// --------------------------------------------------------------------------------------------------------- outils
::MARA_Say <- function(txt) { ClientPrint(null, 3, "\x07DFCE34[MARATHON]\x07FFFFFF " + txt); }

::MARA_In <- function(delay, code) { EntFireByHandle(::MARA.mgr, "RunScriptCode", code, delay, null, null); }

::MARA_Players <- function()
{
	local out = [], p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null) if (p.IsValid() && p.IsAlive() && p.GetHealth() > 1) out.push(p);
	return out;
}

// nom donné dans la map (GetName() renvoie la classe pour les armes)
::MARA_Name <- function(e) { return NetProps.GetPropString(e, "m_iName"); }

::MARA_KillName <- function(name) { EntFire(name, "Kill"); }

::MARA_IsOurs <- function(n)
{
	foreach (pre in ::MARA.KEEP) if (n.find(pre) == 0) return true;
	return false;
}

// ajoute une sortie à une entité de la map, une seule fois
::MARA_Wire <- function(ent, output, outs)
{
	foreach (o in outs) EntityOutputs.AddOutput(ent, output, o[0], o[1], o[2], o[3], 1);
}

// retire d'une entité les sorties qui visent « target » (ex. Level_Counter, la nuke de fin de stage)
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

// --------------------------------------------------------------------------------------------------------- début de manche
// appelé par Level_Case (OnCase05), 0,02 s après le début de la manche, avant tout relais de stage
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
	// Zombie:Reloaded termine la manche avec son propre minuteur, réglé sur mp_roundtime : le Stripper le met à 60 dans le
	// logic_auto de la map, pour toutes les manches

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
		// true ending du stage 1 : même relais que les 3 livres ; la map le déclenche à la mort du boss
		EntFire("template_relay_true_ending_s1", "ForceSpawn", "", 1.0);
		EntFire("s1_trueend_counter", "Kill", "", 1.0);
	}
}

// présentation au début de chaque manche marathon : titre à l'écran (style des textes de zone de la map), règles au tchat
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
		// fin de la true ending : plus de victoire (score, nuke, changement de stage), on passe au stage 2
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
		// true ending du stage 2 : les sorties du compteur de reliques, données quand le dernier ascenseur part (45 s après
		// son appel, délai de la map) ; ses entités (template t_s2*) n'apparaissent donc qu'à ce moment-là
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
		// victoire finale : la map termine la manche comme d'habitude, mais on reste en marathon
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

// --------------------------------------------------------------------------------------------------------- stage 1 -> stage 2
::MARA_Next <- function()
{
	local M = ::MARA;
	if (M.moving) return;
	M.moving = true;
	::MARA_CHECK = true;
	// les zombies restent bloqués derrière les portes de fin ; ceux qui réapparaissent attendent dans la salle de départ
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

// objet auquel appartient une entité : [numéro, suffixe &0001 du template] ou null
::MARA_ItemOf <- function(n)
{
	local i = n.find("&"), suf = "";
	if (i != null) { suf = n.slice(i); n = n.slice(0, i); }
	foreach (k, pres in ::MARA.HUMAN) foreach (pre in pres) if (n.find(pre) == 0) return "h" + k + suf;
	foreach (z in ::MARA.ZM) if (n.find(z.id + "_") == 0) return z.id;
	return null;
}

// objet d'une arme : le jeu efface son nom au ramassage, on le lit donc aussi sur ses pièces attachées (bouton, modèle…)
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

// Inventaire au moment du passage. Objets humains : gardés s'ils sont portés, sinon perdus (aucun ne réapparaît au
// stage 2). Magies zombies : gardées si un zombie la porte et qu'il lui reste des charges (la map supprime le filtre
// quand elle est épuisée) ; les autres réapparaîtront au stage 2.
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
		// le nom du joueur sert de clé à son objet : on ne le remet à zéro que s'il n'en porte pas
		if (!holder) EntFireByHandle(p, "AddOutput", "targetname Defaultname", 0.1, null, null);
		EntFireByHandle(p, "AddOutput", "gravity 1", 0.1, null, null);
		EntFireByHandle(p, "SetDamageFilter", "", 0.1, null, null);
	}
	foreach (z in M.ZM) if (!(z.id in M.keep)) M.zm_free.push(z);
}

// Supprime tout ce que le stage 1 a fait apparaître : entité nommée, absente au début de la manche, qui n'est pas la
// pièce d'un objet porté. Les entités t_s1_* (portes de fin, salle du boss) ne partent qu'une fois les zombies téléportés à leur tour.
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
			// arme portée : jamais touchée ; arme au sol : supprimée si c'est un objet de la map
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

// sécurité : un zombie sans couteau en retrouve un
::MARA_Knives <- function()
{
	foreach (p in ::MARA_Players())
	{
		local ok = false;
		foreach (w in ::MARA_Weapons(p)) if (w.GetClassname() == "weapon_knife") { ok = true; break; }
		if (!ok) SpawnEntityFromTable("weapon_knife", { origin = p.GetOrigin() + Vector(0, 0, 8) });
	}
}

// pièces permanentes à neuf pour les magies zombies qui vont réapparaître
::MARA_Refresh <- function()
{
	foreach (z in ::MARA.zm_free) EntFire("mara_" + z.id, "ForceSpawn");
}

// même tirage que la map (s2_item_relay_zm), mais seulement pour les magies libres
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
	// la map ouvre ce téléporteur 7 s après son relais : renommé, il attend que les humains aient pris leur avance
	EntFire("s2_tp_spawn", "AddOutput", "targetname mara_tp_spawn", 0.2);
	// objets : aucun objet humain au stage 2 ; magies zombies libres seulement (coffres : comme d'habitude)
	EntFire("s2_item_relay_humans", "Kill", "", 0.2);
	EntFire("s2_item_relay_zm", "Kill", "", 0.2);
	::MARA_In(5.5, "::MARA_ZmItems()");
}

// ROUND_MINUTES au compteur à partir de maintenant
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

// deux téléporteurs : mara_tp_zm (Stripper, toute la zone de fin de la true ending 1) et celui de la salle de départ
::MARA_Zombies <- function()
{
	EntFire("mara_tp_zm", "Enable");
	EntFire("mara_tp_spawn", "Enable");
	::MARA_In(1.0, "::MARA_Late()");
}

// sécurité : un zombie resté ailleurs dans le stage 1 (hors des deux téléporteurs) est envoyé au stage 2
::MARA_Late <- function()
{
	local d = Entities.FindByName(null, "stage2_dest_spawn");
	if (d == null) return;
	foreach (p in ::MARA_Players())
		if (p.GetTeam() == 2 && (p.GetOrigin() - d.GetOrigin()).Length() > 5000.0)
			p.Teleport(true, d.GetOrigin(), true, d.GetAbsAngles(), true, Vector(0, 0, 0));
}

printl("[marathon] pret");
