// =============================================================================
// hotbar.nut - every player's abilities along the bottom of their screen. Included by mapmanager.nut.
// (round 26 - the user: "a hotbar from world of warcraft in the center bottom of your screen where you can see your
// abilities and icons for it ... a way to show a CD ... the ability to see your grenade on R aswell")
//
// Six slots: LEFT CLICK, RIGHT CLICK, SHIFT + E, R (the class's own R, a zombie's R power, or the firebomb), the
// MOVEMENT add-on and the PASSIVE - each its icon, its key and its name. What's in them comes from the class's own
// config (HotbarSlots); the pictures are rendered from that (hotbar_render.py, via dump_hotbar.nut).
//
//   The picture: the per-player screen overlay (SetScriptOverlayMaterial) - its class's bar, drawn into HotbarCfg.box
//   (bottom centre, over the round timer). A slot that isn't ready is darkened: which ones (right click, Shift + E, R,
//   movement - 16 ways) picks the material - <role>_<0..15> - whose $detail is the shared mask for that (a mod2x
//   darkening over those slots).
//   The seconds left: a number on the slot (game_text on channels 0 / 1 / 4 - only numbers, so the server's string
//   pool sees each once). A channel something else is showing text on (ScreenText) is left to it, and the number is
//   put back the moment it's free.
//   (round 45 - the user: "Sometimes I see my cooldown disappear when the ability is actually not ready yet". A game
//   client keeps ONE text per channel, shared by every game_text sent on it: the third number was on channel 5, the
//   charge bar's - Combat.nut's "CHARGING [...]" under the crosshair, ten times a second while an attack is held - so
//   a melee class's Shift + E number vanished whenever they charged, and only came back up to a second later. Now the
//   quietest channels: 0 (the class menu - the bar steps aside for it), 1 (the welcome title, once) and 4 (one-time
//   tips). And each number is centred on its slot for its own length - one fixed place per digit count, no jitter.)
//   The firebomb's slot shows how many you carry; the Blessed Aura's how many it's healing (the heal mage - round 26:
//   instead of the names in the middle of her screen).
//
// It steps aside for the class / achievement / wardrobe menus, an achievement popup and the cutscenes (they use the
// same overlay - it comes back when they're done). !dc hotbar: off / on (for you).
// =============================================================================

DungeonCartoon.HotbarCfg <- {
    enabled  = true
    material = "dungeon_cartoon_materials/hotbar/"
    box      = [0.40, 0.816, 0.60, 0.905]   // on screen (0-1): x0, y0, x1, y1 - hotbar_render.py renders for it (round 27: half the size - the user: "way too large")
    width    = 1024.0                        // the bar picture: 1024 x 256...
    height   = 256.0
    slotX    = [74, 214, 354, 494, 634, 774, 922] // ...its slots' centres (b1: a 7th, smaller - SHIFT + R, the info board)...
    iconY    = 96                             // ...and the icons' middle
    every    = 0.1                            // how often each player's bar is brought up to date
    numHold  = 1.2                            // a number stays this long unless renewed (it is: when it changes, or just before it fades)
    channels = { rmb = 0, r = 1, third = 4 }  // game_text channels for the numbers (the third: Shift + E, else the passive / movement) - NOT 5: the charge bar's
    charHalf = 0.0055                         // half a digit's width on screen (0-1): a number is centred on its slot by its length
    numColor = "255 255 255"
    countColor = "255 220 90"
}
DC_Keep("HotbarOff", {})       // entindex -> true: they turned it off
DC_Keep("TextBusy", {})        // "<entindex>_<channel>" / "all_<channel>" -> until when ScreenText has something there

