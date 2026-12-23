// =============================================================================
// Prefs.nut - saved player settings ("cookies"). Included by MapManager.nut.
//
// A player's settings are written to a small file on the server, one per
// SteamID, and read back the next time they play the map - even after a map
// change or a server restart:
//     cstrike/scriptdata/dungeon_cartoon_prefs_STEAM_0_1_12345
// (the same StringToFile / FileToString that luffaren_mm3/scoreboard.nut uses
// for its highscore). Saved:
//   - their preferred HUMAN classes, in order          (!dc class)
//   - their preferred ZOMBIE classes, in order         (!dc class zombie ...)
//   - their camera shoulder, if they swapped to left   (double-tap Shift / !dc shoulder)
//   - first person, if they picked it                  (!dc camera)
//   - boss callouts / hit readouts off, if so          (!dc callouts, !dc numbers)
//   - the heal mage's Holy Bolt mode, if set to heal   (Shift + E / !dc mode)
//   - which one-time tips / the welcome they've seen, and tips off (!dc tips) (Guide.nut)
// It's saved whenever one of those changes, and read when they first get a
// class this connection. Settings already changed this connection are never
// overwritten by an older file. Bots are skipped.
//
// Players can wipe theirs with !dc resetsettings. Switch the whole thing off with
// PrefsCfg.enabled = false (or the admin command !dc saving off).
// =============================================================================

DungeonCartoon.PrefsCfg <- {
    enabled = true
    prefix  = "dungeon_cartoon_prefs_" // file name = this + their SteamID (letters/digits only)
}

DC_Keep("PrefsLoaded", {}) // entindex -> the SteamID whose file has been read into the settings tables

// (round 49 - asked on every heal / achievement step) a player's SteamID read once it's known (it doesn't change after)
DC_EveryRound(function() { DungeonCartoon.SteamSeen <- {} })
function DungeonCartoon::SteamIdOf(hPlayer)
{
    if (("SteamSeen" in DungeonCartoon) && (hPlayer in DungeonCartoon.SteamSeen))
        return DungeonCartoon.SteamSeen[hPlayer]
    local id = NetProps.GetPropString(hPlayer, "m_szNetworkIDString")
    id = (id == null) ? "" : id
    if (("SteamSeen" in DungeonCartoon) && id != "" && id.find("PENDING") == null && id.find("UNKNOWN") == null)
        DungeonCartoon.SteamSeen[hPlayer] <- id
    return id
}

// A real player's SteamID, or null (bots, not yet authenticated).
function DungeonCartoon::PrefsId(hPlayer)
{
    local sd = DungeonCartoon.SnapRec(hPlayer)   // (round 49: valid from this frame's snapshot)
    if (hPlayer == null || !((sd != null) ? sd.sOk : hPlayer.IsValid()) || DungeonCartoon.IsBot(hPlayer))
        return null
    local id = DungeonCartoon.SteamIdOf(hPlayer)
    if (id == "" || id == "BOT" || id.find("PENDING") != null || id.find("UNKNOWN") != null)
        return null
    return id
}

function DungeonCartoon::PrefsFile(id)
{
    local out = ""
    foreach (ch in id)
        out += ((ch >= 'a' && ch <= 'z') || (ch >= 'A' && ch <= 'Z') || (ch >= '0' && ch <= '9')) ? ch.tochar() : "_"
    return DungeonCartoon.PrefsCfg.prefix + out
}

function DungeonCartoon::TrimText(s)
{
    local a = 0
    local b = s.len()
    while (a < b && (s[a] == ' ' || s[a] == '\r' || s[a] == '\t'))
        a++
    while (b > a && (s[b - 1] == ' ' || s[b - 1] == '\r' || s[b - 1] == '\t'))
        b--
    return s.slice(a, b)
}

