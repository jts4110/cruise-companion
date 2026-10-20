# Cruise Companion Change Log

## Week 4 - Oct 19, 2026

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
