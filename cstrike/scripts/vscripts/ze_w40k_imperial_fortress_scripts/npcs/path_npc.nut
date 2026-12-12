IncludeScript("ze_w40k_imperial_fortress_scripts/common.nut");

// -----------------------------------------------------------------------
// Path NPC — walks (or flies) along a list of path nodes for the cathedral
// defense (etc/cathedral_defense.nut). It never attacks CTs, but it can be
// shot, slowed, stunned and killed like any other NPC.
//
// Spawned and configured by the defense manager through Begin(config):
//   name, nodes (entities in order), speed, health, moveAnim, idleAnim,
//   deathAnim/deadAnim, deathSound, flying, flyHeight, isBoss, attackAnims,
//   attackInterval, attackSound, yawOffset, spawnAnim + spawnRootTime (optional
//   entrance animation; the NPC stays rooted while it plays)
//
//   Walkers follow the nodes on the ground.
//   Flyers follow them flyHeight units higher (lower under ceilings).
//   At the last node a normal NPC calls ::CathedralNpcLeaked(self) and is removed;
//   the boss calls ::CathedralBossAtDoor(self) and keeps attacking (alternating
//   attackAnims) until the manager ends the phase.
// -----------------------------------------------------------------------

local MOVE_INTERVAL       = 0.1;    // 10 moves per second (clients smooth it); up to 100 of these run at once
local ARRIVE_DISTANCE     = 32.0;
local GROUND_TRACE_UP     = 48.0;
local GROUND_TRACE_DOWN   = 256.0;
local FALL_SPEED          = 600.0;  // dead flyers drop at this speed
local DEATH_CLEANUP_DELAY = 5.0;
local FLY_CEILING_GAP     = 64.0;   // flyers stay this far below a ceiling

local config              = null;
local nodes               = [];
local nodeIndex           = 0;
local started             = false;
local dead                = false;
local landed              = false;   // dead flyer reached the ground
local atDoor              = false;   // boss reached the end of its path
local attacksStopped      = false;   // boss done with the door (StopAttacking)
local cleanupLeft         = 0.0;
local nextAttackTime      = 0.0;
local attackIndex         = 0;
local lastAttacker        = null;
local stunnedUntil        = 0.0;
local rootedUntil         = 0.0;     // spawn animation: stands still until this time
local slowMult            = 1.0;
local slowUntil           = 0.0;
local currentAnim         = "";

local maxHealth           = 100;
local currentHealth       = 100;
local engineHealthProxy   = 100000;
local lastEngineHealth    = 100000;

// -----------------------------------------------------------------------
// Hooks used by the manager and by other scripts
// -----------------------------------------------------------------------

function Begin(cfg) {
    if (started)
        return;
    config = cfg;
    nodes = cfg.nodes;
    nodeIndex = 0;
    maxHealth = WARCRAFTMaxValue(1, cfg.health.tointeger());
    currentHealth = maxHealth;
    started = true;

    WARCRAFTRegisterNpc(self);
    self.AcceptInput("SetHealth", engineHealthProxy.tostring(), null, null);
    lastEngineHealth = engineHealthProxy;
    self.ConnectOutput("OnDamaged", "OnDamaged");
    self.ConnectOutput("OnHealthChanged", "OnDamaged");

    // Optional entrance: play spawnAnim and stay rooted for spawnRootTime.
    if (cfg.spawnAnim != null && cfg.spawnAnim != "" && cfg.spawnRootTime > 0.0) {
        currentAnim = cfg.spawnAnim;
        WARCRAFTSetAnimation(self, cfg.spawnAnim, cfg.idleAnim);
        rootedUntil = Time() + cfg.spawnRootTime;
    } else {
        PlayAnim(cfg.moveAnim);
    }
    EntFireByHandle(self, "CallScriptFunction", "Think", MOVE_INTERVAL, null, null);
}

function IsNpcDead() {
    return dead;
}

// The CT who last damaged it (for the cathedral's kill statistics).
function GetLastAttacker() {
    return lastAttacker;
}

function IsBoss() {
    return config != null && config.isBoss;
}

