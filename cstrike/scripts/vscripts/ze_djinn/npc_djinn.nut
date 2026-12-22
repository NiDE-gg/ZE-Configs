// npc_djinn.nut - ze_djinn part shared by golem and urkul, on top of npc_v2_core.nut.

DoIncludeScript("ze_djinn/npc_v2_core", this);

// obelisk boss: NPCs spawn inside its hitbox, its parts do not block them
COLLISION_GROUP = 10;
if (::NV2_PREFIXES.find("phase3_") == null) ::NV2_PREFIXES.push("phase3_");

// extreme mode: +20% health, once per NPC
DJ_EXTREME_HP <- 1.2;
DJ_HP_DONE    <- false;
function DjExtreme()
{
	local r = Entities.FindByName(null, "extr_start_relay");
	return r != null && !NetProps.GetPropBool(r, "m_bDisabled");
}

function FindHitboxes()
{
	MODEL = null; HITBOX = null; HITBOXES = []; HB_HEALTH = [];
	local boost = !DJ_HP_DONE && DjExtreme();
	DJ_HP_DONE = true;
	for (local c = self.FirstMoveChild(); c != null; c = c.NextMovePeer())
	{
		local cl = c.GetClassname();
		if (cl == "prop_dynamic") MODEL = c;
		else if (cl.find("func_physbox") == 0)
		{
			if (boost) c.SetHealth((c.GetHealth() * DJ_EXTREME_HP).tointeger());
			HITBOX = c; HITBOXES.push(c); HB_HEALTH.push(c.GetHealth());
		}
	}
	foreach (h in HITBOXES) h.SetCollisionGroup(1);
}

DJ_FADE_DELAY <- 1.0;
DJ_FADE_TIME  <- 2.0;
// death animation and removal by the map; here: stop, then fade out the model
function Death()
{
	if (STATE == ST_DEAD) return;
	SetState(ST_DEAD);
	KILLED = true;
	IS_BROKEN = true;
	ENEMY = null;
	self.SetAbsVelocity(Vector(0, 0, 0));
	if (MODEL != null && MODEL.IsValid())
	{
		SetColor(NORMAL_COLOR);
		EntFireByHandle(MODEL, "ClearParent", "", 0, null, null);
		MODEL.KeyValueFromInt("rendermode", 1);
		FadeOutModel(255, 0, DJ_FADE_TIME, 0.05, DJ_FADE_DELAY);
		EntFireByHandle(MODEL, "Kill", "", DJ_FADE_DELAY + DJ_FADE_TIME + 0.1, null, null);
	}
}

// ground: func_clip_vphysics counts as floor, gaps narrower than the NPC are ignored
CLIPS <- null;
function FloorAt(x, y, z, up)
{
	if (CLIPS == null)
	{
		CLIPS = [];
		for (local e = null; (e = Entities.FindByClassname(e, "func_clip_vphysics")) != null; )
			CLIPS.push([e.GetOrigin() + e.GetBoundingMins() + Vector(1, 1, 1), e.GetOrigin() + e.GetBoundingMaxs() - Vector(1, 1, 1)]);
	}
	local a = Vector(x, y, z + up), b = Vector(x, y, z - PROBE_DOWN);
	local t = Trace(a, b, MASK_GROUND);
	if (t.fraction <= 0.0 || (("startsolid" in t) && t.startsolid)) return null;
	local fz = (t.fraction < 1.0) ? t.pos.z : -1.0e9;
	foreach (c in CLIPS)
		if (x > c[0].x && x < c[1].x && y > c[0].y && y < c[1].y && a.z > c[1].z && c[1].z > fz) { fz = c[1].z; t.pos = Vector(x, y, fz); }
	if (fz < z - DROP_HEIGHT)
	{
		local w = { start = a, end = b, hullmin = Vector(-16, -16, 0), hullmax = Vector(16, 16, 8), mask = MASK_GROUND, ignore = self };
		TraceHull(w);
		if (w.fraction > 0.0 && w.fraction < 1.0 && !(("startsolid" in w) && w.startsolid))
		{
			local hz = a.z + (b.z - a.z) * w.fraction;
			if (hz > fz && hz <= z + STEP_HEIGHT) { fz = hz; t.pos = Vector(x, y, fz); }
		}
	}
	if (fz < -1.0e8) return null;
	t.fraction = (a.z - fz) / (a.z - b.z);
	return t;
}
