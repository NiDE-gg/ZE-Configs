// ze_crazykart_css3 - 1. one player, one kart   2. karts lying on their side are turned back up
//                      3. nobody looks through a camera that gets removed (game crash)
//                      4. no more random "CHEATED AND DIED"   5. higher kart jump
//                      6. admin room buttons work for every admin
//                      7. finale: the jump behind the lasers always reaches the last platform
//                      8. stages for the server's AdminRoom plugin (!stage)
// Runs behind kartcontroller.nut on every kart, and behind manager.nut on "manager" (see the stripper cfg).
//
// Bug: seats are given with a delay (start seat -> button 0.05 s -> game_ui -> GetOn), and the player is only named
// "driving_player" after that. A player who touched two start seats in that time, or whose name was changed afterwards,
// became the driver of TWO karts. Each kart pulls its driver back when he is more than 60 units away
// (RESETPARENT_DISTANCE), so both karts pulled him back and forth and he couldn't drive any of them.
// Two players taking one seat at the same moment left the first one frozen in the kart the same way.
// Fix 1: the seat is reserved at the first touch / E press, and a kart whose driver belongs to another kart lets him go.
//
// Bug 2: the map's check for a tipped kart (Tick) reads its angles as 0..360. An angle below 0 (tipped to the other
// side, nose up) never counted, so that kart stayed on its side. Fix 2: look at where the kart's roof points instead.

// ---- settings
::KART_JUMP_FORCE <- 4400;                       // right-click jump (the map's own value: 4000). A bit more is a lot higher
::KART_SKIP_KILL <- false;                       // true = kill for a skipped checkpoint again, like the map did
::KART_ADMIN_ROOM_OPEN <- true;                  // the admin room's buttons work for everybody who is in there (a map script
                                                 // can't see SourceMod admins). false = only the Steam IDs below
::KART_ADMINS <- [                               // may also use !finale and !lasers in chat (Heavy already can)
	// "STEAM_0:1:12345678",
];

if (!("KartSeatOf" in getroottable()))
{
	::KartGroupBack <- function(p, group)
	{
		try { p.SetCollisionGroup(group); }
		catch (err) { NetProps.SetPropInt(p, "m_CollisionGroup", group); }
	}

	::KART_SEAT_HOLD <- 0.50;                    // seconds a reserved seat waits for its player

	::KartSeatAlive <- function(p)
	{
		return p != null && p.IsValid() && p.GetClassname() == "player" && NetProps.GetPropInt(p, "m_lifeState") == 0;
	}

	// the kart this player drives or has just reserved, or null
	::KartSeatOf <- function(p)
	{
		p.ValidateScriptScope();
		local s = p.GetScriptScope();
		if (!("kseat" in s) || s.kseat == null || !s.kseat.IsValid())
			return null;
		local k = s.kseat.GetScriptScope();
		if (k == null || !("driver" in k))
			return null;
		if (k.driver == p || Time() - s.kseat_t < ::KART_SEAT_HOLD)
			return s.kseat;
		return null;
	}

	// the kart this player is parented to and drives (Luffaren's check), or null
	::KartSeatParent <- function(p)
	{
		local e = p.GetMoveParent();
		if (e == null || !e.IsValid() || e.GetName().find("i_kart_phys") != 0)
			return null;
		local k = e.GetScriptScope();
		return (k != null && ("driver" in k) && k.driver == p) ? e : null;
	}

	// reserve kart for p. false = p has another kart, or the seat is taken / reserved by another living player
	::KartSeatTake <- function(p, kart)
	{
		if (kart == null || !kart.IsValid())
			return true;
		local mine = ::KartSeatOf(p), sits = ::KartSeatParent(p);
		if ((mine != null && mine != kart) || (sits != null && sits != kart))
			return false;
		kart.ValidateScriptScope();
		local k = kart.GetScriptScope();
		if (("driver" in k) && k.driver != null && k.driver != p && ::KartSeatAlive(k.driver))
			return false;
		if (("seat_for" in k) && k.seat_for != p && ::KartSeatAlive(k.seat_for) && Time() - k.seat_t < ::KART_SEAT_HOLD)
			return false;
		k.seat_for <- p;
		k.seat_t <- Time();
		p.ValidateScriptScope();
		local s = p.GetScriptScope();
		s.kseat <- kart;
		s.kseat_t <- Time();
		return true;
	}
}

