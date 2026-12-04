// =====================================================================================================================
// npc_v2_core.nut — cœur commun des NPC v2 de ze_umbra (CS:S, VScript branche TF2), tiré de la v2 du knight
//
// Chaque NPC a son petit fichier (mimic.nut, beast.nut…) qui inclut ce cœur puis change ses réglages :
//     DoIncludeScript("ze_umbra/npc_v2_core", this);
//     NAME_PREFIX = "mimic_"; CHASE_SPEED = 210.0; …
//
// Même structure d'entités que les scripts d'origine, rien à changer dans la map à part le keyvalue vscripts :
//   self   = <nom>_script (hegrenade_projectile, thinkfunction "testThink")
//   MODEL  = enfant de self (prop_dynamic <nom>_Model)
//   HITBOX = enfant du MODEL (func_physbox <nom>_Hitbox) — cherchée parmi les enfants, pas par ordre
//   La hitbox reste attachée comme dans Hammer : le script ne la déplace plus (les originaux la recollaient à la main
//   à chaque think, parfois à la mauvaise hauteur).
//
// Attaques et dégâts : 100 % la map (trigger_hurt parentés + relais d'attaque aléatoires, fumée, lame de feu, poison…).
// Le script n'inflige AUCUN dégât et ne touche à aucun trigger_hurt. Il voit seulement quand la map joue une animation
// d'attaque (séquence du modèle qui n'est plus la marche / course / repos) et le NPC s'arrête pendant l'attaque au
// lieu de glisser en courant.
//
// États : IDLE (pause / patrouille autour du spawn) -> CHASE (poursuite / encerclement) -> SEARCH (dernière position
//         vue) ; MAPATTACK (la map joue une attaque) ; STUN ; DEAD
// Compatibilité avec la map : IS_BROKEN (true = figé, utilisé par les relais de massofsouls), SPAWNING (mimic),
// Death(), KillAll(), testThink() peuvent toujours être appelés par RunScriptCode.
// =====================================================================================================================

// ============================================== RÉGLAGES PAR DÉFAUT ==================================================
// (chaque fichier <nom>.nut les remplace après l'inclusion)
NAME_PREFIX          <- "npc_";   // préfixe des entités du NPC dans la map (ex. "mimic_") : ses hitbox ne bloquent pas les traits
TICK                 <- 0.1;
TICK_JITTER          <- 0.02;

// --- corps ---
HULL_MINS            <- Vector(-16, -16, 0);   // boîte de collision du script (SetSize, comme les originaux)
HULL_MAXS            <- Vector(16, 16, 72);
COLLISION_GROUP      <- 1;
RADIUS               <- 20.0;     // collision entre NPC : épaisseur du corps (deux NPC restent à RADIUS + RADIUS de l'autre), 20 = knight
BODY_HALF            <- 0.0;      // demi-longueur du corps le long de sa direction (0 = rond comme le knight) : les corps allongés
                                  // (basilisk, beast) sont des gélules qui tournent avec le NPC -> la tête ne rentre plus dans l'autre

// --- économie (fluidité en jeu) ---
SLEEP_RADIUS         <- 3000.0;   // aucun CT vivant plus près : le NPC au repos dort (immobile, think lent)
SLEEP_TICK           <- 0.5;
STILL_GRAVITY_CHECK  <- 1.0;      // immobile et posé : le sol n'est revérifié que toutes les N secondes

// --- détection ---
AGGRO_RADIUS         <- 1248.0;
LOSE_RADIUS          <- 1700.0;
LOOK_INTERVAL_MIN    <- 1.0;
LOOK_INTERVAL_MAX    <- 1.8;
LOS_INTERVAL         <- 0.3;
LOS_CANDIDATES       <- 3;
SENSE_RADIUS         <- 150.0;
MAX_Z_DIFF           <- 120.0;
SWITCH_RATIO         <- 0.7;

// --- mémoire ---
LOS_GRACE            <- 0.6;
MEMORY_TIME          <- 5.0;
ARRIVE_RADIUS        <- 40.0;

// --- déplacement ---
CHASE_SPEED          <- 190.0;
SEARCH_SPEED         <- 150.0;
STOP_RADIUS          <- 56.0;
RESUME_RADIUS        <- 84.0;
TURN_RATE            <- 300.0;
FACE_MIN_DIST        <- 12.0;

// --- encerclement ---
ENCIRCLE             <- true;
ENCIRCLE_MIN         <- 2;
ENCIRCLE_START       <- 320.0;
ENCIRCLE_RADIUS      <- 78.0;
ENCIRCLE_STEP        <- 45.0;
SLOT_REFRESH         <- 0.5;

// --- attaques ---
MAP_ATTACK_MOVE      <- 0.0;      // vitesse pendant une attaque de la map, en part de CHASE_SPEED (0 = s'arrête, 1 = comme avant)
MAP_ATTACK_TURN      <- 90.0;     // rotation vers la cible pendant l'attaque (degrés/s)
MAP_ATTACK_MAX       <- 6.0;      // sécurité : fin forcée après ce temps (s)
LOCO_ANIMS           <- [];       // autres animations de déplacement posées par la map (ex. "Run") : ne comptent pas comme attaque
NORMAL_COLOR         <- "255 255 255";

// --- dégâts reçus : recul et étourdissement ---
RECOIL_PER_DAMAGE    <- 4.0;
RECOIL_MAX           <- 320.0;
RECOIL_DECAY         <- 8.0;
POISE                <- 150.0;
POISE_WINDOW         <- 2.5;
STUN_TIME            <- 1.4;
STUN_IMMUNITY        <- 4.0;
STUN_ANIM            <- "";       // "" = jamais étourdi (pas d'animation adaptée)
STUN_COLOR           <- "130 160 255";

// --- blocage ---
STUCK_CHECK          <- 0.5;
STUCK_RATIO          <- 0.25;
STUCK_SIDESTEP_TIME  <- 0.6;
STUCK_GIVEUP         <- 6;

// --- patrouille au repos ---
PATROL               <- true;
PATROL_POINTS        <- {
	// ze_umbra_v1_4 = [Vector(x, y, z), Vector(x, y, z)],
};
PATROL_NAME          <- "";
PATROL_LOOP          <- false;
PATROL_RADIUS        <- 750.0;
PATROL_WANDER        <- true;
PATROL_WANDER_RADIUS <- 750.0;
PATROL_STEP_MIN      <- 150.0;
PATROL_STEP_MAX      <- 450.0;
PATROL_WALL_TIME     <- 0.5;
PATROL_SPEED         <- 75.0;
PATROL_TURN_RATE     <- 150.0;
PATROL_WAIT_MIN      <- 1.5;
PATROL_WAIT_MAX      <- 4.0;
PATROL_ARRIVE        <- 28.0;

