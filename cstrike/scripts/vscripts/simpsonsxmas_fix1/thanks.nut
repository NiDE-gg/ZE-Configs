// Special thanks in the chat every 5 seconds, in different versions and languages.
// logic_timer "thanks_timer" (every 5 s) -> !self RunScriptCode ThanksNext()
//
// Names = namelist.nut + everyone who is on the server when a new round of names starts.
// Every name comes once, in a random order; after all of them were shown the order is shuffled again
// (and the new order doesn't start with the name that was just shown). The order goes on across rounds.
// Each message gets a random version (thanks / soloing / leading / materials / sounds / testing / stage / map) and a
// random language, never the same version+language twice in a row.

// The names come from namelist.nut (same folder): one name per line - see that file.
THANKS_LIST <- "";
IncludeScript("simpsonsxmas/namelist", this);        // read again every round, so a changed list works from the next round

THANKS_INCLUDE_PLAYERS <- true;      // false = only the list above
THANKS_PLAYER_KINDS <- ["thanks", "solo", "lead", "testing"];      // versions for names taken from the server
THANKS_LANGUAGES <- ["en", "es", "fr", "de", "ru", "pl", "zh", "he", "ar"];   // "he" and "ar" are stored in drawing order (read right to left in game)   // take one out to turn it off

