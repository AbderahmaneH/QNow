// Date, time and money formatting. Every time is shown in the BUSINESS
// timezone, whatever the visitor's device is set to: an appointment at the
// salon happens at the salon's local time.

import type { Lang } from './i18n';

export type DateKey = string; // YYYY-MM-DD, a local calendar day

export interface Slot {
  staff_id: string;
  start_at: string;
  end_at: string;
}

function locale(lang: Lang, country?: string | null): string {
  return country ? `${lang}-${country.toUpperCase()}` : lang;
}

// The local calendar day of an instant in a timezone.
export function dateKeyIn(instant: Date | string, timezone: string): DateKey {
  const parts = new Intl.DateTimeFormat('en-CA', {
    timeZone: timezone,
    year: 'numeric',
    month: '2-digit',
    day: '2-digit',
  }).formatToParts(new Date(instant));
  const get = (type: string) => parts.find((p) => p.type === type)?.value ?? '';
  return `${get('year')}-${get('month')}-${get('day')}`;
}

export function addDays(key: DateKey, days: number): DateKey {
  const d = new Date(`${key}T12:00:00Z`);
  d.setUTCDate(d.getUTCDate() + days);
  return d.toISOString().slice(0, 10);
}

export function daysBetween(from: DateKey, to: DateKey): number {
  return Math.round((Date.parse(`${to}T12:00:00Z`) - Date.parse(`${from}T12:00:00Z`)) / 86_400_000);
}

export function formatTime(instant: string, timezone: string, lang: Lang, country?: string | null): string {
  return new Intl.DateTimeFormat(locale(lang, country), {
    timeZone: timezone,
    hour: '2-digit',
    minute: '2-digit',
    hourCycle: 'h23',
    numberingSystem: 'latn',
  }).format(new Date(instant));
}

// A calendar day label ("mar. 27 oct."). Formatted at noon UTC with
// timeZone UTC so the day never shifts, whatever the device timezone.
export function formatDay(
  key: DateKey,
  lang: Lang,
  country?: string | null,
  style: 'short' | 'long' = 'short',
): string {
  return new Intl.DateTimeFormat(locale(lang, country), {
    timeZone: 'UTC',
    weekday: style,
    day: 'numeric',
    month: style,
    numberingSystem: 'latn',
  }).format(new Date(`${key}T12:00:00Z`));
}

export function formatDateTime(instant: string, timezone: string, lang: Lang, country?: string | null): string {
  return `${formatDay(dateKeyIn(instant, timezone), lang, country, 'long')} · ${
    formatTime(instant, timezone, lang, country)
  }`;
}

// Prices are stored in minor units. Whole amounts show without decimals.
export function formatMoney(cents: number, currency: string, lang: Lang, country?: string | null): string {
  return new Intl.NumberFormat(locale(lang, country), {
    style: 'currency',
    currency,
    minimumFractionDigits: cents % 100 === 0 ? 0 : 2,
    maximumFractionDigits: 2,
    numberingSystem: 'latn',
  }).format(cents / 100);
}

export function durationParts(minutes: number): { h: number; m: number } {
  return { h: Math.floor(minutes / 60), m: minutes % 60 };
}

// Slots grouped by local day. With "anyone", one entry per start time (the
// first staff member the server returned, i.e. least busy).
export function groupSlotsByDay(slots: Slot[], timezone: string, onePerTime: boolean): Map<DateKey, Slot[]> {
  const days = new Map<DateKey, Slot[]>();
  const seen = new Set<string>();
  for (const slot of [...slots].sort((a, b) => a.start_at.localeCompare(b.start_at))) {
    if (onePerTime) {
      const time = new Date(slot.start_at).getTime();
      if (seen.has(String(time))) continue;
      seen.add(String(time));
    }
    const key = dateKeyIn(slot.start_at, timezone);
    const list = days.get(key) ?? [];
    list.push(slot);
    days.set(key, list);
  }
  return days;
}

function icsDate(instant: string): string {
  return new Date(instant).toISOString().replace(/[-:]/g, '').replace(/\.\d{3}/, '');
}

function icsEscape(value: string): string {
  return value.replace(/\\/g, '\\\\').replace(/;/g, '\\;').replace(/,/g, '\\,').replace(/\n/g, '\\n');
}

// A calendar file the customer can open in any calendar app.
export function buildIcs(event: {
  uid: string;
  title: string;
  start: string;
  end: string;
  location?: string | null;
  url?: string;
}): string {
  return [
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//booking//EN',
    'CALSCALE:GREGORIAN',
    'BEGIN:VEVENT',
    `UID:${event.uid}`,
    `DTSTAMP:${icsDate(new Date().toISOString())}`,
    `DTSTART:${icsDate(event.start)}`,
    `DTEND:${icsDate(event.end)}`,
    `SUMMARY:${icsEscape(event.title)}`,
    ...(event.location ? [`LOCATION:${icsEscape(event.location)}`] : []),
    ...(event.url ? [`URL:${event.url}`] : []),
    'END:VEVENT',
    'END:VCALENDAR',
    '',
  ].join('\r\n');
}
