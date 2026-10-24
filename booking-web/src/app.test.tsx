import { cleanup, fireEvent, render, screen, waitFor } from '@testing-library/preact';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import { type Api, ApiError, type AppointmentSummary, type BusinessPage } from './api';
import { App, parseRoute } from './app';
import { addDays, dateKeyIn } from './format';

const TZ = 'Africa/Algiers';
const tomorrow = addDays(dateKeyIn(new Date(), TZ), 1);
const at = (time: string) => new Date(`${tomorrow}T${time}:00+01:00`).toISOString();

const page: BusinessPage = {
  business: {
    id: 'biz-1',
    slug: 'salon-karim',
    name: 'Salon Karim',
    business_type: 'barber',
    description: null,
    phone: '+213550000001',
    email: null,
    address_line: '12 Rue Didouche Mourad',
    city: 'Alger',
    country_code: 'DZ',
    timezone: TZ,
    currency: 'DZD',
    default_language: 'fr',
    min_notice_minutes: 60,
    max_advance_days: 60,
    cancellation_notice_minutes: 120,
    accepting_bookings: true,
  },
  services: [
    { id: 'svc-cut', name: 'Coupe', description: null, duration_minutes: 30, price_cents: 80000, deposit_cents: null, staff_ids: ['st-karim', 'st-amine'] },
    { id: 'svc-beard', name: 'Barbe', description: null, duration_minutes: 15, price_cents: 40000, deposit_cents: null, staff_ids: ['st-amine'] },
  ],
  staff: [
    { id: 'st-karim', display_name: 'Karim', bio: null, color: null },
    { id: 'st-amine', display_name: 'Amine', bio: null, color: null },
  ],
  hours: [],
};

function summary(overrides: Partial<AppointmentSummary> = {}): AppointmentSummary {
  return {
    id: 'appt-1',
    status: 'confirmed',
    start_at: at('10:00'),
    end_at: at('10:30'),
    price_cents: 80000,
    currency: 'DZD',
    deposit_cents: null,
    customer_confirmed_at: null,
    service: { id: 'svc-cut', name: 'Coupe', duration_minutes: 30 },
    staff: { id: 'st-karim', display_name: 'Karim' },
    customer: { full_name: 'Mehdi', language: 'fr' },
    business: {
      name: 'Salon Karim',
      slug: 'salon-karim',
      timezone: TZ,
      country_code: 'DZ',
      phone: '+213550000001',
      address_line: null,
      city: 'Alger',
      default_language: 'fr',
      cancellation_notice_minutes: 120,
    },
    can_confirm: true,
    can_cancel: true,
    can_reschedule: true,
    ...overrides,
  };
}

function fakeApi(overrides: Partial<Api> = {}): Api {
  return {
    business: vi.fn().mockResolvedValue(page),
    slots: vi.fn().mockResolvedValue([
      { staff_id: 'st-karim', start_at: at('10:00'), end_at: at('10:30') },
      { staff_id: 'st-amine', start_at: at('10:00'), end_at: at('10:30') },
      { staff_id: 'st-amine', start_at: at('10:30'), end_at: at('11:00') },
    ]),
    book: vi.fn().mockResolvedValue({ appointment: summary(), manage_token: 'tok_abcdefghijklmnopqrstuvwxyz', manage_url: 'x' }),
    appointment: vi.fn().mockResolvedValue(summary()),
    manageSlots: vi.fn().mockResolvedValue([]),
    confirm: vi.fn().mockResolvedValue(summary({ can_confirm: false, customer_confirmed_at: at('09:00') })),
    cancel: vi.fn().mockResolvedValue(summary({ status: 'cancelled', can_cancel: false, can_reschedule: false, can_confirm: false })),
    reschedule: vi.fn().mockResolvedValue(summary()),
    ...overrides,
  } as Api;
}

beforeEach(() => {
  localStorage.clear();
  localStorage.setItem('booking.lang', 'en');
  globalThis.URL.createObjectURL = vi.fn(() => 'blob:ics');
  globalThis.URL.revokeObjectURL = vi.fn();
});
afterEach(cleanup);

describe('routing', () => {
  it('recognises booking pages, manage links and everything else', () => {
    expect(parseRoute('/salon-karim')).toEqual({ page: 'booking', slug: 'salon-karim' });
    expect(parseRoute('/Salon-Karim/')).toEqual({ page: 'booking', slug: 'salon-karim' });
    expect(parseRoute('/m/tok_abcdefghijklmnopqrstuvwxyz')).toEqual({ page: 'manage', token: 'tok_abcdefghijklmnopqrstuvwxyz' });
    expect(parseRoute('/')).toEqual({ page: 'home' });
    expect(parseRoute('/m/short')).toEqual({ page: 'not_found' });
    expect(parseRoute('/a/b')).toEqual({ page: 'not_found' });
  });
});

