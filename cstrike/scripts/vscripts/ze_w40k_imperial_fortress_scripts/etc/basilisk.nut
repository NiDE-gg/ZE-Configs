IncludeScript("ze_w40k_imperial_fortress_scripts/common.nut");

// -----------------------------------------------------------------------
// Basilisk — stationary long-range artillery (CT side).
// Attach to the Basilisk's prop_dynamic (vscripts keyvalue). The model needs
// a "fire" animation.
//
// Every BASILISK_FIRE_INTERVAL seconds it picks a random T player or NPC in
// range (no line of sight needed — it is artillery) and fires:
//   1. "fire" animation, firing sound and a screen shake for players near the
//      Basilisk.
//   2. A big red beam from the sky marks the impact spot (the ground under the
//      target when the shot was fired), so the target can still run. It ends
//      just before the impact.
//   3. After BASILISK_FLIGHT_TIME the shell lands: huge explosion particles,
//      screen shake around the impact, damage to every T and NPC in
//      BASILISK_DAMAGE_RADIUS, and they burn for BASILISK_IGNITE_TIME.
//
// Starts on its own after spawning. Map inputs (RunScriptCode on the Basilisk):
//   Stop()   -> stops firing (shells already in the air still land)
//   Start()  -> fires again
// Set BASILISK_AUTO_START to false to keep it silent until Start() is called.
// -----------------------------------------------------------------------

local BASILISK_AUTO_START     = true;
local BASILISK_RANGE          = 5000.0;
local BASILISK_FIRE_INTERVAL  = 20.0;   // seconds between shots
local BASILISK_FLIGHT_TIME    = 3.0;   // seconds from firing to impact (marker beam duration)
// Damage per shell: BASILISK_DAMAGE + BASILISK_DAMAGE_PER_T per alive zombie
// (counted when the shell lands).
local BASILISK_DAMAGE         = 500;
local BASILISK_DAMAGE_PER_T   = 50;
local BASILISK_DAMAGE_RADIUS  = 600.0;
local BASILISK_IGNITE_TIME    = 5.0;

// Screen shake (amplitude, frequency, duration, radius)
local FIRE_SHAKE_AMPLITUDE    = 16.0;
local FIRE_SHAKE_FREQUENCY    = 40.0;
local FIRE_SHAKE_DURATION     = 1.0;
local FIRE_SHAKE_RADIUS       = 1500.0; // players this close to the Basilisk feel the shot
local IMPACT_SHAKE_AMPLITUDE  = 12.0;
local IMPACT_SHAKE_FREQUENCY  = 30.0;
local IMPACT_SHAKE_DURATION   = 0.8;
local IMPACT_SHAKE_RADIUS     = 1200.0;

// Visuals
local MARKER_SKY_HEIGHT       = 4000.0; // marker beam start above the impact spot (clipped by ceilings)
local MARKER_COLOR            = "255 0 0";
local MARKER_WIDTH            = 60;
local MARKER_CORE_COLOR       = "255 120 120";
local MARKER_CORE_WIDTH       = 16;
local MARKER_EARLY_END        = 0.2;    // the marker disappears this long before impact
local BEAM_TEXTURE            = "sprites/laserbeam.vmt";
local EXPLOSION_PARTICLES     = [WARCRAFT_CONST.PARTICLE_EXPLOSION_HUGE_H, WARCRAFT_CONST.PARTICLE_EXPLOSION_HUGE_J];
local ANIM_FIRE               = "fire";

// Sounds (relative to dow/sound).
// Levels in dB: 75 is a normal gunshot, 100+ carries across a large area.
local SOUND_FIRE              = "genericExplosion.mp3"; // placeholder: no artillery firing sound yet
local SOUND_INCOMING          = "flight_2.mp3";         // 3.6s, so it starts as the shell is fired
local SOUND_EXPLOSION         = "genericExplosion.mp3";
local SOUND_FIRE_LEVEL        = 120;
local SOUND_INCOMING_LEVEL    = 90;
local SOUND_EXPLOSION_LEVEL   = 110;
local INCOMING_SOUND_LEAD     = 3.0;    // incoming whistle starts this long before impact (>= flight time: right when fired)

local THINK_INTERVAL          = 0.25;

local active = false;
local thinkToken = 0;
local nextFireTime = 0.0;
local lastTarget = null;
local pendingImpacts = [];      // shells in the air, FIFO: { pos }

function Precache() {
    PrecacheSound(SOUND_FIRE);
    PrecacheSound(SOUND_INCOMING);
    PrecacheSound(SOUND_EXPLOSION);
    PrecacheModel(BEAM_TEXTURE);
    foreach (fx in EXPLOSION_PARTICLES)
        PrecacheEntityFromTable({ classname = "info_particle_system", effect_name = fx });
}

// -----------------------------------------------------------------------
// Start / stop
// -----------------------------------------------------------------------

