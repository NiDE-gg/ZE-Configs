// Simpsons house event for ze_simpsons_extreme_xmas_v2 (house_script, logic_script, loaded every round).
// It is one of the random events (events.nut "house", same chance as the others), but only after normal mode was
// beaten (::SIMP_HOUSE, set by ExtremeUnlock) and until the house is beaten (HouseWin locks it again).
// Never in a santa round, an extreme round becomes a house round instead (the next round is extreme again).
// Chat: when the humans find the exit and when the zombies come to the next layer.
// Top of the screen: the layer you are on (game_text). Silent Hill fog (santa_fog, santa mode turns it off again).
//
// Everything happens in the big empty sky box above the map, HOUSE_FLOORS layers under each other:
//   - A layer is a house with a ground floor and an upstairs. It starts in the hall (2 to 4 of its doors lead on), the
//     rooms of the Simpsons house (real sizes, each with its own doors) are put door to door at random, ways that bend
//     with few side rooms. The foyer with the stairs leads up: the upstairs rooms grow from its landing.
//     At most HOUSE_LINKS more doors join 2 rooms that touch. Other doorways where 2 rooms meet get a door that can be
//     shot open (func_breakable, HOUSE_DOORHP). Doors that lead nowhere are closed doors that can't break.
//     The green room with the stairs down (EXIT sign) is put at the end of the longest way (ground or upstairs).
//   - Humans start in the hall of layer 1, zombies wait in a closed room and come in HOUSE_ZDELAY seconds later.
//   - Like Silent Hill: when the first human goes down the stairs, a marker (seen through walls) shows the stairs to the
//     other humans, and every human who goes down comes out in the hall of the next layer. HOUSE_ZDELAY seconds later
//     the zombies come to the next layer, and humans still on the old one come with them. Zombies can't take the
//     stairs (back to the hall).
//   - Layers 1 and 2 are made at the start, the one after the next one when a layer is done. A layer is removed when
//     the zombies leave it.
//   - Last layer: the stairs lead out. When the first human is out, everybody has HOUSE_ESCAPE seconds to get out too,
//     then the zombies and every human still inside die (humans win).
//   - The rest of the map isn't used in a house round, so its props / triggers / sounds etc. are removed (HOUSE_KILL).
// Rooms: house_m_<room> in the storage (func_movelinear that never moves, all furniture is part of it), its origin is
// the middle of its cell (0, 0). Closed door: house_m_plug (made for the east side of a cell, turned to fit).
// Copies are made with SpawnEntityFromTable from the brush model (the light is baked in it). The stored ones are only
// read (model name) and removed at every round start, so they take no edicts.
// Not func_brush: CS:S keeps func_brush entities between rounds (they would never go away / never come back).
// Some rooms have a copy with a flickering light (<room>_flick, sparks at the lamp) or with the light off (<room>_dark),
// HOUSE_ODD % of those rooms use them.
// Testing: sm_forceinput event_next_house Trigger (or the HOUSE button in the admin room) = house next round
// (also when it's locked). The console says how every layer was made ("[house] layer 1: ...").
// ent_fire house_script RunScriptCode "HouseDebug()" = what the script can find.
// Music: HOUSE_MUSIC, one ambient_generic per song (play everywhere, start silent, not looped, "#" in front of the
// sound), with the song length in seconds. A random one plays, then the next one when it ends.

HOUSE_C      <- 256.0;                          // cell size
HOUSE_GN     <- 24;                             // a layer is 24 x 24 cells (the hall is in the middle)
HOUSE_X0     <- -3072.0;
HOUSE_Y0     <- -3072.0;
HOUSE_LH     <- 256.0;                          // upstairs is this much higher
HOUSE_FLOORS <- 7;                              // layers
HOUSE_ZF     <- [0.0, 14848.0, 13824.0, 12800.0, 11776.0, 10752.0, 9728.0, 8704.0];   // ground floor of layer 1..7 (big sky box)
HOUSE_GROUND <- 20;                             // rooms on the ground floor (without the hall, the stairs, the exit)
HOUSE_UPPER  <- 16;                             // rooms upstairs
HOUSE_STAIRS <- [3, 8];                         // the stairs come after this many ground rooms (random from .. to)
HOUSE_WAYS   <- [2, 4];                         // doors of the hall that lead on: random from .. to
HOUSE_LINKS  <- 2;                              // most extra doors between 2 rooms that touch
HOUSE_DOORHP <- 500;                            // health of the doors that can be shot open
HOUSE_SIDE   <- 25;                             // % a way grows from an older room (side rooms / dead ends)
HOUSE_POOL0  <- ["living", "kitchen", "dining", "family", "garage", "laundry", "corridor", "corridor2"];
HOUSE_POOL1  <- ["master", "bart", "lisa", "maggie", "bath", "uphall", "uphall2"];
HOUSE_MAX    <- { corridor = 4, corridor2 = 4, uphall = 4, uphall2 = 4 };     // most of a room on a layer (else HOUSE_MAXDEF)
HOUSE_MAXDEF <- 3;
// Silent Hill items: a flare (sprite trail) in the hall of layer 1, and HOUSE_ITEMS lamps / hammers on every layer
// (random rooms, not the hall, the stairs or the exit). point_templates house_it_*_tmpl, made by house_it_*_maker.
HOUSE_ITEMS  <- [1, 2];                         // items on a layer: random from .. to (2 = a lamp and a hammer)
HOUSE_ITEMZ  <- 32.0;                           // items float still (start constrained) this high over the floor
HOUSE_ITEMW  <- 88.0;                           // in a room an item is 40 in front of the wall of one of its doors (always clear)
HOUSE_WALLD  <- 64.0;                           // the hammer's plank wall goes this far in front of you
HOUSE_ZDELAY <- 30.0;                           // the zombies come this many seconds after the humans
HOUSE_ESCAPE <- 20.0;                           // last layer: seconds to get out after the first human is out
HOUSE_ODD    <- 30;                             // % of the rooms with a flickering light / the light off (if it has one)
HOUSE_FOG    <- ["170 170 165", 0, 950];        // Silent Hill fog: colour, start, end
HOUSE_CAGE   <- [Vector(8192, -12800, 9216), Vector(8960, -12032, 9440)];     // zombie waiting room (inside)
HOUSE_WIN    <- [Vector(10240, -12800, 9216), Vector(11264, -11776, 9504)];   // outside the house (win room)
HOUSE_MUSIC  <- [                               // [ambient_generic, seconds] - add more songs here
	["house_music1", 97.0],                     // Pianissimo Epilogue
	["house_music2", 124.5],                    // Two Evils
	["house_music3", 156.0],                    // No Excuses
	["house_music4", 97.5],                     // The Day Of Night
	["house_music5", 135.4],                    // Searching The Past
	["house_music6", 72.5]                      // Blank Fairy
];

