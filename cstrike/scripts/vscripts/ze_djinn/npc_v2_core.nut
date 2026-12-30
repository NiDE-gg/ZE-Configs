// npc_v2_core.nut - NPC movement core (chase, patrol, ground, obstacles). Included by npc_djinn.nut.
// Moves the NPC only: attacks, damage, health and death stay on the map.

NAME_PREFIX          <- "npc_";
TICK                 <- 0.1;
TICK_JITTER          <- 0.02;

HULL_MINS            <- Vector(-16, -16, 20);
HULL_MAXS            <- Vector(16, 16, 72);
COLLISION_GROUP      <- 1;
RADIUS               <- 20.0;
BODY_HALF            <- 0.0;

SLEEP_RADIUS         <- 3000.0;
SLEEP_TICK           <- 0.5;
STILL_GRAVITY_CHECK  <- 1.0;

AGGRO_RADIUS         <- 1248.0;
LOSE_RADIUS          <- 2000.0;
LOOK_INTERVAL_MIN    <- 0.5;
LOOK_INTERVAL_MAX    <- 0.9;
LOS_INTERVAL         <- 0.3;
LOS_CANDIDATES       <- 5;
SENSE_RADIUS         <- 150.0;
MAX_Z_DIFF           <- 160.0;
SWITCH_RATIO         <- 0.7;

LOS_GRACE            <- 2.0;
MEMORY_TIME          <- 8.0;
ARRIVE_RADIUS        <- 40.0;

CHASE_SPEED          <- 190.0;
SEARCH_SPEED         <- 190.0;
STOP_RADIUS          <- 24.0;
RESUME_RADIUS        <- 34.0;
LEAD_TIME            <- 0.35;
TURN_RATE            <- 420.0;
FACE_MIN_DIST        <- 12.0;

ENCIRCLE             <- true;
ENCIRCLE_MIN         <- 2;
ENCIRCLE_MAX_SPEED   <- 90.0;
ENCIRCLE_START       <- 150.0;
ENCIRCLE_RADIUS      <- 24.0;
ENCIRCLE_STEP        <- 30.0;
SLOT_REFRESH         <- 0.5;

MAP_ATTACK_MOVE      <- 1.0;
MAP_ATTACK_TURN      <- 300.0;
MAP_ATTACK_MAX       <- 6.0;
LOCO_ANIMS           <- [];
NORMAL_COLOR         <- "255 255 255";

RECOIL_PER_DAMAGE    <- 0.0;
RECOIL_MAX           <- 320.0;
RECOIL_DECAY         <- 8.0;
POISE                <- 150.0;
POISE_WINDOW         <- 2.5;
STUN_TIME            <- 1.4;
STUN_IMMUNITY        <- 4.0;
STUN_ANIM            <- "";
STUN_COLOR           <- "130 160 255";

STUCK_CHECK          <- 0.5;
STUCK_RATIO          <- 0.25;
STUCK_SIDESTEP_TIME  <- 0.6;
STUCK_GIVEUP         <- 6;
STUCK_DEAD_DIST      <- 6.0;

