// =====================================================================================================================
// hpbar.nut — barre de vie façon Elden Ring / Dark Souls au-dessus des NPC v2 de ze_umbra.
// Fichier à part : il ne modifie aucun script NPC. Il lit la vie de chaque NPC inscrit dans ::KNIGHT_V2 (registre du
// cœur v2) et dessine au-dessus du modèle :
//     rouge = vie restante | jaune = dégâts récents (reste un instant puis se vide) | anthracite = vie perdue
//     + un contour sombre posé juste derrière
// La barre n'apparaît qu'au premier coup reçu et disparaît après HIDE_AFTER s sans dégât (comme dans Dark Souls).
// Elle est accrochée au modèle : elle le suit et se tourne avec lui (il fait face à sa cible).
// Taille par NPC (TYPES) : hauteur = au-dessus de la tête du modèle (échelle comprise), longueur selon sa largeur.
//
// Vie lue : PV de la hitbox (func_physbox), sauf Andre dont la vie est le math_counter andre_health_count de la map
// (départ 20, +130 par humain qui touche s1_multiple_andre, -10 par coup) : on refait le même compte en écoutant ces
// deux sorties (ajoutées à côté de celles de la map, rien n'est retiré ni modifié).
//
// Lancement : un logic_script ajouté par le stripper (vscripts ze_umbra/hpbar.nut) -> relancé à chaque round.
// Aucun fichier à télécharger : matériau du jeu de base (debug/debugvertexcolor).
// =====================================================================================================================

if ("HPB_Clear" in getroottable()) ::HPB_Clear();

::HPB <- {
	// h = hauteur au-dessus de l'origine du modèle, len = longueur, w = épaisseur (sinon WIDTH)
	TYPES = {
		knight_      = { h = 100.0, len = 72.0 }
		mimic_       = { h = 142.0, len = 76.0 }
		serpentman_  = { h = 114.0, len = 72.0 }
		andre_       = { h = 96.0,  len = 72.0,
		                 counter = { trigger = "s1_multiple_andre", output = "OnStartTouch", start = 20, add = 130, hit = 10 } }
		basalisk_    = { h = 62.0,  len = 80.0 }
		beast_       = { h = 185.0, len = 200.0, w = 1.2 }
		black_knife_ = { h = 100.0, len = 72.0 }
		massofsouls_ = { h = 150.0, len = 130.0, w = 0.95 }
	}
	MATERIAL     = "debug/debugvertexcolor.vmt" // matériau du jeu de base (blanc, opaque, couleur du faisceau) : rien à télécharger
	WIDTH        = 0.75                     // épaisseur par défaut (≈ 2 px à 300 u)
	RIM          = 0.3                      // contour (dépasse de ça de chaque côté)
	RIM_BACK     = 1.0                      // le contour est posé derrière la barre (vu de face, il fait le cadre)
	COL_HP       = "150 20 20"              // rouge Elden Ring
	COL_LAG      = "196 164 84"             // jaune pâle des dégâts récents
	COL_EMPTY    = "28 27 27"               // fond gris anthracite
	COL_RIM      = "7 6 6"                  // contour presque noir
	LAG_HOLD     = 0.9                      // le jaune reste ce temps-là après un coup
	LAG_SPEED    = 0.55                     // puis se vide (fraction de barre par seconde)
	HIDE_AFTER   = 8.0
	DEATH_LINGER = 0.8                      // la barre vide reste ce temps après la mort
	TICK         = 0.05
	bars   = {}                             // npc -> barre affichée
	maxes  = {}                             // npc -> vie max vue
	hits   = {}                             // npc -> coups comptés (NPC à compteur)
	adds   = {}                             // nom du trigger -> nombre de déclenchements comptés
	hooked = {}                             // nom du trigger -> déjà écouté
	n      = 0
	hook_t = -1.0
	mgr    = null
};

// ---------------------------------------------------------------------------------------------------------------------
// position monde d'un point de la barre : y le long de la gauche du modèle (+Y local), x vers l'avant, h de hauteur
::HPB_World <- function(model, y, x, h)
{
	local a = model.GetAbsAngles().y * 0.0174532925;
	local c = cos(a), s = sin(a);
	return model.GetOrigin() + Vector(c * x - s * y, s * x + c * y, h);
}