// --- marches et gravité ---
STEP_HEIGHT          <- 18.0;
GRAVITY              <- 800.0;
MAX_FALL_SPEED       <- 1000.0;

// --- collision entre NPC ---
SEPARATION_PUSH      <- 15.0;
SEPARATION_MAX       <- 250.0;
AVOID_MARGIN         <- 32.0;     // l'évitement commence à RADIUS + RADIUS + AVOID_MARGIN
AVOID_WEIGHT         <- 0.6;

// --- apparition (mimic : se réveille avant de bouger) ---
SPAWN_ANIM           <- "";
SPAWN_TIME           <- 0.0;

// --- animations, son, mort ---
ANIM_IDLE            <- "idle";
ANIM_RUN             <- "run";
ANIM_WALK            <- "walk_all";
ANIM_DEATH           <- "death";
DEATH_SOUND          <- "";
FADE_DELAY           <- 0.0;      // attente avant le fondu (s)
FADE_TIME            <- 3.3;
KILL_DELAY           <- 4.0;      // suppression du modèle et du script (s après la mort)

DEBUG                <- false;
// =====================================================================================================================

// WINDUP / STRIKE / RECOVER : jamais utilisés ici, gardés pour le registre partagé avec z_knight_v2
ST_IDLE <- 0; ST_CHASE <- 1; ST_SEARCH <- 2; ST_WINDUP <- 3; ST_STRIKE <- 4; ST_RECOVER <- 5; ST_STUN <- 6; ST_DEAD <- 7; ST_MAPATTACK <- 8;
ST_NAMES <- ["IDLE", "CHASE", "SEARCH", "WINDUP", "STRIKE", "RECOVER", "STUN", "DEAD", "MAPATTACK"];

// --- compatibilité avec la map et les originaux ---
IS_BROKEN <- false;
IS_REMOVED <- false;
SPAWNING <- false;

// --- handles ---
MODEL <- null;
HITBOX <- null;
HITBOXES <- [];
HB_HEALTH <- [];

// --- état ---
STATE <- ST_IDLE;
STATE_T <- 0.0;
ENEMY <- null;
LAST_SEEN_POS <- null;
LAST_SEEN_T <- -100.0;
NEXT_LOOK <- 0.0;
NEXT_LOS <- 0.0;
STOPPED <- false;
CUR_ANIM <- "";
ANIM_T <- -100.0;
LOCO <- {};
LAST_THINK <- 0.0;
RECOIL <- Vector(0, 0, 0);
POISE_DMG <- 0.0;
POISE_T <- -100.0;
STUN_IMMUNE_UNTIL <- 0.0;
STUCK_POS <- null;
STUCK_NEXT <- 0.0;
STUCK_COUNT <- 0;
STUCK_SIDE <- 1.0;
SIDESTEP_UNTIL <- 0.0;
SIDESTEP_DIR <- null;
WANT_SPEED <- 0.0;
ZVEL <- 0.0;
HOME <- null;
WALL_T <- 0.0;
PATROL_PTS <- null;
PATROL_GOAL <- null;
PATROL_LAST <- -1;
PATROL_IDX <- -1;
PATROL_WAIT_UNTIL <- 0.0;
STEP_T <- -100.0;
SPAWN_END <- 0.0;
GROUNDED <- false;
STILL <- false;
GRAV_NEXT <- 0.0;
ASLEEP <- false;
MAP_ATTACKS <- 0;

// =====================================================================================================================
// Registre partagé avec z_knight.nut (même table) : liste, cache des humains, angles d'encerclement
// =====================================================================================================================
if (!("KNIGHT_V2" in getroottable()))
	::KNIGHT_V2 <- { list = [], humans = [], humans_t = -1.0, slots = {} };
if (!("NV2_PREFIXES" in getroottable()))
	::NV2_PREFIXES <- ["knight_"];

::KV2_Humans <- function()
{
	local R = ::KNIGHT_V2;
	local now = Time();
	if (now - R.humans_t < 0.25) return R.humans;
	R.humans_t = now;
	R.humans = [];
	local p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null)
		if (p.GetTeam() == 3 && p.IsAlive()) R.humans.push(p);   // mort = GetHealth() 1 : IsAlive()
	return R.humans;
}

::KV2_AngDiff <- function(a, b)
{
	local d = a - b;
	while (d > 180.0) d -= 360.0;
	while (d < -180.0) d += 360.0;
	return d;
}

::KV2_SlotFor <- function(knight, target, minCount, refresh)
{
	local R = ::KNIGHT_V2;
	local key = target.entindex();
	local now = Time();
	local c = (key in R.slots) ? R.slots[key] : null;
	if (c == null || now - c.t > refresh || !(knight in c.ang))
	{
		local tp = target.GetOrigin();
		local m = [];
		local alive = [];
		foreach (k in R.list)
		{
			if (k == null || !k.IsValid()) continue;
			local sc = k.GetScriptScope();
			if (sc == null || sc.STATE == sc.ST_DEAD) continue;
			alive.push(k);
			if (sc.ENEMY != target) continue;
			if (("ENCIRCLE" in sc) && !sc.ENCIRCLE) continue;      // les gros (beast) ne prennent pas de place
			local o = k.GetOrigin();
			m.push([atan2(o.y - tp.y, o.x - tp.x) * 57.2957795, k]);
		}
		R.list = alive;
		c = { t = now, ang = {} };
		local n = m.len();
		if (n >= minCount)
		{
			m.sort(function(a, b) { return a[0] <=> b[0]; });
			local step = 360.0 / n;
			local sx = 0.0, sy = 0.0;
			for (local i = 0; i < n; i++)
			{
				local a = (m[i][0] - i * step) / 57.2957795;
				sx += cos(a); sy += sin(a);
			}
			local b0 = atan2(sy, sx) * 57.2957795;
			for (local i = 0; i < n; i++) c.ang[m[i][1]] <- b0 + i * step;
		}
		R.slots[key] <- c;
	}
	return (knight in c.ang) ? c.ang[knight] : null;
}

::KV2_Attackers <- function(target, except)
{
	local n = 0;
	foreach (k in ::KNIGHT_V2.list)
	{
		if (k == except || k == null || !k.IsValid()) continue;
		local sc = k.GetScriptScope();
		if (sc != null && sc.ENEMY == target && (sc.STATE == sc.ST_WINDUP || sc.STATE == sc.ST_STRIKE)) n++;
	}
	return n;
}

