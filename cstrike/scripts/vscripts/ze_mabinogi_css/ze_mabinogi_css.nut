// ze_mabinogi_css.nut - map logic of ze_mabinogi_css for Counter-Strike: Source (Steam, VScript).
// Runs on the logic_relay "mab_script". The relay is created again every round, so this file runs once per round.
// Replaces the SourceMod plugin ze_mabinogi_css.smx 1.11 - do not use both together.
//
// Based on the CS:GO scripts of the map: addhp.nut and moving_npc.nut by Luffaren, counter_text.nut and show_health.nut by sweetS.
// NiDE: traces reuse the same Vectors, the engine leaks one reference per new Vector (see the file).
if (!("NIDE_TraceNative" in getroottable())) IncludeScript("shared/trace_reuse.nut", getroottable());

// ---------------------------------------------------------------- settings
CREDIT_TEXT      <- "My first port map to CS:S by Fletcher";
CREDIT_DELAY     <- 5.0;

FLANDRE_BONUS    <- 400;                    // extra HP of Flandre for each of the first FLANDRE_BONUS_CT humans
FLANDRE_BONUS_CT <- 4;
HEAL_MOVE        <- Vector(0, -30, -24);    // where the Heal box is moved from its place in the map: forward, left, up

TICKRATE         <- 0.10;
TARGET_DISTANCE  <- 5000.0;
RETARGET_TIME    <- 5.0;
SPEED_FORWARD    <- 0.85;
SPEED_TURNING    <- 1.0;
NPC_RADIUS       <- { co_golem = 112.0, co_pepe = 60.0, co_Flandre = 40.0 };   // how far the body stays away from walls

// ---------------------------------------------------------------- constants of the game
DMG_BULLET_BIT   <- 2;
DMG_BLAST_BIT    <- 64;
SF_NOT_SOLID     <- 16384;                  // CS:GO button flag, unknown to CS:S
GROUP_DEBRIS     <- 1;
MASK_BRUSH       <- 16395;                  // MASK_SOLID_BRUSHONLY
CHAT             <- 3;

// HP: at the start, and for every human
HP <- {
	Boss_Flandre = [350, 700], Boss_pepe = [120, 600], Castle_Golem = [100, 510],
	Purple_Orb = [1000, 170], Red_Orb = [800, 130], Blue_Orb = [800, 130], Green_Orb = [800, 150],
	White_Orb1 = [500, 50], White_Orb2 = [500, 50], White_Orb3 = [500, 50], White_Orb4 = [500, 50], White_Orb5 = [500, 50],
	Safe_box = [900, 80], wood_box = [800, 100], Secret_Brionac_of_God = [300, 5]
};

// The map calls AddHP(Boss_pepe): names without quotes, an output of the map can hold neither a quote nor a comma.
foreach (name, hp in HP)
	this[name] <- name;
foreach (name, radius in NPC_RADIUS)
	this[name] <- name;

// ---------------------------------------------------------------- state of this round
npcs       <- [];
hpName     <- null;      // whose HP has to be shown at the next tick
hpValue    <- 0;
hpShown    <- "";
shieldOn   <- false;
shieldItem <- null;
shieldRot  <- null;
shieldPart <- [];

function Alive(ent) { return ent != null && ent.IsValid(); }
function Find(name) { return Entities.FindByName(null, name); }
function Call(code, delay) { EntFireByHandle(self, "RunScriptCode", code, delay, null, null); }

// ---------------------------------------------------------------- start of the round
function Init()
{
	FixEntities();
	Tick();
	Call("Credit()", CREDIT_DELAY);
}

function Credit()
{
	ClientPrint(null, CHAT, "\x01\x04" + CREDIT_TEXT);
}

function Tick()
{
	Call("Tick()", TICKRATE);            // first, so that an error below cannot stop the clock
	FixEntities();
	for (local i = npcs.len() - 1; i >= 0; i--)
	{
		local n = npcs[i];
		if (!Alive(n.box) || !Alive(n.tf) || !Alive(n.ts))
		{
			Switch(n, "Deactivate");     // the physbox is killed when the boss dies
			npcs.remove(i);
			continue;
		}
		KeepOffWalls(n);
		Move(n);
	}
	ShowText();
}

