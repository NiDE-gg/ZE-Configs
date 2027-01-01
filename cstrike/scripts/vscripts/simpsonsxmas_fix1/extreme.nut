// Extreme mode for ze_simpsons_extreme_xmas.
// Beating normal mode (trigger_win or the true ending) makes every round after it extreme,
// until an admin sets normal again (or the map changes).
// Extreme rounds:
//   - red snow sky (extreme_redsky, the 6 red sky faces in the 3D skybox cube under the map)
//   - a random extreme playlist instead of the normal songs: Illuminate, Take My Hand, Still Waiting, The Fountain
//     (quiet while the mini song plays, stops at the boss)
//   - the stage doors (EX_DOORS) blow up instead of opening (the elevator doesn't go down), everything that breaks explodes
//   - the extreme fires (extreme_fire_*) burn, and random explosions go off near players every few seconds
//   - extreme_creates_explode (the crates outside) blows up EXC_DELAY seconds into the round
//   - thunder: lightning bolts flash in the sky with distant thunder now and then (like ze_collective),
//     until the humans are teleported up to the Family Guy part (s1_ufo_toship / s1_masstp -> ExThunderStop)
//   - a giant lava meteor (the Mako Reactor one, with flowing lava) comes down over the map in the sky for EXMET_TIME
//     seconds while it spins, until it covers the sky, then it hits (flash, shake, explosions).
//     A countdown shows on top. If the humans haven't left Springfield by then (UFO / mass teleport), everybody is
//     slain. If they made it out, the meteor only wipes out Springfield (whoever is still down there dies).
//   - the boss: the samurai Homer comes down on the normal one (his song pred_louf starts, once), 2x damage, one attack
//     at a time: holy hand grenade, laser rain; when he breaks, stage 2: he falls, gets up with red eyes and chases the
//     humans (touching him = dead), falling debris + spin, swamp thing 3/3 plays; when that dies medusa plays and he
//     flies up out of the arena, then the stairs / zombie cage / finale go on
//   - the last boss (the laser boss) is the evil samurai Homer too, and besides its high / low lasers it sends \ and / ones
//   - the end: trigger_win is off, extreme_rtv_trigger (same place) starts the RTV ending from ze_simpsons_escape_extreme:
//     humans go onto the box in the black room, zombies into the cage, lasers / donuts / flashes for 2 minutes,
//     whoever is still on the box when rtv_windetect turns on wins (the zombies get nuked)
// A santa round or a house event round is never extreme (the next normal round is extreme again).
// Loaded by extreme_timer (logic_timer, disabled, it only holds the script) at every round start.
// Admin / console (sm_forceinput, or ent_fire with sv_cheats 1):
//   extreme_next Trigger  = extreme from the next round on
//   normal_next Trigger   = normal from the next round on
//   extreme_force Trigger = extreme right now (and from now on)
// func_brush is NOT reset by CS:S between rounds, so normal rounds hide the red sky again.

if (!("SIMP_EXTREME" in getroottable()))
	::SIMP_EXTREME <- false;

EXTREME_ON  <- ::SIMP_EXTREME;
EXB         <- [];       // where each hooked door / breakable explodes
EX_DOORS    <- ["door1", "hissdorr1", "hiss1", "Allahdoor1"];   // explode instead of opening (hiss1 = the elevator)
EXD         <- [];       // [name, where] of each of them
EXT_ON      <- true;     // thunder still going
EXB_SKIP    <- ["secret_", "truth_", "mini_tv", "pizza", "zm_cage", "santa", "extreme", "exboom"];
EXR_MIN     <- 4.0;      // random explosions: seconds between two
EXR_MAX     <- 9.0;
EXR_RANGE   <- 700.0;    // how far from the player they can be
EXR_HUGE    <- 0.35;     // chance of the huge one
EXC_DELAY   <- 15.0;     // seconds into an extreme round when extreme_creates_explode blows up
EXM         <- [["extreme_music", 219.0], ["extreme_music2", 232.0], ["extreme_music3", 159.5], ["extreme_music4", 301.5]];   // ambient_generic, seconds
SKYCAM      <- Vector(0, 64, -9340);   // sky_camera (1 sky unit = 16 world units) - change this too if the sky camera moves
EXT_MIN     <- 0.10;     // thunder: seconds between two lightning bolts
EXT_MAX     <- 2.00;
EXMET_TIME  <- 300.0;    // seconds from the start of an extreme round until the meteor hits
// The meteor sits straight over the map, as big as it can be: its top has to stay below the map (z under -1600 in the
// world) and its bottom over the highest player (sky view +450). It comes closer by growing (SetModelScale) from
// EXMET_SCALE0 to full size (radius 3594) during EXMET_TIME. If the game ignores SetModelScale it's just full size.
EXMET_FROM  <- Vector(0, 0, 4073);         // its middle, from the sky camera
EXMET_TO    <- Vector(0, 0, 4073);
EXMET_SCALE0 <- 0.87;    // how big it starts (1.0 = full size, it covers the sky to near the horizon)
EXMET_ESCAPED <- false;  // the humans left Springfield (s1_ufo_toship / s1_masstp -> ExThunderStop)
EXMET_SHOWN <- -1;       // last countdown second shown
EXMET_R     <- 3594.0;   // meteor radius at full size (sky units)
EXMET_SPIN  <- 0.6;      // degrees per 0.1 s it turns around (only around the up axis: tilting it makes its box
EXMET_YAW   <- 0.0;      // reach into the map, and then it's drawn a second time under the map)
EXMET_T0    <- 0.0;
EXM_CUR     <- -1;       // the song that plays now
EXM_TOKEN   <- 0;        // a newer start / stop makes older "next song" timers do nothing
RTV_ON      <- false;    // the RTV ending runs
RTV_WON     <- false;
EXHOLE_TOK  <- 0;        // boss attacks (laser rain + holy hand grenade), a newer token stops the older ones
// boss laser rain: EXRAIN_N lasers at random angles appear one by one over the arena, then all of them drop together
EXRAIN_N    <- 18;
EXRAIN_GAP  <- 0.3;      // seconds between 2 new lasers
EXRAIN_C    <- Vector(3072, 8960, 3504);   // middle of the arena; z = where the bright bottom edge of a laser waits
EXRAIN_R    <- 650.0;    // the middle of a laser is anywhere on the arena floor up to this far from the middle
EXRAIN_WALL <- 740.0;    // and both of its ends stay this close (the arena walls are 768 away, the ceiling is at 3840)
EXRAIN_DOWN <- 164.0;    // how far they drop (to the floor, 3328 + 12)
EXRAIN_FLOOR <- 3328.0;
EXRAIN_BEAMS <- [];
// boss holy hand grenade: thrown at a random human in the arena, kills only humans close to it
EXHOLY_R    <- 300.0;    // kill range
EXHOLY_FUSE <- 3.0;      // seconds after the throw
EXHOLY_N    <- 0;
EXHOLY_LIVE <- null;     // the grenade in the arena now (never 2 at once)
EXATK_LIST  <- ["holy", "rain"];   // boss attacks in this order, again and again (a holy grenade ~ every 30 s)
EXATK_N     <- 0;        // the next one in EXATK_LIST
EXATK_GAP   <- [6.0, 9.0];   // seconds between the end of one boss attack and the start of the next
// last boss (the laser boss): besides its high / low lasers, slanted ones (\ and /): its laser (ex2_laser_move_H, stored
// as exside_beam / exside_hurt) turned EXDIAG_ROLL degrees, from where its lasers come (laserseq_spawn_high / _low)
EXDIAG_POS  <- Vector(1248, 5776, 4652);   // the middle of the slanted laser (the floor is at 4608)
EXDIAG_ROLL <- 15.0;     // degrees: one side goes into the floor (jump / walk), the other over the head (crouch / walk)
EXSIDE_N    <- 0;
EXB_SAMURAI <- "models/simpsonsxmas/evilhomer_samurai.mdl";   // the evil (demonic) Homer: extreme first boss and last boss
// ---- boss stage 2: when he breaks he falls, gets up with red eyes and chases the humans: touching him is death (blade
// sound). His attacks: falling debris and a spin. Swamp thing (3/3) plays. His health is exb2_hp (1 per hit, bosshud).
// The arena stairs, the zombie cage and finale_init wait (renamed when he lands) until he dies (ExStage2Die).
EXB2_HOLD    <- ["finale_init", "s1_boss_stairs", "s1_zmcage_break"];
EXB2_HP_BASE <- 400;     // his health: this + EXB2_HP_PER for every human in the arena
EXB2_HP_PER  <- 120;
EXB2_SPEED   <- 210.0;   // units a second (a human runs 220-250)
EXB2_R       <- 680.0;   // he stays this close to the middle of the arena (the walls are 768 away)
EXB2_GAP     <- [3.5, 5.0];    // seconds between his attacks
EXB2_ROCKS   <- 12;      // falling debris: rocks in one attack (half of them where humans are)
EXB2_EYE     <- 5.0;     // his red eyes: this far left / right of the "eyes" attachment
EXB2_TOK     <- 0;
EXB2_ON      <- false;
EXB2_MOVE    <- false;   // false while he lies / slams
EXB2_MUL     <- 1.0;     // speed factor (slower while he spins)
EXB2_TARGET  <- null;
EXB2_RETARGET <- 0.0;
EXB2_ATK     <- 0;
EXB2_N       <- 0;       // rocks made (names)
EXB2_FALL    <- 500.0;   // rocks fall this fast (448 units from the roof: ~0.9 s, you see them coming)
EXARENA     <- [Vector(1928, 7389, 2904), Vector(4224, 10493, 4400)];
// the stored laser brushes (exlaser_beam / exlaser_hurt, in the sky box): only their models are used, the copies are
// made with SpawnEntityFromTable. The holy grenade precache entities aren't needed after the map loaded.
if (!("EXLASER_MODEL" in getroottable()))
	::EXLASER_MODEL <- {};
foreach (n in ["exlaser_beam", "exlaser_hurt", "exholy_pre", "exholy_pre_fx1", "exside_beam", "exside_hurt",
              "exb2_hit", "exb2_kill", "exb2_spin", "exb2_rock", "exb2_rockhurt", "exb2_pre_eye"])
{
	local o = Entities.FindByName(null, n);
	if (o == null)
		continue;
	::EXLASER_MODEL[n] <- o.GetModelName();
	EntFireByHandle(o, "Kill", "", 0.0, null, null);
}