// Reads their saved settings (once per connection). Anything they've already
// set this connection wins over the file.
function DungeonCartoon::LoadPrefs(hPlayer)
{
    if (!DungeonCartoon.PrefsCfg.enabled)
        return

    local id = DungeonCartoon.PrefsId(hPlayer)
    if (id == null)
        return

    local idx = hPlayer.entindex()
    if ((idx in DungeonCartoon.PrefsLoaded) && DungeonCartoon.PrefsLoaded[idx] == id)
        return
    DungeonCartoon.PrefsLoaded[idx] <- id

    local text = null
    try { text = FileToString(DungeonCartoon.PrefsFile(id)) } catch (e) { text = null }
    if (text == null || text == "")
        return

    local got = false
    foreach (line in split(text, "\n"))
    {
        local eq = line.find("=")
        if (eq == null)
            continue

        local key = DungeonCartoon.TrimText(line.slice(0, eq))
        local val = DungeonCartoon.TrimText(line.slice(eq + 1))

        if (key == "human" || key == "zombie")
        {
            local team  = (key == "human") ? DC_HUMAN_TEAM : DC_ZOMBIE_TEAM
            local prefs = DungeonCartoon.PrefsFor(team)
            if (idx in prefs)
                continue // changed this connection - newer than the file

            local known = DungeonCartoon.RolesFor(team)
            local roles = []
            foreach (r in split(val, ","))
            {
                r = DungeonCartoon.TrimText(r)
                if (known.find(r) != null && roles.find(r) == null)
                    roles.append(r) // (a class that no longer exists is simply dropped)
            }
            if (roles.len() > 0)
            {
                prefs[idx] <- roles
                got = true
            }
        }
        else if (key == "shoulder" && !(idx in DungeonCartoon.ShoulderSign))
        {
            if (val == "left")
            {
                DungeonCartoon.ShoulderSign[idx] <- -1.0
                got = true
            }
        }
        else if (key == "camera" && val == "first" && !(idx in DungeonCartoon.CameraFirst))
        {
            DungeonCartoon.CameraFirst[idx] <- true
            if ((idx in DungeonCartoon.Players) && DungeonCartoon.Players[idx].camera != null)
                DungeonCartoon.CameraDisable(DungeonCartoon.Players[idx])
            got = true
        }
        else if (key == "seen")
        {
            local seen = DungeonCartoon.GuideSeenOf(hPlayer)
            foreach (id in split(val, ","))
            {
                id = DungeonCartoon.TrimText(id)
                if (id != "")
                    seen[id] <- true
            }
        }
        else if (key == "tips" && val == "off" && !(idx in DungeonCartoon.GuideOff))
            DungeonCartoon.GuideOff[idx] <- true
        else if (key == "callouts" && val == "off" && !(idx in DungeonCartoon.CalloutsOff))
            DungeonCartoon.CalloutsOff[idx] <- true
        else if (key == "numbers" && val == "off" && !(idx in DungeonCartoon.NumbersOff))
            DungeonCartoon.NumbersOff[idx] <- true
        else if (key == "hud" && (val == "compact" || val == "line") && ("HudCompact" in DungeonCartoon) && !(idx in DungeonCartoon.HudCompact))
            DungeonCartoon.HudCompact[idx] <- (val == "line") ? 1 : 2   // (round 47: !dc hud - Guide.nut)
        else if (key == "music" && val == "off" && !(idx in DungeonCartoon.MusicOff))
            DungeonCartoon.MusicOff[idx] <- true
        else if (key == "healmode" && !(idx in DungeonCartoon.HealModeOn))
        {
            if (val == "heal")
            {
                DungeonCartoon.HealModeOn[idx] <- true
                got = true
            }
        }
    }

    if (got)
        DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x0766FF66Welcome back - your saved settings are loaded. \x07AAAAAA(!dc class to see or change your class, !dc resetsettings to forget them)")
}

