// =====================================================================================================================
// hpbar.nut — barre de vie façon Elden Ring / Dark Souls au-dessus des NPC v2 de ze_djinn (copie de celle de ze_umbra).
// Seuls changent : les types de NPC (golem, urkul), le décalage vers l'avant (fx) et le dossier.
// Fichier à part : il ne modifie aucun script NPC. Il lit la vie de chaque NPC inscrit dans ::KNIGHT_V2 (registre du
// cœur v2) et dessine au-dessus du modèle :
//     rouge = vie restante | jaune = dégâts récents (reste un instant puis se vide) | sombre = vie perdue
//     + un contour sombre au milieu, les couleurs posées de chaque côté : même barre vue de devant et de derrière
// La barre n'apparaît qu'au premier coup reçu et disparaît après HIDE_AFTER s sans dégât (comme dans Dark Souls).
// Elle est accrochée au modèle : elle le suit et se tourne avec lui (il fait face à sa cible).
// Cachée = supprimée (aucune entité gardée) ; elle est recréée au coup suivant.
// Taille par NPC (TYPES) : hauteur = au-dessus de la tête du modèle (échelle comprise), longueur selon sa largeur.
//
// Vie lue : PV de la hitbox (func_physbox), sauf Andre dont la vie est le math_counter andre_health_count de la map
// (départ 20, +130 par humain qui touche s1_multiple_andre, -10 par coup) : on refait le même compte en écoutant ces
// deux sorties (ajoutées à côté de celles de la map, rien n'est retiré ni modifié).
//
// Lancement : un logic_script ajouté par le stripper (vscripts ze_djinn/hpbar.nut) -> relancé à chaque round.
// Aucun fichier à télécharger : matériau du jeu de base (debug/debugvertexcolor).
// =====================================================================================================================

if ("HPB_Clear" in getroottable()) ::HPB_Clear();

::HPB <- {
	// h = hauteur au-dessus de l'origine du modèle, len = longueur, w = épaisseur (sinon WIDTH)
	TYPES = {
		// h = hauteur au-dessus de l'origine du modèle ; fx = vers l'avant du modèle (la tête de l'urkul est loin devant son origine)
		golem_       = { h = 360.0, len = 200.0, w = 1.2 }
		urkul_       = { h = 270.0, len = 200.0, w = 1.2, fx = 110.0 }
	}
	MATERIAL     = "debug/debugvertexcolor.vmt" // matériau du jeu de base (blanc, opaque, couleur du faisceau) : rien à télécharger
	WIDTH        = 0.75                     // épaisseur par défaut (≈ 2 px à 300 u)
	RIM          = 0.3                      // contour (dépasse de ça de chaque côté)
	SIDE         = 0.25                     // écart entre le contour (au milieu) et les couleurs, devant et derrière.
	                                        // Plus petit que RIM : même vue d'en dessous, la face arrière ne dépasse pas
	COL_HP       = "150 20 20"              // rouge Elden Ring
	COL_LAG      = "196 164 84"             // jaune pâle des dégâts récents
	COL_EMPTY    = "20 19 19"               // fond sombre : contour et vie perdue
	LAG_HOLD     = 0.9                      // le jaune reste ce temps-là après un coup
	LAG_SPEED    = 0.55                     // puis se vide (fraction de barre par seconde)
	HIDE_AFTER   = 8.0
	DEATH_LINGER = 0.8                      // la barre vide reste ce temps après la mort
	TICK         = 0.05
	SCAN         = 0.25                     // recherche des NPC touchés (s) ; les barres affichées bougent à chaque TICK
	MAX_BARS     = 16                       // barres affichées en même temps (13 entités chacune) : au-delà, pas de nouvelle
	bars   = {}                             // npc -> barre affichée
	maxes  = {}                             // npc -> vie max vue
	seen   = {}                             // npc -> vie au moment où la barre a été cachée (recréée en dessous)
	hits   = {}                             // npc -> coups comptés (NPC à compteur)
	adds   = {}                             // nom du trigger -> nombre de déclenchements comptés
	hooked = {}                             // nom du trigger -> déjà écouté
	n      = 0
	hook_t = -1.0
	scan_t = -1.0
	off    = false                          // round fini : plus de barres jusqu'au prochain round
	mgr    = null
};

