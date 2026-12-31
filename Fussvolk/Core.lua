-- Fussvolk Hardcore | Core.lua
-- Gemeinsame Hilfen, Datenbank, Ereignisse, Slash-Befehle.
-- Was nur im Spiel prüfbar ist, steht in TESTPLAN.md. Alle riskanten API-Aufrufe sind mit pcall geschützt.

local ADDON, FV = ...
FV = FV or {}
_G.FussvolkAddon = FV

FV.NAME      = "Fussvolk"
FV.VERSION   = "0.5.3"
FV.PREFIX    = "FVHC"          -- Addon-Nachrichten-Präfix (max. 16 Zeichen)
FV.RULES_VER = 3               -- erhöhen, wenn sich das Regelwerk ändert
FV.COLOR     = "|cffE8742A"
FV.RED       = "|cffA3322B"
FV.BONE      = "|cffEDE3CE"
FV.END       = "|r"
FV.MEDIA     = "Interface\\AddOns\\Fussvolk\\Media\\"
-- Regelsperren greifen nur in der Eventgilde. Normale Charaktere bleiben unberührt.
FV.GUILD_PREFIXES = { "fussvolk", "fusvolk" } -- Gildenname enthält eines davon (klein geschrieben), z. B. "Fussvolk" oder "Das Fussvolk"

-- Der genaue Name der Gilde, dann zählt nur noch diese eine. Er kommt nie in diese Datei, denn sie ist öffentlich.
FV.GILDE_GENAU = nil

local DEFAULTS = {
    version = 1,
    handle = nil,                 -- Twitch-Name, kommt vom Launcher
    code = nil,                   -- Freischaltcode
    gildeGesehen = false,         -- war schon einmal in der Eventgilde
    basarOffen = nil,             -- einmal freigegeben, bleibt er offen
    charaktere = {},              -- Name -> Angaben für den Launcher, siehe Zustand.lua
    acceptedRules = 0,            -- zuletzt akzeptierte Regelversion
    testMode = false,             -- nur zum Testen: Regeln werden gemeldet, nicht erzwungen
    options = {
        sound = true,
        guildLine = false,        -- eigene Tode zusätzlich als Gildenchat-Zeile
        levelToasts = true,
        duelleAblehnen = false,   -- auf Wunsch: jede Duellanfrage ablehnen
        pvpWarnung = true,        -- warnt beim Anvisieren von Gegnern mit PvP-Markierung
        chatTag = false,          -- ab 0.2 aus: unter den neuen Chat-Regeln riskant, erst nach Spieltest an
        alerts = true,
        kompakt = false,          -- alle Fenster in der kompakten Fassung
        groesse = 100,            -- Größe aller Fenster in Prozent
        blickGroesse = 100,       -- Größe des kleinen Dauerfensters
        kontrast = false,         -- hellere Schrift und Linien, deckender Grund
        lang = false,             -- Einblendungen bleiben doppelt so lange
        ruhig = false,            -- keine Bewegung in den Fenstern
        blick = true,             -- kleines Dauerfenster „Auf einen Blick“
        blickGlut = true,         -- darin: Stand der Glut in Prozent
        blickNaehe = true,        -- darin: Gildenmitglieder in der Nähe
        blickGruppen = true,      -- darin: wer gerade eine Gruppe sucht
        blickBasar = true,        -- darin: neueste Einträge im Basar
        blickZeilen = 4,          -- höchstens so viele Zeilen je Bereich
        blickDeckung = 85,        -- Hintergrund in Prozent
        blickFest = false,        -- nicht verschiebbar
        naheMeter = 250,          -- so weit reicht „in der Nähe“ (Karte, Dauerfenster)
        gruppenHinweis = true,    -- neue Gruppen kurz im Chat zeigen
        basarHinweis = true,      -- neue Basar-Einträge der Gilde kurz im Chat zeigen
        kampfRuhe = false,        -- auf Wunsch: Meldungen anderer warten, bis der eigene Kampf vorbei ist
        positionTeilen = true,    -- eigene Position mit der Gilde teilen (für Karte, Stimme, Gefährten)
        karteWelt = true,         -- Gildenmitglieder auf der Weltkarte
        karteMini = true,         -- Gildenmitglieder auf der Minikarte
        stimme = false,           -- Nähe-Stimme: Lautstärke im Gilden-Sprachkanal nach Entfernung
        stimmeVoll = 15,          -- bis hierhin volle Lautstärke (Meter)
        stimmeStumm = 50,         -- ab hier stumm (Meter)
        tafel = false,            -- Charaktertafel für den Stream
        tafelFest = false,
        tafelGroesse = 100,
        tafelDeckung = 85,
        stimmeGruppe = true,      -- in Dungeons die eigene Gruppe voll hören, alle anderen nicht
    },
    deaths = {},                  -- Liste der bekannten Tode (eigene und gemeldete)
    seenIds = {},                 -- Duplikate verhindern
    members = {},                 -- Name -> { handle, ver, seen, testMode }
    violations = {},              -- Regelverstöße des eigenen Charakters
    minimap = { angle = 200 },
    glutLogs = {},                -- Charaktername -> Stufen und Endbosse (für den Launcher)
    basar = {},                   -- Gilden-Basar: id -> { from, art, text, ts }
    letzterTod = nil,             -- eigener letzter Tod, für „Willkommen zurück“
    eingerichtet = false,         -- Einrichtung schon einmal gesehen (kontoweit)
    gemeinsam = false,            -- Lust auf gemeinsamen Stream (sieht die Gilde und die Website)
}