// The R powers a zombie's movement add-on gives (on R, not a movement key).
DungeonCartoon.HotbarRMoves <- { war_cry = true, bone_swap = true, play_dead = true, wing_leap = true }   // (round 47: the Balrog's wings)
// The movement add-ons' keys.
DungeonCartoon.HotbarMoveKeys <- { hover = "SPACE", feather_fall = "SPACE", ground_pound = "CTRL", momentum = "RUN",
                                   disengage = "S+SPACE", wings = "SPACE", flight = "SPACE", pole_vault = "CTRL+SPACE", scurry = "CTRL",   // (round 43i: Pole Vault is crouch + jump)
                                   shamble = "ALWAYS", eagle_lift = "SPACE", crescendo = "SPACE", wall_jump = "SPACE", sparkle_step = "SPACE" }   // (2026-12-10: Nightshade's dive, the Ninja's wall jump - Space in the air)   // (round 47: Gandalf's eagles - Space in the air; the user: "just space")   // (round 40: the Mummy's - nothing to press)   // (short: drawn big enough to read)
// Shift + E's name, by what the class does with it.
DungeonCartoon.HotbarEKeys <- { DruidShift = "Change Form", PaladinShield = "Divine Shield", EngineerPickup = "Pick Up", WraithPhase = "Phase", SpiderWeb = "Web Line",
                                MummyTomb = "Sarcophagus", WitchStarlight = "Starlight", SephLaser = "Laser",
                                GothCelerity = "Celerity", SpyDecoy = "Decoy", TurboSlide = "Slide",   // (2026-12-10: Nightshade's Shift + E is her song - the dive is her movement)
                                VampireBat = "Bat Form", NinjaSmoke = "Smoke Bomb", MagicalWhimsy = "Whimsy", MechDash = "Rocket Dash",
                                LoreWord = "Inspiring Word" }   // (2026-12-21: the Lorekeeper)   // (b1: the new heroes)   // (round 47: Sephiroth's Masamune Laser)   // (round 45: the Wand Witch - unlockclasses.nut)

// A class's six slots: [{ key, name, icon }] - icon: what hotbar_render.py draws (its own name for each ability).
function DungeonCartoon::HotbarSlots(role)
{
    local c = DungeonCartoon.Models[role]
    local none = { key = "", name = "", icon = "none" }
    local out = []
    // left click
    local heal = "healBolt" in c
    out.append({ key = "LMB", name = ("attackName" in c) ? c.attackName : "Attack",
                 icon = heal ? "heal_bolt" : (("attackIcon" in c) ? c.attackIcon : "lmb_" + (("attackType" in c) ? c.attackType : "melee")) })
    // right click
    out.append(("secondaryType" in c) ? { key = "RMB", name = ("secondaryName" in c) ? c.secondaryName : "Special", icon = c.secondaryType } : clone none)
    // Shift + E
    local e = clone none
    if ("commandKey" in c)
        e = { key = "SHIFT+E", name = (c.commandKey in DungeonCartoon.HotbarEKeys) ? DungeonCartoon.HotbarEKeys[c.commandKey] : "Command", icon = "e_" + c.commandKey.tolower() }
    else if ("blessings" in c)
        e = { key = "SHIFT+E", name = "Pick Blessing", icon = "e_blessing" }
    else if (("summon" in c) && ("orders" in c.summon))
        e = { key = "SHIFT+E", name = "Orders", icon = "e_orders" }
    else if (heal)
        e = { key = "SHIFT+E", name = "Heal / Harm", icon = "e_healmode" }
    out.append(e)
    // R
    local m = (("movement" in c) && c.movement != null && ("type" in c.movement)) ? c.movement : null
    local rMove = m != null && (m.type in DungeonCartoon.HotbarRMoves)
    if ("rAbility" in c)
        out.append({ key = "R", name = c.rName, icon = "r_" + c.rAbility })
    else if (rMove)
        out.append({ key = "R", name = ("movementName" in c) ? c.movementName : m.type, icon = m.type })
    else if (DungeonCartoon.RoleTeam(role) == DC_HUMAN_TEAM)
        out.append({ key = "R", name = "Firebomb", icon = "firebomb" })
    else
        out.append(clone none)
    // movement
    if (m != null && !rMove)
        out.append({ key = (m.type == "wings" && ("flaps" in m) && m.flaps == 0) ? "HOLD SPACE"   // (2026-12-10: the Vampire's glide only)
                           : (m.type == "wings" && ("flaps" in m)) ? "SPACE x" + (m.flaps + 1)   // (round 47: the Avian's triple jump)
                           : (m.type in DungeonCartoon.HotbarMoveKeys) ? DungeonCartoon.HotbarMoveKeys[m.type] : "MOVE",
                     name = ("movementName" in c) ? c.movementName : m.type, icon = m.type })
    else if (("doubleJump" in c) && c.doubleJump)
        out.append({ key = "SPACE x2", name = ("movementName" in c) ? c.movementName : "Double Jump", icon = "double_jump" })
    else
        out.append(clone none)
    // passive
    local pt = (("passive" in c) && c.passive != null && ("type" in c.passive)) ? c.passive.type
             : ("passiveName" in c) ? "p_" + DungeonCartoon.HotbarId(c.passiveName) : "passive"
    out.append(("passiveName" in c) ? { key = "PASSIVE", name = c.passiveName, icon = pt } : clone none)
    // (b1 - the user: "this button should be displayed on the hotbar as well") the info board's key - every class
    out.append({ key = "SHIFT+R", name = "Class Info", icon = "info" })
    // (the bar has room for a short name: "Spear (Guard: stab ...)" -> "Spear")
    foreach (s in out)
    {
        local i = s.name.find(" (")
        if (i != null)
            s.name = s.name.slice(0, i)
    }
    return out
}

