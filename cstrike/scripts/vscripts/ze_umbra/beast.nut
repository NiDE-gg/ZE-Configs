// =====================================================================================================================
// beast.nut — Beast (Sulyvahn), version v2 (CS:S). Remplace ze_umbra/beast.nut (chemin changé par le stripper).
// Tout le comportement est dans ze_umbra/npc_v2_core.nut (patrouille, poursuite, encerclement, mémoire, marches,
// collision entre NPC, recul, mort). Ici seulement ce qui est propre à ce NPC ; tous les autres réglages du cœur
// peuvent être changés de la même façon (voir la liste en haut de npc_v2_core.nut).
// Note : géant : boîte de 128 (l'originale de 432 de long ne tournait pas avec lui et accrochait le relief), hurt devant jusqu'à 195 u -> arrêt à 150 u, bien dans la portée, pas d'encerclement, tourne lentement ; fondu après 3 s comme l'original.
// =====================================================================================================================
DoIncludeScript("ze_umbra/npc_v2_core", this);

NAME_PREFIX          = "beast_";
HULL_MINS            = Vector(-64, -64, 56);
HULL_MAXS            = Vector(64, 64, 128);
COLLISION_GROUP      = 10;
RADIUS               = 60.0;      // collision entre NPC : hitbox 384 x 96 : corps très allongé
BODY_HALF            = 135.0;
CHASE_SPEED          = 140.0;
SEARCH_SPEED         = 140.0;
STOP_RADIUS          = 150.0;
RESUME_RADIUS        = 190.0;
TURN_RATE            = 120.0;
SENSE_RADIUS         = 280.0;
MAX_Z_DIFF           = 200.0;
GROUND_HALF          = 90.0;
ENCIRCLE             = false;
MAP_ATTACK_TURN      = 90.0;
PATROL_SPEED         = 60.0;
PATROL_TURN_RATE     = 60.0;
PATROL_STEP_MIN      = 250.0;
PATROL_STEP_MAX      = 550.0;
ANIM_IDLE            = "idle";
ANIM_RUN             = "run";
ANIM_WALK            = "walk_f";      // modèle de custom/umbra (walk_f, pas walk_all)
ANIM_DEATH           = "death1";
STUN_ANIM            = "";             // pas d'étourdissement : ni saut arrière ni teinte bleue (02/12)
POISE                = 400.0;
DEATH_SOUND          = "beast/roar.mp3";
FADE_DELAY           = 3.0;
FADE_TIME            = 3.0;
KILL_DELAY           = 6.1;