// santa rounds and house event rounds (events.nut) are never extreme (the next normal round is extreme again)
function ExtremeSantaRound()
{
	return (("SANTA_ROUND" in getroottable()) && ::SANTA_ROUND) || (("HOUSE_ROUND" in getroottable()) && ::HOUSE_ROUND);
}

function ExtremeStart()
{
	if (ExtremeSantaRound())
	{
		EXTREME_ON = false;                                 // santa round: no extreme at all
		ExtremeReset();
		return;
	}
	EntFire("thanks_timer", "RunScriptCode", "MapSay(37)", 1.0);
	EntFire("extreme_redsky", "Enable", "", 0.0);
	EntFire("music_pause", "Trigger", "", 0.0);             // a song that already plays (forced mid-round)
	EntFire("music", "Kill", "", 0.0);
	EntFire("music_resume", "Kill", "", 0.0);
	EntFireByHandle(EXTREME_TIMER, "RunScriptCode", "ExMusicStart()", 0.5, null, null);
	EntFire("mini_song_start", "AddOutput", "OnTrigger extreme_timer:RunScriptCode:ExMusicMute():0:-1", 0.0);
	EntFire("mini_song_timer", "AddOutput", "OnTrigger extreme_timer:RunScriptCode:ExMusicUnmute():94:-1", 0.0);
	EntFire("extreme_fire_*", "Start", "", 0.0);           // ground fires and the sky fire
	ExtremeHook();
	EntFireByHandle(EXTREME_TIMER, "RunScriptCode", "ExRandomTick()", RandomFloat(EXR_MIN, EXR_MAX) + 10.0, null, null);
	EntFireByHandle(EXTREME_TIMER, "RunScriptCode", "ExCratesBoom()", EXC_DELAY, null, null);
	EntFireByHandle(EXTREME_TIMER, "RunScriptCode", "ExMeteorStart()", 2.0, null, null);
	EntFireByHandle(EXTREME_TIMER, "RunScriptCode", "ExThunderTick()", 3.0, null, null);
	EntFire("extreme_lightning_trigger", "Enable", "", 5.0);   // yellow lightning strikes on humans in Springfield (every 7 s, like ridorana)
	ExHomerStart();                                              // samurai Homers: lasers, boss, donuts, car
	EntFire("trigger_win", "Disable", "", 0.0);                  // the end is the RTV ending in extreme rounds
	EntFire("extreme_rtv_trigger", "Enable", "", 0.0);
}

// extreme playlist: a random song, then another one (never the same twice in a row) when it ends
function ExMusicNext(tok)
{
	if (tok != EXM_TOKEN || !EXTREME_ON)
		return;
	local n = 0;
	if (EXM.len() > 1)
		do { n = RandomInt(0, EXM.len() - 1); } while (n == EXM_CUR);
	EXM_CUR = n;
	EntFire(EXM[n][0], "Volume", "10", 0.0);
	EntFire(EXM[n][0], "PlaySound", "", 0.0);
	EntFireByHandle(EXTREME_TIMER, "RunScriptCode", "ExMusicNext(" + tok + ")", EXM[n][1] + 1.0, null, null);
}
function ExMusicStart()
{
	EXM_TOKEN++;
	ExMusicNext(EXM_TOKEN);
}
// boss_init and santa: all extreme songs stop
function ExMusicStop()
{
	EXM_TOKEN++;
	EXM_CUR = -1;
	foreach (m in EXM)
	{
		EntFire(m[0], "Volume", "0", 0.0);
		EntFire(m[0], "StopSound", "", 0.01);
	}
}
function ExMusicMute()   { if (EXM_CUR >= 0) EntFire(EXM[EXM_CUR][0], "Volume", "0", 0.0); }
function ExMusicUnmute() { if (EXM_CUR >= 0) EntFire(EXM[EXM_CUR][0], "Volume", "10", 0.0); }

function ExtremeReset()
{
	EntFire("extreme_redsky", "Disable", "", 0.0);
	EntFire("extreme_fire_*", "Stop", "", 0.0);
}

function ExtremeSkip(e)
{
	local n = e.GetName();
	foreach (s in EXB_SKIP)
		if (n.find(s) == 0)
			return true;
	local p = e.GetOrigin();
	if (p.x > 9800 && p.y > -1200 && p.y < 3600 && p.z < 1000)    // template storage (3D sky room, truth boxes)
		return true;
	return false;
}

// the stage doors: "OnOpen -> ExDoorBoom(n)" (the door is gone before it moves),
// every breakable / physbox: "OnBreak -> ExBoom(n)"
// (brush entity origins are the middle of the brush; GetCenter isn't used, CS:S may not have it)
function ExtremeHook()
{
	foreach (n in EX_DOORS)
	{
		local d = Entities.FindByName(null, n);
		if (d == null)
			continue;
		EXD.push([n, d.GetOrigin()]);
		EntFireByHandle(d, "AddOutput", "OnOpen extreme_timer:RunScriptCode:ExDoorBoom(" + (EXD.len() - 1) + "):0:1", 0.0, null, null);
	}
	foreach (c in ["func_breakable", "func_physbox", "func_physbox_multiplayer"])
	{
		local e = null;
		while ((e = Entities.FindByClassname(e, c)) != null)
		{
			if (ExtremeSkip(e))
				continue;
			local o = e.GetOrigin();
			if (o.x == 0 && o.y == 0 && o.z == 0)
				continue;
			EXB.push(o);
			EntFireByHandle(e, "AddOutput", "OnBreak extreme_timer:RunScriptCode:ExBoom(" + (EXB.len() - 1) + "):0:1", 0.0, null, null);
		}
	}
}

function ExDoorBoom(i)
{
	if (!EXTREME_ON || ExtremeSantaRound() || i < 0 || i >= EXD.len())
		return;
	EntFire(EXD[i][0], "Kill", "", 0.0);
	ExSpawn(EXD[i][1]);
	ExSpawn(EXD[i][1] + Vector(RandomFloat(-60, 60), RandomFloat(-60, 60), RandomFloat(-30, 30)));
}

// s_exboom / s_exboomh: the omisace explosion (normal or huge), shake and one of 4 blast sounds
function ExSpawn(pos)
{
	local m = Entities.FindByName(null, RandomFloat(0.0, 1.0) < EXR_HUGE ? "exboomh_maker" : "exboom_maker");
	if (m != null)
		m.SpawnEntityAtLocation(pos, Vector(0, RandomInt(0, 359), 0));
}

// the crates outside: a huge explosion, and they break
function ExCratesBoom()
{
	if (!EXTREME_ON || ExtremeSantaRound())
		return;
	local m = Entities.FindByName(null, "exboomh_maker");
	local e = null;
	while ((e = Entities.FindByName(e, "extreme_creates_explode*")) != null)
	{
		if (m != null)
			m.SpawnEntityAtLocation(e.GetOrigin(), Vector(0, 0, 0));
		EntFireByHandle(e, "Break", "", 0.1, null, null);
	}
}

function ExBoom(i)
{
	if (!EXTREME_ON || ExtremeSantaRound() || i < 0 || i >= EXB.len())
		return;
	ExSpawn(EXB[i]);
}

// a random explosion on the ground somewhere around a random living player, in their sight
function ExRandomTick()
{
	if (!EXTREME_ON || ExtremeSantaRound())
		return;
	EntFireByHandle(EXTREME_TIMER, "RunScriptCode", "ExRandomTick()", RandomFloat(EXR_MIN, EXR_MAX), null, null);
	ExRandomOne();
}
function ExRandomOne()
{
	if (!EXTREME_ON || ExtremeSantaRound() || RTV_ON)
		return;
	local all = [];
	local p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null)
		if (p.GetHealth() > 0 && p.GetTeam() >= 2)
			all.push(p);
	if (all.len() == 0)
		return;
	for (local tries = 0; tries < 6; tries++)
	{
		local pl = all[RandomInt(0, all.len() - 1)];
		local eye = pl.GetOrigin() + Vector(0, 0, 64);
		local a = RandomFloat(0.0, 6.2832), r = RandomFloat(250.0, EXR_RANGE);
		local spot = eye + Vector(cos(a) * r, sin(a) * r, 0);
		if (TraceLine(eye, spot, pl) < 1.0)               // a wall in between
			continue;
		local down = spot - Vector(0, 0, 900);
		local f = TraceLine(spot, down, null);
		if (f >= 1.0)                                    // nothing under it (pit / outside)
			continue;
		ExSpawn(spot + (down - spot) * f + Vector(0, 0, 8));
		return;
	}
}

// ---------------------------------------------------------------- thunder (in the 3D sky cube)
function ExThunderTick()
{
	if (!EXTREME_ON || ExtremeSantaRound() || !EXT_ON)
		return;
	EntFireByHandle(EXTREME_TIMER, "RunScriptCode", "ExThunderTick()", RandomFloat(EXT_MIN, EXT_MAX), null, null);
	local a = RandomFloat(0.0, 6.2832), r = RandomFloat(4000.0, 6500.0);
	local p = SKYCAM + Vector(cos(a) * r, sin(a) * r, RandomFloat(800.0, 4500.0));
	local m = Entities.FindByName(null, RandomInt(0, 1) == 0 ? "exthunder_maker" : "exthunder2_maker");
	if (m != null)
		m.SpawnEntityAtLocation(p, Vector(0, 0, 0));
	if (RandomFloat(0.0, 100.0) <= 10.0)
	{
		EntFire("exthunder_s2", "Pitch", RandomInt(30, 170).tostring(), 0.0);
		EntFire("exthunder_s2", "PlaySound", "", 0.01);
		EntFire("exthunder_fade", "Fade", "", 0.0);
		if (RandomFloat(0.0, 100.0) <= 10.0)
		{
			local k = RandomInt(1, 3);
			EntFire("exthunder_s" + k, "Pitch", RandomInt(90, 110).tostring(), 0.3);
			EntFire("exthunder_s" + k, "PlaySound", "", 0.31);
		}
	}
}

// humans teleported up to the Family Guy part: no more lightning, thunder or flashes this round,
// and they got away from the meteor (it only destroys Springfield now)
function ExThunderStop()
{
	EXT_ON = false;
	ExDonutStop();
	if (EXMET_ESCAPED || !EXTREME_ON)
		return;
	EXMET_ESCAPED = true;
	// they made it: the meteor is gone (no countdown, no impact, no message)
	EntFire("sky_meteor", "Disable", "", 0.0);
	EntFire("sky_meteor_glow", "HideSprite", "", 0.0);
}

