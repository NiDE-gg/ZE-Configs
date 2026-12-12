IncludeScript("ze_w40k_imperial_fortress_scripts/common.nut");

// -----------------------------------------------------------------------
// Confessor — combined model animation + ability script (support caster).
// Goes on the prop_dynamic that is parented to the owner's knife.
//   Knife pickup        -> this model: RunScriptCode "Update()"
// No button needed: the holder's +use is polled directly.
// E fires the selected ability, Shift+E switches to the next one.
// Every ability plays the "spell" animation.
//
// Abilities:
//   Holy Nova           — heals CTs around the caster and sets nearby
//                         T players on fire.
//   Chain Heal          — heals the ally in the crosshair (or the ally with
//                         the least health in range), then jumps to the most
//                         injured allies nearby with reduced healing per jump.
//   Prayer of Fortitude — raises HP and max HP for the rest of the round. The
//                         first cast always blesses the caster; after that the
//                         ally in the crosshair gets it; if that ally is already
//                         blessed (or nobody is in view), a random unblessed
//                         ally in range gets it instead. Flat +50 HP.
//   Holy Fire           — the only damaging spell: a large holy beam strikes
//                         the enemy in the crosshair from the sky above it.
// -----------------------------------------------------------------------

local HEAL_ARMOR_RATIO    = 0.5;    // heals also restore this much of the heal as kevlar...
local MAX_ARMOR           = 100;    // ...up to the normal CS:S maximum
local NOVA_HEAL           = 30;
local NOVA_RADIUS         = 500.0;
local NOVA_BURN_DAMAGE    = 10;
local NOVA_BURN_TICKS     = 3;
local NOVA_COOLDOWN       = 15.0;

local CHAIN_HEAL_AMOUNT   = 60;
local CHAIN_HEAL_RANGE    = 1000.0; // range for the first target
local CHAIN_JUMP_RADIUS   = 450.0;  // range of each jump from the previous target
local CHAIN_JUMPS         = 2;      // extra targets after the first (3 in total)
local CHAIN_JUMP_FALLOFF  = 0.7;    // each jump heals 30% less than the one before
local CHAIN_HEAL_COOLDOWN = 6.0;

local FORTITUDE_HP        = 50;     // flat bonus, does not scale with level
local FORTITUDE_RANGE     = 1000.0;
local FORTITUDE_COOLDOWN  = 5.0;
local BUFF_FX_ANIM        = "Idle";
local BUFF_FX_TIME        = 2.0;    // the anim is 2.5s (75 frames @ 30 FPS); removed before it loops
local BUFF_FX_COLOR       = "255 220 110"; // warm holy gold, matches the golden heal beam
local BUFF_FX_FOLLOW_INTERVAL = 0.015; // how often the effect is moved to the player (~every tick)

local HOLY_FIRE_DAMAGE    = 500;
local HOLY_FIRE_RANGE     = 2000.0;
local HOLY_FIRE_SKY       = 1500.0; // how far above the target the beam starts (clipped by ceilings)
local HOLY_FIRE_COOLDOWN  = 6.0;
local HOLY_FIRE_VOICE_CHANCE = 10; // % of casts that play confessor_power1

local AIM_TOL             = 90.0;
local SPELL_ANIM_TIME     = 1.0;
local ANIM_SPELL          = "spell";
local NOVA_PARTICLE_NAME  = "confessor_particle"; // optional map particle, started on Holy Nova
local NOVA_PARTICLE_MAX_DIST = 256.0;             // only a particle this close to the caster is used

local THINK_INTERVAL      = 0.03; // fast enough to catch quick E taps
local HUD_INTERVAL        = 0.1;  // how often the HUD text is rebuilt and compared
// Every resend makes the client redraw (a visible brightness pulse), so
// unchanged text is only resent shortly before it would expire.
local HUD_HOLD_TIME       = 10.0; // message lifetime on the client
local HUD_KEEPALIVE       = 9.0;  // resend unchanged text before it expires
local HUD_CHANNEL         = 3;    // quest_display uses channel 2
local HUD_X               = 0.01; // left edge, aligned with the radar
local HUD_Y               = 0.25; // just below the radar, clear of the chat

