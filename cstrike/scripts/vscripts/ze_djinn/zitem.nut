// =====================================================================================================================
// zitem.nut — effets des items zombies de ze_djinn (CS:S), sans recompiler ni téléchargement.
// Les items sont faits dans le stripper comme sur ze_umbra (bloc ZOMBIE ITEMS) : couteau flottant posé après la porte 1,
// trigger_once qui passe zm_stripper (player_weaponstrip) au zombie pour qu'il prenne le couteau, func_button + filtre
// de nom pour la touche E, halo env_sprite, recharge faite par les sorties (Lock / Unlock, HideSprite / ShowSprite).
// Ce script ne fait que :
//   - HeldTornado() / HeldFireball() : au ramassage, halo devant et un peu en bas de la vue du porteur (il le suit)
//   - UseTornado() / UseFireball()   : l'effet, lancé dans le sens où regarde le porteur
//   - Think : porteur mort ou couteau disparu -> item et halo retirés (comme sur umbra, l'item est perdu)
//   ZOMBIE TORNADO  : une tornade du boss qui tombe (pièces de template_wq), plus lente et qui pousse moins fort
//   ZOMBIE FIREBALL : la boule de feu du boss de fin (pièces de template_zx), droit devant ; 100 dégâts au passage
//                     (trigger_hurt de 200 par seconde, un coup de 0,5 s) et les humains touchés prennent feu 5 s
// Dégâts : seulement par le trigger_hurt de la map (boule de feu). Le script ne fait aucun dégât lui-même.
// =====================================================================================================================

GLOW_FWD    <- 28.0;          // halo devant le porteur
GLOW_UP     <- 46.0;          // hauteur au-dessus de ses pieds (les yeux sont à 64) : un peu en bas de la vue
GLOW_HELD   <- 0.08;

// tornade : porteur *151, push *150 (160 x 160 x 336), particule 170. La map : vitesse 600, push 400
TW_SPEED    <- 200.0;         // plus lent qu'un humain qui court (250)
TW_PUSH     <- 250;
TW_DIST     <- 1600.0;

// boule de feu : porteur *149, trigger_hurt *148 (cube de 96), particule 230
FB_SPEED    <- 900.0;
FB_DIST     <- 1800.0;
FB_DAMAGE   <- 200;           // valeur du trigger_hurt de la map

SND_USE     <- "djinn/item_use.mp3";
SND_FIRE    <- "ambient/fire/ignite.wav";
PrecacheSound(SND_USE);
PrecacheSound(SND_FIRE);

TYPES <- ["tornado", "fireball"];
HELD <- {};                   // type -> { holder, knife } ; le jeu efface le nom du couteau quand il est ramassé
N <- 0;

function Glow(type)   { return Entities.FindByName(null, "zm_" + type + "_glow"); }
function Holder(type) { return Entities.FindByName(null, "player_zm_" + type); }

// le couteau du porteur (le seul qu'il a : le trigger lui a retiré le sien)
// Pas de NetProps sur m_hMyWeapons : depuis la mise à jour CS:S du 15/12/2026 (build 11345315), les tableaux de
// NetProps renvoient null sans le plugin FixVScriptArrayNetProps. On cherche le couteau dont il est le porteur.
function KnifeOf(p)
{
	for (local w = null; (w = Entities.FindByClassname(w, "weapon_knife")) != null; )
		if (w.GetOwner() == p) return w;
	return null;
}

// nom de porteur ("player_zm_<type>") : un seul joueur l'a ; les autres le perdent (manche d'avant, porteur mort)
function ClearNames(type, keep)
{
	for (local p = null; (p = Entities.FindByName(p, "player_zm_" + type)) != null; )
		if (p != keep) p.KeyValueFromString("targetname", "");
}

// ---------------------------------------------------------------------------------------------------------------------
function Held(type)
{
	local p = Holder(type), g = Glow(type);
	if (p == null) return;
	ClearNames(type, p);
	HELD[type] <- { holder = p, knife = KnifeOf(p), pressed = true };   // pas d'utilisation sur l'appui en cours
	printl("[zitem] " + type + " ramasse par " + p);
	if (g == null) return;
	local a = p.GetAbsAngles().y * 0.0174533;
	EntFireByHandle(g, "ClearParent", "", 0.0, null, null);
	g.SetAbsOrigin(p.GetOrigin() + Vector(cos(a) * GLOW_FWD, sin(a) * GLOW_FWD, GLOW_UP));
	EntFireByHandle(g, "SetParent", "!activator", 0.01, p, null);
	EntFireByHandle(g, "SetScale", GLOW_HELD.tostring(), 0.0, null, null);
}
function HeldTornado()  { Held("tornado"); }
function HeldFireball() { Held("fireball"); }

