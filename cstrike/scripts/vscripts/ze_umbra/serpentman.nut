// =====================================================================================================================
// serpentman.nut — Serpent mage, version v2 (CS:S). Remplace ze_umbra/serpentman.nut (chemin changé par le stripper).
// Tout le comportement est dans ze_umbra/npc_v2_core.nut (patrouille, poursuite, encerclement, mémoire, marches,
// collision entre NPC, recul, mort). Ici seulement ce qui est propre à ce NPC ; tous les autres réglages du cœur
// peuvent être changés de la même façon (voir la liste en haut de npc_v2_core.nut).
// Note : hurt devant jusqu'à 46 u -> arrêt à 30 u, bien dans la portée ; le poison (att4) part devant lui : il reste face à la cible pendant le sort.
// =====================================================================================================================
DoIncludeScript("ze_umbra/npc_v2_core", this);

NAME_PREFIX          = "serpentman_";
RADIUS               = 20.0;      // collision entre NPC : comme le knight
BODY_HALF            = 0.0;
CHASE_SPEED          = 190.0;
STOP_RADIUS          = 30.0;
RESUME_RADIUS        = 46.0;
ENCIRCLE_RADIUS      = 30.0;
ANIM_IDLE            = "idle";
ANIM_RUN             = "run";
ANIM_WALK            = "walk_all";
ANIM_DEATH           = "death";
STUN_ANIM            = "";             // pas d'étourdissement : ni saut arrière ni teinte bleue (02/12)
DEATH_SOUND          = "roach/ds1/serpentmage/c2700_v_dead.mp3";
