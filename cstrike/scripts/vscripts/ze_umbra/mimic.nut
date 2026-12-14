// =====================================================================================================================
// mimic.nut — Mimic, version v2 (CS:S). Remplace ze_umbra/mimic.nut (chemin changé par le stripper).
// Tout le comportement est dans ze_umbra/npc_v2_core.nut (patrouille, poursuite, encerclement, mémoire, marches,
// collision entre NPC, recul, mort). Ici seulement ce qui est propre à ce NPC ; tous les autres réglages du cœur
// peuvent être changés de la même façon (voir la liste en haut de npc_v2_core.nut).
// Note : hurt devant jusqu'à 41 u -> arrêt à 27 u, bien dans la portée du joueur ; se réveille (WakeUp) 4,5 s avant de bouger, comme l'original.
// =====================================================================================================================
DoIncludeScript("ze_umbra/npc_v2_core", this);

NAME_PREFIX          = "mimic_";
HULL_MINS            = Vector(-20, -20, 24);
HULL_MAXS            = Vector(20, 20, 80);
RADIUS               = 20.0;      // collision entre NPC : comme le knight
BODY_HALF            = 0.0;
CHASE_SPEED          = 210.0;
STOP_RADIUS          = 27.0;
RESUME_RADIUS        = 41.0;
AGGRO_RADIUS         = 1200.0;
ENCIRCLE_RADIUS      = 27.0;
ANIM_IDLE            = "Idle";
ANIM_RUN             = "RunF";
ANIM_WALK            = "WalkF";
ANIM_DEATH           = "Death";
STUN_ANIM            = "";             // pas d'étourdissement : ni saut arrière ni teinte bleue (02/12)
SPAWN_ANIM           = "WakeUp";
SPAWN_TIME           = 4.5;
DEATH_SOUND          = "m4dara/npc/mimic_die_sound.mp3";
