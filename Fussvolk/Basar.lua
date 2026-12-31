-- Fussvolk Hardcore | Basar.lua
-- Gilden-Basar: Gesuche und Angebote innerhalb der Gilde (Guild-Found lebt vom Tauschen).
--   /fv suche <Text>   z. B. "/fv suche Leinenstoff für Verbände"
--   /fv biete <Text>   z. B. "/fv biete Kupfererz, 20 Stück"
--   /fv basar          Fenster öffnen, Klick auf einen Eintrag flüstert an
--   /fv basar weg      eigene Einträge zurückziehen
--   Gegenstände: Umschalt-Linksklick in Tasche, Bank, Beute oder Chat, oder in das Fenster ziehen
-- Nachricht an die Gilde: B^id^S|B^zeit^text^gegenstand^qualität^länge des Namens   (Rückzug: X^id)
-- Der Text beginnt mit dem Namen des Gegenstands, so lesen ihn auch ältere Versionen.
-- Einträge gelten 24 Stunden. Höchstens 3 eigene gleichzeitig. Eigene Einträge werden alle 20 Minuten
-- erneut gesendet, damit auch später Eingeloggte sie sehen.

local _, FV = ...
FV = _G.FussvolkAddon

local STUNDEN, MAX_EIGENE, NEU_SENDEN = 24, 3, 20 * 60
FV.BASAR = { STUNDEN = STUNDEN, MAX_EIGENE = MAX_EIGENE }

local function me() return FV.ShortName(_G.UnitName and _G.UnitName("player")) end

local function sauber(t)
    t = tostring(t or ""):gsub("[%^|\r\n]", " "):gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    t = FV.CutUtf8(t, 80)
    return t
end

local function aufraeumen()
    local grenze = FV.Now() - STUNDEN * 3600
    for id, e in pairs(FV.db.basar) do
        if type(e) ~= "table" or (tonumber(e.ts) or 0) < grenze then FV.db.basar[id] = nil end
    end
end

