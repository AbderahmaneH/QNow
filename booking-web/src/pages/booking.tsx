import { useEffect, useMemo, useState } from 'preact/hooks';
import { type Api, ApiError, type BookingResult, type BusinessPage, type Channel, type Service } from '../api';
import { SlotPicker } from '../components/slot_picker';
import { Alert, Shell, Spinner } from '../components/shell';
import { AppointmentCard, formatDuration } from '../components/summary';
import { addDays, buildIcs, dateKeyIn, formatMoney, type Slot } from '../format';
import { errorMessage, type Key, useI18n } from '../i18n';

type Step = 'service' | 'staff' | 'time' | 'details' | 'done';
const ANYONE = 'any';
const CHANNELS: Channel[] = ['whatsapp', 'sms', 'email', 'none'];

interface Props {
  api: Api;
  slug: string;
  adoptDefaultLang: (lang: string) => void;
}

export function BookingPage({ api, slug, adoptDefaultLang }: Props) {
  const { lang, t } = useI18n();
  const [page, setPage] = useState<BusinessPage | null>(null);
  const [loadError, setLoadError] = useState<ApiError | null>(null);
  const [step, setStep] = useState<Step>('service');
  const [service, setService] = useState<Service | null>(null);
  const [staffChoice, setStaffChoice] = useState<string>(ANYONE);
  const [slot, setSlot] = useState<Slot | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [reloadKey, setReloadKey] = useState(0);
  const [result, setResult] = useState<BookingResult | null>(null);

  const load = () => {
    setLoadError(null);
    api.business(slug).then((data) => {
      setPage(data);
      adoptDefaultLang(data.business.default_language);
      document.title = data.business.name;
    }).catch((e: unknown) => setLoadError(e instanceof ApiError ? e : new ApiError(0, 'error', String(e))));
  };
  useEffect(load, [slug]);

  if (loadError) {
    return (
      <Shell>
        <section class='card center'>
          {loadError.status === 404
            ? (
              <>
                <h1>{t('not_found_title')}</h1>
                <p class='muted'>{t('not_found_body')}</p>
              </>
            )
            : (
              <>
                <Alert>{errorMessage(lang, loadError.code)}</Alert>
                <button type='button' class='btn' onClick={load}>{t('retry')}</button>
              </>
            )}
        </section>
      </Shell>
    );
  }
  if (!page) {
    return (
      <Shell>
        <Spinner />
      </Shell>
    );
  }

  const business = page.business;
  const staffById = new Map(page.staff.map((s) => [s.id, s]));
  const today = dateKeyIn(new Date(), business.timezone);

  const chooseService = (next: Service) => {
    setService(next);
    setSlot(null);
    setError(null);
    if (next.staff_ids.length > 1) {
      setStep('staff');
    } else {
      setStaffChoice(next.staff_ids[0] ?? ANYONE);
      setStep('time');
    }
  };

  const back = () => {
    setError(null);
    if (step === 'details') setStep('time');
    else if (step === 'time') setStep(service && service.staff_ids.length > 1 ? 'staff' : 'service');
    else setStep('service');
  };

  return (
    <Shell title={business.name}>
      <BusinessHeader page={page} />

      {!business.accepting_bookings
        ? <Alert kind='info'>{t('not_accepting')}</Alert>
        : (
          <>
            {step !== 'service' && step !== 'done' && (
              <button type='button' class='btn btn-ghost back' onClick={back}>
                <span aria-hidden='true' class='flip-rtl'>‹</span> {t('back')}
              </button>
            )}
            {error && <Alert>{error}</Alert>}

            {step === 'service' && (
              <section>
                <h2>{t('step_service')}</h2>
                <ul class='choices'>
                  {page.services.map((s) => (
                    <li key={s.id}>
                      <button type='button' class='choice' onClick={() => chooseService(s)}>
                        <span class='choice-title'>{s.name}</span>
                        <span class='choice-meta'>
                          {formatDuration(s.duration_minutes, t)}
                          {s.price_cents > 0 &&
                            ` · ${formatMoney(s.price_cents, business.currency, lang, business.country_code)}`}
                        </span>
                        {s.description && <span class='choice-desc'>{s.description}</span>}
                      </button>
                    </li>
                  ))}
                </ul>
              </section>
            )}

            {step === 'staff' && service && (
              <section>
                <h2>{t('step_staff')}</h2>
                <ul class='choices'>
                  {[ANYONE, ...service.staff_ids].map((id) => (
                    <li key={id}>
                      <button
                        type='button'
                        class='choice'
                        onClick={() => {
                          setStaffChoice(id);
                          setStep('time');
                        }}
                      >
                        <span class='choice-title'>
                          {id === ANYONE ? t('anyone') : staffById.get(id)?.display_name}
                        </span>
                        {id !== ANYONE && staffById.get(id)?.bio && (
                          <span class='choice-desc'>{staffById.get(id)?.bio}</span>
                        )}
                      </button>
                    </li>
                  ))}
                </ul>
              </section>
            )}

            {step === 'time' && service && (
              <section>
                <h2>{t('step_time')}</h2>
                <p class='muted'>
                  {service.name}
                  {staffChoice !== ANYONE &&
                    ` · ${t('with_staff', { name: staffById.get(staffChoice)?.display_name ?? '' })}`}
                </p>
                <SlotPicker
                  timezone={business.timezone}
                  country={business.country_code}
                  today={today}
                  lastDay={addDays(today, business.max_advance_days)}
                  onePerTime={staffChoice === ANYONE}
                  reloadKey={reloadKey}
                  load={(from, to) =>
                    api.slots({
                      slug,
                      serviceId: service.id,
                      staffId: staffChoice === ANYONE ? null : staffChoice,
                      from,
                      to,
                    })}
                  onPick={(picked) => {
                    setSlot(picked);
                    setError(null);
                    setStep('details');
                  }}
                />
              </section>
            )}

            {step === 'details' && service && slot && (
              <DetailsForm
                api={api}
                slug={slug}
                service={service}
                slot={slot}
                staffChoice={staffChoice}
                page={page}
                onBooked={(booked) => {
                  setResult(booked);
                  setStep('done');
                }}
                onSlotTaken={() => {
                  setError(t('err_slot_unavailable'));
                  setReloadKey((k) => k + 1);
                  setStep('time');
                }}
              />
            )}

            {step === 'done' && result && <Success result={result} page={page} />}
          </>
        )}
    </Shell>
  );
}