// points les plus proches entre deux segments 2D [p1,q1] et [p2,q2] (corps en gélule) -> [x1, y1, x2, y2]
::NV2_Clamp01 <- function(x) { return (x < 0.0) ? 0.0 : ((x > 1.0) ? 1.0 : x); }
::NV2_Closest <- function(p1x, p1y, q1x, q1y, p2x, p2y, q2x, q2y)
{
	local d1x = q1x - p1x, d1y = q1y - p1y, d2x = q2x - p2x, d2y = q2y - p2y, rx = p1x - p2x, ry = p1y - p2y;
	local a = d1x * d1x + d1y * d1y, e = d2x * d2x + d2y * d2y, f = d2x * rx + d2y * ry;
	local s = 0.0, t = 0.0;
	if (a > 0.000001 || e > 0.000001)
	{
		if (a <= 0.000001) t = ::NV2_Clamp01(f / e);
		else
		{
			local c = d1x * rx + d1y * ry;
			if (e <= 0.000001) s = ::NV2_Clamp01(-c / a);
			else
			{
				local b = d1x * d2x + d1y * d2y;
				local den = a * e - b * b;
				s = (den > 0.000001) ? ::NV2_Clamp01((b * f - c * e) / den) : 0.0;
				t = (b * s + f) / e;
				if (t < 0.0) { t = 0.0; s = ::NV2_Clamp01(-c / a); }
				else if (t > 1.0) { t = 1.0; s = ::NV2_Clamp01((b - c) / a); }
			}
		}
	}
	return [p1x + d1x * s, p1y + d1y * s, p2x + d2x * t, p2y + d2y * t];
}

// joueur, ou morceau d'un NPC v2 (hitbox, trigger…) : ne compte pas comme un mur
::NV2_Transparent <- function(e)
{
	if (e.IsPlayer()) return true;
	local n = e.GetName();
	foreach (p in ::NV2_PREFIXES) if (n.find(p) == 0) return true;
	return false;
}

// =====================================================================================================================
// Initialisation
// =====================================================================================================================
function OnPostSpawn()
{
	MODEL = self.FirstMoveChild();
	FindHitboxes();

	self.KeyValueFromInt("movetype", 0);
	self.KeyValueFromInt("collisiongroup", COLLISION_GROUP);
	self.SetSize(HULL_MINS, HULL_MAXS);
	self.SetAngularVelocity(0, 0, 0);
	EntFireByHandle(self, "AddOutput", "movetype 3", FrameTime(), null, null);

	// dégâts reçus : ConnectOutput appelle la fonction dans le scope de l'entité qui émet (la hitbox), pas le nôtre.
	// On donne donc à chaque hitbox un petit relais qui renvoie le coup (et l'attaquant) au NPC.
	foreach (h in HITBOXES)
	{
		h.ValidateScriptScope();
		local hs = h.GetScriptScope();
		hs.NV2_OWNER <- self;
		hs.NV2_Hurt <- function()
		{
			if (NV2_OWNER != null && NV2_OWNER.IsValid()) NV2_OWNER.GetScriptScope().HurtBy(activator);
		}
		h.ConnectOutput("OnHealthChanged", "NV2_Hurt");
	}

	local known = false;
	foreach (p in ::NV2_PREFIXES) if (p == NAME_PREFIX) known = true;
	if (!known) ::NV2_PREFIXES.push(NAME_PREFIX);
	::KNIGHT_V2.list.push(self);

	// animations de déplacement : tout le reste, joué par la map, est une attaque
	LOCO = {};
	foreach (a in [ANIM_IDLE, ANIM_RUN, ANIM_WALK]) LOCO[a.tolower()] <- true;
	foreach (a in LOCO_ANIMS) LOCO[a.tolower()] <- true;
	CheckAnims();

	local now = Time();
	LAST_THINK = now;
	NEXT_LOOK = now + RandomFloat(0.05, 0.3);
	PATROL_WAIT_UNTIL = now + RandomFloat(PATROL_WAIT_MIN, PATROL_WAIT_MAX);
	SetState(ST_IDLE);
	if (SPAWN_ANIM != "")
	{
		SPAWNING = true;
		SPAWN_END = now + SPAWN_TIME;
		SetAnim(SPAWN_ANIM);
	}
}

// signale dans la console une animation absente du modèle (faute de frappe dans les réglages)
function CheckAnims()
{
	if (MODEL == null || !MODEL.IsValid()) return;
	local l = [ANIM_IDLE, ANIM_RUN, ANIM_WALK, ANIM_DEATH];
	if (STUN_ANIM != "") l.push(STUN_ANIM);
	if (SPAWN_ANIM != "") l.push(SPAWN_ANIM);
	foreach (a in l)
		if (MODEL.LookupSequence(a) < 0) printl("[npc_v2] " + NAME_PREFIX + " : animation introuvable '" + a + "' dans " + MODEL.GetModelName());
}

function FindHitboxes()
{
	HITBOXES = [];
	HB_HEALTH = [];
	HITBOX = null;
	if (MODEL == null || !MODEL.IsValid()) return;
	for (local c = MODEL.FirstMoveChild(); c != null; c = c.NextMovePeer())
	{
		if (c.GetClassname().find("func_") != 0) continue;   // ignore particules, trigger_hurt, makers…
		HITBOXES.push(c);
		HB_HEALTH.push(c.GetHealth());
		if (HITBOX == null || c.GetName().find(NAME_PREFIX + "Hitbox") == 0) HITBOX = c;
	}
}

function Precache()
{
	if (DEATH_SOUND != "") PrecacheSound(DEATH_SOUND);
}

function Activate() { Precache(); }

// =====================================================================================================================
// Outils
// =====================================================================================================================
function SetState(s)
{
	STATE = s;
	STATE_T = Time();
}

function SetAnim(name)
{
	if (name == CUR_ANIM || MODEL == null || !MODEL.IsValid()) return;
	CUR_ANIM = name;
	ANIM_T = Time();
	EntFireByHandle(MODEL, "SetAnimation", name, 0, null, null);
}

function SetColor(col)
{
	if (col == "") return;
	if (MODEL != null && MODEL.IsValid()) EntFireByHandle(MODEL, "Color", col, 0, null, null);
}

function IsValidEnemy(p)
{
	return p != null && p.IsValid() && p.GetTeam() == 3 && p.IsAlive();
}

