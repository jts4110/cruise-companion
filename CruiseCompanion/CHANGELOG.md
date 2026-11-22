# Cruise Companion Change Log
 
## Week 4 - Nov 22, 2026 - Final Submission
 
### Completed
- Final bug fixes: cleared all 22 build warnings and one runtime warning.
  - 7 were deprecated iOS 26 MapKit calls (`placemark` and `CLGeocoder`), now replaced with `location`, `address`, `addressRepresentations`, and `MKReverseGeocodingRequest` in port search, nearby places, and the time zone fallback
  - 13 were "call to main actor-isolated initializer in a nonisolated context" warnings caused by default arguments in the view model initializers, fixed by creating each view model's dependencies inside its initializer
  - 2 were "main actor-isolated property referenced from a Sendable closure" warnings in the cover photo button, fixed by passing plain values into the photo picker's label
  - The runtime warning came from the Supabase Auth library about how it emits the saved session at launch. I opted into the library's new behavior (`emitLocalSessionAsInitialSession`) and made the app ignore an expired initial session, so the sign-in screen never flashes for a user whose saved session is being refreshed
- Code cleanup and formatting: removed the debug print from `UserFacingError`, and checked the project for commented-out code, TODO notes, unused files, and unused code
- Removed all debug code, including the debug-only sample data tool and its menu items, after recording the demo
- Added app icon and launch screen (a ship logo on the accent color)
- Recorded the demo video, built around the two stories from my instructor's feedback: the protocol-based architecture that made 52 unit tests with mock services possible, and the all-aboard alert that fires at the right moment in any time zone
### Final State
- All planned features: Implemented (auth, trips with cover photos, ports with time-zone-correct all-aboard alerts, forecasts, excursions, packing list, nearby places, sharing)
- Known bugs: None critical, 6 minor documented (see Remaining Known Issues under Week 3)
- Test coverage: 52 unit tests, plus manual testing on five simulators (iPhone 17 Pro Max, 17 Pro, 17, 16 Pro Max, 16 Pro) and the scenarios in `TESTING.md`
- Code quality: MVVM with a service layer, every service behind a protocol, no credentials in code, and no debug output
- Build health: 0 build warnings, 0 runtime warnings, 0 errors, and all 52 unit tests pass
### Project Statistics
- Total development time: ~[90] hours
- Lines of code: ~[4097]
- Number of screens: 11
- API endpoints used: Supabase (Auth, 4 database tables, 1 Storage bucket), Open-Meteo (1 forecast endpoint), and Apple MapKit (place search, nearby places, and reverse geocoding)
### Reflection
See the final self-assessment below.
 
---
 
## Final Self-Assessment
 
### Project Reflection
 
**1. What was the most challenging part of this project?**
Time zones and keeping alerts correct. An all-aboard time has to be entered and shown on the port's own clock, stored as one moment in time, and fire as an alert at the right instant no matter where the phone is. Then that alert has to stay in sync when a port is edited or deleted, when a whole trip is deleted, and when the user signs out. A close second was configuration: a `//` in an xcconfig file is a comment, so my Supabase URL was silently cut off and the app crashed on launch until I stored only the host.
 
**2. What are you most proud of?**
Getting the time zone handling and the alerts right, and building the app so that all of it is testable. Every service sits behind a protocol, which is what let me write 52 unit tests with mock services for the logic that matters most, like scheduling, rescheduling, and cancelling alerts.
 
**3. What would you do differently if starting over?**
I would write the unit tests alongside each feature instead of at the end, and I would build editing at the same time as creating, since the alert logic depends on both. I would also commit smaller steps and check one file at a time.
 
**4. What did you learn that you didn't expect to learn?**
How much of a feature is edge cases. A date is a different calendar day depending on the time zone, iOS only keeps 64 pending notifications, and Apple deprecated parts of MapKit while I was using them. I also learned that the Swift compiler can fail on an expression that is merely too complicated, and that splitting a view into smaller pieces is the fix.
 
### Technical Growth
 
**5. What iOS concept do you understand much better now?**
MVVM with a service layer and dependency injection. Views only display state, view models hold the logic and state, and services are the only code that touches Supabase, Open-Meteo, MapKit, or notifications. Combined with `async`/`await` and `@Observable`, it made every new screen follow the same pattern.
 