// "Aerial Ace" -> "aerial_ace" (an icon's name)
function DungeonCartoon::HotbarId(name)
{
    local out = ""
    foreach (ch in name.tolower())
        out += (ch >= 'a' && ch <= 'z') ? ch.tochar() : "_"
    return out
}

// Seconds until each slot is ready (0: ready / nothing to wait for), and the counts: { rmb, e, r, move, count, countSlot }
function DungeonCartoon::HotbarState(data, now)
{
    local c  = data.cfg
    local st = { rmb = 0.0, e = 0.0, r = 0.0, move = 0.0, count = null, countSlot = -1, moveCount = null, rCount = null }
    local left = function(at) { return (at > now) ? at - now : 0.0 }
    if ("secondaryType" in c)
        st.rmb = left(data.nextSecondaryTime)
    // Shift + E
    if ("commandKey" in c)
    {
        if (c.commandKey == "PaladinShield")
            st.e = left(DungeonCartoon.PaladinReady(data, "e"))
        else if (c.commandKey == "DruidShift" && ("druidAt" in data))
            st.e = left(data.druidAt)
        else if (c.commandKey == "SpiderWeb" && (data.userid in DungeonCartoon.SpiderWebAt))
            st.e = left(DungeonCartoon.SpiderWebAt[data.userid])   // (round 46: the Spider's Web Line)
        else if (c.commandKey == "WraithPhase" && (data.userid in DungeonCartoon.WraithAt))
            st.e = left(DungeonCartoon.WraithAt[data.userid])
        else if (c.commandKey == "MummyTomb" && (data.userid in DungeonCartoon.MummyAt))
            st.e = left(DungeonCartoon.MummyAt[data.userid])
        else if (c.commandKey == "SephLaser" && (data.userid in DungeonCartoon.SephLaserAt))
            st.e = left(DungeonCartoon.SephLaserAt[data.userid])   // (round 47: Sephiroth's laser)
        else if (c.commandKey == "WitchStarlight" && ("WitchReady" in DungeonCartoon))
            st.e = left(DungeonCartoon.WitchReady(data, "e"))   // (round 47 - the user: the Wand Witch's cooldowns weren't shown)
        else if (("s7" in c) && ("S7At" in DungeonCartoon) && (data.userid in DungeonCartoon.S7At))
            st.e = left(DungeonCartoon.S7At[data.userid].e)   // (b1: Nightshade / the Spy / Ultra Turbo Hero Man)
    }
    // R
    local m = (("movement" in c) && c.movement != null && ("type" in c.movement)) ? c.movement : null
    local rMove = m != null && (m.type in DungeonCartoon.HotbarRMoves)
    if ("rAbility" in c)
    {
        if (c.rAbility == "holy_font" && ("fontReadyAt" in data))
            st.r = left(data.fontReadyAt)
        else if (c.rAbility == "bloom" && (data.userid in DungeonCartoon.DruidBloomAt))
            st.r = left(DungeonCartoon.DruidBloomAt[data.userid])
        else if (c.rAbility == "lay_on_hands")
            st.r = left(DungeonCartoon.PaladinReady(data, "r"))
        else if (c.rAbility == "teleporter" && (data.userid in DungeonCartoon.TeleReadyAt) && !(data.player.entindex() in DungeonCartoon.Teleporters))
            st.r = left(DungeonCartoon.TeleReadyAt[data.userid])   // (round 40: the Engineer's)
        else if (c.rAbility == "clown_bomb" && ("ClownBombAt" in DungeonCartoon) && (data.userid in DungeonCartoon.ClownBombAt))
            st.r = left(DungeonCartoon.ClownBombAt[data.userid])   // (round 47: the Clown's)
        else if (c.rAbility == "emp" && ("EmpAt" in DungeonCartoon) && (data.userid in DungeonCartoon.EmpAt))
            st.r = left(DungeonCartoon.EmpAt[data.userid])   // (round 47: 4GTN's EMP Burst)
        else if (c.rAbility == "sparkle_burst" && ("WitchReady" in DungeonCartoon))
            st.r = left(DungeonCartoon.WitchReady(data, "r"))   // (round 47: the Wand Witch's Sparkle Burst)
        else if (("s7" in c) && ("S7At" in DungeonCartoon) && (data.userid in DungeonCartoon.S7At))
            st.r = left(DungeonCartoon.S7At[data.userid].r)   // (b1)
    }
    else if (rMove)
        st.r = ("moveReadyAt" in data) ? left(data.moveReadyAt) : 0.0
    else if (data.team == DC_HUMAN_TEAM && ("FirebombTick" in DungeonCartoon))
    {
        if (!("fbCharges" in data))
            DungeonCartoon.FirebombTick(data, now)   // (round 47: a fresh record's count - the bar showed R lit, no count, till a throw)
        if (data.fbCharges > 0)
            st.rCount = data.fbCharges   // (round 47: its own - the passive slot's count is st.count)
        else
            st.r = 0.01   // (none left: just dimmed - round 35, the user: no "0", no countdown)
    }
    // movement
    if (m != null && !rMove)
    {
        if (m.type == "hover" && ("hoverReadyAt" in data))
            st.move = left(data.hoverReadyAt)
        else if (m.type == "flight" && (data.userid in DungeonCartoon.FlightReadyAt) && !(("flySession" in data) && data.flySession))
            st.move = left(DungeonCartoon.FlightReadyAt[data.userid])
        else if ("moveReadyAt" in data)
            st.move = left(data.moveReadyAt)
        // (round 47 - the user: "avian can triple jump but the hotbar is not representing it") the jumps left on the
        // movement slot: the ground jump + the flaps - x3 standing, x2 / x1 / x0 in the air
        if (m.type == "wings" && ("flaps" in m) && data.player != null && data.player.IsValid())
        {
            local ground = (data.player.GetFlags() & FL_ONGROUND) != 0
            st.moveCount = ground ? m.flaps + 1 : (("flapsLeft" in data) ? data.flapsLeft : m.flaps)
        }
    }
    // the Blessed Aura: how many it's healing (passives.nut)
    if (st.count == null && ("auraCount" in data) && data.auraCount > 0 && ("auraCountAt" in data) && now - data.auraCountAt < 1.5)
    {
        st.count = data.auraCount
        st.countSlot = 5
    }
    // (round 47) 4GTN's Blade Rhythm: its stacks on the passive slot
    if (st.count == null && ("rhythm" in data.cfg) && ("rhyN" in data) && data.rhyN > 0 && now - data.rhyAt <= data.cfg.rhythm.window)
    {
        st.count = data.rhyN
        st.countSlot = 5
    }
    // (2026-12-11) Nightshade's Power Chord on the passive slot: casts toward it (x1, x2) - x3 when it's ready
    if (st.count == null && ("powerChord" in data.cfg) && ("GothChordReady" in DungeonCartoon))
    {
        local n = DungeonCartoon.GothChordReady(data) ? data.cfg.powerChord.every : (("chordN" in data) ? data.chordN : 0)
        if (n > 0)
        {
            st.count = n
            st.countSlot = 5
        }
    }
    // (b1) Ultra Turbo Hero Man's Energy Tank: hits toward the next tank on the passive slot
    if (st.count == null && ("eTank" in data.cfg) && ("eTankN" in data) && data.eTankN > 0)
    {
        st.count = data.eTankN
        st.countSlot = 5
    }
    return st
}

