-- Fussvolk Hardcore | Deaths.lua
-- Eigene Tode erkennen, an die Gilde melden, empfangen, speichern, anzeigen.

local _, FV = ...
FV = _G.FussvolkAddon

local MAX_DEATHS = 200

-- Nachricht kodieren / dekodieren ---------------------------------------------------
-- D^name^klasse^level^volk^zone^ts^played^killer^v^0^grabspruch^streamname   (die Null war früher die Glut)
-- Addon-Nachrichten dürfen höchstens 255 Bytes lang sein. Wird es zu lang, wird der Grabspruch gekürzt.
-- Pflichtfelder bleiben immer vollständig.
local MAX_NACHRICHT = 250
function FV.EncodeDeath(d)
    local function bau(spruch)
        return table.concat({
            "D", FV.Clean(d.name), FV.Clean(d.class), tostring(d.level or 0), FV.Clean(d.race),
            FV.Clean(d.zone), tostring(d.ts or 0), tostring(d.played or 0), FV.Clean(d.killer), FV.VERSION,
            "0", spruch, FV.Clean60(d.handle or ""),
        }, "^")
    end
    local spruch = FV.Clean60(d.grabspruch or "")
    local msg = bau(spruch)
    if #msg > MAX_NACHRICHT then spruch = FV.CutUtf8(spruch, math.max(0, #spruch - (#msg - MAX_NACHRICHT))); msg = bau(spruch) end
    return msg
end

function FV.DecodeDeath(msg)
    local p = FV.Split(msg, "^")
    if p[1] ~= "D" or #p < 9 then return nil end
    local stufe, ts = FV.Zahl(p[4], 1, 60), FV.Zahl(p[7], 1, 4e9)
    if not (stufe and ts) then return nil end
    local d = {
        name = p[2], class = p[3], level = math.floor(stufe), race = p[5], zone = p[6],
        ts = math.floor(ts), played = FV.Zahl(p[8], 0, 4e8) or 0, killer = p[9], ver = p[10],
        grabspruch = (p[12] and p[12] ~= "") and p[12] or nil,
        handle = (p[13] and p[13] ~= "") and p[13] or nil,
    }
    if d.name == "" then return nil end
    d.id = d.name .. "-" .. tostring(d.ts)
    return d
end

-- Speichern ---------------------------------------------------------------------------
function FV.StoreDeath(d, source)
    local db = FV.db
    if not db then return false end
    d.id = d.id or (d.name .. "-" .. tostring(d.ts))
    if db.seenIds[d.id] then return false end
    db.seenIds[d.id] = true
    d.source = source           -- "self" oder "witness"
    d.uploaded = false
    table.insert(db.deaths, d)
    while #db.deaths > MAX_DEATHS do
        -- eigene Tode bleiben, sie zählen für Versuch und längsten Lauf
        local i = 1
        while i < #db.deaths and db.deaths[i].source == "self" do i = i + 1 end
        local old = table.remove(db.deaths, i)
        if old then db.seenIds[old.id] = nil end
    end
    if FV.RefreshLog then FV.RefreshLog() end
    return true
end

-- Senden -----------------------------------------------------------------------------------
function FV.RegisterPrefix()
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
        FV.Call(C_ChatInfo.RegisterAddonMessagePrefix, FV.PREFIX)
    end
end

-- In Instanzen sind Addon-Nachrichten seit Midnight gesperrt. Was nicht rausgeht,
-- kommt in einen Postausgang und wird nach dem Verlassen der Instanz nachgeschickt.
local function inInstance()
    if not _G.IsInInstance then return false end
    local ok, inside = pcall(_G.IsInInstance)
    return ok and FV.Safe(inside) == true
end

-- Sperrt das Spiel gerade Nachrichten von Addons? Das gilt für manche Kämpfe, nicht zwingend für die ganze Instanz.
local function gesperrt()
    local fn = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
    if not fn then return inInstance() end
    local ok, zu = pcall(fn)
    return not ok or FV.Safe(zu) ~= false
end

