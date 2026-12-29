# Supabase Setup

## Create a project

1. Sign up: https://supabase.com
2. New project → pick a region close to your Worker (e.g. `us-east-1` for North American callers)
3. Set a strong database password (save it in your password manager)

## Get credentials

Project Settings → API:

- **Project URL** → `SUPABASE_URL`
- **service_role key** → `SUPABASE_SERVICE_ROLE_KEY`

⚠️ **NEVER expose the service_role key to client code.** It bypasses Row Level Security. Use it only in your Cloudflare Worker (server-side).

Supabase now recommends a **secret key** (`sb_secret_...`) instead, and plans to deprecate the service_role key in early 2027. Either one goes in `SUPABASE_SERVICE_ROLE_KEY`: both act as the `service_role` database role, so the same warning applies.

## Run the schema migration

Project → SQL Editor → New query. Paste the SQL from:

```
templates/supabase/migrations/0001_calls_schema.sql
```

Run it. You should see:
- `calls` table
- `transcripts` table
- `leads` table
- 5 indexes
- Row Level Security on for all three tables

## Verify

In Table Editor, you should see all three tables empty. Once your receptionist takes a call, rows will appear.

Then check that the tables are locked:

```sql
select relname, relrowsecurity
from pg_class
where oid in ('public.calls'::regclass, 'public.transcripts'::regclass, 'public.leads'::regclass);
```

`relrowsecurity` must be `true` on all three rows.

## Row Level Security (required)

These tables hold phone numbers and call transcripts. The migration locks them for you:

- **RLS is on, with no policies.** The public API roles (`anon`, `authenticated`) get no rows.
- **Those roles have no grants** on the three tables.
- **`service_role` is granted access and bypasses RLS,** so your Worker keeps working.

Using the service_role key in your Worker does not protect the tables by itself. The project also has a public key, meant for browsers. If RLS is off and `anon` has access to a table, anyone with that key can read and change its rows. Older Supabase projects gave `anon` that access to every new table.

**Set up VoiceForge before this change?** Run the migration file again. It keeps your rows and locks the tables.

**Adding a dashboard later?** Keep RLS on. Grant only what signed-in users need, and add a policy that limits each user to their own rows:

```sql
-- Example: assumes you added an owner_id column that stores the user's id.
grant select on table calls to authenticated;

create policy "owners read their calls"
  on calls for select to authenticated
  using ((select auth.uid()) = owner_id);
```

Running the migration file again removes that `grant`, so run these lines after it.

Phase 2 will include a multi-tenant policy template.

More: [Row Level Security](https://supabase.com/docs/guides/database/postgres/row-level-security) and [Securing your API](https://supabase.com/docs/guides/api/securing-your-api).

## Pricing

- Free tier: 500 MB database, 5 GB bandwidth, generous compute
- Pro: $25/mo for production loads

A receptionist storing call logs and transcripts uses very little storage. Free tier comfortably handles 10K+ calls.

## Troubleshooting

**`permission denied for table calls`:** Either the Worker is using the public key (swap to service_role), or the tables were created without a grant for `service_role`. Newer Supabase projects don't add one automatically. Run the migration file again. Don't fix this by granting access to `anon`.

**`relation "calls" does not exist`:** Migration didn't run. Re-execute the SQL in the SQL editor.

**Slow queries:** Add indexes. The default migration includes indexes on `started_at`, `call_id`, `phone`. If you query by other columns, add more.

**Free tier paused:** Free Supabase projects pause after 7 days of inactivity. Send a request or upgrade if your receptionist is dormant.
