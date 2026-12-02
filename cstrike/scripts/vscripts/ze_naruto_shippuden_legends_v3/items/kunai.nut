if (!("NarutoNideCommonLoaded" in getroottable())) IncludeScript("ze_naruto_shippuden_legends_v3/common.nut");

local DAMAGE_AMOUNT = 1700; // Base damage dealt by the initial kunai hit.
local DAMAGE_TYPE = NARUTO_CONST.DMG_GENERIC; // Damage type used by the initial kunai hit and bleed ticks.
local KUNAI_PROJECTILE_MODEL = NARUTO_CONST.MODEL_KUNAI; // Model used for the spawned kunai projectile.
local KUNAI_PROJECTILE_SPEED = 1400.0; // Projectile travel speed in units per second.
local KUNAI_PROJECTILE_LIFETIME = 1.6; // Maximum lifetime of a thrown kunai projectile.
local KUNAI_PROJECTILE_HIT_RADIUS = 50.0; // Hit radius used for swept player collision checks.
local KUNAI_PROJECTILE_INTERVAL = 0.1; // Think interval used to update active kunai projectiles.
local KUNAI_SPAWN_DELAY = 0.3; // Delay between throw activation and actual projectile spawn.
local BLEED_DURATION = 3.0; // Total bleed duration applied after a successful hit.
local KUNAI_KNOCKBACK_SPEED = 150.0; // Horizontal knockback speed applied by kunai impact.
local KUNAI_KNOCKBACK_Z = 80.0; // Vertical lift applied by kunai impact.
local KUNAI_KNOCKBACK_DURATION = 0.5; // Delay before XY velocity is cleared to reduce bhop abuse.
local BLEED_TICK_INTERVAL = 1.0; // Tick interval for active bleed damage.
local PLAYER_BLEED_DAMAGE_PER_TICK = 100; // Damage dealt by each bleed tick.
local KUNAI_FALLBACK_HIT_RADIUS = KUNAI_PROJECTILE_HIT_RADIUS + 20.0; // Fallback radius used for simple near-impact player checks.

// Maps shuriken-capable player names to their throw sound.
local shurikenItems = {
    hinata = NARUTO_CONST.SOUND_ATTACK_HINATA,
    neji = NARUTO_CONST.SOUND_ATTACK_NEJI,
    shikamaru = NARUTO_CONST.SOUND_ATTACK_SHIKAMARU
};

if (!("hinata_model" in getroottable())) {
    ::hinata_model <- "hinata_model";
}

if (!("neji_model" in getroottable())) {
    ::neji_model <- "neji_model";
}

if (!("shikamaru_model" in getroottable())) {
    ::shikamaru_model <- "shikamaru_model";
}

local soundLevel = NarutoGetSoundLevel(); // Cached sound level for local kunai impact and throw SFX.
local activeProjectiles = []; // Stores all currently active kunai projectiles.
local projectileThinkRunning = false; // Tracks whether the projectile think loop is already scheduled.
local activeBleeds = []; // Stores all active bleed entries.
local bleedThinkRunning = false; // Tracks whether the bleed think loop is already scheduled.
local kunaiDebug = false; // Enables debug print output for kunai behavior.

// Prints a debug message when kunai debug mode is enabled.
function KunaiDebug(msg) {
    if (!kunaiDebug)
        return;

    local text = "[KUNAI] " + msg;
    printl(text);
    try {
        ScriptPrintMessageChatAll(text);
    }
    catch (e) {
    }
}

// Enables or disables verbose kunai debug logging.
function SetKunaiDebug(enabled = true) {
    kunaiDebug = enabled ? true : false;
    KunaiDebug("debug=" + (kunaiDebug ? "on" : "off"));
}

// Returns a readable label for an entity in debug output.
function EntityDebugLabel(ent) {
    if (!NarutoIsValidEntity(ent))
        return "<invalid>";

    local cls = ent.GetClassname();
    local nm = ent.GetName();
    local tm = "-";

    try {
        tm = ent.GetTeam().tostring();
    }
    catch (e) {
    }

    if (nm == null || nm == "")
        nm = "<noname>";

    return cls + " name=" + nm + " team=" + tm;
}

// Returns true when the victim is a valid zombie player for the kunai hit.
function IsValidKunaiTarget(victim, owner) {
    if (!NarutoIsValidEntity(victim) || victim.GetClassname() != "player" || !victim.IsAlive())
        return false;

    if (victim.GetTeam() != NARUTO_TEAM.TERRORIST)
        return false;

    if (!NarutoIsValidEntity(owner))
        return true;

    if (victim == owner)
        return false;

    return true;
}

