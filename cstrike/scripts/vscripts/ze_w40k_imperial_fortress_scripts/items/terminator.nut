IncludeScript("ze_w40k_imperial_fortress_scripts/common.nut");

// -----------------------------------------------------------------------
// Terminator — combined model animation + ability script.
// Goes on the prop_dynamic that is parented to the owner's knife.
//   Knife pickup        -> this model: RunScriptCode "Update()"
// No button needed: the holder's +use is polled directly.
// E fires the selected ability, Shift+E switches to the next one.
//
// Abilities:
//   Lasercannon — instant beam from the "laserstart" attachment to the
//                 target's center (or the crosshair point if none).
//   Aimed Shot  — 2s channel: the caster is frozen with their view locked
//                 on the target, then fires. Cannot be cancelled.
//   Mark Target — crosshair sprite on the target for 20s; marked targets
//                 take increased ranged damage.
// -----------------------------------------------------------------------

local LASER_DAMAGE    = 300;
local LASER_RANGE     = 4000.0;
local LASER_COOLDOWN  = 2.0;
local LASER_VOICE_CHANCE = 20;    // % of Lasercannon shots followed by a voice line
local LASER_VOICE_DELAY  = 1.0;   // seconds after the shot

local AIMED_DAMAGE          = 900;
local AIMED_RANGE           = 6000.0;
local AIMED_CAST_TIME       = 2.0;
local AIMED_COOLDOWN        = 15.0;

local MARK_RANGE       = 6000.0;
local MARK_DURATION    = 20.0;
local MARK_COOLDOWN    = 20.0;
local MARK_DAMAGE_MULT = 2.0;

local AIM_TOL             = 90.0;
local ATTACK_ANIM_TIME    = 0.6;
local ATTACHMENT_LASER    = "laserstart";
local ANIM_STAND_ATTACK   = "standattack";
local ANIM_RUN_ATTACK     = "runattack";

local THINK_INTERVAL      = 0.03; // fast enough to catch quick E taps
local FOCUS_BEAM_LIFE     = 0.1;
local SHOT_BEAM_DELAY     = 0.05; // lets the attack animation start before "laserstart" is read
local HUD_INTERVAL        = 0.1;  // how often the HUD text is rebuilt and compared
// Every resend makes the client redraw (a visible brightness pulse), so
// unchanged text is only resent shortly before it would expire.
local HUD_HOLD_TIME       = 10.0; // message lifetime on the client
local HUD_KEEPALIVE       = 9.0;  // resend unchanged text before it expires
local HUD_CHANNEL         = 3;    // quest_display uses channel 2
local HUD_X               = 0.01; // left edge, aligned with the radar
local HUD_Y               = 0.25; // just below the radar, clear of the chat
local HUD_BAR_SEGMENTS    = 10;

local ABILITY_LASER = 0;
local ABILITY_AIMED = 1;
local ABILITY_MARK  = 2;
local ABILITY_NAMES = ["Lasercannon", "Aimed Shot", "Mark Target"];
local ABILITY_DESCRIPTIONS = [
    "Fires a laser at the enemy in your crosshair for " + LASER_DAMAGE + " damage. Cooldown "
        + LASER_COOLDOWN.tointeger() + "s.",
    "Freezes you and locks your aim on the target for " + AIMED_CAST_TIME.tointeger()
        + "s, then fires a heavy shot for " + AIMED_DAMAGE + " damage. Cannot be cancelled. Cooldown "
        + AIMED_COOLDOWN.tointeger() + "s.",
    "Marks the target for " + MARK_DURATION.tointeger() + "s. Marked enemies take +"
        + ((MARK_DAMAGE_MULT - 1.0) * 100.0 + 0.5).tointeger() + "% ranged damage. Cooldown "
        + MARK_COOLDOWN.tointeger() + "s."
];

local player = null;            // Owner of the item.
local model = null;             // This prop_dynamic.
local anim = null;              // Current animation name playing on the model.
local attackAnim = false;       // True while an attack/cast locks movement animation updates.
local attackUnlockAt = 0.0;     // Time the current attack animation releases the lock.
local updatePlayerInterval = WARCRAFT_CONST.TIME_5S;

