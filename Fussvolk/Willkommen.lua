-- Fussvolk Hardcore | Willkommen.lua
-- Einrichtung nach der Aufnahme in die Gilde, einmal je Charakter: Rolle, Hinweis zur Position, Regeln (falls noch offen), fertig.
-- Nach einem Tod heißt es „Willkommen zurück“, dann genügt ein Klick. Aufgerufen wird sie von Zustand.lua.

local _, FV = ...
FV = _G.FussvolkAddon

local win
local schritt, letzter = 1, 2

-- Welcher Anlass? "neu" (Addon zum ersten Mal), "zurueck" (nach einem Tod), "charakter" (weiterer Charakter), nil = nichts zeigen
function FV.WillkommenAnlass()
    if not (FV.db and FV.char) or FV.char.willkommen or FV.char.dead then return nil end
    local t = FV.db.letzterTod
    if t and not t.begruesst then return "zurueck", t end
    return FV.db.eingerichtet and "charakter" or "neu"
end

local function fertig(regeln)
    FV.char.willkommen, FV.db.eingerichtet = true, true
    if FV.db.letzterTod then FV.db.letzterTod.begruesst = true end
    if not FV.char.grabspruch then FV.char.grabspruch = FV.db.letzterSpruch end      -- der Grabspruch bleibt nach einem Tod erhalten
    if regeln then FV.db.acceptedRules = FV.RULES_VER end
    if FV.SendHello then FV.SendHello() end
    if FV.CharakterMelden then FV.CharakterMelden() end
    if FV.RefreshBlick then FV.RefreshBlick() end
end

local function zeigen(n)
    local S = FV.Style
    schritt = math.max(1, math.min(letzter, n))
    for i, t in ipairs(win.teile) do
        t:SetShown(i == schritt)
        if i == schritt then S.Bewegen(t, 0, 1, S.ZEIT.normal, function(p) t:SetAlpha(p) end) end
    end
    for i, p in ipairs(win.punkte) do p:SetShown(letzter == 2); p:SetVertexColor(S.rgb(i == schritt and S.C.gold or S.C.stein)) end
    win.vor:SetLabel(schritt < letzter and "Weiter" or (letzter == 2 and "Gelesen und akzeptiert" or "Fertig"))
    win.zur:SetShown(schritt > 1)
    if schritt == 1 then win.gross:SetText(win.kopfText[1]); win.klein:SetText(win.kopfText[2])
    else win.gross:SetText("Die Regeln"); win.klein:SetText("Die acht Regeln der Gilde im Überblick.") end
end

