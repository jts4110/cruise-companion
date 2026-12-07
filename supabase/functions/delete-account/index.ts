import { createClient } from "jsr:@supabase/supabase-js@2";

function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { "Content-Type": "application/json" },
  });
}

Deno.serve(async (req) => {
  const admin = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );

  // Only a signed-in user can delete their own account
  const token = (req.headers.get("Authorization") ?? "").replace("Bearer ", "");
  const { data: auth, error: authError } = await admin.auth.getUser(token);
  if (authError || !auth.user) return json({ error: "Not signed in." }, 401);
  const userId = auth.user.id;

  // 1. Hand content added to other people's trips back to those trips' owners
  const { error: prepareError } = await admin.rpc("prepare_account_deletion", { uid: userId });
  if (prepareError) return json({ error: "We couldn’t prepare the deletion. Try again." }, 500);

  // 2. Delete this user's cover photos
  const { data: files } = await admin.storage.from("trip-covers").list(userId, { limit: 1000 });
  if (files && files.length > 0) {
    await admin.storage.from("trip-covers").remove(files.map((file) => `${userId}/${file.name}`));
  }

  // 3. Delete the login. Database rows that belong to this user are removed automatically.
  const { error: deleteError } = await admin.auth.admin.deleteUser(userId);
  if (deleteError) return json({ error: "We couldn’t delete the account. Try again." }, 500);

  return json({ deleted: true });
});