// ROOM DEFS BEGIN (made by the VMF build, the same rooms as the VMF)
// name = { w, d (cells of 256), lv (level it goes on: 0 ground, 1 upstairs, -1 any), levels (high),
//          pit (stairs down under the floor), doors = [[i, j, side (0 E 1 N 2 W 3 S), level], ...] }
HOUSE_DEFS <- {
	hall = { w = 2, d = 2, lv = 0, levels = 1, pit = 0, doors = [[0, 0, 3, 0], [1, 1, 1, 0], [0, 1, 2, 0], [1, 0, 0, 0]] },
	living = { w = 2, d = 3, lv = 0, levels = 1, pit = 0, doors = [[0, 0, 3, 0], [1, 2, 1, 0], [1, 2, 0, 0]] },
	kitchen = { w = 3, d = 2, lv = 0, levels = 1, pit = 0, doors = [[1, 0, 3, 0], [0, 0, 2, 0], [2, 1, 0, 0]] },
	dining = { w = 2, d = 2, lv = 0, levels = 1, pit = 0, doors = [[1, 0, 3, 0], [0, 0, 2, 0], [0, 1, 1, 0]] },
	family = { w = 2, d = 3, lv = 0, levels = 1, pit = 0, doors = [[0, 0, 3, 0], [0, 2, 2, 0], [1, 2, 1, 0]] },
	garage = { w = 3, d = 3, lv = 0, levels = 1, pit = 0, doors = [[1, 0, 3, 0], [0, 2, 2, 0]] },
	laundry = { w = 1, d = 2, lv = 0, levels = 1, pit = 0, doors = [[0, 0, 3, 0], [0, 1, 1, 0]] },
	corridor = { w = 1, d = 3, lv = 0, levels = 1, pit = 0, doors = [[0, 0, 3, 0], [0, 2, 1, 0], [0, 1, 0, 0], [0, 1, 2, 0]] },
	corridor2 = { w = 1, d = 2, lv = 0, levels = 1, pit = 0, doors = [[0, 0, 3, 0], [0, 1, 1, 0], [0, 0, 2, 0]] },
	master = { w = 2, d = 3, lv = 1, levels = 1, pit = 0, doors = [[0, 0, 3, 0], [1, 2, 1, 0]] },
	bart = { w = 2, d = 2, lv = 1, levels = 1, pit = 0, doors = [[0, 0, 3, 0], [1, 1, 0, 0]] },
	lisa = { w = 2, d = 2, lv = 1, levels = 1, pit = 0, doors = [[1, 0, 3, 0], [0, 0, 2, 0]] },
	maggie = { w = 2, d = 2, lv = 1, levels = 1, pit = 0, doors = [[0, 0, 3, 0], [1, 1, 1, 0]] },
	bath = { w = 2, d = 1, lv = 1, levels = 1, pit = 0, doors = [[0, 0, 3, 0]] },
	uphall = { w = 1, d = 3, lv = 1, levels = 1, pit = 0, doors = [[0, 0, 3, 0], [0, 2, 1, 0], [0, 1, 0, 0], [0, 1, 2, 0]] },
	uphall2 = { w = 1, d = 2, lv = 1, levels = 1, pit = 0, doors = [[0, 0, 3, 0], [0, 1, 1, 0], [0, 1, 0, 0]] },
	stairs = { w = 2, d = 3, lv = 0, levels = 2, pit = 0, doors = [[1, 0, 3, 0], [1, 1, 0, 0], [0, 2, 2, 0], [0, 2, 1, 1], [1, 2, 1, 1], [1, 2, 0, 1]] },
	exit = { w = 2, d = 2, lv = -1, levels = 1, pit = 1, doors = [[0, 0, 3, 0], [1, 0, 3, 0], [0, 0, 2, 0], [1, 0, 0, 0]] },
};
HOUSE_VARIANT <- { living = "living_flick", kitchen = "kitchen_flick", garage = "garage_flick", laundry = "laundry_flick", bart = "bart_flick", corridor = "corridor_flick", dining = "dining_dark", family = "family_dark", bath = "bath_dark", maggie = "maggie_dark", lisa = "lisa_dark", master = "master_dark" };
// ROOM DEFS END

HOUSE_DIR    <- [[1, 0], [0, 1], [-1, 0], [0, -1]];   // sides: 0 E, 1 N, 2 W, 3 S
// no func_brush here: CS:S doesn't make them again at a round restart
HOUSE_KILL   <- ["prop_dynamic", "prop_dynamic_override", "prop_physics", "prop_physics_multiplayer", "prop_physics_override",
                 "func_breakable", "func_door", "func_door_rotating", "func_movelinear", "func_tracktrain", "func_rotating",
                 "func_physbox", "func_physbox_multiplayer", "func_precipitation", "func_ladder",
                 "trigger_hurt", "trigger_multiple", "trigger_once", "trigger_teleport", "trigger_push",
                 "info_particle_system", "env_sprite", "point_tesla", "path_track", "env_entity_maker", "ambient_generic",
                 "phys_thruster", "phys_motor", "phys_keepupright", "env_shake", "env_explosion", "info_teleport_destination",
                 "point_teleport", "env_screenoverlay", "point_worldtext", "env_beam", "env_laser", "env_steam", "env_fire"];
