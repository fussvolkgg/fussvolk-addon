-- Fussvolk Hardcore | Position.lua
-- Wo sind die anderen? Grundlage für Gildenkarte, Nähe-Stimme und Gefährten.
-- Jeder mit dem Addon schickt seine Position als kleine, unsichtbare Gildennachricht. Nur an die Gilde, nie öffentlich.
-- In Dungeons und Schlachtzügen gibt das Spiel keine Position heraus, dann schickt das Addon nichts.

local _, FV = ...
FV = _G.FussvolkAddon

-- P^weltX^weltY^instanz^karte^kartenX^kartenY^guid^flags^stufe
-- flags: "s" = Lust auf gemeinsamen Stream, dazu die Rollen T, H, D
FV.positions = {}               -- Name -> { wx, wy, inst, map, mx, my, guid, stream, level, ts }
local INTERVALL_BEWEGT = 3      -- Sekunden: so oft höchstens, solange man sich bewegt
local INTERVALL_RUHE = 30       -- Sekunden: Lebenszeichen, wenn man steht
local INTERVALL_VOLL = 20       -- Sekunden: höchstens so selten bei voller Gilde, wenn niemand in der Nähe ist
local INTERVALL_GEDRAENGE = 10  -- Sekunden: höchstens so selten, wenn sehr viele nah beieinander sind, etwa im Startgebiet
local NAH = 250                 -- Meter: ab hier zählt jede Bewegung. So weit, dass auch ein Reiter vor der Hörweite gemeldet ist
local SCHWELLE = 4              -- Meter Bewegung, ab der neu gesendet wird
local ALT = 45                  -- Sekunden: ältere Positionen gelten als unbekannt

local function rund(v, n) local m = 10 ^ (n or 0); return math.floor((tonumber(v) or 0) * m + 0.5) / m end

-- Eigene Position: Weltkoordinaten (für Entfernungen) und Kartenposition (für die Weltkarte)
function FV.EigenePosition()
    if not _G.UnitPosition then return nil end
    local ok, y, x, _, inst = pcall(_G.UnitPosition, "player")
    y, x, inst = ok and FV.Safe(y), ok and FV.Safe(x), ok and FV.Safe(inst)
    if type(x) ~= "number" or type(y) ~= "number" then return nil end
    local p = { wx = x, wy = y, inst = tonumber(inst) or 0 }
    if _G.C_Map and _G.C_Map.GetBestMapForUnit then
        local okm, map = pcall(_G.C_Map.GetBestMapForUnit, "player")
        if okm and map then
            p.map = map
            local okp, pos = pcall(_G.C_Map.GetPlayerMapPosition, map, "player")
            if okp and pos and pos.GetXY then p.mx, p.my = pos:GetXY() end
        end
    end
    return p
end

function FV.EncodePosition(p, stream, level, guid, rollen)
    return table.concat({ "P", rund(p.wx, 1), rund(p.wy, 1), tostring(p.inst or 0), tostring(p.map or 0),
        rund(p.mx or 0, 4), rund(p.my or 0, 4), FV.Clean(guid or ""), (stream and "s" or "") .. FV.RollenSauber(rollen), tostring(level or 0) }, "^")
end

function FV.DecodePosition(text)
    local p = FV.Split(text, "^")
    if p[1] ~= "P" or #p < 8 then return nil end
    local wx, wy = FV.Zahl(p[2], -1e5, 1e5), FV.Zahl(p[3], -1e5, 1e5)
    if not wx or not wy then return nil end
    return { wx = wx, wy = wy, inst = FV.Zahl(p[4], 0, 1e6) or 0, map = FV.Zahl(p[5], 0, 1e6) or 0, mx = FV.Zahl(p[6], 0, 1) or 0, my = FV.Zahl(p[7], 0, 1) or 0,
             guid = p[8]:match("^Player%-[%x%-]+$"), stream = (p[9] or ""):find("s", 1, true) ~= nil, rollen = FV.RollenSauber(p[9]), level = math.floor(FV.Zahl(p[10], 0, 60) or 0) }
end

function FV.OnPosition(who, text)
    if not who then return end
    local p = FV.DecodePosition(text)
    if not p then return end
    p.ts = FV.Now()
    FV.positions[who] = p
    local m = FV.db.members[who]
    if m then m.stream = p.stream; if p.rollen ~= "" then m.rollen = p.rollen end end
end

-- Frische Position eines Mitglieds (Probegilde aus dem Testlabor zählt mit)
function FV.PositionVon(name)
    local p = (FV.sim and FV.sim.positions and FV.sim.positions[name]) or FV.positions[name]
    if not p or FV.Now() - (p.ts or 0) > ALT then return nil end
    return p
end

-- Entfernung in Metern (WoW-Meter = Yards), nil wenn unbekannt oder in anderer Welt/Instanz
function FV.Entfernung(a, b)
    if not (a and b) or (a.inst or 0) ~= (b.inst or 0) then return nil end
    local dx, dy = a.wx - b.wx, a.wy - b.wy
    return math.sqrt(dx * dx + dy * dy)
end

