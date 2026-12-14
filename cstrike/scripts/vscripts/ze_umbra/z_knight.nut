// =====================================================================================================================
// z_knight.nut — knight de ze_umbra (dark wraith), version v2 (CS:S). Remplace ze_umbra/z_knight.nut (stripper) : seul le
// keyvalue vscripts change dans la map.
// Depuis le 02/12 il utilise le même cœur que les autres NPC (ze_umbra/npc_v2_core.nut) : patrouille, poursuite,
// encerclement, mémoire, marches, collision entre NPC, recul, étourdissement, mort.
// Attaques et dégâts : 100 % la map (knight_Hurt + knight_anim_case + relais knight_att1..6). Le script n'inflige aucun
// dégât et ne coupe plus knight_Hurt  ; il continue d'avancer pendant les attaques, comme l'original.
// (L'ancienne version avec attaque en cône est archivée : Documents\ze_umbra_knight\archive\z_knight_v2_cone_0212.nut)
// Note : knight_Hurt va jusqu'à 29 u devant lui -> arrêt à 20 u, bien dans la portée du joueur pour que le trigger le touche.
// =====================================================================================================================
DoIncludeScript("ze_umbra/npc_v2_core", this);

NAME_PREFIX          = "knight_";
RADIUS               = 20.0;
CHASE_SPEED          = 190.0;
STOP_RADIUS          = 20.0;
RESUME_RADIUS        = 29.0;
ENCIRCLE_RADIUS      = 20.0;
ANIM_IDLE            = "Idle";
ANIM_RUN             = "RunF";
ANIM_WALK            = "WalkF";
ANIM_DEATH           = "Death";
STUN_ANIM            = "";             // pas d'étourdissement : ni saut arrière (DodgeB) ni teinte bleue (02/12)
DEATH_SOUND          = "m4dara/npc/ds3_wraith_die.mp3";
