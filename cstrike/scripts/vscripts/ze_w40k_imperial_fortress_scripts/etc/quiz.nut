IncludeScript("ze_w40k_imperial_fortress_scripts/common.nut");
IncludeScript("ze_w40k_imperial_fortress_scripts/etc/quiz_questions.nut");

// -----------------------------------------------------------------------
// Lore quiz — a chat minigame that runs every round.
//
// Included by main.nut (so `self` is main_script). Every round:
//   - FIRST_QUESTION_DELAY after round start the first question is announced,
//     then asked ANNOUNCE_LEAD seconds later.
//   - Players type their answer in chat; the first correct answer wins a
//     percentage of the EXP needed for the winner's next level (by difficulty).
//   - After ANSWER_TIME without a winner the answer is revealed.
//   - BREAK_TIME later the next question is announced, up to
//     QUESTIONS_PER_ROUND per round.
// Anyone in a team can win. Living Humans get the EXP right away; Zombies and
// dead players bank it, and their level bonus applies the next time they
// spawn as a Human.
//
// Chat answers arrive through the player_say event in main.nut, which calls
// ::WARCRAFTQuizOnChat(player, text).
// -----------------------------------------------------------------------

local FIRST_QUESTION_DELAY = 30.0;
local ANNOUNCE_LEAD        = 5.0;   // "next question" warning before each question
local ANSWER_TIME          = 30.0;
local BREAK_TIME           = 60.0;  // after a question ends, before the next announcement
local QUESTIONS_PER_ROUND  = 250;
local GUESS_COOLDOWN       = 1.0;   // seconds between counted guesses per player

// Order = order of the weighted pick; weight = how often the difficulty is picked.
local DIFFICULTIES = [
    { id = "easy",       name = "Easy",       color = "\x0788FF88", pct = 50, weight = 35 },
    { id = "medium",     name = "Medium",     color = "\x07FFFF66", pct = 55, weight = 30 },
    { id = "hard",       name = "Hard",       color = "\x07FFAA44", pct = 60, weight = 20 },
    { id = "very_hard",  name = "Very Hard",  color = "\x07FF5555", pct = 70, weight = 10 },
    { id = "impossible", name = "Impossible", color = "\x07CC66FF", pct = 85, weight = 5  }
];

local QUIZ_TAG   = "\x07FFD700[Lore Quiz] ";
local TEXT_WHITE = "\x07FFFFFF";
local TEXT_GREEN = "\x0700FF00";

local QUIZ_HOST = self;

// Questions already asked (by index), kept across rounds so they don't repeat
// until every question of that difficulty has been asked.
if (!("WARCRAFT_QUIZ_USED" in getroottable()))
    ::WARCRAFT_QUIZ_USED <- {};
// Bumped every round; delayed calls from an older round see a different token and stop.
if (!("WARCRAFT_QUIZ_TOKEN" in getroottable()))
    ::WARCRAFT_QUIZ_TOKEN <- 0;
::WARCRAFT_QUIZ_TOKEN++;

::WARCRAFT_QUIZ <- {
    token      = ::WARCRAFT_QUIZ_TOKEN,
    asked      = 0,
    pending    = null,   // index of the announced question
    current    = null,   // index of the open question (null = nobody can answer)
    askId      = 0,
    lastGuess  = {}      // entindex -> Time() of the last counted guess
};

// -----------------------------------------------------------------------
// Answer matching
// -----------------------------------------------------------------------

// Lowercase, drop a leading "the", keep only letters and digits, and collapse
// repeated letters ("Waaagh" == "Waagh", "Lion El'Jonson" == "lion eljonson").
local NormalizeAnswer = function(text) {
    local s = strip(text.tolower());
    if (s.len() > 4 && s.slice(0, 4) == "the ")
        s = s.slice(4);
    local out = "";
    local last = 0;
    foreach (c in s) {
        local isLetter = c >= 'a' && c <= 'z';
        local isDigit = c >= '0' && c <= '9';
        if (!isLetter && !isDigit)
            continue;
        if (isLetter && c == last)
            continue;
        out += c.tochar();
        last = c;
    }
    return out;
};

// Normalized answers per question, built once.
local normalizedAnswers = [];
foreach (question in ::WARCRAFT_QUIZ_QUESTIONS) {
    local list = [];
    foreach (answer in question.a)
        list.append(NormalizeAnswer(answer));
    normalizedAnswers.append(list);
}

