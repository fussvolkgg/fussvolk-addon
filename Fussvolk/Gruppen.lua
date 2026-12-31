-- Fussvolk Hardcore | Gruppen.lua
-- Gruppensuche für Instanzen, nur innerhalb der Gilde. Eintragen: Instanz wählen, fertig. Klassen und Rollen liest
-- das Addon selbst aus der Gruppe. Wer sucht, sieht für jeden Platz Rolle und Klasse und welche Rollen noch fehlen.
--   Eintrag:   G^zeit^Instanz^Besetzung        Besetzung je Mitglied zwei Zeichen: Rolle (T, H, D, ?) und Klasse (1 bis 9, 0)
--   Austragen: G0
--   Anfrage:   A^Anführer^Rollen
--   Absage:    Z^Bewerber
-- Einträge verfallen nach 5 Minuten ohne neue Meldung. Der Anführer meldet sich alle 90 Sekunden.

local _, FV = ...
FV = _G.FussvolkAddon

local VERFALL, NEU_SENDEN, ANFRAGE_ALT = 300, 90, 600

-- Kürzel, Name, von, bis, Plätze. Stufen nach den Angaben im Spiel (Stand Dezember 2026), Namen im Spieltest prüfen.
FV.INSTANZEN = {
    { "RFA", "Ragefireabgrund", 13, 18, 5 },          { "HDT", "Halle der Thanen", 13, 20, 5 },
    { "RVL", "Ruinen von Lordaeron", 15, 22, 5 },     { "HDW", "Höhlen des Wehklagens", 15, 24, 5 },
    { "TDM", "Die Todesminen", 17, 26, 5 },           { "BSF", "Burg Shadowfang", 20, 30, 5 },
    { "BFT", "Blackfathom-Tiefe", 24, 32, 5 },        { "VER", "Das Verlies", 24, 32, 5 },
    { "AGS", "Ausgrabungsstätte: Sumpfland", 26, 33, 5 }, { "DAL", "Dalaran", 28, 35, 5 },
    { "GNO", "Gnomeregan", 29, 38, 5 },               { "KRA", "Kral von Razorfen", 29, 38, 5 },
    { "KFH", "Scharlachrotes Kloster: Friedhof", 30, 38, 5 }, { "KBI", "Scharlachrotes Kloster: Bibliothek", 33, 41, 5 },
    { "VST", "Versunkene Stadt", 35, 42, 5 },         { "KWK", "Scharlachrotes Kloster: Waffenkammer", 36, 44, 5 },
    { "HUE", "Hügel von Razorfen", 37, 46, 5 },       { "KKA", "Scharlachrotes Kloster: Kathedrale", 38, 46, 5 },
    { "KRO", "Feste Krol'dok", 40, 47, 5 },           { "ULD", "Uldaman", 41, 51, 5 },
    { "ZUL", "Zul'Farrak", 44, 54, 5 },               { "MAR", "Maraudon", 46, 55, 5 },
    { "ALC", "Gefängnis von Alcaz", 48, 55, 5 },      { "ATA", "Tempel von Atal'Hakkar", 50, 60, 5 },
    { "BRT", "Blackrocktiefen", 52, 60, 5 },          { "DBO", "Düsterbruch: Ost", 54, 60, 5 },
    { "SSF", "Schwarzschlundfeste", 55, 60, 5 },      { "BSU", "Untere Blackrockspitze", 55, 60, 5 },
    { "DBW", "Düsterbruch: West", 56, 60, 5 },        { "DBN", "Düsterbruch: Nord", 56, 60, 5 },
    { "SCH", "Scholomance", 58, 60, 5 },              { "STH", "Stratholme: Haupttor", 58, 60, 5 },
    { "STD", "Stratholme: Dienstboteneingang", 58, 60, 5 }, { "TDF", "Terrasse des Formers", 58, 60, 5 },
    { "BSO", "Obere Blackrockspitze", 59, 60, 10 },
    { "ZGB", "Zul'Gurub", 60, 60, 20 },               { "RAQ", "Ruinen von Ahn'Qiraj", 60, 60, 20 },
    { "ONY", "Onyxias Hort", 60, 60, 40 },            { "MCO", "Geschmolzener Kern", 60, 60, 40 },
    { "BWL", "Pechschwingenhort", 60, 60, 40 },       { "TAQ", "Tempel von Ahn'Qiraj", 60, 60, 40 },
    { "NAX", "Naxxramas", 60, 60, 40 },
}
local INST = {}
for i, e in ipairs(FV.INSTANZEN) do INST[e[1]] = { key = e[1], name = e[2], von = e[3], bis = e[4], plaetze = e[5], nr = i } end
FV.INSTANZ = INST

local KLASSEN = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local KLASSE_NR = {}
for i, k in ipairs(KLASSEN) do KLASSE_NR[k] = i end

local win
FV.gruppen = {}      -- Anführer -> { from, key, komp, ts, seit }
FV.anfragen = {}     -- an mich: Name -> { rollen, klasse, level, ts }
local gefragt = {}   -- Anführer -> wann ich zuletzt gefragt habe
local fest = {}      -- vom Anführer angeklickte Rollen: Name -> Rolle

