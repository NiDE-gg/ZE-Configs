// =====================================================================================================================
// andre.nut — Andre, version v2 (CS:S). Remplace ze_umbra/andre.nut (chemin changé par le stripper).
// Tout le comportement est dans ze_umbra/npc_v2_core.nut (patrouille, poursuite, encerclement, mémoire, marches,
// collision entre NPC, recul, mort). Ici seulement ce qui est propre à ce NPC ; tous les autres réglages du cœur
// peuvent être changés de la même façon (voir la liste en haut de npc_v2_core.nut).
// Note : hurt devant jusqu'à 28 u (enfant du modèle, pas de la hitbox) -> arrêt à 20 u, bien dans la portée ; hitbox à 9 999 999 PV + compteur de la map : le recul et l'étourdissement lisent la baisse de PV de la hitbox.
// =====================================================================================================================
DoIncludeScript("ze_umbra/npc_v2_core", this);

NAME_PREFIX          = "andre_";
RADIUS               = 20.0;      // collision entre NPC : comme le knight
BODY_HALF            = 0.0;
CHASE_SPEED          = 230.0;
STOP_RADIUS          = 20.0;
RESUME_RADIUS        = 28.0;
ENCIRCLE_RADIUS      = 20.0;
ANIM_IDLE            = "idle";
ANIM_RUN             = "run";
ANIM_WALK            = "walk_all";
ANIM_DEATH           = "death1";
STUN_ANIM            = "";             // pas d'étourdissement : ni saut arrière ni teinte bleue (02/12)
POISE                = 300.0;
DEATH_SOUND          = "m4dara/npc/ds3_wraith_die.mp3";