HOUSE_KEEP   <- { mini_omg = true };            // kept besides every house_* entity

HOUSE_ON    <- false;
HOUSE_HF    <- 0;          // layer of the humans (0 = not in the house yet)
HOUSE_ZFL   <- 0;          // layer of the zombies (0 = waiting room)
HOUSE_OUT   <- false;      // somebody got out of the last layer
HOUSE_WON   <- false;
HOUSE_START <- array(HOUSE_FLOORS + 1, null);     // hall middle of each layer
HOUSE_EXIT  <- array(HOUSE_FLOORS + 1, null);     // stairs room middle of each layer
HOUSE_ENTS  <- [];
for (local f = 0; f <= HOUSE_FLOORS; f++)
	HOUSE_ENTS.append([]);
HOUSE_MADE  <- array(HOUSE_FLOORS + 1, false);
HOUSE_FAIL  <- 0;
HOUSE_MUS   <- -1;         // song playing now
HOUSE_MTOK  <- 0;
HOUSE_SFT   <- "SpawnEntityFromTable" in getroottable();
HOUSE_TEXT  <- array(HOUSE_FLOORS + 1, null);     // game_text "LAYER n"
HOUSE_TICKS <- 0;
if (!("SIMP_HOUSE" in getroottable()))
	::SIMP_HOUSE <- false;

// "self" isn't there when the script runs another way, so find the entity by name instead
HOUSE_TIMER <- ("self" in this && self != null) ? self : Entities.FindByName(null, "house_script");

function HouseLater(code, delay) { EntFireByHandle(HOUSE_TIMER, "RunScriptCode", code, delay, null, null); }

// ExtremeUnlock (extreme.nut): normal beaten (trigger_win / santa true ending) -> the house is a random event now
function HouseUnlock()
{
	::SIMP_HOUSE = true;
	printl("[house] the Simpsons house is unlocked (random event until it is beaten)");
}

// ---- the stored rooms: brush model names, then they are removed ----
HOUSE_NAMES <- ["exit_trig", "plug", "plug2", "pre_marker", "pre_spark", "pre_glow", "pre_glow2", "pre_trail"];
foreach (n, d in HOUSE_DEFS)
	HOUSE_NAMES.append(n);
foreach (n, v in HOUSE_VARIANT)
	HOUSE_NAMES.append(v);
if (!("HOUSE_MODELS" in getroottable()))
	::HOUSE_MODELS <- {};
foreach (n in HOUSE_NAMES)
{
	local o = Entities.FindByName(null, "house_m_" + n);
	if (o == null)
		continue;
	::HOUSE_MODELS[n] <- o.GetModelName();
	EntFireByHandle(o, "Kill", "", 0.0, null, null);
}

// ---- small helpers ----
function HouseVec(v) { return v.x + " " + v.y + " " + v.z; }
function HouseShuffle(a)
{
	for (local k = a.len() - 1; k > 0; k--)
	{
		local r = RandomInt(0, k);
		local tmp = a[k];
		a[k] = a[r];
		a[r] = tmp;
	}
	return a;
}
function HouseRotC(i, j, k)        // a cell offset (or any x, y) turned by k * 90 degrees
{
	if (k == 1) return [-j, i];
	if (k == 2) return [-i, -j];
	if (k == 3) return [j, -i];
	return [i, j];
}
function HouseKey(i, j, lv) { return i + j * 1000 + lv * 1000000; }
function HouseBase(name)
{
	foreach (b, v in HOUSE_VARIANT)
		if (v == name)
			return b;
	return name;
}
function HousePrint(text)
{
	if ("ClientPrint" in getroottable())
		ClientPrint(null, 3, "\x01" + text);
	else
		EntFire("console", "Command", "say " + text, 0.0);
}
function HouseCellXY(i, j) { return [HOUSE_X0 + HOUSE_C * i + HOUSE_C * 0.5, HOUSE_Y0 + HOUSE_C * j + HOUSE_C * 0.5]; }
// world middle of a placed room (at its floor)
function HouseRoomMid(f, r)
{
	local c = HouseCellXY(r.oi, r.oj);
	local m = HouseRotC((r.def.w - 1) * HOUSE_C * 0.5, (r.def.d - 1) * HOUSE_C * 0.5, r.k);
	return Vector(c[0] + m[0], c[1] + m[1], HOUSE_ZF[f] + HOUSE_LH * r.lv);
}

// ---- copies ----
function HouseCopy(name, pos, yaw, newname, f)
{
	if (!HOUSE_SFT || !(name in ::HOUSE_MODELS))
	{
		HOUSE_FAIL++;
		printl("[house] spawn failed: house_m_" + name + (HOUSE_SFT ? " is not in the map" : " (no SpawnEntityFromTable)"));
		return null;
	}
	local kv = { targetname = newname, model = ::HOUSE_MODELS[name], origin = HouseVec(pos), angles = "0 " + yaw + " 0" };
	if (name == "plug2")
	{
		kv.health <- HOUSE_DOORHP.tostring();
		kv.material <- "1";
		kv.spawnflags <- "0";
		kv.propdata <- "0";
		kv.explodemagnitude <- "0";
		kv.disableshadows <- "1";
		local b = SpawnEntityFromTable("func_breakable", kv);
		if (b != null)
			HOUSE_ENTS[f].append(b);
		return b;
	}
	if (name == "exit_trig")
	{
		kv.spawnflags <- "1";
		kv.wait <- "0.1";
		kv.StartDisabled <- "0";
		kv.OnStartTouch <- "house_script,RunScriptCode,HouseExitTouch(),0,-1";
	}
	else
	{
		kv.movedir <- "0 0 0";
		kv.movedistance <- "0";
		kv.speed <- "100";
		kv.startposition <- "0";
		kv.blockdamage <- "0";
		kv.spawnflags <- "0";
		kv.disableshadows <- "1";
		kv.rendermode <- "0";
		kv.renderamt <- "255";
		kv.rendercolor <- "255 255 255";
	}
	local e = SpawnEntityFromTable(name == "exit_trig" ? "trigger_multiple" : "func_movelinear", kv);
	if (e == null)
	{
		HOUSE_FAIL++;
		printl("[house] SpawnEntityFromTable failed: " + name);
		return null;
	}
	HOUSE_ENTS[f].append(e);
	return e;
}