function Flat(v) { return Vector(v.x, v.y, 0); }

function Yaw() { return self.GetAbsAngles().y; }

function YawTo(pos)
{
	local o = self.GetOrigin();
	return atan2(pos.y - o.y, pos.x - o.x) * 57.2957795;
}

function TurnToYaw(want, rate, dt)
{
	local cur = Yaw();
	local d = ::KV2_AngDiff(want, cur);
	local maxd = rate * dt;
	if (d > maxd) d = maxd; else if (d < -maxd) d = -maxd;
	if (d > 0.5 || d < -0.5) self.SetAbsAngles(QAngle(0, cur + d, 0));   // pas d'envoi réseau pour moins d'un demi-degré
}

function FacePos(pos, rate, dt)
{
	local o = self.GetOrigin();
	local dx = pos.x - o.x, dy = pos.y - o.y;
	if (dx * dx + dy * dy < FACE_MIN_DIST * FACE_MIN_DIST) return;
	TurnToYaw(atan2(dy, dx) * 57.2957795, rate, dt);
}

function IsLOS(target)
{
	if (STATE == ST_DEAD || target == null || !target.IsValid()) return false;
	local a = self.GetCenter();
	local b = target.GetCenter();
	if (fabs(a.z - b.z) > MAX_Z_DIFF) return false;
	return Clear(a + Vector(0, 0, 20), b + Vector(0, 0, 20));
}

// trait dégagé : seul le décor bloque (pas le joueur visé, pas les hitbox des NPC)
function Clear(a, b)
{
	local t = { start = a, end = b, ignore = self };
	TraceLineEx(t);
	if (t.fraction >= 1.0) return true;
	if (("enthit" in t) && t.enthit != null && t.enthit.IsValid()) return ::NV2_Transparent(t.enthit);
	return false;
}

function ClearWorld(a, b)
{
	local t = { start = a, end = b, ignore = self };
	TraceLineEx(t);
	if (t.fraction >= 1.0) return 1.0;
	if (("enthit" in t) && t.enthit != null && t.enthit.IsValid() && ::NV2_Transparent(t.enthit)) return 1.0;
	return t.fraction;
}

function Dist2D(a, b)
{
	local dx = a.x - b.x, dy = a.y - b.y;
	return sqrt(dx * dx + dy * dy);
}

// demi-largeur de la boîte dans la direction d (unitaire, 2D)
function HalfExtent(d)
{
	local hx = (HULL_MAXS.x - HULL_MINS.x) * 0.5, hy = (HULL_MAXS.y - HULL_MINS.y) * 0.5;
	return fabs(d.x) * hx + fabs(d.y) * hy;
}

function OtherRadius(sc) { return ("RADIUS" in sc) ? sc.RADIUS : 20.0; }
function OtherHalf(sc) { return ("BODY_HALF" in sc) ? sc.BODY_HALF : 0.0; }

// un CT vivant à moins de r ?
function NearHuman(r)
{
	local my = self.GetOrigin();
	local r2 = r * r;
	foreach (p in ::KV2_Humans())
	{
		if (!p.IsValid()) continue;
		local d = p.GetOrigin() - my;
		if (d.x * d.x + d.y * d.y + d.z * d.z < r2) return true;
	}
	return false;
}

// la map joue-t-elle une animation d'attaque ? (séquence du modèle qui n'est ni repos, ni marche, ni course)
function MapAnimPlaying(now)
{
	if (MODEL == null || !MODEL.IsValid() || now - ANIM_T < 0.3) return false;   // notre SetAnimation part au prochain frame
	local s = MODEL.GetSequenceName(MODEL.GetSequence());
	if (s == null || s == "") return false;
	return !(s.tolower() in LOCO);
}

// =====================================================================================================================
// Perception
// =====================================================================================================================
function LookForEnemy()
{
	local my = self.GetOrigin();
	local cand = [];
	foreach (p in ::KV2_Humans())
	{
		if (!p.IsValid() || !p.IsAlive()) continue;
		local d = (p.GetOrigin() - my).Length();
		if (d <= AGGRO_RADIUS) cand.push([d, p]);
	}
	cand.sort(function(a, b) { return a[0] <=> b[0]; });

	local curD = (ENEMY != null) ? (ENEMY.GetOrigin() - my).Length() : 1.0e9;
	local n = (cand.len() < LOS_CANDIDATES) ? cand.len() : LOS_CANDIDATES;
	for (local i = 0; i < n; i++)
	{
		local p = cand[i][1];
		if (p == ENEMY) return true;
		if (ENEMY != null && cand[i][0] > curD * SWITCH_RATIO) break;
		if (cand[i][0] <= SENSE_RADIUS || IsLOS(p))
		{
			ENEMY = p;
			Saw();
			return true;
		}
	}
	return false;
}

function Saw()
{
	LAST_SEEN_POS = ENEMY.GetOrigin();
	LAST_SEEN_T = Time();
}

function RefreshSight(now)
{
	if (now < NEXT_LOS) return;
	NEXT_LOS = now + LOS_INTERVAL;
	local d = (ENEMY.GetOrigin() - self.GetOrigin()).Length();
	if (d > LOSE_RADIUS) { ENEMY = null; return; }
	if (d <= SENSE_RADIUS || IsLOS(ENEMY)) Saw();
}

// =====================================================================================================================
// Déplacement
// =====================================================================================================================
function Steer(goal, speed)
{
	local my = self.GetOrigin();
	local dir = Flat(goal - my);
	local l = dir.Length();
	if (l < 1.0) return null;
	dir = dir * (1.0 / l);

	local av = Vector(0, 0, 0);
	local cnt = 0;
	foreach (k in ::KNIGHT_V2.list)
	{
		if (k == self || k == null || !k.IsValid()) continue;
		local sc = k.GetScriptScope();
		if (sc == null) continue;
		local ar = RADIUS + OtherRadius(sc) + BODY_HALF + OtherHalf(sc) + AVOID_MARGIN;
		local o = k.GetOrigin();
		local dx = my.x - o.x, dy = my.y - o.y;
		if (dx > ar || dx < -ar || dy > ar || dy < -ar) continue;
		local d = sqrt(dx * dx + dy * dy);
		if (d < 0.01 || d >= ar) continue;
		local w = (1.0 - d / ar) / d;
		av.x += dx * w; av.y += dy * w;
		cnt++;
	}
	if (cnt > 0)
	{
		dir = dir + av * (AVOID_WEIGHT / cnt);
		local l2 = dir.Length();
		if (l2 > 0.001) dir = dir * (1.0 / l2);
	}
	return dir;
}

