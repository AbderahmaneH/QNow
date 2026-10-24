import {
  CUSTOMER_KINDS,
  formatWhen,
  LANGS,
  type MessageVars,
  renderCustomerMessage,
  renderStaffPush,
  STAFF_KINDS,
  toLang,
} from '../_shared/messaging/templates.ts';
import { assert, assertEquals, assertStringIncludes } from './helpers.ts';

const vars: MessageVars = {
  customer: 'Mehdi',
  business: 'Salon Karim',
  service: 'Coupe',
  staff: 'Amine',
  date: 'mar. 27 oct.',
  time: '14:30',
  link: 'https://book.example.com/m/abc',
  bookingLink: 'https://book.example.com/salon-karim',
};

Deno.test('every customer message exists in every language with no unfilled placeholder', () => {
  for (const lang of LANGS) {
    for (const kind of CUSTOMER_KINDS) {
      const { subject, text, html } = renderCustomerMessage(kind, lang, vars);
      for (const part of [subject, text, html]) {
        assert(!/\{\w+\}/.test(part), `${lang}/${kind} has an unfilled placeholder: ${part}`);
      }
      assertStringIncludes(text, 'Salon Karim');
      assertStringIncludes(text, '14:30');
    }
  }
});

Deno.test('every staff push exists in every language', () => {
  for (const lang of LANGS) {
    for (const kind of STAFF_KINDS) {
      const { title, body } = renderStaffPush(kind, lang, vars);
      assert(title.length > 0 && !/\{\w+\}/.test(title + body), `${lang}/${kind}`);
    }
  }
});

Deno.test('the manage link follows the action label; cancellations link to booking again', () => {
  assertEquals(
    renderCustomerMessage('booking_confirmed', 'en', vars).text,
    'Salon Karim: your Coupe is confirmed for mar. 27 oct. at 14:30. Manage: https://book.example.com/m/abc',
  );
  assertStringIncludes(renderCustomerMessage('booking_confirmed', 'fr', vars).text, 'Gérer : https://');
  const cancelled = renderCustomerMessage('cancelled', 'en', vars).text;
  assertStringIncludes(cancelled, 'Book again: https://book.example.com/salon-karim');
  assert(!cancelled.includes('/m/abc'));
});

Deno.test('Arabic email is right-to-left and values are HTML-escaped', () => {
  const { html } = renderCustomerMessage('reminder', 'ar', { ...vars, business: 'Salon <Karim> & Co' });
  assertStringIncludes(html, 'dir="rtl"');
  assertStringIncludes(html, 'Salon &lt;Karim&gt; &amp; Co');
  assert(!html.includes('<Karim>'));
});

Deno.test('SMS stays within a few segments', () => {
  for (const lang of LANGS) {
    for (const kind of CUSTOMER_KINDS) {
      const { text } = renderCustomerMessage(kind, lang, vars);
      assert(text.length <= 200, `${lang}/${kind} is ${text.length} characters`);
    }
  }
});

Deno.test('dates and times use the business timezone, including across DST', () => {
  // 2027-03-28 is the spring-forward Sunday in Paris; 07:00 UTC = 09:00 local.
  assertEquals(formatWhen('2027-03-28T07:00:00Z', 'Europe/Paris', 'fr', 'FR').time, '09:00');
  assertEquals(formatWhen('2027-03-27T08:00:00Z', 'Europe/Paris', 'fr', 'FR').time, '09:00');
  // Algiers has no DST: UTC+1 all year.
  assertEquals(formatWhen('2027-03-28T07:00:00Z', 'Africa/Algiers', 'fr', 'DZ').time, '08:00');
  assertEquals(formatWhen('2027-07-01T07:00:00Z', 'Africa/Algiers', 'ar', 'DZ').time, '08:00');
});

Deno.test('Arabic dates use Latin digits so SMS read the same everywhere', () => {
  const { date, time } = formatWhen('2027-07-01T07:00:00Z', 'Africa/Algiers', 'ar', 'DZ');
  assert(!/[٠-٩]/.test(date + time), `${date} ${time}`);
  assertStringIncludes(date, '1');
});

Deno.test('unknown languages fall back to English', () => {
  assertEquals(toLang('de'), 'en');
  assertEquals(toLang(null), 'en');
  assertEquals(toLang('ar'), 'ar');
});
