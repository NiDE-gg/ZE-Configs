if (!("NarutoNideCommonLoaded" in getroottable())) IncludeScript("ze_naruto_shippuden_legends_v3/common.nut");

const LEAP_FORCE_UP = 800; // Upward launch force for Tobi jump startup.
const LEAP_FORCE_FORWARD = 250; // Forward launch force for Tobi jump startup.
const DURATION = 3; // Max duration of the locked Katon channel.
const TOBI_NAME = "Tobi"; // Display name used in cooldown/chat messages.
const DAMAGE_AMOUNT = 10; // Damage per Katon hurt touch tick.
local DAMAGE_TYPE = NARUTO_CONST.DMG_BURN; // Damage type used by Katon hurt touches.

local player = null; // Player currently controlling Tobi.
local model = null; // Tobi model entity used for animation state changes.
local pSystem = null; // Fire particle entity used by Katon attack.
local hurt = null; // Hurt trigger entity paired with the Katon particle.
local lockedAngles = null; // Forward vector lock used during Katon channel.
local attackPosZ = null; // Locked Z value used to cancel Katon when elevation changes.
local lockEndTime = null; // Absolute time when Katon channel lock expires.
local jumpActive = false; // True while jump startup phase is active.
local katonActive = false; // True while Katon channel is active.
local soundLevel = NarutoGetSoundLevel(); // Cached sound level for local SFX playback.

// Resumes Tobi's model animation transition after the attack finishes.
function ResumeTobiAnimation()
{
    if (!NarutoIsValidEntity(model))
        return;

    EntFireByHandle(model, "RunScriptCode", "ResumeAnimationTransition()", 0, null, null);
}

// Resets Tobi's jump and Katon channel state, including active FX.
::NarutoResetTobiAttackState <- function()
{
    jumpActive = false;
    katonActive = false;
    lockedAngles = null;
    attackPosZ = null;
    lockEndTime = null;

    if (NarutoIsValidEntity(pSystem)) {
        EntFireByHandle(pSystem, "Stop", "", 0, null, null);
    }
    if (NarutoIsValidEntity(hurt)) {
        EntFireByHandle(hurt, "Disable", "", 0, null, null);
    }

    if (NarutoIsAlivePlayer(player)) {
        NarutoUnfreezePlayer(player);
        player.SetAbsVelocity(Vector(0, 0, 0));
    }

    if (NarutoIsValidEntity(model)) {
        EntFireByHandle(model, "RunScriptCode", "ResumeAnimationTransition()", 0, null, null);
    }
}

// Interrupts Tobi's active attack when the caster is displaced or captured.
::NarutoInterruptTobiAttack <- function(victim = null)
{
    if (!NarutoIsAlivePlayer(player) || victim != player)
        return false;

    if (!jumpActive && !katonActive)
        return false;

    NarutoResetTobiAttackState();
    ClientPrintSafe(player, "^FF0000[ Tobi ] ^FF6666Your attack was interrupted!");
    return true;
}

// Initializes cached owner, model, particle, and hurt entities used by Tobi's logic.
function Init()
{
    player = activator;
    model = Entities.FindByName(null, "tobi_model");
    pSystem = Entities.FindByName(null, "tobi_fireparticle");
    hurt = Entities.FindByName(null, "tobi_fireparticle_hurt");
}


// Starts Tobi's jump phase and schedules transition into Katon channeling.
function StartJumpAttack()
{
    if (player == null || !player.IsValid() || !player.IsAlive() || model == null || !model.IsValid())
        return;

    if (!NarutoCanPerformZombieItem(player, TOBI_NAME))
        return;

    if (!NarutoHasClearAirAbove(player, 300.0)) {
        ClientPrintSafe(player, "^FF0000[ " + TOBI_NAME + " ] ^FF6666You need 300 units of clear air above you to use this item.");
        return;
    }

    NarutoStartZombieItemCooldown(player);

    jumpActive = true;
    katonActive = false;
    lockedAngles = null;
    attackPosZ = null;
    lockEndTime = null;
    
    EntFireByHandle(model, "RunScriptCode", "StopAnimationTransition()", 0, null, null);
    
    // Calculate Leap Velocity
    local forward = player.GetForwardVector();
    local leapVel = Vector(forward.x * LEAP_FORCE_FORWARD, 
                           forward.y * LEAP_FORCE_FORWARD, 
                           LEAP_FORCE_UP);
    
    player.SetAbsVelocity(leapVel);

    EntFireByHandle(model, "SetAnimation", "attackStart", 0.1, null, null);
    EntFireByHandle(model, "SetDefaultAnimation", "attackLoop", 0.1, null, null);
    
    // Sound/Visual feedback for the leap
    EmitSoundEx({
        sound_name = NARUTO_CONST.SOUND_TOBI_KATON,
        sound_level = NARUTO_CONST.SOUND_LEVEL_GLOBAL
    });

    JumpAttack();
}

// Watches jump descent and starts Katon when the leap is complete.
function JumpAttack()
{
    if (!jumpActive || player == null || !player.IsValid() || !player.IsAlive())
        return;

    local vel = player.GetAbsVelocity();

    // When vertical velocity starts falling (gravity taking over)
    if (vel.z <= -50) 
    {
        jumpActive = false;
        player.SetAbsVelocity(Vector(0, 0, 0));
        StartKaton();
        return;
    }

    EntFireByHandle(self, "RunScriptCode", "JumpAttack()", 0.1, null, null);
}

// Starts Katon channel mode with camera lock and synchronized particle/hurt entities.
function StartKaton()
{
    if (!NarutoIsAlivePlayer(player) || !NarutoIsValidEntity(pSystem) || !NarutoIsValidEntity(hurt))
        return;

    katonActive = true;

    EmitSoundEx({
        sound_name = NARUTO_CONST.SOUND_KATON_FIREBALL,
        sound_level = NARUTO_CONST.SOUND_LEVEL_GLOBAL
    });

    lockedAngles = player.EyeAngles().Forward();
    attackPosZ = player.GetOrigin().z;
    lockEndTime = Time() + DURATION;

    pSystem.SetAbsOrigin(player.EyePosition());
    pSystem.SetAbsAngles(player.EyeAngles());

    NarutoFreezePlayer(player);
    EntFireByHandle(pSystem, "Start", "", 0, null, null);
    EntFireByHandle(hurt, "Enable", "", 0, null, null);
    ViewLockThink();
}

// Maintains camera lock until duration ends or the player position state changes.
function ViewLockThink()
{
    if (!katonActive) {
        return;
    }

    if (!NarutoIsAlivePlayer(player)) {
        NarutoResetTobiAttackState();
        return;
    }

    if (Time() > lockEndTime || attackPosZ != player.GetOrigin().z)
    {
        NarutoResetTobiAttackState();
        return;
    }

    player.SetForwardVector(lockedAngles);
    EntFireByHandle(self, "RunScriptCode", "ViewLockThink()", 0.1, null, null);
}

function StopKaton() {
    katonActive = false;
    EntFireByHandle(pSystem, "Stop", "", 0, null, null);
    EntFireByHandle(hurt, "Disable", "", 0, null, null);
}

// Applies Katon trigger damage and ignite to touched victims.
function KatonHurt()
{
    local victim = activator;
    if (!katonActive || !NarutoIsAlivePlayer(player) || !NarutoIsAlivePlayer(victim))
        return;
    
    ::HurtPlayer(victim, DAMAGE_AMOUNT, null, null, player, TOBI_NAME);
    EntFireByHandle(victim, "IgniteLifetime", "1", 0, victim, victim);
}