// ---- making a layer ----
// B = { occ = {cell key -> room}, rooms = [{ name, def, oi, oj, k, lv, nb }], doors = [{ room, i, j, side, lv, st }] }
// door st: 0 free, 1 open (leads to a room), 2 closed
function HouseFits(B, def, oi, oj, k, lv)
{
	if (lv < 0 || lv + def.levels > 2)
		return false;
	for (local a = 0; a < def.w; a++)
		for (local b = 0; b < def.d; b++)
		{
			local r = HouseRotC(a, b, k);
			local ci = oi + r[0];
			local cj = oj + r[1];
			if (ci < 1 || cj < 1 || ci >= HOUSE_GN - 1 || cj >= HOUSE_GN - 1)
				return false;
			for (local l = 0; l < def.levels; l++)
				if (HouseKey(ci, cj, lv + l) in B.occ)
					return false;
			if (def.pit && lv > 0 && (HouseKey(ci, cj, lv - 1) in B.occ))
				return false;            // the stairs down go into the ground floor
		}
	return true;
}
function HousePlace(B, name, oi, oj, k, lv)
{
	local def = HOUSE_DEFS[name];
	local id = B.rooms.len();
	B.rooms.append({ name = name, def = def, oi = oi, oj = oj, k = k, lv = lv, nb = [] });
	for (local a = 0; a < def.w; a++)
		for (local b = 0; b < def.d; b++)
		{
			local r = HouseRotC(a, b, k);
			for (local l = 0; l < def.levels; l++)
				B.occ[HouseKey(oi + r[0], oj + r[1], lv + l)] <- id;
			if (def.pit && lv > 0)
				B.occ[HouseKey(oi + r[0], oj + r[1], lv - 1)] <- id;
		}
	foreach (s in def.doors)
	{
		local r = HouseRotC(s[0], s[1], k);
		B.doors.append({ room = id, i = oi + r[0], j = oj + r[1], side = (s[2] + k) % 4, lv = lv + s[3], st = 0 });
	}
	return id;
}
// put room `name` on the free door di (one of its own doors on it), true if it fits
function HouseAttach(B, di, name)
{
	local s = B.doors[di];
	local def = HOUSE_DEFS[name];
	local d = HOUSE_DIR[s.side];
	local ni = s.i + d[0];
	local nj = s.j + d[1];
	local opts = HouseShuffle(clone def.doors);
	foreach (t in opts)
	{
		local lv = s.lv - t[3];
		if (def.lv >= 0 && lv != def.lv)
			continue;
		local k = (s.side + 2 - t[2] + 8) % 4;
		local r = HouseRotC(t[0], t[1], k);
		local oi = ni - r[0];
		local oj = nj - r[1];
		if (!HouseFits(B, def, oi, oj, k, lv))
			continue;
		local first = B.doors.len();
		local id = HousePlace(B, name, oi, oj, k, lv);
		for (local q = first; q < B.doors.len(); q++)
		{
			local u = B.doors[q];
			if (u.i == ni && u.j == nj && u.lv == s.lv && u.side == (s.side + 2) % 4)
			{
				u.st = 1;
				break;
			}
		}
		s.st = 1;
		B.rooms[s.room].nb.append(id);
		B.rooms[id].nb.append(s.room);
		return true;
	}
	return false;
}
function HousePick(pool, used)
{
	local ok = [];
	foreach (n in pool)
	{
		local most = (n in HOUSE_MAX) ? HOUSE_MAX[n] : HOUSE_MAXDEF;
		if (!(n in used) || used[n] < most)
			ok.append(n);
	}
	if (ok.len() == 0)
		ok = pool;
	return ok[RandomInt(0, ok.len() - 1)];
}
// a free door on level lv: mostly one of the newest room's (long ways), sometimes an older one (side rooms)
function HouseFreeDoor(B, lv)
{
	local free = [];
	for (local q = B.doors.len() - 1; q >= 0; q--)
		if (B.doors[q].st == 0 && B.doors[q].lv == lv)
			free.append(q);
	if (free.len() == 0)
		return -1;
	if (RandomInt(0, 99) < HOUSE_SIDE)
		return free[RandomInt(0, free.len() - 1)];
	local newest = B.doors[free[0]].room;
	local mine = [];
	foreach (q in free)
		if (B.doors[q].room == newest)
			mine.append(q);
	return mine[RandomInt(0, mine.len() - 1)];
}

