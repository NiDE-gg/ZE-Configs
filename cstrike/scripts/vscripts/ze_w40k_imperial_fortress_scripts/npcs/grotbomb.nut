IncludeScript("ze_w40k_imperial_fortress_scripts/common.nut");

// -----------------------------------------------------------------------
// Ork Grot Bomb — flying kamikaze rocket steered by a grot.
// Spawned through WARCRAFTSpawnGrotBomb (main.nut) exactly at an info_target
// in the sky; it circles around that point, wobbling and dipping as if the
// grot is struggling to keep the rocket in the air.
//
//   PATROL -> a CT comes in range and in sight
//   LOCK   -> keeps circling for LOCK_TIME, shaking harder
//   DIVE   -> flies straight at where the CT was when the lock ended
//   explodes on hitting the world, a CT, or after DIVE_MAX_TIME
//
// Shooting the grot (health 0) doesn't stop the rocket: it keeps its current
// direction, now pulled down by gravity, until it crashes and explodes.
// The explosion damages, ignites and knocks back every CT in the blast.
// -----------------------------------------------------------------------

local ANIM_IDLE           = "idle";

// Flight
local PATROL_RADIUS       = 360.0;  // average circle radius around the spawn point
local PATROL_RADIUS_SWING = 90.0;   // the radius drifts in and out by this much
local PATROL_SPEED        = 420.0;  // units per second along the circle
local ALT_WOBBLE          = 50.0;   // slow up/down drift
local DIP_DEPTH           = 110.0;  // depth of the occasional "losing control" dip
local DIP_TIME            = 1.2;    // a dip goes down and back up over this long
local DIP_INTERVAL_MIN    = 3.0;    // seconds between dips
local DIP_INTERVAL_MAX    = 6.0;
local ROLL_WOBBLE         = 25.0;   // degrees of side-to-side roll while patrolling
local LOCK_ROLL_WOBBLE    = 45.0;   // ...and while locking on

// Attack
local DETECT_RANGE        = 1600.0;
local LOCK_TIME           = 1.0;    // waits this long after spotting a CT, then dives
local DIVE_SPEED          = 950.0;
local DIVE_MAX_TIME       = 5.0;
local CONTACT_RADIUS      = 64.0;   // touching a CT this close explodes the rocket
local FALL_GRAVITY        = 700.0;  // pulls the rocket down once the grot is dead
local FALL_MAX_TIME       = 8.0;

// Explosion
local EXPLOSION_RADIUS    = 420.0;
local EXPLOSION_DAMAGE    = 70;     // at the center, half at the edge
local EXPLOSION_IGNITE    = 4.0;
local EXPLOSION_PUSH_XY   = 550.0;
local EXPLOSION_PUSH_Z    = 300.0;
local EXPLOSION_PARTICLES = [WARCRAFT_CONST.PARTICLE_EXPLOSION_HUGE_G, WARCRAFT_CONST.PARTICLE_EXPLOSION_HUGE_H];
local EXPLOSION_SOUND_LEVEL = 110;

local SOUND_ENGINE        = WARCRAFT_CONST.SOUND_GROTBOMB_ENGINE;
local SOUND_LOCK          = WARCRAFT_CONST.SOUND_GROTBOMB_LOCK;
local SOUND_EXPLOSION     = WARCRAFT_CONST.SOUND_GROTBOMB_EXPLOSION;
local SOUND_DIVE          = WARCRAFT_CONST.SOUND_GROTBOMB_DIVE;
local ENGINE_SOUND_EVERY  = 2.0;

local THINK_INTERVAL      = 0.05;

local STATE_PATROL        = 0;
local STATE_LOCK          = 1;
local STATE_DIVE          = 2;
local STATE_FALL          = 3;      // grot dead, rocket out of control
local STATE_DONE          = 4;

// Health (same proxy system as the other NPCs)
local healthScaleByAliveCt = true;
local hpPerAliveCt        = 25;
local baseHealth          = 150;
local maxHealth           = 2000;
local currentHealth       = 150;
local engineHealthProxy   = 100000;
local lastEngineHealth    = 100000;
local healthInitialized   = false;

local npcName             = "Grot Bomb";
local markerName          = "";
local started             = false;
local lastAttacker        = null;

