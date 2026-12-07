import { createClient } from "jsr:@supabase/supabase-js@2";

const VESSEL_API = "https://api.vesselapi.com/v1";
const CACHE_MINUTES = 30;   // reuse a recent answer instead of spending an API call
const DAILY_LIMIT = 5;      // live lookups per user per day

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

Deno.serve(async (req) => {
  const vesselKey = Deno.env.get("VESSELAPI_KEY");
  if (!vesselKey) return json({ error: "Ship tracking is not configured." }, 500);

  const admin = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );

  // Who is asking? Only signed-in users may look ships up.
  const token = (req.headers.get("Authorization") ?? "").replace("Bearer ", "");
  const { data: auth, error: authError } = await admin.auth.getUser(token);
  if (authError || !auth.user) return json({ error: "Not signed in." }, 401);
  const userId = auth.user.id;

  let shipName = "";
  try {
    shipName = String((await req.json()).name ?? "").trim();
  } catch {
    // handled by the length check below
  }
  if (shipName.length < 3) return json({ error: "Enter a ship name." }, 400);
  const cacheKey = shipName.toLowerCase();

  // Any saved lookup, however old. Fresh ones are reused, old ones are the last-known fallback.
  const { data: cached } = await admin
    .from("ship_position_cache")
    .select("data, fetched_at")
    .eq("query", cacheKey)
    .maybeSingle();

  if (cached && Date.now() - new Date(cached.fetched_at).getTime() < CACHE_MINUTES * 60_000) {
    return json({ ...cached.data, cached: true });
  }

  // If no live position is available, show the last known one when we have it
  const noPosition = (message: string, status: number) => {
    if (cached) return json({ ...cached.data, cached: true, stale: true });
    return json({ error: message }, status);
  };

  // Per-user daily limit. Only live lookups count.
  const today = new Date().toISOString().slice(0, 10);
  const { data: usage } = await admin
    .from("ship_lookups")
    .select("count")
    .eq("user_id", userId)
    .eq("day", today)
    .maybeSingle();
  const used = usage?.count ?? 0;
  if (used >= DAILY_LIMIT) return json({ error: "You’ve reached today’s ship lookup limit. Try again tomorrow." }, 429);

  const headers = { Authorization: `Bearer ${vesselKey}` };

  // 1. Find the ship
  const searchRes = await fetch(
    `${VESSEL_API}/search/vessels?filter.name=${encodeURIComponent(shipName)}`,
    { headers },
  );
  const searchBody = await searchRes.text();
  console.log("search", searchRes.status, searchBody.slice(0, 500));
  if (!searchRes.ok) return json({ error: "The ship search service isn’t responding. Try again later." }, 502);

  let search: Record<string, unknown> = {};
  try {
    search = JSON.parse(searchBody);
  } catch {
    return json({ error: "The ship search service sent an unexpected answer." }, 502);
  }
  const vessels = ((search.vessels ?? search.results ?? search.data ?? []) as Array<Record<string, unknown>>);
  const vessel =
    vessels.find((v) => String(v.name ?? "").toLowerCase() === cacheKey) ?? vessels[0];
  if (!vessel?.mmsi) {
    return json({ error: "We couldn’t find a ship with that name. Check the ship name on your trip." }, 404);
  }

  // 2. Its latest position
  const posRes = await fetch(
    `${VESSEL_API}/vessel/${vessel.mmsi}/position?filter.idType=mmsi`,
    { headers },
  );
  const posBody = await posRes.text();
  console.log("position", posRes.status, posBody.slice(0, 500));
  const outOfRange =
    "No recent position for this ship. Ships far from the coast are often out of range of land-based receivers.";
  if (!posRes.ok) return noPosition(outOfRange, 404);

  let pos: Record<string, unknown> | undefined;
  try {
    pos = (JSON.parse(posBody) as Record<string, Record<string, unknown>>).vessel_position;
  } catch {
    return json({ error: "The position service sent an unexpected answer." }, 502);
  }
  if (!pos || pos.latitude == null || pos.longitude == null) return noPosition(outOfRange, 404);

  const stamp = pos.timestamp ? Math.floor(new Date(String(pos.timestamp)).getTime() / 1000) : NaN;
  const result = {
    name: String(vessel.name ?? shipName),
    mmsi: String(vessel.mmsi),
    latitude: pos.latitude,
    longitude: pos.longitude,
    speed_knots: pos.sog ?? null,
    course: pos.cog ?? pos.heading ?? null,
    nav_status: pos.nav_status ?? pos.navigational_status ?? null,
    updated_at: Number.isFinite(stamp) ? stamp : Math.floor(Date.now() / 1000),
  };

  await admin.from("ship_lookups").upsert(
    { user_id: userId, day: today, count: used + 1 },
    { onConflict: "user_id,day" },
  );
  await admin.from("ship_position_cache").upsert({
    query: cacheKey,
    data: result,
    fetched_at: new Date().toISOString(),
  });

  return json(result);
});
