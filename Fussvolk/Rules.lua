-- Fussvolk Hardcore | Rules.lua
-- Erzwingt die Gildenregeln: kein Handel, keine Gruppen, kein Post, kein Auktionshaus
-- mit Nicht-Gildenmitgliedern. Im Testmodus wird nur gemeldet.
-- Ab 0.2: Sperren greifen nur in der Eventgilde. Normale Charaktere bleiben unberührt.

local _, FV = ...
FV = _G.FussvolkAddon

local function watching() return FV.RulesActive() or (FV.db and FV.db.testMode) end
local function enforced() return FV.RulesActive() and not (FV.db and FV.db.testMode) end
FV.RulesEnforced = enforced

-- Einblendung "gesperrt" im Fussvolk-Look
local TITLES = {
    mail = "Post gesperrt", ah = "Auktionshaus gesperrt", trade = "Handel abgebrochen",
    group = "Gruppe abgelehnt", summon = "Beschwörung abgelehnt", pvp = "Nicht angreifen", duell = "Duell abgelehnt",
}
local KEINE_REGEL = { pvp = "blitz", duell = "zu" }   -- Hilfen auf Wunsch, keine Sperren, mit eigenem Zeichen
local banner
local function showBlock(key, detail)
    if not (FV.Style and _G.CreateFrame and _G.UIParent) then return end
    local S = FV.Style
    if not banner then
        banner = S.Banner("FussvolkBlock", 440, 74)
        banner:SetPoint("TOP", UIParent, "TOP", 0, -120)
        banner.icon = S.Symbol(banner, "schloss", 40, S.C.gold); banner.icon:SetPoint("LEFT", 18, 0)
        banner.t = S.Text(banner, "title", 19, S.C.alarm); banner.t:SetPoint("TOPLEFT", banner.icon, "TOPRIGHT", 16, 0)
        banner.d = S.Text(banner, "text", 13, S.C.knochen); banner.d:SetPoint("TOPLEFT", banner.t, "BOTTOMLEFT", 0, -4); banner.d:SetWidth(360)
    end
    local title = TITLES[key] or "Gesperrt"
    if not enforced() and not KEINE_REGEL[key] then title = title .. " (Test)" end
    banner.icon:Setze(KEINE_REGEL[key] or "schloss")
    banner.t:SetText(title)
    banner.d:SetText(FV.Upper(detail or ""))
    banner:Flash(4)
end
FV.ZeigeSperre = showBlock  -- für das Testlabor

local function violation(kind, detail, key, help)
    local d = FV.db
    if not d or not watching() then return end
    if key then showBlock(key, help or (detail and ("Mit " .. tostring(detail) .. " nicht erlaubt.")) or "") end
    table.insert(d.violations, { ts = FV.Now(), kind = kind, detail = tostring(detail or "") })
    while #d.violations > 100 do table.remove(d.violations, 1) end
    local prefix = enforced() and "Regel: " or "Regel (Test, nicht erzwungen): "
    FV.Print(FV.RED .. prefix .. FV.END .. kind .. (detail and (" - " .. tostring(detail)) or ""))
end

-- Solange die Gildenliste nach dem Einloggen noch lädt, gilt niemand als fremd
local function fremd(who) return who ~= nil and FV.rosterReady and not FV.IsGuildmate(who) end

-- Handel -------------------------------------------------------------------------
local function tradePartner()
    local name
    if _G.UnitName then name = _G.UnitName("NPC") end
    name = FV.Safe(name)
    if not name and _G.TradeFrameRecipientNameText and _G.TradeFrameRecipientNameText.GetText then
        name = FV.Safe(_G.TradeFrameRecipientNameText:GetText())
    end
    return name
end

FV.On("TRADE_REQUEST", function(_, who)
    who = FV.Safe(who)
    if fremd(who) then
        violation("Handelsanfrage von Nicht-Gildenmitglied", who, "trade", "Handel ist nur innerhalb der Gilde erlaubt.")
        if enforced() then
            FV.Call(_G.CancelTrade)
            FV.Call(_G.DeclineTrade)
        end
    end
end)