local IsCorrect = function(index, text) {
    local guess = NormalizeAnswer(text);
    if (guess == "")
        return false;
    foreach (answer in normalizedAnswers[index]) {
        if (guess == answer)
            return true;
    }
    return false;
};

// -----------------------------------------------------------------------
// Helpers
// -----------------------------------------------------------------------

local GetDifficulty = function(id) {
    foreach (d in DIFFICULTIES) {
        if (d.id == id)
            return d;
    }
    return DIFFICULTIES[0];
};

local GetName = function(p) {
    local name = "Someone";
    try { name = NetProps.GetPropString(p, "m_szNetname"); } catch (e) {}
    return name;
};

local Say = function(text) {
    ClientPrint(null, WARCRAFT_CONST.HUD_PRINTTALK, text);
};

local Schedule = function(code, delay) {
    EntFireByHandle(QUIZ_HOST, "RunScriptCode", code, delay, null, null);
};

// A random unasked question of a weighted-random difficulty.
local PickQuestion = function() {
    local total = 0;
    foreach (d in DIFFICULTIES)
        total += d.weight;
    local roll = RandomInt(1, total);
    local diff = DIFFICULTIES[0];
    foreach (d in DIFFICULTIES) {
        roll -= d.weight;
        if (roll <= 0) {
            diff = d;
            break;
        }
    }

    local all = [];
    local fresh = [];
    foreach (i, question in ::WARCRAFT_QUIZ_QUESTIONS) {
        if (question.d != diff.id)
            continue;
        all.append(i);
        if (!(i in ::WARCRAFT_QUIZ_USED))
            fresh.append(i);
    }
    if (all.len() == 0)
        return RandomInt(0, ::WARCRAFT_QUIZ_QUESTIONS.len() - 1);
    if (fresh.len() == 0) {
        // Every question of this difficulty was asked: start over for it.
        foreach (i in all)
            delete ::WARCRAFT_QUIZ_USED[i];
        fresh = all;
    }
    return fresh[RandomInt(0, fresh.len() - 1)];
};

// Gives quiz EXP. Living Humans go through the normal EXP system (level-up
// message, HP, sound); everyone else banks it for their next life as a Human.
local AwardQuizExp = function(player, amount) {
    if (WARCRAFTIsAlivePlayer(player) && player.GetTeam() == WARCRAFT_TEAM.CT) {
        ::WARCRAFTAwardExp(player, amount, false);
        return;
    }
    local idx = player.GetEntityIndex();
    if (!(idx in ::WARCRAFT_PLAYER_EXP))   ::WARCRAFT_PLAYER_EXP[idx] <- 0;
    if (!(idx in ::WARCRAFT_PLAYER_LEVEL)) ::WARCRAFT_PLAYER_LEVEL[idx] <- 0;
    ::WARCRAFT_PLAYER_EXP[idx] += amount;
    while (::WARCRAFT_PLAYER_EXP[idx] >= ::WARCRAFTGetExpThreshold(::WARCRAFT_PLAYER_LEVEL[idx])) {
        ::WARCRAFT_PLAYER_EXP[idx] -= ::WARCRAFTGetExpThreshold(::WARCRAFT_PLAYER_LEVEL[idx]);
        ::WARCRAFT_PLAYER_LEVEL[idx]++;
        ClientPrint(player, WARCRAFT_CONST.HUD_PRINTTALK,
            "\x07FFD700[LEVEL UP] \x07FFFF00Level " + ::WARCRAFT_PLAYER_LEVEL[idx] + "! "
            + TEXT_WHITE + "The bonus applies when you next spawn as a Human.");
    }
    ClientPrint(player, WARCRAFT_CONST.HUD_PRINTTALK,
        "\x0700FF00[EXP] \x07AAFFAA+" + amount + "  (" + ::WARCRAFT_PLAYER_EXP[idx] + "/"
        + ::WARCRAFTGetExpThreshold(::WARCRAFT_PLAYER_LEVEL[idx]) + ")");
};

local ScheduleNextQuestion = function() {
    local s = ::WARCRAFT_QUIZ;
    if (s.asked < QUESTIONS_PER_ROUND)
        Schedule("::WARCRAFTQuizAnnounce(" + s.token + ")", BREAK_TIME);
};

