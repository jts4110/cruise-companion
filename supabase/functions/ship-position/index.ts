import { createClient } from "jsr:@supabase/supabase-js@2";

const VESSEL_API = "https://api.vesselapi.com/v1";
const CACHE_MINUTES = 30;   // reuse a recent answer instead of spending an API call
const DAILY_LIMIT = 5;      // live lookups per user per day

type Json = Record<string, unknown>;

// Common AIS navigation status codes
const NAV_STATUS: Record<number, string> = {
  0: "Under way using engine",
  1: "At anchor",
  2: "Not under command",
  3: "Restricted maneuverability",
  4: "Constrained by draught",
  5: "Moored",
  6: "Aground",
  7: "Engaged in fishing",
  8: "Under way sailing",
  15: "Not defined",
};

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

// Errors say which step failed, so the app (and the logs) can show it
function fail(message: string, status: number, step: string, upstream?: number) {
  return json({ error: message, step, upstream_status: upstream ?? null }, status);
}

// A friendly message for upstream problems that are not "no data"
function upstreamProblem(status: number): string | null {
  if (status === 401 || status === 403) {
    return "Ship tracking isn’t set up correctly. The app’s developer needs to check the VesselAPI key.";
  }
  if (status === 429) return "Ship tracking has reached its limit for now. Try again later.";
  if (status === 410) return "The ship tracking service has changed and this app needs an update.";
  return null;
}

function num(value: unknown): number | null {
  if (typeof value === "number" && Number.isFinite(value)) return value;
  if (typeof value === "string" && value.trim() !== "" && Number.isFinite(Number(value))) return Number(value);
  return null;
}

function navStatusText(value: unknown): string | null {
  if (typeof value === "number") return NAV_STATUS[value] ?? null;
  if (typeof value === "string" && value.trim() !== "") {
    const code = Number(value);
    return Number.isInteger(code) && NAV_STATUS[code] ? NAV_STATUS[code] : value;
  }
  return null;
}

function epochSeconds(value: unknown): number | null {
  if (typeof value === "number") return Math.floor(value > 1e12 ? value / 1000 : value);
  if (typeof value === "string") {
    const ms = Date.parse(value);
    if (!Number.isNaN(ms)) return Math.floor(ms / 1000);
  }
  return null;
}

async function callVessel(path: string, key: string, label: string) {
  const res = await fetch(`${VESSEL_API}${path}`, { headers: { Authorization: `Bearer ${key}` } });
  const text = await res.text();
  console.log(label, res.status, text.slice(0, 400));
  let body: Json = {};
  try {
    body = JSON.parse(text);
  } catch {
    // not JSON, leave the body empty
  }
  return { status: res.status, ok: res.ok, body };
}

// Tries the name search first, then the newer unified search
async function findVessels(name: string, key: string) {
  const attempts = [
    `/search/vessels?filter.name=${encodeURIComponent(name)}`,
    `/search/vessels?q=${encodeURIComponent(name)}`,
  ];
  let lastStatus = 0;
  for (const path of attempts) {
    const result = await callVessel(path, key, "search");
    lastStatus = result.status;
    if ([401, 403, 410, 429].includes(result.status)) return { vessels: [] as Json[], status: result.status };
    if (!result.ok) continue;
    const list = (result.body.vessels ?? result.body.results ?? result.body.data ?? []) as Json[];
    const withMmsi = list.filter((vessel) => vessel.mmsi);
    if (withMmsi.length > 0) return { vessels: withMmsi, status: result.status };
  }
  return { vessels: [] as Json[], status: lastStatus };
}

async function findPosition(mmsi: string, key: string, satellite: boolean) {
  const sat = satellite ? "&filter.sat=true" : "";
  const result = await callVessel(
    `/vessel/${mmsi}/position?filter.idType=mmsi${sat}`,
    key,
    satellite ? "position-satellite" : "position",
  );
  const raw = (result.body.vessel_position ?? result.body.position ?? result.body) as Json;
  const found = result.ok && raw && num(raw.latitude) !== null && num(raw.longitude) !== null;
  return { status: result.status, position: found ? raw : null };
}

