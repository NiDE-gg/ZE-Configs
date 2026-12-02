if (!("NarutoNideCommonLoaded" in getroottable())) IncludeScript("ze_naruto_shippuden_legends_v3/common.nut");

// ─── Tuning constants ──────────────────────────────────────────────────────────
local TEMARI_ATTACK_SOUND = NARUTO_CONST.SOUND_TEMARI_JUTSU; // Sound played when Temari activates her wind attack.
local TEMARI_WIND_PARTICLE = NARUTO_CONST.PARTICLE_TEMARI_WIND; // Particle used for the visible wind gust effect.
local TEMARI_WIND_RADIUS = 1800.0; // Maximum range of the gust in world units.
local TEMARI_WIND_DOT_THRESHOLD = 0.1; // Horizontal dot threshold used for the wide forward cone test.
local TEMARI_WIND_SPEED = 1600.0; // Horizontal knockback speed applied by the gust.
local TEMARI_WIND_Z_BOOST = 380.0; // Upward lift applied by the gust.
local TEMARI_WIND_DURATION = 0.8; // Delay before XY velocity is cleared to reduce bhop abuse.
local TEMARI_PARTICLE_HEIGHT = 50.0; // Vertical offset used when spawning the wind particle.
local TEMARI_PARTICLE_FORWARD = 36.0; // Forward offset used when spawning the wind particle.
local TEMARI_DAMAGE = 1000.0; // Damage dealt by each gust attack

// ─── Deferred state ───────────────────────────────────────────────────────────
// Stores the owner until the delayed wind application runs.
local pendingTemariOwner = null;

// Stores the Temari model until the delayed wind application runs.
local pendingTemariModel = null;

if (!("temari_model" in getroottable())) {
    ::temari_model <- "temari_model";
}

// ─── Entry point (called from VMF via temari_model CallScriptFunction) ─────────
// Starts Temari's attack animation and schedules the delayed gust.
function StartTemariAttack(modelRef = null) {
    local owner = activator;
    if (!NarutoIsAlivePlayer(owner))
        return;

    local model = NarutoResolveModelEntity(owner, modelRef, "temari_model");

    // Animate the model — mirrors the VMF temari_attack_button I/O sequence
    if (NarutoIsValidEntity(model)) {
        EntFireByHandle(model, "RunScriptCode", "StopAnimationTransition()", 0.0, null, null);
        EntFireByHandle(model, "SetBodyGroup",  "2",       0.2,  null, null);
        EntFireByHandle(model, "SetAnimation",  "attack",  0.2,  null, null);
        EntFireByHandle(model, "RunScriptCode", "ResumeAnimationTransition()", 1.05, null, null);
        EntFireByHandle(model, "SetBodyGroup",  "1",       1.2,  null, null);
    }

    // Play attack sound globally
    EmitSoundEx({
        sound_name = TEMARI_ATTACK_SOUND,
        sound_level = NARUTO_CONST.SOUND_LEVEL_GLOBAL
    });

    // Store handles for deferred wind application
    pendingTemariOwner = owner;
    pendingTemariModel = model;

    // Launch wind at t=0.5 — matches sunawindMaker ForceSpawn timing in VMF
    EntFireByHandle(self, "RunScriptCode", "ApplyTemariWind()", 0.5, null, null);
}

// ─── Wind gust — particle + knockback ─────────────────────────────────────────
// Applies the Temari wind gust particle, knockback, and anti-bhop velocity clamp.
function ApplyTemariWind() {
    local owner = pendingTemariOwner;
    local model = pendingTemariModel;

    if (!NarutoIsAlivePlayer(owner))
        return;

    // Build horizontal direction from owner look angles
    local forward = owner.EyeAngles().Forward();
    forward.z = 0.0;
    if (forward.LengthSqr() < 0.01) {
        forward = owner.GetForwardVector();
        forward.z = 0.0;
    }
    if (forward.LengthSqr() < 0.01) {
        forward = Vector(1, 0, 0);
    } else {
        forward.Norm();
    }

    // Spawn particle above and slightly in front so it is visible even while grounded.
    local particleBase = NarutoIsValidEntity(model) ? model.GetOrigin() : owner.GetOrigin();
    local particlePos = particleBase + Vector(0, 0, TEMARI_PARTICLE_HEIGHT) + (forward * TEMARI_PARTICLE_FORWARD);
    DispatchParticleEffect(TEMARI_WIND_PARTICLE, particlePos, forward);

    local knockVec = Vector(
        forward.x * TEMARI_WIND_SPEED,
        forward.y * TEMARI_WIND_SPEED,
        TEMARI_WIND_Z_BOOST
    );

    local ownerPos = owner.GetOrigin();

    for (local victim = null; victim = Entities.FindByClassnameWithin(victim, "player", ownerPos, TEMARI_WIND_RADIUS); ) {
        if (!NarutoIsAlivePlayer(victim) || victim.GetTeam() != NARUTO_TEAM.TERRORIST)
            continue;

        // Forward-cone check on horizontal plane
        local toVictim = victim.GetOrigin() - ownerPos;
        toVictim.z = 0.0;
        if (toVictim.LengthSqr() > 0.01) {
            toVictim.Norm();
            if (toVictim.Dot(forward) < TEMARI_WIND_DOT_THRESHOLD)
                continue;
        }

        if ("NarutoInterruptTobiAttack" in getroottable()) {
            NarutoInterruptTobiAttack(victim);
        }
        if ("NarutoInterruptPainAttack" in getroottable()) {
            NarutoInterruptPainAttack(victim);
        }
        if ("NarutoInterruptSasukeAttack" in getroottable()) {
            NarutoInterruptSasukeAttack(victim);
        }

        ::HurtPlayer(victim, TEMARI_DAMAGE, null, null, owner, "temari");

        // Replace existing velocity with wind knockback — no additive momentum for bhop
        victim.SetAbsVelocity(knockVec);

        // Anti-bhop: zero XY velocity after the gust settles; preserves current Z (gravity)
        EntFireByHandle(victim, "RunScriptCode",
            "if (self.IsValid() && self.IsAlive()) { self.SetAbsVelocity(Vector(0, 0, self.GetAbsVelocity().z)); }",
            TEMARI_WIND_DURATION, null, null);
    }
}
