import type { ComponentChildren } from 'preact';
import { type Lang, LANG_NAMES, LANGS, useI18n } from '../i18n';

export function Shell({ title, children }: { title?: string; children: ComponentChildren }) {
  const { lang, setLang, t } = useI18n();
  return (
    <div class='shell'>
      <header class='topbar'>
        <span class='brand'>{title ?? t('home_title')}</span>
        <label class='lang-switch'>
          <span class='sr-only'>{t('language')}</span>
          <select
            value={lang}
            onChange={(e) => setLang((e.currentTarget as HTMLSelectElement).value as Lang)}
            aria-label={t('language')}
          >
            {LANGS.map((code) => <option key={code} value={code}>{LANG_NAMES[code]}</option>)}
          </select>
        </label>
      </header>
      <main class='content'>{children}</main>
    </div>
  );
}

export function Spinner() {
  const { t } = useI18n();
  return (
    <div class='spinner' role='status'>
      <span class='spinner-dot' aria-hidden='true' />
      <span>{t('loading')}</span>
    </div>
  );
}

export function Alert({ kind = 'error', children }: { kind?: 'error' | 'success' | 'info'; children: ComponentChildren }) {
  return (
    <div class={`alert alert-${kind}`} role={kind === 'error' ? 'alert' : 'status'}>
      {children}
    </div>
  );
}