// ---------------------------------------------------------------- the meteor (in the 3D sky cube)
function ExMeteorStart()
{
	if (!EXTREME_ON || ExtremeSantaRound())
		return;
	EXMET_T0 = Time();
	EntFire("sky_meteor", "Enable", "", 0.0);
	EntFire("sky_meteor", "SetModelScale", EXMET_SCALE0 + " 0", 0.0);                 // start smaller
	EntFire("sky_meteor", "SetModelScale", "1.0 " + (EXMET_TIME - 2.0), 0.1);       // and grow until it hits
	ExMeteorTick();
}

function ExMeteorTick()
{
	if (!EXTREME_ON || ExtremeSantaRound() || EXMET_ESCAPED)
		return;
	local f = (Time() - EXMET_T0) / EXMET_TIME;
	if (f >= 1.0)
	{
		ExMeteorBoom();
		return;
	}
	local left = (EXMET_TIME - (Time() - EXMET_T0)).tointeger() + 1;
	if (!EXMET_ESCAPED && left != EXMET_SHOWN)
	{
		EXMET_SHOWN = left;
		local gt = Entities.FindByName(null, "exmet_timer_text");
		if (gt != null)
		{
			local sec = left % 60;
			gt.KeyValueFromString("message", "METEOR IMPACT IN " + (left / 60) + ":" + (sec < 10 ? "0" : "") + sec);
			EntFireByHandle(gt, "Display", "", 0.0, null, null);
		}
	}
	local e = f * f;                                   // slow at first, fast at the end
	local h = Entities.FindByName(null, "sky_meteor");
	if (h != null)
	{
		h.SetAbsOrigin(SKYCAM + EXMET_FROM + (EXMET_TO - EXMET_FROM) * e);
		EXMET_YAW = (EXMET_YAW + EXMET_SPIN) % 360.0;
		EntFireByHandle(h, "AddOutput", "angles 0 " + EXMET_YAW + " 0", 0.0, null, null);
	}
	EntFireByHandle(EXTREME_TIMER, "RunScriptCode", "ExMeteorTick()", 0.1, null, null);
}

function ExMeteorBoom()
{
	EntFire("sky_meteor", "Disable", "", 0.0);
	local g = Entities.FindByName(null, "sky_meteor_glow");          // a big fire burst where it hit
	if (g != null)
		g.SetAbsOrigin(SKYCAM + EXMET_TO - Vector(0, 0, EXMET_R));
	EntFire("sky_meteor_glow", "ShowSprite", "", 0.0);
	EntFire("sky_meteor_glow", "SetScale", "14", 0.0);
	for (local a = 1; a <= 10; a++)
		EntFire("sky_meteor_glow", "Alpha", (220 - a * 22).tostring(), 0.2 + a * 0.1);
	EntFire("sky_meteor_glow", "HideSprite", "", 1.3);
	EntFire("exmet_flash", "Fade", "", 0.0);
	EntFire("exmet_shake", "StartShake", "", 0.0);
	EntFire("exmet_boom", "PlaySound", "", 0.0);
	EntFire("exthunder_s3", "Pitch", "60", 0.3);
	EntFire("exthunder_s3", "PlaySound", "", 0.31);
	for (local i = 0; i < 6; i++)
		EntFireByHandle(EXTREME_TIMER, "RunScriptCode", "ExRandomOne()", 0.3 + i * 0.5, null, null);
	if (EXMET_ESCAPED)
	{
		// the humans got away: only Springfield goes
		EntFire("thanks_timer", "RunScriptCode", "MapSay(38)", 0.5);
		EntFire("exmet_springfield_kill", "Enable", "", 0.5);
		EntFire("exmet_springfield_kill", "Disable", "", 2.0);
	}
	else
	{
		// too slow: everybody dies
		EntFire("thanks_timer", "RunScriptCode", "MapSay(39)", 0.5);
		EntFire("exmet_slay", "Enable", "", 0.5);
		EntFire("exmet_slay", "Disable", "", 2.0);
	}
}

// santa forced in an extreme round: the sky goes back to normal
function ExSkyStop()
{
	EntFire("sky_meteor", "Disable", "", 0.0);
	EntFire("sky_meteor_glow", "HideSprite", "", 0.0);
	EntFire("extreme_fire_*", "Stop", "", 0.0);
	EXMET_ESCAPED = true;                                    // no countdown / slay in a santa round
	EntFire("extreme_redsky", "Disable", "", 0.0);
}

// trigger_win / the true ending -> ExtremeUnlock(): normal was beaten, extreme from the next round on
// (and the Simpsons house joins the random events, house.nut)
function ExtremeUnlock()
{
	EntFire("house_script", "RunScriptCode", "HouseUnlock()", 0.0);
	if (EXTREME_ON || ::SIMP_EXTREME)
		return;
	::SIMP_EXTREME = true;
	EntFire("thanks_timer", "RunScriptCode", "MapSay(40)", 4.0);
}

function ExtremeNext()
{
	::SIMP_EXTREME = true;
	::SIMP_HOUSE_STAY <- false;                                         // admin picked another mode: no more house every round
	::SIMP_SANTA_STAY <- false;                                         // (or santa every round)
	EntFire("house_script", "RunScriptCode", "HouseUnlock()", 0.0);     // admin room extreme: normal counts as beaten
	printl("[extreme] extreme from the next round on");
}

function NormalNext()
{
	::SIMP_EXTREME = false;
	::SIMP_HOUSE_STAY <- false;
	::SIMP_SANTA_STAY <- false;
	printl("[extreme] normal from the next round on");
}

function ExtremeForce()
{
	::SIMP_EXTREME = true;
	::SIMP_HOUSE_STAY <- false;
	::SIMP_SANTA_STAY <- false;
	EntFire("house_script", "RunScriptCode", "HouseUnlock()", 0.0);
	if (EXTREME_ON || ExtremeSantaRound())
		return;
	EXTREME_ON = true;
	ExtremeStart();
}

// ---------------- extreme Homers (models/simpsonsxmas/evilhomer_samurai.mdl) ----------------
// spawn:  when a human crosses extreme_homer_spawn_trig he throws a laser wave every 1.2 s (ground, vertical or both at once)
//         until a human touches him (extreme_homer_spawn_touch), then he says goodbye and leaves
// market: when the market door explodes the market Homer throws a wave every 1.25 s until the market door button (button_kwikemart2)
// before the boss: 2 lasers (jump, then crouch) when a human crosses extreme_homer_bb_trigger, then he flies up
// boss:   the spawn + market Homers wait in the arena; when the normal boss Homer has come down, the evil one comes down
//         on top of him, the others explode and the evil one is the boss (2x damage)
EXH <- { spawn = "extreme_simpson_model_spawn", market = "extreme_simpson_model_market", bb = "extreme_simpson_model_beforeboss" };
EXH_SPAWN_ON <- false;
EXH_MARKET_ON <- false;
EXH_BB_DONE <- false;
EXH_MARKET_DONE <- false;
EXH_SPAWN_DONE <- false;
EXH_TOK <- 0;
EXL_MAKERS <- ["exl_spawn_maker", "exl_mground_maker", "exl_mside_maker", "exl_bb_maker", "exl_bbc_maker"];
EXL_SIDES <- ["exl_mside_maker", "exl_mside2_maker", "exl_mside3_maker", "exl_mside4_maker", "exl_mside5_maker"];   // sideways lasers at 5 spots across the market
EXL_SVERT <- ["exl_svert1_maker", "exl_svert2_maker", "exl_svert3_maker", "exl_svert4_maker", "exl_svert5_maker"];   // vertical lasers at 5 lanes on the spawn ramp
EXH_LASTWAVE <- { spawn = -1, market = -1 };
EXL_MOVERS <- ["extreme_spawn_laser*", "extreme_laser_market_ground*", "extreme_laser_market_sideway*", "extreme_laser_beforeboss*", "extreme_laser_beforeboss_crouch*"];
EXF <- {};                                      // flying Homers
EXB_DMG_ON <- false;
EXB_DMG <- [["homerboss_Boss_hurt", "damage 200"], ["homerboss_pillar_hurt1*", "damage 200"], ["homerboss_pillar_hurt2*", "damage 600"],
            ["homerboss_fallout_hurt*", "damage 400"], ["boss_burst_hurt*", "damage 11110"], ["homerboss_pointhurt", "Damage 40"]];
EXB_ATTACK_ANIM <- { homerboss_boss_relay_pillar = "sword_slam", homerboss_boss_relay_fallout = "sword_charge",
                     homerboss_boss_relay_burst = "sword_spin", homerboss_boss_relay_shield = "sword_cross",
                     homerboss_boss_relay_lifesteal = "sword_throw", homerboss_boss_relay_slow = "sword_slash" };
EXDN_ON <- false;
EXDN_TOK <- 0;
EXDN_Z0 <- 0.0;
EXDN_WAIT <- 0.0;

function ExLater(code, delay) { EntFireByHandle(EXTREME_TIMER, "RunScriptCode", code, delay, null, null); }

function ExHomerStart()
{
	foreach (k, n in EXH)
	{
		EntFire(n, "Enable", "", 0.0);
		EntFire(n, "SetDefaultAnimation", "sword_idle", 0.0);
		EntFire(n, "SetAnimation", "sword_idle", 0.05);
	}
	EntFire("extreme_homer_spawn_touch", "Enable", "", 0.0);
	ExVehicleHurt("extreme_car_hurt", "car1", Vector(0, 0, 5));
	ExVehicleHurt("extreme_bus_hurt", "buss1", Vector(0, 0, 0));
	EntFire("extreme_homer_spawn_trig", "AddOutput", "OnTrigger extreme_timer:RunScriptCode:ExSpawnBegin():0:1", 0.0);   // a human crosses it: spawn lasers
	EntFire("kwikemart_door", "AddOutput", "OnBreak extreme_timer:RunScriptCode:ExMarketBegin():0:1", 0.0);              // market door explodes: market lasers
	EntFire("button_kwikemart2", "AddOutput", "OnPressed extreme_timer:RunScriptCode:ExMarketStop():0:1", 0.0);           // back door: market Homer leaves
	EntFire("s1_arenadoor_trigger", "AddOutput", "OnStartTouch extreme_timer:RunScriptCode:ExBeforeBoss():20:1", 0.0);   // arena door starts opening (20 s)
	EntFire("ex1_endingbutton", "AddOutput", "OnPressed extreme_timer:RunScriptCode:ExDonutWait():15:1", 0.0);           // UFO starts moving at 20 s
	EntFire("boss_init", "AddOutput", "OnTrigger extreme_timer:RunScriptCode:ExBossIntro():0:1", 0.0);
	EntFire("finale_init", "AddOutput", "OnTrigger extreme_timer:RunScriptCode:ExLastBossEvil():77.2:1", 0.0);   // the laser boss
}

