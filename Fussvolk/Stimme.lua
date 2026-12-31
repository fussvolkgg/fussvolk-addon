-- Fussvolk Hardcore | Stimme.lua
-- Nähe-Stimme: Wer im Spiel nah bei dir steht, ist im Gilden-Sprachkanal laut, wer weit weg ist, verstummt.
-- Nutzt den eingebauten Sprachchat des Spiels (kein eigener Server, kein Discord). Das Addon regelt nur auf
-- deinem Rechner die Lautstärke der anderen. Hören kann man nur, wer selbst im Gilden-Sprachkanal ist.
-- Gesprochenes kann ein Addon weder hören noch aufzeichnen.

local _, FV = ...
FV = _G.FussvolkAddon

-- Lautstärke 0..1 nach Entfernung: bis "voll" ganz laut, danach weich leiser, ab "stumm" still
function FV.Lautstaerke(meter, voll, stumm)
    if not meter then return 0 end
    voll, stumm = voll or 15, stumm or 50
    if meter <= voll then return 1 end
    if meter >= stumm then return 0 end
    local t = (meter - voll) / (stumm - voll)
    return (1 - t) * (1 - t) * (1 + 2 * t) * 1 -- weicher Übergang (smoothstep, umgekehrt)
end

local V = function() return _G.C_VoiceChat end

-- Was das Spiel bietet (für Selbsttest und Fenster)
function FV.StimmeVerfuegbar()
    local vc = V()
    return vc and vc.SetMemberVolume and vc.GetActiveChannelID and vc.GetChannel and true or false
end

function FV.StimmeAngemeldet()
    local vc = V()
    if not (vc and vc.IsLoggedIn) then return false end
    local ok, res = pcall(vc.IsLoggedIn)
    return ok and res and true or false
end

function FV.StimmeKanal()
    local vc = V()
    if not (vc and vc.GetActiveChannelID) then return nil end
    local ok, id = pcall(vc.GetActiveChannelID)
    if not ok or not id then return nil end
    local ok2, ch = pcall(vc.GetChannel, id)
    return ok2 and ch or nil, id
end

-- Geregelt wird nur der Gildenkanal. In einem Gruppenkanal sollen sich alle normal hören.
function FV.StimmeImGildenkanal(ch)
    local club = _G.C_Club
    if not (ch and club and club.GetGuildClubId) then return false end
    local ok, id = pcall(club.GetGuildClubId)
    return ok and id ~= nil and FV.Safe(ch.clubId) == id
end

-- Gilden-Sprachkanal beitreten: Gilde ist im Spiel eine "Community", ihr Sprachkanal ein Stream darin
function FV.StimmeBeitreten()
    local vc, club = V(), _G.C_Club
    if not (vc and club and club.GetGuildClubId and club.GetStreams) then return false, "Ein Gilden-Sprachkanal ist für Addons nicht verfügbar." end
    if not FV.StimmeAngemeldet() then return false, "Der Sprachchat ist deaktiviert. Aktivieren unter Optionen, Audio, Sprachchat." end
    local ok, clubId = pcall(club.GetGuildClubId)
    if not ok or not clubId then return false, "Keine Gilde gefunden." end
    local ok2, streams = pcall(club.GetStreams, clubId)
    local guildTyp = _G.Enum and _G.Enum.ClubStreamType and _G.Enum.ClubStreamType.Guild or 1
    local stream
    for _, s in ipairs(ok2 and streams or {}) do if s.streamType == guildTyp then stream = s.streamId; break end end
    if not stream then return false, "Für den Gildenkanal ist kein Sprachkanal eingerichtet." end
    local fn = vc.RequestJoinAndActivateCommunityStreamChannel
    if not fn then return false, "Der Beitritt ist nur über das Spiel möglich: Gildenfenster, Kopfhörer-Symbol." end
    local ok3 = pcall(fn, clubId, stream)
    return ok3, ok3 and nil or "Der Beitritt ist fehlgeschlagen. Bitte im Gildenfenster auf das Kopfhörer-Symbol klicken."
end

function FV.StimmeVerlassen()
    local vc = V()
    local _, id = FV.StimmeKanal()
    if vc and vc.LeaveChannel and id then return pcall(vc.LeaveChannel, id) end
    return false
end

-- Zielwerte (getestet): Name -> Lautstärke 0..1 für alle bekannten Mitglieder
local function imDungeon() return _G.IsInInstance and select(1, _G.IsInInstance()) and true or false end
function FV.StimmeZiele(namen)
    local o = FV.db.options
    local drinnen = imDungeon()
    local ziele = {}
    for _, name in ipairs(namen) do
        if drinnen then
            -- In Dungeons gibt es keine Positionen: entweder nur die Gruppe oder alle
            local inGruppe = _G.UnitInParty and _G.UnitInParty(name) or (_G.UnitInRaid and _G.UnitInRaid(name))
            ziele[name] = (inGruppe or not o.stimmeGruppe) and 1 or 0
        else
            ziele[name] = FV.Lautstaerke(FV.EntfernungZu(name), o.stimmeVoll, o.stimmeStumm)
        end
    end
    return ziele
