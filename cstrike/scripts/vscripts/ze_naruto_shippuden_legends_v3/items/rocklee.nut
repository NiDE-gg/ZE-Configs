if (!("NarutoNideCommonLoaded" in getroottable())) IncludeScript("ze_naruto_shippuden_legends_v3/common.nut");

local ROCKLEE_SOUND_START = NARUTO_CONST.SOUND_ROCKLEE_WHIRLWIND; // Sound played when Rock Lee starts the whirlwind attack.
local ROCKLEE_SOUND_LOOP = NARUTO_CONST.SOUND_WHIRLWIND_LOOP; // Looping sound played while the whirlwind attack is active.
local ROCKLEE_SOUND_HIT = NARUTO_CONST.SOUND_UNARMED_ATTACK_SMALL; // Sound played each time the whirlwind hits a victim.
local ROCKLEE_LOOP_START_DELAY = 1.0; // Delay before the damaging whirlwind loop begins.
local ROCKLEE_LOOP_DURATION = 5.0; // Total duration of the damaging whirlwind loop.
local ROCKLEE_LOOP_TICK_INTERVAL = 0.1; // Think interval for repeated whirlwind hit checks.
local ROCKLEE_HIT_RADIUS = 200.0; // Radius used to find victims during the whirlwind.
local ROCKLEE_HIT_INTERVAL_PER_TARGET = 0.45; // Per-target cooldown before the same victim can be hit again.
local ROCKLEE_DAMAGE = 1000.0; // Damage dealt by each whirlwind hit.
local ROCKLEE_STUN_DURATION = 5.0; // Duration of the post-hit stun applied to zombie victims.
local ROCKLEE_STUN_TICK_INTERVAL = 0.1; // Think interval for maintaining active Rock Lee stuns.
local rockleeNearSoundLevel = NarutoGetSoundLevel(1200.0); // Local sound level used for nearby Rock Lee hit and loop sounds.

// Tracks the currently active Rock Lee whirlwind attack state.
local rockleeAttackState = {
    active = false,
    owner = null,
    model = null,
    ends_at = 0.0,
    hit_cooldowns = {}
};

// Stores active stun entries caused by Rock Lee hits.
local rockleeStuns = [];

// Tracks whether the Rock Lee stun think loop is already running.
local rockleeStunThinkRunning = false;

if (!("rocklee_model" in getroottable())) {
    ::rocklee_model <- "rocklee_model";
}

function RockLeeKeyForEntity(ent) {
    if (!NarutoIsValidEntity(ent))
        return "";

    return ent.GetEntityIndex().tostring();
}

// Enables or disables damage immunity on the Rock Lee owner.
function RockLeeSetDamageImmune(owner, immune) {
    if (!NarutoIsValidEntity(owner))
        return;

    NetProps.SetPropInt(owner, "m_takedamage", immune ? 0 : 2);
}

// Starts the looping whirlwind particle effect after the attack begins.
function RockLeeStartLoopParticleDeferred() {
    if (!rockleeAttackState.active)
        return;

    local owner = rockleeAttackState.owner;
    if (!NarutoIsAlivePlayer(owner))
        return;

    local mapParticle = Entities.FindByName(null, "konohawind_particle");
    if (NarutoIsValidEntity(mapParticle)) {
        EntFireByHandle(mapParticle, "Start", "", 0.0, null, null);
        return;
    }

    // Fallback for cases where the map particle entity is missing.
    DispatchParticleEffect(NARUTO_CONST.PARTICLE_ROCKLEE_WIND, owner.GetOrigin() + Vector(0, 0, 36.0), owner.GetForwardVector());
}

// Starts the looping whirlwind sound after the attack begins.
function RockLeeStartLoopSoundDeferred() {
    if (!rockleeAttackState.active)
        return;

    local owner = rockleeAttackState.owner;
    if (!NarutoIsAlivePlayer(owner))
        return;

    local model = rockleeAttackState.model;
    local sourceEntity = NarutoIsValidEntity(model) ? model : owner;

    NarutoPlayEntitySound(ROCKLEE_SOUND_LOOP, sourceEntity, rockleeNearSoundLevel);
}

