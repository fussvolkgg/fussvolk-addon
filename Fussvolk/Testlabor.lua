-- Fussvolk Hardcore | Testlabor.lua
-- Alles ausprobieren, ohne in der Eventgilde zu sein: Eine Probegilde aus erfundenen Mitgliedern läuft um dich herum,
-- erscheint auf Karte und Minikarte, in Gefährten und Basar, und die Nähe-Stimme rechnet ihre Lautstärken vor.
-- Dazu Knöpfe für jede Einblendung. Nichts davon wird gespeichert oder an die Gilde geschickt.

local _, FV = ...
FV = _G.FussvolkAddon

local PROBE = {  -- Name, Klasse, Stufe, Streamname, Lust auf gemeinsamen Stream, Abstand (m), Tempo, Rollen
    { "Moosbart",    "WARRIOR", 22, "moosbart_tv",   true,    6,  0.20, "TD" },
    { "Tintenfass",  "MAGE",    24, "tintenfass",    false,  14, -0.12, "D" },
    { "Kieselstein", "HUNTER",  21, "kiesel_live",   true,   24,  0.08, "D" },
    { "Feldmaus",    "PRIEST",  23, "feldmaus",      false,  35, -0.06, "H" },
    { "Nebelherz",   "ROGUE",   25, "nebelherz",     false,  48,  0.05, "D" },
    { "Astblick",    "DRUID",   30, "astblick",      true,   70, -0.04, "TH" },
    { "Rabenfeder",  "WARLOCK", 18, "rabenfeder",    false, 140,  0.03, "D" },
    { "Zunder",      "PALADIN", 26, "zunder_tv",     false, 400, -0.02, "H" },
}

FV.sim = nil
function FV.ProbeAktiv() return FV.sim ~= nil end

-- Wo ist "hier"? Eigene Position, sonst ein erfundener Ort (z. B. außerhalb der Spielwelt im Test)
local function mitte()
    return FV.EigenePosition() or { wx = 0, wy = 0, inst = 0, map = 1429, mx = 0.5, my = 0.5 }
end

local function kartenGroesse(map)
    if _G.C_Map and _G.C_Map.GetMapWorldSize then
        local ok, w, h = pcall(_G.C_Map.GetMapWorldSize, map)
        if ok and tonumber(w) and tonumber(w) > 0 then return w, h end
    end
    return 3500, 2330
end

function FV.ProbeBewegen()
    if not FV.sim then return end
    local m = mitte()
    local kw, kh = kartenGroesse(m.map)
    FV.sim.zeit = FV.sim.zeit + 1
    for _, e in ipairs(PROBE) do
        local name, abstand, tempo = e[1], e[6], e[7]
        local winkel = (FV.sim.winkel[name] or 0) + tempo
        FV.sim.winkel[name] = winkel
        local nord, ost = math.cos(winkel) * abstand, math.sin(winkel) * abstand
        FV.sim.positions[name] = {
            wx = m.wx + nord, wy = m.wy - ost, inst = m.inst, map = m.map,
            mx = (m.mx or 0.5) + ost / kw, my = (m.my or 0.5) - nord / kh,
            stream = e[5], level = e[3], rollen = e[8], ts = FV.Now(), probe = true,
        }
    end
end