local state               = STATE_PATROL;
local stateTime           = 0.0;    // time spent in the current state
local center              = null;   // patrol center (spawn point)
local angle               = 0.0;    // position on the circle
local angleDir            = 1.0;    // circling direction
local clock               = 0.0;
local dipStart            = -100.0;
local nextDipAt           = 0.0;
local nextEngineSound     = 0.0;
local velocity            = Vector(0, 0, 0);
local target              = null;

// -----------------------------------------------------------------------
// Setup hooks used by the spawner and other scripts
// -----------------------------------------------------------------------

function SetProfile(_profileName) {}

function SetNpcName(nextNpcName) {
    npcName = (nextNpcName == null || nextNpcName == "") ? "Grot Bomb" : nextNpcName;
}

function SetMarkerName(nextMarkerName) {
    markerName = nextMarkerName == null ? "" : nextMarkerName;
}

function SetMaxHealth(nextMaxHealth) {
    baseHealth = WARCRAFTMaxValue(1, nextMaxHealth.tointeger());
    maxHealth = baseHealth;
    currentHealth = maxHealth;
}

// "Dead" once the grot is shot: abilities and turrets stop targeting it, even
// while the rocket is still falling.
function IsNpcDead() {
    return state >= STATE_FALL;
}

function Start() {
    if (started)
        return;
    started = true;
    WARCRAFTRegisterNpc(self);

    if (healthScaleByAliveCt)
        maxHealth = WARCRAFTMinValue(baseHealth + WARCRAFTCountAliveCTPlayers() * hpPerAliveCt, maxHealth);
    else
        maxHealth = baseHealth;
    maxHealth = WARCRAFTMaxValue(1, (maxHealth * WARCRAFT_CONST.NPC_HEALTH_MULT).tointeger());
    currentHealth = maxHealth;
    InitializeHealth();

    center = self.GetOrigin();
    angle = RandomFloat(0.0, 2.0 * PI);
    angleDir = RandomInt(0, 1) == 0 ? 1.0 : -1.0;
    clock = RandomFloat(0.0, 10.0);
    nextDipAt = clock + RandomFloat(DIP_INTERVAL_MIN, DIP_INTERVAL_MAX);
    // Start on the circle so the first step isn't a jump.
    self.SetAbsOrigin(PatrolPosition());

    WARCRAFTSetAnimation(self, ANIM_IDLE, ANIM_IDLE);
    EntFireByHandle(self, "CallScriptFunction", "Think", THINK_INTERVAL, null, null);
}

function Stop() {
    started = false;
}

// -----------------------------------------------------------------------
// Health
// -----------------------------------------------------------------------

function ApplyEntityHealth() {
    if (!self.IsValid())
        return;
    self.AcceptInput("SetHealth", engineHealthProxy.tostring(), null, null);
    lastEngineHealth = engineHealthProxy;
}

function InitializeHealth() {
    if (healthInitialized)
        return;
    healthInitialized = true;
    ApplyEntityHealth();
    self.ConnectOutput("OnDamaged", "OnDamaged");
    self.ConnectOutput("OnHealthChanged", "OnDamaged");
}

function OnDamaged() {
    if (!started || state >= STATE_FALL || !self.IsValid())
        return;
    if (WARCRAFTIsValidEntity(activator) && activator.IsPlayer() && activator.GetTeam() == WARCRAFT_TEAM.CT)
        lastAttacker = activator;
    SyncHealthFromEntity(true);
}

function SyncHealthFromEntity(showBar) {
    local result = WARCRAFTSyncProxyHealth(self, state >= STATE_FALL, engineHealthProxy, lastEngineHealth, currentHealth);
    if (result == null)
        return;
    lastEngineHealth = result.lastEngineHealth;
    currentHealth = result.currentHealth;
    if (showBar && WARCRAFTIsValidEntity(activator) && activator.IsPlayer()) {
        ClientPrint(activator, WARCRAFT_CONST.HUD_PRINTCENTER,
            format("%s - %d/%d\n%s", npcName, currentHealth, maxHealth, WARCRAFTHpBarString(currentHealth, maxHealth)));
    }
}

// The grot is dead: the shooter gets the kill, the rocket keeps going on its own.
function KillPilot() {
    if ("WARCRAFTOnNPCKill" in getroottable())
        ::WARCRAFTOnNPCKill(lastAttacker);
    ::WARCRAFTMakeCorpse(self);
    SetState(STATE_FALL);
}

// -----------------------------------------------------------------------
// Think
// -----------------------------------------------------------------------

function SetState(next) {
    state = next;
    stateTime = 0.0;
}

