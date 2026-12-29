-- FDR's own logic against the fake API in wow_stub.lua.

CLOCK = 100000
time = function() return CLOCK end
TAKEN = {}
TakeTaxiNode = function(slot) TAKEN[#TAKEN + 1] = slot end
Enum.FlightPathState = { Current = 0, Reachable = 1, Unreachable = 2 }
BINDINGS = {}
local BOUND_BY = {}      -- each window's own, as in the game
SetOverrideBinding = function(owner, _, key, action) BINDINGS[key], BOUND_BY[key] = action, owner end
ClearOverrideBindings = function(owner)
    for key, by in pairs(BOUND_BY) do if by == owner then BINDINGS[key], BOUND_BY[key] = nil, nil end end
end

local ns = LoadAddon(ADDON_DIR, "FlightDataRecorder")
local function check(cond, what) if not cond then error("CHECK FAILED: " .. what, 2) end; io.write("pass  ", what, "\n") end
local function Tick() for _, fn in ipairs(TICKERS) do fn() end end
local function RunAfters() local list = AFTERS; AFTERS = {}; for _, fn in ipairs(list) do fn() end end
local function Printed() return PRINTED[#PRINTED] or "" end

Fire("ADDON_LOADED", "FlightDataRecorder")
check(FlightDataRecorderDB and ns.db.bar and ns.db.mapPanel and next(ns.db.routes) == nil, "settings start with their defaults")
Fire("PLAYER_LOGIN")
check(#TICKERS == 1, "a ticker watches for take off and landing")

check(ns.Clock(65) == "1:05" and ns.Clock(760) == "12:40" and ns.Clock(3723) == "1:02:03", "times are written as a clock")
check(ns.ShortName("Sentinel Hill, Westfall") == "Sentinel Hill" and ns.ShortName("Ironforge") == "Ironforge", "names lose the zone after the comma")

-- At Sentinel Hill, flying to Stormwind.
TAXI_NODES = {
    { nodeID = 2, name = "Stormwind, Elwynn", slotIndex = 1, state = 1 },
    { nodeID = 10, name = "Sentinel Hill, Westfall", slotIndex = 2, state = 0 },
    { nodeID = 6, name = "Ironforge, Dun Morogh", slotIndex = 3, state = 1 },
}
Fire("TAXIMAP_OPENED")
RunAfters()
check(FlightDataRecorderPanel:IsShown() and FlightDataRecorderPanel.title:GetText() == "Flight times from Sentinel Hill"
    and FlightDataRecorderPanel.lines[1].name:GetText():find("None from here yet", 1, true) ~= nil,
    "at a flight master with nothing recorded, the panel says so")

TakeTaxiNode(1)
check(TAKEN[1] == 1, "the game's TakeTaxiNode still runs")
Tick()
check(not FlightDataRecorderBar:IsShown(), "nothing shows before take off")
Fire("TAXIMAP_CLOSED")
check(not FlightDataRecorderPanel:IsShown(), "the panel closes with the flight map")
ON_TAXI = true
CLOCK = CLOCK + 1
Tick()
check(ns.flight and ns.flight.to == 2 and FlightDataRecorderBar:IsShown(), "taking off starts the flight and shows the bar")
CLOCK = CLOCK + 42
Tick()
check(FlightDataRecorderBar.where:GetText():find("To Stormwind", 1, true) and FlightDataRecorderBar.where:GetText():find("REC", 1, true)
    and FlightDataRecorderBar.clock:GetText() == "0:42", "a new route is recorded, counting up: " .. FlightDataRecorderBar.clock:GetText())
check(ns.db.current and ns.db.current.to == 2, "the flight in the air is saved, in case of a /reload")
CLOCK = CLOCK + 92
ON_TAXI = false
Tick()
local route = ns.Route(10, 2)
check(route and route.time == 134 and route.flown == 1 and route.toName == "Stormwind, Elwynn", "landing records the route: 2:14")
check(not FlightDataRecorderBar:IsShown() and ns.db.current == nil and Printed():find("Flight recorded: Sentinel Hill to Stormwind, 2:14", 1, true),
    "the bar goes and chat says what was recorded: " .. Printed())

-- From Stormwind, the way back is estimated from the way there.
TAXI_NODES[1].state, TAXI_NODES[2].state = 0, 1
Fire("TAXIMAP_OPENED")
RunAfters()
check(FlightDataRecorderPanel.lines[1].name:GetText() == "Sentinel Hill" and FlightDataRecorderPanel.lines[1].time:GetText() == "~2:14"
    and FlightDataRecorderPanel.note:IsShown(), "a route flown only the other way shows that time as an estimate (~)")
TakeTaxiNode(2)
Fire("TAXIMAP_CLOSED")
ON_TAXI = true
Tick()
CLOCK = CLOCK + 14
Tick()
check(FlightDataRecorderBar.clock:GetText() == "~2:00" and FlightDataRecorderBar.where:GetText():find("REC", 1, true),
    "and counts down from it, marked ~, while this way is recorded: " .. FlightDataRecorderBar.clock:GetText())
CLOCK = CLOCK + 116
ON_TAXI = false
Tick()
check(ns.Route(2, 10) and ns.Route(2, 10).time == 130 and ns.Estimate(2, 10) == 130, "landing records this way's own time")
ns.db.routes["2>10"] = nil
TAXI_NODES[1].state, TAXI_NODES[2].state = 1, 0

-- The same route again counts down.
Fire("TAXIMAP_OPENED")
RunAfters()
check(FlightDataRecorderPanel.lines[1].name:GetText() == "Stormwind" and FlightDataRecorderPanel.lines[1].time:GetText() == "2:14",
    "the panel shows the recorded time from here")
GameTooltip.__shown = true
GameTooltipTextLeft1.__text = "Stormwind, Elwynn"
local lines = {}
GameTooltip.AddLine = function(_, text) lines[#lines + 1] = text end
check(ns.AddTooltipTime(GameTooltip) and lines[1] == "Flight time: 2:14", "hovering the destination shows its flight time")
-- 0.6.1: the map and the routes are read once per visit, not per tooltip.
do
    local reads, realNodes = 0, C_TaxiMap.GetAllTaxiNodes
    C_TaxiMap.GetAllTaxiNodes = function(...) reads = reads + 1; return realNodes(...) end
    lines = {}
    for _ = 1, 5 do ns.AddTooltipTime(GameTooltip) end
    check(reads == 0 and #lines == 5 and lines[5] == "Flight time: 2:14", "five more tooltips don't read the flight map again: " .. reads)
    ns.db.routes["10>2"].time = 120
    ns.RoutesChanged()
    lines = {}
    ns.AddTooltipTime(GameTooltip)
    check(reads == 1 and lines[1] == "Flight time: 2:00", "a route changing reads them again: " .. tostring(lines[1]))
    ns.db.routes["10>2"].time = 134
    ns.RoutesChanged()
    Fire("TAXIMAP_CLOSED"); Fire("TAXIMAP_OPENED"); RunAfters()
    reads = 0
    ns.AddTooltipTime(GameTooltip); ns.AddTooltipTime(GameTooltip)
    check(reads == 1, "and a new visit to the flight master reads the map once: " .. reads)
    C_TaxiMap.GetAllTaxiNodes = realNodes
end
GameTooltip.AddLine = nil
TakeTaxiNode(1)
Fire("TAXIMAP_CLOSED")
ON_TAXI = true
Tick()
CLOCK = CLOCK + 34
Tick()
check(FlightDataRecorderBar.clock:GetText() == "1:40" and not FlightDataRecorderBar.where:GetText():find("REC", 1, true),
    "a known route counts down to landing: " .. FlightDataRecorderBar.clock:GetText())

-- A /reload in the air carries on.
local saved = ns.db.current
ns.flight = nil
FlightDataRecorderDB = { routes = ns.db.routes, current = saved, bar = true, mapPanel = true }
-- The old copy stops listening, as a /reload throws it away.
for _, f in ipairs(Frames()) do f.__events = {} end
local ns2 = LoadAddon(ADDON_DIR, "FlightDataRecorder")
TICKERS = {}
Fire("ADDON_LOADED", "FlightDataRecorder")
Fire("PLAYER_LOGIN")
check(ns2.flight and ns2.flight.to == 2 and ns2.flight.started == saved.started, "after a /reload in the air the flight carries on")
CLOCK = CLOCK + 101
ON_TAXI = false
for _, fn in ipairs(TICKERS) do fn() end
check(ns2.Route(10, 2).flown == 2 and ns2.Route(10, 2).time == 134 and ns2.Route(10, 2).lastTime == 135
    and PRINTED[#PRINTED]:find("2:15 (usually 2:14)", 1, true),
    "and is recorded on landing; the usual time is the quicker middle of the last flights: " .. PRINTED[#PRINTED])
ns = ns2

-- Picking a destination but not flying is forgotten; so is a cancelled take off.
Fire("TAXIMAP_OPENED")
TakeTaxiNode(3)
CLOCK = CLOCK + 30
Tick()
ON_TAXI = true
Tick()
check(ns.flight == nil, "a destination picked without taking off is forgotten")
ON_TAXI = false
Tick()
TakeTaxiNode(3)
ON_TAXI = true
Tick()
CLOCK = CLOCK + 2
ON_TAXI = false
Tick()
check(ns.Route(10, 6) == nil, "a take off canceled straight away is not recorded")

-- "How to use": first, once, for a new player (HowTo.lua).
do
    ns.db.howToDue = true
    SlashCmdList.FLIGHTDATARECORDER("")
    local page = ns.howToPage
    check(page and page:IsShown() and not FlightDataRecorderLogbook and not ns.db.howToDue
        or page:IsShown() and not FlightDataRecorderLogbook:IsShown(), "how to use: first, before the logbook")
    check(#ns.HOWTO.steps() == 4 and ns.HOWTO.steps()[2].text:find("counts down", 1, true), "how to use: four steps")
    ns.db.bar, ns.db.mapPanel = false, false
    check(#ns.HOWTO.steps() == 3 and ns.HOWTO.steps()[2].text:find("switched off", 1, true), "how to use: follows the settings")
    ns.db.bar, ns.db.mapPanel = true, true
    local function Close() page.__scripts.OnHide(page) end      -- the game says so when a window closes
    page.done.__scripts.OnClick(page.done)
    Close()
    check(not page:IsShown() and FlightDataRecorderLogbook:IsShown(), "how to use: Got it opens the logbook")
    FlightDataRecorderLogbook.how.__scripts.OnClick(FlightDataRecorderLogbook.how)
    check(page:IsShown() and not FlightDataRecorderLogbook:IsShown(), "how to use: its button brings it back")
    page:Hide()
    Close()
    check(FlightDataRecorderLogbook:IsShown(), "how to use: closed with B, the logbook comes back")
    ns.ToggleLogbook()
end

-- The logbook.
SlashCmdList.FLIGHTDATARECORDER("")
FlightDataRecorderLogbook.__scripts.OnShow(FlightDataRecorderLogbook)
local entries = ns.LogbookEntries()
check(FlightDataRecorderLogbook:IsShown() and entries[1].heading == "Sentinel Hill, Westfall" and entries[2].route.to == 2,
    "/fdr opens the logbook, routes under where they start")
check(BINDINGS.PAD2 and not BINDINGS.PADDUP and not BINDINGS.PADDDOWN,
    "while it is open the controller's B closes it, and the D-pad is left to the cursor")
check(type(FlightDataRecorderLogbook.SmartNavigationCloseHandler) == "function"
    and type(FlightDataRecorderLogbook.SmartNavigationOnSelect) == "function",
    "the shared controller cursor runs the logbook (DPad.Window)")
IN_COMBAT = false
Fire("PLAYER_REGEN_DISABLED")
check(next(BINDINGS) == nil, "a fight hands the controller's buttons back at once")
Fire("PLAYER_REGEN_ENABLED")
check(BINDINGS.PAD2 ~= nil, "and they are borrowed again afterwards")
FlightDataRecorderLogbook:Hide()
FlightDataRecorderLogbook.__scripts.OnHide(FlightDataRecorderLogbook)
check(next(BINDINGS) == nil, "closing it hands them back")

-- Settings.
SlashCmdList.FLIGHTDATARECORDER("bar")
check(ns.db.bar == false, "/fdr bar turns the bar off")
SlashCmdList.FLIGHTDATARECORDER("bar")
SlashCmdList.FLIGHTDATARECORDER("clear")
check(next(ns.db.routes) ~= nil, "/fdr clear asks to be typed twice")
SlashCmdList.FLIGHTDATARECORDER("clear")
check(next(ns.db.routes) == nil, "and then forgets every flight")

-- 0.2.0: the usual time, one slow flight, the alert, forgetting one route,
-- quiet, settings in the logbook, binding, debug.
check(ns.UsualTime({ 134 }) == 134 and ns.UsualTime({ 134, 300 }) == 134 and ns.UsualTime({ 140, 134, 300 }) == 140,
    "the usual time is the middle of the recent flights, the quicker one of two")
local function Fly(fromSlot, toSlot, seconds)
    for _, node in ipairs(TAXI_NODES) do node.state = node.slotIndex == fromSlot and 0 or 1 end
    TakeTaxiNode(toSlot)
    ON_TAXI = true
    Tick()
    CLOCK = CLOCK + seconds
    ON_TAXI = false
    Tick()
end
Fly(2, 1, 134)
Fly(2, 1, 400)
check(ns.Route(10, 2).time == 134 and PRINTED[#PRINTED]:find("a slow one", 1, true),
    "one slow flight (lag, a loading screen) doesn't replace a good time: " .. PRINTED[#PRINTED])
for _ = 1, 6 do Fly(2, 1, 150) end
check(#ns.Route(10, 2).times == 5 and ns.Route(10, 2).time == 150, "only the last 5 flights count, so a changed route catches up")

-- The alert, 10 seconds before landing on a known route.
local sounds, said = SOUNDS, nil
UIErrorsFrame = { AddMessage = function(_, text) said = text end }
for _, node in ipairs(TAXI_NODES) do node.state = node.slotIndex == 2 and 0 or 1 end
TakeTaxiNode(1)
ON_TAXI = true
Tick()
CLOCK = CLOCK + 130
Tick()
check(SOUNDS == sounds and said == nil, "no alert while there's longer to go")
CLOCK = CLOCK + 10
Tick()
check(SOUNDS == sounds + 1 and said == "Landing at Stormwind in 10 seconds", "a sound and a note 10 seconds before landing: " .. tostring(said))
CLOCK = CLOCK + 3
Tick()
check(SOUNDS == sounds + 1, "only once")
ON_TAXI = false
CLOCK = CLOCK + 7
Tick()

-- Quiet.
local printedBefore = #PRINTED
SlashCmdList.FLIGHTDATARECORDER("quiet")
check(ns.db.chat == false, "/fdr quiet turns the landing line off")
printedBefore = #PRINTED
Fly(2, 1, 150)
check(#PRINTED == printedBefore, "and then landing says nothing in chat")
SlashCmdList.FLIGHTDATARECORDER("quiet")

-- An old route saved before 0.2.0 keeps its time.
ns.db.routes["99>98"] = { from = 99, to = 98, fromName = "Old", toName = "Older", time = 77, flown = 3 }
Fire("ADDON_LOADED", "FlightDataRecorder")
check(ns.db.routes["99>98"].times and ns.db.routes["99>98"].times[1] == 77, "routes saved by 0.1 keep their time")

-- The logbook: settings ticks, forgetting one route, its spot.
if not FlightDataRecorderLogbook:IsShown() then SlashCmdList.FLIGHTDATARECORDER("") end
FlightDataRecorderLogbook.__scripts.OnShow(FlightDataRecorderLogbook)
local ticks = ns.LogbookTicks()
check(#ticks == 4, "the logbook has the four settings")
for _, t in ipairs(ticks) do
    if t.key == "alert" then t.__scripts.OnClick(t) end
end
check(ns.db.alert == false, "ticking one in the logbook changes it")
ns.db.alert = true
check(not ns.PressForget("99>98") and ns.db.routes["99>98"], "the x on a route asks first")
check(ns.PressForget("99>98") and ns.db.routes["99>98"] == nil and PRINTED[#PRINTED]:find("Forgot Old to Older", 1, true),
    "and forgets it on the second press")
ns.db.routes["99>98"] = { from = 99, to = 98, fromName = "Old", toName = "Older", time = 77, times = { 77 } }
ns.PressForget("99>98")
CLOCK = CLOCK + 10
RunAfters()
check(not ns.PressForget("99>98") and ns.db.routes["99>98"], "a second press long after the first asks again")

-- The flight map panel goes left of a map near the screen's right edge.
UIParent.GetRight = function() return 1000 end
check(ns.PanelSide({ GetRight = function() return 600 end }) == "right", "the panel sits right of the flight map when there's room")
check(ns.PanelSide({ GetRight = function() return 900 end }) == "left", "and left of it when there isn't")
UIParent.GetRight = nil

check(BINDING_NAME_FDR_LOGBOOK and type(FlightDataRecorder_ToggleLogbook) == "function", "a key binding opens the logbook")
printedBefore = #PRINTED
SlashCmdList.FLIGHTDATARECORDER("debug")
check(PRINTED[printedBefore + 1]:find("version", 1, true), "/fdr debug starts with the version")

-- 0.3.0: sharing flight times.
do
    ns.db.routes = {
        ["10>2"] = { from = 10, to = 2, fromName = "Sentinel Hill, Westfall", toName = "Stormwind, Elwynn", times = { 134 }, time = 134, flown = 1 },
        ["2>6"] = { from = 2, to = 6, fromName = "Stormwind, Elwynn", toName = "Ironforge, Dun Morogh", times = { 300 }, time = 300, flown = 2 },
    }
    local text, count = ns.ExportRoutes()
    check(count == 2 and text == "FDR1;10~2~134~Sentinel Hill, Westfall~Stormwind, Elwynn;2~6~300~Stormwind, Elwynn~Ironforge, Dun Morogh;",
        "Export gives every timed route as one line: " .. text)

    -- A friend who has timed one of them, differently.
    local mine = ns.db.routes
    ns.db.routes = { ["10>2"] = { from = 10, to = 2, fromName = "Sentinel Hill, Westfall", toName = "Stormwind, Elwynn", times = { 140 }, time = 140, flown = 4 } }
    local added, skipped = ns.ImportRoutes("  " .. text .. "\n")
    check(added == 1 and skipped == 1, "Import adds the routes not timed yet and leaves timed ones alone")
    check(ns.Route(10, 2).time == 140 and ns.Route(2, 6).time == 300 and ns.Route(2, 6).imported, "theirs keep their own time")
    check(select(2, ns.ImportRoutes("hello")):find("isn't text from FDR", 1, true), "other text is refused, saying why")
    local again = ns.ImportRoutes(text)
    check(again == 1 and ns.Route(2, 6).time == 300, "importing again refreshes shared times only")
    check(select(2, ns.ExportRoutes()) == 1, "shared times aren't passed on in an export, only your own")

    -- Flying a shared route yourself replaces the shared time.
    TAXI_NODES = {
        { nodeID = 2, name = "Stormwind, Elwynn", slotIndex = 1, state = 0 },
        { nodeID = 6, name = "Ironforge, Dun Morogh", slotIndex = 3, state = 1 },
    }
    ON_TAXI = false
    Tick()
    TakeTaxiNode(3)
    ON_TAXI = true
    Tick()
    check(not FlightDataRecorderBar.where:GetText():find("REC", 1, true), "a shared route counts down instead of starting at REC")
    CLOCK = CLOCK + 280
    ON_TAXI = false
    Tick()
    local route = ns.Route(2, 6)
    check(route.time == 280 and #route.times == 1 and not route.imported and route.flown == 1, "and your own first flight replaces it")

    -- The logbook's buttons and the window.
    SlashCmdList.FLIGHTDATARECORDER("export")
    check(FlightDataRecorderShare:IsShown() and FlightDataRecorderShareBox:GetText():find("^FDR1;"), "/fdr export shows the text to copy")
    SlashCmdList.FLIGHTDATARECORDER("import")
    FlightDataRecorderShareBox:SetText("FDR1;77~78~95~Here~There;")
    FlightDataRecorderShare.importButton.__scripts.OnClick(FlightDataRecorderShare.importButton)
    check(ns.Route(77, 78) and ns.Route(77, 78).time == 95 and PRINTED[#PRINTED]:find("Imported 1 route", 1, true),
        "/fdr import takes pasted text: " .. PRINTED[#PRINTED])
    ns.db.routes = mine
end

-- Controller hints only once a controller is used (or was last used here).
do
    ns.padUsed, ns.db.lastPad = false, nil
    check(not ns.PadUsed(), "with the mouse, no controller hints")
    Fire("GAME_PAD_ACTIVE_CHANGED", true)
    check(ns.PadUsed() and ns.db.lastPad == true, "a controller used: hints show, and it's remembered for next time")
    Fire("GAME_PAD_ACTIVE_CHANGED", false)
    check(ns.PadUsed() and ns.db.lastPad == false, "a mouse click afterwards keeps them this session; next session starts on the mouse")
    ns.padUsed = false
    check(not ns.PadUsed(), "which a new session does")
    if not FlightDataRecorderLogbook:IsShown() then ns.ToggleLogbook() end
    FlightDataRecorderLogbook.__scripts.OnShow(FlightDataRecorderLogbook)
    check(not FlightDataRecorderLogbook.hint:GetText():find("D-pad", 1, true), "the logbook's footer speaks to mouse players: " .. FlightDataRecorderLogbook.hint:GetText())
    ns.padUsed = true
    FlightDataRecorderLogbook.__scripts.OnShow(FlightDataRecorderLogbook)
    check(FlightDataRecorderLogbook.hint:GetText():find("D-pad", 1, true), "and names the D-pad once a controller is used")
    check(FlightDataRecorderLogbook.barHint:GetText() == "Drag the flight bar (shown while flying) to move it.",
        "the hint says which bar can be dragged, and when it shows")
end

-- 0.6.0: the logbook with a controller, and its wording.
do
    local saved = ns.db.routes
    ns.db.routes = {}
    -- 30 routes from one place: a heading, then 30 lines, more than the 16 on screen.
    for i = 1, 30 do
        ns.db.routes["10>" .. (100 + i)] = { from = 10, to = 100 + i, fromName = "Sentinel Hill, Westfall",
            toName = ("Place %02d"):format(i), times = { 60 + i }, time = 60 + i, flown = i == 1 and 1 or 3 }
    end
    if not FlightDataRecorderLogbook:IsShown() then ns.ToggleLogbook() end
    FlightDataRecorderLogbook.__scripts.OnShow(FlightDataRecorderLogbook)
    ns.ScrollLogbook(-100)
    local list = ns.LogbookList
    local first = list.rows[2]
    check(list.rows[1].padSkip and first and first.padList == list and first.padIndex == 2 and list.rows[31].padIndex == 31
        and list.rows[32] == nil, "each route's Forget is in the cursor's list, in order; the heading is passed over")
    check(first.label:GetText() == "Forget", "the forget button says Forget")
    check(first.row.flown:GetText() == "1 flight" and list.rows[3].row.flown:GetText() == "3 flights",
        "how often a route was flown is in words: 1 flight, 3 flights")
    check(ns.FlownText({ imported = true }) == "shared", "a shared time still says shared")
    ns.PressForget(first.row.key)
    check(first.label:GetText() == "Forget?", "pressed once, it asks: Forget?")
    ns.PressForget("10>999")   -- disarm
    check(first.row:IsShown() and not list.rows[17].row:IsShown(), "16 lines show at a time")

    -- The cursor on the bottom line of the screen: the list scrolls on so
    -- two more lines show below it.
    list:Reveal(list.rows[16])
    check(ns.LogbookOffset() == 2 and list.rows[18].row:IsShown() and not first.row:IsShown(),
        "the cursor at the bottom row scrolls the list on")
    list:Reveal(list.rows[10])
    check(ns.LogbookOffset() == 2, "in the middle it stays put")
    list:Reveal(list.rows[3])
    check(ns.LogbookOffset() == 0 and list.rows[1]:IsShown(), "and near the top it scrolls back")
    list:Reveal(list.rows[31])
    check(ns.LogbookOffset() == 15 and list.rows[31].row:IsShown(), "the end of the list never scrolls past the last line")
    local footerText
    for _, f in ipairs(Frames()) do
        local t = rawget(f, "__text")
        if type(t) == "string" and t:find("routes recorded", 1, true) then footerText = t end
    end
    check(footerText == "30 routes recorded. Each time is the middle of your last 5 flights.", "the footer says how a time is worked out: " .. tostring(footerText))
    ns.db.routes = saved
end

-- 0.6.0: more routes than the flight-map panel holds say how many more.
do
    local saved = ns.db.routes
    ns.db.routes = {}
    for i = 1, 21 do
        ns.db.routes["10>" .. (200 + i)] = { from = 10, to = 200 + i, fromName = "Sentinel Hill, Westfall",
            toName = "Spot " .. i, times = { 60 + i }, time = 60 + i, flown = 1 }
    end
    local savedNodes = TAXI_NODES
    TAXI_NODES = { { nodeID = 10, name = "Sentinel Hill, Westfall", slotIndex = 1, state = 0 } }
    ns.db.mapPanel = true
    Fire("TAXIMAP_OPENED")
    RunAfters()
    local lines = FlightDataRecorderPanel.lines
    check(lines[18].name:GetText() == "Spot 18" and lines[19].name:IsShown() and lines[19].name:GetText() == "+3 more in the logbook (/fdr)",
        "the flight-map panel ends with +3 more in the logbook (/fdr)")
    Fire("TAXIMAP_CLOSED")
    ns.db.routes = { ["10>2"] = saved["10>2"] or { from = 10, to = 2, fromName = "Sentinel Hill", toName = "Stormwind", time = 60, times = { 60 } } }
    Fire("TAXIMAP_OPENED")
    RunAfters()
    check(not lines[19].name:IsShown(), "with few routes there's no +more line")
    Fire("TAXIMAP_CLOSED")
    ns.db.routes = saved
    TAXI_NODES = savedNodes
end

-- 0.3.1: with InFlight installed, FDR's bar steps aside once.
do
    for _, f in ipairs(Frames()) do f.__events = {} end
    FlightDataRecorderDB = { routes = {}, bar = true, mapPanel = true, welcomed = true }
    C_AddOns = C_AddOns or {}
    local realLoaded = C_AddOns.IsAddOnLoaded
    C_AddOns.IsAddOnLoaded = function(name) return name == "InFlight" end
    local again = LoadAddon(ADDON_DIR, "FlightDataRecorder")
    Fire("ADDON_LOADED", "FlightDataRecorder"); Fire("PLAYER_LOGIN")
    check(again.db.bar == false and PRINTED[#PRINTED]:find("InFlight is installed", 1, true), "with InFlight, FDR's bar is turned off once, saying so")
    again.db.bar = true
    for _, f in ipairs(Frames()) do f.__events = {} end
    local third = LoadAddon(ADDON_DIR, "FlightDataRecorder")
    Fire("ADDON_LOADED", "FlightDataRecorder"); Fire("PLAYER_LOGIN")
    check(third.db.bar == true, "turned back on, it stays on")
    C_AddOns.IsAddOnLoaded = realLoaded
end

-- ns.Print takes anything (a number, nil), in the suite's chat colour.
do
    local ok = pcall(ns.Print, nil)
    check(ok and PRINTED[#PRINTED] == "|cffd9a066FDR|r: nil", "ns.Print(nil) prints instead of erroring")
    ok = pcall(ns.Print, 5)
    check(ok and PRINTED[#PRINTED] == "|cffd9a066FDR|r: 5", "ns.Print(5) prints the number")
end

-- What a controller can't do is said, with what to do instead.
do
    local was = ns.PadHints.PadUI
    local function Pad(on) ns.PadHints.PadUI = function() return on end end
    Pad(true); ns.ShowExport()
    local share = FlightDataRecorderShare
    check(share.selectAll:IsShown() and not share.importButton:IsShown(), "controller: Export has Select all")
    ns.ShowImport()
    check(not share.selectAll:IsShown() and share.importButton:IsShown(), "and Import has its own button there")
    FlightDataRecorderLogbook.__scripts.OnShow(FlightDataRecorderLogbook)
    check(FlightDataRecorderLogbook.barHint:GetText():find("takes a mouse", 1, true), "controller: moving the bar takes a mouse, it says")
    Pad(false); ns.ShowExport()
    check(not share.selectAll:IsShown(), "mouse: Export as before")
    share:Hide()
    Pad(true); ns.ShowErrorCopy()
    local copy, focus = _G.FlightDataRecorderErrorCopy, 0
    copy.box.SetFocus = function() focus = focus + 1 end
    ns.ShowErrorCopy()
    check(copy.how:GetText():find("takes a keyboard", 1, true) and copy.how:GetText():find("screenshot", 1, true) and focus == 0,
        "controller: the bug report page says copying takes a keyboard, and doesn't open one over itself")
    Pad(false); ns.ShowErrorCopy()
    check(copy.how:GetText():find("Press Ctrl+C", 1, true) and focus == 1, "mouse: the bug report page as before")
    copy:Hide()
    ns.PadHints.PadUI = was
end