// ---------------------------------------------------------------------------------------------------------------------
// position monde d'un point de la barre : y le long de la gauche du modèle (+Y local), x vers l'avant, h de hauteur
::HPB_World <- function(model, y, x, h, fx = 0.0)
{
	x += fx;
	local a = model.GetAbsAngles().y * 0.0174532925;
	local c = cos(a), s = sin(a);
	return model.GetOrigin() + Vector(c * x - s * y, s * x + c * y, h);
}

::HPB_Point <- function(model, name, y, x, h, fx = 0.0)
{
	// extrémité de faisceau : sprite invisible (envoyé aux clients, donc le faisceau le suit côté client sans saccade).
	// CS:S n'a pas SetParent en VScript -> input SetParent (garde la position monde) ; ensuite SetAbsOrigin suffit
	// pour le déplacer, même parenté.
	local s = SpawnEntityFromTable("env_sprite", {
		targetname = name, model = "sprites/glow01.spr", rendermode = 5, renderamt = 0, scale = 0.01,
		spawnflags = 1, origin = ::HPB_World(model, y, x, h, fx) });
	EntFireByHandle(s, "SetParent", "!activator", 0.0, model, null);
	return s;
}

::HPB_Beam <- function(name, a, b, col, w)
{
	return SpawnEntityFromTable("env_beam", {
		targetname = name, LightningStart = a, LightningEnd = b, BoltWidth = w, life = 0,
		NoiseAmplitude = 0, TextureScroll = 0, framerate = 0, damage = 0, Radius = 64, StrikeTime = 0,
		HDRColorScale = 1, renderamt = 255, rendercolor = col, texture = ::HPB.MATERIAL, spawnflags = 0 });
}

::HPB_Make <- function(sc, spec, f0)
{
	local H = ::HPB;
	local id = "hpb" + (H.n++) + "_";
	local len = spec.len, h = spec.h;
	local w = ("w" in spec) ? spec.w : H.WIDTH;
	local half = len * 0.5;
	local fx = ("fx" in spec) ? spec.fx : 0.0;
	// le NPC regarde vers +X local : sa droite (-Y) est à gauche pour le joueur en face -> la barre part de -Y
	local b = {
		model = sc.MODEL, hitbox = sc.HITBOX, spec = spec, len = len, h = h, f = f0, lag = f0, hold = 0.0,
		last = Time(), shown = false, dead = -1.0, ents = [], faces = [], beams = [] };
	// fond sombre au milieu (plus large : il fait le contour ET la partie vide), puis rouge et jaune côte à côte sur
	// chaque face ; matériau opaque -> la profondeur règle la superposition. 13 entités par barre.
	b.ents.push(::HPB_Point(sc.MODEL, id + "r0", -half - H.RIM, 0.0, h, fx));
	b.ents.push(::HPB_Point(sc.MODEL, id + "r1", half + H.RIM, 0.0, h, fx));
	b.beams.push(::HPB_Beam(id + "rim", id + "r0", id + "r1", H.COL_EMPTY, w + 2.0 * H.RIM));
	foreach (k, x in [H.SIDE, -H.SIDE])
	{
		local q = id + k;
		local pf = ::HPB_Point(sc.MODEL, q + "pf", -half + len * f0, x, h, fx);
		local pl = ::HPB_Point(sc.MODEL, q + "pl", -half + len * f0, x, h, fx);
		b.ents.push(::HPB_Point(sc.MODEL, q + "p0", -half, x, h, fx));
		b.ents.push(pf); b.ents.push(pl);
		b.faces.push({ pf = pf, pl = pl, x = x });
		b.beams.push(::HPB_Beam(q + "hp",  q + "p0", q + "pf", H.COL_HP, w));
		b.beams.push(::HPB_Beam(q + "lag", q + "pf", q + "pl", H.COL_LAG, w));
	}
	return b;
}

::HPB_Show <- function(b, on)
{
	if (b.shown == on) return;
	b.shown = on;
	foreach (e in b.beams)
		if (e.IsValid()) EntFireByHandle(e, on ? "TurnOn" : "TurnOff", "", 0.0, null, null);
}

::HPB_Kill <- function(b)
{
	foreach (e in b.beams) if (e.IsValid()) e.Kill();
	foreach (e in b.ents) if (e.IsValid()) e.Kill();
}

::HPB_Place <- function(b)
{
	if (!b.model.IsValid()) return;
	local half = b.len * 0.5;
	local fx = ("fx" in b.spec) ? b.spec.fx : 0.0;
	foreach (F in b.faces)
	{
		if (F.pf.IsValid()) F.pf.SetAbsOrigin(::HPB_World(b.model, -half + b.len * b.f, F.x, b.h, fx));
		if (F.pl.IsValid()) F.pl.SetAbsOrigin(::HPB_World(b.model, -half + b.len * b.lag, F.x, b.h, fx));
	}
}