// Which slots are dark: bit 0 right click, 1 Shift + E, 2 R, 3 movement.
function DungeonCartoon::HotbarMask(st)
{
    return ((st.rmb > 0.0) ? 1 : 0) | ((st.e > 0.0) ? 2 : 0) | ((st.r > 0.0) ? 4 : 0) | ((st.move > 0.0) ? 8 : 0)
}

// Does something else own their overlay right now (a menu, an achievement popup)? (A cutscene doesn't - HotbarUpdate takes it off then.)
function DungeonCartoon::HotbarYields(p, data)
{
    if (("MenuOpenFor" in DungeonCartoon) && DungeonCartoon.MenuOpenFor(p))
        return true
    local idx = DungeonCartoon.IdxOf(p)   // (round 49: IdxOf)
    if (("LetterboxFor" in DungeonCartoon) && (idx in DungeonCartoon.LetterboxFor))
        return true   // (round 42: a cutscene's bars are there - cutscene.nut)
    if (("InfoOpen" in DungeonCartoon) && (idx in DungeonCartoon.InfoOpen))
        return true   // (b1: their class's info board - Shift + R, classes.nut)
    return ("AchPopups" in DungeonCartoon) && (idx in DungeonCartoon.AchPopups) && DungeonCartoon.AchPopups[idx].showing != null
}

