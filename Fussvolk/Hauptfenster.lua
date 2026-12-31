-- Fussvolk Hardcore | Hauptfenster.lua
-- Das Hauptmenü: Klick auf das Siegel an der Minikarte öffnet es. Keine Befehle nötig.
-- Dazu das Fenster "Karte und Stimme" (Gildenkarte und Nähe-Stimme).

local _, FV = ...
FV = _G.FussvolkAddon

-- Hauptmenü -------------------------------------------------------------------------------------------------
local haupt
-- Bis der Basar öffnet, steht an seiner Stelle nichts, was ihn verrät.
local KACHELN = {
    { "Gefährten",        "leute",  "Mitglieder und Standorte",     function() FV.ShowCompanions() end, "FussvolkCompanions" },
    { "Gruppensuche",     "gruppe", "Gruppen für Instanzen",        function() FV.ShowGruppen() end, "FussvolkGruppen" },
    { "Die Gefallenen",   "grab",   "Die letzten zehn der Gilde",   function() FV.ToggleLog() end, "FussvolkLog" },
    { "Karte und Stimme", "karte",  "Position und Lautstärke",      function() FV.ShowKarteStimme() end, "FussvolkKarteStimme" },
    { "Auf einen Blick",  "auge",   "Übersicht beim Spielen",       function() FV.ShowBlickOptionen() end, "FussvolkBlickOptionen" },
    { "Charaktertafel",   "stream", "Werte für den Stream",         function() FV.ShowTafelOptionen() end, "FussvolkTafelOptionen" },
    { "Die Regeln",       "buch",   "Regelwerk der Gilde",          function() FV.ShowRules(false) end, "FussvolkRules" },
    { "Erlaubte Addons",  "haken",  "Prüfung und Liste",            function() FV.ShowAddons() end, "FussvolkAddons" },
    { "Einstellungen",    "rad",    "Anzeige, Meldungen, Profil",   function() FV.ShowOptions() end, "FussvolkOptions" },
}
FV.On("PLAYER_LOGIN", function()
    if FV.BasarOffen() then
        KACHELN[8] = { "Basar", "waage", "Gesuche und Angebote", function() FV.ShowBasar() end, "FussvolkBasar" }   -- Addons weiter mit /fv addons und bei den Regeln
    end
    local l = {}
    for i, k in ipairs(KACHELN) do l[i] = { k[1], k[2], k[5], k[4] } end
    FV.Style.ReiterSetzen(l)
end)