-- Pro Charakter: der eigene Lauf
local CHAR_DEFAULTS = {
    willkommen = false,           -- Einrichtung bei diesem Charakter gezeigt
    guid = nil,                   -- Kennung des Charakters, erkennt einen neuen mit gleichem Namen
    dead = false,                 -- eigener Charakter ist gefallen
    death = nil,                  -- eigener Todeseintrag
    firstSeen = nil,              -- erster Login mit dem Addon (für Tage am Leben)
    dungeons = {},                -- erste Siege über Endbosse: Name -> Zeitpunkt
    tafel = { point = "TOPLEFT", x = 20, y = -320 },
    glutBar = { point = "TOPLEFT", x = 20, y = -20 },
    ohneGilde = false,            -- nur Team: dieser Charakter ist zum Testen da, sein Tod zählt auch ohne Gilde
    rollen = nil,                 -- was ich spiele: "T", "H", "D" oder mehreres, z. B. "TD"
    fenster = nil,                -- gemeinsamer Platz aller Fenster
    blickKlein = false,           -- Dauerfenster eingeklappt
    gefaehrtenSort = "meter",     -- meter, stufe, rolle, klasse, gebiet, stream oder name
    gefaehrtenUm = false,         -- umgekehrte Reihenfolge
    grabspruch = nil,             -- eigener Grabspruch, steht nach dem Tod auf dem Grabstein
}