// (core.nut's shared think) everyone's bar, every HotbarCfg.every seconds.
DC_EveryRound(function() { DungeonCartoon.HotbarAt <- 0.0 })
DC_EveryRound(function() { DungeonCartoon.HotbarNums <- {} })   // entindex -> { channel -> { txt, slot, at } }: the numbers on each player's screen
function DungeonCartoon::HotbarThink(now)
{
    local hc = DungeonCartoon.HotbarCfg
    if (now < DungeonCartoon.HotbarAt && DungeonCartoon.HotbarAt - now <= hc.every)
        return   // (a clock that went back - a fresh map - doesn't stall it)
    DungeonCartoon.HotbarAt = now + hc.every
    if (("InfoOpen" in DungeonCartoon) && DungeonCartoon.InfoOpen.len() > 0)
    {
        try { DungeonCartoon.InfoBoardThink(now) }   // (b1: the info boards - classes.nut)
        catch (e) { printl("[DC] info board: " + e) }
    }
    foreach (idx, d in DungeonCartoon.Players)
    {
        local p = d.player
        if (p == null || !p.IsValid() || DungeonCartoon.IsBot(p) || p.entindex() != idx)
            continue   // (round 47: and not a stale record - not its player's own)
        try { DungeonCartoon.HotbarUpdate(p, d, now) }
        catch (e) { printl("[DC] hotbar: " + e) }
        if ("GoldHudTick" in DungeonCartoon)
        {
            try { DungeonCartoon.GoldHudTick(p, d, now) }   // (2026-12-21: the gold display - achievements.nut)
            catch (e) { printl("[DC] gold hud: " + e) }
        }
    }
}

