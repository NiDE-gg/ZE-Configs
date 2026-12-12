// ============================================================
// talon/talon_main.nut - entry point. Map: logic_script "talon_main",
// vscripts "talon/talon_main.nut". Runs again on every round restart
// (CS:S recreates map entities), so everything below must be re-entrant.
// ============================================================

if (!("Talon" in getroottable())) ::Talon <- {}
// Debug logging: on for the development map, off for a release BSP (ze_*: 64 players, ~17 creatures - critic
// 2026-10-10). Set once per map: script Talon.DEBUG = true / false holds for the rest of the map.
if (!("DEBUG" in Talon)) ::Talon.DEBUG <- GetMapName().find("ze_") == null

// The map's DATA name (talon/maps/<data>.nut, _route, _field, _ground, _cine, _probe): the release BSP
// ze_wyrmspire_a2 - and any later ze_wyrmspire_* - reads the development map's files (wyrmspire_talon), so a
// rename needs no copies and every rebake serves both. Prefix -> data name; add a line for another map.
::Talon.MAP_ALIASES <- { ze_wyrmspire = "wyrmspire_talon", wyrmspire_talon = "wyrmspire_talon" }   // (any wyrmspire_talon* BSP: the prep's copy, a test compile)
::Talon.MapData <- function()
{
    local n = GetMapName()
    if (n.find("maps/") == 0) n = n.slice(5)
    if (n.len() > 4 && n.slice(n.len() - 4) == ".bsp") n = n.slice(0, n.len() - 4)
    foreach (pre, data in Talon.MAP_ALIASES) if (n.find(pre) == 0) return data
    return n
}
// The data files by their full names, for Mjolnir's autopacker: it packs a .nut written out whole, but can't
// follow a name built from pieces ("talon/maps/" + Talon.MapData() + "_route.nut" -> listed as unresolved, not
// packed). Not read by anything - it only has to be here. A new data file for the map: add it. (The _probe file is
// a debug tool and stays out of the release.)
::Talon.PACK_DATA <- [
    "talon/maps/wyrmspire_talon.nut",
    "talon/maps/wyrmspire_talon_route.nut",
    "talon/maps/wyrmspire_talon_field.nut",
    "talon/maps/wyrmspire_talon_ground.nut",
    "talon/maps/wyrmspire_talon_cine.nut"
]