PATROL               <- true;
PATROL_POINTS        <- {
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

STEP_HEIGHT          <- 18.0;
GRAVITY              <- 800.0;
MAX_FALL_SPEED       <- 1000.0;
PROBE_UP             <- 48.0;
PROBE_DOWN           <- 2000.0;
DROP_HEIGHT          <- 28.0;
CLIMB_MAX            <- 28.0;
CLIMB_SPEED          <- 320.0;
BURIED_CHECK         <- 0.5;
BURIED_UP            <- 400.0;
GROUND_HALF          <- 0.0;

SEPARATION_PUSH      <- 10.0;
SEPARATION_RUN       <- 0.65;
SEPARATION_SLACK     <- 4.0;
SEPARATION_MAX       <- 250.0;
AVOID_MARGIN         <- 32.0;
AVOID_WEIGHT         <- 0.35;
GIANT_RATIO          <- 2.0;

SPAWN_ANIM           <- "";
SPAWN_TIME           <- 0.0;

ANIM_IDLE            <- "idle";
ANIM_RUN             <- "run";
ANIM_WALK            <- "walk_all";
ANIM_DEATH           <- "death";
DEATH_SOUND          <- "";
FADE_DELAY           <- 0.0;
FADE_TIME            <- 3.3;
KILL_DELAY           <- 4.0;

ST_IDLE <- 0; ST_CHASE <- 1; ST_SEARCH <- 2; ST_WINDUP <- 3; ST_STRIKE <- 4; ST_RECOVER <- 5; ST_STUN <- 6; ST_DEAD <- 7; ST_MAPATTACK <- 8;
ST_NAMES <- ["IDLE", "CHASE", "SEARCH", "WINDUP", "STRIKE", "RECOVER", "STUN", "DEAD", "MAPATTACK"];

IS_BROKEN <- false;
IS_REMOVED <- false;
SETTLED <- false;
KILLED <- false;
SPAWNING <- false;

MODEL <- null;
HITBOX <- null;
HITBOXES <- [];
HB_HEALTH <- [];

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
SPAWN_END <- 0.0;
GROUNDED <- false;
STILL <- false;
GRAV_NEXT <- 0.0;
RUNNING <- false;
CROWD_T <- -100.0;
LAST_VZ <- 0.0;
VZ_DRIFT <- 0.0;
SAFE <- [];
SAFE_T <- 0.0;
SAFE_FROM <- null;
BURIED_NEXT <- 0.0;
STUCK_FROM <- null;
STUCK_FAR <- 0.0;
STUCK_PATH <- 0.0;
STUCK_LAST <- null;
RESCUES <- 0;
ASLEEP <- false;
MAP_ATTACKS <- 0;

if (!("KNIGHT_V2" in getroottable()))
	::KNIGHT_V2 <- { list = [], humans = [], humans_t = -1.0, slots = {} };
if (!("NV2_PREFIXES" in getroottable()))
	::NV2_PREFIXES <- ["knight_"];

// The engine keeps a reference for good on every Vector object it reads from a TraceLineEx / TraceHull table: with new
// Vectors in each trace its reference table grows all map long, and each resize (twice the size, twice the time) is a
// lag spike (#1053). So all NPCs reuse these Vectors and only change x, y, z.
if (!("NV2_TRACE" in getroottable()))
	::NV2_TRACE <- { t = {}, start = Vector(0, 0, 0), end = Vector(0, 0, 0), hullmin = Vector(0, 0, 0), hullmax = Vector(0, 0, 0) };

::NV2_CopyVec <- function(to, from) { to.x = from.x; to.y = from.y; to.z = from.z; }

// returns the shared table, valid until the next trace only
::NV2_DoTrace <- function(a, b, ign, mask, mins = null, maxs = null)
{
	local T = ::NV2_TRACE;
	local t = T.t;
	t.clear();
	::NV2_CopyVec(T.start, a);
	::NV2_CopyVec(T.end, b);
	t.start <- T.start;
	t.end <- T.end;
	t.ignore <- ign;
	t.mask <- mask;
	if (mins == null) { TraceLineEx(t); return t; }
	::NV2_CopyVec(T.hullmin, mins);
	::NV2_CopyVec(T.hullmax, maxs);
	t.hullmin <- T.hullmin;
	t.hullmax <- T.hullmax;
	TraceHull(t);
	return t;
}

::KV2_Humans <- function()
{
	local R = ::KNIGHT_V2;
	local now = Time();
	if (now - R.humans_t < 0.25) return R.humans;
	R.humans_t = now;
	R.humans = [];
	local p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null)
		if (p.GetTeam() == 3 && p.IsAlive()) R.humans.push(p);
	return R.humans;
}

