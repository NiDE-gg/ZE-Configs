// golem.nut - golem settings. Replaces the old triggers and thrusters; attacks, damage and health from the map.

DoIncludeScript("ze_djinn/npc_djinn", this);

NAME_PREFIX          = "golem_";
HULL_MINS            = Vector(-24, -24, 40);
HULL_MAXS            = Vector(24, 24, 110);
RADIUS               = 80.0;
CHASE_SPEED          = 250.0;
SEARCH_SPEED         = 250.0;
STOP_RADIUS          = 120.0;
RESUME_RADIUS        = 160.0;
TURN_RATE            = 180.0;
AGGRO_RADIUS         = 1800.0;
LOSE_RADIUS          = 2600.0;
SENSE_RADIUS         = 300.0;
MAX_Z_DIFF           = 240.0;
GROUND_HALF          = 60.0;
ENCIRCLE             = false;
MAP_ATTACK_TURN      = 120.0;
PATROL_TURN_RATE     = 90.0;
PATROL_STEP_MIN      = 250.0;
PATROL_STEP_MAX      = 550.0;
ANIM_IDLE            = "idle";
ANIM_RUN             = "walk";
ANIM_WALK            = "walk";
ANIM_DEATH           = "golem_low_health";

// wind attack (6 s): the golem keeps moving, faster, instead of standing still
WIND_SPEED           <- 330.0;
WIND_TURN            <- 200.0;
WIND_ANIM            <- "golem_attack_windmill";
function WindStart()
{
	CHASE_SPEED = WIND_SPEED;
	MAP_ATTACK_TURN = WIND_TURN;
	if (STATE == ST_DEAD || IS_BROKEN || SPAWNING) return;
	if (ENEMY == null) LookForEnemy();
	SetState(ST_MAPATTACK);
	CUR_ANIM = WIND_ANIM;
	ANIM_T = Time();
	if (MODEL != null && MODEL.IsValid())
	{
		EntFireByHandle(MODEL, "SetAnimation", WIND_ANIM, 0.05, null, null);
		EntFireByHandle(MODEL, "SetDefaultAnimation", WIND_ANIM, 0.07, null, null);
	}
}
function WindEnd()
{
	CHASE_SPEED = 250.0;
	MAP_ATTACK_TURN = 120.0;
}
