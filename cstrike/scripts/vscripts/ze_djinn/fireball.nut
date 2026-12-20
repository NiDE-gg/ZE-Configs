// fireball.nut — boules de feu du boss de fin (template_zx), lancées par le boss bullet hell (obélisque) quand il change de phase.
// 10 boules par vague (les maps se jouent à 60) : chacune part d'au-dessus du boss et descend en ligne droite vers un CT vivant
// (visé à l'instant du tir), puis s'enfonce dans le sol. Moins de 10 CT : les boules en trop visent à côté d'eux (jusqu'à 300). Mêmes pièces que la map : brush *149 (porteur), trigger_hurt *148 (cube de 96, filtre humains), particule
// custom_particle_230, sans son (retiré à la demande). Dégâts : trigger_hurt de la map, réglé à DAMAGE (la boule du boss de fin est à 200, celle-ci fait moins mal) :
// le script ne fait aucun dégât lui-même. Rien à télécharger : tout est déjà dans la map.
// Lancement : extr_fireball,RunScriptCode,Wave() (relais de phase du stripper) ; tout porte le nom extr_fb_*.

START  <- Vector(1732, 9024, -2600);   // au-dessus de l'obélisque
FLOOR  <- -3070.0;                     // sol de l'arène
SPEED  <- 600.0;                       // la boule de la map va à 1100 : ici on a le temps de l'esquiver
COUNT  <- 10;                          // boules par vague (3 entités chacune)
DAMAGE <- 100;                         // la boule du boss de fin : 200
MISS   <- 300.0;                       // écart des boules en trop quand il y a moins de COUNT CT
SPREAD <- 0.6;                         // départs étalés sur ce temps (s)
SOUND  <- "ambient/fire/ignite.wav";
N      <- 0;

PrecacheSound(SOUND);

function Targets()
{
	local t = [];
	for (local p = null; (p = Entities.FindByClassname(p, "player")) != null; )
		if (p.GetTeam() == 3 && p.IsAlive()) t.push(p);
	// ordre au hasard : avec plus de COUNT CT, ce ne sont pas toujours les mêmes qui sont visés
	for (local i = t.len() - 1; i > 0; i--) { local j = RandomInt(0, i); local x = t[i]; t[i] = t[j]; t[j] = x; }
	return t;
}

// n : nombre de boules (edict_guard en donne moins quand il manque de place)
function Wave(n = 10)
{
	local t = Targets();
	if (t.len() == 0) return;
	if (n > COUNT) n = COUNT;
	for (local i = 0; i < n; i++)
	{
		local miss = (i >= t.len()) ? 1 : 0;                       // boules en trop : à côté d'un CT déjà visé
		EntFireByHandle(self, "RunScriptCode", "Shoot(" + t[i % t.len()].entindex() + ", " + miss + ")", RandomFloat(0.0, SPREAD), null, null);
	}
}

function Shoot(idx, miss)
{
	local p = EntIndexToHScript(idx);
	if (p == null || !p.IsValid() || !p.IsAlive()) return;
	local aim = p.GetOrigin() + Vector(0, 0, 40);
	if (miss) { local a = RandomFloat(0.0, 6.283); local r = RandomFloat(100.0, MISS); aim += Vector(cos(a) * r, sin(a) * r, 0); }
	local d = aim - START;
	local len = d.Length();
	if (len < 1.0) return;
	// on prolonge la ligne jusqu'à 100 sous le sol : la boule finit dans le sol, pas au milieu de l'arène
	local dist = (d.z < -1.0) ? len * (START.z - FLOOR + 100.0) / (START.z - aim.z) : 2500.0;
	if (dist > 3000.0) dist = 3000.0;
	local yaw = atan2(d.y, d.x) * 57.29578;
	local pitch = -atan2(d.z, sqrt(d.x * d.x + d.y * d.y)) * 57.29578;   // positif = vers le bas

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