// the car / bus kill on touch: the hurt is put on the vehicle where it is now, then parented
function ExVehicleHurt(hurt, train, off)
{
	local h = Entities.FindByName(null, hurt);
	local t = Entities.FindByName(null, train);
	if (h == null || t == null)
		return;
	EntFireByHandle(h, "ClearParent", "", 0.0, null, null);
	ExLater("ExVehicleHurtNow(\"" + hurt + "\",\"" + train + "\"," + off.x + "," + off.y + "," + off.z + ")", 0.3);
}
function ExVehicleHurtNow(hurt, train, ox, oy, oz)
{
	local h = Entities.FindByName(null, hurt);
	local t = Entities.FindByName(null, train);
	if (h == null || t == null)
		return;
	local a = t.GetAngles();
	h.SetAbsOrigin(t.GetOrigin() + Vector(ox, oy, oz));
	EntFireByHandle(h, "AddOutput", "angles " + a.x + " " + a.y + " " + a.z, 0.0, null, null);
	EntFireByHandle(h, "SetParent", train, 0.02, null, null);
	EntFireByHandle(h, "Enable", "", 0.05, null, null);
}

function ExSpawnBegin()
{
	if (EXH_SPAWN_ON || EXH_SPAWN_DONE || !EXTREME_ON)
		return;
	EXH_SPAWN_ON = true;
	EXH_TOK++;
	EntFire("ex_homer_vo_phrase", "PlaySound", "", 0.0);                 // before the lasers start
	EntFire(EXH.spawn, "SetAnimation", "sword_charge", 0.0);
	ExLater("ExSpawnLoop(" + EXH_TOK + ")", 1.0);
}

// anim + bladeout sound; the laser comes out at "hit" seconds
function ExThrow(who, anim, hit)
{
	EntFire(EXH[who], "SetAnimation", anim, 0.0);
	EntFire("ex_homer_bladeout_" + who, "PlaySound", "", hit > 0.15 ? hit - 0.15 : 0.0);
}
function ExLaser(i, delay)
{
	EntFire(EXL_MAKERS[i], "ForceSpawn", "", delay);
	EntFire(EXL_MOVERS[i], "Open", "", delay + 0.05);
}
function ExLaserSide(spot, delay)
{
	EntFire(EXL_SIDES[spot], "ForceSpawn", "", delay);
	EntFire(EXL_MOVERS[2], "Open", "", delay + 0.05);
}

// random lanes, all different
function ExPickLanes(n, count)
{
	local a = [];
	for (local i = 0; i < n; i++)
		a.push(i);
	for (local i = n - 1; i > 0; i--)
	{
		local j = RandomInt(0, i);
		local x = a[i]; a[i] = a[j]; a[j] = x;
	}
	return a.slice(0, count);
}
function ExVert(who, lane, delay)
{
	if (who == "spawn")
	{
		EntFire(EXL_SVERT[lane], "ForceSpawn", "", delay);
		EntFire("extreme_spawn_vert*", "Open", "", delay + 0.05);
	}
	else
		ExLaserSide(lane, delay);
}
function ExGround(who, delay)
{
	ExLaser(who == "spawn" ? 0 : 1, delay);
}
// one laser wave: 50% ground + 2 vertical at the same time, 30% vertical only (2 on each slash), 20% ground only (never twice in a row)
function ExWave(who)
{
	local r = RandomInt(0, 9);
	local kind = 0;
	if (r >= 8 && EXH_LASTWAVE[who] != 2)
		kind = 2;
	else if (r >= 5)
		kind = 1;
	EXH_LASTWAVE[who] = kind;
	local lanes = (who == "spawn") ? EXL_SVERT.len() : EXL_SIDES.len();
	if (kind == 0)
	{
		ExThrow(who, "sword_cross", 0.8);
		ExGround(who, 0.8);
		foreach (l in ExPickLanes(lanes, 2))
			ExVert(who, l, 0.8);
	}
	else if (kind == 1)
	{
		ExThrow(who, "sword_slash", 0.43);
		EntFire("ex_homer_bladeout_" + who, "PlaySound", "", 0.65);      // 2nd slash
		local l = ExPickLanes(lanes, 4);
		ExVert(who, l[0], 0.43);
		ExVert(who, l[1], 0.43);
		ExVert(who, l[2], 0.8);
		ExVert(who, l[3], 0.8);
	}
	else
	{
		ExThrow(who, "sword_slam", 0.73);
		ExGround(who, 0.73);
	}
}
function ExSpawnLoop(tok)
{
	if (!EXH_SPAWN_ON || tok != EXH_TOK)
		return;
	ExWave("spawn");
	ExLater("ExSpawnLoop(" + tok + ")", 1.2);
}
function ExSpawnHomerTouched()
{
	if (EXH_SPAWN_DONE || !EXTREME_ON)
		return;
	EXH_SPAWN_DONE = true;
	EXH_SPAWN_ON = false;
	EXH_TOK++;
	EntFire("ex_homer_vo_goodbye", "PlaySound", "", 0.0);
	ExHomerLeave("spawn");
}
function ExMarketBegin()
{
	if (EXH_MARKET_ON || EXH_MARKET_DONE || !EXTREME_ON)
		return;
	if (!EXH_SPAWN_DONE)
		ExSpawnHomerTouched();                                          // nobody touched him: he leaves now
	EXH_MARKET_ON = true;
	EXH_TOK++;
	EntFire("ex_homer_vo_laments", "PlaySound", "", 0.0);              // before the market lasers start
	EntFire(EXH.market, "SetAnimation", "sword_charge", 0.0);
	ExLater("ExMarketLoop(" + EXH_TOK + ",0)", 1.2);
}
function ExMarketLoop(tok, n)
{
	if (!EXH_MARKET_ON || tok != EXH_TOK)
		return;
	ExWave("market");
	ExLater("ExMarketLoop(" + tok + "," + (n + 1) + ")", 1.25);
}
function ExMarketStop()
{
	if (EXH_MARKET_DONE)
		return;
	EXH_MARKET_DONE = true;
	if (!EXH_MARKET_ON)
	{
		ExHomerLeave("market");
		return;
	}
	EXH_MARKET_ON = false;
	EXH_TOK++;
	EntFire("ex_homer_vo_goodbye", "PlaySound", "", 0.0);
	ExHomerLeave("market");
}
function ExHomerLeave(who)
{
	EntFire(EXH[who], "SetAnimation", "sword_spin", 0.0);
	ExLater("ExHomerVanish(\"" + who + "\")", 1.6);
}
function ExHomerVanish(who)
{
	local h = Entities.FindByName(null, EXH[who]);
	if (h == null)
		return;
	local m = Entities.FindByName(null, "exboom_maker");
	if (m != null)
		m.SpawnEntityAtLocation(h.GetOrigin() + Vector(0, 0, 40), Vector(0, 0, 0));
	EntFireByHandle(h, "Disable", "", 0.05, null, null);
}

function ExBeforeBoss()
{
	if (EXH_BB_DONE || !EXTREME_ON)
		return;
	EXH_BB_DONE = true;
	EntFire("ex_homer_vo_phrase", "PlaySound", "", 0.0);
	EntFire(EXH.bb, "SetAnimation", "sword_charge", 0.0);
	ExLater("ExThrow(\"bb\",\"sword_slam\",0.73)", 0.45);             // jump laser
	ExLaser(3, 1.18);
	ExLater("ExThrow(\"bb\",\"sword_slash\",0.43)", 1.85);            // crouch laser
	ExLaser(4, 2.28);
	EntFire("ex_homer_vo_laments", "PlaySound", "", 3.6);
	EntFire(EXH.bb, "SetAnimation", "float", 3.6);
	ExLater("ExFlyBy(\"bb\",0,0,1600,2)", 3.8);                       // flies up and away
	EntFire(EXH.bb, "Disable", "", 5.9);
}

// smooth move of a Homer, from where he is now by (dx,dy,dz) in dur seconds
function ExFlyBy(who, dx, dy, dz, dur)
{
	local h = Entities.FindByName(null, EXH[who]);
	if (h == null)
		return;
	local o = h.GetOrigin();
	ExFly(who, o, o + Vector(dx, dy, dz), dur);
}
function ExFly(who, from, to, dur)
{
	EXF[who] <- [from, to, Time(), dur];
	ExFlyTick(who);
}
function ExFlyTick(who)
{
	if (!(who in EXF))
		return;
	local h = Entities.FindByName(null, EXH[who]);
	if (h == null)
		return;
	local d = EXF[who];
	local f = (Time() - d[2]) / d[3];
	if (f >= 1.0)
	{
		h.SetAbsOrigin(d[1]);
		delete EXF[who];
		return;
	}
	local e = f * f * (3.0 - 2.0 * f);
	h.SetAbsOrigin(d[0] + (d[1] - d[0]) * e);
	ExLater("ExFlyTick(\"" + who + "\")", 0.03);
}

