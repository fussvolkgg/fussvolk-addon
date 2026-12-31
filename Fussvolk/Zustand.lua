-- Fussvolk Hardcore | Zustand.lua
-- Was der Launcher mitgibt, der Freischaltcode und die drei Zustände:
--   "ohne"   kein Freischaltcode: Hinweisfenster mit Eingabe
--   "warten" Code da, noch nicht in der Gilde: Hinweis, dass die Einladung aussteht
--   "gilde"  in der Eventgilde: alle Funktionen und Regeln
--   "fremd"  Charaktere außerhalb des Projekts, sie bleiben unberührt
-- Dazu die Angaben zum Charakter, die der Launcher überträgt: FussvolkDB.charaktere[Name].

local _, FV = ...
FV = _G.FussvolkAddon

-- Launcher.lua steht als erste Datei in der Ladeliste. Wer ohne Launcher spielt, hat sie nicht.
local function launcher(feld, art)
    local l = _G.FussvolkLauncher
    local w = type(l) == "table" and l[feld] or nil
    if type(w) == art then return w end
    return nil
end
FV.Launcher = launcher
-- Am Mac gibt es keinen Launcher, dort lädt man die Datei nach einem Tod auf „Meine Schmiede“ hoch
function FV.MitLauncher() return type(_G.FussvolkLauncher) == "table" end

-- Testfassung fürs Team: Testlabor und Testmodus. Auf dem Testrealm oder wenn der Launcher selbst eine Testfassung ist.
function FV.Testfassung()
    if launcher("test", "boolean") then return true end
    local ok, test = FV.Call(_G.IsTestBuild)
    return ok and FV.Safe(test) == true
end

-- Gildenmeister und Team sind die beiden obersten Ränge (plan/13)
function FV.IstTeam()
    if FV.Testfassung() then return true end
    if not FV.InEventGuild() then return false end
    local ok, _, _, rang = pcall(_G.GetGuildInfo, "player")
    rang = ok and tonumber(FV.Safe(rang)) or nil
    return rang ~= nil and rang <= 1
end

-- Die Glut in Prozent, wie sie der Launcher zuletzt geholt hat. nil, solange sie noch nicht sichtbar ist.
function FV.GlutStand()
    local p = launcher("glut", "number") or (FV.sim and 35)          -- Probegilde: ein Wert zum Ansehen
    if not p then return nil end
    return { prozent = math.max(0, math.min(100, math.floor(p + 0.5))), ts = launcher("stand", "number") }
end

-- Einmal geöffnet bleibt er offen. Bis dahin erwähnt das Addon den Basar nirgends.
function FV.BasarOffen()
    return launcher("basar", "boolean") == true or FV.Testfassung() or (FV.db ~= nil and FV.db.basarOffen == true)
end

-- Freischaltcode ------------------------------------------------------------------------------------------------
-- Drei Blöcke aus je vier Zeichen, A bis Z und 2 bis 9. Ob er gültig ist, weiß nur der Server.
function FV.CodeSauber(t)
    t = tostring(t or ""):upper():gsub("[%s%-]", "")
    if #t ~= 12 or t:find("[^A-Z2-9]") then return nil end
    return t:sub(1, 4) .. "-" .. t:sub(5, 8) .. "-" .. t:sub(9, 12)
end

local function uebernehmen()
    local db = FV.db
    if not db then return end
    db.code = FV.CodeSauber(launcher("code", "string")) or FV.CodeSauber(db.code)
    local twitch = FV.Clean(launcher("twitch", "string") or "")
    if twitch ~= "" then db.handle = twitch end
    if launcher("basar", "boolean") then db.basarOffen = true end
    if not FV.Testfassung() then db.testMode = false end
end

function FV.Zustand()
    if FV.GildeOk() then return "gilde" end
    if (_G.IsInGuild and _G.IsInGuild()) or FV.IsHardcoreRealm() == false then return "fremd" end
    return FV.db and FV.db.code and "warten" or "ohne"
