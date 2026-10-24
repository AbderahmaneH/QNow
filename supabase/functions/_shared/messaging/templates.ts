// Message texts in English, French and Arabic.
//
// SMS costs per segment and Arabic segments are short (70 characters), so the
// customer texts stay compact. Placeholders: {customer} {business} {service}
// {staff} {date} {time}; the link is appended after the template's action label.

export type Lang = 'en' | 'fr' | 'ar';
export const LANGS: Lang[] = ['en', 'fr', 'ar'];

export type CustomerKind = 'booking_confirmed' | 'booking_received' | 'reminder' | 'rescheduled' | 'cancelled';
export type StaffKind = 'staff_new_booking' | 'staff_cancelled' | 'staff_rescheduled';
export type MessageKind = CustomerKind | StaffKind;

export const CUSTOMER_KINDS: CustomerKind[] = [
  'booking_confirmed',
  'booking_received',
  'reminder',
  'rescheduled',
  'cancelled',
];
export const STAFF_KINDS: StaffKind[] = ['staff_new_booking', 'staff_cancelled', 'staff_rescheduled'];

export interface MessageVars {
  customer: string;
  business: string;
  service: string;
  staff: string;
  date: string;
  time: string;
  link: string;
  bookingLink: string;
}

// Order of positional variables ({{1}}, {{2}}, ...) when a WhatsApp approved
// template is used instead of free text. Create your templates to match.
export const WHATSAPP_VARIABLES: (keyof MessageVars)[] = ['customer', 'business', 'service', 'date', 'time', 'link'];

interface CustomerTemplate {
  subject: string;
  // The message without its link; `action` labels the link.
  body: string;
  action: string;
}
interface StaffTemplate {
  title: string;
  body: string;
}

const CUSTOMER: Record<Lang, Record<CustomerKind, CustomerTemplate>> = {
  en: {
    booking_confirmed: {
      subject: 'Booking confirmed: {business}',
      body: '{business}: your {service} is confirmed for {date} at {time}.',
      action: 'Manage',
    },
    booking_received: {
      subject: 'Booking request received: {business}',
      body: '{business} received your request for {service} on {date} at {time}. We will confirm soon.',
      action: 'Manage',
    },
    reminder: {
      subject: 'Reminder: {service} on {date} at {time}',
      body: 'Reminder: {service} at {business} on {date} at {time}.',
      action: 'Confirm, cancel or reschedule',
    },
    rescheduled: {
      subject: 'New time for your booking: {business}',
      body: '{business}: your {service} is now on {date} at {time}.',
      action: 'Manage',
    },
    cancelled: {
      subject: 'Booking cancelled: {business}',
      body: '{business}: your {service} on {date} at {time} has been cancelled.',
      action: 'Book again',
    },
  },
  fr: {
    booking_confirmed: {
      subject: 'Rendez-vous confirmé : {business}',
      body: '{business} : votre rendez-vous {service} est confirmé le {date} à {time}.',
      action: 'Gérer',
    },
    booking_received: {
      subject: 'Demande de rendez-vous reçue : {business}',
      body: '{business} a reçu votre demande ({service}) pour le {date} à {time}. Confirmation à suivre.',
      action: 'Gérer',
    },
    reminder: {
      subject: 'Rappel : {service} le {date} à {time}',
      body: 'Rappel : {service} chez {business} le {date} à {time}.',
      action: 'Confirmer, annuler ou déplacer',
    },
    rescheduled: {
      subject: 'Nouvel horaire : {business}',
      body: '{business} : votre rendez-vous {service} est déplacé au {date} à {time}.',
      action: 'Gérer',
    },
    cancelled: {
      subject: 'Rendez-vous annulé : {business}',
      body: '{business} : votre rendez-vous {service} du {date} à {time} est annulé.',
      action: 'Reprendre rendez-vous',
    },
  },
  ar: {
    booking_confirmed: {
      subject: 'تم تأكيد موعدك: {business}',
      body: '{business}: تم تأكيد موعدك ({service}) يوم {date} على الساعة {time}.',
      action: 'للإدارة',
    },
    booking_received: {
      subject: 'تم استلام طلب موعدك: {business}',
      body: 'استلم {business} طلب موعدك ({service}) يوم {date} على الساعة {time}. سيتم التأكيد قريباً.',
      action: 'للإدارة',
    },
    reminder: {
      subject: 'تذكير: {service} يوم {date} على الساعة {time}',
      body: 'تذكير: موعدك ({service}) لدى {business} يوم {date} على الساعة {time}.',
      action: 'للتأكيد أو الإلغاء أو التغيير',
    },
    rescheduled: {
      subject: 'موعد جديد: {business}',
      body: '{business}: تم تغيير موعدك ({service}) إلى يوم {date} على الساعة {time}.',
      action: 'للإدارة',
    },
    cancelled: {
      subject: 'تم إلغاء موعدك: {business}',
      body: '{business}: تم إلغاء موعدك ({service}) يوم {date} على الساعة {time}.',
      action: 'لحجز موعد جديد',
    },
  },
};