function HouseBuild(f)
{
	if (HOUSE_MADE[f])
		return;
	HOUSE_MADE[f] = true;
	HOUSE_ENTS[f] = [];
	local B = { occ = {}, rooms = [], doors = [] };
	local c = HOUSE_GN / 2;
	HousePlace(B, "hall", c, c, RandomInt(0, 3), 0);
	local hd = HouseShuffle([0, 1, 2, 3]);
	local ways = RandomInt(HOUSE_WAYS[0], HOUSE_WAYS[1]);
	for (local q = ways; q < 4; q++)
		B.doors[hd[q]].st = 2;

	local count = [0, 0];
	local used = {};
	// one room on every open door of the hall first (the ways out of the start)
	for (local q = 0; q < 4; q++)
		if (B.doors[q].st == 0)
			for (local t = 0; t < 8; t++)
			{
				local name = HousePick(HOUSE_POOL0, used);
				if (HouseAttach(B, q, name))
				{
					count[0]++;
					used[name] <- (name in used) ? used[name] + 1 : 1;
					break;
				}
			}
	local stairsAt = RandomInt(HOUSE_STAIRS[0], HOUSE_STAIRS[1]);
	local stairs = false;
	local tries = 0;
	while ((count[0] < HOUSE_GROUND || (stairs && count[1] < HOUSE_UPPER)) && tries < 2500)
	{
		tries++;
		local lv = 0;
		if (stairs && count[1] < HOUSE_UPPER && (count[0] >= HOUSE_GROUND || RandomInt(0, 1) == 0))
			lv = 1;
		local di = HouseFreeDoor(B, lv);
		if (di < 0)
		{
			if (lv == 0 && (stairs || tries > 50))
			{
				count[0] = HOUSE_GROUND;           // no free doors left down here
				if (!stairs)
					break;
			}
			if (lv == 1)
				count[1] = HOUSE_UPPER;
			continue;
		}
		local name = (lv == 0 && !stairs && count[0] >= stairsAt) ? "stairs" : HousePick(lv == 0 ? HOUSE_POOL0 : HOUSE_POOL1, used);
		if (HouseAttach(B, di, name))
		{
			if (name == "stairs")
				stairs = true;
			else
			{
				count[lv]++;
				used[name] <- (name in used) ? used[name] + 1 : 1;
			}
		}
		else if (RandomInt(0, 9) == 0)
			B.doors[di].st = 2;                        // nothing fits here
	}

	// rooms away from the hall
	local dist = array(B.rooms.len(), -1);
	dist[0] = 0;
	local qq = [0];
	for (local qi = 0; qi < qq.len(); qi++)
		foreach (n in B.rooms[qq[qi]].nb)
			if (dist[n] < 0)
			{
				dist[n] = dist[qq[qi]] + 1;
				qq.append(n);
			}
	// the stairs down: on a free door of the farthest room it fits on
	local cand = [];
	foreach (q, s in B.doors)
		if (s.st == 0)
			cand.append([dist[s.room] * 100 + RandomInt(0, 99), q]);
	cand.sort(function(a, b) { return b[0] <=> a[0]; });
	local exitRoom = -1;
	foreach (cq in cand)
		if (HouseAttach(B, cq[1], "exit"))
		{
			exitRoom = B.rooms.len() - 1;
			break;
		}
	if (exitRoom < 0)
		foreach (q, s in B.doors)               // no free door fits: try the closed ones
			if (s.st == 2)
			{
				s.st = 0;
				if (HouseAttach(B, q, "exit"))
				{
					exitRoom = B.rooms.len() - 1;
					break;
				}
				s.st = 2;
			}

	// a few more doors between rooms that touch
	local at = {};
	foreach (q, s in B.doors)
		if (s.st == 0)
			at[HouseKey(s.i, s.j, s.lv) * 4 + s.side] <- q;
	local links = [];
	foreach (q, s in B.doors)
		if (s.st == 0)
		{
			local d = HOUSE_DIR[s.side];
			local key = HouseKey(s.i + d[0], s.j + d[1], s.lv) * 4 + (s.side + 2) % 4;
			if ((key in at) && at[key] > q)
				links.append([q, at[key]]);
		}
	HouseShuffle(links);
	local breaks = [];
	for (local l = 0; l < links.len(); l++)
	{
		local st = (l < HOUSE_LINKS) ? 1 : 3;      // 3 = a door that can be shot open (one entity for both sides)
		B.doors[links[l][0]].st = st;
		B.doors[links[l][1]].st = st;
		if (st == 3)
			breaks.append(links[l][0]);
	}

	// make it: rooms, closed doors, the stairs trigger, sparks
	foreach (id, r in B.rooms)
	{
		local name = r.name;
		if ((name in HOUSE_VARIANT) && RandomInt(0, 99) < HOUSE_ODD)
			name = HOUSE_VARIANT[name];
		local cxy = HouseCellXY(r.oi, r.oj);
		local pos = Vector(cxy[0], cxy[1], HOUSE_ZF[f] + HOUSE_LH * r.lv);
		HouseCopy(name, pos, r.k * 90, "house_f" + f + "_r" + id, f);
		if (r.name == "exit")
			HouseCopy("exit_trig", pos, r.k * 90, "house_f" + f + "_exit", f);
		if (name.find("_flick") != null)
		{
			local e = SpawnEntityFromTable("env_spark", { targetname = "house_f" + f + "_spark" + id,
				origin = HouseVec(HouseRoomMid(f, r) + Vector(0, 0, 200)), angles = "90 0 0", spawnflags = "320",
				MaxDelay = "2", Magnitude = "1", TrailLength = "1" });
			if (e != null)
				HOUSE_ENTS[f].append(e);
		}
	}
	foreach (q in breaks)
	{
		local s = B.doors[q];
		local cxy = HouseCellXY(s.i, s.j);
		HouseCopy("plug2", Vector(cxy[0], cxy[1], HOUSE_ZF[f] + HOUSE_LH * s.lv), s.side * 90, "house_f" + f + "_bdoor", f);
	}
	local plugs = 0;
	foreach (s in B.doors)
		if (s.st != 1 && s.st != 3)
		{
			local cxy = HouseCellXY(s.i, s.j);
			HouseCopy("plug", Vector(cxy[0], cxy[1], HOUSE_ZF[f] + HOUSE_LH * s.lv), s.side * 90, "house_f" + f + "_door", f);
			plugs++;
		}
	HOUSE_START[f] = HouseRoomMid(f, B.rooms[0]);
	HOUSE_EXIT[f] = (exitRoom >= 0) ? HouseRoomMid(f, B.rooms[exitRoom]) : null;
	// Silent Hill items: a lamp and/or a hammer in random rooms
	local cand = [];
	foreach (id, r in B.rooms)
		if (id != 0 && r.name != "stairs" && r.name != "exit")
			cand.append(id);
	HouseShuffle(cand);
	local kinds = HouseShuffle(["lamp", "hammer"]);
	local items = RandomInt(HOUSE_ITEMS[0], HOUSE_ITEMS[1]);
	for (local q = 0; q < items && q < cand.len(); q++)
	{
		local ds = [];
		foreach (s in B.doors)
			if (s.room == cand[q])
				ds.append(s);
		if (ds.len() == 0)
			continue;
		local s = ds[RandomInt(0, ds.len() - 1)];
		local c = HouseCellXY(s.i, s.j);
		local dd = HOUSE_DIR[s.side];
		HouseItem(kinds[q % 2], Vector(c[0] + dd[0] * HOUSE_ITEMW, c[1] + dd[1] * HOUSE_ITEMW,
			HOUSE_ZF[f] + HOUSE_LH * s.lv + 16 + HOUSE_ITEMZ), s.side * 90 + 180);   // facing into the room
	}
	printl("[house] layer " + f + ": " + count[0] + " ground + " + count[1] + " upstairs rooms, stairs " + stairs
		+ ", exit " + ((exitRoom >= 0) ? (B.rooms[exitRoom].lv == 0 ? "down" : "up") + " " + (dist[B.rooms[exitRoom].nb[0]] + 1) + " rooms away" : "NONE")
		+ ", " + plugs + " closed doors, " + breaks.len() + " doors to shoot open, " + items + " items, " + HOUSE_ENTS[f].len() + " entities, " + HOUSE_FAIL + " failed");
}

