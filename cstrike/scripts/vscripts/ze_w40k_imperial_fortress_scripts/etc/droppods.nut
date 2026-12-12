IncludeScript("ze_w40k_imperial_fortress_scripts/common.nut");

// -----------------------------------------------------------------------
// Drop pods — drops pods on random spots of a map section; each pod
// delivers one random class item (Grey Knight / Terminator / Confessor).
//
// Map setup:
//   info_target  "droppod_spot_<section>"  one per possible landing spot; every
//                spot of a section shares the same name (droppod_spot_1, ...).
//   point_template "greyknight_template", "terminator_template",
//                "confessor_template": the template's origin is the point that
//                lands on the spot (put it at the knife's base), and
//                "Preserve entity names" must be unchecked so every spawned
//                copy gets unique names and its outputs reach its own model.
//
// Call from the map with RunScriptCode on the main logic_script. Hammer outputs
// can't contain commas or quotes, so use the comma-free form with a numbered section:
//   WARCRAFTDropPodsAt(2)(3)       -> 3 pods on section 2
// From other scripts: WARCRAFTDropPods(2, 3).
// If a section has fewer spots than requested pods, every spot gets one.
//
// Each pod plays "drop" (fall + opening) and then returns to "idle"; after
// DROPPOD_LIFETIME seconds it is removed and the item it carried appears.
// -----------------------------------------------------------------------

local DROPPOD_SPOT_PREFIX    = "droppod_spot_";
local DROPPOD_ITEM_TEMPLATES = ["greyknight_template", "terminator_template", "confessor_template"];
local DROPPOD_LIFETIME       = 7.0;  // pod is removed after this
local DROPPOD_ITEM_DELAY     = 7.0;  // item spawns when the pod disappears, so nobody grabs it mid-drop
local DROPPOD_ANIM_DROP      = "drop";
local DROPPOD_ANIM_IDLE      = "idle";
local DROPPOD_GROUND_TRACE   = 256.0; // spots are snapped to the floor within this distance

// Returns the floor position under a spot (or the spot itself if no floor is found).
local DropPodGroundPos = function(pos) {
    local trace = {
        start = pos + Vector(0, 0, 16),
        end   = pos - Vector(0, 0, DROPPOD_GROUND_TRACE),
        mask  = 16513
    };
    TraceLineEx(trace);
    return trace.hit ? trace.endpos : pos;
};

// Spawns one pod plus the delayed item at a spot.
local SpawnDropPod = function(spot, templateName) {
    local pos = DropPodGroundPos(spot.GetOrigin());
    local angles = QAngle(0, RandomFloat(0.0, 360.0), 0);

    // Non-solid: the pod's collision would block the landing zone before it
    // visibly arrives, and it only exists for a few seconds anyway.
    local pod = Entities.CreateByClassname("prop_dynamic_override");
    if (WARCRAFTIsValidEntity(pod)) {
        pod.KeyValueFromString("model", WARCRAFT_CONST.MODEL_DROP_POD);
        pod.KeyValueFromString("DefaultAnim", DROPPOD_ANIM_IDLE);
        pod.KeyValueFromInt("solid", 0);
        pod.KeyValueFromInt("disableshadows", 1);
        pod.DispatchSpawn();
        pod.SetAbsOrigin(pos);
        pod.SetAbsAngles(angles);
        EntFireByHandle(pod, "SetAnimation", DROPPOD_ANIM_DROP, 0.0, null, null);
        EntFireByHandle(pod, "Kill", "", DROPPOD_LIFETIME, null, null);
        WARCRAFTPlayEntitySound(WARCRAFT_CONST.SOUND_DROP_POD_INCOMING, pod,
            WARCRAFTGetSoundLevel(WARCRAFT_CONST.SOUND_RADIUS_DEFAULT * 2.0));
    }

    // env_entity_maker spawns the template relative to the point_template's
    // origin, moved to the maker's position and angles.
    local maker = Entities.CreateByClassname("env_entity_maker");
    if (!WARCRAFTIsValidEntity(maker))
        return;
    maker.KeyValueFromString("EntityTemplate", templateName);
    maker.DispatchSpawn();
    maker.SetAbsOrigin(pos);
    maker.SetAbsAngles(angles);
    EntFireByHandle(maker, "ForceSpawn", "", DROPPOD_ITEM_DELAY, null, null);
    EntFireByHandle(maker, "Kill", "", DROPPOD_ITEM_DELAY + 0.1, null, null);
};

// Drops `count` pods on random spots of `section`. Each pod carries a random item.
::WARCRAFTDropPods <- function(section, count) {
    local spotName = DROPPOD_SPOT_PREFIX + section;
    local spots = [];
    for (local s = null; s = Entities.FindByName(s, spotName); )
        spots.append(s);

    if (spots.len() == 0) {
        printl("[DropPods] No info_target named '" + spotName + "' found.");
        return;
    }

    local templates = [];
    foreach (name in DROPPOD_ITEM_TEMPLATES) {
        if (WARCRAFTIsValidEntity(Entities.FindByName(null, name)))
            templates.append(name);
        else
            printl("[DropPods] point_template '" + name + "' not found, skipping it.");
    }
    if (templates.len() == 0)
        return;

    // Shuffle the spots (Fisher-Yates) and use as many as requested / available.
    for (local i = spots.len() - 1; i > 0; i--) {
        local j = RandomInt(0, i);
        local tmp = spots[i]; spots[i] = spots[j]; spots[j] = tmp;
    }
    local pods = WARCRAFTMinValue(count.tointeger(), spots.len());
    if (pods < count.tointeger())
        printl("[DropPods] Section '" + section + "' has only " + spots.len() + " spots, dropping " + pods + " pods.");

    for (local i = 0; i < pods; i++)
        SpawnDropPod(spots[i], templates[RandomInt(0, templates.len() - 1)]);
};

// Comma-free form for Hammer outputs: a comma ends the output parameter (outputs
// are stored as "target,input,parameter,delay,times"), so the map calls
//   WARCRAFTDropPodsAt(2)(3)   -> 3 pods on section 2
::WARCRAFTDropPodsAt <- function(section) {
    return function(count) {
        ::WARCRAFTDropPods(section, count);
    };
};