FV.On("TRADE_SHOW", function()
    local who = tradePartner()
    if fremd(who) then
        violation("Handel mit Nicht-Gildenmitglied", who, "trade", "Handel ist nur innerhalb der Gilde erlaubt.")
        if enforced() then FV.Call(_G.CancelTrade) end
    end
end)

-- Gruppen -------------------------------------------------------------------------
FV.On("PARTY_INVITE_REQUEST", function(_, who)
    who = FV.Safe(who)
    if fremd(who) then
        violation("Gruppeneinladung von Nicht-Gildenmitglied", who, "group", "Gruppen sind nur innerhalb der Gilde erlaubt.")
        if enforced() then
            FV.Call(_G.DeclineGroup)
            if _G.StaticPopup_Hide then FV.Call(_G.StaticPopup_Hide, "PARTY_INVITE") end
        end
    end
end)

-- Eine Gruppe wird nie im Kampf oder in einer Instanz verlassen, das könnte ein Leben kosten. Und erst, wenn eine
-- frische Gildenliste die Person auch beim zweiten Mal nicht kennt: Frisch Aufgenommene fehlen darin manchmal kurz.
local pendingGroupCheck, spaeter, gemeldet = false, false, nil
local function gefahr()
    if FV.InKampf() then return true end
    local ok, drin = pcall(_G.IsInInstance or function() return false end)
    return ok and FV.Safe(drin) == true
end
local checkGroup
function checkGroup(zweite)
    pendingGroupCheck, spaeter = false, false
    if not (_G.IsInGroup and _G.IsInGroup()) then gemeldet = nil; return end
    local n = (_G.GetNumGroupMembers and _G.GetNumGroupMembers()) or 0
    local prefix = (_G.IsInRaid and _G.IsInRaid()) and "raid" or "party"
    for i = 1, n do
        local unit = prefix .. i
        if prefix == "party" and i == n then break end -- party1..party4, Spieler selbst ausgelassen
        if _G.UnitExists and _G.UnitExists(unit) and _G.UnitIsPlayer(unit) and not _G.UnitIsUnit(unit, "player") then
            local name = FV.ShortName(_G.UnitName(unit))
            local ok, dabei = pcall(_G.UnitIsInMyGuild or function() end, unit)
            -- Das Spiel kennt den Namen manchmal noch nicht und nennt ihn „Unbekannt“
            local bekannt = name and name ~= "" and name ~= _G.UNKNOWNOBJECT and name ~= _G.UNKNOWN
            if bekannt and not (ok and FV.Safe(dabei) == true) and not FV.IsGuildmate(name) then
                if not zweite and C_Timer then
                    pendingGroupCheck = true
                    FV.RequestRoster()
                    C_Timer.After(6, function() checkGroup(true) end)
                    return
                end
                if gemeldet ~= name then violation("Gruppe mit Nicht-Gildenmitglied", name, "group", "Gruppen sind nur innerhalb der Gilde erlaubt.") end
                gemeldet = name
                if enforced() and gefahr() then
                    spaeter = true
                    FV.Print("Die Gruppe wird erst verlassen, wenn du außerhalb von Kampf und Instanz bist.")
                elseif enforced() then
                    local leave = (_G.C_PartyInfo and _G.C_PartyInfo.LeaveParty) or _G.LeaveParty
                    FV.Call(leave)
                end
                return
            end
        end
    end
    gemeldet = nil
end
local function nachholen() if spaeter and not gefahr() then checkGroup(true) end end
FV.On("PLAYER_REGEN_ENABLED", nachholen)
FV.On("PLAYER_ENTERING_WORLD", nachholen)

FV.On("GROUP_ROSTER_UPDATE", function()
    if not FV.rosterReady then return end -- ohne bekannten Roster nichts tun, um Fehlalarme zu vermeiden
    if pendingGroupCheck then return end
    pendingGroupCheck = true
    if C_Timer then C_Timer.After(1.5, function() checkGroup() end) else checkGroup() end
end)