::KV2_AngDiff <- function(a, b)
{
	local d = a - b;
	if (!(d > -1000000.0 && d < 1000000.0)) return 0.0;
	d = d % 360.0;
	if (d > 180.0) d -= 360.0;
	else if (d < -180.0) d += 360.0;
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
			if (("ENCIRCLE" in sc) && !sc.ENCIRCLE) continue;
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

::NV2_Prune <- function()
{
	local R = ::KNIGHT_V2;
	local now = Time();
	if (("prune_t" in R) && now >= R.prune_t && now - R.prune_t < 2.0) return;
	R.prune_t <- now;
	local alive = [];
	foreach (k in R.list)
	{
		if (k == null || !k.IsValid()) continue;
		local sc = k.GetScriptScope();
		if (sc == null || !("STATE" in sc) || sc.STATE == sc.ST_DEAD) continue;
		alive.push(k);
	}
	R.list = alive;
	local keep = {};
	foreach (key, c in R.slots) if (now >= c.t && now - c.t < 5.0) keep[key] <- c;
	R.slots = keep;
}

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

::NV2_Transparent <- function(e)
{
	if (e.IsPlayer()) return true;
	local n = e.GetName();
	foreach (p in ::NV2_PREFIXES) if (n.find(p) == 0) return true;
	return false;
}

function OnPostSpawn()
{
	MODEL = self.FirstMoveChild();
	FindHitboxes();

	self.KeyValueFromInt("movetype", 0);
	self.KeyValueFromInt("collisiongroup", COLLISION_GROUP);
	self.SetSize(HULL_MINS, HULL_MAXS);
	self.SetAngularVelocity(0, 0, 0);
	try { self.SetGravity(0.00001); } catch (e) {}
	EntFireByHandle(self, "AddOutput", "movetype 3", FrameTime(), null, null);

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
	::NV2_Prune();
	::KNIGHT_V2.list.push(self);

	LOCO = {};
	foreach (a in [ANIM_IDLE, ANIM_RUN, ANIM_WALK]) LOCO[a.tolower()] <- true;
	foreach (a in LOCO_ANIMS) LOCO[a.tolower()] <- true;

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

function FindHitboxes()
{
	HITBOXES = [];
	HB_HEALTH = [];
	HITBOX = null;
	if (MODEL == null || !MODEL.IsValid()) return;
	for (local c = MODEL.FirstMoveChild(); c != null; c = c.NextMovePeer())
	{
		if (c.GetClassname().find("func_") != 0) continue;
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

function SetState(s)
{
	STATE = s;
	STATE_T = Time();
}

FOREIGN_SEQ <- "";
FOREIGN_T   <- 0.0;
function SetAnim(name)
{
	if (MODEL == null || !MODEL.IsValid()) return;
	if (STATE != ST_DEAD && (name.tolower() in LOCO) && Time() - ANIM_T > 0.3)
	{
		local f = MODEL.GetSequenceName(MODEL.GetSequence());
		if (f != null && f != "")
		{
			f = f.tolower();
			if (!(f in LOCO) && f != CUR_ANIM.tolower())
			{
				if (f != FOREIGN_SEQ) { FOREIGN_SEQ = f; FOREIGN_T = Time(); }
				if (Time() - FOREIGN_T < MAP_ATTACK_MAX) return;
			}
			else FOREIGN_SEQ = "";
		}
	}
	if (name == CUR_ANIM)
	{
		if (Time() - ANIM_T < 0.5) return;
		local s = MODEL.GetSequenceName(MODEL.GetSequence());
		if (s == null || s == "") return;
		s = s.tolower();
		if (s == name.tolower() || !(s in LOCO)) return;
	}
	CUR_ANIM = name;
	ANIM_T = Time();
	EntFireByHandle(MODEL, "SetAnimation", name, 0, null, null);
	if (name.tolower() in LOCO) EntFireByHandle(MODEL, "SetDefaultAnimation", name, 0.02, null, null);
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
	if (d > 0.5 || d < -0.5) self.SetAbsAngles(QAngle(0, cur + d, 0));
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
	return Trace(a + Vector(0, 0, 20), b + Vector(0, 0, 20), MASK_SIGHT).fraction >= 1.0;
}

MASK_GROUND <- 0x400B;
MASK_SIGHT  <- 0x40C1;
function Trace(a, b, mask)
{
	local full = (b - a).Length();
	local from = a, ign = self, t = null;
	for (local i = 0; i < 14; i++)
	{
		t = ::NV2_DoTrace(from, b, ign, mask);
		if (t.fraction >= 1.0) return { fraction = t.fraction, pos = b, startsolid = ("startsolid" in t) && t.startsolid };
		if (!("enthit" in t) || t.enthit == null || !t.enthit.IsValid() || !::NV2_Transparent(t.enthit)) break;
		local hit = from + (b - from) * t.fraction;
		if (i > 0 && full > 8.0) hit = hit + (b - a) * (6.0 / full);
		if ((hit - a).Length() >= full) return { fraction = 1.0, pos = b, startsolid = ("startsolid" in t) && t.startsolid };
		from = hit;
		ign = t.enthit;
	}
	local pos = from + (b - from) * t.fraction;
	local fraction = (full > 0.01) ? (pos - a).Length() / full : 1.0;
	if (fraction >= 1.0) fraction = 0.9999;
	return { fraction = fraction, pos = pos, startsolid = ("startsolid" in t) && t.startsolid };
}

function ClearWorld(a, b) { return Trace(a, b, MASK_GROUND).fraction; }

function Dist2D(a, b)
{
	local dx = a.x - b.x, dy = a.y - b.y;
	return sqrt(dx * dx + dy * dy);
}

function HalfExtent(d)
{
	local hx = (HULL_MAXS.x - HULL_MINS.x) * 0.5, hy = (HULL_MAXS.y - HULL_MINS.y) * 0.5;
	return fabs(d.x) * hx + fabs(d.y) * hy;
}

function OtherRadius(sc) { return ("RADIUS" in sc) ? sc.RADIUS : 20.0; }
function OtherHalf(sc) { return ("BODY_HALF" in sc) ? sc.BODY_HALF : 0.0; }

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

function MapAnimPlaying(now)
{
	if (MODEL == null || !MODEL.IsValid() || now - ANIM_T < 0.3) return false;
	local s = MODEL.GetSequenceName(MODEL.GetSequence());
	if (s == null || s == "") return false;
	return !(s.tolower() in LOCO);
}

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
		if (RADIUS >= OtherRadius(sc) * GIANT_RATIO) continue;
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
	local drift = self.GetAbsVelocity().z - LAST_VZ;
	if (drift > 0.0) drift = 0.0; else if (drift < -120.0) drift = -120.0;
	VZ_DRIFT = VZ_DRIFT * 0.7 + drift * 0.3;
	if (STILL && v.x * v.x + v.y * v.y < 1.0 && GROUNDED && VZ_DRIFT > -1.0 && now < GRAV_NEXT) return;
	v.z = FollowGround(v, now, dt);
	if (v.x * v.x + v.y * v.y < 1.0 && v.z == 0.0)
	{
		GRAV_NEXT = now + STILL_GRAVITY_CHECK;
		if (STILL) return;
		STILL = true;
	}
	else { STILL = false; GRAV_NEXT = 0.0; }
	LAST_VZ = v.z;
	self.SetAbsVelocity(v);

	local k = 1.0 - RECOIL_DECAY * dt;
	if (k < 0.0) k = 0.0;
	RECOIL = RECOIL * k;
	if (RECOIL.Length() < 5.0) RECOIL = Vector(0, 0, 0);
}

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
		local orad = OtherRadius(sc);
		if (RADIUS >= orad * GIANT_RATIO) continue;
		local sep = (RADIUS + orad) * (RUNNING ? SEPARATION_RUN : 1.0);
		if (orad >= RADIUS * GIANT_RATIO) sep *= 0.5;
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
			if (ex * ex + ey * ey > 0.25) { dx = ex; dy = ey; }
		}
		local d = sqrt(dx * dx + dy * dy);
		if (d >= sep) continue;
		CROWD_T = Time();
		local nx, ny;
		if (d < 0.5) { local a = RandomFloat(0.0, 6.2831853); nx = cos(a); ny = sin(a); }
		else { nx = dx / d; ny = dy / d; }
		local vn = v.x * nx + v.y * ny;
		if (vn < 0.0) { v.x -= nx * vn; v.y -= ny * vn; }
		if (sep - d <= SEPARATION_SLACK) continue;
		local push = (sep - d - SEPARATION_SLACK) * SEPARATION_PUSH;
		if (push > SEPARATION_MAX) push = SEPARATION_MAX;
		v.x += nx * push; v.y += ny * push;
	}
}

