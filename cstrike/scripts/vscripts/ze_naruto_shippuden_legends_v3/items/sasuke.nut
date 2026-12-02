if (!("NarutoNideCommonLoaded" in getroottable())) IncludeScript("ze_naruto_shippuden_legends_v3/common.nut");

const LEAP_FORCE_UP = 1000; // Upward launch force for the opening leap.
const LEAP_FORCE_FORWARD = 650; // Forward launch force for the opening leap.
const SLAM_FORCE_DOWN = -2000; // Downward force used during the slam descent.
const SLAM_RADIUS = 350; // Radius for ground-impact victim checks.
const SLAM_DAMAGE = 30; // Max impact damage at the center of the slam.
const IMPACT_VIEWLOCK_DURATION = 1.5; // View lock / attack block time after ground impact.
const SASUKE_NAME = "Sasuke"; // Display name used in cooldown/chat messages.

// State enums used by the jump attack finite-state machine.
const STATE_NONE = 0;
const STATE_LEAPING = 1;
const STATE_SLAMMING = 2;

local player = null; // Player currently controlling Sasuke.
local model = null; // Sasuke model entity used for animation state changes.
local jumpAttackState = STATE_NONE; // Current state in the leap/slam finite-state machine.
local sasukeAttackId = 0; // Monotonic token used to invalidate stale scheduled callbacks.
local soundLevel = NarutoGetSoundLevel(); // Cached sound level for local SFX playback.
local impactLockActive = false; // True while post-impact view lock and attack block are active.
local impactLockEndTime = 0.0; // Absolute time when post-impact lock ends.
local impactLockedAngles = null; // Locked forward vector during post-impact lock.

// Resumes Sasuke's model animation transition after the attack finishes.
function ResumeSasukeAnimation()
{
    if (!NarutoIsValidEntity(model))
        return;

    EntFireByHandle(model, "RunScriptCode", "ResumeAnimationTransition()", 0, null, null);
}

// Finishes the current attack when the scheduled cleanup matches the active token.
function FinishSasukeAttack(attackId)
{
    if (attackId != sasukeAttackId || jumpAttackState != STATE_NONE)
        return;

    ResumeSasukeAnimation();
}

// Resets Sasuke's leap/slam attack state and restores animation playback.
::NarutoResetSasukeAttackState <- function()
{
    sasukeAttackId++;
    jumpAttackState = STATE_NONE;
    SasukeFinishImpactLock();

    if (NarutoIsAlivePlayer(player)) {
        player.SetAbsVelocity(Vector(0, 0, 0));
    }

    if (NarutoIsValidEntity(model)) {
        EntFireByHandle(model, "RunScriptCode", "ResumeAnimationTransition()", 0, null, null);
    }
}

// Interrupts Sasuke's active jump attack when the caster is displaced or captured.
::NarutoInterruptSasukeAttack <- function(victim = null)
{
    if (!NarutoIsAlivePlayer(player) || victim != player)
        return false;

    if (jumpAttackState == STATE_NONE)
        return false;

    NarutoResetSasukeAttackState();
    ClientPrintSafe(player, "^FF0000[ Sasuke ] ^FF6666Your attack was interrupted!");
    return true;
}

// Initializes cached owner and model references used by Sasuke's item logic.
function Init()
{
    player = activator;
    model = Entities.FindByName(null, "sasuke_model");
}


// Starts Sasuke's leap attack and enters jump-state processing.
function StartJumpAttack()
{
    if (player == null || !player.IsValid() || !player.IsAlive() || model == null || !model.IsValid())
        return;

    if (Time() < impactLockEndTime) {
        ClientPrintSafe(player, "^FF0000[ " + SASUKE_NAME + " ] ^FF6666You cannot attack yet.");
        return;
    }

    if (!NarutoCanPerformZombieItem(player, SASUKE_NAME))
        return;

    NarutoStartZombieItemCooldown(player);
    
    sasukeAttackId++;
    jumpAttackState = STATE_LEAPING;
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
        sound_name = NARUTO_CONST.SOUND_SASUKE_ATTACK,
        sound_level = NARUTO_CONST.SOUND_LEVEL_GLOBAL
    });

    JumpAttack();
}

// Advances leap/slam states until ground impact resolves.
function JumpAttack()
{
    if (jumpAttackState == STATE_NONE || player == null || !player.IsValid() || !player.IsAlive())
        return;

    local vel = player.GetAbsVelocity();
    if (jumpAttackState == STATE_LEAPING) {

        // When vertical velocity starts falling (gravity taking over)
        if (vel.z < -50) 
        {
            player.SetAbsVelocity(Vector(0, 0, SLAM_FORCE_DOWN));
            jumpAttackState = STATE_SLAMMING;
        }
    } else if (jumpAttackState == STATE_SLAMMING) {
        // Check if we hit the ground
        player.SetAbsVelocity(Vector(0, 0, vel.z));
        local ground = NetProps.GetPropEntity(player, "m_hGroundEntity");
        if (ground != null)
        {
            PerformGroundImpact();
            jumpAttackState = STATE_NONE;
            return;
        }
    }

    EntFireByHandle(self, "RunScriptCode", "JumpAttack()", 0.1, null, null);
}

// Applies slam impact damage/knockback and schedules end-animation cleanup.
function PerformGroundImpact()
{
    if (!NarutoIsAlivePlayer(player) || !NarutoIsValidEntity(model))
        return;

    local attackId = sasukeAttackId;

    player.SetAbsVelocity(Vector(0, 0, 0));
    EntFireByHandle(model, "SetAnimation", "attackEnd", 0, null, null);
    
    local pos = player.GetOrigin();
    
    EmitSoundEx({
        sound_name = NARUTO_CONST.SOUND_CHIDORI_NAGASHI,
        sound_level = NARUTO_CONST.SOUND_LEVEL_GLOBAL
    });
    ScreenShake(pos, 15.0, 5.0, 0.7, 500, 0, true);
    DispatchParticleEffect("chidori", pos, Vector(0, 0, 10));

    local victim = null;
    while (victim = Entities.FindInSphere(victim, pos, SLAM_RADIUS))
    {
        if (NarutoIsCT(victim) && victim.IsAlive())
        {
            ::HurtPlayer(victim, SLAM_DAMAGE, null, null, player, SASUKE_NAME);
            
            local pushDir = victim.GetOrigin() - pos;
            pushDir.Norm();
            victim.SetAbsVelocity(pushDir * 500 + Vector(0,0,300));
        }
    }
    impactLockActive = true;
    impactLockEndTime = Time() + IMPACT_VIEWLOCK_DURATION;
    impactLockedAngles = player.EyeAngles().Forward();
    NarutoFreezePlayer(player);
    SasukeViewLockThink();

    EntFireByHandle(self, "RunScriptCode", format("FinishSasukeAttack(%d)", attackId), 1, null, null);
}

function SasukeFinishImpactLock()
{
    impactLockActive = false;
    impactLockEndTime = 0.0;
    impactLockedAngles = null;

    if (NarutoIsAlivePlayer(player)) {
        NarutoUnfreezePlayer(player);
        player.SetAbsVelocity(Vector(0, 0, 0));
    }
}

function SasukeViewLockThink()
{
    if (!impactLockActive || player == null || !player.IsValid() || !player.IsAlive()) {
        SasukeFinishImpactLock();
        return;
    }

    if (Time() > impactLockEndTime) {
        SasukeFinishImpactLock();
        return;
    }

    player.SetForwardVector(impactLockedAngles);
    EntFireByHandle(self, "RunScriptCode", "SasukeViewLockThink()", 0.1, null, null);
}