import { useEffect, useState } from 'preact/hooks';
import { ApiError } from '../api';
import { addDays, type DateKey, daysBetween, formatDay, formatTime, groupSlotsByDay, type Slot } from '../format';
import { errorMessage, useI18n } from '../i18n';
import { Alert, Spinner } from './shell';

const WINDOW_DAYS = 14;

interface Props {
  timezone: string;
  country?: string | null;
  today: DateKey;
  lastDay: DateKey;
  onePerTime: boolean;
  load: (from: DateKey, to: DateKey) => Promise<Slot[]>;
  onPick: (slot: Slot) => void;
  // Change to force a reload, e.g. after "that time was just taken".
  reloadKey?: number;
  busy?: boolean;
}

export function SlotPicker(props: Props) {
  const { lang, t } = useI18n();
  const [windowStart, setWindowStart] = useState<DateKey>(props.today);
  const [days, setDays] = useState<Map<DateKey, Slot[]> | null>(null);
  const [selectedDay, setSelectedDay] = useState<DateKey | null>(null);
  const [error, setError] = useState<string | null>(null);

  const windowEnd = [addDays(windowStart, WINDOW_DAYS - 1), props.lastDay].sort()[0];

  useEffect(() => {
    let cancelled = false;
    setDays(null);
    setError(null);
    props
      .load(windowStart, windowEnd)
      .then((slots) => {
        if (cancelled) return;
        const grouped = groupSlotsByDay(slots, props.timezone, props.onePerTime);
        setDays(grouped);
        setSelectedDay((current) =>
          current && grouped.has(current) ? current : [...grouped.keys()].sort()[0] ?? windowStart
        );
      })
      .catch((e: unknown) => {
        if (!cancelled) setError(errorMessage(lang, e instanceof ApiError ? e.code : undefined));
      });
    return () => {
      cancelled = true;
    };
  }, [windowStart, windowEnd, props.reloadKey]);

  const dayKeys = Array.from({ length: daysBetween(windowStart, windowEnd) + 1 }, (_, i) => addDays(windowStart, i));
  const times = (selectedDay && days?.get(selectedDay)) || [];
  const canGoBack = windowStart > props.today;
  const canGoForward = windowEnd < props.lastDay;

  return (
    <div class='slot-picker'>
      <div class='window-nav'>
        <button
          type='button'
          class='btn btn-ghost'
          disabled={!canGoBack}
          onClick={() => setWindowStart([addDays(windowStart, -WINDOW_DAYS), props.today].sort().at(-1)!)}
        >
          <span aria-hidden='true' class='flip-rtl'>‹</span> {t('earlier')}
        </button>
        <button
          type='button'
          class='btn btn-ghost'
          disabled={!canGoForward}
          onClick={() => setWindowStart(addDays(windowStart, WINDOW_DAYS))}
        >
          {t('later')} <span aria-hidden='true' class='flip-rtl'>›</span>
        </button>
      </div>

      {error && <Alert>{error}</Alert>}
      {!days && !error && <Spinner />}

      {days && (
        <>
          {days.size === 0 ? <p class='muted'>{t('no_slots_range')}</p> : (
            <div class='day-strip' role='tablist'>
              {dayKeys.map((key) => {
                const count = days.get(key)?.length ?? 0;
                return (
                  <button
                    key={key}
                    type='button'
                    role='tab'
                    aria-selected={key === selectedDay}
                    class={`day ${key === selectedDay ? 'day-selected' : ''}`}
                    disabled={count === 0}
                    onClick={() => setSelectedDay(key)}
                  >
                    {formatDay(key, lang, props.country)}
                  </button>
                );
              })}
            </div>
          )}

          {days.size > 0 && (
            times.length === 0 ? <p class='muted'>{t('no_slots_day')}</p> : (
              <div class='times'>
                {times.map((slot) => (
                  <button
                    key={`${slot.staff_id}-${slot.start_at}`}
                    type='button'
                    class='time'
                    disabled={props.busy}
                    onClick={() => props.onPick(slot)}
                  >
                    {formatTime(slot.start_at, props.timezone, lang, props.country)}
                  </button>
                ))}
              </div>
            )
          )}
        </>
      )}
    </div>
  );
}
