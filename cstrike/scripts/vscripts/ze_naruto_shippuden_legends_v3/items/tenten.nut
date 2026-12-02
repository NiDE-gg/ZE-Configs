if (!("NarutoNideCommonLoaded" in getroottable())) IncludeScript("ze_naruto_shippuden_legends_v3/common.nut");

local TENTEN_BOMB_MODEL = NARUTO_CONST.MODEL_TENTEN_BOMB; // Model used for the thrown Tenten bomb.
local TENTEN_EXPLOSION_SOUND = NARUTO_CONST.SOUND_GENERIC_EXPLOSION; // Sound played when the bomb explodes.
local TENTEN_START_SOUND = NARUTO_CONST.SOUND_TENTEN_SCROLL; // Sound played when Tenten starts the scroll attack.

// Particle set used for the bomb explosion.
local TENTEN_EXPLOSION_PARTICLES = [
    NARUTO_CONST.PARTICLE_EXPLOSION_HUGE_H,
    NARUTO_CONST.PARTICLE_EXPLOSION_HUGE_J
];

local TENTEN_PROJECTILE_SPEED = 1650.0; // Horizontal projectile speed of the thrown bomb.
local TENTEN_PROJECTILE_UP_KICK = 240.0; // Initial upward velocity added to the projectile.
local TENTEN_PROJECTILE_GRAVITY = 1300.0; // Gravity applied to the projectile each tick.
local TENTEN_PROJECTILE_INTERVAL = 0.02; // Think interval used for projectile simulation.
local TENTEN_PROJECTILE_LIFETIME = 3.0; // Maximum lifetime of the active bomb projectile.
local TENTEN_PROJECTILE_DIRECT_HIT_RADIUS = 34.0; // Direct-hit radius used before the projectile explodes.
local TENTEN_DAMAGE_RADIUS = 240.0; // Radius that receives direct explosion damage.
local TENTEN_IGNITE_RADIUS = 550.0; // Radius that receives the ignite effect.
local TENTEN_DAMAGE = 2500.0; // Maximum damage dealt at the center of the explosion.
local TENTEN_IGNITE_SECONDS = 8; // Burn duration applied to valid victims.
local soundLevel = NarutoGetSoundLevel(); // Cached sound level for local bomb-related SFX.
local activeProjectiles = []; // Stores all currently active bomb projectiles.
local projectileThinkRunning = false; // Tracks whether the projectile think loop is already running.
local pendingBombOwner = null; // Stores the owner until the deferred bomb spawn runs.
local pendingBombModel = null; // Stores the model until the deferred bomb spawn runs.

if (!("tenten_model" in getroottable())) {
    ::tenten_model <- "tenten_model";
}

if (!("tenten_scroll" in getroottable())) {
    ::tenten_scroll <- "tenten_scroll";
}

function IsValidTentenTarget(victim, owner) {
    if (!NarutoIsValidEntity(victim) || victim.GetClassname() != "player" || !victim.IsAlive())
        return false;

    if (victim.GetTeam() != NARUTO_TEAM.TERRORIST)
        return false;

    if (NarutoIsValidEntity(owner) && victim == owner)
        return false;

    return true;
}

// Resolves the optional Tenten scroll model used by the attack animation.
function ResolveTentenScroll(scrollRef = null) {
    if (NarutoIsValidEntity(scrollRef))
        return scrollRef;

    if (scrollRef != null) {
        local scrollByName = Entities.FindByName(null, scrollRef.tostring());
        if (NarutoIsValidEntity(scrollByName))
            return scrollByName;
    }

    return Entities.FindByName(null, "tenten_scroll");
}

// Applies a timed ignite effect with a defensive extinguish failsafe.
function ApplyTentenIgnite(victim, seconds) {
    if (!NarutoIsAlivePlayer(victim))
        return;

    local duration = seconds.tofloat();
    if (duration < 0.1)
        duration = 0.1;

    EntFireByHandle(victim, "IgniteLifetime", duration.tostring(), 0.0, victim, victim);
    // Failsafe: some builds can leave players burning after IgniteLifetime expires.
    EntFireByHandle(victim, "Extinguish", "", duration + 0.1, victim, victim);
}

