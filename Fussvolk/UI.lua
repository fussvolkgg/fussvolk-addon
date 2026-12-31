-- Fussvolk Hardcore | UI.lua
-- Regeln, Die letzten Gefallenen, Dein Lauf (Todesfenster), Einstellungen, Stufen-Einblendung, Minimap-Knopf.
-- Alle Fenster im Fussvolk-Look (Style.lua).

local _, FV = ...
FV = _G.FussvolkAddon
local S

local function style() S = S or FV.Style; return S end

-- Regeln -----------------------------------------------------------------------------------------
FV.RULE_ICONS = { "stream", "herz", "leute", "grab", "auge", "rad", "sprechen", "blitz" }

local rules
function FV.ShowRules(firstTime)
    style()
    if not rules then
        local n = #FV.RULES_TEXT
        rules = S.Window("FussvolkRules", 660, 150 + n * 58, "Die Regeln")
        local y = -66
        for i, txt in ipairs(FV.RULES_TEXT) do
            local ic = S.Symbol(rules, FV.RULE_ICONS[i] or "haken", 28, S.C.gold); ic:SetPoint("TOPLEFT", 20, y)
            local fs = S.Text(rules, "text", 15, S.C.knochen)
            fs:SetPoint("LEFT", ic, "RIGHT", 14, 0); fs:SetWidth(574)
            fs:SetText(txt)
            y = y - 58
        end
        rules.ok = S.Button(rules, "Gelesen und akzeptiert", 280, 40, true)
        rules.ok:SetPoint("BOTTOM", 0, 36)
        rules.ok:SetScript("OnClick", function()
            FV.db.acceptedRules = FV.RULES_VER
            rules:Hide()
            FV.Print("Regeln akzeptiert (Version " .. FV.RULES_VER .. ").")
            if FV.SendHello then FV.SendHello() end
            -- Ohne Launcher fehlt der Twitch-Name, dann gleich nachfragen
            if not FV.db.handle or FV.db.handle == "" then
                FV.ShowOptions(true)
                FV.Print("Bitte den Twitch-Namen ergänzen, damit Streams zugeordnet werden können.")
            end
        end)
        rules.note = S.Text(rules, "text", 12, S.C.grau)
        rules.note:SetPoint("BOTTOM", 0, 16); rules.note:SetJustifyH("CENTER")
        rules.note:SetText(FV.Upper("Bis zur Bestätigung erscheint dieser Hinweis bei jedem Einloggen."))
        rules.addons = S.Button(rules, "Erlaubte Addons", 280, 40, false); rules.addons:SetPoint("BOTTOM", 0, 36)
        rules.addons:SetScript("OnClick", function() rules:Hide(); FV.ShowAddons() end)
        S.Anordnen(rules)
    end
    local offen = FV.db.acceptedRules < FV.RULES_VER or firstTime
    rules.ok:SetShown(offen); rules.note:SetShown(offen); rules.addons:SetShown(not offen)
    rules:Show()
end

-- Die letzten Gefallenen -------------------------------------------------------------------------------
-- Nur die letzten zehn. Vollständig ist der Friedhof auf der Website.
local log
local ROWS = 10
local selectedId

-- Streamname zu einem Tod: aus der Meldung, sonst aus der Mitgliederliste
function FV.StreamerVon(d)
    if d.handle and d.handle ~= "" then return d.handle end
    local m = FV.db and FV.db.members and FV.db.members[d.name]
    return m and m.handle or ""
end