// ---- boss ----
function ExBossIntro()
{
	if (!EXTREME_ON || ExtremeSantaRound())
		return;
	ExLater("ExBossGather()", 1.0);
	ExLater("ExBossDescend()", 14.0);
	ExLater("ExBossLand()", 19.6);
	ExLater("ExBossDmgStart()", 21.0);
}
function ExBossPos()
{
	local m = Entities.FindByName(null, "homerboss_Boss_Model");
	return m != null ? m.GetOrigin() : Vector(3065, 8958, 3333);
}
function ExBossGather()
{
	local p = ExBossPos();
	foreach (s in [["spawn", Vector(-230, -60, 0)], ["market", Vector(230, -60, 0)]])
	{
		local h = Entities.FindByName(null, EXH[s[0]]);
		if (h == null)
			continue;
		h.SetAbsOrigin(p + s[1]);
		EntFireByHandle(h, "AddOutput", "angles 0 270 0", 0.0, null, null);
		EntFireByHandle(h, "Enable", "", 0.02, null, null);
		EntFireByHandle(h, "SetAnimation", "sword_charge", 0.05, null, null);
		EntFireByHandle(h, "SetDefaultAnimation", "sword_charge", 0.05, null, null);
	}
}
// the normal boss model (homeroth_xmas) faces the other way in its model than the samurai model, so the samurai gets its yaw + 180
function ExBossYaw()
{
	local m = Entities.FindByName(null, "homerboss_Boss_Model");
	return (m != null ? m.GetAngles().y : 90.0) + 180.0;
}
function ExBossDescend()
{
	local h = Entities.FindByName(null, EXH.bb);
	if (h == null)
		return;
	local p = ExBossPos();
	local yaw = ExBossYaw();
	EXF.rawdelete("bb");
	h.SetAbsOrigin(p + Vector(0, 0, 1500));
	EntFireByHandle(h, "AddOutput", "angles 0 " + yaw + " 0", 0.0, null, null);
	EntFireByHandle(h, "Enable", "", 0.02, null, null);
	EntFireByHandle(h, "SetAnimation", "float", 0.05, null, null);
	ExFly("bb", p + Vector(0, 0, 1500), p + Vector(0, 0, 95), 5.4);   // lands on top of the normal Homer
}
function ExBossLand()
{
	local p = ExBossPos();
	local big = Entities.FindByName(null, "exboomh_maker");
	if (big != null)
		big.SpawnEntityAtLocation(p + Vector(0, 0, 50), Vector(0, 0, 0));
	foreach (k in ["spawn", "market"])
	{
		local h = Entities.FindByName(null, EXH[k]);
		if (h == null)
			continue;
		if (big != null)
			big.SpawnEntityAtLocation(h.GetOrigin() + Vector(0, 0, 40), Vector(0, 0, 0));
		EntFireByHandle(h, "Disable", "", 0.05, null, null);
	}
	EntFire("homerboss_Boss_Model", "Disable", "", 0.05);                // the normal Homer explodes
	// his song: pred_louf (once, not looped) instead of the normal boss music
	EntFire("westersand_bossintro", "Volume", "0", 0.0);
	EntFire("westersand_bossintro", "StopSound", "", 0.01);
	EntFire("westersand_bossmusic", "Kill", "", 0.0);                   // (boss_init would start it at 20.5 s)
	EntFire("ex_boss_music", "PlaySound", "", 0.1);
	// stage 2 comes when he breaks: the stairs, the zombie cage and the finale wait for it (ExStage2Die gives them back)
	foreach (n in EXB2_HOLD)
		EntFire(n, "AddOutput", "targetname " + n + "_hold", 0.0);
	EXF.rawdelete("bb");
	local h = Entities.FindByName(null, EXH.bb);
	if (h == null)
		return;
	h.SetAbsOrigin(p);
	EntFireByHandle(h, "AddOutput", "angles 0 " + ExBossYaw() + " 0", 0.0, null, null);   // the boss may have turned while he came down
	EntFireByHandle(h, "SetParent", "homerboss_Boss_Physbox", 0.05, null, null);
	EntFireByHandle(h, "SetAnimation", "sword_slam", 0.06, null, null);
	EntFireByHandle(h, "SetDefaultAnimation", "walk", 0.07, null, null);
	EntFire("homerboss_Boss_hurt", "AddOutput", "OnHurtPlayer " + EXH.bb + ":SetAnimation:sword_slash:0:-1", 0.1);
	EntFire("homerboss_Boss_Break", "AddOutput", "OnBreak extreme_timer:RunScriptCode:ExBossDie():0:1", 0.1);
	foreach (rel, anim in EXB_ATTACK_ANIM)
		EntFire(rel, "AddOutput", "OnTrigger " + EXH.bb + ":SetAnimation:" + anim + ":0:-1", 0.1);
}
function ExBossDmgStart()
{
	EXB_DMG_ON = true;
	ExBossDmgTick();
	EXHOLE_TOK++;
	EXATK_N = 0;
	EXHOLY_LIVE = null;
	ExLater("ExAttackNext(" + EXHOLE_TOK + ")", RandomFloat(6.0, 9.0));
}
// one boss attack at a time (EXATK_LIST: holy grenade, laser rain, ...); the next one
// starts EXATK_GAP after the last one is over (the grenade blew up / the lasers are gone)
function ExAttackNext(tok)
{
	if (tok != EXHOLE_TOK || !EXB_DMG_ON || RTV_ON)
		return;
	local a = EXATK_LIST[EXATK_N % EXATK_LIST.len()];
	EXATK_N++;
	local len = 0.0;                                              // seconds until it is over
	if (a == "holy")
		len = ExHolyAttack(tok);
	else
		len = ExHoleAttack(tok);
	ExLater("ExAttackNext(" + tok + ")", len + RandomFloat(EXATK_GAP[0], EXATK_GAP[1]));
}

// a slanted laser for the laser boss: sgn -1 = \, 1 = / (laserseq_case OnCase03 / OnCase04, added by ExLastBossEvil)
function ExDiagLaser(sgn)
{
	if (!EXTREME_ON || RTV_ON || !("exside_beam" in ::EXLASER_MODEL) || !("exside_hurt" in ::EXLASER_MODEL))
		return;
	ExSideLaser(EXDIAG_POS, 0.0, sgn * EXDIAG_ROLL);
}
// a copy of the laser boss's laser at p: turned yaw (where it goes) and roll (slanted), 2500 units in 2 s
function ExSideLaser(p, yaw, roll)
{
	EXSIDE_N++;
	local n = "exside_beam_" + EXSIDE_N;
	local ang = "0 " + yaw + " " + roll;
	local e = SpawnEntityFromTable("func_movelinear", { targetname = n, model = ::EXLASER_MODEL.exside_beam,
		origin = ExVec(p), angles = ang, movedir = "0 " + yaw + " 0", movedistance = "2500", speed = "1250",
		spawnflags = "8", rendermode = "1", renderamt = "255", disablereceiveshadows = "1", disableshadows = "1" });
	if (e == null)
		return;
	local h = SpawnEntityFromTable("trigger_hurt", { targetname = n + "_hurt", model = ::EXLASER_MODEL.exside_hurt,
		origin = ExVec(p), angles = ang, damage = "1000", damagecap = "2000", damagetype = "0",
		damagemodel = "0", nodmgforce = "0", filtername = "filter_ct", spawnflags = "1", StartDisabled = "0" });
	local r = yaw * 3.14159265 / 180.0;
	local rl = roll * 3.14159265 / 180.0;
	local fx = [];
	foreach (sy in [-377.0, 377.0])                               // the laser trail at both ends (like ex2_laser_h_particle)
	{
		local ly = sy * cos(rl);                                  // roll: the laser's +y goes up by sin(roll)
		local q = p + Vector(71.0 * cos(r) - ly * sin(r), 71.0 * sin(r) + ly * cos(r), sy * sin(rl));
		local f = SpawnEntityFromTable("info_particle_system", { targetname = n + "_fx", effect_name = "simpsonsv2_lasertrail",
			start_active = "1", origin = ExVec(q), angles = "0 " + yaw + " 0" });
		if (f != null)
			fx.append(f);
	}
	if (h != null)
		EntFireByHandle(h, "SetParent", n, 0.0, null, null);
	foreach (f in fx)
		EntFireByHandle(f, "SetParent", n, 0.0, null, null);
	EntFireByHandle(e, "Open", "", 0.02, null, null);                // 2500 units in 2 s
	foreach (x in fx)
		EntFireByHandle(x, "Kill", "", 2.1, null, null);
	if (h != null)
		EntFireByHandle(h, "Kill", "", 2.1, null, null);
	EntFireByHandle(e, "Kill", "", 2.15, null, null);
}

// ---- boss laser rain: lasers at random angles appear over the arena one by one, then they all drop on the floor
// (the gaps between them are safe). The lasers are copies of extreme_laser_beforeboss (exlaser_beam), the kill
// strip is its front edge (exlaser_hurt). No message.
function ExHoleAttack(tok)
{
	if (tok != EXHOLE_TOK || !EXB_DMG_ON || RTV_ON)
		return 0.0;
	EntFire(EXH.bb, "SetAnimation", "sword_charge", 0.0);
	foreach (b in EXRAIN_BEAMS)
		if (b[0] != null && b[0].IsValid())
			EntFireByHandle(b[0], "Kill", "", 0.0, null, null);
	EXRAIN_BEAMS = [];
	for (local k = 0; k < EXRAIN_N; k++)
		ExLater("ExRainBeam(" + tok + ")", k * EXRAIN_GAP);
	local t = EXRAIN_N * EXRAIN_GAP + 1.5;
	foreach (f in [[0.0, 70], [0.4, 255], [0.8, 70], [1.1, 255], [1.4, 70], [1.6, 255]])
		ExLater("ExRainAlpha(" + tok + "," + f[1] + ")", t + f[0]);          // blinks before they drop
	EntFire(EXH.bb, "SetAnimation", "sword_slam", t + 1.6);
	EntFire("exhole_snd_drop", "PlaySound", "", t + 1.85);
	ExLater("ExHoleDrop(" + tok + ")", t + 2.0);
	return t + 3.4;
}
function ExVec(v) { return v.x + " " + v.y + " " + v.z; }
function ExRainBeam(tok)
{
	if (tok != EXHOLE_TOK || !EXB_DMG_ON || RTV_ON || !("exlaser_beam" in ::EXLASER_MODEL) || !("SpawnEntityFromTable" in getroottable()))
		return;
	// anywhere in the arena, any angle, the 768 long laser stays off the walls
	local p = EXRAIN_C, yaw = 0.0;
	for (local k = 0; k < 20; k++)
	{
		local a = RandomFloat(0.0, 6.2831853);
		local rr = sqrt(RandomFloat(0.0, 1.0)) * EXRAIN_R;            // spread evenly over the floor
		yaw = RandomFloat(0.0, 180.0);
		local r = yaw * 3.14159265 / 180.0;
		local dir = Vector(cos(r), sin(r), 0);
		p = EXRAIN_C + Vector(cos(a) * rr, sin(a) * rr, 0);
		if ((p + dir * 384.0 - EXRAIN_C).Length() < EXRAIN_WALL && (p - dir * 384.0 - EXRAIN_C).Length() < EXRAIN_WALL)
			break;
	}
	// standing up (roll 90): the bright edge is at the bottom and the glow goes up, like a laser coming down;
	// from below you see a thin line
	local e = SpawnEntityFromTable("func_movelinear", { targetname = "exrain_beam", model = ::EXLASER_MODEL.exlaser_beam,
		origin = ExVec(p), angles = "0 " + yaw + " 90", movedir = "90 0 0", movedistance = EXRAIN_DOWN.tostring(), speed = "400",
		spawnflags = "8", rendermode = "1", renderamt = "255", rendercolor = "255 255 255", disableshadows = "1", blockdamage = "0" });
	if (e != null)
		EXRAIN_BEAMS.append([e, p, yaw]);
}
function ExRainAlpha(tok, a)
{
	if (tok != EXHOLE_TOK)
		return;
	foreach (b in EXRAIN_BEAMS)
		if (b[0] != null && b[0].IsValid())
			EntFireByHandle(b[0], "Alpha", a.tostring(), 0.0, null, null);
}
function ExHoleDrop(tok)
{
	local live = (tok == EXHOLE_TOK && EXB_DMG_ON && !RTV_ON);
	foreach (b in EXRAIN_BEAMS)
	{
		local e = b[0];
		if (e == null || !e.IsValid())
			continue;
		if (live && ("exlaser_hurt" in ::EXLASER_MODEL))
		{
			EntFireByHandle(e, "Open", "", 0.0, null, null);                 // 164 units down in 0.4 s
			// the kill strip (73 wide, 96 high) on the floor under the laser line
			local r = b[2] * 3.14159265 / 180.0;
			local o = b[1] - Vector(-sin(r), cos(r), 0) * 38.5;
			local h = SpawnEntityFromTable("trigger_hurt", { targetname = "exrain_hurt", model = ::EXLASER_MODEL.exlaser_hurt,
				origin = o.x + " " + o.y + " " + EXRAIN_FLOOR, angles = "0 " + b[2] + " 0", damage = "100000",
				damagecap = "100000", damagetype = "0", damagemodel = "0", nodmgforce = "0", filtername = "filter_human",
				spawnflags = "1", StartDisabled = "1" });
			if (h != null)
			{
				EntFireByHandle(h, "Enable", "", 0.35, null, null);         // when it lands
				EntFireByHandle(h, "Kill", "", 1.0, null, null);
			}
			EntFireByHandle(e, "Kill", "", 1.3, null, null);
		}
		else
			EntFireByHandle(e, "Kill", "", 0.0, null, null);                 // the boss died meanwhile
	}
	EXRAIN_BEAMS = [];
}