// Finds the first valid T-side player intersecting the projectile sweep segment.
function FindTPlayerHitAlongSegment(startPos, endPos, owner) {
    local seg = endPos - startPos;
    local segLenSqr = seg.LengthSqr();
    local segLen = sqrt(segLenSqr);
    local mid = startPos + (seg * 0.5);
    local hitRadius = KUNAI_PROJECTILE_HIT_RADIUS;
    local hitRadiusSqr = hitRadius * hitRadius;
    local searchRadius = hitRadius + (segLen * 0.5) + 32.0;

    for (local victim = null; victim = Entities.FindByClassnameWithin(victim, "player", mid, searchRadius); ) {
        if (!IsValidKunaiTarget(victim, owner))
            continue;

        local minDistSqr = 999999999.0;

        local p0 = victim.GetOrigin();
        local p1 = victim.GetCenter();
        local p2 = victim.EyePosition();

        local point = p0;
        for (local i = 0; i < 3; i++) {
            if (i == 1) {
                point = p1;
            }
            else if (i == 2) {
                point = p2;
            }

            local closest = startPos;

            if (segLenSqr > 0.0001) {
                local t = (point - startPos).Dot(seg) / segLenSqr;
                if (t < 0.0) {
                    t = 0.0;
                }
                else if (t > 1.0) {
                    t = 1.0;
                }
                closest = startPos + (seg * t);
            }

            local distSqr = (point - closest).LengthSqr();
            if (distSqr < minDistSqr) {
                minDistSqr = distSqr;
            }
        }

        if (minDistSqr <= hitRadiusSqr) {
            return victim;
        }
    }

    return null;
}

// Ensures an entity has a targetname and returns the final name.
function EnsureEntityTargetname(ent, prefix) {
    if (!NarutoIsValidEntity(ent))
        return "";

    local currentName = ent.GetName();
    if (currentName != null && currentName != "")
        return currentName;

    local generated = prefix + "_" + UniqueString();
    ent.KeyValueFromString("targetname", generated);
    return generated;
}

// Returns an approximate torso position used for bleed visuals.
function GetBleedTorsoPos(victim) {
    local forward = victim.GetForwardVector();
    forward.z = 0;
    if (forward.LengthSqr() > 0.01) {
        forward.Norm();
    }
    else {
        forward = Vector(0, 1, 0);
    }

    return victim.GetCenter() + Vector(0, 0, 8.0) + (forward * 6.0);
}

// Emits a short blood effect on a bleeding victim.
function EmitBleedFx(victim) {
    local fx = Entities.CreateByClassname("env_blood");
    if (!NarutoIsValidEntity(fx))
        return;

    local pos = GetBleedTorsoPos(victim);
    fx.SetAbsOrigin(pos);

    local dir = victim.GetForwardVector();
    dir.z = 0;
    if (dir.LengthSqr() <= 0.01) {
        dir = Vector(0, 1, 0);
    }
    else {
        dir.Norm();
    }

    fx.KeyValueFromVector("spraydir", dir);
    fx.KeyValueFromInt("amount", 36);
    fx.KeyValueFromInt("color", 0);
    fx.DispatchSpawn();
    EntFireByHandle(fx, "EmitBlood", "", 0.0, null, null);
    EntFireByHandle(fx, "Kill", "", 0.05, null, null);
}

function CleanupBleedVisuals(bleedEntry) {
}

// Starts or refreshes the bleed effect for one hit victim.
function StartBleedEffect(victim, owner, impactPos) {
    if (!NarutoIsValidEntity(victim))
        return;

    KunaiDebug("StartBleed victim=" + EntityDebugLabel(victim));

    local ticks = (BLEED_DURATION / BLEED_TICK_INTERVAL).tointeger();
    if (ticks <= 0)
        ticks = 1;

    local bleedEntry = {
        victim = victim,
        owner = owner,
        ticks_left = ticks
    };

    activeBleeds.append(bleedEntry);

    if (!bleedThinkRunning) {
        bleedThinkRunning = true;
        EntFireByHandle(self, "RunScriptCode", "TickBleeds()", BLEED_TICK_INTERVAL, null, null);
    }
}

    // Applies active bleed damage and visuals, then reschedules the bleed think loop.