**6. What's one thing you struggled with that now feels easy?**
Connecting a screen to a real backend. Auth, Row Level Security, and the loading, empty, and error states felt like a lot at first. By the time I built excursions, the packing list, and cover photos, each one was the same repeatable pattern: a model, a protocol, a service, a view model with `LoadingState`, and a view.
 
**7. What would you add with another month of development?**
Live ship tracking from an AIS data API behind a protocol like the weather service, a Live Activity or widget for the all-aboard countdown, an offline cache with SwiftData, an iPad layout, JSON parsing from cruise website to auto import intenaries directly into the app and sharing a trip with travel companions.
 
### Honest Assessment
 
**8. On a scale of 1-10, how portfolio-ready is this project?**
8. It is complete, tested, documented, and accessible, and every screen is intentional. What holds it back from a 10 is that I only tested on simulators and never on a physical iPhone, and it has no iPad layout.
 
**9. Would you be proud showing this to someone? Why or why not?**
Yes. It solves a real problem for cruise travelers, it handles the hard parts correctly (time zones, alerts, security with Row Level Security), and the code is organized so someone else could read it. I would be upfront that it was built and tested on simulators.
 
**10. What's the one thing you wish you had more time for?**
Testing on real devices and profiling with Instruments, followed by the ship tracking feature.


## Week 3 - Nov 15, 2026 - Polish
 
### Final Features
- Share itinerary: a share button on each trip sends a plain-text itinerary with every port and its arrival and all-aboard time in that port's own time zone
- Trip countdown on the trips list ("Departs in 12 days", "Sailing now", "Completed")
- Cover photo thumbnails in the trips list, following my instructor's feedback on the Week 2 milestone: each trip row shows its cover photo, with a ship icon placeholder when there is no photo or the image fails to load
- Debug-only sample data tool (Developer items in the account menu) that adds a full demo trip with seven ports, excursions, and a packing list, plus a stress-test trip with 40 ports and 60 packing items, and removes them again
- Nearby places explorer, forecasts, excursions, packing list, and cover photos are all complete, with no placeholder screens or "coming soon" sections left
### Performance
- Removed redundant network calls: a trip's ports reload when a screen reappears only if the data is more than 30 seconds old, and the alert sync that fetches every port runs at most once a minute. Pull to refresh and every edit still refresh immediately.
- Cover photos: compressed to at most 1600 pixels before upload, downsampled to the display size when shown (a small bitmap for the list thumbnails, a larger one for the trip header), cached in memory and on disk by Kingfisher with the original cached once and shared, with a placeholder while loading and an error state if the image fails
- Lists are SwiftUI `List`, which creates rows lazily, and were tested with the stress-test trip
- Alerts are capped at 60 scheduled at a time, under the iOS limit of 64
- Launch, scrolling, image loading, and redundant-call checks passed on every device I tested and are recorded in `TESTING.md`. Memory and leaks were not measured with Instruments.
### Polish
- App icon and launch screen with the ship logo
- Design system: shared spacing, corner radius, button style, and loading, empty, and error rows, with an ocean-blue accent color for light and dark mode
- Pull to refresh on every list, animations when lists and the packing progress change, and haptic feedback on packed and booked toggles and when a cover photo saves
- Accessibility pass: labels on icon-only buttons, decorative icons hidden, rows grouped into single VoiceOver elements, the forecast read as one sentence, packed and booked state announced, headers marked, and fonts that scale with Dynamic Type
- Microcopy: friendly empty states for trips, ports, excursions, and packing, and error messages that always offer a retry when retrying makes sense
### Fixed
- Screens re-fetched the same data every time the user navigated back
- A cover photo that failed to load left an empty gap
- Decorative icons were read aloud by VoiceOver, icon-only buttons had no names, and toggles did not announce their state
- The sign-in logo and cover placeholder ignored the user's text size