function Start() {
    active = true;
    thinkToken++;
    // Random first delay so several Basilisks don't fire in sync.
    nextFireTime = Time() + RandomFloat(1.0, BASILISK_FIRE_INTERVAL);
    Think(thinkToken);
}

function Stop() {
    active = false;
    thinkToken++;
}

function Think(token) {
    if (token != thinkToken || !active || !self.IsValid())
        return;

    local now = Time();
    if (now >= nextFireTime) {
        local target = PickTarget();
        if (target != null) {
            Fire(target);
            nextFireTime = now + BASILISK_FIRE_INTERVAL;
        } else {
            nextFireTime = now + 1.0; // nobody in range, check again shortly
        }
    }

    EntFireByHandle(self, "RunScriptCode", "Think(" + token + ")", THINK_INTERVAL, null, null);
}

// -----------------------------------------------------------------------
// Targeting
// -----------------------------------------------------------------------

function InRange(ent) {
    return (ent.GetOrigin() - self.GetOrigin()).LengthSqr() <= BASILISK_RANGE * BASILISK_RANGE;
}

// Alive T players and live warcraft NPCs in range (no line of sight needed).
function GetCandidates() {
    local list = [];
    for (local p = null; p = Entities.FindByClassnameWithin(p, "player", self.GetOrigin(), BASILISK_RANGE); ) {
        if (p.IsAlive() && p.GetTeam() == WARCRAFT_TEAM.TERRORIST)
            list.append(p);
    }
    foreach (_idx, e in ::WARCRAFT_ACTIVE_NPCS) {
        if (!WARCRAFTIsValidEntity(e)) { continue; }
        try { if (e.GetScriptScope().IsNpcDead()) { continue; } } catch (err) { continue; }
        if (InRange(e))
            list.append(e);
    }
    return list;
}

// A random enemy in range, avoiding the previous target when there is a choice.
function PickTarget() {
    local candidates = GetCandidates();
    if (candidates.len() > 1 && lastTarget != null) {
        local idx = candidates.find(lastTarget);
        if (idx != null)
            candidates.remove(idx);
    }
    if (candidates.len() == 0)
        return null;
    lastTarget = candidates[RandomInt(0, candidates.len() - 1)];
    return lastTarget;
}

// Floor position under an entity (players may be jumping or on a ledge).
function GetGroundPos(ent) {
    local origin = ent.GetOrigin();
    local trace = { start = origin + Vector(0, 0, 8), end = origin - Vector(0, 0, 2000), mask = 16513, ignore = ent };
    TraceLineEx(trace);
    return trace.hit ? trace.endpos : origin;
}

// -----------------------------------------------------------------------
// Firing
// -----------------------------------------------------------------------

function Fire(target) {
    EntFireByHandle(self, "SetAnimation", ANIM_FIRE, 0.0, null, null);
    WARCRAFTPlayEntitySound(SOUND_FIRE, self, SOUND_FIRE_LEVEL);
    ScreenShake(self.GetOrigin(), FIRE_SHAKE_AMPLITUDE, FIRE_SHAKE_FREQUENCY, FIRE_SHAKE_DURATION, FIRE_SHAKE_RADIUS, 0, true);

    // The shell lands where the target stood when the shot was fired.
    local impactPos = GetGroundPos(target);
    SpawnMarkerBeam(impactPos);
    pendingImpacts.append({ pos = impactPos });
    EntFireByHandle(self, "RunScriptCode", "PlayIncoming()",
        WARCRAFTMaxValue(0.0, BASILISK_FLIGHT_TIME - INCOMING_SOUND_LEAD), null, null);
    EntFireByHandle(self, "CallScriptFunction", "Impact", BASILISK_FLIGHT_TIME, null, null);
}

// Wide red beam with a bright core from the sky down to the impact spot.
function SpawnMarkerBeam(groundPos) {
    local sky = { start = groundPos + Vector(0, 0, 16), end = groundPos + Vector(0, 0, MARKER_SKY_HEIGHT), mask = 16513 };
    TraceLineEx(sky);
    local skyPos = sky.hit ? sky.endpos - Vector(0, 0, 4) : sky.end;
    local life = WARCRAFTMaxValue(0.1, BASILISK_FLIGHT_TIME - MARKER_EARLY_END);
    SpawnBeam(skyPos, groundPos, MARKER_COLOR, MARKER_WIDTH, 200, life);
    SpawnBeam(skyPos, groundPos, MARKER_CORE_COLOR, MARKER_CORE_WIDTH, 255, life);
}

