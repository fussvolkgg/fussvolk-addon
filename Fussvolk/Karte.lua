-- Fussvolk Hardcore | Karte.lua
-- Gildenkarte: Gildenmitglieder in der Nähe als runde Punkte auf Weltkarte und Minikarte, auf der Weltkarte mit Namen.
-- Kamera = Lust auf gemeinsamen Stream. Maus drauf zeigt Name, Stufe, Streamname.

local _, FV = ...
FV = _G.FussvolkAddon

local MINI_DURCHMESSER = {  -- sichtbarer Durchmesser der Minikarte in Metern je Zoomstufe
    draussen = { [0] = 466.6667, 400, 333.3333, 266.6667, 200, 133.3333 },
    drinnen  = { [0] = 300, 240, 180, 120, 80, 50 },
}

-- Reine Rechnung (getestet): Versatz eines Punkts auf der Minikarte in Pixeln, nil wenn außerhalb.
-- Weltachsen: wx zeigt nach Norden, wy nach Westen. Bei drehender Minikarte zeigt die Blickrichtung nach oben.
function FV.MinimapVersatz(ich, er, blick, drehen, zoom, drinnen, breite)
    if not (ich and er) or (ich.inst or 0) ~= (er.inst or 0) then return nil end
    local nord, ost = er.wx - ich.wx, -(er.wy - ich.wy)
    local x, y = ost, nord
    if drehen and blick then
        local a = -blick
        x, y = x * math.cos(a) - y * math.sin(a), x * math.sin(a) + y * math.cos(a)
    end
    local tab = drinnen and MINI_DURCHMESSER.drinnen or MINI_DURCHMESSER.draussen
    local d = tab[zoom or 0] or tab[0]
    local proMeter = (breite or 140) / d
    x, y = x * proMeter, y * proMeter
    local r = (breite or 140) / 2 - 5
    if x * x + y * y > r * r then return nil end
    return x, y
end

-- Position eines Mitglieds auf der gerade gezeigten Weltkarte (0..1), nil wenn nicht auf dieser Karte
function FV.KartenPunkt(p, karte)
    if not (p and karte) or (p.map or 0) == 0 then return nil end
    if p.map == karte then return p.mx, p.my end
    if _G.C_Map and _G.C_Map.GetMapRectOnMap then
        local ok, x1, x2, y1, y2 = pcall(_G.C_Map.GetMapRectOnMap, p.map, karte)
        if ok and x1 and x2 and y1 and y2 and x2 > x1 then
            return x1 + p.mx * (x2 - x1), y1 + p.my * (y2 - y1)
        end
    end
    return nil
end

local function tooltip(pin)
    if not (_G.GameTooltip and pin.name) then return end
    GameTooltip:SetOwner(pin, "ANCHOR_RIGHT")
    GameTooltip:AddLine(pin.name, FV.Style.rgb(FV.Style.C.gold))
    local p = FV.PositionVon(pin.name)
    local m = FV.db.members[pin.name] or (FV.sim and FV.sim.mitglieder and FV.sim.mitglieder[pin.name])
    if p and (p.level or 0) > 0 then GameTooltip:AddLine("Stufe " .. p.level, 1, 1, 1) end
    if m and m.handle and m.handle ~= "" then GameTooltip:AddLine("Streamt als " .. m.handle, 0.85, 0.65, 0.34) end
    if p and p.stream then GameTooltip:AddLine("Offen für gemeinsame Streams", 0.91, 0.38, 0.17) end
    local e = FV.EntfernungZu(pin.name)
    if e then GameTooltip:AddLine(string.format("%d Meter entfernt", math.floor(e + 0.5)), 0.6, 0.57, 0.52) end
    GameTooltip:Show()
end

local function neuerPin(parent, groesse, mitName)
    local S = FV.Style
    local pin = CreateFrame("Button", nil, parent)
    pin:SetSize(groesse, groesse)
    pin.rand = S.Symbol(pin, "punkt", groesse, { 0.03, 0.025, 0.02 }, "BORDER"); pin.rand:SetPoint("CENTER")
    pin.ring = S.Symbol(pin, "punkt", groesse - 2, S.C.hell, "BORDER"); pin.ring:SetPoint("CENTER"); pin.ring:SetDrawLayer("BORDER", 1)
    pin.punkt = S.Symbol(pin, "punkt", groesse - 5, S.C.glut, "ARTWORK"); pin.punkt:SetPoint("CENTER")
    pin.kamera = S.Symbol(pin, "stream", groesse * 0.8, S.C.hell, "OVERLAY"); pin.kamera:SetPoint("LEFT", pin, "RIGHT", 1, groesse * 0.35)
    if mitName then
        pin.text = S.Text(pin, "bold", 13, S.C.knochen); pin.text:SetPoint("TOP", pin, "BOTTOM", 0, -2); pin.text:SetJustifyH("CENTER")
        pin.schild = pin:CreateTexture(nil, "ARTWORK"); pin.schild:SetColorTexture(0.03, 0.025, 0.02, 0.78)
        pin.schild:SetPoint("TOPLEFT", pin.text, "TOPLEFT", -5, 2); pin.schild:SetPoint("BOTTOMRIGHT", pin.text, "BOTTOMRIGHT", 5, -2)
    end
    pin:SetScript("OnEnter", tooltip)
    pin:SetScript("OnLeave", function() if _G.GameTooltip then GameTooltip:Hide() end end)
    if pin.RegisterForClicks then pin:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
    pin:SetScript("OnClick", function(self, taste) FV.MitgliedKlick(self.name, taste) end)
    return pin