function Think() {
    if (!self.IsValid() || !started || state == STATE_DONE)
        return;

    local dt = THINK_INTERVAL;
    clock += dt;
    stateTime += dt;

    if (state < STATE_FALL) {
        SyncHealthFromEntity(false);
        if (currentHealth <= 0)
            KillPilot();
    }

    if (state == STATE_PATROL || state == STATE_LOCK)
        TickPatrol(dt);
    else
        TickFlight(dt);
    ::WARCRAFTFollowEnemyLogo(self); // keep the logo (and mark) straight above while it tilts

    if (state != STATE_DONE)
        EntFireByHandle(self, "CallScriptFunction", "Think", THINK_INTERVAL, null, null);
}

// -----------------------------------------------------------------------
// Patrol / lock: circle the spawn point with wobbles and dips
// -----------------------------------------------------------------------

function PatrolPosition() {
    local radius = PATROL_RADIUS + PATROL_RADIUS_SWING * sin(clock * 0.4);
    local z = ALT_WOBBLE * sin(clock * 0.9) + 0.4 * ALT_WOBBLE * sin(clock * 2.3);

    // Dip: drop and climb back along half a sine wave.
    local dipT = (clock - dipStart) / DIP_TIME;
    if (dipT >= 0.0 && dipT <= 1.0)
        z -= DIP_DEPTH * sin(dipT * PI);

    return center + Vector(cos(angle) * radius, sin(angle) * radius, z);
}

function TickPatrol(dt) {
    if (clock >= nextDipAt) {
        dipStart = clock;
        nextDipAt = clock + DIP_TIME + RandomFloat(DIP_INTERVAL_MIN, DIP_INTERVAL_MAX);
    }

    local radius = PATROL_RADIUS + PATROL_RADIUS_SWING * sin(clock * 0.4);
    angle += angleDir * (PATROL_SPEED / WARCRAFTMaxValue(50.0, radius)) * dt;

    local oldPos = self.GetOrigin();
    local newPos = PatrolPosition();
    velocity = (newPos - oldPos) * (1.0 / dt);
    self.SetAbsOrigin(newPos);
    FaceVelocity(state == STATE_LOCK ? LOCK_ROLL_WOBBLE : ROLL_WOBBLE);

    if (clock >= nextEngineSound) {
        nextEngineSound = clock + ENGINE_SOUND_EVERY;
        WARCRAFTPlayEntitySound(SOUND_ENGINE, self, WARCRAFTGetSoundLevel());
    }

    if (state == STATE_PATROL) {
        target = FindTarget();
        if (target != null) {
            SetState(STATE_LOCK);
            WARCRAFTPlayEntitySound(SOUND_LOCK, self, WARCRAFTGetSoundLevel());
        }
    } else if (stateTime >= LOCK_TIME) {
        // Pick again now: whoever triggered the lock isn't necessarily the one it dives at.
        target = FindTarget();
        if (target == null) {
            SetState(STATE_PATROL);
            return;
        }
        // Commit to a straight line at where the target is right now.
        local dir = target.GetCenter() - self.GetOrigin();
        if (dir.LengthSqr() < 1.0) { dir = Vector(0, 0, -1); } else { dir.Norm(); }
        velocity = dir * DIVE_SPEED;
        WARCRAFTPlayEntitySound(SOUND_DIVE, self, WARCRAFTGetSoundLevel());
        SetState(STATE_DIVE);
    }
}

// -----------------------------------------------------------------------
// Dive / fall: straight-line flight until something is hit
// -----------------------------------------------------------------------

function TickFlight(dt) {
    if (state == STATE_FALL)
        velocity.z -= FALL_GRAVITY * dt;

    local oldPos = self.GetOrigin();
    local newPos = oldPos + velocity * dt;

    local trace = { start = oldPos, end = newPos, mask = 16513, ignore = self };
    TraceLineEx(trace);
    if (trace.hit) {
        Explode(trace.endpos);
        return;
    }

    self.SetAbsOrigin(newPos);
    FaceVelocity(state == STATE_FALL ? LOCK_ROLL_WOBBLE : 0.0);

    if (TouchingCt(newPos)) {
        Explode(newPos);
        return;
    }

    local maxTime = state == STATE_DIVE ? DIVE_MAX_TIME : FALL_MAX_TIME;
    if (stateTime >= maxTime)
        Explode(newPos);
}