local function ich() return FV.ShortName(_G.UnitName and _G.UnitName("player")) end
local function stufe() return tonumber(FV.Safe(_G.UnitLevel and _G.UnitLevel("player"))) or 1 end

-- Besetzung ----------------------------------------------------------------------------------------------------
function FV.KompSchreiben(l)
    local t = {}
    for _, m in ipairs(l) do t[#t + 1] = (m.rolle or "?") .. tostring(KLASSE_NR[m.klasse or ""] or 0) end
    return table.concat(t)
end
function FV.KompLesen(t)
    local l = {}
    for r, k in tostring(t or ""):gmatch("([THD%?])(%d)") do
        if #l < 40 then l[#l + 1] = { rolle = r, klasse = KLASSEN[tonumber(k)] } end
    end
    return l
end

-- Wie viele Plätze je Rolle vorgesehen sind (Tank, Heiler, Rest Schaden)
local function soll(plaetze)
    if plaetze <= 5 then return 1, 1 elseif plaetze <= 10 then return 2, 2 elseif plaetze <= 20 then return 2, 4 end
    return 4, 8
end

-- Was fehlt noch? Liefert { T =, H =, D = } und die Zahl freier Plätze
function FV.GruppeFehlt(komp, plaetze)
    local n = { T = 0, H = 0, D = 0, ["?"] = 0 }
    for _, m in ipairs(komp) do n[m.rolle or "?"] = (n[m.rolle or "?"] or 0) + 1 end
    local frei = math.max(0, plaetze - #komp)
    local st, sh = soll(plaetze)
    local t = math.min(frei, math.max(0, st - n.T))
    local h = math.min(frei - t, math.max(0, sh - n.H))
    return { T = t, H = h, D = frei - t - h }, frei
end

-- Rollen verteilen: feste zuerst, dann wer nur eine kann, dann nach Bedarf. liste: { name, klasse, rollen, rolle? }
function FV.RollenVerteilen(liste, plaetze)
    local st, sh = soll(plaetze or 5)
    local n = { T = 0, H = 0, D = 0 }
    for _, m in ipairs(liste) do
        if not m.rolle and #(m.rollen or "") == 1 then m.rolle = m.rollen end
        if m.rolle then n[m.rolle] = (n[m.rolle] or 0) + 1 end
    end
    for _, m in ipairs(liste) do
        if not m.rolle then
            local r = m.rollen or ""
            if r:find("T") and n.T < st then m.rolle = "T"
            elseif r:find("H") and n.H < sh then m.rolle = "H"
            elseif r:find("D") then m.rolle = "D"
            elseif r ~= "" then m.rolle = r:sub(1, 1) end
            if m.rolle then n[m.rolle] = n[m.rolle] + 1 end
        end
    end
    return liste
end

local SPIEL_ROLLE = { TANK = "T", HEALER = "H", DAMAGER = "D" }
-- Meine Gruppe, wie sie gerade ist. Ohne Gruppe nur ich.
function FV.GruppeLesen(plaetze)
    local l = {}
    local function dazu(unit, name)
        name = FV.ShortName(name)
        if not name then return end
        local _, klasse = _G.UnitClass(unit)
        local r = fest[name]
        if not r and _G.UnitGroupRolesAssigned then
            local ok, res = pcall(_G.UnitGroupRolesAssigned, unit); r = ok and SPIEL_ROLLE[FV.Safe(res) or ""] or nil
        end
        l[#l + 1] = { name = name, klasse = FV.Safe(klasse), rollen = FV.RollenVon(name), rolle = r }
    end
    dazu("player", _G.UnitName("player"))
    if _G.IsInGroup and _G.IsInGroup() then
        local raid = _G.IsInRaid and _G.IsInRaid()
        for i = 1, (raid and 40 or 4) do
            local u = (raid and "raid" or "party") .. i
            if _G.UnitExists(u) and not _G.UnitIsUnit(u, "player") then dazu(u, _G.UnitName(u)) end
        end
    end
    return FV.RollenVerteilen(l, plaetze)
end

function FV.BinAnfuehrer()
    if not (_G.IsInGroup and _G.IsInGroup()) then return true end
    if _G.UnitIsGroupLeader then local ok, r = pcall(_G.UnitIsGroupLeader, "player"); if ok then return FV.Safe(r) and true or false end end
    return true
end

-- Mein Eintrag -------------------------------------------------------------------------------------------------
local eigene, eigeneSeit, zuletzt, zuletztText
function FV.EigeneGruppe()
    if not eigene then return nil end
    return { from = ich(), key = eigene, komp = FV.GruppeLesen(INST[eigene].plaetze), ts = FV.Now(), seit = eigeneSeit, eigen = true }
end

local function neuZeichnen()
    if FV.RefreshGruppen then FV.RefreshGruppen() end
    if FV.RefreshBlick then FV.RefreshBlick() end
end

local function melden(erzwingen)
    if not eigene then return end
    local text = eigene .. "^" .. FV.KompSchreiben(FV.GruppeLesen(INST[eigene].plaetze))
    if not erzwingen and text == zuletztText and FV.Now() - (zuletzt or 0) < NEU_SENDEN then return end
    zuletzt, zuletztText = FV.Now(), text
    FV.SendGuild("G^" .. eigeneSeit .. "^" .. text, true)
end

-- Im Chat und, wenn offen, direkt am Fenster
local function sagen(text) FV.Print(text); if FV.Style then FV.Style.Meldung(_G.FussvolkGruppen, text) end end

function FV.GruppeEintragen(key)
    if not INST[key] then return false end
    if FV.char and FV.char.dead then sagen("Dein Charakter ist gefallen. Einträge sind mit einem neuen Charakter wieder möglich."); return false end
    if not FV.BinAnfuehrer() then sagen("Nur die Gruppenleitung kann die Gruppe eintragen."); return false end
    if FV.MeineRollen() == "" then sagen("Bitte zuerst oben die eigene Rolle auswählen."); return false end
    local _, frei = FV.GruppeFehlt(FV.GruppeLesen(INST[key].plaetze), INST[key].plaetze)
    if frei == 0 then sagen("Deine Gruppe ist bereits vollständig."); return false end
    if eigene ~= key then eigeneSeit = FV.Now() end
    eigene = key
    melden(true)
    if win and win.streifen then win.streifen:Hide() end
    neuZeichnen()
    return true
end

function FV.GruppeAustragen(grund)
    if not eigene then return end
    eigene, zuletztText = nil, nil
    FV.anfragen = {}
    FV.SendGuild("G0", true)
    if grund then FV.Print(grund) end
    neuZeichnen()
end

-- Nach jeder Änderung an Gruppe oder Rollen
function FV.GruppeGeaendert()
    if eigene then
        local inst = INST[eigene]
        for name in pairs(FV.anfragen) do
            for _, m in ipairs(FV.GruppeLesen(inst.plaetze)) do if m.name == name then FV.anfragen[name] = nil end end
        end
        if not FV.BinAnfuehrer() then FV.GruppeAustragen("Du bist einer anderen Gruppe beigetreten. Dein Eintrag wurde entfernt.")
        elseif select(2, FV.GruppeFehlt(FV.GruppeLesen(inst.plaetze), inst.plaetze)) == 0 then FV.GruppeAustragen("Deine Gruppe ist vollständig. Der Eintrag wurde entfernt.")
        else melden() end
    end
    neuZeichnen()
end

-- Rolle eines Gruppenmitglieds im eigenen Eintrag weiterschalten
function FV.GruppenRolle(name)
    local r
    for _, m in ipairs(FV.GruppeLesen(eigene and INST[eigene].plaetze or 5)) do if m.name == name then r = m.rolle end end
    fest[name] = r == "T" and "H" or (r == "H" and "D" or "T")
    FV.GruppeGeaendert()
end

-- Andere Einträge ----------------------------------------------------------------------------------------------
-- filter: { key = nur diese Instanz, passend = nur meine Stufe, rolle = nur wo eine meiner Rollen fehlt }
function FV.GruppePasst(g)
    local i, s = INST[g.key], stufe()
    return s >= i.von and s <= i.bis
end
function FV.RolleFehlt(g)
    local f, frei = FV.GruppeFehlt(g.komp, INST[g.key].plaetze)
    if frei == 0 then return false end
    local m = FV.MeineRollen()
    for _, r in ipairs({ "T", "H", "D" }) do if m:find(r) and f[r] > 0 then return true, r end end
    return false
end
function FV.GruppenListe(filter)
    filter = filter or {}
    local out, grenze = {}, FV.Now() - VERFALL
    local function dazu(g)
        if (filter.key and g.key ~= filter.key) or (filter.passend and not FV.GruppePasst(g)) or (filter.rolle and not FV.RolleFehlt(g)) then return end
        out[#out + 1] = g
    end
    for name, g in pairs(FV.gruppen) do if g.ts < grenze then FV.gruppen[name] = nil else dazu(g) end end
    for _, g in ipairs(FV.sim and FV.sim.gruppen or {}) do dazu(g) end
    table.sort(out, function(a, b)
        local pa, pb = FV.GruppePasst(a), FV.GruppePasst(b)
        if pa ~= pb then return pa end
        if a.key ~= b.key then return INST[a.key].nr < INST[b.key].nr end
        return a.from < b.from
    end)
    return out
end

function FV.GruppeAnfragen(g)
    if FV.MeineRollen() == "" then sagen("Bitte zuerst oben die eigene Rolle auswählen."); return false end
    if g.eigen then return false end
    if FV.Now() - (gefragt[g.from] or -1e9) < 60 then FV.Print("Du hast " .. g.from .. " bereits angefragt."); return false end
    gefragt[g.from] = FV.Now()
    if FV.ProbeMitglied and FV.ProbeMitglied(g.from) then FV.Print("Probegilde: Im Spiel erhielte " .. g.from .. " jetzt deine Anfrage.")
    else
        FV.SendGuild(table.concat({ "A", g.from, FV.MeineRollen() }, "^"), true)
        FV.Print("Anfrage an " .. g.from .. " gesendet. Bei Zusage folgt eine Einladung.")
    end
    neuZeichnen()
    return true
end
function FV.SchonGefragt(name) return FV.Now() - (gefragt[name] or -1e9) < 60 end

-- Anfragen an mich, älteste zuerst
function FV.AnfragenListe()
    local out = {}
    for name, a in pairs(FV.anfragen) do
        if FV.Now() - a.ts > ANFRAGE_ALT then FV.anfragen[name] = nil else out[#out + 1] = { name = name, rollen = a.rollen, klasse = a.klasse, level = a.level, ts = a.ts, probe = a.probe, gesehen = a.gesehen } end
    end
    table.sort(out, function(a, b) if a.ts ~= b.ts then return a.ts < b.ts end return a.name < b.name end)
    return out
end

function FV.AnfrageGesehen(name) if FV.anfragen[name] then FV.anfragen[name].gesehen = true end end

local anfrageBanner
function FV.AnfrageErhalten(name, rollen, probe)
    if not eigene or FV.anfragen[name] then return end
    local info = FV.rosterInfo[name] or (FV.sim and FV.sim.mitglieder[name]) or {}
    FV.anfragen[name] = { rollen = rollen, klasse = FV.KlasseVon(name), level = info.level or 0, ts = FV.Now(), probe = probe }
    local S = FV.Style
    if S and _G.UIParent then
        if not anfrageBanner then
            anfrageBanner = S.Banner("FussvolkAnfrage", 420, 70); anfrageBanner:SetPoint("TOP", UIParent, "TOP", 0, -120)
            anfrageBanner.t = S.Text(anfrageBanner, "title", 17, S.C.gold); anfrageBanner.t:SetPoint("TOP", 0, -14); anfrageBanner.t:SetJustifyH("CENTER")
            anfrageBanner.u = S.Text(anfrageBanner, "bold", 13, S.C.knochen); anfrageBanner.u:SetPoint("TOP", anfrageBanner.t, "BOTTOM", 0, -4); anfrageBanner.u:SetJustifyH("CENTER")
        end
        local r = {}
        for _, k in ipairs({ "T", "H", "D" }) do if rollen:find(k) then r[#r + 1] = S.ROLLE[k][3] end end
        anfrageBanner.t:SetText(name .. " möchte beitreten")
        anfrageBanner.u:SetText(FV.Upper(string.format("%s, Stufe %s, %s", FV.ClassName(FV.KlasseVon(name) or "?"), tostring(info.level or "?"), table.concat(r, " oder "))))
        if not FV.InKampf() then anfrageBanner:Flash(6) end
        if FV.db.options.sound and _G.PlaySound then FV.Call(_G.PlaySound, 8959) end
    end
    neuZeichnen()
end

function FV.AnfrageAnnehmen(name)
    local a = FV.anfragen[name]
    if not a then return end
    FV.anfragen[name] = nil
    if a.probe then FV.Print("Probegilde: Im Spiel erhielte " .. name .. " jetzt eine Einladung.")
    else
        FV.Einladen(name)
    end
    neuZeichnen()
end
function FV.AnfrageAblehnen(name)
    local a = FV.anfragen[name]
    if not a then return end
    FV.anfragen[name] = nil
    if not a.probe then FV.SendGuild("Z^" .. name, true) end
    neuZeichnen()
end

function FV.OnGruppenNachricht(who, text)
    if not (FV.db and who) then return end
    local p = FV.Split(text, "^")
    if p[1] == "G0" then FV.gruppen[who] = nil
    elseif p[1] == "G" then
        local key, komp = p[3], FV.KompLesen(p[4])
        if not INST[key or ""] or #komp == 0 then return end
        local alt = FV.gruppen[who]
        FV.gruppen[who] = { from = who, key = key, komp = komp, ts = FV.Now(), seit = FV.Zahl(p[2], FV.Now() - 86400, FV.Now() + 300) or FV.Now() }
        if FV.db.options.gruppenHinweis and (not alt or alt.key ~= key) then
            FV.Print("Gruppensuche: " .. who .. " sucht Mitspieler für " .. INST[key].name .. ".")
        end
    elseif p[1] == "A" then
        if p[2] ~= ich() then return end
        local r = FV.RollenSauber(p[3])
        if r ~= "" then FV.AnfrageErhalten(who, r) end
        return
    elseif p[1] == "Z" then
        if p[2] == ich() and gefragt[who] then FV.Print(who .. " hat derzeit keinen freien Platz.") end
        return
    end
    neuZeichnen()
end

table.insert(FV.takt, function() if eigene then melden() end end)
FV.On("GROUP_ROSTER_UPDATE", function() FV.GruppeGeaendert() end)
FV.On("PLAYER_ROLES_ASSIGNED", function() FV.GruppeGeaendert() end)
FV.On("PLAYER_ENTERING_WORLD", function()
    -- In der Instanz angekommen: Eintrag ist erledigt
    if eigene and _G.IsInInstance and select(1, _G.IsInInstance()) then eigene, zuletztText = nil, nil; FV.anfragen = {}; neuZeichnen() end
end)
FV.On("PLAYER_DEAD", function() if eigene then FV.GruppeAustragen() end end)

-- Fenster --------------------------------------------------------------------------------------------------------
local filter = {}
local wahl
local MAXZ, MAXA = 4, 3

-- Instanz, die am besten zur Stufe passt: die, deren Mitte der eigenen Stufe am nächsten liegt
function FV.PassendeInstanz(s)
    local beste, abstand
    for _, e in ipairs(FV.INSTANZEN) do
        local d = math.abs((e[3] + e[4]) / 2 - s) + ((s < e[3] or s > e[4]) and 10 or 0)
        if not abstand or d < abstand then beste, abstand = e[1], d end
    end
    return beste
end

local function instanzListe(mitAlle)
    local S, l, s = FV.Style, {}, stufe()
    if mitAlle then l[1] = { "", "Alle Instanzen" } end
    for _, e in ipairs(FV.INSTANZEN) do
        local passt = s >= e[3] and s <= e[4]
        l[#l + 1] = { e[1], e[2], (e[3] == e[4] and tostring(e[3]) or (e[3] .. " bis " .. e[4])) .. (e[5] > 5 and (", " .. e[5] .. " Leute") or ""), passt and S.C.knochen or S.C.grau }
    end
    return l
end

-- Ein Platz in der Gruppe: Rolle und Klasse, oder welche Rolle fehlt
local function platz(parent)
    local S = FV.Style
    local p = CreateFrame("Button", nil, parent)
    p.bg = p:CreateTexture(nil, "BACKGROUND"); p.bg:SetAllPoints()
    p.rand = S.Rahmen(p, S.C.linie, 1, 1, 0)
    p.s = S.Symbol(p, "tank", 16, S.C.grau)
    p.t = S.Text(p, "bold", 12, S.C.knochen); p.t:SetWordWrap(false)
    function p:Belegen(m, frei, kurz)
        local rolle = m and m.rolle or frei
        local d = S.ROLLE[rolle or ""]
        self.s:SetShown(d ~= nil)
        if d then self.s:Setze(d[1], m and d[2] or S.C.matt) end
        self.s:ClearAllPoints(); self.t:ClearAllPoints()
        if kurz then self.s:SetPoint("CENTER") else self.s:SetPoint("LEFT", 5, 0) end
        self.t:SetPoint("LEFT", d and 22 or 7, 0); self.t:SetPoint("RIGHT", 0, 0)
        self.t:SetShown(not kurz)
        if m then
            local c = S.C.knochen
            self.bg:SetColorTexture(0.20, 0.145, 0.09, 1)
            for _, l in ipairs(self.rand) do l:SetColorTexture(S.rgb(S.C.bronze)) end
            self.t:SetText(FV.Upper(m.klasse and FV.ClassName(m.klasse) or "Unbekannt")); self.t:SetTextColor(S.rgb(c))
        else
            self.bg:SetColorTexture(0.02, 0.017, 0.014, 0.9)
            for _, l in ipairs(self.rand) do l:SetColorTexture(S.rgb(S.C.linie, 0.7)) end
            self.t:SetText("FREI"); self.t:SetTextColor(S.rgb(S.C.grau))
        end
        self:Show()
    end
    return p
end

local REIHE = { T = 1, H = 2, D = 3, ["?"] = 4 }
-- Plätze der Reihe nach: erst die Besetzten (Tank, Heiler, Schaden), dann die freien mit der fehlenden Rolle
local function plaetzeFuellen(slots, g, kurz)
    local inst = INST[g.key]
    local l = {}
    for i, m in ipairs(g.komp) do l[i] = m; m.i = i end
    table.sort(l, function(a, b) local x, y = REIHE[a.rolle or "?"], REIHE[b.rolle or "?"]; if x ~= y then return x < y end return a.i < b.i end)
    local f = FV.GruppeFehlt(g.komp, inst.plaetze)
    for i = 1, 5 do
        if l[i] then slots[i].m = l[i]; slots[i]:Belegen(l[i], nil, kurz)
        else
            slots[i].m = nil
            local r = (f.T > 0 and "T") or (f.H > 0 and "H") or "D"
            f[r] = f[r] - 1
            slots[i]:Belegen(nil, r, kurz)
        end
    end
end

-- Große Gruppen: Zahl je Rolle und die Klassen als Text
local function grossText(g)
    local S, n, kl = FV.Style, { T = 0, H = 0, D = 0, ["?"] = 0 }, {}
    for _, m in ipairs(g.komp) do n[m.rolle or "?"] = n[m.rolle or "?"] + 1; if m.klasse then kl[m.klasse] = (kl[m.klasse] or 0) + 1 end end
    local t = {}
    for _, k in ipairs(KLASSEN) do if kl[k] then t[#t + 1] = kl[k] .. " " .. FV.Upper(FV.ClassName(k)) end end
    return string.format("%s%d TANK   %d HEILER   %d SCHADEN|r     ", S.Hex(S.C.gold), n.T, n.H, n.D) .. table.concat(t, "  ")
end

local function tooltip(r)
    local g = r.g
    if not (g and _G.GameTooltip) then return end
    local S, inst = FV.Style, INST[g.key]
    GameTooltip:SetOwner(r, "ANCHOR_RIGHT")
    GameTooltip:AddLine(inst.name, S.rgb(S.C.gold))
    GameTooltip:AddLine("Gruppenleitung: " .. g.from, 1, 1, 1)
    for _, m in ipairs(g.komp) do GameTooltip:AddLine((S.ROLLE[m.rolle or ""] and S.ROLLE[m.rolle][3] or "Rolle offen") .. ": " .. (m.klasse and FV.ClassName(m.klasse) or "unbekannt"), S.rgb(S.C.knochen)) end
    local f = FV.GruppeFehlt(g.komp, inst.plaetze)
    for _, k in ipairs({ "T", "H", "D" }) do if f[k] > 0 then GameTooltip:AddLine("Gesucht: " .. f[k] .. "x " .. S.ROLLE[k][3], 0.7, 0.67, 0.62) end end
    GameTooltip:Show()
end

local ab


local function anordnen(f, k)
    if not f.zeilen then return end
    local S = FV.Style
    f.k = k
    local w = k and 400 or 720
    f:SetSize(w, k and 488 or 684)
    f.title:SetText(k and "Gruppen" or "Gruppensuche")
    f.sub:SetShown(not k); f.rolleT:SetShown(not k)
    f.rollen:ClearAllPoints()
    if k then f.rollen:SetPoint("TOPLEFT", 16, -60) else f.rollen:SetPoint("TOPLEFT", 158, -90) end
    f.filter:ClearAllPoints()
    if k then f.filter:SetPoint("TOPRIGHT", -16, -58); f.filter:SetSize(240, 34); f.filter.label:SetWidth(200) else f.filter:SetPoint("TOPRIGHT", -18, -86); f.filter:SetSize(320, 36); f.filter.label:SetWidth(280) end
    f.passend:SetShown(not k); f.fehlt:SetShown(not k)
    for i, r in ipairs(f.zeilen) do
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 18, (k and -100 or -168) - (i - 1) * (k and 38 or 74)); r:SetSize(w - 36, k and 38 or 74)
        r.name:ClearAllPoints(); r.name:SetPoint("TOPLEFT", 2, k and -4 or -9); r.name:SetWidth(k and 190 or 380); S.Font(r.name, "title", k and 13 or 16)
        r.info:ClearAllPoints(); r.info:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -2); r.info:SetShown(k)
        r.wer:SetShown(not k)
        r.knopf:SetSize(k and 76 or 108, k and 28 or 44); r.knopf:ClearAllPoints(); r.knopf:SetPoint("RIGHT", -2, 0)
        S.Font(r.knopf.label, "title", k and 11 or 16)
        r.gross:SetShown(false)
        for j, p in ipairs(r.p) do
            p:ClearAllPoints(); p:SetSize(k and 19 or 111, k and 22 or 26)
            if k then p:SetPoint("RIGHT", -84 - (5 - j) * 21, 0) else p:SetPoint("BOTTOMLEFT", (j - 1) * 114, 8) end
            p.s:SetSize(k and 13 or 16, k and 13 or 16)
        end
    end
    f.leiste:ClearAllPoints(); f.leiste:SetPoint("TOPRIGHT", -8, k and -100 or -168); f.leiste:SetHeight(k and 228 or 296)
    f.leer:ClearAllPoints(); f.leer:SetPoint("TOP", 0, k and -190 or -290)
    f.eigen:ClearAllPoints(); f.eigen:SetPoint("BOTTOMLEFT", 12, 12); f.eigen:SetPoint("BOTTOMRIGHT", -12, 12); f.eigen:SetHeight(k and 140 or 188)
    f.wahl:ClearAllPoints(); f.wahl:SetPoint("TOPLEFT", 12, k and -10 or -40); f.wahl:SetSize(k and 230 or 380, k and 32 or 38); f.wahl.label:SetWidth(k and 190 or 340)
    f.los:ClearAllPoints(); f.los:SetPoint("LEFT", f.wahl, "RIGHT", 8, 0); f.los:SetSize(k and 114 or 170, k and 32 or 38); S.Font(f.los.label, "title", k and 12 or 16)
    f.eigenT:SetShown(not k)
    for j, p in ipairs(f.meine) do
        p:ClearAllPoints(); p:SetSize(k and 68 or 126, 26); p:SetPoint("BOTTOMLEFT", 12 + (j - 1) * (k and 71 or 133), k and 38 or 40)
    end
    for j, a in ipairs(f.anfr) do
        a:ClearAllPoints(); a:SetPoint("BOTTOMLEFT", 6, 8 + (MAXA - j) * 30); a:SetPoint("BOTTOMRIGHT", -6, 8 + (MAXA - j) * 30); a:SetHeight(29)
        a.info:SetShown(not k); a.weg:SetSize(k and 58 or 100, 24); a.ja:SetSize(k and 76 or 110, 24)
    end
    FV.RefreshGruppen()
end

local function bauen()
    local S = FV.Style
    win = S.Window("FussvolkGruppen", 720, 700, "Gruppensuche", { anordnen = anordnen })
    win.sub = S.Text(win, "text", 14, S.C.grau); win.sub:SetPoint("TOPLEFT", 18, -62)
    win.sub:SetText(FV.Upper("Nur für Gildenmitglieder. Instanz auswählen und Gruppe eintragen."))
    win.rolleT = S.Text(win, "text", 14, S.C.knochen); win.rolleT:SetPoint("TOPLEFT", 18, -98); win.rolleT:SetText(FV.Upper("Meine Rolle"))
    win.rollen = S.Rollenwahl(win, 32, function() FV.RefreshGruppen() end)
    win.filter = S.Auswahl(win, 320, 36, function() return instanzListe(true) end, function() return filter.key or "" end, function(v) filter.key = v ~= "" and v or nil; ab(true); FV.RefreshGruppen() end)
    win.passend = S.Check(win, "Nur meine Stufe", function() return filter.passend end, function(v) filter.passend = v; FV.RefreshGruppen() end, 200); win.passend:SetPoint("TOPLEFT", 16, -132)
    win.fehlt = S.Check(win, "Nur freie Plätze für meine Rolle", function() return filter.rolle end, function(v) filter.rolle = v; FV.RefreshGruppen() end, 280); win.fehlt:SetPoint("TOPLEFT", 232, -132)
    win.zeilen = {}
    for i = 1, 6 do
        local r = S.Zeile(win, 74)
        r.name = S.Text(r, "title", 16, S.C.gold); r.name:SetWordWrap(false)
        r.info = S.Text(r, "text", 12, S.C.grau)
        r.wer = S.Text(r, "text", 13, S.C.grau); r.wer:SetPoint("TOPRIGHT", -122, -11); r.wer:SetJustifyH("RIGHT")
        r.gross = S.Text(r, "bold", 13, S.C.knochen); r.gross:SetPoint("BOTTOMLEFT", 2, 14); r.gross:SetWidth(540); r.gross:SetWordWrap(false)
        r.p = {}
        for j = 1, 5 do local p = platz(r); p:EnableMouse(false); r.p[j] = p end
        r.knopf = S.Button(r, "Anfragen", 122, 44, true)
        r.knopf:SetScript("OnClick", function() if r.g and not r.knopf.aus then FV.GruppeAnfragen(r.g) end end)
        r.rein = tooltip
        r:SetScript("OnClick", function(self, taste) if self.g and taste == "RightButton" then FV.MitgliedMenue(self.g.from) end end)
        win.zeilen[i] = r
    end
    win.leer = S.Text(win, "title", 17, S.C.grau); win.leer:SetJustifyH("CENTER"); win.leer:SetWidth(360)
    ab = S.Blaettern(win, function() return win.k and 6 or MAXZ end, function() return #FV.GruppenListe(filter) end, function() FV.RefreshGruppen() end)
    -- Mein Eintrag
    local e = CreateFrame("Frame", nil, win); S.Frame(e, { border = 1, alpha = 0.7 }); win.eigen = e
    win.eigenT = S.Text(e, "title", 17, S.C.gold); win.eigenT:SetPoint("TOPLEFT", 12, -12)
    win.wahl = S.Auswahl(e, 380, 38, function() return instanzListe(false) end, function() return wahl end, function(v) wahl = v; if eigene then FV.GruppeEintragen(v) end; FV.RefreshGruppen() end)
    win.los = S.Button(e, "Eintragen", 170, 38, true)
    win.los:SetScript("OnClick", function() if eigene then FV.GruppeAustragen() else FV.GruppeEintragen(wahl) end end)
    win.meine = {}
    for j = 1, 5 do
        local p = platz(e); p:SetScript("OnClick", function(self) if self.m and self.m.name then FV.GruppenRolle(self.m.name) end end)
        p:SetScript("OnEnter", function(self) if self.m and self.m.name and _G.GameTooltip then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(self.m.name, S.rgb(S.C.gold)); GameTooltip:AddLine("Klick wechselt die Rolle", 1, 1, 1); GameTooltip:Show() end end)
        p:SetScript("OnLeave", function() if _G.GameTooltip then GameTooltip:Hide() end end)
        win.meine[j] = p
    end
    win.meineGross = S.Text(e, "bold", 13, S.C.knochen); win.meineGross:SetPoint("BOTTOMLEFT", 14, 46); win.meineGross:SetWidth(620); win.meineGross:SetWordWrap(false)
    -- Anfragen, wenn ich eingetragen bin
    win.anfr = {}
    for j = 1, MAXA do
        local a = S.Zeile(e, 30)
        a.bg:SetColorTexture(S.rgb(S.C.kohle))
        a.r = {}
        a.name = S.Text(a, "title", 14, S.C.gold); a.name:SetPoint("LEFT", 8, 0)
        a.info = S.Text(a, "text", 13, S.C.knochen); a.info:SetPoint("LEFT", 170, 0)
        for q, k in ipairs({ "T", "H", "D" }) do a.r[k] = S.Symbol(a, S.ROLLE[k][1], 16, S.ROLLE[k][2]); a.r[k]:SetPoint("RIGHT", -248 + q * 20 - 40, 0) end
        a.weg = S.Button(a, "Absagen", 100, 24, false); a.weg:SetPoint("RIGHT", -4, 0); a.weg:SetScript("OnClick", function() FV.AnfrageAblehnen(a.n) end)
        a.ja = S.Button(a, "Einladen", 110, 24, true); a.ja:SetPoint("RIGHT", a.weg, "LEFT", -6, 0); a.ja:SetScript("OnClick", function() FV.AnfrageAnnehmen(a.n) end)
        a:SetScript("OnClick", function(self, taste) FV.MitgliedKlick(self.n, taste) end)
        a:SetScript("OnEnter", nil); a:SetScript("OnLeave", nil)
        a:Hide()
        win.anfr[j] = a
    end
    S.Anordnen(win)
end

function FV.ShowGruppen(key)
    if not FV.Style then return end
    wahl = eigene or wahl or FV.PassendeInstanz(stufe())
    if key ~= nil then filter.key = key end
    if not win then bauen() end
    win.filter:Zeigen(); win.wahl:Zeigen()
    FV.RefreshGruppen()
    win:Show()
end

function FV.RefreshGruppen()
    if not (win and win.anfr and win.anfr[MAXA]) then return end
    local S, k = FV.Style, win.k
    local liste = FV.GruppenListe(filter)
    local zeilen, start = k and 6 or MAXZ, ab()
    win.leer:SetShown(#liste == 0)
    win.leer:SetText((filter.key or filter.passend or filter.rolle) and "Für diese Auswahl gibt es keine Einträge." or "Zurzeit gibt es keine Einträge. Unten lässt sich eine Gruppe eintragen.")
    for i, r in ipairs(win.zeilen) do
        local g = i <= zeilen and liste[i + start] or nil
        r.g = g
        if g then
            local inst = INST[g.key]
            local passt, gross = FV.GruppePasst(g), inst.plaetze > 5
            r.name:SetText(inst.name); r.name:SetTextColor(S.rgb(passt and S.C.gold or S.C.grau))
            local stand = #g.komp .. " von " .. inst.plaetze
            local stufen = "Stufe " .. (inst.von == inst.bis and inst.von or (inst.von .. " bis " .. inst.bis))
            r.wer:SetText(FV.Upper(g.from .. "  ·  " .. stand .. "  ·  " .. stufen)); r.info:SetText(FV.Upper(g.from .. " · " .. stand))
            for _, p in ipairs(r.p) do p:SetShown(not gross) end
            r.gross:SetShown(gross and not k)
            if gross then r.gross:SetText(grossText(g)) else plaetzeFuellen(r.p, g, k) end
            local frage = FV.SchonGefragt(g.from)
            r.knopf:SetLabel(frage and "Angefragt" or "Anfragen"); r.knopf:Sperren(frage)
        end
        r:SetShown(g ~= nil)
    end
    -- Mein Eintrag und Anfragen
    local anfr = eigene and FV.AnfragenListe() or {}
    for j, a in ipairs(win.anfr) do
        local e = anfr[j]
        if e then
            a.n = e.name; a.name:SetText(e.name)
            a.info:SetText(FV.Upper(FV.ClassName(e.klasse or "?") .. ", Stufe " .. tostring(e.level)))
            for r, s in pairs(a.r) do s:SetShown(e.rollen:find(r) ~= nil and not k) end
        end
        a:SetShown(e ~= nil)
    end
    win.eigenT:SetText(eigene and (#anfr > 0 and "Anfragen für deine Gruppe" or "Deine Gruppe ist eingetragen") or (FV.char.dead and "Dein Charakter ist gefallen" or "Eigene Gruppe eintragen"))
    win.los:SetLabel(eigene and "Austragen" or "Eintragen")
    local inst = INST[wahl or "RFA"]
    local meine = { key = inst.key, komp = FV.GruppeLesen(inst.plaetze) }
    local platzFrei = #anfr == 0
    for _, p in ipairs(win.meine) do p:SetShown(false) end
    win.meineGross:SetShown(platzFrei and inst.plaetze > 5)
    if platzFrei then
        if inst.plaetze > 5 then win.meineGross:SetText(grossText(meine)) else plaetzeFuellen(win.meine, meine, k) end
    end
end
