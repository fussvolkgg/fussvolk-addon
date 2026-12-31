-- Fussvolk Hardcore | Companions.lua
-- Gefährten: Wer aus der Gilde ist gerade online? Sortieren nach Entfernung, Stufe, Rolle oder Name.

local _, FV = ...
FV = _G.FussvolkAddon

-- Gefährten ------------------------------------------------------------------------------------
local ROLLE_NR = { T = 1, H = 2, D = 3 }
local function rolleNr(r) return ROLLE_NR[(r or ""):sub(1, 1)] or 9 end

local KLASSEN = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID" }
local STUFEN = { { 1, 19 }, { 20, 39 }, { 40, 59 }, { 60, 60 } }

-- Alle Online-Mitglieder, mit Probegilde auch deren Mitglieder.
-- sort: meter, stufe (höchste zuerst), rolle, klasse, gebiet, stream, name. um = true dreht die Reihenfolge um.
-- filter: { rolle = "T", klasse = "MAGE", von =, bis =, gebiet =, nah = true, stream = true }
function FV.FindCompanions(spanne, sort, um, filter)
    local out, f = {}, filter or {}
    local myLevel = tonumber(_G.UnitLevel and _G.UnitLevel("player")) or 1
    local me = FV.ShortName(_G.UnitName and _G.UnitName("player"))
    local function dazu(name, level, klasse, zone, handle, stream)
        if not name or name == me or not level then return end
        if spanne and math.abs(level - myLevel) > spanne then return end
        local rollen, meter = FV.RollenVon(name), FV.EntfernungZu(name)
        if (f.rolle and not rollen:find(f.rolle)) or (f.klasse and klasse ~= f.klasse) or (f.von and (level < f.von or level > f.bis))
            or (f.gebiet and zone ~= f.gebiet) or (f.nah and not FV.InDerNaehe(name)) or (f.stream and not stream) then return end
        out[#out + 1] = { name = name, level = level, class = klasse or "", zone = zone or "", handle = handle, stream = stream and true or false, meter = meter, rollen = rollen }
    end
    local n = (_G.GetNumGuildMembers and _G.GetNumGuildMembers()) or 0
    for i = 1, n do
        local ok, name, _, _, level, class, zone, _, _, online = pcall(_G.GetGuildRosterInfo, i)
        name = ok and FV.ShortName(name) or nil
        if name and FV.Safe(online) then
            local m = FV.db.members[name]
            local p = FV.positions[name]
            dazu(name, tonumber(FV.Safe(level)), FV.KlasseVon(name) or FV.Safe(class), FV.Safe(zone), m and m.handle or nil, (p and p.stream) or (m and m.stream))
        end
    end
    if FV.sim then
        for name, m in pairs(FV.sim.mitglieder) do dazu(name, m.level, m.klasse, "Probegilde", m.handle, m.stream) end
    end
    local function wert(e)
        if sort == "stufe" then return -e.level elseif sort == "rolle" then return rolleNr(e.rollen) elseif sort == "name" then return e.name:lower()
        elseif sort == "klasse" then return FV.ClassName(e.class):lower() elseif sort == "gebiet" then return e.zone:lower()
        elseif sort == "stream" then return (e.stream and "0" or "1") .. ((e.handle and e.handle ~= "") and e.handle:lower() or "~") end
        return e.meter or 1e9
    end
    table.sort(out, function(a, b)
        local x, y = wert(a), wert(b)
        if x ~= y then
            -- Wer keine Entfernung hat, steht immer unten
            if sort == "meter" and (x == 1e9 or y == 1e9) then return x < y end
            if um then return x > y end
            return x < y
        end
        -- Gleichstand nach Name, nicht nach Entfernung: Sonst springen die Zeilen, sobald jemand läuft
        return a.name < b.name
    end)
    return out
end

local win, ab
local ROWS, ROWS_K = 12, 10
local filter = {}
FV.gefaehrtenFilter = filter
local function liste() return FV.FindCompanions(nil, FV.char.gefaehrtenSort or "meter", FV.char.gefaehrtenUm, filter) end
-- Solange die Maus über der Liste ist, bleibt die Reihenfolge stehen. So rutscht niemand unter dem Zeiger weg.
-- Neue kommen unten dazu, wer geht, fällt raus.
local reihenfolge
function FV.ReihenfolgeHalten(l, alt)
    if not alt then return l end
    local da, out = {}, {}
    for _, e in ipairs(l) do da[e.name] = e end
    for _, n in ipairs(alt) do if da[n] then out[#out + 1] = da[n]; da[n] = nil end end
    for _, e in ipairs(l) do if da[e.name] then out[#out + 1] = e end end
    return out
end
local function filterAn() return next(filter) ~= nil end
local function filterWeg() for k in pairs(filter) do filter[k] = nil end end

-- Was unter einem Spaltenkopf aufklappt: Sortieren, darunter Filtern (mit Anzahl)
local function zahl(aenderung)
    local g = {}
    for k, v in pairs(filter) do g[k] = v end
    for k, v in pairs(aenderung) do if v == "" then g[k] = nil else g[k] = v end end
    return tostring(#FV.FindCompanions(nil, "name", false, g))
end
local function sortiert(s, um) return (FV.char.gefaehrtenSort or "meter") == s and (FV.char.gefaehrtenUm or false) == um end
local function sorte(s, um, text) return { { sort = s, um = um }, text, an = sortiert(s, um) } end
local function wahl(text, aenderung, an, farbe) return { { filter = aenderung }, text, zahl(aenderung), farbe, an = an } end
local SPALTEN
SPALTEN = {
    { "rolle", "Rolle", 220, function(l)
        l[2] = sorte("rolle", false, "Tank, Heiler, Schaden"); l[3] = sorte("rolle", true, "Schaden, Heiler, Tank")
        l[4] = { nil, "Zeigen", kopf = true }; l[5] = wahl("Alle Rollen", { rolle = "" }, not filter.rolle)
        for _, r in ipairs({ "T", "H", "D" }) do local d = FV.Style.ROLLE[r]; l[#l + 1] = wahl(d[3], { rolle = r }, filter.rolle == r, d[2]) end
    end, function() return filter.rolle and FV.Style.ROLLE[filter.rolle][3] end },
    { "name", "Name", 200, function(l) l[2] = sorte("name", false, "A bis Z"); l[3] = sorte("name", true, "Z bis A") end, function() end },
    { "klasse", "Klasse", 230, function(l)
        l[2] = sorte("klasse", false, "A bis Z"); l[3] = sorte("klasse", true, "Z bis A")
        l[4] = { nil, "Zeigen", kopf = true }; l[5] = wahl("Alle Klassen", { klasse = "" }, not filter.klasse)
        for _, k in ipairs(KLASSEN) do l[#l + 1] = wahl(FV.ClassName(k), { klasse = k }, filter.klasse == k) end
    end, function() return filter.klasse and FV.ClassName(filter.klasse) end },
    { "stufe", "Stufe", 230, function(l)
        local s = tonumber(_G.UnitLevel("player")) or 1
        l[2] = sorte("stufe", false, "Höchste zuerst"); l[3] = sorte("stufe", true, "Niedrigste zuerst")
        l[4] = { nil, "Zeigen", kopf = true }; l[5] = wahl("Alle Stufen", { von = "", bis = "" }, not filter.von)
        l[6] = wahl("Nahe meiner Stufe", { von = math.max(1, s - 3), bis = s + 3 }, filter.von == math.max(1, s - 3) and filter.bis == s + 3)
        for _, st in ipairs(STUFEN) do l[#l + 1] = wahl(st[1] == st[2] and "Stufe 60" or (st[1] .. " bis " .. st[2]), { von = st[1], bis = st[2] }, filter.von == st[1] and filter.bis == st[2]) end
    end, function() return filter.von and (filter.von == filter.bis and tostring(filter.von) or (filter.von .. "-" .. filter.bis)) end },
    { "gebiet", "Gebiet", 240, function(l)
        l[2] = sorte("gebiet", false, "A bis Z"); l[3] = sorte("gebiet", true, "Z bis A")
        l[4] = { nil, "Zeigen", kopf = true }; l[5] = wahl("Alle Gebiete", { gebiet = "" }, not filter.gebiet)
        local da, z = {}, {}
        for _, e in ipairs(FV.FindCompanions(nil, "gebiet")) do if e.zone ~= "" and not da[e.zone] then da[e.zone] = true; z[#z + 1] = e.zone end end
        for _, g in ipairs(z) do l[#l + 1] = wahl(g, { gebiet = g }, filter.gebiet == g) end
    end, function() return filter.gebiet end },
    { "meter", "Entfernung", 240, function(l)
        l[2] = sorte("meter", false, "Nächste zuerst"); l[3] = sorte("meter", true, "Weiteste zuerst")
        l[4] = { nil, "Zeigen", kopf = true }; l[5] = wahl("Alle Entfernungen", { nah = "" }, not filter.nah)
        l[6] = wahl("Nur bis " .. FV.db.options.naheMeter .. " Meter", { nah = true }, filter.nah)
    end, function() return filter.nah and "Nah" end },
    { "stream", "Streamt als", 260, function(l)
        l[2] = sorte("stream", false, "Offen für Streams zuerst")
        l[3] = { nil, "Zeigen", kopf = true }; l[4] = wahl("Alle", { stream = "" }, not filter.stream)
        l[5] = wahl("Offen für gemeinsame Streams", { stream = true }, filter.stream)
    end, function() return filter.stream and "Offen" end },
}
FV.GefaehrtenSpalten = SPALTEN
-- Liste unter Spalte i (getestet)
function FV.GefaehrtenAuswahl(i) local l = { { nil, "Sortieren", kopf = true } }; SPALTEN[i][4](l); return l end
function FV.GefaehrtenWaehlen(o)
    if o.sort then FV.char.gefaehrtenSort, FV.char.gefaehrtenUm = o.sort, o.um end
    for k, v in pairs(o.filter or {}) do if v == "" then filter[k] = nil else filter[k] = v end end
    if ab then ab(true) end
    reihenfolge = nil
    FV.RefreshCompanions()
end

-- Lage der Spalten: normal { links, breite, rechtsbündig }, kompakt ebenso (nil = nicht zu sehen)
local LAGE = { rolle = { 4, 62 }, name = { 72, 150 }, klasse = { 252, 112 }, stufe = { 368, 54 }, gebiet = { 428, 118 }, meter = { 548, 96, true }, stream = { 664, 100 } }
local LAGE_K = { rolle = { 2, 52 }, name = { 56, 130 }, stufe = { 220, 48 }, meter = { 270, 72, true } }

local function anordnen(f, k)
    if not f.rows then return end
    local S = FV.Style
    f.k = k
    local w = k and 380 or 800
    f:SetSize(w, k and (92 + ROWS_K * 28 + 16) or (88 + ROWS * 34 + 82))
    f.ich:SetShown(not k)
    local oben = k and -88 or -86
    for i, sp in ipairs(SPALTEN) do
        local b, l = f.kopf[i], (k and LAGE_K or LAGE)[sp[1]]
        b:SetShown(l ~= nil)
        if l then b:ClearAllPoints(); b:SetPoint("TOPLEFT", 16 + l[1], oben + 27); b:SetWidth(l[2]) end
    end
    for i, r in ipairs(f.rows) do
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 16, oben - (i - 1) * (k and 28 or 34)); r:SetSize(w - 32, k and 28 or 34)
        for _, s in ipairs(r.r) do s:SetSize(k and 14 or 17, k and 14 or 17) end
        r.a:ClearAllPoints(); r.a:SetPoint("LEFT", k and 56 or 72, 0); r.a:SetWidth(k and 136 or 152); S.Font(r.a, "bold", k and 14 or 16)
        r.kam:ClearAllPoints(); r.kam:SetPoint("LEFT", k and 196 or 228, 0)
        r.b:ClearAllPoints(); r.b:SetPoint("LEFT", k and 220 or 368, 0)
        r.kl:SetShown(not k); r.c:SetShown(not k); r.d:SetShown(not k)
        r.e:ClearAllPoints(); r.e:SetPoint("RIGHT", r, "LEFT", k and 342 or 644, 0)
    end
    f.leiste:ClearAllPoints(); f.leiste:SetPoint("TOPRIGHT", -8, oben); f.leiste:SetHeight(k and ROWS_K * 28 or ROWS * 34)
    f.empty:ClearAllPoints(); f.empty:SetPoint("TOP", 0, k and -170 or -220)
    f.weg:ClearAllPoints(); f.weg:SetPoint("TOP", f.empty, "BOTTOM", 0, -14)
    FV.RefreshCompanions()
end

local function bauen()
    local S = FV.Style
    win = S.Window("FussvolkCompanions", 800, 600, "Gefährten", { anordnen = anordnen })
    -- Eigene Angaben getrennt von der Tabelle, sonst sehen sie aus wie Filter
    win.ich = CreateFrame("Frame", nil, win); S.Frame(win.ich, { border = 1, alpha = 0.7 }); win.ich:SetPoint("BOTTOMLEFT", 12, 12); win.ich:SetPoint("BOTTOMRIGHT", -12, 12); win.ich:SetHeight(54)
    local t = S.Text(win.ich, "title", 17, S.C.gold); t:SetPoint("LEFT", 14, 0); t:SetText("Über dich")
    win.gemeinsam = S.Check(win.ich, "Ich bin offen für gemeinsame Streams", function() return FV.db.gemeinsam end, function(v) FV.SetGemeinsam(v) end, 350)
    win.gemeinsam:SetPoint("LEFT", 124, 0)
    win.rollen = S.Rollenwahl(win.ich, 34); win.rollen:SetPoint("RIGHT", -10, 0)
    win.rolleT = S.Text(win.ich, "text", 14, S.C.knochen); win.rolleT:SetPoint("RIGHT", win.rollen, "LEFT", -12, 0); win.rolleT:SetText(FV.Upper("Ich spiele"))
    win.kopf = {}
    for i, sp in ipairs(SPALTEN) do
        win.kopf[i] = S.Spaltenkopf(win, sp[2], sp[3], sp[1] == "meter", function() return FV.GefaehrtenAuswahl(i) end, function(o) FV.GefaehrtenWaehlen(o[1]) end)
    end
    win.rows = {}
    for i = 1, ROWS do
        local r = S.Zeile(win, 34)
        r.r = {}; for j, k in ipairs({ "T", "H", "D" }) do r.r[j] = S.Symbol(r, S.ROLLE[k][1], 17, S.ROLLE[k][2]) end
        r.a = S.Text(r, "bold", 16, S.C.knochen); r.a:SetWordWrap(false)
        r.kam = S.Symbol(r, "stream", 15, S.C.alarm)
        r.kl = S.Text(r, "text", 13, S.C.grau); r.kl:SetPoint("LEFT", 252, 0); r.kl:SetWidth(112); r.kl:SetWordWrap(false)
        r.b = S.Text(r, "bold", 15, S.C.gold)
        r.c = S.Text(r, "text", 13, S.C.grau); r.c:SetPoint("LEFT", 428, 0); r.c:SetWidth(130); r.c:SetWordWrap(false)
        r.e = S.Text(r, "text", 13, S.C.knochen); r.e:SetJustifyH("RIGHT")
        r.d = S.Text(r, "text", 13, S.C.bronzeHell); r.d:SetPoint("LEFT", 664, 0); r.d:SetWidth(100); r.d:SetWordWrap(false)
        r:SetScript("OnClick", function(self, taste) FV.MitgliedKlick(self.n, taste) end)
        r.rein = function(self)
            local c = self.m
            if not (c and _G.GameTooltip) then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:AddLine(c.name, S.rgb(S.C.gold))
            GameTooltip:AddLine(FV.ClassName(c.class) .. ", Stufe " .. c.level .. (c.zone ~= "" and (", " .. c.zone) or ""), 1, 1, 1)
            if c.handle and c.handle ~= "" then GameTooltip:AddLine("Streamt als " .. c.handle, S.rgb(S.C.bronzeHell)) end
            if c.stream then GameTooltip:AddLine("Offen für gemeinsame Streams", S.rgb(S.C.alarm)) end
            GameTooltip:AddLine("Klick: anflüstern, Rechtsklick: weitere Optionen", 0.64, 0.61, 0.56); GameTooltip:Show()
        end
        win.rows[i] = r
    end
    win.empty = S.Text(win, "title", 17, S.C.grau); win.empty:SetJustifyH("CENTER")
    win.weg = S.Button(win, "Alle zeigen", 170, 36, false); win.weg:SetScript("OnClick", function() filterWeg(); ab(true); reihenfolge = nil; FV.RefreshCompanions() end)
    ab = S.Blaettern(win, function() return win.k and ROWS_K or ROWS end, function() return #liste() end, function() FV.RefreshCompanions() end)
    S.Anordnen(win)
end

function FV.ShowCompanions()
    if not win then FV.RequestRoster(); bauen() end
    reihenfolge = nil
    FV.RefreshCompanions()
    win:Show()
end

function FV.RefreshCompanions()
    if not (win and win.empty and ab) then return end
    local S = FV.Style
    local list, k = liste(), win.k
    local drauf = win:IsShown() and win.IsMouseOver and win:IsMouseOver()
    if drauf == true and reihenfolge then list = FV.ReihenfolgeHalten(list, reihenfolge) end
    reihenfolge = {}
    for i, e in ipairs(list) do reihenfolge[i] = e.name end
    local zeilen, start = k and ROWS_K or ROWS, ab()
    for i, sp in ipairs(SPALTEN) do
        local gewaehlt = sp[5]()
        if gewaehlt and #gewaehlt > 14 then gewaehlt = FV.CutUtf8(gewaehlt, 12) .. "…" end
        win.kopf[i]:Stand(gewaehlt or (k and sp[1] == "meter" and "Meter") or sp[2], gewaehlt ~= nil or (FV.char.gefaehrtenSort or "meter") == sp[1])
    end
    win.empty:SetShown(#list == 0); win.weg:SetShown(#list == 0 and filterAn())
    win.empty:SetText(filterAn() and "Keine Treffer für diese Auswahl." or "Derzeit ist niemand aus der Gilde online.")
    for i = 1, ROWS do
        local c, r = i <= zeilen and list[i + start] or nil, win.rows[i]
        r.n, r.m = c and c.name, c
        if c then
            local j = 0
            for q, x in ipairs({ "T", "H", "D" }) do
                local da = c.rollen:find(x) ~= nil
                r.r[q]:SetShown(da)
                if da then r.r[q]:ClearAllPoints(); r.r[q]:SetPoint("LEFT", (k and 2 or 4) + j * (k and 16 or 20), 0); j = j + 1 end
            end
            r.kam:SetShown(c.stream)
            r.a:SetText(c.name)
            r.kl:SetText(FV.Upper(FV.ClassName(c.class)))
            r.b:SetText(tostring(c.level)); r.c:SetText(FV.Upper(c.zone))
            r.e:SetText(c.meter and (math.floor(c.meter + 0.5) .. " M") or "–")
            r.d:SetText(c.handle and FV.Upper(c.handle) or "")
        end
        r:SetShown(c ~= nil)
    end
end
table.insert(FV.takt, function() if win and win:IsShown() then FV.RefreshCompanions() end end)
