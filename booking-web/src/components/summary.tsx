import { durationParts, formatDateTime, formatMoney } from '../format';
import { type I18n, useI18n } from '../i18n';

export function formatDuration(minutes: number, t: I18n['t']): string {
  const { h, m } = durationParts(minutes);
  if (h === 0) return t('minutes', { n: m });
  return m === 0 ? t('hours', { h }) : t('hours_minutes', { h, m: String(m).padStart(2, '0') });
}

interface Props {
  serviceName: string;
  durationMinutes: number;
  staffName?: string | null;
  startAt: string;
  timezone: string;
  country?: string | null;
  priceCents: number;
  currency: string;
  depositCents?: number | null;
}

// The appointment at a glance, used after booking and on the manage page.
export function AppointmentCard(props: Props) {
  const { lang, t } = useI18n();
  return (
    <div class='card summary'>
      <p class='summary-title'>{props.serviceName}</p>
      <p>{formatDateTime(props.startAt, props.timezone, lang, props.country)}</p>
      <p class='muted'>
        {formatDuration(props.durationMinutes, t)}
        {props.staffName ? ` · ${t('with_staff', { name: props.staffName })}` : ''}
        {props.priceCents > 0 ? ` · ${formatMoney(props.priceCents, props.currency, lang, props.country)}` : ''}
      </p>
      {props.depositCents
        ? <p class='muted'>{t('deposit', { amount: formatMoney(props.depositCents, props.currency, lang, props.country) })}</p>
        : null}
    </div>
  );
}