end

-- Die Lautstärke eines Mitglieds läuft im Spiel von 0 bis 100 (Regler in Blizzard_UnitPopup, geprüft am 30.12.2026)
local function setzeLautstaerke(guid, wert)
    local vc = V()
    if not (vc and vc.SetMemberVolume and guid and _G.PlayerLocation) then return false end
    local ok, ort = pcall(_G.PlayerLocation.CreateFromGUID, _G.PlayerLocation, guid)
    if not ok or not ort then return false end
    return (pcall(vc.SetMemberVolume, ort, math.floor(wert * 100 + 0.5)))
end

-- Name zu einer Kennung: vom Spiel, sonst aus der Positionsmeldung (weit entfernte kennt das Spiel nicht)
local function nameZu(guid)
    if _G.GetPlayerInfoByGUID then
        local ok, _, _, _, _, _, n = pcall(_G.GetPlayerInfoByGUID, guid)
        n = ok and FV.Safe(n) or nil
        if n and n ~= "" then return FV.ShortName(n) end
    end
    for name, p in pairs(FV.positions) do if p.guid == guid then return name end end
end

-- Alle anderen im Kanal. Der Name kann fehlen.
function FV.StimmeMitglieder()
    local ch, id = FV.StimmeKanal()
    local out = {}
    local liste = ch and FV.Safe(ch.members)
    if type(liste) ~= "table" then return out end
    local vc = V()
    for _, m in ipairs(liste) do
        local okg, guid = false, nil
        if vc.GetMemberGUID then okg, guid = pcall(vc.GetMemberGUID, m.memberID, id) end
        guid = okg and FV.Safe(guid) or nil
        local oki, ich = false, false
        if vc.IsMemberLocalPlayer then oki, ich = pcall(vc.IsMemberLocalPlayer, m.memberID, id) end
        if guid and not (oki and ich) and guid ~= (_G.UnitGUID and FV.Safe(_G.UnitGUID("player"))) then
            out[#out + 1] = { name = nameZu(guid), guid = guid, spricht = FV.Safe(m.isSpeaking) }
        end
    end
    return out
end

FV.stimmeStand = {}   -- Kennung -> zuletzt gesetzte Lautstärke, nur wer gerade im Kanal ist
local geregelt = {}   -- Kennung -> true: wen wir leiser gestellt haben, auch wenn er inzwischen weg ist
local kanal
function FV.StimmeZurueck()
    for guid in pairs(geregelt) do setzeLautstaerke(guid, 1) end
    FV.stimmeStand, geregelt, kanal = {}, {}, nil
end
function FV.StimmeSchritt()
    if not FV.db then return end
    local ch, id
    if FV.db.options.stimme then ch, id = FV.StimmeKanal() end
    -- Ausgeschaltet, Kanal verlassen oder gewechselt: alle wieder voll laut
    if kanal and kanal ~= id then FV.StimmeZurueck() end
    if not (ch and FV.StimmeImGildenkanal(ch)) then return end
    kanal = id
    local mitglieder, namen = FV.StimmeMitglieder(), {}
    for _, m in ipairs(mitglieder) do if m.name then namen[#namen + 1] = m.name end end
    local ziele, alle = FV.StimmeZiele(namen), imDungeon() and not FV.db.options.stimmeGruppe
    local stand = {}
    for _, m in ipairs(mitglieder) do
        local w = m.name and ziele[m.name] or (alle and 1 or 0)
        local alt = FV.stimmeStand[m.guid]
        -- Ganz leise und ganz laut immer genau setzen, dazwischen reichen grobe Schritte
        if alt == nil or (alt ~= w and (w == 0 or w == 1 or math.abs(alt - w) > 0.03)) then
            setzeLautstaerke(m.guid, w)
            alt = w
        end
        stand[m.guid], geregelt[m.guid] = alt, true
    end
    FV.stimmeStand = stand
end
-- Das Spiel könnte die Lautstärke behalten. Ohne Addon soll niemand stumm bleiben.
FV.On("PLAYER_LOGOUT", function() FV.StimmeZurueck() end)
table.insert(FV.takt, function()
    FV.StimmeSchritt()
    if FV.RefreshStimme then FV.RefreshStimme() end -- Liste im Fenster, auch bei Stimme aus
end)
