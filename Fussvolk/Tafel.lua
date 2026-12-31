-- Fussvolk Hardcore | Tafel.lua
-- Charaktertafel für den Stream: Stufe, Zeit am Leben, Spielzeit, wievielter Versuch, längster Lauf.
-- Freiwillig, ab Werk aus, frei verschiebbar.

local _, FV = ...
FV = _G.FussvolkAddon

-- Spielzeit: einmal beim Einloggen erfragen, danach selbst weiterzählen --------------------------------------------
local gespielt, seit
local stumm = {}
function FV.Gespielt()
    if FV.char and FV.char.dead and FV.char.death then return tonumber(FV.char.death.played) or 0 end
    return gespielt and gespielt + math.max(0, FV.Now() - seit) or 0
end
-- Das Spiel schreibt die Antwort sonst in den Chat. Wer selbst /played eingibt, sieht sie wie gewohnt.
local function wiederLaut()
    for _, f in ipairs(stumm) do FV.Call(f.RegisterEvent, f, "TIME_PLAYED_MSG") end
    stumm = {}
end
function FV.SpielzeitErfragen()
    if not _G.RequestTimePlayed or #stumm > 0 then return end
    for i = 1, tonumber(_G.NUM_CHAT_WINDOWS) or 10 do
        local f = _G["ChatFrame" .. i]
        local ok, an = FV.Call(f and f.IsEventRegistered, f, "TIME_PLAYED_MSG")
        if ok and an == true then FV.Call(f.UnregisterEvent, f, "TIME_PLAYED_MSG"); stumm[#stumm + 1] = f end
    end
    FV.Call(_G.RequestTimePlayed)
    if C_Timer then C_Timer.After(10, wiederLaut) end
end
FV.On("TIME_PLAYED_MSG", function(_, gesamt)
    gesamt = tonumber(FV.Safe(gesamt))
    if gesamt then gespielt, seit = gesamt, FV.Now() end
    if C_Timer then C_Timer.After(0, wiederLaut) else wiederLaut() end
    if FV.RefreshTafel then FV.RefreshTafel() end
end)
FV.On("PLAYER_LOGIN", function() if C_Timer then C_Timer.After(3, FV.SpielzeitErfragen) end end)

-- Werte ------------------------------------------------------------------------------------------------------------
-- Eigene Tode aus den Daten des Addons. Der Launcher kennt auch die von einem anderen Rechner.
local function eigene()
    local n, laengster = 0, 0
    for _, d in ipairs(FV.db.deaths or {}) do
        if d.source == "self" and not d.test and not d.ohneGilde then n = n + 1; laengster = math.max(laengster, tonumber(d.played) or 0) end
    end
    return n, laengster
end
function FV.TafelWerte()
    local c, n, laengster = FV.char, eigene()
    local tot = c.dead and c.death
    local versuch = math.max(n, FV.Launcher("tode", "number") or 0) + (tot and 0 or 1)
    local zeit = math.max(0, ((tot and tonumber(c.death.ts)) or FV.Now()) - (c.firstSeen or FV.Now()))
    return {
        { "Stufe", tostring((tot and c.death.level) or _G.UnitLevel("player") or 1) },
        { "Am Leben", FV.Duration(zeit) },
        { "Spielzeit", FV.Duration(FV.Gespielt()) },
        { "Versuch", tostring(math.max(1, versuch)) },
        { "Längster Lauf", FV.Duration(math.max(laengster, FV.Gespielt())) },
    }
end

-- Anzeige ----------------------------------------------------------------------------------------------------------
local f
local function platz()
    local p, s = FV.char.tafel, (tonumber(FV.db.options.tafelGroesse) or 100) / 100
    f:SetScale(s); f:ClearAllPoints()
    f:SetPoint(p.point or "TOPLEFT", UIParent, p.point or "TOPLEFT", (p.x or 20) / s, (p.y or -320) / s)
    f.skala = s
end
local function bauen()
    local S = FV.Style
    f = CreateFrame("Frame", "FussvolkTafel", UIParent)
    f:SetSize(250, 172); f:SetFrameStrata("MEDIUM")
    f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton"); f:SetClampedToScreen(true)
    f:SetScript("OnDragStart", function(self) if not FV.db.options.tafelFest then self:StartMoving() end end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local l, o, h = tonumber(self:GetLeft()), tonumber(self:GetTop()), tonumber(UIParent:GetHeight())
        if not (l and o and h) then return end
        local s = tonumber(self:GetScale()) or 1
        FV.char.tafel = { point = "TOPLEFT", x = l * s, y = o * s - h }
        platz()
    end)
    S.Frame(f, { border = 1, farbe = S.C.linie, alpha = 0.85 })
    f.name = S.Text(f, "title", 18, S.C.gold); f.name:SetPoint("TOP", 0, -12); f.name:SetJustifyH("CENTER")
    f.z = {}
    for i = 1, 5 do
        local a = S.Text(f, "text", 14, S.C.grau); a:SetPoint("TOPLEFT", 16, -42 - (i - 1) * 24)
        local b = S.Text(f, "bold", 15, S.C.knochen); b:SetPoint("TOPRIGHT", -16, -41 - (i - 1) * 24); b:SetJustifyH("RIGHT")
        f.z[i] = { a, b }
    end
end
function FV.RefreshTafel()
    if not (FV.db and FV.char and FV.Style) then return end
    local S, o = FV.Style, FV.db.options
    if not o.tafel or FV.Zustand() == "fremd" then if f then f:Hide() end return end
    if not f then bauen() end
    if f.skala ~= (tonumber(o.tafelGroesse) or 100) / 100 then platz() end
    f.grund:SetColorTexture(S.rgb(S.C.kohle, (o.tafelDeckung or 85) / 100))
    for _, l in ipairs(f.linien) do l:SetAlpha(FV.BlickRahmen(o.tafelDeckung)) end
    f.name:SetText(FV.ShortName(_G.UnitName("player")) or "")
    for i, w in ipairs(FV.TafelWerte()) do f.z[i][1]:SetText(FV.Upper(w[1])); f.z[i][2]:SetText(FV.Upper(w[2])) end
    f:Show()
end
table.insert(FV.takt, function() if f and f:IsShown() then FV.RefreshTafel() end end)
FV.On("PLAYER_LOGIN", function() if C_Timer then C_Timer.After(5, FV.RefreshTafel) else FV.RefreshTafel() end end)

local win
function FV.ShowTafelOptionen()
    local S = FV.Style
    if not S then return end
    if not win then
        win = S.Window("FussvolkTafelOptionen", 480, 326, "Charaktertafel")
        local o = function() return FV.db.options end
        local t = S.Text(win, "text", 14, S.C.grau); t:SetPoint("TOPLEFT", 18, -66); t:SetWidth(444)
        t:SetText("Zeigt im Stream Stufe, Zeit am Leben, Spielzeit, Versuch und längsten Lauf. Mit der Maus verschieben.")
        for i, e in ipairs({ { "tafel", "Charaktertafel anzeigen" }, { "tafelFest", "Nicht verschiebbar" } }) do
            local c = S.Check(win, e[2], function() return o()[e[1]] end, function(v) o()[e[1]] = v; FV.RefreshTafel() end, 430)
            c:SetPoint("TOPLEFT", 16, -118 - (i - 1) * 36)
        end
        for i, r in ipairs({ { "Größe", "tafelGroesse", 70, 200, 10 }, { "Hintergrund", "tafelDeckung", 0, 100, 5 } }) do
            local e = S.Regler(win, r[1], function() return o()[r[2]] end, function(v) o()[r[2]] = v; FV.RefreshTafel() end, r[3], r[4], r[5], "%", 444)
            e:SetPoint("TOPLEFT", 18, -204 - (i - 1) * 42)
        end
        S.Anordnen(win)
    end
    win:Show()
end