function FloorAt(x, y, z, up)
{
	local a = Vector(x, y, z + up);
	local t = Trace(a, Vector(x, y, z - PROBE_DOWN), MASK_GROUND);
	if (t.fraction >= 1.0) return null;
	if (t.fraction <= 0.0 || (("startsolid" in t) && t.startsolid)) return null;
	return t;
}

function FloorHere(o)
{
	local t = FloorAt(o.x, o.y, o.z, PROBE_UP);
	return (t != null) ? t : FloorAt(o.x, o.y, o.z, STEP_HEIGHT);
}

function SurfaceAbove(o)
{
	local a = o + Vector(0, 0, PROBE_UP);
	local up = Trace(a, o + Vector(0, 0, BURIED_UP), MASK_GROUND);
	local h = up.pos.z - o.z - 2.0;
	if (h <= PROBE_UP) return null;
	local t = FloorAt(o.x, o.y, o.z, h);
	return (t != null && t.pos.z > o.z + PROBE_UP * 0.75) ? t.pos.z : null;
}

function FollowGround(v, now, dt)
{
	local o = self.GetOrigin();
	local here = FloorHere(o);
	SETTLED = false;
	local last = (SAFE.len() > 0) ? SAFE[SAFE.len() - 1] : null;

	if (here == null || now >= BURIED_NEXT || (o.z - here.pos.z > DROP_HEIGHT && ZVEL < -150.0))
	{
		BURIED_NEXT = now + BURIED_CHECK;
		local s = SurfaceAbove(o);
		if (s != null && (last == null || fabs(s - last.z) <= 96.0)) { PlaceAt(Vector(o.x, o.y, s + 1.0)); return 0.0; }
		if (here == null)
		{
			if (last != null) { PlaceAt(last); v.x = 0.0; v.y = 0.0; return 0.0; }
			GROUNDED = true; ZVEL = 0.0;
			return 0.0;
		}
	}

	local fz = here.pos.z;
	local gap = o.z - fz;
	if (gap > DROP_HEIGHT)
	{
		GROUNDED = false;
		ZVEL -= GRAVITY * dt;
		if (ZVEL < -MAX_FALL_SPEED) ZVEL = -MAX_FALL_SPEED;
		local floorV = -gap / TICK;
		return (ZVEL < floorV ? floorV : ZVEL) - VZ_DRIFT * 0.5;
	}
	GROUNDED = true;
	ZVEL = 0.0;

	if (GROUND_HALF > 0.0)
	{
		local ya = Yaw() / 57.2957795;
		local gx = cos(ya) * GROUND_HALF, gy = sin(ya) * GROUND_HALF;
		local sum = 0.0, n = 0;
		foreach (k in [1.0, -1.0])
		{
			local t = FloorAt(o.x + gx * k, o.y + gy * k, o.z, PROBE_UP + GROUND_HALF * 0.7);
			if (t != null && fabs(t.pos.z - fz) <= GROUND_HALF) { sum += t.pos.z; n++; }
		}
		if (n == 2 && sum * 0.5 > fz) fz = sum * 0.5;
	}

	local slope = 0.0;
	local sp = sqrt(v.x * v.x + v.y * v.y);
	if (sp > 1.0)
	{
		local nx = o.x + v.x * TICK, ny = o.y + v.y * TICK;
		local a = FloorAt(nx, ny, o.z, PROBE_UP);
		if (a != null)
		{
			local rise = a.pos.z - here.pos.z;
			if (rise <= CLIMB_MAX && rise >= -DROP_HEIGHT) slope = rise / TICK;
		}
	}
	local err = fz - o.z;
	SETTLED = fabs(err) < 1.5;
	local vz = slope + err * 5.0;
	if (err > 12.0 && vz < err * 8.0) vz = err * 8.0;
	if (vz > CLIMB_SPEED) vz = CLIMB_SPEED; else if (vz < -MAX_FALL_SPEED) vz = -MAX_FALL_SPEED;
	if (sp <= 1.0 && fabs(err) < 0.75) vz = 0.0;

	if (now - SAFE_T >= 0.5 && sp > 20.0 && fabs(err) < 8.0 && STUCK_COUNT == 0
		&& (SAFE_FROM == null || Dist2D(o, SAFE_FROM) > 24.0))
	{
		SAFE_FROM = o;
		SAFE_T = now;
		SAFE.push(Vector(o.x, o.y, here.pos.z + 1.0));
		if (SAFE.len() > 6) SAFE.remove(0);
	}
	if (vz == 0.0 && VZ_DRIFT > -1.0) return 0.0;
	return vz - VZ_DRIFT * 0.5;
}

