# MetroMate Development Phase 1 Report

## 1. Figma connection and inspection

The connected Figma MCP returned page metadata, frame design context, PNG references, and downloadable assets. Early session creation and several exports returned transport errors. Reconnecting and requesting individual frames recovered the relevant designs. A read-only prototype inspection verified the named starts and existing links. The Figma file was preserved.

The Figma flow names are **T1 — Find a route**, **T2 — Plan a budget-friendly journey**, and **T3 — Travel assistance**. The source contains a separate **MetroMate — Start at Splash** flow. The supplied course handout describes the Phase 3 dependency. A separate Phase 3 task document was unavailable, so this report uses the named high-fidelity flows and the file’s wireframe inventory.

## 2. Pages and screens inspected

| Figma page | Evidence inspected |
| --- | --- |
| [03 clickable high-fidelity](https://www.figma.com/design/SdPzfzAY7f6m3GSdsfksEy/HCI-MetroMate-Phase-2?node-id=3394-2) | All 25 app frames, four overlay frames, prototype starts, links, and the presence of the duplicate style guide |
| [Design System](https://www.figma.com/design/SdPzfzAY7f6m3GSdsfksEy/HCI-MetroMate-Phase-2?node-id=3666-750) | Style guide, type scale, palette, dimensions, and component examples |
| [05 Screen States & Feedback](https://www.figma.com/design/SdPzfzAY7f6m3GSdsfksEy/HCI-MetroMate-Phase-2?node-id=3666-574) | All 10 states. The Log out confirmation instance renders the location warning. The prototype’s dedicated Log out overlay supplies the implementation reference. |
| [06 Additional States (Reference)](https://www.figma.com/design/SdPzfzAY7f6m3GSdsfksEy/HCI-MetroMate-Phase-2?node-id=3666-749) | All eight additional states |
| [02 Wireframes](https://www.figma.com/design/SdPzfzAY7f6m3GSdsfksEy/HCI-MetroMate-Phase-2?node-id=0-1) | Frame inventory for context |
| 01 sketches and 04 Design Alternatives | Page names from the file inventory |

The named application frames are 360 × 800 px, with a 411 × 800 px Budget Exception frame. The web version reflows that exception at 360 px and larger widths. The four overlays are 320 px wide in Figma.

## 3. Implemented screens

| Figma names and frame IDs | Classification | Phase 1 status |
| --- | --- | --- |
| splash (3396:4), Onboarding (3414:103), login (3422:162), Sign up (3535:250), home (3399:6) | Entry and shared screens | Rendered. Demo login and sign-up have validation and a recovery or success path. |
| Routes Search (3435:215), Route Results (3464:457), Route Details (3475:156), metro Green Transfer (3491:244), journey details (3510:111), Destination not found (3536:464), Route results — empty (prototype) (3693:563) | T1 and its recovery states | Rendered. Sample route choices, transfer, journey, stop times and alternate paths are navigable. |
| set budget (3527:144), AFFORDABLE ROUTE (3527:194), Budget Fare Detail (3531:205), Budget Exception (3534:380) | T2 | Rendered. The PKR 200 and PKR 50 scenarios, fare breakdown, invalid input, and recovery links work. |
| Travel Assistant (3540:339) | T3 | Rendered. Typing a question opens the loading state and sample response. The details action opens the shared transfer guide. |
| Notifications (3546:407), settings (3545:335), offline routes (3545:336), explore menu (3548:522) | Passenger support | Rendered. Menu and tabs work. Read, save, undo, and cache-clear actions are scoped to the open page session. |
| 20 — Live Bus Map [Optional] (3553:491), admin route management (3550:529), 23 — Driver Trip (Demo) (3578:517), 24 — Driver Trip Active (Demo) (3578:545) | Optional demonstrations | Rendered. The map is schematic, the admin controls open UI previews, and the driver can start and end a sample trip. |

## 4. Feedback and state coverage

| Source | Implemented access |
| --- | --- |
| Route search and assistant loading | Submitting the corresponding form shows a brief, cancellable state. |
| Login and budget validation | Blank or malformed login and invalid budget amounts show the reference message. Search and sign-up also show field-level guidance. |
| Route results empty and destination unknown | The two links below Find routes open the respective Figma paths. The prototype empty-results frame supplies the user-facing empty copy. |
| Saved route success, clear cache, and log out | Route saved and Cache cleared use dismissible notices. The route notice supports Undo. Clear cache and Log out use native confirmation dialogs. |
| Notifications empty, sign-up success, live map offline, driver ended, settings saved, offline routes empty | Triggered by Mark all as read, valid sign-up, opening the map while offline during a running session, End Trip, the settings demo, and clearing cache without a saved route. |
| Server error, session expired, permission denied, admin empty | Reference states can be opened with `#server-error`, `#session-expired`, `#permission`, and `#admin-empty`. JSON loading failure also triggers the error layout. Actual server sessions, location requests, and admin storage are future functionality. |

## 5. Project structure

~~~text
index.html
css/
  styles.css          Tokens and screen styles
  components.css      Shared controls, navigation and feedback
  responsive.css      Compact and desktop layouts
js/
  app.js              Demo state and interactions
  navigation.js       Hash routes and browser history
  components.js       Shared elements and accessible controls
  screens.js          Screen templates and feedback variants
data/
  demo.json           Local transit examples
assets/
  fonts/              Inter, Montserrat, Raleway and licenses
  icons/              Figma SVG exports
  images/             Figma map illustrations
reports/
  screenshots/        Chrome captures
  comparisons/        Figma and Chrome side-by-side figures
  PHASE_1_REPORT.md
README.md
~~~

The screen templates have their own module so history, feedback and low-level components can be reused across the Figma inventory. The app uses relative links and vanilla modules without a build step.

## 6. Design tokens and components

- **Colors.** Figma supplies the olive `#5F6B48`, brand green `#285B16`, soft lime `#D5F59A`, action green `#98E23A`, ink `#121212`, muted text `#585858`, and line `#CBD5E1`. Warning cards use amber text and a pale amber fill. State text accompanies each color signal.
- **Type.** Raleway for headings, Montserrat for body copy and controls, and Inter for navigation and compact labels. Figma’s style guide specifies 18 px section headings, 14 px body and 12 px captions. Several individual screens specify larger titles.
- **Geometry.** Typical content margins are 16 px, primary controls are 48 px high, the destination search entry is 56 px high, and repeated cards use 12 px corners. The bottom tabs use 24 px source icons and add safe-area spacing.
- **Components.** The project reuses primary, secondary and text controls, input labels, route cards, option cards, headers, bottom tabs, loading feedback, validation messages, empty states, toasts and native confirmation dialogs.
- **Assets.** Sixteen local Figma SVG exports and two local PNG map illustrations are used in the app. The schematic path is reconstructed in CSS from the Figma markers and segments. The status dots and onboarding indicators use CSS shapes. Header arrows that were text in Figma remain text. No full Figma screen image is used as app UI.
- **Accessibility choices.** The app corrects the Notifications label spelling, adds labels to icon-only controls, shows keyboard focus, respects reduced motion, and uses native labels, form controls, and dialog focus. The 14 px design body scale differs from the assignment’s 16 px body-text guidance in Section 2.2. A full contrast and assistive-technology audit remains open.

## 7. Navigation

| Flow | Web path |
| --- | --- |
| App entry | Splash → Onboarding → Login → Home. Splash supports tap or timed advance. Login also opens Sign Up and the optional role demonstrations. |
| T1 | Home or Routes tab → Route Search → Route Results → Metro Green Transfer → Journey Details. Recent routes open Route Details and the stop timetable. |
| T2 | Home or Route Search → Set Budget → Route Options → Fare Breakdown. The PKR 50 case opens Budget Help, then offers Change budget and Edit destination. |
| T3 | Home → Explore → Travel Assistant → Metro Green Transfer. The microphone in Home also links to Travel Assistant. |
| Shared | Home, Routes, Notifications, and Settings are persistent tabs on passenger screens. Contextual headers use browser history when available, with an explicit return target on direct entry. |
| Optional | Explore opens the schematic map and offline list. Login leads to Driver or Admin through the role choice and Continue. |

All Figma starting links use local hash navigation in the web app. The two phase-specific route error demos remain separate from the sample search results so they can be reached predictably.

## 8. Figma and app comparisons

The [app screenshot folder](screenshots/) contains 39 app views, four overlay captures, and additional Chrome captures at 320 px and desktop widths. Each figure below places the Figma frame on the left and the Chrome app on the right at 360 × 800. Longer content is available by scrolling inside the app.

| Comparison | Observed differences and reason |
| --- | --- |
| [Home](comparisons/home.png) | The recent-route copy corrects source spelling and time formatting. Spacing comes from a flexible vertical list, and the bottom tab spells out Notifications. |
| [Route Search](comparisons/search.png) | The production HTML puts the two demo links on separate rows below Find routes. This removes the overlap in the reference. Fields and preferences are native keyboard-operable controls. |
| [Route Results](comparisons/results.png) | The status bar sits above the header. The unknown-fare card and disclaimer remain reachable by scrolling. Card heights reflect browser text wrapping and the reference’s absolute positions were translated into a stack. |
| [Set Budget](comparisons/budget.png) | The editable fields follow the reference positions and widths. The form’s labels and notes use HTML line boxes, which change some vertical spacing. |
| [Journey Details](comparisons/journey.png) | The route summary and time cards reflow within the vertical scroll area. Time ranges use consistent punctuation. The journey action opens the schematic map, as wired in the prototype. |
| [Travel Assistant](comparisons/assistant.png) | The typed composer exposes a send button once it contains text. The original microphone position remains visible in the default state. The source answer card is built with a definition list and working route link. |

Other visible adjustments include the reflowed 411 px Budget Exception, matching map artwork with percentage-based markers, separate header/status rows, browser font metrics, and scrolling for content clipped in some source frames.

## 9. Tests and results

- **Visual.** Inspected Chrome captures of all 25 app frames against the exported Figma frames. Adjusted the onboarding spacing, Travel Assistant button width and composer position, result labels, and several secondary screen layouts after comparison.
- **Responsive and asset checks.** Chrome 158 rendered 39 views at 320 × 568, 360 × 800, 390 × 844, 768 × 900, and 1440 × 900. The checks found no page, app, or main-content horizontal overflow, failed image loads, or unnamed interactive controls.
- **T1.** Verified demo login with Enter, route form validation, loading, results, transfer and journey navigation, in-app and browser Back, empty results, unknown destination, and the nearby-stop recovery.
- **T2.** Verified invalid amount, PKR 50 exception, returning to edit, and the PKR 200 flow to the fare breakdown.
- **T3.** Verified opening through Explore, submitting a question, loading, the sample reply, and handoff to the transfer guide. Cancelling a new question preserves the previous reply, and Back returns to Explore.
- **Secondary flows.** Verified sign-up field guidance and success, empty notifications, save/undo, Escape and confirmation on the clear-cache dialog, log out, Driver start/end, the Admin dialog, and static map recovery after restoring connectivity in Chrome.
- **Runtime.** JavaScript syntax checks passed. The final Chrome flow suites recorded no uncaught exceptions, failed assets, or HTTP errors. The app was served locally. GitHub Pages deployment was outside this task.

## 10. Known issues and simulated behavior

- Search data, fares, preferences, assistant responses, time stamps and route tracking are fixtures. Route search always returns the Clock Tower sample on a successful demo search. Budget results show the PKR 200 sample except for the PKR 50 exception. Those values are illustrative.
- Sign-up and login validate demo input formats. They do not check identity or create an account. No password, backend credentials or API key are required.
- Saved routes, notifications, profile feedback and cache actions are in-memory demonstrations. Offline Routes shows sample content and can be previewed during a running session. A fresh offline load will require a service worker and cache strategy.
- Microphone, Admin, and driver controls preview their interfaces. The live-map frame is schematic. Permission denied, session expired and Admin empty have reference routes with production triggers still pending.
- The app displays the Section 7 frontend evidence. A hosted demo, the course video, named team contributions, and a separate Phase 3 traceability mapping are outstanding.

## 11. Recommended Phase 2 work

1. Define the route, stop, transfer, timetable and fare schemas. Implement matching, route comparisons, and verified fare eligibility with fixture tests.
2. Connect budget inputs to fare calculations. Keep the unknown-fare path distinct from confirmed within-budget results.
3. Store favourites and settings in LocalStorage. Add repeatable offline data loading if required by the course demo.
4. Resolve supported assistant questions with local transit data and add explicit handling for unknown requests.
5. Verify Section 5 state parity against the final course documentation, test keyboard and screen-reader flows, and prepare Section 7’s hosted demo evidence.

## 12. Run the application

1. Open a terminal in the project folder.
2. Run `python -m http.server 8765 --bind 127.0.0.1` using a Python 3 installation. Windows users can use `py -3` and macOS or Linux users can use `python3` where applicable.
3. Open [http://127.0.0.1:8765/](http://127.0.0.1:8765/) in Chrome.
4. Choose Student/Staff and enter `24F-0777` to demo the core flows. Sample sign-up accepts `24F-0777` and `03001234567` with any nonempty name.
5. Stop the local server with Ctrl+C.

## 13. CS3014 Project Phase 4 Section 7 coverage

The supplied Word document is the assignment reference. This delivery covers development Phase 1 of the three-phase implementation request.

| Assignment item | Coverage |
| --- | --- |
| 7.1 Screens and navigation | The three named tasks and existing screen inventory are represented as working front-end demonstrations with browser and in-app Back. |
| 7.1 Validation and states | Core forms, loading, empty, exception, feedback and confirmation are demonstrable. Some app-wide reference states wait for production triggers. |
| 7.1 Realistic content | Local JSON supplies sample logs, route cards, stop times, alerts, offline trips and admin routes. Some display text remains in templates. |
| 7.2 Stack | HTML5, CSS3 and vanilla JavaScript. Local JSON fixtures. Static HTTP for local development and relative paths suitable for GitHub Pages. No front-end library, database or backend. |
| 7.3 Feature status | See the table below for the distinction between working UI actions and partly implemented product behavior. |
| 7.4 Figma vs app | Six labeled side-by-side comparisons and a difference table are included. The visible Phase 1 adjustments are intentional. A Phase 5 decision about remaining copy, font sizes, and state parity belongs with the group’s testing. |
| 7.5 Repository and demo | README includes static-server setup and sample login. The available handout has a blank team-contribution table, and the published GitHub repository and group video were outside this task. |
| 7.6 Optional backend | Not built in this frontend phase. |

| Feature | Status | Phase 1 evidence |
| --- | --- | --- |
| Splash, onboarding, navigation | Working, frontend | Launch, reachable screen links, active tabs and Back |
| T1 route finding | Partly, frontend | Sample route search-to-journey flow with errors and empty data branches |
| T2 budget planning | Partly, frontend | Sample budget, fare breakdown, exception and amount validation |
| T3 travel assistance | Partly, frontend | Input, loading, sample reply and route handoff |
| Login and sign-up | Partly, frontend | Format validation and demo continuation |
| Save/undo and settings dialogs | Working UI, frontend | Temporary state changes, feedback and confirmations |
| Offline access, live GPS, admin edits and driver sync | Partly or not built, frontend demos | Representative screens and UI actions. Production operations remain outstanding. |

The assignment’s full submission package and later development phases are outside this handoff.