// ---- boss holy hand grenade (from ze_paranoid): thrown at a random human in the arena, blows up after EXHOLY_FUSE,
// only humans within EXHOLY_R die (the big explosion effect does no damage)
function ExInArena(o)
{
	return o.x > EXARENA[0].x && o.y > EXARENA[0].y && o.z > EXARENA[0].z && o.x < EXARENA[1].x && o.y < EXARENA[1].y && o.z < EXARENA[1].z;
}
function ExHolyAttack(tok)
{
	if (tok != EXHOLE_TOK || !EXB_DMG_ON || RTV_ON || !("SpawnEntityFromTable" in getroottable()))
		return 0.0;
	if (EXHOLY_LIVE != null && Entities.FindByName(null, EXHOLY_LIVE) != null)
		return 2.0;                                       // the last one is still there: never 2 in the arena
	local list = [];
	local p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null)
		if (p.IsValid() && p.GetTeam() == 3 && p.GetHealth() > 0 && ExInArena(p.GetOrigin()))
			list.append(p);
	if (list.len() == 0)
		return 0.0;
	local to = list[RandomInt(0, list.len() - 1)].GetOrigin();
	local from = ExBossPos() + Vector(0, 0, 220);
	EntFire(EXH.bb, "SetAnimation", "sword_slash", 0.0);
	EntFire("exholy_snd_ale", "PlaySound", "", 0.0);
	EXHOLY_N++;
	local name = "exholy_" + EXHOLY_N;
	local g = SpawnEntityFromTable("prop_physics", { targetname = name, model = "models/holy_grenade/holy_grenade.mdl",
		origin = ExVec(from), angles = "0 " + RandomInt(0, 359) + " 0", spawnflags = "516", massScale = "1",
		physdamagescale = "0", nodamageforces = "1" });                       // debris + no pick up: doesn't hit players
	if (g == null)
		return 0.0;
	EXHOLY_LIVE = name;
	// a throw that lands on the human: flight time from the distance, gravity 800
	local d = to - from;
	local t = sqrt(d.x * d.x + d.y * d.y) / 650.0;
	if (t < 0.7) t = 0.7;
	if (t > 1.6) t = 1.6;
	g.ApplyAbsVelocityImpulse(Vector(d.x / t, d.y / t, (d.z + 400.0 * t * t) / t));
	SpawnEntityFromTable("info_particle_system", { targetname = name + "_fx", effect_name = "paranoid_holy", start_active = "1",
		origin = ExVec(from), parentname = name });
	ExLater("ExHolyBoom(\"" + name + "\")", EXHOLY_FUSE);
	return EXHOLY_FUSE + 1.0;
}
function ExHolyBoom(name)
{
	local g = Entities.FindByName(null, name);
	if (g == null || !g.IsValid())
		return;
	local o = g.GetOrigin();
	if (EXHOLY_LIVE == name)
		EXHOLY_LIVE = null;
	local big = Entities.FindByName(null, "exboomh_maker");                      // the big boom: sound + shake, no damage
	if (big != null)
		big.SpawnEntityAtLocation(o + Vector(0, 0, 20), Vector(0, 0, 0));
	EntFire(name + "_fx", "Kill", "", 0.0);
	EntFireByHandle(g, "Kill", "", 0.0, null, null);
	EntFire("exholy_snd_nuke", "PlaySound", "", 0.0);
	EntFire("exholy_snd_kaboom", "PlaySound", "", 2.0);
	if (!EXB_DMG_ON || RTV_ON)
		return;
	local p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null)
		if (p.IsValid() && p.GetTeam() == 3 && p.GetHealth() > 0 && (p.GetOrigin() - o).Length() < EXHOLY_R)
			EntFireByHandle(p, "SetHealth", "-69", 0.0, null, null);
}
function ExBossDmgTick()                                                // boss damage x2 (also the spawned attacks)
{
	if (!EXB_DMG_ON)
		return;
	foreach (d in EXB_DMG)
		EntFire(d[0], "AddOutput", d[1], 0.0);
	ExLater("ExBossDmgTick()", 1.0);
}
function ExBossDie()
{
	EXB_DMG_ON = false;
	EXHOLE_TOK++;
	EntFire("ex_boss_music", "Volume", "0", 0.0);                       // his song stops
	EntFire("ex_boss_music", "StopSound", "", 0.01);
	EntFire("homer_genesis", "Volume", "0", 0.0);                       // (the normal death sound)
	EntFire("homer_genesis", "StopSound", "", 0.01);
	EntFire("homer_genesis", "Kill", "", 0.05);
	ExStage2Start();
}

