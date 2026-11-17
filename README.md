# Cruise Companion

A SwiftUI iPhone app that keeps a whole cruise in one place: trips, ports with all-aboard alerts that are correct in the port's own time zone, forecasts, excursions, a packing list, and cover photos.

Built as a portfolio project.

## Features

- Sign up, sign in, and sign out. Each user only ever sees their own data (Supabase Auth and Row Level Security).
- Trips: create, delete, a cover photo (Supabase Storage and Kingfisher) shown as a thumbnail in the list and a header on the trip, and a countdown on the list.
- Ports: search with MapKit, enter arrival and all-aboard times on the port's own clock, edit, and delete.
- All-aboard alert one hour before the ship leaves. It fires at the right moment in any time zone and stays in sync when ports change, trips are deleted, or the user signs out.
- Port details: map, daily forecast (Open-Meteo), excursions with a booked total, and a map that explores nearby places.
- Packing list grouped by category, with a progress bar and a starter list.
- Pull to refresh, plus loading, empty, and error states with retry on every list.
- Accessibility: VoiceOver labels and grouping, Dynamic Type, and information that never relies on color alone.

## Tech stack

SwiftUI, Observation (`@Observable`), MVVM with a service layer, Supabase (Auth, Postgres, Storage), MapKit, UserNotifications, Open-Meteo, Kingfisher, and XCTest.

## Architecture

~~~
View  ->  ViewModel  ->  Service (behind a protocol)  ->  Supabase / Open-Meteo / MapKit / UserNotifications
~~~

- Views only display state. ViewModels hold state and logic. Only services talk to the outside world.
- Every service sits behind a protocol, so tests use mock services and providers can be swapped later (for example WeatherKit instead of Open-Meteo).
- `LoadingState<T>` models idle, loading, loaded, and error for every async screen.
- One notification service owns scheduling and cancelling, so alerts cannot drift out of sync with the data.

~~~
CruiseCompanion/
  App/          App entry point and routing
  Config/       AppConfig and the .xcconfig files (real ones are gitignored)
  Core/
    Models/     Trip, Port, Excursion, PackingItem, and their "New" insert versions
    Services/   Protocols plus Supabase, Weather, Maps, and Notifications implementations
    UI/         Theme and shared state views
  Features/     Auth, Trips, Ports, Packing (Views and ViewModels)
  Utilities/    Formatting and helpers
CruiseCompanionTests/   Unit tests and mock services
~~~

## Setup

### 1. Requirements

- A Mac with Xcode 26 or later (built and tested on the iOS 26 simulator)
- A free Supabase account

### 2. Get the code

~~~
git clone https://github.com/YOUR-USERNAME/cruise-companion.git
cd cruise-companion
~~~

Open `CruiseCompanion.xcodeproj`. Swift packages (Supabase Swift and Kingfisher) resolve automatically through Swift Package Manager. MapKit is built into iOS.

### 3. Create the Supabase project

Create a new project at supabase.com, then open the SQL Editor and run this:

~~~sql
create table trips (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name text not null,
  ship_name text,
  start_date timestamptz not null,
  end_date timestamptz not null,
  cover_photo_path text,
  created_at timestamptz default now()
);

create table ports (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  trip_id uuid not null references trips(id) on delete cascade,
  name text not null,
  country text,
  latitude double precision not null,
  longitude double precision not null,
  time_zone text not null,
  arrival_at timestamptz not null,
  all_aboard_at timestamptz not null,
  notes text,
  created_at timestamptz default now()
);

create table excursions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  port_id uuid not null references ports(id) on delete cascade,
  title text not null,
  starts_at timestamptz,
  cost double precision,
  is_booked boolean not null default false,
  notes text
);

create table packing_items (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null default auth.uid() references auth.users(id) on delete cascade,
  trip_id uuid not null references trips(id) on delete cascade,
  title text not null,
  category text,
  is_packed boolean not null default false
);