### Testing
- Automated: 52 XCTest unit tests that use mock services for the trips, ports, excursions, and packing view models, plus tests for the weather service with a stubbed network session, trip countdown, itinerary formatting, time zone handling, and error messages
- Manual: the device-size, offline, empty data, lots of data, notification, time zone, VoiceOver, and photo scenarios are documented with results in `TESTING.md`
- Devices: iPhone 17 Pro Max, iPhone 17 Pro, iPhone 17, iPhone 16 Pro Max, and iPhone 16 Pro simulators. All checks passed and no new bugs were found.
### Remaining Known Issues
- [ ] Minor: trip dates are stored at local midnight, so viewing a trip from a very different time zone can show the neighboring day
- [ ] Minor: alerts are rebuilt when the trips list loads, so a change made on another device shows up after the next time the app opens
- [ ] Minor: the free-tier Supabase project pauses after about a week of inactivity, which shows as "Network error" on sign in
- [ ] Minor: port and place search use Apple Maps data, so some queries return streets instead of ports, and hours, photos, and reviews are only available through the Details button
- [ ] Minor: cover photos are in a public bucket with unguessable file names (a production app would use signed URLs)
- [ ] Minor: layout was not verified on the smallest 4.7-inch screen (iPhone SE) or on a physical iPhone, only on the simulators listed above
### Won't Fix (Time Constraints)
- iPad support (out of scope)
- Offline cache with SwiftData
- Live ship tracking from an AIS data API
- WeatherKit as an alternate weather provider
---
 
## Milestone Self-Assessment (Week 3: Polish)
 
**1. Week 3 (Polish) goals, from my Pre-Production Plan**
- Consistent colors, typography, and spacing across all screens
- Weather icons mapped to forecast codes
- Pull to refresh and polished empty states on every list
- Animations on state changes
- Unit tests for view models and services using mock services
- Nearby places search at ports, if time allows
- README with setup steps and screenshots, plus final bug and edge-case testing
**2. Goals completed**
All of them. The design system, pull to refresh, empty states, animations, and accessibility pass are in every screen. Weather icons and nearby places were built in Week 1. There are 52 unit tests, the README is written, and the testing is documented in `TESTING.md`. I also added an app icon, a launch screen, and a share-itinerary button.
 
**3. Performance improvements I made**
I stopped screens from re-fetching data every time the user navigated back, throttled the alert sync that fetches every port, and made cover photos cheaper by compressing them before upload, downsampling them when shown, caching them, and showing a placeholder and an error state. Lists use lazy rows. Alerts stay under the iOS limit. The measured results are in `TESTING.md`.
 
**4. Testing I completed**
52 automated unit tests (all passing), plus manual testing on five simulator devices and the scenarios listed in `TESTING.md`: offline, empty data, lots of data (40 ports and 60 packing items), denied notifications, different time zones, VoiceOver, and the largest text size.
 
**5. State of my known issues list**
Five minor issues remain, all documented above. None crashes the app or blocks the main flow. Everything I found that was critical is fixed.
 
**6. Is my app demo-ready? (Yes / Almost / No)**
Yes. A full trip with several ports, forecasts, excursions, a packing list, a cover photo, and an alert can be shown without hitting a bug.
 
**7. What I would add with one more week**
Live ship tracking from an AIS data API behind a protocol like the weather service (my instructor suggested this), a Live Activity or widget for the all-aboard countdown, an offline cache with SwiftData, and an iPad layout.
 
**8. What I am most proud of**
Getting all-aboard times right across time zones. Times are entered and shown on the port's own clock, stored as a single moment, and the alert fires at the right instant no matter where the phone is. I am also proud of the architecture: every service sits behind a protocol, which is what made the 52 unit tests with mock services possible.

## Week 2 - Nov 8, 2026 - Feature Complete
 