const STAFF: Record<Lang, Record<StaffKind, StaffTemplate>> = {
  en: {
    staff_new_booking: { title: 'New booking', body: '{customer} · {service} · {date} {time}' },
    staff_cancelled: { title: 'Booking cancelled', body: '{customer} cancelled {service} on {date} {time}' },
    staff_rescheduled: { title: 'Booking moved', body: '{customer} moved {service} to {date} {time}' },
  },
  fr: {
    staff_new_booking: { title: 'Nouvelle réservation', body: '{customer} · {service} · {date} {time}' },
    staff_cancelled: { title: 'Réservation annulée', body: '{customer} a annulé {service} du {date} {time}' },
    staff_rescheduled: { title: 'Réservation déplacée', body: '{customer} a déplacé {service} au {date} {time}' },
  },
  ar: {
    staff_new_booking: { title: 'حجز جديد', body: '{customer} · {service} · {date} {time}' },
    staff_cancelled: { title: 'تم إلغاء حجز', body: 'ألغى {customer} موعد {service} يوم {date} {time}' },
    staff_rescheduled: { title: 'تم تغيير موعد', body: 'غيّر {customer} موعد {service} إلى {date} {time}' },
  },
};

export function toLang(value: string | null | undefined): Lang {
  return value === 'fr' || value === 'ar' ? value : 'en';
}

export function fill(template: string, vars: Partial<MessageVars>): string {
  return template.replace(/\{(\w+)\}/g, (_, key: string) => vars[key as keyof MessageVars] ?? '');
}

// "Tue 27 Oct" and "14:30" in the business timezone, using local conventions
// for the business country (fr-DZ, ar-DZ, fr-FR...). Latin digits throughout so
// SMS stay readable everywhere.
export function formatWhen(
  iso: string,
  timezone: string,
  lang: Lang,
  country?: string | null,
): { date: string; time: string } {
  const instant = new Date(iso);
  const locale = country ? `${lang}-${country.toUpperCase()}` : lang;
  const date = new Intl.DateTimeFormat(locale, {
    timeZone: timezone,
    weekday: 'short',
    day: 'numeric',
    month: 'short',
    numberingSystem: 'latn',
  }).format(instant);
  const time = new Intl.DateTimeFormat(locale, {
    timeZone: timezone,
    hour: '2-digit',
    minute: '2-digit',
    hourCycle: 'h23',
    numberingSystem: 'latn',
  }).format(instant);
  return { date, time };
}

function escapeHtml(value: string): string {
  return value
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');
}

export function renderCustomerMessage(
  kind: CustomerKind,
  lang: Lang,
  vars: MessageVars,
): { subject: string; text: string; html: string } {
  const template = CUSTOMER[lang][kind];
  const subject = fill(template.subject, vars);
  const body = fill(template.body, vars);
  const url = kind === 'cancelled' ? vars.bookingLink : vars.link;
  // French puts a space before the colon.
  const text = url ? `${body} ${template.action}${lang === 'fr' ? ' : ' : ': '}${url}` : body;
  const button = url
    ? `<p style="margin:24px 0 0"><a href="${
      escapeHtml(url)
    }" style="background:#1f6feb;color:#ffffff;padding:12px 20px;border-radius:8px;text-decoration:none;display:inline-block">${
      escapeHtml(template.action)
    }</a></p>`
    : '';
  const html = `<!doctype html><html lang="${lang}" dir="${
    lang === 'ar' ? 'rtl' : 'ltr'
  }"><body style="margin:0;padding:24px;background:#f4f5f7;font-family:-apple-system,Segoe UI,Roboto,Arial,sans-serif;color:#1f2933"><div style="max-width:480px;margin:0 auto;background:#ffffff;border-radius:12px;padding:28px"><p style="margin:0;font-size:16px;line-height:1.5">${
    escapeHtml(body)
  }</p>${button}</div></body></html>`;
  return { subject, text, html };
}

export function renderStaffPush(kind: StaffKind, lang: Lang, vars: MessageVars): { title: string; body: string } {
  const template = STAFF[lang][kind];
  return { title: fill(template.title, vars), body: fill(template.body, vars) };
}

export function isStaffKind(kind: string): kind is StaffKind {
  return (STAFF_KINDS as string[]).includes(kind);
}
