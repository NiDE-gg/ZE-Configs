// pyramid.nut - pyramid item (on redsq_break): players caught inside the block are moved out.

CHECK_TIME  <- 0.1;
SOLID_MASK  <- 0x1400B;

function OnPostSpawn() { EntFireByHandle(self, "RunScriptCode", "Check()", 0.0, null, null); }

function Hull(p, from, to, ign)
{
	local t = { start = from, end = to, hullmin = p.GetBoundingMins(), hullmax = p.GetBoundingMaxs(), mask = SOLID_MASK, ignore = ign };
	TraceHull(t);
	return t;
}

function Free(t) { return t.fraction >= 1.0 && !(("startsolid" in t) && t.startsolid); }

function Inside(p)
{
	local o = p.GetOrigin();
	local t = Hull(p, o, o + Vector(0, 0, 0.1), p);
	return (("startsolid" in t) && t.startsolid) && ("enthit" in t) && t.enthit == self;
}

// nearest free spot around (no wall in between, ground below), else on top of the slope
function PushOut(p)
{
	local o = p.GetOrigin(), c = self.GetOrigin();
	local a0 = atan2(o.y - c.y, o.x - c.x);
	for (local d = 16.0; d <= 416.0; d += 16.0)
		for (local i = 0; i < 16; i++)
		{
			local a = a0 + ((i % 2 == 0) ? 1 : -1) * ((i + 1) / 2) * 0.3926991;
			local q = o + Vector(cos(a) * d, sin(a) * d, 4);
			if (!Free(Hull(p, q, q + Vector(0, 0, 0.1), p))) continue;
			if (Hull(p, o + Vector(0, 0, 4), q, self).fraction < 1.0) continue;
			if (Hull(p, q, q - Vector(0, 0, 80), p).fraction >= 1.0) continue;
			return Move(p, q);
		}
	for (local h = 16.0; h <= 416.0; h += 16.0)
	{
		local q = o + Vector(0, 0, h);
		if (Free(Hull(p, q, q + Vector(0, 0, 0.1), p))) return Move(p, q);
	}
	return false;
}

function Move(p, q)
{
	p.SetAbsOrigin(q);
	p.SetAbsVelocity(Vector(0, 0, 0));
	return true;
}

function Check()
{
	if (self == null || !self.IsValid()) return;
	for (local p = null; (p = Entities.FindByClassname(p, "player")) != null; )
		if (p.IsAlive() && (p.GetOrigin() - self.GetOrigin()).Length() < 520.0 && Inside(p)) PushOut(p);
	EntFireByHandle(self, "RunScriptCode", "Check()", CHECK_TIME, null, null);
}