function HouseClear(f)
{
	foreach (e in HOUSE_ENTS[f])
		if (e != null && e.IsValid())
			EntFireByHandle(e, "Kill", "", 0.0, null, null);
	HOUSE_ENTS[f] = [];
	// items nobody took, plank walls and ground flares on that layer go too (a held item goes on with its human)
	local e = null;
	while ((e = Entities.FindByName(e, "house_it_*")) != null)
	{
		if (!e.IsValid() || e.GetMoveParent() != null || e.GetOwner() != null || HouseFloorOf(e.GetOrigin()) != f)
			continue;
		local c = e.GetClassname();
		if (c.find("weapon_") == 0)
			EntFireByHandle(e, "KillHierarchy", "", 0.0, null, null);
		else if (c == "func_physbox" || c == "func_breakable" || c == "env_sprite" || c == "light_dynamic")
			EntFireByHandle(e, "Kill", "", 0.0, null, null);
	}
}

// ---- Silent Hill items ----
// a copy of house_it_<kind>_tmpl (flare / lamp / hammer / wall) at pos, turned to yaw
function HouseItem(kind, pos, yaw)
{
	local m = Entities.FindByName(null, "house_it_" + kind + "_maker");
	if (m == null)
	{
		printl("[house] house_it_" + kind + "_maker is not in the map");
		return;
	}
	m.SpawnEntityAtLocation(pos, Vector(0, yaw, 0));
	// the E button of an item is a brush in front of the holder: not solid, so it doesn't block him or his bullets
	// (+use still finds a button that isn't solid)
	local b = null;
	while ((b = Entities.FindByClassname(b, "func_button")) != null)
		if (b.IsValid() && b.GetName().find("house_it_") == 0)
		{
			try { b.AddSolidFlags(4); }                 // FSOLID_NOT_SOLID
			catch (err) { try { b.SetSolid(0); } catch (err2) {} }
		}
}
// flare button (activator = the human): a burning flare on the ground for 20 s
function HouseFlareDrop()
{
	if (!HOUSE_SFT || activator == null || !activator.IsValid())
		return;
	local o = activator.GetOrigin() + Vector(0, 0, 6);
	local s = SpawnEntityFromTable("env_sprite", { targetname = "house_it_gflare", model = "sprites/animglow01.vmt",
		origin = HouseVec(o), rendermode = "9", rendercolor = "255 40 20", renderamt = "255", scale = "0.6",
		framerate = "10", spawnflags = "1", GlowProxySize = "2" });
	local l = SpawnEntityFromTable("light_dynamic", { targetname = "house_it_gflarel", origin = HouseVec(o + Vector(0, 0, 16)),
		_light = "255 60 30 255", brightness = "3", distance = "320", _inner_cone = "0", _cone = "0", spotlight_radius = "0",
		style = "1", spawnflags = "0" });
	foreach (e in [s, l])
		if (e != null)
			EntFireByHandle(e, "Kill", "", 20.0, null, null);
	HouseFlareBurn(o.x, o.y, o.z, 40);
}
// the flare on the ground sets zombies on fire: every 0.5 s (n times = 20 s), everyone closer than HOUSE_FLARE_R
HOUSE_FLARE_R    <- 160.0;
HOUSE_FLARE_BURN <- 4.0;                      // seconds a zombie goes on burning after he left it
function HouseFlareBurn(x, y, z, n)
{
	local o = Vector(x, y, z);
	local p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null)
	{
		if (p.GetTeam() != 2 || p.GetHealth() <= 0 || (p.GetOrigin() - o).Length() > HOUSE_FLARE_R)
			continue;
		EntFireByHandle(p, "IgniteLifetime", HOUSE_FLARE_BURN.tostring(), 0.0, null, null);
	}
	if (n > 1)
		HouseLater("HouseFlareBurn(" + x + "," + y + "," + z + "," + (n - 1) + ")", 0.5);
}
// hammer button (activator = the human): a plank wall (func_physbox, motion disabled, like Silent Hill's) in front of
// him, standing on the floor, facing him
function HouseWall()
{
	if (activator == null || !activator.IsValid() || activator.GetTeam() != 3 || activator.GetHealth() <= 0)
		return;
	local yaw = activator.GetAbsAngles().y;
	try { yaw = activator.EyeAngles().y; } catch (err) {}
	local r = yaw * 3.14159265 / 180.0;
	HouseItem("wall", activator.GetOrigin() + Vector(cos(r) * HOUSE_WALLD, sin(r) * HOUSE_WALLD, 0), yaw);
}