// Tuning shared by every map. Map-specific values live in talon/maps/<map>.nut.
::Talon.Tuning <- {
    MOVE_MODE = "origin"        // "origin" (proven) | "velocity" (test: script Talon.Tuning.MOVE_MODE = "velocity")
    HITBOX_HEALTH = 100000
    RETREAT_WINDOW = 6.0        // seconds of damage that count toward the drive-off threshold

    // --- flight model (body.nut) ---
    DRAGON_SPEED_SCALE = 1.25   // the guardian dragons fly this much faster than SPEED_SCALE (mapper 2026-10-11)
    SPEED_SCALE = 1.5           // overall flight speed multiplier (live: script Talon.Tuning.SPEED_SCALE = 1.2)
                                // speeds below are at scale 1.0
    G = 520.0                   // energy trade: climbing costs / diving gains speed
    G_TURN = 600.0              // turn rate = G_TURN * tan(bank) / speed
    CRUISE_SPEED = 430.0        // level flapping settles here
    SPRINT_SPEED = 720.0        // urgency 1 (retreat)
    ENTER_SPEED = 600.0
    MIN_SPEED = 200.0
    STALL_SPEED = 260.0         // below this: no climbing
    MAX_SPEED = 1000.0
    FLAP_THRUST = 260.0         // average flapping thrust (u/s^2)
    GLIDE_DRAG = 0.00028        // ~1/5 of flapping drag: glides settle at a shallow sink
    GLIDE_SLOPE = 5.0           // deg, normal glide descent
    MAX_CLIMB_ANGLE = 16.0
    MAX_DIVE_FLAP = 20.0
    MAX_DIVE_GLIDE = 40.0
    PITCH_RATE = 30.0           // deg/s change of flight path angle
    BANK_PER_DEG = 0.6          // bank per degree of heading error
    MAX_BANK = 42.0
    BANK_RATE = 60.0            // deg/s roll in / roll out
    ROLL_VISUAL = 0.45          // share of the bank applied as model roll (bank clips add their own)
    LOOKAHEAD_SECONDS = 2.0     // forward feelers: this much travel ahead (tall spires need time to turn round)
    WALL_MARGIN = 250.0         // soft keep-inside distance from Talon.Map bounds
    AIRBRAKE = 2.5              // drag multiplier while dodging a wall above cruise speed
    WALL_TURN_BOOST = 1.7       // dodging a wall: roll rate and turn rate x this (wings flared)
    CLIMB_OVER_CLEAR = 300.0    // feelers: climb over an obstacle only if this much higher is clear
    HOLD_MAX_DIVE = 16.0        // attack approach: steepest descent (deg)
    HOLD_AIRBRAKE = 6.0         // attack approach: drag multiplier above cruise
    WANDER_SIDE = 380.0         // slow sideways drift off the straight line to a node
    WANDER_UP = 140.0

    // --- wings (26-frame flap clips, measured: wings top at ~0.6, downstroke 0.6 -> 1.0) ---
    BEAT_SECONDS = 1.0833
    BEAT_TOP = 0.6
    BEAT_THRUST_PEAK = 0.8
    BEAT_PULSE = 0.85           // thrust surge per downstroke (0 = smooth)
    HEAVE = 10.0                // units the body bobs per wingbeat
    FLAP_CLIMB_DZ = 220.0       // flap when the target is this much higher
    FLAP_BELOW = 0.8           // flap when slower than cruise * this
    GLIDE_MAX_SECONDS = 11.0
    MIN_BEATS = 2

    // --- patrol pacing (brain.nut) ---
    NODE_REACHED = 350.0        // entry/exit arrival
    NODE_SWITCH = 650.0         // patrol: pick the next node this early (curved legs)
    NODE_MIN_HOP = 900.0
    NODE_MAX_HOP = 3200.0
    NODE_MAX_TURN = 110.0       // next node must be within this heading change (falls back if none)
    ORBIT_CHANCE = 0.2
    ORBIT_MIN_SECONDS = 8.0
    ORBIT_MAX_SECONDS = 14.0
    ORBIT_MIN_RADIUS = 550.0
    ORBIT_MAX_RADIUS = 800.0
    ORBIT_CLIMB = 35.0          // u/s drift up while circling
    SOAR_CLIMB_ANGLE = 7.0      // gliding climb allowed while circling (soaring)
    THERMAL_LIFT = 135.0         // u/s^2 of rising air while soaring: climbs without flapping
    SOAR_FOR_DZ = 450.0         // next node this much higher: usually circle up to it
    SOAR_CHANCE = 0.7
    SOAR_MAX_SECONDS = 22.0

    // --- attacks: director limits ---
    TARGET_COOLDOWN = 12.0      // a player can't be picked again for this long
    ATTACK_RANGE = 4000.0
    // hunting patrol (brain.nut PickNextNode / HuntNode): the next patrol point is mostly near a living human
    HUNT_PATROL = true
    HUNT_SHARE = 1.0            // share of patrol picks that hunt (else: the map's sky nodes, roaming)... (0.75 until 2026-10-29:
                                // the 10-28 demo's wyverns patrolled 2-4 km away - 64% of picks were the high, far sky nodes)
    HUNT_SHARE_RELAX = 0.8      // ...in a breather (they drift off) (0.3 until 2026-10-29)
    HUNT_MIN = 800.0            // that far (2D) from the human... (1500 / 3200 until 2026-10-29)
    HUNT_MAX = 1800.0
    HUNT_HEIGHT_MIN = 500.0     // ...this much over TERRAIN_CLEARANCE above the ground there
    HUNT_HEIGHT_MAX = 1100.0
    HUNT_FIELD_MIN = 400.0      // (maps with a clearance field: at least this much room there)
    HUNT_ABOVE_HUMAN_MIN = 300.0    // a hunt point this high over the human it hunts... (2026-10-29; MAX 0 = the old rule:
    HUNT_ABOVE_HUMAN_MAX = 700.0    // ...TERRAIN_CLEARANCE + HUNT_HEIGHT over the ground under the point)
    HUNT_GROUND_ABOVE_MAX = 800.0   // ...and (8 of 12 tries) not over ground more than this above them (a mesa over their canyon)
    // escort patrol (mapper 2026-10-29): no hunt point fits -> a point over the group (OverheadNode) instead of the
    // map's far sky nodes: within ESCORT_RADIUS (2D) of a random human, ESCORT_ABOVE over them (at least the normal
    // clearance over the ground there), lifted up to ESCORT_LIFT for room; patrol points ESCORT_SPREAD apart
    ESCORT_PATROL = true
    ESCORT_RADIUS = 500.0
    ESCORT_ABOVE_MIN = 300.0
    ESCORT_ABOVE_MAX = 700.0
    ESCORT_LIFT = 1200.0
    ESCORT_SPREAD = 800.0
    HUNT_LIFT_MAX = 600.0       // ...too little: lifted up to this much (in HUNT_LIFT_STEP steps) instead of refused (2026-10-29;
    HUNT_LIFT_STEP = 200.0      // 0 = refused as before)
    // patrol near the humans (mapper 2026-10-10; route-mode sims had the median patrolling wyvern 3900-5450 from the
    // nearest human): hunt points lead the human, roaming stays near the group, far legs are re-planned
    HUNT_LEAD = 4.0             // a hunt point circles where the human will be this many s ahead (their velocity)...
    HUNT_LEAD_MAX = 1500.0      // ...at most this far ahead
    ROAM_NEAR = 5000.0          // after the release, roaming picks only sky nodes within this (2D) of a living human
    HUNT_REPLAN_FAR = 5000.0    // a patrol leg / timed circle whose point is farther than this from every human...
    HUNT_REPLAN_EVERY = 2.0     // ...is re-planned (checked this often)
    PATROL_STUCK_SECONDS = 20.0 // a patrol leg / ridge climb that gets no closer (300) for this long is given up...
    PATROL_TRAPPED_AFTER = 3    // no headway to this many points in a row: trapped - it leaves (offscreen) and re-enters...
    PATROL_TRAPPED_UNSEEN = 4000.0  // ...only while no human is within this (2D): never vanishing in front of anyone
    PATROL_SPREAD = 1500.0      // a new patrol point keeps this far (2D) from the other wyverns' points (no bunching)
    ENTRY_NEAREST = 2           // after the release a wyvern enters by one of the entries this many nearest the humans
    ATTACK_SPREAD_RADIUS = 800.0 // targets: preferably nobody another creature is already attacking (nor this near one)
    ATTACK_FRONT_WEIGHT = 3.0   // ...weighted toward humans who have the creature in front of them...
    ATTACK_FRONT_ANGLE = 60.0   // ...within this of their view (2D, half angle)
    ATTACK_STRAGGLER_WEIGHT = 2.0   // ...x this toward a straggler: nobody else within GROUP_RADIUS (mapper 2026-10-14)...
    ATTACK_CAMPER_WEIGHT = 2.0      // ...x this toward a camper: within DUGIN_RADIUS for ATTACK_CAMPER_SECONDS
    ATTACK_CAMPER_SECONDS = 20
    ATTACK_FRONTRUNNER_WEIGHT = 1.3 // ...and toward a front-runner: this far or more ahead of the humans' median route
                                    // (2.0 cost ~40% of the grabs - the attacks went up front instead; mapper chose 1.3)
    ATTACK_FRONT_GAP = 1000.0       // progress (rushing ahead / holding the next door) - mapper 2026-10-14
    // adaptive difficulty (mapper 2026-10-14): after each real round the wyverns' aggression steps up or down a level -
    // up when the humans won and the creatures killed fewer than ADAPT_EASY_DEATHS per 10 humans, down when the
    // humans lost and the creatures killed ADAPT_HARD_DEATHS or more; otherwise it stays. Level L: attack cooldowns /
    // (1 + L x ADAPT_STEP), attackers at once x (1 + L x ADAPT_STEP). From 0 at each map.
    FEATURE_ADAPTIVE = true
    ADAPT_STEP = 0.1
    ADAPT_MAX = 3
    ADAPT_MIN = -2
    ADAPT_EASY_DEATHS = 1.0
    ADAPT_HARD_DEATHS = 3.0
    ADAPT_MIN_ROUND = 90.0      // a round counts only after this long with the zombies out...
    ADAPT_MIN_HUMANS = 8        // ...and this many humans at most alive at once (warmup / empty server: no step)
    ATTACK_BEHIND_SCREECH = true // an attack begun from behind its target screeches first (a fair warning)...
    ATTACK_BEHIND_ANGLE = 110.0 // ...behind = more than this off the target's view (2D)
    PERCH_EXIT_UP = 1500.0      // a perch's way out (round start): open sky this far above it...
    PERCH_EXIT_OUT = 1500.0     // ...and clear climbing lines this far out...
    PERCH_EXIT_RISE = 400.0     // ...rising this much...
    PERCH_EXIT_CLEAR = 250.0    // ...with this much room along them (from 40% out)...
    PERCH_EXIT_MIN_OPEN = 3     // ...in at least this many of 12 directions (clearance field); else never used
    PATROL_STUCK_NOHUNT = 10.0  // ...and the next picks are the map's checked sky nodes (near the humans) this long
    ATTACK_FIRST_MIN = 5.0      // after entering, first attack window
    ATTACK_FIRST_MAX = 10.0
    ATTACK_COOLDOWN_MIN = 10.0  // per wyvern, after an attack
    ATTACK_COOLDOWN_MAX = 18.0
    ATTACK_RETRY = 2.0          // denied / no target: ask again after this
    ATTACK_FAIL_MEMORY = 8.0    // an attack that found no line / spot on a target isn't searched again for this long
    RETREAT_CLIMB_COST = 4.0    // retreat exit choice: units of distance-from-humans one unit of ridge climb costs
    RETREAT_AVOID_OFF = 2500.0  // retreat: feelers off this close (2D) to the exit (the map's walls are in the way)

    // --- STRAFE (breath run) ---
    RUN_LEAD = 800.0            // line start this far before the target's spot
    RUN_EXIT = 700.0            // line end this far past it
    LINEUP_DIST = 800.0         // line-up point behind the start
    LINEUP_EXTRA_HEIGHT = 150.0
    LINEUP_LATERAL = 250.0      // run starts only within this distance of the line...
    LINEUP_HEADING = 35.0       // ...and heading within this many degrees of it
    LINEUP_LATEST_BEFORE_TARGET = 300.0  // may still join the line until this far before the target spot
    LINEUP_URGENCY = 0.0         // cruise while lining up (faster ruins the turns onto the line)
    RUN_HEIGHT = 380.0          // above the target's ground...
    RUN_MAX_HEIGHT = 1300.0     // ...raised up to this for line-up airspace (canyons); higher = no strafe there
    RUN_URGENCY = 0.8         // sprint on the run (wings beating)
    RUN_CARROT = 500.0          // steer at a point this far ahead on the line (minimum)
    RUN_CARROT_PER_SPEED = 0.8  // ...or speed x this, whichever is larger
    RUN_ACCEL_SHARE = 0.4       // run speeds up from cruise to full sprint over this share of the line
    RUN_FIT_MARGIN = 300.0      // line-up/start this far inside the room bounds
    RUN_END_MARGIN = 700.0          // end needs room for the cruise turn after the run (~500 at 1.5x speed)
    STRAFE_TIMEOUT = 30.0
    RECOVER_SECONDS = 3.0
    BREATH_EARLY = 150.0        // start fire this far before the line start
    BREATH_STOP_BEFORE_END = 250.0
    BREATH_REACH = 260.0        // fire lands this far ahead of the body
    BREATH_RADIUS = 150.0
    BREATH_MAX_LATERAL = 300.0  // fire only while on the telegraphed line
    BREATH_MAX_HEADING = 30.0
    BREATH_DPS = 60.0
    // the damage is the visible flame (wyvern/breathstream.nut): a cone from the mouth attachment along its facing
    WYVERN_STREAM_LENGTH = 900.0    // flame length when particle_reach.nut has no measure (talon_particles.py reads the .pcf)
    DRAGON_STREAM_LENGTH = 900.0
    STREAM_RADIUS_MOUTH = 30.0  // cone radius at the lips...
    STREAM_RADIUS_TIP = 110.0   // ...and at the flame's end (x the dragon's DRAGON_BREATH_SCALE)
    WYVERN_SNOUT_PITCH = 25.0   // fallback without attachment angles (the mock): rest-pose snout this far below the heading
    DRAGON_SNOUT_PITCH = 34.0
    GROUND_SNOUT_PITCH = 8.0    // ...and a breath standing on the ground (the head comes up to breathe)
    STRAFE_FLAME_LAND = 0.7     // strafe fire pass: wings spread, nose down (visual) until the flame meets the target's
                                // ground at this share of its length (breathstream.nut AimFlameAt)...
    STRAFE_NOSE_MAX = 25.0      // ...at most this far nose-down
    NOSE_DOWN_RATE = 40.0       // deg/s the nose-down eases in / out
    PATCH_SPACING = 140.0
    PATCH_LIFE = 4.0
    PATCH_FIRE_OVERLAP = 1.0    // the env_fire burns this much longer than the patch (its loop stops first)
    PATCH_RADIUS = 90.0
    PATCH_DPS = 20.0
    BREATH_DAMAGE_CAP = 50.0    // one attack's fire (stream + patches, or one ground breath) takes at most this from a player
    PATCH_FIRE_SIZE = 96
    FIRE_TICK = 0.1
    MOUTH_FWD = 170.0           // mouth offset from the origin (feet) - tune visually
    MOUTH_UP = 100.0

    // --- audio (core/sound.nut; carry distance per kind lives in Talon.Sound.Kinds) ---
    VOICE_PITCH_MIN = 92        // each wyvern gets its own voice pitch in this range
    VOICE_PITCH_MAX = 106
    CALL_MIN_SECONDS = 14.0     // patrol roars per wyvern...
    CALL_MAX_SECONDS = 30.0
    CALL_SPACING = 5.0          // ...but never closer than this across all wyverns
    CALL_SCREAM_CHANCE = 0.15
    WINGS_RETRIGGER = 6.5
    PAIN_BURST_DAMAGE = 150     // damage within 1 s that makes it cry out
    PAIN_COOLDOWN = 3.5
    MELEE_ROAR_CHANCE = 0.35
    PURR_CHANCE = 0.3
    PATCH_SOUND_EVERY = 4       // (unused: patch loops removed 2026-10-05)
    PATCH_SOUND_VOLUME = 0.6

    // --- PERCH (approach + land + maul + takeoff) ---
    PERCH_RANGE = 1600.0        // perch must be this close to the target
    PERCH_FINAL = 900.0         // straight final approach length
    PERCH_URGENCY = 0.4         // swoop speed on the straight final (before the flare)
    PERCH_APPROACH_TIMEOUT = 35.0
    LAND_HOVER = 100.0          // final aims this high above the perch (land clip root starts ~130 up)
    APPROACH_SLOPE = 0.25       // glide slope on the final (rise per unit)
    TOUCHDOWN_DIST = 220.0
    PERCH_FLARE_DIST = 700.0    // start the landing flare this close to the perch
    PERCH_FLARE_URGENCY = -0.7
    PERCH_DESCEND_MARGIN = 300.0  // higher than line-up height + this: spiral down first
    PERCH_DESCEND_RADIUS = 650.0
    DESCEND_MAX_DIVE = 28.0     // spiral-down steepness (the attack approach itself stays at HOLD_MAX_DIVE)
    PERCH_BREATH_DROP = 1300.0  // breath-only perches (roam 0) burn targets up to this far below
    PERCH_BREATH_RANGE = 1300.0 // ...and this far out
    LAND_SLIDE = 0.45           // seconds to slide the last bit onto the perch
    MAUL_MIN_SECONDS = 14.0
    MAUL_MAX_SECONDS = 22.0
    MAUL_REACH = 450.0          // targets up to roam + this from the perch
    MAUL_HEIGHT_RANGE = 220.0
    MAUL_NO_TARGET_SECONDS = 7.0    // nobody to fight this long: idle life, then take off
    BITE_START_RANGE = 260.0
    SIDE_START_RANGE = 280.0
    TAIL_START_RANGE = 480.0
    TAIL_ARC_FROM = 100.0       // target this far round (deg) and inside TAIL_START_RANGE: tail swipe
    LONG_BREATH_FROM = 0.5      // long breath beyond this share of breath range (or 2+ humans in the cone)
    BITE_DAMAGE = 50            // mapper 2026-10-04: melee needed more (breath is fine)
    CLAW_DAMAGE = 40
    TAIL_DAMAGE = 55
    GROUND_BREATH_RANGE = 750.0
    GROUND_BREATH_ARC = 18.0
    GROUND_BREATH_DPS = 50.0
    GROUND_BREATH_CHANCE = 0.5
    GROUND_BREATH_COOLDOWN = 6.0
    WALK_GROUND_SPEED = 221.0   // measured from walk_forward root travel
    RUN_GROUND_SPEED = 520.0    // measured from run_forward root travel
    GROUND_ACCEL = 1800.0       // u/s^2: run -> stop in ~0.3 s instead of one tick
    MOUTH_UP_GROUND = 80.0
    TAKEOFF_RISE = 315.0        // measured: takeoff root rise
    TAKEOFF_FAST_RISE = 283.0
    TAKEOFF_SPEED = 320.0

    // --- FLINCH (reactions to burst damage; drive-off is separate) ---
    FLINCH_COOLDOWN = 6.0       // no stun-lock
    AIR_FLINCH_BURST = 250      // damage in 1 s -> stagger (rebalance_right, 1 s)
    AIR_FLINCH_HEAVY = 450      // -> heavy stagger (rebalance_left, 2.9 s)
    AIR_FLINCH_UPGRADE_WINDOW = 0.8  // a short stagger becomes heavy if the burst reaches HEAVY this soon
    AIR_FLINCH_SPEED_KEEP = 0.8
    AIR_FLINCH_BANK = 25.0
    AIR_FLINCH_DIP = 6.0
    STRAFE_INTERRUPT_BURST = 350  // during a strafe: this much in 1 s aborts the run
    GROUND_FLINCH_BURST = 250   // grounded: hit react (cancels the current act)
    GUARD_TRIGGER = 200         // grounded: damage in 2 s that may make it guard
    GUARD_CHANCE = 0.5
    GUARD_COOLDOWN = 14.0       // at most one guard this often
    GUARD_FACTOR = 0.5          // while guarding, this share of damage counts toward the drive-off

    // --- GRAB (swoop, carry, drop) ---
    GRAB_MAX_ACTIVE = 1
    GRAB_PROTECT_LAST = 2       // no grabs at all when this few humans (or fewer) are alive (rounds that started with > 4)
    LETHAL_PROTECT_LAST = 4     // no lethal drops when this few humans (or fewer) are alive (rounds that started with > 6)
    GRAB_LOS_GRACE = 0.3        // dive aborts after losing sight of the target this long
    GRAB_LONE_RADIUS = 500.0    // no other human this close to the target
    // route-aware drops (core/route.nut; maps with a route file): never forward along the round (mapper 2026-10-07)
    ROUTE_NEAR = 900.0          // a spot is ON the route within this (2D + 2 x height difference) of a painted point
    ROUTE_BACK_MIN = 1500.0     // survivable route drops land this far...
    ROUTE_BACK_MAX = 4000.0     // ...to this far BACK along the route ("a short way back")
    ROUTE_SURROUND_NEAR = 2500.0 // an off-route drop is judged by the route part within this
    ROUTE_AMBIG = 250.0         // a spot is ambiguous with readings this close to the nearest point's distance...
    ROUTE_AMBIG_GAP = 1500.0    // ...that are more than this apart in progress (core/route.nut; critic r4 H2)
    DROP_AHEAD_NEAR = 400.0     // NEVER forward: no route part within this of a drop's landing may be ahead of the human
    HOLD_BOUND_SLACK = 1500.0  // nobody is past the first closed hold's progress + this (twin lanes, painting offsets)
    ROUTE_BACK_SHARE = 0.65     // survivable: back along the route this often, else an off-route spot (when both fit)
    ROUTE_DROP_HEIGHT = 110.0   // release height over a route drop point
    GUARDIAN_DEFEAT_FOR_GOOD = true // a guardian driven off is defeated: relay_guardian_N, never returns (false: it
                                // returns after DRAGON_RETURN_SECONDS, no relay - the old behaviour)
    CINE_BARS_IN = 1.5          // letterbox bars in over this many s (core/cine.nut)...
    CINE_BARS_OUT = 1.0         // ...and out
    CINE_ANGLE_DEADBAND = 3.0   // recording: a shot within this (yaw AND pitch, deg) of the last kept angle keeps it (hand jitter)
    CINE_DEFAULT_TIME = 3.0     // Talon.Cine.Mark() without a time: this many s after the previous shot
    CINE_EASE = 1.2             // the camera eases out of / into a stop (the ends, holds) over this many s
    CINE_SHARED_CAMERA = true   // one point_viewcontrol for everyone, Enable / Disable per player (false: one per player)
    CINE_FL_FROZEN = 64         // FL_FROZEN on this engine branch (1<<6; FL_FAKECLIENT is 512 here) - the intro's lock
    CINE_DRAKE_ON = true        // Drake's arrival cinematic (with two recorded "drake" shots: far + arena floor)
    CINE_DRAKE_FAR_AIM = 0.35   // the far shot aims this share of the way along his first leg (0 = at his spawn)
    CINE_DRAKE_FAR_MAX = 2.5    // the far shot: until he has passed over the arena centre, or this long at most (6 until 2026-10-11)
    CINE_DRAKE_SHORT = true     // the short arrival (mapper 2026-10-11): far (right to left) -> ~1 s behind him -> the drop
    CINE_DRAKE_BACK_MAX = 1.0   // ...the back-cam this long...
    CINE_DRAKE_FLY_SCALE = 1.6  // ...his fly-in this much faster while it plays (DRAKE_ENTRY_SPEED x this)...
    CINE_DRAKE_FADE_IN = 0.5    // ...in from black at the start (the end fades as CINE_END_FADE)
    CINE_DRAKE_BACK_DIST = 420.0 // the back-cam: this far behind his origin...
    CINE_DRAKE_BACK_UP = 260.0  // ...this high above it...
    CINE_DRAKE_BACK_PITCH = 12.0 // ...looking this far down, along his heading
    CINE_DRAKE_LOOK_UP = 150.0  // the floor shot looks at this point above his origin (his body)...
    CINE_DRAKE_PAN = 4.0        // ...turning toward it this fast (1/s; higher = tighter follow)
    CINE_DRAKE_FIGHT_DELAY = 1.0 // his first attack waits this long after the views come back
    CINE_DRAKE_MAX = 10.0       // the cinematic runs this long, its end fade included (90 until 2026-10-11, 8 until 2026-10-12):
                                // the drop shot takes up the rest - he hangs over the arena, then plunges (CINE_DRAKE_PLUNGE)
    CINE_DRAKE_PLUNGE = 2.5     // the plunge itself (the drop shot's last s before the touchdown)...
    CINE_DRAKE_CLIMB = 260.0    // ...before it he climbs, wings beating, at this speed (u/s) - never hangs still (mapper 2026-10-12)
    DRAKE_PHASE1_LEAD = 1.0     // relay_drake_phase1 fires this long before his touchdown (mapper 2026-10-12: the music late)
    CINE_HIDEHUD = 0            // m_iHideHUD bits set while watching (4 = HIDEHUD_ALL; 0 = the HUD stays - mapper 2026-10-12 live)
    CINE_MUSIC = "music_journey"          // ambient_generic: PlaySound as the intro starts ("" = none)
    CINE_FADE_IN = 2.0          // the intro fades in from black over this many s (0 = no fade)
    CINE_FILM_MATERIAL = "effects/shaders/mj_cinematic"   // the always-on film pass (script overlay), set on each spawning player
    CINE_END_FADE = 1.0         // at the end: to black over this many s, the views handed back, then in from black as long
    // the intro's cues, in seconds from its start (timed to music_journey, mapper 2026-10-10)
    CINE_INTRO_TITLE = "WyrmSpire"  // the title text (game_text for now; "" = none)...
    CINE_INTRO_TITLE_AT = 43.0  // ...the title card from here (9.5 s: ends at 52.5, as the fade to black starts):
    CINE_INTRO_BARS_OUT_AT = 50.0 // the letterbox eases out from here to the end of the camera move
    CINE_FLYBY_COUNT = 3        // the money shot: this many wyverns fly in from above the view, toward the camera...
    CINE_FLYBY_AT = 30.9        // ...starting here, above the frame (in the picture ~32 s: the money shot)...
    CINE_FLYBY_PASS = 4.5       // ...passing over the lens this long after...
    CINE_FLYBY_OUT = 1.5        // ...and out behind the camera in this long
    CINE_FLYBY_STAGGER = 0.4    // one after another, this far apart...
    CINE_FLYBY_SPREAD = 320.0   // ...this far apart sideways at the pass
    CINE_FLYBY_CLEAR = 380.0    // never closer to the camera than this (no clipping)
    CINE_FLYBY_START_DIST = 2600.0 // they start this far ahead of the camera...
    CINE_FLYBY_ABOVE = 0.85     // ...this much higher per unit ahead (above the frame's top edge)
    CINE_FLYBY_EXIT_DIST = 1600.0 // they leave this far behind the camera
    CINE_FLYBY_SWOOP_AT = 0.35  // the swoop into the picture: this share of the way to the pass...
    CINE_FLYBY_SWOOP_DIST = 1900.0 // ...this far in front of the camera...
    CINE_FLYBY_SWOOP_UP = 0.18  // ...this high in the frame (per unit ahead; ~10 deg: upper middle of the letterbox)
    CINE_TITLE_Y = -1           // game_text position (-1 = centred)
    CINE_TITLE_COLOR = "255 235 200"
    CINE_TITLE_FADE = 0.5       // its fade in / out
    CINE_TITLE_CHANNEL = 4      // game_text channel (Drake's health bar uses 3)
    CINE_TITLE_MATERIAL = "talon/title_card"   // the title card (script overlay)
    // the humans' items (core/items.nut, mapper 2026-10-09): uses per round / cooldown per item weapon, then each
    ITEM_USES = { heal = 2, horn = 2, flare = 3, harpoon = 3, veil = 2, ward = 2, sandstorm = 3, quicksand = 2, barricade = 2, ammo = 3 }
    ITEM_COOLDOWN = { heal = 60.0, horn = 45.0, flare = 40.0, harpoon = 30.0, veil = 50.0, ward = 45.0, sandstorm = 30.0,
                      quicksand = 40.0, barricade = 60.0, ammo = 60.0 }
    ITEM_FX = { heal = "talon_item_heal", heal_player = "talon_item_heal_player", horn = "talon_item_horn",
                flare = "talon_item_flare", harpoon_trail = "talon_item_harpoon_trail", harpoon_hit = "talon_item_harpoon_hit",
                veil = "talon_item_veil", ward = "talon_item_ward", sandstorm = "talon_item_sandstorm",
                quicksand = "talon_item_quicksand", barricade = "talon_item_barricade", barricade_push = "talon_item_barricade_push",
                ammo = "talon_item_ammo", seal_reflect = "talon_seal_reflect", seal_fireball = "talon_seal_fireball",
                seal_fizzle = "talon_seal_fizzle" }
    // the items' sounds: stock HL2 / CS:S one-shots (checked: no loop markers), played at the user when an item fires
    // ("" / missing = none; the weapons' own sounds play anyway). Precached at load.
    ITEM_SOUNDS = { heal = "items/medshot4.wav", horn = "ambient/machines/train_horn_2.wav",
                    flare = "weapons/flaregun/fire.wav", harpoon = "weapons/crossbow/fire1.wav",
                    harpoon_hit = "weapons/crossbow/hit1.wav", veil = "ambient/wind/wind_gust_2.wav",
                    ward = "items/suitchargeok1.wav", sandstorm = "ambient/wind/wind_gust_10.wav",
                    quicksand = "physics/surfaces/sand_impact_bullet3.wav",
                    barricade = "ambient/explosions/explode_1.wav", ammo = "items/ammo_pickup.wav",
                    seal = "weapons/physcannon/superphys_launch1.wav", seal_dud = "weapons/physcannon/physcannon_dryfire.wav" }
    ITEM_NEAR_PRESSER = 160.0   // an item weapon this near the presser counts as theirs when nothing else says whose it is (server, 2026-10-11)
    ITEM_UNLIMITED = true       // no use limit on the items, only the cooldown (mapper 2026-10-11; the seals keep one use)
    ITEM_INFO_EVERY = 0.5       // a new holder of an item weapon is told what it does (looked at this often)
    // the items' effects on zombies (mapper 2026-10-10)
    ITEM_HORN_ZOMBIE_RADIUS = 500.0 // Signal Horn: zombies this near are pushed away...
    ITEM_HORN_PUSH = 450.0      // ...this fast...
    ITEM_HORN_SLOW = 0.7        // ...and slowed to this...
    ITEM_HORN_SLOW_SECONDS = 2.0 // ...this long
    ITEM_FLARE_HIT = 40.0       // Flare Gun: a zombie this near its flight path is hit...
    ITEM_FLARE_BURN = 3.0       // ...set on fire this long...
    ITEM_FLARE_KNOCK = 450.0    // ...and knocked back this hard
    ITEM_FLARE_GLARE_RADIUS = 400.0 // the landed flare dazzles zombies this near...
    ITEM_FLARE_GLARE_ANGLE = 60.0 // ...looking within this of it (deg)...
    ITEM_FLARE_GLARE_SECONDS = 1.5 // ...a white flash this long (their screen only)
    ITEM_HARPOON_RADIUS_ZOMBIE = 40.0 // Harpoon: a zombie within this of the crosshair line (+ half the aim slack)...
    ITEM_HARPOON_PIN = 1.5      // ...is held in place this long
    ITEM_VEIL_SLOW = 0.8        // Sand Veil: zombies inside move at this...
    ITEM_VEIL_TINT_COLOR = "200 165 105" // ...and see their screen tinted this colour...
    ITEM_VEIL_TINT_ALPHA = 140  // ...this strongly while inside
    ITEM_ONESHOT_LIFE = 4.0     // one-shot item effects are removed after this many s
    ITEM_AIM_SLACK = 0.1        // aimed items forgive this much off the crosshair per unit of distance (~6 deg)
    ITEM_HEAL_SECONDS = 5.0     // Healing Spring: the ring lasts this long...
    ITEM_HEAL_RADIUS = 300.0
    ITEM_HEAL_EVERY = 0.5       // ...healing ITEM_HEAL_AMOUNT this often (+ putting out burning)
    ITEM_HEAL_AMOUNT = 20       // (8 until 2026-10-12) - 10 heals over the 5 s: 200 in all...
    ITEM_HEAL_MAX = 200         // ...up to this health (the map's maximum - over the normal 100; mapper 2026-10-12)
    ITEM_HORN_RADIUS = 1500.0   // Signal Horn: creatures this near break off...
    ITEM_HORN_SCARE = 6.0       // ...and hold off this long
    ITEM_FLARE_SPEED = 1400.0   // Flare Gun: thrown along the view...
    ITEM_FLARE_GRAVITY = 600.0
    ITEM_FLARE_FLIGHT = 3.0     // ...lands on whatever it hits, or after this long
    ITEM_FLARE_RADIUS = 3000.0  // wyverns this near the landed flare...
    ITEM_FLARE_LURE = 6.0       // ...circle it this long...
    ITEM_FLARE_CIRCLE = 450.0   // ...this wide...
    ITEM_FLARE_HEIGHT = 500.0   // ...this high over it
    ITEM_HARPOON_RANGE = 2500.0 // Harpoon: the creature under the crosshair within this...
    ITEM_HARPOON_RADIUS = 110.0 // ...hit within this of its body (+ the aim slack)...
    ITEM_HARPOON_RADIUS_DRAGON = 200.0
    ITEM_HARPOON_HOLD = 5.0     // ...can't attack this long (a guardian: its stun)
    ITEM_VEIL_RANGE = 900.0     // Sand Veil: at the aim point within this...
    ITEM_VEIL_RADIUS = 220.0    // ...a cloud this wide (2D)...
    ITEM_VEIL_SECONDS = 8.0
    ITEM_WARD_RADIUS = 200.0    // Fire Ward: the user + humans this near...
    ITEM_WARD_SECONDS = 6.0     // ...no fire damage this long
    ITEM_STORM_RANGE = 800.0    // Sandstorm: zombies within this...
    ITEM_STORM_HALF_ANGLE = 30.0 // ...this far off the view direction...
    ITEM_STORM_PUSH = 900.0     // ...blown back this fast...
    ITEM_STORM_LIFT = 250.0     // ...and up
    ITEM_QUICK_RANGE = 900.0    // Quicksand: at the aim point within this...
    ITEM_QUICK_RADIUS = 250.0   // ...a ring this wide...
    ITEM_QUICK_SLOW = 0.3       // ...slows zombies in it to this...
    ITEM_QUICK_SECONDS = 4.0    // ...this long
    ITEM_WALL_AHEAD = 120.0     // Barricade: this far in front of the user...
    ITEM_WALL_HALF_LENGTH = 200.0 // ...across the view (half its length)...
    ITEM_WALL_HALF_THICK = 32.0
    ITEM_WALL_HEIGHT = 200.0
    ITEM_WALL_PUSH = 400.0      // ...zombies shoved back out at this speed...
    ITEM_WALL_SECONDS = 15.0    // ...for this long
    ITEM_AMMO_SECONDS = 3.0     // Ammo Cache: infinite ammo (full magazine every tick, no reload) this long...
    ITEM_AMMO_RADIUS = 300.0    // ...for the user and humans this near (0 = the user only); the reserve...
    ITEM_PULL_TTL = 1.0         // a harpoon hit on a carrier asks for the set-down this long (unclaimed: forgotten)
    ITEM_AMMO_FILL = 200        // Ammo Cache: reserve ammo per weapon topped up to this
    ITEM_SEAL_REACH = 300.0     // seal: a fireball this near the holder, coming at them, goes back...
    ITEM_SEAL_AIM_Z = 150.0     // ...at Drake's body (this over his origin)...
    ITEM_SEAL_HIT = 260.0       // ...hits him within this...
    ITEM_AIM_DROP = 400.0       // an aimed item (veil, quicksand) looking at the sky: placed ahead where the ground is at most this below the feet
    ITEM_SEAL_DAMAGE_SHARE = 0.10 // ...for this share of his full health
    // breadcrumbs (core/crumbs.nut, mapper 2026-10-09): survivable grabs carry a human back to where THEY stood
    CRUMB_DROPS = true          // on: crumbs replace the hold / route drops (those stay as the fallback when off)
    CRUMB_TICK = 0.3            // the crumbs' check runs this often (0.1 = every director tick until 2026-10-29: server load)
    GUARD_ZONE_EVERY = 0.5      // each guardian counts the humans in its zone / on its tower top this often (was every 0.1 s)
    CRUMB_EVERY = 1.0           // a crumb every this many s per human (on the world, not carried, not in water)...
    CRUMB_RETRY = 2.0           // ...only under open sky (a trace straight up); no sky: try again this much later
    CRUMB_KEEP = 30.0           // the trail keeps this many s
    CRUMB_MIN_MOVE = 350.0      // a grab drop is at least this far from where the human stands now...
    CRUMB_OTHER_MAX = 1200.0    // ...if none of their own crumbs is: another human's crumb up to this far (not forward)
    CRUMB_BACK = 10.0           // a grab drop is the newest crumb at least this old (older ones if it fails the checks)
    CRUMB_SNAP_DIST = 300.0     // a survivable release farther than this from the crumb (or over a hurting fall): put back on it
    CRUMB_TELEPORT_SPEED = 6500.0   // moved faster than this between two Director ticks (0.1 s; above any run, fall or
                                // push - sv_maxvelocity is 3500 per axis) = a map teleport: the older crumbs are dropped
    // holds as drops (core/holds.nut; the map fires RunScriptCode Talon.Holds.Open(n) when hold_<n>_prop opens)
    HOLD_DROP_MIN_DIST = 600.0  // grabbed nearer the last opened hold than this: a route drop instead...
    HOLD_DROP_MAX_DIST = 5000.0 // ...or further than this (carry up to a limit; ~12 s at carrying speed)
    HOLD_DROP_HEIGHT = 110.0    // set down this low over the hold's floor
    CARRIED_NAME = "talon_carried"  // a carried human's targetname (anti-skip teleport filters; "" = names untouched)...
    CARRIED_NAME_HOLD = 1.5     // ...until this long after the release - and after landing on SOLID ground (the world, not a
                                // playerclip: core/holds.nut OnSolidGround)...
    CARRIED_NAME_MAX = 20.0     // ...but never longer than this after the release (a safety cap; 8 until 2026-10-11)
    GRAB_DROP_MIN = 600.0       // drop node distance from the target
    GRAB_DROP_MAX = 4500.0
    GRAB_LEAD = 1100.0          // dive line starts this far before the target
    GRAB_LINEUP_HEIGHT = 250.0
    GRAB_TIMEOUT = 25.0
    // line-up v2 (mapper 2026-10-14: more grabs - the replays lost half the attempts in the line-up, not the dive):
    // far off the line but flying at the target: the line is re-picked along that approach; the dive may start up to
    // LINEUP_LATEST_BEFORE_TARGET before the spot (was: only in the run's first 60%); a descent spiral gives the
    // line-up GRAB_AFTER_DESCENT more
    GRAB_LINEUP_V2 = true
    GRAB_AFTER_DESCENT = 10.0
    GRAB_MIN_OPEN_LINES = 3     // a grab only on a target with this many clear dive lines (of 8) - boxed in (1-2) they
                                // caught 9-15% and timed out descending, 3+ caught 29-47% (30 replays, 2026-10-14); 0 = off
    GRAB_APPROACH_CONE = 60.0   // "flying at the target": heading within this many degrees of it
    GRAB_ALARM_SLACK = 40.0     // a grab dive ignores the terrain alarm for ground up to the target's feet + this
    GRAB_LEARN_EXPLORE = false  // grablearn.nut: data collection - a random clear grab line (scratch sim copies only)
    GRAB_LEARN_LOG = false      // ...and log its features + outcome (GRABFEAT / GRABOUT)
    GRAB_NET = false            // play: the line the trained net rates best (wyvern/grabnet_weights.nut)
    GRAB_REANCHOR_EVERY = 0.5  // lining up on a moving target: the line is re-aimed this often...
    GRAB_REANCHOR_MOVE = 150.0  // ...when the predicted spot is this far from the current one...
    GRAB_REANCHOR_MAX_LEAD = 4.0 // ...predicting at most this many seconds ahead
    GRAB_DIVE_URGENCY = 0.7
    GRAB_DIVE_AGILITY = 2.0     // turn rate multiplier during the swoop (raptor strike); slowing down instead caught less
    GRAB_DIVE_MAX_SLOPE = 0.6   // the dive starts only if (height over the claws' line) <= this x (distance left to the target)
    GRAB_CATCH_DIST = 200.0    // claws (wyvern origin - CARRY_HANG) this close (2D) to the player = caught
    GRAB_CATCH_VERTICAL = 160.0 // ...and within this height
    SENSE_ON = true             // "sixth sense": the grab / sweep dive's target sees a brief flash (util.nut SixthSense)...
    SENSE_COLOR = "255 220 0"   // ...yellow...
    SENSE_ALPHA = 128           // ...at half opacity...
    SENSE_FADE = 0.4            // ...fading out over this long (s)
    GRAB_CROUCH_HEIGHT = 63.0  // crouch dodge: a target whose collision box is lower than this is crouched (CS:S 54 / 72)...
    GRAB_CROUCH_VERTICAL = 45.0 // ...and if it crouched within GRAB_CROUCH_READ, the claws must come this close (a pass goes over)
    GRAB_CROUCH_READ = 1.0      // crouched longer than this: the wyvern saw it coming - the normal window (0.5 until 10-08)
    // the dodge window (mapper 2026-10-14, with more grabs): the adrenaline flash comes when the claws are this long
    // out, and a crouch STARTED in the next this-long dodges (crouched before the flash = seen). 0 = the old rule
    // (flash at the dive's start, a crouch in the last GRAB_CROUCH_READ before contact)
    GRAB_DODGE_WINDOW = 1.5
    GRAB_SECOND_PASS = true     // a dodged grab comes round once more at the same player: a new scream, flash and window
    GRAB_SECOND_PASS_TIME = 12.0    // ...lined up again within this long, or it gives up (mapper 2026-10-14)
    GRAB_DODGE_REARM = 1.0     // still lining up this long after the window closed: re-armed (a new flash for the dive)
    GRAB_DODGE_SPEED = 1000.0   // the flash (and the earliest dive start) at GRAB_DODGE_WINDOW x this + GRAB_CATCH_DIST from
                                // the target: the dive's top speed (measured 994), so the claws need the whole window
    GRAB_LEAD_MODE = 0          // a grab dive leads its target by: 0 its smoothed velocity (below, as before), 1 the last 0.2 s velocity,
                                // 2 the net trained on real players (core/movepredict.nut) - up to GRAB_LEAD_MAX_LEARNED s
    GRAB_LEAD_MAX_LEARNED = 1.1
    GRAB_LEAD_MAX_SECONDS = 0.8 // lead the target's movement by up to this much time (ZE humans stop and start: a long lead overshoots)
    CATCH_BLEND = 0.25          // seconds to pull the caught player up to the claws
    GRAB_RELEASE_DAMAGE = 300   // damage within 2 s while carrying = it lets go (shoot-to-release)
    CARRY_HANG = 95.0           // player origin this far below the wyvern origin while carried
    CARRY_FORWARD = 30.0
    CARRY_URGENCY = -0.1        // a bit slower: it's carrying someone
    CARRY_LOW_UNTIL = 900.0     // survivable drops: carry low until this close to the drop
    CARRY_LOW_HEIGHT = 250.0
    CARRY_FULL_LOOKAHEAD = true // carrying: the flight floor uses the whole terrain look-ahead (climbs before rising ground)
    CARRY_TUCK_MAX = 72.0       // a blocked carry first lifts the player up to this far under the belly (+ climbs)...
    CARRY_TUCK_RATE = 60.0      // ...and lowers them back at this rate (u/s) once there is room
    CARRY_SAFE_FALL = 250.0     // a survivable drop lets go only with at most this fall under the player; out of time
                                // (CARRY_MAX_SECONDS) higher than this: set down at the nearest route point behind...
    CARRY_SETDOWN_REACH = 2500.0    // ...within this (2D) of the carrier (else the ground just ahead)...
    CARRY_SETDOWN_SECONDS = 12.0    // ...within this much more time, else let go regardless
    CARRY_STALL_MAX = 0.6       // blocked with a hurting fall below: the player is held in place this long while it climbs...
    CARRY_REJOIN = 0.4          // ...and pulled back under the claws over this long
    DROP_BOUNDS_MARGIN = 1000.0 // drop / set-down spots at least this far inside the flight bounds (reachable for a carrier)
    CARRY_ABSOLUTE_MAX = 45.0  // a survivable carry never lets go over a deadly fall before this (keeps searching)
    CARRY_SETDOWN_MAX_DROP = 1200.0 // the "ground just ahead" fallback only this far below the carrier (not a chasm floor)
    CARRY_FEELER = true         // carrying: one more look-ahead ray at the hanging player's height (walls the body clears)
    SHOT_SETDOWN_REACH = 2000.0 // shot while carrying over a chasm: set down at survivable ground within this...
    SHOT_SETDOWN_SECONDS = 5.0  // ...within this time (lets go earlier the moment the ground under the player is safe)...
    SHOT_SETDOWN_URGENCY = 0.6  // ...flying this urgently
    CARRY_MAX_SECONDS = 18.0
    DROP_REACHED = 500.0        // wider than the carrying turn radius (~440), or it orbits the drop
    LETHAL_RELEASE_SHARE = 0.5  // lethal drops release once this share of their height is reached (still a lethal fall)...
    LETHAL_CRUSH = true         // a lethal carry letting go where the player would live AHEAD of where they were caught,
                                // or off the route (outside the playable area): crushed instead (mapper 2026-10-10)
    LETHAL_CRUSH_SLACK = 300.0  // "ahead" = more than this further along the route than the catch
    LETHAL_MIN_FALL = 900.0     // ...and only where the fall under the player is at least this (CS:S kills from ~650)
    DROP_MOMENTUM = 0.5         // released player keeps this share of the carrier's velocity

    // --- HOVER breath (fly_up hover) ---
    HOVER_DIST = 700.0          // standoff, horizontal from the target
    HOVER_HEIGHT = 400.0        // ...and above it
    HOVER_MAX_HEIGHT = 900.0    // terrain may push the hover point up to this far above the target
    HOVER_AIRSPACE = 1000.0     // ...so that the ground within this radius (a cruise turning circle + margin) is a free-flight clearance below it
    HOVER_FIT_MARGIN = 500.0
    HOVER_TIMEOUT = 20.0        // to reach the standoff
    HOVER_ENTER_DIST = 450.0    // start braking this close to the standoff
    HOVER_BRAKE = 2.5           // velocity decay per second while braking
    HOVER_SPRING = 1.6          // pull toward the hover point
    HOVER_STILL_SPEED = 90.0    // breath starts once this slow (and after the wind-up)
    HOVER_WINDUP = 1.0
    HOVER_BREATH_SECONDS = 3.0
    HOVER_SWEEP = 350.0         // breath sweeps this far either side of the target
    HOVER_BURN_RADIUS = 170.0
    HOVER_TURN_RATE = 90.0
    HOVER_BOB = 12.0

    // --- STOOP (steep dive strike from height) ---
    STOOP_MIN_HEIGHT = 900.0    // needs to be this far above the target
    STOOP_MIN_DIST = 500.0
    STOOP_MAX_DIST = 2800.0
    STOOP_FOLD_SECONDS = 0.6    // dive_forward: folding the wings
    STOOP_MAX_DIVE = 60.0       // deg
    STOOP_COMMIT_ANGLE = 55.0   // dives only once the dive needed is no steeper than this (else spirals down first)
    STOOP_PASS_HEIGHT = 70.0    // claws pass this high over the target
    STOOP_MAX_ANGLE_OFF = 70.0  // only stoop on prey within this angle of the heading
    STOOP_PASSED_NEAR = 700.0   // passed = got this close, then the distance grows again
    STOOP_HIT_RADIUS = 220.0
    STOOP_HIT_VERTICAL = 200.0
    STOOP_DAMAGE = 35
    STOOP_KNOCK = 380.0
    STOOP_TIMEOUT = 8.0
    STOOP_PULLUP_SECONDS = 2.5
    STOOP_PULLUP_CLIMB = 900.0

    // --- DODGES (jump_1 / jump_2 hop 559 left / right) + LEDGE dive-off ---
    DODGE_ON_BURST_CHANCE = 0.4 // burst damage: hop away instead of the hit react
    DODGE_COOLDOWN = 4.0
    DODGE_ROAM_SLACK = 150.0    // a hop may land this far outside the perch roam
    CROWD_RADIUS = 300.0
    CROWD_COUNT = 3             // this many humans this close...
    CROWD_DODGE_DAMAGE = 150    // ...AND this much damage in 2 s: hop out
    ZOMBIE_DODGE_RADIUS = 320.0
    GRENADE_DODGE_RADIUS = 300.0
    DODGE_LEAVE_WINDOW = 6.0    // zombies again after 2 dodges in this window: take off
    LEDGE_DIVE_CHANCE = 0.7     // take-offs with a drop ahead dive off the edge instead
    LEDGE_MIN_DROP = 250.0
    LEDGE_DIVE_FROM = 300.0     // dive_from_ledge moves 269 forward before the drop
    LEDGE_WALK_MAX_SECONDS = 4.0
    LEDGE_DIVE_SPEED = 520.0
    LEDGE_DIVE_ANGLE = 25.0

    // --- GROUND (ground.nut): the landed predator ---
    TERRITORY_RADIUS = 1500.0   // prowls this far from where it landed (perches with roam 0 stay put; 1100 until 10-10)
    // the ground brain v2 (ground2.nut, mapper 2026-10-10: "reactive and feel real"); false = ground.nut's as before
    GROUND_V2 = true
    GROUND2_RUN_FROM = 520.0    // the focus farther than this: it runs...
    GROUND2_WALK_UNDER = 380.0  // ...and keeps running until this close, then walks the last stretch
    GROUND2_TURN_CLIP_FROM = 50.0   // moving, a turn bigger than this takes the gait's turn clip (it curves on)
    GROUND2_INPLACE_FROM = 110.0    // standing and facing farther away than this: an in-place turn
    GROUND2_FLINCH_CUT = 1.4    // a hit react is cut to this (the clips are 3.2 s)
    GROUND2_ENGAGED_EXTEND = 8.0    // fighting: its ground time is kept at least this far ahead...
    GROUND2_MAX_STAY = 45.0     // ...but never past this after landing
    GROUND2_LOST_LEAVE = 2.5    // after a fight, nobody in its reach this long: it takes off after them
    GROUND2_IDLE_SECONDS = 10.0 // nobody to fight at all this long: it leaves
    GROUND2_LOOK_RANGE = 2500.0 // a prowl pause faces the nearest human within this
    GROUND2_PAUSE_CHANCE = 0.35 // a prowl leg ends in a pause this often...
    GROUND2_PAUSE_MIN = 1.5     // ...of this long
    GROUND2_PAUSE_MAX = 3.0
    GROUND2_MEMORY = 8.0        // prey out of sight: searched for (at its last-seen spot) this long after
    GROUND2_SEARCH_LOOK = 2.5   // ...looking around there this long
    GROUND2_GUARD_ARC = 70.0    // heavy fire mostly (60%) from within this of its front: it guards (wing toward them)...
    GROUND2_GUARD_CUT = 1.6     // ...this long (the clips are 3.8 s), then charges the heaviest shooter
    GROUND2_GUARD_COOLDOWN = 18.0  // (10 made it a tic under ZE's constant fire)
    GROUND2_WARN_RANGE = 600.0  // a human coming this close the first time: wings spread + a roar first...
    GROUND2_DISPLAY_CUT = 1.2   // ...this long...
    GROUND2_DISPLAY_EVERY = 8.0 // ...at most this often
    GROUND2_RUN_SHAKE = [2.0, 30.0, 0.35, 700.0]   // running footfalls: a small shake (amplitude, frequency, s, radius)
    GROUND2_LEDGE_REACH = 900.0 // prey below its ledge within this (+ its ground's radius): to the edge, breath down
    GROUND2_FLANK_DIST = 350.0  // a second wyvern on the same prey goes round to its side, this far out
    GROUND2_LEAP = true         // a gap toward its prey at about its own level: leaps it (the pounce clip)...
    GROUND2_LEAP_DZ = 120.0     // ...landing within this of its height...
    GROUND2_LEAP_ARC = 90.0     // ...in an arc this high
    GROUND_STEP = 14.0          // per step: may rise / drop this much...
    GROUND_MAX_SLOPE = 0.8      // ...plus this per unit walked (~39 deg); more = wall / ledge
    GROUND_MAX_WADE = 60.0      // no deeper into water than this
    GROUND_PROBE = 48.0         // path checks in steps of this
    GROUND_BLOCKED_SECONDS = 1.0    // can't move toward the focus this long = unreachable from here...
    UNREACH_SECONDS = 5.0       // ...ignored for this long
    FOCUS_CHECK = 1.0           // attention re-scored every second
    FOCUS_MIN_SECONDS = 4.0     // a focus is kept at least this long...
    FOCUS_SWITCH_MARGIN = 0.6   // ...and only swapped for a clearly better one
    FOCUS_STICKY = 0.8
    FOCUS_LONE_BONUS = 0.3
    FOCUS_SHOOTER_DMG = 120.0   // this much damage in 3 s from one player: turns on them at once
    ASSESS_MIN = 1.2            // after landing: looks around this long
    ASSESS_MAX = 2.5
    DISPLAY_RADIUS = 1000.0     // this many humans this close on landing: threat display
    DISPLAY_GROUP = 3
    STALK_FROM = 750.0          // focus farther than this: stalk in
    STALK_MAX_SECONDS = 7.0     // ...for at most this long, then rush
    STALK_BREAK_DAMAGE = 150    // 2 s damage that breaks a stalk into a rush
    STEALTH_SPEED = 106.0       // measured: stealth_forward / _backwards root travel
    POUNCE_MIN = 520.0          // pounce (sprint_to_jump, 635 / 765 forward) from this range...
    POUNCE_MAX = 820.0
    GROUND_ATTACK_ALIGN = 25.0  // front attacks only once facing the prey this well
    COMBO_MIN = 2               // hits per combo
    COMBO_MAX = 3
    BEAT_MIN = 0.7              // pause after a combo
    BEAT_MAX = 1.6
    BACKOFF_DAMAGE = 300        // 2 s damage that makes it back off...
    SURROUND_RADIUS = 420.0     // ...or this many humans this close
    SURROUND_COUNT = 3
    BACKOFF_LEAVE_DAMAGE = 450  // still taking this much after backing off: take off
    BACKOFF_COOLDOWN = 8.0

    // --- PACING (pacing.nut) ---
    SPAWN_GRACE = 25.0          // no attacks before the first zombie exists, or this long into the round
    PRESSURE_PER_HP = 0.006      // pressure per HP humans lose (100 HP = 0.6), from any source
    PRESSURE_PER_DEATH = 0.6
    PRESSURE_PER_INFECTION = 0.0  // a human infected (CT -> T): the zombies' work, not the creatures' (0.6 = a death until 2026-10-13)
    PRESSURE_DECAY = 0.02       // per second
    PRESSURE_HIT_WINDOW = 2.0   // pressure counts health a human lost within this long of a creature hit...
    PRESSURE_DEATH_WINDOW = 8.0 // ...and a death within this long of one (or of a creature's catch / drop)
    PRESSURE_REF_HUMANS = 24    // pressure is per human: on a bigger server each hit / death counts this / humans alive (2026-10-13)
    PEAK_PRESSURE = 0.6         // BUILD -> PEAK at this pressure...
    BUILD_MAX_SECONDS = 60.0    // ...or after this long
    BUILD_MIN_SECONDS = 15.0    // BUILD lasts at least this long (attacks allowed)...
    PEAK_MIN_SECONDS = 8.0      // ...and PEAK at least this before pressure can end it (2026-10-13)
    PEAK_SECONDS = 25.0
    PEAK_CAP_PRESSURE = 1.2     // PEAK ends early at this pressure
    RELAX_MIN_SECONDS = 15.0    // breather: at least this long...
    RELAX_EXIT_PRESSURE = 0.4   // ...and until pressure falls to this
    RELAX_MAX_SECONDS = 35.0    // a breather never lasts longer (or constant zombie pressure would stop all attacks)
    BUILD_MAX_ATTACKERS = 1     // minimum attackers at once in BUILD...
    PEAK_MAX_ATTACKERS = 2      // ...and in PEAK
    BUILD_ATTACKER_SHARE = 0.25 // attackers at once = population x this (BUILD)...
    PEAK_ATTACKER_SHARE = 0.5   // ...and in PEAK (12 wyverns: 3 / 6)
    // population (director.nut): scaled by the players on a team when the zombies are released
    MAX_WYVERNS = 12
    MIN_WYVERNS = 2
    PLAYERS_FOR_MAX = 64        // this many players = MAX_WYVERNS
    MAX_FIRE_ENTS = 60          // live env_fire visuals at most (more patches still burn, unseen)
    PEAK_COOLDOWN_SCALE = 0.5
    // situational attack scores (pacing.nut ScoreAttacks)
    GROUP_RADIUS = 400.0
    OPEN_SKY_CHECK = 1500.0     // open sky = clear trace this high above the target
    DUGIN_SECONDS = 5           // dug in = moved less than DUGIN_RADIUS over this many seconds
    DUGIN_RADIUS = 150.0
    SCORE_GRAB_LONE = 3.0
    SCORE_GRAB_GROUP = 0.9      // a target with company: this / the companions in GROUP_RADIUS (grabbed off the edge)
    SCORE_STRAFE_BASE = 1.0
    SCORE_STRAFE_PER_GROUP = 0.5
    SCORE_HOVER_BASE = 0.5
    SCORE_HOVER_DUGIN = 2.0
    SCORE_STOOP_HIGH = 1.8
    SCORE_PERCH_BASE = 1.2
    SCORE_PERCH_PER_GROUP = 0.3
    REPEAT_PENALTY_SELF = 1.0   // this wyvern's last attack
    REPEAT_PENALTY_PACK = 0.3   // per occurrence in the pack's last 4 attacks
    SCORE_SHARPNESS = 2.0       // pick weight = score^this (1 = proportional, higher = top score more often)

    // --- GUARDIAN DRAGON (dragon.nut) ---
    DRAGON_BREATH_SCALE = 1.6   // breath burn radius x this (wider than a wyvern's)
    DRAGON_DAMAGE_SCALE = 1.5   // breath / stoop damage x this
    DRAGON_GUARD_HEIGHT = 2200.0    // circles this high over its zone's marker...
    DRAGON_GUARD_RING = 0.6     // ...on a ring this share of the zone radius
    DRAGON_RISE_FROM = 250.0        // a guardian more than this below its circle (its zone's / the tower top's) rises straight up...
    DRAGON_RISE_SPEED = 650.0       // ...this fast on top of its flight (mapper 2026-10-12: it took a long time to get up there)
    DRAGON_TOP_HEIGHT = 700.0   // someone on the tower top (talon_guard_<name>_top): circles this high over the top's floor...
    DRAGON_TOP_RING = 900.0     // ...on a ring this wide round the top's centre
    DRAGON_HUNT_MARGIN = 800.0  // hunts humans in the zone or this close outside it
    DRAGON_WAKE_DELAY = 2.0     // first attack this soon after waking
    DRAGON_SLEEP_SECONDS = 15.0 // zone empty this long: back to guarding
    DRAGON_RETURN_SECONDS = 25.0    // driven off: back this much later
    DRAGON_CHAIN_MAX = 3        // attacks chained back to back...
    DRAGON_CHAIN_CHANCE = 0.75  // ...each chaining on with this chance...
    DRAGON_CHAIN_MIN = 0.6      // ...after this short pause
    DRAGON_CHAIN_MAX_DELAY = 1.6
    DRAGON_WINDOW_MIN = 5.0     // then a recovery window: it climbs away, open to fire
    DRAGON_WINDOW_MAX = 8.0
    HITBOX_LAG = 0.1                // hitboxes sit where players SEE the creature: this many s back along its flight
    HITBOX_LAG_MAX = 250.0          // ...at most this far (core/util.nut Talon.PlaceHitbox)
    ATTACK_DAMAGE_SHARE = 0.75      // no damage immunity anywhere (mapper 2026-10-11): hits while a guardian / Drake is in an
                                    // attack (or Drake's arrival) count this much - a 25% nerf; they still cause no stun / flinch
    DRAGON_HP_POOL = true           // a guardian's drive-off counts ALL its damage since it entered, not the last
                                    // RETREAT_WINDOW s (mapper 2026-10-11: a health pool; false = the burst rule)
    DRAGON_HUD = true               // its health bar, for the humans in its zone while it is awake
    DRAGON_HUD_EVERY = 0.5
    DRAGON_RETREAT_DAMAGE = 1500    // drive-off threshold (wyvern 400)...
    DRAGON_RETREAT_PER_HUMAN = 200  // ...plus this per living human (wyvern 100; 250 -> 125 -> 200 on 2026-10-11)
    DRAGON_ZONE_HP_SHARE = 0.05     // ...then x (1 + this per human in its zone) (mapper 2026-10-12; 0.2 until the evening: too tough)
    DRAGON_SCORE_STRAFE = 1.5
    DRAGON_SCORE_HOVER = 1.2
    DRAGON_SCORE_STOOP = 2.2
    // the sweep grab: a low pass through a group, up to SWEEP_MAX humans in the claws, carried + dropped together
    DRAGON_SCORE_SWEEP = 1.8    // + SWEEP_SCORE_PER_GROUP per extra human near the target (up to 3)
    SWEEP_SCORE_PER_GROUP = 0.4
    SWEEP_MAX = 3
    SWEEP_GROUP_RADIUS = 450.0  // the group around the target (a sweep needs at least one more human there)
    SWEEP_LEAD = 1400.0         // the pass starts this far before the group's centre
    SWEEP_LINEUP_HEIGHT = 350.0
    SWEEP_HANG = 150.0          // carried players' origins this far below the dragon's origin
    SWEEP_SLOT_SIDE = 90.0      // hang slots: centre, left, right of the claws
    SWEEP_FORWARD = 60.0
    SWEEP_CATCH_DIST = 240.0    // a human this close (2D) to the claws...
    SWEEP_CATCH_VERTICAL = 180.0    // ...and within this height is caught (line of sight + clear pull-up path)
    SWEEP_PASS = 350.0          // the pass ends this far beyond the group's centre
    SWEEP_DIVE_URGENCY = 0.6
    SWEEP_RELEASE_DAMAGE = 600  // damage within 2 s while carrying = it lets everyone go
    SWEEP_TIMEOUT = 30.0        // lineup + pass
    // immune during its attack runs (lineup to the end of the attack; not while carrying swept players):
    // damage then counts toward nothing, and heavy fire makes it roll (a visible dodge)
    DRAGON_DODGE_BURST = 150    // fire within 1 s while immune = a roll (roll_left / roll_right)
    DRAGON_DODGE_COOLDOWN = 16.0    // after a roll ENDS (and one roll per attack run) - no chained rolls (mapper 2026-10-11; was 3 from the start)
    // stun: focused fire knocks it out of the air - fall_begin, a free fall (fall_loop) to just above the
    // terrain, a moment there, fall_exit, then its recovery window. Damage during the stun counts.
    DRAGON_STUN_SHARE = 1.0     // this share of the drive-off threshold... (0.35 until 2026-10-29: stuns felt too frequent - "rare")
    DRAGON_STUN_WINDOW = 3.0    // ...within this many seconds (only damage that counts: not while immune)
    DRAGON_STUN_COOLDOWN = 60.0 // after a stun ends (25 until 2026-10-29)
    DRAGON_STUN_GRAVITY = 900.0 // fall acceleration (u/s2) and top speed
    DRAGON_STUN_MAX_VZ = 1600.0
    DRAGON_STUN_FALL_MAX = 6.0  // longest fall before it catches itself anyway
    DRAGON_STUN_CLEAR = 250.0   // stops this far (origin) above the terrain / water: never lands
    DRAGON_STUN_HOLD = 2.0      // dazed near the ground this long (fall_loop), then fall_exit
    // ---- DRAKE THE DRAGONKIN, the end boss (wyvern/drake.nut) ----
    // Drake v2 (drake2.nut, mapper 2026-10-11); false = drake.nut's fight as before
    DRAKE_V2 = true
    DRAKE2_HP_SCALE = 1.3           // (1.0 until the 2026-10-12 playtest: +30% at all 4 seals)  health x this (v2 is in immune attack clips less of the time; tuned so phase 1
                                    // lasts as long as v1's over 5 sims)
    DRAKE2_FOCUS_HOLD = 1.5         // a new focus is kept at least this long (unless it dies / leaves)
    DRAKE2_FOCUS_CHECK = 1.0        // his focus re-scored this often (near, hurting him)...
    DRAKE2_FOCUS_STICKY = 0.2  // ground overhaul 2026-10-12 playtest: his focus kept unless another scores this much more (0.4 before)
                                    // 1.5 kept him on a far human while others walked up to him - no melee, 10-11)...
    DRAKE2_IN_FACE = 350.0  // ground overhaul 2026-10-12 playtest: anyone this close, with his focus farther, takes it at once (260 before)...
    DRAKE2_LUNGE_FROM = 320.0       // ground overhaul 2026-10-12 playtest: claws / bite from this far - he lunges in with the swing...
    DRAKE2_LUNGE_SPEED = 1.6        // ...at this x his run speed (stops at claw range)
    DRAKE2_CROWD_RADIUS = 350.0     // his focus: humans with others round them (this close) score higher...
    DRAKE2_CROWD_BONUS = 0.12       // ...this per neighbour (0.12 = 120 nearer) - he goes for the group, not one runner
    DRAKE2_IN_FACE_BONUS = 50.0     // ...and keeps it over any shooter (the score's in-face bonus)
    DRAKE2_REACH_MARGIN = 150.0     // a shooter within the arena + this he can reach on foot: their fire counts fully
    DRAKE2_SHOOTER_SWITCH = 400.0   // ...or deals this much in 3 s (he turns on them at once, a roar)
    DRAKE2_TRACK_RATE = 160.0       // deg/s: a swing / bite tracks its target up to the strike
    DRAKE2_TURN_CLIP_FROM = 181.0  // ground overhaul 2026-10-12 playtest: the in-place turn clips are off (100 before: 17-19% of his time on foot spun in place)
    DRAKE2_DODGE_SHARE = 0.2  // ground overhaul 2026-10-12 playtest: a burst between attacks: this share are dodges (0.4 before)
    DRAKE2_AIR_REACT_BURST = 300.0  // in the air (hovering): a burst this big in 1 s -> fly_hit or a side-step...
    DRAKE2_AIR_REACT_COOLDOWN = 4.0 // ...at most this often
    DRAKE2_AIR_DODGE_STEP = 260.0   // ...the side-step's travel
    DRAKE2_SPRINT_FROM = 750.0      // a target this far: a sprint chase (phase 3: from DRAKE2_SPRINT_FROM_P3)
    DRAKE2_SPRINT_FROM_P3 = 550.0
    DRAKE2_SPRINT_COOLDOWN = 9.0
    DRAKE2_DASH_OPENER = 0.35       // a chase opens with the ground dash this often (when it is ready) - else the sprint
    DRAKE2_SPRINT_TURN = 120.0      // deg/s while sprinting
    DRAKE2_TAUNT_CHANCE = 0.25      // an idle (nobody in reach) opens with a roar this often
    DRAKE2_PAIR_CHANCE = 0.25       // phase 2: a laser followed by the other kind... (0.4 until 2026-10-29)
    DRAKE2_PAIR_GAP = 1.5           // ...this soon
    DRAKE2_P2_PASSES = 2            // phase 2 (mapper 2026-10-29): after this many laser passes he lands...
    DRAKE2_P2_GROUND = 15.0         // ...for this long on foot - claws, bite, tail, roar, buffet - then flies again (0 passes: never)
    DRAKE2_P2_LASER_SCALE = 2.0     // (1.0 until 2026-10-29: the real fight was a wiping pass every 15-25 s) phase 2: laser cooldowns x this (1: the volleys fill the hover; 0.75 left too little
                                    // vulnerable hover for the knock-down)
    DRAKE2_VOLLEY_MIN = 3.5         // phase 2, between lasers: a fireball volley every MIN..MAX s...
    DRAKE2_VOLLEY_MAX = 5.5
    DRAKE2_VOLLEY_COUNT = 3         // ...of this many...
    DRAKE2_VOLLEY_GAP = 0.45        // ...this far apart
    DRAKE2_P3_DUEL_FIRST = 25.0     // phase 3: on foot this long before the first sortie
    DRAKE2_RUN_BREATH = 0.35        // weight of the running fire breath (run_firebreath) in his mid-range choice; 0 = off
    DRAKE2_RUN_BREATH_MIN = 300.0   // ...for a focus this far...
    DRAKE2_RUN_BREATH_MAX = 900.0   // ...up to this
    DRAKE2_RUN_BREATH_SPEED = 1.0   // ...advancing at this share of run_forward's speed (1 = the feet don't slide)
    // crowd attacks on foot (mapper 2026-10-29, "very boring on the ground": in the 10-28 demo 5 deaths/min on foot vs 35 in
    // the air - his crowd moves only fired when humans hugged him, the rest stood ~600 off and shot): the sweeping breath,
    // the fireball barrage at his ranged shooters, the charge at the back line (drake2.nut CrowdAttack)
    DRAKE2_CROWD_EVERY_MIN = 10.0   // one every MIN..MAX s on foot (0 = off)...
    DRAKE2_CROWD_EVERY_MAX = 12.0
    DRAKE2_CROWD_FIRST = 4.0        // ...the first this long after he lands
    DRAKE2_CROWD_P3_SCALE = 0.7     // ...phase 3: the gap x this
    DRAKE2_SWEEP_ARC = 140.0        // the sweeping breath: across this many deg, centred on the densest group in his breath's reach...
    DRAKE2_SWEEP_GROUP = 3          // ...of at least this many (within DRAKE2_CROWD_RADIUS of one another)...
    DRAKE2_SWEEP_MAX_TURN = 150.0   // ...at most this far off his facing (he turns to the sweep's start in the inhale; 100: 12 of 21 replayed chances)
    DRAKE2_SWEEP_RATE = 0.8         // ...firebreath_grounded at this speed (the inhale = the warning, ~1 s)
    DRAKE2_BARRAGE_COUNT = 5        // the barrage: one throw, this many fireballs - his heaviest shooters first, then the farthest...
    DRAKE2_BARRAGE_MIN = 350.0      // ...at humans this far or more
    DRAKE2_BARRAGE_RATE = 0.8       // ...attack_ground_fireball at this speed
    DRAKE2_CHARGE_MIN = 500.0       // the charge: a sprint at his heaviest shooter (else the farthest human) this far or more...
    DRAKE2_TRAMPLE_RADIUS = 110.0   // ...trampling anyone this close to him on the way...
    DRAKE2_TRAMPLE_DAMAGE = 30
    DRAKE2_TRAMPLE_PUSH = 450.0     // ...thrown aside this hard
    // the end-round nuke (core/nuke.nut, mapper 2026-10-11): Talon.Nuke.Fire() - everyone outside talon_nuke_safe
    NUKE_DAMAGE = 50000.0
    NUKE_EVERY = 0.5                // ...again this often...
    NUKE_SECONDS = 3.0              // ...for this long (a late respawn / teleport still dies)
    // Drake's last stand (drake_stand.nut, mapper 2026-10-11): two laser passes between drake_stand_a / _b, then he falls
    DRAKE_STAND_SPEED = 1500.0      // the dash (2500 units: 1.7 s a pass; 1000 -> 1250 -> 1500 on 2026-10-11)
    DRAKE_STAND_TURN = 1.0          // between the passes: round, back to B and wound up in this long (mapper 2026-10-12: was 3.8 s)
    DRAKE_STAND_TURN_ARC = 150.0    // ...swinging this far out to the side on the way round
    DRAKE_STAND_RUNIN = 1500.0      // he appears this far behind A...
    DRAKE_STAND_ENTRY_ALT = 500.0   // ...this high over A's floor, and flies in to line up
    DRAKE_STAND_RUNOUT = 700.0      // after pass 2 he keeps going this far past A (blades in)...
    DRAKE_STAND_SINK = 120.0        // ...sinking this fast (HU/s)...
    DRAKE_STAND_FALL_DEPTH = 1500.0 // ...then falls until this far below A's floor: hidden, relay_drake_stand_end
    DRAKE_STAND_LASER_LEN = 1400.0  // the arms' length without an arena (the arena's laserLen otherwise: the brushes' size)
    DRAKE2_P3_CHAIN = 0.6           // phase 3: a bite in reach flows into the claws this often
    DRAKE_HP_BASE = 2500.0          // health = base + per living human at Start() (5000 until 2026-10-11)
    DRAKE_HP_PER_HUMAN = 4900.0  // (NiDE 2026-12-10: -30%, was 7000) (1500 until 2026-10-13) the 4-minute fight: a real 16-player crowd (demo replay, looped) needs 4:13 at 7000
    // the seals (core/seals.nut; weapons named talon_seal_<n>): Drake's health is tuned for all SEALS_TOTAL carried into
    // his arena; each one missing when Start() runs adds DRAKE_SEAL_HP_STEP (none = 200%)
    SEALS_TOTAL = 4
    DRAKE_SEAL_HP_STEP = 0.25
    DRAKE_LASER_DEATH_HP_SHARE = 1.0    // (NiDE) a human killed by his laser / ultimate takes this share of one human's health off him
    SEAL_ARENA_DZ = 600.0           // a carrier counts within the arena radius and this far above / below its floor
    SEAL_SPEED = 0.85               // carrying a seal: movement speed x this, and no fall damage
    SEAL_TICK = 0.25                // carriers re-checked this often
    DRAKE_PHASE2_AT = 0.75  // health share: phase 2 below this (0.70 until 2026-10-13: phase 2's slice was too small for its length)...
    DRAKE_PHASE3_AT = 0.42  // ...phase 3 below this (0.45 until 2026-10-13)
    DRAKE_VOICE_PITCH = 72          // the dragon sound banks, pitched down
    DRAKE_ENTRY_HEIGHT = 900.0      // (no clear side for the fly-in) arrives this high over the arena, flies down, lands
    DRAKE_ENTRY_FLYIN = true        // the entrance: from far out on the arena's open side (drake.nut UpdateEntrance)...
    DRAKE_ENTRY_DIST = 4000.0       // ...appears this far from the arena centre...
    DRAKE_ENTRY_ALT = 1400.0        // ...this high over its floor...
    DRAKE_ENTRY_PASS_ALT = 450.0    // ...dives to a low pass over the centre at this height (roar + shake)...
    DRAKE_ENTRY_EDGE = 600.0        // ...from / to this far beyond the arena edge...
    DRAKE_ENTRY_RING = 500.0        // ...circles once this far outside the edge...
    DRAKE_ENTRY_RING_ALT = 650.0    // ...at this height...
    DRAKE_ENTRY_SPEED = 1100.0      // ...flying this fast (u/s)...
    DRAKE_ENTRY_TURN = 150.0        // ...turning at most this fast (deg/s), then lands as before
    DRAKE_GROUND_SPEED = 1.25       // his walk / run / sprint / strafe: this much faster (the loops play faster too: no sliding)
    DRAKE_WILD_MARGIN = 800.0       // while his fight is on, wild wyverns leave humans within this of his arena's edge alone...
    DRAKE_WILD_HEIGHT = 1500.0      // ...at about the arena's height (this much above / below its floor) - mapper 2026-10-12
    DRAKE_WATCH_DIST = 1600.0       // ...and watch it instead: circling this far beyond the arena's edge...
    DRAKE_WATCH_ALT_MIN = 600.0     // ...this high over its floor (Drake hovers at DRAKE_HOVER_HEIGHT 420)...
    DRAKE_WATCH_ALT_MAX = 1400.0
    DRAKE_WATCH_OVERHEAD = 0.25     // ...and this share of their points high over the arena itself...
    DRAKE_WATCH_HIGH = 1800.0       // ...this high
    // the mapper's extra particles (core/effects.nut, 2026-10-12) - "" switches one off
    FX_LASER_TRAIL = "talon_laser_trail"           // under the tip of Drake's laser
    FX_DRAKE_ENRAGED = "talon_drake_enraged"       // on Drake in phase 3
    FX_GUARDIAN_FLEE = "talon_guardian_flee"       // on a defeated guardian leaving
    FX_SEAL_CARRIER = "talon_seal_carrier"         // on seal carriers
    FX_HOLD_OPEN = "talon_hold_open"               // a hold's rock as it opens
    FX_SAND_TRICKLE = "talon_sand_trickle"         // off cliff edges near the humans...
    FX_TRICKLE_EVERY = 6.0          // ...about this often (s)...
    FX_TRICKLE_LIFE = 4.0           // ...running this long
    FX_SEA_SPRAY = "talon_sea_spray"               // at the shore under cliffs near the humans...
    FX_SPRAY_EVERY = 5.0
    FX_SPRAY_LIFE = 5.0
    FX_AMBIENT_RADIUS = 1200.0      // ...looked for this far round a random human (the sea: twice that)
    FX_DUST_DEVIL = ""                           // OFF (2026-10-12: unfinished, after the deadline) - "talon_dust_devil": now and then on the displacements near the humans (maps/*.nut dust spots)...
    FX_DUST_EVERY = 8.0             // ...about this often (s)...
    FX_DUST_MIN = 500.0             // ...this far from the human it is for at least...
    FX_DUST_MAX = 2200.0            // ...and at most...
    FX_DUST_VIEW = 0.5              // ...in front of them (cos of the angle off their view: 0.5 = within 60 deg)...
    FX_DUST_HEIGHT = 700.0          // ...about their height (within this), in sight
    FX_DUST_LIVE = 3                // at most this many at once
    FX_DUST_LIFE = 10.0             // the looping particle: stopped after this long (the one-off: its own length)
    FX_DUST_ONESHOT = false         // true once the particle is a one-off: DispatchParticleEffect (no entity at all)
    FX_LIP_DROP = 200.0             // a cliff lip: the ground drops at least this much
    FX_LAST_STAND_SHOCK = "talon_last_stand_shock" // the last stand: his blades go in after the second pass...
    FX_LAST_STAND_PLUME = "talon_last_stand_plume" // ...and the lip he drops over
    DRAKE_MODEL_SCALE = 0.75        // his size (mapper 2026-10-11: "a bit too large"; the prep's hitbox is built to match)
    DRAKE_CLIP_SCALE = 0.75         // clip travel (clips.nut dx/dy/rise/spd, HU) x this - keep = DRAKE_MODEL_SCALE
    DRAKE_HUNT_MARGIN = 600.0       // targets humans in the arena or this close outside it
    DRAKE_ARENA_PAD = 120.0         // keeps his origin this far inside the arena edge
    DRAKE_TURN_RATE = 300.0  // ground overhaul 2026-10-12 playtest: deg/s, he turns while he moves (200 before)
    // on foot
    DRAKE_DUEL_NEAR = 140.0         // backs off inside this...
    DRAKE_DUEL_FAR = 320.0          // ...closes in beyond this; circles in between (8-way strafe clips)
    DRAKE_MELEE_RANGE = 130.0       // claw combo / bite when the target is this close (170 at full size)
    DRAKE_MELEE_REACH = 115.0       // strike cone length (150 at full size)
    DRAKE_ATTACK_COOLDOWN_MIN = 0.5  // ground overhaul 2026-10-12 playtest: between his attacks MIN..MAX s (1.2 before)
    DRAKE_ATTACK_COOLDOWN_MAX = 1.2  // (2.8 before)
    DRAKE_ENRAGED_DAMAGE = 1.3      // phase 3: his claws, bite, breath and fireballs hit this much harder
    DRAKE_P3_VOLLEY_SPREAD = 12.0   // phase 3: a fireball is a volley of three, the outer two this many deg off
    DRAKE2_LASERSHOT_CHANCE = 0.5   // phase 3: the laser shot - fired forward from where he stands, it crosses the arena
    DRAKE2_LASERSHOT_COOLDOWN = 10.0    // ...at most this often...
    DRAKE2_LASERSHOT_MIN = 250.0    // ...at a target this far or more...
    DRAKE2_LASERSHOT_WINDUP = 1.4   // (0.8 until the 2026-10-12 playtest, then 1.0) ...after this wind-up (the scream, the beams showing in front of him)...
    DRAKE2_LASERSHOT_FROM = 80.0    // ...starting this far in front of him
    // new abilities (mapper 2026-10-12): the dive bomb and the fire rain (phase 2), the wing buffet (on foot), burning ground (phase 3)
    DRAKE2_DIVE_CHANCE = 0.35       // phase 2: at a laser's turn, a dive bomb instead this often...
    DRAKE2_DIVE_COOLDOWN = 14.0     // ...at most this often
    DRAKE2_DIVE_HEIGHT = 650.0      // he climbs this high over the floor...
    DRAKE2_DIVE_BACK = 450.0        // ...this far back from his target...
    DRAKE2_DIVE_AIM = 1.2           // ...follows them this long (air_dash_start: the wings fold, a roar)...
    DRAKE2_DIVE_LOCK = 0.5          // ...then the spot is fixed this long before he goes...
    DRAKE2_DIVE_SPEED = 1600.0      // ...and dives onto it this fast
    DRAKE2_DIVE_CLIMB_MAX = 3.0     // (the climb gives up and aims after this long)
    DRAKE2_DIVE_RADIUS = 220.0      // the impact: humans this close...
    DRAKE2_DIVE_DAMAGE = 45         // ...take this...
    DRAKE2_DIVE_PUSH = 450.0        // ...and are thrown out this hard
    DRAKE2_DIVE_RECOVER = 1.5       // after fall_land_hard he stays on the floor this long more (his damage window), then takes off
    DRAKE2_RAIN_SHARE = 0.4         // phase 2: a fire rain instead of a fireball volley this often...
    DRAKE2_RAIN_COOLDOWN = 12.0     // ...at most this often
    DRAKE2_RAIN_COUNT = 8           // this many fireballs: one at each human in the arena (up to this), the rest round them
    DRAKE2_RAIN_HEIGHT = 750.0      // each climbs over its spot to this height over the floor...
    DRAKE2_RAIN_FALL_SPEED = 520.0  // ...and drops straight down this fast (the warning: ~1.4 s of a falling fireball)
    DRAKE2_RAIN_DAMAGE = 25         // splash damage of one
    DRAKE2_RAIN_GAP = 0.15          // launched this far apart
    DRAKE2_BUFFET_CROWD = 4         // on foot: this many humans within...
    DRAKE2_BUFFET_RANGE = 260.0     // ...this of him...
    DRAKE2_BUFFET_COOLDOWN = 14.0   // ...and at most this often: the wing buffet
    DRAKE2_BUFFET_RATE = 0.4        // takeoff_inplace_1's crouch at this speed (the warning, ~1.1 s)...
    DRAKE2_BUFFET_RADIUS = 380.0    // ...then the downbeat: humans this close...
    DRAKE2_BUFFET_PUSH = 650.0      // ...thrown back this hard (less further out; never over the arena's edge)...
    DRAKE2_BUFFET_LIFT = 250.0      // ...and up
    DRAKE2_BUFFET_DAMAGE = 10
    DRAKE2_BUFFET_AT = 0.177        // (takeoff_inplace_1 fractions: the downbeat, frame 11 of 62...
    DRAKE2_BUFFET_CUT = 0.21        // ...and the cut, frame 13 - his feet leave the floor after it)
    // the mega-death beam, his ultimate (mapper 2026-10-12): once, at DRAKE_ULT_AT of his health in phase 3
    DRAKE_ULT_BEAM_PARTICLE = "talon_drake_pyrotorrent"   // the beam (the mapper's particle): "" = the ultimate is OFF (an invisible instant kill is unfair)
    DRAKE_ULT_CHARGE_PARTICLE = "" // optional extra on his mouth while he channels (the pyrotorrent has its channel built in)
    DRAKE_ULT_FORCE = 0.0           // (test only: 1 = on without the beam particle)
    DRAKE_ULT_AT = 0.25             // health share that triggers it (phase 3)...
    DRAKE_ULT_MOVE_MAX = 5.0        // ...he runs to the arena's centre (at most this long)...
    DRAKE_ULT_CHANNEL = 4.0         // ...channels this long (relay_drake_ultimate at its start)...
    DRAKE_ULT_RELEASE = 4.3         // ...the beam kills from this long after the channel began (the particle starts with the channel)...
    DRAKE_ULT_END = 13.0            // ...and stops this long after it began; he fights on
    DRAKE_ULT_SPIN = 150.0          // the beam spins round the arena at this many deg/s...
    DRAKE_ULT_RAMP = 1.0            // ...reached over this long (the first sweep is readable)
    DRAKE_ULT_GUARD = 20.0          // once due he cannot die before it has run - for at most this long (critic 2026-10-12)
    DRAKE_ULT_FROM = 60.0           // it kills from this far out from his centre to the arena laser's length
    // phase minimums: each phase lasts at least this long - his health held above the next phase's mark until then. OFF
    // (mapper 2026-10-13: gating the damage is unfair - the fight's length comes from his health). [unused, P1, P2, P3] in s
    DRAKE_PHASE_MIN = [0.0, 0.0, 0.0, 0.0]
    // FEATURE FLAGS (mapper 2026-10-13): Drake's experimental features, each switchable on a live server without a new map -
    // scriptdata/talon_tuning.txt, e.g. FEATURE_DRAKE_ROAR=false, then `script Talon.ReloadTuning()` (from the next attack)
    FEATURE_DRAKE_CRACKS = false    // cracking floor (phase 2-3) - off until its own art exists
    FEATURE_DRAKE_TAIL = true       // tail sweep (jump it)
    FEATURE_DRAKE_ROAR = true       // roar stagger (shove + slow)
    FEATURE_DRAKE_ENRAGE = true     // the enrage clock (DRAKE_ENRAGE_AFTER)
    FEATURE_DRAKE_ULT = true        // the mega-death beam (also needs DRAKE_ULT_BEAM_PARTICLE)
    FEATURE_DRAKE_LASERSHOT = true  // phase 3's forward laser shot
    FEATURE_DRAKE_DIVE = true       // phase 2's dive bomb
    FEATURE_DRAKE_RAIN = true       // phase 2's fire rain
    FEATURE_DRAKE_BUFFET = true     // the wing buffet
    FEATURE_DRAKE_BURN = true       // phase 3's burning ground strips
    FEATURE_DRAKE_CROWD = true      // crowd attacks on foot: sweep / barrage / charge (DRAKE2_CROWD_EVERY_*)
    // new mechanics (mapper 2026-10-13) - every effect a name here: new art drops in by changing it
    DRAKE_TAIL_RANGE = 280.0        // tail sweep (on foot): a human behind him within this...
    DRAKE_TAIL_BEHIND = 110.0       // ...more than this many deg off his facing...
    DRAKE_TAIL_COOLDOWN = 10.0      // ...at most this often...
    DRAKE_TAIL_WINDUP = 0.7         // ...a growl and a slow start of the turn (the warning)...
    DRAKE_TAIL_DAMAGE = 35          // ...then the low sweep round behind him: on the ground in reach = this, thrown out (jump it)
    DRAKE_TAIL_PUSH = 450.0
    DRAKE_TAIL_JUMP = 18.0          // feet this far off the floor clear it
    DRAKE_ROAR_COOLDOWN = 22.0      // roar stagger (phase 2+, on foot): at most this often...
    DRAKE_ROAR_CROWD = 3            // ...when this many humans are within...
    DRAKE_ROAR_RANGE = 500.0        // ...this of him...
    DRAKE_ROAR_WINDUP = 0.8         // ...he rears up (the breath's inhale) this long...
    DRAKE_ROAR_SLOW = 0.6           // ...then roars: they move at this x speed...
    DRAKE_ROAR_SLOW_TIME = 2.0      // ...this long, and are shoved back
    DRAKE_ROAR_PUSH = 300.0
    DRAKE_ROAR_FX = "talon_roar_blast"
    DRAKE_ENRAGE_AFTER = 300.0      // enrage clock: this long after his first touchdown...
    DRAKE_ENRAGE_COOLDOWN = 0.6     // ...his attacks come this x as far apart...
    DRAKE_ENRAGE_DAMAGE = 1.3       // ...and hit this x harder (on top of phase 3's)
    DRAKE_CRACK_EVERY = 14.0        // cracking floor (phase 2 and 3): this often...
    DRAKE_CRACK_SPOTS = 3           // ...this many spots, under / near humans in the arena...
    DRAKE_CRACK_WARN = 2.0          // ...smoking this long first (the warning)...
    DRAKE_CRACK_RADIUS = 160.0      // ...then they burst: humans within this take...
    DRAKE_CRACK_BURST = 25          // ...this...
    DRAKE_CRACK_BURN = 6.0          // ...and the ground burns this long (fire patches, PATCH_DPS)...
    DRAKE_CRACK_CAP = 40.0          // ...at most this from a player per burst
    DRAKE_CRACK_WARN_FX = "talon_smoulder"
    DRAKE_CRACK_BURST_FX = "drake_fireball_impact"
    DRAKE_RETREAT_ON_DEFEAT = true  // beaten in the arena he flies off (mapper 2026-10-12) - the last stand is his end; false = he dies there
    DRAKE_RETREAT_SPEED = 1100.0    // ...away from the humans, climbing, up to this fast...
    DRAKE_RETREAT_CLIMB = 0.35      // ...rising this much per unit flown...
    DRAKE_RETREAT_SECONDS = 6.0     // ...and is hidden (never killed) this long into the flight: relay talon_drake_gone
    DRAKE_P3_BURN_LIFE = 6.0        // phase 3: his breath leaves strips of fire on the floor burning this long (the standing
                                    // breath three - its start, middle and end; the running breath a trail behind him)...
    DRAKE_P3_BURN_CAP = 40.0        // ...one breath's strips take at most this from a player
    DRAKE_ENRAGED_COOLDOWN_SCALE = 0.4  // phase 3: attack cooldowns x this (0.6 until 2026-10-12)
    DRAKE_CLAW_HIT_AT = 0.45        // clip fraction of the strike (estimated - check in game)
    DRAKE_CLAW_DAMAGE = 30
    DRAKE_CLAW_FINISH_DAMAGE = 55
    DRAKE_BITE_HIT_AT = 0.45
    DRAKE_BITE_DAMAGE = 45
    DRAKE_DASH_MIN = 450.0          // ground dash at targets this far (travel ~940 HU, shortened to the target down to half)
    DRAKE_DASH_GAP_SCALE = 1.0      // ...and as a gap-closer whenever the target is this x DASH_MIN away (the arena is r 700)...
    DRAKE_DASH_COOLDOWN = 8.0       // ...at most this often
    DRAKE_BREATH_CHANCE = 0.35      // in breath range, outside melee: share of attack windows that are a breath
    DRAKE_FIREBALL_CHANCE = 0.3     // (once its particle exists)
    DRAKE_RETHINK = 0.6             // no attack chosen: closes in, decides again this much later
    DRAKE_BREATH_FALLBACK = 520.0   // standing breath: a cone as long as talon_drake_breath reaches (this without it)...
    DRAKE_BREATH_HALF_ANGLE = 20.0  // ...this wide (the particle: a +-20 deg cone)...
    DRAKE_BREATH_SWEEP = 70.0       // ...sweeping this many degrees across in front of him
    DRAKE_BREATH_FROM = 0.2         // breathing from / to these clip fractions (firebreath_grounded, 4 s)
    DRAKE_BREATH_TO = 0.85
    DRAKE_BREATH_TICK_DAMAGE = 6.0  // per breath tick (25 ticks), capped per player per breath:
    DRAKE_BREATH_DAMAGE_SCALE = 1.5 // ...BREATH_DAMAGE_CAP x this
    // the mapper's particles (particles/talon_pfx.pcf, 2026-10-08 set; "" = that effect off - no placeholders)
    WYVERN_BREATH_PARTICLE = "talon_wyvern_breath"          // on the mouth attachment (+X); damage = its measured reach...
    WYVERN_BREATH_PARTICLE_LONG = "talon_wyvern_breath_long" // ...the long jet when the target is beyond BREATH_LONG_FROM x it
    DRAGON_BREATH_PARTICLE = "talon_dragon_breath"          // the guardian's (wider), and its long one
    DRAGON_BREATH_PARTICLE_LONG = "talon_dragon_breath_long"
    BREATH_LONG_FROM = 0.85     // the long jet when the target is farther than this share of the short jet's reach
    DRAKE_BREATH_PARTICLE = "talon_drake_breath"            // Drake's standing breath (his mouth); his cone = its reach
    FIRE_PATCH_PARTICLE = "talon_fire_patch"                // breath fire on the ground (replaces env_fire; "" = env_fire)
    WASH_PARTICLE_WYVERN = "talon_wash_wyvern"              // wing wash: a ground ring under a low flyer (wash.nut)...
    WASH_PARTICLE_DRAGON = "talon_wash_dragon"
    WASH_PARTICLE_DRAKE = "talon_wash_drake"
    WASH_BELOW_WYVERN = 600.0   // ...while it flies lower than this over the ground...
    WASH_BELOW_DRAGON = 900.0
    WASH_BELOW_DRAKE = 1200.0
    WASH_EVERY = 0.2            // ...re-placed this often
    DRAKE_LAND_DUST_PARTICLE = "drake_land_dust"            // one-shot dust ring when Drake lands / crash-lands
    // the 2026-10-09 desert set (wyvern/moments.nut)
    WASH_PARTICLE_WATER = "talon_wash_water"                // the wash ring over the sea (any creature)
    PASS_GUST_PARTICLE = "talon_pass_gust"                  // a low fast pass over a human: sand whipped along its flight...
    PASS_GUST_SPEED = 450.0     // ...at least this fast...
    PASS_GUST_HEIGHT = 350.0    // ...at most this high over the ground...
    PASS_GUST_NEAR = 350.0      // ...within this (2D) of a human on that ground...
    PASS_GUST_EVERY = 3.0       // ...at most this often per creature
    LEDGE_DUST_PARTICLE = "talon_ledge_dust"                // big roars / landings shake sand off the cliff edges around...
    LEDGE_DUST_RADIUS = 1100.0  // ...edges within this...
    LEDGE_DUST_DROP = 300.0     // ...(the ground falls this much in one 160 step)...
    LEDGE_DUST_MAX = 3          // ...at most this many...
    LEDGE_DUST_EVERY = 4.0      // ...at most this often map-wide
    ROAR_BLAST_PARTICLE = "talon_roar_blast"                // a guardian wakes: on its tower top
    SMOULDER_PARTICLE = "talon_smoulder"                    // a burned-out fire patch smokes on...
    SMOULDER_SECONDS = 15.0     // ...this long...
    SMOULDER_SPACING = 250.0    // ...one per this much ground...
    SMOULDER_MAX = 12           // ...this many at once at most
    ARENA_EMBERS_PARTICLE = "talon_arena_embers"            // Drake's arena, from Talon.Drake.Start until he falls
    IGNITE_SECONDS = 1.0                    // a human hit by fire breath burns this long (IgniteLifetime; 0 = off; 4.0 until 2026-10-12: too strong)...
    IGNITE_EVERY = 1.0                      // ...re-lit at most this often
    DRAKE_LASER_SOUND = "npc/roller/blade_out.wav"   // the wing lasers switching on (mapper 2026-10-10; "" = none)
    DRAKE_FIREBALL_PARTICLE = "drake_fireball"              // projectile (looping, follows the ball) - the attack needs it
    DRAKE_FIREBALL_IMPACT_PARTICLE = "drake_fireball_impact" // one-shot burst where it lands
    DRAKE_FIREBALL_RELEASE_AT = 0.5
    DRAKE_FIREBALL_SPEED = 700.0
    DRAKE_FIREBALL_RADIUS = 40.0
    DRAKE_FIREBALL_SPLASH = 140.0
    DRAKE_FIREBALL_DAMAGE = 35
    // in the air
    DRAKE_HOVER_HEIGHT = 420.0      // over the arena floor
    DRAKE_HOVER_RING = 0.75         // drifts round this share of the arena radius...
    DRAKE_HOVER_ORBIT = 18.0        // ...at this many deg/s, facing his target
    DRAKE_HOVER_SPEED = 260.0
    DRAKE_DESCENT_SPEED = 350.0
    DRAKE_CINE_DROP_SPEED = 1200.0  // the cinematic drop (from drake_model's VMF spot): starting this fast...
    DRAKE_CINE_DROP_GRAVITY = 5000.0 // ...accelerating this hard - a super-powered landing (~0.7 s for 1800 units)
    DRAKE_SUPER_DROP = true         // his arrival lands with a straight drop (mapper 2026-10-11): up over the spot...
    DRAKE_DROP_HEIGHT = 1400.0      // ...this high over the floor, then falls (DRAKE_FALL_GRAVITY) into fall_land_soft
    // the wing laser (see drake.nut header) - ONE HIT KILLS a human whose body the beam sweeps through
    DRAKE_LASER_SWEEP = 18.0        // each arm swept back this many deg from straight across (the V)
    DRAKE_LASER_BAND = 30.0         // beam height (the prep script builds the brushes this tall)
    DRAKE_LASER_CROUCH_BOTTOM = 62.0    // crouch laser starts this high: standing (72) is hit, crouched (CS:S 54) clears
    DRAKE_LASER_HALF_WIDTH = 2.0    // the beam's thickness / 2 (the brushes are 4 wide)
    DRAKE_LASER_SPEED = 1500.0      // HU/s across the arena (1000 -> 1250 -> 1500 on 2026-10-11; past ~1200 the beams may stutter on clients)
    DRAKE_LASER_WINDUP_RATE = 2.0   // the wind-up before a laser (air_dash_start, 1.6 s in place) plays this much faster (mapper 2026-10-11)
    DRAKE_LASER_MARGIN = 300.0      // starts / ends this far outside the arena
    DRAKE_LASER_FLY_LOW = 70.0      // his altitude for a jump laser (skims the floor)...
    DRAKE_LASER_FLY_HIGH = 170.0    // ...and for a crouch laser (head height): the tell
    DRAKE_LASER_BODY_BEHIND = 0.0   // his body this far behind the V's point
    DRAKE_LASER_APPROACH_SPEED = 1100.0     // flying to a laser's start (600 until 2026-10-11)
    DRAKE_LASER_COOLDOWN_MIN = 6.0
    DRAKE_LASER_COOLDOWN_MAX = 10.0
    DRAKE_LASER_DAMAGE = 100000
    // reactions
    DRAKE_DODGE_BURST = 200         // fire within 1 s during an attack's wind-up = a dodge (immune: else absorbed)
    DRAKE_DODGE_COOLDOWN = 16.0     // between his dodges, from the end of one (ground, after an attack, in the air) - mapper 2026-10-11, was 4
    DRAKE_STUN_SHARE = 0.06         // counting damage within 3 s, x max health: knocked out of the air
    DRAKE_FALL_GRAVITY = 900.0
    DRAKE_DOWN_SECONDS = 6.0        // down after a crash: his damage window...
    DRAKE_DOWN_DAMAGE_SCALE = 1.5   // ...where damage counts this much more
    DRAKE_AIR_DAMAGE_SCALE = 1.0  // in the air damage counts fully (0.5 until 2026-10-12: phase 2 took ~80% of the fight)
    DRAKE_FLINCH_BURST = 500        // on foot: fire within 1 s = a hit reaction (ground_hit_*)
    DRAKE_FLINCH_COOLDOWN = 12.0  // ground overhaul 2026-10-12 playtest: (6 before: a server's fire kept him flinching)
    // adds: phase 2 summons two wyverns (from the pool), phase 3 one dragon (drake_add_dragon_model). Their
    // health counts only while they fly over the VOID (no ground within ADD_VOID_DEPTH below them); killed,
    // they fall out of view and are gone for the round. They stay until killed or Drake dies (then flee).
    DRAKE_ADD_WYVERN_HP_BASE = 400.0
    DRAKE_ADD_WYVERN_HP_PER_HUMAN = 60.0
    DRAKE_ADD_DRAGON_HP_BASE = 1200.0
    DRAKE_ADD_DRAGON_HP_PER_HUMAN = 150.0
    DRAKE_ADD_VOID_DEPTH = 1000.0   // no ground this far below = over the void (killable)
    DRAKE_ADD_RING_OUT = 500.0      // wyvern adds circle this far outside the arena edge (over the drop)...
    DRAKE_ADD_HEIGHT = 450.0        // ...this high over the arena floor
    DRAKE_ADD_HUNT_MARGIN = 600.0   // they attack humans in the arena or this close outside it
    DRAKE_ADD_FALL_GRAVITY = 900.0
    DRAKE_ADD_FALL_DEPTH = 3000.0   // a killed add falls this far (or DRAKE_ADD_FALL_SECONDS), then it is gone
    DRAKE_ADD_FALL_SECONDS = 5.0
    // the bridge rush (wyvern/bridge.nut)
    BRIDGE_EMPTY_SECONDS = 10.0     // ends once nobody has been on the bridge this long (after someone stepped on)
    BRIDGE_ARRIVE_MAX = 90.0        // ...or if nobody steps on within this long
    BRIDGE_WAVE1 = 4                // wyverns at the start; BRIDGE_WAVE2 past a third of the way; the whole pool past two thirds
    BRIDGE_WAVE2 = 8
    BRIDGE_RING_OUT = 700.0         // patrol beside the bridge, this far out from its edge...
    BRIDGE_HEIGHT_MIN = 400.0       // ...this high over the deck
    BRIDGE_HEIGHT_MAX = 900.0
    BRIDGE_NEARBY = 1500.0          // humans this close to the bridge are targets too (after those on it)
    BRIDGE_LONE_RADIUS = 220.0      // a grab needs no other human this close (a straggler; normal grabs: GRAB_LONE_RADIUS)
    BRIDGE_THROW_OUT = 500.0        // a grabbed human is dropped this far out from the deck's edge
    DRAKE_SORTIE_FIRST = 8.0        // phase 3: a laser sortie (take off, a jump + a crouch laser, land) after this...
    DRAKE_SORTIE_EVERY = 22.0       // ...and this long after each landing
    DRAGON_MOUTH_FWD = 300.0    // mouth estimate when the model has no "mouth" attachment
    DRAGON_MOUTH_UP = 60.0

    // --- PACK + GRUDGES (pack.nut) ---
    PACK_CHANCE = 0.7           // PEAK: chance a qualifying attack opens a pack play
    PACK_MIN_GROUP = 2          // flush / pincer: target has this many humans near it
    PINCER_SHARE = 0.5          // strafe leaders: pincer vs flush
    PACK_OFFER_SECONDS = 10.0   // the partner must answer within this
    PACK_PARTNER_DELAY = 1.5    // the partner's next attack is pulled forward to this
    PACK_SCORE_BONUS = 4.0      // added to the play's attack for the partner
    FLUSH_RADIUS = 1400.0       // split-off humans within this of the flushed spot
    OVERWATCH_HEIGHT = 700.0    // partner circles this high above the perch
    OVERWATCH_WINDOW = 4.0      // "shooting the leader" = damage in the last N s
    GRUDGE_MIN_DAMAGE = 150.0   // a grudge needs at least this much from one player
    GRUDGE_SECONDS = 90.0
    GRUDGE_RETREAT_SCALE = 1.25 // angry: this much more damage to drive it off
    GRUDGE_PASS_HEIGHT = 420.0  // the tell: a low pass this high over the target
    GRUDGE_PASS_DIST = 350.0
    GRUDGE_PASS_SECONDS = 14.0
    GRUDGE_PASS_URGENCY = 0.6
    GRUDGE_FIRST_MIN = 1.0      // first attack this soon after the pass
    GRUDGE_FIRST_MAX = 3.0

    // --- TERRAIN (body.nut): flight floor from traces ---
    TERRAIN_EVERY = 3           // terrain traces every Nth tick (4 traces)
    TERRAIN_CLEARANCE = 300.0   // free flight: this high above the highest ground below / ahead
    TERRAIN_HARD_DECK = 50.0    // attacks with their own floor: never lower than this above the ground below
    TERRAIN_LOOKAHEAD = 1.3     // probe the ground this many seconds of travel ahead (and half that)
    TERRAIN_AHEAD_UP = 1500.0   // ahead probes start this high above the wyvern (see cliffs above it)
    TERRAIN_DEPTH = 12000.0
    GROUND_GRID = true          // ground probes from the baked grid where it is exact (core/ground.nut; maps with one)...
    GROUND_FLAT = 32.0          // ...cells whose top varies by at most this (the answer errs high by up to this)
    PROBE_STAGGER = false       // spread the creatures' probe ticks over the server ticks (body.nut tickPhase). OFF:
                                // measured 2026-10-07 over 12 base seeds, stoops struck 34/66 with it vs 44/66 without
                                // (old code 47/71) - and it only smooths frames, no single think gets cheaper
    SHELL_ESCAPE = true        // inside a mesa's displacement shell (field solid, column top above): floor = the top
    TERRAIN_FALL_RATE = 600.0   // the floor sinks this fast (u/s) once the ground falls away
    TERRAIN_CLIMB_ANGLE = 35.0  // steepest climb when below the floor...
    TERRAIN_CLIMB_PER = 12.0    // ...reached this many units under it per extra degree
    TERRAIN_PITCH_RATE = 70.0   // deg/s pitch-up when below the floor or pulling out of a dive (normal: PITCH_RATE)
    PULLOUT_MARGIN = 40.0       // dive safety: the pull-out arc bottoms out this far above the floor
    TERRAIN_CEIL_LOOK = 600.0   // ceiling trace length
    TERRAIN_CEIL_CLEAR = 200.0  // stay this far under a ceiling
    TERRAIN_SOLID_PAD = 20.0    // last resort: pushed up out of the ground to this height above it...
    TERRAIN_PUSH_RATE = 1500.0  // ...at this rate
    // gaps (body.nut threading, brain.nut gap passes, director.nut talon_gap* markers)
    WING_HALF_SPAN = 300.0      // measured: 598 wing span at $scale 0.3856
    THREAD_CLIP_TOLERANCE = 0.25    // this share of the half span may clip (0.25: openings from ~450 wide)
    THREAD_RAY_LOW = 30.0       // span sweep rays this high above the feet...
    THREAD_RAY_HIGH = 110.0     // ...and this high (body ~145 tall)
    THREAD_FLOOR_CLEAR = 80.0   // threading: this far above the ground / water...
    THREAD_HEAD_ROOM = 150.0    // ...and the feet this far under the lintel
    THREAD_MAX_BANK = 25.0      // wings nearly level through a gap (enough bank to hold the centre line)
    THREAD_OPPORTUNISTIC = false    // feelers thread unmarked gaps on the way (off: measured 2.4x more collisions -
                                    // blind feelers through a 'gap' leave it too close to what was beside it)
    THREAD_MAX_OFF_GOAL = 30.0  // (opportunistic) only if the gap is roughly the way it is going
    GAP_CHANCE = 0.35           // node picks that route through a marked gap in reach
    GAP_MAX_DIST = 4500.0
    GAP_APPROACH = 1200.0       // entry / exit this far either side of the opening (a straight run-in)...
    GAP_PRE = 900.0             // ...and a lining-up point this far before the entry
    GAP_ENTRY_RADIUS = 350.0
    GAP_LATERAL = 200.0         // through only if this close to the gap's centre line (else round again)
    THREAD_CARROT = 400.0       // threading follows the centre line: carrot this far ahead on it
    GAP_ALIGN = 20.0            // through only if heading within this of the gap's axis (the run-in lines it up)...
    GAP_HEIGHT_SLACK = 220.0    // ...and this close to the opening's height (else round again)
    GAP_APPROACH_DROP = 150.0   // on the way in it may descend to the opening's height minus this
    GAP_PASS_SECONDS = 45.0
    GAP_COOLDOWN = 40.0         // after a pass (done or not), no new one for this long
    HOVER_MIN_CLEAR = 360.0     // hover point at least this high above the ground below it (> TERRAIN_CLEARANCE)
    DESCEND_FLOOR_SLACK = 150.0 // a descent spiral ends this close to the terrain floor
    RUN_TERRAIN_CLEAR = 150.0   // strafe: ground along the line-up leg and run at least this far below the run height
    TERRAIN_ALARM_BELOW = 40.0  // terrain alarm: ground this close below the wyvern's height (or above) ahead
    TERRAIN_SIDESTEP = 70.0     // free flight: on the alarm, turn this far toward the more open side
    TERRAIN_CLIMBABLE = 500.0   // terrain ahead higher than this above the wyvern is a wall to fly round, not climb
    CLIMB_HERE_MAX_SECONDS = 25.0   // a ridge-crossing circle climb gives up after this
    CLIMB_HERE_SEARCH = false       // place that circle where its whole ring is open air (8 directions x 3 distances)...
    CLIMB_HERE_MARGIN = 200.0       // ...with this much ring margin (else: blindly ahead, as before 2026-10-06)
    STOOP_CHASE_RADII = 2.5     // stoop at its floor further than this many hit radii from the prey: pull up
    STOOP_ABORT_ANGLE_OFF = 75.0    // in the dive, prey further off the nose than this: pull up
    STOOP_RUNWAY = 1500.0       // stoop only if the ground this far past the prey (along the dive)...
    STOOP_RUNWAY_RISE = 200.0   // ...rises no more than this above the prey's ground
    DIVE_PATH_CLEAR = 250.0     // stoop: the straight dive line stays this high above the ground...
    DIVE_PATH_SKIP_END = 400.0  // ...except over its last stretch (the target's own ground)

    // --- hardening ---
    AVOID_EVERY = 2             // look-ahead traces every Nth tick (3 measured worse for grab dives: body.nut ResetProbeTicks)
    RETREAT_LIMIT_SPEED = 400.0 // retreat watchdog: the way out at this speed (+10 s) - a 12k map retreat took ~40 s
    STEP_SWEEP = true           // every tick: the step must not pass through anything (body.nut Update) - 1 trace / tick
    // the baked clearance field (maps/<map>_field.nut; core/field.nut) - only maps that have one
    FIELD_STEER = false         // steer away from walls / cliff faces the field sees ahead
    FIELD_LOOK_SECONDS = 1.0    // ...this far ahead on the flight path
    FIELD_SAFE = 300.0          // ...when the field has less room there (it reads ~130 under the truth)
    FIELD_WALL_MAX_UP = 0.7     // ...and the open side is sideways (|up component| below this; else it is ground below)
    FIELD_RELEASE = 600.0       // the escape holds until this much room ahead AND toward the goal
    FIELD_PATHS = false         // patrol: skip next nodes whose straight path is tight...
    FIELD_PATH_CLEAR = 400.0    // ...the field's least room along it below this
    // --- round telemetry (pacing.nut): scriptdata/talon_telemetry_NNN.txt, the last 100 rounds ---
    TELEMETRY = true
    TELEMETRY_EVERY = 30.0      // humans alive + their route progress this often (plus every infection / death)
    TELEMETRY_CAP = 15800       // the round file's size (VScript files ~16 KB)...
    TELEMETRY_RESERVE = 2500    // ...of which flight lines may not use the last this much (deaths / samples / end first)
    TELEMETRY_DIVES = true      // + one line per grab attempt in talon_dives_NNN.txt (the grab net's features + outcome,
                                // ~130 bytes; same 100-round cycle; not printed) - mapper 2026-10-14. Needs TELEMETRY
    TELEMETRY_FLUSH = 5.0       // the file is rewritten at most this often (and at the round's start / end)

    // --- screen shake (core/util.nut Shake): [amplitude 0-16, frequency, duration s, radius] - wing wash = particle + shake ---
    SHAKE_DRAKE_LAND = [12.0, 40.0, 1.2, 2800.0]      // (mapper 2026-10-12: not noticed - the radii were under his arena's 1180, and it fades linearly)
    SHAKE_DRAKE_CRASH = [15.0, 50.0, 1.6, 3000.0]
    SHAKE_DRAKE_DEATH = [16.0, 45.0, 2.2, 3500.0]
    SHAKE_DRAKE_TAKEOFF = [7.0, 35.0, 1.0, 2400.0]
    SHAKE_DRAGON_CRASH = [12.0, 40.0, 1.2, 1800.0]

    // --- spire watch-perches (watch.nut; spots = Talon.Map.watch from info_target talon_perch_*) ---
    PERCH_FINAL_BELOW_PATH = 120.0  // a perch final starts no lower than this under its glide path
    PERCH_ALARM_SLACK = 24.0   // a perch / spire landing ignores the terrain alarm for ground up to this far above its spot
    WATCH_ON = true
    WATCH_CHECK = 6.0           // a patrolling wyvern rolls for a watch once per this many s...
    WATCH_CHANCE = 0.2          // ...with this chance
    WATCH_MAX_ACTIVE = 1        // wyverns on spires at once ("occasionally" - mapper 2026-10-07)
    WATCH_GAP = 90.0            // s between the starts of two watches (any wyverns; 25 s kept a spire always occupied)
    WATCH_EYE_FWD = 180.0       // the look-down ray starts this far out toward the human (over the spire's edge)...
    WATCH_EYE_UP = 120.0        // ...and this high above the spire top
    WATCH_RANGE = 5000.0        // only spires this close (2D) to the wyvern
    WATCH_MIN = 12.0            // time on the spire (s) when nothing comes by
    WATCH_MAX = 25.0
    WATCH_SETTLE = 1.5          // first look round after the landing
    WATCH_SCAN = 1.0            // looks for humans below this often
    WATCH_BELOW = 250.0         // humans at least this far below the spire top count as "below"
    WATCH_STRIKE_RANGE = 2600.0 // 2D reach of the ambush (and of the looking)
    WATCH_STRIKE_AIM = 20.0     // dives off once facing the prey within this many degrees...
    WATCH_STRIKE_TURN = 140.0   // ...turning at this rate (deg/s)...
    WATCH_STRIKE_TURN_MAX = 2.0 // ...or after this long anyway
    WATCH_SPOOK_SHARE = 0.35    // this share of its retreat threshold in damage: it leaves the spire
    WATCH_ROAR_MIN = 7.0        // a roar now and then while it watches
    WATCH_ROAR_MAX = 15.0
    WATCH_JITTER_CHANCE = 0.3   // idle_jitter / _2 instead of idle

    STATE_LIMITS = {            // watchdog: max seconds per state (then retreat / despawn)
        ENTER = 25.0, STRAFE = 45.0, PERCH = 100.0, WATCH = 100.0, GRAB = 55.0, HOVER = 35.0, STOOP = 25.0, SWEEP = 55.0, STUN = 20.0,
        RECOVER = 20.0, RETREAT = 30.0           // (RETREAT: at least - each retreat gets 10 s + its distance at RETREAT_LIMIT_SPEED)
    }

    // --- anim picker ---
    FAST_GLIDE_SPEED = 580.0
    BANK_CLIP_ON = 16.0         // hysteresis: enter bank clips above, leave below OFF
    BANK_CLIP_OFF = 9.0
    DIVE_CLIP_ANGLE = 22.0
    CLIMB_CLIP_ANGLE = 10.0
}