-- Post -----------------------------------------------------------------------------
-- Unter Mitgliedern erlaubt. An alle anderen bleibt der Knopf zum Absenden gesperrt. Briefe von Fremden lassen sich
-- nicht öffnen, nur zurückschicken oder, wenn sie leer sind, löschen. Wird auf anderem Weg etwas daraus genommen,
-- vermerkt es das Addon.
local POST = "Post ist nur unter Mitgliedern erlaubt."
function FV.PostErlaubt(name)
    name = FV.ShortName(name)
    name = name and name:gsub("^%s+", ""):gsub("%s+$", "") or ""
    if name == "" or FV.IsGuildmate(name) then return true end
    local klein = FV.Upper(name)                                        -- das Spiel nimmt auch „beta“ für „Beta“
    for n in pairs(FV.roster) do if FV.Upper(n) == klein then return true end end
    -- Zur Sicherheit das Spiel selbst fragen: Die Liste könnte Mitglieder auslassen, die offline sind
    local ok, da = pcall(function() return _G.C_GuildInfo.MemberExistsByName(name) end)
    return ok and FV.Safe(da) == true
end
local function empfaenger()
    local feld = _G.SendMailNameEditBox
    return feld and feld.GetText and FV.Safe(feld:GetText()) or ""
end
local function sendenPruefen()
    if enforced() and FV.rosterReady and not FV.PostErlaubt(empfaenger()) then FV.Call(_G.SendMailMailButton.Disable, _G.SendMailMailButton) end
end
-- Post von jemandem, der einmal Mitglied war, bleibt frei: Sie kann aus der Zeit vor dem Tod oder Austritt stammen
local function warMitglied(name)
    name = FV.ShortName(name)
    return name ~= nil and FV.db ~= nil and FV.db.members[name] ~= nil
end
-- Absender und Inhalt eines Briefs von einem Spieler außerhalb der Gilde, sonst nil
local function fremderBrief(i)
    local ok, _, _, von, _, geld, _, _, sachen, _, zurueck, _, antwort, gm = pcall(_G.GetInboxHeaderInfo, i)
    von = ok and FV.Safe(von) or nil
    if type(von) ~= "string" or zurueck or not antwort or FV.Safe(gm) or FV.PostErlaubt(von) or warMitglied(von) then return nil end
    return von, (tonumber(FV.Safe(geld)) or 0) > 0 or (tonumber(FV.Safe(sachen)) or 0) > 0
end
local function genommen(i)
    if not watching() or not FV.rosterReady then return end
    local von = fremderBrief(i)
    if von then violation("Post von Nicht-Gildenmitglied angenommen", von, "mail", POST) end
end

-- Fenster zum Zurückschicken. Der Brief wird beim Klick neu gesucht, denn die Reihenfolge im Eingang kann sich ändern.
local briefFenster
-- Betreff, Gold, Nachnahme und Zahl der Anhänge: Daran erkennt das Addon genau den angeklickten Brief wieder
local function merkmal(i)
    local ok, _, _, _, b, geld, nachnahme, _, sachen = pcall(_G.GetInboxHeaderInfo, i)
    if not ok then return nil end
    return table.concat({ tostring(FV.Safe(b)), tostring(FV.Safe(geld) or 0), tostring(FV.Safe(nachnahme) or 0), tostring(FV.Safe(sachen) or 0) }, "^")
end
local function loeschbar(i) local ok, darf = pcall(_G.InboxItemCanDelete, i); return ok and FV.Safe(darf) == true end
local function loswerden(von, zeichen)
    for i = 1, tonumber((_G.GetInboxNumItems())) or 0 do
        local wer, inhalt = fremderBrief(i)
        if wer == von and merkmal(i) == zeichen then
            -- Ein offener Brief würde danach einen anderen zeigen, weil die Nummern rutschen
            if _G.OpenMailFrame and _G.HideUIPanel then FV.Call(_G.HideUIPanel, _G.OpenMailFrame) end
            -- Mit Inhalt immer zurück, gelöscht wird nur, was leer ist
            if not inhalt and loeschbar(i) then FV.Call(_G.DeleteInboxItem, i) else FV.Call(_G.ReturnInboxItem, i) end
            return true
        end
    end
    return false
