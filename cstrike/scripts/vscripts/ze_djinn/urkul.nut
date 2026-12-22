// urkul.nut - urkul settings. Replaces the old triggers and thrusters; attacks, damage and health from the map.

DoIncludeScript("ze_djinn/npc_djinn", this);

NAME_PREFIX          = "urkul_";
HULL_MINS            = Vector(-24, -24, 40);
HULL_MAXS            = Vector(24, 24, 110);
RADIUS               = 80.0;
CHASE_SPEED          = 270.0;
SEARCH_SPEED         = 270.0;
STOP_RADIUS          = 150.0;
RESUME_RADIUS        = 190.0;
TURN_RATE            = 220.0;
AGGRO_RADIUS         = 1800.0;
LOSE_RADIUS          = 2600.0;
SENSE_RADIUS         = 300.0;
MAX_Z_DIFF           = 240.0;
GROUND_HALF          = 60.0;
ENCIRCLE             = false;
MAP_ATTACK_TURN      = 150.0;
PATROL_TURN_RATE     = 90.0;
PATROL_STEP_MIN      = 250.0;
PATROL_STEP_MAX      = 550.0;
ANIM_IDLE            = "idle";
ANIM_RUN             = "run";
ANIM_WALK            = "walk";
ANIM_DEATH           = "dying_from_front";
