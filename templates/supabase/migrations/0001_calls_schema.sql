-- VoiceForge canonical schema (Phase 1)
-- Run this in your Supabase SQL editor or via the Supabase CLI.
-- Safe to run again: it keeps your rows and locks tables created by an older version.

create table if not exists calls (
  id text primary key,
  twilio_call_sid text unique not null,
  caller_number text not null,
  business_number text not null default '',
  started_at timestamptz default now(),
  ended_at timestamptz,
  duration_seconds integer,
  status text default 'in_progress',
  language text default 'fr',
  metadata jsonb default '{}'::jsonb
);

create table if not exists transcripts (
  id uuid primary key default gen_random_uuid(),
  call_id text references calls(id) on delete cascade,
  role text not null check (role in ('user', 'assistant', 'system')),
  content text not null,
  ts timestamptz default now()
);

create table if not exists leads (
  id uuid primary key default gen_random_uuid(),
  call_id text references calls(id) on delete set null,
  name text,
  phone text,
  email text,
  intent text,
  notes text,
  created_at timestamptz default now()
);

create index if not exists idx_calls_started_at on calls(started_at desc);
create index if not exists idx_transcripts_call_id on transcripts(call_id);
create index if not exists idx_transcripts_ts on transcripts(ts);
create index if not exists idx_leads_phone on leads(phone);
create index if not exists idx_leads_call_id on leads(call_id);

-- Access: these tables hold phone numbers and call transcripts, so only the
-- server may touch them.
--
-- 1. Row Level Security on, with no policies: the public API roles get no rows.
--    service_role bypasses RLS, so the Worker keeps working.
alter table calls enable row level security;
alter table transcripts enable row level security;
alter table leads enable row level security;

-- 2. Explicit grants. Older Supabase projects gave every API role access to new
--    tables; newer ones give none, not even to service_role. State both sides.
revoke all on table calls, transcripts, leads from anon, authenticated;
grant select, insert, update, delete on table calls, transcripts, leads to service_role;
