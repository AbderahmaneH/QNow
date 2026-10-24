import { describe, expect, it } from 'vitest';
import { addDays, buildIcs, dateKeyIn, daysBetween, formatDay, formatMoney, formatTime, groupSlotsByDay } from './format';

describe('dates in the business timezone', () => {
  it('uses the business calendar day, not the device one', () => {
    // 23:30 UTC on the 12th is already the 13th in Algiers (UTC+1)...
    expect(dateKeyIn('2027-01-12T23:30:00Z', 'Africa/Algiers')).toBe('2027-01-13');
    // ...and still the 12th in New York.
    expect(dateKeyIn('2027-01-12T23:30:00Z', 'America/New_York')).toBe('2027-01-12');
  });

  it('shows the local time across a DST change', () => {
    expect(formatTime('2027-03-27T08:00:00Z', 'Europe/Paris', 'fr')).toBe('09:00');
    expect(formatTime('2027-03-28T07:00:00Z', 'Europe/Paris', 'fr')).toBe('09:00');
    expect(formatTime('2027-03-28T07:00:00Z', 'Africa/Algiers', 'fr')).toBe('08:00');
  });

  it('does calendar arithmetic without timezone drift', () => {
    expect(addDays('2027-03-27', 1)).toBe('2027-03-28');
    expect(addDays('2027-03-28', 1)).toBe('2027-03-29');
    expect(addDays('2027-12-31', 1)).toBe('2028-01-01');
    expect(daysBetween('2027-03-20', '2027-04-03')).toBe(14);
  });

  it('labels days in each language with Latin digits', () => {
    expect(formatDay('2027-01-12', 'en')).toMatch(/12/);
    expect(formatDay('2027-01-12', 'fr', 'DZ')).toMatch(/12/);
    expect(formatDay('2027-01-12', 'ar', 'DZ')).not.toMatch(/[٠-٩]/);
  });
});

describe('groupSlotsByDay', () => {
  const slots = [
    { staff_id: 'b', start_at: '2027-01-12T09:00:00Z', end_at: '2027-01-12T09:30:00Z' },
    { staff_id: 'a', start_at: '2027-01-12T09:00:00Z', end_at: '2027-01-12T09:30:00Z' },
    { staff_id: 'a', start_at: '2027-01-12T23:30:00Z', end_at: '2027-01-13T00:00:00Z' },
  ];

  it('groups by local day', () => {
    const days = groupSlotsByDay(slots, 'Africa/Algiers', false);
    expect([...days.keys()]).toEqual(['2027-01-12', '2027-01-13']);
    expect(days.get('2027-01-12')).toHaveLength(2);
  });

  it('keeps one entry per time for "anyone"', () => {
    const days = groupSlotsByDay(slots, 'Africa/Algiers', true);
    expect(days.get('2027-01-12')).toHaveLength(1);
    expect(days.get('2027-01-12')![0].staff_id).toBe('b');
  });
});

describe('formatMoney', () => {
  it('drops decimals for whole amounts', () => {
    expect(formatMoney(80000, 'DZD', 'fr', 'DZ')).not.toMatch(/,00|\.00/);
    expect(formatMoney(80000, 'DZD', 'fr', 'DZ')).toMatch(/800/);
    expect(formatMoney(3550, 'EUR', 'fr', 'FR')).toMatch(/35,50/);
  });
});

describe('buildIcs', () => {
  it('produces a valid event with escaped text', () => {
    const ics = buildIcs({
      uid: 'a1@booking',
      title: 'Coupe, barbe; Salon',
      start: '2027-01-12T09:30:00Z',
      end: '2027-01-12T10:00:00Z',
      location: 'Alger',
    });
    expect(ics).toContain('DTSTART:20270112T093000Z');
    expect(ics).toContain('DTEND:20270112T100000Z');
    expect(ics).toContain('SUMMARY:Coupe\\, barbe\\; Salon');
    expect(ics.split('\r\n')[0]).toBe('BEGIN:VCALENDAR');
  });
});
