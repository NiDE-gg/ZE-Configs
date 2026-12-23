// =============================================================================
// Classes.nut - preferred classes, for humans AND zombies. Included by
// MapManager.nut.
//
// Every player keeps two preferences (until they disconnect): one for when
// they're a human, one for when they're a zombie.
//   !dc class knight            your preferred class for the team you're on now
//   !dc class knight barbarian  several, in order (Knight if there's room, else Barbarian)
//   !dc class                   the list for your team, numbered, with how full each is
//   !dc class random            clears it (random again)
//   !dc class zombie necro      set the OTHER team's preference (or !dc class human knight)
// Names: the class name (two-word names with or without the space, quotes
// ignored), any word of it that only one class has ("warrior", "necro" for
// the skeleton classes), an alias (ClassCfg.aliases / zombieAliases), its
// number in the list, or just the START of any of those (kn = Knight, war =
// Skeleton Warrior) - as long as only one class fits; otherwise they're asked
// to type a bit more.
//
// When they get a class:
//   - with a preference: their first preferred class that has room (class
//     limits - maxCount - always apply). If it isn't their first choice they
//     get one plain sentence saying why ("Mage is full, so you're a Knight
//     (your 2nd choice).");
//   - without one: a random class straight away (never without a model), plus
//     the list and a prompt to pick.
// Changing class:
//   - HUMANS: the first ClassCfg.pickTime seconds of the ROUND (nobody's
//     fighting yet), then classes lock for the round;
//   - ZOMBIES: the first pickTime seconds after THEY become a zombie
//     (infected or respawned - zombies turn at different times), then it locks
//     for that life;
//   - health stays the same percentage when they switch;
//   - once locked, !dc class only changes what they get next time. Anyone who
//     didn't pick is told their class is set.
//
// Switch it off (pure random, as before) with ClassCfg.enabled = false, or
//     ent_fire mapmanager callscriptfunction DC_ClassPickOff   (DC_ClassPickOn)
// =============================================================================

DungeonCartoon.ClassCfg <- {
    enabled  = true
    pickTime = 10.0 // seconds a player can still switch: humans from round start, zombies from turning
    aliases  = {    // other things people might type -> the class (humans)
        hoodedrogue = "human_rogue_hooded", hooded = "human_rogue_hooded"
        crossbow = "human_rogue", crossbowman = "human_rogue"
        healer = "human_heal_mage", heal = "human_heal_mage", priest = "human_heal_mage", healmage = "human_heal_mage"
        lightbinder = "human_heal_mage", binder = "human_heal_mage", light = "human_heal_mage"
        swordsman = "human_soldier", footman = "human_soldier"
        avian = "human_avian", bird = "human_avian", birb = "human_avian", feather = "human_avian"
        cleric = "human_cleric", nun = "human_cleric", buffer = "human_cleric", support = "human_cleric"
        plant = "human_plant_warrior", plantwarrior = "human_plant_warrior", warrior = "human_plant_warrior", spear = "human_plant_warrior", sprout = "human_plant_warrior", leaf = "human_plant_warrior"
        hoarder = "human_hoarder", pack = "human_hoarder", packrat = "human_hoarder", merchant = "human_hoarder", backpack = "human_hoarder"
        wizard = "human_mage", mage = "human_mage", archer = "human_ranger", bow = "human_ranger" // (mage: the Heal Mage shares the word)
    }
    zombieAliases = { // ...(zombies)
        necro = "zombie_necromancer", summoner = "zombie_necromancer"
        wizard = "zombie_mage", caster = "zombie_mage", mage = "zombie_mage" // (mage: the Heal Mage shares the word)
        assassin = "zombie_rogue", brute = "zombie_warrior"
        healer = "zombie_heal_mage", heal = "zombie_heal_mage", medic = "zombie_heal_mage", mender = "zombie_heal_mage", priest = "zombie_heal_mage"
        mummy = "zombie_mummy", bandage = "zombie_mummy", bandages = "zombie_mummy", pharaoh = "zombie_mummy", ankh = "zombie_mummy"
    }
}

DC_Keep("ClassPrefs", {})        // entindex -> [role, ...] - their HUMAN preference, in order - kept until they disconnect
DC_Keep("ZombieClassPrefs", {})  // entindex -> [role, ...] - their ZOMBIE preference
DC_EveryRound(function() { DungeonCartoon.RoundStartTime     <- -1000.0 }) // set at round_start (this file runs again every round)
DC_EveryRound(function() { DungeonCartoon.ClassLockAnnounced <- true }) // (every round)

::DC_ClassPickOn  <- function() { DungeonCartoon.ClassCfg.enabled = true;  ClientPrint(null, DC_PRINT_CHAT, "\x0766FF66Class choice: ON (!dc class).") }
::DC_ClassPickOff <- function() { DungeonCartoon.ClassCfg.enabled = false; ClientPrint(null, DC_PRINT_CHAT, "\x0766FF66Class choice: OFF - classes are random.") }

// ------------------------------------------------------------ teams

function DungeonCartoon::ClassTeamOf(hPlayer)
{
    return (hPlayer.GetTeam() == DC_ZOMBIE_TEAM) ? DC_ZOMBIE_TEAM : DC_HUMAN_TEAM
}

function DungeonCartoon::RolesFor(team)
{
    return (team == DC_ZOMBIE_TEAM) ? DungeonCartoon.ZombieRoles : DungeonCartoon.HumanRoles
}

function DungeonCartoon::PrefsFor(team)
{
    return (team == DC_ZOMBIE_TEAM) ? DungeonCartoon.ZombieClassPrefs : DungeonCartoon.ClassPrefs
}

function DungeonCartoon::TeamWord(team)
{
    return (team == DC_ZOMBIE_TEAM) ? "zombie" : "human"
}

function DungeonCartoon::RoleTeam(role)
{
    // (round 41: a zombie class not in the menu - Final Fantasy mode's Sephiroth - is still a zombie's: by its name)
    return (DungeonCartoon.ZombieRoles.find(role) != null || role.find("zombie_") == 0) ? DC_ZOMBIE_TEAM : DC_HUMAN_TEAM
}

// ------------------------------------------------------------ the pick window

// Humans: the round's window (no argument = that). Zombies: their own, from
// when they became a zombie.
function DungeonCartoon::ClassWindowOpen(hPlayer = null)
{
    if (!DungeonCartoon.ClassCfg.enabled)
        return false
    if (DungeonCartoon.ClassFreeForAll() || (("MarathonBreakOn" in DungeonCartoon) && DungeonCartoon.MarathonBreakOn()))
        return true // (the warmup / DEV Mode: change as often as you like - and a marathon's break between stages)

    if (hPlayer != null && DungeonCartoon.ClassTeamOf(hPlayer) == DC_ZOMBIE_TEAM)
    {
        local d = DungeonCartoon.RecordOf(hPlayer)
        if (d == null)
            return false
        // (2026-10-30 - the user: "Allow zombies to instantly swap their class if their in spawn if they spawn as minion then they
        // can swap to another class instantly without dying") in the Tavern / the Hall of Heroes (the class table's): no clock
        return Time() < d.classPickUntil || (!d.dying && hPlayer.IsAlive() && DungeonCartoon.InTavernFast(hPlayer))
    }

    if (DungeonCartoon.ClassLobby())
        return true // (an adventure's lobby: nobody's fighting until the humans set out)
    return Time() - DungeonCartoon.RoundStartTime < DungeonCartoon.ClassCfg.pickTime
}

// An adventure stage's lobby (Journey.nut): the humans can pick until they set out.
function DungeonCartoon::ClassLobby()
{
    return ("Journey" in DungeonCartoon) && DungeonCartoon.Journey != null && DungeonCartoon.Journey.phase == "lobby"
}

function DungeonCartoon::ClassWindowLeft(hPlayer = null)
{
    local left = 0.0
    if (hPlayer != null && DungeonCartoon.ClassTeamOf(hPlayer) == DC_ZOMBIE_TEAM)
    {
        local d = DungeonCartoon.RecordOf(hPlayer)
        left = (d != null) ? d.classPickUntil - Time() : 0.0
    }
    else if (DungeonCartoon.ClassLobby())
    {
        left = DungeonCartoon.Journey.t0 + DungeonCartoon.LobbyTime() - Time()
    }
    else
    {
        left = DungeonCartoon.ClassCfg.pickTime - (Time() - DungeonCartoon.RoundStartTime)
    }
    return (left > 0.0) ? left : 0.0
}

// A new round started (round_start).
function DungeonCartoon::StartClassPick()
{
    DungeonCartoon.RoundStartTime     = Time()
    DungeonCartoon.ClassLockAnnounced = !DungeonCartoon.ClassCfg.enabled
}

// The warmup and DEV Mode (round 14 - the user): every class open to everyone, as often as they like - time to try
// things out. (The stage's id - Stages.nut; not there yet while the files load.)
function DungeonCartoon::ClassFreeForAll()
{
    if (!("StageId" in DungeonCartoon))
        return false
    local id = DungeonCartoon.StageId()
    if (id == "dev")
        return true
    // (the warmup: while its countdown runs - Journey.nut WarmupThink)
    return id == "warmup" && ("Journey" in DungeonCartoon) && DungeonCartoon.Journey != null && DungeonCartoon.Journey.warmAt >= 0.0
}

// ------------------------------------------------------------ names

function DungeonCartoon::ClassName(role)
{
    local cfg = DungeonCartoon.Models[role]
    return ("displayName" in cfg) ? cfg.displayName : role
}

// Role tags (round 17 - the user: so new players can pick quickly) - on every card of the menu (class_menu_render.py
// reads them from dump_classes.nut), in its live line and in the !dc class list. A class without one shows none.
DungeonCartoon.ClassRoleTags <- {
    human_knight = "Tank", human_plant_warrior = "Tank"
    human_barbarian = "DPS", human_rogue_hooded = "DPS", human_avian = "DPS"   // (the user: the damage dealers get their own)
    human_heal_mage = "Healer", human_cleric = "Healer"
    human_mage = "Ranged", human_rogue = "Ranged", human_ranger = "Ranged"
    human_hoarder = "Support", human_soldier = "Support"   // (the user: light armour isn't a tank - its Bola snares)
}
DungeonCartoon.ClassRoleColors <- { Tank = "70A8FF", DPS = "FF6060", Healer = "66FF66", Ranged = "FFB84D", Support = "C890FF", Seasonal = "FF7070",
                                    Brute = "FF8A50", Caster = "B48CFF", Stalker = "7CE07C" }
// (b1 - the user: "first choose a category, then see the characters in there") the zombies' roles - the class menu's
// zombie pages. A zombie's tag is only the menu's (zombies take no knife-hit budget - combat.nut KnifeHitsOf is humans').
foreach (k, v in { zombie_warrior = "Brute", zombie_mummy = "Brute", zombie_hollow = "Brute", zombie_drowned = "Brute", zombie_minion = "Brute",
                   zombie_mage = "Caster", zombie_necromancer = "Caster", zombie_heal_mage = "Caster", zombie_icewraith = "Caster",
                   zombie_rogue = "Stalker", zombie_werewolf = "Stalker", zombie_wraith = "Stalker", zombie_spider = "Stalker",
                   zombie_mimic = "Stalker", zombie_ember = "Stalker", zombie_snowbeast = "Brute",
                   zombie_orc_raider = "Stalker" })
    DungeonCartoon.ClassRoleTags[k] <- v
