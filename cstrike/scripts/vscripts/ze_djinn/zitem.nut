// zitem.nut - zombie items (extreme mode): tornado and fireball, thrown where the holder looks.
// Items are built in the Stripper (ZOMBIE ITEMS). Damage only by the map trigger_hurt.

GLOW_FWD    <- 28.0;
GLOW_UP     <- 46.0;
GLOW_HELD   <- 0.08;

TW_SPEED    <- 200.0;
TW_PUSH     <- 250;
TW_DIST     <- 1600.0;

FB_SPEED    <- 900.0;
FB_DIST     <- 1800.0;
FB_DAMAGE   <- 110;
FB_BURN     <- 6;

SND_USE     <- "djinn/item_use.mp3";
SND_FIRE    <- "ambient/fire/ignite.wav";
PrecacheSound(SND_USE);
PrecacheSound(SND_FIRE);

TYPES <- ["tornado", "fireball"];
COOLDOWN <- { tornado = 60.0, fireball = 50.0 };   // same as the Stripper and EntWatch
HAVAN <- false;   // big Havan fight: items locked
HELD <- {};
N <- 0;

function Glow(type)   { return Entities.FindByName(null, "zm_" + type + "_glow"); }
function Holder(type) { return Entities.FindByName(null, "player_zm_" + type); }

function KnifeOf(p)
{
	for (local w = null; (w = Entities.FindByClassname(w, "weapon_knife")) != null; )
		if (w.GetOwner() == p) return w;
	return null;
}

function ClearNames(type, keep)
{
	for (local p = null; (p = Entities.FindByName(p, "player_zm_" + type)) != null; )
		if (p != keep) p.KeyValueFromString("targetname", "");
}

function Held(type)
{
	local p = Holder(type), g = Glow(type);
	if (p == null) return;
	ClearNames(type, p);
	HELD[type] <- { holder = p, knife = KnifeOf(p), pressed = true };
	if (g == null) return;
	local a = p.GetAbsAngles().y * 0.0174533;
	EntFireByHandle(g, "ClearParent", "", 0.0, null, null);
	g.SetAbsOrigin(p.GetOrigin() + Vector(cos(a) * GLOW_FWD, sin(a) * GLOW_FWD, GLOW_UP));
	EntFireByHandle(g, "SetParent", "!activator", 0.01, p, null);
	EntFireByHandle(g, "SetScale", GLOW_HELD.tostring(), 0.0, null, null);
}
function HeldTornado()  { Held("tornado"); }
function HeldFireball() { Held("fireball"); }

// every 0.1 s: E key of the holder; holder dead or no longer a zombie -> item removed
function Think()
{
	if (HAVAN) LockAll();
	foreach (type, h in HELD)
	{
		if (h == null) continue;
		local p = h.holder;
		local why = !p.IsValid() ? "left" : !p.IsAlive() ? "dead" : (p.GetTeam() != 2) ? "human" : "";
		if (why != "")
		{
			if (h.knife != null && h.knife.IsValid() && (!p.IsValid() || h.knife.GetOwner() == p)) h.knife.Kill();
			local g = Glow(type);
			if (g != null) g.Kill();
			EntFire("zm_" + type + "_button", "Kill");
			ClearNames(type, null);
			HELD[type] = null;
			continue;
		}
		if (p.GetName() != "player_zm_" + type) p.KeyValueFromString("targetname", "player_zm_" + type);
		local down = (NetProps.GetPropInt(p, "m_nButtons") & 32) != 0;
		if (down && !h.pressed && !HAVAN)
		{
			local b = Entities.FindByName(null, "zm_" + type + "_button");
			if (b != null && !NetProps.GetPropBool(b, "m_bLocked"))
				EntFireByHandle(b, "Use", "", 0.0, p, p);
		}
		h.pressed = down;
	}
	return 0.1;
}

LAST_USE <- {};

