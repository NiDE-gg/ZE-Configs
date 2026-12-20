// =====================================================================================================================
// golem.nut — golem de ze_djinn (CS:S)
// Même cœur que les NPC d'umbra (npc_djinn.nut + npc_v2_core.nut). Remplace les triggers devant / gauche / droite et les phys_thruster.
// Attaques, dégâts, vie et mort : 100 % la map. Le script n'inflige aucun dégât, il ne fait que déplacer le NPC.
// Le hurt va jusqu'à 192 u devant lui : arrêt à 120 u, bien dans la portée.
// =====================================================================================================================
DoIncludeScript("ze_djinn/npc_djinn", this);

NAME_PREFIX          = "golem_";
HULL_MINS            = Vector(-24, -24, 40);
HULL_MAXS            = Vector(24, 24, 110);
RADIUS               = 80.0;
CHASE_SPEED          = 250.0;      // comme un joueur
SEARCH_SPEED         = 250.0;      // comme un joueur
STOP_RADIUS          = 120.0;
RESUME_RADIUS        = 160.0;
TURN_RATE            = 180.0;
AGGRO_RADIUS         = 1800.0;      // portée du trigger d'origine (1792)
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

// attaque vent (golem_wind_timer de la map, 6 s, animation golem_attack_windmill) : au lieu de rester figé, le golem
// avance plus vite vers sa cible, comme une tornade qui traverse la map (son push de la map le suit)
WIND_SPEED           <- 330.0;     // plus vite qu'un joueur (250)
WIND_TURN            <- 200.0;
WIND_ANIM            <- "golem_attack_windmill";
function WindStart()
{
	CHASE_SPEED = WIND_SPEED;
	MAP_ATTACK_TURN = WIND_TURN;
	if (STATE == ST_DEAD || IS_BROKEN || SPAWNING) return;
	// on passe tout de suite en attaque de la map : la poursuite ne remet plus sa marche par-dessus l'animation qui tourne
	if (ENEMY == null) LookForEnemy();
	SetState(ST_MAPATTACK);
	CUR_ANIM = WIND_ANIM;
	ANIM_T = Time();
	if (MODEL != null && MODEL.IsValid())
	{
		EntFireByHandle(MODEL, "SetAnimation", WIND_ANIM, 0.05, null, null);          // après celle de la map (0,02)
		EntFireByHandle(MODEL, "SetDefaultAnimation", WIND_ANIM, 0.07, null, null);
	}
}
function WindEnd()
{
	CHASE_SPEED = 250.0;
	MAP_ATTACK_TURN = 120.0;
}