// toutes les 0,1 s : touche E du porteur (en plus du bouton de la map, qu'il faut viser) et item perdu
function Think()
{
	foreach (type, h in HELD)
	{
		if (h == null) continue;
		local p = h.holder;
		// item perdu seulement si le porteur est mort ou n'est plus zombie (le reste, nom ou couteau, ne compte pas)
		local why = !p.IsValid() ? "porteur parti" : !p.IsAlive() ? "porteur mort" : (p.GetTeam() != 2) ? "porteur plus zombie" : "";
		if (why != "")
		{
			printl("[zitem] " + type + " perdu : " + why);
			if (h.knife != null && h.knife.IsValid() && (!p.IsValid() || h.knife.GetOwner() == p)) h.knife.Kill();
			local g = Glow(type);
			if (g != null) g.Kill();
			EntFire("zm_" + type + "_button", "Kill");
			ClearNames(type, null);
			HELD[type] = null;
			continue;
		}
		if (p.GetName() != "player_zm_" + type) p.KeyValueFromString("targetname", "player_zm_" + type);   // nom remis
		// E : front montant de +use ; la recharge est le verrou du bouton (Lock à l'utilisation, Unlock après)
		local down = (NetProps.GetPropInt(p, "m_nButtons") & 32) != 0;
		if (down && !h.pressed)
		{
			local b = Entities.FindByName(null, "zm_" + type + "_button");
			// entrée Use du bouton, comme un vrai appui : entwatch le voit (recharge affichée, blocage)
			if (b != null && !NetProps.GetPropBool(b, "m_bLocked"))
				EntFireByHandle(b, "Use", "", 0.0, p, p);
		}
		h.pressed = down;
	}
	return 0.1;
}

// ---------------------------------------------------------------------------------------------------------------------
LAST_USE <- {};

function Use(type)
{
	local p = Holder(type);
	if (p == null || !p.IsAlive()) return;
	// bouton de la map et touche E du script peuvent partir sur le même appui : une seule utilisation
	if (type in LAST_USE && Time() - LAST_USE[type] < 1.0) return;
	LAST_USE[type] <- Time();
	if (type == "tornado") Tornado(p);
	else Fireball(p);
}
function UseTornado()  { Use("tornado"); }
function UseFireball() { Use("fireball"); }

function Yaw(p) { return p.EyeAngles().y; }

function Dir(p)
{
	local a = Yaw(p) * 0.0174533;
	return Vector(cos(a), sin(a), 0);
}

// un porteur func_movelinear qui avance dans le sens yaw, avec un trigger et une particule accrochés
function Launch(id, carrier, cpos, trig, tpos, part, ppos, yaw, dist, speed)
{
	local m = SpawnEntityFromTable("func_movelinear", {
		targetname = id + "m", model = carrier, origin = cpos, movedir = "0 " + yaw + " 0",
		movedistance = dist, speed = speed, startposition = 0, spawnflags = 8, rendermode = 10 });
	trig.origin <- tpos;
	local cls = trig.classname;
	delete trig.classname;
	local h = SpawnEntityFromTable(cls, trig);
	local f = SpawnEntityFromTable("info_particle_system", { targetname = id + "p", origin = ppos, effect_name = part, start_active = 1 });
	EntFireByHandle(h, "SetParent", "!activator", 0.0, m, null);
	EntFireByHandle(f, "SetParent", "!activator", 0.0, m, null);
	EntFireByHandle(m, "Open", "", 0.1, null, null);
	local life = dist / speed + 0.5;
	foreach (e in [h, f, m]) EntFireByHandle(e, "Kill", "", life, null, null);
	return m;
}

// tornade : une tornade du boss qui tombe, devant le zombie, qui part dans le sens où il regarde et pousse les humains
// dans ce sens (pushdir en angles monde au spawn : le push ne tourne pas, il garde ce sens)
function Tornado(p)
{
	local pos = p.GetOrigin() + Dir(p) * 64.0 + Vector(0, 0, 8);
	local id = "zitem_tw" + (N++) + "_";
	Launch(id, "*151", pos + Vector(0, 0, 39),
		{ classname = "trigger_push", targetname = id + "h", model = "*150", spawnflags = 1, StartDisabled = 0,
		  filtername = "filter_humans", speed = TW_PUSH, pushdir = "0 " + Yaw(p) + " 0" }, pos + Vector(0, 0, 175),
		"custom_particle_170", pos, Yaw(p), TW_DIST, TW_SPEED);
	EmitSoundOn(SND_USE, p);
}

// boule de feu : droit devant le zombie, à hauteur de poitrine
function Fireball(p)
{
	local pos = p.GetOrigin() + Vector(0, 0, 40) + Dir(p) * 72.0;
	local id = "zitem_fb" + (N++) + "_";
	local m = Launch(id, "*149", pos,
		{ classname = "trigger_hurt", targetname = id + "h", model = "*148", spawnflags = 1, StartDisabled = 0,
		  filtername = "filter_humans", damage = FB_DAMAGE, damagecap = 20, damagetype = 1024, damagemodel = 0, nodmgforce = 0 }, pos,
		"custom_particle_230", pos, Yaw(p), FB_DIST, FB_SPEED);
	// met le feu aux humains touchés, comme les cercles de feu de la map (IgniteLifetime 5)
	local h = Entities.FindByName(null, id + "h");
	if (h != null) EntFireByHandle(h, "AddOutput", "OnStartTouch !activator:IgniteLifetime:5:0:-1", 0.0, null, null);
	EmitSoundOn(SND_FIRE, m);
}

// début de manche : personne ne garde un nom de porteur de la manche d'avant
foreach (type in TYPES) ClearNames(type, null);
AddThinkToEnt(self, "Think");
printl("[zitem] items zombies prets");