// Stops the current whirlwind attack and restores the owner state.
function RockLeeStopAttack() {
    if (!rockleeAttackState.active)
        return;

    local owner = rockleeAttackState.owner;
    local model = rockleeAttackState.model;
    RockLeeSetDamageImmune(owner, false);

    if (NarutoIsValidEntity(model)) {
        EntFireByHandle(model, "StopSound", ROCKLEE_SOUND_LOOP, 0.0, null, null);
    }

    if (NarutoIsAlivePlayer(owner)) {
        EntFireByHandle(owner, "StopSound", ROCKLEE_SOUND_LOOP, 0.0, null, null);
    }

    local mapParticle = Entities.FindByName(null, "konohawind_particle");
    if (NarutoIsValidEntity(mapParticle)) {
        EntFireByHandle(mapParticle, "Stop", "", 0.0, null, null);
    }

    if (NarutoIsValidEntity(model)) {
        EntFireByHandle(model, "SetAnimation", "hyperEnd", 0.0, null, null);
        EntFireByHandle(model, "RunScriptCode", "ResumeAnimationTransition()", 0.05, null, null);
    }

    rockleeAttackState.active = false;
    rockleeAttackState.owner = null;
    rockleeAttackState.model = null;
    rockleeAttackState.hit_cooldowns.clear();
}

// Prevents a stunned victim from attacking until the lock expires.
function RockLeeBlockVictimAttacks(victim, blockUntil) {
    if (!NarutoIsAlivePlayer(victim))
        return;

    try {
        NetProps.SetPropFloat(victim, "m_flNextAttack", blockUntil);
    }
    catch (e) {
    }

    try {
        local weapon = NetProps.GetPropEntity(victim, "m_hActiveWeapon");
        if (NarutoIsValidEntity(weapon)) {
            NetProps.SetPropFloat(weapon, "m_flNextPrimaryAttack", blockUntil);
            NetProps.SetPropFloat(weapon, "m_flNextSecondaryAttack", blockUntil);
        }
    }
    catch (e) {
    }
}

// Maintains stun state for all current Rock Lee victims.
function RockLeeStunThink() {
    if (rockleeStuns.len() == 0) {
        rockleeStunThinkRunning = false;
        return;
    }

    local now = Time();
    local survivors = [];

    foreach (entry in rockleeStuns) {
        local victim = entry.victim;
        if (!NarutoIsAlivePlayer(victim)) {
            // Clean up freeze if victim died or disconnected.
            if (entry.frozen)
                NarutoUnfreezePlayer(victim);
            continue;
        }

        if (now >= entry.end_at) {
            if (entry.frozen)
                NarutoUnfreezePlayer(victim);
            continue;
        }

        RockLeeBlockVictimAttacks(victim, entry.end_at);

        if (!entry.frozen) {
            // Old behavior: freeze immediately, even if victim is in mid-air.
            victim.SetAbsVelocity(Vector(0, 0, 0));
            NarutoFreezePlayer(victim);
            entry.frozen = true;
        }

        survivors.append(entry);
    }

    rockleeStuns = survivors;
    EntFireByHandle(self, "RunScriptCode", "RockLeeStunThink()", ROCKLEE_STUN_TICK_INTERVAL, null, null);
}

// Starts or refreshes the stun applied by a Rock Lee hit.
function StartRockLeeStun(victim) {
    if (!NarutoIsAlivePlayer(victim) || victim.GetTeam() != NARUTO_TEAM.TERRORIST)
        return;

    local lockPos = victim.GetOrigin();
    local endAt = Time() + ROCKLEE_STUN_DURATION;

    local updated = false;
    foreach (entry in rockleeStuns) {
        if (entry.victim == victim) {
            entry.lock_pos = lockPos;
            entry.end_at = endAt;
            updated = true;
            break;
        }
    }

    if (!updated) {
        rockleeStuns.append({
            victim = victim,
            lock_pos = lockPos,
            end_at = endAt,
            frozen = false
        });
    }

    // Notify victim.
    ClientPrintSafe(victim, "^FF0000[ Rock Lee ] ^FF6666You are stunned! You cannot move or attack.");

    // Block attacks immediately so there is no gap before the first think tick.
    RockLeeBlockVictimAttacks(victim, endAt);

    // Old behavior: freeze right away, regardless of grounded state.
    victim.SetAbsVelocity(Vector(0, 0, 0));
    NarutoFreezePlayer(victim);

    foreach (entry in rockleeStuns) {
        if (entry.victim == victim) {
            entry.frozen = true;
            break;
        }
    }

    if (!rockleeStunThinkRunning) {
        rockleeStunThinkRunning = true;
        EntFireByHandle(self, "RunScriptCode", "RockLeeStunThink()", ROCKLEE_STUN_TICK_INTERVAL, null, null);
    }
}

    // Applies one whirlwind hit to a valid victim.