// The menu's role pages, in order (class_menu_render.py draws them in this order - dump_classes.nut passes it on). A class
// with no tag (or one not listed) goes on its team's last page.
DungeonCartoon.ClassGroupCfg <- {
    // (2026-12-21 - the user: the seasonal characters their own table - "in case we decide to add Halloween and other
    // seasonal content") the last page: the classes in ClassSeasonal, whatever their role tag (that still sets their hits)
    human  = ["Tank", "DPS", "Healer", "Ranged", "Support", "Seasonal"]
    zombie = ["Brute", "Caster", "Stalker", "Seasonal"]   // (2026-12-22 - the user: the zombies a Seasonal tab too - the Snowbeast)
    // one line on each role's own page (the role screen) - rendered into its picture
    blurb  = { Tank = "Built to be hit: the most zombie hits of any role. Hold the doors, shove the horde back."
               DPS = "Damage. Cut the horde down fast - agile, but fewer zombie hits than a tank."
               Healer = "Keep everyone standing. Heals give zombie hits back - and you can take only a few yourself."   // (2026-12-22: healers take 3 hits now - was "one hit turns you")
               Ranged = "Fight from afar. Few zombie hits: keep your distance and keep moving."
               Support = "Snares, gadgets, buffs and tricks that make the whole team better."
               Seasonal = "Here for a season: earned only while it lasts - and yours for good once earned."
               Brute = "Front-line zombies: tough, heavy hitters that break through and shove."
               Caster = "Spells from afar - slow, curse, heal the horde or raise the dead."
               Stalker = "Fast, sneaky hunters: pounce, climb, lurk and ambush." }
}

function DungeonCartoon::ClassGroups(team)
{
    return (team == DC_ZOMBIE_TEAM) ? DungeonCartoon.ClassGroupCfg.zombie : DungeonCartoon.ClassGroupCfg.human
}

// Which role page a class is on (its place in ClassGroups).
// (2026-12-21) the seasonal classes - on the Seasonal page (their role tag still sets their zombie hits, and shows on the card)
DungeonCartoon.ClassSeasonal <- { human_elf_a = "December", human_elf_b = "December", zombie_snowbeast = "December" }

function DungeonCartoon::ClassGroupOf(team, role)
{
    local gs = DungeonCartoon.ClassGroups(team)
    if (role in DungeonCartoon.ClassSeasonal)
    {
        local sg = gs.find("Seasonal")
        if (sg != null)
            return sg
    }
    local t = DungeonCartoon.ClassRoleTag(role)
    local g = (t != null) ? gs.find(t) : null
    return (g != null) ? g : gs.len() - 1
}

// (2026-12-10 - the user: "for now we disabled him" - the Spy) classes switched off: not on their role page, nobody can
// pick them (a saved one falls back - RoleUnlocked), an admin's !dc setclass still can. Their place in RolesFor stays
// (the class menu's frames, class_h<n>, go by it); class_menu_render.py leaves their card out (dump_classes.nut's "off").
DungeonCartoon.ClassOff <- { human_spy = true }
function DungeonCartoon::RoleOff(role) { return role in DungeonCartoon.ClassOff }

// A role page's classes: their places in RolesFor(team), in its order (the switched-off ones left out).
function DungeonCartoon::ClassGroupMembers(team, g)
{
    local out = []
    foreach (i, r in DungeonCartoon.RolesFor(team))
        if (DungeonCartoon.ClassGroupOf(team, r) == g && !DungeonCartoon.RoleOff(r))
            out.append(i)
    return out
}

// (b1 - the user: "they have no way to know what their character does ... how many hits it can take from a zombie") a
// class's numbers - the menu's panel and the info board (Shift + R) both show them, live (an admin's !dc knives too).
function DungeonCartoon::ClassStatsLines(role)
{
    local cfg = DungeonCartoon.Models[role]
    local spd = ((("speedMultiplier" in cfg) ? cfg.speedMultiplier : 1.0) * 100.0 + 0.5).tointeger()
    if (DungeonCartoon.RoleTeam(role) == DC_ZOMBIE_TEAM)
        return "ZOMBIE  -  speed " + spd + "%\nTurns humans with no hits left"
    local hits = ("KnifeHitsOf" in DungeonCartoon) ? DungeonCartoon.KnifeHitsOf({ role = role }) : 1
    local hp = (("maxHealth" in cfg) ? cfg.maxHealth : 100.0).tointeger()
    // (2026-12-10 - the user: the text "goes over the edge") short lines: the panel's right part holds ~36 characters.
    // (the user, the same day: "Survives 15 zombie attacks is kinda wrong because it is depended on your HP") what a hit
    // COSTS - its health / hits (combat.nut KnifeWoundDamage): how many it takes depends on the health you have
    return ((hits <= 1) ? "The FIRST zombie hit turns you"
            : "Each zombie hit: -" + ceil(hp / hits.tofloat()).tointeger() + " health")
        + "\nHealth " + hp + "  -  speed " + spd + "%" + ((hits > 1) ? "\n(heals give hits back)" : "")
}

function DungeonCartoon::Ordinal(n)
{
    local s = (n % 100 >= 11 && n % 100 <= 13) ? "th" : (n % 10 == 1) ? "st" : (n % 10 == 2) ? "nd" : (n % 10 == 3) ? "rd" : "th"
    return n + s
}

function DungeonCartoon::ClassRoleTag(role)
{
    return (role in DungeonCartoon.ClassRoleTags) ? DungeonCartoon.ClassRoleTags[role] : null
}

// "  [Tank]" in its colour, for chat ("" without one)
function DungeonCartoon::ClassRoleChat(role)
{
    local t = DungeonCartoon.ClassRoleTag(role)
    return (t == null) ? "" : " \x07" + DungeonCartoon.ClassRoleColors[t] + "[" + t + "]"
}

function DungeonCartoon::ShortName(role)
{
    local out = ""
    foreach (c in DungeonCartoon.ClassName(role).tolower())
    {
        if (c != ' ')
            out += c.tochar()
    }
    return out
}

// The words of a class's name that no other class on its team has
// ("Skeleton Warrior" -> ["warrior"]; "Heal Mage" -> ["heal"]).
function DungeonCartoon::OwnWords(role, roles)
{
    local out = []
    foreach (w in split(DungeonCartoon.ClassName(role).tolower(), " "))
    {
        if (w == "")
            continue
        local shared = false
        foreach (other in roles)
        {
            if (other != role && split(DungeonCartoon.ClassName(other).tolower(), " ").find(w) != null)
                shared = true
        }
        if (!shared)
            out.append(w)
    }
    return out
}

// An exact name on `team`'s list -> the role, or null: its number, full name
// (no spaces), a word only it has, its id, or an alias.
function DungeonCartoon::RoleByName(word, team)
{
    local roles = DungeonCartoon.RolesFor(team)
    word = word.tolower()
    foreach (i, role in roles)
    {
        if (word == (i + 1).tostring() || word == DungeonCartoon.ShortName(role) || word == role
            || DungeonCartoon.OwnWords(role, roles).find(word) != null)
            return role
    }

    local al = (team == DC_ZOMBIE_TEAM) ? DungeonCartoon.ClassCfg.zombieAliases : DungeonCartoon.ClassCfg.aliases
    if ((word in al) && roles.find(al[word]) != null)
        return al[word]
    return null
}

// (kept for the humans - older callers)
function DungeonCartoon::HumanRoleByName(word)
{
    return DungeonCartoon.RoleByName(word, DC_HUMAN_TEAM)
}

// Classes on `team` whose name, or a word only they have, STARTS with `word`.
function DungeonCartoon::RolesByPrefix(word, team)
{
    local roles = DungeonCartoon.RolesFor(team)
    local out   = []
    foreach (role in roles)
    {
        local forms = [DungeonCartoon.ShortName(role)]
        forms.extend(DungeonCartoon.OwnWords(role, roles))
        foreach (f in forms)
        {
            if (f.find(word) == 0)
            {
                out.append(role)
                break
            }
        }
    }
    return out
}

// Letters and digits only ("\"hooded" -> "hooded").
function DungeonCartoon::CleanWord(w)
{
    local out = ""
    foreach (ch in w.tolower())
    {
        if ((ch >= 'a' && ch <= 'z') || (ch >= '0' && ch <= '9') || ch == '_')
            out += ch.tochar()
    }
    return out
}

// The words after !dc class -> the classes they name on `team`, in order.
// Two-word names ("heal mage") are tried before single words (exact names
// only, so "ba ra" stays Barbarian then Ranger). Returns { roles = [...] },
// { bad = word }, or { ambiguous = word, options = [roles] }.
function DungeonCartoon::ParseClassWords(words, team = DC_HUMAN_TEAM)
{
    local clean = []
    foreach (w in words)
    {
        local cw = DungeonCartoon.CleanWord(w)
        if (cw != "")
            clean.append(cw)
    }

    local roles = []
    local i = 0
    while (i < clean.len())
    {
        local r = null
        if (i + 1 < clean.len())
            r = DungeonCartoon.RoleByName(clean[i] + clean[i + 1], team)
        if (r != null)
        {
            i += 2
        }
        else
        {
            r = DungeonCartoon.RoleByName(clean[i], team)
            if (r == null)
            {
                local cands = DungeonCartoon.RolesByPrefix(clean[i], team)
                if (cands.len() > 1)
                    return { ambiguous = clean[i], options = cands }
                if (cands.len() == 0)
                    return { bad = clean[i] }
                r = cands[0]
            }
            i += 1
        }

        if (roles.find(r) == null)
            roles.append(r)
    }

    return { roles = roles }
}

// ------------------------------------------------------------ picking

// Room for one more of `role` - not counting `exceptIdx` (someone already
// playing it who's just re-picking).
function DungeonCartoon::RoleHasRoom(role, exceptIdx = null)
{
    local cfg = DungeonCartoon.Models[role]
    if (("maxCount" in cfg) && cfg.maxCount <= 0)
        return false  // (2026-10-25: switched off by an admin - !dc limit <class> block - the warmup / DEV Mode too)
    if (!("maxCount" in cfg) || DungeonCartoon.ClassFreeForAll())
        return true   // (no limits in the warmup / DEV Mode - try anything)

    local n = DungeonCartoon.GetRoleCount(role)
    if (exceptIdx != null && (exceptIdx in DungeonCartoon.Players) && DungeonCartoon.Players[exceptIdx].role == role)
        n--
    return n < cfg.maxCount
}

// (round 24) A class only an achievement unlocks (its `unlock` - achievements.nut): theirs yet? DEV Mode: every class
// (testing).
// (round 47) one of the map's playtesters (playtesters.nut PlaytesterIds): their SteamID in any of its forms -
// STEAM_0:1:123 / STEAM_1:1:123 / [U:1:247] are the same account
function DungeonCartoon::SteamKey(id)
{
    if (id == null)
        return ""
    if (id.len() > 7 && id.slice(0, 6) == "STEAM_")
    {
        local f = split(id.slice(6), ":")
        if (f.len() == 3)
            try { return "" + (f[2].tointeger() * 2 + f[1].tointeger()) } catch (e) {}
    }
    if (id.len() > 5 && id.slice(0, 5) == "[U:1:")
    {
        local n = id.slice(5, id.len() - ((id[id.len() - 1] == ']') ? 1 : 0))
        try { return "" + n.tointeger() } catch (e) {}
    }
    return id
}