### Added
- All-aboard alerts: `NotificationServiceProtocol` and `LocalNotificationService`. One service owns scheduling and cancelling every alert, so alerts cannot drift out of sync with ports.
- An alert fires one hour before a port's all-aboard time. It is scheduled as a countdown, so it fires at the same exact moment no matter what time zone the phone is in, and times already in the past are never scheduled.
- Notification permission is requested the first time a port is saved. If the user says no, Trip Detail shows a "Notifications are off" banner with an Open Settings button. Alert banners also show while the app is open.
- Alerts stay in sync with the data: they are scheduled when a port is saved, rescheduled when a port is edited, and cancelled when a port is deleted, when a trip is deleted, and when the user signs out
- Alert sync on load: each time the trips list loads, the app rebuilds all pending alerts from the database. This restores alerts for ports saved earlier or after signing back in, and keeps only the soonest 60 so it stays under iOS's limit of 64 pending alerts.
- Edit Port screen: name, arrival, all-aboard time (entered on the port's clock), and notes. Port Detail updates right after saving and the forecast reloads when the arrival day changes.
- Excursions on Port Detail: add with title, optional start time (on the port's clock), cost, and notes, a booked toggle, swipe to delete, and a booked-total footer. Includes loading, empty, and error states.
- Packing list on each trip: items grouped by category, packed toggles with a progress bar, add item, swipe to delete, and an "Add Starter List" button. Includes loading, empty, and error states.
- Trip cover photo: choose a photo from the library, it is resized and compressed, uploaded to Supabase Storage (`trip-covers` bucket, with storage policies so users can only write to their own folder), saved on the trip, and shown with Kingfisher caching in Trip Detail
- `CoverPhotoService`, `ExcursionService`, `PackingService`, and `ImageCompressor`, each with its own view model where the screen needs one
### Changed
- `PortServiceProtocol.addPort` returns the saved `Port` (its id identifies its alert), and the protocol gained `fetchAllPorts` and `updatePort`
- `TripServiceProtocol` gained `updateCoverPhotoPath`
- Trips and ports view models now own the notification service, and signing out cancels all alerts
- Port Detail receives the ports view model, so edits show up immediately without leaving the screen
- The delete-port confirmation mentions that the port's alert is deleted too
### Fixed
- Deleting a trip left its ports' alerts scheduled
- Signing out left the previous user's alerts scheduled
- Ports saved before alerts existed never got an alert
- Ports could not be edited, so a wrong time meant deleting and re-adding the port
- Build errors caused by duplicated and swapped files while adding the Week 2 features (a view model pasted into the wrong file, and a missing import for the photo picker). Fixed by restoring each file and moving photo loading out of the view model.
### In Progress
- Cover photo thumbnails in the trips list (nice to have)
### Known Issues
- [ ] Cover photos are stored in a public bucket with unguessable file names. A production app would use a private bucket with signed URLs.
- [ ] Alerts are rebuilt when the trips list loads, so a change made on another device shows up after the next time the app opens
- [ ] iOS keeps only the 64 soonest pending alerts. The app schedules the soonest 60.
- [ ] The free-tier Supabase project pauses after about a week of inactivity, which shows as "Network error" on sign in
- [ ] Place and port search use Apple Maps data. Some queries return streets instead of ports, and hours, photos, and reviews are only available through the Details button, which opens Apple Maps.
- [x] ~~Deleting a trip left its alerts scheduled~~ (Fixed)
- [x] ~~Signing out left alerts scheduled~~ (Fixed)
- [x] ~~Ports saved before alerts existed had no alert~~ (Fixed)
- [x] ~~Ports could not be edited~~ (Fixed)
### Blocked / Needs Help
- None right now
---
 
## Milestone Self-Assessment (Week 2: Feature Complete)
 
**1. Week 2 (Feature Complete) goals, from my Pre-Production Plan**
- All-aboard notifications scheduled when a port is saved, and updated or cancelled when the port is edited or deleted
- Excursions list per port with add, booked toggle, and delete
- Packing list per trip with packed toggles
- Trip cover photo uploaded to Supabase Storage and shown with Kingfisher
- Demo: an all-aboard alert fires on schedule
**2. Goals completed**
All of them. The notification service covers save, edit, delete, trip delete, and sign out, and it rebuilds alerts from the database whenever the trips list loads. Excursions, the packing list, and cover photos are built with loading, empty, and error states.
 
**3. Goals incomplete, and why**
None of the Week 2 deliverables. Trip list thumbnails for the cover photos are a nice-to-have that I did not get to.
 
**4. Most complex feature this week**
Keeping alerts in sync with the data. An alert has to be created, replaced, or removed whenever a port is added, edited, or deleted, or when its whole trip is deleted or the user signs out. Rebuilding every alert from the database each time the trips list loads makes the app self-correcting, and keeping only the soonest 60 stays under iOS's 64-alert limit. The cover photo upload was a close second, because it involves resizing the image, a storage bucket with its own policies, and removing the old file.
 
**5. On track for the next milestone (Yes / Somewhat / No)?**
Yes. All planned features exist, so the next milestone can be polish, bug fixing, and testing.
 
**6. How I'm adjusting**
No scope changes are needed. I will spend the next milestone testing every flow on a trip with several ports, fixing bugs, and improving empty and error states.
 
**7. Biggest risk or blocker right now**
Bugs I have not found yet, especially around time zones and alert timing. I have only tested alerts in the simulator, and I need to test an alert for a port in a different time zone from my own.
 
**8. If I could go back, what would I do differently?**
I would build port editing at the same time as port creation, since the alert logic depends on both, and I would add the sync-from-the-database step from the beginning instead of fixing stale alerts afterward.

## Week 1 - Nov 5, 2026 - Core Features
 
### Added
- Ports: `PortService` (fetch by trip, add, delete) and `PortsViewModel`
- Port search with MapKit (`MapKitPortSearchService`) behind `PortSearchServiceProtocol`. Results are biased toward cruise ports and show the city under each name.
- Time zone handling: each port stores an IANA time zone identifier. If MapKit does not provide one, the app falls back to a reverse-geocode lookup, and if that fails the user picks a zone manually.
- Add Port screen: search, then set arrival and all-aboard times with date pickers that run on the **port's** clock. It shows the all-aboard time in both the port's zone and the phone's zone, and requires all aboard to be after arrival.
- Ports list on Trip Detail, sorted by arrival, with swipe-to-delete confirmation and loading, empty, and error states with retry
- Port Detail screen: map, schedule in port time and phone time, forecast, and notes
- Weather: `OpenMeteoWeatherService` behind `WeatherServiceProtocol`. It handles dates too far ahead ("Forecast available closer to the date"), dates in the past, and network failures with a retry button. Weather codes are mapped to text and SF Symbols.
- Explore map: nearby places (Food & Drink, Sights, Beaches, Shopping) from MapKit points of interest, a "Search this area" button after panning, and a place card with call, website, Apple Maps details, and walking directions
- `UserFacingError` helper so every screen shows the same friendly messages, and a `Date` helper for showing times in a port's time zone

### Changed
- `WeatherServiceProtocol.forecast` now takes a `TimeZone`, because "which day" depends on the port's calendar, not the phone's
- `Trip` and `Port` conform to `Hashable` for navigation, and `Port` has a `portTimeZone` helper
- Port search adds "cruise port" to the query first and falls back to the plain text when nothing is found

### Fixed
- Supabase project paused after several days of inactivity, which showed as "Network error" on sign in (restored from the dashboard)
- `Port.swift` was damaged by a bad paste, causing "Port is ambiguous" compile errors (file restored)

### In Progress
- Packing List is still a placeholder screen
- Editing an existing trip or port (create, read, and delete work)
- Excursions screen (the model and table exist, but there is no UI yet)

### Known Issues
- [ ] The free-tier Supabase project pauses after about a week of inactivity, which shows as "Network error" on sign in
- [ ] Place and port search use Apple Maps data. Some queries return streets instead of ports, and hours, photos, and reviews are only available through the Details button, which opens Apple Maps.
- [ ] Phone calls from the place card cannot be tested in the simulator

### Blocked / Needs Help
- None right now
---
 
## Milestone Self-Assessment (Week 1: Core Features)
 
**1. Week 1 (Core Features) goals, from my Pre-Production Plan**
- PortService with fetch, add, and delete
- Port search with MapKit, including each port's time zone
- Add Port flow with arrival and all-aboard times that are correct in the port's own time zone
- Ports list on the trip, in arrival order
- Open-Meteo forecast for a port, with a fallback message when the date is too far ahead
- Loading, empty, and error states with retry on every screen
**2. Goals completed**
All of the goals above are built and working. I also carried the Open-Meteo weather service over from Week 4 and finished it, and I added a Port Detail map and an Explore map for nearby places.
 
**3. Goals incomplete, and why**
The Packing List is still a placeholder, and trips and ports cannot be edited yet, only created and deleted. I put my time into the time zone and forecast work first, because it was the biggest risk in my plan.
 
**4. Most complex feature this week**
Time zones. A port's arrival and all-aboard times are entered and shown on the port's clock, but stored as a single moment in time. The Add Port screen shows the all-aboard time in both the port's zone and the phone's zone, so it is obvious which is which. The forecast uses the same time zone to pick the correct calendar day.
 
**5. On track for the next milestone (Yes / Somewhat / No)?**
Yes. The all-aboard notification is the next big piece and it depends on the port time zone work, which is done.
 
**6. Biggest risk or blocker right now**
Scheduling the all-aboard notifications correctly. They need to use the port's time zone, stay within iOS's limit on pending notifications, and be rescheduled whenever a port is edited or deleted. Port editing does not exist yet, so I need to build it first.
 
**7. What I would do differently**
I would build the weather service during Week 4 instead of carrying it over, and I would paste and check one file at a time to avoid the mix-ups that cost me debugging time. I would also check that the Supabase project is awake before every test session, since the free tier pauses it.
 
---


## Pre Week 1 - Oct 19, 2026

### Added
- Supabase project with all four tables (trips, ports, excursions, packing_items), foreign keys with cascade deletes, and user_id defaulting to auth.uid()
- Row Level Security enabled on every table, with one policy per table: users can only read and write rows where auth.uid() = user_id
- Development.xcconfig and Production.xcconfig, read through Info.plist by AppConfig (no credentials in Swift code)
- Supabase Swift and Kingfisher added through Swift Package Manager (Kingfisher verified with a test image)
- Models with CodingKeys and "New" insert versions for Trip, Port, Excursion, and PackingItem, plus DailyForecast
- LoadingState<T> enum used for all async screens
- Service protocols for trips, ports, and weather, so services can be swapped or mocked
- Authentication: AuthService (sign up, sign in, sign out, saved-session restore, auth state listener), AuthViewModel, and AuthView with form validation, show/hide password, and friendly error messages
- App routing: signed-out users see the auth screen, signed-in users see their trips
- Trips: TripService (fetch, add, delete against Supabase), TripsViewModel, and TripsListView with loading, empty, and error states, pull-to-refresh, and swipe-to-delete with a confirmation dialog
- AddTripView sheet with validation (name required, return date cannot be before departure)
- TripDetailView showing trip details, with navigation to the port and packing screens
- Account menu with sign out
- Placeholder screens: Add Port and Packing List. Their real features are planned for later weeks.

### Changed
- xcconfig now stores SUPABASE_HOST instead of a full URL, and AppConfig builds the https:// URL in code. // starts a comment in xcconfig files, so a URL stored there was being mangled.
- Kept RLS enabled instead of disabling it, because each user should only see their own data.
- Added view models (AuthViewModel, TripsViewModel) so views only display state, matching the MVVM architecture.
- AuthService exposes currentUserEmail so views do not need to import Supabase.
- Trip now conforms to Hashable so it can be used for navigation.

### Fixed
- Launch crash (supabaseURL must have a valid host) caused by a malformed URL coming from the xcconfig file
- Info.plist values that did not point at the xcconfig variable names

### In Progress
- Open-Meteo weather service
- Add Port and Packing List. They are placeholders only right now

### Blocked / Needs Help
- None right now
33
---

## Milestone Self-Assessment (Week 4: Foundation)

**1. Week 4 goals (from my Pre-Production Plan)**
- AuthService with sign up, sign in, and sign out, and a login screen
- TripService with fetch, add, and delete
- Trips list with loading, empty, and error states
- Add Trip sheet that inserts to Supabase
- RLS verified using two separate accounts

**2. Goals completed**
All of the Week 4 goals above are built. Auth works end to end, and trips can be created, listed, and deleted. I also added the trip detail screen and placeholder port and packing screens so navigation works through the whole app.

**3. Goals incomplete, and why**
The Open-Meteo weather service is not done. I put my time into the Week 4 deliverables first, and I lost a chunk of time to a launch crash caused by the xcconfig URL format, which is now fixed.

**4. On track for Week 5 (Yes / Somewhat / No)?**
Somewhat. Week 5 already covers ports, MapKit search, and time zones, and the weather service is now carried over on top of that.

**5. How I'm adjusting**
I will build the weather service first in Week 5, since the port forecast depends on it. The all-aboard notification work in Week 6 stays protected. If Week 5 slips, the optional could features are cut first.

**6. Biggest risk right now**
All-aboard times being wrong because of time zones, and notifications getting out of sync when ports are edited. Both are planned for Weeks 5 and 6, and my plan stores a time zone identifier per port to handle it. MapKit can return no time zone for a result, so I need a fallback.

---

## Build and Run Notes

- Open CruiseCompanion.xcodeproj in Xcode and run on an iOS simulator.
- Swift packages (Supabase Swift and Kingfisher) resolve automatically through Swift Package Manager. No CocoaPods or Carthage.
- Credentials live in Config/Development.xcconfig and Config/Production.xcconfig, which are included in this zip. They define SUPABASE_HOST, SUPABASE_ANON_KEY, and APP_ENVIRONMENT. The key is Supabase's publishable key, and data is protected by RLS. These files are gitignored and not in the GitHub repository.
- The app connects to my Supabase project. Tap Sign Up to create an account (email confirmation is turned off for development), then add a trip.