// null until Begin has set the real health.
function GetHealthInfo() {
    if (!started)
        return null;
    return { current = currentHealth, max = maxHealth };
}

// Called by ::WARCRAFTApplyStun: stops walking (and attacking) for the duration.
function ApplyStun(duration) {
    stunnedUntil = WARCRAFTMaxValue(stunnedUntil, Time() + duration);
}

// Called by ::WARCRAFTApplySlow. Re-applying refreshes.
function ApplySlow(mult, duration) {
    slowMult = mult;
    slowUntil = Time() + duration;
}

function IsStunned() {
    return Time() < stunnedUntil;
}

// Boss: stops attacking the door and just stands there (idleAnim), e.g. once
// the door is destroyed.
function StopAttacking() {
    attacksStopped = true;
    currentAnim = "";
    PlayAnim(config != null ? config.idleAnim : "stand");
}

// Removes the NPC without a kill (e.g. it slipped through, or the phase ended).
function Despawn() {
    dead = true;
    started = false;
    ::WARCRAFTRemoveEnemyLogo(self);
    if (self.IsValid())
        self.AcceptInput("Kill", "", null, null);
}

function PlayAnim(name) {
    if (name == null || name == "" || currentAnim == name)
        return;
    currentAnim = name;
    WARCRAFTSetAnimation(self, name, name);
}

// -----------------------------------------------------------------------
// Health
// -----------------------------------------------------------------------

function OnDamaged() {
    if (!started || dead || !self.IsValid())
        return;
    if (WARCRAFTIsValidEntity(activator) && activator.IsPlayer() && activator.GetTeam() == WARCRAFT_TEAM.CT)
        lastAttacker = activator;
    SyncHealth(true);
}

function SyncHealth(showBar) {
    local result = WARCRAFTSyncProxyHealth(self, dead, engineHealthProxy, lastEngineHealth, currentHealth);
    if (result == null)
        return;
    lastEngineHealth = result.lastEngineHealth;
    currentHealth = result.currentHealth;
    if (showBar && WARCRAFTIsValidEntity(activator) && activator.IsPlayer()) {
        ClientPrint(activator, WARCRAFT_CONST.HUD_PRINTCENTER,
            format("%s - %d/%d\n%s", config.name, currentHealth, maxHealth, WARCRAFTHpBarString(currentHealth, maxHealth)));
    }
}

function HandleDeath() {
    dead = true;
    ::WARCRAFTRemoveEnemyLogo(self);
    ::WARCRAFTMakeCorpse(self);
    if ("WARCRAFTOnNPCKill" in getroottable())
        ::WARCRAFTOnNPCKill(lastAttacker);
    WARCRAFTPlayEntitySound(config.deathSound, self, WARCRAFTGetSoundLevel());

    // Flyers play it too, while they fall (an empty deathAnim means the model has none).
    if (config.deathAnim != null && config.deathAnim != "")
        WARCRAFTSetAnimation(self, config.deathAnim, config.deadAnim);
    if (!config.flying)
        cleanupLeft = DEATH_CLEANUP_DELAY;

    if ("CathedralNpcKilled" in getroottable())
        ::CathedralNpcKilled(self);
}

// -----------------------------------------------------------------------
// Think
// -----------------------------------------------------------------------

function Think() {
    if (!self.IsValid() || !started)
        return;

    local dt = MOVE_INTERVAL;

    if (!dead) {
        SyncHealth(false);
        if (currentHealth <= 0)
            HandleDeath();
    }

    if (dead) {
        if (TickDead(dt))
            return; // removed
    } else if (atDoor) {
        TickDoorAttack();
    } else if (Time() >= stunnedUntil && Time() >= rootedUntil) {
        if (!TickMove(dt))
            return; // reached the end and was removed
    }
    ::WARCRAFTFollowEnemyLogo(self); // flyers: keep the logo (and mark) straight above

    EntFireByHandle(self, "CallScriptFunction", "Think", MOVE_INTERVAL, null, null);
}