local selected = ABILITY_LASER;
local readyAt = [0.0, 0.0, 0.0];
local cast = null;              // Active Aimed Shot: { target, endsAt, origin, beam }
local hud = null;
local thinkToken = 0;
local nextHudTime = 0.0;
local lastHudText = null;       // Last text sent; resending identical text causes flicker.
local lastHudSendTime = 0.0;
local nextHideTime = 0.0;
local lastButtons = 0;          // Holder's buttons on the previous think, for press detection.
local laserFallbackWarned = false;
local pendingShotBeams = [];    // Queued shot beams drawn after SHOT_BEAM_DELAY (FIFO).

local soundLevel = WARCRAFT_CONST.SOUND_LEVEL_ITEM; // ability sounds

function Precache() {
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_TERMINATOR_LASER_FIRE);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_TERMINATOR_LASER_IMPACT);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_TERMINATOR_AIM_CHARGE);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_TERMINATOR_AIM_FIRE);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_TERMINATOR_VOICE);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_TERMINATOR_SWITCH);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_TERMINATOR_PICKUP);
    PrecacheModel(WARCRAFT_CONST.MATERIAL_TERMINATOR_MARK);
    PrecacheModel(WARCRAFT_CONST.MATERIAL_TERMINATOR_BEAM);
}

// -----------------------------------------------------------------------
// Setup / think loop
// -----------------------------------------------------------------------

// Binds the item to the activator and starts the think loop.
function Update() {
    player = activator;
    model = self;
    anim = "init";
    attackAnim = false;
    selected = ABILITY_LASER;
    CleanupCast();

    if (WARCRAFTIsAlivePlayer(player) && player.GetTeam() == WARCRAFT_TEAM.CT) {
        player.SetModel(WARCRAFT_CONST.MODEL_ITEM);
        ::WARCRAFTSetArmorClass(player, "plate", self); // item armor (WARCRAFT_ARMOR_TABLE)
        CreateHud();
        PrintAbilityOverview();
        WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_TERMINATOR_PICKUP, player, WARCRAFTGetSoundLevel());
    }

    // A new token stops any loop left over from a previous Update().
    thinkToken++;
    nextHudTime = 0.0;
    lastHudText = null;
    nextHideTime = 0.0;
    // Treat a held E (e.g. from picking up the knife) as already down so it doesn't fire.
    lastButtons = WARCRAFTIsValidEntity(player) ? NetProps.GetPropInt(player, "m_nButtons") : 0;
    Think(thinkToken);
}

function Think(token) {
    if (token != thinkToken || !WARCRAFTIsValidEntity(model))
        return;
    if (!WARCRAFTIsAlivePlayer(player)) {
        Shutdown();
        return;
    }

    local now = Time();
    local isCt = player.GetTeam() == WARCRAFT_TEAM.CT;

    local buttons = NetProps.GetPropInt(player, "m_nButtons");
    local usePressed = (buttons & WARCRAFT_CONST.BTN_USE) && !(lastButtons & WARCRAFT_CONST.BTN_USE);
    lastButtons = buttons;
    if (isCt && usePressed)
        HandleUsePress(buttons, now);

    if (cast != null) {
        if (isCt) { TickAimedShot(now); } else { CancelAimedShot(); }
    }

    if (attackAnim && cast == null && now >= attackUnlockAt) {
        attackAnim = false;
        anim = null;
    }
    if (!attackAnim)
        UpdateMovementAnimation();

    if (isCt && now >= nextHudTime) {
        nextHudTime = now + HUD_INTERVAL;
        DrawHud(now);
    } else if (!isCt && lastHudText != null) {
        ClearHud();
    }

    if (now >= nextHideTime) {
        nextHideTime = now + updatePlayerInterval;
        player.KeyValueFromInt("rendermode", 10);
        player.KeyValueFromInt("renderfx", 6);
    }

    EntFireByHandle(self, "RunScriptCode", "Think(" + token + ")", THINK_INTERVAL, null, null);
}

// Stops casting and removes the HUD once the owner is gone.
function Shutdown() {
    CleanupCast();
    ClearHud();
    if (WARCRAFTIsValidEntity(hud))
        EntFireByHandle(hud, "Kill", "", 0.0, null, null);
    hud = null;
}