// a cooldown ending during the fight does not unlock the item
function LockAll()
{
	foreach (type in TYPES)
	{
		local b = Entities.FindByName(null, "zm_" + type + "_button");
		if (b != null && !NetProps.GetPropBool(b, "m_bLocked")) EntFireByHandle(b, "Lock", "", 0.0, null, null);
	}
}

// boss dead: an item still on cooldown stays locked until its end
function HavanLock(on)
{
	HAVAN = on;
	if (on) { LockAll(); return; }
	foreach (type in TYPES)
		if (!(type in LAST_USE) || Time() - LAST_USE[type] >= COOLDOWN[type]) EntFire("zm_" + type + "_button", "Unlock");
}

function Use(type)
{
	local p = Holder(type);
	if (HAVAN || p == null || !p.IsAlive()) return;
	if (type in LAST_USE && Time() - LAST_USE[type] < 1.0) return;
	LAST_USE[type] <- Time();
	if (type == "tornado") Tornado(p);
	else Fireball(p);
}
function UseTornado()  { Use("tornado"); }
function UseFireball() { Use("fireball"); }

function Yaw(p) { return p.EyeAngles().y; }

function Dir(p)
{
	local a = Yaw(p) * 0.0174533;
	return Vector(cos(a), sin(a), 0);
}

function Launch(id, carrier, cpos, trig, tpos, part, ppos, yaw, dist, speed)
{
	local m = SpawnEntityFromTable("func_movelinear", {
		targetname = id + "m", model = carrier, origin = cpos, movedir = "0 " + yaw + " 0",
		movedistance = dist, speed = speed, startposition = 0, spawnflags = 8, rendermode = 10 });
	trig.origin <- tpos;
	local cls = trig.classname;
	delete trig.classname;
	local h = SpawnEntityFromTable(cls, trig);
	local f = SpawnEntityFromTable("info_particle_system", { targetname = id + "p", origin = ppos, effect_name = part, start_active = 1 });
	EntFireByHandle(h, "SetParent", "!activator", 0.0, m, null);
	EntFireByHandle(f, "SetParent", "!activator", 0.0, m, null);
	EntFireByHandle(m, "Open", "", 0.1, null, null);
	local life = dist / speed + 0.5;
	foreach (e in [h, f, m]) EntFireByHandle(e, "Kill", "", life, null, null);
	return m;
}

function Tornado(p)
{
	local pos = p.GetOrigin() + Dir(p) * 64.0 + Vector(0, 0, 8);
	local id = "zitem_tw" + (N++) + "_";
	Launch(id, "*151", pos + Vector(0, 0, 39),
		{ classname = "trigger_push", targetname = id + "h", model = "*150", spawnflags = 1, StartDisabled = 0,
		  filtername = "filter_humans", speed = TW_PUSH, pushdir = "0 " + Yaw(p) + " 0" }, pos + Vector(0, 0, 175),
		"custom_particle_170", pos, Yaw(p), TW_DIST, TW_SPEED);
	EmitSoundOn(SND_USE, p);
}

function Fireball(p)
{
	local pos = p.GetOrigin() + Vector(0, 0, 40) + Dir(p) * 72.0;
	local id = "zitem_fb" + (N++) + "_";
	local m = Launch(id, "*149", pos,
		{ classname = "trigger_hurt", targetname = id + "h", model = "*148", spawnflags = 1, StartDisabled = 0,
		  filtername = "filter_humans", damage = FB_DAMAGE, damagecap = 20, damagetype = 1024, damagemodel = 0, nodmgforce = 0 }, pos,
		"custom_particle_230", pos, Yaw(p), FB_DIST, FB_SPEED);
	local h = Entities.FindByName(null, id + "h");
	if (h != null) EntFireByHandle(h, "AddOutput", "OnStartTouch !activator:IgniteLifetime:" + FB_BURN + ":0:-1", 0.0, null, null);
	EmitSoundOn(SND_FIRE, m);
}

foreach (type in TYPES) ClearNames(type, null);
AddThinkToEnt(self, "Think");
