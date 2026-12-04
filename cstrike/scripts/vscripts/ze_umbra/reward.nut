// =====================================================================================================================
// reward.nut — récompenses de ze_umbra (100 % VScript + entités du jeu de base, aucun fichier à télécharger,
// rien de modifié dans la map : on ajoute seulement des écoutes à côté de ses sorties).
//
//  1. Kill de NPC v2 : le dernier humain qui l'a touché gagne les points et l'argent de VALUES pour ce NPC (message privé).
//  2. Assists : les autres humains qui lui ont fait au moins ASSIST_SHARE des dégâts gagnent ASSIST_MIN..ASSIST_MAX $
//     (message privé, pour ne pas inonder le tchat à 60 joueurs).
//  3. Trouvailles : les 3 livres (stage 1) et les 4 reliques de dragon (stage 2) rapportent FIND_MONEY $ à celui qui
//     les trouve ; le message de la map (global_text) affiche son nom au lieu de « A player » et le gain :
//     « [BOOK] m4dara has discovered a mystic book (+$250) ».
//  4. Leviers : quand un humain active un levier d'étape (func_button s1_button*, s2_button*, t_s1_button*, t_s2_button*),
//     une ligne publique donne son nom, juste après le « say » de la map.
//  5. Bilan perso de fin de round (privé) : « This round: 6 enemies slain, 2 assists, $740 earned ».
//
// Dernier attaquant / dégâts : OnHealthChanged de la hitbox (OnBreak inutilisable : la map supprime la hitbox avant).
// Seuls les humains (CT) sont récompensés.
// =====================================================================================================================

if ("NPCR_Clear" in getroottable()) ::NPCR_Clear();
// restes d'anciennes versions de l'essai (prime, récap de fin de round) : retirés de la table racine
foreach (k in ["NPCR_Bounty", "NPCR_Recap"]) if (k in getroottable()) delete getroottable()[k];

::NPCR <- {
	// gain par NPC tué : points au tableau des scores + argent tiré au hasard entre min et max (multiples de 10)
	// (andre_ : seul et vie = math_counter de la map ; la récompense part quand son compteur casse andre_Hitbox)
	VALUES = {
		knight_      = { points = 4, min = 50,  max = 120 }
		mimic_       = { points = 4, min = 50,  max = 120 }
		serpentman_  = { points = 4, min = 50,  max = 120 }
		basalisk_    = { points = 4, min = 50,  max = 120 }
		andre_       = { points = 4, min = 500, max = 500 }
		black_knife_ = { points = 4, min = 200, max = 400 }
		massofsouls_ = { points = 4, min = 80,  max = 160 }
		beast_       = { points = 4, min = 400, max = 600 }
	}
	DEFAULT_VALUE = { points = 4, min = 100, max = 300 }
	ASSIST_MIN   = 30
	ASSIST_MAX   = 80
	ASSIST_SHARE = 0.05                 // part minimale des dégâts pour compter comme assist
	FIND_MONEY   = 250
	NAMES = {                           // article indéfini (plusieurs par stage) ; mêmes noms que la config BossHP du serveur
		knight_      = "a Knight"
		mimic_       = "a Mimic"
		serpentman_  = "a Serpent Acolyte"
		andre_       = "Andre"
		basalisk_    = "a Basilisk"
		beast_       = "an Abyssal Beast"
		black_knife_ = "an Assassin"
		massofsouls_ = "a Mass of Souls"
	}
	// trouvailles : triggers des 3 livres (stage 1) et des 4 reliques (stage 2), filtrés humains par la map
	FINDS = [ "s1_once_book01", "s1_once_book02", "s1_once_book03",
	          "s2_once_stone01", "s2_once_amber02", "s2_once_flower03", "s2_once_heart04" ]
	// fin secrète : compteur de la map -> ligne ajoutée après son « say » (qui ne peut pas contenir de nom)
	SECRETS = {
		s1_trueend_counter          = "found the last mystic book and revealed the secret of the Grim Archive"
		s2_counter_trueending_spawn = "collected the last dragon relic and unlocked the Dragonlords Ruins"
	}
	secrets_hooked = {}
	// leviers d'étape (func_button) : préfixes des noms
	LEVERS = [ "s1_button", "s2_button", "t_s1_button", "t_s2_button", "s1_underground_path_but" ]
	levers_hooked = {}
	lever_t = -1.0
	stats   = {}                        // joueur -> { kills, assists, money } pour le bilan de fin de round
	hooked  = {}                        // npc -> suivi (préfixe, dernier attaquant, dégâts par joueur…)
	finds_hooked = {}
	gt_done = false
	scores  = {}                        // points -> game_score
	mgr     = null
};