// ---- boss stage 2 (see EXB2_*)
function ExStage2Start()
{
	EXB2_TOK++;
	local tok = EXB2_TOK;
	EXB2_ON = true;
	EXB2_MOVE = false;
	EXB2_MUL = 1.0;
	EXB2_ATK = 0;
	EXB2_TARGET = null;
	EXF.rawdelete("bb");
	local h = Entities.FindByName(null, EXH.bb);
	if (h == null)
	{
		ExStage2Die();
		return;
	}
	EntFireByHandle(h, "ClearParent", "", 0.0, null, null);
	EntFireByHandle(h, "Enable", "", 0.0, null, null);
	EntFireByHandle(h, "SetAnimation", "die", 0.02, null, null);       // he falls
	EntFireByHandle(h, "SetDefaultAnimation", "die", 0.02, null, null);
	ExLater("ExStage2Floor()", 0.05);
	EntFire("ex_boss_music2", "PlaySound", "", 1.0);                   // swamp thing (3/3)
	ExLater("ExStage2Rise(" + tok + ")", 3.0);
	ExLater("ExStage2Go(" + tok + ")", 5.0);
}
function ExStage2Clamp(p)
{
	local v = Vector(p.x - EXRAIN_C.x, p.y - EXRAIN_C.y, 0);
	local l = v.Length();
	if (l > EXB2_R)
		v = v * (EXB2_R / l);
	return Vector(EXRAIN_C.x + v.x, EXRAIN_C.y + v.y, EXRAIN_FLOOR);
}
function ExStage2Floor()
{
	local h = Entities.FindByName(null, EXH.bb);
	if (h != null)
		h.SetAbsOrigin(ExStage2Clamp(h.GetOrigin()));
}
function ExStage2Rise(tok)
{
	if (tok != EXB2_TOK)
		return;
	EntFire(EXH.bb, "SetAnimation", "laugh", 0.0);
	EntFire(EXH.bb, "SetDefaultAnimation", "sword_idle", 0.0);
	ExShake(10, 2.0);
	ExLater("ExStage2Eyes(" + tok + ")", 0.3);
}
// his eyes: a small red flame on each that goes up a bit (exb2_eyefire, simpsonsxmas_holy.pcf) + a red glow; they follow
// the "eyes" attachment (his head bone)
function ExStage2Eyes(tok)
{
	if (tok != EXB2_TOK || !("SpawnEntityFromTable" in getroottable()))
		return;
	local h = Entities.FindByName(null, EXH.bb);
	if (h == null)
		return;
	local o = h.GetOrigin() + Vector(0, 0, 90);
	try { o = h.GetAttachmentOrigin(h.LookupAttachment("eyes")); } catch (err) {}
	local r = h.GetAbsAngles().y * 3.14159265 / 180.0;
	local fwd = Vector(cos(r), sin(r), 0);
	local right = Vector(sin(r), -cos(r), 0);
	foreach (sd in [-1.0, 1.0])
	{
		local q = ExVec(o + fwd * 2.0 + right * (sd * EXB2_EYE));
		local f = SpawnEntityFromTable("info_particle_system", { targetname = "exb2_eye", effect_name = "exb2_eyefire",
			start_active = "1", origin = q, angles = "0 0 0" });
		local e = SpawnEntityFromTable("env_sprite", { targetname = "exb2_eye", model = "sprites/glow02.vmt", origin = q,
			rendermode = "9", rendercolor = "255 0 0", renderamt = "255", scale = "0.08", spawnflags = "1", GlowProxySize = "2" });
		foreach (x in [f, e])
		{
			if (x == null)
				continue;
			EntFireByHandle(x, "SetParent", EXH.bb, 0.0, null, null);
			EntFireByHandle(x, "SetParentAttachmentMaintainOffset", "eyes", 0.02, null, null);
		}
	}
}
function ExStage2Go(tok)
{
	if (tok != EXB2_TOK || !("SpawnEntityFromTable" in getroottable()))
		return;
	local h = Entities.FindByName(null, EXH.bb);
	if (h == null)
		return;
	local n = 0;
	local p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null)
		if (p.GetTeam() == 3 && p.GetHealth() > 0 && ExInArena(p.GetOrigin()))
			n++;
	EntFire("exb2_hp", "SetValueNoFire", (EXB2_HP_BASE + EXB2_HP_PER * n).tostring(), 0.0);
	EntFire("exb2_start", "Trigger", "", 0.05);                         // bosshud
	local o = ExVec(h.GetOrigin());
	// his hitbox (only humans' hits count), touching him = dead, the spin
	if ("exb2_hit" in ::EXLASER_MODEL)
	{
		local e = SpawnEntityFromTable("func_breakable", { targetname = "exb2_part_hit", model = ::EXLASER_MODEL.exb2_hit, origin = o,
			health = "1000000", material = "2", damagefilter = "filter_ct", spawnflags = "0", propdata = "0", rendermode = "10",
			renderamt = "0", nodamageforces = "1", explodemagnitude = "0" });
		if (e != null)
		{
			EntFireByHandle(e, "AddOutput", "OnHealthChanged exb2_hp:Subtract:1:0:-1", 0.0, null, null);
			EntFireByHandle(e, "SetParent", EXH.bb, 0.0, null, null);
		}
	}
	foreach (k in ["exb2_kill", "exb2_spin"])
	{
		if (!(k in ::EXLASER_MODEL))
			continue;
		local e = SpawnEntityFromTable("trigger_hurt", { targetname = (k == "exb2_kill") ? "exb2_part_kill" : "exb2_part_spin",
			model = ::EXLASER_MODEL[k], origin = o, damage = "100000", damagecap = "100000", damagetype = "0", damagemodel = "0",
			nodmgforce = "0", filtername = "filter_ct", spawnflags = "1", StartDisabled = (k == "exb2_kill") ? "0" : "1" });
		if (e == null)
			continue;
		EntFireByHandle(e, "SetParent", EXH.bb, 0.0, null, null);
		if (k == "exb2_kill")
		{
			EntFireByHandle(e, "AddOutput", "OnStartTouch exb2_blade:PlaySound::0:-1", 0.0, null, null);
			EntFireByHandle(e, "AddOutput", "OnStartTouch " + EXH.bb + ":SetAnimation:sword_slash:0:-1", 0.0, null, null);
		}
	}
	EntFire(EXH.bb, "SetDefaultAnimation", "walk", 0.0);
	EntFire(EXH.bb, "SetAnimation", "walk", 0.01);
	EntFire(EXH.bb, "SetPlaybackRate", "2", 0.02);
	EXB2_MOVE = true;
	ExStage2Tick(tok);
	ExLater("ExStage2Attack(" + tok + ")", RandomFloat(EXB2_GAP[0], EXB2_GAP[1]));
}
function ExStage2Nearest(o)
{
	local best = null;
	local bd = 0.0;
	local p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null)
	{
		if (p.GetTeam() != 3 || p.GetHealth() <= 0 || !ExInArena(p.GetOrigin()))
			continue;
		local d = (p.GetOrigin() - o).Length();
		if (best == null || d < bd)
		{
			best = p;
			bd = d;
		}
	}
	return best;
}
// he runs at the nearest human (a new one every second), 20 times a second
function ExStage2Tick(tok)
{
	if (tok != EXB2_TOK)
		return;
	ExLater("ExStage2Tick(" + tok + ")", 0.05);
	if (!EXB2_MOVE)
		return;
	local h = Entities.FindByName(null, EXH.bb);
	if (h == null)
		return;
	local p = h.GetOrigin();
	local t = EXB2_TARGET;
	if (t == null || !t.IsValid() || t.GetTeam() != 3 || t.GetHealth() <= 0 || Time() >= EXB2_RETARGET)
	{
		t = ExStage2Nearest(p);
		EXB2_TARGET = t;
		EXB2_RETARGET = Time() + 1.0;
	}
	if (t == null)
		return;
	local d = t.GetOrigin() - p;
	d.z = 0;
	local l = d.Length();
	if (l > 4.0)
	{
		local step = EXB2_SPEED * EXB2_MUL * 0.05;
		if (step > l)
			step = l;
		p = p + d * (step / l);
	}
	h.SetAbsOrigin(ExStage2Clamp(p));
	if (l > 1.0)
		h.SetAbsAngles(QAngle(0, atan2(d.y, d.x) * 180.0 / 3.14159265, 0));
}
// his attacks, one at a time: falling debris, spin, falling debris, ...
function ExStage2Attack(tok)
{
	if (tok != EXB2_TOK)
		return;
	EXB2_ATK++;
	local len = (EXB2_ATK % 2 == 1) ? ExStage2Debris(tok) : ExStage2Spin(tok);
	ExLater("ExStage2Attack(" + tok + ")", len + RandomFloat(EXB2_GAP[0], EXB2_GAP[1]));
}
// falling debris: he slams the floor, the arena shakes, rocks fall from the roof
function ExStage2Debris(tok)
{
	EXB2_MOVE = false;
	EntFire(EXH.bb, "SetAnimation", "sword_slam", 0.0);
	ExLater("ExShake(14, 3.0)", 0.5);
	ExLater("ExStage2Move(" + tok + ")", 1.6);
	local spots = [];
	local p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null)
		if (p.GetTeam() == 3 && p.GetHealth() > 0 && ExInArena(p.GetOrigin()))
			spots.append(ExStage2Clamp(p.GetOrigin()));
	for (local k = spots.len() - 1; k > 0; k--)
	{
		local j = RandomInt(0, k);
		local x = spots[k];
		spots[k] = spots[j];
		spots[j] = x;
	}
	if (spots.len() > EXB2_ROCKS / 2)
		spots.resize(EXB2_ROCKS / 2);
	while (spots.len() < EXB2_ROCKS)
	{
		local a = RandomFloat(0.0, 6.2831853);
		local rr = sqrt(RandomFloat(0.0, 1.0)) * EXB2_R;
		spots.append(Vector(EXRAIN_C.x + cos(a) * rr, EXRAIN_C.y + sin(a) * rr, EXRAIN_FLOOR));
	}
	foreach (k, g in spots)
		ExLater("ExStage2Rock(" + tok + "," + g.x + "," + g.y + ")", 0.6 + k * 0.18);
	return 0.6 + EXB2_ROCKS * 0.18 + 448.0 / EXB2_FALL + 0.5;
}
function ExStage2Move(tok)
{
	if (tok == EXB2_TOK)
		EXB2_MOVE = true;
}
function ExStage2Rock(tok, x, y)
{
	if (tok != EXB2_TOK || !("SpawnEntityFromTable" in getroottable()) || !("exb2_rock" in ::EXLASER_MODEL)
		|| !("exb2_rockhurt" in ::EXLASER_MODEL))
		return;
	EXB2_N++;
	local r = SpawnEntityFromTable("func_movelinear", { targetname = "exb2_rock_" + EXB2_N, model = ::EXLASER_MODEL.exb2_rock,
		origin = x + " " + y + " " + (EXRAIN_FLOOR + 448.0), angles = "0 " + RandomInt(0, 359) + " 0", movedir = "90 0 0",
		movedistance = "448", speed = EXB2_FALL.tostring(), spawnflags = "8", disableshadows = "1" });   // from the roof to the floor
	local land = 448.0 / EXB2_FALL;
	if (r != null)
	{
		EntFireByHandle(r, "Open", "", 0.0, null, null);
		EntFireByHandle(r, "Kill", "", land + 2.0, null, null);
	}
	local h = SpawnEntityFromTable("trigger_hurt", { targetname = "exb2_rockhurt_" + EXB2_N, model = ::EXLASER_MODEL.exb2_rockhurt,
		origin = x + " " + y + " " + EXRAIN_FLOOR, damage = "100000", damagecap = "100000", damagetype = "0", damagemodel = "0",
		nodmgforce = "0", filtername = "filter_ct", spawnflags = "1", StartDisabled = "1" });
	if (h != null)
	{
		EntFireByHandle(h, "Enable", "", land - 0.05, null, null);         // when it lands
		EntFireByHandle(h, "Kill", "", land + 0.3, null, null);
	}
}
// spin: he spins with his swords (blade sounds, a big red line behind both sword tips), everything near him dies, he
// keeps coming slower
function ExStage2Spin(tok)
{
	EntFire(EXH.bb, "SetAnimation", "sword_spin", 0.0);
	local h = Entities.FindByName(null, EXH.bb);
	if (h != null && ("SpawnEntityFromTable" in getroottable()))
		foreach (at in ["sword_tip_R", "sword_tip_L"])
		{
			local o = h.GetOrigin() + Vector(0, 0, 60);
			try { o = h.GetAttachmentOrigin(h.LookupAttachment(at)); } catch (err) {}
			local e = SpawnEntityFromTable("env_spritetrail", { targetname = "exb2_trail", spritename = "sprites/crystal_beam1.vmt",
				origin = ExVec(o), lifetime = "0.35", startwidth = "28", endwidth = "2", rendermode = "5",
				rendercolor = "255 40 20", renderamt = "255" });
			if (e == null)
				continue;
			EntFireByHandle(e, "SetParent", EXH.bb, 0.0, null, null);
			EntFireByHandle(e, "SetParentAttachment", at, 0.02, null, null);
			EntFireByHandle(e, "Kill", "", 2.3, null, null);
		}
	EXB2_MUL = 0.6;
	EntFire("exb2_part_spin", "Enable", "", 0.2);
	EntFire("exb2_part_spin", "Disable", "", 2.0);
	for (local k = 0; k < 6; k++)
		EntFire("exb2_blade", "PlaySound", "", 0.2 + k * 0.3);
	ExLater("EXB2_MUL = 1.0", 2.0);
	return 2.2;
}
function ExShake(amp, dur)
{
	if (!("SpawnEntityFromTable" in getroottable()))
		return;
	local e = SpawnEntityFromTable("env_shake", { targetname = "exb2_shake", origin = ExVec(EXRAIN_C), amplitude = amp.tostring(),
		radius = "3000", duration = dur.tostring(), frequency = "40", spawnflags = "5" });
	if (e != null)
	{
		EntFireByHandle(e, "StartShake", "", 0.0, null, null);
		EntFireByHandle(e, "Kill", "", dur + 0.5, null, null);
	}
}
// exb2_hp hit 0: medusa, he flies up out of the arena, then everything goes on like after the normal boss
function ExStage2Die()
{
	if (!EXB2_ON)
		return;
	EXB2_ON = false;
	EXB2_TOK++;
	EXB2_MOVE = false;
	foreach (n in ["exb2_part_hit", "exb2_part_kill", "exb2_part_spin", "exb2_eye", "exb2_trail"])
		EntFire(n, "Kill", "", 0.0);
	EntFire("ex_boss_music2", "Volume", "0", 0.0);
	EntFire("ex_boss_music2", "StopSound", "", 0.01);
	EntFire("ex_boss_medusa", "PlaySound", "", 0.1);
	EntFire(EXH.bb, "SetPlaybackRate", "1", 0.0);
	EntFire(EXH.bb, "SetAnimation", "float", 0.02);
	EntFire(EXH.bb, "SetDefaultAnimation", "float", 0.02);
	ExLater("ExFlyBy(\"bb\",0,0,2400,3.5)", 0.6);                    // up out of the arena (through the hole in the roof)
	EntFire(EXH.bb, "Disable", "", 4.2);
	foreach (n in EXB2_HOLD)                                          // the stairs, the zombie cage (5 s later), the finale
		EntFire(n + "_hold", "AddOutput", "targetname " + n, 0.0);
	EntFire("s1_boss_stairs", "Open", "", 0.1);
	EntFire("finale_init", "Trigger", "", 0.1);
	EntFire("s1_zmcage_break", "Break", "", 5.1);
}