THANKS_TEXTS <- {
	en = {
		thanks    = "Special thanks to {N}",
		solo      = "Special thanks to {N} for soloing",
		lead      = "Special thanks to {N} for leading",
		materials = "Special thanks to {N} for the materials",
		sounds    = "Special thanks to {N} for the sounds",
		testing   = "Special thanks to {N} for testing",
		stage     = "Thank you {N} for the stage",
		map       = "Thanks {N} for the map"
	},
	es = {
		thanks    = "Agradecimiento especial a {N}",
		solo      = "Agradecimiento especial a {N} por el solo",
		lead      = "Agradecimiento especial a {N} por liderar",
		materials = "Agradecimiento especial a {N} por las texturas",
		sounds    = "Agradecimiento especial a {N} por los sonidos",
		testing   = "Agradecimiento especial a {N} por las pruebas",
		stage     = "Gracias a {N} por la fase",
		map       = "Gracias a {N} por el mapa"
	},
	fr = {
		thanks    = "Un merci spécial à {N}",
		solo      = "Un merci spécial à {N} pour son solo",
		lead      = "Un merci spécial à {N} pour avoir mené l'équipe",
		materials = "Un merci spécial à {N} pour les textures",
		sounds    = "Un merci spécial à {N} pour les sons",
		testing   = "Un merci spécial à {N} pour les tests",
		stage     = "Merci à {N} pour le stage",
		map       = "Merci à {N} pour la map"
	},
	de = {
		thanks    = "Besonderer Dank an {N}",
		solo      = "Besonderer Dank an {N} fürs Solo",
		lead      = "Besonderer Dank an {N} fürs Anführen",
		materials = "Besonderer Dank an {N} für die Texturen",
		sounds    = "Besonderer Dank an {N} für die Sounds",
		testing   = "Besonderer Dank an {N} fürs Testen",
		stage     = "Danke an {N} für die Stage",
		map       = "Danke an {N} für die Map"
	},
	ru = {
		thanks    = "Отдельное спасибо {N}",
		solo      = "Отдельное спасибо {N} за соло",
		lead      = "Отдельное спасибо {N} за лидерство",
		materials = "Отдельное спасибо {N} за текстуры",
		sounds    = "Отдельное спасибо {N} за звуки",
		testing   = "Отдельное спасибо {N} за тестирование",
		stage     = "Спасибо {N} за этап",
		map       = "Спасибо {N} за карту"
	},
	pl = {
		thanks    = "Specjalne podziękowania dla {N}",
		solo      = "Specjalne podziękowania dla {N} za solo",
		lead      = "Specjalne podziękowania dla {N} za prowadzenie",
		materials = "Specjalne podziękowania dla {N} za tekstury",
		sounds    = "Specjalne podziękowania dla {N} za dźwięki",
		testing   = "Specjalne podziękowania dla {N} za testowanie",
		stage     = "Dzięki dla {N} za etap",
		map       = "Dzięki dla {N} za mapę"
	},
	zh = {
		thanks    = "特别感谢 {N}",
		solo      = "特别感谢 {N} 单刷通关",
		lead      = "特别感谢 {N} 的指挥",
		materials = "特别感谢 {N} 提供的材质",
		sounds    = "特别感谢 {N} 提供的音效",
		testing   = "特别感谢 {N} 的测试",
		stage     = "感谢 {N} 制作的关卡",
		map       = "感谢 {N} 制作的地图"
	},
	he = {
		thanks    = "{N}-ל תדחוימ הדות",
		solo      = "ולוסה לע {N}-ל תדחוימ הדות",
		lead      = "הלבוהה לע {N}-ל תדחוימ הדות",
		materials = "תורוטסקטה לע {N}-ל תדחוימ הדות",
		sounds    = "םילילצה לע {N}-ל תדחוימ הדות",
		testing   = "תוקידבה לע {N}-ל תדחוימ הדות",
		stage     = "בלשה לע {N}-ל הדות",
		map       = "הפמה לע {N}-ל הדות"
	},
	ar = {   // joined letter forms + drawing order (like he)
		thanks    = "{N} ـﻟ ﺹﺎﺧ ﺮﻜﺷ",
		solo      = "ﻱﺩﺮﻔﻟﺍ ﺐﻌﻠﻟﺍ ﻰﻠﻋ {N} ـﻟ ﺹﺎﺧ ﺮﻜﺷ",
		lead      = "ﺓﺩﺎﻴﻘﻟﺍ ﻰﻠﻋ {N} ـﻟ ﺹﺎﺧ ﺮﻜﺷ",
		materials = "ﺕﺎﻣﺎﺨﻟﺍ ﻰﻠﻋ {N} ـﻟ ﺹﺎﺧ ﺮﻜﺷ",
		sounds    = "ﺕﺍﻮﺻﻷﺍ ﻰﻠﻋ {N} ـﻟ ﺹﺎﺧ ﺮﻜﺷ",
		testing   = "ﺭﺎﺒﺘﺧﻻﺍ ﻰﻠﻋ {N} ـﻟ ﺹﺎﺧ ﺮﻜﺷ",
		stage     = "ﺔﻠﺣﺮﻤﻟﺍ ﻰﻠﻋ {N} ـﻟ ﺍﺮﻜﺷ",
		map       = "ﺔﻄﻳﺮﺨﻟﺍ ﻰﻠﻋ {N} ـﻟ ﺍﺮﻜﺷ"
	}
};

if (!("ThanksQueue" in getroottable()))
	::ThanksQueue <- [];
if (!("ThanksLast" in getroottable()))
	::ThanksLast <- "";
if (!("ThanksLastText" in getroottable()))
	::ThanksLastText <- "";

// No ; " or line breaks in a name - it can't break the chat line or run a command.
function ThanksClean(s)
{
	local out = "";
	foreach (c in s)
		if (c != ';' && c != '"' && c != '\n' && c != '\r')
			out += c.tochar();
	return out;
}

function ThanksTrim(s)
{
	local a = 0, b = s.len();
	while (a < b && (s[a] == ' ' || s[a] == '\t' || s[a] == '\r')) a++;
	while (b > a && (s[b - 1] == ' ' || s[b - 1] == '\t' || s[b - 1] == '\r')) b--;
	return s.slice(a, b);
}

// "a, b,c" -> ["a", "b", "c"]
function ThanksSplit(s, sep)
{
	local parts = [];
	local start = 0;
	local i;
	while ((i = s.find(sep, start)) != null)
	{
		parts.append(ThanksTrim(s.slice(start, i)));
		start = i + sep.len();
	}
	parts.append(ThanksTrim(s.slice(start)));
	return parts;
}