function DungeonCartoon::IsPlaytester(hPlayer)
{
    if (!("PlaytesterIds" in DungeonCartoon) || hPlayer == null || !hPlayer.IsValid())
        return false
    local mine = DungeonCartoon.SteamKey(DungeonCartoon.SteamIdOf(hPlayer))
    if (mine == "" || mine == "BOT")
        return false
    foreach (id in DungeonCartoon.PlaytesterIds)
        if (DungeonCartoon.SteamKey(id) == mine)
            return true
    return false
}

function DungeonCartoon::RoleUnlocked(hPlayer, role)
{
    local cfg = DungeonCartoon.Models[role]
    if (DungeonCartoon.RoleOff(role))
        return false   // (switched off - ClassOff: not even in dev mode)
    if (!("unlock" in cfg) || DungeonCartoon.DevMode())
        return true
    if (cfg.unlock == "playtester")
        return DungeonCartoon.IsPlaytester(hPlayer)   // (round 47: 4GTN - playtesters.nut PlaytesterIds)
    return ("AchHas" in DungeonCartoon) && (DungeonCartoon.AchHas(hPlayer, cfg.unlock) || DungeonCartoon.AchKeeps(hPlayer, role))
}

// ...the classes on `team` they can be (their locked ones left out)
function DungeonCartoon::RolesUnlocked(hPlayer, team)
{
    local out = []
    foreach (r in DungeonCartoon.RolesFor(team))
        if (DungeonCartoon.RoleUnlocked(hPlayer, r))
            out.append(r)
    return out
}

// ...and what it takes, for the menus: "LOCKED - earn Marathon Champion (Survive a whole Marathon run)"
function DungeonCartoon::RoleLockText(role)
{
    local cfg = DungeonCartoon.Models[role]
    if (("unlock" in cfg) && cfg.unlock == "playtester")
        return "LOCKED - for the map's playtesters"   // (round 47: 4GTN)
    if (("unlock" in cfg) && cfg.unlock == "shop")
        return "LOCKED - buy it at the Tavern's shop (" + DungeonCartoon.ShopPrice(role) + " gold)"   // (2026-12-21: achievements.nut)
    if (!("unlock" in cfg) || !("AchById" in DungeonCartoon) || !(cfg.unlock in DungeonCartoon.AchById))
        return "LOCKED"
    local a = DungeonCartoon.AchById[cfg.unlock]
    return "LOCKED - achievement: " + a.name + " (" + a.how + ")"   // (round 47 - the user: say it's an achievement)
}

// (round 47) the class menu's live line for a locked class: LOCKED, what unlocks it, how (two lines - a fixed text a class)
function DungeonCartoon::RoleLockLines(role)
{
    local cfg = DungeonCartoon.Models[role]
    if (("unlock" in cfg) && cfg.unlock == "playtester")
        return "LOCKED - playtesters only"
    if (("unlock" in cfg) && cfg.unlock == "shop")
        return "LOCKED - the Tavern's shop\n(" + DungeonCartoon.ShopPrice(role) + " gold - creatures drop it)"
    if (!("unlock" in cfg) || !("AchById" in DungeonCartoon) || !(cfg.unlock in DungeonCartoon.AchById))
        return "LOCKED"
    local a = DungeonCartoon.AchById[cfg.unlock]
    return "LOCKED - achievement: " + a.name + "\n(" + a.how + ")"
}

// (2026-12-21) what a class costs at the Tavern's shop (achievements.nut ShopCfg)
function DungeonCartoon::ShopPrice(role)
{
    if ("ShopCfg" in DungeonCartoon)
        foreach (it in DungeonCartoon.ShopCfg.items)
            if (("role" in it) && it.role == role)
                return it.price
    return 0
}

// Their first preferred class on `team` that has room, or null.
function DungeonCartoon::PreferredRole(hPlayer, team, exceptIdx = null)
{
    if (!DungeonCartoon.ClassCfg.enabled)
        return null

    local prefs = DungeonCartoon.PrefsFor(team)
    local idx   = hPlayer.entindex()
    if (!(idx in prefs))
        return null

    local roles = DungeonCartoon.RolesFor(team)
    foreach (role in prefs[idx])
    {
        if (roles.find(role) != null && DungeonCartoon.RoleHasRoom(role, exceptIdx) && DungeonCartoon.RoleUnlocked(hPlayer, role))
            return role
    }
    return null
}

function DungeonCartoon::PreferredHumanRole(hPlayer, exceptIdx = null)
{
    return DungeonCartoon.PreferredRole(hPlayer, DC_HUMAN_TEAM, exceptIdx)
}

// The class a player gets when they're given a new one on `team` - their
// preference if it has room, otherwise random - and one plain sentence if it
// isn't their first choice. (Called by GetRoleForPlayer.)
function DungeonCartoon::ChooseRole(hPlayer, team)
{
    // (round 41: Final Fantasy mode - their pick at the secret table first, while there's room - unlockclasses.nut)
    if ("FFRoleFor" in DungeonCartoon)
    {
        local ff = DungeonCartoon.FFRoleFor(hPlayer, team)
        if (ff != null)
            return ff
    }
    if ("LOTRRoleFor" in DungeonCartoon)
    {
        local lr = DungeonCartoon.LOTRRoleFor(hPlayer, team)   // (round 47: the Lord of the Rings mode's table)
        if (lr != null)
            return lr
    }
    local role = DungeonCartoon.PreferredRole(hPlayer, team)
    if (role == null)
    {
        // (random among the classes they can be - an achievement's class only once they've earned it)
        role = DungeonCartoon.PickRole(DungeonCartoon.RolesUnlocked(hPlayer, team), DungeonCartoon.DefaultRolesFor(team))
    }

    local note = DungeonCartoon.ExplainClassPick(hPlayer, role)
    if (note != null)
        DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, note)
    return role
}

function DungeonCartoon::HasClassPref(hPlayer, team = null)
{
    if (team == null)
        team = DungeonCartoon.ClassTeamOf(hPlayer)
    return DungeonCartoon.ClassCfg.enabled && (hPlayer.entindex() in DungeonCartoon.PrefsFor(team))
}

// ------------------------------------------------------------ plain messages

// "Mage" / "Mage and Knight" / "Mage, Knight and Barbarian"
function DungeonCartoon::JoinClassNames(roles)
{
    local out = ""
    foreach (i, r in roles)
        out += (i == 0 ? "" : (i == roles.len() - 1 ? " and " : ", ")) + DungeonCartoon.ClassName(r)
    return out
}

function DungeonCartoon::Ordinal(n)
{
    if (n == 1) return "1st"
    if (n == 2) return "2nd"
    if (n == 3) return "3rd"
    return n + "th"
}

// One plain sentence for when a player with preferences didn't get their
// first choice, or null when they did (the spawn message already shows it).
//   "Mage is full, so you're a Knight (your 2nd choice)."
//   "Mage and Knight are full, so you got a random class: Ranger."
function DungeonCartoon::ExplainClassPick(hPlayer, role)
{
    local prefs = DungeonCartoon.PrefsFor(DungeonCartoon.RoleTeam(role))
    local idx   = hPlayer.entindex()
    if (!DungeonCartoon.ClassCfg.enabled || !(idx in prefs))
        return null

    local list = prefs[idx]
    local at   = list.find(role)
    if (at == 0)
        return null

    local full = (at == null) ? list : list.slice(0, at)
    local are  = (full.len() == 1) ? " is full" : " are full"

    if (at != null)
        return "\x07FFB84D" + DungeonCartoon.JoinClassNames(full) + are + ", so you're a \x07FFFFFF" + DungeonCartoon.ClassName(role)
            + "\x07FFB84D (your " + DungeonCartoon.Ordinal(at + 1) + " choice)."

    return "\x07FFB84D" + DungeonCartoon.JoinClassNames(full) + are + ", so you got a random class: \x07FFFFFF" + DungeonCartoon.ClassName(role) + "\x07FFB84D."
}

// "Human classes: 1 Mage 1/2, 2 Rogue 0/4, ..."
// The limited classes. The default one (no limit - everyone else gets it) is
// on its own line: DefaultClassLine.
function DungeonCartoon::ClassList(team)
{
    local msg = "\x07FFD700" + ((team == DC_ZOMBIE_TEAM) ? "Zombie" : "Human") + " classes:\x07FFFFFF"
    local defs = DungeonCartoon.DefaultRolesFor(team)
    local first = true
    foreach (i, role in DungeonCartoon.RolesFor(team))
    {
        if (defs.find(role) != null)
            continue
        local cfg  = DungeonCartoon.Models[role]
        local fill = ""
        if ("maxCount" in cfg)
        {
            local n = DungeonCartoon.GetRoleCount(role)
            fill = (cfg.maxCount <= 0) ? " OFF" : ((n >= cfg.maxCount) ? " FULL" : " " + n + "/" + cfg.maxCount)
        }
        msg += (first ? " " : ", ") + (i + 1) + " " + DungeonCartoon.ClassName(role) + fill
        first = false
    }
    return msg
}

// The list as chat lines - a header, then one bullet per class, the default
// one last:
//     Zombie classes:
//      • 1  Skeleton Warrior   0/4
//      • 6  Skeleton Minion   default - no limit
function DungeonCartoon::ClassLines(team)
{
    local lines = ["\x07FFD700" + ((team == DC_ZOMBIE_TEAM) ? "Zombie" : "Human") + " classes:"]
    local defs = DungeonCartoon.DefaultRolesFor(team)
    local roles = DungeonCartoon.RolesFor(team)
    foreach (i, role in roles)
    {
        if (defs.find(role) != null)
            continue
        local cfg  = DungeonCartoon.Models[role]
        local fill = ""
        if ("maxCount" in cfg)
        {
            local n = DungeonCartoon.GetRoleCount(role)
            fill = (cfg.maxCount <= 0) ? "   \x07FF6666OFF" : ((n >= cfg.maxCount) ? "   \x07FF6666FULL" : "   \x07AAAAAA" + n + "/" + cfg.maxCount)
        }
        lines.append("\x07FFD700 \u2022 \x07FFFFFF" + (i + 1) + " " + DungeonCartoon.ClassName(role) + DungeonCartoon.ClassRoleChat(role) + fill)
    }
    foreach (def in defs)
    {
        local di = roles.find(def)
        if (di != null)
            lines.append("\x07FFD700 \u2022 \x07FFFFFF" + (di + 1) + " " + DungeonCartoon.ClassName(def) + "   \x0766FF66default \x07AAAAAA- no limit, what you get when the others are full")
    }
    return lines
}

function DungeonCartoon::DefaultRoleFor(team)
{
    return (team == DC_ZOMBIE_TEAM) ? DungeonCartoon.ZombieDefaultRole : DungeonCartoon.HumanDefaultRole
}