function DungeonCartoon::HotbarUpdate(p, d, now)
{
    local hc = DungeonCartoon.HotbarCfg
    if (!("hbMat" in d))
        d.hbMat <- null
    // (what's on their screen is the PLAYER's, not this record's: an infection, a class change or a respawn builds a new
    // record - with its own empty table the numbers already up were never taken off, and lingered)
    local idx = DungeonCartoon.IdxOf(p)   // (round 49: its slot from the snapshot's map)
    if (!(idx in DungeonCartoon.HotbarNums))
        DungeonCartoon.HotbarNums[idx] <- {}
    d.hbNums <- DungeonCartoon.HotbarNums[idx]
    local want = hc.enabled && !(idx in DungeonCartoon.HotbarOff) && p.IsAlive() && !d.dying
                 && (d.team == DC_HUMAN_TEAM || d.team == DC_ZOMBIE_TEAM) && (d.role in DungeonCartoon.Models)
                 && !(("CutsceneOn" in DungeonCartoon) && DungeonCartoon.CutsceneOn)   // (round 30: hidden during cutscenes - they don't use this overlay, so it's taken off, not just left alone)
    if (!want || DungeonCartoon.HotbarYields(p, d))
    {
        // (a menu / popup / cutscene put its own picture there - only take ours off when it's simply not wanted)
        if (!want && d.hbMat != null && !DungeonCartoon.HotbarYields(p, d))
            p.SetScriptOverlayMaterial("")
        if (!want)
            foreach (ch in [hc.channels.rmb, hc.channels.r, hc.channels.third])
                DungeonCartoon.HotbarNumber(p, d, now, ch, 0, 0.0, null)   // (its numbers off with it)
        d.hbMat = null
        return
    }
    local st  = DungeonCartoon.HotbarState(d, now)
    local mat = hc.material + d.role + "_" + DungeonCartoon.HotbarMask(st)
    p.SetScriptOverlayMaterial(mat)   // (every time: something may have taken it off - the same name sends nothing new)
    d.hbMat = mat
    // the numbers: right click, R, and one more (Shift + E, else the count, else movement)
    DungeonCartoon.HotbarNumber(p, d, now, hc.channels.rmb, 1, st.rmb, null)
    if (st.rCount != null || ("fbCharges" in d && st.r > 0.0 && st.r < 0.5))
        DungeonCartoon.HotbarNumber(p, d, now, hc.channels.r, 3, (st.r > 0.0 && st.r < 0.5) ? 0.0 : st.r, st.rCount)
    else
        DungeonCartoon.HotbarNumber(p, d, now, hc.channels.r, 3, st.r, null)
    if (st.e > 0.0)
        DungeonCartoon.HotbarNumber(p, d, now, hc.channels.third, 2, st.e, null)
    else if (st.countSlot == 5)
        DungeonCartoon.HotbarNumber(p, d, now, hc.channels.third, 5, 0.0, st.count)
    else
        DungeonCartoon.HotbarNumber(p, d, now, hc.channels.third, 4, st.move, st.moveCount)   // (round 47: the Avian's jumps left)
}