function TickBleeds() {
    if (activeBleeds.len() == 0) {
        bleedThinkRunning = false;
        return;
    }

    local survivors = [];

    foreach (bleedEntry in activeBleeds) {
        if (!NarutoIsValidEntity(bleedEntry.victim)) {
            CleanupBleedVisuals(bleedEntry);
            continue;
        }

        local victim = bleedEntry.victim;
        local owner = NarutoIsValidEntity(bleedEntry.owner) ? bleedEntry.owner : null;

        if (victim.GetClassname() == "player") {
            if (!victim.IsAlive()) {
                CleanupBleedVisuals(bleedEntry);
                continue;
            }

            EmitBleedFx(victim);

            NarutoPlayEntitySound(NARUTO_CONST.SOUND_REND_TARGET, victim, soundLevel);
            ::HurtPlayer(hitTarget, PLAYER_BLEED_DAMAGE_PER_TICK, null, null, projectileData.owner, "kunai");
        }
        else {
            CleanupBleedVisuals(bleedEntry);
            continue;
        }

        bleedEntry.ticks_left -= 1;
        if (bleedEntry.ticks_left <= 0) {
            CleanupBleedVisuals(bleedEntry);
            continue;
        }

        survivors.append(bleedEntry);
    }

    activeBleeds = survivors;
    EntFireByHandle(self, "RunScriptCode", "TickBleeds()", BLEED_TICK_INTERVAL, null, null);
}

// Spawns a projectile entity for the given owner and tracks it in the active list.
function SpawnKunaiProjectile(owner) {
    local projectile = Entities.CreateByClassname("prop_dynamic_override");
    if (!NarutoIsValidEntity(projectile))
        return null;

    projectile.KeyValueFromString("model", KUNAI_PROJECTILE_MODEL);
    projectile.KeyValueFromInt("solid", 0);
    projectile.KeyValueFromInt("disablereceiveshadows", 1);
    projectile.KeyValueFromInt("disableshadows", 1);
    projectile.DispatchSpawn();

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

    local spawnPos = owner.EyePosition() + (forward * 18.0);
    projectile.SetAbsOrigin(spawnPos);
    projectile.SetAbsAngles(owner.EyeAngles());

    local projectileData = {
        ent = projectile,
        owner = owner,
        vel = forward * KUNAI_PROJECTILE_SPEED,
        lifeLeft = KUNAI_PROJECTILE_LIFETIME
    };

    activeProjectiles.append(projectileData);
    return projectileData;
}

// Resolves the owner by name and spawns the delayed projectile.
function SpawnKunaiProjectileDelayedByName(playerName) {
    local owner = Entities.FindByName(null, playerName);
    if (!NarutoIsValidEntity(owner) || !owner.IsAlive())
        return;

    SpawnKunaiProjectile(owner);
    if (!projectileThinkRunning) {
        projectileThinkRunning = true;
        EntFireByHandle(self, "RunScriptCode", "TickKunaiProjectiles()", KUNAI_PROJECTILE_INTERVAL, null, null);
    }
}

    // Notifies a victim who hit them with the kunai.
function NotifyKunaiVictim(victim, attacker) {
    if (!NarutoIsValidEntity(victim) || victim.GetClassname() != "player") {
        return;
    }

    local attackerName = "unknown";
    if (NarutoIsValidEntity(attacker)) {
        try {
            local netName = NetProps.GetPropString(attacker, "m_szNetname");
            if (netName != null && netName != "") {
                attackerName = netName;
            }
            else {
                local fallbackName = attacker.GetName();
                if (fallbackName != null && fallbackName != "") {
                    attackerName = fallbackName;
                }
            }
        }
        catch (e) {
            local fallbackName = attacker.GetName();
            if (fallbackName != null && fallbackName != "") {
                attackerName = fallbackName;
            }
        }
    }

    ClientPrint(victim, NARUTO_CONST.HUD_PRINTTALK, "\x07FF0000You were hit by " + attackerName + " with a kunai");
}