end
function FV.ShowFremdeBriefe(von, zeichen, zurueck)
    local S = FV.Style
    if not S then return end
    local f = briefFenster
    if not f then
        f = S.Window("FussvolkBrief", 500, 212, "Post von Fremden", { zurueck = false, ohneReiter = true, fest = true })
        f.t = S.Text(f, "text", 15, S.C.knochen); f.t:SetPoint("TOPLEFT", 24, -70); f.t:SetWidth(452)
        f.ok = S.Button(f, "Zurückschicken", 220, 40, true); f.ok:SetPoint("BOTTOMLEFT", 24, 22)
        f.nein = S.Button(f, "Abbrechen", 220, 40, false); f.nein:SetPoint("BOTTOMRIGHT", -24, 22)
        f.nein:SetScript("OnClick", function() f:Hide() end)
        S.Anordnen(f)
        briefFenster = f
    end
    f.t:SetText(tostring(FV.Clean(von)) .. " ist kein Mitglied. " .. POST .. (zurueck and " Der Brief geht mit allem Inhalt zurück." or " Der Brief enthält nur Text und wird gelöscht."))
    f.ok:SetLabel(zurueck and "Zurückschicken" or "Löschen")
    f.ok:SetScript("OnClick", function() f:Hide(); loswerden(von, zeichen) end)
    f:Show()
end

-- Über jedem Brief von Fremden liegt ein Schloss. Ein Klick darauf öffnet das Fenster statt des Briefs.
local schloesser, alleZu = {}, false
local function schloss(i, knopf)
    local b = schloesser[i]
    if b or not FV.Style then return b end
    b = CreateFrame("Button", nil, knopf); b:SetAllPoints(knopf)
    if knopf.GetFrameLevel then b:SetFrameLevel((tonumber(knopf:GetFrameLevel()) or 1) + 10) end
    b.symbol = FV.Style.Symbol(b, "schloss", 28, FV.Style.C.gold, "OVERLAY"); b.symbol:SetPoint("CENTER")
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(POST, 1, 1, 1, 1, true); GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b:SetScript("OnClick", function(self) if self.von then FV.ShowFremdeBriefe(self.von, self.zeichen, self.zurueck) end end)
    schloesser[i] = b
    return b
end
local function fremderInhalt()
    if not (enforced() and FV.rosterReady and _G.GetInboxNumItems) then return false end
    for i = 1, tonumber((_G.GetInboxNumItems())) or 0 do local von, inhalt = fremderBrief(i); if von and inhalt then return true end end
    return false
end
local function allesZu()
    alleZu = true
    -- Läuft „Alle öffnen“ gerade, muss es erst anhalten. StopOpening gibt den Knopf frei, deshalb sperren wir danach.
    if _G.OpenAllMail.StopOpening then FV.Call(_G.OpenAllMail.StopOpening, _G.OpenAllMail) end
    FV.Call(_G.OpenAllMail.Disable, _G.OpenAllMail)
end
local function eingangPruefen()
    for i = 1, tonumber(_G.INBOXITEMS_TO_DISPLAY) or 7 do
        local knopf = _G["MailItem" .. i .. "Button"]
        local von, inhalt
        if knopf and knopf:IsShown() and knopf.index and enforced() and FV.rosterReady then von, inhalt = fremderBrief(knopf.index) end
        local b = von and schloss(i, knopf) or schloesser[i]
        if b then b.von, b.zeichen, b.zurueck = von, von and merkmal(knopf.index), von and (inhalt or not loeschbar(knopf.index)); b:SetShown(von ~= nil) end
    end
    -- „Alle öffnen“ nähme auch fremde Pakete mit und bleibt deshalb zu, bis sie weg sind
    local alle = _G.OpenAllMail
    if alle then
        if fremderInhalt() then if not alleZu then allesZu() end
        elseif alleZu then alleZu = false; FV.Call(alle.Enable, alle) end
    end
end

