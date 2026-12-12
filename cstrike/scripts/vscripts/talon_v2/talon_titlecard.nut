// Animated title card for mj_titlecard (Mjolnir 5.478; slot moved 5.479).
//
//   TitleCard()    plays the card on every player (9.5 s at the VMT's speed 1)
//
// How it works: one write of the start time into worldspawn's networked
// m_WorldMaxs.y, which the material's WorldDims proxy reads on every client
// (the letterbox owns m_WorldMins and m_WorldMaxs.x, this owns m_WorldMaxs.y,
// and each keeps the other's). The shader plays every beat from the clock.
//
// The card is shown through an env_screenoverlay (the engine's own map overlay,
// on everyone at once): it borrows the r_screenoverlay slot for its 9.5 s (the
// VScript slot holds the always-on film pass, mj_cinematic, which draws after
// it - viewrender.cpp:1215-1290 - so grain, vignette and bars sit over the card).
// Not point_clientcommand "r_screenoverlay": this build refuses that without
// sv_cheats ("Can't use cheat command r_screenoverlay in multiplayer", condump007,
// 2026-10-10). The overlay is stopped 0.1 s after the card and removed after.
//
// The colour grade (a color_correction named "grade", fadeInDuration and
// fadeOutDuration 0.5) is faded off while the card plays: the engine applies the
// grade after both overlays, so it would wash out the card (viewrender.cpp:2177-2194).
//
// Needs no func_precipitation in the map (rain and snow read the world bounds too).

const TITLECARD_MATERIAL = "effects/shaders/mj_titlecard";
// The card's length at $c0_z 1. Change both together.
const TITLECARD_SECONDS = 9.5;
// The network field holds +-16384 at 1/32 steps: times go modulo 16384, as the shader reads them.
const TITLECARD_WRAP = 16384.0;
// The color_correction to hold off during the card.
const TITLECARD_GRADE = "grade";

// Which play is current, so a clear scheduled by an earlier play does not cut a later one short.
::g_TitleCardRun <- 0;

::TitleCard <- function()
{
    local start = Time() % TITLECARD_WRAP;
    local world = Entities.FindByClassname(null, "worldspawn");
    local maxs = NetProps.GetPropVector(world, "m_WorldMaxs");
    NetProps.SetPropVector(world, "m_WorldMaxs", Vector(maxs.x, start, maxs.z));

    ::g_TitleCardRun++;
    EntFire(TITLECARD_GRADE, "Disable", "", 0.0, null);
    local ov = SpawnEntityFromTable("env_screenoverlay", { targetname = "talon_titlecard_overlay",
        OverlayName1 = TITLECARD_MATERIAL, OverlayTime1 = TITLECARD_SECONDS });
    if (ov != null)
    {
        EntFireByHandle(ov, "StartOverlays", "", 0.0, null, null);
        // Gone after the fade: stop the overlay so it stops copying the frame, then remove the entity.
        EntFireByHandle(ov, "StopOverlays", "", TITLECARD_SECONDS + 0.1, null, null);
        EntFireByHandle(ov, "Kill", "", TITLECARD_SECONDS + 1.0, null, null);
    }
    EntFireByHandle(world, "RunScriptCode",
                    "if (::g_TitleCardRun == " + ::g_TitleCardRun + ") EntFire(\"" + TITLECARD_GRADE + "\", \"Enable\")",
                    TITLECARD_SECONDS + 0.1, null, null);
}