::HPB_Point <- function(model, name, y, x, h)
{
	// extrémité de faisceau : sprite invisible (envoyé aux clients, donc le faisceau le suit côté client sans saccade).
	// CS:S n'a pas SetParent en VScript -> input SetParent (garde la position monde) ; ensuite SetAbsOrigin suffit
	// pour le déplacer, même parenté.
	local s = SpawnEntityFromTable("env_sprite", {
		targetname = name, model = "sprites/glow01.spr", rendermode = 5, renderamt = 0, scale = 0.01,
		spawnflags = 1, origin = ::HPB_World(model, y, x, h) });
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

::HPB_Make <- function(sc, spec)
{
	local H = ::HPB;
	local id = "hpb" + (H.n++) + "_";
	local len = spec.len, h = spec.h;
	local w = ("w" in spec) ? spec.w : H.WIDTH;
	local half = len * 0.5;
	// le NPC regarde vers +X local : sa droite (-Y) est à gauche pour le joueur en face -> la barre part de -Y
	local p0 = ::HPB_Point(sc.MODEL, id + "p0", -half, 0.0, h);
	local pf = ::HPB_Point(sc.MODEL, id + "pf", half, 0.0, h);
	local pl = ::HPB_Point(sc.MODEL, id + "pl", half, 0.0, h);
	local p1 = ::HPB_Point(sc.MODEL, id + "p1", half, 0.0, h);
	local r0 = ::HPB_Point(sc.MODEL, id + "r0", -half - H.RIM, -H.RIM_BACK, h);
	local r1 = ::HPB_Point(sc.MODEL, id + "r1", half + H.RIM, -H.RIM_BACK, h);
	local b = {
		model = sc.MODEL, hitbox = sc.HITBOX, spec = spec, len = len, h = h, f = 1.0, lag = 1.0, hold = 0.0,
		last = Time(), shown = false, dead = -1.0, ents = [p0, pf, pl, p1, r0, r1], pf = pf, pl = pl, beams = [] };
	// contour derrière (plus large), puis trois morceaux côte à côte devant ; matériau opaque -> la profondeur
	// règle la superposition, pas d'ordre d'affichage aléatoire
	b.beams.push(::HPB_Beam(id + "rim", id + "r0", id + "r1", H.COL_RIM, w + 2.0 * H.RIM));
	b.beams.push(::HPB_Beam(id + "hp",  id + "p0", id + "pf", H.COL_HP, w));
	b.beams.push(::HPB_Beam(id + "lag", id + "pf", id + "pl", H.COL_LAG, w));
	b.beams.push(::HPB_Beam(id + "emp", id + "pl", id + "p1", H.COL_EMPTY, w));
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
	if (b.pf.IsValid()) b.pf.SetAbsOrigin(::HPB_World(b.model, -half + b.len * b.f, 0.0, b.h));
	if (b.pl.IsValid()) b.pl.SetAbsOrigin(::HPB_World(b.model, -half + b.len * b.lag, 0.0, b.h));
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

// vie actuelle : PV de la hitbox, ou compte refait du math_counter (Andre)
::HPB_Life <- function(npc, sc, spec)
{
	if (!("counter" in spec)) return sc.HITBOX.GetHealth();
	local c = spec.counter;
	local adds = (c.trigger in ::HPB.adds) ? ::HPB.adds[c.trigger] : 0;
	local hits = (npc in ::HPB.hits) ? ::HPB.hits[npc] : 0;
	local v = c.start + c.add * adds - c.hit * hits;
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
	local now = Time();
	local dt = H.TICK;

	if (now - H.hook_t > 1.0) { H.hook_t = now; ::HPB_HookAdds(); }

	// NPC inscrits : on note leur vie max ; la barre n'est créée qu'au premier coup (pas d'entités en trop)
	if ("KNIGHT_V2" in getroottable())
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
			if (hp >= H.maxes[npc]) continue;                          // pas encore touché
			H.bars[npc] <- ::HPB_Make(sc, spec);
		}

	local gone = [];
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
		if (b.shown && b.dead < 0.0 && now - b.last > H.HIDE_AFTER && b.lag <= b.f) ::HPB_Show(b, false);
	}
	foreach (npc in gone)
	{
		::HPB_Kill(H.bars[npc]);
		delete H.bars[npc];
		if (npc in H.maxes) delete H.maxes[npc];
		if (npc in H.hits) delete H.hits[npc];
	}
	return H.TICK;
}

::HPB.mgr = SpawnEntityFromTable("info_target", { targetname = "hpb_manager" });
::HPB.mgr.ValidateScriptScope();
::HPB.mgr.GetScriptScope().HPB_Tick <- function() { return ::HPB_Think(); };
AddThinkToEnt(::HPB.mgr, "HPB_Tick");
printl("[hpbar] barres de vie actives (" + ::HPB.TYPES.len() + " types de NPC)");
