local addonName, ns = ...

-- Sharing flight times: Export gives a line of text with every recorded
-- route's usual time, to copy and paste into a friend's FDR (or your own
-- on another computer); Import takes such text and adds the routes you
-- haven't timed yet, so they count down from the first flight instead of
-- starting at REC. Routes you have timed yourself are never changed. An
-- imported time is replaced by your own the first time you fly that route.
--
-- The text: "FDR1;" then one entry per route, "from~to~seconds~from
-- name~to name;". Flight-master IDs are the game's own, the same for
-- everyone on the same game.

local PREFIX = "FDR1;"

local function Clean(name)
    return (tostring(name or "?"):gsub("[~;]", " "))
end

function ns.ExportRoutes()
    local parts, count = { PREFIX }, 0
    local keys = {}
    for key, route in pairs(ns.db.routes) do
        if route.time and not route.imported then keys[#keys + 1] = key end
    end
    table.sort(keys)
    for _, key in ipairs(keys) do
        local route = ns.db.routes[key]
        parts[#parts + 1] = ("%s~%s~%d~%s~%s;"):format(Clean(route.from), Clean(route.to), route.time,
            Clean(route.fromName), Clean(route.toName))
        count = count + 1
    end
    return table.concat(parts), count
end

-- An ID as it was exported: a number when it was one.
local function ID(text)
    return tonumber(text) or text
end

-- Adds the routes in `text` you haven't timed. Returns added, skipped (you
-- have them already), and false with a reason when the text isn't FDR's.
function ns.ImportRoutes(text)
    if type(text) ~= "string" then return false, "Nothing to import." end
    text = text:gsub("%s+$", ""):gsub("^%s+", "")
    if text:sub(1, #PREFIX) ~= PREFIX then
        return false, "That isn't text from FDR's Export. It starts with FDR1;"
    end
    local added, skipped = 0, 0
    for entry in text:sub(#PREFIX + 1):gmatch("([^;]+)") do
        local from, to, seconds, fromName, toName = entry:match("^([^~]+)~([^~]+)~(%d+)~([^~]*)~([^~]*)$")
        seconds = tonumber(seconds)
        if from and seconds and seconds >= 5 and seconds < 4 * 3600 then
            from, to = ID(from), ID(to)
            local key = ns.RouteKey(from, to)
            local route = ns.db.routes[key]
            if route and route.time and not route.imported then
                skipped = skipped + 1
            else
                ns.db.routes[key] = { from = from, to = to, fromName = fromName, toName = toName,
                    times = { seconds }, time = seconds, flown = 0, imported = true }
                added = added + 1
            end
        end
    end
    ns.RoutesChanged()
    return added, skipped
end

----------------------------------------------------------------------------
-- The window to copy from or paste into
----------------------------------------------------------------------------

local dialog, box, note, importButton

local function CreateDialog()
    dialog = CreateFrame("Frame", "FlightDataRecorderShare", UIParent)
    dialog:SetSize(460, 240)
    dialog:SetPoint("CENTER")
    dialog:SetFrameStrata("FULLSCREEN_DIALOG")
    dialog:SetToplevel(true)
    dialog:EnableMouse(true)
    dialog:SetMovable(true)
    dialog:SetClampedToScreen(true)
    dialog:RegisterForDrag("LeftButton")
    dialog:SetScript("OnDragStart", function(self) self:StartMoving() end)
    dialog:SetScript("OnDragStop", function(self) self:StopMovingOrSizing() end)
    dialog:Hide()
    ns.Fill(dialog, 0.05, 0.05, 0.06, 0.98)
    ns.Outline(dialog, 0.6)
    tinsert(UISpecialFrames, "FlightDataRecorderShare")
    ns.CloseWithPadB(dialog, "FlightDataRecorderShare")

    dialog.title = dialog:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    dialog.title:SetPoint("TOPLEFT", 12, -10)
    note = dialog:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    note:SetPoint("TOPLEFT", 12, -34)
    note:SetPoint("RIGHT", -12, 0)
    note:SetJustifyH("LEFT")
    note:SetWordWrap(true)

    local scroll = CreateFrame("ScrollFrame", nil, dialog)
    scroll:SetPoint("TOPLEFT", 12, -70)
    scroll:SetPoint("BOTTOMRIGHT", -12, 40)
    ns.Fill(scroll, 0, 0, 0, 0.55)
    box = CreateFrame("EditBox", "FlightDataRecorderShareBox", scroll)
    box:SetMultiLine(true)
    box:SetAutoFocus(false)
    box:SetFontObject("GameFontHighlightSmall")
    box:SetWidth(430)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    scroll:SetScrollChild(box)
    scroll:EnableMouse(true)
    scroll:SetScript("OnMouseDown", function() box:SetFocus() end)

    local function Button(text, width, onClick)
        local button = CreateFrame("Button", nil, dialog)
        button:SetSize(width, 22)
        ns.Fill(button, 0.16, 0.12, 0.08, 1)
        ns.Outline(button, 0.45)
        button.label = button:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        button.label:SetPoint("CENTER")
        button.label:SetText(text)
        button:SetScript("OnClick", onClick)
        return button
    end
    local close = Button("Close", 70, function() dialog:Hide() end)
    close:SetPoint("BOTTOMRIGHT", -12, 10)
    importButton = Button("Import these times", 140, function()
        local added, skipped = ns.ImportRoutes(box:GetText())
        if added == false then
            note:SetText("|cffff6666" .. skipped .. "|r")
            return
        end
        ns.Print(("Imported %d %s; %d you had timed already were kept as they are."):format(added,
            added == 1 and "route" or "routes", skipped))
        dialog:Hide()
    end)
    importButton:SetPoint("RIGHT", close, "LEFT", -8, 0)
    if ns.DPad then ns.DPad.Go(importButton) end
    dialog.importButton = importButton
    -- Export, with a controller: chooses the text when you ask for it.
    dialog.selectAll = Button("Select all", 100, function() box:SetFocus(); box:HighlightText() end)
    dialog.selectAll:SetPoint("RIGHT", close, "LEFT", -8, 0)
end

function ns.ShowExport()
    if not dialog then CreateDialog() end
    local text, count = ns.ExportRoutes()
    local pad = ns.PadHints.PadUI()
    dialog.title:SetText("Export flight times")
    note:SetText(count == 0 and "No routes timed yet: fly a few first."
        or ("%d %s. "):format(count, count == 1 and "route" or "routes")
            .. (pad and "Copying takes a keyboard, which a controller doesn't have: press Select all, then Ctrl+C on the keyboard."
            or "Press Ctrl+C to copy, then paste into a friend's FDR Import."))
    box:SetText(text)
    importButton:Hide()
    dialog.selectAll:SetShown(pad and count > 0 or false)
    dialog:Show()
    if pad then return end      -- choosing the text brings up the on-screen keyboard
    box:SetFocus()
    box:HighlightText()
end

function ns.ShowImport()
    if not dialog then CreateDialog() end
    dialog.title:SetText("Import flight times")
    note:SetText((ns.PadHints.PadUI() and "Pasting takes a keyboard, which a controller doesn't have: paste the text from FDR's Export with Ctrl+V, then press Import."
        or "Paste text from FDR's Export (Ctrl+V), then press Import.") .. " Routes you've timed yourself are kept as they are.")
    box:SetText("")
    importButton:Show()
    dialog.selectAll:Hide()
    dialog:Show()
    box:SetFocus()
end