local function anordnen(f, k)
    if not f.kacheln then return end
    local S = FV.Style
    f:SetSize(k and 246 or 680, k and (62 + #KACHELN * 36 + 12) or 606)
    f.logo:SetShown(not k); f.status:SetShown(not k); f.gemeinsam:SetShown(not k); f.labor:SetShown(not k and FV.Testfassung())
    for i, b in ipairs(f.kacheln) do
        b:ClearAllPoints()
        if k then b:SetPoint("TOPLEFT", 12, -58 - (i - 1) * 36); b:SetSize(222, 34)
        else b:SetPoint("TOPLEFT", 18 + ((i - 1) % 3) * 217, -232 - math.floor((i - 1) / 3) * 108); b:SetSize(210, 101) end
        b.s:ClearAllPoints(); b.s:SetSize(k and 18 or 34, k and 18 or 34)
        b.t:ClearAllPoints(); S.Font(b.t, "title", k and 14 or 17)
        if k then b.s:SetPoint("LEFT", 10, 0); b.t:SetPoint("LEFT", 38, 0) else b.s:SetPoint("TOP", 0, -12); b.t:SetPoint("TOP", 0, -52) end
        b.d:SetShown(not k)
    end
end

function FV.ShowHaupt()
    local S = FV.Style
    if not S then return end
    -- Vor der Aufnahme in die Gilde gibt es nur den passenden Hinweis, außer in der Testfassung und beim Test ohne Gilde
    local z = (FV.Testfassung() or FV.OhneGilde()) and "gilde" or FV.Zustand()
    if z == "ohne" then FV.ShowCode(); return elseif z == "warten" then FV.ShowWarten(); return end
    if not haupt then
        haupt = S.Window("FussvolkHaupt", 680, 606, "Fussvolk", { zurueck = false, ohneReiter = true, anordnen = anordnen })
        haupt.logo = haupt:CreateTexture(nil, "ARTWORK"); haupt.logo:SetSize(300, 150); haupt.logo:SetPoint("TOP", 0, -50); pcall(haupt.logo.SetTexture, haupt.logo, S.LOGO)
        haupt.status = S.Text(haupt, "bold", 13, S.C.knochen); haupt.status:SetPoint("TOP", 0, -204); haupt.status:SetJustifyH("CENTER")
        haupt.kacheln = {}
        for i, k in ipairs(KACHELN) do
            local b = CreateFrame("Button", nil, haupt)
            local bg = b:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints()
            b.linien = S.Rahmen(b, S.C.linie, 1, 1, 0)
            b.s = S.Symbol(b, k[2], 34, S.C.gold)
            b.t = S.Text(b, "title", 16, S.C.knochen); b.t:SetText(k[1])
            b.d = S.Text(b, "text", 13, S.C.grau); b.d:SetPoint("TOP", b.t, "BOTTOM", 0, -4); b.d:SetWidth(196); b.d:SetJustifyH("CENTER"); b.d:SetText(FV.Upper(k[3]))
            local p, druck = 0, 1
            local function malen(x)
                p = x
                local o = S.Misch(S.C.holz, S.C.rot, p)
                S.Verlauf(bg, "VERTICAL", S.Misch(S.C.kohle, S.C.rotTief, p), 1, { o[1] * druck, o[2] * druck, o[3] * druck }, 1)
                for _, l in ipairs(b.linien) do l:SetColorTexture(S.rgb(S.Misch(S.C.linie, S.C.bronzeHell, p))) end
                b.t:SetTextColor(S.rgb(S.Misch(S.C.knochen, { 0.953, 0.843, 0.604 }, p)))
                b.d:SetTextColor(S.rgb(S.Misch(S.C.grau, S.C.knochen, p)))
            end
            malen(0)
            b:SetScript("OnEnter", function(self) S.Bewegen(self, p, 1, S.ZEIT.schnell, malen) end)
            b:SetScript("OnLeave", function(self) druck = 1; S.Bewegen(self, p, 0, S.ZEIT.normal, malen) end)
            b:SetScript("OnMouseDown", function() druck = 0.7; malen(p) end); b:SetScript("OnMouseUp", function() druck = 1; malen(p) end)
            b:SetScript("OnClick", function() S.wechsel = true; haupt:Hide(); FV.Call(k[4]); S.wechsel = nil; malen(0) end)
            haupt.kacheln[i] = b
        end
        haupt.gemeinsam = S.Check(haupt, "Offen für gemeinsame Streams (für die Gilde sichtbar)", function() return FV.db.gemeinsam end, function(v) FV.SetGemeinsam(v) end, 430)
        haupt.gemeinsam:SetPoint("BOTTOMLEFT", 18, 19)
        haupt.labor = S.Button(haupt, "Testlabor", 150, 34, false); haupt.labor:SetPoint("BOTTOMRIGHT", -18, 16)
        haupt.labor:SetScript("OnClick", function() haupt:Hide(); FV.ShowTestlabor() end)
        S.Anordnen(haupt)
    end
    FV.RefreshHaupt()
    haupt:Show()
end

function FV.ToggleHaupt()
    if haupt and haupt:IsShown() then haupt:Hide() else FV.ShowHaupt() end
end

function FV.RefreshHaupt()
    if not haupt then return end
    local S, teile = FV.Style, {}
    local name = _G.UnitName and FV.Safe(_G.UnitName("player"))
    if name then teile[#teile + 1] = name end
    if FV.char and FV.char.dead then teile[#teile + 1] = "gefallen" end
    if FV.ProbeAktiv and FV.ProbeAktiv() then teile[#teile + 1] = S.Hex(S.C.gold) .. "Probegilde läuft|r"
    elseif FV.InEventGuild() then teile[#teile + 1] = S.Hex(S.C.gold) .. "in der Gilde|r"
    elseif FV.OhneGilde() then teile[#teile + 1] = S.Hex(S.C.alarm) .. "Test ohne Gilde|r"
    else teile[#teile + 1] = S.Hex(S.C.alarm) .. "nicht in der Gilde|r" end
    if FV.db.testMode then teile[#teile + 1] = S.Hex(S.C.alarm) .. "Testmodus an|r" end
    teile[#teile + 1] = "Version " .. tostring(FV.VERSION)
    local t = table.concat(teile, "  ·  ")
    -- Farbcodes nicht mit in Großbuchstaben verwandeln
    haupt.status:SetText((FV.Upper(t):gsub("|CFF(%x%x%x%x%x%x)", function(h) return "|cff" .. h:lower() end):gsub("|R", "|r")))
end

-- Karte und Stimme ------------------------------------------------------------------------------------------
local ks
local ZEILEN = 6
function FV.ShowKarteStimme()
    local S = FV.Style
    if not S then return end
    if not ks then
        ks = S.Window("FussvolkKarteStimme", 640, 676, "Karte und Stimme")
        local o = function() return FV.db.options end
        local y = -66
        local h1 = S.Text(ks, "title", 17, S.C.gold); h1:SetPoint("TOPLEFT", 18, y); h1:SetText("Gildenkarte")
        local c1 = S.Check(ks, "Eigene Position mit der Gilde teilen", function() return o().positionTeilen end, function(v) o().positionTeilen = v; if v then FV.PositionSenden(true) end end, 400)
        c1:SetPoint("TOPLEFT", 16, y - 28)
        local c2 = S.Check(ks, "Gilde auf der Weltkarte zeigen", function() return o().karteWelt end, function(v) o().karteWelt = v end, 400)
        c2:SetPoint("TOPLEFT", 16, y - 58)
        local c3 = S.Check(ks, "Gilde auf der Minikarte zeigen", function() return o().karteMini end, function(v) o().karteMini = v end, 400)
        c3:SetPoint("TOPLEFT", 16, y - 88)
        local karte = S.Button(ks, "Weltkarte öffnen", 190, 38, false); karte:SetPoint("TOPRIGHT", -18, y - 28)
        karte:SetScript("OnClick", function() if FV.InKampf() then FV.Print("Im Kampf kann die Karte nicht geöffnet werden."); return end; ks:Hide(); if _G.ToggleWorldMap then FV.Call(_G.ToggleWorldMap) end end)
        local r0 = S.Regler(ks, "Zeigt Mitglieder bis", function() return o().naheMeter end, function(v) o().naheMeter = v; FV.KarteWeltAktualisieren(); FV.RefreshStimme() end, 50, 1000, 50, "m", 350)
        r0:SetPoint("TOPLEFT", 20, y - 122)
        local k1 = S.Text(ks, "text", 13, S.C.grau); k1:SetPoint("TOPLEFT", 18, y - 160); k1:SetWidth(600)
        k1:SetText(FV.Upper("Die Position ist nur für die Gilde sichtbar. In Dungeons wird sie nicht übertragen."))

        y = -278
        local h2 = S.Text(ks, "title", 17, S.C.gold); h2:SetPoint("TOPLEFT", 18, y); h2:SetText("Sprachchat nach Entfernung")
        ks.stimmeStatus = S.Text(ks, "text", 13, S.C.knochen); ks.stimmeStatus:SetPoint("TOPLEFT", 18, y - 26); ks.stimmeStatus:SetWidth(370)
        ks.beitreten = S.Button(ks, "Gildenkanal beitreten", 220, 38, true); ks.beitreten:SetPoint("TOPRIGHT", -18, y - 4)
        ks.beitreten:SetScript("OnClick", function()
            local _, id = FV.StimmeKanal()
            if id then FV.StimmeVerlassen() else
                local ok, warum = FV.StimmeBeitreten()
                if not ok and warum then FV.Print(warum) end
            end
            if C_Timer then C_Timer.After(1, FV.RefreshStimme) end
        end)
        local c4 = S.Check(ks, "Lautstärke nach Entfernung anpassen", function() return o().stimme end, function(v) o().stimme = v; FV.StimmeSchritt() end, 420)
        c4:SetPoint("TOPLEFT", 16, y - 52)
        local c5 = S.Check(ks, "In Dungeons nur die eigene Gruppe hören", function() return o().stimmeGruppe end, function(v) o().stimmeGruppe = v end, 420)
        c5:SetPoint("TOPLEFT", 16, y - 82)
        local r1 = S.Regler(ks, "Volle Lautstärke bis", function() return o().stimmeVoll end,
            function(v) o().stimmeVoll = v; if o().stimmeStumm <= v then o().stimmeStumm = v + 5 end; if ks.r2 then ks.r2.zeigen() end end, 5, 60, 5, "m", 320)
        r1:SetPoint("TOPLEFT", 20, y - 116)
        ks.r2 = S.Regler(ks, "Stumm ab", function() return o().stimmeStumm end,
            function(v) o().stimmeStumm = math.max(v, o().stimmeVoll + 5) end, 20, 150, 5, "m", 240)
        ks.r2:SetPoint("TOPRIGHT", -20, y - 116)

        local kopf = S.Text(ks, "title", 17, S.C.gold); kopf:SetPoint("TOPLEFT", 18, y - 160); kopf:SetText("In der Nähe")
        ks.kopfInfo = S.Text(ks, "text", 13, S.C.grau); ks.kopfInfo:SetPoint("LEFT", kopf, "RIGHT", 12, 0)
        ks.zeilen = {}
        for i = 1, ZEILEN do
            local z = CreateFrame("Frame", nil, ks); z:SetSize(604, 26); z:SetPoint("TOPLEFT", 18, y - 184 - (i - 1) * 27)
            z.n = S.Text(z, "bold", 15, S.C.knochen); z.n:SetPoint("LEFT", 0, 0); z.n:SetWidth(170); z.n:SetWordWrap(false)
            z.m = S.Text(z, "text", 13, S.C.knochen); z.m:SetPoint("LEFT", 176, 0); z.m:SetWidth(70)
            z.leer = z:CreateTexture(nil, "BORDER"); z.leer:SetSize(270, 9); z.leer:SetPoint("LEFT", 260, 0); z.leer:SetColorTexture(0.02, 0.017, 0.014, 0.95)
            z.voll = z:CreateTexture(nil, "ARTWORK"); z.voll:SetHeight(9); z.voll:SetPoint("LEFT", z.leer, "LEFT", 0, 0); z.voll:SetColorTexture(S.rgb(S.C.glut))
            z.p = S.Text(z, "text", 13, S.C.gold); z.p:SetPoint("LEFT", z.leer, "RIGHT", 10, 0)
            ks.zeilen[i] = z
        end
        ks.leer = S.Text(ks, "text", 13, S.C.grau); ks.leer:SetPoint("TOPLEFT", 18, y - 188); ks.leer:SetWidth(600)
        local fuss = S.Text(ks, "text", 13, S.C.grau); fuss:SetPoint("BOTTOMLEFT", 18, 18); fuss:SetWidth(600)
        fuss:SetText(FV.Upper("Verwendet den Sprachchat des Spiels. Die Lautstärke wird nur lokal angepasst. Für den Stream muss der Spielton aufgenommen werden."))
        S.Anordnen(ks)
    end
    FV.ksFenster = ks
    ks:Show()
    FV.RefreshStimme()
end

-- Liste für das Fenster (getestet): wer ist nah, wie laut wäre er
function FV.StimmeAnzeige()
    local namen = {}
    for name in pairs(FV.NahePositionen()) do namen[#namen + 1] = name end
    for _, m in ipairs(FV.StimmeMitglieder()) do if m.name and not FV.PositionVon(m.name) and not FV.EigenePosition() then namen[#namen + 1] = m.name end end
    local ziele = FV.StimmeZiele(namen)
    local out = {}
    for _, name in ipairs(namen) do
        out[#out + 1] = { name = name, meter = FV.EntfernungZu(name), wert = ziele[name] or 0 }
    end
    table.sort(out, function(a, b) return (a.meter or 1e9) < (b.meter or 1e9) end)
    return out
end

function FV.RefreshStimme()
    if not (ks and ks:IsShown()) then return end
    local S = FV.Style
    local ch = FV.StimmeKanal()
    local status
    if not FV.StimmeVerfuegbar() then status = "Die Sprachsteuerung ist für Addons nicht verfügbar."
    elseif not FV.StimmeAngemeldet() then status = "Der Sprachchat ist deaktiviert. Aktivieren unter Optionen, Audio, Sprachchat."
    elseif ch and not FV.StimmeImGildenkanal(ch) then status = "In einem anderen Sprachkanal. Er wird nicht geregelt."
    elseif ch then status = "Im Sprachkanal: " .. tostring(ch.name or "Gilde") .. "."
    else status = "Mit keinem Sprachkanal verbunden." end
    ks.stimmeStatus:SetText(FV.Upper(status))
    ks.beitreten:SetLabel(ch and "Kanal verlassen" or "Gildenkanal beitreten")
    local liste = FV.StimmeAnzeige()
    ks.kopfInfo:SetText(FV.ProbeAktiv and FV.ProbeAktiv() and FV.Upper("Probegilde: Lautstärke nur simuliert") or FV.db.options.stimme and not FV.db.options.positionTeilen and FV.Upper("Ohne geteilte Position hören dich andere nicht") or "")
    ks.leer:SetShown(#liste == 0)
    ks.leer:SetText(FV.Upper("Keine Mitglieder mit Addon in der Nähe."))
    for i = 1, ZEILEN do
        local e, z = liste[i], ks.zeilen[i]
        if e then
            z.n:SetText(e.name)
            z.m:SetText(e.meter and (math.floor(e.meter + 0.5) .. " M") or "–")
            local w = FV.db.options.stimme and e.wert or 1
            z.voll:SetWidth(math.max(1, 270 * w)); z.voll:SetShown(w > 0)
            z.voll:SetColorTexture(S.rgb(FV.db.options.stimme and S.C.glut or S.C.grau, FV.db.options.stimme and 1 or 0.35))
            z.p:SetText(FV.db.options.stimme and (math.floor(w * 100 + 0.5) .. " %") or "AUS")
            z:Show()
        else z:Hide() end
    end
end