local function copyDefaults(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            copyDefaults(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

-- Hilfsfunktionen ---------------------------------------------------------

function FV.Print(msg)
    print(FV.COLOR .. "[Fussvolk]" .. FV.END .. " " .. tostring(msg))
end

-- Midnight-Technik: manche Werte sind "geheim" und dürfen nicht verarbeitet werden.
function FV.Safe(v)
    if v == nil then return nil end
    if _G.issecretvalue and _G.issecretvalue(v) then return nil end
    return v
end

function FV.ShortName(name)
    name = FV.Safe(name)
    if type(name) ~= "string" then return nil end
    if _G.Ambiguate then
        local ok, res = pcall(_G.Ambiguate, name, "short")
        if ok and res then return res end
    end
    return (name:gsub("%-.*$", ""))
end

function FV.Split(s, sep)
    local out, pos = {}, 1
    while true do
        local i = string.find(s, sep, pos, true)
        if not i then out[#out + 1] = string.sub(s, pos); break end
        out[#out + 1] = string.sub(s, pos, i - 1)
        pos = i + #sep
    end
    return out
end

-- Eine Zahl aus einer fremden Nachricht: nur im erlaubten Bereich, sonst nil. „nan“ und „inf“ fallen auch heraus.
function FV.Zahl(v, von, bis)
    local n = tonumber(v)
    if not n or n ~= n or n < von or n > bis then return nil end
    return n
end

function FV.Clean(s)
    s = tostring(s or "")
    s = s:gsub("[%^|\n\r]", " ")
    return FV.CutUtf8(s, 40)
end

-- string.upper kennt keine Umlaute
function FV.Upper(s)
    s = tostring(s or ""):gsub("[a-z]+", string.upper)   -- nur a bis z, sonst zerlegt es je nach System die Umlaute
    return (s:gsub("ä", "Ä"):gsub("ö", "Ö"):gsub("ü", "Ü"):gsub("ß", "SS"))
end

-- Datum immer mit Uhrzeit: "24.12. 21:05"
function FV.Datum(ts)
    ts = tonumber(ts)
    if not ts or ts == 0 or not _G.date then return "" end
    local ok, r = pcall(_G.date, "%d.%m. %H:%M", ts)
    return ok and r or ""
end

function FV.Duration(sec)
    sec = math.max(0, math.floor(tonumber(sec) or 0))
    local d, h, m = math.floor(sec / 86400), math.floor(sec % 86400 / 3600), math.floor(sec % 3600 / 60)
    if d > 0 then return string.format("%d Tag%s %d Std", d, d == 1 and "" or "e", h) end
    if h > 0 then return string.format("%d Std %d Min", h, m) end
    return string.format("%d Min", m)
end

-- Kürzt auf höchstens n Bytes, ohne ein Umlaut-Zeichen (UTF-8) in der Mitte zu zerschneiden
function FV.CutUtf8(s, n)
    s = tostring(s or "")
    if #s <= n then return s end
    s = s:sub(1, n)
    local i = #s
    while i > 0 do
        local b = s:byte(i)
        if b < 128 then break end
        if b >= 192 then
            local need = (b >= 240 and 4) or (b >= 224 and 3) or 2
            if #s - i + 1 < need then s = s:sub(1, i - 1) end
            break
        end
        i = i - 1
    end
    return s
end

function FV.Clean60(s)
    s = tostring(s or ""):gsub("[%^|\n\r]", " ")
    return FV.CutUtf8(s, 60)
end

-- Zeit des Servers, damit Tode und Clips auch bei falsch gestellter Uhr zusammenpassen
function FV.Now()
    if _G.GetServerTime then
        local ok, t = pcall(_G.GetServerTime)
        if ok and type(t) == "number" then return t end
    end
    return (_G.time and _G.time()) or 0
end

function FV.Call(fn, ...)
    if type(fn) ~= "function" then return false end
    local ok, res = pcall(fn, ...)
    return ok, res
end

-- Gilden-Roster --------------------------------------------------------------

FV.roster = {}      -- Set: kurzer Name -> true
FV.rosterRank = {}  -- Name -> Rangname
FV.rosterOnline = {} -- Name -> true, wenn gerade online
FV.rosterInfo = {}   -- Name -> { level, klasse, online }
FV.rosterReady = false

function FV.RebuildRoster()
    local set, ranks, on, info = {}, {}, {}, {}
    local n = (_G.GetNumGuildMembers and _G.GetNumGuildMembers()) or 0
    for i = 1, n do
        local name, rank, rang, level, klasse, _, _, _, online, _, klassenTag = _G.GetGuildRosterInfo(i)
        name = FV.ShortName(name)
        if name then
            set[name] = true; ranks[name] = rank; if online then on[name] = true end
            info[name] = { level = tonumber(level) or 0, klasse = klassenTag or klasse, online = online and true or false, rang = tonumber(rang) }
        end
    end
    FV.roster, FV.rosterRank, FV.rosterOnline, FV.rosterInfo = set, ranks, on, info
    FV.rosterReady = n > 0
end

function FV.RequestRoster()
    if not (_G.IsInGuild and _G.IsInGuild()) then return end
    local f = (_G.C_GuildInfo and _G.C_GuildInfo.GuildRoster) or _G.GuildRoster
    FV.Call(f)
end

function FV.IsGuildmate(name)
    name = FV.ShortName(name)
    if not name then return false end
    if name == (_G.UnitName and _G.UnitName("player")) then return true end
    if FV.sim and FV.sim.mitglieder[name] then return true end   -- Probegilde aus dem Testlabor
    return FV.roster[name] == true
end

-- Rollen: "T" Tank, "H" Heiler, "D" Schaden, auch mehrere. Reine Schadensklassen brauchen nichts anzuklicken.
local NUR_SCHADEN = { ROGUE = true, MAGE = true, WARLOCK = true, HUNTER = true }
function FV.RollenSauber(t)
    t = tostring(t or ""); local r = ""
    for _, k in ipairs({ "T", "H", "D" }) do if t:find(k, 1, true) then r = r .. k end end
    return r
end
function FV.MeineRollen()
    local r = FV.char and FV.char.rollen
    if r then return r end
    local _, klasse = _G.UnitClass("player")
    return NUR_SCHADEN[klasse or ""] and "D" or ""
end
function FV.RolleUmschalten(k)
    local alt, neu = FV.MeineRollen(), ""
    for _, r in ipairs({ "T", "H", "D" }) do if (alt:find(r) ~= nil) ~= (r == k) then neu = neu .. r end end
    FV.char.rollen = neu
    if FV.SendHello then FV.SendHello() end
    if FV.GruppeGeaendert then FV.GruppeGeaendert() end
end
function FV.KlasseVon(name)
    local s = FV.sim and FV.sim.mitglieder[name]
    if s then return s.klasse end
    if name == FV.ShortName(_G.UnitName("player")) then local _, k = _G.UnitClass("player"); return k end
    return FV.rosterInfo[name] and FV.rosterInfo[name].klasse or nil
end
function FV.RollenVon(name)
    if name == FV.ShortName(_G.UnitName("player")) then return FV.MeineRollen() end
    local m = (FV.sim and FV.sim.mitglieder[name]) or (FV.db and FV.db.members[name])
    if m and m.rollen and m.rollen ~= "" then return m.rollen end
    local p = FV.positions and FV.positions[name]
    if p and p.rollen and p.rollen ~= "" then return p.rollen end
    return NUR_SCHADEN[FV.KlasseVon(name) or ""] and "D" or ""
end

-- Ist dieser Charakter im Event? Nur dann greifen Regelsperren.
function FV.InEventGuild()
    if not (_G.IsInGuild and _G.IsInGuild()) then return false end
    local ok, gname = pcall(_G.GetGuildInfo, "player")
    gname = ok and FV.Safe(gname) or nil
    if type(gname) ~= "string" then return false end
    if FV.GILDE_GENAU then return gname == FV.GILDE_GENAU end
    gname = gname:gsub("ß", "ss"):lower()
    for _, p in ipairs(FV.GUILD_PREFIXES) do
        if gname:find(p, 1, true) then return true end
    end
    return false
end

-- Darf etwas an die Gilde oder auf die Website? Nur für Charaktere, die wirklich in der Eventgilde sind.
-- Direkt nach dem Einloggen kennt das Spiel den Gildennamen manchmal noch nicht, dann gilt der letzte Stand.
function FV.GildeOk()
    if not (_G.IsInGuild and _G.IsInGuild()) then return false end
    local ok, gname = pcall(_G.GetGuildInfo, "player")
    if ok and type(FV.Safe(gname)) == "string" then
        local da = FV.InEventGuild()
        if FV.char then FV.char.inGilde = da end
        return da
    end
    return FV.char and FV.char.inGilde == true or false
end

-- Das Team darf mit einem eigenen Testcharakter ohne Gilde proben. Wer zum Team gehört, sagt der Launcher.
-- An die Gilde geht dabei nichts, und die Regelsperren bleiben an die Gilde gebunden.
function FV.DarfOhneGilde() return FV.Launcher("team", "boolean") == true end
function FV.OhneGilde()
    return FV.DarfOhneGilde() and FV.char ~= nil and FV.char.ohneGilde == true and not FV.GildeOk()
end
function FV.SetzeOhneGilde(an)
    if not (FV.char and FV.DarfOhneGilde()) then return end
    FV.char.ohneGilde = an == true
    local name = FV.ShortName(_G.UnitName and _G.UnitName("player"))
    if an and name and not FV.GildeOk() then FV.db.charaktere[name] = nil end      -- Testcharaktere gehören nicht auf die Einladungsliste
    if not an then FV.CharakterMelden() end
    FV.Print(an and "Dieser Charakter ist zum Testen da: Sein Tod wird auch ohne Gilde übertragen und erscheint auf der Website." or "Der Test ohne Gilde ist aus.")
    if FV.RefreshHaupt then FV.RefreshHaupt() end
end
-- Wird ein Tod dieses Charakters übertragen?
function FV.TodZaehlt() return FV.GildeOk() or FV.OhneGilde() end

function FV.IsHardcoreRealm()
    local g = _G.C_GameRules
    if g and g.IsHardcoreActive then
        local ok, res = pcall(g.IsHardcoreActive)
        if ok then return res == true end
    end
    return nil -- unbekannt
end

-- Selber-Finden (Blizzard-Modus, sperrt jeden Handel, auch in der Gilde). nil = unbekannt
function FV.IsSelfFound()
    local g = _G.C_GameRules
    if g and g.IsSelfFoundAllowed then
        local ok, res = pcall(g.IsSelfFoundAllowed)
        if ok then return res == true end
    end
    return nil
end

function FV.RulesActive()
    return FV.InEventGuild()
end

-- Ereignisse ------------------------------------------------------------------

FV.handlers = {}
local frame = CreateFrame("Frame")
FV.frame = frame

function FV.On(event, fn)
    if not FV.handlers[event] then
        FV.handlers[event] = {}
        frame:RegisterEvent(event)
    end
    table.insert(FV.handlers[event], fn)
end

-- Kampfruhe: große Einblendungen anderer nicht mitten im Kampf zeigen, sondern danach
local wartend, uebersprungen = {}, 0
function FV.InKampf()
    return (_G.UnitAffectingCombat and _G.UnitAffectingCombat("player")) and true or false
end
function FV.Aufschieben(fn, ...)
    if not (FV.db and FV.db.options.kampfRuhe and FV.InKampf()) then return false end
    if #wartend < 6 then
        local args, n = { ... }, select("#", ...)
        wartend[#wartend + 1] = function() fn(unpack(args, 1, n)) end
    else
        uebersprungen = uebersprungen + 1
    end
    return true
end
function FV.Wartend() return #wartend end
FV.On("PLAYER_REGEN_ENABLED", function()
    local liste = wartend; wartend = {}
    if uebersprungen > 0 then
        FV.Print("Während des Kampfes: " .. uebersprungen .. " weitere Meldungen. Die letzten Gefallenen stehen im Hauptmenü.")
        uebersprungen = 0
    end
    for i, f in ipairs(liste) do
        if i == 1 or not _G.C_Timer then f() else _G.C_Timer.After((i - 1) * 3, f) end
    end
end)

frame:SetScript("OnEvent", function(_, event, ...)
    local list = FV.handlers[event]
    if not list then return end
    for _, fn in ipairs(list) do
        local ok, err = pcall(fn, event, ...)
        if not ok then
            FV.lastError = tostring(err)
            if FussvolkDB and FussvolkDB.debug then FV.Print("Fehler in " .. event .. ": " .. tostring(err)) end
        end
    end
end)

FV.On("ADDON_LOADED", function(_, name)
    if name ~= ADDON then return end
    FussvolkDB = FussvolkDB or {}
    copyDefaults(FussvolkDB, DEFAULTS)
    -- bis 0.3 gab es nur die Glut-Leiste
    if FussvolkDB.options.glutBar == false then FussvolkDB.options.blickGlut = false end
    FussvolkDB.options.glutBar = nil
    -- mit 0.5 entfallen
    FussvolkDB.respects, FussvolkDB.geehrt, FussvolkDB.options.gefahr = nil, nil, nil
    FV.db = FussvolkDB
    FussvolkCharDB = FussvolkCharDB or {}
    copyDefaults(FussvolkCharDB, CHAR_DEFAULTS)
    FV.char = FussvolkCharDB
    FV.char.clipDone, FV.db.outbox = nil, nil
end)

-- Neuer Charakter mit dem Namen eines Gefallenen: Das Spiel lädt dann noch die alten Daten. Die Kennung (GUID) verrät es.
-- Auf Realms ohne Hardcore gilt ein Tod nicht für immer, dort hebt Wiederbelebung ihn auf (praktisch zum Testen).
function FV.CharakterPruefen()
    if not FV.char then return end
    local guid = _G.UnitGUID and FV.Safe(_G.UnitGUID("player")) or nil
    local lebt = true
    if _G.UnitIsDeadOrGhost then local ok, tot = pcall(_G.UnitIsDeadOrGhost, "player"); lebt = ok and FV.Safe(tot) == false end
    local stufe = _G.UnitLevel and tonumber(FV.Safe(_G.UnitLevel("player"))) or nil
    local neu = guid and FV.char.guid and guid ~= FV.char.guid
    -- ältere Daten ohne Kennung: lebendig und niedriger als beim Tod kann nur ein neuer Charakter sein
    if not FV.char.guid and FV.char.dead and lebt and stufe and FV.char.death and stufe < (tonumber(FV.char.death.level) or 0) then neu = true end
    if neu then
        local rollen, platz, blick, klein, sort, tafel = FV.char.rollen, FV.char.fenster, FV.char.glutBar, FV.char.blickKlein, FV.char.gefaehrtenSort, FV.char.tafel
        for k in pairs(FV.char) do FV.char[k] = nil end
        copyDefaults(FV.char, CHAR_DEFAULTS)
        FV.char.rollen, FV.char.fenster, FV.char.glutBar, FV.char.blickKlein, FV.char.gefaehrtenSort, FV.char.tafel = rollen, platz, blick, klein, sort, tafel
        FV.char.firstSeen = FV.Now()
        FV.NeuerLauf()
        FV.Print("Neuer Charakter erkannt. Viel Erfolg.")
    elseif FV.char.dead and lebt and FV.IsHardcoreRealm() == false then
        FV.char.dead, FV.char.death = false, nil
        FV.NeuerLauf()
    end
    FV.char.guid = guid or FV.char.guid
end
FV.On("PLAYER_ALIVE", function() if FV.char and FV.char.dead then FV.CharakterPruefen() end end)
FV.On("PLAYER_UNGHOST", function() if FV.char and FV.char.dead then FV.CharakterPruefen() end end)

FV.On("PLAYER_LOGIN", function()
    if FV.Style and FV.Style.FarbenSetzen then FV.Style.FarbenSetzen() end
    FV.CharakterPruefen()
    if FV.RegisterPrefix then FV.RegisterPrefix() end
    FV.RequestRoster()
    if C_Timer then C_Timer.After(4, function() if FV.SendHello then FV.SendHello() end end) end
    FV.Print("geladen, Version " .. FV.VERSION .. ". Ein Klick auf das Siegel an der Minikarte öffnet das Hauptmenü.")
    if FV.db.testMode then FV.Print(FV.RED .. "TESTMODUS aktiv: Regeln werden nicht erzwungen." .. FV.END) end
end)

FV.On("GUILD_ROSTER_UPDATE", function() FV.RebuildRoster() end)

-- Slash-Befehle ---------------------------------------------------------------

SLASH_FUSSVOLK1 = "/fv"
SLASH_FUSSVOLK2 = "/fussvolk"
local msg_roh
local function slash(msg)
    msg_roh = msg
    msg = (msg or ""):lower()
    local cmd, arg = msg:match("^(%S*)%s*(.-)$")
    if cmd == "" then
        if FV.ToggleHaupt then FV.ToggleHaupt() end
    elseif (cmd == "testlabor" or cmd == "test") and FV.Testfassung() then
        FV.ShowTestlabor()
    elseif cmd == "hilfe" or cmd == "help" then
        FV.Print("Alle Funktionen sind auch über das Siegel an der Minikarte erreichbar.")
        FV.Print("Befehle:")
        print("  /fv tode        Die letzten Gefallenen")
        print("  /fv tod         Eigener Tod: für die Website sichern")
        print("  /fv grabspruch <Text>  Inschrift für den Grabstein (bis 60 Zeichen)")
        print("  /fv gefaehrten  Mitglieder, die online sind")
        print("  /fv gruppe      Gruppensuche für Instanzen")
        print("  /fv blick       Übersichtsfenster ein- oder ausblenden")
        print("  /fv tafel       Charaktertafel für den Stream ein- oder ausblenden")
        print("  /fv addons      Erlaubte Addons")
        if FV.BasarOffen() then print("  /fv suche <Text>  /fv biete <Text>  /fv basar   Gilden-Basar") end
        print("  /fv regeln      Regeln anzeigen")
        print("  /fv optionen    Einstellungen")
        print("  /fv einrichten  Einrichtung erneut öffnen")
        print("  /fv code        Freischaltcode eingeben")
        print("  /fv status      Zustand und Regelmodus prüfen")
        print("  /fv selbsttest  Prüft, ob alle benötigten Spielfunktionen verfügbar sind")
        print("  /fv gilde       Kennzahlen der Gilde")
        if FV.DarfOhneGilde() then print("  /fv ohnegilde   Für das Team: mit diesem Charakter ohne Gilde testen, an oder aus") end
        if FV.IstTeam() then print("  /fv versionen   Für das Team: Versionen und nicht erlaubte Addons der Mitglieder") end
        if FV.Testfassung() then
            print("  /fv testmodus an|aus  Regeln nur testen (nicht für den Echtbetrieb)")
            print("  /fv testlabor   Alles mit einer Probegilde ausprobieren")
        end
    elseif cmd == "gilde" then
        if FV.GildenZahlen then FV.ZeigeGilde() end
    elseif cmd == "versionen" or cmd == "wer" then
        if FV.IstTeam() then FV.FrageVersionen() else FV.Print("Diese Übersicht ist dem Team vorbehalten.") end
    elseif cmd == "ohnegilde" and FV.DarfOhneGilde() then
        if FV.GildeOk() then FV.Print("Dieser Charakter ist in der Gilde. Der Test ist nur ohne Gilde möglich.") else FV.SetzeOhneGilde(not FV.char.ohneGilde) end
    elseif cmd == "tode" or cmd == "log" then
        if FV.ToggleLog then FV.ToggleLog() end
    elseif cmd == "tod" then
        if FV.ShowOwnDeath then FV.ShowOwnDeath() end
    elseif cmd == "grabspruch" then
        -- Großschreibung des Originals behalten
        local roh = (msg_roh or ""):match("^%S+%s+(.+)$")
        if roh and roh ~= "" then
            FV.char.grabspruch = FV.Clean60 and FV.Clean60(roh) or roh:sub(1, 60)
            FV.Print("Grabspruch gespeichert: \"" .. FV.char.grabspruch .. "\"")
        else
            FV.Print("Dein Grabspruch: " .. (FV.char.grabspruch and ("\"" .. FV.char.grabspruch .. "\"") or "noch keiner") .. ". /fv grabspruch Dein Text")
        end
    elseif (cmd == "suche" or cmd == "biete") and FV.BasarOffen() then
        local roh = (msg_roh or ""):match("^%S+%s+(.+)$")
        if FV.BasarNeu then FV.BasarNeu(cmd == "suche" and "S" or "B", roh) end
    elseif cmd == "basar" and FV.BasarOffen() then
        if arg == "weg" then if FV.BasarWeg then FV.BasarWeg() end
        elseif FV.ShowBasar then FV.ShowBasar() end
    elseif cmd == "selbsttest" then
        if FV.SelbsttestZeigen then FV.SelbsttestZeigen() end
    elseif cmd == "tafel" then
        FV.db.options.tafel = not FV.db.options.tafel; FV.RefreshTafel()
    elseif cmd == "addons" then
        FV.ShowAddons()
    elseif cmd == "code" then
        FV.ShowCode()
    elseif cmd == "gefaehrten" or cmd == "gefährten" then
        if FV.ShowCompanions then FV.ShowCompanions() end
    elseif cmd == "gruppe" or cmd == "gruppen" or cmd == "lfg" then
        if FV.ShowGruppen then FV.ShowGruppen() end
    elseif cmd == "willkommen" or cmd == "einrichten" then
        if FV.ShowWillkommen then FV.ShowWillkommen() end
    elseif cmd == "blick" then
        FV.db.options.blick = not FV.db.options.blick; if FV.RefreshBlick then FV.RefreshBlick() end
    elseif cmd == "regeln" then
        if FV.ShowRules then FV.ShowRules(false) end
    elseif cmd == "optionen" or cmd == "options" then
        if FV.ShowOptions then FV.ShowOptions() end
    elseif cmd == "status" then
        FV.Print("Version " .. FV.VERSION .. ", Regelversion " .. FV.RULES_VER .. ", akzeptiert: " .. tostring(FV.db.acceptedRules))
        FV.Print("In Gilde: " .. tostring(_G.IsInGuild and _G.IsInGuild()) .. ", Roster bekannt: " .. tostring(FV.rosterReady))
        FV.Print("Testmodus: " .. tostring(FV.db.testMode) .. ", Twitch-Name: " .. tostring(FV.db.handle) .. ", Freischaltcode: " .. (FV.db.code and "vorhanden" or "fehlt") .. ", Zustand: " .. FV.Zustand())
        FV.Print("Eventgilde: " .. tostring(FV.InEventGuild()) .. ", Hardcore-Realm: " .. tostring(FV.IsHardcoreRealm()) .. ", Selber-Finden: " .. tostring(FV.IsSelfFound()) .. ", Regeln aktiv: " .. tostring(FV.RulesActive()) .. ", Test ohne Gilde: " .. tostring(FV.OhneGilde()))
        if FV.lastError then FV.Print("Letzter Fehler: " .. FV.lastError) end
    elseif cmd == "testmodus" and FV.Testfassung() then
        FV.db.testMode = (arg == "an" or arg == "on")
        FV.Print("Testmodus: " .. tostring(FV.db.testMode))
        if FV.SendHello then FV.SendHello() end
    elseif cmd == "testalarm" and FV.Testfassung() then
        if FV.ShowDeathAlert then
            FV.ShowDeathAlert({ name = "Testfigur", class = "KRIEGER", level = 23, zone = "Westfall", killer = "Wildschwein", ts = FV.Now() })
        end
    elseif cmd == "testtod" and FV.Testfassung() then
        -- zeigt das Todesfenster mit Beispieldaten, ohne etwas zu speichern oder zu senden
        if FV.ShowOwnDeath then FV.ShowOwnDeath({ name = "Testfigur", class = "HUNTER", level = 17, zone = "Westfall", killer = "Defias-Schläger", ts = FV.Now(), played = 99000 }) end
    elseif cmd == "teststufe" and FV.Testfassung() then
        if FV.ShowLevelToast then FV.ShowLevelToast("Testfigur", 20) end
    elseif cmd == "debug" then
        FV.db.debug = not FV.db.debug
        FV.Print("Debug: " .. tostring(FV.db.debug))
    else
        FV.Print("Unbekannter Befehl. /fv hilfe")
    end
end

SlashCmdList["FUSSVOLK"] = function(msg)
    local ok, err = pcall(slash, msg)
    if not ok then FV.lastError = tostring(err); FV.Print("Fehler: " .. tostring(err)) end
end