// Overwrites the long-lived HUD message with a blank one that expires immediately.
function ClearHud() {
    if (WARCRAFTIsValidEntity(hud) && WARCRAFTIsValidEntity(player)) {
        hud.KeyValueFromString("message", " ");
        hud.KeyValueFromFloat("holdtime", 0.1);
        hud.AcceptInput("Display", "", player, player);
    }
    lastHudText = null;
}

// -----------------------------------------------------------------------
// Animation
// -----------------------------------------------------------------------

function SetModelAnimation(nextAnim, defaultAnim) {
    WARCRAFTSetAnimation(model, nextAnim, defaultAnim);
    anim = nextAnim;
}

// Picks the movement animation that matches the owner's current state.
function UpdateMovementAnimation() {
    local onDuck = player.GetFlags() & WARCRAFT_CONST.FL_DUCKING;
    local velLenSqr = player.GetAbsVelocity().LengthSqr();
    local next = WARCRAFT_CONST.ANIM_STAND;
    if (velLenSqr > WARCRAFT_CONST.RUN_VEL_SQR)
        next = WARCRAFT_CONST.ANIM_RUN;
    else if (velLenSqr > WARCRAFT_CONST.WALK_VEL_SQR)
        next = WARCRAFT_CONST.ANIM_WALK;
    else if (onDuck)
        next = WARCRAFT_CONST.ANIM_CROUCH;

    if (anim != next)
        SetModelAnimation(next, next);
}

// Plays "runattack" while moving, "standattack" otherwise, and locks movement updates.
function PlayAttackAnimation() {
    attackAnim = true;
    attackUnlockAt = Time() + ATTACK_ANIM_TIME;
    if (player.GetAbsVelocity().LengthSqr() > WARCRAFT_CONST.WALK_VEL_SQR)
        SetModelAnimation(ANIM_RUN_ATTACK, WARCRAFT_CONST.ANIM_RUN);
    else
        SetModelAnimation(ANIM_STAND_ATTACK, WARCRAFT_CONST.ANIM_STAND);
}

// -----------------------------------------------------------------------
// Input
// -----------------------------------------------------------------------

// Called from Think when the holder presses E. Shift+E cycles abilities, E casts the selected one.
function HandleUsePress(buttons, now) {
    if (buttons & WARCRAFT_CONST.BTN_SPEED) {
        selected = (selected + 1) % ABILITY_NAMES.len();
        WARCRAFTPlayClientSound(WARCRAFT_CONST.SOUND_TERMINATOR_SWITCH, player); // only the holder hears it
        PrintAbility(selected, "\x07FFFFFFSelected: \x07CCCCCC" + ABILITY_DESCRIPTIONS[selected]);
        nextHudTime = 0.0;
        return;
    }

    if (cast != null) {
        PrintAbility(ABILITY_AIMED, "\x07FF6666Already focusing on a target.");
        return;
    }

    if (readyAt[selected] > now) {
        local secs = (readyAt[selected] - now + 0.99).tointeger();
        PrintAbility(selected, "\x07FF6666On cooldown — " + secs + "s remaining.");
        return;
    }

    if (selected == ABILITY_LASER)
        CastLasercannon(now);
    else if (selected == ABILITY_AIMED)
        StartAimedShot(now);
    else
        CastMark(now);

    nextHudTime = 0.0;
}

function PrintAbility(ability, text) {
    ClientPrint(player, WARCRAFT_CONST.HUD_PRINTTALK, "\x07FFAA00[" + ABILITY_NAMES[ability] + "] " + text);
}

// Lists every ability and the controls; shown when the item is picked up.
function PrintAbilityOverview() {
    ClientPrint(player, WARCRAFT_CONST.HUD_PRINTTALK,
        "\x07FFAA00[Terminator] \x07FFFFFFYou are a Terminator. \x07CCCCCC[E] use ability, [Shift+E] switch ability.");
    for (local i = 0; i < ABILITY_NAMES.len(); i++)
        PrintAbility(i, "\x07CCCCCC" + ABILITY_DESCRIPTIONS[i]);
}

// -----------------------------------------------------------------------
// HUD
// -----------------------------------------------------------------------