end

-- Angaben zum Charakter für den Launcher ----------------------------------------------------------------------------
function FV.CharakterMelden()
    if not (FV.db and FV.char) or FV.char.dead then return end
    local z = FV.Zustand()
    if z == "fremd" or FV.OhneGilde() then return end
    local name = FV.ShortName(_G.UnitName and _G.UnitName("player"))
    local stufe = _G.UnitLevel and tonumber(FV.Safe(_G.UnitLevel("player"))) or 0
    if not name or stufe < 1 then return end
    local _, klasse = _G.UnitClass("player")
    local _, volk = _G.UnitRace("player")
    FV.db.charaktere[name] = {
        klasse = FV.Safe(klasse) or "", volk = FV.Safe(volk) or "", stufe = stufe,
        seit = FV.char.firstSeen or FV.Now(), gesehen = FV.Now(),
        gilde = z == "gilde", regeln = (FV.db.acceptedRules or 0) >= FV.RULES_VER,
    }
end

-- Fenster ----------------------------------------------------------------------------------------------------------
local code, warten
function FV.ShowCode()
    local S = FV.Style
    if not S then return end
    if not code then
        code = S.Window("FussvolkCode", 560, 318, "Freischaltcode", { zurueck = false, ohneReiter = true, fest = true })
        local t = S.Text(code, "text", 15, S.C.knochen); t:SetPoint("TOPLEFT", 24, -70); t:SetWidth(512)
        t:SetText("Dieses Addon ist noch nicht freigeschaltet. Der Launcher von FUSSVOLK trägt den Code von selbst ein. Starte dafür zuerst den Launcher und danach das Spiel.")
        local u = S.Text(code, "text", 14, S.C.grau); u:SetPoint("TOPLEFT", 24, -146); u:SetWidth(512)
        u:SetText("Ohne Launcher findest du den Code auf „Meine Schmiede“. Zeige ihn nicht im Stream.")
        code.feld = S.Input(code, 312, 38, "Freischaltcode"); code.feld:SetPoint("TOPLEFT", 24, -196); code.feld:SetMaxLetters(20)
        code.ok = S.Button(code, "Freischalten", 188, 38, true); code.ok:SetPoint("TOPRIGHT", -24, -196)
        code.meldung = S.Text(code, "text", 14, S.C.alarm); code.meldung:SetPoint("TOPLEFT", 24, -250); code.meldung:SetWidth(512)
        local function los()
            local c = FV.CodeSauber(code.feld:GetText())
            if not c then code.meldung:SetText("Dieser Code ist unvollständig. Er besteht aus drei Blöcken mit je vier Zeichen."); return end
            FV.db.code = c
            code:Hide()
            FV.Print("Der Freischaltcode ist gespeichert.")
            FV.CharakterMelden(); FV.Anfang()
        end
        code.ok:SetScript("OnClick", los); code.feld:SetScript("OnEnterPressed", los)
        S.Anordnen(code)
    end
    code.feld:SetText(""); code.meldung:SetText("")
    code:Show()
end

-- Die Gilde wird nur einmal gegründet. Wer schon Mitglied war, wartet nur auf die Einladung für den neuen Charakter.
function FV.WartenText()
    local name = FV.MitLauncher() and " Trage deinen Namen auf „Meine Schmiede“ ein. Oder wechsle einmal zur Charakterauswahl, dann meldet ihn der Launcher." or " Trage den Namen deines Charakters auf „Meine Schmiede“ ein, damit das Team dich findet."
    if FV.db.gildeGesehen then
        return "Deine Einladung steht aus", "Das Team lädt deinen neuen Charakter in die Gilde ein." .. name
    end
    return "Die Gilde wird gerade gegründet", "Sobald sie steht, lädt dich das Team ein. Bitte beginne erst dann zu spielen." .. name