local function bauen()
    local S = FV.Style
    win = S.Window("FussvolkWillkommen", 700, 640, "Willkommen", { zurueck = false, ohneReiter = true, fest = true })
    win.logo = win:CreateTexture(nil, "ARTWORK"); win.logo:SetSize(250, 125); win.logo:SetPoint("TOP", 0, -52); pcall(win.logo.SetTexture, win.logo, S.LOGO)
    win.gross = S.Text(win, "title", 23, S.C.gold); win.gross:SetPoint("TOP", 0, -184); win.gross:SetJustifyH("CENTER")
    win.klein = S.Text(win, "text", 15, S.C.knochen); win.klein:SetPoint("TOP", 0, -217); win.klein:SetJustifyH("CENTER"); win.klein:SetWidth(620)
    win.teile = {}
    for i = 1, 2 do local t = CreateFrame("Frame", nil, win); t:SetPoint("TOPLEFT", 30, -262); t:SetPoint("BOTTOMRIGHT", -30, 78); win.teile[i] = t end

    -- 1: Rolle
    local a = win.teile[1]
    local h = S.Text(a, "title", 17, S.C.gold); h:SetPoint("TOP", 0, -6); h:SetJustifyH("CENTER"); h:SetText("Deine Rolle")
    win.rk = {}
    for i, r in ipairs({ "T", "H", "D" }) do
        local d = S.ROLLE[r]
        local b = S.Button(a, d[3], 170, 56, false); b:SetPoint("TOP", (i - 2) * 182, -38)
        b.label:ClearAllPoints(); b.label:SetPoint("CENTER", 14, 0)
        local s = S.Symbol(b, d[1], 22, d[2]); s:SetPoint("RIGHT", b.label, "LEFT", -8, 0)
        b:SetScript("OnClick", function() FV.RolleUmschalten(r); win.rollenZeigen() end)
        win.rk[r] = b
    end
    function win.rollenZeigen() local m = FV.MeineRollen(); for r, b in pairs(win.rk) do b:Aktiv(m:find(r) ~= nil) end end
    local rh = S.Text(a, "text", 13, S.C.grau); rh:SetPoint("TOP", 0, -104); rh:SetJustifyH("CENTER"); rh:SetText(FV.Upper("Mehrfachauswahl möglich"))
    local ph = S.Text(a, "title", 17, S.C.gold); ph:SetPoint("TOP", 0, -148); ph:SetJustifyH("CENTER"); ph:SetText("Deine Position")
    win.pos = S.Check(a, "Eigene Position mit der Gilde teilen", function() return FV.db.options.positionTeilen end,
        function(v) FV.db.options.positionTeilen = v; if v then FV.PositionSenden(true) end end, 286)
    win.pos:SetPoint("TOP", 0, -176)
    local pt = S.Text(a, "text", 14, S.C.grau); pt:SetPoint("TOP", 0, -210); pt:SetWidth(600); pt:SetJustifyH("CENTER")
    pt:SetText("Nur die Gilde sieht dich auf der Karte, in Dungeons niemand.\nDu kannst das jederzeit in den Einstellungen ändern.")
    local eh = S.Text(a, "text", 13, S.C.grau); eh:SetPoint("BOTTOM", 0, 6); eh:SetWidth(620); eh:SetJustifyH("CENTER")
    eh:SetText(FV.Upper("Grabspruch, Schriftgröße und alles Weitere findest du unter Einstellungen."))

    -- 2: Regeln
    local c = win.teile[2]
    for i, txt in ipairs(FV.RULES_TEXT) do
        local s = S.Symbol(c, FV.RULE_ICONS[i] or "haken", 22, S.C.gold); s:SetPoint("TOPLEFT", 0, -2 - (i - 1) * 36)
        local t = S.Text(c, "text", 14, S.C.knochen); t:SetPoint("LEFT", s, "RIGHT", 14, 0); t:SetWidth(600); t:SetText(txt)
    end

    win.punkte = {}
    for i = 1, 2 do local p = S.Symbol(win, "punkt", 10, S.C.stein); p:SetPoint("BOTTOM", (i - 1.5) * 20, 40); win.punkte[i] = p end
    win.zur = S.Button(win, "Zurück", 150, 42, false); win.zur:SetPoint("BOTTOMLEFT", 24, 22); win.zur:SetScript("OnClick", function() zeigen(schritt - 1) end)
    win.vor = S.Button(win, "Weiter", 240, 42, true); win.vor:SetPoint("BOTTOMRIGHT", -24, 22)
    win.vor:SetScript("OnClick", function()
        if schritt < letzter then zeigen(schritt + 1); return end
        win.regelnOk = letzter == 2
        win:Hide()
        FV.Print("Einrichtung abgeschlossen. Das Hauptmenü öffnet sich über das Siegel an der Minikarte.")
    end)
    -- Egal wie es zugeht: Es kommt bei diesem Charakter nicht wieder. Offene Regeln bleiben offen und erscheinen beim nächsten Einloggen.
    win:HookScript("OnHide", function() if win.offen then win.offen = false; fertig(win.regelnOk); win.regelnOk = false end end)
    S.Anordnen(win)
end

-- anlass nil: aus den Einstellungen geöffnet
function FV.ShowWillkommen(anlass, tod)
    local S = FV.Style
    if not S then return end
    if not win then bauen() end
    local ich = FV.ShortName(_G.UnitName("player")) or ""
    win.anlass = anlass or "charakter"
    if anlass == "zurueck" and tod then
        win.kopfText = { "Willkommen zurück, " .. ich .. ".",
            "Gefallen: " .. tostring(tod.name) .. ", Stufe " .. tostring(tod.level) .. ", " .. tostring(tod.zone) .. ". Bitte prüfe deine Rolle." }
    elseif anlass == "neu" then
        win.kopfText = { "Willkommen bei Fussvolk, " .. ich .. ".", "Wähle deine Rolle, danach folgen die Regeln." }
    else
        win.kopfText = { "Hallo, " .. ich .. ".", "Bitte wähle die Rolle für diesen Charakter." }
    end
    win.title:SetText(anlass == "zurueck" and "Willkommen zurück" or "Willkommen")
    letzter = (FV.db.acceptedRules or 0) < FV.RULES_VER and 2 or 1
    win.rollenZeigen()
    win.offen, win.regelnOk = true, false
    zeigen(1)
    win:Show()
end

function FV.WillkommenPruefen()
    local anlass, tod = FV.WillkommenAnlass()
    if not anlass then return false end
    FV.ShowWillkommen(anlass, tod)
    return true
end
