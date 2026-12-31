-- Fussvolk Hardcore | Social.lua
-- Handshake, Streamer-Handles, Chat-Kennzeichnung, Level-Meilensteine.

local _, FV = ...
FV = _G.FussvolkAddon

-- Was man mit einem Gildenmitglied tun kann: Linksklick flüstert, Rechtsklick öffnet das Menü
-- text: steht schon in der Chatzeile, abschicken muss man selbst
function FV.Anfluestern(name, text)
    if FV.ProbeMitglied(name) then FV.Print("Probegilde: Im Spiel würdest du " .. name .. " jetzt anflüstern."); return end
    local auf = (_G.ChatFrameUtil and _G.ChatFrameUtil.OpenChat) or _G.ChatFrame_OpenChat
    if text and auf and FV.Call(auf, "/w " .. name .. " " .. text) then return end
    local f = (_G.ChatFrameUtil and _G.ChatFrameUtil.SendTell) or _G.ChatFrame_SendTell
    FV.Call(f, name)
end

function FV.InMeinerGruppe(name)
    if FV.ProbeMitglied(name) then return false end
    for _, m in ipairs(FV.GruppeLesen(5)) do if m.name == name and name ~= FV.ShortName(_G.UnitName("player")) then return true end end
    return false
end

-- Warum Einladen gerade nicht geht, nil wenn es geht
function FV.EinladenGesperrt(name)
    if FV.InMeinerGruppe(name) then return "Ist bereits in deiner Gruppe." end
    if not FV.BinAnfuehrer() then return "Nur die Gruppenleitung kann einladen." end
    if not (_G.IsInRaid and _G.IsInRaid()) and #FV.GruppeLesen(5) >= 5 then return "Deine Gruppe ist vollständig." end
end

function FV.Einladen(name)
    if FV.ProbeMitglied(name) then FV.Print("Probegilde: Im Spiel erhielte " .. name .. " jetzt eine Einladung."); return true end
    local warum = FV.EinladenGesperrt(name)
    if warum then FV.Print(warum); return false end
    local f = (_G.C_PartyInfo and _G.C_PartyInfo.InviteUnit) or _G.InviteUnit
    if FV.Call(f, name) then FV.Print(name .. " wurde eingeladen."); return true end
    FV.Print("Die Einladung ist fehlgeschlagen. Alternative: /invite " .. name)
    return false
end

