-- Fussvolk Hardcore | Blick.lua
-- „Auf einen Blick“: kleines Fenster, das beim Spielen offen bleibt. Vier Bereiche, jeder einzeln abschaltbar:
-- Die Glut in Prozent, In der Nähe, Gruppensuche, Basar (sobald er offen ist). Erst mit der Aufnahme in die Gilde.

local _, FV = ...
FV = _G.FussvolkAddon

local f
local BEREICHE = {
    { "blickGlut", "Die Glut" }, { "blickNaehe", "In der Nähe" }, { "blickGruppen", "Gruppensuche" }, { "blickBasar", "Basar" },
}
FV.BLICK_BEREICHE = BEREICHE

local function zeile(S)
    local r = S.Zeile(f, 22); r.strich:Hide()
    r.s = S.Symbol(r, "punkt", 13, S.C.gold); r.s:SetPoint("LEFT", 3, 0)
    r.t = S.Text(r, "bold", 13, S.C.knochen); r.t:SetPoint("LEFT", 22, 0); r.t:SetWordWrap(false)
    r.r = S.Text(r, "text", 12, S.C.grau); r.r:SetPoint("RIGHT", -3, 0); r.r:SetJustifyH("RIGHT")
    r.f = {}
    for i = 1, 3 do r.f[i] = S.Symbol(r, "tank", 13, S.C.stein); r.f[i]:SetPoint("RIGHT", -32 - (i - 1) * 16, 0) end
    r.ja = S.Button(r, "Einladen", 66, 20, true); S.Font(r.ja.label, "title", 11); r.ja:SetPoint("RIGHT", 0, 0)
    r:SetScript("OnClick", function(self, taste) if self.wer and taste == "RightButton" then FV.MitgliedMenue(self.wer) elseif self.klick then self.klick() end end)
    r.rein = function(self)
        if not (self.tipp and _G.GameTooltip) then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        for i = 1, 4 do local z = self.tipp[i]; if z then GameTooltip:AddLine(z, S.rgb(i == 1 and S.C.gold or S.C.knochen)) end end
        GameTooltip:Show()
    end
    return r
end

local function glutTipp(self)
    if not _G.GameTooltip then return end
    local S, g = FV.Style, FV.GlutStand()
    if not g then return end
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
    GameTooltip:AddLine("Die Glut", S.rgb(S.C.gold))
    GameTooltip:AddLine("Der gemeinsame Stand der Gilde: " .. g.prozent .. " Prozent.", 1, 1, 1, true)
    if g.ts then GameTooltip:AddLine("Stand: " .. FV.Datum(g.ts) .. " Uhr", 0.6, 0.6, 0.6) end
    GameTooltip:Show()
end

-- Größe und Platz, in Einheiten des Bildschirms gemerkt
function FV.BlickPlatz()
    local p, s = FV.char.glutBar, (tonumber(FV.db.options.blickGroesse) or 100) / 100
    f:SetScale(s); f:ClearAllPoints()
    f:SetPoint(p.point or "TOPLEFT", UIParent, p.point or "TOPLEFT", (p.x or 20) / s, (p.y or -20) / s)
    f.skala = s
end

-- Je durchsichtiger der Hintergrund, desto mehr verschwindet auch der Rahmen. Bei 0 bleiben nur Text und Symbole.
-- Die Schrift bleibt dabei immer gleich.
function FV.BlickRahmen(deckung) return math.min(1, math.max(0, (deckung or 85) / 25)) end
local function rahmenZeigen(S, a)
    if f.rahmenAlpha == a then return end
    f.rahmenAlpha = a
    for _, l in ipairs(f.linien) do l:SetAlpha(a) end
    for _, t in ipairs(f.band) do t:SetAlpha(a) end
    for _, h in ipairs(f.koepfe) do h.strich:SetAlpha(a) end
    for _, b in ipairs({ f.klein, f.rad, f.menue }) do b.bg:SetAlpha(a); for _, l in ipairs(b.linien) do l:SetAlpha(a) end end
end