::HPB_Spec <- function(sc)
{
	if (!("NAME_PREFIX" in sc) || !(sc.NAME_PREFIX in ::HPB.TYPES)) return null;
	return ::HPB.TYPES[sc.NAME_PREFIX];
}

// mort = hitbox cassée / entités supprimées / état DEAD du cœur (IS_BROKEN seul ne suffit pas : la map de Mass of
// Souls le met à true pendant ses attaques att4/att5 pour figer le NPC)
::HPB_Dead <- function(npc, sc)
{
	if (!npc.IsValid() || sc == null) return true;
	if (sc.MODEL == null || !sc.MODEL.IsValid() || sc.HITBOX == null || !sc.HITBOX.IsValid()) return true;
	return ("STATE" in sc) && ("ST_DEAD" in sc) && sc.STATE == sc.ST_DEAD;
}

// vie ajoutée par humain (Andre) : même calcul que extreme.nut quand le mode extrême est actif
::HPB_PerHuman <- function(c)
{
	if (("EXTR_ON" in getroottable()) && ::EXTR_ON) return (c.add * ::EXTR.BOSS_HP + 0.5).tointeger();
	return c.add;
}

// vie actuelle : PV de la hitbox, ou compte refait du math_counter (Andre)
::HPB_Life <- function(npc, sc, spec)
{
	if (!("counter" in spec)) return sc.HITBOX.GetHealth();
	local c = spec.counter;
	local adds = (c.trigger in ::HPB.adds) ? ::HPB.adds[c.trigger] : 0;
	local hits = (npc in ::HPB.hits) ? ::HPB.hits[npc] : 0;
	local v = c.start + ::HPB_PerHuman(c) * adds - c.hit * hits;
	return v < 0 ? 0 : v;
}

// écoute (en plus de la map) les coups sur la hitbox d'un NPC à compteur
::HPB_HookHits <- function(npc, sc)
{
	::HPB.hits[npc] <- 0;
	local h = sc.HITBOX;
	h.ValidateScriptScope();
	local hs = h.GetScriptScope();
	hs.HPB_NPC <- npc;
	hs.HPB_Hit <- function() { if (HPB_NPC in ::HPB.hits) ::HPB.hits[HPB_NPC]++; };   // appelée dans le scope de la hitbox
	h.ConnectOutput("OnHealthChanged", "HPB_Hit");
}

// écoute (en plus de la map) les triggers qui ajoutent de la vie (ex. s1_multiple_andre)
::HPB_HookAdds <- function()
{
	foreach (pre, spec in ::HPB.TYPES)
	{
		if (!("counter" in spec)) continue;
		local c = spec.counter;
		if (c.trigger in ::HPB.hooked) continue;
		local t = Entities.FindByName(null, c.trigger);
		if (t == null) continue;
		::HPB.hooked[c.trigger] <- true;
		if (!(c.trigger in ::HPB.adds)) ::HPB.adds[c.trigger] <- 0;
		t.ValidateScriptScope();
		local ts = t.GetScriptScope();
		ts.HPB_NAME <- c.trigger;
		ts.HPB_Add <- function() { ::HPB.adds[HPB_NAME]++; };
		t.ConnectOutput(c.output, "HPB_Add");
	}
}

::HPB_Clear <- function()
{
	foreach (k, b in ::HPB.bars) ::HPB_Kill(b);
	::HPB.bars = {};
	if (::HPB.mgr != null && ::HPB.mgr.IsValid()) ::HPB.mgr.Kill();
	::HPB.mgr = null;
}