function CreateHud() {
    if (WARCRAFTIsValidEntity(hud))
        return;
    hud = Entities.CreateByClassname("game_text");
    if (!WARCRAFTIsValidEntity(hud))
        return;
    hud.KeyValueFromString("targetname", "terminator_hud_" + self.GetEntityIndex());
    hud.KeyValueFromFloat("x", HUD_X);
    hud.KeyValueFromFloat("y", HUD_Y);
    hud.KeyValueFromInt("channel", HUD_CHANNEL);
    hud.KeyValueFromInt("effect", 0);
    hud.KeyValueFromString("color", "255 255 255");
    hud.KeyValueFromString("color2", "255 255 255");
    hud.KeyValueFromFloat("fadein", 0.0);
    hud.KeyValueFromFloat("fadeout", 0.0);
    hud.KeyValueFromFloat("holdtime", HUD_HOLD_TIME);
    hud.KeyValueFromInt("spawnflags", 0); // activator only
    hud.DispatchSpawn();
}

function ProgressBar(fraction) {
    local filled = (fraction * HUD_BAR_SEGMENTS).tointeger();
    local bar = "[";
    for (local i = 0; i < HUD_BAR_SEGMENTS; i++)
        bar += i < filled ? "|" : ".";
    return bar + "]";
}

function DrawHud(now) {
    if (!WARCRAFTIsValidEntity(hud))
        CreateHud();
    if (!WARCRAFTIsValidEntity(hud))
        return;

    // The HUD font is proportional, so the status column goes first: every
    // line starts at the same x, which keeps the cooldowns aligned.
    local text = "-= TERMINATOR =-\n";
    for (local i = 0; i < ABILITY_NAMES.len(); i++) {
        local status = "[R]";
        if (i == ABILITY_AIMED && cast != null)
            status = "[AIM]";
        else if (readyAt[i] > now)
            status = "[" + (readyAt[i] - now + 0.99).tointeger() + "s]";
        text += status + "  " + (i == selected ? ">> " : "") + ABILITY_NAMES[i] + "\n";
    }
    if (cast != null) {
        local progress = 1.0 - (cast.endsAt - now) / AIMED_CAST_TIME;
        text += "Aiming " + ProgressBar(WARCRAFTMaxValue(0.0, WARCRAFTMinValue(1.0, progress))) + "\n";
    }
    text += "[E] Use   [Shift+E] Switch";

    if (text == lastHudText && now - lastHudSendTime < HUD_KEEPALIVE)
        return;
    lastHudText = text;
    lastHudSendTime = now;
    hud.KeyValueFromFloat("holdtime", HUD_HOLD_TIME); // ClearHud shortens it
    hud.KeyValueFromString("message", text);
    hud.AcceptInput("Display", "", player, player);
}

// -----------------------------------------------------------------------
// Targeting helpers
// -----------------------------------------------------------------------

// Returns the target closest along the eye ray within AIM_TOL.
// Considers T players and registered warcraft NPCs; with markableOnly only
// those showing an enemy logo (NPCs and Khorne holders) that aren't marked yet.
function FindTarget(eyePos, aimEnd, caster, markableOnly = false) {
    local seg       = aimEnd - eyePos;
    local segLenSqr = seg.LengthSqr();
    if (segLenSqr < 0.01) { return null; }

    // Offset trace start past near-ledge geometry so downward traces don't
    // clip the platform lip the player is standing on.
    local segLen  = seg.Length();
    local losStart = eyePos + seg * (40.0 / segLen);

    local bestT      = 99999.0;
    local bestTarget = null;

    for (local p = null; p = Entities.FindByClassname(p, "player"); ) {
        if (!p.IsAlive() || p.GetTeam() != WARCRAFT_TEAM.TERRORIST || p == caster) { continue; }
        if (markableOnly && (!::WARCRAFTCanBeMarked(p) || ::WARCRAFTIsMarked(p))) { continue; }
        local pc  = p.GetCenter();
        local toP = pc - eyePos;
        local t   = (toP.x*seg.x + toP.y*seg.y + toP.z*seg.z) / segLenSqr;
        if (t < 0.0) { t = 0.0; } else if (t > 1.0) { t = 1.0; }
        if ((pc - (eyePos + seg * t)).Length() > AIM_TOL) { continue; }
        if (t >= bestT) { continue; }
        local los = { start = eyePos, end = pc, mask = 16513, ignore = caster };
        TraceLineEx(los);
        if (los.hit && (los.endpos - pc).LengthSqr() > 2500.0) { continue; }
        bestT = t; bestTarget = p;
    }

    foreach (_idx, e in ::WARCRAFT_ACTIVE_NPCS) {
        if (!WARCRAFTIsValidEntity(e)) { continue; }
        try { if (e.GetScriptScope().IsNpcDead()) { continue; } } catch (err) { continue; }
        if (markableOnly && (!::WARCRAFTCanBeMarked(e) || ::WARCRAFTIsMarked(e))) { continue; }
        // Size-aware: the whole body counts, so big NPCs are as easy to hit.
        local t = ::WARCRAFTAimAtNpc(eyePos, seg, losStart, e, AIM_TOL, caster);
        if (t == null || t >= bestT) { continue; }
        bestT = t; bestTarget = e;
    }

    return bestTarget;
}

