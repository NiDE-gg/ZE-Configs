// =====================================================================================================================
// massofsouls.nut — Mass of Souls, version v2 (CS:S). Remplace ze_umbra/massofsouls.nut (chemin changé par le stripper).
// Tout le comportement est dans ze_umbra/npc_v2_core.nut (patrouille, poursuite, encerclement, mémoire, marches,
// collision entre NPC, recul, mort). Ici seulement ce qui est propre à ce NPC ; tous les autres réglages du cœur
// peuvent être changés de la même façon (voir la liste en haut de npc_v2_core.nut).
// Note : hurt devant jusqu'à 121 u -> arrêt à 80 u, bien dans la portée ; marche (walk_all) même en poursuite, comme l'original ; pas d'animation d'étourdissement -> jamais étourdi ; les relais de la map le figent (IS_BROKEN) pendant certaines attaques.
// =====================================================================================================================
DoIncludeScript("ze_umbra/npc_v2_core", this);

NAME_PREFIX          = "massofsouls_";
RADIUS               = 60.0;      // collision entre NPC : hitbox 192 x 160
BODY_HALF            = 30.0;
CHASE_SPEED          = 120.0;
SEARCH_SPEED         = 120.0;
STOP_RADIUS          = 80.0;
RESUME_RADIUS        = 120.0;
TURN_RATE            = 150.0;
ENCIRCLE_RADIUS      = 80.0;
ENCIRCLE_START       = 260.0;
GROUND_HALF          = 45.0;
PATROL_SPEED         = 55.0;
ANIM_IDLE            = "idle";
ANIM_RUN             = "walk_all";
ANIM_WALK            = "walk_all";
ANIM_DEATH           = "death";
STUN_ANIM            = "";
DEATH_SOUND          = "roach/ds1/massofsouls/c3500_v_dead.wav.mp3";