end

local function zeichnen(pin, name, p)
    pin.name = name
    pin.kamera:SetShown(pin.text ~= nil and p.stream and true or false)   -- auf der kleinen Karte wäre das zu voll
    if pin.text then pin.text:SetText(name) end
    pin:Show()
end

-- Weltkarte ---------------------------------------------------------------------------------------------------
local weltPins = {}
function FV.KarteWeltAktualisieren()
    local wm = _G.WorldMapFrame
    for _, pin in ipairs(weltPins) do pin:Hide() end
    if not (wm and wm.IsShown and wm:IsShown() and FV.db.options.karteWelt) then return 0 end
    local canvas = wm.GetCanvas and wm:GetCanvas()
    local karte = wm.GetMapID and wm:GetMapID()
    if not (canvas and karte) then return 0 end
    local w, h = tonumber(canvas:GetWidth()) or 0, tonumber(canvas:GetHeight()) or 0
    local skala = (wm.GetCanvasScale and tonumber(wm:GetCanvasScale())) or 1
    local n, namen = 0, {}
    -- die Nächsten zuerst: Wo sich Namen überdecken würden, steht nur der nächste, die anderen zeigt die Maus
    for _, e in ipairs(FV.NaheListe()) do
        local name, p = e.name, FV.PositionVon(e.name)
        local x, y = FV.KartenPunkt(p, karte)
        if x and y then
            n = n + 1
            local pin = weltPins[n]
            if not pin then pin = neuerPin(canvas, 16, true); pin:SetFrameStrata("HIGH"); weltPins[n] = pin end
            pin:SetScale(1 / math.max(skala, 0.1))
            pin:ClearAllPoints()
            pin:SetPoint("CENTER", canvas, "TOPLEFT", x * w * skala, -y * h * skala)
            zeichnen(pin, name, p)
            local px, py, frei = x * w * skala, y * h * skala, true
            for _, q in ipairs(namen) do if math.abs(q[1] - px) < 92 and math.abs(q[2] - py) < 15 then frei = false end end
            if frei then namen[#namen + 1] = { px, py } end
            pin.text:SetShown(frei); pin.schild:SetShown(frei)
        end
    end
    return n
end

-- Minikarte ---------------------------------------------------------------------------------------------------
local miniPins = {}
function FV.KarteMiniAktualisieren()
    for _, pin in ipairs(miniPins) do pin:Hide() end
    local mm = _G.Minimap
    if not (mm and FV.db.options.karteMini) then return 0 end
    local ich = FV.EigenePosition()
    if not ich then return 0 end
    local breite = tonumber(mm:GetWidth()) or 140
    local zoom = tonumber(mm:GetZoom()) or 0
    local drinnen = _G.IsIndoors and _G.IsIndoors() and true or false
    local drehen = _G.GetCVar and _G.GetCVar("rotateMinimap") == "1"
    local blick = _G.GetPlayerFacing and FV.Safe(_G.GetPlayerFacing()) or nil
    local n = 0
    for name, p in pairs(FV.NahePositionen(ich)) do
        local x, y = FV.MinimapVersatz(ich, p, blick, drehen, zoom, drinnen, breite)
        if x then
            n = n + 1
            local pin = miniPins[n]
            if not pin then pin = neuerPin(mm, 13); pin:SetFrameLevel(8); miniPins[n] = pin end
            pin:ClearAllPoints()
            pin:SetPoint("CENTER", mm, "CENTER", x, y)
            zeichnen(pin, name, p)
        end
    end
    return n
end

-- Minikarte flüssig (10x pro Sekunde), im Gedränge seltener, damit das Spiel nicht ruckelt. Weltkarte jede Sekunde
function FV.MiniTakt(punkte) return punkte > 60 and 0.5 or (punkte > 20 and 0.25 or 0.1) end
local mini = CreateFrame("Frame")
local acc, takt = 0, 0.1
mini:SetScript("OnUpdate", function(_, el)
    acc = acc + (el or 0)
    if acc < takt then return end
    acc = 0
    if FV.db then local ok, n = FV.Call(FV.KarteMiniAktualisieren); takt = FV.MiniTakt(ok and n or 0) end
end)
table.insert(FV.takt, function() FV.KarteWeltAktualisieren() end)
