// pyramid.nut - pyramid item (on redsq_break): spawn straight in front of the holder, never on them. No player is moved.
// The game spawns this block aligned to the map: seen diagonally, its corner covered the holder.

HALF   <- 320.0;   // half size of the base
GAP    <- 68.0;    // holder to the base
HEIGHT <- 200.0;   // feet to the block center

function Place(turn)
{
	local w = Entities.FindByName(null, "human_pyramid_elite");
	local o = (w != null) ? w.GetOwner() : null;
	if (o == null) o = Entities.FindByName(null, "player_human_pyramid");
	if (o == null) o = w;
	if (o == null) return;
	local yaw = o.IsPlayer() ? o.EyeAngles().y : o.GetAbsAngles().y;
	local r = yaw * PI / 180.0, dir = Vector(cos(r), sin(r), 0), side = 1.0;
	if (turn)
	{
		self.SetAbsAngles(QAngle(0, yaw, 0));
		local d = self.GetAbsAngles().y * PI / 180.0 - r;
		if (cos(d) < 0.999) turn = false;
	}
	// not turned: far enough for the map-aligned base
	if (!turn) side = fabs(dir.x) > fabs(dir.y) ? fabs(dir.x) : fabs(dir.y);
	self.SetAbsOrigin(o.GetOrigin() + dir * ((HALF + GAP) / side) + Vector(0, 0, HEIGHT));
}

function OnPostSpawn()
{
	Place(false);
	// the block resets its angles when it spawns: turned right after
	EntFireByHandle(self, "RunScriptCode", "Place(true)", 0.0, null, null);
}