function Drive(dir, speed, now, dt)
{
	local v = Vector(0, 0, 0);
	WANT_SPEED = 0.0;
	if (dir != null && speed > 0.0)
	{
		if (now < SIDESTEP_UNTIL && SIDESTEP_DIR != null)
			dir = SIDESTEP_DIR;
		v = dir * speed;
		WANT_SPEED = speed;
	}
	v.x += RECOIL.x; v.y += RECOIL.y;
	Separate(v);
	// immobile et posé : pas de traits de sol à chaque think (le sol est revérifié toutes les STILL_GRAVITY_CHECK s)
	if (v.x * v.x + v.y * v.y < 1.0 && GROUNDED && ZVEL == 0.0 && now < GRAV_NEXT)
	{
		if (!STILL) { self.SetAbsVelocity(Vector(0, 0, 0)); STILL = true; }
		return;
	}
	StepUp(v, dt);
	v.z = Gravity(dt);
	if (v.x * v.x + v.y * v.y < 1.0 && v.z == 0.0)
	{
		GRAV_NEXT = now + STILL_GRAVITY_CHECK;
		if (STILL) return;                          // déjà arrêté : rien à envoyer au moteur
		STILL = true;
	}
	else { STILL = false; GRAV_NEXT = 0.0; }
	self.SetAbsVelocity(v);

	local k = 1.0 - RECOIL_DECAY * dt;
	if (k < 0.0) k = 0.0;
	RECOIL = RECOIL * k;
	if (RECOIL.Length() < 5.0) RECOIL = Vector(0, 0, 0);
}

// collision entre NPC : chaque corps est une gélule (segment de BODY_HALF de part et d'autre du centre, le long de
// sa direction, épaisseur RADIUS) ; BODY_HALF 0 = rond (knight). Deux corps restent à RADIUS + RADIUS de l'autre.
function Separate(v)
{
	local my = self.GetOrigin();
	local h = HULL_MAXS.z;
	local ya = Yaw() / 57.2957795;
	local hx = cos(ya) * BODY_HALF, hy = sin(ya) * BODY_HALF;
	foreach (k in ::KNIGHT_V2.list)
	{
		if (k == self || k == null || !k.IsValid()) continue;
		local sc = k.GetScriptScope();
		if (sc == null || sc.STATE == sc.ST_DEAD) continue;
		local sep = RADIUS + OtherRadius(sc);
		local oh = OtherHalf(sc);
		local reach = sep + BODY_HALF + oh;
		local o = k.GetOrigin();
		local dx = my.x - o.x, dy = my.y - o.y;
		if (dx > reach || dx < -reach || dy > reach || dy < -reach) continue;
		if (fabs(my.z - o.z) > h) continue;
		if (BODY_HALF > 0.0 || oh > 0.0)
		{
			local yb = k.GetAbsAngles().y / 57.2957795;
			local kx = cos(yb) * oh, ky = sin(yb) * oh;
			local c = ::NV2_Closest(my.x - hx, my.y - hy, my.x + hx, my.y + hy, o.x - kx, o.y - ky, o.x + kx, o.y + ky);
			local ex = c[0] - c[2], ey = c[1] - c[3];
			if (ex * ex + ey * ey > 0.25) { dx = ex; dy = ey; }   // sinon (axes qui se croisent) : on écarte les centres
		}
		local d = sqrt(dx * dx + dy * dy);
		if (d >= sep) continue;
		local nx, ny;
		if (d < 0.5) { local a = RandomFloat(0.0, 6.2831853); nx = cos(a); ny = sin(a); }
		else { nx = dx / d; ny = dy / d; }
		local vn = v.x * nx + v.y * ny;
		if (vn < 0.0) { v.x -= nx * vn; v.y -= ny * vn; }
		local push = (sep - d) * SEPARATION_PUSH;
		if (push > SEPARATION_MAX) push = SEPARATION_MAX;
		v.x += nx * push; v.y += ny * push;
	}
}

function StepUp(v, dt)
{
	local sp = sqrt(v.x * v.x + v.y * v.y);
	if (sp < 1.0) return;
	local d = Vector(v.x / sp, v.y / sp, 0);
	local he = HalfExtent(d);
	local o = self.GetOrigin();
	local look = he + sp * dt + 4.0;
	local pied = o + Vector(0, 0, 2);
	if (ClearWorld(pied, pied + d * look) >= 1.0) return;
	local haut = o + Vector(0, 0, STEP_HEIGHT + 2);
	if (ClearWorld(haut, haut + d * look) < 1.0) return;
	local p = haut + d * (he + 6.0);
	local f = ClearWorld(p, p - Vector(0, 0, STEP_HEIGHT + 2));
	if (f >= 1.0) return;
	local hh = (STEP_HEIGHT + 2) * (1.0 - f);
	if (hh > 0.5 && hh <= STEP_HEIGHT + 0.5) { self.SetAbsOrigin(o + Vector(0, 0, hh + 0.5)); ZVEL = 0.0; STEP_T = Time(); }
}

function GroundGap(p)
{
	local f = ClearWorld(p + Vector(0, 0, 1), p - Vector(0, 0, STEP_HEIGHT + 1));
	return (f >= 1.0) ? -1.0 : (STEP_HEIGHT + 2) * f - 1.0;
}

function Gravity(dt)
{
	GROUNDED = true;
	if (Time() - STEP_T < 0.3) { ZVEL = 0.0; return 0.0; }
	local o = self.GetOrigin();
	local gap = GroundGap(o);
	if (gap >= 0.0 && gap <= 1.0) { ZVEL = 0.0; return 0.0; }
	local x1 = HULL_MINS.x - 1, x2 = HULL_MAXS.x + 1, y1 = HULL_MINS.y - 1, y2 = HULL_MAXS.y + 1;
	foreach (c in [Vector(x2, y2, 0), Vector(x1, y2, 0), Vector(x2, y1, 0), Vector(x1, y1, 0)])
	{
		local g = GroundGap(o + c);
		if (g >= 0.0 && (gap < 0.0 || g < gap)) gap = g;
	}
	if (gap < 0.0)
	{
		GROUNDED = false;
		ZVEL -= GRAVITY * dt;
		if (ZVEL < -MAX_FALL_SPEED) ZVEL = -MAX_FALL_SPEED;
		return ZVEL;
	}
	if (gap > 1.0 && ZVEL > -100.0) self.SetAbsOrigin(o - Vector(0, 0, gap));
	ZVEL = 0.0;
	return 0.0;
}