// ---------------------------------------------------------------- CS:GO only entity behaviour
// Items and bosses are made by point_template during the round. The templates call this at once, Tick() catches the rest.
function FixEntities()
{
	local e = null;
	while ((e = Entities.FindByClassname(e, "func_button")) != null)
		if (IsNew(e) && (NetProps.GetPropInt(e, "m_spawnflags") & SF_NOT_SOLID))
			e.SetCollisionGroup(GROUP_DEBRIS);     // "not solid": players walk through, +use still works
	e = null;
	while ((e = Entities.FindByClassname(e, "func_movelinear")) != null)
		if (IsNew(e))
			FixMoveLinear(e);
}

function IsNew(e)
{
	e.ValidateScriptScope();
	local s = e.GetScriptScope();
	if ("mab_done" in s)
		return false;
	s.mab_done <- true;
	return true;
}

// A parented func_movelinear must move in the space of its parent. CS:S keeps the end positions in world space,
// so the moved part (hitbox of a boss, effect of an item) flew away.
function FixMoveLinear(e)
{
	if (e.GetMoveParent() == null)
		return;
	local p1 = NetProps.GetPropVector(e, "m_vecPosition1");
	local p2 = NetProps.GetPropVector(e, "m_vecPosition2");
	local org = e.GetLocalOrigin();
	if (p1.Length() < 0.01 && p2.Length() < 0.01)
		printl("[ze_mabinogi] cannot read the end positions of " + e.GetName());
	else if ((p1 - org).Length() >= 1.0)           // else already local
	{
		NetProps.SetPropVector(e, "m_vecPosition1", org);
		NetProps.SetPropVector(e, "m_vecPosition2", org + (p2 - p1));
		NetProps.SetPropVector(e, "m_vecFinalDest", org);
	}
	if (e.GetName().tolower() == "item_heal_m1")
		MoveHeal(e);
}

// The box is a child of the weapon and hung in front of the eyes of its owner: it goes right and down.
// The healing trigger is a child of the box and has to stay around the player.
function MoveHeal(box)
{
	box.SetLocalOrigin(box.GetLocalOrigin() + HEAL_MOVE);
	local hurt = Find("item_Heal_hurt"), cool = Find("Heal_cool");
	if (hurt != null && hurt.GetMoveParent() != null)
		hurt.SetLocalOrigin(hurt.GetLocalOrigin() - HEAL_MOVE);
	if (cool != null && cool.GetMoveParent() != null)
		cool.SetLocalOrigin(cool.GetLocalOrigin() + HEAL_MOVE);
}

// ---------------------------------------------------------------- HP by the number of humans
function Players()
{
	local all = [], last = MaxClients().tointeger();
	for (local i = 1; i <= last; i++)
	{
		local p = PlayerInstanceFromIndex(i);
		if (p != null)
			all.push(p);
	}
	return all;
}

function CountCTs()
{
	local n = 0;
	foreach (p in Players())
		if (p.GetTeam() == 3)
			n++;
	return n;
}

function AddHP(name)
{
	local cts = CountCTs();
	local hp = HP[name][0] + HP[name][1] * cts;
	if (name == Boss_Flandre)
		hp += FLANDRE_BONUS * (cts < FLANDRE_BONUS_CT ? cts : FLANDRE_BONUS_CT);
	local e = Find(name);
	if (e == null)
	{
		printl("[ze_mabinogi] AddHP: " + name + " not found");
		return;
	}
	e.AcceptInput(e.GetClassname() == "math_counter" ? "SetValue" : "SetHealth", hp.tostring(), null, null);
}

// ---------------------------------------------------------------- HP text
// OutValue of the boss counter first writes the number into the env_shake "mab_value" (it never shakes), then calls this.
function BossHP(name)
{
	local v = Find("mab_value");
	if (v == null)
		return;
	hpName = name;
	hpValue = NetProps.GetPropFloat(v, "m_Amplitude").tointeger();
}