// Every default class of the team (humans: the Ranger and the Soldier).
function DungeonCartoon::DefaultRolesFor(team)
{
    if (team != DC_ZOMBIE_TEAM && ("HumanDefaultRoles" in DungeonCartoon))
        return DungeonCartoon.HumanDefaultRoles
    return [DungeonCartoon.DefaultRoleFor(team)]
}

// "Default class: 7 Ranger (no limit - what you get when the others are full)"
function DungeonCartoon::DefaultClassLine(team)
{
    local def = DungeonCartoon.DefaultRoleFor(team)
    local i = DungeonCartoon.RolesFor(team).find(def)
    if (i == null)
        return null
    return "\x07FFD700Default class: \x07FFFFFF" + (i + 1) + " " + DungeonCartoon.ClassName(def) + " \x07AAAAAA(no limit - what you get when the others are full)"
}

function DungeonCartoon::HumanClassList()
{
    return DungeonCartoon.ClassList(DC_HUMAN_TEAM)
}

function DungeonCartoon::ShowClassList(hPlayer, team = null)
{
    if (team == null)
        team = DungeonCartoon.ClassTeamOf(hPlayer)

    foreach (line in DungeonCartoon.ClassLines(team))
        DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, line)
    if (team == DC_ZOMBIE_TEAM)
        DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x07AAAAAAType \x07FFFFFF!dc class necromancer\x07AAAAAA, its number \x07FFFFFF!dc class 4\x07AAAAAA or part of it \x07FFFFFF!dc class necro\x07AAAAAA - several in order: \x07FFFFFF!dc class war rogue\x07AAAAAA - \x07FFFFFF!dc class random\x07AAAAAA clears it")
    else
        DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x07AAAAAAType \x07FFFFFF!dc class knight\x07AAAAAA, its number \x07FFFFFF!dc class 5\x07AAAAAA or just the start \x07FFFFFF!dc class kn\x07AAAAAA - several in order: \x07FFFFFF!dc class kn ra\x07AAAAAA - \x07FFFFFF!dc class random\x07AAAAAA clears it")
    DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x07AAAAAA(\x07FFFFFF!dc class " + ((team == DC_ZOMBIE_TEAM) ? "human" : "zombie") + " <name>\x07AAAAAA sets your " + ((team == DC_ZOMBIE_TEAM) ? "human" : "zombie") + " class)")
}

// Called by SetupPlayer when a player gets a fresh class: while they can
// still switch, someone without a preference is prompted.
function DungeonCartoon::PromptClassPick(hPlayer)
{
    local team = DungeonCartoon.ClassTeamOf(hPlayer)
    if (!DungeonCartoon.ClassWindowOpen(hPlayer) || DungeonCartoon.HasClassPref(hPlayer, team))
        return

    DungeonCartoon.ShowClassList(hPlayer, team)
    DungeonCartoon.CenterMsg(hPlayer, format("Pick your %sclass: type !dc class <name> - %ds",
        (team == DC_ZOMBIE_TEAM) ? "zombie " : "", (DungeonCartoon.ClassWindowLeft(hPlayer) + 0.99).tointeger()))
}

// Every think: the humans' round window closing (once a round), and each
// zombie's own window closing - tell those who didn't pick.
function DungeonCartoon::CheckClassLock(now)
{
    if (!DungeonCartoon.ClassLockAnnounced && now >= DungeonCartoon.RoundStartTime + DungeonCartoon.ClassCfg.pickTime && !DungeonCartoon.ClassLobby())
    {
        DungeonCartoon.ClassLockAnnounced = true
        foreach (idx, d in DungeonCartoon.Players)
        {
            if (d.dying || d.player == null || !d.player.IsValid() || d.player.GetTeam() != DC_HUMAN_TEAM)
                continue
            if (DungeonCartoon.HasClassPref(d.player, DC_HUMAN_TEAM))
                continue
            DungeonCartoon.Print(d.player, DC_PRINT_CHAT, "\x0766FF66Class set for this round: \x07FFFFFF" + DungeonCartoon.ClassName(d.role) + "\x0766FF66 - type !dc class to choose yours for the next rounds.")
        }
    }

    foreach (idx, d in DungeonCartoon.Players)
    {
        if (d.classPickUntil <= 0.0 || now < d.classPickUntil)
            continue
        d.classPickUntil = 0.0

        if (!DungeonCartoon.ClassCfg.enabled || d.player == null || !d.player.IsValid() || d.player.GetTeam() != DC_ZOMBIE_TEAM)
            continue
        if (DungeonCartoon.HasClassPref(d.player, DC_ZOMBIE_TEAM))
            continue
        DungeonCartoon.Print(d.player, DC_PRINT_CHAT, "\x0766FF66Zombie class set: \x07FFFFFF" + DungeonCartoon.ClassName(d.role) + "\x0766FF66 - type !dc class to choose yours for next time.")
    }
}

// ------------------------------------------------------------ !dc class

// (round 42 - the user: "Sometimes I have to repick a ff character twice") a class picked for a team (the class menu,
// !dc class) replaces a Final Fantasy pick for it - so the secret table's next click picks him again, not "not any more"
function DungeonCartoon::ClassFFClear(hPlayer, team)
{
    if (!("FFPickOf" in DungeonCartoon))
        return
    local fp = DungeonCartoon.FFPickOf(hPlayer)
    if (fp != null)
        fp[(team == DC_HUMAN_TEAM) ? "human" : "zombie"] = false
    local lp = ("LOTRPickOf" in DungeonCartoon) ? DungeonCartoon.LOTRPickOf(hPlayer) : null
    if (lp != null)
        lp[(team == DC_HUMAN_TEAM) ? "human" : "zombie"] = null   // (round 47: the LOTR table's pick too)
}

function DungeonCartoon::OnClassCommand(hPlayer, words)
{
    if (!DungeonCartoon.ClassCfg.enabled)
    {
        DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666Classes are random on this map right now.")
        return
    }

    local idx  = hPlayer.entindex()
    local mine = DungeonCartoon.ClassTeamOf(hPlayer)
    local team = mine

    // !dc class human ... / !dc class zombie ... - the other team's preference
    if (words.len() > 0)
    {
        local first = DungeonCartoon.CleanWord(words[0])
        if (first == "zombie" || first == "zombies")
        {
            team  = DC_ZOMBIE_TEAM
            words = words.slice(1)
        }
        else if (first == "human" || first == "humans")
        {
            team  = DC_HUMAN_TEAM
            words = words.slice(1)
        }
    }

    if (words.len() == 0)
    {
        DungeonCartoon.ShowClassList(hPlayer, team)
        return
    }

    local prefs = DungeonCartoon.PrefsFor(team)
    local tw    = DungeonCartoon.TeamWord(team)

    if (DungeonCartoon.CleanWord(words[0]) == "random")
    {
        if (idx in prefs)
            delete prefs[idx]
        DungeonCartoon.ClassFFClear(hPlayer, team)
        DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x0766FF66Preferred " + tw + " class cleared - you'll get a random one.")
        return
    }

    local parsed = DungeonCartoon.ParseClassWords(words, team)
    if ("ambiguous" in parsed)
    {
        local opts = ""
        foreach (i, r in parsed.options)
            opts += (i == 0 ? "" : (i == parsed.options.len() - 1 ? " or " : ", ")) + DungeonCartoon.ClassName(r)
        DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666'" + parsed.ambiguous + "' could be " + opts + " - type a bit more of the name (or its number).")
        return
    }
    if ("bad" in parsed)
    {
        DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x07FF6666No " + tw + " class called '" + parsed.bad + "'.")
        DungeonCartoon.ShowClassList(hPlayer, team)
        return
    }
    local roles = parsed.roles
    if (roles.len() == 0)
    {
        DungeonCartoon.ShowClassList(hPlayer, team)
        return
    }

    prefs[idx] <- roles
    DungeonCartoon.ClassFFClear(hPlayer, team)

    local names = ""
    foreach (i, r in roles)
        names += (i ? " > " : "") + DungeonCartoon.ClassName(r)

    // On that team, alive, and still allowed to switch: switch now.
    local data = (idx in DungeonCartoon.Players) ? DungeonCartoon.Players[idx] : null
    if (team == mine && data != null && !data.dying && hPlayer.IsAlive() && hPlayer.GetTeam() == team && DungeonCartoon.ClassWindowOpen(hPlayer))
    {
        local role = DungeonCartoon.PreferredRole(hPlayer, team, idx)
        if (role == null)
        {
            local are = (roles.len() == 1) ? " is full" : " are full"
            DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x07FFB84D" + DungeonCartoon.JoinClassNames(roles) + are + " right now - you stay a \x07FFFFFF"
                + DungeonCartoon.ClassName(data.role) + "\x07FFB84D.")
            DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x0766FF66Saved as your preferred " + tw + " class for next time.")
            return
        }
        if (role != data.role)
            DungeonCartoon.SwitchClass(data, role)

        local note = DungeonCartoon.ExplainClassPick(hPlayer, role)
        if (note != null)
            DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, note)
        DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x0766FF66Preferred " + tw + " class: \x07FFFFFF" + names + "\x0766FF66 - you'll get it every time.")
        return
    }

    local when
    if (team == DC_ZOMBIE_TEAM && data != null && data.dying && hPlayer.GetTeam() == DC_ZOMBIE_TEAM)
        when = "you'll get it when you turn"
    else if (team != mine || !hPlayer.IsAlive())
        when = "the next time you're a " + tw
    else if (team == DC_ZOMBIE_TEAM)
        when = "from your next life as a zombie (your class is set for this one)"
    else
        when = "from your next spawn (classes are locked this round)"
    DungeonCartoon.Print(hPlayer, DC_PRINT_CHAT, "\x0766FF66Preferred " + tw + " class: \x07FFFFFF" + names + "\x0766FF66 - " + when + ".")
}

// Switch a living player to `role` right now, keeping their health
// percentage (and, for a zombie, the rest of their own pick window).
function DungeonCartoon::SwitchClass(data, role)
{
    local h      = data.player
    local oldMax = DungeonCartoon.MaxHealthOf(data)
    local frac   = h.GetHealth().tofloat() / oldMax
    local window = data.classPickUntil
    // (round 47 - the user: R not dimmed with no firebombs left) the firebombs are this life's, whatever the class: a
    // switch gave them all back (and the bar showed R lit) - carried over
    local fb = ("fbCharges" in data) ? [data.fbCharges, ("firebombAt" in data) ? data.firebombAt : 0.0] : null

    DungeonCartoon.SetupPlayer(h, data.userid, role)

    local nd = DungeonCartoon.RecordOf(h)
    if (nd == null)
        return

    nd.classPickUntil = window
    if (fb != null && nd.team == DC_HUMAN_TEAM)
    {
        nd.fbCharges <- fb[0]
        nd.firebombAt <- fb[1]
    }
    // (round 47 - the user: "whenever zombies select a class their HP is set to 100") a zombie's max is the most health it
    // has had this life (MaxHealthOf - ZR's, raised by ZombieHealthApply) - the new record starts at none, which read as
    // 100: carried over, so the share comes out of the real max
    if (("peakHealth" in data) && ("peakHealth" in nd) && data.peakHealth > nd.peakHealth)
        nd.peakHealth = data.peakHealth
    local hp = (frac * DungeonCartoon.MaxHealthOf(nd) + 0.5).tointeger()
    h.SetHealth((hp > 0) ? hp : 1)
    DungeonCartoon.ShowClassIntro(h, nd.cfg)
}

