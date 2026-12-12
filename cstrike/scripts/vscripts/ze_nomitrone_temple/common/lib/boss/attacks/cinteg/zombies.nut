// emergency patch of verd/common/lib/boss/attacks/cinteg/zombies.nut: steps run on entity I/O (not boss timers), Stop sends sent zombies back

::g_t_cintegZombies <- {
    str_indic        = "s1-cinteg-zombie-indic",
    str_send         = "s1-cinteg-zombie-send",
    str_mark         = "verd_nomitrone_temple-cinteg_attack_zombie-send_1",
    str_return       = "s1-ztp-arena",
    fl_watch         = 5.0,
    fl_stay          = 8.0,
    fl_tick          = 0.2,
    fl_moveThreshold = 8.0,
    fl_wallMargin    = 192.0,
    fl_pillarMargin  = 96.0,
    fl_pillarOffset  = 731.0,
    fl_pillarHalf    = 91.0,
    fl_spreadStep    = 40.0,
    fl_cooldown      = 10.0,
    i_tries          = 40,
    i_gen            = 0,
    t_cast           = null,
};
g_func_cintegApplyTune("zombies", g_t_cintegZombies);

::g_func_cintegZombiesQueue <- function(str_code, fl_delay) {
    local ent_core = g_func_getVscriptCore();
    if (ent_core == null) { error("[cinteg] zombies: no core entity, [" + str_code + "] dropped\n"); return; }
    EntFireByHandle(ent_core, "RunScriptCode", str_code, fl_delay, null, null);
}

::g_func_cintegZombiesSpot <- function() {
    local z = g_t_cintegZombies;
    local t_arena = g_func_cintegArena();
    local vec3_c = t_arena.vec3_center;
    local fl_minX = t_arena.vec3_min.x + z.fl_wallMargin;
    local fl_maxX = t_arena.vec3_max.x - z.fl_wallMargin;
    local fl_minY = t_arena.vec3_min.y + z.fl_wallMargin;
    local fl_maxY = t_arena.vec3_max.y - z.fl_wallMargin;
    local fl_keep = z.fl_pillarHalf + z.fl_pillarMargin;
    for (local i = 0; i < z.i_tries; i++) {
        local fl_x = fl_minX + (fl_maxX - fl_minX) * (RandomInt(0, 10000) / 10000.0);
        local fl_y = fl_minY + (fl_maxY - fl_minY) * (RandomInt(0, 10000) / 10000.0);
        if (fabs(fabs(fl_x - vec3_c.x) - z.fl_pillarOffset) <= fl_keep && fabs(fabs(fl_y - vec3_c.y) - z.fl_pillarOffset) <= fl_keep) { continue; }
        return Vector(fl_x, fl_y, t_arena.fl_floor);
    }
    return Vector(vec3_c.x, vec3_c.y, t_arena.fl_floor);
}

::g_func_cintegZombiesAlive <- function(ent) {
    return ent != null && ent.IsValid() && g_func_isAlive(ent) && g_func_getTeam(ent) == TEAM_T;
}

::g_func_cintegZombiesCast <- function(bool_everyone = false) {
    local z = g_t_cintegZombies;
    if (z.t_cast != null) { g_func_cintegZombiesStop(); }
    local ent_indic = Entities.FindByName(null, z.str_indic);
    if (ent_indic == null) { error("[cinteg] zombies: no " + z.str_indic + " in this map\n"); return null; }
    z.i_gen++;
    local t_cast = { i_gen = z.i_gen, vec3_spot = g_func_cintegZombiesSpot(), arr_zombies = [], t_last = {}, t_marks = {},
                     bool_everyone = bool_everyone, bool_sent = false, fl_until = Time() + z.fl_watch - z.fl_tick };
    z.t_cast = t_cast;
    ent_indic.SetAbsOrigin(t_cast.vec3_spot);
    ent_indic.AcceptInput("Start", "", null, null);
    foreach (ent in g_func_getPlayers(TEAM_T, true)) { t_cast.t_last[ent.entindex()] <- ent.GetOrigin(); }
    g_func_cintegZombiesQueue("g_func_cintegZombiesTick(" + t_cast.i_gen + ")", z.fl_tick);
    return t_cast;
}

::g_func_cintegZombiesTick <- function(i_gen) {
    local z = g_t_cintegZombies;
    local t_cast = z.t_cast;
    if (t_cast == null || t_cast.i_gen != i_gen) { return; }
    foreach (ent in g_func_getPlayers(TEAM_T, true)) {
        local i_idx = ent.entindex();
        local vec3_now = ent.GetOrigin();
        if (i_idx in t_cast.t_last) {
            if ((t_cast.bool_everyone || (vec3_now - t_cast.t_last[i_idx]).Length() > z.fl_moveThreshold) && !(i_idx in t_cast.t_marks)) {
                t_cast.arr_zombies.append(ent);
                local ent_mark = SpawnEntityFromTable("info_particle_system", {
                    targetname = "cinteg-fx-zombies-" + t_cast.i_gen + "-mark" + i_idx, effect_name = z.str_mark, start_active = 0, origin = vec3_now,
                });
                if (ent_mark != null) {
                    ent_mark.AcceptInput("SetParent", "!activator", ent, null);
                    ent_mark.AcceptInput("Start", "", null, null);
                    EntFireByHandle(ent_mark, "Kill", "", z.fl_watch + 1.0, null, null);
                }
                t_cast.t_marks[i_idx] <- ent_mark;
            }
        }
        t_cast.t_last[i_idx] <- vec3_now;
    }
    if (Time() < t_cast.fl_until) { g_func_cintegZombiesQueue("g_func_cintegZombiesTick(" + i_gen + ")", z.fl_tick); }
    else { g_func_cintegZombiesSend(i_gen); }
}