// Traces the owner's crosshair and returns { target, aimEnd }.
function FindAimTarget(range, markableOnly = false) {
    local eyePos = player.EyePosition();
    local forward = player.EyeAngles().Forward();
    if (forward.LengthSqr() > 0.01) { forward.Norm(); } else { forward = Vector(1,0,0); }
    local aimEnd = eyePos + forward * range;
    local aimTrace = { start = eyePos, end = aimEnd, mask = 16513, ignore = player };
    TraceLineEx(aimTrace);
    if (aimTrace.hit) { aimEnd = aimTrace.endpos; }
    return { target = FindTarget(eyePos, aimEnd, player, markableOnly), aimEnd = aimEnd };
}

// World position of the model's "laserstart" attachment, eye position as fallback.
function GetLaserOrigin() {
    if (!WARCRAFTIsValidEntity(model)) {
        WarnLaserFallback("model entity is invalid");
        return player.EyePosition();
    }
    try {
        local idx = model.LookupAttachment(ATTACHMENT_LASER);
        if (idx > 0)
            return model.GetAttachmentOrigin(idx);
        WarnLaserFallback("model '" + model.GetModelName() + "' has no attachment named '" + ATTACHMENT_LASER + "' (LookupAttachment returned " + idx + ")");
    } catch (e) {
        WarnLaserFallback("attachment lookup threw: " + e);
    }
    return player.EyePosition();
}

// Reports once per item why the beam falls back to the eye position.
function WarnLaserFallback(reason) {
    if (laserFallbackWarned)
        return;
    laserFallbackWarned = true;
    local msg = "[Terminator] Beam starts at eye position: " + reason;
    printl(msg);
    if (WARCRAFTIsValidEntity(player))
        ClientPrint(player, WARCRAFT_CONST.HUD_PRINTCONSOLE, msg + "\n");
}

// Applies mark + level scaling; player-safe path for T players, TakeDamage for NPCs.
function DealRangedDamage(target, baseDamage) {
    local dmg = (baseDamage.tofloat() * WARCRAFTGetMarkMultiplier(target)).tointeger();
    if (target.IsPlayer()) {
        WARCRAFTDealTeamSafeDamage(player, target, dmg, WARCRAFT_CONST.DMG_ENERGYBEAM);
    } else {
        local mult = ("WARCRAFTGetDamageMultiplier" in getroottable()) ? ::WARCRAFTGetDamageMultiplier(player) : 1.0;
        target.TakeDamage((dmg.tofloat() * mult).tointeger(), WARCRAFT_CONST.DMG_ENERGYBEAM, player);
    }
}

// -----------------------------------------------------------------------
// Beam visuals
// -----------------------------------------------------------------------

// Spawns an env_beam between two info_targets that restrikes every `life`
// seconds; all three entities are killed after `killAfter`.
function SpawnBeam(startPos, endPos, color, width, alpha, life, killAfter) {
    try {
        local uid   = UniqueString();
        local sName = "tls_" + uid;
        local eName = "tle_" + uid;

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
        beam.KeyValueFromString("texture",        WARCRAFT_CONST.MATERIAL_TERMINATOR_BEAM);
        beam.KeyValueFromString("rendercolor",    color);
        beam.KeyValueFromString("renderamt",      alpha.tostring());
        beam.KeyValueFromString("life",           life.tostring());
        beam.KeyValueFromString("BoltWidth",      width.tostring());
        beam.KeyValueFromString("NoiseAmplitude", "0");
        beam.KeyValueFromString("StrikeTime",     "0");
        beam.KeyValueFromInt("spawnflags", 1);
        beam.DispatchSpawn();
        beam.AcceptInput("TurnOn", "", null, null);

        // info_target survives round restarts in CS:S, so always clean up.
        EntFireByHandle(sEnt, "Kill", "", killAfter, null, null);
        EntFireByHandle(eEnt, "Kill", "", killAfter, null, null);
        EntFireByHandle(beam, "Kill", "", killAfter, null, null);
        return { s = sEnt, e = eEnt, beam = beam };
    } catch (e) {}
    return null;
}

