-- Fussvolk Hardcore | Selbsttest.lua
-- /fv selbsttest: prüft im echten Spiel, ob alle Schnittstellen da sind, die das Addon braucht.
-- Ergebnis im Chat, zum Kopieren für die Projektleitung.

local _, FV = ...
FV = _G.FussvolkAddon

local function da(pfad)
    local t = _G
    for teil in pfad:gmatch("[^%.]+") do
        if type(t) ~= "table" then return false end
        t = t[teil]
    end
    return t ~= nil
end

function FV.Selbsttest()
    local r = {}
    local function pruefe(name, ok, info) r[#r + 1] = { name = name, ok = ok and true or false, info = info } end

    local build, interface = "?", nil
    if _G.GetBuildInfo then
        local ok, v, b, d, i = pcall(_G.GetBuildInfo)
        if ok then build, interface = tostring(v) .. " (" .. tostring(b) .. ")", tonumber(i) end
    end
    pruefe("Interface " .. tostring(interface or "?"), interface == 16001 or interface == 16002, "Spielversion " .. build)
    pruefe("Addon-Nachrichten (C_ChatInfo)", da("C_ChatInfo.SendAddonMessage") and da("C_ChatInfo.RegisterAddonMessagePrefix"))
    pruefe("Gilde lesbar", da("GetGuildInfo") and da("GetGuildRosterInfo"), FV.InEventGuild() and "Eventgilde erkannt" or "nicht in der Eventgilde")
    pruefe("Hardcore erkannt (C_GameRules)", FV.IsHardcoreRealm() ~= nil, "Hardcore: " .. tostring(FV.IsHardcoreRealm()) .. ", Selber-Finden: " .. tostring(FV.IsSelfFound()))
    pruefe("Karte und Lage (C_Map)", da("C_Map.GetBestMapForUnit") and da("C_Map.GetPlayerMapPosition"))
    pruefe("Handel abbrechen (CancelTrade)", da("CancelTrade"))
    pruefe("Einladungen ablehnen", da("DeclineGroup") or da("C_PartyInfo.DeclineInvite"))
    pruefe("Auktionshaus schließen", da("CloseAuctionHouse") or da("C_AuctionHouse.CloseAuctionHouse"))
    pruefe("Beschwörungen ablehnen (C_SummonInfo)", da("C_SummonInfo.CancelSummon"))
    pruefe("Totstellen erkennbar", da("UnitIsFeignDeath"))
    pruefe("Zeitgeber (C_Timer)", da("C_Timer.After"))
    pruefe("Kampf erkennbar (Kampfruhe)", da("UnitAffectingCombat"))
    do
        local online
        if _G.GetNumGuildMembers and (_G.GetNumGuildMembers() or 0) > 0 then
            local ok, _, _, _, _, _, _, _, _, on = pcall(_G.GetGuildRosterInfo, 1)
            online = ok and on ~= nil
        end
        pruefe("Gildenliste mit Online-Status (Versionen für das Team)", online ~= false, online == nil and "keine Gilde, nicht prüfbar" or nil)
    end
    do
        local p = FV.EigenePosition and FV.EigenePosition()
        pruefe("Eigene Position (Gildenkarte, Sprachchat)", p ~= nil, p and ("Welt " .. math.floor(p.wx) .. "/" .. math.floor(p.wy) .. ", Karte " .. tostring(p.map)) or "in Dungeons normal")
    end
    pruefe("Weltkarte für Gildenpunkte", da("WorldMapFrame.GetCanvas") and da("WorldMapFrame.GetMapID"))
    pruefe("Karten umrechnen (C_Map.GetMapRectOnMap)", da("C_Map.GetMapRectOnMap"))
    pruefe("Sprachchat für Addons (C_VoiceChat)", FV.StimmeVerfuegbar and FV.StimmeVerfuegbar(), FV.StimmeAngemeldet and (FV.StimmeAngemeldet() and "Sprachchat aktiv" or "Sprachchat deaktiviert") or nil)
    pruefe("Gilden-Sprachkanal beitreten", da("C_VoiceChat.RequestJoinAndActivateCommunityStreamChannel") and da("C_Club.GetGuildClubId"))
    pruefe("Lautstärke je Person (PlayerLocation)", da("PlayerLocation.CreateFromGUID") and da("C_VoiceChat.SetMemberVolume"))
    pruefe("Gegenstände anklicken (HandleModifiedItemClick)", da("hooksecurefunc") and (da("HandleModifiedItemClick") or da("ChatFrameUtil.InsertLink") or da("ChatEdit_InsertLink")))
    pruefe("Gegenstände ziehen (GetCursorInfo)", da("GetCursorInfo") and da("ClearCursor"))
    pruefe("Gegenstandsdaten (C_Item)", da("C_Item.GetItemInfo") or da("GetItemInfo"))
    pruefe("Gruppen einladen", da("C_PartyInfo.InviteUnit") or da("InviteUnit"))
    pruefe("Rollen in der Gruppe", da("UnitGroupRolesAssigned"), "falls nicht verfügbar, Rolle manuell wählen")
    pruefe("Geladene Addons lesbar (C_AddOns)", da("C_AddOns.GetNumAddOns") and da("C_AddOns.GetAddOnInfo") and da("C_AddOns.IsAddOnLoaded"), #FV.ErlaubteAddons() .. " auf der Liste")
    pruefe("Post prüfbar", da("SendMail") and da("GetInboxHeaderInfo") and da("hooksecurefunc"))
    pruefe("Spielzeit", da("RequestTimePlayed"), FV.Duration(FV.Gespielt()))
    pruefe("Serverzeit", da("GetServerTime"))
    pruefe("Angaben vom Launcher", type(_G.FussvolkLauncher) == "table", "Freischaltcode " .. (FV.db.code and "vorhanden" or "fehlt"))
    pruefe("Eigene Schriften", FV.Style and FV.Style.FONT_TITLE ~= nil)
    pruefe("Gespeicherte Daten", FV.db ~= nil and FV.char ~= nil, FV.db and (#(FV.db.deaths or {}) .. " Tode bekannt") or nil)
    return r
end

function FV.SelbsttestZeigen()
    local r = FV.Selbsttest()
    local gut = 0
    FV.Print("Selbsttest, Version " .. tostring(FV.VERSION) .. ":")
    for _, z in ipairs(r) do
        if z.ok then gut = gut + 1 end
        print("  " .. (z.ok and "|cff8fd18fOK|r " or "|cffff7a62FEHLT|r ") .. z.name .. (z.info and (" (" .. z.info .. ")") or ""))
    end
    FV.Print(gut .. " von " .. #r .. " bestanden. Bitte einen Screenshot an die Projektleitung senden.")
    return gut, #r
end