local eingehakt, gewarnt = false, false
local function einhaken()
    if eingehakt or not (_G.hooksecurefunc and _G.SendMailMailButton) then return end
    eingehakt = true
    -- Direkt am Knopf, weil das Spiel ihn an mehreren Stellen freigibt (Empfänger, Betreff, Geldbetrag)
    pcall(_G.hooksecurefunc, _G.SendMailMailButton, "Enable", sendenPruefen)
    if _G.SendMailNameEditBox then
        pcall(_G.SendMailNameEditBox.HookScript, _G.SendMailNameEditBox, "OnEditFocusLost", function()
            if watching() and FV.rosterReady and not FV.PostErlaubt(empfaenger()) then showBlock("mail", POST) end
        end)
    end
    pcall(_G.hooksecurefunc, "SendMail", function(an)
        an = FV.Safe(an)
        if watching() and FV.rosterReady and an and not FV.PostErlaubt(an) then violation("Post an Nicht-Gildenmitglied", an, "mail", POST) end
    end)
    for _, fn in ipairs({ "TakeInboxItem", "TakeInboxMoney", "AutoLootMailItem" }) do pcall(_G.hooksecurefunc, fn, genommen) end
    if _G.InboxFrame then pcall(_G.hooksecurefunc, _G.InboxFrame, "Update", function() FV.Call(eingangPruefen) end) end
    if _G.OpenAllMail then pcall(_G.hooksecurefunc, _G.OpenAllMail, "Enable", function() if fremderInhalt() then alleZu = true; FV.Call(_G.OpenAllMail.Disable, _G.OpenAllMail) end end) end
    -- Über den Controller startet es auch bei gesperrtem Knopf
    if _G.OpenAllMail then pcall(_G.hooksecurefunc, _G.OpenAllMail, "StartOpening", function() if fremderInhalt() then allesZu() end end) end
    FV.Call(eingangPruefen)
end

FV.On("MAIL_SHOW", function()
    gewarnt = false
    if not watching() then return end
    if not FV.rosterReady then FV.RequestRoster() end
    if C_Timer then C_Timer.After(0, einhaken) else einhaken() end
end)
-- Kommt die Gildenliste erst jetzt an, gilt die Sperre auch für einen schon eingetragenen Empfänger
FV.On("GUILD_ROSTER_UPDATE", function() if eingehakt then sendenPruefen(); FV.Call(eingangPruefen) end end)
FV.On("MAIL_CLOSED", function() if briefFenster then briefFenster:Hide() end end)
FV.On("MAIL_INBOX_UPDATE", function()
    if gewarnt or not watching() or not FV.rosterReady or not _G.GetInboxNumItems then return end
    for i = 1, tonumber((_G.GetInboxNumItems())) or 0 do
        local von, inhalt = fremderBrief(i)
        if von and inhalt then
            gewarnt = true
            FV.Print("Im Briefkasten liegt Post von " .. von .. ". " .. (enforced() and "Klicke darauf, um sie zurückzuschicken. " or "") .. POST)
            showBlock("mail", "Post von " .. von .. " bitte zurückschicken.")
            return
        end
    end
end)

-- Auktionshaus ----------------------------------------------------------------------
FV.On("AUCTION_HOUSE_SHOW", function()
    violation("Auktionshaus geöffnet", nil, "ah", "Gehandelt wird nur innerhalb der Gilde.")
    if enforced() then
        if _G.C_AuctionHouse and _G.C_AuctionHouse.CloseAuctionHouse then
            FV.Call(_G.C_AuctionHouse.CloseAuctionHouse)
        else
            FV.Call(_G.CloseAuctionHouse)
        end
    end
end)

-- Beschwörungen (Hexenmeister) von Nicht-Gildenmitgliedern ----------------------------
FV.On("CONFIRM_SUMMON", function()
    if not (_G.C_SummonInfo and _G.C_SummonInfo.GetSummonConfirmSummoner) then return end
    local ok, who = pcall(_G.C_SummonInfo.GetSummonConfirmSummoner)
    who = ok and FV.Safe(who) or nil
    if fremd(who) then
        violation("Beschwörung von Nicht-Gildenmitglied", who, "summon", "Nur innerhalb der Gilde erlaubt.")
        if enforced() and _G.C_SummonInfo.CancelSummon then FV.Call(_G.C_SummonInfo.CancelSummon) end
    end
end)

