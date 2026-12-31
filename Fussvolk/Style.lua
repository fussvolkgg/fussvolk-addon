-- Fussvolk Hardcore | Style.lua
-- Einheitlicher Look wie auf der Website: fast schwarze Tafeln mit feiner Linie, Glut unter der Kopfzeile, Titel in
-- Cinzel, Text in kräftiger Alegreya Sans. Nur Knochen, Gold, Glut und Dunkelrot, keine Klassen- oder Rollenfarben. Dazu alle Bausteine: Fenster mit
-- Zurück-Knopf und Kompakt-Umschalter, Knöpfe, Häkchen, Eingabe, Auswahlliste, Zahlenregler, Symbole.

local _, FV = ...
FV = _G.FussvolkAddon

local S = {}
FV.Style = S

S.C = {
    kohle  = { 0.039, 0.031, 0.027 },
    holz   = { 0.094, 0.075, 0.059 },
    linie  = { 0.329, 0.251, 0.165 },   -- Trennlinien und Knopfränder wie auf der Website
    stein  = { 0.310, 0.294, 0.275 },
    matt   = { 0.460, 0.410, 0.340 },   -- Symbole, die gerade aus sind (noch gut zu erkennen)
    bronze = { 0.545, 0.396, 0.220 },
    bronzeHell = { 0.851, 0.647, 0.341 },
    gold   = { 0.902, 0.710, 0.392 },
    hell   = { 0.965, 0.855, 0.612 },   -- hervorgehoben: ausgewählt, offen für Streams, gesichert
    knochen = { 0.945, 0.910, 0.835 },
    rot    = { 0.392, 0.098, 0.059 },
    rotTief = { 0.173, 0.031, 0.027 },
    alarm  = { 0.900, 0.440, 0.290 },
    glut   = { 0.761, 0.325, 0.110 },
    grau   = { 0.765, 0.706, 0.596 },
}

-- Hoher Kontrast ändert die Farbtafel selbst. Was schon gezeichnet ist, wird neu eingefärbt.
local NORMAL = {}
for k, c in pairs(S.C) do NORMAL[k] = { c[1], c[2], c[3] } end
local KONTRAST = { grau = { 0.92, 0.89, 0.83 }, matt = { 0.72, 0.70, 0.66 }, linie = { 0.60, 0.48, 0.32 }, stein = { 0.52, 0.50, 0.47 }, knochen = { 1, 0.98, 0.93 }, gold = { 1, 0.82, 0.47 }, bronzeHell = { 1, 0.80, 0.46 }, kohle = { 0.02, 0.017, 0.014 } }
local gemalt = setmetatable({}, { __mode = "k" })   -- Schrift und Symbole mit ihrer Farbe
function S.FarbenSetzen()
    local o = FV.db and FV.db.options or {}
    local anders = {}
    for k, n in pairs(NORMAL) do
        local z = (o.kontrast and KONTRAST[k]) or n
        local c = S.C[k]
        if c[1] ~= z[1] or c[2] ~= z[2] or c[3] ~= z[3] then c[1], c[2], c[3] = z[1], z[2], z[3]; anders[c] = true end
    end
    if not next(anders) then return end
    for obj, e in pairs(gemalt) do if anders[e[1]] then e[2](obj, e[1][1], e[1][2], e[1][3], 1) end end
    if FV.ProbeAktualisieren then FV.ProbeAktualisieren() end
    for _, fn in ipairs({ "RefreshOwnDeath", "RefreshTafel" }) do if FV[fn] then FV.Call(FV[fn]) end end
end

S.FONT_TITLE = FV.MEDIA .. "Cinzel-Bold.ttf"
S.FONT_TEXT  = FV.MEDIA .. "AlegreyaSans-Bold.ttf"   -- eine dünne Schrift gibt es nicht
S.SEAL       = FV.MEDIA .. "siegel"
S.LOGO       = FV.MEDIA .. "logo"

local function rgb(c, a) return c[1], c[2], c[3], a or 1 end
S.rgb = rgb

function S.Hex(c)
    return string.format("|cff%02x%02x%02x", math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255))
end

-- Bewegung -----------------------------------------------------------------------------------------------------------
-- Ein einziger Taktgeber für alles. Kurz (unter 0,2 Sekunden), am Anfang schnell, jederzeit unterbrechbar: Ein neues
-- Ziel startet immer beim aktuellen Wert. „Ruhige Oberfläche“ in den Einstellungen schaltet alles ab.
S.ZEIT = { schnell = 0.12, normal = 0.16, zahl = 0.6 }
local laufend, takt = {}, CreateFrame("Frame")
takt:Hide()
takt:SetScript("OnUpdate", function(self, el)
    local noch = false
    for key, b in pairs(laufend) do
        b.t = b.t + (el or 0)
        local p = math.min(1, b.t / b.dauer)
        local e = 1 - (1 - p) * (1 - p) * (1 - p)
        b.wert = b.von + (b.bis - b.von) * e
        if p >= 1 then laufend[key] = nil; b.wert = b.bis else noch = true end
        b.fn(b.wert)
    end
    if not noch and not next(laufend) then self:Hide() end
end)
function S.Bewegen(key, von, bis, dauer, fn)
    local alt = laufend[key]
    if alt then von = alt.wert end
    if von == bis or (FV.db and FV.db.options.ruhig) or not dauer or dauer <= 0 then laufend[key] = nil; fn(bis); return end
    laufend[key] = { von = von, bis = bis, t = 0, dauer = dauer, wert = von, fn = fn }
    fn(von)
    takt:Show()
end
function S.Laeuft(key) return laufend[key] ~= nil end

local function misch(a, b, p) return { a[1] + (b[1] - a[1]) * p, a[2] + (b[2] - a[2]) * p, a[3] + (b[3] - a[3]) * p } end
S.Misch = misch

-- Linien immer in ganzen Bildpunkten, sonst flimmern sie je nach UI-Skalierung
local function hoehe(t, n) if _G.PixelUtil and _G.PixelUtil.SetHeight then _G.PixelUtil.SetHeight(t, n, 1) else t:SetHeight(n) end end
local function breite(t, n) if _G.PixelUtil and _G.PixelUtil.SetWidth then _G.PixelUtil.SetWidth(t, n, 1) else t:SetWidth(n) end end

-- Hinweisfenster: das erste kommt nach kurzem Warten, das nächste sofort
local tippZuletzt, tippNr = -10, 0
local function uhr() return (_G.GetTime and _G.GetTime()) or FV.Now() end
function S.Tipp(owner, fn, anker)
    if not _G.GameTooltip then return end
    tippNr = tippNr + 1
    local nr = tippNr
    local function zeigen()
        if nr ~= tippNr or (owner.IsVisible and not owner:IsVisible()) then return end
        GameTooltip:SetOwner(owner, anker or "ANCHOR_RIGHT"); fn(GameTooltip); GameTooltip:Show()
    end
    if uhr() - tippZuletzt < 0.6 or not C_Timer then zeigen() else C_Timer.After(0.3, zeigen) end
