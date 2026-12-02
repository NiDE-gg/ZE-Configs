// SteamID allowlist for the skin/teleport trigger.
local ALLOWED_STEAMIDS = [
    "[U:1:39005920]",   // Moltard <Tester>
    "[U:1:229842349]",  // Koen <Tester>
    "[U:1:53708791]",   // Hobbitten <Tester>
    "[U:1:195866957]",  // FroZRil <Tester>
    "[U:1:69566635]",   // Jenz <Tester>
    "[U:1:66311432]",   // Encap <Tester>
    "[U:1:421551505]",  // Teiger <Tester>
    "[U:1:22754074]",   // Thunder <Mapper>
    "[U:1:189817243]",  // Machu <Leader>
    "[U:1:127521505]",  // JakeSnowy <Leader>
    "[U:1:58283735]",   // RockLee <Leader>
    "[U:1:86714617]",   // Alucard <Leader>
    "[U:1:61926652]",   // Kabzor <Leader>
    "[U:1:14445126]",   // Acid <Leader>
    "[U:1:323213775]"   // M4dara <Uchiha>
];

local VIP_GREETINGS = {};
VIP_GREETINGS["[U:1:39005920]"] <- "Moltard, active le sceau pour des skins de joueur optionnels.";
VIP_GREETINGS["[U:1:229842349]"] <- "Koen，激活封印以获得可选玩家皮肤。";
VIP_GREETINGS["[U:1:53708791]"] <- "Hobbitten, aktivér seglet for valgfrie spillerskins.";
VIP_GREETINGS["[U:1:195866957]"] <- "FroZRil, aktifkan segel untuk playerskin opsional.";
VIP_GREETINGS["[U:1:69566635]"] <- "Jenz, aktivér seglet for valgfrie spillerskins.";
VIP_GREETINGS["[U:1:66311432]"] <- "Encap, activa el sello para skins de jugador opcionales.";
VIP_GREETINGS["[U:1:421551505]"] <- "Teiger, aktiviere das Siegel für optionale Playerskins.";
VIP_GREETINGS["[U:1:22754074]"] <- "Thunder, aktiviere das Siegel für optionale Playerskins.";
VIP_GREETINGS["[U:1:189817243]"] <- "マチュ、オプションのプレイヤースキンのために封印を有効化してください。";
VIP_GREETINGS["[U:1:127521505]"] <- "ジェイクスノーイ、オプションのプレイヤースキンのために封印を有効化してください。";
VIP_GREETINGS["[U:1:58283735]"] <- "روكلي، قم بتنشيط الختم للحصول على أشكال لاعبين اختيارية.";
VIP_GREETINGS["[U:1:86714617]"] <- "Alucard, aktiviere das Siegel für optionale Playerskins.";
VIP_GREETINGS["[U:1:61926652]"] <- "Kabzor, aktiviere s'Seal, du chasch jetzt optionali Playerskins neh.";
VIP_GREETINGS["[U:1:14445126]"] <- "Acid, aktivér seglet for valgfrie spillerskins.";
VIP_GREETINGS["[U:1:323213775]"] <- "うちはマダラ、封印を起動し、選択可能なプレイヤースキンを受け取れ。";

// Sends a unique private greeting to every VIP player in the playerskin allowlist.
function GreetVIPPlayers() {
    local player = null;
    for (player = null; player = Entities.FindByClassname(player, "player"); ) {
        if (!player.IsValid()) continue;

        local steamid = NetProps.GetPropString(player, "m_szNetworkIDString");
        if (steamid == null || steamid == "") continue;

        if (!(steamid in VIP_GREETINGS)) continue;

        local greeting = VIP_GREETINGS[steamid];
        if (greeting == null || greeting == "") continue;

        ClientPrintSafe(player, "^FFAA00[VIP] ^C0C0C0" + greeting);
        ClientPrintSafe(player, "^FFAA00[VIP] ^C0C0C0" + greeting);
        ClientPrintSafe(player, "^FFAA00[VIP] ^C0C0C0" + greeting);
        ClientPrintSafe(player, "^FFAA00[VIP] ^C0C0C0" + greeting);
        ClientPrintSafe(player, "^FFAA00[VIP] ^C0C0C0" + greeting);
    }
}

// Handles trigger use: verifies allowlist, applies special model override, then teleports.
function InputUse() {
    local player = activator;
    if (player == null || !player.IsValid()) return;

    local steamid = NetProps.GetPropString(player, "m_szNetworkIDString");

    local allowed = false;
    foreach (id in ALLOWED_STEAMIDS) {
        if (steamid == id) {
            allowed = true;
            break;
        }
    }

    if (!allowed) return;

    if (steamid == "[U:1:22754074]") {
        local minatoModel = ("NARUTO_CONST" in getroottable()) ? NARUTO_CONST.MODEL_PLAYER_MINATO : "models/naruto/player/minato.mdl";
        player.SetModel(minatoModel);
    }

    local dest = Entities.FindByName(null, "Player_Skin_Dest");
    if (dest == null || !dest.IsValid()) return;

    player.SetAbsOrigin(dest.GetOrigin());
}
