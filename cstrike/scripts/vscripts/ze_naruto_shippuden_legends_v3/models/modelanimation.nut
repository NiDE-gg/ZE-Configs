if (!("NarutoNideCommonLoaded" in getroottable())) IncludeScript("ze_naruto_shippuden_legends_v3/common.nut");

local player = null; // Player/client controlling the model.
local model = null; // Dynamic model entity that plays animations.
local anim = null; // Current animation name playing on the model.
local attackAnim = false; // True while attack animation temporarily locks movement animation updates.
local updateAnimInterval = NARUTO_CONST.TIME_100MS; // Think interval for movement/animation state updates.
local updatePlayerInterval = NARUTO_CONST.TIME_5S; // Think interval for keeping the owner hidden.
local damageAmount = 40; // Proximity damage applied to the holder.
local damageType = NARUTO_CONST.DMG_GENERIC; // Damage type used by proximity damage.
local shurikenItems = { // Item->sound map for shuriken attack sound routing.
    hinata = NARUTO_CONST.SOUND_ATTACK_HINATA,
    neji = NARUTO_CONST.SOUND_ATTACK_NEJI,
    shikamaru = NARUTO_CONST.SOUND_ATTACK_SHIKAMARU
};

local soundLevel = NarutoGetSoundLevel(); // Cached sound level used for model-driven audio cues.

// Applies an animation immediately and updates the default animation fallback.
function SetModelAnimation(nextAnim, defaultAnim)
{
    NarutoSetAnimation(model, nextAnim, defaultAnim);
    anim = nextAnim;
}

// Initializes model animation state and starts the recurring animation/player loops.
function Update()
{
    player = activator;
    model = self;
    anim = "init";

    if (player.IsValid() && player.IsAlive() && player.GetTeam() == NARUTO_TEAM.CT) {
        player.SetModel(NARUTO_CONST.MODEL_ITEM);
    }

    UpdateAnimation();
    UpdatePlayer();
}

// Tracks player movement state and chooses the matching model animation set.
function UpdateAnimation()
{
    if (!attackAnim) {
        if (!NarutoIsAlivePlayer(player) || !NarutoIsValidEntity(model))
            return;

        local flags = player.GetFlags();
        local onGround = flags & NARUTO_CONST.FL_ONGROUND;
        local onDuck = flags & NARUTO_CONST.FL_DUCKING;

        if (!onGround) {
            if (anim != NARUTO_CONST.ANIM_JUMP) {
                updateAnimInterval = NARUTO_CONST.TIME_10MS;
                ApplyBoost();
                SetModelAnimation(NARUTO_CONST.ANIM_JUMP, NARUTO_CONST.ANIM_FALL);
            }
        } else {
            updateAnimInterval = NARUTO_CONST.TIME_100MS;
            local velLenSqr = player.GetAbsVelocity().LengthSqr();
            if (velLenSqr > NARUTO_CONST.RUN_VEL_SQR) {
                if (anim != NARUTO_CONST.ANIM_RUN) {
                    SetModelAnimation(NARUTO_CONST.ANIM_RUN, NARUTO_CONST.ANIM_RUN);
                }
            } else if (velLenSqr > NARUTO_CONST.WALK_VEL_SQR) {
                if (anim != NARUTO_CONST.ANIM_WALK) {
                    SetModelAnimation(NARUTO_CONST.ANIM_WALK, NARUTO_CONST.ANIM_WALK);
                }
            } else if (onDuck) {
                if (anim != NARUTO_CONST.ANIM_CROUCH) {
                    SetModelAnimation(NARUTO_CONST.ANIM_CROUCH, NARUTO_CONST.ANIM_CROUCH);
                }
            } else {
                if (anim != NARUTO_CONST.ANIM_STAND) {
                    SetModelAnimation(NARUTO_CONST.ANIM_STAND, NARUTO_CONST.ANIM_STAND);
                }
            }
        }
    }

    EntFireByHandle(self, "CallScriptFunction", "NIDE_ModelAnimation_UpdateAnimation", updateAnimInterval, null, null);
}

// Temporarily blocks movement animation transitions during attack playback.
function StopAnimationTransition() {
    attackAnim = true;
}

// Re-enables movement animation transitions after attack playback ends.
function ResumeAnimationTransition() {
    attackAnim = false;
    anim = null;
}

// Applies a small vertical boost while airborne, stronger for CT holders.
function ApplyBoost()
{
    local currentVel = player.GetAbsVelocity();
    local newVel = null;
    if (player.GetTeam() == NARUTO_TEAM.CT)
        newVel = Vector(currentVel.x, currentVel.y, currentVel.z + 100.0);
    else
        newVel = Vector(currentVel.x, currentVel.y, currentVel.z + 50.0);

    player.SetAbsVelocity(newVel);
}

// Keeps the owning player hidden while their custom model is active.
function UpdatePlayer() {
    if (!NarutoIsAlivePlayer(player))
        return;

    player.KeyValueFromInt("rendermode", 10);
    player.KeyValueFromInt("renderfx", 6);
    EntFireByHandle(self, "CallScriptFunction", "NIDE_ModelAnimation_UpdatePlayer", updatePlayerInterval, null, null);
}

// Applies proximity damage to the holder while honoring ZE team-side damage rules.
function DamageCheckAndKill()
{
    local attacker = activator;
    local victim = player;
    if (!NarutoIsAlivePlayer(attacker) || !NarutoIsAlivePlayer(victim))
        return;

    EmitSoundEx({
        sound_name = NARUTO_CONST.SOUND_REND_TARGET,
        entity = victim,
        sound_level = soundLevel,
        volume = 1
    });

    ::HurtPlayer(victim, damageAmount, null, null, attacker, "Item_Proximity");
}

// NiDE: the two loops are scheduled with CallScriptFunction instead of RunScriptCode, so no code
// string is compiled every 0.01-0.1 s per held item and a slow call is named in SCRIPT PERF warnings.
// Neither loop nor anything it calls reads activator/caller.
function NIDE_ModelAnimation_UpdateAnimation() {
    UpdateAnimation();
}

function NIDE_ModelAnimation_UpdatePlayer() {
    UpdatePlayer();
}
