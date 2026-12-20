// =====================================================================================================================
// pyramid.nut — objet pyramide de ze_djinn (CS:S), sur redsq_break
// La pyramide est un bloc plein de 640 u qui apparaît devant le porteur : tout joueur pris dedans restait coincé jusqu'à ce
// qu'elle casse. Ce script sort ces joueurs par le plus court chemin (sans traverser un mur), ou les pose sur la pente.
// Vie, durée (7 s), recharge : toujours celles de la map.
// =====================================================================================================================
CHECK_TIME  <- 0.1;
SOLID_MASK  <- 0x1400B;        // ce qui arrête un joueur, sans les autres joueurs
FREED       <- 0;              // nombre de joueurs sortis (diagnostic)

function OnPostSpawn() { EntFireByHandle(self, "RunScriptCode", "Check()", 0.0, null, null); }

function Hull(p, from, to, ign)
{
	local t = { start = from, end = to, hullmin = p.GetBoundingMins(), hullmax = p.GetBoundingMaxs(), mask = SOLID_MASK, ignore = ign };
	TraceHull(t);
	return t;
}

function Free(t) { return t.fraction >= 1.0 && !(("startsolid" in t) && t.startsolid); }

// le joueur est-il dans la pyramide (et pas seulement contre elle) ?
function Inside(p)
{
	local o = p.GetOrigin();
	local t = Hull(p, o, o + Vector(0, 0, 0.1), p);
	return (("startsolid" in t) && t.startsolid) && ("enthit" in t) && t.enthit == self;
}

function PushOut(p)
{
	local o = p.GetOrigin(), c = self.GetOrigin();
	local a0 = atan2(o.y - c.y, o.x - c.x);                   // vers l'extérieur d'abord
	for (local d = 16.0; d <= 416.0; d += 16.0)
		for (local i = 0; i < 16; i++)
		{
			local a = a0 + ((i % 2 == 0) ? 1 : -1) * ((i + 1) / 2) * 0.3926991;
			local q = o + Vector(cos(a) * d, sin(a) * d, 4);
			if (!Free(Hull(p, q, q + Vector(0, 0, 0.1), p))) continue;
			if (Hull(p, o + Vector(0, 0, 4), q, self).fraction < 1.0) continue;      // un mur entre les deux
			if (Hull(p, q, q - Vector(0, 0, 80), p).fraction >= 1.0) continue;       // pas de sol : il tomberait
			return Move(p, q);
		}
	// aucune place autour : posé sur la pente, il glisse tout seul vers le bas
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
	FREED++;
	return true;
}

function Check()
{
	if (self == null || !self.IsValid()) return;
	for (local p = null; (p = Entities.FindByClassname(p, "player")) != null; )
		if (p.IsAlive() && (p.GetOrigin() - self.GetOrigin()).Length() < 520.0 && Inside(p)) PushOut(p);
	EntFireByHandle(self, "RunScriptCode", "Check()", CHECK_TIME, null, null);
}