function OrbHP(name)
{
	local e = Find(name);
	if (e == null)
		return;
	hpName = name;
	hpValue = e.GetHealth();
}

// At most ten texts per second: every new text stays in the string table of the game until the map changes.
function ShowText()
{
	if (hpName == null)
		return;
	local msg = "[" + hpName + "] HP : " + (hpValue < 0 ? 0 : hpValue);
	local t = Find("hp_text");
	hpName = null;
	if (t == null)
		return;
	if (msg != hpShown)
		t.KeyValueFromString("message", msg);
	hpShown = msg;
	t.AcceptInput("Display", "", null, null);
}

// ---------------------------------------------------------------- moving bosses (moving_npc.nut)
function NpcStart(prefix)
{
	local box = Find(prefix + "_physbox"), tf = Find(prefix + "_thruster_forward"), ts = Find(prefix + "_thruster_side");
	if (box == null || tf == null || ts == null)
	{
		printl("[ze_mabinogi] NpcStart: parts of " + prefix + " not found");
		return;
	}
	foreach (n in npcs)
		if (n.box == box)
			return;
	npcs.push({
		box = box, tf = tf, ts = ts, target = null, time = 0.0,
		radius = (prefix in NPC_RADIUS) ? NPC_RADIUS[prefix] : 40.0,
		last = box.GetOrigin(), free = null, stuck = 0
	});
}

function Switch(n, input)
{
	if (Alive(n.tf))
		n.tf.AcceptInput(input, "", null, null);
	if (Alive(n.ts))
		n.ts.AcceptInput(input, "", null, null);
}

function IsTarget(p)
{
	return Alive(p) && p.GetTeam() == 3 && p.GetHealth() > 0;
}

function Move(n)
{
	Switch(n, "Deactivate");
	if (!IsTarget(n.target) || n.time >= RETARGET_TIME)
	{
		SearchTarget(n);
		return;
	}
	n.time += TICKRATE;

	local sa = n.box.GetAbsAngles().y;
	local ta = TargetYaw(n.box.GetOrigin(), n.target.GetOrigin());
	local ang = fabs((sa - ta + 360.0) % 360.0);
	n.ts.SetAbsAngles(QAngle(0, ang >= 180.0 ? 270 : 90, 0));

	local dif = sa - ta - 180.0;
	while (dif > 360.0)  dif -= 180.0;             // kept as in the original script
	while (dif < -180.0) dif += 360.0;
	n.tf.KeyValueFromFloat("force", 3000.0 * SPEED_FORWARD);
	n.ts.KeyValueFromFloat("force", 3.0 * SPEED_TURNING * fabs(dif));

	EntFireByHandle(n.tf, "Activate", "", 0.02, null, null);
	EntFireByHandle(n.ts, "Activate", "", 0.02, null, null);
}

function TargetYaw(a, b)
{
	local x = a.x - b.x, y = a.y - b.y;
	local len = sqrt(x * x + y * y);
	if (len < 0.001)
		return 0.0;
	local c = x / len;
	local yaw = 180.0 * acos(c > 1.0 ? 1.0 : (c < -1.0 ? -1.0 : c)) / 3.14159;
	return y < 0.0 ? -yaw : yaw;
}

function SearchTarget(n)
{
	n.time = 0.0;
	n.target = null;
	local org = n.box.GetOrigin(), found = [];
	foreach (p in Players())
	{
		if (!IsTarget(p) || (p.GetOrigin() - org).Length() > TARGET_DISTANCE)
			continue;
		if (TraceLine(org + Vector(0, 0, 40), p.GetOrigin() + Vector(0, 0, 48), n.box) >= 1.0)
			found.push(p);
	}
	if (found.len() > 0)
		n.target = found[RandomInt(0, found.len() - 1)];
}