// The server's own tuning (mapper 2026-10-13): scriptdata/talon_tuning.txt on the server (cstrike/scriptdata), lines
// NAME=value - read at map start (and by `script Talon.ReloadTuning()`). Numbers / true-false only, and only names that
// exist here: anything else is reported and skipped. No file = the map's own values.
// A reload first puts back the map's own value of everything the file set last time (a line deleted or commented out
// on the server then takes effect at the next `!talon refresh`, not only at the next map). TuningSet: name -> map value.
::Talon.TuningSet <- {}
// One setting from text (the file, or `!talon set` in chat): null when applied, else why not. The map's own value is
// kept in TuningSet, so the next reload puts it back.
::Talon.SetTuning <- function(k, v)
{
    if (!(k in Talon.Tuning)) return "unknown name " + k
    local old = Talon.Tuning[k]
    local t = typeof old
    local nv = null
    try
    {
        if (t == "integer") nv = v.tointeger()
        else if (t == "float") nv = v.tofloat()
        else if (t == "bool")
        {
            if (v == "true" || v == "1") nv = true
            else if (v == "false" || v == "0") nv = false
            else return k + " takes true or false, not " + v
        }
        else return k + " is not a number"
    }
    catch (e) { return "bad value for " + k + ": " + v }
    Talon.Tuning[k] = nv
    if (!(k in Talon.TuningSet)) Talon.TuningSet[k] <- old
    return null
}
::Talon.ReloadTuning <- function()
{
    foreach (k, v in Talon.TuningSet) Talon.Tuning[k] = v
    Talon.TuningSet = {}
    local txt = null
    try { txt = FileToString("talon_tuning.txt") } catch (e) {}
    if (txt == null || txt == "") return 0
    local n = 0
    foreach (line in split(txt, "\n"))
    {
        local l = strip(line)
        if (l == "" || l.find("//") == 0 || l.find("#") == 0) continue
        local eq = l.find("=")
        if (eq == null) { printl("[Talon] talon_tuning.txt: no '=' in: " + l); continue }
        local k = strip(l.slice(0, eq)), v = l.slice(eq + 1)
        local cm = v.find("//")
        if (cm != null) v = v.slice(0, cm)                 // (a comment after the value)
        v = strip(v)
        local err = Talon.SetTuning(k, v)
        if (err != null) { printl("[Talon] talon_tuning.txt: " + err + " - skipped"); continue }
        printl("[Talon] tuning from the server: " + k + " = " + Talon.Tuning[k])
        n++
    }
    return n
}
Talon.ReloadTuning()