// Queues a shot beam to be drawn after SHOT_BEAM_DELAY. The end point is re-read
// from the target at draw time; endPos is used if there is no live target.
function QueueShotBeam(target, endPos, color, width, life, killAfter) {
    pendingShotBeams.append({ target = target, endPos = endPos, color = color, width = width, life = life, killAfter = killAfter });
    EntFireByHandle(self, "CallScriptFunction", "DrawPendingShotBeam", SHOT_BEAM_DELAY, null, null);
}

function DrawPendingShotBeam() {
    if (pendingShotBeams.len() == 0)
        return;
    local b = pendingShotBeams.remove(0);
    if (!WARCRAFTIsAlivePlayer(player))
        return;
    local endPos = WARCRAFTIsLiveEnemy(b.target) ? b.target.GetCenter() : b.endPos;
    SpawnBeam(GetLaserOrigin(), endPos, b.color, b.width, 255, b.life, b.killAfter);
}

function KillBeam(b) {
    if (b == null)
        return;
    foreach (ent in [b.s, b.e, b.beam]) {
        if (WARCRAFTIsValidEntity(ent))
            EntFireByHandle(ent, "Kill", "", 0.0, null, null);
    }
}

// -----------------------------------------------------------------------
// Ability 1 — Lasercannon
// -----------------------------------------------------------------------

function CastLasercannon(now) {
    local aim = FindAimTarget(LASER_RANGE);
    local target = aim.target;

    readyAt[ABILITY_LASER] = now + LASER_COOLDOWN;
    PlayAttackAnimation();
    WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_TERMINATOR_LASER_FIRE, model, soundLevel);
    if (RandomInt(1, 100) <= LASER_VOICE_CHANCE)
        EntFireByHandle(self, "CallScriptFunction", "PlayVoiceLine", LASER_VOICE_DELAY, null, null);

    local endPos = target != null ? target.GetCenter() : aim.aimEnd;
    QueueShotBeam(target, endPos, "255 40 20", 6, 0.1, 0.15);

    if (target != null) {
        DealRangedDamage(target, LASER_DAMAGE);
        WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_TERMINATOR_LASER_IMPACT, target, soundLevel);
    }
}

function PlayVoiceLine() {
    if (WARCRAFTIsAlivePlayer(player))
        WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_TERMINATOR_VOICE, model, soundLevel);
}

// -----------------------------------------------------------------------
// Ability 2 — Aimed Shot
// -----------------------------------------------------------------------

function StartAimedShot(now) {
    local target = FindAimTarget(AIMED_RANGE).target;
    if (target == null) {
        PrintAbility(ABILITY_AIMED, "\x07FF6666No target in range.");
        return;
    }

    cast = {
        target  = target,
        lastPos = target.GetCenter(),
        endsAt  = now + AIMED_CAST_TIME,
        // Thin targeting beam; endpoints follow caster/target in TickAimedShot.
        beam    = SpawnBeam(GetLaserOrigin(), target.GetCenter(), "255 0 0", 1, 140, FOCUS_BEAM_LIFE, AIMED_CAST_TIME + 0.5)
    };

    // Root the caster for the whole channel (held in place every tick in TickAimedShot).
    RootCaster();
    FaceTarget(cast.lastPos);

    attackAnim = true;
    SetModelAnimation(WARCRAFT_CONST.ANIM_STAND, WARCRAFT_CONST.ANIM_STAND);
    WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_TERMINATOR_AIM_CHARGE, model, soundLevel);
    PrintAbility(ABILITY_AIMED, "\x07FFFFFFTarget acquired — focusing for " + AIMED_CAST_TIME.tointeger() + "s.");
}

