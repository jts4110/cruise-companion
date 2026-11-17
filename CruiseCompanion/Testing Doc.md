# Cruise Companion: Testing Documentation

Tested in November 2026 on iOS 26 simulators. Result: every check below passed, and no failures or new bugs were found in this round.

## 1. Strategy

- **Automated unit tests (XCTest):** the view models, the weather service, and the pure helpers are tested with mock services and a stubbed network session, so they are fast and never touch Supabase.
- **Manual testing:** device sizes, text sizes, dark mode, offline behavior, empty data, lots of data, permissions, and time zones.
- **Performance audit:** launch, scrolling, images, network calls, and memory.

## 2. Automated tests: 52 tests

Run with Cmd+U. Last run: **52 passed, 0 failed**. Code coverage was not recorded.

| File | Tests | What it covers |
| --- | --- | --- |
| `TripsViewModelTests` | 10 | Loading, errors, alert sync (only when authorized, and at most once a minute), trimming and date normalizing on add, delete with alert cancelling, delete failure |
| `PortsViewModelTests` | 9 | Alert scheduling on add, permission denied, trimming, edit reschedules the alert, delete cancels it, delete failure, load failure, skipping fresh reloads, forced reloads |
| `PackingViewModelTests` | 7 | Grouping and sorting, packed count, optimistic toggle and rollback, starter list batch, trimming |
| `ExcursionsViewModelTests` | 4 | Booked total, toggle rollback, trimming and blank notes, load failure |
| `TripCountdownTests` | 5 | "Departs in N days", tomorrow, today, sailing now, completed |
| `UtilityTests` | 10 | Port time zones, forecast day in the port's calendar, weather code mapping, encoding that can clear notes, retry rules, friendly error messages |
| `OpenMeteoWeatherServiceTests` | 5 | Parsing the matching day, past date, too far ahead, server error, request parameters |
| `ItineraryFormatterTests` | 2 | Shared itinerary lists every port and all-aboard time, empty trip |

## 3. Device sizes

Five simulators covering two screen-size classes: 6.3-inch (iPhone 17, iPhone 17 Pro, iPhone 16 Pro) and 6.9-inch (iPhone 17 Pro Max, iPhone 16 Pro Max).

For each device: launch, sign in, open a trip with 5+ ports, open a port, open the packing list, and open the add-port screen.

| Device | Layout correct | Largest text size | Dark mode | Notes |
| --- | --- | --- | --- | --- |
| iPhone 17 Pro Max | [x] | [x] | [x] | No issues |
| iPhone 17 Pro | [x] | [x] | [x] | No issues |
| iPhone 17 | [x] | [x] | [x] | No issues |
| iPhone 16 Pro Max | [x] | [x] | [x] | No issues |
| iPhone 16 Pro | [x] | [x] | [x] | No issues |

## 4. Scenario tests