function PlaceAt(p)
{
	RESCUES++;
	ZVEL = 0.0;
	GROUNDED = true;
	local o = self.GetOrigin();
	self.SetAbsOrigin(p);
}

function FitsAt(p)
{
	local t = ::NV2_DoTrace(p, p + Vector(0, 0, 1), self, MASK_GROUND, HULL_MINS, HULL_MAXS);
	return t.fraction >= 1.0 || (("enthit" in t) && t.enthit != null && t.enthit.IsValid() && ::NV2_Transparent(t.enthit));
}

function Unstick(pos)
{
	while (SAFE.len() > 0)
	{
		local p = SAFE.pop();
		if (Dist2D(p, pos) > 24.0 && FitsAt(p)) { PlaceAt(p); return true; }
	}
	local a0 = (ENEMY != null) ? atan2(ENEMY.GetOrigin().y - pos.y, ENEMY.GetOrigin().x - pos.x) : 0.0;
	foreach (r in [32.0, 64.0, 112.0, 176.0])
		for (local i = 0; i < 8; i++)
		{
			local a = a0 + ((i % 2 == 0) ? 1 : -1) * ((i + 1) / 2) * 0.7853982;
			local t = FloorAt(pos.x + cos(a) * r, pos.y + sin(a) * r, pos.z, PROBE_UP);
			if (t == null || fabs(t.pos.z - pos.z) > 48.0) continue;
			local p = t.pos + Vector(0, 0, 1);
			if (FitsAt(p)) { PlaceAt(p); return true; }
		}
	return false;
}