::g_func_cintegZombiesKillMarks <- function(t_cast) {
    foreach (i_idx, ent_mark in t_cast.t_marks) { if (ent_mark != null && ent_mark.IsValid()) { ent_mark.AcceptInput("Kill", "", null, null); } }
    t_cast.t_marks = {};
}

::g_func_cintegZombiesSend <- function(i_gen) {
    local z = g_t_cintegZombies;
    local t_cast = z.t_cast;
    if (t_cast == null || t_cast.i_gen != i_gen) { return; }
    g_func_cintegZombiesKillMarks(t_cast);
    local arr_alive = [];
    foreach (ent in t_cast.arr_zombies) { if (g_func_cintegZombiesAlive(ent)) { arr_alive.append(ent); } }
    t_cast.arr_zombies = arr_alive;
    t_cast.bool_sent = true;
    local fl_ring = arr_alive.len() * z.fl_spreadStep / (2.0 * PI);
    if (fl_ring < 32.0) { fl_ring = 32.0; }
    foreach (i, ent in arr_alive) {
        local fl_a = 2.0 * PI * i / arr_alive.len();
        ent.SetAbsOrigin(t_cast.vec3_spot + Vector(cos(fl_a) * fl_ring, sin(fl_a) * fl_ring, 8.0));
        g_func_itemSetVelocity(ent, Vector(0, 0, 0));
    }
    local ent_send = Entities.FindByName(null, z.str_send);
    if (ent_send != null) { ent_send.AcceptInput("Start", "", null, null); }
    else { error("[cinteg] zombies: no " + z.str_send + "\n"); }
    g_func_cintegZombiesQueue("g_func_cintegZombiesReturn(" + i_gen + ")", z.fl_stay);
}

::g_func_cintegZombiesBack <- function(t_cast) {
    local z = g_t_cintegZombies;
    t_cast.bool_sent = false;
    local ent_return = Entities.FindByName(null, z.str_return);
    if (ent_return == null) { error("[cinteg] zombies: no " + z.str_return + " to send them back to\n"); return 0; }
    local vec3_back = ent_return.GetOrigin();
    // stripper 1.3: humans infected on the spot during the stay were never on the list and stayed on the floor -- every alive zombie
    // inside the arena box (the floor, not the s1-ztp-arena ledge above it) goes back with the list
    local t_arena = g_func_cintegArena();
    local t_listed = {};
    foreach (ent in t_cast.arr_zombies) { if (ent != null && ent.IsValid()) { t_listed[ent.entindex()] <- true; } }
    foreach (ent in g_func_getPlayers(TEAM_T, true)) {
        if (ent.entindex() in t_listed) { continue; }
        local v = ent.GetOrigin();
        if (v.x < t_arena.vec3_min.x || v.x > t_arena.vec3_max.x || v.y < t_arena.vec3_min.y || v.y > t_arena.vec3_max.y) { continue; }
        if (v.z < t_arena.vec3_min.z - 64.0 || v.z > t_arena.vec3_max.z) { continue; }
        t_cast.arr_zombies.append(ent);
    }
    local i_back = 0;
    foreach (i, ent in t_cast.arr_zombies) {
        if (!g_func_cintegZombiesAlive(ent)) { continue; }
        ent.SetAbsOrigin(vec3_back + Vector(cos(i * 0.7) * 32.0, sin(i * 0.7) * 32.0, 0));
        g_func_itemSetVelocity(ent, Vector(0, 0, 0));
        i_back++;
    }
    return i_back;
}

::g_func_cintegZombiesReturn <- function(i_gen) {
    local t_cast = g_t_cintegZombies.t_cast;
    if (t_cast == null || t_cast.i_gen != i_gen) { return; }
    g_func_cintegZombiesStop();
}

::g_func_cintegZombiesStop <- function() {
    local z = g_t_cintegZombies;
    local t_cast = z.t_cast;
    z.i_gen++;
    z.t_cast = null;
    if (t_cast != null) {
        g_func_cintegZombiesKillMarks(t_cast);
        if (t_cast.bool_sent) { g_func_cintegZombiesBack(t_cast); }
    }
    foreach (str_name in [z.str_indic, z.str_send]) {
        local ent = Entities.FindByName(null, str_name);
        if (ent != null) { ent.AcceptInput("Stop", "", null, null); }
    }
}