// Writes their current settings (after any change).
function DungeonCartoon::SavePrefs(hPlayer)
{
    if (!DungeonCartoon.PrefsCfg.enabled)
        return

    local id = DungeonCartoon.PrefsId(hPlayer)
    if (id == null)
        return

    // Read the old file in first (if not done yet), so saving one setting
    // doesn't wipe the others.
    DungeonCartoon.LoadPrefs(hPlayer)

    local idx  = hPlayer.entindex()
    local text = "version=1\n"
    if (idx in DungeonCartoon.ClassPrefs)
        text += "human=" + DungeonCartoon.JoinList(DungeonCartoon.ClassPrefs[idx]) + "\n"
    if (idx in DungeonCartoon.ZombieClassPrefs)
        text += "zombie=" + DungeonCartoon.JoinList(DungeonCartoon.ZombieClassPrefs[idx]) + "\n"
    if (DungeonCartoon.ShoulderSignOf(idx) < 0.0)
        text += "shoulder=left\n"
    if (DungeonCartoon.IsHealMode(hPlayer))
        text += "healmode=heal\n"
    if (idx in DungeonCartoon.CameraFirst)
        text += "camera=first\n"
    if (idx in DungeonCartoon.GuideSeen)
    {
        local ids = []
        foreach (id, v in DungeonCartoon.GuideSeen[idx])
            ids.append(id)
        ids.sort()
        if (ids.len() > 0)
            text += "seen=" + DungeonCartoon.JoinList(ids) + "\n"
    }
    if (idx in DungeonCartoon.GuideOff)
        text += "tips=off\n"
    if (idx in DungeonCartoon.MusicOff)
        text += "music=off\n"
    if (idx in DungeonCartoon.CalloutsOff)
        text += "callouts=off\n"
    if (idx in DungeonCartoon.NumbersOff)
        text += "numbers=off\n"
    if (("HudCompact" in DungeonCartoon) && (idx in DungeonCartoon.HudCompact))
        text += (DungeonCartoon.HudCompact[idx] == 1) ? "hud=line\n" : "hud=compact\n"

    try { StringToFile(DungeonCartoon.PrefsFile(id), text) }
    catch (e) { printl("[DC] couldn't save settings for " + id + ": " + e) }
}

function DungeonCartoon::JoinList(arr)
{
    local out = ""
    foreach (i, v in arr)
        out += (i ? "," : "") + v
    return out
}

// !dc resetsettings: forget everything saved (and set) for them.
function DungeonCartoon::ResetPrefs(hPlayer)
{
    local idx = hPlayer.entindex()
    local wasFirst = idx in DungeonCartoon.CameraFirst
    foreach (t in [DungeonCartoon.ClassPrefs, DungeonCartoon.ZombieClassPrefs, DungeonCartoon.ShoulderSign, DungeonCartoon.HealModeOn, DungeonCartoon.GuideSeen, DungeonCartoon.GuideOff, DungeonCartoon.MusicOff, DungeonCartoon.CameraFirst,
                   DungeonCartoon.CalloutsOff, DungeonCartoon.NumbersOff, DungeonCartoon.HudCompact])
    {
        if (idx in t)
            delete t[idx]
    }

    local id = DungeonCartoon.PrefsId(hPlayer)
    if (id != null && DungeonCartoon.PrefsCfg.enabled)
    {
        DungeonCartoon.PrefsLoaded[idx] <- id
        try { StringToFile(DungeonCartoon.PrefsFile(id), "version=1\n") } catch (e) {}
    }

    if (idx in DungeonCartoon.Players)
    {
        DungeonCartoon.Players[idx].camTick = 0 // camera back to the right shoulder
        if (wasFirst && hPlayer.IsAlive())
            DungeonCartoon.CameraEnable(hPlayer, DungeonCartoon.Players[idx]) // (and third person again)
    }
    DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x0766FF66Your saved settings are cleared - classes are random again.")
}

function DungeonCartoon::ForgetPrefsLoaded(idx)
{
    if (idx in DungeonCartoon.PrefsLoaded)
        delete DungeonCartoon.PrefsLoaded[idx]
}