alter table trips enable row level security;
alter table ports enable row level security;
alter table excursions enable row level security;
alter table packing_items enable row level security;

create policy "users manage own trips" on trips for all
  using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "users manage own ports" on ports for all
  using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "users manage own excursions" on excursions for all
  using (auth.uid() = user_id) with check (auth.uid() = user_id);
create policy "users manage own packing items" on packing_items for all
  using (auth.uid() = user_id) with check (auth.uid() = user_id);

-- Cover photos
insert into storage.buckets (id, name, public)
values ('trip-covers', 'trip-covers', true)
on conflict (id) do nothing;

create policy "Users read own trip covers" on storage.objects for select to authenticated
  using (bucket_id = 'trip-covers' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "Users upload own trip covers" on storage.objects for insert to authenticated
  with check (bucket_id = 'trip-covers' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "Users update own trip covers" on storage.objects for update to authenticated
  using (bucket_id = 'trip-covers' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "Users delete own trip covers" on storage.objects for delete to authenticated
  using (bucket_id = 'trip-covers' and (storage.foldername(name))[1] = auth.uid()::text);
~~~

Then go to **Authentication > Providers > Email** and turn **Confirm email** off for development.

### 4. Add your configuration

The real config files are gitignored. Copy the templates and fill them in:

~~~
cp CruiseCompanion/Config/Development.xcconfig.template CruiseCompanion/Config/Development.xcconfig
cp CruiseCompanion/Config/Production.xcconfig.template CruiseCompanion/Config/Production.xcconfig
~~~

Each file has three values:

~~~
SUPABASE_HOST = your-project-ref.supabase.co
SUPABASE_ANON_KEY = your-publishable-key
APP_ENVIRONMENT = development
~~~

- Use the host only, with no `https://`. In `.xcconfig` files `//` starts a comment, so `AppConfig` adds the `https://` in code.
- Use the **publishable (anon)** key from Project Settings > API. Never put the `service_role` or secret key in the app.
- In Xcode, check Project > Info > Configurations: Debug uses `Development`, Release uses `Production`.

### 5. Run

Choose an iPhone simulator and press Run (Cmd+R). Tap **Sign Up**, add a trip, then add ports to it.

If sign in shows "Network error," the free-tier Supabase project may have paused from inactivity. Open the dashboard and restore it.

## Running the tests

Press Cmd+U. There are 52 tests covering the view models, the weather service, and the formatting helpers. They use mock services and a stubbed network session, so they run fast and never touch Supabase. The manual test matrix and performance audit are in [TESTING.md](TESTING.md).

### Sample data (Debug builds only)

In a Debug build, the account menu on the trips screen has **Add sample trip**, **Add stress-test trip** (40 ports, 60 packing items), and **Remove sample data**. These are for demos and for testing screens with lots of data.

## Accessibility

- Icon-only buttons have VoiceOver labels, and decorative images are hidden.
- Rows are grouped so VoiceOver reads one clear sentence per item.
- The forecast, packing progress, and toggles announce their state.
- Text uses system fonts and layouts scroll, so Dynamic Type works up to the largest accessibility size. Logo and placeholder icons scale with it.
- Status is never shown by color alone. Booked and packed items also use an icon and text.

## Known issues

- The free-tier Supabase project pauses after about a week of inactivity.
- Port and place search use Apple Maps data. Some queries return streets instead of ports, and hours, photos, and reviews are only available through the Details button, which opens Apple Maps.
- Trip dates are stored at local midnight, so viewing a trip from a very different time zone can show the neighboring day.
- Cover photos use a public bucket with unguessable file names. A production app would use a private bucket with signed URLs.

## Ideas for later

- Ship tracking from an AIS data API, behind a protocol like the weather service
- WeatherKit as an alternate weather provider
- Offline cache with SwiftData

## Credits

Weather data by [Open-Meteo.com](https://open-meteo.com/) (CC BY 4.0). Maps and place search from Apple MapKit. Backend by Supabase. Image caching by Kingfisher.
