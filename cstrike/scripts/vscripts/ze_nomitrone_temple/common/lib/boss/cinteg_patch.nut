// stripper 1.3 patch, included by ze_nomitrone_temple/common/mapcore.nut right after cinteg.nut + the zombies patch, every round.

// Aeon Vitalis: the heal opens fl_delay after the box calls it (leniency for people still shooting). Cancelled if the heal is
// stopped in between (g_func_cintegHealStop bumps i_gen, the boss end calls it) or the boss is no longer active.
::g_t_cintegHealPatch <- { fl_delay = 2.0 };
g_t_cintegAttacks.heal = function() {
    local i_gen = g_t_cintegHeal.i_gen;
    EntFireByHandle(g_ent_vscriptCore, "RunScriptCode", "g_func_cintegHealDelayed(" + i_gen + ")", g_t_cintegHealPatch.fl_delay, null, null);
    g_func_cintegCooldown(g_t_cintegHealPatch.fl_delay + g_t_cintegHeal.fl_duration + g_t_cintegHeal.fl_cooldown);
};
::g_func_cintegHealDelayed <- function(i_gen) {
    if (i_gen != g_t_cintegHeal.i_gen) { return; }
    local t_boss = g_func_bossGet("cinteg");
    if (t_boss == null || t_boss.str_state != "active") { return; }
    g_func_cintegHealCast();
};

// beam_4 (the twenty random bars): 40 -> 15 dps. The bars overlap a lot and every bar is its own trigger_hurt, so a crossing stacks.
foreach (t_variant in g_t_cintegBeam.arr_variants) {
    if (t_variant.str_particle == "verd_nomitrone_temple-cinteg_attack_beam_4") {
        if ("fl_damage" in t_variant) { t_variant.fl_damage = 15.0; } else { t_variant.fl_damage <- 15.0; }
    }
}

// boss_trap: 1 -> 10 dps. trigger_hurt deals damage / 2 every half second, so 1 / s was 0.5 a tick and did nothing to an int health.
g_t_cintegTrap.fl_damage = 10.0;

// Gestalt: overheal cap 200 -> 250. A copy of main.nut's g_func_gestalt with only i_maxHp changed; main.nut queues "g_func_gestalt()" 0.5 s
// after its include and the name resolves when that fires, so this definition (included right after) is the one that runs.
::g_func_gestalt <- function() {
    if (Entities.FindByName(null, "s1-item-gestalt") == null) {
        SpawnEntityFromTable("weapon_elite", { targetname = "s1-item-gestalt", origin = Vector(832, -6840, -376), angles = "0 0 0" });
    }
    g_func_itemCreate("gestalt", {
        str_weapon = "s1-item-gestalt", str_name = "Gestalt", fl_cooldown = 60, bool_transient = true,
        arr_attach = [
            { str_particle = "verd_nomitrone_temple-item_gestalt_item", vec3_offset = Vector(32, 0, 8) },
            { str_name = "s1-item-gestalt-hitbox", vec3_offset = Vector(0, 0, 64) },
        ],
        func_use = g_t_itemLib.healZone("s1-item-gestalt-hitbox", 5, 7.0, {
            str_aura = "verd_nomitrone_temple-item_gestalt", vec3_auraOffset = Vector(0, 0, 0), i_maxHp = 250,
        }),
    });
}