local ABILITY_NOVA       = 0;
local ABILITY_CHAIN_HEAL = 1;
local ABILITY_FORTITUDE  = 2;
local ABILITY_HOLY_FIRE  = 3;
local ABILITY_NAMES = ["Holy Nova", "Chain Heal", "Prayer of Fortitude", "Holy Fire"];
local ABILITY_DESCRIPTIONS = [
    "Heals allies within " + NOVA_RADIUS.tointeger() + " units for " + NOVA_HEAL
        + " and burns nearby enemies. Cooldown " + NOVA_COOLDOWN.tointeger() + "s.",
    "Heals the ally in your crosshair (or the most wounded ally nearby) for " + CHAIN_HEAL_AMOUNT
        + ", then jumps to " + CHAIN_JUMPS + " more wounded allies, healing "
        + ((1.0 - CHAIN_JUMP_FALLOFF) * 100.0 + 0.5).tointeger() + "% less per jump. Cooldown "
        + CHAIN_HEAL_COOLDOWN.tointeger() + "s.",
    "Blesses you first, then the ally in your crosshair (or a random unblessed ally nearby) with +"
        + FORTITUDE_HP + " HP and max HP for the round. Cooldown "
        + FORTITUDE_COOLDOWN.tointeger() + "s.",
    "Calls a holy beam from the sky onto the enemy in your crosshair for " + HOLY_FIRE_DAMAGE
        + " damage. Cooldown " + HOLY_FIRE_COOLDOWN.tointeger() + "s."
];

local player = null;            // Owner of the item.
local model = null;             // This prop_dynamic.
local anim = null;              // Current animation name playing on the model.
local attackAnim = false;       // True while a spell locks movement animation updates.
local attackUnlockAt = 0.0;     // Time the current spell animation releases the lock.
local updatePlayerInterval = WARCRAFT_CONST.TIME_5S;

local selected = ABILITY_NOVA;
local readyAt = [0.0, 0.0, 0.0, 0.0];
local hud = null;
local thinkToken = 0;
local nextHudTime = 0.0;
local lastHudText = null;       // Last text sent; resending identical text causes flicker.
local lastHudSendTime = 0.0;
local nextHideTime = 0.0;
local lastButtons = 0;          // Holder's buttons on the previous think, for press detection.

local soundLevel = WARCRAFT_CONST.SOUND_LEVEL_ITEM; // ability sounds

local buffEffects = [];          // { fx, target } for live buff models
local buffFollowRunning = false;