// Height the NPC should be at above/at a node.
function TravelHeightAt(node) {
    local pos = node.GetOrigin();
    if (!config.flying)
        return pos.z;
    // Fly flyHeight above the node, but stay under any ceiling.
    local trace = { start = pos + Vector(0, 0, 16), end = pos + Vector(0, 0, config.flyHeight), mask = 16513 };
    TraceLineEx(trace);
    return trace.hit ? WARCRAFTMaxValue(pos.z + 16.0, trace.endpos.z - FLY_CEILING_GAP) : pos.z + config.flyHeight;
}

function SnapToGround(pos) {
    local trace = {
        start = Vector(pos.x, pos.y, pos.z + GROUND_TRACE_UP),
        end = Vector(pos.x, pos.y, pos.z - GROUND_TRACE_DOWN),
        mask = 16513
    };
    TraceLineEx(trace);
    return trace.hit ? Vector(pos.x, pos.y, trace.endpos.z + 2.0) : pos;
}

// Moves toward the current node. Returns false if the NPC was removed.
function TickMove(dt) {
    if (nodeIndex >= nodes.len())
        return ReachedEnd();

    local node = nodes[nodeIndex];
    if (!WARCRAFTIsValidEntity(node)) {
        nodeIndex++;
        return true;
    }

    PlayAnim(config.moveAnim);

    local pos = self.GetOrigin();
    local goal = node.GetOrigin();
    local delta = Vector(goal.x - pos.x, goal.y - pos.y, 0);
    local dist = delta.Length();

    if (dist <= ARRIVE_DISTANCE) {
        nodeIndex++;
        if (nodeIndex >= nodes.len())
            return ReachedEnd();
        return true;
    }

    delta.Norm();
    local speed = config.speed * (Time() < slowUntil ? slowMult : 1.0);
    local step = WARCRAFTMinValue(dist, speed * dt);
    local next = pos + delta * step;

    if (config.flying) {
        // Ease toward the travel height of the node ahead.
        local wantZ = TravelHeightAt(node);
        next.z = pos.z + (wantZ - pos.z) * WARCRAFTMinValue(1.0, 3.0 * dt);
    } else {
        next = SnapToGround(Vector(next.x, next.y, pos.z));
    }

    self.SetAbsOrigin(next);
    self.SetAbsAngles(QAngle(0, atan2(delta.y, delta.x) * 180.0 / PI + config.yawOffset, 0));
    return true;
}

// End of the path. Returns false if the NPC was removed.
function ReachedEnd() {
    if (config.isBoss) {
        atDoor = true;
        nextAttackTime = Time();
        if ("CathedralBossAtDoor" in getroottable())
            ::CathedralBossAtDoor(self);
        return true;
    }

    if ("CathedralNpcLeaked" in getroottable())
        ::CathedralNpcLeaked(self);
    Despawn();
    return false;
}

// Boss at the door: alternate its attack animations while not stunned.
function TickDoorAttack() {
    if (attacksStopped || Time() < stunnedUntil || Time() < nextAttackTime)
        return;
    nextAttackTime = Time() + config.attackInterval;
    local anims = config.attackAnims;
    local anim = anims[attackIndex % anims.len()];
    attackIndex++;
    currentAnim = anim;
    WARCRAFTSetAnimation(self, anim, config.idleAnim);
    WARCRAFTPlayEntitySound(config.attackSound, self, WARCRAFTGetSoundLevel(WARCRAFT_CONST.SOUND_RADIUS_DEFAULT * 3.0));
}

// Dead: walkers play their death animation, flyers drop to the ground first.
// Returns true once the entity was removed.
function TickDead(dt) {
    if (config.flying && !landed) {
        local pos = self.GetOrigin();
        local next = pos - Vector(0, 0, FALL_SPEED * dt);
        local trace = { start = pos, end = next, mask = 16513, ignore = self };
        TraceLineEx(trace);
        if (trace.hit) {
            self.SetAbsOrigin(trace.endpos);
            landed = true;
            cleanupLeft = DEATH_CLEANUP_DELAY * 0.5;
        } else {
            self.SetAbsOrigin(next);
        }
        return false;
    }

    cleanupLeft -= dt;
    if (cleanupLeft <= 0.0) {
        started = false;
        self.AcceptInput("Kill", "", null, null);
        return true;
    }
    return false;
}
