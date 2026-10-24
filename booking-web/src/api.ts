// Client for the public-booking and manage-booking Edge Functions.

import type { Slot } from './format';

export type Channel = 'sms' | 'whatsapp' | 'email' | 'none';
export type AppointmentStatus = 'pending' | 'confirmed' | 'cancelled' | 'completed' | 'no_show';

export interface Business {
  id: string;
  slug: string;
  name: string;
  business_type: string;
  description: string | null;
  phone: string | null;
  email: string | null;
  address_line: string | null;
  city: string | null;
  country_code: string;
  timezone: string;
  currency: string;
  default_language: string;
  min_notice_minutes: number;
  max_advance_days: number;
  cancellation_notice_minutes: number;
  accepting_bookings: boolean;
}

export interface Service {
  id: string;
  name: string;
  description: string | null;
  duration_minutes: number;
  price_cents: number;
  deposit_cents: number | null;
  staff_ids: string[];
}

export interface Staff {
  id: string;
  display_name: string;
  bio: string | null;
  color: string | null;
}

export interface BusinessPage {
  business: Business;
  services: Service[];
  staff: Staff[];
  hours: { weekday: number; opens_at: string; closes_at: string }[];
}

export interface AppointmentSummary {
  id: string;
  status: AppointmentStatus;
  start_at: string;
  end_at: string;
  price_cents: number;
  currency: string;
  deposit_cents: number | null;
  customer_confirmed_at: string | null;
  service: { id: string; name: string; duration_minutes: number };
  staff: { id: string; display_name: string };
  customer: { full_name: string; language: string };
  business: {
    name: string;
    slug: string;
    timezone: string;
    country_code: string;
    phone: string | null;
    address_line: string | null;
    city: string | null;
    default_language: string;
    cancellation_notice_minutes: number;
  };
  can_confirm: boolean;
  can_cancel: boolean;
  can_reschedule: boolean;
}

export interface BookingRequest {
  slug: string;
  service_id: string;
  staff_id: string | null;
  start_at: string;
  full_name: string;
  phone?: string;
  email?: string;
  channel: Channel;
  language: string;
  note?: string;
  website?: string;
}

export interface BookingResult {
  appointment: AppointmentSummary;
  manage_token: string;
  manage_url: string;
}

export class ApiError extends Error {
  constructor(readonly status: number, readonly code: string, message: string) {
    super(message);
  }
}

export interface ApiConfig {
  supabaseUrl: string;
  anonKey: string;
  fetchImpl?: typeof fetch;
}

export function createApi(config: ApiConfig) {
  const base = `${config.supabaseUrl.replace(/\/+$/, '')}/functions/v1`;
  const doFetch = config.fetchImpl ?? ((input: RequestInfo | URL, init?: RequestInit) => fetch(input, init));

  async function call<T>(path: string, init: RequestInit & { token?: string; body?: string } = {}): Promise<T> {
    const headers: Record<string, string> = { apikey: config.anonKey };
    if (init.body) headers['content-type'] = 'application/json';
    if (init.token) headers['x-manage-token'] = init.token;
    let res: Response;
    try {
      res = await doFetch(`${base}/${path}`, { ...init, headers });
    } catch {
      throw new ApiError(0, 'network_error', 'Network error');
    }
    const data = await res.json().catch(() => null);
    if (!res.ok) {
      throw new ApiError(res.status, data?.error?.code ?? 'error', data?.error?.message ?? res.statusText);
    }
    return data as T;
  }

  const query = (params: Record<string, string | null | undefined>) =>
    new URLSearchParams(Object.entries(params).filter(([, v]) => v) as [string, string][]).toString();

  return {
    business: (slug: string) => call<BusinessPage>(`public-booking/business/${encodeURIComponent(slug)}`),
    slots: (p: { slug: string; serviceId: string; staffId: string | null; from: string; to: string }) =>
      call<{ slots: Slot[] }>(
        `public-booking/slots?${
          query({ slug: p.slug, service_id: p.serviceId, staff_id: p.staffId, from: p.from, to: p.to })
        }`,
      ).then((r) => r.slots),
    book: (request: BookingRequest) =>
      call<BookingResult>('public-booking/book', { method: 'POST', body: JSON.stringify(request) }),

    appointment: (token: string) => call<AppointmentSummary>('manage-booking', { token }),
    manageSlots: (token: string, from: string, to: string) =>
      call<{ slots: Slot[] }>(`manage-booking/slots?${query({ from, to })}`, { token }).then((r) => r.slots),
    confirm: (token: string) => call<AppointmentSummary>('manage-booking/confirm', { method: 'POST', token }),
    cancel: (token: string, reason?: string) =>
      call<AppointmentSummary>('manage-booking/cancel', { method: 'POST', token, body: JSON.stringify({ reason }) }),
    reschedule: (token: string, startAt: string, staffId: string | null) =>
      call<AppointmentSummary>('manage-booking/reschedule', {
        method: 'POST',
        token,
        body: JSON.stringify({ start_at: startAt, staff_id: staffId }),
      }),
  };
}

export type Api = ReturnType<typeof createApi>;