// Spawns the physical bomb projectile and tracks it for simulation.
function SpawnTentenBomb(owner, model) {
    if (!NarutoIsValidEntity(owner))
        return null;

    local bomb = Entities.CreateByClassname("prop_dynamic_override");
    if (!NarutoIsValidEntity(bomb))
        return null;

    bomb.KeyValueFromString("model", TENTEN_BOMB_MODEL);
    bomb.KeyValueFromInt("solid", 0);
    bomb.KeyValueFromInt("disablereceiveshadows", 1);
    bomb.KeyValueFromInt("disableshadows", 1);
    bomb.DispatchSpawn();

    local forward = owner.EyeAngles().Forward();
    if (forward.LengthSqr() <= 0.01) {
        forward = owner.GetForwardVector();
    }
    if (forward.LengthSqr() <= 0.01) {
        forward = Vector(1, 0, 0);
    }
    else {
        forward.Norm();
    }

    local spawnPos = owner.EyePosition() + (forward * 28.0) + Vector(0, 0, 20.0);
    if (NarutoIsValidEntity(model)) {
        spawnPos = model.GetOrigin() + (forward * 34.0) + Vector(0, 0, 62.0);
    }

    bomb.SetAbsOrigin(spawnPos);
    bomb.SetAbsAngles(owner.EyeAngles());

    local projectileData = {
        ent = bomb,
        owner = owner,
        vel = (forward * TENTEN_PROJECTILE_SPEED) + Vector(0, 0, TENTEN_PROJECTILE_UP_KICK),
        lifeLeft = TENTEN_PROJECTILE_LIFETIME
    };

    activeProjectiles.append(projectileData);
    return projectileData;
}

// Explodes the bomb, plays FX, and applies damage plus ignite to nearby zombies.
function ExplodeTentenBomb(projectileData, pos) {
    if (NarutoIsValidEntity(projectileData.ent)) {
        EntFireByHandle(projectileData.ent, "Kill", "", 0.0, null, null);
    }

    foreach (fxName in TENTEN_EXPLOSION_PARTICLES) {
        DispatchParticleEffect(fxName, pos, Vector(0, 0, 0));
    }

    EmitSoundEx({
        sound_name = TENTEN_EXPLOSION_SOUND,
        sound_level = NARUTO_CONST.SOUND_LEVEL_GLOBAL,
        volume = 0.7
    });

    // Failsafe cleanup for lingering impact fire/explosion particles.
    EntFire("tentenBombBurn*", "Kill", "", 10.0, null);
    EntFire("tentenBombExp*", "Kill", "", 10.0, null);

    for (local victim = null; victim = Entities.FindByClassnameWithin(victim, "player", pos, TENTEN_IGNITE_RADIUS); ) {
        if (!IsValidTentenTarget(victim, projectileData.owner))
            continue;

        ::HurtPlayer(victim, TENTEN_DAMAGE, null, null, projectileData.owner, "tenten");
        ApplyTentenIgnite(victim, TENTEN_IGNITE_SECONDS);
    }
}

    // Simulates all active bomb projectiles until they explode or expire.