// (older name)
function DungeonCartoon::SwitchHumanClass(data, role)
{
    DungeonCartoon.SwitchClass(data, role)
}

function DungeonCartoon::ForgetClassPrefs(idx)
{
    if (idx in DungeonCartoon.ClassPrefs)
        delete DungeonCartoon.ClassPrefs[idx]
    if (idx in DungeonCartoon.ZombieClassPrefs)
        delete DungeonCartoon.ZombieClassPrefs[idx]
}

// ------------------------------------------------------------ the class booth's menu
// The spawn room's booth (its use-button: !activator RunScriptCode DC_ClassBooth()) opens a full-screen menu for
// that player alone (SetScriptOverlayMaterial): every class's portrait, the highlighted one's attack / special /
// passive / movement. The frames are pre-rendered (claude_tools/class_menu_render.py): one per highlighted class,
// materials/dungeon_cartoon_materials/menu/class_h<n> (HumanRoles[n]) and class_z<n> (ZombieRoles[n]).
//   A / D, or the mouse left / right: the next class     W / S, or the mouse up / down: the other row
//   Left click: BE IT NOW (round 13 - the user): if it has room and you can still change class - it goes first in
//     your order, and the menu closes so you see yourself as it. Not now (full, the window shut, the other team's
//     page): told why - Space adds it to your order instead
//   Space: add it to your order (your 1st, 2nd, 3rd... choice) - again: take it out    Ctrl: clear it
//   R: the other team's classes (their own order)      E or right click: save and close
// Saved as !dc class saves it (!dc class knight mage ranger): the first in your order that has room is the one you get,
// switched now while the class window's open; an emptied order is random again. Closing any way saves it.
// While it's open the player is held in place (MOVETYPE_NONE - not FL_FROZEN, which would swallow their keys and
// mouse) and their attacks / abilities do nothing. The booth's E closes it again. It closes by itself if they die,
// turn, or get moved away from where they opened it (the lobby sending the humans out) - and every new round and
// every (re)spawn clears it (no overlay left on anyone's screen).
DungeonCartoon.ClassMenuCfg <- {
    material  = "dungeon_cartoon_materials/menu/class_%s%d"    // a class: its role's page + its own panel (b1)
    roleMaterial = "dungeon_cartoon_materials/menu/class_%sr%d" // (b1) a role page with the role's own panel - the role screen
    cols      = 5       // (b1: only the step W / S stand for - back to the roles / into one)
    stepYaw   = 10.0    // degrees of mouse turn per step
    stepPitch = 15.0    // (b1: up / down now leaves / enters a role - a bigger nod)
    leaveDist = 150.0   // moved further than this from where it was opened: closed
    infoX     = 0.69    // (2026-12-10: was 0.745 - its lines ran off the screen) the live line (the class's numbers, how full it is, your pick) - channel 0: the panel's right part
    statsY    = 0.56    // (b1) the class's numbers (ClassStatsLines) - channel 2, at the top of the panel's right part
    infoY     = 0.68    // (b1: the panel is the lower half - class_menu_render.py - right of its gold line, under the numbers)
    orderY    = 0.93    // (round 48) the order's short line - channel 1, at the panel's foot (the hotbar's off while it's open)
    // the game's own HUD, hidden while it's open (m_Local.m_iHideHUD - a player's networked HUD flags, so it works
    // on any server): weapon selection 1, health 8, "player dead" 16 (in CS:S: the radar, money, timer, ammo),
    // misc status 64, chat 128, crosshair 256
    hideHud   = 473
    // its sounds - only the player using it hears them
    soundOpen  = DC_Sfx("chime")
    soundClose = DC_Sfx("cine_whoosh")
    soundMove  = DC_Sfx("reach_tick")
    soundPick  = DC_Sfx("bell_ding")
}
foreach (k in ["soundOpen", "soundClose", "soundMove", "soundPick"])
    PrecacheSound(DungeonCartoon.ClassMenuCfg[k])

// A sound for the menu's player alone.
function DungeonCartoon::ClassMenuSound(p, which, pitch = 100)
{
    if (p != null && p.IsValid())
        EmitSoundEx({ sound_name = DungeonCartoon.ClassMenuCfg[which], volume = 0.8, pitch = pitch, channel = 0, entity = p, filter_type = 4 }) // RECIPIENT_FILTER_SINGLE_PLAYER
}

// (the booth's E: opens it - or, open, closes it)
::DC_ClassBooth <- function() { DungeonCartoon.ClassMenuToggle(DC_Caller(this)) }

function DungeonCartoon::ClassMenuClearAll()
{
    foreach (idx, d in DungeonCartoon.Players)
        if (("menu" in d) && d.menu != null)
        {
            if (("hud" in d.menu) && d.player != null && d.player.IsValid())
                NetProps.SetPropInt(d.player, "m_Local.m_iHideHUD", NetProps.GetPropInt(d.player, "m_Local.m_iHideHUD") & ~d.menu.hud) // (their HUD back)
            d.menu = null
        }
    for (local p = null; p = Entities.FindByClassname(p, "player"); )
        if (p.IsValid())
        {
            p.SetScriptOverlayMaterial("")
            DungeonCartoon.ClassMenuShutAt(p, -100.0)
        }
}

// A new round (every player respawns): no menu is open - none of their overlays stays on.
DC_EveryRound(function() { DungeonCartoon.ClassMenuClearAll() })

function DungeonCartoon::ClassMenuIsOpen(data)
{
    return data != null && ("menu" in data) && data.menu != null
}

// Has this player the class menu open? (nothing else is written on their screen meanwhile - Guide.nut's ScreenText,
// Core.nut's centre text)
function DungeonCartoon::MenuOpenFor(p)
{
    // (round 49) a player in this frame's snapshot: valid from there, its slot from its map - else asked
    if (p == null)
        return false
    local ix = DungeonCartoon.Snap.ix
    if (p in ix)
    {
        local d0 = (ix[p] in DungeonCartoon.Players) ? DungeonCartoon.Players[ix[p]] : null
        if (d0 != null && d0.player == p && ("sAt" in d0) && d0.sAt == DungeonCartoon.Snap.at && DungeonCartoon.SnapFresh())
            return d0.sOk && DungeonCartoon.ClassMenuIsOpen(d0)
    }
    if (!p.IsValid())
        return false
    local i = p.entindex()
    if (!(i in DungeonCartoon.Players))
        return false
    local d = DungeonCartoon.Players[i]
    return d.player == p && DungeonCartoon.ClassMenuIsOpen(d)
}

function DungeonCartoon::AnyMenuOpen()
{
    foreach (i, d in DungeonCartoon.Players)
        if (DungeonCartoon.ClassMenuIsOpen(d))
            return true
    return false
}

// The menu's own screen line (channel 0) - it alone gets past the menu's own block.
// (2026-12-10 - the user: the class menu's text "goes over the edge") a line longer than `n` characters broken at its
// last space before n - the rest on the next line, indented. The game's text is one fixed size: the menu's right part
// (x 0.69 on) holds about 36 of them.
function DungeonCartoon::MenuWrap(s, n = 34)
{
    if (s.len() <= n)
        return s
    local out = ""
    local start = 0
    while (true)
    {
        local e = s.find("\n", start)
        local ln = (e == null) ? s.slice(start) : s.slice(start, e)
        while (ln.len() > n)
        {
            local cut = 0
            for (local i = n; i > 2; i--)
                if (ln[i] == ' ')
                {
                    cut = i
                    break
                }
            if (cut == 0)
                cut = n
            out += ln.slice(0, cut) + "\n"
            ln = "  " + lstrip(ln.slice(cut))
        }
        out += ln
        if (e == null)
            break
        out += "\n"
        start = e + 1
    }
    return out
}

function DungeonCartoon::MenuText(p, msg, color, x, y, hold, fadeIn, fadeOut)
{
    msg = DungeonCartoon.MenuWrap(msg)
    DungeonCartoon.MenuTextNow = true
    try { DungeonCartoon.ScreenText(p, 0, msg, color, x, y, hold, fadeIn, fadeOut) }
    catch (err) { DungeonCartoon.MenuTextNow = false; throw err }
    DungeonCartoon.MenuTextNow = false
}
DungeonCartoon.MenuTextNow <- false

// When the menu last closed for them (in their own scope - their record can be rebuilt meanwhile). `set`: store it.
function DungeonCartoon::ClassMenuShutAt(p, set = null)
{
    p.ValidateScriptScope()
    local sc = p.GetScriptScope()
    if (set != null)
        sc.dcMenuShut <- set
    return ("dcMenuShut" in sc) ? sc.dcMenuShut : -100.0
}

function DungeonCartoon::ClassMenuToggle(p)
{
    if (p == null || !p.IsValid() || p.GetClassname() != "player")
        return false
    local data = DungeonCartoon.RecordOf(p)
    if (DungeonCartoon.ClassMenuIsOpen(data))
    {
        if (Time() - data.menu.t0 >= 0.3)
            DungeonCartoon.ClassMenuClose(data)
        return false
    }
    return DungeonCartoon.ClassMenuOpen(p)
}

function DungeonCartoon::ClassMenuOpen(p)
{
    if (p == null || !p.IsValid() || p.GetClassname() != "player" || !p.IsAlive())
        return false
    local data = DungeonCartoon.RecordOf(p)
    if (data == null || DungeonCartoon.ClassMenuIsOpen(data))
        return false
    if (Time() - DungeonCartoon.ClassMenuShutAt(p) < 0.5)
        return false // (the E that just closed it, reaching the booth too)
    if (!DungeonCartoon.ClassCfg.enabled)
    {
        DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FF6666Classes are random on this map right now.")
        return false
    }
    local team = DungeonCartoon.ClassTeamOf(p)
    local roles = DungeonCartoon.RolesFor(team)
    // start on their preference, or the class they are
    local prefs = DungeonCartoon.PrefsFor(team)
    local start = (p.entindex() in prefs) ? prefs[p.entindex()][0] : data.role
    local sel = roles.find(start)
    local eye = p.EyeAngles()
    // held in place - NOT with FL_FROZEN: the engine throws a frozen player's buttons and mouse away. MOVETYPE_NONE
    // keeps them where they are while their keys and mouse still come through.
    data.menu <- { team = team, sel = (sel != null) ? sel : 0, yaw = eye.y, pitch = eye.x, t0 = Time(), at = p.GetOrigin(), move = p.GetMoveType() }
    // (b1 - the user: "you first choose a category ... then you can see the characters in there") it opens on the role
    // screen, on the role of the class it starts on
    data.menu.level <- "role"
    data.menu.grp <- DungeonCartoon.ClassGroupOf(team, roles[data.menu.sel])
    // the preference lists being edited (both teams' - R flips between them), saved when it closes (ClassMenuSave)
    local idx = p.entindex()
    data.menu.lists <- {}
    data.menu.edited <- {}
    foreach (t in [DC_HUMAN_TEAM, DC_ZOMBIE_TEAM])
    {
        local pr = DungeonCartoon.PrefsFor(t)
        data.menu.lists[t] <- (idx in pr) ? clone pr[idx] : []
    }
    p.SetAbsVelocity(Vector(0, 0, 0))
    p.SetMoveType(0, 0) // MOVETYPE_NONE
    DungeonCartoon.ClassMenuSound(p, "soundOpen")
    local hh = NetProps.GetPropInt(p, "m_Local.m_iHideHUD")
    data.menu.hud <- DungeonCartoon.ClassMenuCfg.hideHud & ~hh // (only the bits it didn't already have - a cutscene's stay)
    NetProps.SetPropInt(p, "m_Local.m_iHideHUD", hh | DungeonCartoon.ClassMenuCfg.hideHud)
    // whatever was on their screen goes (the quest, the countdown, callouts, centre text) - nothing over the menu
    foreach (ch in [1, 2, 3, 4, 5])
    {
        DungeonCartoon.MenuTextNow = true
        DungeonCartoon.ScreenText(p, ch, " ", "255 255 255", -1, 0.5, 0.05, 0.0, 0.0)
        DungeonCartoon.MenuTextNow = false
    }
    ClientPrint(p, DC_PRINT_CENTER, " ")
    DungeonCartoon.ClassMenuShow(data)
    return true
}

