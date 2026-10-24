import { useCallback, useEffect, useMemo, useRef, useState } from 'preact/hooks';
import type { Api } from './api';
import { applyDocumentLang, I18nContext, initialLang, type Lang, saveLang, savedLang, translate } from './i18n';
import { BookingPage } from './pages/booking';
import { ManagePage } from './pages/manage';
import { MessagePage } from './pages/message';

export type Route =
  | { page: 'home' }
  | { page: 'booking'; slug: string }
  | { page: 'manage'; token: string }
  | { page: 'not_found' };

export function parseRoute(path: string): Route {
  const clean = path.replace(/\/+$/, '') || '/';
  if (clean === '/') return { page: 'home' };
  const manage = /^\/m\/([A-Za-z0-9_-]{20,200})$/.exec(clean);
  if (manage) return { page: 'manage', token: manage[1] };
  const booking = /^\/([A-Za-z0-9][A-Za-z0-9-]{1,46}[A-Za-z0-9])$/.exec(clean);
  if (booking) return { page: 'booking', slug: booking[1].toLowerCase() };
  return { page: 'not_found' };
}

export function App({ api, path }: { api: Api; path: string }) {
  const route = useMemo(() => parseRoute(path), [path]);
  const [lang, setLangState] = useState<Lang>(() => initialLang());
  // Once the visitor picks a language (or a ?lang link does), page defaults
  // such as the business language no longer override it.
  const chosen = useRef(Boolean(savedLang() || new URLSearchParams(location.search).get('lang')));

  useEffect(() => applyDocumentLang(lang), [lang]);

  const setLang = useCallback((next: Lang) => {
    chosen.current = true;
    saveLang(next);
    setLangState(next);
  }, []);

  const adoptDefault = useCallback((next: string | null | undefined) => {
    if (chosen.current) return;
    setLangState(initialLang(next));
  }, []);

  const i18n = useMemo(
    () => ({ lang, setLang, t: (key: Parameters<typeof translate>[1], vars?: Record<string, string | number>) => translate(lang, key, vars) }),
    [lang, setLang],
  );

  return (
    <I18nContext.Provider value={i18n}>
      {route.page === 'booking' && <BookingPage api={api} slug={route.slug} adoptDefaultLang={adoptDefault} />}
      {route.page === 'manage' && <ManagePage api={api} token={route.token} adoptDefaultLang={adoptDefault} />}
      {route.page === 'home' && <MessagePage titleKey='home_title' bodyKey='home_body' />}
      {route.page === 'not_found' && <MessagePage titleKey='not_found_title' bodyKey='not_found_body' />}
    </I18nContext.Provider>
  );
}
