// =====================================================================================================================
// basalisk.nut — Basilisk, version v2 (CS:S). Remplace ze_umbra/basalisk.nut (chemin changé par le stripper).
// Tout le comportement est dans ze_umbra/npc_v2_core.nut (patrouille, poursuite, encerclement, mémoire, marches,
// collision entre NPC, recul, mort). Ici seulement ce qui est propre à ce NPC ; tous les autres réglages du cœur
// peuvent être changés de la même façon (voir la liste en haut de npc_v2_core.nut).
// Note : hurt devant jusqu'à 48 u -> arrêt à 31 u, bien dans la portée ; la fumée (att1) part devant lui.
// =====================================================================================================================
DoIncludeScript("ze_umbra/npc_v2_core", this);

NAME_PREFIX          = "basalisk_";
RADIUS               = 20.0;      // collision entre NPC : hitbox 88 x 64 : corps allongé
BODY_HALF            = 22.0;
GROUND_HALF          = 24.0;
CHASE_SPEED          = 210.0;
STOP_RADIUS          = 31.0;
RESUME_RADIUS        = 48.0;
ENCIRCLE_RADIUS      = 31.0;
ANIM_IDLE            = "Idle";
ANIM_RUN             = "RunF";
ANIM_WALK            = "WalkF";
ANIM_DEATH           = "Death";
STUN_ANIM            = "";             // pas d'étourdissement : ni saut arrière ni teinte bleue (02/12)
DEATH_SOUND          = "roach/ds1/basilisk/c3270_v_dead.wav.mp3";
