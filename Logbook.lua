local addonName, ns = ...

-- A button on the game's Settings page that closes the Settings window and
-- then does `after`. It presses the Settings window's own Close button as a
-- secure click, so the close is the player's own, as if they had pressed it.
-- Closing it from addon code (HideUIPanel) can leave the controller stuck.
local function CloseSettingsThen(button, after)
    button:RegisterForClicks("AnyUp", "AnyDown")
    local function Arm()
        if InCombatLockdown and InCombatLockdown() then return end
        local close = SettingsPanel and SettingsPanel.CloseButton
        button:SetAttribute("type", close and "click" or nil)
        button:SetAttribute("clickbutton", close)
    end
    Arm()
    button:HookScript("OnShow", Arm)
    local last = -1
    button:SetScript("PostClick", function(...)
        local now = GetTime and GetTime() or 0
        if now - last < 0.3 then return end
        last = now
        after(...)
    end)
end

-- The logbook: every recorded route, grouped by where it starts, and FDR's
-- settings. Scrolls with the mouse wheel or the arrows. With a controller
-- the shared cursor (DPad.lua) runs the whole window: the settings, Import
-- and Export, each route's Forget and the close; the list scrolls as the
-- cursor nears its top or bottom row. B closes it. Forget asks first
-- (press twice).

local WIDTH, PAD, HEADER, ROW_HEIGHT, ROWS = 460, 12, 36, 20, 16
local SETTINGS_HEIGHT = 70
local HEIGHT = HEADER + PAD + ROW_HEIGHT * (ROWS + 1) + 44 + SETTINGS_HEIGHT
local ARM_TIME = 4          -- seconds Forget waits for its second press
local FORGET_WIDTH = 52
local MARGIN = 2            -- rows the cursor keeps in sight above and below it