-- Neueste zuerst, im Testlabor mit erfundenen Einträgen der Probegilde
function FV.LetzteGefallene()
    local l = {}
    for _, quelle in ipairs({ FV.db and FV.db.deaths or {}, FV.sim and FV.sim.tode or {} }) do
        for _, d in ipairs(quelle) do l[#l + 1] = d end
    end
    table.sort(l, function(a, b)
        local x, y = tonumber(a.ts) or 0, tonumber(b.ts) or 0
        if x ~= y then return x > y end
        return tostring(a.id) < tostring(b.id)
    end)
    for i = #l, ROWS + 1, -1 do l[i] = nil end
    return l
end

local SPALTEN = { { "TAG", 0, 104 }, { "NAME", 108, 128 }, { "STREAMER", 240, 118 }, { "STUFE", 362, 44 }, { "GEBIET", 412, 128 }, { "GEFALLEN DURCH", 546, 130 } }
local function logAnordnen(f, k)
    if not f.grave then return end
    f.k = k
    f.kleiner = 0.8; f:SetSize(k and 722 or 960, 444)
    f.grave:SetShown(not k)
end

local function ensureLog()
    if log then return log end
    style()
    log = S.Window("FussvolkLog", 960, 444, "Die letzten Gefallenen", { anordnen = logAnordnen })
    for _, c in ipairs(SPALTEN) do
        local h = S.Text(log, "bold", 12, S.C.bronzeHell); h:SetPoint("TOPLEFT", 22 + c[2], -68); h:SetText(c[1])
    end
    log.rows = {}
    for i = 1, ROWS do
        local r = S.Zeile(log, 30); r:SetSize(690, 30); r:SetPoint("TOPLEFT", 16, -88 - (i - 1) * 30)
        r.sel = r:CreateTexture(nil, "BACKGROUND", nil, 1); r.sel:SetAllPoints(); r.sel:SetColorTexture(S.rgb(S.C.rot, 0.6)); r.sel:Hide()
        r.cells = {}
        for k, c in ipairs(SPALTEN) do
            local fs = S.Text(r, "text", k == 2 and 15 or 13, k == 2 and S.C.knochen or S.C.grau)
            fs:SetPoint("LEFT", 6 + c[2], 0); fs:SetWidth(c[3]); fs:SetWordWrap(false)
            r.cells[k] = fs
        end
        r:SetScript("OnClick", function(self) if self.d then selectedId = self.d.id; FV.RefreshLog() end end)
        log.rows[i] = r
    end
    log.empty = S.Text(log, "title", 16, S.C.grau); log.empty:SetPoint("TOPLEFT", 260, -220); log.empty:SetText("Bisher ist niemand gefallen.")
    log.hinweis = S.Text(log, "text", 13, S.C.grau); log.hinweis:SetPoint("BOTTOMLEFT", 22, 20); log.hinweis:SetText(FV.Upper("Alle Gefallenen stehen auf dem Friedhof der Website."))
    -- Grabstein rechts
    local g = CreateFrame("Frame", nil, log); g:SetSize(226, 320); g:SetPoint("TOPRIGHT", -18, -68)
    S.Frame(g, { border = 1, alpha = 0.6 })
    local stone = g:CreateTexture(nil, "ARTWORK"); stone:SetSize(166, 170); stone:SetPoint("TOP", 0, -26); S.Verlauf(stone, "VERTICAL", { 0.24, 0.235, 0.225 }, 1, { 0.42, 0.41, 0.39 }, 1)
    local cap = g:CreateTexture(nil, "ARTWORK"); cap:SetSize(138, 12); cap:SetPoint("BOTTOM", stone, "TOP"); cap:SetColorTexture(0.40, 0.39, 0.37, 1)
    g.name = S.Text(g, "title", 17, S.C.kohle); g.name:SetPoint("TOP", stone, "TOP", 0, -16); g.name:SetJustifyH("CENTER"); g.name:SetWidth(156)
    g.info = S.Text(g, "bold", 12, S.C.kohle); g.info:SetPoint("TOP", g.name, "BOTTOM", 0, -6); g.info:SetJustifyH("CENTER"); g.info:SetWidth(156)
    g.rip = S.Text(g, "title", 11, { 0.10, 0.09, 0.08 }); g.rip:SetPoint("BOTTOM", stone, "BOTTOM", 0, 12); g.rip:SetJustifyH("CENTER"); g.rip:SetWidth(150); g.rip:SetText("Ruhe in Frieden")
    for _, x in ipairs({ g.name, g.info, g.rip }) do if x.SetShadowColor then x:SetShadowColor(1, 1, 1, 0.12) end end
    g.meta = S.Text(g, "text", 13, S.C.knochen); g.meta:SetPoint("TOP", stone, "BOTTOM", 0, -16); g.meta:SetJustifyH("CENTER"); g.meta:SetWidth(206)
    log.grave = g
    S.Anordnen(log)
    return log
end

function FV.RefreshLog()
    if not (log and log.grave) or not FV.db then return end
    local list = FV.LetzteGefallene()
    log.empty:SetShown(#list == 0)
    local selected = list[1]
    for _, d in ipairs(list) do if d.id == selectedId then selected = d end end
    for i = 1, ROWS do
        local d, r = list[i], log.rows[i]
        r.d = d
        if d then
            r.cells[1]:SetText(FV.Datum(d.ts))
            r.cells[2]:SetText(d.name or "?")
            r.cells[3]:SetText(FV.Upper(FV.StreamerVon(d)))
            r.cells[4]:SetText(tostring(d.level or ""))
            r.cells[5]:SetText(FV.Upper(d.zone or ""))
            r.cells[6]:SetText(FV.Upper(d.killer or ""))
            r.sel:SetShown(d == selected)
        end
        r:SetShown(d ~= nil)
    end
    local g = log.grave
    g.d = selected
    g:SetShown(selected ~= nil and not log.k)
    if selected then
        g.name:SetText(selected.name or "?")
        g.info:SetText(FV.Upper(string.format("%s, Stufe %s\n%s", FV.ClassName(selected.class), tostring(selected.level), tostring(selected.zone))))
        local played = (tonumber(selected.played) or 0) > 0 and ("Überlebt: " .. FV.Duration(selected.played)) or "Spielzeit unbekannt"
        g.meta:SetText(FV.Upper(FV.Datum(selected.ts) .. " Uhr\n" .. played .. "\nGefallen durch " .. tostring(selected.killer)))
        g.rip:SetText(selected.grabspruch and ("\"" .. selected.grabspruch .. "\"") or "Ruhe in Frieden")
    end
end

function FV.ToggleLog()
    ensureLog()
    if log:IsShown() then log:Hide() else FV.RefreshLog(); log:Show() end
end

-- Dein Lauf ist zu Ende (Todesfenster) ---------------------------------------------------------------
local own
local function copyText(d)
    return string.format("%s (%s, Stufe %s) ist gefallen. %s, durch %s. Ruhe in Frieden. #Fussvolk",
        tostring(d.name), FV.ClassName(d.class), tostring(d.level), tostring(d.zone), tostring(d.killer))
end

local function ensureOwn()
    if own then return own end
    style()
    own = S.Window("FussvolkOwnDeath", 520, 372, "Dein Charakter ist gefallen", { eigenerPlatz = true, fest = true })
    own:ClearAllPoints(); own:SetPoint("TOP", UIParent, "TOP", 0, -232)
    local icon = S.Symbol(own, "grab", 76, S.C.knochen); icon:SetPoint("TOPLEFT", 26, -72)
    own.rip = S.Text(own, "title", 11, S.C.bronzeHell); own.rip:SetPoint("TOP", icon, "BOTTOM", 0, -6); own.rip:SetJustifyH("CENTER"); own.rip:SetText("Ruhe in Frieden")
    own.spruch = S.Text(own, "text", 14, S.C.gold); own.spruch:SetPoint("TOPLEFT", 120, -172); own.spruch:SetWidth(370)
    own.name = S.Text(own, "title", 24, S.C.gold); own.name:SetPoint("TOPLEFT", icon, "TOPRIGHT", 18, 0)
    own.info = S.Text(own, "text", 14, S.C.knochen); own.info:SetPoint("TOPLEFT", own.name, "BOTTOMLEFT", 0, -6); own.info:SetWidth(370)
    -- Der Clip entsteht von selbst, zu tun ist nur eins: neu laden, damit der Launcher den Tod sieht
    local box = CreateFrame("Frame", nil, own); box:SetSize(472, 48); box:SetPoint("TOP", 0, -200)
    S.Frame(box, { border = 1, alpha = 0.7 })
    local l = S.Text(box, "bold", 14, S.C.knochen); l:SetPoint("LEFT", 12, 0); l:SetText("EINTRAG FÜR DIE WEBSITE")
    own.stand = S.Text(box, "title", 17, S.C.gold); own.stand:SetPoint("RIGHT", -14, 0); own.stand:SetJustifyH("RIGHT")
    own.note = S.Text(own, "text", 13, S.C.grau); own.note:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -8); own.note:SetWidth(472)
    own.save = S.Button(own, "Tod sichern", 230, 40, true); own.save:SetPoint("BOTTOMLEFT", 24, 20)
    own.save:SetScript("OnClick", function() if _G.ReloadUI then _G.ReloadUI() end end)
    own.copy = S.Button(own, "Kopiertext anzeigen", 230, 40, false); own.copy:SetPoint("BOTTOMRIGHT", -24, 20)
    own.copyBox = S.Input(own, 472, 34); own.copyBox:SetPoint("BOTTOM", 0, 68); own.copyBox:Hide()
    own.copyBox:SetScript("OnEscapePressed", function(self) self:ClearFocus(); self:Hide() end)
    own.copy:SetScript("OnClick", function()
        if not own.d then return end
        own.copyBox:SetText(copyText(own.d)); own.copyBox:Show(); own.copyBox:SetFocus(); own.copyBox:HighlightText()
    end)
    return own
end

function FV.RefreshOwnDeath()
    if not own or not own.d then return end
    local da = not own.preview and own.d.gesichert
    own.stand:SetText(da and "Gesichert" or "Noch offen"); own.stand:SetTextColor(S.rgb(da and S.C.hell or S.C.alarm))
    own.note:SetText(FV.Upper(da and (FV.MitLauncher() and "Der Launcher überträgt den Eintrag. Der Todesclip entsteht automatisch." or "Lade deine Datei jetzt auf „Meine Schmiede“ hoch. Der Todesclip entsteht danach automatisch.")
        or ((own.preview or own.d.gemeldet) and "Die Gilde wurde informiert. " or "") .. "Bitte sichere den Eintrag jetzt, das Spiel lädt dafür kurz neu. Der Todesclip entsteht automatisch."))
    own.save:SetShown(not da)
end

-- d: optionaler Beispieleintrag (Vorschau, /fv testtod). Ohne d wird der eigene Tod gezeigt.
function FV.ShowOwnDeath(d)
    local preview = d ~= nil
    d = d or (FV.char and FV.char.death)
    if not d then FV.Print("Dein Charakter ist am Leben."); return end
    ensureOwn()
    own.d, own.preview = d, preview
    own.name:SetText(d.name or "?")
    local played = (tonumber(d.played) or 0) > 0 and ("\nÜberlebt: " .. FV.Duration(d.played)) or ""
    own.info:SetText(FV.Upper(string.format("%s, Stufe %s\n%s, durch %s\n%s Uhr%s", FV.ClassName(d.class), tostring(d.level), tostring(d.zone), tostring(d.killer), FV.Datum(d.ts), (played:gsub("\n", ", ")))))
    own.spruch:SetText(d.grabspruch and ("\"" .. d.grabspruch .. "\"") or "")
    own.copyBox:Hide()
    FV.RefreshOwnDeath()
    own:Show()
end

-- Stufen-Einblendung --------------------------------------------------------------------------------------
local toast
function FV.ShowLevelToast(name, level)
    if not (_G.CreateFrame and _G.UIParent and FV.Style) then return end
    if FV.Aufschieben(FV.ShowLevelToast, name, level) then return end
    style()
    if not toast then
        toast = S.Banner("FussvolkLevel", 440, 68)
        toast:SetPoint("TOP", UIParent, "TOP", 0, -110)
        toast.k = S.Text(toast, "title", 11, S.C.bronzeHell); toast.k:SetPoint("TOP", 0, -12); toast.k:SetJustifyH("CENTER"); toast.k:SetText("Stufe erreicht")
        toast.t = S.Text(toast, "title", 20, S.C.gold); toast.t:SetPoint("TOP", toast.k, "BOTTOM", 0, -4); toast.t:SetJustifyH("CENTER")
    end
    toast.t:SetText(string.format("%s ist Stufe %d", tostring(name), tonumber(level) or 0))
    toast:Flash(5)
end

-- Einstellungen ---------------------------------------------------------------------------------------
local opts
local OPTION_LIST = {
    { "alerts",      "Todesmeldungen von anderen" },
    { "levelToasts", "Stufenmeldungen (10, 20 bis 60)" },
    { "kampfRuhe",   "Meldungen erst nach dem Kampf" },
    { "basarHinweis", "Neue Basar-Einträge im Chat" },
    { "gruppenHinweis", "Neue Gruppen im Chat" },
    { "guildLine",   "Eigenen Tod im Gildenchat melden" },
    { "chatTag",     "[FV]-Kennzeichen im Chat" },
    { "pvpWarnung",  "Warnung vor PvP-Gegnern" },
    { "duelleAblehnen", "Duelle immer ablehnen" },
}
function FV.ShowOptions(focusHandle)
    style()
    if not opts then
        local liste = {}
        for _, o in ipairs(OPTION_LIST) do if o[1] ~= "basarHinweis" or FV.BasarOffen() then liste[#liste + 1] = o end end
        local mehr = math.max(0, math.ceil(#liste / 2) - 4) * 34          -- eine Zeile mehr, sobald der Basar offen ist
        opts = S.Window("FussvolkOptions", 700, 690 + mehr, "Einstellungen")
        local function titel(t, y) local x = S.Text(opts, "title", 17, S.C.gold); x:SetPoint("TOPLEFT", 24, y); x:SetText(t) end
        titel("Anzeige", -66)
        local f = CreateFrame("Frame", nil, opts); f:SetSize(652, 260); f:SetPoint("TOPLEFT", 24, -96)
        S.AnzeigeOptionen(f, 652)
        opts.haken = f.haken
        titel("Meldungen", -358)
        for i, o in ipairs(liste) do
            local cb = S.Check(opts, o[2], function() return FV.db.options[o[1]] end, function(v) FV.db.options[o[1]] = v end, 320)
            cb:SetPoint("TOPLEFT", 24 + ((i - 1) % 2) * 326, -386 - math.floor((i - 1) / 2) * 34)
            opts.haken[o[1]] = cb
        end
        titel("Über dich", -534 - mehr)
        local function feld(text, oben, laenge, fertig)
            local l = S.Text(opts, "bold", 14, S.C.knochen); l:SetPoint("TOPLEFT", 24, oben - 9); l:SetText(text)
            local e = S.Input(opts, 260, 36); e:SetPoint("TOPLEFT", 150, oben); if laenge then e:SetMaxLetters(laenge) end
            local b = S.Button(opts, "Speichern", 112, 36, false); b:SetPoint("LEFT", e, "RIGHT", 8, 0)
            local function los() e:ClearFocus(); fertig(e:GetText() or ""); b:Melden("Gespeichert") end
            b:SetScript("OnClick", los); e:SetScript("OnEnterPressed", los)
            return e
        end
        opts.handle = feld("TWITCH-NAME", -562 - mehr, nil, function(t)
            -- Der Launcher kennt den Namen aus der Anmeldung, dann gilt dieser
            if FV.Launcher("twitch", "string") then opts.handle:SetText(FV.db.handle or ""); FV.Print("Der Twitch-Name kommt vom Launcher."); return end
            local h = FV.Clean(t)
            FV.db.handle = (h ~= "" and h) or nil
            FV.Print(FV.db.handle and ("Twitch-Name gespeichert: " .. FV.db.handle) or "Twitch-Name gelöscht.")
            if FV.SendHello then FV.SendHello() end
        end)
        opts.spruch = feld("GRABSPRUCH", -604 - mehr, 60, function(t)
            FV.char.grabspruch = (t ~= "" and FV.Clean60(t)) or nil
            FV.Print(FV.char.grabspruch and ("Grabspruch gespeichert: \"" .. FV.char.grabspruch .. "\"") or "Grabspruch gelöscht.")
        end)
        local neu = S.Button(opts, "Einrichtung", 132, 78, false); neu:SetPoint("TOPRIGHT", -24, -562 - mehr); neu.hinweis = "Die Ersteinrichtung erneut öffnen"
        neu:SetScript("OnClick", function() opts:Hide(); FV.ShowWillkommen() end)
        opts.hint = S.Text(opts, "text", 13, S.C.grau); opts.hint:SetPoint("BOTTOMLEFT", 24, 18)
        opts.hint:SetText(FV.Upper("Die Regelsperren lassen sich nicht abschalten."))
        if FV.DarfOhneGilde() then
            local cb = S.Check(opts, "Team: ohne Gilde testen", function() return FV.char.ohneGilde end, function(v)
                if FV.GildeOk() then opts.haken.ohneGilde:SetChecked(false); FV.Print("Dieser Charakter ist in der Gilde. Der Test ist nur ohne Gilde möglich."); return end
                FV.SetzeOhneGilde(v)
            end, 260)
            cb:SetPoint("BOTTOMRIGHT", -24, 12); opts.haken.ohneGilde = cb
        end
        S.Anordnen(opts)
    end
    opts.handle:SetText(FV.db.handle or "")
    opts.spruch:SetText(FV.char.grabspruch or "")
    opts:Show()
    if focusHandle then opts.handle:SetFocus() end
end

-- Minimap-Knopf ---------------------------------------------------------------------------------------------
FV.On("PLAYER_LOGIN", function()
    if not (_G.Minimap and CreateFrame) then return end
    style()
    local b = CreateFrame("Button", "FussvolkMinimapButton", Minimap)
    b:SetSize(30, 30)
    b:SetFrameStrata("MEDIUM")
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    if not pcall(b.icon.SetTexture, b.icon, S.SEAL) then b.icon:SetTexture("Interface\\Icons\\Spell_Fire_Fire") end
    local function place()
        local a = math.rad(FV.db.minimap.angle or 200)
        b:ClearAllPoints()
        b:SetPoint("CENTER", Minimap, "CENTER", 80 * math.cos(a), 80 * math.sin(a))
    end
    place()
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then FV.ToggleLog() else FV.ToggleHaupt() end
    end)
    b:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local s = Minimap:GetEffectiveScale()
            FV.db.minimap.angle = math.deg(math.atan2(cy / s - my, cx / s - mx))
            place()
        end)
    end)
    b:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("Fussvolk", S.rgb(S.C.gold))
        GameTooltip:AddLine("Klick: Hauptmenü öffnen", 1, 1, 1)
        GameTooltip:AddLine("Rechtsklick: Die letzten Gefallenen", 1, 1, 1)
        GameTooltip:AddLine("Ziehen: Symbol verschieben", 0.6, 0.57, 0.52)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
end)
