-- Fussvolk Hardcore | Glut.lua
-- Verlauf des Charakters für die Website: Stufen und der erste Sieg über den Endboss jedes Dungeons.
-- Der Launcher liest ihn aus FussvolkDB.glutLogs. Den Stand der Glut rechnet nur der Server, das Addon zeigt
-- ihn als Prozentwert an (Zustand.lua, Blick.lua).

local _, FV = ...
FV = _G.FussvolkAddon

-- Endbosse: Nummer aus den Spieldaten von Forever 1.60.1 (Tabelle DungeonEncounter) -> Kürzel in FV.INSTANZEN.
-- Mehrere Nummern für denselben Boss, wo die Spieldaten mehrere Fassungen führen.
FV.ENDBOSS = {
    [2735] = "RFA", [3496] = "HDT", [3354] = "RVL", [592] = "HDW", [2747] = "TDM", [2755] = "BSF",
    [2767] = "BFT", [2891] = "BFT", [2910] = "BFT", [2760] = "VER", [3482] = "AGS", [3303] = "DAL",
    [2772] = "GNO", [2940] = "GNO", [2778] = "KRA", [2779] = "KFH", [447] = "KBI", [3479] = "VST",
    [448] = "KWK", [2785] = "HUE", [450] = "KKA", [3451] = "KRO", [554] = "ULD", [600] = "ZUL",
    [429] = "MAR", [3409] = "ALC", [493] = "ATA", [2959] = "ATA", [3584] = "ATA", [2790] = "BRT",
    [346] = "DBO", [3336] = "SSF", [275] = "BSU", [361] = "DBW", [368] = "DBN", [2801] = "SCH",
    [478] = "STH", [484] = "STD", [3502] = "TDF", [3069] = "BSO",
}

local function merken(art, wert)
    if not FV.db or not FV.GildeOk() then return end
    local ich = FV.ShortName(_G.UnitName and _G.UnitName("player")) or "?"
    local log = FV.db.glutLogs[ich] or {}
    FV.db.glutLogs[ich] = log
    log[#log + 1] = { kind = art, ts = FV.Now(), value = wert }
    while #log > 400 do table.remove(log, 1) end
end

FV.On("PLAYER_LEVEL_UP", function(_, stufe)
    stufe = tonumber(FV.Safe(stufe))
    if stufe then merken("level", stufe) end
end)

FV.On("ENCOUNTER_END", function(_, nummer, _, _, _, erfolg)
    erfolg = FV.Safe(erfolg)
    if erfolg ~= 1 and erfolg ~= true then return end
    local inst = FV.INSTANZ[FV.ENDBOSS[tonumber(FV.Safe(nummer)) or 0] or ""]
    local c = FV.char
    if not inst or not c or c.dead or c.dungeons[inst.name] or not FV.GildeOk() then return end
    c.dungeons[inst.name] = FV.Now()
    merken("dungeon", inst.name)
    FV.Print("Erster Sieg: " .. inst.name .. ". Er erscheint in deinem Profil.")
end)
