// =====================================================================================================================
// blackknife.nut — Black Knife (assassin), version v2 (CS:S). Remplace ze_umbra/blackknife.nut (chemin changé par le stripper).
// Tout le comportement est dans ze_umbra/npc_v2_core.nut (patrouille, poursuite, encerclement, mémoire, marches,
// collision entre NPC, recul, mort). Ici seulement ce qui est propre à ce NPC ; tous les autres réglages du cœur
// peuvent être changés de la même façon (voir la liste en haut de npc_v2_core.nut).
// Note : hurt devant jusqu'à 40 u -> arrêt à 26 u, bien dans la portée ; les sorts du minuteur de la map (explosion, lame de feu, brume) l'arrêtent aussi le temps de l'animation.
// =====================================================================================================================
DoIncludeScript("ze_umbra/npc_v2_core", this);

NAME_PREFIX          = "black_knife_";
RADIUS               = 20.0;      // collision entre NPC : comme le knight
BODY_HALF            = 0.0;
CHASE_SPEED          = 210.0;
STOP_RADIUS          = 26.0;
RESUME_RADIUS        = 40.0;
ENCIRCLE_RADIUS      = 26.0;
ANIM_IDLE            = "idle";
ANIM_RUN             = "run";
ANIM_WALK            = "walk_all";
ANIM_DEATH           = "death3";
STUN_ANIM            = "";             // pas d'étourdissement : ni saut arrière ni teinte bleue (02/12)
DEATH_SOUND          = "m4dara/npc/npc_asn_death.mp3";
