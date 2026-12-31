# FDR - Flight Data Recorder

## 0.9.3

- **Controller: scrolling the logbook with the mouse wheel takes the cursor along,** to the nearest route you can see.

## 0.9.2

- **Easier to find in the game's addon list:** it now sits under one heading with the other addons, Bizzal's Forever Toolkit.

## 0.9.1

- **With a controller, it says what needs a keyboard or a mouse, and why:** copying and pasting flight times, and moving the flight bar. The on-screen keyboard no longer opens over Export by itself; **Select all** is there for when you have a keyboard.
- The page with errors for a bug report says the same, and that a screenshot of it helps just as much.

## 0.9.0

- **New: How to use.** One short page with pictures: what FDR times, the countdown to landing, the times at the flight master, and sharing them. New players see it once, the first time they open the logbook. Everyone can open it with **How to use** at the top of the logbook, or `/fdr how`.
- The logbook is solid now, so nothing shows through from behind.
- New file: needs a full restart of the game (not just /reload).

## 0.8.1

- **Your controller's own button names everywhere.** The hint in the logbook still used Xbox names. A PlayStation controller now shows Cross, Circle, Square and Triangle there, and a Nintendo one its own letters.
- Also with the game's controller menus turned off: the names then follow the controller you hold.

## 0.8.0

- **With a controller, tooltips no longer cover the window.** With room beside the window, the tooltip sits there. With no room, as on a handheld, the list stays clear and the line of button hints says **X Details**: X shows the tooltip under or over the row you're on, and keeps showing it as you move. X again puts it away. X keeps its usual job when there is nothing to show.
- **The game's "Equipped" tooltip no longer lies on top of the window** unless you hold Shift or asked for details with X.

## 0.7.0

- **With a controller, a line under the window says what each button does right now,** and changes as you move. The pictures match your controller: Cross and Circle on PlayStation, A and B on Xbox, Nintendo's own letters. They only show while the game's controller cursor is on the window.
- New file: needs a full restart of the game (not just /reload).

## 0.6.3

- **B, A, X and Y no longer stop working after you close a window by touching the screen.** Back on the controller, the closed window still held them.

## 0.6.2

- Chat lines now start with the suite's gold-brown name color, the same as the rest of Bizzal's Forever addons. (it was blue).
- With a controller, B closes the loot window again while one of FlightDataRecorder's windows is open (it used to close FlightDataRecorder's window and leave the loot up).
- Under the hood: a chat line given a number or nothing no longer causes a Lua error.
- Under the hood: the shared controller files (PadClose.lua, DPad.lua) are now the same in every addon of the suite.
- Under the hood: README's "More from this author" list refreshed (handhelds like the Legion Go, current descriptions).
- Under the hood: when something inside the addon goes wrong, the error log keeps every answer the code was giving back (a function returning a gap, like 1, nil, 3, lost the 3).

## 0.6.1

- **Smoother on the flight map:** every tooltip shown while the flight map was open (moving across it shows dozens) made FDR read the whole map and all your routes again. It now reads them once per visit to the flight master, and again only when a route changes.

## 0.6.0

- **The whole logbook works with a controller.** The D-pad moves through it like the rest of the suite: the settings, Import and Export, each route's Forget and the close. The list scrolls by itself as you move near its top or bottom line. A presses, B closes.
- **Clearer rows:** how often you flew a route reads "3 flights" (it was "x3", right beside the x that forgets a route), and that button now says **Forget** (press twice, as before).
- **Plainer notes:** the footer says how a time is worked out ("Each time is the middle of your last 5 flights."), and the hint says which bar you can drag: the flight bar, shown while flying.
- **Beside the flight map,** a place with more than 18 routes ends the list with "+N more in the logbook (/fdr)" instead of cutting it off.

## 0.5.5

- **Its page in the game's Options > AddOns is back:** the game refused to place the page's button (an error at every login), so the page wasn't listed. Fixed.

## 0.5.4

- **The controller cursor does less in the background:** it only looks the window over while a controller is in use, and once a second (not four times) while it stays on one button.

