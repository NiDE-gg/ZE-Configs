// =====================================================================================================================
// urkul.nut — urkul (ours) de ze_djinn (CS:S)
// Même cœur que les NPC d'umbra (npc_djinn.nut + npc_v2_core.nut). Remplace les triggers devant / gauche / droite et les phys_thruster.
// Attaques, dégâts, vie et mort : 100 % la map. Le script n'inflige aucun dégât, il ne fait que déplacer le NPC.
// Le hurt va jusqu'à 320 u devant lui : arrêt à 150 u, bien dans la portée.
// =====================================================================================================================
DoIncludeScript("ze_djinn/npc_djinn", this);

NAME_PREFIX          = "urkul_";
HULL_MINS            = Vector(-24, -24, 40);
HULL_MAXS            = Vector(24, 24, 110);
RADIUS               = 80.0;
CHASE_SPEED          = 270.0;      // joueur = 250
SEARCH_SPEED         = 270.0;      // joueur = 250
STOP_RADIUS          = 150.0;
RESUME_RADIUS        = 190.0;
TURN_RATE            = 220.0;
AGGRO_RADIUS         = 1800.0;      // portée du trigger d'origine (1792)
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