// Turns the caster's view toward a world position.
function FaceTarget(pos) {
    local d = pos - player.EyePosition();
    local yaw = atan2(d.y, d.x) * 180.0 / PI;
    local pitch = -atan2(d.z, sqrt(d.x*d.x + d.y*d.y)) * 180.0 / PI;
    player.SnapEyeAngles(QAngle(pitch, yaw, 0));
}

// Roots the caster for the channel by cancelling their walking and jumping every
// tick (HoldCaster). The player keeps normal movement physics on purpose:
//   - movetype 0 (MOVETYPE_NONE) would also switch off gravity and collisions,
//     and moving platforms skip such entities, so a rising elevator would pass
//     straight through the caster;
//   - FL_FROZEN (WARCRAFTFreezePlayer) would also pin the view angles, so the
//     per-tick SnapEyeAngles couldn't keep the view on the target.
function RootCaster() {
    HoldCaster();
}

// Stops horizontal movement and any upward jump speed; gravity and platforms
// (elevators move the player by position, not velocity) still apply.
function HoldCaster() {
    if (!WARCRAFTIsAlivePlayer(player))
        return;
    local v = player.GetAbsVelocity();
    player.SetAbsVelocity(Vector(0, 0, WARCRAFTMinValue(v.z, 0.0)));
}

function UnrootCaster() {
    // Nothing to restore: the caster was only held by HoldCaster.
}

// The channel can't be cancelled: if the target dies, the shot still fires
// at its last known position (without damage).
function TickAimedShot(now) {
    if (WARCRAFTIsLiveEnemy(cast.target))
        cast.lastPos = cast.target.GetCenter();

    HoldCaster();
    FaceTarget(cast.lastPos);

    if (cast.beam != null) {
        if (WARCRAFTIsValidEntity(cast.beam.s)) cast.beam.s.SetAbsOrigin(GetLaserOrigin());
        if (WARCRAFTIsValidEntity(cast.beam.e)) cast.beam.e.SetAbsOrigin(cast.lastPos);
    }

    if (now >= cast.endsAt)
        FireAimedShot(now);
}

function FireAimedShot(now) {
    local target = cast.target;
    local endPos = cast.lastPos;
    CleanupCast();

    readyAt[ABILITY_AIMED] = now + AIMED_COOLDOWN;
    PlayAttackAnimation();
    WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_TERMINATOR_AIM_FIRE, model, soundLevel);
    QueueShotBeam(target, endPos, "255 140 60", 14, 0.35, 0.4);

    if (WARCRAFTIsLiveEnemy(target)) {
        DealRangedDamage(target, AIMED_DAMAGE);
        WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_TERMINATOR_LASER_IMPACT, target, soundLevel);
    }
}

// Only used when the caster dies or leaves CT; the player can't cancel the channel.
function CancelAimedShot() {
    CleanupCast();
    attackAnim = false;
    anim = null;
}

function CleanupCast() {
    if (cast == null)
        return;
    KillBeam(cast.beam);
    cast = null;
    UnrootCaster();
}

// -----------------------------------------------------------------------
// Ability 3 — Mark Target
// -----------------------------------------------------------------------

function CastMark(now) {
    // Only enemies with an enemy logo can be marked: NPCs and Khorne holders.
    local target = FindAimTarget(MARK_RANGE, true).target;
    if (target == null) {
        PrintAbility(ABILITY_MARK, "\x07FF6666No unmarked enemy in range (NPCs and Khorne only, one mark each).");
        return;
    }

    readyAt[ABILITY_MARK] = now + MARK_COOLDOWN;
    WARCRAFTApplyMark(target, MARK_DURATION, MARK_DAMAGE_MULT, WARCRAFT_CONST.MATERIAL_TERMINATOR_MARK);

    local bonus = ((MARK_DAMAGE_MULT - 1.0) * 100.0 + 0.5).tointeger();
    PrintAbility(ABILITY_MARK, "\x07FFFFFFTarget marked — +" + bonus + "% ranged damage for " + MARK_DURATION.tointeger() + "s.");
    if (target.IsPlayer()) {
        ClientPrint(target, WARCRAFT_CONST.HUD_PRINTTALK,
            "\x07FF4444[Terminator] \x07FFFFFFYou have been marked! You take increased ranged damage.");
    }
}