## 0.5.3

- **Errors from other addons cost less:** when another addon fails over and over, this one no longer reads the whole error trace each time to check whether it was to blame.

## 0.5.2

- **The button on the game's Settings page closes that window cleanly.** It now presses the Settings window's own Close button, as you would, instead of closing it from the addon. Closing it from an addon could leave the controller stuck afterwards.

## 0.5.1

- **The controller's Y:** a grayed-out button no longer takes the Y (pressing it did nothing, and the game took the press for its own), and the game's yellow pointer is put away if it stays on screen after a window closes (it held the stick and D-pad until the screen was tapped).

## 0.5.0

- **Y presses Import these times** in the import window, with a controller; the button shows a Y.
- **The controller's D-pad moves through the Share window (the logbook keeps its own D-pad scrolling):** A presses, B closes, and the cursor goes where you look: Up and Down keep to the same column, Left and Right to the same row, and back the way you came returns you.

## 0.4.1

- **Every failure goes in the error log:** when a part of FDR runs into trouble and carries on (the ones it used to catch quietly), that's now noted in the error log too, with which part it was, as well as Lua errors. `/fdr errors` shows them; with your saved data shared, they can be read from either device.

## 0.4.0

- **Found a bug? Copy it:** when FDR hits a Lua error it now notes it (the last 25, repeats counted rather than repeated) and says so in chat once. `/fdr errors` lists them, `/fdr errors copy` opens them ready to copy into a comment on CurseForge or an issue on GitHub, and `/fdr errors clear` empties the log. The game's own error handling is unchanged.

## 0.3.2

- The logbook's footer mentions the D-pad and B only once you use a controller; mouse players see mouse wording.

## 0.3.1

- **InFlight:** with InFlight installed (it draws its own flight bar), FDR turns its own bar off once and says so, so two bars don't count down together. FDR still times every flight and shows the times at the flight master; `/fdr bar` turns its bar back on.

## 0.3.0

- **New: share flight times.** **Export** in the logbook (or `/fdr export`) gives a line of text with every route you've timed, to copy and paste into a friend's FDR, or your own on another computer. **Import** (`/fdr import`) adds the routes you haven't timed yet, so they count down from your first flight instead of starting at REC.
- Routes you've timed yourself are never changed by an import, and your own first flight on a shared route replaces the shared time. Shared times show as "shared" in the logbook and aren't passed on in your own exports.

## 0.2.0

- **One slow flight no longer spoils a route's time.** Each route keeps its last 5 flights, and the countdown uses the middle one, so a flight slowed by lag or a loading screen doesn't replace a good time, and a route the game has changed catches up after a few flights. Landing says the usual time, and says so when a flight was a slow one.
- **An alert 10 seconds before landing:** a sound and a note at the top of the screen, on routes with a recorded time. Untick it in the logbook if you don't want it.
- **Forget one route** from the logbook: press its **x** twice, and the next flight there records it afresh.
- **Settings in the logbook, no typing needed:** the flight bar, the times beside the flight map, the line in chat on landing (now one tick, or `/fdr quiet`) and the alert.
- The flight map's panel stays on screen: it moves to the left of the map when there's no room on the right.
- The logbook remembers where you drag it.
- FDR is listed in Esc > Options > AddOns, and has a key binding to open the logbook (Options > Keybindings > AddOns).
- `/fdr debug` prints the version and key facts to paste into a bug report; a one-time welcome line for new installs.

## 0.1.1

- **The way back is estimated from the way there:** a route flown only in the other direction so far shows that time, marked **~**, beside the flight map and in its tooltip, and the bar counts down from it (still marked REC while this direction is recorded).
- The flight map panel's "nothing recorded" line is shorter, so it is no longer cut off.

## 0.1.0

- First release: times every flight-master flight from take off to landing and remembers each route; a bar counts the next flight on that route down to landing (or records a new route, marked REC); flight times beside the flight map and in its tooltips; the `/fdr` logbook, which the controller's D-pad scrolls and B closes; carries on after a /reload in the air.
