# Cruise Companion Change Log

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