// ---- cameras
// A game client can crash when the camera entity it looks through is removed. The kart cameras were already switched off at
// round end, but the race intro camera ("start_camera") wasn't: it is parented to a mover that the round end cleanup
// removes, and what is parented goes with it. A round ended (!rr) during the intro therefore removed the camera under
// everybody. Also, whoever wasn't given his view back after the intro kept looking from 0 0 0, where it is parked.
if (!("KartViewBack" in getroottable()))
{
	::KartViewOf <- function(p)                  // the camera this player looks through, or null
	{
		local v = null;
		try { v = NetProps.GetPropEntity(p, "m_hViewEntity"); }
		catch (err) { return null; }
		return (v != null && v.IsValid() && v != p && v.GetClassname() == "point_viewcontrol") ? v : null;
	}

	::KartViewBack <- function(p, cam)           // give him his own view back (dead players too)
	{
		if (p == null || !p.IsValid() || cam == null || !cam.IsValid())
			return;
		local td = NetProps.GetPropInt(p, "m_takedamage"), ls = NetProps.GetPropInt(p, "m_lifeState");
		NetProps.SetPropInt(p, "m_lifeState", 0);
		NetProps.SetPropEntity(cam, "m_hPlayer", p);
		cam.AcceptInput("Disable", "", p, p);
		NetProps.SetPropInt(p, "m_lifeState", ls);
		NetProps.SetPropInt(p, "m_takedamage", td);
	}

	::KartViewGuardThink <- function()
	{
		local over = ("PortRoundOver" in getroottable()) && ::PortRoundOver;
		for (local p = null; (p = Entities.FindByClassname(p, "player")) != null;)
		{
			local cam = ::KartViewOf(p);
			if (cam == null)
				continue;
			// round over: off every camera. Else only off the intro camera once it is parked at 0 0 0
			if (over || (cam.GetName() == "start_camera" && cam.GetMoveParent() == null && cam.GetOrigin().Length() < 1.0))
				::KartViewBack(p, cam);
		}
		if (over)
			foreach (n in ["start_camera", "camera"])
				for (local c = null; (c = Entities.FindByName(c, n)) != null;)
					if (c.GetMoveParent() != null)
						c.AcceptInput("ClearParent", "", null, null);
		if (!over && ("KartCheckpointScan" in getroottable()))
		{
			try { ::KartCheckpointScan(); }
			catch (err) { printl("[kart_seat_fix] checkpoint scan: " + err); }
			try { ::KartStageScan(); }
			catch (err) { printl("[kart_seat_fix] stage: " + err); }
		}
		return 0.1;
	}

	::KartViewGuardMake <- function()
	{
		if (("KartViewGuard" in getroottable()) && ::KartViewGuard != null && ::KartViewGuard.IsValid())
			return;
		::KartViewGuard <- SpawnEntityFromTable("info_target", { targetname = "kart_view_guard", origin = Vector(0, 0, 0) });
		if (::KartViewGuard == null)
			return;
		::KartViewGuard.ValidateScriptScope();
		::KartViewGuard.GetScriptScope().KartViewThink <- function() { return ::KartViewGuardThink(); };
		AddThinkToEnt(::KartViewGuard, "KartViewThink");
	}

	::KartViewEvents <- {
		OnGameEvent_round_end = function(params) { ::PortRoundOver <- true; ::KartViewGuardMake(); ::KartViewGuardThink(); }
		OnGameEvent_round_start = function(params) { ::KartViewGuardMake(); }
	};
	try { __CollectGameEventCallbacks(::KartViewEvents); }
	catch (err) { printl("[kart_seat_fix] events not collected: " + err); }
}