function FV.MitgliedMenue(name)
    local S = FV.Style
    if not (S and name) or name == FV.ShortName(_G.UnitName("player")) then return end
    local m = FV.ProbeMitglied(name) or FV.db.members[name]
    local p = {
        { "sprechen", "Anflüstern", function() FV.Anfluestern(name) end },
        { "gruppe", "In die Gruppe einladen", function() FV.Einladen(name) end, gesperrt = FV.EinladenGesperrt(name) },
    }
    if m and m.handle and m.handle ~= "" then
        p[#p + 1] = { "stream", "Twitch-Kanal kopieren", function() S.MenueKopieren("twitch.tv/" .. m.handle) end, bleibt = true }
    end
    if FV.InDerNaehe(name) and not (_G.WorldMapFrame and _G.WorldMapFrame.IsShown and _G.WorldMapFrame:IsShown()) then
        p[#p + 1] = { "karte", "Auf der Karte zeigen", function() if _G.ToggleWorldMap then FV.Call(_G.ToggleWorldMap) end end, gesperrt = FV.InKampf() and "Im Kampf kann die Karte nicht geöffnet werden." or nil }
    end
    S.Menue(name, nil, p)
end
-- Für alle Listen: linke Taste flüstert, rechte öffnet das Menü
function FV.MitgliedKlick(name, taste)
    if not name or name == FV.ShortName(_G.UnitName("player")) then return end
    if taste == "RightButton" then FV.MitgliedMenue(name) else FV.Anfluestern(name) end
end

-- Handshake: H^handle^version^testmodus^bestätigte Regelversion^0^gemeinsam streamen (1/0)^Rollen (z. B. TD)^nicht erlaubte Addons
-- Nicht erlaubte Addons gehen nur an das Team, wenn es danach fragt (an: voller Name), nie an die ganze Gilde.
function FV.SendHello(an)
    if not FV.db then return end
    an = type(an) == "string" and an or nil
    local msg = table.concat({ "H", FV.Clean(FV.db.handle or ""), FV.VERSION, FV.db.testMode and "1" or "0", tostring(FV.db.acceptedRules or 0), "0", FV.db.gemeinsam and "1" or "0", FV.MeineRollen(), an and FV.FremdeAddonsKurz() or "" }, "^")
    if an then FV.SendAn(an, msg) else FV.SendGuild(msg) end
end

-- Versionen vergleichen: "0.10.1" > "0.9.3"
function FV.NewerVersion(a, b)
    local function teile(v) local t = {} for n in tostring(v or ""):gmatch("%d+") do t[#t + 1] = tonumber(n) end return t end
    local x, y = teile(a), teile(b)
    for i = 1, math.max(#x, #y) do
        local m, n = x[i] or 0, y[i] or 0
        if m ~= n then return m > n end
    end
    return false
end

local updateGemeldet = false
-- direkt: geflüsterte Antwort auf eine Frage des Teams. Nur dort stehen die Addons, dann heißt leer auch wirklich keine.
function FV.OnHello(who, text, direkt)
    if not who then return end
    local p = FV.Split(text, "^")
    local alt = FV.db.members[who]
    local handle = p[2] and #p[2] <= 25 and p[2]:match("^[%w_]+$") or ""        -- so sehen Twitch-Namen aus
    local ver = p[3] and #p[3] <= 12 and p[3]:match("^%d+%.%d+%.%d+$") or "?"
    FV.db.members[who] = { handle = handle, ver = ver, testMode = p[4] == "1", rules = FV.Zahl(p[5], 0, 999), stream = p[7] == "1", rollen = FV.RollenSauber(p[8]), addons = p[9] and p[9] ~= "" and FV.CutUtf8(p[9], 90) or (not direkt and alt and alt.addons) or nil, seen = FV.Now() }
    if not updateGemeldet and FV.NewerVersion(ver, FV.VERSION) then
        updateGemeldet = true
        FV.Print("Eine neuere Version des Addons ist verfügbar (" .. ver .. "). Der Launcher installiert sie, sobald das Spiel geschlossen ist.")
    end
    if FV.RefreshBlick then FV.RefreshBlick() end
end

-- Die Gilde in Zahlen: Mitglieder, online, Stufen, Klassen, Gefallene
function FV.GildenZahlen()
    local z = { mitglieder = 0, online = 0, summe = 0, hoechste = 0, sechzig = 0, klassen = {}, gefallen = 0 }
    for _, m in pairs(FV.rosterInfo or {}) do
        z.mitglieder = z.mitglieder + 1
        if m.online then z.online = z.online + 1 end
        z.summe = z.summe + m.level
        if m.level > z.hoechste then z.hoechste = m.level end
        if m.level >= 60 then z.sechzig = z.sechzig + 1 end
        local k = FV.ClassName and FV.ClassName(m.klasse) or tostring(m.klasse)
        z.klassen[k] = (z.klassen[k] or 0) + 1
    end
    for _, d in ipairs(FV.db and FV.db.deaths or {}) do if not d.test then z.gefallen = z.gefallen + 1 end end
    z.schnitt = z.mitglieder > 0 and math.floor(z.summe / z.mitglieder + 0.5) or 0
    return z
end

function FV.ZeigeGilde()
    if FV.RequestRoster then FV.RequestRoster() end
    local z = FV.GildenZahlen()
    FV.Print(string.format("Die Gilde: %d Mitglieder, davon %d online. Durchschnittliche Stufe %d, höchste Stufe %d.", z.mitglieder, z.online, z.schnitt, z.hoechste))
    local l = {}
    for k, n in pairs(z.klassen) do l[#l + 1] = { k, n } end
    table.sort(l, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
    local t = {}
    for _, e in ipairs(l) do t[#t + 1] = e[1] .. " " .. e[2] end
    if #t > 0 then print("  Klassen: " .. table.concat(t, ", ")) end
    print(string.format("  Stufe 60: %d. Erfasste Tode: %d.", z.sechzig, z.gefallen))
end

-- Versionen der Gilde: Q fragt alle Online-Mitglieder, sie antworten mit ihrem Hello
local letzteFrage, letzteAntwort = -1e9, -1e9
function FV.FrageVersionen()
    local jetzt = FV.Now()
    if jetzt - letzteFrage < 60 then
        FV.Print("Die Abfrage läuft bereits. Bitte in einer Minute erneut versuchen.")
        return
    end
    letzteFrage = jetzt
    if FV.RequestRoster then FV.RequestRoster() end
    FV.SendGuild("Q")
    FV.Print("Versionen der Gilde werden abgefragt ...")
    if _G.C_Timer then _G.C_Timer.After(7, function() FV.ZeigeVersionen(jetzt) end) else FV.ZeigeVersionen(jetzt) end
end

-- Nur das Team darf fragen, die Antwort sieht nur, wer gefragt hat
function FV.OnVersionFrage(who, voll)
    local info = FV.rosterInfo[who or ""]
    if not ((info and info.rang and info.rang <= 1) or FV.Testfassung()) then return end
    local jetzt = FV.Now()
    if jetzt - letzteAntwort < 30 then return end
    letzteAntwort = jetzt
    -- verteilt antworten, damit nicht alle gleichzeitig senden
    local warte = 0.5 + (math.random and math.random() * 4 or 1)
    if _G.C_Timer then _G.C_Timer.After(warte, function() FV.SendHello(voll) end) else FV.SendHello(voll) end
end

-- Liefert eine sortierte Liste { name, ver, hinweis } und die Zahl der Online-Mitglieder ohne Antwort
function FV.VersionsListe(seit)
    local liste, ohne = {}, {}
    local ich = FV.ShortName(_G.UnitName and _G.UnitName("player"))
    for name in pairs(FV.rosterOnline or {}) do
        if name ~= ich then
            local m = FV.db.members[name]
            if m and (m.seen or 0) >= (seit or 0) then
                local h = {}
                if FV.NewerVersion(FV.VERSION, m.ver) then h[#h + 1] = "veraltet" end
                if m.testMode then h[#h + 1] = "Testmodus aktiv" end
                if m.rules and m.rules < FV.RULES_VER then h[#h + 1] = "Regeln nicht bestätigt" end
                if not m.handle or m.handle == "" then h[#h + 1] = "kein Streamname" end
                if m.addons then h[#h + 1] = "nicht erlaubte Addons: " .. m.addons end
                liste[#liste + 1] = { name = name, ver = tostring(m.ver or "?"), hinweis = table.concat(h, ", ") }
            else
                ohne[#ohne + 1] = name
            end
        end
    end
    table.sort(liste, function(a, b) return a.name < b.name end)
    table.sort(ohne)
    return liste, ohne
end

function FV.ZeigeVersionen(seit)
    local liste, ohne = FV.VersionsListe(seit)
    FV.Print(string.format("Versionen: %d mit Addon, %d ohne Antwort. Deine: %s", #liste, #ohne, FV.VERSION))
    for _, e in ipairs(liste) do
        print("  " .. e.name .. ": " .. e.ver .. (e.hinweis ~= "" and (" |cffff7a62(" .. e.hinweis .. ")|r") or ""))
    end
    if #ohne > 0 then print("  Ohne Antwort: " .. table.concat(ohne, ", ")) end
end

-- Level-Meilensteine ----------------------------------------------------------------------
local MILESTONES = { [10] = true, [20] = true, [30] = true, [40] = true, [50] = true, [60] = true }

FV.On("PLAYER_LEVEL_UP", function(_, level)
    level = tonumber(FV.Safe(level))
    if not level or not MILESTONES[level] then return end
    local msg = table.concat({ "L", FV.Clean(_G.UnitName("player")), tostring(level) }, "^")
    FV.SendGuild(msg)
    if FV.OnLevelMessage then FV.OnLevelMessage(msg) end
end)

-- von: der Absender bei fremden Nachrichten. Jeder meldet nur die eigene Stufe.
function FV.OnLevelMessage(text, von)
    if not FV.db.options.levelToasts then return end
    local p = FV.Split(text, "^")
    local name, level = p[2], tonumber(p[3])
    if not name or not MILESTONES[level or 0] or (von and von ~= name) then return end
    FV.Print(string.format("%s hat Stufe %d erreicht.", name, level))
    if level < 60 and FV.ShowLevelToast then FV.ShowLevelToast(name, level) end
end

-- Chat-Kennzeichnung "[FV]" für Gildenmitglieder -----------------------------------------
local chatFilterBroken = false
local function filter(_, _, msg, sender, ...)
    if chatFilterBroken or not (FV.db and FV.db.options.chatTag) then return false end
    local ok, res = pcall(function()
        local who = FV.ShortName(sender)
        if who and FV.IsGuildmate(who) and type(FV.Safe(msg)) == "string" then
            return FV.COLOR .. "[FV]" .. FV.END .. " " .. msg
        end
    end)
    if not ok then chatFilterBroken = true; return false end
    if res then return false, res, sender, ... end
    return false
end

FV.On("PLAYER_LOGIN", function()
    if _G.ChatFrame_AddMessageEventFilter then
        for _, ev in ipairs({ "CHAT_MSG_SAY", "CHAT_MSG_YELL", "CHAT_MSG_PARTY", "CHAT_MSG_PARTY_LEADER",
                              "CHAT_MSG_RAID", "CHAT_MSG_RAID_LEADER", "CHAT_MSG_WHISPER", "CHAT_MSG_GUILD" }) do
            FV.Call(_G.ChatFrame_AddMessageEventFilter, ev, filter)
        end
    end
end)

-- Tooltip: Name bei Twitch -------------------------------------------------------
FV.On("PLAYER_LOGIN", function()
    if not (_G.TooltipDataProcessor and _G.Enum and _G.Enum.TooltipDataType) then return end
    FV.Call(_G.TooltipDataProcessor.AddTooltipPostCall, _G.Enum.TooltipDataType.Unit, function(tt)
        pcall(function()
            local _, unit = tt:GetUnit()
            unit = FV.Safe(unit)
            if not unit or not _G.UnitIsPlayer(unit) then return end
            local name = FV.ShortName(_G.UnitName(unit))
            if not name or not FV.IsGuildmate(name) then return end
            local m = FV.db.members[name]
            local line = FV.COLOR .. "Fussvolk" .. FV.END
            if m and m.handle and m.handle ~= "" then line = line .. ": " .. m.handle end
            tt:AddLine(line)
        end)
    end)
end)
