// ============================================================
// talon/core/chat.nut - chat commands for the server's staff (mapper 2026-10-14)
//
//   !talon refresh          re-read scriptdata/talon_tuning.txt now (Talon.ReloadTuning)
//   !talon status           the settings that aren't the map's own (now / the map's), and the feature flags that are off
//   !talon set NAME value   one setting for now (a playtest) - gone at the next refresh, round or map
//   !talon save NAME value  the same, written into scriptdata/talon_tuning.txt: it stays (mapper 2026-10-19)
//   !talon unsave NAME      its line commented out in the file: back to the map's own value
//   !talon file             what the file changes (its live lines)
//   !talon                  the list
//
// Who may: ADMINS below (the mapper) + every SteamID in scriptdata/talon_admins.txt - one per line, in the
// [U:1:12345678] form the `status` console command shows; // comments. The file is read at each command, so a server
// manager's edit counts at once. Anyone else gets a "not allowed" with their own SteamID (to send to a manager).
// SteamID: NetProps.GetPropString(player, "m_szNetworkIDString") - the ze_tob / LOTR pattern (confirmed live there).
// The chat comes through core/damage.nut's game event listener (player_say).
// ============================================================

::Talon.Chat <- {
    ADMINS = [
        "[U:1:44740988]",           // 4Echo, the mapper
        "[U:1:69566635]"            // Jenz (STEAM_0:1:34783317) - mapper 2026-10-14
    ]
    ADMINS_FILE = "talon_admins.txt"
}

::Talon.Chat.SteamId <- function(p)
{
    local id = NetProps.GetPropString(p, "m_szNetworkIDString")
    return (id == null) ? "" : id
}

// STEAM_X:Y:Z (the older form, e.g. from SourceMod) -> [U:1:2Z+Y]; anything else as it is
::Talon.Chat.Norm <- function(id)
{
    if (id.find("STEAM_") != 0) return id
    local w = split(id.slice(6), ":")
    if (w.len() != 3) return id
    try { return "[U:1:" + (w[2].tointeger() * 2 + w[1].tointeger()) + "]" } catch (e) { return id }
}

::Talon.Chat.Admins <- function()
{
    local list = clone Talon.Chat.ADMINS
    local txt = null
    try { txt = FileToString(Talon.Chat.ADMINS_FILE) } catch (e) {}
    if (txt == null) return list
    foreach (line in split(txt, "\n"))
    {
        local l = line
        local cm = l.find("//")
        if (cm != null) l = l.slice(0, cm)
        l = strip(l)
        if (l != "") list.append(Talon.Chat.Norm(l))
    }
    return list
}

::Talon.Chat.IsAdmin <- function(p)
{
    local id = Talon.Chat.Norm(Talon.Chat.SteamId(p))
    if (id == "") return false
    foreach (a in Talon.Chat.Admins()) if (a == id) return true
    return false
}

::Talon.Chat.Reply <- function(p, msg)
{
    ClientPrint(p, 3, "[Talon] " + msg)         // 3 = HUD_PRINTTALK: in their chat only
}