function ThanksPlayerNames()
{
	local names = [];
	local p = null;
	while ((p = Entities.FindByClassname(p, "player")) != null)
	{
		if (p.GetTeam() < 2)                              // spectators (SourceTV, bots in spec) and unassigned: never thanked
			continue;
		local bot = false;
		try { bot = p.IsFakeClient(); } catch (e) {}
		if (bot)
			continue;
		local n = "";
		try { n = NetProps.GetPropString(p, "m_szNetname"); } catch (e) {}
		if (n != null && n != "")
			names.append(n);
	}
	return names;
}

function ThanksRefill()
{
	local all = [];                                    // [name, kinds]
	foreach (line in ThanksSplit(THANKS_LIST, "\n"))
	{
		local entry = ThanksTrim(line);
		if (entry == "" || entry.find("//") == 0)
			continue;
		local bar = entry.find("|");
		local kinds = null;
		if (bar != null)
		{
			kinds = ThanksSplit(entry.slice(bar + 1), ",");
			foreach (k in kinds)
				if (!(k in THANKS_TEXTS.en))
				{
					kinds = null;                              // not versions: the | is part of the name (like "TSN | LovvParty")
					break;
				}
		}
		if (kinds == null)
			all.append([entry, null]);
		else
			all.append([ThanksTrim(entry.slice(0, bar)), kinds]);
	}
	if (THANKS_INCLUDE_PLAYERS)
		foreach (n in ThanksPlayerNames())
			all.append([n, THANKS_PLAYER_KINDS]);
	local pool = [];
	local seen = {};
	foreach (e in all)
	{
		local c = ThanksClean(e[0]);
		local k = c.tolower();
		if (c == "" || k in seen)
			continue;
		seen[k] <- true;
		pool.append([c, e[1]]);
	}
	for (local i = pool.len() - 1; i > 0; i--)          // shuffle
	{
		local j = RandomInt(0, i);
		local t = pool[i]; pool[i] = pool[j]; pool[j] = t;
	}
	if (pool.len() > 1 && pool[0][0].tolower() == ::ThanksLast.tolower())
	{
		local t = pool[0]; pool[0] = pool[1]; pool[1] = t;
	}
	::ThanksQueue = pool;
}

function ThanksPickText(kinds)
{
	local choices = [];
	foreach (lang in THANKS_LANGUAGES)
	{
		if (!(lang in THANKS_TEXTS))
			continue;
		local texts = THANKS_TEXTS[lang];
		foreach (kind, text in texts)
			if (kinds == null || kinds.find(kind) != null)
				choices.append(text);
	}
	if (choices.len() == 0)
		choices.append(THANKS_TEXTS.en.thanks);
	local text = choices[RandomInt(0, choices.len() - 1)];
	if (choices.len() > 1 && text == ::ThanksLastText)
		text = choices[(choices.find(text) + 1) % choices.len()];
	::ThanksLastText = text;
	return text;
}

function ThanksNext()
{
	if (::ThanksQueue.len() == 0)
		ThanksRefill();
	if (::ThanksQueue.len() == 0)
		return;
	local e = ::ThanksQueue.remove(0);
	local name = e[0];
	::ThanksLast = name;
	local text = ThanksPickText(e[1]);
	local at = text.find("{N}");
	local before = text.slice(0, at);
	local after = text.slice(at + 3);
	ThanksPrint("\x04" + before + "\x01" + name + "\x04" + after, before + name + after);
}

// Chat message to everyone (coloured), or a plain "say" if this game has no ClientPrint.
function ThanksPrint(coloured, plain)
{
	if ("ClientPrint" in getroottable())
		ClientPrint(null, 3, coloured);                  // 3 = chat, null = everyone
	else
		EntFire("console", "Command", "say " + plain);
}

// Event rounds (Chinese texts / overlay for everybody) - see events.nut
IncludeScript("simpsonsxmas_fix1/events", this);