function RockLeeApplyHit(victim, owner, ownerPos) {
    if (!NarutoIsAlivePlayer(victim) || victim.GetTeam() != NARUTO_TEAM.TERRORIST)
        return;

    ::HurtPlayer(victim, ROCKLEE_DAMAGE,null,null,owner,"rocklee");

    if ("NarutoInterruptTobiAttack" in getroottable()) {
        NarutoInterruptTobiAttack(victim);
    }
    if ("NarutoInterruptPainAttack" in getroottable()) {
        NarutoInterruptPainAttack(victim);
    }
    if ("NarutoInterruptSasukeAttack" in getroottable()) {
        NarutoInterruptSasukeAttack(victim);
    }

    NarutoPlayEntitySound(ROCKLEE_SOUND_HIT, owner, rockleeNearSoundLevel);

    StartRockLeeStun(victim);
}

// Repeatedly applies Rock Lee whirlwind hits while the attack is active.
function RockLeeLoopTick() {
    if (!rockleeAttackState.active)
        return;

    local owner = rockleeAttackState.owner;
    if (!NarutoIsAlivePlayer(owner)) {
        RockLeeStopAttack();
        return;
    }

    local now = Time();
    if (now >= rockleeAttackState.ends_at) {
        RockLeeStopAttack();
        return;
    }

    RockLeeSetDamageImmune(owner, true);

    local ownerPos = owner.GetOrigin();

    for (local victim = null; victim = Entities.FindByClassnameWithin(victim, "player", ownerPos, ROCKLEE_HIT_RADIUS); ) {
        if (!NarutoIsAlivePlayer(victim) || victim.GetTeam() != NARUTO_TEAM.TERRORIST)
            continue;

        local victimKey = RockLeeKeyForEntity(victim);
        if (victimKey == "")
            continue;

        local nextAllowed = victimKey in rockleeAttackState.hit_cooldowns ? rockleeAttackState.hit_cooldowns[victimKey] : 0.0;
        if (now < nextAllowed)
            continue;

        rockleeAttackState.hit_cooldowns[victimKey] <- now + ROCKLEE_HIT_INTERVAL_PER_TARGET;
        RockLeeApplyHit(victim, owner, ownerPos);
    }

    EntFireByHandle(self, "RunScriptCode", "RockLeeLoopTick()", ROCKLEE_LOOP_TICK_INTERVAL, null, null);
}

// Starts Rock Lee's whirlwind attack sequence.
function StartRockLeeAttack(modelRef = null) {
    local owner = activator;
    if (!NarutoIsAlivePlayer(owner))
        return;

    local model = NarutoResolveModelEntity(owner, modelRef, "rocklee_model");

    if (rockleeAttackState.active) {
        RockLeeStopAttack();
    }

    rockleeAttackState.active = true;
    rockleeAttackState.owner = owner;
    rockleeAttackState.model = model;
    rockleeAttackState.ends_at = Time() + ROCKLEE_LOOP_START_DELAY + ROCKLEE_LOOP_DURATION;
    rockleeAttackState.hit_cooldowns.clear();

    RockLeeSetDamageImmune(owner, true);
    ClientPrintSafe(owner, "^FF0000[ Rock Lee ] ^FF6666You are immune to health damage for " + (ROCKLEE_LOOP_START_DELAY + ROCKLEE_LOOP_DURATION).tointeger() + " seconds!");

    EmitSoundEx({
        sound_name = ROCKLEE_SOUND_START,
        sound_level = NARUTO_CONST.SOUND_LEVEL_GLOBAL
    });

    if (NarutoIsValidEntity(model)) {
        EntFireByHandle(model, "RunScriptCode", "StopAnimationTransition()", 0.0, null, null);
        EntFireByHandle(model, "SetAnimation", "hyperStart", 0.2, null, null);
        EntFireByHandle(model, "SetAnimation", "hyperLoop", 1.23, null, null);
        EntFireByHandle(model, "SetAnimation", "hyperEnd", 6.2, null, null);
        EntFireByHandle(model, "RunScriptCode", "ResumeAnimationTransition()", 6.25, null, null);
    }

    EntFireByHandle(self, "RunScriptCode", "RockLeeStartLoopParticleDeferred()", 0.2, null, null);
    EntFireByHandle(self, "RunScriptCode", "RockLeeStartLoopSoundDeferred()", ROCKLEE_LOOP_START_DELAY, null, null);

    EntFireByHandle(self, "RunScriptCode", "RockLeeLoopTick()", ROCKLEE_LOOP_START_DELAY, null, null);
    EntFireByHandle(self, "RunScriptCode", "RockLeeStopAttack()", ROCKLEE_LOOP_START_DELAY + ROCKLEE_LOOP_DURATION + 0.05, null, null);
}