// The lists edited in the menu, saved just as !dc class would save them (in that order - the first that has room is the
// one you get; switched now while the class window's open). An emptied list: back to random.
function DungeonCartoon::ClassMenuSave(p, m)
{
    if (!("edited" in m) || p == null || !p.IsValid())
        return
    // (the team they're on last: its line is the one they read on closing)
    local mine = DungeonCartoon.ClassTeamOf(p)
    local order = [DC_HUMAN_TEAM, DC_ZOMBIE_TEAM]
    if (mine == DC_HUMAN_TEAM)
        order = [DC_ZOMBIE_TEAM, DC_HUMAN_TEAM]
    foreach (t in order)
    {
        if (!(t in m.edited))
            continue
        local words = [DungeonCartoon.TeamWord(t)]
        local list = m.lists[t]
        if (list.len() == 0)
            words.append("random")
        else
            foreach (role in list)
                words.append((DungeonCartoon.RolesFor(t).find(role) + 1).tostring())
        DungeonCartoon.OnClassCommand(p, words)
    }
    // (round 47 - the user: "if you clear your preferred characters make sure it also gets saved - I did !dc reload and my
    // characters were still saved") the menu's edits to the file too - as !dc class does (admin.nut): a cleared order
    // stays cleared, a new one stays
    if ("SavePrefs" in DungeonCartoon)
        DungeonCartoon.SavePrefs(p)
}

function DungeonCartoon::ClassMenuClose(data)
{
    if (!DungeonCartoon.ClassMenuIsOpen(data))
        return
    local m = data.menu
    data.menu = null
    local p = data.player
    if (p == null || !p.IsValid())
        return
    DungeonCartoon.ClassMenuSave(p, m)   // (closing - by E, right click, walking off, being sent out - keeps the edits)
    if ("now" in m)
    {
        // (round 47) the class they clicked: now - whatever their order says
        local d = DungeonCartoon.RecordOf(p)
        // (ClassMenuWhyNot's checks - the menu's gone by now: checked at the click, and again here)
        if (d != null && d.role != m.now && DungeonCartoon.RoleTeam(m.now) == DungeonCartoon.ClassTeamOf(p) && DungeonCartoon.RoleUnlocked(p, m.now)
            && DungeonCartoon.ClassWindowOpen(p) && DungeonCartoon.RoleHasRoom(m.now, p.entindex()))
            DungeonCartoon.SwitchClass(d, m.now)
    }
    p.SetScriptOverlayMaterial("")
    DungeonCartoon.ClassMenuShutAt(p, Time())
    DungeonCartoon.ClassMenuSound(p, "soundClose")
    if ("hud" in m)
        NetProps.SetPropInt(p, "m_Local.m_iHideHUD", NetProps.GetPropInt(p, "m_Local.m_iHideHUD") & ~m.hud)
    if (p.GetMoveType() == 0)
    {
        // (back to what they had - walking.) (round 47 - the user: the Spider bug "still present") opened mid-climb it held
        // the climb's MOVETYPE_FLY - and a class picked here has ended that climb: the FLY only comes back to a climb, a
        // flight or a grapple's pull still going, else the new class flew on - no gravity, gliding
        local mv = (m.move != 0) ? m.move : 2
        local k = p.entindex()
        local d2 = DungeonCartoon.RecordOf(p)
        if (mv == 4 && !(k in DungeonCartoon.Climbing) && !(k in DungeonCartoon.Flying) && !(d2 != null && ("hooking" in d2) && d2.hooking))
            mv = 2
        p.SetMoveType(mv, 0)
    }
    DungeonCartoon.MenuText(p, " ", "255 255 255", -1, DungeonCartoon.ClassMenuCfg.infoY, 0.05, 0.0, 0.0)
    DungeonCartoon.ClassMenuOrderLine(p, " ", 0.05)   // (round 48: and the order's line)
    DungeonCartoon.ClassMenuStats(p, " ")             // (b1: and the numbers)
}

// (round 48 - the string pool) the class order being edited, in chat (not pooled) - when the menu opens on it and each
// time it changes, not at every move
function DungeonCartoon::ClassMenuOrderToChat(p, m, list)
{
    local names = ""
    foreach (i, r in list)
        names += (i == 0 ? "" : "  ") + (i + 1) + ". " + DungeonCartoon.ShortName(r)
    local said = m.team + ":" + names
    if (("orderSaid" in m) && m.orderSaid == said)
        return
    m.orderSaid <- said
    DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FFD25AYour " + ((m.team == DC_ZOMBIE_TEAM) ? "zombie" : "hero") + " order: \x07FFFFFF"
        + ((names == "") ? "none (random)" : names))
}

// (round 48) the order's own short line under the menu's panel (channel 1 - a set of a few hundred texts at most: its first
// class and how many more; the whole order is in chat). " " clears it.
function DungeonCartoon::ClassMenuOrderLine(p, txt, hold)
{
    local mc = DungeonCartoon.ClassMenuCfg
    DungeonCartoon.MenuTextNow = true
    try { DungeonCartoon.ScreenText(p, 1, DungeonCartoon.MenuWrap(txt, 38), "200 208 232", mc.infoX, mc.orderY, hold, 0.0, (hold < 1.0) ? 0.0 : 0.1) }
    catch (err) { DungeonCartoon.MenuTextNow = false; throw err }
    DungeonCartoon.MenuTextNow = false
}

function DungeonCartoon::ClassMenuShow(data)
{
    if ("kind" in data.menu)
        DungeonCartoon.ClassMenuOrderLine(data.player, " ", 0.05)   // (round 48: not over the other pages)
    if ("kind" in data.menu)
        return (data.menu.kind == "ff") ? DungeonCartoon.FFMenuShow(data) : (data.menu.kind == "lotr") ? DungeonCartoon.LOTRMenuShow(data)
             : DungeonCartoon.AchMenuShow(data)
    local m = data.menu
    local mc = DungeonCartoon.ClassMenuCfg
    local p = data.player
    local roles = DungeonCartoon.RolesFor(m.team)
    if (("level" in m) && m.level == "role")
        return DungeonCartoon.ClassMenuShowRole(data)
    local role = roles[m.sel]
    p.SetScriptOverlayMaterial(format(mc.material, (m.team == DC_ZOMBIE_TEAM) ? "z" : "h", m.sel))
    local cfg = DungeonCartoon.Models[role]
    local line = ""
    DungeonCartoon.ClassMenuStats(p, DungeonCartoon.ClassStatsLines(role))   // (b1 - the user: what it can take, explained while browsing)
    if ("maxCount" in cfg)
    {
        local n = DungeonCartoon.GetRoleCount(role)
        line = (cfg.maxCount <= 0) ? "OFF on this server" : ((n >= cfg.maxCount) ? "FULL - " + n + " / " + cfg.maxCount : n + " / " + cfg.maxCount + " taken")
    }
    else
        line = "No limit"
    local tag = DungeonCartoon.ClassRoleTag(role)
    if (tag != null)
        line = tag.toupper() + "  -  " + line   // (the same line: the panel has no room for another)
    // your order (the list being edited): where this class is in it, or how to add it
    local list = m.lists[m.team]
    local at = list.find(role)
    if (!DungeonCartoon.RoleUnlocked(p, role))
        line += (line == "" ? "" : "\n") + DungeonCartoon.RoleLockLines(role)   // (round 47 - the user: browsing, say it's locked - and by what)
    else
    {
        local cfgR = DungeonCartoon.Models[role]
        if (("unlock" in cfgR) && cfgR.unlock == "shop" && !DungeonCartoon.DevMode())
            line += (line == "" ? "" : "\n") + "BOUGHT at the Tavern's shop - yours for good"   // (2026-12-22 - the user: say it's bought)
        line += (line == "" ? "" : "\n") + ((DungeonCartoon.ClassMenuWhyNot(data, role) == null) ? "CLICK: be one NOW" : "(can't be one now)")
    }
    // (round 48 - the server's string-pool crash: every different screen text is kept by the engine till the map changes,
    // and this line with the whole order in it was new at nearly every key press - thousands an evening. The order itself
    // goes to chat when it changes; on screen only words that don't vary with it)
    line += "\n" + ((at != null) ? "In your order - SPACE: remove" : "SPACE: add to your order")
    DungeonCartoon.ClassMenuOrderShow(p, m, list)
    if (DungeonCartoon.ClassTeamOf(p) == m.team && data.role == role)
        line += (line == "" ? "" : "\n") + "(you are one now)"
    if (m.team == DC_HUMAN_TEAM && ("AchSkinLine" in DungeonCartoon))
    {
        local sl = DungeonCartoon.AchSkinLine(p, role)   // (round 23: a boss's skin set on this class - achievements.nut)
        if (sl != null)
            line += "\n" + sl
    }
    line += "\nW: up to the roles"
    DungeonCartoon.MenuText(p, (line == "") ? " " : line, "255 210 90", mc.infoX, mc.infoY, 30.0, 0.0, 0.1)
}

// (b1) the class's numbers on channel 2 (its own: the live line's 200 characters are full) - " " clears it
function DungeonCartoon::ClassMenuStats(p, txt)
{
    local mc = DungeonCartoon.ClassMenuCfg
    DungeonCartoon.MenuTextNow = true
    try { DungeonCartoon.ScreenText(p, 2, DungeonCartoon.MenuWrap(txt), "150 230 255", mc.infoX, mc.statsY, (txt == " ") ? 0.05 : 30.0, 0.0, (txt == " ") ? 0.0 : 0.1) }
    catch (err) { DungeonCartoon.MenuTextNow = false; throw err }
    DungeonCartoon.MenuTextNow = false
}

// The order's short line under the panel, and the whole order in chat when it changed.
function DungeonCartoon::ClassMenuOrderShow(p, m, list)
{
    DungeonCartoon.ClassMenuOrderLine(p, (list.len() == 0) ? "Your order: none (random)"
        : "Your order: " + DungeonCartoon.ShortName(list[0]) + ((list.len() > 1) ? " +" + (list.len() - 1) + " (see chat)" : ""), 30.0)
    DungeonCartoon.ClassMenuOrderToChat(p, m, list)
}