-- ich: die eigene Position, wenn sie schon bekannt ist. In Schleifen immer mitgeben, die Abfrage beim Spiel kostet Zeit.
function FV.EntfernungZu(name, ich)
    return FV.Entfernung(ich or FV.EigenePosition(), FV.PositionVon(name))
end

-- Alle bekannten Positionen (echt und Probegilde), ohne mich selbst
function FV.AllePositionen()
    local out, ich = {}, FV.ShortName(_G.UnitName and _G.UnitName("player"))
    for _, quelle in ipairs({ FV.positions, FV.sim and FV.sim.positions or {} }) do
        for name in pairs(quelle) do
            local p = FV.PositionVon(name)
            if p and name ~= ich then out[name] = p end
        end
    end
    return out
end

-- Nur wer wirklich in der Nähe ist (Reichweite einstellbar). Ohne eigene Position, etwa im Dungeon, niemand.
function FV.InDerNaehe(name, ich)
    local e = FV.EntfernungZu(name, ich)
    return e ~= nil and e <= (FV.db.options.naheMeter or 250), e
end
function FV.NahePositionen(ich)
    local out = {}
    ich = ich or FV.EigenePosition()
    if not ich then return out end
    for name, p in pairs(FV.AllePositionen()) do if FV.InDerNaehe(name, ich) then out[name] = p end end
    return out
end
-- Dieselben als Liste, die nächsten zuerst
function FV.NaheListe()
    local out, ich = {}, FV.EigenePosition()
    if not ich then return out end
    for name, p in pairs(FV.NahePositionen(ich)) do
        local m = (FV.sim and FV.sim.mitglieder[name]) or FV.db.members[name]
        out[#out + 1] = { name = name, meter = FV.EntfernungZu(name, ich), level = p.level, stream = p.stream, handle = m and m.handle, klasse = FV.KlasseVon(name), rollen = FV.RollenVon(name) }
    end
    table.sort(out, function(a, b) if a.meter ~= b.meter then return a.meter < b.meter end return a.name < b.name end)
    return out
end

-- Senden ---------------------------------------------------------------------------------------------
-- Bei vielen Mitgliedern seltener senden, außer jemand ist nah: Sonst kämen in einer großen Gilde zu viele Nachrichten je Sekunde an.
function FV.PositionTakt()
    local online = 0
    for _ in pairs(FV.rosterOnline or {}) do online = online + 1 end
    local takt = math.min(INTERVALL_VOLL, math.max(INTERVALL_BEWEGT, online / 10))
    if takt == INTERVALL_BEWEGT then return takt end
    local ich, nah = FV.EigenePosition(), 0
    for name in pairs(FV.positions) do
        local m = FV.Entfernung(ich, FV.PositionVon(name))
        if m and m <= NAH then nah = nah + 1 end
    end
    if nah == 0 then return takt end
    return math.min(takt, INTERVALL_GEDRAENGE, math.max(INTERVALL_BEWEGT, nah / 10))
end
local zuletzt, zuletztPos = -1e9, nil
function FV.PositionSenden(erzwingen)
    if not (FV.db and FV.db.options.positionTeilen) then return false end
    if not (_G.IsInGuild and _G.IsInGuild()) then return false end
    if _G.IsInInstance and _G.IsInInstance() then return false end      -- in Dungeons nie, das sagen wir den Mitgliedern zu
    local p = FV.EigenePosition()
    if not p then return false end
    local jetzt = FV.Now()
    local bewegt = not zuletztPos or (FV.Entfernung(p, zuletztPos) or 999) >= SCHWELLE
    local faellig = (bewegt and jetzt - zuletzt >= INTERVALL_BEWEGT and jetzt - zuletzt >= FV.PositionTakt()) or jetzt - zuletzt >= INTERVALL_RUHE
    if not (faellig or erzwingen) then return false end
    zuletzt, zuletztPos = jetzt, p
    local guid = _G.UnitGUID and FV.Safe(_G.UnitGUID("player")) or nil
    local level = _G.UnitLevel and tonumber(FV.Safe(_G.UnitLevel("player"))) or 0
    return FV.SendGuild(FV.EncodePosition(p, FV.db.gemeinsam, level, guid, FV.MeineRollen()), true)
end

-- Taktgeber: einmal pro Sekunde prüfen, ob gesendet werden muss; Karte und Stimme hängen sich an
FV.takt = {}
local takt = CreateFrame("Frame")
local acc = 0
takt:SetScript("OnUpdate", function(_, el)
    acc = acc + (el or 0)
    if acc < 1 then return end
    acc = 0
    FV.Call(FV.PositionSenden)
    for _, fn in ipairs(FV.takt) do FV.Call(fn) end
end)
FV.TaktSchritt = function() for _, fn in ipairs(FV.takt) do FV.Call(fn) end end

FV.On("PLAYER_ENTERING_WORLD", function()
    if C_Timer then C_Timer.After(5, function() FV.Call(FV.PositionSenden, true) end) end
end)

-- Gemeinsam streamen: Häkchen im Gefährten-Fenster
function FV.SetGemeinsam(an)
    FV.db.gemeinsam = an and true or false
    FV.Call(FV.PositionSenden, true)
    if FV.SendHello then FV.SendHello() end
end
