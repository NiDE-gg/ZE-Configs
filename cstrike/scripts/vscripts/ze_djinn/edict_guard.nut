// =====================================================================================================================
// edict_guard.nut — garde-fou des edicts pour le boss bullet hell (ze_djinn, CS:S), mode normal ET extrême
// Le serveur plante quand il ne trouve plus d'edict libre (2048). Un edict libéré n'est réutilisable qu'après 1 s : avec les
// centaines de balles créées et supprimées par seconde, l'usage réel = edicts vivants + edicts supprimés dans la dernière seconde.
// C'est ce qu'on mesure (EFF), toutes les 0,25 s.
//  - attaques de la map : la liste d'attaques passe par ici (extr_gate_case prend le nom phase3_attack_case). Si EFF est trop
//    haut, l'attaque suivante attend (0,5 s par 0,5 s, 8 s au plus). Les attaques elles-mêmes ne changent pas.
//  - attaques en plus du mode extrême : sautées (boules de feu : réduites) si elles feraient passer EFF au-dessus de CAP.
// Armes par terre (sans porteur) supprimées au début du combat puis toutes les 5 s.
// Test en ligne : !forceinput extr_debug Trigger (ou ent_fire extr_debug Trigger)  ->  EFF et pic dans le chat toutes les 5 s
// =====================================================================================================================
CAP      <- 1000;     // attaques en plus : sautées au-dessus
MAP_CAP  <- 1050;     // attaque suivante de la map : attend tant que EFF est au-dessus
// tests locaux 31 joueurs : seuils 1000/950 -> pic réel 1737 ; 900/850 -> 1782-1834. Les crashs du serveur de test venaient
// d'un blocage de la mise à jour CS:S (pas des edicts) : seuils remontés (17/12), pic visé ~1800-1850 à 64 joueurs
MAP_WAIT <- 8.0;
N_EDICT  <- 0;        // edicts vivants
EFF      <- 0;        // vivants + créés dans la dernière seconde
PEAK     <- 0;
PEAKN    <- 0;        // pic des edicts vivants seuls
RESERVED <- 0;
SKIPPED  <- 0;
WAITS    <- 0;        // attaques de la map retardées (même un peu)
CLEAN    <- false;
CLEAN_EVERY <- 5.0;   // armes par terre supprimées toutes les 5 s pendant le combat
LAST_CLEAN <- 0.0;
CLEANED  <- 0;        // armes par terre supprimées
ACTIVE   <- false;
EXTREME  <- false;
DEBUG    <- false;
PREV     <- {};       // entindex -> handle au dernier compte
NEWS     <- [0, 0, 0, 0];   // supprimés à chacun des 4 derniers comptes
TICKN    <- 0;
WAIT_T   <- 0.0;
LAST_DBG <- 0.0;

COST <- {
	over1    = 110,
	over2    = 110,
	over3    = 110,
	ring     = 70,
	tornado  = 32,
	tornado2 = 64,
	rez      = 32,
};

function Count()
{
	local n = 0, freed = 0, cur = {}, junk = [], e = Entities.First();
	CLEAN = (Time() - LAST_CLEAN >= CLEAN_EVERY);
	while (e != null)
	{
		local i = e.entindex();
		if (i > 0 && i < 2048)
		{
			n++;
			cur[i] <- e;
			// arme normale par terre (lâchée par un mort ou un infecté) : supprimée. Les items (humains et zombies) ont un
			// bouton ou un sprite attaché : jamais touchés, un autre joueur peut les ramasser
			if (CLEAN && e.GetClassname().find("weapon_") == 0 && e.GetOwner() == null && e.GetMoveParent() == null
				&& e.FirstMoveChild() == null) junk.push(e);
		}
		e = Entities.Next(e);
	}
	// supprimés depuis le dernier compte : leur edict reste bloqué 1 s (les créés et encore vivants sont déjà dans n)
	foreach (i, h in PREV) if (!(i in cur) || cur[i] != h) freed++;
	PREV = cur;
	NEWS[TICKN % 4] = freed;
	TICKN++;
	N_EDICT = n;
	EFF = n + NEWS[0] + NEWS[1] + NEWS[2] + NEWS[3];
	if (EFF > PEAK) { PEAK = EFF; if (EFF >= 1000) PEAK_WHAT = Breakdown(cur); }
	if (n > PEAKN) PEAKN = n;
	if (CLEAN)
	{
		LAST_CLEAN = Time();
		foreach (w in junk) if (w.IsValid()) { w.Kill(); CLEANED++; }
	}
}