function CheckStuck(now, moveDir)
{
	if (now < STUCK_NEXT) return;
	local pos = self.GetOrigin();
	if (STUCK_POS != null && WANT_SPEED > 0.0 && RECOIL.Length() < 1.0)
	{
		local moved = Dist2D(pos, STUCK_POS);
		local expected = WANT_SPEED * STUCK_CHECK;
		if (moved < expected * STUCK_RATIO)
		{
			STUCK_COUNT++;
			if (STUCK_COUNT >= STUCK_GIVEUP)
			{
				STUCK_COUNT = 0;
				ENEMY = null;
				LAST_SEEN_POS = null;
				SetState(ST_IDLE);
				NEXT_LOOK = now + 1.0;
				PATROL_GOAL = null;
				PATROL_WAIT_UNTIL = now + 0.5;
			}
			else if (moveDir != null)
			{
				STUCK_SIDE = -STUCK_SIDE;
				SIDESTEP_DIR = Vector(-moveDir.y * STUCK_SIDE, moveDir.x * STUCK_SIDE, 0);
				SIDESTEP_UNTIL = now + STUCK_SIDESTEP_TIME;
			}
		}
		else STUCK_COUNT = 0;
	}
	STUCK_POS = pos;
	STUCK_NEXT = now + STUCK_CHECK;
}

// =====================================================================================================================
// Think principal (thinkfunction de la map)
// =====================================================================================================================
function testThink()
{
	if (STATE == ST_DEAD || IS_REMOVED) return 99999;
	local now = Time();
	local dt = now - LAST_THINK;
	if (dt <= 0.0 || dt > 0.3) dt = TICK;
	if (dt < 0.01) return TICK;              // appel en plus par la map (RunScriptCode testThink())
	LAST_THINK = now;

	// réveil (mimic) : immobile jusqu'à la fin de l'animation (la map met SPAWNING à false) ou SPAWN_TIME
	if (SPAWNING)
	{
		if (SPAWN_TIME > 0.0 && now >= SPAWN_END) SPAWNING = false;
		Drive(null, 0, now, dt);
		if (!SPAWNING) CUR_ANIM = "";
		return TICK;
	}
	// figé par la map (relais d'attaque de massofsouls)
	if (IS_BROKEN) { Drive(null, 0, now, dt); return TICK; }

	if (ENEMY != null && !IsValidEnemy(ENEMY))
	{
		ENEMY = null;
		NEXT_LOOK = now;
		if (STATE == ST_CHASE || STATE == ST_SEARCH) SetState(ST_IDLE);
	}

	// sommeil : au repos, posé, et aucun CT à moins de SLEEP_RADIUS -> immobile, think lent, aucun trait
	if (STATE == ST_IDLE && ENEMY == null && GROUNDED && !NearHuman(SLEEP_RADIUS))
	{
		if (!ASLEEP)
		{
			ASLEEP = true;
			PATROL_GOAL = null;
			self.SetAbsVelocity(Vector(0, 0, 0));
			STILL = true;
			SetAnim(ANIM_IDLE);
		}
		return SLEEP_TICK + RandomFloat(0.0, 0.1);
	}
	if (ASLEEP)
	{
		ASLEEP = false;
		PATROL_WAIT_UNTIL = now + RandomFloat(0.2, PATROL_WAIT_MIN);
		NEXT_LOOK = now;
	}

	if ((STATE == ST_IDLE || STATE == ST_CHASE || STATE == ST_SEARCH) && MapAnimPlaying(now))
	{
		MAP_ATTACKS++;
		if (ENEMY == null) LookForEnemy();
		SetState(ST_MAPATTACK);
	}

	switch (STATE)
	{
		case ST_IDLE:      ThinkIdle(now, dt); break;
		case ST_CHASE:     ThinkChase(now, dt); break;
		case ST_SEARCH:    ThinkSearch(now, dt); break;
		case ST_MAPATTACK: ThinkMapAttack(now, dt); break;
		case ST_STUN:      ThinkStun(now, dt); break;
	}

	if (DEBUG) DebugDrawText(self.GetOrigin() + Vector(0, 0, HULL_MAXS.z + 24), (STATE == ST_IDLE && PATROL_GOAL != null) ? "PATROL" : ST_NAMES[STATE], false, TICK * 1.5);
	return TICK + RandomFloat(-TICK_JITTER, TICK_JITTER);
}

function ThinkIdle(now, dt)
{
	if (now >= NEXT_LOOK)
	{
		NEXT_LOOK = now + RandomFloat(LOOK_INTERVAL_MIN, LOOK_INTERVAL_MAX);
		if (LookForEnemy()) { STOPPED = false; PATROL_GOAL = null; SetState(ST_CHASE); return; }
	}
	if (!PATROL) { SetAnim(ANIM_IDLE); Drive(null, 0, now, dt); return; }
	if (HOME == null) HOME = self.GetOrigin();

	if (PATROL_GOAL == null)
	{
		SetAnim(ANIM_IDLE);
		Drive(null, 0, now, dt);
		if (now >= PATROL_WAIT_UNTIL)
		{
			PATROL_GOAL = NextPatrolGoal();
			if (PATROL_GOAL == null) PATROL_WAIT_UNTIL = now + PATROL_WAIT_MAX;
			STUCK_COUNT = 0;
			STUCK_POS = null;
		}
		return;
	}
	if (Dist2D(self.GetOrigin(), PATROL_GOAL) < PATROL_ARRIVE)
	{
		PATROL_GOAL = null;
		PATROL_WAIT_UNTIL = now + RandomFloat(PATROL_WAIT_MIN, PATROL_WAIT_MAX);
		SetAnim(ANIM_IDLE);
		Drive(null, 0, now, dt);
		return;
	}
	local dir = Steer(PATROL_GOAL, PATROL_SPEED);
	if (dir != null)
	{
		local h = self.GetOrigin() + Vector(0, 0, 40);
		if (ClearWorld(h, h + dir * (HalfExtent(dir) + 24.0)) < 1.0) WALL_T += dt; else WALL_T = 0.0;
		if (WALL_T >= PATROL_WALL_TIME)
		{
			WALL_T = 0.0;
			PATROL_GOAL = WanderGoal(Vector(-dir.x, -dir.y, 0));
			if (PATROL_GOAL == null) { PATROL_WAIT_UNTIL = now + 0.5; Drive(null, 0, now, dt); SetAnim(ANIM_IDLE); return; }
			dir = Steer(PATROL_GOAL, PATROL_SPEED);
		}
	}
	Drive(dir, PATROL_SPEED, now, dt);
	CheckStuck(now, dir);
	if (dir != null) TurnToYaw(atan2(dir.y, dir.x) * 57.2957795, PATROL_TURN_RATE, dt);
	SetAnim(ANIM_WALK);
}