// ---- manager.nut: the start seats
// Written again here instead of calling the map's version: when two players touch one seat in the same moment, the seat is
// already removed for the second one (caller = null) and manager.nut line 2959 stops with "the index 'GetRootMoveParent'
// does not exist". It was called up to six times; now the kart is looked up once, safely.
if (("EnterKartStart" in this) && !("SeatFix_KartOf" in this))
{
	local mgr = this;
	::KartViewGuardMake();

	::PortRoundEndCams <- function()             // (called by manager.nut at round_end) kart cameras: view back first,
	{                                            // the camera itself goes half a second later
		::PortRoundOver = true;
		for (local cam = null; (cam = Entities.FindByName(cam, "kart_chasecam")) != null;)
		{
			local sc = cam.GetScriptScope(), p = (sc != null && ("ply" in sc)) ? sc.ply : null;
			if (p != null && p.IsValid())
			{
				::KartViewBack(p, cam);
				NetProps.SetPropInt(p, "m_nRenderMode", 0);
			}
			if (sc != null && ("ply" in sc))
				sc.ply = null;
			EntFireByHandle(cam, "Kill", "", 0.50, null, null);
		}
		EntFire("kart_driverclone", "Kill", "", 0.00, null);
	}

	SeatFix_IsAdmin <- PortIsAdmin;
	SeatFix_AdminButton <- PortAdminButton;
	SeatFix_pressing <- false;

	PortIsAdmin <- function(h)
	{
		if (SeatFix_pressing && ::KART_ADMIN_ROOM_OPEN && h != null && h.IsValid() && h.GetClassname() == "player")
			return true;
		if (SeatFix_IsAdmin(h))
			return true;
		local id = "";
		try { id = ::HeavyPlayerSteamID(h); }
		catch (err) { return false; }
		if (id == null || id.len() < 9)
			return false;
		foreach (a in ::KART_ADMINS)             // STEAM_0:... and STEAM_1:... are the same player
			if (a.len() > 8 && a.slice(8) == id.slice(8))
				return true;
		return false;
	}

	PortAdminButton <- function(n)
	{
		SeatFix_pressing = true;
		try { SeatFix_AdminButton(n); }
		catch (err) { printl("[kart_seat_fix] admin button: " + err); }
		SeatFix_pressing = false;
	}

	// Server AdminRoom plugin: !stage -> logic_relay (added by the stripper cfg) -> KartSetStage(n)
	// 1-11 = track, 12 finale, 13 finale from the boss, 14 lasers on, 15 lasers off, 0 = cancel (normal vote)
	SeatFix_stages <- ["", "Basic ass raceway", "Baby park waaah", "Winter wonderland", "Evil magma castle", "Circle of death",
		"Rodeo of stars", "Funky funway", "Rad dad rainbow", "Mute city", "Big blue", "Fire field"];
	if (!("KART_NEXT_STAGE" in getroottable()))
		::KART_NEXT_STAGE <- 0;

	KartSetStage <- function(n)
	{
		if (n == 14 || n == 15)
		{
			PortSetLasers(n == 14, "An admin");
			return;
		}
		::KART_NEXT_STAGE = (n >= 1 && n <= 11) ? n : 0;
		::PORT_FORCE_FINALE = (n == 12 || n == 13);
		if (n == 12 || n == 13)
			ResetFinale(n == 13);
		local what = "stage cancelled, normal vote";
		if (n == 12)
			what = "the next round is the FINALE";
		else if (n == 13)
			what = "the next round is the FINALE, from the boss";
		else if (::KART_NEXT_STAGE > 0)
			what = SeatFix_stages[n] + ((!votedone && !finaleactive && !iswarmup) ? " is picked for this round" : " is picked for the next round");
		ClientPrint(null, 3, "\x07FF4040[Admin]\x07FFFFFF " + what);
	}

	::KartStageScan <- function() { mgr.SeatFix_StageScan(); };
	SeatFix_StageScan <- function()              // as soon as the vote could end: end it with the admin's stage
	{
		if (::KART_NEXT_STAGE < 1 || votedone || !kartsspawned || finaleactive || iswarmup || !inspawnhub)
			return;
		local n = ::KART_NEXT_STAGE;
		::KART_NEXT_STAGE = 0;
		VoteDone(n, true);
	}

	// Checkpoints: the map kills who touches checkpoint 5 without 4 ("CHEATED AND DIED"). The player himself has to touch
	// the trigger, and a parented CS:S player can miss a thin one (lag, high speed) - then the next one killed him.
	// Now the way of his KART is checked against the next checkpoint ten times a second, a single missed checkpoint is
	// forgiven, and who skips more isn't killed: that lap just doesn't count.
	SeatFix_Checkpoint <- EnteredCheckpoint;
	SeatFix_skipped <- {};
	SeatFix_last <- {};
	SeatFix_boxes <- null;

	EnteredCheckpoint <- function()
	{
		local p = activator, c = ::KartSeatAlive(p) ? GetPlayerClassByHandle(p) : null;
		if (c != null && !::KART_SKIP_KILL && c.lastround_place == 0)
		{
			local n = PortNameInt(caller.GetName(), "checkpoint_"), skipped = (p.entindex() in SeatFix_skipped);
			if (n > c.checkpoint + 2)
			{
				if (!skipped)
					ClientPrint(p, 3, "\x07FFA040You skipped a checkpoint - this lap doesn't count unless you go back");
				SeatFix_skipped[p.entindex()] <- true;
				return;
			}
			if (n == 0 && skipped)               // over the line after a skip: a new lap, not counted
			{
				delete SeatFix_skipped[p.entindex()];
				c.checkpoint = 0;
				return;
			}
			if (n == c.checkpoint + 2)
				c.checkpoint = n - 1;            // only one missed
			if (n > 0 && n == c.checkpoint + 1 && skipped)
				delete SeatFix_skipped[p.entindex()];
		}
		SeatFix_Checkpoint();
	}

	SeatFix_Crosses <- function(a, b, lo, hi)    // does the line a - b go through the box?
	{
		local t0 = 0.0, t1 = 1.0;
		foreach (k in ["x", "y", "z"])
		{
			local d = b[k] - a[k];
			if (fabs(d) < 0.001)
			{
				if (a[k] < lo[k] || a[k] > hi[k])
					return false;
				continue;
			}
			local u = (lo[k] - a[k]) / d, v = (hi[k] - a[k]) / d;
			if (u > v) { local w = u; u = v; v = w; }
			if (u > t0) t0 = u;
			if (v < t1) t1 = v;
			if (t0 > t1)
				return false;
		}
		return true;
	}

	::KartCheckpointScan <- function() { mgr.SeatFix_Scan(); };
	SeatFix_Scan <- function()
	{
		if (!racestart || finaleactive)
			return;
		if (SeatFix_boxes == null || (SeatFix_boxes.len() > 0 && !SeatFix_boxes[0].e.IsValid()))
		{
			SeatFix_boxes = [];
			for (local e = null; (e = Entities.FindByName(e, "checkpoint_*")) != null;)
			{
				local o = e.GetOrigin(), g = Vector(16, 16, 16);
				SeatFix_boxes.append({ e = e, n = PortNameInt(e.GetName(), "checkpoint_"),
					lo = o + e.GetBoundingMins() - g, hi = o + e.GetBoundingMaxs() + g });
			}
		}
		foreach (c in PLAYERS)
		{
			if (c.handle == null || !c.handle.IsValid() || c.kart == null || !c.kart.IsValid() || c.kart.GetScriptScope().driver != c.handle)
				continue;
			local b = c.kart.GetOrigin(), k = c.handle.entindex(), a = (k in SeatFix_last) ? SeatFix_last[k] : b;
			SeatFix_last[k] <- b;
			local way = (b - a).Length();
			if (way < 1.0 || way > 700.0)        // standing / was teleported
				continue;
			foreach (q in SeatFix_boxes)
				if ((q.n == c.checkpoint + 1 || (q.n == 0 && c.checkpoint > 1)) && SeatFix_Crosses(a, b, q.lo, q.hi))
				{
					activator <- c.handle;       // (in the manager's own scope, only for this call)
					caller <- q.e;
					try { EnteredCheckpoint(); }
					catch (err) { printl("[kart_seat_fix] checkpoint: " + err); }
					delete this.activator;
					delete this.caller;
					break;
				}
		}
	}

	SeatFix_KartOf <- function(e)                // the kart an entity is parented to
	{
		for (local n = 0; n < 8 && e != null && e.IsValid(); n++)
		{
			local up = e.GetMoveParent();
			if (up == null || !up.IsValid())
				return n > 0 ? e : null;
			e = up;
		}
		return null;
	}

	EnterKartStart <- function()
	{
		local p = activator, seat = caller;
		if (!::KartSeatAlive(p) || seat == null || !seat.IsValid())
			return;
		local mp = p.GetMoveParent();
		if (p.GetName() == "driving_player" || (mp != null && mp.IsValid() && mp.GetName().find("i_kart_phys") == 0))
			return;
		local kart = SeatFix_KartOf(seat);
		if (kart == null)
			return;
		local c = GetPlayerClassByHandle(p);
		if (c == null)
		{
			EntFire("text_errorplayerkart", "Display", "", 0.00, p);
			EntFireByHandle(p, "AddOutput", "basevelocity 0 0 400", 0.00, p, p);
			EntFireByHandle(self, "RunScriptCode", " RetryRegister(false); ", 0.00, p, p);
			return;
		}
		if (!::KartSeatTake(p, kart))
			return;
		EntFireByHandle(seat, "FireUser4", "", 0.00, p, p);
		if (RandomInt(0, 1) == 0)
			EntFireByHandle(kart, "CallScriptFunction", "SetOtherSound", 0.20, null, null);
		if (c.handle == null || !c.handle.IsValid())
			return;
		local h = c.handle;
		if (c.userid != null && c.userid == MASTER)
		{
			EntFireByHandle(kart, "SetHealth", "300000", 0.00, h, h);
			c.kartcolor = MASTERCOLOR;
			if (MASTERZERO)
				EntFireByHandle(kart, "CallScriptFunction", "SetZeroFake", 0.20, h, h);
		}
		local colored = (c.userid != null && c.userid == MASTER) || IsVip(h)
			|| (c.scoreplacement != -1 && c.scoreplacement <= KARTCOLOR_PLACEMENT_REQUIREMENT);
		if (colored && c.kartcolor != null)
			EntFireByHandle(kart, "RunScriptCode", "SetKartColor(" + c.kartcolor.x + "," + c.kartcolor.y + "," + c.kartcolor.z + ");", 0.00, h, h);
	}
}