// -----------------------------------------------------------------------
// Helpers
// -----------------------------------------------------------------------

// Points the rocket's nose along its velocity and rolls it by up to `rollAmount`.
function FaceVelocity(rollAmount) {
    if (velocity.LengthSqr() < 1.0)
        return;
    local horiz = sqrt(velocity.x * velocity.x + velocity.y * velocity.y);
    local yaw = atan2(velocity.y, velocity.x) * 180.0 / PI;
    local pitch = -atan2(velocity.z, horiz) * 180.0 / PI;
    local roll = rollAmount * sin(clock * 3.1);
    self.SetAbsAngles(QAngle(pitch, yaw, roll));
}

function IsAliveCt(ent) {
    return WARCRAFTIsAlivePlayer(ent) && ent.GetTeam() == WARCRAFT_TEAM.CT;
}

// Every alive CT in DETECT_RANGE the rocket can see.
function GetVisibleTargets() {
    local origin = self.GetOrigin();
    local list = [];
    for (local p = null; p = Entities.FindByClassnameWithin(p, "player", origin, DETECT_RANGE); ) {
        if (!IsAliveCt(p))
            continue;
        local los = { start = origin, end = p.GetCenter(), mask = 16513, ignore = self };
        TraceLineEx(los);
        if (los.hit && (los.endpos - p.GetCenter()).LengthSqr() > 2500.0)
            continue;
        list.append(p);
    }
    return list;
}

// A random visible CT in range, or null.
function FindTarget() {
    local list = GetVisibleTargets();
    return list.len() > 0 ? list[RandomInt(0, list.len() - 1)] : null;
}

function TouchingCt(pos) {
    for (local p = null; p = Entities.FindByClassnameWithin(p, "player", pos, CONTACT_RADIUS + 48.0); ) {
        if (IsAliveCt(p) && (p.GetCenter() - pos).LengthSqr() <= CONTACT_RADIUS * CONTACT_RADIUS)
            return true;
    }
    return false;
}

// -----------------------------------------------------------------------
// Explosion
// -----------------------------------------------------------------------

function Explode(pos) {
    if (state == STATE_DONE)
        return;
    SetState(STATE_DONE);

    foreach (fx in EXPLOSION_PARTICLES)
        DispatchParticleEffect(fx, pos, Vector(0, 0, 0));
    EmitSoundEx({
        sound_name  = SOUND_EXPLOSION,
        origin      = pos,
        sound_level = EXPLOSION_SOUND_LEVEL,
        volume      = WARCRAFT_CONST.SOUND_VOLUME_DEFAULT
    });
    ScreenShake(pos, 14.0, 30.0, 0.8, EXPLOSION_RADIUS * 3.0, 0, true);

    for (local p = null; p = Entities.FindByClassnameWithin(p, "player", pos, EXPLOSION_RADIUS); ) {
        if (!IsAliveCt(p))
            continue;
        local toPlayer = p.GetCenter() - pos;
        local dist = toPlayer.Length();
        local falloff = 1.0 - 0.5 * WARCRAFTMinValue(1.0, dist / EXPLOSION_RADIUS);
        local dmg = (EXPLOSION_DAMAGE.tofloat() * falloff * WARCRAFT_CONST.NPC_DAMAGE_MULT).tointeger();
        WARCRAFTDealDamageWithImpact(self, p, dmg, WARCRAFT_CONST.DMG_BLAST, toPlayer, 0.0, 0.0);
        ::WARCRAFTIgnite(p, EXPLOSION_IGNITE);

        // Knockback away from the blast (set directly; damage force doesn't move CS:S players).
        local push = Vector(toPlayer.x, toPlayer.y, 0);
        if (push.LengthSqr() < 0.01) { push = Vector(1, 0, 0); } else { push.Norm(); }
        p.SetAbsVelocity(p.GetAbsVelocity()
            + Vector(push.x * EXPLOSION_PUSH_XY * falloff, push.y * EXPLOSION_PUSH_XY * falloff, EXPLOSION_PUSH_Z * falloff));
    }

    NetProps.SetPropInt(self, "m_takedamage", 0);
    currentHealth = 0;

    if (markerName != "") {
        local marker = Entities.FindByName(null, markerName);
        if (WARCRAFTIsValidEntity(marker))
            marker.AcceptInput("Kill", "", null, null);
    }
    EntFireByHandle(self, "Kill", "", 0.0, null, null);
}