// au pic : quelles entités sont vivantes (par début de nom, sinon par classe), les 6 plus nombreuses
PEAK_WHAT <- "";
function Breakdown(cur)
{
	local c = {};
	foreach (i, e in cur)
	{
		if (!e.IsValid()) continue;
		local n = e.GetName(), k;
		if (n == "") k = "(" + e.GetClassname() + ")";
		else { local u = n.find("_"); k = (u == null) ? n : n.slice(0, u); }
		if (k in c) c[k]++; else c[k] <- 1;
	}
	local a = [];
	foreach (k, v in c) a.push([v, k]);
	a.sort(function(x, y) { return y[0] - x[0]; });
	local r = "";
	for (local i = 0; i < a.len() && i < 6; i++) r += (i ? ", " : "") + a[i][1] + " " + a[i][0];
	return r;
}

function Start()      { ACTIVE = true; PREV = {}; Count(); NEWS = [0, 0, 0, 0]; RESERVED = 0; PEAK = 0; PEAKN = 0; PEAK_WHAT = ""; WAITS = 0; SKIPPED = 0; CLEANED = 0; LAST_CLEAN = 0.0; }
function SetExtreme() { EXTREME = true; }
function DebugOn()    { DEBUG = true; LAST_DBG = 0.0; Say(ACTIVE ? "ON" : "ON - starts with the obelisk boss"); }

function Think()
{
	if (!ACTIVE) return 1.0;
	if (Entities.FindByName(null, "phase3_hitbox") == null && TICKN > 40) { ACTIVE = false; Say("BOSS OVER - LIVE PEAK " + PEAKN + " | REAL PEAK " + PEAK + " | DELAYED " + WAITS + " | SKIPPED " + SKIPPED + " | WEAPONS REMOVED " + CLEANED + " | AT PEAK: " + (PEAK_WHAT == "" ? "-" : PEAK_WHAT)); printl("[edict_guard] AT PEAK: " + PEAK_WHAT); return 1.0; }
	Count();
	RESERVED = 0;
	if (DEBUG && Time() - LAST_DBG >= 5.0) { LAST_DBG = Time(); Say("LIVE " + N_EDICT + " (PEAK " + PEAKN + ") | REAL " + EFF + " (PEAK " + PEAK + ") | DELAYED " + WAITS + " | SKIPPED " + SKIPPED + " | WEAPONS REMOVED " + CLEANED); }
	return 0.25;
}

function Say(t) { if (DEBUG) EntFire("cmd", "Command", "say [edicts] " + t); }

// attaque suivante de la map (normal : liste de la map ; extrême : extr_pick_case, 3 fois sur 4 la liste de la map)
function MapNext()
{
	if (ACTIVE && EFF > MAP_CAP)
	{
		if (WAIT_T == 0.0) { WAIT_T = Time(); WAITS++; }
		if (Time() - WAIT_T < MAP_WAIT)
		{
			EntFireByHandle(self, "RunScriptCode", "MapNext()", 0.5, null, null);
			return;
		}
		SKIPPED++;
	}
	WAIT_T = 0.0;
	EntFire(EXTREME ? "extr_pick_case" : "phase3_attack_list", "PickRandomShuffle");
}

function Can(what)
{
	local c = COST[what];
	if (EFF + RESERVED + c > CAP)
	{
		SKIPPED++;
		printl("[edict_guard] " + what + " saute : " + EFF);
		return false;
	}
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

// boules de feu : autant qu'il y a de place, 10 au plus (3 edicts chacune)
function Fireball()
{
	local n = (CAP - EFF - RESERVED) / 3;
	if (n > 10) n = 10;
	if (n < 1) { SKIPPED++; return; }
	RESERVED += n * 3;
	EntFire("extr_fireball", "RunScriptCode", "Wave(" + n + ")");
}

AddThinkToEnt(self, "Think");
