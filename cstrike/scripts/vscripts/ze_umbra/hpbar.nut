// hpbar.nut - NPC health bars

if ("HPB_Clear" in getroottable()) ::HPB_Clear();

::HPB <- {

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
	MATERIAL     = "debug/debugvertexcolor.vmt"
	WIDTH        = 0.75
	RIM          = 0.3
	SIDE         = 0.25

	COL_HP       = "150 20 20"
	COL_LAG      = "196 164 84"
	COL_EMPTY    = "20 19 19"
	LAG_HOLD     = 0.9
	LAG_SPEED    = 0.55
	HIDE_AFTER   = 8.0
	DEATH_LINGER = 0.8
	TICK         = 0.05
	SCAN         = 0.25
	MAX_BARS     = 16
	bars   = {}
	maxes  = {}
	seen   = {}
	hits   = {}
	adds   = {}
	hooked = {}
	n      = 0
	hook_t = -1.0
	scan_t = -1.0
	off    = false
	mgr    = null
};

::HPB_World <- function(model, y, x, h)
{
	local a = model.GetAbsAngles().y * 0.0174532925;
	local c = cos(a), s = sin(a);
	return model.GetOrigin() + Vector(c * x - s * y, s * x + c * y, h);
}

::HPB_Point <- function(model, name, y, x, h)
{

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

::HPB_Make <- function(sc, spec, f0)
{
	local H = ::HPB;
	local id = "hpb" + (H.n++) + "_";
	local len = spec.len, h = spec.h;
	local w = ("w" in spec) ? spec.w : H.WIDTH;
	local half = len * 0.5;

	local b = {
		model = sc.MODEL, hitbox = sc.HITBOX, spec = spec, len = len, h = h, f = f0, lag = f0, hold = 0.0,
		last = Time(), shown = false, dead = -1.0, ents = [], faces = [], beams = [] };

	b.ents.push(::HPB_Point(sc.MODEL, id + "r0", -half - H.RIM, 0.0, h));
	b.ents.push(::HPB_Point(sc.MODEL, id + "r1", half + H.RIM, 0.0, h));
	b.beams.push(::HPB_Beam(id + "rim", id + "r0", id + "r1", H.COL_EMPTY, w + 2.0 * H.RIM));
	foreach (k, x in [H.SIDE, -H.SIDE])
	{
		local q = id + k;
		local pf = ::HPB_Point(sc.MODEL, q + "pf", -half + len * f0, x, h);
		local pl = ::HPB_Point(sc.MODEL, q + "pl", -half + len * f0, x, h);
		b.ents.push(::HPB_Point(sc.MODEL, q + "p0", -half, x, h));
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
	foreach (F in b.faces)
	{
		if (F.pf.IsValid()) F.pf.SetAbsOrigin(::HPB_World(b.model, -half + b.len * b.f, F.x, b.h));
		if (F.pl.IsValid()) F.pl.SetAbsOrigin(::HPB_World(b.model, -half + b.len * b.lag, F.x, b.h));
	}
}

::HPB_Spec <- function(sc)
{
	if (!("NAME_PREFIX" in sc) || !(sc.NAME_PREFIX in ::HPB.TYPES)) return null;
	return ::HPB.TYPES[sc.NAME_PREFIX];
}

::HPB_Dead <- function(npc, sc)
{
	if (!npc.IsValid() || sc == null) return true;
	if (sc.MODEL == null || !sc.MODEL.IsValid() || sc.HITBOX == null || !sc.HITBOX.IsValid()) return true;
	return ("STATE" in sc) && ("ST_DEAD" in sc) && sc.STATE == sc.ST_DEAD;
}

::HPB_PerHuman <- function(c)
{
	if (("EXTR_ON" in getroottable()) && ::EXTR_ON) return (c.add * ::EXTR.BOSS_HP + 0.5).tointeger();
	return c.add;
}

::HPB_Life <- function(npc, sc, spec)
{
	if (!("counter" in spec)) return sc.HITBOX.GetHealth();
	local c = spec.counter;
	local adds = (c.trigger in ::HPB.adds) ? ::HPB.adds[c.trigger] : 0;
	local hits = (npc in ::HPB.hits) ? ::HPB.hits[npc] : 0;
	local v = c.start + ::HPB_PerHuman(c) * adds - c.hit * hits;
	return v < 0 ? 0 : v;
}

::HPB_HookHits <- function(npc, sc)
{
	::HPB.hits[npc] <- 0;
	local h = sc.HITBOX;
	h.ValidateScriptScope();
	local hs = h.GetScriptScope();
	hs.HPB_NPC <- npc;
	hs.HPB_Hit <- function() { if (HPB_NPC in ::HPB.hits) ::HPB.hits[HPB_NPC]++; };
	h.ConnectOutput("OnHealthChanged", "HPB_Hit");
}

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

	if (now < H.scan_t) H.scan_t = now;
	if (now - H.scan_t >= H.SCAN && ("KNIGHT_V2" in getroottable()))
	{
		H.scan_t = now;
		foreach (t in [H.maxes, H.seen, H.hits])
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
			if (hp >= H.seen[npc]) continue;
			if (H.bars.len() >= H.MAX_BARS) continue;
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
		if (f < b.f - 0.0001)
		{
			b.f = f; b.hold = now + H.LAG_HOLD; b.last = now; moved = true;
			::HPB_Show(b, true);
		}
		else if (f > b.f + 0.0001)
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