// -----------------------------------------------------------------------
// Flow (delayed calls on main_script)
// -----------------------------------------------------------------------

::WARCRAFTQuizAnnounce <- function(token) {
    local s = ::WARCRAFT_QUIZ;
    if (token != s.token)
        return;
    s.pending = PickQuestion();
    local diff = GetDifficulty(::WARCRAFT_QUIZ_QUESTIONS[s.pending].d);
    Say(QUIZ_TAG + TEXT_WHITE + "Next question in " + ANNOUNCE_LEAD.tointeger() + " seconds! Difficulty: "
        + diff.color + diff.name + TEXT_WHITE + " - the first correct answer wins "
        + TEXT_GREEN + diff.pct + "% EXP" + TEXT_WHITE + ".");
    Schedule("::WARCRAFTQuizAsk(" + token + ")", ANNOUNCE_LEAD);
};

::WARCRAFTQuizAsk <- function(token) {
    local s = ::WARCRAFT_QUIZ;
    if (token != s.token || s.pending == null)
        return;
    s.current = s.pending;
    s.pending = null;
    s.asked++;
    s.askId++;
    s.lastGuess = {};
    ::WARCRAFT_QUIZ_USED[s.current] <- true;

    local question = ::WARCRAFT_QUIZ_QUESTIONS[s.current];
    local diff = GetDifficulty(question.d);
    Say(QUIZ_TAG + diff.color + "(" + diff.name + ") " + TEXT_WHITE + question.q);
    Say(QUIZ_TAG + TEXT_WHITE + "Type your answer in chat - " + ANSWER_TIME.tointeger() + " seconds!");
    Schedule("::WARCRAFTQuizTimeout(" + token + ", " + s.askId + ")", ANSWER_TIME);
};

::WARCRAFTQuizTimeout <- function(token, askId) {
    local s = ::WARCRAFT_QUIZ;
    if (token != s.token || askId != s.askId || s.current == null)
        return;
    local answer = ::WARCRAFT_QUIZ_QUESTIONS[s.current].a[0];
    s.current = null;
    Say(QUIZ_TAG + TEXT_WHITE + "Time's up! Nobody knew it. The answer was: " + TEXT_GREEN + answer);
    ScheduleNextQuestion();
};

// Called by the player_say event in main.nut.
::WARCRAFTQuizOnChat <- function(player, text) {
    local s = ::WARCRAFT_QUIZ;
    if (s == null || s.current == null || text == null || text == "")
        return;
    if (!WARCRAFTIsValidEntity(player) || player.GetTeam() < WARCRAFT_TEAM.TERRORIST)
        return; // spectators can't play
    local first = text.slice(0, 1);
    if (first == "!" || first == "/")
        return; // chat commands

    // Throttle guessing so a quick list of answers in a row doesn't help.
    local now = Time();
    local idx = player.GetEntityIndex();
    if (idx in s.lastGuess && now - s.lastGuess[idx] < GUESS_COOLDOWN)
        return;
    s.lastGuess[idx] <- now;

    if (!IsCorrect(s.current, text))
        return;

    local question = ::WARCRAFT_QUIZ_QUESTIONS[s.current];
    local diff = GetDifficulty(question.d);
    s.current = null;

    local level = (idx in ::WARCRAFT_PLAYER_LEVEL) ? ::WARCRAFT_PLAYER_LEVEL[idx] : 0;
    local amount = WARCRAFTMaxValue(1, (::WARCRAFTGetExpThreshold(level) * diff.pct / 100.0).tointeger());

    // Kept short: chat messages over ~255 bytes are rejected.
    Say(QUIZ_TAG + "\x0799CCFF" + GetName(player) + TEXT_WHITE + " got it: " + TEXT_GREEN + question.a[0]
        + TEXT_WHITE + "! Reward: " + TEXT_GREEN + "+" + amount + " EXP " + TEXT_WHITE + "("
        + diff.color + diff.name + TEXT_WHITE + ", " + diff.pct + "%)");
    AwardQuizExp(player, amount);
    ScheduleNextQuestion();
};

// Start this round's quiz.
Schedule("::WARCRAFTQuizAnnounce(" + ::WARCRAFT_QUIZ.token + ")", FIRST_QUESTION_DELAY);