// Walls are the world and also brush entities (func_breakable, doors). Everything else on the way is passed.
function IsWall(e)
{
	if (e == null || e.entindex() == 0)
		return true;
	local c = e.GetClassname();
	return c == "func_breakable" || c == "func_brush" || c == "func_wall_toggle" || c.find("func_door") == 0;
}

// How far (0..1) the way from a to b is free. Null: it starts inside of a wall.
function FreeWay(a, b, ignore)
{
	local full = (b - a).Length(), dir = (b - a) * (1.0 / full), from = a;
	for (local i = 0; i < 12; i++)
	{
		local t = { start = from, end = b, mask = MASK_BRUSH, ignore = ignore };
		TraceLineEx(t);
		local inside = "startsolid" in t && t.startsolid;
		if (!inside && t.fraction >= 1.0)
			return 1.0;
		local e = "enthit" in t ? t.enthit : null;
		if (IsWall(e))
			return inside ? null : (t.pos - a).Length() / full;
		ignore = e;
		from = (inside ? from : t.pos) + dir * 4.0;
		if ((from - a).Length() >= full)
			return 1.0;
	}
	return 1.0;
}

// Keeps the body of the boss (much wider than its physbox) out of the walls and frees it when it is stuck.
function KeepOffWalls(n)
{
	local org = n.box.GetOrigin(), eye = org + Vector(0, 0, 40);
	local lox = 0.0, hix = 0.0, loy = 0.0, hiy = 0.0, near = false;
	for (local i = 0; i < 8; i++)
	{
		local a = 0.785398 * i;
		local dir = Vector(cos(a), sin(a), 0);
		local free = FreeWay(eye, eye + dir * n.radius, n.box);
		if (free == null)
			continue;
		local depth = n.radius * (1.0 - free);
		if (depth <= 0.5)
			continue;
		near = true;
		local x = -dir.x * depth, y = -dir.y * depth;
		if (x > hix) hix = x;
		if (x < lox) lox = x;
		if (y > hiy) hiy = y;
		if (y < loy) loy = y;
	}
	local push = Vector(lox + hix, loy + hiy, 0), len = push.Length();
	if (len > 1.0)
	{
		org = org + push * ((len > 30.0 ? 30.0 : len) / len);   // stronger than the thruster, so the body stays out
		Place(n.box, org);
	}
	else if (!near)
		n.free = org;

	// 5 seconds without moving while the target is far away: back to the last free place
	if ((org - n.last).Length() > 24.0 || !IsTarget(n.target))
	{
		n.last = org;
		n.stuck = 0;
		return;
	}
	local to = n.target.GetOrigin();
	if ((Vector(to.x, to.y, org.z) - org).Length() < n.radius + 100.0)
	{
		n.stuck = 0;
		return;
	}
	n.stuck++;
	if (n.stuck >= 50 && n.free != null)
	{
		Place(n.box, n.free);
		n.box.AcceptInput("EnableMotion", "", null, null);      // the engine freezes a box that is stuck in a wall
		n.box.AcceptInput("Wake", "", null, null);
		n.last = n.free;
		n.stuck = 0;
	}
}

function Place(e, org)
{
	e.Teleport(true, org, false, QAngle(0, 0, 0), false, Vector(0, 0, 0));
}

// ---------------------------------------------------------------- Shield (zombie item)
// For 8 seconds four turning panels stop bullets and the shell stops blasts. In CS:GO its func_physbox parts were
// switched on for that time, CS:S physboxes have no Enable / Disable. It protects zombies only.
function ShieldUse()                       // item_Shield_filter OnPass: the owner pressed E and the item was ready
{
	shieldItem = Find("item_Shield");
	shieldRot  = Find("item_Shield_rot");
	shieldPart = [Find("item_Shield_R1"), Find("item_Shield_R2"), Find("item_Shield_R3"), Find("item_Shield_R4"), Find("item_Shield_m1")];
	Call("ShieldSet(true)", 0.1);          // the same times as in the map
	Call("ShieldSet(false)", 8.1);
}

function ShieldSet(on) { shieldOn = on; }