function Precache() {
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_CONFESSOR_HOLY_NOVA);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_CONFESSOR_HEAL);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_CONFESSOR_BURN);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_CONFESSOR_CHAIN_HEAL);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_CONFESSOR_FORTITUDE);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_CONFESSOR_HOLY_FIRE_CAST);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_CONFESSOR_HOLY_FIRE);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_CONFESSOR_HOLY_FIRE_HIT);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_CONFESSOR_SWITCH);
    WARCRAFTPrecacheSound(WARCRAFT_CONST.SOUND_CONFESSOR_PICKUP);
    PrecacheModel(WARCRAFT_CONST.MATERIAL_CONFESSOR_HEAL_BEAM);
    PrecacheModel(WARCRAFT_CONST.MATERIAL_CONFESSOR_HOLY_BEAM);
    PrecacheModel(WARCRAFT_CONST.MODEL_CONFESSOR_BUFF);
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
    selected = ABILITY_NOVA;

    if (WARCRAFTIsAlivePlayer(player) && player.GetTeam() == WARCRAFT_TEAM.CT) {
        player.SetModel(WARCRAFT_CONST.MODEL_ITEM);
        ::WARCRAFTSetArmorClass(player, "cloth", self); // item armor (WARCRAFT_ARMOR_TABLE)
        CreateHud();
        PrintAbilityOverview();
        WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_CONFESSOR_PICKUP, player, WARCRAFTGetSoundLevel());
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

    if (attackAnim && now >= attackUnlockAt) {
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

// Removes the HUD once the owner is gone.
function Shutdown() {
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

// Plays "spell" and locks movement animation updates for SPELL_ANIM_TIME.
function PlaySpellAnimation() {
    attackAnim = true;
    attackUnlockAt = Time() + SPELL_ANIM_TIME;
    SetModelAnimation(ANIM_SPELL, WARCRAFT_CONST.ANIM_STAND);
}

// -----------------------------------------------------------------------
// Input
// -----------------------------------------------------------------------

// Called from Think when the holder presses E. Shift+E cycles abilities, E casts the selected one.
function HandleUsePress(buttons, now) {
    if (buttons & WARCRAFT_CONST.BTN_SPEED) {
        selected = (selected + 1) % ABILITY_NAMES.len();
        WARCRAFTPlayClientSound(WARCRAFT_CONST.SOUND_CONFESSOR_SWITCH, player); // only the holder hears it
        PrintAbility(selected, "\x07FFFFFFSelected: \x07CCCCCC" + ABILITY_DESCRIPTIONS[selected]);
        nextHudTime = 0.0;
        return;
    }

    if (readyAt[selected] > now) {
        local secs = (readyAt[selected] - now + 0.99).tointeger();
        PrintAbility(selected, "\x07FF6666On cooldown — " + secs + "s remaining.");
        return;
    }

    if (selected == ABILITY_NOVA)
        CastHolyNova(now);
    else if (selected == ABILITY_CHAIN_HEAL)
        CastChainHeal(now);
    else if (selected == ABILITY_FORTITUDE)
        CastFortitude(now);
    else
        CastHolyFire(now);

    nextHudTime = 0.0;
}

// Chat messages (TextMsg) are capped at 255 bytes including color codes, so
// longer lines are split at a space and continued on the next line.
local CHAT_MAX_BYTES = 240;

function PrintChat(target, text) {
    while (text.len() > CHAT_MAX_BYTES) {
        local cut = CHAT_MAX_BYTES;
        while (cut > 0 && text[cut] != ' ')
            cut--;
        if (cut == 0)
            cut = CHAT_MAX_BYTES;
        ClientPrint(target, WARCRAFT_CONST.HUD_PRINTTALK, text.slice(0, cut));
        text = "\x07CCCCCC" + text.slice(text[cut] == ' ' ? cut + 1 : cut);
    }
    ClientPrint(target, WARCRAFT_CONST.HUD_PRINTTALK, text);
}

function PrintAbility(ability, text) {
    PrintChat(player, "\x07FFE680[" + ABILITY_NAMES[ability] + "] " + text);
}

// Lists every ability and the controls; shown when the item is picked up.
function PrintAbilityOverview() {
    PrintChat(player,
        "\x07FFE680[Confessor] \x07FFFFFFYou are a Confessor. \x07CCCCCC[E] use ability, [Shift+E] switch ability.");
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
    hud.KeyValueFromString("targetname", "confessor_hud_" + self.GetEntityIndex());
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

function DrawHud(now) {
    if (!WARCRAFTIsValidEntity(hud))
        CreateHud();
    if (!WARCRAFTIsValidEntity(hud))
        return;

    // The HUD font is proportional, so the status column goes first: every
    // line starts at the same x, which keeps the cooldowns aligned.
    local text = "-= CONFESSOR =-\n";
    for (local i = 0; i < ABILITY_NAMES.len(); i++) {
        local status = "[R]";
        if (readyAt[i] > now)
            status = "[" + (readyAt[i] - now + 0.99).tointeger() + "s]";
        text += status + "  " + (i == selected ? ">> " : "") + ABILITY_NAMES[i] + "\n";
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

// Returns the end point of the owner's crosshair trace (stops at world geometry).
function GetAimEnd(range) {
    local eyePos = player.EyePosition();
    local forward = player.EyeAngles().Forward();
    if (forward.LengthSqr() > 0.01) { forward.Norm(); } else { forward = Vector(1,0,0); }
    local aimEnd = eyePos + forward * range;
    local aimTrace = { start = eyePos, end = aimEnd, mask = 16513, ignore = player };
    TraceLineEx(aimTrace);
    return aimTrace.hit ? aimTrace.endpos : aimEnd;
}

// True if nothing solid blocks the line from `from` to the entity's center.
function HasLineOfSight(from, ent, ignore) {
    local pc = ent.GetCenter();
    local los = { start = from, end = pc, mask = 16513, ignore = ignore };
    TraceLineEx(los);
    return !los.hit || (los.endpos - pc).LengthSqr() <= 2500.0;
}

// Returns the enemy closest along the crosshair ray within AIM_TOL.
// Considers T players and registered warcraft NPCs.
function FindEnemyInView(range) {
    local eyePos    = player.EyePosition();
    local seg       = GetAimEnd(range) - eyePos;
    local segLenSqr = seg.LengthSqr();
    if (segLenSqr < 0.01) { return null; }

    // Offset trace start past near-ledge geometry so downward traces don't
    // clip the platform lip the player is standing on.
    local segLen  = seg.Length();
    local losStart = eyePos + seg * (40.0 / segLen);

    local bestT      = 99999.0;
    local bestTarget = null;

    for (local p = null; p = Entities.FindByClassname(p, "player"); ) {
        if (!p.IsAlive() || p.GetTeam() != WARCRAFT_TEAM.TERRORIST) { continue; }
        local pc  = p.GetCenter();
        local toP = pc - eyePos;
        local t   = (toP.x*seg.x + toP.y*seg.y + toP.z*seg.z) / segLenSqr;
        if (t < 0.0) { t = 0.0; } else if (t > 1.0) { t = 1.0; }
        if ((pc - (eyePos + seg * t)).Length() > AIM_TOL) { continue; }
        if (t >= bestT) { continue; }
        if (!HasLineOfSight(eyePos, p, player)) { continue; }
        bestT = t; bestTarget = p;
    }

    foreach (_idx, e in ::WARCRAFT_ACTIVE_NPCS) {
        if (!WARCRAFTIsValidEntity(e)) { continue; }
        try { if (e.GetScriptScope().IsNpcDead()) { continue; } } catch (err) { continue; }
        // Size-aware: the whole body counts, so big NPCs are as easy to hit.
        local t = ::WARCRAFTAimAtNpc(eyePos, seg, losStart, e, AIM_TOL, player);
        if (t == null || t >= bestT) { continue; }
        bestT = t; bestTarget = e;
    }

    return bestTarget;
}

// Returns the friendly CT (not the caster) closest along the crosshair ray
// within AIM_TOL, or null if nobody is in view.
function FindAllyInView(range) {
    local eyePos    = player.EyePosition();
    local seg       = GetAimEnd(range) - eyePos;
    local segLenSqr = seg.LengthSqr();
    if (segLenSqr < 0.01) { return null; }

    local bestT      = 99999.0;
    local bestTarget = null;

    for (local p = null; p = Entities.FindByClassname(p, "player"); ) {
        if (p == player || !p.IsAlive() || p.GetTeam() != WARCRAFT_TEAM.CT) { continue; }
        local pc  = p.GetCenter();
        local toP = pc - eyePos;
        local t   = (toP.x*seg.x + toP.y*seg.y + toP.z*seg.z) / segLenSqr;
        if (t < 0.0) { t = 0.0; } else if (t > 1.0) { t = 1.0; }
        if ((pc - (eyePos + seg * t)).Length() > AIM_TOL) { continue; }
        if (t >= bestT) { continue; }
        if (!HasLineOfSight(eyePos, p, player)) { continue; }
        bestT = t; bestTarget = p;
    }

    return bestTarget;
}

// Alive CTs within `range` of the caster that the caster can see (the caster included).
function GetAlliesInRange(range) {
    local allies = [];
    local eyePos = player.EyePosition();
    for (local p = null; p = Entities.FindByClassnameWithin(p, "player", player.GetCenter(), range); ) {
        if (!p.IsAlive() || p.GetTeam() != WARCRAFT_TEAM.CT) { continue; }
        if (p != player && !HasLineOfSight(eyePos, p, player)) { continue; }
        allies.append(p);
    }
    return allies;
}

function IsInjured(p) {
    return p.GetHealth() < p.GetMaxHealth();
}

function HealthRatio(p) {
    return p.GetHealth().tofloat() / WARCRAFTMaxValue(1, p.GetMaxHealth()).tofloat();
}

// Heals a player up to their max health and restores HEAL_ARMOR_RATIO of the
// heal as kevlar (up to MAX_ARMOR); returns the amount of health actually healed.
// The armor is based on the spell's heal, so a full-health ally still gets it.
function HealPlayer(p, amount) {
    local before = p.GetHealth();
    local after = WARCRAFTMinValue(before + amount, p.GetMaxHealth());
    if (after > before)
        p.SetHealth(after);

    local armor = NetProps.GetPropInt(p, "m_ArmorValue");
    local newArmor = WARCRAFTMinValue(MAX_ARMOR, armor + (amount * HEAL_ARMOR_RATIO + 0.5).tointeger());
    if (newArmor > armor)
        NetProps.SetPropInt(p, "m_ArmorValue", newArmor);
    WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_CONFESSOR_HEAL, p, soundLevel);
    return WARCRAFTMaxValue(0, after - before);
}

function GetPlayerName(p) {
    local name = null;
    try { name = NetProps.GetPropString(p, "m_szNetname"); } catch (e) {}
    return (name != null && name != "") ? name : "an ally";
}

function GetLevelMultiplier() {
    return ("WARCRAFTGetDamageMultiplier" in getroottable()) ? ::WARCRAFTGetDamageMultiplier(player) : 1.0;
}

// -----------------------------------------------------------------------
// Beam visuals
// -----------------------------------------------------------------------

// Spawns a short env_beam between two points; everything is killed after `life`.
function SpawnBeam(startPos, endPos, texture, color, width, noise, life) {
    try {
        local uid   = UniqueString();
        local sName = "cfs_" + uid;
        local eName = "cfe_" + uid;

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
        beam.KeyValueFromString("texture",        texture);
        beam.KeyValueFromString("rendercolor",    color);
        beam.KeyValueFromString("renderamt",      "255");
        beam.KeyValueFromString("life",           life.tostring());
        beam.KeyValueFromString("BoltWidth",      width.tostring());
        beam.KeyValueFromString("NoiseAmplitude", noise.tostring());
        beam.KeyValueFromString("StrikeTime",     "0");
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

// Straight, smooth beam (no noise), like WoW's Chain Heal.
function SpawnHealBeam(fromPos, toPos) {
    SpawnBeam(fromPos, toPos, WARCRAFT_CONST.MATERIAL_CONFESSOR_HEAL_BEAM, "255 230 120", 6, 0, 0.4);
}

// -----------------------------------------------------------------------
// Ability 1 — Holy Nova
// -----------------------------------------------------------------------

// With several Confessors (e.g. spawned from a point_template, which renames the
// particle to confessor_particle&0001 ...), use the matching particle closest to
// this caster instead of the first one found.
function TriggerNovaParticle() {
    local best = null;
    local bestDistSqr = NOVA_PARTICLE_MAX_DIST * NOVA_PARTICLE_MAX_DIST;
    for (local pe = null; pe = Entities.FindByName(pe, NOVA_PARTICLE_NAME + "*"); ) {
        local distSqr = (pe.GetOrigin() - player.GetOrigin()).LengthSqr();
        if (distSqr < bestDistSqr) { bestDistSqr = distSqr; best = pe; }
    }
    if (best == null) { return; }
    best.AcceptInput("Start", "", null, null);
    EntFireByHandle(best, "Stop", "", 1.0, null, null);
}

function CastHolyNova(now) {
    readyAt[ABILITY_NOVA] = now + NOVA_COOLDOWN;
    PlaySpellAnimation();
    WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_CONFESSOR_HOLY_NOVA, model, soundLevel);
    TriggerNovaParticle();

    local mult        = GetLevelMultiplier();
    local scaledHeal  = (NOVA_HEAL.tofloat() * mult).tointeger();
    local burnDmgStr  = (NOVA_BURN_DAMAGE.tofloat() * mult).tointeger().tostring();
    local burnCode    = "if (self.IsValid() && self.IsAlive()) { self.TakeDamage("
                        + burnDmgStr + ", " + WARCRAFT_CONST.DMG_BURN + ", self); }";
    local healCount   = 0;
    local burnCount   = 0;

    for (local p = null; p = Entities.FindByClassnameWithin(p, "player", player.GetOrigin(), NOVA_RADIUS); ) {
        if (!p.IsAlive()) { continue; }

        if (p.GetTeam() == WARCRAFT_TEAM.CT) {
            HealPlayer(p, scaledHeal);
            healCount++;
        } else if (p.GetTeam() == WARCRAFT_TEAM.TERRORIST) {
            p.AcceptInput("IgniteLifetime", NOVA_BURN_TICKS.tostring(), null, null);
            WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_CONFESSOR_BURN, p, soundLevel);
            ClientPrint(p, WARCRAFT_CONST.HUD_PRINTTALK,
                "\x07FFE680[Confessor] \x07FF9933You are burning from Holy Nova!");
            for (local t = 1; t <= NOVA_BURN_TICKS; t++)
                EntFireByHandle(p, "RunScriptCode", burnCode, t.tofloat(), null, null);
            burnCount++;
        }
    }

    local msg = "\x07AAFFAA";
    if (burnCount > 0)
        msg += "Healed " + healCount + (healCount == 1 ? " ally" : " allies") + ", burning " + burnCount + ".";
    else
        msg += "Healed " + healCount + (healCount == 1 ? " ally." : " allies.");
    PrintAbility(ABILITY_NOVA, msg);
}

// -----------------------------------------------------------------------
// Ability 2 — Chain Heal
// -----------------------------------------------------------------------

// First target: the ally in the crosshair; otherwise the ally (caster included)
// with the least health in range who is actually injured.
function FindChainHealPrimary() {
    local inView = FindAllyInView(CHAIN_HEAL_RANGE);
    if (inView != null)
        return inView;

    local best = null;
    foreach (p in GetAlliesInRange(CHAIN_HEAL_RANGE)) {
        if (!IsInjured(p)) { continue; }
        if (best == null || p.GetHealth() < best.GetHealth())
            best = p;
    }
    return best;
}

// Next jump: the most injured (lowest health %) ally near `from` that hasn't been healed yet.
function FindChainHealJump(from, healed) {
    local best = null;
    for (local p = null; p = Entities.FindByClassnameWithin(p, "player", from.GetCenter(), CHAIN_JUMP_RADIUS); ) {
        if (!p.IsAlive() || p.GetTeam() != WARCRAFT_TEAM.CT || !IsInjured(p)) { continue; }
        if (healed.find(p) != null) { continue; }
        if (!HasLineOfSight(from.GetCenter(), p, from)) { continue; }
        if (best == null || HealthRatio(p) < HealthRatio(best))
            best = p;
    }
    return best;
}

function CastChainHeal(now) {
    local primary = FindChainHealPrimary();
    if (primary == null) {
        PrintAbility(ABILITY_CHAIN_HEAL, "\x07FF6666No wounded ally in range.");
        return;
    }

    readyAt[ABILITY_CHAIN_HEAL] = now + CHAIN_HEAL_COOLDOWN;
    PlaySpellAnimation();
    WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_CONFESSOR_CHAIN_HEAL, model, soundLevel);

    local heal = CHAIN_HEAL_AMOUNT.tofloat() * GetLevelMultiplier();
    local healed = [primary];
    local total = HealPlayer(primary, heal.tointeger());
    if (primary != player)
        SpawnHealBeam(player.GetCenter() + Vector(0, 0, 16), primary.GetCenter());

    local prev = primary;
    for (local i = 0; i < CHAIN_JUMPS; i++) {
        local next = FindChainHealJump(prev, healed);
        if (next == null) { break; }
        heal *= CHAIN_JUMP_FALLOFF;
        total += HealPlayer(next, heal.tointeger());
        SpawnHealBeam(prev.GetCenter(), next.GetCenter());
        healed.append(next);
        prev = next;
    }

    PrintAbility(ABILITY_CHAIN_HEAL, "\x07AAFFAAHealed " + healed.len()
        + (healed.len() == 1 ? " ally" : " allies") + " for " + total + " HP.");
}

// -----------------------------------------------------------------------
// Ability 3 — Prayer of Fortitude
// -----------------------------------------------------------------------

// A random alive CT in range (caster included) that isn't blessed yet, or null.
function FindRandomUnblessedAlly() {
    local candidates = [];
    foreach (p in GetAlliesInRange(FORTITUDE_RANGE)) {
        if (!WARCRAFTHasFortitude(p))
            candidates.append(p);
    }
    return candidates.len() > 0 ? candidates[RandomInt(0, candidates.len() - 1)] : null;
}

function CastFortitude(now) {
    // The caster always blesses themselves first; after that the crosshair ally
    // or a random unblessed ally in range gets it.
    local inView = null;
    local target = player;
    if (WARCRAFTHasFortitude(player)) {
        inView = FindAllyInView(FORTITUDE_RANGE);
        target = inView;
    }
    if (target == null || WARCRAFTHasFortitude(target)) {
        target = FindRandomUnblessedAlly();
        if (target == null) {
            if (inView != null)
                PrintAbility(ABILITY_FORTITUDE, "\x07FF6666" + GetPlayerName(inView)
                    + " is already blessed and every ally in range is blessed too.");
            else
                PrintAbility(ABILITY_FORTITUDE, "\x07FF6666Every ally in range is already blessed.");
            return;
        }
    }

    readyAt[ABILITY_FORTITUDE] = now + FORTITUDE_COOLDOWN;
    PlaySpellAnimation();

    local amount = FORTITUDE_HP;
    target.SetMaxHealth(target.GetMaxHealth() + amount);
    target.SetHealth(target.GetHealth() + amount);
    ::WARCRAFT_FORTITUDE_BUFFS[target.GetEntityIndex()] <- {
        ent = target, amount = amount, caster = player, buffedMax = target.GetMaxHealth()
    };

    WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_CONFESSOR_FORTITUDE, target, soundLevel);
    SpawnBuffEffect(target);
    if (target != player)
        SpawnHealBeam(player.GetCenter() + Vector(0, 0, 16), target.GetCenter());

    local casterName = GetPlayerName(player);
    local targetName = GetPlayerName(target);
    if (target == player) {
        PrintAbility(ABILITY_FORTITUDE, "\x07AAFFAAYou blessed yourself with Prayer of Fortitude (+"
            + amount + " HP) for the rest of the round.");
    } else {
        PrintAbility(ABILITY_FORTITUDE, "\x07AAFFAAYou blessed " + targetName
            + " with Prayer of Fortitude (+" + amount + " HP) for the rest of the round.");
        PrintChat(target, "\x07FFE680[Prayer of Fortitude] \x07AAFFAA"
            + casterName + " blessed you with Prayer of Fortitude (+" + amount + " HP) for the rest of the round.");
    }
}

// Plays the buff model (models/dow/buff.mdl) on the blessed player and removes
// it before its 2.5s "Idle" loop restarts. It isn't parented (a parent would
// also rotate it with the player's view); TickBuffEffects moves it to the
// player's position instead and never touches its angles.
function SpawnBuffEffect(target) {
    local fx = Entities.CreateByClassname("prop_dynamic");
    fx.KeyValueFromString("model", WARCRAFT_CONST.MODEL_CONFESSOR_BUFF);
    fx.KeyValueFromString("DefaultAnim", BUFF_FX_ANIM);
    fx.KeyValueFromString("rendercolor", BUFF_FX_COLOR);
    fx.KeyValueFromInt("solid", 0);
    fx.KeyValueFromInt("disableshadows", 1);
    fx.KeyValueFromInt("disablereceiveshadows", 1);
    fx.DispatchSpawn();
    fx.SetAbsOrigin(target.GetOrigin());
    fx.AcceptInput("SetAnimation", BUFF_FX_ANIM, null, null);
    EntFireByHandle(fx, "Kill", "", BUFF_FX_TIME, null, null);

    buffEffects.append({ fx = fx, target = target });
    if (!buffFollowRunning) {
        buffFollowRunning = true;
        EntFireByHandle(self, "CallScriptFunction", "TickBuffEffects", BUFF_FX_FOLLOW_INTERVAL, null, null);
    }
}

// Runs on its own loop so the effects keep following even if the Confessor dies.
function TickBuffEffects() {
    local alive = [];
    foreach (b in buffEffects) {
        if (!WARCRAFTIsValidEntity(b.fx))
            continue; // removed by its Kill timer
        if (WARCRAFTIsValidEntity(b.target))
            b.fx.SetAbsOrigin(b.target.GetOrigin());
        alive.append(b);
    }
    buffEffects = alive;

    if (buffEffects.len() > 0)
        EntFireByHandle(self, "CallScriptFunction", "TickBuffEffects", BUFF_FX_FOLLOW_INTERVAL, null, null);
    else
        buffFollowRunning = false;
}

// -----------------------------------------------------------------------
// Ability 4 — Holy Fire
// -----------------------------------------------------------------------

function CastHolyFire(now) {
    local target = FindEnemyInView(HOLY_FIRE_RANGE);
    if (target == null) {
        PrintAbility(ABILITY_HOLY_FIRE, "\x07FF6666No enemy in view.");
        return;
    }

    readyAt[ABILITY_HOLY_FIRE] = now + HOLY_FIRE_COOLDOWN;
    PlaySpellAnimation();
    WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_CONFESSOR_HOLY_FIRE_CAST, model, soundLevel);
    if (RandomInt(1, 100) <= HOLY_FIRE_VOICE_CHANCE)
        WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_CONFESSOR_HOLY_FIRE, model, soundLevel);

    // Start the beam high above the target, or just under the ceiling if there is one.
    local center = target.GetCenter();
    local skyTrace = { start = center, end = center + Vector(0, 0, HOLY_FIRE_SKY), mask = 16513, ignore = target };
    TraceLineEx(skyTrace);
    local skyPos = skyTrace.hit ? skyTrace.endpos - Vector(0, 0, 4) : skyTrace.end;
    local groundPos = target.GetOrigin();

    // Wide golden glow with a bright white core.
    SpawnBeam(skyPos, groundPos, WARCRAFT_CONST.MATERIAL_CONFESSOR_HOLY_BEAM, "255 210 90", 48, 0, 0.5);
    SpawnBeam(skyPos, groundPos, WARCRAFT_CONST.MATERIAL_CONFESSOR_HOLY_BEAM, "255 255 230", 16, 0, 0.5);

    // Ranged spell: the Terminator's mark applies, then the level multiplier.
    local dmg = (HOLY_FIRE_DAMAGE.tofloat() * WARCRAFTGetMarkMultiplier(target)).tointeger();
    if (target.IsPlayer()) {
        WARCRAFTDealTeamSafeDamage(player, target, dmg, WARCRAFT_CONST.DMG_BURN);
    } else {
        target.TakeDamage((dmg.tofloat() * GetLevelMultiplier()).tointeger(), WARCRAFT_CONST.DMG_BURN, player);
    }
    WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_CONFESSOR_HOLY_FIRE_HIT, target, soundLevel);
}