function TickTentenProjectiles() {
    if (activeProjectiles.len() == 0) {
        projectileThinkRunning = false;
        return;
    }

    local survivors = [];

    foreach (projectileData in activeProjectiles) {
        if (!NarutoIsValidEntity(projectileData.ent))
            continue;

        local startPos = projectileData.ent.GetOrigin();

        projectileData.vel.z -= TENTEN_PROJECTILE_GRAVITY * TENTEN_PROJECTILE_INTERVAL;
        local nextPos = startPos + (projectileData.vel * TENTEN_PROJECTILE_INTERVAL);

        local traceFraction = TraceLine(startPos, nextPos, projectileData.ent);
        if (traceFraction < 1.0) {
            local impactPos = startPos + ((nextPos - startPos) * traceFraction);
            ExplodeTentenBomb(projectileData, impactPos);
            continue;
        }

        local hitVictim = null;
        for (local victim = null; victim = Entities.FindByClassnameWithin(victim, "player", nextPos, TENTEN_PROJECTILE_DIRECT_HIT_RADIUS); ) {
            if (!IsValidTentenTarget(victim, projectileData.owner))
                continue;
            hitVictim = victim;
            break;
        }

        if (NarutoIsValidEntity(hitVictim)) {
            ExplodeTentenBomb(projectileData, hitVictim.GetCenter());
            continue;
        }

        projectileData.ent.SetAbsOrigin(nextPos);
        projectileData.lifeLeft -= TENTEN_PROJECTILE_INTERVAL;

        if (projectileData.lifeLeft <= 0.0) {
            ExplodeTentenBomb(projectileData, nextPos);
            continue;
        }

        survivors.append(projectileData);
    }

    activeProjectiles = survivors;
    EntFireByHandle(self, "RunScriptCode", "TickTentenProjectiles()", TENTEN_PROJECTILE_INTERVAL, null, null);
}

// Starts Tenten's scroll attack animation and schedules the projectile spawn.
function StartTentenAttack(modelRef = null, scrollRef = null) {
    local owner = activator;
    if (!NarutoIsAlivePlayer(owner))
        return;

    local model = NarutoResolveModelEntity(owner, modelRef, "tenten_model");
    local scroll = ResolveTentenScroll(scrollRef);

    EmitSoundEx({
        sound_name = TENTEN_START_SOUND,
        sound_level = NARUTO_CONST.SOUND_LEVEL_GLOBAL
    });

    if (NarutoIsValidEntity(model)) {
        EntFireByHandle(model, "RunScriptCode", "StopAnimationTransition()", 0.0, null, null);
        EntFireByHandle(model, "SetAnimation", "hyperPre", 0.2, null, null);
        EntFireByHandle(model, "SetBodyGroup", "2", 0.3, null, null);
        EntFireByHandle(model, "SetAnimation", "hyperStart", 0.66, null, null);
        EntFireByHandle(model, "SetAnimation", "hyperLoop", 1.02, null, null);
        EntFireByHandle(model, "SetAnimation", "hyperEnd", 2.02, null, null);
        EntFireByHandle(model, "SetBodyGroup", "1", 2.27, null, null);
        EntFireByHandle(model, "RunScriptCode", "ResumeAnimationTransition()", 2.27, null, null);
    }

    if (NarutoIsValidEntity(scroll)) {
        EntFireByHandle(scroll, "Enable", "", 0.3, null, null);
        EntFireByHandle(scroll, "SetAnimation", "open", 0.66, null, null);
        EntFireByHandle(scroll, "SetAnimation", "opened", 1.02, null, null);
        EntFireByHandle(scroll, "SetAnimation", "close", 2.02, null, null);
        EntFireByHandle(scroll, "SetAnimation", "idle", 2.27, null, null);
        EntFireByHandle(scroll, "Disable", "", 2.27, null, null);
    }

    pendingBombOwner = owner;
    pendingBombModel = model;
    EntFireByHandle(self, "RunScriptCode", "SpawnTentenBombDeferred()", 1.5, null, null);
}

// Spawns the deferred bomb projectile and starts projectile thinking if needed.
function SpawnTentenBombDeferred() {
    local owner = pendingBombOwner;
    if (!NarutoIsAlivePlayer(owner))
        return;

    local model = NarutoIsValidEntity(pendingBombModel) ? pendingBombModel : NarutoResolveModelEntity(owner, "tenten_model", "tenten_model");
    local projectileData = SpawnTentenBomb(owner, model);
    if (projectileData == null)
        return;

    if (!projectileThinkRunning) {
        projectileThinkRunning = true;
        EntFireByHandle(self, "RunScriptCode", "TickTentenProjectiles()", TENTEN_PROJECTILE_INTERVAL, null, null);
    }
}