// --------------------------------------------------------------------------------------------------------- outils
::NPCR_Human <- function(p)
{
	return p != null && p.IsValid() && p.GetClassname() == "player" && p.GetTeam() == 3;
}

::NPCR_Name <- function(p) { return NetProps.GetPropString(p, "m_szNetname"); }

::NPCR_Give <- function(p, money, points)
{
	local R = ::NPCR;
	if (points > 0)
	{
		if (!(points in R.scores) || !R.scores[points].IsValid())
			R.scores[points] <- SpawnEntityFromTable("game_score", { targetname = "npcr_score_" + points, points = points, spawnflags = 0 });
		EntFireByHandle(R.scores[points], "ApplyScore", "", 0.0, p, p);
	}
	if (money > 0)
	{
		::NPCR_Stat(p, "money", money);
		local cash = NetProps.GetPropInt(p, "m_iAccount") + money;
		NetProps.SetPropInt(p, "m_iAccount", cash);   // pas de plafond : les serveurs ZE dépassent 16 000 $
	}
}

::NPCR_Stat <- function(p, key, n)
{
	local S = ::NPCR.stats;
	if (!(p in S)) S[p] <- { kills = 0, assists = 0, money = 0 };
	S[p][key] += n;
}

::NPCR_Rand <- function(a, b) { return RandomInt(a / 10, b / 10) * 10; }   // multiples de 10

// --------------------------------------------------------------------------------------------------------- kills
::NPCR_OnDeath <- function(npc, t)
{
	local R = ::NPCR;
	local what = (t.prefix in R.NAMES) ? R.NAMES[t.prefix] : "an enemy";
	local killer = ::NPCR_Human(t.last) ? t.last : null;

	if (killer != null)
	{
		local v = (t.prefix in R.VALUES) ? R.VALUES[t.prefix] : R.DEFAULT_VALUE;
		local gain = ::NPCR_Rand(v.min, v.max);
		::NPCR_Give(killer, gain, v.points);
		::NPCR_Stat(killer, "kills", 1);
		// message privé (seul le tueur le voit) : à 60 joueurs, un message public par kill inonderait le tchat
		ClientPrint(killer, 3, "\x07DFCE34[KILL]\x07C4C9CF You slew\x07B33A3A " + what
			+ "\x07C4C9CF and earned\x0740FF3D $" + gain + "\x07C4C9CF (+" + v.points + " points)");
	}

	// assists : part des dégâts >= ASSIST_SHARE, message privé
	local sum = 0.0;
	foreach (p, d in t.dmg) sum += d;
	if (sum <= 0.0) return;
	foreach (p, d in t.dmg)
	{
		if (p == killer || !::NPCR_Human(p) || d / sum < R.ASSIST_SHARE) continue;
		local a = ::NPCR_Rand(R.ASSIST_MIN, R.ASSIST_MAX);
		::NPCR_Give(p, a, 0);
		::NPCR_Stat(p, "assists", 1);
		ClientPrint(p, 3, "\x07DFCE34[ASSIST]\x07C4C9CF You helped slay\x07B33A3A " + what + "\x07C4C9CF :\x0740FF3D +$" + a);
	}
}

// On retient les dégâts de chaque joueur (baisse de vie de la hitbox) et le dernier attaquant ; OnHealthChanged passe
// avant la casse, contrairement à OnBreak.
::NPCR_Hook <- function(npc, sc)
{
	local h = sc.HITBOX;
	h.ValidateScriptScope();
	local hs = h.GetScriptScope();
	hs.NPCR_NPC <- npc;
	hs.NPCR_Hit <- function()                                   // appelée dans le scope de la hitbox
	{
		if (!(NPCR_NPC in ::NPCR.hooked)) return;
		local t = ::NPCR.hooked[NPCR_NPC];
		local hp = self.GetHealth();
		local d = t.hp - hp;
		t.hp = hp;
		if (activator == null || !activator.IsValid() || activator.GetClassname() != "player") return;
		t.last = activator;
		if (d > 0) t.dmg[activator] <- ((activator in t.dmg) ? t.dmg[activator] : 0.0) + d;
	};
	h.ConnectOutput("OnHealthChanged", "NPCR_Hit");
	::NPCR.hooked[npc] <- { prefix = sc.NAME_PREFIX, last = null, hitbox = h, scope = sc, hp = h.GetHealth(), dmg = {} };
}

