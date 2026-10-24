import { useEffect, useState } from 'preact/hooks';
import { type Api, ApiError, type AppointmentSummary } from '../api';
import { SlotPicker } from '../components/slot_picker';
import { Alert, Shell, Spinner } from '../components/shell';
import { AppointmentCard } from '../components/summary';
import { addDays, dateKeyIn } from '../format';
import { errorMessage, type Key, useI18n } from '../i18n';

type Mode = 'view' | 'cancel' | 'reschedule';

interface Props {
  api: Api;
  token: string;
  adoptDefaultLang: (lang: string) => void;
}

export function ManagePage({ api, token, adoptDefaultLang }: Props) {
  const { lang, t } = useI18n();
  const [appt, setAppt] = useState<AppointmentSummary | null>(null);
  const [loadError, setLoadError] = useState<string | null>(null);
  const [mode, setMode] = useState<Mode>('view');
  const [busy, setBusy] = useState(false);
  const [notice, setNotice] = useState<Key | null>(null);
  const [error, setError] = useState<string | null>(null);
  const [reason, setReason] = useState('');
  const [reloadKey, setReloadKey] = useState(0);

  useEffect(() => {
    // This page carries a secret in its URL: keep it out of search engines.
    const robots = document.createElement('meta');
    robots.name = 'robots';
    robots.content = 'noindex';
    document.head.appendChild(robots);
    api.appointment(token).then((data) => {
      setAppt(data);
      adoptDefaultLang(data.customer.language);
      document.title = data.business.name;
    }).catch((e: unknown) => setLoadError(errorMessage(lang, e instanceof ApiError ? e.code : undefined)));
    return () => robots.remove();
  }, [token]);

  if (loadError) {
    return (
      <Shell>
        <section class='card center'>
          <h1>{t('manage_title')}</h1>
          <Alert>{loadError}</Alert>
        </section>
      </Shell>
    );
  }
  if (!appt) {
    return (
      <Shell>
        <Spinner />
      </Shell>
    );
  }

  const run = async (action: () => Promise<AppointmentSummary>, success: Key) => {
    setBusy(true);
    setError(null);
    try {
      setAppt(await action());
      setNotice(success);
      setMode('view');
    } catch (e) {
      const code = e instanceof ApiError ? e.code : undefined;
      if (code === 'slot_unavailable') setReloadKey((k) => k + 1);
      setError(code === 'cancellation_window_passed'
        ? t('too_late', { business: appt.business.name })
        : errorMessage(lang, code));
    } finally {
      setBusy(false);
    }
  };

  const active = appt.status === 'pending' || appt.status === 'confirmed';
  const today = dateKeyIn(new Date(), appt.business.timezone);
  const address = [appt.business.address_line, appt.business.city].filter(Boolean).join(', ');

  return (
    <Shell title={appt.business.name}>
      <section>
        <h1>{t('manage_title')}</h1>
        <p>
          <span class={`badge badge-${appt.status}`}>{t(`status_${appt.status}` as Key)}</span>
        </p>
        <AppointmentCard
          serviceName={appt.service.name}
          durationMinutes={appt.service.duration_minutes}
          staffName={appt.staff.display_name}
          startAt={appt.start_at}
          timezone={appt.business.timezone}
          country={appt.business.country_code}
          priceCents={appt.price_cents}
          currency={appt.currency}
          depositCents={appt.deposit_cents}
        />
        <p class='business-contact'>
          <strong>{appt.business.name}</strong>
          {address && <span>{address}</span>}
          {appt.business.phone && (
            <a class='link' href={`tel:${appt.business.phone}`} dir='ltr'>{t('call')} {appt.business.phone}</a>
          )}
        </p>

        {notice && <Alert kind='success'>{t(notice)}</Alert>}
        {error && <Alert>{error}</Alert>}

        {mode === 'view' && active && (
          <div class='actions'>
            {appt.can_confirm && (
              <button
                type='button'
                class='btn btn-primary'
                disabled={busy}
                onClick={() => run(() => api.confirm(token), 'attendance_confirmed')}
              >
                {t('confirm_attendance')}
              </button>
            )}
            {appt.customer_confirmed_at && !appt.can_confirm && notice !== 'attendance_confirmed' && (
              <span class='muted'>✓ {t('attendance_confirmed')}</span>
            )}
            {appt.can_reschedule && (
              <button type='button' class='btn' disabled={busy} onClick={() => setMode('reschedule')}>
                {t('reschedule')}
              </button>
            )}
            {appt.can_cancel && (
              <button type='button' class='btn btn-danger' disabled={busy} onClick={() => setMode('cancel')}>
                {t('cancel_booking')}
              </button>
            )}
          </div>
        )}

        {mode === 'view' && active && !appt.can_cancel && (
          <p class='muted'>{t('too_late', { business: appt.business.name })}</p>
        )}

        {mode === 'view' && appt.status === 'cancelled' && (
          <div class='actions'>
            <a class='btn btn-primary' href={`/${appt.business.slug}`}>{t('book_again')}</a>
          </div>
        )}

        {mode === 'cancel' && (
          <div class='card'>
            <label class='field'>
              <span>{t('cancel_reason')}</span>
              <textarea rows={2} maxLength={500} value={reason} onInput={(e) => setReason(e.currentTarget.value)} />
            </label>
            <div class='actions'>
              <button
                type='button'
                class='btn btn-danger'
                disabled={busy}
                onClick={() => run(() => api.cancel(token, reason.trim() || undefined), 'cancelled_done')}
              >
                {t('cancel_confirm')}
              </button>
              <button type='button' class='btn' disabled={busy} onClick={() => setMode('view')}>
                {t('keep_booking')}
              </button>
            </div>
          </div>
        )}

        {mode === 'reschedule' && (
          <div>
            <h2>{t('step_time')}</h2>
            <SlotPicker
              timezone={appt.business.timezone}
              country={appt.business.country_code}
              today={today}
              lastDay={addDays(today, 90)}
              onePerTime
              busy={busy}
              reloadKey={reloadKey}
              load={(from, to) => api.manageSlots(token, from, to)}
              onPick={(slot) => run(() => api.reschedule(token, slot.start_at, null), 'rescheduled_done')}
            />
            <div class='actions'>
              <button type='button' class='btn btn-ghost' onClick={() => setMode('view')}>{t('back')}</button>
            </div>
          </div>
        )}
      </section>
    </Shell>
  );
}