-- Der Postausgang gehört zum Charakter: Nur er selbst kann seinen Tod melden, ein anderer Absender zählt nicht.
local function queue(msg)
    if not FV.char then return end
    FV.char.outbox = FV.char.outbox or {}
    local box = FV.char.outbox
    for _, m in ipairs(box) do if m == msg then return end end
    table.insert(box, msg)
    while #box > 30 do table.remove(box, 1) end
end

-- fluechtig: Nachrichten wie Positionen, die nur jetzt zählen, kommen nie in die Warteschlange
function FV.SendGuild(msg, fluechtig)
    if not FV.GildeOk() then return false end      -- nie an eine andere Gilde
    if gesperrt() then if not fluechtig then queue(msg) end; return false end
    if C_ChatInfo and C_ChatInfo.SendAddonMessage then
        local ok, res = pcall(C_ChatInfo.SendAddonMessage, FV.PREFIX, msg, "GUILD")
        -- Neuere Clients melden Ablehnungen als Rückgabewert (0 = erfolgreich)
        if ok and (res == nil or res == true or res == 0) then return true end
    end
    if not fluechtig then queue(msg) end
    return false
end

-- An eine einzelne Person, nie in die Warteschlange
function FV.SendAn(name, msg)
    if not FV.GildeOk() or gesperrt() or not (C_ChatInfo and C_ChatInfo.SendAddonMessage) then return false end
    return (pcall(C_ChatInfo.SendAddonMessage, FV.PREFIX, msg, "WHISPER", name))
end

function FV.FlushOutbox()
    local box = FV.char and FV.char.outbox
    if not box or #box == 0 or gesperrt() or not FV.GildeOk() then return end
    FV.char.outbox = {}
    for i, msg in ipairs(box) do
        if C_Timer then C_Timer.After(i * 0.5, function() FV.SendGuild(msg) end) else FV.SendGuild(msg) end
    end
end

FV.On("PLAYER_ENTERING_WORLD", function() if C_Timer then C_Timer.After(5, FV.FlushOutbox) end end)
FV.On("ZONE_CHANGED_NEW_AREA", function() if C_Timer then C_Timer.After(3, FV.FlushOutbox) end end)
-- Sobald der Kampf vorbei ist oder das Spiel die Sperre aufhebt, geht eine wartende Todesmeldung hinaus
for _, ereignis in ipairs({ "PLAYER_REGEN_ENABLED", "ENCOUNTER_END", "ADDON_RESTRICTION_STATE_CHANGED" }) do
    pcall(FV.On, ereignis, function()
        local box = FV.char and FV.char.outbox
        if box and #box > 0 and C_Timer then C_Timer.After(1, FV.FlushOutbox) end
    end)
end

-- Eigener Tod -------------------------------------------------------------------------------
-- Woran jemand gestorben ist, weiß das Spiel selbst (Todesübersicht, der erste Eintrag ist der tödliche Treffer).
-- Fehlt sie, gilt der letzte Gegner, den man im Kampf im Ziel hatte. Verbündete zählen nie.
local lastTarget, lastTargetTs, imKampf = nil, 0, false

local function gegnerMerken()
    local t = _G.UnitName and FV.Safe(_G.UnitName("target"))
    if not t then return end
    local ok, freund = pcall(_G.UnitIsFriend, "player", "target")
    if ok and FV.Safe(freund) then return end
    lastTarget, lastTargetTs = t, FV.Now()
end
FV.On("PLAYER_REGEN_DISABLED", function() lastTarget, imKampf = nil, true; gegnerMerken() end)
FV.On("PLAYER_TARGET_CHANGED", function() if imKampf then gegnerMerken() end end)
FV.On("PLAYER_REGEN_ENABLED", function() imKampf = false; if lastTarget then lastTargetTs = FV.Now() end end)

local function killerGuess()
    if lastTarget and (imKampf or (FV.Now() - lastTargetTs) < 10) then return lastTarget end
    return "unbekannt"
end