function PatrolPoints()
{
	if (PATROL_PTS != null) return;
	PATROL_PTS = [];
	local map = GetMapName();
	local sl = map.find("/");
	while (sl != null) { map = map.slice(sl + 1); sl = map.find("/"); }
	if (map.len() > 4 && map.slice(-4) == ".bsp") map = map.slice(0, -4);
	if (map in PATROL_POINTS)
		foreach (v in PATROL_POINTS[map]) if (Dist2D(v, HOME) <= PATROL_RADIUS) PATROL_PTS.push(v);
	if (PATROL_NAME != "")
	{
		local l = [];
		local e = null;
		while ((e = Entities.FindByName(e, PATROL_NAME)) != null)
			if (Dist2D(e.GetOrigin(), HOME) <= PATROL_RADIUS) l.push(e);
		l.sort(function(a, b) { return a.GetName() <=> b.GetName(); });
		foreach (e in l) PATROL_PTS.push(e.GetOrigin());
	}
}

function NextPatrolGoal()
{
	PatrolPoints();
	local n = PATROL_PTS.len();
	if (n > 0)
	{
		if (PATROL_LOOP)
		{
			if (PATROL_IDX < 0)
			{
				local best = 1.0e9;
				foreach (i, v in PATROL_PTS) { local d = Dist2D(v, self.GetOrigin()); if (d < best) { best = d; PATROL_IDX = i; } }
			}
			else PATROL_IDX = (PATROL_IDX + 1) % n;
			return PATROL_PTS[PATROL_IDX];
		}
		if (n == 1) return (Dist2D(PATROL_PTS[0], self.GetOrigin()) < PATROL_ARRIVE) ? null : PATROL_PTS[0];
		local i = RandomInt(0, n - 2);
		if (i >= PATROL_LAST) i++;
		if (PATROL_LAST < 0) i = RandomInt(0, n - 1);
		PATROL_LAST = i;
		return PATROL_PTS[i];
	}
	if (!PATROL_WANDER) return null;
	return WanderGoal(null);
}

function WanderGoal(pref)
{
	local o = self.GetOrigin();
	local a0 = (pref != null) ? atan2(pref.y, pref.x) : 0.0;   // (« base » est un mot réservé)
	for (local i = 0; i < 12; i++)
	{
		local a = (pref != null) ? a0 + RandomFloat(-1.75, 1.75) : RandomFloat(0.0, 6.2831853);
		local rr = RandomFloat(PATROL_STEP_MIN, PATROL_STEP_MAX);
		local top = Vector(o.x + cos(a) * rr, o.y + sin(a) * rr, o.z + 40);
		if (Dist2D(top, HOME) > PATROL_WANDER_RADIUS) continue;
		if (ClearWorld(o + Vector(0, 0, 40), top) < 1.0) continue;
		local f = ClearWorld(top, top - Vector(0, 0, 200));
		if (f >= 1.0) continue;
		return top - Vector(0, 0, 200 * f);
	}
	return (Dist2D(o, HOME) > PATROL_ARRIVE * 2) ? HOME : null;
}

function ThinkChase(now, dt)
{
	if (now >= NEXT_LOOK)
	{
		NEXT_LOOK = now + RandomFloat(LOOK_INTERVAL_MIN, LOOK_INTERVAL_MAX);
		LookForEnemy();
	}
	if (ENEMY == null) { SetState(ST_IDLE); return; }
	RefreshSight(now);
	if (ENEMY == null) { SetState(ST_IDLE); return; }
	if (now - LAST_SEEN_T > LOS_GRACE) { SetState(ST_SEARCH); return; }

	local my = self.GetOrigin();
	local tp = ENEMY.GetOrigin();
	local d = Dist2D(my, tp);

	local slot = (ENCIRCLE && d < ENCIRCLE_START) ? ::KV2_SlotFor(self, ENEMY, ENCIRCLE_MIN, SLOT_REFRESH) : null;
	local goal = tp;
	local arrive = STOP_RADIUS;
	local resumeR = RESUME_RADIUS;
	local gd = d;
	if (slot != null)
	{
		local cur = atan2(my.y - tp.y, my.x - tp.x) * 57.2957795;
		local delta = ::KV2_AngDiff(slot, cur);
		if (delta > ENCIRCLE_STEP) delta = ENCIRCLE_STEP; else if (delta < -ENCIRCLE_STEP) delta = -ENCIRCLE_STEP;
		local a = (cur + delta) / 57.2957795;
		goal = tp + Vector(cos(a) * ENCIRCLE_RADIUS, sin(a) * ENCIRCLE_RADIUS, 0);
		gd = Dist2D(my, goal);
		arrive = 16.0;
		resumeR = 40.0;
	}

	if (STOPPED) { if (gd > resumeR) STOPPED = false; }
	else if (gd < arrive) STOPPED = true;

	local dir = null;
	if (!STOPPED) dir = Steer(goal, CHASE_SPEED);
	Drive(dir, CHASE_SPEED, now, dt);
	CheckStuck(now, dir);

	if (dir == null || d < STOP_RADIUS * 3.0) FacePos(tp, TURN_RATE, dt);
	else TurnToYaw(atan2(dir.y, dir.x) * 57.2957795, TURN_RATE, dt);
	SetAnim(dir == null ? ANIM_IDLE : ANIM_RUN);
}

function ThinkSearch(now, dt)
{
	if (ENEMY != null && now >= NEXT_LOS)
	{
		NEXT_LOS = now + LOS_INTERVAL;
		if (IsLOS(ENEMY)) { Saw(); STOPPED = false; SetState(ST_CHASE); return; }
	}
	if (now >= NEXT_LOOK)
	{
		NEXT_LOOK = now + RandomFloat(LOOK_INTERVAL_MIN, LOOK_INTERVAL_MAX);
		local old = ENEMY;
		ENEMY = null;
		if (LookForEnemy() && now - LAST_SEEN_T < 0.01) { STOPPED = false; SetState(ST_CHASE); return; }
		ENEMY = old;
	}
	if (LAST_SEEN_POS == null || now - LAST_SEEN_T > MEMORY_TIME
		|| Dist2D(self.GetOrigin(), LAST_SEEN_POS) < ARRIVE_RADIUS)
	{
		ENEMY = null;
		LAST_SEEN_POS = null;
		NEXT_LOOK = now;
		SetState(ST_IDLE);
		Drive(null, 0, now, dt);
		return;
	}
	local dir = Steer(LAST_SEEN_POS, SEARCH_SPEED);
	Drive(dir, SEARCH_SPEED, now, dt);
	CheckStuck(now, dir);
	if (dir != null) TurnToYaw(atan2(dir.y, dir.x) * 57.2957795, TURN_RATE, dt);
	SetAnim(ANIM_RUN);
}