::Talon.Chat.OnSay <- function(params)
{
    if (!("text" in params) || !("userid" in params)) return
    local w = split(strip(params.text).tolower(), " ")
    if (w.len() == 0 || (w[0] != "!talon" && w[0] != "/talon")) return
    local p = GetPlayerFromUserID(params.userid)
    if (p == null || !p.IsValid()) return
    if (!Talon.Chat.IsAdmin(p))
    {
        local id = Talon.Chat.SteamId(p)
        Talon.Chat.Reply(p, "not allowed - your SteamID " + (id == "" ? "(unknown)" : id) + " is not in talon_admins.txt")
        return
    }
    local cmd = (w.len() > 1) ? w[1] : ""
    if (cmd == "refresh" || cmd == "reload")
    {
        local n = Talon.ReloadTuning()
        Talon.Util.Log(format("chat: %s refreshed the tuning - %d setting(s) from the file", Talon.Chat.SteamId(p), n))
        Talon.Chat.Reply(p, format("tuning refreshed: %d setting(s) from talon_tuning.txt, the rest the map's own (Drake's health etc. from their next start)", n))
    }
    else if (cmd == "status") Talon.Chat.Status(p)
    else if (cmd == "set")
    {
        // the original case of the name (the line was lowered for the command words)
        local raw = split(strip(params.text), " ")
        if (raw.len() != 4) { Talon.Chat.Reply(p, "!talon set NAME value - e.g. !talon set DRAKE_HP_PER_HUMAN 6000"); return }
        local k = raw[2].toupper(), v = raw[3].tolower()
        local was = (k in Talon.Tuning) ? Talon.Tuning[k] : null
        local err = Talon.SetTuning(k, v)
        if (err != null) { Talon.Chat.Reply(p, err); return }
        Talon.Util.Log(format("chat: %s set %s = %s (was %s)", Talon.Chat.SteamId(p), k, "" + Talon.Tuning[k], "" + was))
        Talon.Chat.Reply(p, format("%s = %s (was %s) - until the next refresh or map", k, "" + Talon.Tuning[k], "" + was))
    }
    else if (cmd == "save")
    {
        local raw = split(strip(params.text), " ")
        if (raw.len() != 4) { Talon.Chat.Reply(p, "!talon save NAME value - e.g. !talon save DRAKE_HP_PER_HUMAN 6000"); return }
        local k = raw[2].toupper(), v = raw[3].tolower()
        local was = (k in Talon.Tuning) ? Talon.Tuning[k] : null
        local err = Talon.SetTuning(k, v)                  // checked and applied first
        if (err != null) { Talon.Chat.Reply(p, err); return }
        local now = Talon.Tuning[k]
        local werr = Talon.Chat.EditFile(k, (typeof now == "bool") ? (now ? "true" : "false") : v)
        if (werr != null) { Talon.Chat.Reply(p, format("%s = %s applied now, but NOT saved: %s", k, "" + now, werr)); return }
        Talon.Util.Log(format("chat: %s saved %s = %s in talon_tuning.txt (was %s)", Talon.Chat.SteamId(p), k, "" + now, "" + was))
        Talon.Chat.Reply(p, format("%s = %s saved in talon_tuning.txt and applied (was %s)", k, "" + now, "" + was))
    }
    else if (cmd == "unsave")
    {
        local raw = split(strip(params.text), " ")
        if (raw.len() != 3) { Talon.Chat.Reply(p, "!talon unsave NAME - back to the map's own value"); return }
        local k = raw[2].toupper()
        if (!(k in Talon.Tuning)) { Talon.Chat.Reply(p, "unknown name " + k); return }
        local werr = Talon.Chat.EditFile(k, null)
        if (werr != null) { Talon.Chat.Reply(p, werr); return }
        if (k in Talon.TuningSet) { Talon.Tuning[k] = Talon.TuningSet[k]; delete Talon.TuningSet[k] }
        Talon.Util.Log(format("chat: %s unsaved %s (back to %s)", Talon.Chat.SteamId(p), k, "" + Talon.Tuning[k]))
        Talon.Chat.Reply(p, format("%s commented out in talon_tuning.txt - back to the map's own %s", k, "" + Talon.Tuning[k]))
    }
    else if (cmd == "file") Talon.Chat.FileList(p)
    else Talon.Chat.Reply(p, "!talon refresh | status | set NAME value (for now) | save NAME value (in the file) | unsave NAME | file")
}

// ---------- editing scriptdata/talon_tuning.txt from chat (mapper 2026-10-19) ----------
// The file is changed line by line: everything else in it (comments, blank lines, Windows line ends) stays as it was.
// FileToString reads at most 16 KB (FILE_TO_STRING_BUF_SIZE): a save that would make it larger is refused.
::Talon.Chat.TUNING_FILE <- "talon_tuning.txt"
::Talon.Chat.FILE_CAP <- 16000

// the file's lines, the line ends kept (split() would drop the empty ones)
::Talon.Chat.Lines <- function(txt)
{
    local out = [], i = 0
    while (i <= txt.len())
    {
        local j = txt.find("\n", i)
        if (j == null) { if (i < txt.len()) out.append(txt.slice(i)); break }
        out.append(txt.slice(i, j))
        i = j + 1
    }
    return out
}

// a setting line: [NAME, commented out, the rest after '='] - or null (a comment, a heading, blank)
::Talon.Chat.LineKey <- function(line)
{
    local l = strip(line), off = false
    if (l.find("//") == 0) { off = true; l = strip(l.slice(2)) }
    local eq = l.find("=")
    if (eq == null || eq == 0) return null
    local k = strip(l.slice(0, eq))
    foreach (ch in k) if (!((ch >= 'A' && ch <= 'Z') || (ch >= '0' && ch <= '9') || ch == '_')) return null
    return [k, off, l.slice(eq + 1)]
}

