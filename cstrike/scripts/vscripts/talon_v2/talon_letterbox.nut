// The film pass and its letterbox bars, mj_cinematic (Mjolnir 5.479; the bars
// are mj_letterbox's, 5.477).
//
//   CinematicOn()             shows the film pass on every player and resets the
//                             bars to out: call it at round start, and when a
//                             player spawns (it stays on)
//   Letterbox( true, 1.5 )    bars in over 1.5 s
//   Letterbox( false, 1.0 )   bars out over 1 s
//
// The film pass is shown through the VScript overlay slot
// (player.SetScriptOverlayMaterial): a value on the player entity, so it is
// gone by itself when the map changes. (r_screenoverlay is not reset at a level
// change - SDK 2013 viewdebug.cpp:630-649 - so an always-on pass there would
// follow players onto the next map.)
//
// How the bars work: one write per change into worldspawn's networked world
// bounds, which the material's WorldDims proxy reads on every client (the
// technique of your lembas title overlays). The shader eases the bars itself
// from the clock, so it is smooth at any frame rate:
//   m_WorldMins = ( start time, duration, target )   m_WorldMaxs.x = amount now
// m_WorldMaxs y and z are kept: y is mj_titlecard's start time.
//
// Needs no func_precipitation in the map (rain and snow read the world bounds too).

const CINEMATIC_MATERIAL = "effects/shaders/mj_cinematic";
// The network field holds +-16384 at 1/32 steps: times go modulo 16384, as the shader reads them.
const LETTERBOX_WRAP = 16384.0;

::g_LetterboxFrom <- 0.0;
::g_LetterboxTo <- 0.0;
::g_LetterboxStart <- 0.0;
::g_LetterboxDuration <- 1.0;

// Where the bars are now, by the shader's own ease (smoothstep).
::LetterboxNow <- function()
{
    local t = (Time() % LETTERBOX_WRAP - ::g_LetterboxStart) / (::g_LetterboxDuration > 0.001 ? ::g_LetterboxDuration : 0.001);
    t = t < 0.0 ? 0.0 : (t > 1.0 ? 1.0 : t);
    local eased = t * t * (3.0 - 2.0 * t);
    return ::g_LetterboxFrom + (::g_LetterboxTo - ::g_LetterboxFrom) * eased;
}

// One write of the bars' state: the script's globals and the networked bounds agree.
::LetterboxWrite <- function(start, seconds, from, to)
{
    ::g_LetterboxFrom = from;
    ::g_LetterboxTo = to;
    ::g_LetterboxStart = start;
    ::g_LetterboxDuration = seconds;
    local world = Entities.FindByClassname(null, "worldspawn");
    NetProps.SetPropVector(world, "m_WorldMins", Vector(start, seconds, to));
    local maxs = NetProps.GetPropVector(world, "m_WorldMaxs");
    NetProps.SetPropVector(world, "m_WorldMaxs", Vector(from, maxs.y, maxs.z));
}

::CinematicOn <- function()
{
    // Bars out, and the script's state matching what the clients read: before
    // this, worldspawn holds the map's real bounds, which the shader would read
    // as a letterbox (and a reloaded script would forget where the bars were).
    ::LetterboxWrite(0.0, 1.0, 0.0, 0.0);
    local player = null;
    while ((player = Entities.FindByClassname(player, "player")) != null)
    {
        player.SetScriptOverlayMaterial(CINEMATIC_MATERIAL);
    }
}

::Letterbox <- function(barsIn, seconds)
{
    ::LetterboxWrite(Time() % LETTERBOX_WRAP, seconds, ::LetterboxNow(), barsIn ? 1.0 : 0.0);
}