IncludeScript("talon_v2/core/util.nut")
IncludeScript("talon_v2/core/field.nut")      // the baked clearance field (loaded with the map table below)
IncludeScript("talon_v2/core/route.nut")      // the round's route (grab drops never forward; loaded with the map table)
IncludeScript("talon_v2/core/ground.nut")     // the baked ground grid (GroundBelow without a trace; loaded with the map table)
IncludeScript("talon_v2/core/holds.nut")      // holds as grab drops + the carried name (found at each round start)
IncludeScript("talon_v2/core/seals.nut")      // the guardians' seals: weaken Drake, slow their carriers, no fall damage
IncludeScript("talon_v2/core/crumbs.nut")     // breadcrumbs: survivable grabs go back to the human's own past spot
IncludeScript("talon_v2/core/sound.nut")
IncludeScript("talon_v2/core/debug.nut")
IncludeScript("talon_v2/core/damage.nut")
IncludeScript("talon_v2/core/chat.nut")        // !talon refresh for the server's staff (SteamIDs)
IncludeScript("talon_v2/core/nuke.nut")        // the end-round nuke: Talon.Nuke.Fire()
IncludeScript("talon_v2/core/effects.nut")     // the mapper's extra particles (FX_*)
IncludeScript("talon_v2/wyvern/clips.nut")
IncludeScript("talon_v2/wyvern/profiles.nut")     // after clips.nut (and Tuning): per-creature flight data
IncludeScript("talon_v2/wyvern/fx.nut")
IncludeScript("talon_v2/wyvern/body.nut")
IncludeScript("talon_v2/wyvern/brain.nut")
IncludeScript("talon_v2/wyvern/perch.nut")
IncludeScript("talon_v2/wyvern/ground.nut")
IncludeScript("talon_v2/wyvern/ground2.nut")    // the ground brain v2 (GROUND_V2)
IncludeScript("talon_v2/wyvern/grab.nut")
IncludeScript("talon_v2/wyvern/grablearn.nut")   // the grab-line predictor net (off by default)
IncludeScript("talon_v2/core/movepredict.nut")   // where a human will be (GRAB_LEAD_MODE)
try { IncludeScript("talon_v2/wyvern/movenet_weights.nut") } catch (e) {}   // its weights (pipeline/talon_move_predict.py)
try { IncludeScript("talon_v2/wyvern/grabnet_weights.nut") } catch (e) {}   // its weights, when trained
IncludeScript("talon_v2/wyvern/airattacks.nut")
IncludeScript("talon_v2/wyvern/breathstream.nut")    // breath damage = the visible flame (before dragon.nut: class methods)
IncludeScript("talon_v2/wyvern/wash.nut")            // wing wash: a ground ring under low flyers
IncludeScript("talon_v2/wyvern/moments.nut")         // pass gusts, ledge dust, roar blast, smoulder, arena embers
try { IncludeScript("talon_v2/particle_reach.nut") } catch (e) {}     // the breath particles' measured reach (talon_particles.py)
IncludeScript("talon_v2/wyvern/director.nut")
IncludeScript("talon_v2/wyvern/pacing.nut")     // after director.nut: adds Talon.Director.SetBeat / ZombiesReleased
IncludeScript("talon_v2/wyvern/pack.nut")
IncludeScript("talon_v2/wyvern/bridge.nut")      // the bridge rush (after the fourth seal)
IncludeScript("talon_v2/wyvern/watch.nut")       // spire watch-perches (before dragon.nut: a class method set)
IncludeScript("talon_v2/core/items.nut")         // the humans' items (before dragon.nut: a class method set)
try { IncludeScript("talon_v2/talon_letterbox.nut") } catch (e) {}   // the mapper's film pass + bars (mj_cinematic): CinematicOn(), Letterbox(in, s)
try { IncludeScript("talon_v2/talon_titlecard.nut") } catch (e) {}   // the mapper's animated title card (mj_titlecard): TitleCard()
IncludeScript("talon_v2/core/cine.nut")          // comma-free calls for the map: Talon.Cine.BarsIn() / BarsOut()
try { IncludeScript("talon_v2/maps/" + Talon.MapData() + "_cine.nut") } catch (e) {}   // baked camera sequences (talon_cine_bake.py)
try { Talon.Cine.Load() } catch (e) {}          // the intro read now (scriptdata working copy, else the baked one)
IncludeScript("talon_v2/wyvern/dragon.nut")      // extends Talon.Wyvern with every method above
IncludeScript("talon_v2/wyvern/drake.nut")       // the end boss (its own creature, no wyvern base)
IncludeScript("talon_v2/wyvern/drake2.nut")      // Drake v2 (DRAKE_V2)
IncludeScript("talon_v2/wyvern/drake_stand.nut")  // Drake's last stand: Talon.Drake.LastStand() (after drake2.nut: wraps ThinkInner)