// value != null: NAME=value on its line (uncommented; the note after it kept), others of the same name commented out,
// or a new line at the end. value == null: every live NAME line commented out. Returns null, or what went wrong.
::Talon.Chat.EditFile <- function(k, value)
{
    if (!("StringToFile" in getroottable())) return "this server cannot write scriptdata"
    local txt = null
    try { txt = FileToString(Talon.Chat.TUNING_FILE) } catch (e) {}
    if (txt == null) txt = ""
    local lines = Talon.Chat.Lines(txt)
    local done = false, found = false
    foreach (i, line in lines)
    {
        local m = Talon.Chat.LineKey(line)
        if (m == null || m[0] != k) continue
        found = true
        local cr = (line.len() > 0 && line[line.len() - 1] == '\r') ? "\r" : ""
        if (value == null)
        {
            if (!m[1]) lines[i] = "//" + line
        }
        else if (!done && (!m[1] || !Talon.Chat.HasLive(lines, k)))
        {
            local cm = m[2].find("//")
            local s = k + "=" + value
            while (s.len() < 40) s += " "
            lines[i] = ((cm != null) ? s + m[2].slice(cm) : strip(s)) + cr
            done = true
        }
        else if (!m[1]) lines[i] = "//" + line      // a second live line of the same name
    }
    if (value == null && !found) return k + " is not in talon_tuning.txt"
    if (value != null && !done) lines.append(k + "=" + value)
    local out = ""
    foreach (i, l in lines) out += l + ((i < lines.len() - 1 || txt.len() == 0 || txt[txt.len() - 1] == '\n') ? "\n" : "")
    if (out.len() > Talon.Chat.FILE_CAP) return format("the file would be %d bytes - the game reads only 16 KB of it", out.len())
    try { StringToFile(Talon.Chat.TUNING_FILE, out) } catch (e) { return "could not write talon_tuning.txt" }
    return null
}

// is there a live (uncommented) line of this name? (a save edits that one, not a commented template line)
::Talon.Chat.HasLive <- function(lines, k)
{
    foreach (line in lines) { local m = Talon.Chat.LineKey(line); if (m != null && m[0] == k && !m[1]) return true }
    return false
}

// what the file changes: its live lines
::Talon.Chat.FileList <- function(p)
{
    local txt = null
    try { txt = FileToString(Talon.Chat.TUNING_FILE) } catch (e) {}
    if (txt == null) { Talon.Chat.Reply(p, "no talon_tuning.txt on this server"); return }
    local items = []
    foreach (line in Talon.Chat.Lines(txt))
    {
        local m = Talon.Chat.LineKey(line)
        if (m == null || m[1]) continue
        local v = m[2], cm = v.find("//")
        if (cm != null) v = v.slice(0, cm)
        items.append(m[0] + "=" + strip(v))
    }
    Talon.Chat.Reply(p, items.len() == 0 ? "talon_tuning.txt changes nothing (all lines commented out)" : format("talon_tuning.txt changes %d:", items.len()))
    local line = ""
    foreach (it in items)
    {
        if (line.len() + it.len() > 180) { Talon.Chat.Reply(p, line); line = "" }
        line += (line == "" ? "" : " | ") + it
    }
    if (line != "") Talon.Chat.Reply(p, line)
}

// what runs now and isn't the map's own: each changed setting (now / the map's), then the feature flags that are off
::Talon.Chat.Status <- function(p)
{
    local items = []
    foreach (k, v in Talon.TuningSet) if (Talon.Tuning[k] != v) items.append(k + " " + Talon.Tuning[k] + " (map " + v + ")")
    items.sort()
    local off = []
    foreach (k, v in Talon.Tuning) if (k.find("FEATURE_") == 0 && v == false) off.append(k.slice(8).tolower())
    off.sort()
    Talon.Chat.Reply(p, items.len() == 0 ? "all settings are the map's own" : (items.len() + " changed:"))
    local line = ""
    foreach (it in items)
    {
        if (line.len() + it.len() > 180) { Talon.Chat.Reply(p, line); line = "" }
        line += (line == "" ? "" : " | ") + it
    }
    if (line != "") Talon.Chat.Reply(p, line)
    local offs = ""
    foreach (o in off) offs += (offs == "" ? "" : ", ") + o
    Talon.Chat.Reply(p, "features off: " + (off.len() == 0 ? "none" : offs))
    if (Talon.Tuning.FEATURE_ADAPTIVE && ("adapt" in Talon))
        Talon.Chat.Reply(p, format("adaptive: level %d (x%.2f) after %d round(s)%s", Talon.adapt.level, Talon.Pacing.AdaptFactor(),
            Talon.adapt.rounds, Talon.adapt.last == "" ? "" : " - last: " + Talon.adapt.last))
}