function CheckStuck(now, moveDir)
{
	local pos = self.GetOrigin();
	if (STUCK_LAST != null) STUCK_PATH += Dist2D(pos, STUCK_LAST);
	STUCK_LAST = pos;
	if (moveDir == null) STUCK_POS = null;
	if (now < STUCK_NEXT) return;
	if (STUCK_POS != null && WANT_SPEED > 0.0 && RECOIL.Length() < 1.0)
	{
		local moved = STUCK_PATH;
		local expected = WANT_SPEED * STUCK_CHECK;
		if (STUCK_FROM != null) { local far = Dist2D(pos, STUCK_FROM); if (far > STUCK_FAR) STUCK_FAR = far; }
		if (moved < expected * STUCK_RATIO)
		{
			if (STUCK_COUNT == 0) { STUCK_FROM = pos; STUCK_FAR = 0.0; }
			STUCK_COUNT++;
			if (STUCK_COUNT >= STUCK_GIVEUP)
			{
				STUCK_COUNT = 0;
				PATROL_GOAL = null;
				PATROL_WAIT_UNTIL = now + 0.5;
				if (STUCK_FAR < STUCK_DEAD_DIST && Unstick(pos)) pos = self.GetOrigin();
			}
			else if (moveDir != null)
			{
				STUCK_SIDE = -STUCK_SIDE;
				SIDESTEP_DIR = Vector(-moveDir.y * STUCK_SIDE, moveDir.x * STUCK_SIDE, 0);
				SIDESTEP_UNTIL = now + STUCK_SIDESTEP_TIME * (1.0 + STUCK_COUNT * 0.35);
			}
		}
		else if (now >= SIDESTEP_UNTIL) STUCK_COUNT = 0;
	}
	STUCK_POS = pos;
	STUCK_PATH = 0.0;
	STUCK_LAST = pos;
	STUCK_NEXT = now + STUCK_CHECK;
}

