// vote.nut - extreme mode vote (on extr_vote). 20 players min; 50% of living CTs in the square for 14 s.
// Closed when the first door closes. No vote when the mode is already on.

CENTER      <- Vector(2600, -4030, -6119);
HALF        <- 110.0;
HEIGHT      <- 130.0;
TICK        <- 0.1;
FILL        <- 14.0;   // seconds in the square to fill the bar
MIN_PLAYERS <- 20;   // players in a team (humans + zombies)
RATIO       <- 0.5;   // share of living CTs needed in the square
BAR_STEPS   <- 10;
BAR_STEP    <- -1;
BAR_COL     <- "";
COL_OFF     <- "30 30 30";
COL_NO      <- "255 60 60";
COL_YES     <- "60 255 90";
COL_WAIT    <- "160 160 160";
OPEN        <- true;
LAST        <- "";
// normal round: removed when the vote closes (fewer edicts), back next round
EXTREME_ONLY <- ["extr_fx*", "extr_tornado_maker*", "extr_vl_maker*", "extr_hvn_spot*", "extr_hvn_p*", "extr_hud_text"];
PROGRESS    <- 0.0;

function Start()
{
	if (IsOn()) { Hide(); return; }
	Update();
}

function IsOn()
{
	local r = Entities.FindByName(null, "extr_start_relay");
	return r != null && !NetProps.GetPropBool(r, "m_bDisabled");
}

// [living CTs in the square, living CTs, players in a team]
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

function Needed(c) { return ceil(c[1] * RATIO - 0.001).tointeger(); }
function Majority(c) { return c[1] > 0 && c[0] >= Needed(c); }

// wall bar: 10 segments always on, colored by the progress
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

TEXT_CX     <- 2600.0;
TEXT_CW     <- 15.4;
TEXT_FIX    <- -12.0;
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

// extreme mode starts in this round and stays until the map changes
function Pass(c)
{
	Hide();
	EntFire("extr_branch", "SetValue", "1");
	EntFire("extr_branch", "Test", "", 0.05);
	EntFire("s1_horn_sound", "PlaySound");   // map horn
	Say("VOTE PASSED - " + c[0] + " OF " + c[1] + " HUMANS - EXTREME MODE IS ON UNTIL THE MAP CHANGES");
}

function Close()
{
	if (!IsOn()) foreach (n in EXTREME_ONLY) EntFire(n, "Kill");
	if (OPEN) Hide();
}

function Hide()
{
	OPEN = false;
	EntFire("extr_vote_text*", "Kill");
	EntFire("extr_vote_beam*", "Kill");
	EntFire("extr_vcorner_*", "Kill");
	EntFire("extr_vbar_*", "Kill");
}

function Say(t) { EntFire("cmd", "Command", "say *** " + t + " ***"); }