// (b1) the role screen: a role's page (its classes' cards) with the role's own panel - its line, its classes in short.
// A / D: the next role; CLICK, SPACE or S: into it (its classes, one by one).
function DungeonCartoon::ClassMenuShowRole(data)
{
    local m = data.menu
    local mc = DungeonCartoon.ClassMenuCfg
    local p = data.player
    local gs = DungeonCartoon.ClassGroups(m.team)
    if (m.grp >= gs.len())
        m.grp = 0
    p.SetScriptOverlayMaterial(format(mc.roleMaterial, (m.team == DC_ZOMBIE_TEAM) ? "z" : "h", m.grp))
    local name = gs[m.grp]
    local n = DungeonCartoon.ClassGroupMembers(m.team, m.grp).len()
    local line = name.toupper() + "  -  " + n + ((n == 1) ? " class" : " classes")
    if (m.team == DC_HUMAN_TEAM && ("KnifeWoundCfg" in DungeonCartoon) && (name in DungeonCartoon.KnifeWoundCfg.hits))
    {
        local h = DungeonCartoon.KnifeWoundCfg.hits[name]
        line += "\n" + ((h <= 1) ? "The FIRST zombie hit turns them"
            : "A zombie hit: 1/" + h + " of your health")
    }
    line += "\n\nS / CLICK / SPACE: its classes\nA / D: the other roles"
    DungeonCartoon.ClassMenuStats(p, " ")
    if (m.team != DungeonCartoon.ClassTeamOf(p))
        line += "\n(the " + DungeonCartoon.TeamWord(m.team) + " roles - R: yours)"
    DungeonCartoon.ClassMenuOrderShow(p, m, m.lists[m.team])
    DungeonCartoon.MenuText(p, line, "255 210 90", mc.infoX, mc.infoY, 30.0, 0.0, 0.1)
}

// (b1) into the highlighted role: on the class you are / first in your order if it's one of these, else its first
function DungeonCartoon::ClassMenuEnter(data)
{
    local m = data.menu
    local mem = DungeonCartoon.ClassGroupMembers(m.team, m.grp)
    if (mem.len() == 0)
        return
    local roles = DungeonCartoon.RolesFor(m.team)
    local pick = mem[0]
    local list = m.lists[m.team]
    local wants = []
    if (DungeonCartoon.ClassTeamOf(data.player) == m.team)
        wants.append(data.role)
    wants.extend(list)
    foreach (r in wants)
    {
        local i = roles.find(r)
        if (i != null && mem.find(i) != null)
        {
            pick = i
            break
        }
    }
    m.level = "class"
    m.sel = pick
    DungeonCartoon.ClassMenuSound(data.player, "soundPick", 110)
    DungeonCartoon.ClassMenuShow(data)
}

// Why the highlighted class can't be taken right now (null: it can).
function DungeonCartoon::ClassMenuWhyNot(data, role)
{
    local p = data.player
    if (data.menu.team != DungeonCartoon.ClassTeamOf(p))
        return "That's the " + DungeonCartoon.TeamWord(data.menu.team) + " page - you're not one now"
    if (!DungeonCartoon.RoleUnlocked(p, role))
        return DungeonCartoon.RoleLockText(role)
    if (!DungeonCartoon.ClassWindowOpen(p))
        return "Classes can't be changed now (the round is on)"
    if (data.role != role && !DungeonCartoon.RoleHasRoom(role, p.entindex()))
        return DungeonCartoon.ClassName(role) + " is FULL"
    return null
}

function DungeonCartoon::ClassMenuMove(data, d)
{
    // (b1 - the user: by role) d: -1 / 1 (A / D, the mouse sideways) - the next role, or the next class in this role;
    // cols (S, the mouse down) - into the role; -cols (W, the mouse up) - back out to the roles
    local m = data.menu
    local cols = DungeonCartoon.ClassMenuCfg.cols
    if (!("level" in m))
    {
        m.level <- "class"
        m.grp <- DungeonCartoon.ClassGroupOf(m.team, DungeonCartoon.RolesFor(m.team)[m.sel])
    }
    if (m.level == "role")
    {
        if (d == cols)
            return DungeonCartoon.ClassMenuEnter(data)
        if (d == -cols)
            return
        local ng = DungeonCartoon.ClassGroups(m.team).len()
        m.grp = ((m.grp + d) % ng + ng) % ng
        DungeonCartoon.ClassMenuSound(data.player, "soundMove", 95 + (m.grp % 4) * 5)
        DungeonCartoon.ClassMenuShow(data)
        return
    }
    if (d == -cols)
    {
        m.level = "role"
        m.grp = DungeonCartoon.ClassGroupOf(m.team, DungeonCartoon.RolesFor(m.team)[m.sel])
        DungeonCartoon.ClassMenuSound(data.player, "soundMove", 80)
        DungeonCartoon.ClassMenuShow(data)
        return
    }
    if (d == cols)
        return
    local mem = DungeonCartoon.ClassGroupMembers(m.team, m.grp)
    local at = mem.find(m.sel)
    if (at == null)
        at = 0
    local was = m.sel
    m.sel = mem[((at + d) % mem.len() + mem.len()) % mem.len()]
    if (m.sel != was)
        DungeonCartoon.ClassMenuSound(data.player, "soundMove", 95 + (m.sel % 4) * 5)
    DungeonCartoon.ClassMenuShow(data)
}

// (b1: the old 5-wide grid's - kept for anything still asking)
function DungeonCartoon::ClassMenuCols(n)
{
    return DungeonCartoon.ClassMenuCfg.cols
}

// Every think while it's open (PlayerThink - which then drops the buttons: no attacks, no abilities).
function DungeonCartoon::ClassMenuThink(data, buttons, pressed)
{
    if ("kind" in data.menu)
        return (data.menu.kind == "ff") ? DungeonCartoon.FFMenuThink(data, buttons, pressed)   // (round 42: Cloud / Sephiroth's - unlockclasses.nut)
             : (data.menu.kind == "lotr") ? DungeonCartoon.LOTRMenuThink(data, buttons, pressed)   // (round 47: the LOTR mode's four)
             : DungeonCartoon.AchMenuThink(data, buttons, pressed)   // (round 24: the Hall's achievements table / wardrobe - achievements.nut)
    local m = data.menu
    local mc = DungeonCartoon.ClassMenuCfg
    local p = data.player
    if (!p.IsAlive() || (p.GetOrigin() - m.at).Length() > mc.leaveDist)
    {
        DungeonCartoon.ClassMenuClose(data)
        return
    }
    if (Time() - m.t0 < 0.3)
        pressed = 0 // (the E that opened it)
    // (2026-12-21 - the user: right click should go back) in a role's classes RIGHT CLICK goes back out to the roles (as
    // W); on the role screen it closes, as before. E always closes.
    if ((pressed & IN_ATTACK2) && !(pressed & IN_USE) && ("level" in m) && m.level == "class")
    {
        DungeonCartoon.ClassMenuMove(data, -DungeonCartoon.ClassMenuCfg.cols)
        return
    }
    if (pressed & (IN_USE | IN_ATTACK2))
    {
        DungeonCartoon.ClassMenuClose(data)
        return
    }
    local onRoles = ("level" in m) && m.level == "role"   // (b1: the role screen - CLICK / SPACE go into the role)
    if (onRoles && (pressed & (IN_ATTACK1 | IN_JUMP)))
    {
        DungeonCartoon.ClassMenuEnter(data)
        return
    }
    if (pressed & IN_ATTACK1)
    {
        // be it now - if it can be
        local role = DungeonCartoon.RolesFor(m.team)[m.sel]
        local why = DungeonCartoon.ClassMenuWhyNot(data, role)
        if (why != null)
        {
            DungeonCartoon.ClassMenuSound(p, "soundMove", 60)
            DungeonCartoon.MenuText(p, why + "\nSPACE: order it instead", "255 120 100", mc.infoX, mc.infoY, 30.0, 0.0, 0.1)
            return
        }
        // (round 47 - the user: "left clicking also adds it to your selection - only SPACE should") be it now - their
        // order (SPACE) left as it is
        m.now <- role
        DungeonCartoon.ClassMenuSound(p, "soundPick", 125)
        DungeonCartoon.ClassMenuClose(data)   // (closing switches them - ClassMenuClose, after their order is saved)
        return
    }
    if (pressed & IN_JUMP)
    {
        // add it to your order (next in line) - or, already in it, take it out; saved when the menu closes
        local role = DungeonCartoon.RolesFor(m.team)[m.sel]
        local list = m.lists[m.team]
        local at = list.find(role)
        if (at != null)
        {
            list.remove(at)
            DungeonCartoon.ClassMenuSound(p, "soundMove", 75)
        }
        else
        {
            list.append(role)
            DungeonCartoon.ClassMenuSound(p, "soundPick", 100 + ((list.len() < 6) ? list.len() : 6) * 6)
        }
        m.edited[m.team] <- true
        DungeonCartoon.ClassMenuShow(data)
        return
    }
    if (pressed & IN_DUCK)
    {
        // Ctrl: clear this team's order (random)
        m.lists[m.team] = []
        m.edited[m.team] <- true
        DungeonCartoon.ClassMenuSound(p, "soundMove", 70)
        DungeonCartoon.ClassMenuShow(data)
        return
    }
    if ((pressed & IN_SPEED) && !onRoles && m.team == DC_HUMAN_TEAM && ("AchSkinCycle" in DungeonCartoon))
    {
        // Shift: the highlighted class's next skin set they have (round 23 - achievements.nut; saved per class)
        if (DungeonCartoon.AchSkinCycle(p, DungeonCartoon.RolesFor(m.team)[m.sel]))
        {
            DungeonCartoon.ClassMenuSound(p, "soundPick", 140)
            DungeonCartoon.ClassMenuShow(data)
        }
        return
    }
    if (pressed & IN_RELOAD)
    {
        m.team = (m.team == DC_ZOMBIE_TEAM) ? DC_HUMAN_TEAM : DC_ZOMBIE_TEAM
        m.sel = 0
        m.level <- "role"   // (b1: the other team's role screen)
        m.grp <- 0
        DungeonCartoon.ClassMenuSound(p, "soundMove", 80)
        DungeonCartoon.ClassMenuShow(data)
        return
    }
    local cols = DungeonCartoon.ClassMenuCfg.cols   // (b1: W / S - out to the roles / into one)
    if (pressed & IN_MOVELEFT)  DungeonCartoon.ClassMenuMove(data, -1)
    if (pressed & IN_MOVERIGHT) DungeonCartoon.ClassMenuMove(data, 1)
    if (pressed & IN_FORWARD) DungeonCartoon.ClassMenuMove(data, -cols)
    if (pressed & IN_BACK)    DungeonCartoon.ClassMenuMove(data, cols)
    // the mouse: a step for every stepYaw / stepPitch degrees turned
    local eye = p.EyeAngles()
    local dy = eye.y - m.yaw
    while (dy > 180.0) dy -= 360.0
    while (dy < -180.0) dy += 360.0
    if (fabs(dy) >= mc.stepYaw)
    {
        m.yaw = eye.y
        DungeonCartoon.ClassMenuMove(data, (dy > 0.0) ? -1 : 1) // (turning left: yaw goes up)
    }
    local dp = eye.x - m.pitch
    if (fabs(dp) >= mc.stepPitch)
    {
        m.pitch = eye.x
        DungeonCartoon.ClassMenuMove(data, (dp > 0.0) ? cols : -cols) // (looking down: pitch goes up - into the role; up: out)
    }
}