function NpcThink()
{
	if (STATE == ST_DEAD || IS_REMOVED || self == null || !self.IsValid()) return 99999;
	local now = Time();
	::NV2_Prune();
	local dt = now - LAST_THINK;
	if (dt <= 0.0 || dt > 0.3) dt = TICK;
	if (dt < 0.01) return TICK;
	LAST_THINK = now;

	if (SPAWNING)
	{
		if (SPAWN_TIME > 0.0 && now >= SPAWN_END) SPAWNING = false;
		Drive(null, 0, now, dt);
		if (!SPAWNING) CUR_ANIM = "";
		return TICK;
	}
	if (IS_BROKEN) { Drive(null, 0, now, dt); return TICK; }

	if (ENEMY != null && !IsValidEnemy(ENEMY))
	{
		ENEMY = null;
		NEXT_LOOK = now;
		if (STATE == ST_CHASE || STATE == ST_SEARCH) SetState(ST_IDLE);
	}

	if (STATE == ST_IDLE && ENEMY == null && GROUNDED && SETTLED && !NearHuman(SLEEP_RADIUS))
	{
		if (!ASLEEP)
		{
			ASLEEP = true;
			PATROL_GOAL = null;
			self.SetAbsVelocity(Vector(0, 0, 0));
			STILL = true;
			SetAnim(ANIM_IDLE);
		}
		else if (self.GetAbsVelocity().z < -0.02) self.SetAbsVelocity(Vector(0, 0, 0));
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

	return TICK + RandomFloat(-TICK_JITTER, TICK_JITTER);
}

function ThinkIdle(now, dt)
{
	if (now >= NEXT_LOOK)
	{
		NEXT_LOOK = now + RandomFloat(LOOK_INTERVAL_MIN, LOOK_INTERVAL_MAX);
		if (LookForEnemy()) { STOPPED = false; PATROL_GOAL = null; SetState(ST_CHASE); ThinkChase(now, dt); return; }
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
	local a0 = (pref != null) ? atan2(pref.y, pref.x) : 0.0;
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

function RunStop() { return (STOP_RADIUS > 36.0) ? STOP_RADIUS - 30.0 : 6.0; }

function LeadPoint(target, tp, d)
{
	local ev = Flat(target.GetAbsVelocity()) * LEAD_TIME;
	local l = ev.Length();
	local m = (d - RESUME_RADIUS - 60.0) * 0.5;
	if (l < 1.0 || m <= 0.0) return tp;
	if (l > m) ev = ev * (m / l);
	return tp + ev;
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

	RUNNING = Flat(ENEMY.GetAbsVelocity()).Length() > ENCIRCLE_MAX_SPEED;
	local goal = tp;
	if (d > RESUME_RADIUS)
	{
		local slot = null;
		if (ENCIRCLE && d < ENCIRCLE_START && !RUNNING)
			slot = ::KV2_SlotFor(self, ENEMY, ENCIRCLE_MIN, SLOT_REFRESH);
		if (slot != null)
		{
			local cur = atan2(my.y - tp.y, my.x - tp.x) * 57.2957795;
			local delta = ::KV2_AngDiff(slot, cur);
			if (delta > ENCIRCLE_STEP) delta = ENCIRCLE_STEP; else if (delta < -ENCIRCLE_STEP) delta = -ENCIRCLE_STEP;
			local a = (cur + delta) / 57.2957795;
			goal = tp + Vector(cos(a) * ENCIRCLE_RADIUS, sin(a) * ENCIRCLE_RADIUS, 0);
		}
		else if (LEAD_TIME > 0.0) goal = LeadPoint(ENEMY, tp, d);
	}
	if (RUNNING) STOPPED = (d < RunStop());
	else if (STOPPED) { if (d > RESUME_RADIUS + 6.0) STOPPED = false; }
	else if (d < STOP_RADIUS || (d < RESUME_RADIUS && now - CROWD_T < 0.3)) STOPPED = true;

	local dir = null;
	if (!STOPPED) dir = Steer(goal, CHASE_SPEED);
	Drive(dir, CHASE_SPEED, now, dt);
	CheckStuck(now, d > RESUME_RADIUS ? dir : null);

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

function ThinkMapAttack(now, dt)
{
	local dir = null;
	if (ENEMY != null && IsValidEnemy(ENEMY))
	{
		local tp = ENEMY.GetOrigin();
		local d = Dist2D(self.GetOrigin(), tp);
		RUNNING = Flat(ENEMY.GetAbsVelocity()).Length() > ENCIRCLE_MAX_SPEED;
		local stopR = RUNNING ? RunStop() : ((now - CROWD_T < 0.3) ? RESUME_RADIUS : STOP_RADIUS);
		if (MAP_ATTACK_MOVE > 0.0 && d > stopR) dir = Steer(LEAD_TIME > 0.0 && d > STOP_RADIUS * 1.5 ? LeadPoint(ENEMY, tp, d) : tp, CHASE_SPEED);
		FacePos(tp, MAP_ATTACK_TURN, dt);
	}
	Drive(dir, CHASE_SPEED * MAP_ATTACK_MOVE, now, dt);
	if ((now - STATE_T > 0.3 && !MapAnimPlaying(now)) || now - STATE_T > MAP_ATTACK_MAX)
	{
		CUR_ANIM = "";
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
		EntFireByHandle(MODEL, "SetAnimation", ANIM_DEATH, 0, null, null);
		if (DEATH_SOUND != "") MODEL.EmitSound(DEATH_SOUND);
		FadeOutModel(255, 0, FADE_TIME, 0.05, FADE_DELAY);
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