end
function S.TippWeg()
    tippNr = tippNr + 1
    if _G.GameTooltip then
        if GameTooltip.IsShown and GameTooltip:IsShown() then tippZuletzt = uhr() end
        GameTooltip:Hide()
    end
end

-- Schrift setzen, mit Rückfall auf die Spielschrift. Kleiner als 13 wird nichts, und die
-- verzierte Schrift gibt es erst ab 16: Kleiner sind ihre feinen Striche im Spiel kaum zu lesen.
function S.Font(fs, kind, size, flags)
    local zier = kind == "title" and size >= 16
    local path = zier and S.FONT_TITLE or S.FONT_TEXT
    size = zier and size or math.max(13, size + 1)
    local ok = pcall(fs.SetFont, fs, path, size, flags or "")
    if not ok or (fs.GetFont and not fs:GetFont()) then
        pcall(fs.SetFontObject, fs, kind == "title" and "GameFontNormalLarge" or "GameFontHighlight")
    end
    return fs
end

function S.Text(parent, kind, size, color, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    S.Font(fs, kind, size)
    color = color or S.C.knochen
    fs:SetTextColor(rgb(color)); gemalt[fs] = { color, fs.SetTextColor }
    fs:SetJustifyH("LEFT")
    if fs.SetShadowOffset then fs:SetShadowOffset(1, -1); fs:SetShadowColor(0, 0, 0, 0.8) end
    return fs
end

local function line(f, layer, c, a, sub)
    local t = f:CreateTexture(nil, layer or "BORDER", nil, sub)
    t:SetColorTexture(rgb(c, a))
    if c == S.C.linie or c == S.C.stein or c == S.C.bronzeHell then gemalt[t] = { c, function(o, r, g, b) o:SetColorTexture(r, g, b, a or 1) end } end
    return t
end

function S.Faerben(fs, c) fs:SetTextColor(rgb(c)); gemalt[fs] = { c, fs.SetTextColor } end

-- Symbol aus Media, weiß gezeichnet und eingefärbt
function S.Symbol(parent, name, groesse, farbe, layer)
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    t:SetSize(groesse, groesse)
    pcall(t.SetTexture, t, FV.MEDIA .. name)
    farbe = farbe or S.C.gold
    t:SetVertexColor(rgb(farbe)); gemalt[t] = { farbe, t.SetVertexColor }
    function t:Setze(n, f)
        pcall(self.SetTexture, self, FV.MEDIA .. n)
        if f then self:SetVertexColor(rgb(f)); gemalt[self] = { f, self.SetVertexColor } end
    end
    return t
end

-- Rollen: T = Tank, H = Heiler, D = Schaden
S.ROLLE = {
    T = { "tank", S.C.gold, "Tank" }, H = { "heiler", S.C.gold, "Heiler" }, D = { "schaden", S.C.gold, "Schaden" },
}

local function verlauf(t, richtung, c1, a1, c2, a2)
    t:SetColorTexture(1, 1, 1, 1)
    if t.SetGradient and _G.CreateColor and pcall(t.SetGradient, t, richtung, CreateColor(rgb(c1, a1)), CreateColor(rgb(c2, a2))) then return true end
    t:SetColorTexture(rgb(c1, a1))
    return false
end
S.Verlauf = verlauf

-- Vier Linien rundum, um "ab" Pixel eingerückt
local function rahmen(f, c, a, w, ab, layer)
    local l = {}
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local t = line(f, layer or "BORDER", c, a)
        if side == "TOP" or side == "BOTTOM" then
            local y = side == "TOP" and -ab or ab
            t:SetPoint(side .. "LEFT", ab, y); t:SetPoint(side .. "RIGHT", -ab, y); hoehe(t, w)
        else
            local x = side == "LEFT" and ab or -ab
            t:SetPoint("TOP" .. side, x, -ab); t:SetPoint("BOTTOM" .. side, x, ab); breite(t, w)
        end
        l[#l + 1] = t
    end
    return l
end
S.Rahmen = rahmen

-- Tafel. Ohne Angabe: Fenster mit Fuge und feiner Linie. opts.border: schlichte Tafel mit dünner Linie
function S.Frame(f, opts)
    opts = opts or {}
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints(); bg:SetColorTexture(rgb(S.C.kohle, opts.alpha or 0.97))
    f.grund = bg
    if opts.schatten then
        local s = f:CreateTexture(nil, "BACKGROUND", nil, -8)
        if s.SetTextureSliceMargins then
            pcall(s.SetTexture, s, FV.MEDIA .. "schatten"); s:SetTextureSliceMargins(40, 40, 40, 40)
            s:SetPoint("TOPLEFT", -30, 26); s:SetPoint("BOTTOMRIGHT", 30, -34); s:SetAlpha(0.85)
        else s:Hide() end
    end
    if opts.border then f.linien = rahmen(f, opts.farbe or S.C.linie, 1, opts.border, 0); return end
    rahmen(f, S.C.linie, 1, 1, 0)
    -- Schwarze Fuge und feine Linie außen herum, wie die Tafeln der Website
    for _, l in ipairs(rahmen(f, { 0.016, 0.012, 0.012 }, 1, 3, -3)) do l:SetDrawLayer("BORDER", -1) end
    rahmen(f, { 0.165, 0.129, 0.102 }, 1, 1, -4)
end

-- Kompakt -------------------------------------------------------------------------------------------------------
local fenster = {}   -- alle Fenster mit Kopfzeile
function S.Kompakt() return FV.db and FV.db.options.kompakt and true or false end

-- Größe aller Fenster, höchstens so groß, dass es auf den Bildschirm passt
function S.Skala(f, mal)
    local g = ((FV.db and tonumber(FV.db.options.groesse)) or 100) / 100 * (mal or 1)
    local h, platz = tonumber(f:GetHeight()), tonumber(UIParent.GetHeight and UIParent:GetHeight())
    if h and platz and h > 0 then g = math.min(g, math.max(0.5, (platz - 40) / h)) end
    f:SetScale(g)
    return g
end
function S.GroesseSetzen(g)
    FV.db.options.groesse = g
    for _, f in ipairs(fenster) do S.Anordnen(f) end
end

function S.KompaktSetzen(an)
    FV.db.options.kompakt = an and true or false
    for _, f in ipairs(fenster) do S.Anordnen(f) end
    if FV.RefreshBlick then FV.RefreshBlick() end
end

-- Kleiner quadratischer Knopf mit Symbol und Erklärung beim Drüberfahren
function S.SymbolKnopf(parent, name, groesse, hinweis, farbe)
    local b = CreateFrame("Button", nil, parent); b:SetSize(groesse, groesse)
    b.bg = line(b, "BACKGROUND", S.C.holz); b.bg:SetAllPoints()
    b.linien = rahmen(b, S.C.linie, 1, 1, 0)
    b.symbol = S.Symbol(b, name, groesse * 0.56, farbe or S.C.gold); b.symbol:SetPoint("CENTER")
    b.hinweis = hinweis
    b.farbe, b.p = S.C.holz, 0
    local function malen(p)
        b.p = p
        b.bg:SetColorTexture(rgb(misch(b.farbe, S.C.rot, p)))
        for _, l in ipairs(b.linien) do l:SetColorTexture(rgb(misch(b.an and S.C.bronzeHell or S.C.linie, S.C.bronzeHell, p))) end
    end
    function b:Neu() malen(self.p) end
    b:SetScript("OnEnter", function(self)
        S.Bewegen(self, self.p, 1, S.ZEIT.schnell, malen)
        local h = type(self.hinweis) == "function" and self.hinweis() or self.hinweis
        if h then S.Tipp(self, function(t) t:AddLine(h, 1, 1, 1) end, self.anker) end
    end)
    b:SetScript("OnLeave", function(self) S.Bewegen(self, self.p, 0, S.ZEIT.normal, malen); self.symbol:SetPoint("CENTER", 0, 0); S.TippWeg() end)
    b:SetScript("OnMouseDown", function(self) self.symbol:SetPoint("CENTER", 0, -1) end)
    b:SetScript("OnMouseUp", function(self) self.symbol:SetPoint("CENTER", 0, 0) end)
    return b
end

-- Kopfzeile: etwas helleres Dunkel, darunter die Glut, die nach rechts verlischt
function S.Kopfband(f, h, ab)
    local band = f:CreateTexture(nil, "BACKGROUND", nil, 1); band:SetPoint("TOPLEFT", ab, -ab); band:SetPoint("BOTTOMRIGHT", f, "TOPRIGHT", -ab, -h)
    verlauf(band, "VERTICAL", S.C.kohle, 1, S.C.holz, 1)
    local glut = f:CreateTexture(nil, "ARTWORK"); glut:SetPoint("TOPLEFT", ab, -h); glut:SetPoint("TOPRIGHT", -ab, -h); hoehe(glut, 2)
    verlauf(glut, "HORIZONTAL", S.C.glut, 1, S.C.rotTief, 1)
    return { band, glut }
end

-- Kopfband: Zurück, Siegel, Titel, Kompakt-Umschalter, Schließen
function S.Header(f, title, opts)
    opts = opts or {}
    S.Kopfband(f, 50, 1)

    f.close = S.SymbolKnopf(f, "zu", 28, "Schließen", S.C.knochen); f.close:SetPoint("TOPRIGHT", -14, -14)
    f.close:SetScript("OnClick", function() f:Hide() end)
    local x = 14
    if not opts.fest then
        f.umschalter = S.SymbolKnopf(f, "klein", 28, function() return S.Kompakt() and "Normale Ansicht" or "Kompakte Ansicht" end)
        f.umschalter:SetPoint("RIGHT", f.close, "LEFT", -6, 0)
        f.umschalter:SetScript("OnClick", function() S.KompaktSetzen(not S.Kompakt()) end)
    end
    if opts.zurueck ~= false then
        f.zurueck = S.SymbolKnopf(f, "zurueck", 28, "Zurück zum Hauptmenü"); f.zurueck:SetPoint("TOPLEFT", 14, -14)
        f.zurueck:SetScript("OnClick", function() S.wechsel = true; f:Hide(); if FV.ShowHaupt then FV.ShowHaupt() end; S.wechsel = nil end)
        x = 50
    end
    f.seal = f:CreateTexture(nil, "ARTWORK"); f.seal:SetSize(34, 34); f.seal:SetPoint("TOPLEFT", x, -12)
    pcall(f.seal.SetTexture, f.seal, S.SEAL)
    f.title = S.Text(f, "title", 20, S.C.gold); f.title:SetPoint("LEFT", f.seal, "RIGHT", 9, 0); f.title:SetText(title)
    return f.title
end

-- Reiter: schmale Leiste rechts am offenen Fenster. Ein Klick, und man ist im nächsten Bereich.
local reiter
function S.ReiterSetzen(liste) S.reiterListe = liste end
function S.Reiter(f)
    if f.fest or f.ohneReiter or not S.reiterListe then return end
    if not reiter then
        reiter = CreateFrame("Frame", nil, f)
        S.Frame(reiter, { border = 1, farbe = S.C.bronze, alpha = 0.95 })
        reiter.k = {}
        for i, e in ipairs(S.reiterListe) do
            local b = S.SymbolKnopf(reiter, e[2], 34, e[1]); b:SetPoint("TOP", 0, -5 - (i - 1) * 38); b.anker = "ANCHOR_RIGHT"
            b:SetScript("OnClick", function(self)
                local offen = reiter.f
                if offen and offen:GetName() == e[3] then return end
                S.wechsel = true
                if offen then offen:Hide() end
                FV.Call(e[4]); S.wechsel = nil
            end)
            reiter.k[i] = b
        end
        reiter:SetSize(44, #S.reiterListe * 38 + 6)
    end
    reiter.f = f
    reiter:SetParent(f); reiter:ClearAllPoints(); reiter:SetPoint("TOPLEFT", f, "TOPRIGHT", 5, -50); reiter:Show()
    for i, e in ipairs(S.reiterListe) do
        local b = reiter.k[i]
        b.an = f:GetName() == e[3]
        b.farbe = b.an and S.C.rot or S.C.holz; b.symbol:SetVertexColor(rgb(b.an and S.C.hell or S.C.gold)); b:Neu()
    end
    if f.SetClampRectInsets then f:SetClampRectInsets(0, 50, 0, 0) end
end

-- Fenster: verschiebbar, mit ESC schließbar. Alle Fenster teilen sich einen Platz, damit das Blättern wie in
-- einem einzigen Fenster wirkt. opts: zurueck=false, fest=true (kein Umschalter), eigenerPlatz=true,
-- ohneReiter=true, anordnen=function(f, kompakt) für eine eigene kompakte Fassung (sonst wird das Fenster verkleinert).
local function faktor(f)
    local a, b = tonumber(f.GetEffectiveScale and f:GetEffectiveScale()), tonumber(UIParent.GetEffectiveScale and UIParent:GetEffectiveScale())
    if not (a and b) or b == 0 then return 1 end
    return a / b
end

function S.Platzieren(f, dy)
    dy = dy or 0
    if f.eigenerPlatz then return end
    local p, k = FV.char and FV.char.fenster, faktor(f)
    f:ClearAllPoints()
    if p and tonumber(p.x) and tonumber(p.y) then f:SetPoint("TOP", UIParent, "BOTTOMLEFT", p.x / k, p.y / k + dy)
    else f:SetPoint("TOP", UIParent, "TOP", 0, -24 / k + dy) end
end

local function merken(f)
    if f.eigenerPlatz or not FV.char then return end
    local l, o, b, k = tonumber(f:GetLeft()), tonumber(f:GetTop()), tonumber(f:GetWidth()), faktor(f)
    if l and o and b then FV.char.fenster = { x = (l + b / 2) * k, y = o * k } end
end

function S.Anordnen(f)
    local k = S.Kompakt() and not f.fest
    if f.anordnen then f.anordnen(f, k) end
    -- Große Schrift gewünscht, aber das Fenster passt so nicht auf den Bildschirm: kompakte Fassung nehmen, dafür groß
    local g, platz = ((FV.db and tonumber(FV.db.options.groesse)) or 100) / 100, tonumber(UIParent.GetHeight and UIParent:GetHeight())
    local h = tonumber(f:GetHeight())
    if not k and g > 1 and f.anordnen and not f.kleiner and platz and h and h * g > platz - 40 then k = true; f.anordnen(f, true) end
    S.Skala(f, k and (not f.anordnen and 0.8 or f.kleiner) or 1)
    if f.umschalter then f.umschalter.symbol:Setze(k and "gross" or "klein") end
    S.Platzieren(f)
end

function S.Window(name, w, h, title, opts)
    opts = opts or {}
    local f = CreateFrame("Frame", name, UIParent)
    f:SetSize(w, h); f:SetPoint("CENTER"); f:SetFrameStrata("DIALOG")
    f.fest, f.eigenerPlatz, f.anordnen, f.ohneReiter = opts.fest, opts.eigenerPlatz, opts.anordnen, opts.ohneReiter
    if f.SetToplevel then f:SetToplevel(true) end          -- zuletzt geöffnetes oder angeklicktes Fenster liegt oben
    f:HookScript("OnShow", function(self)
        if self.Raise then self:Raise() end
        self.zieht = false
        local wechsel = S.wechsel; S.wechsel = nil          -- beim Blättern nur kurz überblenden, sonst sanft hereinkommen
        S.Bewegen(self, 0, 1, wechsel and S.ZEIT.schnell or S.ZEIT.normal, function(p)
            self:SetAlpha(wechsel and 0.35 + 0.65 * p or p)
            if not self.zieht then S.Platzieren(self, (wechsel or p >= 1) and 0 or (p - 1) * 10) end
        end)
        S.Reiter(self)
    end)
    f:SetClampedToScreen(true)
    f:SetMovable(true); f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", function(self) self.zieht = true; self:StartMoving() end)
    f:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); merken(self) end)
    S.Frame(f, { schatten = true })
    S.Header(f, title, opts)
    if name and _G.UISpecialFrames then table.insert(_G.UISpecialFrames, name) end
    fenster[#fenster + 1] = f
    f:Hide()
    return f
end

-- Knopf wie auf der Website: Cinzel auf dunkler Platte, Hauptaktion in Rot
function S.Button(parent, text, w, h, primary)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w or 170, h or 36)
    local bg = b:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints()
    b.linien = rahmen(b, S.C.linie, 1, 2, 0)
    local fs = S.Text(b, "title", (h or 36) >= 32 and 16 or 13, S.C.knochen)
    fs:SetPoint("CENTER"); fs:SetJustifyH("CENTER"); fs:SetText(text)
    b.label = fs
    local HELL, p = S.C.hell, 0
    local function malen(neu)
        p = neu or p
        local rot = primary or b.aktiv
        local g = b.gedrueckt and 0.7 or 1
        local o = rot and misch(S.C.rot, { 0.56, 0.16, 0.09 }, p) or misch(S.C.holz, { 0.20, 0.15, 0.10 }, p)
        verlauf(bg, "VERTICAL", rot and S.C.rotTief or S.C.kohle, 1, { o[1] * g, o[2] * g, o[3] * g }, 1)
        local r = misch(b.aktiv and S.C.bronzeHell or (primary and S.C.bronze or S.C.linie), S.C.bronzeHell, p)
        for _, l in ipairs(b.linien) do l:SetColorTexture(rgb(r)) end
        fs:SetTextColor(rgb(b.aus and S.C.grau or misch(rot and HELL or S.C.knochen, HELL, p)))
        b:SetAlpha(b.aus and 0.55 or 1)
    end
    b:SetScript("OnEnter", function(self)
        if not self.aus then S.Bewegen(self, p, 1, S.ZEIT.schnell, malen) end
        if self.hinweis then S.Tipp(self, function(t) t:AddLine(self.hinweis, 1, 1, 1, true) end) end
    end)
    local function los(self) if self.gedrueckt then self.gedrueckt = false; self:Rueck(0) end end
    b:SetScript("OnLeave", function(self) los(self); S.Bewegen(self, p, 0, S.ZEIT.normal, malen); S.TippWeg() end)
    -- Gedrückt: Schrift rutscht einen Punkt tiefer, Platte wird dunkler
    function b:Rueck(y) local a, w, wa, x = fs:GetPoint(1); if type(a) == "string" then fs:SetPoint(a, w, wa, x, y) end; malen() end
    b:SetScript("OnMouseDown", function(self) if not self.aus then self.gedrueckt = true; self:Rueck(-1) end end)
    b:SetScript("OnMouseUp", los)
    function b:SetLabel(t) fs:SetText(t) end
    -- Kurze Rückmeldung am Knopf selbst, danach steht wieder der alte Text da
    function b:Melden(t)
        local alt = self.meldung or fs:GetText()
        self.meldung = alt; self.mnr = (self.mnr or 0) + 1
        local nr = self.mnr
        fs:SetText(t)
        if C_Timer then C_Timer.After(1.6, function() if self.mnr == nr then self.meldung = nil; fs:SetText(alt) end end) end
    end
    -- Nicht aus Versehen: erst der zweite Klick zählt
    function b:Nachfragen(frage, fn)
        self:SetScript("OnClick", function()
            if self.meldung then self.mnr = self.mnr + 1; fs:SetText(self.meldung); self.meldung = nil; fn() else self:Melden(frage) end
        end)
    end
    function b:Aktiv(v) if (self.aktiv or false) ~= (v and true or false) then self.aktiv = v and true or false; malen() end end     -- gewählter Reiter
    function b:Sperren(v) if (self.aus or false) ~= (v and true or false) then self.aus = v and true or false; malen(self.aus and 0 or nil) end end
    malen()
    return b
end

-- Häkchen mit Beschriftung. Die ganze Zeile ist anklickbar.
function S.Check(parent, text, get, set, w)
    local c = CreateFrame("Button", nil, parent)
    c:SetSize(w or 320, 28)
    local k = line(c, "BACKGROUND", { 0.024, 0.020, 0.016 }); k:SetSize(22, 22); k:SetPoint("LEFT", 2, 0)
    local r = {}
    for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT", 22, 2 }, { "BOTTOMLEFT", "BOTTOMRIGHT", 22, 2 }, { "TOPLEFT", "BOTTOMLEFT", 2, 22 }, { "TOPRIGHT", "BOTTOMRIGHT", 2, 22 } }) do
        local t = line(c, "BORDER", S.C.linie); t:SetSize(e[3], e[4]); t:SetPoint(e[1], k, e[1], 0, 0); r[#r + 1] = t
    end
    c.an = c:CreateTexture(nil, "ARTWORK"); c.an:SetSize(18, 18); c.an:SetPoint("CENTER", k, "CENTER", 0, 0); c.an:SetColorTexture(rgb(S.C.gold))
    c.haken = S.Symbol(c, "haken", 15, S.C.kohle, "OVERLAY"); c.haken:SetPoint("CENTER", k, "CENTER", 0, 0)
    local fs = S.Text(c, "text", 14, S.C.knochen); fs:SetPoint("LEFT", k, "RIGHT", 9, 0); fs:SetText(FV.Upper(text))
    c.label = fs
    function c:SetChecked(v) self.gesetzt = v and true or false; self.haken:SetShown(self.gesetzt); self.an:SetShown(self.gesetzt) end
    function c:GetChecked() return self.gesetzt end
    c:SetScript("OnShow", function(self) self:SetChecked(get()) end)
    c:SetScript("OnClick", function(self) self:SetChecked(not self.gesetzt); set(self.gesetzt) end)
    c:SetScript("OnEnter", function() for _, t in ipairs(r) do t:SetColorTexture(rgb(S.C.bronzeHell)) end; fs:SetTextColor(rgb(S.C.gold)) end)
    c:SetScript("OnLeave", function() for _, t in ipairs(r) do t:SetColorTexture(rgb(S.C.linie)) end; fs:SetTextColor(rgb(S.C.knochen)) end)
    c:SetChecked(get())
    return c
end

-- Eingabefeld im Stil, mit grauem Hinweis solange es leer ist
function S.Input(parent, w, h, hinweis)
    local e = CreateFrame("EditBox", nil, parent)
    e:SetSize(w, h or 34)
    e:SetAutoFocus(false)
    local bg = e:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(0.024, 0.020, 0.016, 0.97)
    rahmen(e, S.C.linie, 1, 2, 0)
    S.Font(e, "text", 15)
    if e.SetTextColor then e:SetTextColor(rgb(S.C.knochen)) end
    e:SetTextInsets(10, 10, 0, 0)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    if hinweis then
        e.leer = S.Text(e, "text", 13, S.C.grau); e.leer:SetPoint("LEFT", 11, 0); e.leer:SetText(FV.Upper(hinweis))
        e:SetScript("OnTextChanged", function(self)
            local t = tostring(self:GetText() or ""); self.leer:SetShown(t == "")
            if self.geaendert then self.geaendert(t) end
        end)
    end
    return e
end

-- Auswahl nebeneinander, genau eins ist aktiv. optionen: { { wert, text }, ... }
function S.Reihe(parent, w, h, optionen, get, set)
    local f = CreateFrame("Frame", nil, parent); f:SetSize(w, h); f.k = {}
    local b = (w - (#optionen - 1) * 6) / #optionen
    function f:Zeigen() for i, k in ipairs(self.k) do k:Aktiv(get() == optionen[i][1]) end end
    for i, o in ipairs(optionen) do
        local k = S.Button(f, FV.Upper(o[2]), b, h, false); k:SetPoint("LEFT", (i - 1) * (b + 6), 0); S.Font(k.label, "bold", 13)
        k:SetScript("OnClick", function() set(o[1]); f:Zeigen() end)
        f.k[i] = k
    end
    f:SetScript("OnShow", function(self) self:Zeigen() end)
    f:Zeigen()
    return f
end

-- Einstellungen zu Größe, Lesbarkeit und Bewegung: für die Einrichtung und das Fenster Einstellungen
S.ANZEIGE = {
    { "kontrast", "Hoher Kontrast" }, { "ruhig", "Bewegungen reduzieren" },
    { "kompakt", "Kompakte Fenster" }, { "lang", "Einblendungen länger anzeigen" },
    { "sound", "Ton bei Todesmeldungen" }, { "blick", "Übersichtsfenster beim Spielen" },
    { "positionTeilen", "Eigene Position mit der Gilde teilen" },
}
function S.AnzeigeOptionen(f, w)
    local o = function() return FV.db.options end
    local stufen = { { 85, "Klein" }, { 100, "Normal" }, { 115, "Groß" }, { 130, "Sehr groß" } }
    local t1 = S.Text(f, "bold", 14, S.C.knochen); t1:SetPoint("TOPLEFT", 0, -8); t1:SetText("FENSTER")
    local r1 = S.Reihe(f, w - 190, 36, stufen, function() return o().groesse end, S.GroesseSetzen); r1:SetPoint("TOPRIGHT", 0, 0)
    local t2 = S.Text(f, "bold", 14, S.C.knochen); t2:SetPoint("TOPLEFT", 0, -52); t2:SetText("ÜBERSICHTSFENSTER")
    local r2 = S.Reihe(f, w - 190, 36, stufen, function() return o().blickGroesse end, function(v) o().blickGroesse = v; FV.RefreshBlick() end); r2:SetPoint("TOPRIGHT", 0, -44)
    f.haken = {}
    for i, e in ipairs(S.ANZEIGE) do
        local c = S.Check(f, e[2], function() return o()[e[1]] end, function(v)
            if e[1] == "kompakt" then S.KompaktSetzen(v) else o()[e[1]] = v end
            if e[1] == "kontrast" then S.FarbenSetzen() end
            if FV.RefreshBlick then FV.RefreshBlick() end
        end, w / 2 - 8)
        c:SetPoint("TOPLEFT", ((i - 1) % 2) * (w / 2), -100 - math.floor((i - 1) / 2) * 38)
        f.haken[e[1]] = c
    end
end

-- Bildlaufleiste: zeigt, dass es weitergeht. Klick springt, Ziehen blättert.
function S.Leiste(parent, springen)
    local b = CreateFrame("Button", nil, parent); b:SetWidth(8)
    local bahn = line(b, "BACKGROUND", { 0.02, 0.017, 0.014 }, 0.9); bahn:SetPoint("TOPLEFT", 2, 0); bahn:SetPoint("BOTTOMRIGHT", -2, 0)
    local griff = line(b, "ARTWORK", S.C.bronze); griff:SetWidth(4)
    local ab, sicht, alle = 0, 1, 1
    function b:Stand(a, s, n)
        ab, sicht, alle = a, s, n
        self:SetShown(n > s)
        if n <= s then return end
        local h = tonumber(self:GetHeight()) or 100
        local g = math.max(18, h * s / n)
        griff:SetHeight(g); griff:ClearAllPoints(); griff:SetPoint("TOP", 0, -(h - g) * a / math.max(1, n - s))
    end
    local function zurMaus(self)
        if not _G.GetCursorPosition then return end
        local _, y = GetCursorPosition()
        local o, h, k = tonumber(self:GetTop()), tonumber(self:GetHeight()), tonumber(self:GetEffectiveScale())
        if not (y and o and h and k) then return end
        local ziel = math.floor(math.max(0, math.min(1, (o - y / k) / h)) * alle - sicht / 2 + 0.5)
        ziel = math.max(0, math.min(ziel, alle - sicht))
        if ziel ~= ab then springen(ziel) end
    end
    b:SetScript("OnMouseDown", function(self) zurMaus(self); self:SetScript("OnUpdate", zurMaus) end)
    b:SetScript("OnMouseUp", function(self) self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnHide", function(self) self:SetScript("OnUpdate", nil) end)
    b:SetScript("OnEnter", function() griff:SetColorTexture(rgb(S.C.bronzeHell)) end); b:SetScript("OnLeave", function() griff:SetColorTexture(rgb(S.C.bronze)) end)
    b:Hide()
    return b
end

-- Auswahlliste zum Aufklappen. liste(): { { wert, text, info, farbe }, ... }
local klapp
local KLAPP_ZEILEN = 14
local function klappBauen()
    klapp = CreateFrame("Frame", "FussvolkAuswahl", UIParent)
    klapp:SetFrameStrata("FULLSCREEN_DIALOG"); klapp:EnableMouse(true); klapp:SetClampedToScreen(true)
    if klapp.SetToplevel then klapp:SetToplevel(true) end
    S.Frame(klapp, { border = 2, farbe = S.C.bronze, alpha = 1, schatten = true })
    local fang = CreateFrame("Button", nil, UIParent); fang:SetAllPoints(UIParent); fang:SetFrameStrata("FULLSCREEN")
    fang:SetScript("OnClick", function() klapp:Hide() end); fang:Hide()
    klapp:SetScript("OnShow", function(self) fang:Show(); S.Bewegen(self, 0, 1, S.ZEIT.schnell, function(p) self:SetAlpha(p) end) end); klapp:SetScript("OnHide", function() fang:Hide() end)
    klapp.zeilen = {}
    for i = 1, KLAPP_ZEILEN do
        local z = CreateFrame("Button", nil, klapp); z:SetHeight(26)
        z:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 26); z:SetPoint("TOPRIGHT", -4, -4 - (i - 1) * 26)
        z.bg = line(z, "BACKGROUND", S.C.rot, 0); z.bg:SetAllPoints()
        z.h = S.Symbol(z, "haken", 14, S.C.gold); z.h:SetPoint("LEFT", 8, 0)
        z.t = S.Text(z, "text", 14, S.C.knochen); z.t:SetPoint("LEFT", 28, 0); z.t:SetWordWrap(false)
        z.i = S.Text(z, "text", 13, S.C.grau); z.i:SetPoint("RIGHT", -16, 0); z.i:SetJustifyH("RIGHT")
        z:SetScript("OnEnter", function(self) if not (self.o and self.o.kopf) then self.bg:SetColorTexture(rgb(S.C.rot, 0.9)) end end)
        z:SetScript("OnLeave", function(self) self.bg:SetColorTexture(rgb(S.C.rot, 0)) end)
        z:SetScript("OnClick", function(self) if self.o and self.o.kopf then return end; klapp:Hide(); if self.o and klapp.waehlen then klapp.waehlen(self.o) end end)
        klapp.zeilen[i] = z
    end
    klapp.leiste = S.Leiste(klapp, function(ab) klapp.ab = ab; klapp.malen() end)
    klapp.leiste:SetPoint("TOPRIGHT", -4, -6); klapp.leiste:SetPoint("BOTTOMRIGHT", -4, 6)
    klapp:EnableMouseWheel(true)
    klapp:SetScript("OnMouseWheel", function(_, d) klapp.ab = klapp.ab - d * 3; klapp.malen() end)
    if _G.UISpecialFrames then table.insert(_G.UISpecialFrames, "FussvolkAuswahl") end
    klapp:Hide()
end

-- Liste unter einem Knopf aufklappen. Zusätzlich je Eintrag: kopf = true (Zwischentitel), an = true (Haken)
function S.Aufklappen(owner, w, l, wert, waehlen)
    if not klapp then klappBauen() end
    if klapp:IsShown() then klapp:Hide(); return end
    klapp.ab = 0
    for i, o in ipairs(l) do if o[1] == wert and wert ~= nil and i > KLAPP_ZEILEN then klapp.ab = i - 7 end end
    klapp.waehlen = waehlen
    klapp.malen = function()
        klapp.ab = math.max(0, math.min(klapp.ab, #l - KLAPP_ZEILEN))
        for i = 1, KLAPP_ZEILEN do
            local o, z = l[i + klapp.ab], klapp.zeilen[i]
            z.o = o
            if o then
                local an = o.an or (wert ~= nil and o[1] == wert)
                z.t:SetText(FV.Upper(o[2])); z.i:SetText(FV.Upper(o[3] or ""))
                S.Font(z.t, o.kopf and "bold" or "text", o.kopf and 12 or 14)
                z.t:ClearAllPoints(); z.t:SetPoint("LEFT", o.kopf and 10 or 28, o.kopf and -3 or 0)
                z.t:SetTextColor(rgb(o.kopf and S.C.bronzeHell or (an and S.C.gold or (o[4] or S.C.knochen)))); z.h:SetShown(an and not o.kopf)
            end
            z:SetShown(o ~= nil)
        end
        klapp.leiste:Stand(klapp.ab, KLAPP_ZEILEN, #l)
    end
    klapp:SetSize(w, 8 + math.min(#l, KLAPP_ZEILEN) * 26)
    klapp:SetScale(tonumber(faktor(owner)) or 1)
    klapp:ClearAllPoints(); klapp:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", 0, -2)
    klapp.malen(); klapp:Show()
end

-- Spaltenkopf einer Tabelle: Klick klappt Sortieren und Filtern direkt darunter auf
function S.Spaltenkopf(parent, text, breit, rechts, liste, waehlen)
    local b = CreateFrame("Button", nil, parent); b:SetHeight(24)
    b.t = S.Text(b, "bold", 12, S.C.bronzeHell); b.p = S.Symbol(b, "pfeil", 10, S.C.bronzeHell)
    if rechts then b.p:SetPoint("RIGHT", 0, 0); b.t:SetPoint("RIGHT", b.p, "LEFT", -3, 0) else b.t:SetPoint("LEFT", 0, 0); b.p:SetPoint("LEFT", b.t, "RIGHT", 3, 0) end
    b.strich = line(b, "BORDER", S.C.bronzeHell, 0); b.strich:SetPoint("BOTTOMLEFT"); b.strich:SetPoint("BOTTOMRIGHT"); hoehe(b.strich, 2)
    local f, ueber = S.C.bronzeHell, false
    local function malen() local c = ueber and S.C.knochen or f; b.t:SetTextColor(rgb(c)); b.p:SetVertexColor(rgb(c)) end
    -- anzeige: Text im Kopf (Spaltenname oder gewählter Filter), aktiv: wird danach sortiert oder gefiltert
    function b:Stand(anzeige, aktiv) self.t:SetText(FV.Upper(anzeige or text)); f = aktiv and S.C.gold or S.C.bronzeHell; self.strich:SetColorTexture(rgb(S.C.gold, aktiv and 1 or 0)); malen() end
    b:SetScript("OnEnter", function() ueber = true; malen() end); b:SetScript("OnLeave", function() ueber = false; malen() end)
    b:SetScript("OnClick", function(self) S.Aufklappen(self, breit, liste(), nil, waehlen) end)
    b:Stand(text, false)
    return b
end

function S.Auswahl(parent, w, h, liste, get, set)
    local b = S.Button(parent, "", w, h or 36, false)
    b.label:ClearAllPoints(); b.label:SetPoint("LEFT", 12, 0); b.label:SetJustifyH("LEFT"); b.label:SetWordWrap(false); b.label:SetWidth(w - 40)
    local p = S.Symbol(b, "pfeil", 16, S.C.gold); p:SetPoint("RIGHT", -10, 0)
    function b:Zeigen()
        local wert = get()
        for _, o in ipairs(liste()) do if o[1] == wert then self:SetLabel(o[2]); return end end
        self:SetLabel("")
    end
    b:SetScript("OnShow", function(self) self:Zeigen() end)
    b:SetScript("OnClick", function(self)
        S.Aufklappen(self, math.max(w, 300), liste(), get(), function(o) set(o[1]); self:Zeigen() end)
    end)
    b:Zeigen()
    return b
end

-- Meldung direkt am Fenster: roter Streifen unter der Kopfzeile, geht von selbst wieder weg
function S.Meldung(f, text)
    if not (f and f.IsVisible and f:IsVisible()) then return end
    if not f.streifen then
        local m = CreateFrame("Frame", nil, f); m:SetPoint("TOPLEFT", 8, -52); m:SetPoint("TOPRIGHT", -8, -52); m:SetHeight(38)
        m:SetFrameLevel((tonumber(f:GetFrameLevel()) or 1) + 60)
        S.Frame(m, { border = 1, farbe = S.C.alarm, alpha = 0.97 })
        m.t = S.Text(m, "bold", 14, S.C.alarm); m.t:SetPoint("LEFT", 14, 0); m.t:SetPoint("RIGHT", -14, 0); m.t:SetJustifyH("CENTER")
        f.streifen = m
    end
    local m = f.streifen
    m.nr = (m.nr or 0) + 1
    local nr = m.nr
    m.t:SetText(FV.Upper(text)); m:Show()
    S.Bewegen(m, 0, 1, S.ZEIT.normal, function(p) m:SetAlpha(p) end)
    if C_Timer then C_Timer.After(5, function() if m.nr == nr then S.Bewegen(m, 1, 0, S.ZEIT.normal, function(p) m:SetAlpha(p); if p <= 0 then m:Hide() end end) end end) end
end

-- Rechtsklick-Menü an der Maus. punkte: { { symbol, text, fn, gesperrt = "warum nicht" }, ... }
local menue
function S.Menue(titel, farbe, punkte)
    if not menue then
        menue = CreateFrame("Frame", "FussvolkMenue", UIParent)
        menue:SetFrameStrata("FULLSCREEN_DIALOG"); menue:EnableMouse(true); menue:SetClampedToScreen(true)
        S.Frame(menue, { border = 2, farbe = S.C.bronze, alpha = 1, schatten = true })
        menue.t = S.Text(menue, "title", 16, S.C.gold); menue.t:SetPoint("TOPLEFT", 14, -11)
        local strich = line(menue, "BORDER", S.C.linie); strich:SetPoint("TOPLEFT", 6, -34); strich:SetPoint("TOPRIGHT", -6, -34); hoehe(strich, 1)
        local fang = CreateFrame("Button", nil, UIParent); fang:SetAllPoints(UIParent); fang:SetFrameStrata("FULLSCREEN"); fang:Hide()
        if fang.RegisterForClicks then fang:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
        fang:SetScript("OnClick", function() menue:Hide() end)
        menue:SetScript("OnShow", function(self) fang:Show(); S.Bewegen(self, 0, 1, S.ZEIT.schnell, function(p) self:SetAlpha(p) end) end)
        menue:SetScript("OnHide", function() fang:Hide() end)
        menue.feld = S.Input(menue, 206, 30); menue.feld:SetPoint("BOTTOM", 0, 28); menue.feld:Hide()
        menue.feld:SetScript("OnEscapePressed", function(self) self:ClearFocus(); menue:Hide() end)
        menue.tipp = S.Text(menue, "text", 12, S.C.grau); menue.tipp:SetPoint("BOTTOM", 0, 9); menue.tipp:SetText("STRG+C KOPIERT")
        menue.z = {}
        if _G.UISpecialFrames then table.insert(_G.UISpecialFrames, "FussvolkMenue") end
        menue:Hide()
    end
    menue:Hide()
    menue.t:SetText(titel); menue.t:SetTextColor(rgb(farbe or S.C.gold))
    menue.feld:Hide(); menue.tipp:Hide()
    for i, e in ipairs(punkte) do
        local z = menue.z[i]
        if not z then
            z = S.Zeile(menue, 32); z.strich:Hide()
            z:SetPoint("TOPLEFT", 5, -38 - (i - 1) * 32); z:SetPoint("TOPRIGHT", -5, -38 - (i - 1) * 32)
            z.s = S.Symbol(z, "haken", 16, S.C.gold); z.s:SetPoint("LEFT", 10, 0)
            z.b = S.Text(z, "text", 14, S.C.knochen); z.b:SetPoint("LEFT", 36, 0)
            menue.z[i] = z
        end
        z.s:Setze(e[1], e.gesperrt and S.C.matt or S.C.gold)
        z.b:SetText(FV.Upper(e[2])); z.b:SetTextColor(rgb(e.gesperrt and S.C.grau or S.C.knochen))
        z.rein = e.gesperrt and function(self) GameTooltip:AddLine(e.gesperrt, 1, 1, 1, true) end or nil
        z:SetScript("OnClick", function() if e.gesperrt then return end; if not e.bleibt then menue:Hide() end; e[3]() end)
        z:Show()
    end
    for i = #punkte + 1, #menue.z do menue.z[i]:Hide() end
    menue:SetSize(230, 44 + #punkte * 32)
    local x, y, k = 0, 0, tonumber(menue:GetEffectiveScale()) or 1
    if _G.GetCursorPosition then x, y = GetCursorPosition() end
    menue:ClearAllPoints(); menue:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", (tonumber(x) or 0) / k + 4, (tonumber(y) or 0) / k + 4)
    S.TippWeg()
    menue:SetScale(((FV.db and tonumber(FV.db.options.groesse)) or 100) / 100)
    menue:Show()
end
-- Text zum Kopieren unten im offenen Menü (Addons dürfen nicht selbst in die Zwischenablage schreiben)
function S.MenueKopieren(text)
    for _, z in ipairs(menue.z) do z:Hide() end
    menue:SetSize(230, 106); menue.feld:SetText(text); menue.feld:Show(); menue.tipp:Show(); menue.feld:SetFocus(); menue.feld:HighlightText()
end

-- Zahlenregler: Beschriftung, Minus, Wert, Plus
function S.Regler(parent, text, get, set, min, max, schritt, einheit, w)
    local f = CreateFrame("Frame", nil, parent); f:SetSize(w or 300, 30)
    local t = S.Text(f, "text", 14, S.C.knochen); t:SetPoint("LEFT", 0, 0); t:SetText(FV.Upper(text))
    local plus = S.SymbolKnopf(f, "heiler", 28, "Mehr"); plus:SetPoint("RIGHT", 0, 0)
    local wert = S.Text(f, "title", 14, S.C.gold); wert:SetPoint("RIGHT", plus, "LEFT", -6, 0); wert:SetWidth(66); wert:SetJustifyH("CENTER")
    local minus = S.SymbolKnopf(f, "heiler", 28, "Weniger"); minus:SetPoint("RIGHT", wert, "LEFT", -6, 0)
    minus.symbol:Hide(); local strich = line(minus, "ARTWORK", S.C.gold); strich:SetSize(14, 4); strich:SetPoint("CENTER")
    local function zeigen() wert:SetText(tostring(get()) .. (einheit and (" " .. einheit) or "")) end
    minus:SetScript("OnClick", function() set(math.max(min, get() - schritt)); zeigen() end)
    plus:SetScript("OnClick", function() set(math.min(max, get() + schritt)); zeigen() end)
    f:SetScript("OnShow", zeigen)
    f.zeigen = zeigen; zeigen()
    return f
end

-- Listenzeile zum Anklicken: feine Trennlinie wie auf der Website, leuchtet beim Drüberfahren
function S.Zeile(parent, h)
    local r = CreateFrame("Button", nil, parent); r:SetHeight(h)
    if r.RegisterForClicks then r:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
    r.bg = line(r, "BACKGROUND", S.C.rot, 0); r.bg:SetAllPoints()
    r.strich = line(r, "BORDER", S.C.linie, 0.55); r.strich:SetPoint("BOTTOMLEFT"); r.strich:SetPoint("BOTTOMRIGHT"); r.strich:SetHeight(1)
    local p = 0
    local function malen(x) p = x; r.bg:SetColorTexture(rgb(S.C.rot, 0.5 * x)) end
    r:SetScript("OnEnter", function(self)
        S.Bewegen(self, p, 1, S.ZEIT.schnell, malen)
        if self.rein then S.Tipp(self, function(t) self:rein(t) end) end
    end)
    r:SetScript("OnLeave", function(self) S.Bewegen(self, p, 0, S.ZEIT.normal, malen); S.TippWeg() end)
    -- Neues kurz aufleuchten lassen
    function r:Leuchten() S.Bewegen(self, 1, 0, 1.2, malen) end
    return r
end

-- Blättern mit Mausrad und Leiste. Liefert ab(): wie viele Einträge oben übersprungen werden.
-- f.leiste muss das Fenster selbst an den rechten Rand der Liste legen.
function S.Blaettern(f, zeilen, anzahl, neu)
    local ab = 0
    f.leiste = S.Leiste(f, function(z) ab = z; neu() end)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, d) ab = ab - d * 2; neu() end)
    return function(null)
        if null then ab = 0 end
        local n, s = anzahl(), zeilen()
        ab = math.max(0, math.min(ab, n - s)); f.leiste:Stand(ab, s, n); return ab
    end
end

-- Meine Rolle: drei Knöpfe, mehrere möglich
function S.Rollenwahl(parent, groesse, danach)
    local f = CreateFrame("Frame", nil, parent); f:SetSize(groesse * 3 + 12, groesse)
    f.k = {}
    for i, r in ipairs({ "T", "H", "D" }) do
        local d = S.ROLLE[r]
        local b = S.SymbolKnopf(f, d[1], groesse, function() return d[3] .. (FV.MeineRollen():find(r) and ": ausgewählt" or ": zum Auswählen klicken") end, d[2])
        b:SetPoint("LEFT", (i - 1) * (groesse + 6), 0)
        b:SetScript("OnClick", function() FV.RolleUmschalten(r); f:Zeigen(); if danach then danach() end end)
        f.k[r] = b
    end
    function f:Zeigen()
        local m = FV.MeineRollen()
        for r, b in pairs(self.k) do
            local an = m:find(r) ~= nil
            b.symbol:SetVertexColor(rgb(an and S.ROLLE[r][2] or S.C.matt))
            b.an = an; b.farbe = an and { 0.17, 0.13, 0.09 } or S.C.kohle; b:Neu()
        end
    end
    f:SetScript("OnShow", function(self) self:Zeigen() end)
    f:Zeigen()
    return f
end

-- Kurze Einblendung oben (Sperren, Stufen, Tode)
function S.Banner(name, w, h)
    local f = CreateFrame("Frame", name, UIParent)
    f:SetSize(w, h)
    f:SetFrameStrata("HIGH")
    S.Frame(f, { alpha = 0.94 })
    f:Hide()
    f.token = 0
    function f:Flash(seconds)
        self.token = self.token + 1
        local tk = self.token
        self:Show(); S.Bewegen(self, 0, 1, S.ZEIT.normal, function(p) self:SetAlpha(p) end)
        if C_Timer then
            C_Timer.After((seconds or 6) * ((FV.db and FV.db.options.lang) and 2 or 1), function()
                if self.token ~= tk then return end
                if _G.UIFrameFadeOut then UIFrameFadeOut(self, 1.2, 1, 0) end
                C_Timer.After(1.3, function() if self.token == tk then self:Hide() end end)
            end)
        end
    end
    return f
end