describe('booking a service', () => {
  it('goes service → staff → time → details → confirmation', async () => {
    const api = fakeApi();
    render(<App api={api} path='/salon-karim' />);

    fireEvent.click(await screen.findByRole('button', { name: /Coupe/ }));
    fireEvent.click(await screen.findByRole('button', { name: 'Anyone available' }));
    // "Anyone": one 10:00 button even though two people are free then.
    const tens = await screen.findAllByRole('button', { name: '10:00' });
    expect(tens).toHaveLength(1);
    expect(api.slots).toHaveBeenCalledWith(expect.objectContaining({ slug: 'salon-karim', serviceId: 'svc-cut', staffId: null }));
    fireEvent.click(tens[0]);

    fireEvent.input(screen.getByLabelText('Full name'), { target: { value: 'Mehdi' } });
    fireEvent.input(screen.getByLabelText('Phone number'), { target: { value: '0551 23 45 67' } });
    fireEvent.click(screen.getByRole('button', { name: 'Confirm booking' }));

    expect(await screen.findByText('You are booked!')).toBeTruthy();
    expect(api.book).toHaveBeenCalledWith(expect.objectContaining({
      service_id: 'svc-cut',
      staff_id: null,
      start_at: at('10:00'),
      full_name: 'Mehdi',
      phone: '0551 23 45 67',
      channel: 'whatsapp',
      language: 'en',
    }));
    expect(screen.getByRole('link', { name: 'Manage booking' }).getAttribute('href')).toBe('/m/tok_abcdefghijklmnopqrstuvwxyz');
  });

  it('skips the staff step when only one person offers the service', async () => {
    render(<App api={fakeApi()} path='/salon-karim' />);
    fireEvent.click(await screen.findByRole('button', { name: /Barbe/ }));
    expect(await screen.findByText('Choose a time')).toBeTruthy();
  });

  it('asks for a phone number when reminders go by WhatsApp', async () => {
    const api = fakeApi();
    render(<App api={api} path='/salon-karim' />);
    fireEvent.click(await screen.findByRole('button', { name: /Barbe/ }));
    fireEvent.click((await screen.findAllByRole('button', { name: '10:30' }))[0]);
    fireEvent.input(screen.getByLabelText('Full name'), { target: { value: 'Mehdi' } });
    fireEvent.click(screen.getByRole('button', { name: 'Confirm booking' }));
    expect(await screen.findByText(/phone number is needed/)).toBeTruthy();
    expect(api.book).not.toHaveBeenCalled();
  });

  it('sends the customer back to pick another time if the slot was just taken', async () => {
    const api = fakeApi({ book: vi.fn().mockRejectedValue(new ApiError(409, 'slot_unavailable', 'taken')) });
    render(<App api={api} path='/salon-karim' />);
    fireEvent.click(await screen.findByRole('button', { name: /Barbe/ }));
    fireEvent.click((await screen.findAllByRole('button', { name: '10:30' }))[0]);
    fireEvent.input(screen.getByLabelText('Full name'), { target: { value: 'Mehdi' } });
    fireEvent.input(screen.getByLabelText('Phone number'), { target: { value: '0551234567' } });
    fireEvent.click(screen.getByRole('button', { name: 'Confirm booking' }));

    expect(await screen.findByText(/just taken/)).toBeTruthy();
    expect(screen.getByText('Choose a time')).toBeTruthy();
    await waitFor(() => expect(api.slots).toHaveBeenCalledTimes(2));
  });

  it('says so when the business is not taking online bookings', async () => {
    const api = fakeApi({ business: vi.fn().mockResolvedValue({ ...page, business: { ...page.business, accepting_bookings: false } }) });
    render(<App api={api} path='/salon-karim' />);
    expect(await screen.findByText(/not available right now/)).toBeTruthy();
    expect(screen.queryByText('Choose a service')).toBeNull();
  });

  it('shows "page not found" for an unknown business', async () => {
    const api = fakeApi({ business: vi.fn().mockRejectedValue(new ApiError(404, 'business_not_found', '')) });
    render(<App api={api} path='/nobody-here' />);
    expect(await screen.findByText('Page not found')).toBeTruthy();
  });
});

describe('languages', () => {
  it('uses the business language for first-time visitors and switches to right-to-left for Arabic', async () => {
    localStorage.clear();
    render(<App api={fakeApi()} path='/salon-karim' />);
    expect(await screen.findByText('Choisissez une prestation')).toBeTruthy();

    fireEvent.change(screen.getByLabelText('Langue'), { target: { value: 'ar' } });
    expect(await screen.findByText('اختر الخدمة')).toBeTruthy();
    expect(document.documentElement.dir).toBe('rtl');
    expect(localStorage.getItem('booking.lang')).toBe('ar');
  });
});

describe('manage link', () => {
  const token = 'tok_abcdefghijklmnopqrstuvwxyz';

  it('lets the customer confirm attendance', async () => {
    const api = fakeApi();
    render(<App api={api} path={`/m/${token}`} />);
    fireEvent.click(await screen.findByRole('button', { name: 'I will be there' }));
    expect(await screen.findByText(/attendance is confirmed/)).toBeTruthy();
    expect(api.confirm).toHaveBeenCalledWith(token);
  });

  it('lets the customer cancel with a reason, then offers to book again', async () => {
    const api = fakeApi();
    render(<App api={api} path={`/m/${token}`} />);
    fireEvent.click(await screen.findByRole('button', { name: 'Cancel booking' }));
    fireEvent.input(screen.getByLabelText('Reason (optional)'), { target: { value: 'Sick' } });
    fireEvent.click(screen.getByRole('button', { name: 'Yes, cancel it' }));
    expect(await screen.findByText('Your booking is cancelled.')).toBeTruthy();
    expect(api.cancel).toHaveBeenCalledWith(token, 'Sick');
    expect(screen.getByRole('link', { name: 'Book again' }).getAttribute('href')).toBe('/salon-karim');
  });

  it('explains when it is too late to change online', async () => {
    const api = fakeApi({ appointment: vi.fn().mockResolvedValue(summary({ can_cancel: false, can_reschedule: false })) });
    render(<App api={api} path={`/m/${token}`} />);
    expect(await screen.findByText(/too late to change this booking online/)).toBeTruthy();
    expect(screen.queryByRole('button', { name: 'Cancel booking' })).toBeNull();
  });

  it('reports an invalid or expired link', async () => {
    const api = fakeApi({ appointment: vi.fn().mockRejectedValue(new ApiError(404, 'invalid_token', '')) });
    render(<App api={api} path={`/m/${token}`} />);
    expect(await screen.findByText(/not valid or has expired/)).toBeTruthy();
  });
});
