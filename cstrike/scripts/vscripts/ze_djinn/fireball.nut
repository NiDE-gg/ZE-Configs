// fireball.nut - obelisk boss: fireballs aimed at where living CTs are running to (map pieces, damage by the map trigger_hurt).
// Start: extr_fireball,RunScriptCode,Wave()

START  <- Vector(1732, 9024, -2600);
FLOOR  <- -3070.0;
SPEED  <- 850.0;
COUNT  <- 10;   // balls per wave, 3 entities each
DAMAGE <- 110;
MISS   <- 300.0;   // spread of the spare balls when fewer CTs than balls
SPREAD <- 0.6;
SOUND  <- "ambient/fire/ignite.wav";
N      <- 0;

PrecacheSound(SOUND);

function Targets()
{
	local t = [];
	for (local p = null; (p = Entities.FindByClassname(p, "player")) != null; )
		if (p.GetTeam() == 3 && p.IsAlive()) t.push(p);
	for (local i = t.len() - 1; i > 0; i--) { local j = RandomInt(0, i); local x = t[i]; t[i] = t[j]; t[j] = x; }
	return t;
}

// n: number of balls (edict_guard gives fewer when edicts are high)
function Wave(n = 10)
{
	local t = Targets();
	if (t.len() == 0) return;
	if (n > COUNT) n = COUNT;
	for (local i = 0; i < n; i++)
	{
		local miss = (i >= t.len()) ? 1 : 0;
		EntFireByHandle(self, "RunScriptCode", "Shoot(" + t[i % t.len()].entindex() + ", " + miss + ")", RandomFloat(0.0, SPREAD), null, null);
	}
}

function Shoot(idx, miss)
{
	local p = EntIndexToHScript(idx);
	if (p == null || !p.IsValid() || !p.IsAlive()) return;
	local aim = p.GetOrigin() + Vector(0, 0, 40), v = p.GetAbsVelocity();
	v.z = 0;
	local pos = aim;
	for (local i = 0; i < 3; i++) aim = pos + v * ((aim - START).Length() / SPEED + 0.05);
	if (miss) { local a = RandomFloat(0.0, 6.283); local r = RandomFloat(100.0, MISS); aim += Vector(cos(a) * r, sin(a) * r, 0); }
	local d = aim - START;
	local len = d.Length();
	if (len < 1.0) return;
	local dist = (d.z < -1.0) ? len * (START.z - FLOOR + 100.0) / (START.z - aim.z) : 2500.0;
	if (dist > 3000.0) dist = 3000.0;
	local yaw = atan2(d.y, d.x) * 57.29578;
	local pitch = -atan2(d.z, sqrt(d.x * d.x + d.y * d.y)) * 57.29578;

	local id = "extr_fb_" + (N++) + "_";
	local m = SpawnEntityFromTable("func_movelinear", {
		targetname = id + "m", model = "*149", origin = START, movedir = pitch + " " + yaw + " 0",
		movedistance = dist, speed = SPEED, startposition = 0, spawnflags = 8, rendermode = 10 });
	local h = SpawnEntityFromTable("trigger_hurt", {
		targetname = id + "h", model = "*148", origin = START, spawnflags = 1, StartDisabled = 0,
		filtername = "filter_humans", damage = DAMAGE, damagecap = 20, damagetype = 1024, damagemodel = 0, nodmgforce = 0 });
	local f = SpawnEntityFromTable("info_particle_system", {
		targetname = id + "p", origin = START, effect_name = "custom_particle_230", start_active = 1 });
	EntFireByHandle(h, "SetParent", "!activator", 0.0, m, null);
	EntFireByHandle(f, "SetParent", "!activator", 0.0, m, null);
	EntFireByHandle(m, "Open", "", 0.05, null, null);
	local life = dist / SPEED + 0.3;
	foreach (e in [h, f, m]) EntFireByHandle(e, "Kill", "", life, null, null);
}