// Static env_beam between two points; everything is removed after `life`.
function SpawnBeam(startPos, endPos, color, width, alpha, life) {
    try {
        local uid   = UniqueString();
        local sName = "bss_" + uid;
        local eName = "bse_" + uid;

        local sEnt = Entities.CreateByClassname("info_target");
        sEnt.KeyValueFromString("targetname", sName);
        sEnt.DispatchSpawn();
        sEnt.SetAbsOrigin(startPos);

        local eEnt = Entities.CreateByClassname("info_target");
        eEnt.KeyValueFromString("targetname", eName);
        eEnt.DispatchSpawn();
        eEnt.SetAbsOrigin(endPos);

        local beam = Entities.CreateByClassname("env_beam");
        beam.KeyValueFromString("LightningStart", sName);
        beam.KeyValueFromString("LightningEnd",   eName);
        beam.KeyValueFromString("texture",        BEAM_TEXTURE);
        beam.KeyValueFromString("rendercolor",    color);
        beam.KeyValueFromString("renderamt",      alpha.tostring());
        beam.KeyValueFromString("life",           life.tostring());
        beam.KeyValueFromString("BoltWidth",      width.tostring());
        beam.KeyValueFromString("NoiseAmplitude", "0");
        // Each strike sends the client a beam that lasts `life` and can't be
        // removed early; the next strike comes after life + StrikeTime. A huge
        // StrikeTime means one strike only, so the beam ends exactly after `life`.
        beam.KeyValueFromString("StrikeTime",     "999");
        beam.KeyValueFromInt("spawnflags", 1);
        beam.DispatchSpawn();
        beam.AcceptInput("TurnOn", "", null, null);

        // info_target survives round restarts in CS:S, so always clean up.
        local killAfter = life + 0.05;
        EntFireByHandle(sEnt, "Kill", "", killAfter, null, null);
        EntFireByHandle(eEnt, "Kill", "", killAfter, null, null);
        EntFireByHandle(beam, "Kill", "", killAfter, null, null);
    } catch (e) {}
}

// Incoming whistle at the oldest shell still in the air (shells land in order).
function PlayIncoming() {
    if (pendingImpacts.len() == 0)
        return;
    PlaySoundAt(SOUND_INCOMING, pendingImpacts[0].pos + Vector(0, 0, 64), SOUND_INCOMING_LEVEL);
}

// Plays a sound at a world position (no entity needed).
function PlaySoundAt(sound, pos, level) {
    EmitSoundEx({
        sound_name  = sound,
        origin      = pos,
        sound_level = level,
        volume      = WARCRAFT_CONST.SOUND_VOLUME_DEFAULT
    });
}

// -----------------------------------------------------------------------
// Impact
// -----------------------------------------------------------------------

function Impact() {
    if (pendingImpacts.len() == 0)
        return;
    local pos = pendingImpacts.remove(0).pos;

    foreach (fx in EXPLOSION_PARTICLES)
        DispatchParticleEffect(fx, pos, Vector(0, 0, 0));
    ScreenShake(pos, IMPACT_SHAKE_AMPLITUDE, IMPACT_SHAKE_FREQUENCY, IMPACT_SHAKE_DURATION, IMPACT_SHAKE_RADIUS, 0, true);

    PlaySoundAt(SOUND_EXPLOSION, pos + Vector(0, 0, 32), SOUND_EXPLOSION_LEVEL);

    // Scales with the zombies alive right now, in favour of the humans.
    local baseDmg = BASILISK_DAMAGE + BASILISK_DAMAGE_PER_T * WARCRAFTCountAliveTPlayers();

    // T players in the blast.
    for (local p = null; p = Entities.FindByClassnameWithin(p, "player", pos, BASILISK_DAMAGE_RADIUS); ) {
        if (!p.IsAlive() || p.GetTeam() != WARCRAFT_TEAM.TERRORIST) { continue; }
        local dmg = (baseDmg.tofloat() * WARCRAFTGetMarkMultiplier(p)).tointeger();
        WARCRAFTDealTeamSafeDamage(null, p, dmg, WARCRAFT_CONST.DMG_BLAST);
        Ignite(p);
    }

    // NPCs in the blast.
    local radiusSqr = BASILISK_DAMAGE_RADIUS * BASILISK_DAMAGE_RADIUS;
    foreach (_idx, e in ::WARCRAFT_ACTIVE_NPCS) {
        if (!WARCRAFTIsValidEntity(e)) { continue; }
        try { if (e.GetScriptScope().IsNpcDead()) { continue; } } catch (err) { continue; }
        if ((e.GetCenter() - pos).LengthSqr() > radiusSqr) { continue; }
        local dmg = (baseDmg.tofloat() * WARCRAFTGetMarkMultiplier(e)).tointeger();
        e.TakeDamage(dmg, WARCRAFT_CONST.DMG_BLAST, null);
        Ignite(e);
    }
}

// Sets the entity on fire for BASILISK_IGNITE_TIME, with an Extinguish failsafe
// (some builds keep burning after IgniteLifetime ends).
function Ignite(ent) {
    EntFireByHandle(ent, "IgniteLifetime", BASILISK_IGNITE_TIME.tostring(), 0.0, null, null);
    EntFireByHandle(ent, "Extinguish", "", BASILISK_IGNITE_TIME + 0.1, null, null);
}

if (BASILISK_AUTO_START)
    EntFireByHandle(self, "CallScriptFunction", "Start", 0.1, null, null);