::NPCR_IsDead <- function(npc, t)
{
	if (!npc.IsValid() || !t.hitbox.IsValid()) return true;
	local sc = t.scope;
	return ("STATE" in sc) && ("ST_DEAD" in sc) && sc.STATE == sc.ST_DEAD;
}

// --------------------------------------------------------------------------------------------------------- trouvailles
// Gain donné au contact du trigger (en plus des sorties de la map) ; l'annonce est le message de la map, complété
// ci-dessous avec le nom et le gain.
::NPCR_HookFinds <- function()
{
	local R = ::NPCR;
	foreach (name in R.FINDS)
	{
		if (name in R.finds_hooked) continue;
		local e = Entities.FindByName(null, name);
		if (e == null) continue;
		R.finds_hooked[name] <- true;
		e.ValidateScriptScope();
		e.GetScriptScope().NPCR_Found <- function()             // appelée dans le scope du trigger
		{
			if (::NPCR_Human(activator)) ::NPCR_Give(activator, ::NPCR.FIND_MONEY, 0);
		};
		e.ConnectOutput("OnStartTouch", "NPCR_Found");
	}
}

// Fin secrète : OnHitMax du compteur (activator = joueur qui a pris le dernier livre / la dernière relique, transmis par
// l'Add du trigger). Message un peu après les « say » de la map pour qu'il s'affiche juste en dessous.
::NPCR_SecretMsg <- function(p, name)
{
	if (!::NPCR_Human(p) || !(name in ::NPCR.SECRETS)) return;
	ClientPrint(null, 3, "\x07DFCE34[SECRET]\x07FFFFFF " + ::NPCR_Name(p) + "\x07DFCE34 " + ::NPCR.SECRETS[name]);
}

::NPCR_HookSecrets <- function()
{
	local R = ::NPCR;
	foreach (name, txt in R.SECRETS)
	{
		if (name in R.secrets_hooked) continue;
		local e = Entities.FindByName(null, name);
		if (e == null) continue;
		R.secrets_hooked[name] <- true;
		e.ValidateScriptScope();
		local es = e.GetScriptScope();
		es.NPCR_SNAME <- name;
		es.NPCR_Secret <- function()                            // appelée dans le scope du compteur
		{
			if (!::NPCR_Human(activator) || ::NPCR.mgr == null || !::NPCR.mgr.IsValid()) return;
			EntFireByHandle(::NPCR.mgr, "RunScriptCode", "::NPCR_SecretMsg(activator, \"" + NPCR_SNAME + "\")", 1.2, activator, activator);
		};
		e.ConnectOutput("OnHitMax", "NPCR_Secret");
	}
}

// La map affiche ClientPrint(null, 3, secret1 / secret2) DANS le scope de l'entité global_text (RunScriptCode ;
// activator = le joueur, transmis par le math_counter). On y pose une fonction ClientPrint du même nom, trouvée avant
// celle du jeu : pour les messages livre / relique, elle remplace « A player » par le nom et ajoute le gain, puis
// appelle la vraie. Les autres messages (dont [LOCATION]) passent tels quels. global_text.nut n'est pas modifié.
::NPCR_NameMsg <- function(msg, who)
{
	if (msg.find("mystic book") == null && msg.find("dragon relic") == null) return msg;
	local i = msg.find("A player");
	if (i == null) return msg;
	// couleur en cours juste avant (dernier \x07RRGGBB) pour la remettre après le nom
	local col = "";
	local j = msg.find("\x07");
	while (j != null && j < i) { col = msg.slice(j, j + 7); j = msg.find("\x07", j + 1); }
	return msg.slice(0, i) + "\x07FFFFFF" + who + col + msg.slice(i + 8) + "\x0740FF3D (+$" + ::NPCR.FIND_MONEY + ")";
}

// --------------------------------------------------------------------------------------------------------- leviers
::NPCR_LeverMsg <- function(p)
{
	if (!::NPCR_Human(p)) return;
	ClientPrint(null, 3, "\x07C4A75A[LEVER]\x07FFFFFF " + ::NPCR_Name(p) + "\x07C4C9CF activated a lever");
}