function ShieldStops(p)
{
	if (!shieldOn || !Alive(shieldItem) || !Alive(shieldRot))
		return false;
	local victim = p.const_entity;
	if (!Alive(victim) || !victim.IsPlayer() || victim.GetTeam() != 2)
		return false;
	local owner = shieldItem.GetOwner();
	if (!Alive(owner) || !owner.IsPlayer() || owner.GetHealth() <= 0)
		return false;
	local org = owner.GetOrigin(), yaw = owner.GetAbsAngles().y;      // a carried weapon sits at the origin of its owner

	if (p.damage_type & DMG_BLAST_BIT)
	{
		if (!Alive(p.inflictor) || p.inflictor.IsPlayer())
			return false;
		return PartHit(shieldPart[4], org, yaw, 0.0, null, p.inflictor.GetOrigin(), victim.GetOrigin() + Vector(0, 0, 36), true);
	}
	if (!(p.damage_type & DMG_BULLET_BIT) || !Alive(p.attacker) || !p.attacker.IsPlayer())
		return false;
	local rorg = shieldRot.GetLocalOrigin(), ryaw = shieldRot.GetLocalAngles().y;
	for (local i = 0; i < 4; i++)
		if (PartHit(shieldPart[i], org, yaw, ryaw, rorg, p.attacker.EyePosition(), p.damage_position, false))
			return true;
	return false;
}

// Does the line from -> to go through the part? outside: the line must start outside (a blast inside of the shell is not stopped).
function PartHit(part, root, yaw, rotyaw, rorg, from, to, outside)
{
	if (!Alive(part))
		return false;
	local center = root;
	if (rorg != null)
		center = center + Turn(rorg, yaw);
	center = center + Turn(part.GetLocalOrigin(), yaw + rotyaw);

	local a = Turn(from - center, -(yaw + rotyaw)), b = Turn(to - center, -(yaw + rotyaw));
	local lo = part.GetBoundingMins(), hi = part.GetBoundingMaxs();
	local s = [[a.x, b.x, lo.x, hi.x], [a.y, b.y, lo.y, hi.y], [a.z, b.z, lo.z, hi.z]];
	local t0 = 0.0, t1 = 1.0, inside = true;
	foreach (k in s)
	{
		local out = k[0] < k[2] || k[0] > k[3];
		if (out)
			inside = false;
		local d = k[1] - k[0];
		if (fabs(d) < 0.0001)
		{
			if (out)
				return false;
			continue;
		}
		local n = (k[2] - k[0]) / d, f = (k[3] - k[0]) / d;
		if (n > f)
		{
			local x = n;
			n = f;
			f = x;
		}
		if (n > t0) t0 = n;
		if (f < t1) t1 = f;
		if (t0 > t1)
			return false;
	}
	return !(outside && inside);
}

function Turn(v, yaw)
{
	local r = yaw * 0.0174533, c = cos(r), s = sin(r);
	return Vector(v.x * c - v.y * s, v.x * s + v.y * c, v.z);
}

// The damage hook lives in the root table and stays there when the round ends, so it is registered only once.
// Every round gives it the functions of the new relay.
::MAB_ROUND <- this;
if (!("MAB_HOOKS" in getroottable()))
{
	::MAB_HOOKS <- {
		function OnScriptHook_OnTakeDamage(p)
		{
			if (::MAB_ROUND.shieldOn && ::MAB_ROUND.ShieldStops(p))
			{
				p.damage = 0;
				p.early_out <- true;
			}
		}
	};
}
{
	local known = false;
	if ("ScriptHookCallbacks" in getroottable() && "OnTakeDamage" in ::ScriptHookCallbacks)
		foreach (s in ::ScriptHookCallbacks.OnTakeDamage)
			if (s == ::MAB_HOOKS)
				known = true;
	if (!known)
		__CollectGameEventCallbacks(::MAB_HOOKS);
}

// "self" and the other entities do not exist yet while this file runs: OnSpawn of the relay calls Init().
