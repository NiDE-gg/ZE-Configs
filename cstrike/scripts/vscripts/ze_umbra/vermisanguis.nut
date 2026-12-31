// vermisanguis.nut - Vermisanguis boss

MODEL <- null;
HITBOX <- null;

NPC_POS <- Vector(0, 0, 0);
ENEMY <- null;

TICK <- 0.1;
AGGRO_RADIUS <- 1448;

AVOID_RADIUS <- 96.0;
AVOID_WEIGHT <- 0.4;
AVOID_CHECK_PROB <- 0.33;
AVOID_MAX_NEIGHBORS <- 5;

IS_BROKEN <- false;
IS_REMOVED <- false;

NEXT_LOOK_TIME <- 0.0;

CURRENT_ANIM <- "";

function SetAnim(anim) {
    if (MODEL == null || !MODEL.IsValid()) return;
    if (CURRENT_ANIM == anim) return;
    CURRENT_ANIM = anim;
    EntFireByHandle(MODEL, "SetAnimation", anim, 0, null, null);
}

function OnPostSpawn() {
    MODEL = self.FirstMoveChild();
    if (MODEL != null && MODEL.IsValid()) {
        HITBOX = MODEL.FirstMoveChild();
    } else {
        HITBOX = null;
    }

    self.__KeyValueFromInt("movetype", 0);
    self.__KeyValueFromInt("collisiongroup", 1);
    self.SetSize(Vector(-16, -16, 0), Vector(16, 16, 72));
    EntFireByHandle(self, "AddOutput", "movetype 3", FrameTime(), null, null);

    local delay = 0.05 + RandomFloat(0.0, 0.25);
    EntFireByHandle(self, "RunScriptCode", "testThink()", delay, null, null);
}

function LookForEnemy() {
    local npc_pos = self.GetOrigin();
    local players = [];

    local ent = null;
    while ((ent = Entities.FindByClassname(ent, "player")) != null) {
        if (ent.IsValid() && ent.GetTeam() == 3 && ent.GetHealth() > 0) {
            local dist = (ent.GetOrigin() - npc_pos).Length();
            if (dist <= AGGRO_RADIUS) players.push(ent);
        }
    }

    if (players.len() == 0) {
        ENEMY = null;
        SetAnim("run");
        return;
    }

    players.sort(function(a, b) {
        local da = (a.GetOrigin() - npc_pos).Length();
        local db = (b.GetOrigin() - npc_pos).Length();
        return da < db ? -1 : 1;
    });

    local limit = (players.len() < 3) ? players.len() : 3;

    for (local i = 0; i < limit; i++) {
        if (IsLOS(players[i])) {
            ENEMY = players[i];
            SetAnim("run");
            return;
        }
    }

    ENEMY = null;
    SetAnim("idle");
}

function IsLOS(target_handle){
    if (IS_BROKEN || IS_REMOVED) return;
    if (target_handle == null) return;

    local start_trace = self.GetCenter();
    local end_trace = target_handle.GetCenter();

    local z_diff = abs(start_trace.z - end_trace.z);
    if (z_diff > 120.0) return false;

    if (TraceLine(start_trace + Vector(0,0,20), end_trace + Vector(0,0,20), self) < 1.0)
        return false;

    return true;
}

function MoveToEnemy() {
    if (ENEMY == null || MODEL == null || !MODEL.IsValid() || !ENEMY.IsValid()) return;

    local myPos = self.GetOrigin();
    local targetPos = ENEMY.GetOrigin();

    local direction = targetPos - myPos;
    direction.z = 0;
    if (direction.Length() > 0.001) direction.Norm();

    local speed = 200.0;
    local velocity = direction * speed;
    velocity.z = self.GetAbsVelocity().z;

    if (RandomFloat(0.0, 1.0) < AVOID_CHECK_PROB) {
        local avoidVec = Vector(0, 0, 0);
        local count = 0;
        local ent = null;

        while ((ent = Entities.FindByClassname(ent, self.GetClassname())) != null) {
            if (ent != self && ent.IsValid()) {
                local theirPos = ent.GetOrigin();
                local distVec = myPos - theirPos;
                distVec.z = 0;
                local dist = distVec.Length();

                if (dist < AVOID_RADIUS && dist > 0.01) {
                    distVec.Norm();
                    avoidVec += distVec * (1.0 - (dist / AVOID_RADIUS));
                    count++;
                    if (count >= AVOID_MAX_NEIGHBORS) break;
                }
            }
        }

        if (count > 0) {
            avoidVec = avoidVec * (1.0 / count.tofloat());
            direction += avoidVec * AVOID_WEIGHT;
            if (direction.Length() > 0.001) direction.Norm();
            velocity = direction * speed;
            velocity.z = self.GetAbsVelocity().z;
        }
    }

    self.SetAbsVelocity(velocity);
    self.SetForwardVector(direction);

    if (HITBOX != null && HITBOX.IsValid()) {
        HITBOX.SetAbsOrigin(self.GetOrigin());
    }
}

function testThink() {
    if (IS_BROKEN || IS_REMOVED) return;

    local currentTime = Time();

    if (currentTime > NEXT_LOOK_TIME) {
        LookForEnemy();
        NEXT_LOOK_TIME = currentTime + 1 + RandomFloat(0.0, 0.5);
    }

    if (ENEMY != null && ENEMY.IsValid() && ENEMY.GetHealth() > 0) {
        MoveToEnemy();
    }

    local nextTick = TICK + RandomFloat(-0.05, 0.05);
    if (nextTick < 0.05) nextTick = 0.05;
    return nextTick;
}

function Death() {
    IS_BROKEN = true;
    ENEMY = null;
    self.SetAbsVelocity(Vector(0, 0, 0));

    EntFireByHandle(MODEL, "ClearParent", "", 0, null, null);
    SetAnim("Death");

    if (MODEL != null && MODEL.IsValid()) {
        FadeOutModel(255, 0, 3.3, 0.05);
    }

    EntFireByHandle(self, "RunScriptCode", "KillAll()", 4.0, null, null);
}

function FadeOutModel(alpha_start = 255, alpha_end = 0, duration = 3.3, step_time = 0.05) {
    if (MODEL == null || !MODEL.IsValid()) return;

    local steps = (duration / step_time).tointeger();
    if (steps < 1) steps = 1;
    local alpha_step = (alpha_end - alpha_start) / steps.tofloat();

    for (local i = 0; i <= steps; i++) {
        local alpha = alpha_start + (alpha_step * i);
        local delay = i * step_time;
        EntFireByHandle(MODEL, "Alpha", alpha.tointeger().tostring(), delay, null, null);
    }
}

function KillAll() {
    if (MODEL != null && MODEL.IsValid()) MODEL.Kill();
    if (self != null && self.IsValid()) self.Kill();
}