local window, footer, upButton, downButton
local rows = {}             -- one row per logbook line, made as needed
local offset = 0
local entries = {}
local ticks = {}
local armedKey, armedAt
-- For the controller's cursor (DPad.lua): Up and Down go line by line
-- through list.rows (each route's Forget; headings are passed over), and
-- list:Reveal scrolls the list as the cursor arrives.
local list = { rows = {} }
ns.LogbookList = list

-- The logbook's lines: a heading for each place flights start from, then
-- its routes, quickest first. Places A to Z.
function ns.LogbookEntries()
    local byFrom, places = {}, {}
    for key, route in pairs(ns.db.routes) do
        local list = byFrom[route.from]
        if not list then
            list = { name = route.fromName or "?" }
            byFrom[route.from] = list
            places[#places + 1] = list
        end
        list[#list + 1] = { route = route, key = key }
    end
    table.sort(places, function(a, b) return a.name < b.name end)
    local lines = {}
    for _, list in ipairs(places) do
        lines[#lines + 1] = { heading = list.name }
        table.sort(list, function(a, b) return (a.route.time or 0) < (b.route.time or 0) end)
        for _, entry in ipairs(list) do lines[#lines + 1] = entry end
    end
    return lines
end

local function Scroll(delta)
    offset = math.max(0, math.min(offset + delta, math.max(0, #entries - ROWS)))
    ns.RefreshLogbook()
end
ns.ScrollLogbook = Scroll

-- The controller's cursor came to `button` (a route's Forget): scroll so
-- that MARGIN lines stay in sight above and below it, so Up and Down always
-- have the next route on screen to go to.
function list:Reveal(button)
    local index = button and button.padIndex
    if not (index and window) then return end
    local want = offset
    if index - MARGIN < offset + 1 then want = index - MARGIN - 1 end
    if index + MARGIN > offset + ROWS then want = index + MARGIN - ROWS end
    if want == offset then return end
    Scroll(want - offset)
    -- Rows that came into sight: let the game's cursor see them now.
    if SmartNavigation and SmartNavigation.RefreshButtonGroups and not (InCombatLockdown and InCombatLockdown()) then
        pcall(SmartNavigation.RefreshButtonGroups, SmartNavigation, window)
    end
end

-- A route's Forget: the first press asks, the second forgets.
function ns.PressForget(key)
    if armedKey == key and armedAt and time() - armedAt <= ARM_TIME then
        armedKey, armedAt = nil, nil
        return ns.ForgetRoute(key)
    end
    armedKey, armedAt = key, time()
    ns.RefreshLogbook()
    if C_Timer and C_Timer.After then
        C_Timer.After(ARM_TIME + 0.1, function()
            if armedKey == key and time() - armedAt >= ARM_TIME then
                armedKey, armedAt = nil, nil
                ns.RefreshLogbook()
            end
        end)
    end
    return false
end

-- How often a route was flown, in words: "1 flight", "3 flights".
function ns.FlownText(route)
    if route.imported then return "shared" end
    local flown = tonumber(route.flown) or 1
    return ("%d %s"):format(flown, flown == 1 and "flight" or "flights")
end

-- One line of the logbook: a heading, or a route with its time, how often
-- it was flown and its Forget button.
local function MakeRow(index)
    local row = CreateFrame("Frame", nil, window)
    row:SetSize(WIDTH - PAD * 2 - 32, ROW_HEIGHT)
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.name:SetPoint("LEFT")
    row.name:SetPoint("RIGHT", -(FORGET_WIDTH + 124), 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.time = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    row.time:SetPoint("RIGHT", -(FORGET_WIDTH + 78), 0)
    row.time:SetJustifyH("RIGHT")
    row.flown = row:CreateFontString(nil, "OVERLAY", "GameFontDisable")
    row.flown:SetPoint("RIGHT", -(FORGET_WIDTH + 8), 0)
    row.flown:SetJustifyH("RIGHT")
    local forget = CreateFrame("Button", nil, row)
    forget:SetSize(FORGET_WIDTH, ROW_HEIGHT - 2)
    forget:SetPoint("RIGHT", 0, 0)
    local forgetHover = forget:CreateTexture(nil, "HIGHLIGHT")
    forgetHover:SetAllPoints()
    forgetHover:SetColorTexture(0.9, 0.2, 0.2, 0.3)
    forget.label = forget:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    forget.label:SetPoint("CENTER")
    forget.label:SetText("Forget")
    forget:SetScript("OnClick", function() if row.key then ns.PressForget(row.key) end end)
    forget:SetScript("OnEnter", function(self)
        if not ns.PadHints.Own(self, "ANCHOR_RIGHT") then return end
        GameTooltip:AddLine("Forget this route", 1, 1, 1)
        GameTooltip:AddLine("Press twice. The next flight there records it afresh.", 0.8, 0.8, 0.8, true)
        GameTooltip:Show()
    end)
    forget:SetScript("OnLeave", function() GameTooltip:Hide() end)
    forget.padList, forget.padIndex, forget.row = list, index, row
    row.forget = forget
    rows[index] = row
    return row
end

function ns.RefreshLogbook()
    if not (window and window:IsShown()) then return end
    entries = ns.LogbookEntries()
    offset = math.max(0, math.min(offset, #entries - ROWS))
    if armedKey and not ns.db.routes[armedKey] then armedKey = nil end
    for index = 1, math.max(#entries, #rows) do
        local entry = entries[index]
        local row = rows[index] or (entry and MakeRow(index))
        local slot = index - offset
        if entry then
            row.key = entry.key
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", PAD, -(HEADER + 8 + ROW_HEIGHT * slot))
            row:SetShown(slot >= 1 and slot <= ROWS)
        else
            row.key = nil
            row:Hide()
        end
        if entry and entry.heading then
            row.name:SetText(entry.heading)
            row.name:SetTextColor(0.4, 0.76, 1)
            row.time:SetText("")
            row.flown:SetText("")
            row.forget:Hide()
            -- The cursor passes over headings.
            row.padSkip = true
            list.rows[index] = row
        elseif entry then
            local route = entry.route
            local armed = armedKey == entry.key
            row.name:SetText("    to " .. (route.toName or "?"))
            row.name:SetTextColor(1, 1, 1)
            row.time:SetText(ns.Clock(route.time))
            row.flown:SetText(ns.FlownText(route))
            row.forget.label:SetText(armed and "Forget?" or "Forget")
            if armed then row.forget.label:SetTextColor(1, 0.35, 0.35) else row.forget.label:SetTextColor(0.75, 0.75, 0.75) end
            row.forget:Show()
            row.padSkip = nil
            list.rows[index] = row.forget
        else
            list.rows[index] = nil
        end
    end
    local routes = 0
    for _ in pairs(ns.db.routes) do routes = routes + 1 end
    footer:SetText(routes == 0 and "No flights recorded yet. Take a flight and FDR times it from take off to landing."
        or ("%d %s recorded. Each time is the middle of your last %d flights."):format(routes,
            routes == 1 and "route" or "routes", ns.KEEP_TIMES or 5))
    upButton:SetShown(offset > 0)
    downButton:SetShown(offset + ROWS < #entries)
    for _, tick in ipairs(ticks) do tick.Refresh() end
end

local function ArrowButton(text, onClick)
    local button = CreateFrame("Button", nil, window)
    button:SetSize(26, 20)
    ns.Fill(button, 0.16, 0.12, 0.08, 1)
    ns.Outline(button, 0.45)
    local label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    label:SetPoint("CENTER")
    label:SetText(text)
    button:SetScript("OnClick", onClick)
    return button
end

-- A setting with a tick box, drawn from plain colours.
local function Tick(x, y, text, key, after)
    local row = CreateFrame("Button", nil, window)
    row:SetSize((WIDTH - PAD * 2) / 2 - 4, 22)
    row:SetPoint("BOTTOMLEFT", x, y)
    local hover = row:CreateTexture(nil, "HIGHLIGHT")
    hover:SetAllPoints()
    hover:SetColorTexture(1, 1, 1, 0.07)
    local box = CreateFrame("Frame", nil, row)
    box:SetSize(14, 14)
    box:SetPoint("LEFT", 2, 0)
    ns.Fill(box, 0, 0, 0, 0.5)
    ns.Outline(box, 0.7)
    local mark = box:CreateTexture(nil, "ARTWORK")
    mark:SetPoint("TOPLEFT", 3, -3)
    mark:SetPoint("BOTTOMRIGHT", -3, 3)
    mark:SetColorTexture(0.85, 0.63, 0.40, 1)
    local label = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("LEFT", box, "RIGHT", 8, 0)
    label:SetText(text)
    row.key, row.mark = key, mark
    function row.Refresh() mark:SetShown(ns.db[key] and true or false) end
    row:SetScript("OnClick", function()
        ns.db[key] = not ns.db[key]
        if after then after() end
        row.Refresh()
    end)
    ticks[#ticks + 1] = row
    return row
end

local function SavePoint()
    local point, _, relativePoint, x, y = window:GetPoint()
    if point then ns.db.logbookPoint = { point, relativePoint, x, y } end
end

local function CreateLogbook()
    window = CreateFrame("Frame", "FlightDataRecorderLogbook", UIParent)
    window:SetSize(WIDTH, HEIGHT)
    local saved = ns.db.logbookPoint
    if type(saved) == "table" and saved[1] then
        window:SetPoint(saved[1], UIParent, saved[2], saved[3], saved[4])
    else
        window:SetPoint("CENTER")
    end
    window:SetFrameStrata("DIALOG")
    window:SetToplevel(true)
    window:EnableMouse(true)
    window:SetMovable(true)
    window:SetClampedToScreen(true)
    window:EnableMouseWheel(true)
    window:SetScript("OnMouseWheel", function(_, delta) Scroll(delta > 0 and -3 or 3) end)
    window:Hide()
    ns.Fill(window, 0.05, 0.05, 0.06, 1)
    ns.Outline(window, 0.55)
    tinsert(UISpecialFrames, "FlightDataRecorderLogbook")
    -- B closes it; the D-pad is left to the shared cursor (PadClose.lua
    -- hands the window to DPad.lua), which scrolls the list as it moves.
    ns.CloseWithPadB(window, "FlightDataRecorderLogbook")

    local header = CreateFrame("Frame", nil, window)
    header:SetPoint("TOPLEFT", 1, -1)
    header:SetPoint("TOPRIGHT", -1, -1)
    header:SetHeight(HEADER)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() window:StartMoving() end)
    header:SetScript("OnDragStop", function()
        window:StopMovingOrSizing()
        SavePoint()
    end)
    ns.Fill(header, 0.16, 0.12, 0.08, 1)
    local title = header:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("LEFT", PAD, 0)
    title:SetText("FDR logbook")
    title:SetTextColor(1, 0.9, 0.75)
    local close = CreateFrame("Button", nil, header)
    close:SetSize(HEADER - 6, HEADER - 6)
    close:SetPoint("RIGHT", -3, 0)
    local closeHover = close:CreateTexture(nil, "HIGHLIGHT")
    closeHover:SetAllPoints()
    closeHover:SetColorTexture(0.9, 0.2, 0.2, 0.45)
    local closeLabel = close:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
    closeLabel:SetPoint("CENTER")
    closeLabel:SetText("x")
    close:SetScript("OnClick", function() window:Hide() end)

    -- Sharing flight times (Share.lua).
    local function HeaderButton(text, onClick)
        local button = CreateFrame("Button", nil, header)
        button:SetSize(58, 22)
        ns.Fill(button, 0.10, 0.08, 0.06, 1)
        ns.Outline(button, 0.45)
        local label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetPoint("CENTER")
        label:SetText(text)
        button:SetScript("OnClick", onClick)
        return button
    end
    local import = HeaderButton("Import", function() ns.ShowImport() end)
    import:SetPoint("RIGHT", close, "LEFT", -6, 0)
    local export = HeaderButton("Export", function() ns.ShowExport() end)
    export:SetPoint("RIGHT", import, "LEFT", -4, 0)
    window.importButton, window.exportButton = import, export
    window.how = ns.HowToButton(header, "How to use", 82, 22)
    window.how:SetPoint("RIGHT", export, "LEFT", -4, 0)
    window.how:SetScript("OnClick", function() ns.ShowHowTo(window) end)

    -- Column headings, lined up with the rows' right-hand columns (a row
    -- ends PAD + 32 from the window's right edge).
    local columns = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    columns:SetPoint("TOPLEFT", PAD, -(HEADER + 8))
    columns:SetText("Route")
    local timeHeading = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    timeHeading:SetPoint("TOPRIGHT", -(PAD + 32 + FORGET_WIDTH + 78), -(HEADER + 8))
    timeHeading:SetText("Time")
    local flownHeading = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    flownHeading:SetPoint("TOPRIGHT", -(PAD + 32 + FORGET_WIDTH + 8), -(HEADER + 8))
    flownHeading:SetText("Flown")

    -- The rows themselves are made as the list needs them (MakeRow).

    upButton = ArrowButton("^", function() Scroll(-ROWS) end)
    upButton:SetPoint("TOPRIGHT", -PAD, -(HEADER + 8 + ROW_HEIGHT))
    downButton = ArrowButton("v", function() Scroll(ROWS) end)
    downButton:SetPoint("TOPRIGHT", -PAD, -(HEADER + 8 + ROW_HEIGHT * ROWS))
    -- The controller's cursor scrolls the list by moving through it, so it
    -- doesn't stop on the arrows (they are for the mouse).
    for _, arrow in ipairs({ upButton, downButton }) do
        arrow.padSkip = true
        if SmartNavigation_MarkFrameIgnored then pcall(SmartNavigation_MarkFrameIgnored, arrow) end
    end

    footer = window:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    footer:SetPoint("BOTTOMLEFT", PAD, 26 + SETTINGS_HEIGHT)
    footer:SetPoint("BOTTOMRIGHT", -PAD, 26 + SETTINGS_HEIGHT)
    footer:SetJustifyH("LEFT")
    footer:SetWordWrap(true)

    -- Settings, two by two.
    local half = (WIDTH - PAD * 2) / 2
    Tick(PAD, 42 + 26, "Flight bar", "bar", function() ns.UpdateBar() end)
    Tick(PAD + half, 42 + 26, "Times beside the flight map", "mapPanel")
    Tick(PAD, 42, "A line in chat on landing", "chat")
    Tick(PAD + half, 42, "Alert 10 seconds before landing", "alert")

    -- Two short lines: how to get around, and how to move the flight bar.
    local hint = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    hint:SetPoint("BOTTOMLEFT", PAD, 22)
    local barHint = window:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    barHint:SetPoint("BOTTOMLEFT", PAD, 9)
    local function BarHintText()
        return ns.PadHints.PadUI() and "Moving the flight bar takes a mouse: drag it while you fly."
            or "Drag the flight bar (shown while flying) to move it."
    end
    barHint:SetText(BarHintText())
    local function HintText()
        -- With the game's controller menus on, the bar under the window says the rest.
        if ns.PadHints.PadUI() then return "The list scrolls as you move." end
        return ns.PadUsed() and ns.PadHints.Fill("{DPAD} moves, {A} presses, {B} closes. The list scrolls as you move.", 18)
            or "Scroll with the mouse wheel or the arrows. Escape closes."
    end
    hint:SetText(HintText())
    window.hint, window.barHint = hint, barHint

    window:HookScript("OnShow", function() hint:SetText(HintText()); barHint:SetText(BarHintText()); ns.RefreshLogbook() end)
    -- Fit small screens (such as a handheld): never taller or wider than
    -- the screen allows.
    window:HookScript("OnShow", function(self)
        local screenWidth, screenHeight = UIParent:GetWidth(), UIParent:GetHeight()
        if screenWidth and screenHeight and screenWidth > 0 and screenHeight > 0 then
            self:SetScale(math.min(1, (screenWidth - 20) / WIDTH, (screenHeight - 20) / HEIGHT))
        end
    end)
end

function ns.ToggleLogbook()
    if not window then CreateLogbook() end
    if window:IsShown() then window:Hide() elseif not ns.HowToFirst(window) then window:Show() end
end

-- The steps "How to use" shows (HowTo.lua): they follow the settings.
ns.HOWTO = {
    title = "How to use FDR",
    back = "To open FDR's logbook: the game's Options > AddOns > FDR - Flight Data Recorder, or type /fdr. How to use is at the top.",
    toggle = "ToggleLogbook",
    shown = function() return window ~= nil and window:IsShown() end,
    steps = function()
        local steps = {}
        local function Step(icon, head, text)
            steps[#steps + 1] = { icon = "Interface\\Icons\\" .. icon, head = head, text = text }
        end
        Step("Ability_Mount_Gryphon_01", "Fly as you always do",
            "FDR times each flight from take off to landing. Nothing to press.")
        Step("INV_Misc_PocketWatch_01", "Fly there again", ns.db.bar
            and "A bar counts down to landing." .. (ns.db.alert and " A sound tells you when it's 10 seconds away." or "")
            or "The flight bar is switched off now. Tick Flight bar at the bottom of the logbook to see the time left.")
        if ns.db.mapPanel then
            Step("INV_Misc_Map_01", "At the flight master",
                "The times you know from there are listed beside the flight map, quickest first.")
        end
        Step("INV_Misc_Note_01", "Share with a friend",
            "Export gives a line of text with all your times. Your friend puts it in with Import.")
        return steps
    end,
}

function ns.LogbookTicks() return ticks end
function ns.LogbookOffset() return offset end

-- Listed in the game's own Options > AddOns, with a button that opens the
-- logbook, where the settings are: that's where many players look first.
local function RegisterSettings()
    if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
    local panel = CreateFrame("Frame")
    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText("FDR - Flight Data Recorder")
    local text = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -8)
    text:SetWidth(520)
    text:SetJustifyH("LEFT")
    text:SetText("Times every flight-master flight and counts the next one on that route down to landing. The logbook lists every route and holds the settings.")
    local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate,SecureActionButtonTemplate")
    open:SetSize(220, 26)
    -- A secure button can't be anchored to a line of text (the game refuses
    -- and the page is never listed): to the page, just below the text.
    open:SetPoint("TOPLEFT", text:GetParent(), "TOPLEFT", 16, -58 - math.max(15, text.GetStringHeight and tonumber((text:GetStringHeight())) or 30))
    open:SetText("Open the logbook")
    CloseSettingsThen(open, function()
        if not (window and window:IsShown()) then ns.ToggleLogbook() end
    end)
    local category = Settings.RegisterCanvasLayoutCategory(panel, "FDR - Flight Data Recorder")
    Settings.RegisterAddOnCategory(category)
end
ns.Try("RegisterSettings", RegisterSettings)