function FV.ProbeStarten()
    FV.sim = { mitglieder = {}, positions = {}, winkel = {}, zeit = 0 }
    for i, e in ipairs(PROBE) do
        FV.sim.mitglieder[e[1]] = { klasse = e[2], level = e[3], handle = e[4], stream = e[5], rollen = e[8] }
        FV.sim.winkel[e[1]] = i * 0.8
    end
    FV.ProbeBewegen()
    -- zwei Basar-Einträge der Probegilde (nur in dieser Sitzung)
    FV.sim.basar = {
        { id = "Moosbart-probe-1", from = "Moosbart", art = "S", text = "Leinenstoff, für Verbände", ts = FV.Now() - 240, item = "item:2589", q = 1, nl = 11 },
        { id = "Tintenfass-probe-1", from = "Tintenfass", art = "B", text = "Kupfererz, 20 Stück", ts = FV.Now() - 720, item = "item:2770", q = 1, nl = 9 },
        { id = "Zunder-probe-1", from = "Zunder", art = "B", text = "Verzaubere Umhänge", ts = FV.Now() - 5400 },
    }
    -- drei Gruppen auf der Suche
    FV.sim.gruppen = {
        { from = "Moosbart", key = "TDM", komp = FV.KompLesen("T1D3D7"), ts = FV.Now(), seit = FV.Now() - 300 },
        { from = "Feldmaus", key = "BSF", komp = FV.KompLesen("H5"), ts = FV.Now(), seit = FV.Now() - 120 },
        { from = "Astblick", key = "GNO", komp = FV.KompLesen("T9H2D4D8"), ts = FV.Now(), seit = FV.Now() - 900 },
    }
    -- erfundene Tode zum Ausprobieren der Filter, ein Streamer mit mehreren Charakteren
    FV.sim.tode = {}
    for i, e in ipairs({ { "Rauchzeichen", "SHAMAN", 9, "Mulgore", "Harpyie", "funkelfritz" }, { "Nachtkrähe", "PRIEST", 11, "Mulgore", "Wolf", "kaffeekurt" }, { "Zaunkönig", "ROGUE", 41, "Schlingendorntal", "Tiger", "nachteule" },
        { "Tintenklecks", "MAGE", 14, "Durotar", "Skorpid", "funkelfritz" }, { "Blechdose", "WARRIOR", 17, "Silberwald", "Worgen", "kaffeekurt" }, { "Kieselstein", "HUNTER", 23, "Brachland", "Kolkar-Zentaur", "funkelfritz" } }) do
        FV.sim.tode[i] = { id = "probe-tod-" .. i, name = e[1], class = e[2], level = e[3], zone = e[4], killer = e[5], handle = e[6], ts = FV.Now() - (7 - i) * 86400, played = 40000 + i * 21000, test = true }
    end
    FV.Print("Probegilde gestartet: " .. #PROBE .. " fiktive Mitglieder. Es werden keine Daten gespeichert oder übertragen.")
    FV.ProbeAktualisieren()
end

function FV.ProbeBeenden()
    FV.sim = nil
    FV.Print("Probegilde beendet.")
    FV.ProbeAktualisieren()
end

function FV.ProbeUmschalten() if FV.sim then FV.ProbeBeenden() else FV.ProbeStarten() end end

function FV.ProbeMitglied(name) return FV.sim and FV.sim.mitglieder[name] or nil end

-- Alle offenen Fenster neu zeichnen
function FV.ProbeAktualisieren()
    for _, fn in ipairs({ "RefreshLog", "RefreshCompanions", "RefreshBasar", "RefreshStimme", "RefreshTestlabor", "RefreshHaupt", "RefreshGruppen", "RefreshBlick", "KarteWeltAktualisieren", "KarteMiniAktualisieren" }) do
        if FV[fn] then FV.Call(FV[fn]) end
    end
end

table.insert(FV.takt, function() if FV.sim then FV.ProbeBewegen() end end)

-- Fenster -----------------------------------------------------------------------------------------------------
local win
local AKTIONEN = {
    { "Todesmeldung", function() FV.ShowDeathAlert({ name = "Kieselstein", class = "HUNTER", level = 21, zone = "Brachland", killer = "Kolkar-Zentaur", ts = FV.Now(), test = true }) end },
    { "Dein eigener Tod", function() FV.ShowOwnDeath({ name = "Testfigur", class = "HUNTER", level = 17, zone = "Westfall", killer = "Defias-Schläger", ts = FV.Now(), played = 99000, grabspruch = "Danke an die Gilde." }, true) end },
    { "Stufe 20", function() FV.ShowLevelToast("Moosbart", 20) end },
    { "Freischaltcode", function() FV.ShowCode() end },
    { "Einladung steht aus", function() FV.ShowWarten() end },
    { "Erlaubte Addons", function() FV.ShowAddons() end },
    { "Regelsperre", function() if FV.ZeigeSperre then FV.ZeigeSperre("mail", "Post ist nur unter Mitgliedern erlaubt.") end end },
    { "PvP-Warnung", function() if FV.ZeigeSperre then FV.ZeigeSperre("pvp", "Wache von Orgrimmar ist für PvP markiert.") end end },
    { "Regeln", function() FV.ShowRules(false) end },
    { "Weltkarte", function() if win then win:Hide() end; if _G.ToggleWorldMap then FV.Call(_G.ToggleWorldMap) end end },
    { "Gruppenanfrage", function()
        if not FV.EigeneGruppe() then FV.Print("Bitte zuerst eine Gruppe eintragen, dann erscheint eine Beispielanfrage."); FV.ShowGruppen(); return end
        if not FV.sim then FV.ProbeStarten() end
        FV.AnfrageErhalten("Feldmaus", "H", true)
    end },
    { "Selbsttest", function()
        local gut, alle = FV.SelbsttestZeigen()
        if win then win.ergebnis:SetText(FV.Upper(string.format("Selbsttest: %d von %d bestanden. Details im Chat.", gut, alle))) end
    end },
}

FV.TestlaborAktionen = AKTIONEN

function FV.ShowTestlabor()
    local S = FV.Style
    if not S then return end
    if not win then
        win = S.Window("FussvolkTestlabor", 640, 490, "Testlabor")
        local sub = S.Text(win, "text", 14, S.C.grau); sub:SetPoint("TOPLEFT", 18, -64); sub:SetWidth(600)
        sub:SetText(FV.Upper("Alle Funktionen lassen sich hier ohne Eventgilde testen. Es werden keine Daten gespeichert oder übertragen."))
        local h1 = S.Text(win, "title", 17, S.C.gold); h1:SetPoint("TOPLEFT", 18, -110); h1:SetText("Probegilde")
        win.probe = S.Button(win, "Probegilde starten", 240, 40, true); win.probe:SetPoint("TOPLEFT", 18, -138)
        win.probe:SetScript("OnClick", FV.ProbeUmschalten)
        win.probeText = S.Text(win, "text", 14, S.C.knochen); win.probeText:SetPoint("LEFT", win.probe, "RIGHT", 14, 0); win.probeText:SetWidth(340)
        local h2 = S.Text(win, "title", 17, S.C.gold); h2:SetPoint("TOPLEFT", 18, -196); h2:SetText("Einblendungen und Fenster")
        for i, a in ipairs(AKTIONEN) do
            local b = S.Button(win, a[1], 196, 36, false)
            b:SetPoint("TOPLEFT", 18 + ((i - 1) % 3) * 204, -224 - math.floor((i - 1) / 3) * 44)
            b:SetScript("OnClick", function() FV.Call(a[2]) end)
        end
        win.ergebnis = S.Text(win, "text", 14, S.C.bronzeHell); win.ergebnis:SetPoint("BOTTOMLEFT", 18, 52); win.ergebnis:SetWidth(600)
        local tipp = S.Text(win, "text", 13, S.C.grau); tipp:SetPoint("BOTTOMLEFT", 18, 18); tipp:SetWidth(600)
        tipp:SetText(FV.Upper("Bei aktiver Probegilde zeigen alle Fenster und die Karte Beispieldaten."))
        S.Anordnen(win)
    end
    FV.RefreshTestlabor()
    win:Show()
end

function FV.RefreshTestlabor()
    if not win then return end
    win.probe:SetLabel(FV.sim and "Probegilde beenden" or "Probegilde starten")
    win.probeText:SetText(FV.Upper(FV.sim and (#PROBE .. " fiktive Mitglieder sind aktiv.") or "Nicht aktiv. Startet acht fiktive Mitglieder."))
end
