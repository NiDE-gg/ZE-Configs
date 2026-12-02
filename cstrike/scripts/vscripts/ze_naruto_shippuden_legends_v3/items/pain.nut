if (!("NarutoNideCommonLoaded" in getroottable())) IncludeScript("ze_naruto_shippuden_legends_v3/common.nut");

const LEAP_FORCE_UP = 600; // Upward velocity applied when Pain starts the leap.
const LEAP_FORCE_FORWARD = 400; // Forward velocity applied during leap startup.
const ATTACK_RADIUS = 550; // Radius used to find affected targets during Shinra Tensei.
const ATTACK_DAMAGE = 20; // Health damage dealt to each affected target.
const ATTACK_PUSH = 450; // Vertical push velocity applied to affected targets.
const DURATION = 1.6; // Duration in seconds of the Shinra Tensei channel.
const PAIN_NAME = "Pain"; // Display name used in cooldown/chat messages.

local player = null; // Player currently controlling Pain.
local model = null; // Pain model entity used for animation control.
local jumpActive = false; // True while leap phase is running.
local shinraActive = false; // True while Shinra Tensei channel is active.
local painAttackId = 0; // Monotonic token used to invalidate stale scheduled callbacks.
local soundLevel = NarutoGetSoundLevel(); // Cached sound level for local SFX playback.

// Resumes Pain's model animation transition when the attack ends.
function ResumePainAnimation()
{
    if (!NarutoIsValidEntity(model))
        return;

    EntFireByHandle(model, "RunScriptCode", "ResumeAnimationTransition()", 0, null, null);
}

// Ends Shinra Tensei for the current attack token and restores player control.
function EndShinraTensei(attackId)
{
    if (attackId != painAttackId || !shinraActive)
        return;

    shinraActive = false;

    if (NarutoIsAlivePlayer(player)) {
        NarutoUnfreezePlayer(player);
        player.SetAbsVelocity(Vector(0, 0, 0));
    }

    ResumePainAnimation();
}

// Resets Pain's attack state so interrupted or stale callbacks cannot continue.
::NarutoResetPainAttackState <- function()
{
    painAttackId++;
    jumpActive = false;
    shinraActive = false;

    if (NarutoIsAlivePlayer(player)) {
        NarutoUnfreezePlayer(player);
        player.SetAbsVelocity(Vector(0, 0, 0));
    }

    if (NarutoIsValidEntity(model)) {
        EntFireByHandle(model, "RunScriptCode", "ResumeAnimationTransition()", 0, null, null);
    }
}

// Interrupts Pain's active attack when the caster is displaced or captured.
::NarutoInterruptPainAttack <- function(victim = null)
{
    if (!NarutoIsAlivePlayer(player) || victim != player)
        return false;

    if (!jumpActive && !shinraActive)
        return false;

    NarutoResetPainAttackState();
    ClientPrintSafe(player, "^FF0000[ Pain ] ^FF6666Your attack was interrupted!");
    return true;
}

// Initializes cached owner and model references used by Pain's item logic.
function Init()
{
    player = activator;
    model = Entities.FindByName(null, "pain_model");
}


// Starts Pain's leap phase and transitions into the mid-air polling loop.
function StartJumpAttack()
{
    if (player == null || !player.IsValid() || !player.IsAlive() || model == null || !model.IsValid())
        return;

    if (!NarutoCanPerformZombieItem(player, PAIN_NAME))
        return;

    NarutoStartZombieItemCooldown(player);

    painAttackId++;
    jumpActive = true;
    shinraActive = false;
    
    EntFireByHandle(model, "RunScriptCode", "StopAnimationTransition()", 0, null, null);
    
    // Calculate Leap Velocity
    local forward = player.GetForwardVector();
    local leapVel = Vector(forward.x * LEAP_FORCE_FORWARD, 
                           forward.y * LEAP_FORCE_FORWARD, 
                           LEAP_FORCE_UP);
    
    player.SetAbsVelocity(leapVel);

    EntFireByHandle(model, "SetAnimation", "jump", 0.1, null, null);
    EntFireByHandle(model, "SetDefaultAnimation", "fall", 0.1, null, null);
    
    // Sound/Visual feedback for the leap
    EmitSoundEx({
        sound_name = NARUTO_CONST.SOUND_PAIN_JUMP,
        sound_level = NARUTO_CONST.SOUND_LEVEL_GLOBAL
    });

    JumpAttack();
}

// Waits for the leap apex and starts Shinra Tensei once descent begins.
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
        StartShinraTensei();
        return;
    }

    EntFireByHandle(self, "RunScriptCode", "JumpAttack()", 0.1, null, null);
}

// Runs Pain's radial attack: freeze caster, play FX/audio, and damage nearby CTs.
function StartShinraTensei()
{
    if (!NarutoIsAlivePlayer(player))
        return;

    local attackId = painAttackId;
    shinraActive = true;

    NarutoFreezePlayer(player);
    EntFireByHandle(model, "SetAnimation", "attack", 0, null, null);
    EntFireByHandle(self, "RunScriptCode", format("EndShinraTensei(%d)", attackId), DURATION, null, null);

    EmitSoundEx({
        sound_name = NARUTO_CONST.SOUND_PAIN_ATTACK,
        sound_level = NARUTO_CONST.SOUND_LEVEL_GLOBAL
    });

    local victim = null;
    while (victim = Entities.FindInSphere(victim, player.GetOrigin(), ATTACK_RADIUS))
    {
        if (NarutoIsCT(victim) && victim.IsAlive())
        {
            victim.SetAbsVelocity(Vector(0, 0, ATTACK_PUSH));
            // Intentional map-specific exception: keep attacker null to avoid kill-credit side effects.
            ::HurtPlayer(victim, ATTACK_DAMAGE, null, null, player, PAIN_NAME);
        }
    }
}
