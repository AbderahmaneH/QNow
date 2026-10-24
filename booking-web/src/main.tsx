import { render } from 'preact';
import { createApi } from './api';
import { App } from './app';
import { installErrorReporting } from './monitoring';
import './styles.css';

installErrorReporting(import.meta.env.VITE_SENTRY_DSN, import.meta.env.MODE);

const api = createApi({
  supabaseUrl: import.meta.env.VITE_SUPABASE_URL ?? '',
  anonKey: import.meta.env.VITE_SUPABASE_ANON_KEY ?? '',
});

render(<App api={api} path={location.pathname} />, document.getElementById('app')!);