// One slot's number on its channel: the whole seconds left (from 1 up), or a count; nothing when there's neither.
function DungeonCartoon::HotbarNumber(p, d, now, ch, slot, secs, count)
{
    // (round 28 - the in-game "SCRIPT PERF WARNING"s: sent only when the number changes - or just before it would fade -
    // not ten times a second; and only the settings that changed. The texts: "1".."N" seconds, "x0".."x9" - a small,
    // fixed set the string pool sees once each.)
    local hc  = DungeonCartoon.HotbarCfg
    local busy = DungeonCartoon.TextBusy
    local k1 = DungeonCartoon.IdxOf(p) + "_" + ch, k2 = "all_" + ch   // (round 49: IdxOf)
    if ((k1 in busy && now < busy[k1] && busy[k1] - now < 30.0) || (k2 in busy && now < busy[k2] && busy[k2] - now < 30.0))
    {
        // (something else is on that channel for them - a time far ahead is a clock that went back: stale. It took our
        // number off their screen: forget what we sent, so it goes back up the moment the channel is free)
        if (ch in d.hbNums)
            delete d.hbNums[ch]
        return
    }
    local txt = null, color = hc.numColor
    if (secs >= 1.0)
        txt = (secs + 0.99).tointeger().tostring()
    else if (count != null)
    {
        txt = "x" + count
        color = hc.countColor
    }
    local last = (ch in d.hbNums) ? d.hbNums[ch] : null
    if (txt == null)
    {
        if (last == null || last.txt == " ")
            return
        txt = " "   // (just ready: the old number off at once)
    }
    else if (last != null && last.txt == txt && last.slot == slot && now - last.at < hc.numHold - 0.25)
        return
    d.hbNums[ch] <- { txt = txt, slot = slot, at = now }
    local e = (ch in DungeonCartoon.HotbarTexts) ? DungeonCartoon.HotbarTexts[ch] : null
    if (e == null || !e.IsValid())
    {
        local b = hc.box
        e = SpawnEntityFromTable("game_text", { targetname = "dc_hotbar_text_" + ch, channel = ch, message = " " })
        if (e == null)
            return
        // (the settings that never change: once, when it's made)
        e.KeyValueFromInt("channel", ch)
        e.KeyValueFromFloat("y", b[1] + hc.iconY / hc.height * (b[3] - b[1]) - 0.016)
        e.KeyValueFromFloat("holdtime", hc.numHold)
        e.KeyValueFromFloat("fadein", 0.0)
        e.KeyValueFromFloat("fadeout", 0.1)
        e.KeyValueFromFloat("fxtime", 0.25)
        e.KeyValueFromInt("effect", 0)
        e.KeyValueFromInt("spawnflags", 0)
        DungeonCartoon.HotbarTexts[ch] <- e
        DungeonCartoon.HotbarTextSet[ch] <- { txt = null, color = null, x = -1.0 }
    }
    local st = DungeonCartoon.HotbarTextSet[ch]
    local b  = hc.box
    local x  = b[0] + hc.slotX[slot] / hc.width * (b[2] - b[0]) - hc.charHalf * txt.len()   // (centred for its own length: one place for every one-digit number, one for every two-digit one - the user: "When single digit it goes to the left instead of center")
    if (st.txt != txt && (!("PoolOk" in DungeonCartoon) || DungeonCartoon.PoolOk(txt)))   // (round 47: the string pool's budget)
    {
        e.KeyValueFromString("message", txt)
        st.txt = txt
    }
    if (st.color != color)
    {
        e.KeyValueFromString("color", color)
        e.KeyValueFromString("color2", color)
        st.color = color
    }
    if (st.x != x)
    {
        e.KeyValueFromFloat("x", x)
        st.x = x
    }
    e.AcceptInput("Display", "", p, p)
}
DC_Keep("HotbarTextSet", {})
DC_Keep("HotbarTexts", {})

// !dc hotbar
function DungeonCartoon::HotbarToggle(p)
{
    local idx = p.entindex()
    if (idx in DungeonCartoon.HotbarOff)
    {
        delete DungeonCartoon.HotbarOff[idx]
        DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x0766FF66Hotbar ON.")
    }
    else
    {
        DungeonCartoon.HotbarOff[idx] <- true
        DungeonCartoon.Print(p, DC_PRINT_CHAT, "\x07FF6666Hotbar OFF. \x07AAAAAA(!dc hotbar to bring it back)")
    }
}

// Every class's bar and its 16 darkened versions, for the renderer (dump_hotbar.nut)
function DungeonCartoon::HotbarMaterials()
{
    local out = []
    foreach (role, c in DungeonCartoon.Models)
        if (("model" in c) && (DungeonCartoon.RoleTeam(role) == DC_HUMAN_TEAM || DungeonCartoon.RoleTeam(role) == DC_ZOMBIE_TEAM))
            for (local n = 0; n < 16; n++)
                out.append(DungeonCartoon.HotbarCfg.material + role + "_" + n)
    return out
}