end
function FV.ShowWarten()
    local S = FV.Style
    if not S then return end
    if not warten then
        local team = FV.DarfOhneGilde()
        warten = S.Window("FussvolkWarten", 560, team and 304 or 268, "Fussvolk", { zurueck = false, ohneReiter = true, fest = true })
        warten.t = S.Text(warten, "title", 19, S.C.gold); warten.t:SetPoint("TOP", 0, -72); warten.t:SetJustifyH("CENTER")
        warten.d = S.Text(warten, "text", 15, S.C.knochen); warten.d:SetPoint("TOP", 0, -108); warten.d:SetWidth(500); warten.d:SetJustifyH("CENTER")
        local u = S.Text(warten, "text", 14, S.C.grau); u:SetPoint("BOTTOM", 0, team and 58 or 22); u:SetWidth(500); u:SetJustifyH("CENTER")
        u:SetText("Mit der Aufnahme in die Gilde gelten die Regeln.")
        if team then
            warten.test = S.Check(warten, "Team: ohne Gilde testen", function() return FV.char.ohneGilde end, FV.SetzeOhneGilde, 204)
            warten.test:SetPoint("BOTTOM", 0, 18)
        end
        S.Anordnen(warten)
    end
    local a, b = FV.WartenText()
    warten.t:SetText(a); warten.d:SetText(b)
    warten:Show()
end

-- Was steht an? Nach dem Einloggen und sobald sich der Zustand ändert, nie mitten im Kampf.
local gezeigt = {}
function FV.Anfang()
    if not (FV.db and FV.char) or FV.char.dead then return end
    if FV.InKampf() then if C_Timer then C_Timer.After(10, FV.Anfang) end; return end
    local z = FV.Zustand()
    if code and z ~= "ohne" then code:Hide() end
    if warten and z ~= "warten" then warten:Hide() end
    if z ~= "gilde" and FV.OhneGilde() then return end
    if z == "gilde" then
        FV.char.ohneGilde = false
        FV.db.gildeGesehen = true
        if FV.WillkommenPruefen() then return end
        if (FV.db.acceptedRules or 0) < FV.RULES_VER then FV.ShowRules(true) end
    elseif not gezeigt[z] then
        gezeigt[z] = true
        if z == "ohne" then FV.ShowCode() elseif z == "warten" then FV.ShowWarten() end
    end
end

local letzter
local function pruefen()
    if not letzter then return end                                     -- erst wenn das Einloggen durch ist
    local z = FV.Zustand()
    if z == letzter then return end
    letzter = z
    if z == "gilde" then
        FV.Print("Du bist in der Gilde. Ab jetzt gelten die Regeln.")
        if FV.SendHello then FV.SendHello() end
        if C_Timer then C_Timer.After(15, FV.AddonHinweis) end
    end
    FV.CharakterMelden(); FV.Anfang()
    if FV.RefreshHaupt then FV.RefreshHaupt() end
    if FV.RefreshBlick then FV.RefreshBlick() end
end

FV.On("PLAYER_LOGIN", function()
    uebernehmen()
    if FV.char and not FV.char.firstSeen then FV.char.firstSeen = FV.Now() end
    -- Den Gildennamen kennt das Spiel erst kurz nach dem Einloggen
    if C_Timer then C_Timer.After(5, function() letzter = FV.Zustand(); FV.CharakterMelden(); FV.Anfang() end) end
end)
FV.On("PLAYER_GUILD_UPDATE", function(_, wer)
    if wer and FV.Safe(wer) ~= "player" then return end
    FV.RequestRoster()
    if C_Timer then C_Timer.After(2, pruefen) else pruefen() end
end)
FV.On("GUILD_ROSTER_UPDATE", pruefen)
FV.On("PLAYER_LEVEL_UP", function() if C_Timer then C_Timer.After(1, FV.CharakterMelden) end end)
FV.On("PLAYER_LOGOUT", FV.CharakterMelden)                             -- auch beim Neuladen, kurz bevor das Spiel speichert