// ---- kartcontroller.nut
if (("RequestSeat" in this) && !("SeatFix_RequestSeat" in this))
{
	JUMPAMOUNT_FORCE = ::KART_JUMP_FORCE;
	SeatFix_RequestSeat <- RequestSeat;
	SeatFix_Tick <- Tick;
	SeatFix_GetOn <- GetOn;
	seatfix_parent_t <- 0.0;

	GetOn <- function()                          // last check, right before he becomes the driver
	{
		local p = activator;
		if (!::KartSeatAlive(p))
			return;
		if (!::KartSeatTake(p, self))
		{
			if (Eui != null && Eui.IsValid())
				EntFireByHandle(Eui, "Deactivate", "", 0.00, p, p);
			return;
		}
		SeatFix_GetOn();
	}

	ParentPlayer <- function(handle)             // the map's, but parented at once (AcceptInput) instead of 0.01 s later
	{
		PortSetMoveType(handle, 0);
		try { handle.SetVelocity(Vector(0, 0, 0)); }
		catch (err) {}
		local pos = self.GetOrigin();
		pos.z -= 35 + (("KART_DRIVER_LOWER" in getroottable()) ? ::KART_DRIVER_LOWER : 0);
		EntFire("speedmod", "ModifySpeed", "0.00", 0.00, handle);
		EntFireByHandle(handle, "AddOutput", "movetype 0", 0.00, null, null);
		handle.AcceptInput("ClearParent", "", null, null);
		handle.SetOrigin(pos);
		handle.AcceptInput("SetParent", "!activator", self, self);
		seatfix_parent_t = Time();
	}

	RequestSeat <- function()                    // E on the kart / the start seat
	{
		if (::KartSeatAlive(activator) && activator != driver && !::KartSeatTake(activator, self))
			return;
		// E on an empty kart that lies on its side or roof: turn it up first, then he gets in
		if (::KartSeatAlive(activator) && driver == null && !hp_dead && self.GetUpVector().z < cos(RESET_ANGLE * PI / 180.0))
			SeatFixFlip();
		SeatFix_RequestSeat();
	}

	Tick <- function()
	{
		if (self != null && self.IsValid() && ::KartSeatAlive(driver))
		{
			local k = ::KartSeatOf(driver);
			if (k != null && k != self)
				SeatFixLetGo(k);                 // he sits in another kart
			else if (k == null)
			{
				local s = driver.GetScriptScope();
				s.kseat <- self;
				s.kseat_t <- Time();
			}
			// not parented to this kart any more (a late ClearParent from getting out of another one): again
			if (::KartSeatAlive(driver) && driver.GetMoveParent() != self && Time() - seatfix_parent_t > 0.25)
				ParentPlayer(driver);
		}
		SeatFixGap();
		SeatFix_Tick();
		if (self != null && self.IsValid())
			SeatFixUpright();
	}

	// Finale, end of the laser road: the map throws the driver out of his kart 0.2 s after the booster ends, with half of
	// the kart's speed. A kart that isn't fast enough there (or a driver who can't get out: star, something above him) fell
	// into the gap. A jump on the booster also counted as "booster left" and threw him out too early.
	// Now everybody who leaves the end of the road is thrown exactly onto the platform, however fast he was.
	JumpOffMaybe <- function() { SeatFixGap(); }

	SeatFixGap <- function()
	{
		if (!finaleactive || hp_dead || self == null || !self.IsValid() || !::KartSeatAlive(driver))
			return;
		local o = self.GetOrigin();              // road: x > -12032, floor -9472. Platform: x -13824 .. -15360
		if (o.y < 300 || o.y > 2400 || o.z < -10200 || o.z > -7300 || o.x < -13750)
			return;
		if (o.x > -12060 && (o.x > -11700 || o.z > -9530))
			return;                              // still on the road
		local p = driver, g = 800.0, t = 1.2;
		try { g = Convars.GetFloat("sv_gravity"); }
		catch (err) {}
		gottenoff = false;
		GetOff(true);
		if (driver != null)
			return;
		local a = Vector(o.x, o.y, (o.z + 72 > -9400) ? o.z + 72 : -9400);
		local b = Vector(RandomInt(-14750, -14350), RandomInt(1150, 1540), -9470);
		rel_pos = a;                             // GetOffPost (0.02 s later) puts him there with this speed
		rel_vel = Vector((b.x - a.x) / t, (b.y - a.y) / t, (b.z - a.z) / t + g * t / 2.0);
		// in the air he passes through karts and players
		local group = NetProps.GetPropInt(p, "m_CollisionGroup");
		PortSetGroup(p, 2);
		if (group != 2)
			EntFireByHandle(p, "RunScriptCode", "::KartGroupBack(self," + group + ");", t + 0.60, null, null);
	}

	seatfix_tipped <- 0.0;                       // seconds this kart has been tipped over and (almost) standing
	seatfix_tries <- 0;
	seatfix_roof <- 0.0;                         // seconds on its roof while sliding / tipped in a loop zone

	SeatFixUpright <- function()
	{
		// tipped = roof more than RESET_ANGLE degrees off straight up. Not in loops, not while it spins from a hit, not
		// wrecks, not while it still moves (over 200 units/s = driving on a steep road)
		local up = self.GetUpVector().z;
		if (hp_dead || spinout || startwake || up >= cos(RESET_ANGLE * PI / 180.0))
		{
			seatfix_tipped = 0.0;
			seatfix_tries = 0;
			seatfix_roof = 0.0;
			return;
		}
		// Not waited for before: a kart lying still inside a loop zone (rainbow road), and one that slides on its roof
		// because the driver keeps W pressed. Both stayed upside down for good
		if (loopzone ? speed < 1.0 : up < -0.3)
		{
			seatfix_roof += TICKRATE;
			if (seatfix_roof >= 1.50)
			{
				SeatFixFlip();
				return;
			}
		}
		else
			seatfix_roof = 0.0;
		if (loopzone || speed > 10.0)
		{
			seatfix_tipped = 0.0;
			seatfix_tries = 0;
			return;
		}
		seatfix_tipped += TICKRATE;
		if (seatfix_tipped < 0.40 || resetangle > 0.00)
			return;                              // just landed / the map is turning it up right now
		if (seatfix_tries < 1)
		{
			seatfix_tries++;
			ResetAngle();                        // the map's own way: a small hop and phys_keepupright for 2 s
			return;
		}
		// that didn't do it: put it on its wheels where it is
		SeatFixFlip();
	}

	SeatFixFlip <- function()
	{
		seatfix_tipped = 0.0;
		seatfix_tries = 0;
		seatfix_roof = 0.0;
		resetangle = 1.00;
		local o = self.GetOrigin(), up = 40.0 * TraceLine(o, o + Vector(0, 0, 40), self);
		PortKartTeleport(o + Vector(0, 0, up), self.GetAngles().y);
	}

	KartChaseKill <- function()                  // the same: never in the moment he gets his view back
	{
		KartChaseOff();
		if (kart_chasecam != null && kart_chasecam.IsValid())
			EntFireByHandle(kart_chasecam, "Kill", "", 0.50, null, null);
		kart_chasecam = null;
	}

	local chase_think = KartChaseThink;          // runs on the camera (its scope: kart, ply)
	KartChaseThink <- function()
	{
		if (kart != null && kart.IsValid())
			return chase_think.call(this);
		::KartViewBack(ply, self);
		ply = null;
		EntFireByHandle(self, "Kill", "", 0.50, null, null);
		return 5.0;
	}

	SeatFixLetGo <- function(other)              // forget the driver without moving him
	{
		local p = driver;
		KartChaseKill();
		DriverCopyKill();
		driver = null;
		gottenoff = true;
		itemtick = 0.00;
		active_item = -1;
		Cw = false; Cs = false; Ca = false; Cd = false;
		if (PortPartsOK())
		{
			TickDriveControl(true);
			TickDriveControl(false);
		}
		if (Eui != null && Eui.IsValid())
			EntFireByHandle(Eui, "Deactivate", "", 0.00, p, p);
		EntFireByHandle(other, "RunScriptCode", "if(driver!=null&&driver.IsValid())ParentPlayer(driver);", 0.05, p, p);
		EntFireByHandle(other, "CallScriptFunction", "RetryRegister", 0.10, p, p);
		printl("[kart_seat_fix] a player was driving two karts - fixed");
	}
}