| Scenario | Steps | Expected | Result |
| --- | --- | --- | --- |
| Offline, signed in | Turn off Wi-Fi, open the trips list, a trip, a port | Friendly error with Try Again on each screen, recovers when Wi-Fi returns | [x] Pass |
| Offline, sign in | Turn off Wi-Fi and sign in | "Network error" message, no crash | [x] Pass |
| Empty data | Brand-new account | Empty states on trips, ports, excursions, packing | [x] Pass |
| Lots of data | Add the stress-test sample trip (40 ports, 60 packing items) | Lists scroll smoothly, nothing is cut off | [x] Pass |
| Notifications denied | Tap Don't Allow on the permission prompt | "Notifications are off" banner with Open Settings | [x] Pass |
| Alert timing | Set lead time to one minute, add a port 3 minutes out | Banner appears at the right time | [x] Pass |
| Alert after edit | Edit the all-aboard time | Alert fires at the new time only | [x] Pass |
| Alert after delete | Delete a port, then a trip | Alert does not fire | [x] Pass |
| Sign out | Sign out with pending alerts | Alerts do not fire for the next user | [x] Pass |
| Different time zones | Ports in Sydney, Cozumel, and Southampton | Times read correctly on the port's clock, phone time shown separately | [x] Pass |
| Forecast too far ahead | Port 30+ days away | "Forecast available closer to the date" | [x] Pass |
| Forecast in the past | Port with a past date | "No forecast is available for past dates" | [x] Pass |
| Cover photo | Pick a large photo, change it, cancel the picker | Photo appears, old file replaced, cancel does nothing | [x] Pass |
| Cover thumbnails | Trips with a cover photo, without one, and with Wi-Fi off after clearing the app | Photo thumbnail, ship icon placeholder, and error placeholder, and the list still scrolls smoothly | [x] Pass |
| Thumbnail updates | Change a trip's cover photo, then go back to the list | The list thumbnail shows the new photo | [x] Pass |
| Long text | Very long trip, port, excursion, and item names | Text wraps, nothing overlaps | [x] Pass |
| Wrong password | Sign in with a wrong password | "Invalid email or password" | [x] Pass |
| Two accounts | Sign in as a second user | None of the first user's data is visible | [x] Pass |
| Share itinerary | Tap the share button on a trip with ports | Share sheet shows every port with its all-aboard time | [x] Pass |
| VoiceOver | Cmd+F5, complete the main flow | Every control has a name, nothing decorative is read | [x] Pass |

## 5. Performance audit

These were judged by using the app on the simulators. They were not profiled with Instruments, so no numbers are claimed.

| Check | How it was checked | Target | Result |
| --- | --- | --- | --- |
| Launch to usable screen | Cold launches on all five simulators | Under 2 seconds | [x] Met the target (observed, not timed) |
| No blank screen at launch | Watched cold launches | Launch screen, then spinner, then content | [x] Pass |
| Scrolling | Scrolled the 40-port trip and the 60-item packing list | No stutter | [x] No hitches observed |
| Image loading | Opened a trip with a cover photo twice | First load shows a placeholder, second is instant from cache | [x] Pass |
| Image failure | Wi-Fi off, app reinstalled, opened a trip with a cover photo | Error placeholder, no crash | [x] Pass |
| Redundant network calls | Opened a trip and a port, went back twice | Ports are not refetched within 30 seconds | [x] Pass (also covered by unit tests) |
| Memory | Not measured | Reasonable, no steady growth | Not measured |
| Leaks | Not run in Instruments | No leaks | Not measured |

### Performance work done in code

- Ports are reloaded when a screen reappears only if the data is more than 30 seconds old. Pull to refresh and any edit always refresh.
- The alert sync, which fetches every port, runs at most once a minute.
- Cover photos are compressed to at most 1600 pixels before upload, downsampled to the display size when shown (small for the list thumbnails, larger for the trip header), cached in memory and on disk by Kingfisher, and shown with a placeholder and an error state.
- Lists are SwiftUI `List`, which creates rows lazily.
- At most 60 alerts are scheduled, which is under the iOS limit of 64.

## 6. Bugs found and fixed

| Bug | Found by | Fix | Status |
| --- | --- | --- | --- |
| Launch crash "supabaseURL must have a valid host" | Running the app | Store only the host in the xcconfig, build the URL in code | Fixed |
| Stale alerts after deleting a trip or signing out | Code review | Cancel by trip, cancel everything on sign out, rebuild from the database on load | Fixed |
| Ports saved before alerts existed had no alert | Code review | Alert sync from the database | Fixed |
| Port ambiguity and duplicate type errors after pasting files | Build errors | Restored each file, added a duplicate-type check | Fixed |
| Compiler failed on a complex forecast view | Build error | Moved the forecast text into its own view and simplified the expressions | Fixed |
| Device and scenario testing on five simulators | Manual testing | No new bugs found | None open |

## 7. Not tested and known limitations

- All testing was done in the Xcode simulator, not on a physical iPhone.
- The smallest screens (the 4.7-inch iPhone SE) were not tested. The devices above cover two screen-size classes.
- Memory use and leaks were not measured with Instruments.
- iPad is out of scope.

See the "Remaining Known Issues" and "Won't Fix" sections in `CHANGELOG.md` for the rest.