Deno.serve(async (req) => {
  const vesselKey = Deno.env.get("VESSELAPI_KEY");
  if (!vesselKey) return fail("Ship tracking is not configured.", 500, "setup");

  // Satellite lookups are charged by VesselAPI, so they are off unless you turn them on
  const allowSatellite = Deno.env.get("VESSELAPI_ALLOW_SAT") === "true";

  const admin = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );

  // Who is asking? Only signed-in users may look ships up.
  const token = (req.headers.get("Authorization") ?? "").replace("Bearer ", "");
  const { data: auth, error: authError } = await admin.auth.getUser(token);
  if (authError || !auth.user) return fail("Not signed in.", 401, "auth");
  const userId = auth.user.id;

  let shipName = "";
  try {
    shipName = String((await req.json()).name ?? "").trim();
  } catch {
    // handled by the length check below
  }
  if (shipName.length < 3) return fail("Enter a ship name.", 400, "input");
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
  const noPosition = (message: string, step: string, upstream: number) => {
    if (cached) return json({ ...cached.data, cached: true, stale: true });
    return fail(message, 404, step, upstream);
  };

  // Per-user daily limit. Every live lookup counts, because each one spends VesselAPI calls.
  const today = new Date().toISOString().slice(0, 10);
  const { data: usage } = await admin
    .from("ship_lookups")
    .select("count")
    .eq("user_id", userId)
    .eq("day", today)
    .maybeSingle();
  const used = usage?.count ?? 0;
  if (used >= DAILY_LIMIT) {
    return fail("You’ve reached today’s ship lookup limit. Try again tomorrow.", 429, "limit");
  }
  await admin.from("ship_lookups").upsert(
    { user_id: userId, day: today, count: used + 1 },
    { onConflict: "user_id,day" },
  );

  // 1. Find the ship
  const search = await findVessels(shipName, vesselKey);
  const searchProblem = upstreamProblem(search.status);
  if (searchProblem) return fail(searchProblem, 502, "search", search.status);
  if (search.vessels.length === 0) {
    if (search.status === 0 || search.status >= 500) {
      return fail("The ship search service isn’t responding. Try again later.", 502, "search", search.status);
    }
    return fail("We couldn’t find a ship with that name. Check the ship name on your trip.", 404, "search", search.status);
  }

  // Exact name matches first, and no more than three tries
  const candidates = [...search.vessels]
    .sort((a, b) => {
      const exactA = String(a.name ?? "").toLowerCase() === cacheKey ? 1 : 0;
      const exactB = String(b.name ?? "").toLowerCase() === cacheKey ? 1 : 0;
      return exactB - exactA;
    })
    .slice(0, 3);

  // 2. Its latest position
  let chosen: Json | null = null;
  let position: Json | null = null;
  let lastStatus = 0;

  for (const vessel of candidates) {
    const attempt = await findPosition(String(vessel.mmsi), vesselKey, false);
    lastStatus = attempt.status;
    if (attempt.position) {
      chosen = vessel;
      position = attempt.position;
      break;
    }
    if (upstreamProblem(attempt.status)) break;
  }

  // 3. Optional satellite fallback, for ships far from the coast
  if (!position && allowSatellite && !upstreamProblem(lastStatus)) {
    const attempt = await findPosition(String(candidates[0].mmsi), vesselKey, true);
    lastStatus = attempt.status;
    if (attempt.position) {
      chosen = candidates[0];
      position = attempt.position;
    }
  }

  if (!position || !chosen) {
    const problem = upstreamProblem(lastStatus);
    if (problem) return fail(problem, 502, "position", lastStatus);
    return noPosition(
      "We found the ship, but it has no recent position. Ships far from the coast are often out of range of land-based receivers.",
      "position",
      lastStatus,
    );
  }

  const result = {
    name: String(chosen.name ?? shipName),
    mmsi: String(chosen.mmsi),
    latitude: num(position.latitude),
    longitude: num(position.longitude),
    speed_knots: num(position.sog),
    course: num(position.cog) ?? num(position.heading),
    nav_status: navStatusText(position.nav_status ?? position.navigational_status),
    updated_at: epochSeconds(position.timestamp),
  };

  await admin.from("ship_position_cache").upsert({
    query: cacheKey,
    data: result,
    fetched_at: new Date().toISOString(),
  });

  return json(result);
});