// --- attaque jouée par la map : on laisse l'animation, on s'arrête (ou on ralentit) et on se tourne vers la cible ---
function ThinkMapAttack(now, dt)
{
	local dir = null;
	if (ENEMY != null && IsValidEnemy(ENEMY))
	{
		local tp = ENEMY.GetOrigin();
		if (MAP_ATTACK_MOVE > 0.0 && Dist2D(self.GetOrigin(), tp) > STOP_RADIUS) dir = Steer(tp, CHASE_SPEED);
		FacePos(tp, MAP_ATTACK_TURN, dt);
	}
	Drive(dir, CHASE_SPEED * MAP_ATTACK_MOVE, now, dt);
	if ((now - STATE_T > 0.3 && !MapAnimPlaying(now)) || now - STATE_T > MAP_ATTACK_MAX)
	{
		CUR_ANIM = "";                                  // la map a remis sa course : on reprend la main
		ANIM_T = now;
		STOPPED = false;
		STUCK_POS = null;
		if (ENEMY != null) { Saw(); SetState(ST_CHASE); } else SetState(ST_IDLE);
	}
}

function EndAttack(now)
{
	SetColor(NORMAL_COLOR);
	STOPPED = false;
	CUR_ANIM = "";
	ANIM_T = now;
	SetState(ENEMY != null ? ST_CHASE : ST_IDLE);
}

function ThinkStun(now, dt)
{
	Drive(null, 0, now, dt);
	if (now - STATE_T >= STUN_TIME)
	{
		STUN_IMMUNE_UNTIL = now + STUN_IMMUNITY;
		EndAttack(now);
	}
}

// =====================================================================================================================
// Dégâts reçus : OnHealthChanged de chaque hitbox (relais NV2_Hurt) ; Hurt() reste appelable par la map
// =====================================================================================================================
function Hurt()
{
	local att = null;
	try { att = activator; } catch (e) {}
	HurtBy(att);
}

function HurtBy(att)
{
	if (STATE == ST_DEAD) return;
	local dmg = 0.0;
	for (local i = 0; i < HITBOXES.len(); i++)
	{
		local h = HITBOXES[i];
		if (h == null || !h.IsValid()) continue;
		local hp = h.GetHealth();
		if (hp < HB_HEALTH[i]) dmg += HB_HEALTH[i] - hp;
		HB_HEALTH[i] = hp;
	}
	if (dmg <= 0.0) return;

	local now = Time();

	if (att != null && att.IsValid() && !SPAWNING && !IS_BROKEN)
	{
		local away = Flat(self.GetOrigin() - att.GetOrigin());
		local l = away.Length();
		if (l > 0.01)
		{
			RECOIL = RECOIL + away * (dmg * RECOIL_PER_DAMAGE / l);
			local rl = RECOIL.Length();
			if (rl > RECOIL_MAX) RECOIL = RECOIL * (RECOIL_MAX / rl);
		}
	}

	if (ENEMY == null && att != null && att.IsValid() && att.IsPlayer() && IsValidEnemy(att)
		&& (STATE == ST_IDLE || STATE == ST_SEARCH))
	{
		ENEMY = att; Saw(); STOPPED = false; SetState(ST_CHASE);
	}

	// pas d'étourdissement pendant une attaque jouée par la map : on ne coupe jamais l'animation de ses relais
	if (STUN_ANIM == "" || SPAWNING || IS_BROKEN || STATE == ST_MAPATTACK) return;
	if (now - POISE_T > POISE_WINDOW) POISE_DMG = 0.0;
	POISE_DMG += dmg;
	POISE_T = now;
	if (POISE_DMG >= POISE && now >= STUN_IMMUNE_UNTIL && STATE != ST_STUN)
	{
		POISE_DMG = 0.0;
		SetState(ST_STUN);
		SetAnim(STUN_ANIM);
		SetColor(STUN_COLOR);
	}
}

// =====================================================================================================================
// Mort (OnBreak de la hitbox -> RunScriptCode Death())
// =====================================================================================================================
function Death()
{
	if (STATE == ST_DEAD) return;
	SetState(ST_DEAD);
	IS_BROKEN = true;
	ENEMY = null;
	self.SetAbsVelocity(Vector(0, 0, 0));

	if (MODEL != null && MODEL.IsValid())
	{
		SetColor(NORMAL_COLOR);
		EntFireByHandle(MODEL, "ClearParent", "", 0, null, null);
		EntFireByHandle(MODEL, "SetAnimation", ANIM_DEATH, 0, null, null);
		if (DEATH_SOUND != "") MODEL.EmitSound(DEATH_SOUND);
		FadeOutModel(255, 0, FADE_TIME, 0.05, FADE_DELAY);
		// le modèle est supprimé par sa propre file d'événements : même si la map supprime le script avant
		// (beast : script supprimé à 4,75 s), le modèle ne reste pas à moitié transparent
		EntFireByHandle(MODEL, "Kill", "", KILL_DELAY, null, null);
	}
	EntFireByHandle(self, "RunScriptCode", "KillAll()", KILL_DELAY, null, null);
}

function FadeOutModel(alpha_start = 255, alpha_end = 0, duration = 3.3, step_time = 0.05, delay0 = 0.0)
{
	if (MODEL == null || !MODEL.IsValid()) return;
	local steps = (duration / step_time).tointeger();
	if (steps < 1) steps = 1;
	local alpha_step = (alpha_end - alpha_start) / steps.tofloat();
	for (local i = 0; i <= steps; i++)
		EntFireByHandle(MODEL, "Alpha", (alpha_start + alpha_step * i).tointeger().tostring(), delay0 + i * step_time, null, null);
}

function KillAll()
{
	IS_REMOVED = true;
	if (MODEL != null && MODEL.IsValid()) MODEL.Kill();
	if (self != null && self.IsValid()) self.Kill();
}
