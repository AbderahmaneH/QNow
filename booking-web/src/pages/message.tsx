import { Shell } from '../components/shell';
import { type Key, useI18n } from '../i18n';

export function MessagePage({ titleKey, bodyKey }: { titleKey: Key; bodyKey: Key }) {
  const { t } = useI18n();
  return (
    <Shell>
      <section class='card center'>
        <h1>{t(titleKey)}</h1>
        <p class='muted'>{t(bodyKey)}</p>
      </section>
    </Shell>
  );
}