// ---- the last boss (the laser boss, laserseq_template, spawned by finale_init at 77 s) is the evil Homer too:
// laserseq_boss_m1 gets the samurai model, its animations are the samurai ones
function ExLastBossEvil()
{
	if (!EXTREME_ON || ExtremeSantaRound())
		return;
	local m = Entities.FindByName(null, "laserseq_boss_m1");
	if (m == null)
		return;
	try { m.SetModel(EXB_SAMURAI); }
	catch (err) { printl("[extreme] SetModel failed: " + err); return; }
	EntFireByHandle(m, "AddOutput", "angles 0 0 0", 0.0, null, null);              // the samurai faces the other way (+180)
	EntFireByHandle(m, "SetDefaultAnimation", "sword_idle", 0.7, null, null);     // after laserseq_controller's "idle"
	EntFireByHandle(m, "SetAnimation", "sword_idle", 0.72, null, null);
	foreach (k, an in { OnCase01 = "sword_slash", OnCase02 = "sword_slam", OnCase03 = "sword_spin", OnCase04 = "sword_cross" })
		EntFire("laserseq_case_anim", "AddOutput", k + " laserseq_boss_m1:SetAnimation:" + an + ":0.02:-1", 0.0);
	EntFire("laserseq_boss_hitbox", "AddOutput", "OnBreak laserseq_boss_m1:SetAnimation:die:0.02:-1", 0.0);
	EntFire("laserseq_boss_hitbox", "AddOutput", "OnBreak laserseq_boss_m1:SetDefaultAnimation:die:0.12:-1", 0.0);
	// its lasers: laserseq_case picks high / low; now also \ and / (PickRandom takes every case that has an output)
	EntFire("laserseq_case", "AddOutput", "OnCase03 extreme_timer:RunScriptCode:ExDiagLaser(-1):0.01:-1", 0.0);
	EntFire("laserseq_case", "AddOutput", "OnCase04 extreme_timer:RunScriptCode:ExDiagLaser(1):0.01:-1", 0.0);
}

// ---- the RTV ending (ported from ze_simpsons_escape_extreme v3, its black room is west of the map) ----
// extreme_rtv_trigger (where trigger_win is) -> ExRtvStart(): message, everybody is teleported at 5 s
// (humans -> rtv_tpd on the box, zombies -> rtv_tpd2 in the cage), rtv_init at 8 s runs the RTV stage as it was:
// rtv_windetect turns on at 117.5 s -> ExRtvWin(), rtv_nuke kills the cage at 125 s.
function ExRtvStart()
{
	if (RTV_ON || !EXTREME_ON)
		return;
	RTV_ON = true;
	EXB_DMG_ON = false;
	EXHOLE_TOK++;
	EntFire("thanks_timer", "RunScriptCode", "MapSay(43)", 2.0);
	EntFire("rtv_is_open_btw", "PlaySound", "", 1.0);
	ExMusicStop();
	foreach (d in [0.0, 5.0, 8.5, 12.0])                // again later in case a delayed song still starts
		ExLater("ExRtvMuteAll()", d);
	ExLater("ExRtvTeleport()", 5.0);
	EntFire("rtv_init", "Trigger", "", 8.0);
	ExLater("ExRtvTick()", 7.0);
}
// every song of the map goes quiet, only the RTV music plays
RTV_MUTE <- ["song1", "song2", "song3", "granite_christmas", "mini_song", "santa_truth", "westersand_bossintro",
             "westersand_bossmusic", "extra_music_start", "extra_music_ddstart", "extra_music_ddbattle", "extra_music_win",
             "extreme_music", "extreme_music2", "extreme_music3", "extreme_music4", "music_truth_win", "music_mini_win",
             "music_s1_final", "ex_boss_music", "ex_boss_music2"];
function ExRtvMuteAll()
{
	foreach (r in ["music_play1", "music_play2", "music_play3", "mini_song_timer", "santa_truth_loop"])
		EntFire(r, "CancelPending", "", 0.0);
	foreach (m in RTV_MUTE)
	{
		EntFire(m, "Volume", "0", 0.0);
		EntFire(m, "StopSound", "", 0.01);
		EntFire(m, "Kill", "", 0.05);                  // can't start later either (back at the next round)
	}
}
function ExRtvTeleport()
{
	local h = Entities.FindByName(null, "rtv_tpd");
	local z = Entities.FindByName(null, "rtv_tpd2");
	if (h == null || z == null)
		return;
	local p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null)
	{
		if (!p.IsValid() || p.GetHealth() <= 0)
			continue;
		local team = p.GetTeam();
		if (team == 3 && (p.GetOrigin() - h.GetOrigin()).Length() > 400.0)
		{
			p.SetOrigin(h.GetOrigin() + Vector(RandomFloat(-100.0, 100.0), RandomFloat(-100.0, 100.0), 8.0));
			p.SetVelocity(Vector(0, 0, 0));
		}
		else if (team == 2 && (p.GetOrigin() - z.GetOrigin()).Length() > 700.0)
		{
			p.SetOrigin(z.GetOrigin() + Vector(RandomFloat(-110.0, 110.0), RandomFloat(-420.0, 420.0), 8.0));
			p.SetVelocity(Vector(0, 0, 0));
		}
	}
}
// late humans and every zombie (re)spawn go to their place too, until the end
function ExRtvTick()
{
	if (!RTV_ON || RTV_WON)
		return;
	ExRtvTeleport();
	ExLater("ExRtvTick()", 1.0);
}
function ExRtvWin()
{
	if (!RTV_ON || RTV_WON)
		return;
	RTV_WON = true;
	EntFire("thanks_timer", "RunScriptCode", "MapSay(44)", 0.0);
	EntFire("mini_omg", "PlaySound", "", 0.0);
	EntFire("thanks_timer", "RunScriptCode", "MapSayWin()", 0.0);
	EntFire("manager", "CallScriptFunction", "DisplayServerWinChat", 0.5);
	EntFire("rtv_nuke", "Enable", "", 0.5);
	EntFire("manager", "CallScriptFunction", "KillAllT", 1.0);
}

// ---- falling donuts on the UFO elevator (-20 hp each) ----
// called a bit before the UFO starts; donuts only start when it really moves
function ExDonutWait()
{
	if (!EXTREME_ON || EXDN_ON)
		return;
	local ufo = Entities.FindByName(null, "s1_ufo");
	if (ufo == null)
		return;
	EXDN_Z0 = ufo.GetOrigin().z;
	EXDN_WAIT = Time();
	ExDonutWaitTick();
}
function ExDonutWaitTick()
{
	local ufo = Entities.FindByName(null, "s1_ufo");
	if (ufo == null || EXDN_ON || Time() - EXDN_WAIT > 40.0)
		return;
	if (ufo.GetOrigin().z > EXDN_Z0 + 2.0)
	{
		ExDonutStart();
		return;
	}
	ExLater("ExDonutWaitTick()", 0.2);
}
function ExDonutStart()
{
	if (!EXTREME_ON || EXDN_ON)
		return;
	EXDN_ON = true;
	EXDN_TOK++;
	ExDonutLoop(EXDN_TOK);
	ExDonutTick(EXDN_TOK);
	ExLater("ExDonutStop()", 45.0);
}
function ExDonutLoop(tok)
{
	if (!EXDN_ON || tok != EXDN_TOK)
		return;
	local mk = Entities.FindByName(null, "exdonut_maker");
	if (mk != null)
	{
		local ufo = Entities.FindByName(null, "s1_ufo");
		local z = (ufo != null ? ufo.GetOrigin().z : -257.0) + 1050.0;          // high above the UFO: they come out of the sky
		mk.SpawnEntityAtLocation(Vector(RandomFloat(1110.0, 1400.0), RandomFloat(-560.0, -256.0), z), Vector(0, RandomInt(0, 359), 0));
		EntFire("exdonut_mover*", "Open", "", 0.05);
	}
	ExLater("ExDonutLoop(" + tok + ")", RandomFloat(0.45, 0.75));
}
function ExDonutTick(tok)
{
	if (tok != EXDN_TOK)
		return;
	local ufo = Entities.FindByName(null, "s1_ufo");
	local top = ufo != null ? ufo.GetOrigin().z + 4.0 : -260.0;
	local e = null;
	local any = false;
	while ((e = Entities.FindByName(e, "exdonut_mover*")) != null)
	{
		any = true;
		if (e.GetOrigin().z < top)
			EntFireByHandle(e, "Kill", "", 0.0, null, null);            // hit the UFO: gone (with the hurt and the model)
	}
	if (EXDN_ON || any)
		ExLater("ExDonutTick(" + tok + ")", 0.1);
}
function ExDonutStop()
{
	EXDN_ON = false;
}

// "self" isn't there when the script runs another way, so find the timer by name instead
EXTREME_TIMER <- ("self" in this && self != null) ? self : Entities.FindByName(null, "extreme_timer");

if (EXTREME_ON)
{
	// a bit later than santa_mode.nut, so a santa round is known already
	if (EXTREME_TIMER != null)
		EntFireByHandle(EXTREME_TIMER, "RunScriptCode", "ExtremeStart()", 0.1, null, null);
	else
		ExtremeStart();
}
else
	ExtremeReset();