local UMGEBUNG = { FALLING = "Sturz", DROWNING = "Ertrinken", FATIGUE = "Erschöpfung", FIRE = "Feuer", LAVA = "Lava", SLIME = "Schleim" }
function FV.Todesursache()
    local r = _G.C_DeathRecap
    if not (r and r.GetRecapEvents) then return nil end
    local ok, was = pcall(function()
        local e = (r.GetRecapEvents() or {})[1]
        if type(e) ~= "table" then return nil end
        if FV.Safe(e.event) == "ENVIRONMENTAL_DAMAGE" then return UMGEBUNG[string.upper(FV.Safe(e.environmentalType) or "")] or "Umgebung" end
        local von = not FV.Safe(e.hideCaster) and FV.Safe(e.sourceName) or nil
        if von == "" or von == FV.Safe(_G.UnitName("player")) then von = nil end
        return von or FV.Safe(e.spellName)
    end)
    return ok and type(was) == "string" and was ~= "" and was or nil
end

-- Ort auf der Karte (für eine spätere Friedhofskarte). Kein Kampfwert, sollte erlaubt sein; sonst leer.
local function mapSpot()
    local m = _G.C_Map
    if not (m and m.GetBestMapForUnit and m.GetPlayerMapPosition) then return nil end
    local ok, id = pcall(m.GetBestMapForUnit, "player")
    id = ok and FV.Safe(id) or nil
    if not id then return nil end
    local ok2, pos = pcall(m.GetPlayerMapPosition, id, "player")
    if not ok2 or not pos or not pos.GetXY then return nil end
    local ok3, x, y = pcall(pos.GetXY, pos)
    x, y = ok3 and FV.Safe(x) or nil, ok3 and FV.Safe(y) or nil
    if not (x and y) then return nil end
    return id, math.floor(x * 1000 + 0.5), math.floor(y * 1000 + 0.5)
end

function FV.BuildOwnDeath()
    local _, classFile = _G.UnitClass("player")
    local _, raceFile = _G.UnitRace("player")
    local zone = (_G.GetRealZoneText and _G.GetRealZoneText()) or ""
    if zone == "" and _G.GetZoneText then zone = _G.GetZoneText() end
    return {
        name = _G.UnitName("player"),
        class = classFile or "",
        race = raceFile or "",
        level = _G.UnitLevel("player") or 0,
        zone = zone,
        ts = FV.Now(),
        played = FV.Gespielt(),
        killer = killerGuess(),
        ver = FV.VERSION,
        handle = FV.db and FV.db.handle or nil,
        ohneGilde = FV.OhneGilde() or nil,       -- Probe des Teams, der Server nimmt sie nur vom Team an
        grabspruch = FV.char and FV.char.grabspruch or nil,
        map = select(1, mapSpot()), x = select(2, mapSpot()), y = select(3, mapSpot()),
    }
end

local reportedDeath = false
function FV.NeuerLauf() reportedDeath = false; if FV.RefreshBlick then FV.RefreshBlick() end end

-- Schutz gegen Fehlmeldungen: Totstellen (Jäger), Geist des Erlösers (Priester) und Ähnliches.
-- Gemeldet wird erst, wenn der Charakter nach kurzer Zeit wirklich tot oder Geist ist.
function FV.IsReallyDead()
    if _G.UnitIsFeignDeath then
        local ok, feign = pcall(_G.UnitIsFeignDeath, "player")
        if ok and FV.Safe(feign) then return false end
    end
    if _G.UnitIsDeadOrGhost then
        local ok, dead = pcall(_G.UnitIsDeadOrGhost, "player")
        if ok and FV.Safe(dead) ~= nil then return dead == true end
    end
    return true -- ohne Prüfmöglichkeit dem Ereignis glauben
end

function FV.ReportOwnDeath(d)
    if reportedDeath or (FV.char and FV.char.dead) then return end
    reportedDeath = true
    FV.StoreDeath(d, "self")
    FV.char.dead, FV.char.death = true, d
    if not d.ohneGilde then FV.db.letzterTod = { name = d.name, level = d.level, zone = d.zone, ts = d.ts } end
    FV.db.letzterSpruch = d.grabspruch
    d.gemeldet = FV.SendGuild(FV.EncodeDeath(d)) or nil
    if FV.db.options.guildLine and _G.SendChatMessage and FV.GildeOk() then
        FV.Call(_G.SendChatMessage,
            string.format("[Fussvolk] %s (Stufe %d) ist gefallen: %s, %s.", d.name, d.level, d.zone, d.killer), "GUILD")
    end
    FV.ShowDeathAlert(d)
    FV.Print(FV.RED .. "Dein Charakter ist gefallen." .. FV.END ..
        (FV.MitLauncher() and " Mit „Tod sichern“ überträgt ihn der Launcher an die Website." or " Mit „Tod sichern“ steht er in deiner Datei. Lade sie danach auf „Meine Schmiede“ hoch."))
    if FV.ShowOwnDeath then FV.ShowOwnDeath() end
    -- Zweiter Sendeversuch, falls die erste Nachricht beim Geist-Wechsel verloren geht
    if C_Timer then C_Timer.After(8, function() FV.SendGuild(FV.EncodeDeath(d)) end) end