// ------------------------------------------------------------ a class's keys (the menu - its frames are rendered from these)
// Every key the class uses, one line each: "LEFT CLICK  Fireball", "RIGHT CLICK  Fire Nova (30s)", its passive, its
// movement, its command key (Shift + E), its R.
function DungeonCartoon::ClassKeyLines(role)
{
    local cfg = DungeonCartoon.Models[role]
    local out = []
    out.append("LEFT CLICK  " + (("attackName" in cfg) ? cfg.attackName : "Attack") + (("attackDesc" in cfg) ? " - " + cfg.attackDesc : "")
        + ((role.find("human_") == 0 && ("ChargeCfg" in DungeonCartoon) && DungeonCartoon.ChargeCfg.enabled
            && (!("attackType" in cfg) || cfg.attackType != "heal")) ? " (hold it to charge: harder)" : ""))   // (round 28: what it does)
    if ("secondaryType" in cfg)
        out.append("RIGHT CLICK  " + (("secondaryName" in cfg) ? cfg.secondaryName : "Special") + ((("secondaryCharges" in cfg) && cfg.secondaryCharges > 1) ? " x" + cfg.secondaryCharges : "")
            + (("secondaryCooldown" in cfg) ? " (" + cfg.secondaryCooldown.tointeger() + "s)" : "")
            + (("secondaryDesc" in cfg) ? " - " + cfg.secondaryDesc : ""))   // (round 27: what it does)
    if ("passiveName" in cfg)
        out.append("PASSIVE  " + cfg.passiveName + (("passiveDesc" in cfg) ? " - " + cfg.passiveDesc : ""))
    if ("movementName" in cfg)
        out.append("MOVEMENT  " + cfg.movementName + (("movementDesc" in cfg) ? " - " + cfg.movementDesc : ""))
    if ("modeHint" in cfg)
        out.append(cfg.modeHint)
    if ("rAbility" in cfg)
        out.append("R  " + cfg.rName + " - " + cfg.rDesc + (("rCooldown" in cfg) ? " (" + cfg.rCooldown.tointeger() + "s)" : ("font" in cfg) ? " (" + cfg.font.cooldown.tointeger() + "s)" : ""))
    else if (DungeonCartoon.RoleTeam(role) == DC_HUMAN_TEAM && ("FirebombCfg" in DungeonCartoon) && DungeonCartoon.FirebombCfg.enabled)
        out.append("R  Firebomb - a flask that slows and burns zombies")
    return out
}

// ------------------------------------------------------------ the info board (b1 - the user)
// ("when someone picks a character they have no way to know what their character does ... a button that is not used can
// open a menu for the character they are playing ... what each ability does ... how many hits it can take from a zombie")
// SHIFT + R (core.nut - R itself does nothing then) or !dc info: the class you ARE, its whole sheet - the class menu's own
// panel for it (class_menu_render.py: classpanel_<t><n>, drawn into `box` by classinfo_<t><n>'s $basetexturetransform),
// with its live numbers beside it (ClassStatsLines). The hotbar shows the key (its 7th slot) and steps aside while it's up.
// It doesn't hold you: walk, fight - SHIFT + R again, or `hold` seconds, or dying / turning / a new class takes it off.
DungeonCartoon.InfoBoardCfg <- {
    material = "dungeon_cartoon_materials/menu/classinfo_%s%d"
    box      = [0.10, 0.27, 0.90, 0.67]   // on screen (0-1): x0, y0, x1, y1 - class_menu_render.py writes the VMTs for it
    statsX   = 0.69                       // (2026-12-10: was 0.745) the numbers: in the panel's right part (0-1 of the panel - the menu's infoX)...
    statsY   = 0.12                       // ...from its top
    hold     = 20.0
    rHold    = 0.12   // (b1, later) a lone R waits this long - Shift pressed a beat late still opens the board (core.nut)
}
DC_EveryRound(function() { DungeonCartoon.InfoOpen <- {} })   // entindex -> { mat, role, until }

// The board's material for a class (a Druid's form: the Druid's); null - it has none (a mode's own class)
function DungeonCartoon::InfoBoardMaterial(role)
{
    local team = DungeonCartoon.RoleTeam(role)
    local roles = DungeonCartoon.RolesFor(team)
    local i = roles.find(role)
    if (i == null && ("RoleFamily" in DungeonCartoon))
        i = roles.find(DungeonCartoon.RoleFamily(role))
    if (i == null)
    {
        // (2026-12-21 - the user: "FF and Minas SHIFT + R does not have their information board") a mode's own class: its
        // board is classinfo_m<n> (claude_tools/mode_info_render.py)
        local m = DungeonCartoon.ModeInfoRoles().find(role)
        return (m == null) ? null : format(DungeonCartoon.InfoBoardCfg.material, "m", m)
    }
    return format(DungeonCartoon.InfoBoardCfg.material, (team == DC_ZOMBIE_TEAM) ? "z" : "h", i)
}

// The modes' own classes with a board, in a fixed order (the FF mode's, then the LOTR mode's): classinfo_m<place>.
function DungeonCartoon::ModeInfoRoles()
{
    local out = []
    foreach (k in ["FFMenuCfg", "LOTRCfg"])
        if (k in DungeonCartoon && "roles" in DungeonCartoon[k])
            foreach (r in DungeonCartoon[k].roles)
                if (r in DungeonCartoon.Models)
                    out.append(r)
    return out
}

// Something else has their overlay now (a cutscene's bars, an achievement popup) - the board waits.
function DungeonCartoon::InfoBoardWaits(p)
{
    local idx = DungeonCartoon.IdxOf(p)
    if (("LetterboxFor" in DungeonCartoon) && (idx in DungeonCartoon.LetterboxFor))
        return true
    return ("AchPopups" in DungeonCartoon) && (idx in DungeonCartoon.AchPopups) && DungeonCartoon.AchPopups[idx].showing != null
}

function DungeonCartoon::InfoBoardToggle(data)
{
    local p = data.player
    if (p == null || !p.IsValid() || DungeonCartoon.IsBot(p) || !(data.role in DungeonCartoon.Models))
        return
    local idx = p.entindex()
    if (!("InfoOpen" in DungeonCartoon))
        DungeonCartoon.InfoOpen <- {}
    if (idx in DungeonCartoon.InfoOpen)
        return DungeonCartoon.InfoBoardClose(p)
    if (DungeonCartoon.ClassMenuIsOpen(data))
        return
    local mat = DungeonCartoon.InfoBoardMaterial(data.role)
    if (mat == null)
    {
        // (no board for it: its lines in chat - not pooled)
        DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FFD25A" + DungeonCartoon.ClassName(data.role) + ":")
        foreach (l in DungeonCartoon.ClassKeyLines(data.role))
            DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FFFFFF" + l)
        return
    }
    local cfg = DungeonCartoon.InfoBoardCfg
    local b = { mat = mat, role = data.role, until = Time() + cfg.hold }
    DungeonCartoon.InfoOpen[idx] <- b
    DungeonCartoon.ClassMenuSound(p, "soundOpen")
    if (!DungeonCartoon.InfoBoardWaits(p))
        p.SetScriptOverlayMaterial(mat)
    local bx = cfg.box
    DungeonCartoon.ScreenText(p, 0, DungeonCartoon.MenuWrap(DungeonCartoon.ClassStatsLines(data.role)) + "\n\nSHIFT + R: close", "150 230 255",
        bx[0] + (bx[2] - bx[0]) * cfg.statsX, bx[1] + (bx[3] - bx[1]) * cfg.statsY, cfg.hold, 0.1, 0.2)
}

function DungeonCartoon::InfoBoardClose(p, quiet = false)
{
    local idx = DungeonCartoon.IdxOf(p)
    if (!("InfoOpen" in DungeonCartoon) || !(idx in DungeonCartoon.InfoOpen))
        return
    delete DungeonCartoon.InfoOpen[idx]
    if (p == null || !p.IsValid())
        return
    if (!DungeonCartoon.MenuOpenFor(p) && !DungeonCartoon.InfoBoardWaits(p))
        p.SetScriptOverlayMaterial("")   // (the hotbar puts its own back at its next look)
    DungeonCartoon.ScreenText(p, 0, " ", "255 255 255", -1, 0.5, 0.05, 0.0, 0.0)
    if (!quiet)
        DungeonCartoon.ClassMenuSound(p, "soundClose")
}

// (hotbar.nut's think, while any is open) each one: still wanted? - its picture back if something took it off
function DungeonCartoon::InfoBoardThink(now)
{
    local shut = []
    foreach (idx, b in DungeonCartoon.InfoOpen)
    {
        local d = (idx in DungeonCartoon.Players) ? DungeonCartoon.Players[idx] : null
        local p = (d != null) ? d.player : null
        if (p == null || !p.IsValid() || !p.IsAlive() || d.dying || d.role != b.role || now > b.until || DungeonCartoon.CutsceneOn
            || DungeonCartoon.ClassMenuIsOpen(d))
        {
            shut.append([idx, p, (d != null) && DungeonCartoon.ClassMenuIsOpen(d)])
            continue
        }
        if (!DungeonCartoon.InfoBoardWaits(p))
            p.SetScriptOverlayMaterial(b.mat)   // (the same name again sends nothing new)
    }
    foreach (s in shut)
    {
        if (s[1] != null && s[1].IsValid() && !s[2])
            DungeonCartoon.InfoBoardClose(s[1], true)
        else if (s[0] in DungeonCartoon.InfoOpen)
            delete DungeonCartoon.InfoOpen[s[0]]   // (a menu has the overlay now - only forgotten)
    }
}

// ------------------------------------------------------------ class limits (admins: !dc limit)
// How many of a class a team can have: its maxCount (none: no limit). An admin's change is kept (ClassLimits) and put
// back on every round - the class files set their own each round.
DC_Keep("ClassLimits", {})   // role -> the limit an admin set (0: no limit)

function DungeonCartoon::ApplyClassLimits()
{
    foreach (role, cfg in DungeonCartoon.Models)
    {
        if (typeof cfg != "table")
            continue
        if (!("maxCountDefault" in cfg))
            cfg.maxCountDefault <- ("maxCount" in cfg) ? cfg.maxCount : 0
        local n = (role in DungeonCartoon.ClassLimits) ? DungeonCartoon.ClassLimits[role] : cfg.maxCountDefault
        if (n > 0)
            cfg.maxCount <- n
        else if (n < 0)
            cfg.maxCount <- 0   // (2026-10-25: -1 - switched off, !dc limit <class> block: nobody may pick it - RoleHasRoom)
        else if ("maxCount" in cfg)
            delete cfg.maxCount
    }
}

function DungeonCartoon::SetClassLimit(role, n)
{
    DungeonCartoon.ClassLimits[role] <- n
    DungeonCartoon.ApplyClassLimits()
}

function DungeonCartoon::ResetClassLimits()
{
    DungeonCartoon.ClassLimits.clear()
    DungeonCartoon.ApplyClassLimits()
}

DungeonCartoon.ApplyClassLimits()