function BusinessHeader({ page }: { page: BusinessPage }) {
  const { t } = useI18n();
  const b = page.business;
  const address = [b.address_line, b.city].filter(Boolean).join(', ');
  return (
    <section class='business'>
      <h1>{b.name}</h1>
      {b.description && <p class='muted'>{b.description}</p>}
      <p class='business-contact'>
        {address && <span>{address}</span>}
        {b.phone && (
          <a href={`tel:${b.phone}`} class='link' dir='ltr'>
            {t('call')} {b.phone}
          </a>
        )}
      </p>
    </section>
  );
}

interface DetailsProps {
  api: Api;
  slug: string;
  service: Service;
  slot: Slot;
  staffChoice: string;
  page: BusinessPage;
  onBooked: (result: BookingResult) => void;
  onSlotTaken: () => void;
}

function DetailsForm({ api, slug, service, slot, staffChoice, page, onBooked, onSlotTaken }: DetailsProps) {
  const { lang, t } = useI18n();
  const [fullName, setFullName] = useState('');
  const [phone, setPhone] = useState('');
  const [email, setEmail] = useState('');
  const [channel, setChannel] = useState<Channel>('whatsapp');
  const [note, setNote] = useState('');
  const [website, setWebsite] = useState('');
  const [submitting, setSubmitting] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [fieldErrors, setFieldErrors] = useState<Partial<Record<'fullName' | 'phone' | 'email', Key>>>({});

  const validate = () => {
    const errors: typeof fieldErrors = {};
    if (!fullName.trim()) errors.fullName = 'field_required';
    if ((channel === 'sms' || channel === 'whatsapp') && !phone.trim()) errors.phone = 'err_phone_required';
    if (channel === 'email' && !email.trim()) errors.email = 'err_email_required';
    if (!phone.trim() && !email.trim()) errors.phone = errors.phone ?? 'err_contact_required';
    setFieldErrors(errors);
    return Object.keys(errors).length === 0;
  };

  const submit = async (e: Event) => {
    e.preventDefault();
    if (submitting || !validate()) return;
    setSubmitting(true);
    setError(null);
    try {
      onBooked(
        await api.book({
          slug,
          service_id: service.id,
          // With "anyone", the server books whoever is free at that time.
          staff_id: staffChoice === 'any' ? null : slot.staff_id,
          start_at: slot.start_at,
          full_name: fullName.trim(),
          phone: phone.trim() || undefined,
          email: email.trim() || undefined,
          channel,
          language: lang,
          note: note.trim() || undefined,
          website,
        }),
      );
    } catch (err) {
      const code = err instanceof ApiError ? err.code : undefined;
      if (code === 'slot_unavailable') return onSlotTaken();
      if (code === 'invalid_phone') setFieldErrors({ phone: 'err_invalid_phone' });
      setError(errorMessage(lang, code));
    } finally {
      setSubmitting(false);
    }
  };

  const fieldError = (key: keyof typeof fieldErrors) =>
    fieldErrors[key] && <span class='field-error' id={`${key}-error`}>{t(fieldErrors[key]!)}</span>;

  return (
    <section>
      <h2>{t('step_details')}</h2>
      <AppointmentCard
        serviceName={service.name}
        durationMinutes={service.duration_minutes}
        staffName={staffChoice === 'any' ? null : page.staff.find((s) => s.id === slot.staff_id)?.display_name}
        startAt={slot.start_at}
        timezone={page.business.timezone}
        country={page.business.country_code}
        priceCents={service.price_cents}
        currency={page.business.currency}
        depositCents={service.deposit_cents}
      />
      <form class='form' onSubmit={submit} noValidate>
        <label class='field'>
          <span>{t('full_name')}</span>
          <input
            name='name'
            autoComplete='name'
            value={fullName}
            maxLength={120}
            aria-invalid={Boolean(fieldErrors.fullName)}
            aria-describedby={fieldErrors.fullName ? 'fullName-error' : undefined}
            onInput={(e) => setFullName(e.currentTarget.value)}
          />
          {fieldError('fullName')}
        </label>
        <label class='field'>
          <span>{t('phone')}</span>
          <input
            name='phone'
            type='tel'
            inputMode='tel'
            autoComplete='tel'
            dir='ltr'
            value={phone}
            maxLength={32}
            aria-invalid={Boolean(fieldErrors.phone)}
            aria-describedby={fieldErrors.phone ? 'phone-error' : undefined}
            onInput={(e) => setPhone(e.currentTarget.value)}
          />
          {fieldError('phone')}
        </label>
        <label class='field'>
          <span>{channel === 'email' ? t('email') : t('email_optional')}</span>
          <input
            name='email'
            type='email'
            autoComplete='email'
            dir='ltr'
            value={email}
            maxLength={254}
            aria-invalid={Boolean(fieldErrors.email)}
            aria-describedby={fieldErrors.email ? 'email-error' : undefined}
            onInput={(e) => setEmail(e.currentTarget.value)}
          />
          {fieldError('email')}
        </label>
        <fieldset class='field'>
          <legend>{t('reminders_by')}</legend>
          <div class='segmented'>
            {CHANNELS.map((c) => (
              <label key={c} class={`segment ${channel === c ? 'segment-on' : ''}`}>
                <input
                  type='radio'
                  name='channel'
                  value={c}
                  checked={channel === c}
                  onChange={() => setChannel(c)}
                />
                {t(`channel_${c}` as Key)}
              </label>
            ))}
          </div>
        </fieldset>
        <label class='field'>
          <span>{t('note')}</span>
          <textarea name='note' rows={2} maxLength={1000} value={note} onInput={(e) => setNote(e.currentTarget.value)} />
        </label>
        {/* Honeypot: hidden from people, filled by bots. */}
        <label class='hp' aria-hidden='true'>
          Website
          <input name='website' tabIndex={-1} autoComplete='off' value={website} onInput={(e) => setWebsite(e.currentTarget.value)} />
        </label>
        {error && <Alert>{error}</Alert>}
        <button type='submit' class='btn btn-primary btn-block' disabled={submitting}>
          {submitting ? t('booking') : t('book_button')}
        </button>
      </form>
    </section>
  );
}