-- Duelle ablehnen (auf Wunsch, ab Werk aus) --------------------------------------------
-- Erlaubt sind sie. Wer nicht gefragt werden will, schaltet es in den Einstellungen ein.
local function duellAblehnen(wer)
    if not (FV.db and FV.db.options.duelleAblehnen and FV.GildeOk()) then return end
    FV.Call(_G.CancelDuel)
    local function weg()
        if not _G.StaticPopup_Hide then return end
        FV.Call(_G.StaticPopup_Hide, "DUEL_REQUESTED"); FV.Call(_G.StaticPopup_Hide, "DUEL_TO_THE_DEATH_REQUESTED")
    end
    weg()
    if C_Timer then C_Timer.After(0, weg) end                             -- das Spiel öffnet seine Frage womöglich erst nach uns
    showBlock("duell", "Anfrage von " .. (FV.ShortName(wer) or "jemandem") .. ".")
end
FV.On("DUEL_REQUESTED", function(_, wer) duellAblehnen(wer) end)
FV.On("DUEL_TO_THE_DEATH_REQUESTED", function(_, wer) duellAblehnen(wer) end)

-- Warnung vor PvP (ab Werk an) -----------------------------------------------------------
-- Wer einen Gegner mit PvP-Markierung angreift, wird selbst angreifbar. In Instanzen und wenn man es schon ist, schweigt sie.
local gewarntVor = {}
local function wahr(fn, ...)
    local ok, w = pcall(fn, ...)
    return ok and FV.Safe(w) == true
end
FV.On("PLAYER_TARGET_CHANGED", function()
    if not (FV.db and FV.db.options.pvpWarnung and _G.UnitIsPVP and FV.GildeOk()) then return end
    if not wahr(_G.UnitCanAttack, "player", "target") or wahr(_G.UnitIsPVP, "player") then return end
    if not (wahr(_G.UnitIsPVP, "target") or wahr(_G.UnitIsPVPFreeForAll, "target")) or wahr(_G.IsInInstance) then return end
    local wer, jetzt = FV.Safe(_G.UnitName("target")) or "Dieser Gegner", FV.Now()
    if jetzt - (gewarntVor[wer] or 0) < 10 then return end
    gewarntVor[wer] = jetzt
    showBlock("pvp", wer .. " ist für PvP markiert.")
    if FV.db.options.sound and _G.PlaySound then FV.Call(_G.PlaySound, 8959) end
end)

-- Regeltext für die Übersicht --------------------------------------------------------
FV.RULES_TEXT = {
    "|cffE8742ALive.|r Der Stream läuft, bevor du dich einloggst, und wird gespeichert. Bricht er ab, gehst du an einen sicheren Ort und loggst dich aus.",
    "|cffE8742AEin Charakter.|r Weitere Charaktere sind nicht erlaubt, auch nicht als Lager. Nach einem Tod beginnst du neu bei Stufe 1, auf derselben Seite.",
    "|cffE8742ANur in der Gilde.|r Handel, Post und Gruppen nur unter Mitgliedern. Das Auktionshaus ist gesperrt. Gezogen wird nur, wer schon einmal gestorben ist.",
    "|cffE8742ATod.|r Jeder Tod zählt, auch bei einem Verbindungsabbruch. Der Todesclip entsteht automatisch, die Freigabe bei Twitch ist Pflicht.",
    "|cffE8742AZuschauer.|r Tipps und spontane Hilfe sind in Ordnung. Geplante Hilfe, Gegenstände und Gold nicht.",
    "|cffE8742AAddons.|r Dieses Addon ist Pflicht. Andere nur, wenn sie auf unserer Liste stehen.",
    "|cffE8742AUmgang.|r Häme, Beleidigungen und Diskriminierung sind untersagt. Niemand wird in den Tod geführt. Duelle auf Leben und Tod nur live und angekündigt.",
    "|cffE8742AVerstöße.|r Fehler des Spiels werden nicht ausgenutzt. Das Team entscheidet im Einzelfall. Es gilt das vollständige Regelwerk auf der Website.",
}