end

FV.On("PLAYER_DEAD", function()
    if not FV.TodZaehlt() then return end          -- andere Charaktere gehen die Gilde und die Website nichts an
    if reportedDeath or (FV.char and FV.char.dead) then return end
    local d = FV.BuildOwnDeath() -- sofort erfassen: Ziel, Zone, Zeit
    if C_Timer then
        C_Timer.After(1.5, function()
            if not FV.IsReallyDead() then return end
            d.killer = FV.Todesursache() or d.killer   -- die Übersicht steht erst kurz nach dem Tod bereit
            FV.ReportOwnDeath(d)
        end)
    elseif FV.IsReallyDead() then
        FV.ReportOwnDeath(d)
    end
end)

-- Beim Neuladen oder Ausloggen schreibt das Spiel die Daten, erst dann kann der Launcher den Tod übertragen
FV.On("PLAYER_LOGOUT", function()
    if FV.char and FV.char.dead and FV.char.death then FV.char.death.gesichert = true end
end)

-- Tot eingeloggt, etwa nach einem Verbindungsabbruch: Dann kam das Ereignis nie an. Auch dieser Tod zählt (Regel 4).
-- Nur auf dem Hardcore-Realm, sonst wäre der Geist vielleicht gerade auf dem Weg zu seiner Leiche.
function FV.TodNachholen()
    if not (_G.UnitIsDeadOrGhost and FV.char) or FV.char.dead or FV.IsHardcoreRealm() ~= true or not FV.TodZaehlt() then return false end
    if not FV.IsReallyDead() then return false end
    FV.ReportOwnDeath(FV.BuildOwnDeath())
    return true
end
FV.On("PLAYER_LOGIN", function() if C_Timer then C_Timer.After(8, FV.TodNachholen) end end)

-- Empfang -------------------------------------------------------------------------------------
-- Was ein Mitglied höchstens schicken kann: Anzahl je Zeitraum in Sekunden. Alles darüber wird still verworfen.
local GRENZEN = { D = { 4, 600 }, L = { 4, 600 }, H = { 12, 60 }, Q = { 2, 60 }, B = { 15, 60 }, X = { 15, 60 }, G = { 20, 60 }, A = { 10, 60 }, Z = { 10, 60 }, P = { 40, 60 } }
local gezaehlt = {}
local function zuViel(who, kind)
    local g = GRENZEN[kind]
    if not g then return true end                 -- unbekannte Art
    local schluessel, jetzt = kind .. who, FV.Now()
    local z = gezaehlt[schluessel]
    if not z or jetzt - z.seit >= g[2] or jetzt < z.seit then gezaehlt[schluessel] = { seit = jetzt, n = 1 }; return false end
    z.n = z.n + 1
    return z.n > g[1]
end
function FV.ZaehlerLeeren() gezaehlt = {} end
local FRUEHER, SPAETER = 3 * 86400, 300           -- so alt darf ein Tod sein (Postausgang), so weit darf eine Uhr vorgehen