function FV.BasarEigene()
    local out, ich = {}, me()
    for _, e in pairs(FV.db.basar) do if e.from == ich then out[#out + 1] = e end end
    table.sort(out, function(a, b) return a.ts < b.ts end)
    return out
end

function FV.BasarListe()
    aufraeumen()
    local out = {}
    for _, e in pairs(FV.db.basar) do out[#out + 1] = e end
    for _, e in ipairs(FV.sim and FV.sim.basar or {}) do out[#out + 1] = e end   -- Probegilde aus dem Testlabor
    table.sort(out, function(a, b) if a.ts ~= b.ts then return a.ts > b.ts end return a.id < b.id end)
    return out
end

-- Gegenstände ---------------------------------------------------------------------------------------------------
local FARBE_Q = { ["9d9d9d"] = 0, ["ffffff"] = 1, ["1eff00"] = 2, ["0070dd"] = 3, ["a335ee"] = 4, ["ff8000"] = 5, ["e6cc80"] = 6, ["00ccff"] = 7 }
local QUAL = { [0] = { 0.62, 0.62, 0.62 }, { 1, 1, 1 }, { 0.12, 1, 0 }, { 0, 0.44, 0.87 }, { 0.64, 0.21, 0.93 }, { 1, 0.5, 0 }, { 0.90, 0.80, 0.50 }, { 0, 0.8, 1 } }
function FV.QualitaetsFarbe(q) return QUAL[tonumber(q) or 1] or QUAL[1] end

local function iteminfo(was)
    local f = (_G.C_Item and _G.C_Item.GetItemInfo) or _G.GetItemInfo
    if not f then return nil end
    local ok, name, link, q = pcall(f, was)
    if ok and FV.Safe(name) then return name, FV.Safe(link), tonumber(FV.Safe(q)) end
end

-- Aus einem Gegenstands-Link das Nötige herauslesen: { item = "item:2589", name = , q = }
function FV.ItemAusLink(link)
    link = FV.Safe(link)
    if type(link) ~= "string" then return nil end
    local item, name = link:match("|H(item:[%-%d:]+)[^|]*|h%[(.-)%]|h")
    if not item then return nil end
    item = item:gsub(":+$", "")
    if #item > 120 then item = table.concat({ unpack(FV.Split(item, ":"), 1, 9) }, ":"):gsub(":+$", "") end
    name = name:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|A.-|a", ""):gsub("%s+$", "")
    local q = tonumber(link:match("|cnIQ(%d)")) or FARBE_Q[(link:match("|cff(%x%x%x%x%x%x)") or ""):lower()]
    if not q then local _, _, qq = iteminfo(item); q = qq end
    return { item = item, name = name, q = q or 1 }
end

-- Vollständiger Link für Chat und Hinweisfenster. Kennt das Spiel den Gegenstand noch nicht, wird er nachgebaut.
function FV.ItemLink(e)
    if not e.item then return nil end
    local _, link = iteminfo(e.item)
    if link then return link end
    local c = FV.QualitaetsFarbe(e.q)
    return string.format("|cff%02x%02x%02x|H%s|h[%s]|h|r", math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255), e.item, FV.ItemName(e))
end
function FV.ItemName(e) return e.item and e.nl and e.text:sub(1, e.nl) or e.text end
function FV.ItemNotiz(e) return e.item and e.nl and (e.text:sub(e.nl + 1):gsub("^,?%s*", "")) or "" end
function FV.ItemBild(item)
    local id = tonumber(tostring(item):match("item:(%d+)"))
    local f = (_G.C_Item and _G.C_Item.GetItemIconByID) or _G.GetItemIcon
    if not (id and f) then return nil end
    local ok, bild = pcall(f, id)
    return ok and FV.Safe(bild) or nil
end

local function senden(e)
    local teile = { "B", e.id, e.art, tostring(e.ts), e.text }
    if e.item then teile[6], teile[7], teile[8] = e.item, tostring(e.q or 1), tostring(e.nl or #e.text) end
    local msg = table.concat(teile, "^")
    if #msg > 250 then teile[5] = FV.CutUtf8(e.text, #e.text - (#msg - 250)); teile[8] = teile[6] and tostring(math.min(e.nl or 0, #teile[5])); msg = table.concat(teile, "^") end
    FV.SendGuild(msg)
end

-- art: "S" = suche, "B" = biete
local function sagen(text) FV.Print(text); if FV.Style then FV.Style.Meldung(_G.FussvolkBasar, text) end end
-- ding: Ergebnis von FV.ItemAusLink oder nil
function FV.BasarNeu(art, text, ding)
    if not FV.db then return false end
    text = sauber(text)
    local nl
    if ding then
        local n = sauber(ding.name)
        nl, text = #n, text ~= "" and sauber(n .. ", " .. text) or n
    end
    if text == "" then sagen("Bitte eine Beschreibung eingeben oder einen Gegenstand ablegen."); return false end
    aufraeumen()
    local eigene = FV.BasarEigene()
    if #eigene >= MAX_EIGENE then
        sagen("Du hast bereits " .. MAX_EIGENE .. " Einträge im Basar. Bitte zuerst einen Eintrag zurückziehen.")
        return false
    end
    local ich = me() or "?"
    local e = { id = ich .. "-" .. FV.Now() .. "-" .. math.random(100, 999), from = ich, art = art == "B" and "B" or "S", text = text, ts = FV.Now(), item = ding and ding.item, q = ding and ding.q, nl = nl }
    FV.db.basar[e.id] = e
    local bf = _G.FussvolkBasar; if bf and bf.streifen then bf.streifen:Hide() end
    senden(e)
    FV.Print((e.art == "S" and "Gesuch" or "Angebot") .. " im Basar: " .. text .. " (24 Stunden für die Gilde sichtbar)")
    if FV.RefreshBasar then FV.RefreshBasar() end
    if FV.RefreshBlick then FV.RefreshBlick() end
    return true
end

function FV.BasarWeg()
    local n = 0
    for _, e in ipairs(FV.BasarEigene()) do
        FV.db.basar[e.id] = nil
        FV.SendGuild("X^" .. e.id); n = n + 1
    end
    FV.Print(n > 0 and (n .. " Einträge aus dem Basar entfernt.") or "Du hast keine Einträge im Basar.")
    if FV.RefreshBasar then FV.RefreshBasar() end
    if FV.RefreshBlick then FV.RefreshBlick() end
end

function FV.OnBasarMessage(who, text)
    if not (FV.db and who) then return end
    local p = FV.Split(text, "^")
    if p[1] == "X" then
        local e = FV.db.basar[p[2] or ""]
        if e and e.from == who then FV.db.basar[e.id] = nil end
    elseif p[1] == "B" then
        local id, art, ts, t = p[2], p[3], tonumber(p[4]), sauber(p[5])
        local anzahl = 0
        for k, e in pairs(FV.db.basar) do if e.from == who and k ~= id then anzahl = anzahl + 1 end end
        if anzahl >= 5 or #(id or "") > 60 then return end
        if not id or id:sub(1, #who + 1) ~= who .. "-" or t == "" or not ts then return end -- nur eigene Einträge des Absenders
        if not FV.Zahl(ts, FV.Now() - STUNDEN * 3600, FV.Now() + 300) then return end
        local neu = FV.db.basar[id] == nil
        FV.db.basar[id] = { id = id, from = who, art = art == "B" and "B" or "S", text = t, ts = ts }
        local item, nl = p[6], tonumber(p[8])
        if item and item:match("^item:%d[%-%d:]*$") and #item <= 120 and nl and nl >= 1 and nl <= #t then
            local e = FV.db.basar[id]; e.item, e.q, e.nl = item, math.max(0, math.min(7, tonumber(p[7]) or 1)), nl
        end
        if neu and FV.db.options.basarHinweis then
            FV.Print("Basar: " .. who .. (art == "B" and " bietet " or " sucht ") .. t .. ".")
        end
    end
    if FV.RefreshBasar then FV.RefreshBasar() end
    if FV.RefreshBlick then FV.RefreshBlick() end
end

-- Eigene Einträge regelmäßig erneut senden
local function wiederholen()
    if not FV.db then return end
    aufraeumen()
    for _, e in ipairs(FV.BasarEigene()) do senden(e) end
end
FV.On("PLAYER_LOGIN", function()
    if C_Timer and C_Timer.NewTicker then C_Timer.NewTicker(NEU_SENDEN, wiederholen) end
    if C_Timer then C_Timer.After(15, wiederholen) end
end)

-- Fenster ---------------------------------------------------------------------------------------
local win, ab, ding
local ROWS = 9
local function alter(ts)
    local m = math.max(0, math.floor((FV.Now() - ts) / 60))
    if m < 1 then return "JETZT" end
    if m < 60 then return m .. " MIN" end
    return math.floor(m / 60) .. " STD"
end
FV.Alter = alter

-- Gegenstand in das Feld legen (Klick in der Tasche oder hineingezogen)
function FV.BasarDing(d)
    ding = d
    if not win then return end
    local S = FV.Style
    win.bild:SetShown(d ~= nil); win.plus:SetShown(d == nil); win.weg2:SetShown(d ~= nil)
    if d then
        local b = FV.ItemBild(d.item)
        pcall(win.bild.SetTexture, win.bild, b or "Interface\\Icons\\INV_Misc_QuestionMark")
        win.dingName:SetText(d.name); win.dingName:SetTextColor(S.rgb(S.C.knochen))
        for _, l in ipairs(win.fach.linien) do l:SetColorTexture(S.rgb(FV.QualitaetsFarbe(d.q))) end
    else
        win.dingName:SetText(FV.Upper(win.k and "Gegenstand ablegen" or "Gegenstand hier ablegen oder in der Tasche mit Umschalt und Linksklick auswählen")); win.dingName:SetTextColor(S.rgb(S.C.grau))
        for _, l in ipairs(win.fach.linien) do l:SetColorTexture(S.rgb(S.C.linie)) end
    end
    S.Font(win.dingName, d and "title" or "text", d and 15 or 13)
end

-- Hängt gerade ein Gegenstand an der Maus? Dann ins Feld damit und die Maus leeren.
local function ablegen()
    if not _G.GetCursorInfo then return false end
    local ok, art, _, link = pcall(_G.GetCursorInfo)
    if not ok or art ~= "item" then return false end
    local d = FV.ItemAusLink(link)
    if not d then return false end
    FV.Call(_G.ClearCursor)
    FV.BasarDing(d)
    return true
end

-- Umschalt-Linksklick im Spiel: Ist der Basar offen und gerade kein Chat, landet der Gegenstand im Feld.
local function chatOffen()
    local f = (_G.ChatFrameUtil and _G.ChatFrameUtil.GetActiveWindow) or _G.ChatEdit_GetActiveWindow
    if not f then return false end
    local ok, w = pcall(f); return ok and w ~= nil
end
function FV.BasarLink(link)
    if not (win and win:IsShown()) or chatOffen() then return false end
    if _G.IsModifiedClick then local ok, an = pcall(_G.IsModifiedClick, "CHATLINK"); if ok and not an then return false end end
    local d = FV.ItemAusLink(link)
    if not d then return false end
    FV.BasarDing(d)
    -- Bei Stapeln öffnet das Spiel sonst die Frage „Wie viele?“
    if C_Timer and _G.StackSplitFrame then C_Timer.After(0, function() FV.Call(function() _G.StackSplitFrame:Hide() end) end) end
    return true
end
FV.On("PLAYER_LOGIN", function()
    if not _G.hooksecurefunc then return end
    if _G.HandleModifiedItemClick then pcall(_G.hooksecurefunc, "HandleModifiedItemClick", function(link) FV.Call(FV.BasarLink, link) end) end
    if _G.ChatFrameUtil and _G.ChatFrameUtil.InsertLink then pcall(_G.hooksecurefunc, _G.ChatFrameUtil, "InsertLink", function(link) FV.Call(FV.BasarLink, link) end)
    elseif _G.ChatEdit_InsertLink then pcall(_G.hooksecurefunc, "ChatEdit_InsertLink", function(link) FV.Call(FV.BasarLink, link) end) end
end)

-- Flüstern an den, der sucht oder bietet, mit fertigem Anfang
function FV.BasarFluestern(e)
    if not e or e.from == me() then return end
    local was = e.item and FV.ItemLink(e) or e.text
    FV.Anfluestern(e.from, e.art == "S" and ("Hallo, du suchst " .. was .. "? Ich kann dir etwas anbieten.") or ("Hallo, ich interessiere mich für " .. was .. " aus dem Basar."))
end

local function ziel(f) -- ganze Fläche nimmt Gegenstände an
    f:SetScript("OnReceiveDrag", ablegen)
end

local function anordnen(f, k)
    if not f.weg then return end
    local S = FV.Style
    f.k = k
    local w = k and 400 or 800
    f:SetSize(w, k and 396 or 628)
    f.title:SetText(k and "Basar" or "Basar der Gilde")
    f.sub:SetShown(not k); f.meineT:SetShown(not k)
    for i, r in ipairs(f.rows) do
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 16, (k and -56 or -92) - (i - 1) * (k and 28 or 40)); r:SetSize(w - 32, k and 28 or 40)
        r.tag:SetSize(k and 46 or 66, k and 18 or 24); S.Font(r.a, "bold", k and 11 or 13)
        r.bild:SetSize(k and 20 or 30, k and 20 or 30); r.bild:ClearAllPoints(); r.bild:SetPoint("LEFT", k and 54 or 78, 0)
        r.t:SetWidth(k and 200 or 270); S.Font(r.t, "title", k and 12 or 14)
        r.notiz:SetShown(not k); r.n:SetShown(not k)
        r.fl:SetSize(k and 24 or 108, k and 24 or 30); r.fl.label:SetShown(not k); r.fl.s:SetShown(k)
        r.z:ClearAllPoints(); r.z:SetPoint("RIGHT", k and -34 or -122, 0)
    end
    f.leiste:ClearAllPoints(); f.leiste:SetPoint("TOPRIGHT", -8, k and -56 or -92); f.leiste:SetHeight(k and 196 or 360)
    f.leer:ClearAllPoints(); f.leer:SetPoint("TOP", 0, k and -140 or -250)
    f.unten:ClearAllPoints(); f.unten:SetPoint("BOTTOMLEFT", 12, 12); f.unten:SetPoint("BOTTOMRIGHT", -12, 12); f.unten:SetHeight(k and 134 or 158)
    f.fach:SetSize(k and 38 or 56, k and 38 or 56); f.fach:ClearAllPoints(); f.fach:SetPoint("TOPLEFT", 12, k and -8 or -38)
    f.bild:SetSize(k and 34 or 52, k and 34 or 52)
    f.dingName:ClearAllPoints(); f.dingName:SetPoint("TOPLEFT", k and 60 or 80, k and -18 or -44); f.dingName:SetWidth(k and 270 or 620)
    f.eingabe:ClearAllPoints(); f.eingabe:SetPoint("TOPLEFT", k and 12 or 80, k and -52 or -64); f.eingabe:SetSize(k and 352 or 684, k and 30 or 34)
    f.suche:ClearAllPoints(); f.suche:SetPoint("BOTTOMLEFT", 12, 10); f.suche:SetSize(k and 110 or 160, k and 32 or 38)
    f.biete:ClearAllPoints(); f.biete:SetPoint("LEFT", f.suche, "RIGHT", 8, 0); f.biete:SetSize(k and 110 or 160, k and 32 or 38)
    f.weg:ClearAllPoints(); f.weg:SetPoint("BOTTOMRIGHT", -12, 10); f.weg:SetSize(k and 110 or 220, k and 32 or 38); f.weg.meldung = nil; f.weg:SetLabel(k and "Zurückziehen" or "Meine zurückziehen")
    for _, b in ipairs({ f.suche, f.biete, f.weg }) do S.Font(b.label, "title", k and 11 or 14) end
    FV.BasarDing(ding); FV.RefreshBasar()
end

local function bauen()
    local S = FV.Style
    win = S.Window("FussvolkBasar", 800, 628, "Basar der Gilde", { anordnen = anordnen })
    ziel(win)
    win.sub = S.Text(win, "text", 14, S.C.grau); win.sub:SetPoint("TOPLEFT", 18, -62)
    win.sub:SetText(FV.Upper("Einträge sind 24 Stunden sichtbar. Umschalt und Klick verlinkt sie im Chat."))
    win.rows = {}
    for i = 1, ROWS do
        local r = S.Zeile(win, 40)
        r.tag = r:CreateTexture(nil, "BORDER"); r.tag:SetPoint("LEFT", 2, 0)
        r.a = S.Text(r, "bold", 13, S.C.knochen); r.a:SetPoint("CENTER", r.tag, "CENTER", 0, 0); r.a:SetJustifyH("CENTER")
        r.bild = r:CreateTexture(nil, "ARTWORK")
        r.t = S.Text(r, "title", 14, S.C.gold); r.t:SetWordWrap(false)
        r.notiz = S.Text(r, "text", 13, S.C.grau); r.notiz:SetWordWrap(false)
        r.n = S.Text(r, "text", 13, S.C.knochen); r.n:SetPoint("RIGHT", -178, 0); r.n:SetWidth(100); r.n:SetJustifyH("RIGHT"); r.n:SetWordWrap(false)
        r.z = S.Text(r, "text", 13, S.C.grau); r.z:SetPoint("RIGHT", -6, 0); r.z:SetJustifyH("RIGHT")
        r.fl = S.Button(r, "Anflüstern", 108, 30, true); r.fl:SetPoint("RIGHT", -2, 0); S.Font(r.fl.label, "title", 13)
        r.fl.s = S.Symbol(r.fl, "sprechen", 14, S.C.gold); r.fl.s:SetPoint("CENTER")
        r.fl:SetScript("OnClick", function() FV.BasarFluestern(r.e) end)
        r:SetScript("OnClick", function(self, taste)
            local e = self.e
            if not e then return end
            if taste == "RightButton" then FV.MitgliedMenue(e.from); return end
            if e.item and _G.IsShiftKeyDown and _G.IsShiftKeyDown() then
                local f = (_G.ChatFrameUtil and _G.ChatFrameUtil.InsertLink) or _G.ChatEdit_InsertLink
                if chatOffen() then FV.Call(f, FV.ItemLink(e)) else FV.Print("Bitte zuerst die Chatzeile öffnen, dann Umschalt und Klick.") end
                return
            end
            FV.BasarFluestern(e)
        end)
        r.rein = function(self)
            local e = self.e
            if not (e and _G.GameTooltip) then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            local gezeigt = e.item and GameTooltip.SetHyperlink and pcall(GameTooltip.SetHyperlink, GameTooltip, e.item)
            if not gezeigt then GameTooltip:AddLine(FV.ItemName(e), S.rgb(e.item and FV.QualitaetsFarbe(e.q) or S.C.gold)) end
            if FV.ItemNotiz(e) ~= "" then GameTooltip:AddLine(FV.ItemNotiz(e), 1, 1, 1, true) end
            GameTooltip:AddLine((e.art == "S" and "Gesucht von " or "Angeboten von ") .. e.from .. ", " .. FV.Datum(e.ts), S.rgb(S.C.bronzeHell)); GameTooltip:Show()
        end
        ziel(r)
        win.rows[i] = r
    end
    win.leer = S.Text(win, "title", 15, S.C.grau); win.leer:SetText("Zurzeit gibt es keine Einträge. Unten lässt sich ein neuer Eintrag anlegen."); win.leer:SetWidth(320); win.leer:SetJustifyH("CENTER")
    local u = CreateFrame("Frame", nil, win); S.Frame(u, { border = 1, alpha = 0.7 }); win.unten = u
    win.meineT = S.Text(u, "title", 15, S.C.gold); win.meineT:SetPoint("TOPLEFT", 12, -12); win.meineT:SetText("Neuer Eintrag")
    win.fach = CreateFrame("Button", nil, u)
    local fb = win.fach:CreateTexture(nil, "BACKGROUND"); fb:SetAllPoints(); fb:SetColorTexture(0.02, 0.017, 0.014, 1)
    win.fach.linien = S.Rahmen(win.fach, S.C.linie, 1, 2, 0)
    win.plus = S.Symbol(win.fach, "heiler", 18, S.C.stein); win.plus:SetPoint("CENTER")
    win.bild = win.fach:CreateTexture(nil, "ARTWORK"); win.bild:SetPoint("CENTER"); if win.bild.SetTexCoord then win.bild:SetTexCoord(0.07, 0.93, 0.07, 0.93) end
    win.fach:SetScript("OnClick", function() if not ablegen() and ding then FV.BasarDing(nil) end end)
    win.fach:SetScript("OnEnter", function(self)
        if not _G.GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if not (ding and GameTooltip.SetHyperlink and pcall(GameTooltip.SetHyperlink, GameTooltip, ding.item)) then GameTooltip:AddLine("Gegenstand hier ablegen", 1, 1, 1) end
        GameTooltip:Show()
    end)
    win.fach:SetScript("OnLeave", function() if _G.GameTooltip then GameTooltip:Hide() end end)
    win.dingName = S.Text(u, "text", 13, S.C.grau); win.dingName:SetWordWrap(false)
    win.weg2 = S.SymbolKnopf(u, "zu", 18, "Gegenstand herausnehmen", S.C.grau); win.weg2:SetPoint("TOPRIGHT", -12, -14); win.weg2:SetScript("OnClick", function() FV.BasarDing(nil) end)
    win.eingabe = S.Input(u, 604, 34, "Gegenstand, Menge oder Preis"); win.eingabe:SetMaxLetters(60)
    for _, f in ipairs({ win.fach, u, win.eingabe }) do ziel(f) end
    local function neu(art)
        if FV.BasarNeu(art, win.eingabe:GetText(), ding) then win.eingabe:SetText(""); win.eingabe:ClearFocus(); FV.BasarDing(nil); ab(true); FV.RefreshBasar(); win.rows[1]:Leuchten() end
    end
    win.suche = S.Button(u, "Ich suche", 160, 38, true); win.suche:SetScript("OnClick", function() neu("S") end)
    win.biete = S.Button(u, "Ich biete", 160, 38, true); win.biete:SetScript("OnClick", function() neu("B") end)
    win.eingabe:SetScript("OnEnterPressed", function() neu(ding and "B" or "S") end)
    win.weg = S.Button(u, "Meine zurückziehen", 220, 38, false); win.weg:Nachfragen("Bestätigen?", function() FV.BasarWeg() end)
    ab = S.Blaettern(win, function() return win.k and 7 or ROWS end, function() return #FV.BasarListe() end, function() FV.RefreshBasar() end)
    S.Anordnen(win)
end

function FV.ShowBasar()
    if not FV.Style then return end
    if not win then bauen() end
    FV.RefreshBasar()
    win:Show()
end

function FV.RefreshBasar()
    if not (win and win.weg and ab) then return end
    local S, k = FV.Style, win.k
    local liste, start, zeilen = FV.BasarListe(), ab(), k and 7 or ROWS
    win.leer:SetShown(#liste == 0)
    for i = 1, ROWS do
        local e, r = i <= zeilen and liste[i + start] or nil, win.rows[i]
        r.e = e
        if e then
            local s = e.art == "S"
            r.fl:SetShown(e.from ~= me())
            r.tag:SetColorTexture(S.rgb(s and S.C.bronze or S.C.rot)); r.a:SetText(s and "SUCHE" or "BIETE")
            local b = e.item and FV.ItemBild(e.item)
            r.bild:SetShown(e.item ~= nil); if e.item then pcall(r.bild.SetTexture, r.bild, b or "Interface\\Icons\\INV_Misc_QuestionMark") end
            r.t:ClearAllPoints(); r.t:SetPoint("LEFT", (k and 54 or 78) + (e.item and (k and 26 or 40) or 0), 0)
            r.t:SetText(FV.ItemName(e)); r.t:SetTextColor(S.rgb(S.C.knochen))
            r.notiz:SetText(FV.Upper(FV.ItemNotiz(e))); r.notiz:ClearAllPoints(); r.notiz:SetPoint("LEFT", 390, 0); r.notiz:SetWidth(108)
            if not e.item then r.t:SetWidth(k and 200 or 410) else r.t:SetWidth(k and 170 or 262) end
            r.n:SetText(e.from); r.z:SetText(alter(e.ts))
        end
        r:SetShown(e ~= nil)
    end
end