local function bauen()
    local S = FV.Style
    f = CreateFrame("Frame", "FussvolkBlick", UIParent)
    f:SetSize(262, 60)
    f:SetFrameStrata("MEDIUM")
    f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton"); f:SetClampedToScreen(true)
    f:SetScript("OnDragStart", function(self) if not FV.db.options.blickFest then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local l, o, h = tonumber(self:GetLeft()), tonumber(self:GetTop()), tonumber(UIParent:GetHeight())
        if not (l and o and h) then return end
        local s = tonumber(self:GetScale()) or 1
        FV.char.glutBar = { point = "TOPLEFT", x = l * s, y = o * s - h }  -- oben links festhalten, wächst nach unten
        FV.BlickPlatz()
    end)
    S.Frame(f, { border = 1, farbe = S.C.linie, alpha = 0.85 })
    f.band = S.Kopfband(f, 27, 1)
    local seal = f:CreateTexture(nil, "ARTWORK"); seal:SetSize(20, 20); seal:SetPoint("TOPLEFT", 6, -4); pcall(seal.SetTexture, seal, S.SEAL)
    f.titel = S.Text(f, "title", 13, S.C.gold); f.titel:SetPoint("LEFT", seal, "RIGHT", 6, 0); f.titel:SetText("Fussvolk")
    f.klein = S.SymbolKnopf(f, "klein", 18, function() return FV.char.blickKlein and "Ausklappen" or "Einklappen" end); f.klein:SetPoint("TOPRIGHT", -6, -5)
    f.klein:SetScript("OnClick", function() FV.char.blickKlein = not FV.char.blickKlein; FV.RefreshBlick() end)
    f.rad = S.SymbolKnopf(f, "rad", 18, "Inhalte auswählen"); f.rad:SetPoint("RIGHT", f.klein, "LEFT", -4, 0)
    f.rad:SetScript("OnClick", function() FV.ShowBlickOptionen() end)
    f.menue = S.SymbolKnopf(f, "gross", 18, "Hauptmenü öffnen"); f.menue:SetPoint("RIGHT", f.rad, "LEFT", -4, 0); f.menue.symbol:Setze("leute")
    f.menue:SetScript("OnClick", function() FV.ToggleHaupt() end)

    -- Glut: ein Balken in Prozent, die Zahl steht in der Überschrift
    local g = CreateFrame("Button", nil, f); f.glut = g; g:SetHeight(20)
    g.bahn = g:CreateTexture(nil, "BORDER"); g.bahn:SetHeight(9); g.bahn:SetPoint("LEFT", 0, 0); g.bahn:SetPoint("RIGHT", 0, 0); g.bahn:SetColorTexture(0.02, 0.017, 0.014, 1)
    g.voll = g:CreateTexture(nil, "ARTWORK"); g.voll:SetPoint("TOPLEFT", g.bahn, "TOPLEFT", 1, -1); g.voll:SetHeight(7); S.Verlauf(g.voll, "HORIZONTAL", S.C.rot, 1, S.C.glut, 1)
    g.kopf = S.Symbol(g, "funke", 16, S.C.hell, "OVERLAY")
    g:SetScript("OnEnter", function(self) S.Tipp(self, function() glutTipp(self) end, "ANCHOR_BOTTOMRIGHT") end); g:SetScript("OnLeave", S.TippWeg)

    f.koepfe = {}
    for i, b in ipairs(BEREICHE) do
        local k = CreateFrame("Button", nil, f); k:SetHeight(20)
        k.t = S.Text(k, "title", 13, S.C.gold); k.t:SetPoint("LEFT", 0, 0); k.t:SetText(b[2])
        k.z = S.Text(k, "text", 12, S.C.grau); k.z:SetPoint("RIGHT", 0, 0); k.z:SetJustifyH("RIGHT")
        local l = k:CreateTexture(nil, "BORDER"); k.strich = l; l:SetColorTexture(S.rgb(S.C.linie)); l:SetHeight(1); l:SetPoint("BOTTOMLEFT"); l:SetPoint("BOTTOMRIGHT")
        k:SetScript("OnEnter", function() k.t:SetTextColor(S.rgb(S.C.knochen)) end)
        k:SetScript("OnLeave", function() k.t:SetTextColor(S.rgb(S.C.gold)) end)
        f.koepfe[i] = k
    end
    f.koepfe[2]:SetScript("OnClick", function() FV.char.gefaehrtenSort, FV.char.gefaehrtenUm = "meter", false; FV.ShowCompanions() end)
    f.koepfe[3]:SetScript("OnClick", function() FV.ShowGruppen() end)
    f.koepfe[4]:SetScript("OnClick", function() FV.ShowBasar() end)
    f.zeilen = {}
end