FV.On("CHAT_MSG_ADDON", function(_, prefix, text, channel, sender)
    prefix, text, sender = FV.Safe(prefix), FV.Safe(text), FV.Safe(sender)
    if prefix ~= FV.PREFIX or type(text) ~= "string" then return end
    channel = FV.Safe(channel)
    if not (channel == "GUILD" or channel == "WHISPER") or not FV.GildeOk() then return end   -- nur aus der Eventgilde
    local who = FV.ShortName(sender)
    if not who or #text > 255 then return end
    if who == FV.ShortName(_G.UnitName("player")) then return end -- eigene Nachricht
    if FV.rosterReady and not FV.IsGuildmate(who) then return end -- nur Gildenmitglieder

    local kind = text:sub(1, 1)
    -- Geflüstert kommt nur die Antwort auf eine Versionsfrage des Teams
    if channel == "WHISPER" and (kind ~= "H" or not FV.rosterReady) then return end
    if zuViel(who, kind) then return end
    -- Formatzeichen des Spiels könnten Bilder über den Bildschirm legen oder falsche Links zeigen
    text = text:gsub("[|%c]", " ")
    if kind == "D" then
        local d = FV.DecodeDeath(text)
        -- Jeder meldet nur den eigenen Tod. Sonst könnte ein Mitglied jeden anderen für tot erklären.
        local jetzt = FV.Now()
        if d and d.name == who and d.ts >= jetzt - FRUEHER and d.ts <= jetzt + SPAETER and FV.StoreDeath(d, "witness") then
            if FV.db.options.alerts then FV.ShowDeathAlert(d) end
        end
    elseif kind == "L" then
        if FV.OnLevelMessage then FV.OnLevelMessage(text, who) end
    elseif kind == "H" then
        if FV.OnHello then FV.OnHello(who, text, channel == "WHISPER") end
    elseif kind == "Q" and text == "Q" then
        if FV.OnVersionFrage then FV.OnVersionFrage(who, sender) end
    elseif kind == "B" or kind == "X" then
        if FV.OnBasarMessage and FV.BasarOffen() then FV.OnBasarMessage(who, text) end
    elseif kind == "G" or kind == "A" or kind == "Z" then
        if FV.OnGruppenNachricht then FV.OnGruppenNachricht(who, text) end
    elseif kind == "P" then
        if FV.OnPosition then FV.OnPosition(who, text) end
    end
end)

-- Alarm-Anzeige (Fussvolk-Look) ------------------------------------------------------------------
local alert
local function makeAlert()
    local S = FV.Style
    local f = S.Banner("FussvolkAlert", 540, 104)
    f:SetPoint("TOP", UIParent, "TOP", 0, -150)
    local icon = S.Symbol(f, "grab", 58, S.C.knochen); icon:SetPoint("LEFT", 20, 0)
    f.title = S.Text(f, "title", 24, S.C.alarm); f.title:SetPoint("TOPLEFT", icon, "TOPRIGHT", 16, 2)
    f.sub = S.Text(f, "bold", 14, S.C.knochen); f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -5)
    f.foot = S.Text(f, "text", 13, S.C.gold); f.foot:SetPoint("TOPLEFT", f.sub, "BOTTOMLEFT", 0, -4)
    return f
end

local CLASS_DE = {
    WARRIOR = "Krieger", PALADIN = "Paladin", HUNTER = "Jäger", ROGUE = "Schurke", PRIEST = "Priester",
    SHAMAN = "Schamane", MAGE = "Magier", WARLOCK = "Hexenmeister", DRUID = "Druide", DEATHKNIGHT = "Todesritter",
    KRIEGER = "Krieger",
}
function FV.ClassName(c) return CLASS_DE[tostring(c):upper()] or tostring(c) end

function FV.ShowDeathAlert(d)
    if not (_G.CreateFrame and _G.UIParent and FV.Style) then return end
    if FV.Aufschieben(FV.ShowDeathAlert, d) then return end
    alert = alert or makeAlert()
    alert.title:SetText(tostring(d.name or "?") .. " ist gefallen")
    alert.sub:SetText(FV.Upper(string.format("%s, Stufe %s, %s - %s", FV.ClassName(d.class), tostring(d.level), tostring(d.zone), tostring(d.killer))))
    alert.foot:SetText(FV.Upper(FV.StreamerVon(d) ~= "" and ("Streamer: " .. FV.StreamerVon(d)) or "Details unter Die Gefallenen"))
    alert:Flash(8)
    if FV.db.options.sound and _G.PlaySound then FV.Call(_G.PlaySound, 8959) end
end