// per-map node table; checked by its effect, not IncludeScript's return value
if ("Map" in Talon) delete Talon.Map
// (CS:S throws when the file is missing: a map compiled under a new name has no table yet - say so, don't crash)
try { IncludeScript("talon_v2/maps/" + Talon.MapData() + ".nut") } catch (e) {}
if ("Map" in Talon) Talon.Util.Log("map " + GetMapName() + " -> data talon/maps/" + Talon.MapData())
if ("Map" in Talon) Talon.Field.Load(Talon.MapData())
if ("Map" in Talon) Talon.Route.Load(Talon.MapData())
if ("Map" in Talon) Talon.Ground.Load(Talon.MapData())
// the mapper's particle systems (particles/talon_pfx.pcf, listed in maps/<map>_particles.txt): precached once
if ("PrecacheEntityFromTable" in getroottable())
    foreach (pn in [Talon.Tuning.WYVERN_BREATH_PARTICLE, Talon.Tuning.WYVERN_BREATH_PARTICLE_LONG, Talon.Tuning.DRAGON_BREATH_PARTICLE,
                    Talon.Tuning.DRAGON_BREATH_PARTICLE_LONG, Talon.Tuning.DRAKE_BREATH_PARTICLE, Talon.Tuning.FIRE_PATCH_PARTICLE,
                    Talon.Tuning.DRAKE_FIREBALL_PARTICLE, Talon.Tuning.DRAKE_FIREBALL_IMPACT_PARTICLE, Talon.Tuning.WASH_PARTICLE_WYVERN,
                    Talon.Tuning.WASH_PARTICLE_DRAGON, Talon.Tuning.WASH_PARTICLE_DRAKE, Talon.Tuning.DRAKE_LAND_DUST_PARTICLE,
                    Talon.Tuning.WASH_PARTICLE_WATER, Talon.Tuning.PASS_GUST_PARTICLE, Talon.Tuning.LEDGE_DUST_PARTICLE,
                    Talon.Tuning.ROAR_BLAST_PARTICLE, Talon.Tuning.SMOULDER_PARTICLE, Talon.Tuning.ARENA_EMBERS_PARTICLE,
                    Talon.Tuning.FX_LASER_TRAIL, Talon.Tuning.FX_DRAKE_ENRAGED, Talon.Tuning.FX_GUARDIAN_FLEE, Talon.Tuning.FX_SEAL_CARRIER,
                    Talon.Tuning.FX_HOLD_OPEN, Talon.Tuning.FX_SAND_TRICKLE, Talon.Tuning.FX_SEA_SPRAY,
                    Talon.Tuning.FX_LAST_STAND_SHOCK, Talon.Tuning.FX_LAST_STAND_PLUME,
                    Talon.Tuning.DRAKE_ULT_BEAM_PARTICLE, Talon.Tuning.DRAKE_ULT_CHARGE_PARTICLE, Talon.Tuning.FX_DUST_DEVIL])
        if (pn != "") PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = pn })