function Success({ result, page }: { result: BookingResult; page: BusinessPage }) {
  const { t } = useI18n();
  const appt = result.appointment;
  const pending = appt.status === 'pending';
  const icsUrl = useMemo(() => {
    const ics = buildIcs({
      uid: `${appt.id}@booking`,
      title: `${appt.service.name} · ${page.business.name}`,
      start: appt.start_at,
      end: appt.end_at,
      location: [page.business.address_line, page.business.city].filter(Boolean).join(', '),
      url: result.manage_url,
    });
    return URL.createObjectURL(new Blob([ics], { type: 'text/calendar' }));
  }, [appt.id]);
  useEffect(() => () => URL.revokeObjectURL(icsUrl), [icsUrl]);

  return (
    <section class='success'>
      <div class='success-mark' aria-hidden='true'>✓</div>
      <h2>{pending ? t('success_pending_title') : t('success_confirmed_title')}</h2>
      {pending && <p>{t('success_pending_body', { business: page.business.name })}</p>}
      <AppointmentCard
        serviceName={appt.service.name}
        durationMinutes={appt.service.duration_minutes}
        staffName={appt.staff.display_name}
        startAt={appt.start_at}
        timezone={page.business.timezone}
        country={page.business.country_code}
        priceCents={appt.price_cents}
        currency={appt.currency}
        depositCents={appt.deposit_cents}
      />
      <div class='actions'>
        <a class='btn' href={icsUrl} download='booking.ics'>{t('add_to_calendar')}</a>
        <a class='btn btn-primary' href={`/m/${result.manage_token}`}>{t('manage_booking')}</a>
      </div>
      <p class='muted small'>{t('keep_link')}</p>
    </section>
  );
}
