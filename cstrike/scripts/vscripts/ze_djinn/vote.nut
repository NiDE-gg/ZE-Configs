// =====================================================================================================================
// vote.nut — vote du mode extrême de ze_djinn (CS:S), sur extr_vote (logic_relay recréé à chaque manche)
// Un carré au sol dans le coin droit de la salle avant la première porte. Seuls les CT vivants (humains) votent, et il faut
// au moins MIN_PLAYERS joueurs sur le serveur. Tant qu'au moins 60 % des CT vivants sont dans le carré, la barre lumineuse sur le mur au-dessus
// se remplit (FILL s) ; elle redescend quand ils en sortent. Barre pleine = vote gagné : mode extrême tout de suite (même manche)
// et jusqu'au changement de map (pas de retour en arrière). Le vote se ferme quand la porte 1 se referme
// (38 s après son bouton ; les zombies sont téléportés à 43 s). Si le mode est déjà actif (vote gagné avant ou admin), il n'y a pas de vote.
// =====================================================================================================================
CENTER      <- Vector(2600, -4030, -6119);
HALF        <- 110.0;           // demi-côté du carré
HEIGHT      <- 130.0;
TICK        <- 0.1;
FILL        <- 20.0;            // secondes dans le carré pour remplir la barre (assez long contre les trolls)
MIN_PLAYERS <- 20;             // joueurs dans une équipe (humains + zombies)
RATIO       <- 0.6;            // part des CT vivants qui doit être dans le carré
BAR_STEPS   <- 10;              // segments de la barre au mur (2 s chacun)
BAR_STEP    <- -1;
BAR_COL     <- "";
COL_OFF     <- "30 30 30";      // segment éteint (le rayon est additif : sombre = presque invisible)
COL_NO      <- "255 60 60";
COL_YES     <- "60 255 90";
COL_WAIT    <- "160 160 160";
OPEN        <- true;
LAST        <- "";
PROGRESS    <- 0.0;

// appelé par le logic_auto de la map à chaque manche, après le test de l'interrupteur admin
function Start()
{
	// le mode est déjà actif (interrupteur admin, testé par la map à 1,5 s) : pas de vote
	if (IsOn()) { Hide(); return; }
	Update();
}

function IsOn()
{
	local r = Entities.FindByName(null, "extr_start_relay");
	return r != null && !NetProps.GetPropBool(r, "m_bDisabled");
}

function Status() { Say("EXTREME MODE IS " + (IsOn() ? "ON" : "OFF") + " IN THIS ROUND"); }

// [CT vivants dans le carré, CT vivants, joueurs dans une équipe]
function Count()
{
	local inside = 0, total = 0, players = 0;
	for (local p = null; (p = Entities.FindByClassname(p, "player")) != null; )
	{
		local t = p.GetTeam();
		if (t == 2 || t == 3) players++;
		if (t != 3 || !p.IsAlive()) continue;
		total++;
		local d = p.GetOrigin() - CENTER;
		if (fabs(d.x) <= HALF && fabs(d.y) <= HALF && d.z > -16 && d.z < HEIGHT) inside++;
	}
	return [inside, total, players];
}

// votes nécessaires : 60 % des CT vivants, arrondi au-dessus
function Needed(c) { return ceil(c[1] * RATIO - 0.001).tointeger(); }
function Majority(c) { return c[1] > 0 && c[0] >= Needed(c); }

// barre au mur : 10 segments toujours allumés ; ceux du progrès prennent la couleur du vote, les autres restent sombres
// (un env_beam allumé par TurnOn ne s'affichait pas en jeu ; Color marche, comme sur le carré)
function Bar(col)
{
	local n = (PROGRESS * BAR_STEPS).tointeger();
	if (n == BAR_STEP && col == BAR_COL) return;
	for (local k = 0; k < BAR_STEPS; k++)
	{
		local was = (BAR_STEP < 0 || col != BAR_COL) ? null : (k < BAR_STEP);
		if (was == null || was != (k < n)) EntFire("extr_vbar_s" + k, "Color", (k < n) ? col : COL_OFF);
	}
	BAR_STEP = n;
	BAR_COL = col;
}

// une entité par ligne (extr_vote_text, _text2, _text3) : chacune est placée pour que sa ligne soit centrée sur la zone.
// Police à chasse fixe : largeur d'un caractère mesurée en jeu (texte de taille 28 : environ 15,4 u).
TEXT_CX     <- 2600.0;          // centre de la zone de vote
TEXT_CW     <- 15.4;
TEXT_FIX    <- -12.0;           // marge à gauche des lettres
LINES       <- ["", "", ""];
function Line(n, t, col)
{
	local e = Entities.FindByName(null, n == 0 ? "extr_vote_text" : "extr_vote_text" + (n + 1));
	if (e == null) return;
	if (LINES[n] != t)
	{
		LINES[n] = t;
		local o = e.GetOrigin();
		e.SetAbsOrigin(Vector(TEXT_CX - t.len() * TEXT_CW * 0.5 + TEXT_FIX, o.y, o.z));
		EntFireByHandle(e, "SetText", t, 0.0, null, null);
	}
	EntFireByHandle(e, "SetColor", col, 0.0, null, null);
}

function Update()
{
	if (!OPEN) return;
	local c = Count(), t, col;
	if (c[2] < MIN_PLAYERS)
	{
		PROGRESS = 0.0;
		t = ["EXTREME MODE VOTE", "NEEDS AT LEAST " + MIN_PLAYERS + " PLAYERS", "(" + c[2] + " NOW)"];
		col = COL_WAIT;
	}
	else
	{
		local m = Majority(c);
		PROGRESS += (m ? 1.0 : -1.0) * TICK / FILL;
		if (PROGRESS < 0.0) PROGRESS = 0.0;
		if (PROGRESS >= 1.0) { Pass(c); return; }
		t = ["EXTREME MODE VOTE", c[0] + " / " + c[1] + " HUMANS", "NEED " + Needed(c) + "  -  " + (PROGRESS * 100).tointeger() + " %"];
		col = m ? COL_YES : COL_NO;
	}
	Bar(col);
	local key = t[0] + t[1] + t[2] + col;
	if (key != LAST)
	{
		LAST = key;
		for (local n = 0; n < 3; n++) Line(n, t[n], col);
		EntFire("extr_vote_beam*", "Color", col);
	}
	EntFireByHandle(self, "RunScriptCode", "Update()", TICK, null, null);
}

function Announce() { }   // pas de message (sa demande)

function Pass(c)
{
	Hide();
	// valeur gardée par l'interrupteur jusqu'au changement de map (la map la teste au début de chaque manche) ;
	// Test tout de suite : le mode démarre dans cette manche (il ne touche que les boss de fin, encore loin)
	EntFire("extr_branch", "SetValue", "1");
	EntFire("extr_branch", "Test", "", 0.05);
	Say("VOTE PASSED - " + c[0] + " OF " + c[1] + " HUMANS - EXTREME MODE IS ON UNTIL THE MAP CHANGES");
}

function Close()
{
	if (!OPEN) return;
	local c = Count();
	Hide();
	// pas de message à la fin du vote (sa demande)
}

function Hide()
{
	OPEN = false;
	EntFire("extr_vote_text*", "Kill");
	EntFire("extr_vote_beam*", "Kill");
	EntFire("extr_vbar_*", "Kill");
}

function Say(t) { EntFire("cmd", "Command", "say *** " + t + " ***"); }