function HouseDebug()
{
	printl("[house] SpawnEntityFromTable: " + HOUSE_SFT + ", house round: " + HOUSE_ON + ", unlocked: " + ::SIMP_HOUSE);
	foreach (n in HOUSE_NAMES)
		printl("[house]   " + n + ": " + ((n in ::HOUSE_MODELS) ? ::HOUSE_MODELS[n] : "MISSING"));
	for (local f = 1; f <= HOUSE_FLOORS; f++)
		printl("[house]   layer " + f + ": made " + HOUSE_MADE[f] + ", " + HOUSE_ENTS[f].len() + " entities");
}

// the marker over the stairs (simpsonsxmas/house_exit_marker: $ignorez, seen through walls and fog)
function HouseMarker(f)
{
	local p = HOUSE_EXIT[f];
	if (p == null || !HOUSE_SFT)
		return;
	local e = SpawnEntityFromTable("env_sprite", { targetname = "house_f" + f + "_marker", origin = HouseVec(p + Vector(0, 0, 120)),
		model = "simpsonsxmas/house_exit_marker.vmt", rendermode = "1", rendercolor = "60 255 60", renderamt = "190",
		scale = "1.5", spawnflags = "1", framerate = "10", GlowProxySize = "2" });
	if (e != null)
		HOUSE_ENTS[f].append(e);
}

// the rest of the map isn't used in a house round: remove what takes edicts there
// (not near a player, so things that plugins put on players stay)
function HouseCleanMap()
{
	local pl = [];
	local p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null)
		if (p.IsValid())
			pl.append(p.GetOrigin());
	local n = 0;
	foreach (cls in HOUSE_KILL)
	{
		local e = null;
		while ((e = Entities.FindByClassname(e, cls)) != null)
		{
			local nm = e.GetName();
			if (nm.find("house_") == 0 || (nm in HOUSE_KEEP))
				continue;
			local o = e.GetOrigin();
			local near = false;
			foreach (v in pl)
				if ((o - v).Length() < 120.0)
					near = true;
			if (near)
				continue;
			EntFireByHandle(e, "Kill", "", 0.0, null, null);
			n++;
		}
	}
	printl("[house] removed " + n + " map entities");
}

// ---- players ----
function HouseFloorOf(o)
{
	local s = HOUSE_C * HOUSE_GN;
	if (o.x < HOUSE_X0 - 64 || o.x > HOUSE_X0 + s + 64 || o.y < HOUSE_Y0 - 64 || o.y > HOUSE_Y0 + s + 64)
		return 0;
	for (local f = 1; f <= HOUSE_FLOORS; f++)
		if (o.z > HOUSE_ZF[f] - 220 && o.z < HOUSE_ZF[f] + 520)
			return f;
	return 0;
}
function HouseIn(o, box)
{
	return o.x > box[0].x && o.x < box[1].x && o.y > box[0].y && o.y < box[1].y && o.z > box[0].z - 8 && o.z < box[1].z;
}
function HouseSend(p, f)
{
	local c = HOUSE_START[f];
	if (c == null)
		return;
	p.SetOrigin(Vector(c.x + RandomFloat(-140.0, 140.0), c.y + RandomFloat(-140.0, 140.0), c.z + 20.0));
	p.SetAbsVelocity(Vector(0, 0, 0));
}
function HouseSendBox(p, box, pad)
{
	p.SetOrigin(Vector(RandomFloat(box[0].x + pad, box[1].x - pad), RandomFloat(box[0].y + pad, box[1].y - pad), box[0].z + 4.0));
	p.SetAbsVelocity(Vector(0, 0, 0));
}

// humans to the humans' layer, zombies to the waiting room / the zombies' layer (also (re)spawns, late joiners and
// anybody who falls out of the house)
function HouseMove()
{
	local p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null)
	{
		if (!p.IsValid() || p.GetHealth() <= 0)
			continue;
		local team = p.GetTeam();
		local o = p.GetOrigin();
		if (team == 3)
		{
			if (HOUSE_HF == 0 || (HOUSE_OUT && HouseIn(o, HOUSE_WIN)))
				continue;
			local fl = HouseFloorOf(o);
			// the old layer is fine until the zombies go to the new one (they have to find the stairs)
			if (fl != HOUSE_HF && !(fl == HOUSE_HF - 1 && fl >= 1 && HOUSE_ZFL < HOUSE_HF))
				HouseSend(p, HOUSE_HF);
		}
		else if (team == 2)
		{
			if (HOUSE_ZFL == 0)
			{
				if (!HouseIn(o, HOUSE_CAGE))
					HouseSendBox(p, HOUSE_CAGE, 64.0);
			}
			else if (HouseFloorOf(o) < HOUSE_ZFL)          // 0 = not in the house (waiting room, spawn, fell out)
				HouseSend(p, HOUSE_ZFL);
		}
	}
}
// "LAYER n" at the top of the screen of everybody in the house (every second, it stays 1.5 s)
function HouseLayerText()
{
	local p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null)
	{
		if (!p.IsValid() || p.GetHealth() <= 0)
			continue;
		local f = HouseFloorOf(p.GetOrigin());
		if (f > 0 && HOUSE_TEXT[f] != null && HOUSE_TEXT[f].IsValid())
			EntFireByHandle(HOUSE_TEXT[f], "Display", "", 0.0, p, p);
	}
}
function HouseTick()
{
	if (!HOUSE_ON || HOUSE_WON)
		return;
	HouseMove();
	HOUSE_TICKS++;
	if (HOUSE_TICKS % 2 == 0)
		HouseLayerText();
	HouseLater("HouseTick()", 0.5);
}
function HouseFog()
{
	EntFire("santa_fog", "SetColor", HOUSE_FOG[0], 0.0);
	EntFire("santa_fog", "SetStartDist", HOUSE_FOG[1].tostring(), 0.0);
	EntFire("santa_fog", "SetEndDist", HOUSE_FOG[2].tostring(), 0.0);
	EntFire("santa_fog", "SetFarZ", "-1", 0.0);
	EntFire("santa_fog", "TurnOn", "", 0.0);
}

