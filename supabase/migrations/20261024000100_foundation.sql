-- =============================================================================
-- Foundation: extensions, schemas, shared types and generic helpers.
--
-- Conventions used by every later migration:
--   * All timestamps are timestamptz (stored in UTC). Wall-clock values such as
--     opening hours are `time` and are interpreted in the business timezone.
--   * Every tenant-owned table has business_id and RLS enabled. anon gets no
--     table access at all; public booking goes through service-role RPCs that
--     the Edge Functions call after validation and rate limiting.
--   * Postgres grants EXECUTE on new functions to PUBLIC, and Supabase grants
--     table/function access to anon/authenticated by default. Every object here
--     revokes those defaults and grants only what it needs.
-- =============================================================================

create extension if not exists btree_gist with schema extensions;
create extension if not exists pgcrypto with schema extensions;

-- Internal helpers live in `private`, which PostgREST does not expose.
create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to authenticated, service_role;

-- -----------------------------------------------------------------------------
-- Enum types
-- -----------------------------------------------------------------------------
create type public.business_type as enum ('barber', 'salon', 'clinic', 'tutor', 'mechanic', 'other');
create type public.member_role as enum ('owner', 'staff');
create type public.appointment_status as enum ('pending', 'confirmed', 'cancelled', 'completed', 'no_show');
create type public.appointment_source as enum ('app', 'public');
create type public.reminder_channel as enum ('sms', 'whatsapp', 'email', 'push', 'none');
create type public.message_status as enum ('queued', 'sending', 'sent', 'delivered', 'failed', 'cancelled');
create type public.message_kind as enum (
  'booking_confirmed',   -- to customer: booking is confirmed
  'booking_received',    -- to customer: request received, business must confirm
  'reminder',            -- to customer: N minutes before
  'rescheduled',         -- to customer: business moved the appointment
  'cancelled',           -- to customer: business cancelled
  'staff_new_booking',   -- push to staff/owner: customer booked online
  'staff_cancelled',     -- push to staff/owner: customer cancelled
  'staff_rescheduled'    -- push to staff/owner: customer rescheduled
);
create type public.subscription_status as enum ('trialing', 'active', 'past_due', 'cancelled', 'expired');

-- -----------------------------------------------------------------------------
-- Validation domains
-- -----------------------------------------------------------------------------
create domain public.e164_phone as text
  check (value ~ '^\+[1-9][0-9]{6,14}$');
create domain public.email_address as text
  check (char_length(value) <= 254 and value ~* '^[^@\s]+@[^@\s]+\.[^@\s]+$');
create domain public.language_code as text
  check (value in ('en', 'fr', 'ar'));
create domain public.currency_code as text
  check (value ~ '^[A-Z]{3}$');
create domain public.country_code as text
  check (value ~ '^[A-Z]{2}$');
create domain public.hex_color as text
  check (value ~ '^#[0-9A-Fa-f]{6}$');

-- Wall-clock range used to stop overlapping opening hours and breaks.
create type private.timerange as range (subtype = time);

-- -----------------------------------------------------------------------------
-- Generic helpers
-- -----------------------------------------------------------------------------
create function private.set_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.updated_at := now();
  return new;
end;
$$;

-- True for IANA names such as 'Africa/Algiers' or 'Europe/Paris'. Offsets and
-- POSIX strings like '+01' are rejected so clients can rely on IANA zone data.
create function private.is_valid_timezone(p_tz text)
returns boolean
language plpgsql
stable
set search_path = ''
as $$
begin
  if p_tz is null or p_tz !~ '^[A-Za-z]+(?:[/_+-][A-Za-z0-9]+)*$' then
    return false;
  end if;
  perform now() at time zone p_tz;
  return true;
exception
  when invalid_parameter_value then
    return false;
end;
$$;

-- Raise a client-facing error. `code` is a stable machine-readable string the
-- apps translate; Postgres errcode P0001 marks it as a business-rule error.
create function private.fail(p_code text, p_detail text default null)
returns void
language plpgsql
set search_path = ''
as $$
begin
  raise exception using message = p_code, detail = coalesce(p_detail, ''), errcode = 'P0001';
end;
$$;

revoke execute on function private.set_updated_at() from public;
revoke execute on function private.is_valid_timezone(text) from public;
revoke execute on function private.fail(text, text) from public;
grant execute on function private.is_valid_timezone(text) to authenticated, service_role;