if ("PrecacheEntityFromTable" in getroottable())
    foreach (k, pn in Talon.Tuning.ITEM_FX) if (pn != "") PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = pn })
if ("PrecacheSound" in getroottable())
    foreach (k, snd in Talon.Tuning.ITEM_SOUNDS) if (snd != "") PrecacheSound(snd)
if ("PrecacheSound" in getroottable() && Talon.Tuning.DRAKE_LASER_SOUND != "") PrecacheSound(Talon.Tuning.DRAKE_LASER_SOUND)
::Talon.mainEnt <- self
// The engine sets activator / caller only while an Input<name> hook of this entity runs - NOT inside the code a
// RunScriptCode then runs (condump008 2026-10-11: every item press arrived with no player). The hook keeps them for
// Talon.Items.Use(); returning true lets the input go on.
function InputRunScriptCode() { ::TalonInput <- { activator = activator, caller = caller, at = Time() }; return true }
if ("Map" in Talon) Talon.Director.Init(self)
else Talon.Util.Log("no map table talon/maps/" + Talon.MapData() + ".nut - creatures disabled. Make one: "
    + "python pipeline/talon_prep_map.py <the map's vmf> --name " + Talon.MapData())

::Talon.Debug <- function(on) { ::Talon.DEBUG <- on }