::NPCR_HookLevers <- function()
{
	local R = ::NPCR;
	local e = null;
	while ((e = Entities.FindByClassname(e, "func_button")) != null)
	{
		if (e in R.levers_hooked) continue;
		local n = e.GetName(), ok = false;
		foreach (pre in R.LEVERS) if (n.find(pre) == 0) { ok = true; break; }
		R.levers_hooked[e] <- ok;
		if (!ok) continue;
		e.ValidateScriptScope();
		e.GetScriptScope().NPCR_Lever <- function()           // appelée dans le scope du bouton
		{
			if (!::NPCR_Human(activator) || ::NPCR.mgr == null || !::NPCR.mgr.IsValid()) return;
			// un peu après le « say » de la map (délai 0) pour s'afficher juste en dessous
			EntFireByHandle(::NPCR.mgr, "RunScriptCode", "::NPCR_LeverMsg(activator)", 0.2, activator, activator);
		};
		e.ConnectOutput("OnPressed", "NPCR_Lever");
	}
}

// --------------------------------------------------------------------------------------------------------- fin de round
// bilan privé : chacun ne voit que le sien, et seulement s'il a gagné quelque chose
::NPCR_RoundEnd <- function()
{
	foreach (p, s in ::NPCR.stats)
	{
		if (p == null || !p.IsValid()) continue;
		ClientPrint(p, 3, "\x07DFCE34[ROUND]\x07C4C9CF This round:\x07FFFFFF " + s.kills + "\x07C4C9CF "
			+ (s.kills == 1 ? "enemy" : "enemies") + " slain,\x07FFFFFF " + s.assists + "\x07C4C9CF "
			+ (s.assists == 1 ? "assist" : "assists") + "," + "\x0740FF3D $" + s.money + "\x07C4C9CF earned");
	}
	::NPCR.stats = {};
}

// round_end : une seule inscription (elle survit aux rounds) ; elle appelle le ::NPCR_RoundEnd du round en cours
if (!("NPCR_EV_ROUND" in getroottable()))
{
	::NPCR_EV_ROUND <- { OnGameEvent_round_end = function(params) { if ("NPCR_RoundEnd" in getroottable()) ::NPCR_RoundEnd(); } };
	__CollectGameEventCallbacks(::NPCR_EV_ROUND);
}

::NPCR_HookGlobalText <- function()
{
	local R = ::NPCR;
	if (R.gt_done) return;
	local e = Entities.FindByName(null, "global_text");
	if (e == null) return;
	e.ValidateScriptScope();
	R.gt_done = true;
	e.GetScriptScope().ClientPrint <- function(p, dest, msg)
	{
		if (::NPCR_Human(activator) && typeof msg == "string")
			msg = ::NPCR_NameMsg(msg, ::NPCR_Name(activator));
		::ClientPrint(p, dest, msg);
	};
}

// --------------------------------------------------------------------------------------------------------- boucle
::NPCR_Think <- function()
{
	local R = ::NPCR;
	if ("KNIGHT_V2" in getroottable())
		foreach (npc in ::KNIGHT_V2.list)
		{
			if (npc == null || !npc.IsValid() || (npc in R.hooked)) continue;
			local sc = npc.GetScriptScope();
			if (sc == null || !("NAME_PREFIX" in sc) || !("HITBOX" in sc)) continue;
			if (sc.HITBOX == null || !sc.HITBOX.IsValid()) continue;
			if (("STATE" in sc) && sc.STATE == sc.ST_DEAD) continue;
			::NPCR_Hook(npc, sc);
		}
	local gone = [];
	foreach (npc, t in R.hooked) if (::NPCR_IsDead(npc, t)) gone.push(npc);
	foreach (npc in gone) { ::NPCR_OnDeath(npc, R.hooked[npc]); delete R.hooked[npc]; }

	::NPCR_HookFinds();
	::NPCR_HookSecrets();
	::NPCR_HookGlobalText();
	if (Time() - R.lever_t >= 1.0) { R.lever_t = Time(); ::NPCR_HookLevers(); }   // boutons de templates : revus chaque seconde
	return 0.1;
}

::NPCR_Clear <- function()
{
	if (::NPCR.mgr != null && ::NPCR.mgr.IsValid()) ::NPCR.mgr.Kill();
	foreach (k, e in ::NPCR.scores) if (e.IsValid()) e.Kill();
}

::NPCR.mgr = SpawnEntityFromTable("info_target", { targetname = "npcr_manager" });
::NPCR.mgr.ValidateScriptScope();
::NPCR.mgr.GetScriptScope().NPCR_Tick <- function() { return ::NPCR_Think(); };
AddThinkToEnt(::NPCR.mgr, "NPCR_Tick");
printl("[reward] kills, assists, trouvailles, leviers et bilan de round actifs");
