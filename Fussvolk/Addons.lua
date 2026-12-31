-- Fussvolk Hardcore | Addons.lua
-- Vergleicht die geladenen Addons mit der Liste der erlaubten (kommt über den Launcher) und weist auf Abweichungen hin.
-- Das Team sieht sie mit /fv versionen. Geschlossen oder abgeschaltet wird nichts.

local _, FV = ...
FV = _G.FussvolkAddon

local function schlicht(t)
    t = tostring(t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
    return (t:lower():gsub("[^%w]", ""))
end

-- Ordner, die anders heißen als das Addon auf der Liste
local KUERZEL = { atlasloot = "atlaslootclassicforever", dbm = "deadlybossmods", rxp = "restedxp", apr = "azerothpilotreloaded" }

function FV.ErlaubteAddons()
    local l = {}
    for _, n in ipairs(FV.Split(FV.Launcher("addons", "string") or "", ",")) do
        n = n:gsub("^%s+", ""):gsub("%s+$", "")
        if n ~= "" then l[#l + 1] = n end
    end
    return l
end

-- Gleicher Anfang genügt: „BigWigs_Core“ gehört zu BigWigs, „AtlasLootClassic“ zu „AtlasLoot Classic Forever“.
local function passt(ordner, titel, liste)
    for _, w in ipairs({ schlicht(ordner), schlicht(titel) }) do
        for kurz, lang in pairs(KUERZEL) do if w:sub(1, #kurz) == kurz then w = lang end end
        for _, n in ipairs(liste) do
            if w == n or (#n >= 5 and w:sub(1, #n) == n) or (#w >= 7 and n:sub(1, #w) == w) then return true end
        end
    end
    return false
end

-- Namen der geladenen Addons, die nicht auf der Liste stehen. nil, wenn die Liste fehlt.
function FV.FremdeAddons()
    local A, liste = _G.C_AddOns, {}
    for _, n in ipairs(FV.ErlaubteAddons()) do liste[#liste + 1] = schlicht(n) end
    if #liste == 0 or not (A and A.GetNumAddOns and A.GetAddOnInfo and A.IsAddOnLoaded) then return nil end
    local offen, gebraucht = {}, {}
    for i = 1, tonumber(A.GetNumAddOns()) or 0 do
        local ok, name, titel, _, _, _, art = pcall(A.GetAddOnInfo, i)
        local ok2, laedt, geladen = pcall(A.IsAddOnLoaded, i)
        name = ok and FV.Safe(name) or nil
        if name and ok2 and (geladen or laedt) and name ~= "Fussvolk" and art ~= "SECURE" and not name:find("^Blizzard_") then
            if passt(name, FV.Safe(titel), liste) then
                -- Bausteine, die ein erlaubtes Addon braucht, sind mit erlaubt
                for _, d in ipairs({ select(2, pcall(A.GetAddOnDependencies or function() end, i)) }) do gebraucht[tostring(d)] = true end
            else offen[#offen + 1] = name end
        end
    end
    local out = {}
    for _, n in ipairs(offen) do if not gebraucht[n] then out[#out + 1] = n end end
    table.sort(out)
    return out
end

-- Für das Hallo an die Gilde, kurz gehalten
function FV.FremdeAddonsKurz()
    local l = FV.FremdeAddons() or {}
    return (FV.CutUtf8(table.concat(l, ","):gsub("[%^|\r\n]", " "), 90))
end

local win
function FV.ShowAddons()
    local S = FV.Style
    if not S then return end
    if not win then
        win = S.Window("FussvolkAddons", 620, 430, "Erlaubte Addons")
        win.t = S.Text(win, "title", 17, S.C.gold); win.t:SetPoint("TOPLEFT", 24, -70)
        win.d = S.Text(win, "bold", 15, S.C.knochen); win.d:SetPoint("TOPLEFT", 24, -100); win.d:SetWidth(572)
        win.h = S.Text(win, "text", 14, S.C.knochen); win.h:SetPoint("TOPLEFT", win.d, "BOTTOMLEFT", 0, -10); win.h:SetWidth(572)
        win.l = S.Text(win, "title", 17, S.C.gold); win.l:SetPoint("TOPLEFT", win.h, "BOTTOMLEFT", 0, -22); win.l:SetText("Die Liste")
        win.a = S.Text(win, "text", 14, S.C.grau); win.a:SetPoint("TOPLEFT", win.l, "BOTTOMLEFT", 0, -8); win.a:SetWidth(572)
        S.Anordnen(win)
    end
    local fremd, liste = FV.FremdeAddons(), FV.ErlaubteAddons()
    if not fremd then
        win.t:SetText("Die Liste fehlt"); win.d:SetText("Die Liste der erlaubten Addons kommt über den Launcher.")
        win.h:SetText("Du findest sie auch auf der Website beim Regelwerk.")
    elseif #fremd == 0 then
        win.t:SetText("Alles in Ordnung"); win.d:SetText("Alle geladenen Addons stehen auf der Liste."); win.h:SetText("Fehlt dir ein Addon, frage im Discord danach.")
    else
        win.t:SetText("Nicht auf der Liste"); win.d:SetText(FV.CutUtf8(table.concat(fremd, ", "), 300))
        win.h:SetText("Bitte schalte diese Addons in der Addon-Liste des Spiels ab. Fehlt dir ein Addon auf der Liste, frage im Discord danach.")
    end
    win.l:SetShown(#liste > 0); win.a:SetText(table.concat(liste, ", "))
    win:Show()
end

-- Hinweis nach dem Einloggen und nach der Aufnahme in die Gilde, nie im Kampf: im Chat jedes Mal, das Fenster nur, wenn sich etwas geändert hat
function FV.AddonHinweis()
    if not (FV.db and FV.RulesActive()) then return end
    if FV.InKampf() then if C_Timer then C_Timer.After(10, FV.AddonHinweis) end; return end
    local l = FV.FremdeAddons()
    if not l then return end
    local kennung = table.concat(l, ",")
    if #l > 0 then
        FV.Print("Nicht auf der Liste der erlaubten Addons: " .. table.concat(l, ", ") .. ". Mehr dazu mit /fv addons")
        if FV.db.addonHinweis ~= kennung then FV.ShowAddons() end
    end
    FV.db.addonHinweis = kennung
end
FV.On("PLAYER_LOGIN", function() if C_Timer then C_Timer.After(20, FV.AddonHinweis) end end)