// ---- music ----
function HouseMusicNext(tok)
{
	if (tok != HOUSE_MTOK || !HOUSE_ON || HOUSE_MUSIC.len() == 0)
		return;
	local n = 0;
	if (HOUSE_MUSIC.len() > 1)
		do { n = RandomInt(0, HOUSE_MUSIC.len() - 1); } while (n == HOUSE_MUS);
	HOUSE_MUS = n;
	EntFire(HOUSE_MUSIC[n][0], "Volume", "10", 0.0);
	EntFire(HOUSE_MUSIC[n][0], "PlaySound", "", 0.0);
	HouseLater("HouseMusicNext(" + tok + ")", HOUSE_MUSIC[n][1] + 1.0);
}
function HouseMusicStart()
{
	HOUSE_MTOK++;
	HouseMusicNext(HOUSE_MTOK);
}

// ---- round ----
// events.nut: house_script RunScriptCode HouseStart() at the round start
function HouseStart()
{
	if (HOUSE_ON)
		return;
	HOUSE_ON = true;
	printl("[house] start");
	// no normal songs (the same as extreme mode does)
	EntFire("music_pause", "Trigger", "", 0.0);
	EntFire("music", "Kill", "", 0.0);
	EntFire("music_resume", "Kill", "", 0.0);
	HouseCleanMap();
	HouseLater("HouseMusicStart()", 1.0);
	HouseLater("HouseFog()", 0.2);                 // after santa_mode.nut turned santa_fog off
	if (HOUSE_SFT)
		for (local f = 1; f <= HOUSE_FLOORS; f++)
			HOUSE_TEXT[f] = SpawnEntityFromTable("game_text", { targetname = "house_text" + f, message = "LAYER " + f,
				x = "-1", y = "0.02", effect = "0", color = "210 200 170", color2 = "210 200 170", fadein = "0",
				fadeout = "0.4", holdtime = "1.5", fxtime = "0", channel = "4", spawnflags = "0" });
	HouseBuild(1);
	HouseBuild(2);
	if (HOUSE_START[1] != null)                     // the flare waits in the hall of layer 1
		HouseItem("flare", HOUSE_START[1] + Vector(0, 0, 16 + HOUSE_ITEMZ), RandomFloat(0.0, 360.0));
	HouseLater("HouseEnter()", 1.0);
}
function HouseEnter()
{
	if (!HOUSE_ON || HOUSE_HF != 0)
		return;
	HOUSE_HF = 1;
	HouseTick();
	HousePrint("***The zombies come in " + HOUSE_ZDELAY.tointeger() + " seconds!***");
	HouseLater("HouseZombies(1)", HOUSE_ZDELAY);
}
function HouseZombies(f)
{
	if (!HOUSE_ON || HOUSE_WON || f <= HOUSE_ZFL)
		return;
	HOUSE_ZFL = f;
	HousePrint(f == 1 ? "***The zombies are in the house!***" : "***The zombies teleported to layer " + f + "!***");
	HouseMove();
	if (f > 1)
		HouseLater("HouseClear(" + (f - 1) + ")", 1.5);
}

// the stairs trigger (bottom of the stairs): OnStartTouch -> house_script RunScriptCode HouseExitTouch()
function HouseExitTouch()
{
	if (!HOUSE_ON || HOUSE_WON || activator == null || !activator.IsValid() || activator.GetClassname() != "player" || activator.GetHealth() <= 0)
		return;
	local f = HouseFloorOf(activator.GetOrigin());
	local team = activator.GetTeam();
	if (f == 0)
		return;
	if (team == 2)
	{
		HouseSend(activator, HOUSE_ZFL > 0 ? HOUSE_ZFL : f);      // zombies can't take the stairs
		return;
	}
	if (team != 3)
		return;
	if (f == HOUSE_FLOORS)
	{
		if (!HOUSE_OUT)
		{
			HOUSE_OUT = true;
			HousePrint("***The humans found the way out!***");
			HouseMarker(f);
			HouseLater("HouseWin()", HOUSE_ESCAPE);
		}
		HouseSendBox(activator, HOUSE_WIN, 96.0);
		return;
	}
	if (f == HOUSE_HF)          // the first human down: marker on the stairs, the zombies follow HOUSE_ZDELAY later
	{
		HOUSE_HF = f + 1;
		HousePrint("***The humans found the exit of layer " + f + "!***");
		HouseMarker(f);
		if (f + 2 <= HOUSE_FLOORS)
			HouseBuild(f + 2);
		HouseLater("HouseZombies(" + (f + 1) + ")", HOUSE_ZDELAY);
	}
	HouseSend(activator, HOUSE_HF);
}

function HouseWin()
{
	if (!HOUSE_ON || HOUSE_WON)
		return;
	HOUSE_WON = true;
	::SIMP_HOUSE = false;                     // beaten: locked again (not a random event any more)
	EntFire("thanks_timer", "RunScriptCode", "MapSayWin()", 0.0);
	EntFire("mini_omg", "PlaySound", "", 0.0);
	local p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null)
		if (p.IsValid() && p.GetHealth() > 0 && (p.GetTeam() == 2 || (p.GetTeam() == 3 && !HouseIn(p.GetOrigin(), HOUSE_WIN))))
			EntFireByHandle(p, "SetHealth", "-69", 0.0, null, null);
}