function FV.RefreshBlick()
    if not (FV.db and FV.char and FV.Style and _G.CreateFrame and _G.UIParent) then return end
    local S, o = FV.Style, FV.db.options
    if not o.blick or not (FV.GildeOk() or FV.sim) then if f then f:Hide() end return end
    if not f then bauen() end
    if f.skala ~= (tonumber(o.blickGroesse) or 100) / 100 then FV.BlickPlatz() end
    local k, zu = o.kompakt, FV.char.blickKlein
    local w, zh, rand = k and 214 or 262, k and 20 or 23, k and 8 or 12
    f:SetWidth(w)
    f.grund:SetColorTexture(S.rgb(S.C.kohle, (o.blickDeckung or 85) / 100))
    rahmenZeigen(S, FV.BlickRahmen(o.blickDeckung))
    f.klein.symbol:Setze(zu and "gross" or "klein")
    local y, n = -32, 0
    local function kopf(i, zahl)
        local h = f.koepfe[i]
        h:ClearAllPoints(); h:SetPoint("TOPLEFT", rand, y); h:SetPoint("TOPRIGHT", -rand, y); h:Show()
        if zahl then h.z:SetText(zahl > 0 and tostring(zahl) or "") end
        y = y - 23
    end
    local function neue(symbol, farbe, text, textfarbe, rechts, klick, tipp)
        n = n + 1
        local r = f.zeilen[n]
        if not r then r = zeile(S); f.zeilen[n] = r end
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", rand - 3, y); r:SetPoint("TOPRIGHT", -rand + 3, y); r:SetHeight(zh)
        r.s:SetShown(symbol ~= nil); if symbol then r.s:Setze(symbol, farbe) end
        S.Font(r.t, "bold", k and 12 or 13); r.t:ClearAllPoints(); r.t:SetPoint("LEFT", symbol and 22 or 3, 0)
        r.t:SetText(text); r.t:SetTextColor(S.rgb(textfarbe or S.C.knochen)); r.r:SetText(rechts or "")
        r.t:SetWidth(w - 2 * rand - (symbol and 22 or 3) - 84)
        for _, s in ipairs(r.f) do s:Hide() end
        r.ja:Hide(); r.klick, r.tipp, r.wer = klick, tipp, nil
        r:Show()
        y = y - zh
        return r
    end
    local function leer(t) neue(nil, nil, FV.Upper(t), S.C.grau).t:SetWidth(w - 2 * rand) end
    for _, h in ipairs(f.koepfe) do h:Hide() end
    f.glut:Hide()

    local s = FV.GlutStand()
    if not zu and o.blickGlut and s then
        local g, breit = f.glut, w - 2 * rand - 2
        kopf(1); f.koepfe[1].z:SetText(s.prozent .. " %")
        g:ClearAllPoints(); g:SetPoint("TOPLEFT", rand, y); g:SetPoint("TOPRIGHT", -rand, y)
        local function balken(p) g.voll:SetWidth(math.max(1, breit * p / 100)); g.kopf:ClearAllPoints(); g.kopf:SetPoint("CENTER", g.bahn, "LEFT", 1 + math.max(4, breit * p / 100), 2) end
        if f.stand ~= s.prozent then S.Bewegen(g.voll, f.stand or 0, s.prozent, S.ZEIT.zahl, balken) elseif not S.Laeuft(g.voll) then balken(s.prozent) end
        f.stand = s.prozent
        g:Show(); y = y - 26
    end
    if not zu and o.blickNaehe then
        local l = FV.NaheListe()
        kopf(2, #l)
        for i = 1, math.min(#l, o.blickZeilen) do
            local e = l[i]
            local r1 = (e.rollen or ""):sub(1, 1)
            local d = S.ROLLE[r1]
            local r = neue(d and d[1] or "punkt", d and d[2] or S.C.matt, e.name, S.C.knochen, string.format("%s%d M", (e.level or 0) > 0 and ("ST. " .. e.level .. "  ·  ") or "", math.floor(e.meter + 0.5)),
                function() FV.Anfluestern(e.name) end,
                { e.name, FV.ClassName(e.klasse or "?") .. ", Stufe " .. tostring(e.level), (e.handle and e.handle ~= "") and ("Streamt als " .. e.handle) or nil, "Klick: anflüstern, Rechtsklick: weitere Optionen" })
            r.wer = e.name
        end
        if #l == 0 then leer(FV.EigenePosition() and "Niemand in der Nähe" or "Keine Entfernung verfügbar") end
        y = y - 5
    end
    if not zu and o.blickGruppen then
        local l, eigen, anfr = FV.GruppenListe(), FV.EigeneGruppe(), {}
        if eigen then anfr = FV.AnfragenListe() end
        kopf(3, #l)
        for i = 1, math.min(#anfr, 3) do
            local a = anfr[i]
            local d = S.ROLLE[a.rollen:sub(1, 1)]
            local r = neue(d[1], d[2], a.name, S.C.knochen, "", function() FV.ShowGruppen() end, { a.name .. " möchte beitreten", FV.ClassName(a.klasse or "?") .. ", Stufe " .. tostring(a.level) })
            r.wer = a.name; r.ja:Show(); r.ja:SetScript("OnClick", function() FV.AnfrageAnnehmen(a.name) end)
            if not a.gesehen then FV.AnfrageGesehen(a.name); r:Leuchten() end
        end
        if eigen then table.insert(l, 1, eigen) end
        for i = 1, math.min(#l, o.blickZeilen) do
            local g = l[i]
            local inst = FV.INSTANZ[g.key]
            local fehlt = FV.GruppeFehlt(g.komp, inst.plaetze)
            local r = neue("gruppe", g.eigen and S.C.gold or (FV.RolleFehlt(g) and FV.GruppePasst(g) and S.C.gold or S.C.matt), inst.name, g.eigen and S.C.gold or S.C.knochen, #g.komp .. "/" .. inst.plaetze,
                function() FV.ShowGruppen(g.eigen and "" or nil) end, { inst.name, (g.eigen and "Dein Eintrag" or ("Gruppenleitung: " .. g.from)) .. ", " .. #g.komp .. " von " .. inst.plaetze, "Die Symbole zeigen die freien Plätze" })
            if not g.eigen then r.wer = g.from end
            local j = 0
            for _, x in ipairs({ "D", "H", "T" }) do if fehlt[x] > 0 then j = j + 1; r.f[j]:Setze(S.ROLLE[x][1], S.ROLLE[x][2]); r.f[j]:Show() end end
        end
        if #l == 0 then leer("Keine Gruppen eingetragen"); f.zeilen[n].klick = function() FV.ShowGruppen() end end
        y = y - 5
    end
    if not zu and o.blickBasar and FV.BasarOffen() then
        local l = FV.BasarListe()
        kopf(4, #l)
        for i = 1, math.min(#l, o.blickZeilen) do
            local e = l[i]
            local r = neue("waage", S.C.gold, FV.ItemName(e), S.C.knochen, FV.Alter(e.ts), function() FV.ShowBasar() end,
                { (e.art == "S" and "Gesucht: " or "Angeboten: ") .. e.text, "Von " .. e.from .. ", " .. FV.Datum(e.ts), "Rechtsklick: anflüstern" })
            r.wer = e.from
        end
        if #l == 0 then leer("Keine Einträge"); f.zeilen[n].klick = function() FV.ShowBasar() end end
        y = y - 5
    end
    for i = n + 1, #f.zeilen do f.zeilen[i]:Hide() end
    f:SetHeight(zu and 28 or (-y + 6))
    f:Show()
end
table.insert(FV.takt, function() if f and f:IsShown() then FV.RefreshBlick() end end)
FV.On("PLAYER_LOGIN", function() if C_Timer then C_Timer.After(2, FV.RefreshBlick) else FV.RefreshBlick() end end)

-- Was soll im Fenster stehen? ---------------------------------------------------------------------------------
local win
function FV.ShowBlickOptionen()
    local S = FV.Style
    if not S then return end
    if not win then
        win = S.Window("FussvolkBlickOptionen", 480, 466, "Auf einen Blick")
        local o = function() return FV.db.options end
        local t = S.Text(win, "text", 14, S.C.grau); t:SetPoint("TOPLEFT", 18, -62); t:SetWidth(440)
        t:SetText(FV.Upper("Beim Spielen dauerhaft sichtbar. Die Inhalte sind frei wählbar."))
        local y = -106
        local function haken(schluessel, text, x) local c = S.Check(win, text, function() return o()[schluessel] end, function(v) o()[schluessel] = v; FV.RefreshBlick() end, 430); c:SetPoint("TOPLEFT", x or 34, y); y = y - 32 end
        haken("blick", "Fenster anzeigen", 16)
        haken("blickGlut", "Die Glut: Stand der Gilde in Prozent")
        haken("blickNaehe", "Mitglieder in der Nähe")
        haken("blickGruppen", "Gruppensuche und Anfragen")
        if FV.BasarOffen() then haken("blickBasar", "Neueste Einträge im Basar") end
        haken("blickFest", "Fenster nicht verschiebbar", 16)
        y = y - 10
        for _, r in ipairs({ { "Zeilen je Bereich", "blickZeilen", 1, 8, 1 }, { "Hintergrund", "blickDeckung", 0, 100, 5, "%" }, { "In der Nähe bis", "naheMeter", 50, 1000, 50, "m" } }) do
            local e = S.Regler(win, r[1], function() return o()[r[2]] end, function(v) o()[r[2]] = v; FV.RefreshBlick() end, r[3], r[4], r[5], r[6], 430); e:SetPoint("TOPLEFT", 20, y); y = y - 36
        end
    end
    win:Show()
end