::HPB_Think <- function()
{
	local H = ::HPB;
	if (H.off) return 1.0;
	local now = Time();
	local dt = H.TICK;

	if (now - H.hook_t > 1.0) { H.hook_t = now; ::HPB_HookAdds(); }

	// NPC inscrits : on note leur vie max ; la barre n'est créée qu'au premier coup (pas d'entités en trop)
	if (now < H.scan_t) H.scan_t = now;                                // l'horloge repart à 0 au changement de map
	if (now - H.scan_t >= H.SCAN && ("KNIGHT_V2" in getroottable()))
	{
		H.scan_t = now;
		foreach (t in [H.maxes, H.seen, H.hits])                       // NPC retirés par la map sans barre
		{
			local old = [];
			foreach (k, v in t) if (!k.IsValid()) old.push(k);
			foreach (k in old) delete t[k];
		}
		foreach (npc in ::KNIGHT_V2.list)
		{
			if (npc == null || !npc.IsValid() || (npc in H.bars)) continue;
			local sc = npc.GetScriptScope();
			if (sc == null) continue;
			local spec = ::HPB_Spec(sc);
			if (spec == null || ::HPB_Dead(npc, sc)) continue;
			if (("counter" in spec) && !(npc in H.hits)) ::HPB_HookHits(npc, sc);
			local hp = ::HPB_Life(npc, sc, spec);
			if (!(npc in H.maxes) || hp > H.maxes[npc]) H.maxes[npc] <- hp;
			if (!(npc in H.seen) || hp > H.seen[npc]) H.seen[npc] <- hp;
			if (hp >= H.seen[npc]) continue;                           // pas (re)touché
			if (H.bars.len() >= H.MAX_BARS) continue;                  // plafond d'entités : elle viendra au coup suivant
			H.bars[npc] <- ::HPB_Make(sc, spec, H.seen[npc].tofloat() / H.maxes[npc]);
		}
	}

	local gone = [], hide = [];
	foreach (npc, b in H.bars)
	{
		local sc = npc.IsValid() ? npc.GetScriptScope() : null;
		local f = 0.0;
		if (!::HPB_Dead(npc, sc))
		{
			local hp = ::HPB_Life(npc, sc, b.spec);
			if (hp > H.maxes[npc]) H.maxes[npc] = hp;
			local mx = H.maxes[npc];
			f = (hp <= 0 || mx <= 0) ? 0.0 : hp.tofloat() / mx;
		}
		else if (b.dead < 0.0) b.dead = now;

		if (b.dead >= 0.0 && (now - b.dead > H.DEATH_LINGER || !b.model.IsValid())) { gone.push(npc); continue; }

		local moved = false;
		if (f < b.f - 0.0001)                       // coup reçu
		{
			b.f = f; b.hold = now + H.LAG_HOLD; b.last = now; moved = true;
			::HPB_Show(b, true);
		}
		else if (f > b.f + 0.0001)                  // soin / vie ajoutée
		{
			b.f = f; moved = true;
			if (b.lag < f) b.lag = f;
		}
		if (b.lag > b.f && now >= b.hold)
		{
			b.lag = b.lag - H.LAG_SPEED * dt;
			if (b.lag < b.f) b.lag = b.f;
			moved = true;
		}
		if (moved) ::HPB_Place(b);
		if (b.shown && b.dead < 0.0 && now - b.last > H.HIDE_AFTER && b.lag <= b.f) hide.push(npc);
	}
	foreach (npc in hide)
	{
		local sc = npc.GetScriptScope();
		H.seen[npc] <- ::HPB_Life(npc, sc, H.bars[npc].spec);
		::HPB_Kill(H.bars[npc]);
		delete H.bars[npc];
	}
	foreach (npc in gone)
	{
		::HPB_Kill(H.bars[npc]);
		delete H.bars[npc];
		if (npc in H.maxes) delete H.maxes[npc];
		if (npc in H.hits) delete H.hits[npc];
		if (npc in H.seen) delete H.seen[npc];
	}
	return H.TICK;
}

// Fin de round : toutes les barres sont supprimées tout de suite. Le redémarrage recrée d'un coup toutes les entités de
// la map ; les nôtres sont ainsi libérées plusieurs secondes avant (aucun edict en plus à ce moment-là).
::HPB_RoundEnd <- function()
{
	local H = ::HPB;
	foreach (k, b in H.bars) ::HPB_Kill(b);
	H.bars = {}; H.maxes = {}; H.seen = {}; H.hits = {};
	H.off = true;
}
if (!("HPB_EV_ROUND" in getroottable()))
{
	::HPB_EV_ROUND <- { OnGameEvent_round_end = function(params) { if ("HPB_RoundEnd" in getroottable()) ::HPB_RoundEnd(); } };
	__CollectGameEventCallbacks(::HPB_EV_ROUND);
}

::HPB.mgr = SpawnEntityFromTable("info_target", { targetname = "hpb_manager" });
::HPB.mgr.ValidateScriptScope();
::HPB.mgr.GetScriptScope().HPB_Tick <- function() { return ::HPB_Think(); };
AddThinkToEnt(::HPB.mgr, "HPB_Tick");
printl("[hpbar] barres de vie actives (" + ::HPB.TYPES.len() + " types de NPC)");