// Applies projectile impact logic, damage, sound, and cleanup.
function ImpactKunai(projectileData, impactPos, hitTarget = null) {
    if (!NarutoIsValidEntity(projectileData.ent))
        return;

    KunaiDebug("Impact pos=" + impactPos.x + "," + impactPos.y + "," + impactPos.z + " target=" + EntityDebugLabel(hitTarget));

    if (NarutoIsValidEntity(hitTarget)) {
        if (hitTarget.GetClassname() == "player" && IsValidKunaiTarget(hitTarget, projectileData.owner)) {
            KunaiDebug("ApplyDamage -> " + EntityDebugLabel(hitTarget));

            NotifyKunaiVictim(hitTarget, projectileData.owner);
            NarutoPlayEntitySound(NARUTO_CONST.SOUND_REND_TARGET, hitTarget, soundLevel);
            ::HurtPlayer(hitTarget, DAMAGE_AMOUNT, null, null, projectileData.owner, "kunai");

            local pushDir = projectileData.vel;
            pushDir.z = 0.0;
            if (pushDir.LengthSqr() <= 0.01) {
                pushDir = projectileData.owner.GetForwardVector();
                pushDir.z = 0.0;
            }
            if (pushDir.LengthSqr() <= 0.01) {
                pushDir = Vector(1, 0, 0);
            }
            else {
                pushDir.Norm();
            }

            local knockVec = Vector(
                pushDir.x * KUNAI_KNOCKBACK_SPEED,
                pushDir.y * KUNAI_KNOCKBACK_SPEED,
                KUNAI_KNOCKBACK_Z
            );

            hitTarget.SetAbsVelocity(knockVec);
            EntFireByHandle(hitTarget, "RunScriptCode",
                "if (self.IsValid() && self.IsAlive()) { self.SetAbsVelocity(Vector(0, 0, self.GetAbsVelocity().z)); }",
                KUNAI_KNOCKBACK_DURATION, null, null);

            StartBleedEffect(hitTarget, projectileData.owner, impactPos);
        }
        else {
            KunaiDebug("TargetRejected -> " + EntityDebugLabel(hitTarget));
        }
    }

    EntFireByHandle(projectileData.ent, "Kill", "", 0.0, null, null);
}

// Advances active kunai projectiles and resolves hits or expiry.
function TickKunaiProjectiles() {
    if (activeProjectiles.len() == 0) {
        projectileThinkRunning = false;
        return;
    }

    local survivors = [];

    foreach (projectileData in activeProjectiles) {
        if (!NarutoIsValidEntity(projectileData.ent)) {
            continue;
        }

        local startPos = projectileData.ent.GetOrigin();
        local nextPos = startPos + (projectileData.vel * KUNAI_PROJECTILE_INTERVAL);

        local didImpact = false;
        local impactPos = nextPos;
        local hitTarget = null;

        local sweptPlayerHit = FindTPlayerHitAlongSegment(startPos, nextPos, projectileData.owner);
        if (NarutoIsValidEntity(sweptPlayerHit)) {
            KunaiDebug("SegmentPlayerAccepted " + EntityDebugLabel(sweptPlayerHit));
            didImpact = true;
            hitTarget = sweptPlayerHit;
            impactPos = sweptPlayerHit.GetCenter();
        }

        if (!didImpact) {
            for (local victim = null; victim = Entities.FindByClassnameWithin(victim, "player", nextPos, KUNAI_FALLBACK_HIT_RADIUS); ) {
                if (!IsValidKunaiTarget(victim, projectileData.owner))
                    continue;

                KunaiDebug("RadiusPlayerAccepted " + EntityDebugLabel(victim));
                didImpact = true;
                impactPos = victim.GetCenter();
                hitTarget = victim;
                break;
            }
        }

        if (didImpact) {
            ImpactKunai(projectileData, impactPos, hitTarget);
            continue;
        }

        projectileData.ent.SetAbsOrigin(nextPos);
        projectileData.lifeLeft -= KUNAI_PROJECTILE_INTERVAL;
        if (projectileData.lifeLeft <= 0.0) {
            EntFireByHandle(projectileData.ent, "Kill", "", 0.0, null, null);
            continue;
        }

        survivors.append(projectileData);
    }

    activeProjectiles = survivors;
    EntFireByHandle(self, "RunScriptCode", "TickKunaiProjectiles()", KUNAI_PROJECTILE_INTERVAL, null, null);
}

// Resolves the model that should play the throw animation.
function ResolveThrowModel(player, modelRef = null) {
    return NarutoResolveModelEntity(player, modelRef);
}


// Plays the throw animation and schedules a delayed kunai projectile spawn.
function ThrowKunai(modelRef = null){
    local player = activator;
    if (!NarutoIsValidEntity(player))
        return;

    local playerName = player.GetName();
    if (!(playerName in shurikenItems))
        return;

    local attackSound = shurikenItems[playerName];

    EntFireByHandle(self, "RunScriptCode", "SpawnKunaiProjectileDelayedByName(\"" + playerName + "\")", KUNAI_SPAWN_DELAY, null, null);

    local model = ResolveThrowModel(player, modelRef);
    if (NarutoIsValidEntity(model)) {
        NarutoPlayEntitySound(attackSound, model, soundLevel);
        EntFireByHandle(model, "RunScriptCode", "StopAnimationTransition()", 0, null, null);
        EntFireByHandle(model, "SetAnimation", "throw", 0, null, null);
        EntFireByHandle(model, "RunScriptCode", "ResumeAnimationTransition()", 0.6, null, null);
    }
}