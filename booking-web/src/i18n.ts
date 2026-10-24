import { createContext } from 'preact';
import { useContext } from 'preact/hooks';

export type Lang = 'en' | 'fr' | 'ar';
export const LANGS: Lang[] = ['en', 'fr', 'ar'];
export const LANG_NAMES: Record<Lang, string> = { en: 'English', fr: 'Français', ar: 'العربية' };

const en = {
  loading: 'Loading…',
  error_generic: 'Something went wrong. Please try again.',
  retry: 'Try again',
  not_found_title: 'Page not found',
  not_found_body: 'Check the link the business gave you.',
  home_title: 'Online booking',
  home_body: 'Open the booking link the business shared with you.',
  not_accepting: 'Online booking is not available right now. Please contact the business directly.',
  call: 'Call',
  step_service: 'Choose a service',
  step_staff: 'Choose who',
  step_time: 'Choose a time',
  step_details: 'Your details',
  anyone: 'Anyone available',
  minutes: '{n} min',
  hours: '{h} h',
  hours_minutes: '{h} h {m} min',
  deposit: 'Deposit {amount}',
  back: 'Back',
  no_slots_day: 'No free times on this day.',
  no_slots_range: 'No free times in these two weeks.',
  earlier: 'Earlier',
  later: 'Later',
  with_staff: 'with {name}',
  full_name: 'Full name',
  phone: 'Phone number',
  email: 'Email',
  email_optional: 'Email (optional)',
  note: 'Anything we should know? (optional)',
  reminders_by: 'Send me reminders by',
  channel_whatsapp: 'WhatsApp',
  channel_sms: 'SMS',
  channel_email: 'Email',
  channel_none: 'No reminders',
  book_button: 'Confirm booking',
  booking: 'Booking…',
  summary: 'Summary',
  success_confirmed_title: 'You are booked!',
  success_pending_title: 'Request sent',
  success_pending_body: '{business} will confirm your booking soon.',
  reminders_info: 'You will receive reminders by {channel}.',
  add_to_calendar: 'Add to calendar',
  manage_booking: 'Manage booking',
  keep_link: 'Keep this link to change or cancel your booking.',
  manage_title: 'Your booking',
  status_pending: 'Waiting for confirmation',
  status_confirmed: 'Confirmed',
  status_cancelled: 'Cancelled',
  status_completed: 'Completed',
  status_no_show: 'Missed',
  confirm_attendance: 'I will be there',
  attendance_confirmed: 'Thanks, your attendance is confirmed.',
  reschedule: 'Change time',
  cancel_booking: 'Cancel booking',
  cancel_reason: 'Reason (optional)',
  cancel_confirm: 'Yes, cancel it',
  keep_booking: 'Keep my booking',
  cancelled_done: 'Your booking is cancelled.',
  book_again: 'Book again',
  rescheduled_done: 'Your booking has been moved.',
  too_late: 'It is too late to change this booking online. Please call {business}.',
  address: 'Address',
  language: 'Language',
  field_required: 'Required',
  err_slot_unavailable: 'That time was just taken. Please choose another.',
  err_invalid_phone: 'Please check the phone number.',
  err_too_many_active_bookings:
    'You already have upcoming bookings here. Use the link in your confirmation message to manage them.',
  err_rate_limited: 'Too many attempts. Please wait a minute and try again.',
  err_invalid_token: 'This link is not valid or has expired.',
  err_phone_required: 'A phone number is needed for SMS or WhatsApp reminders.',
  err_email_required: 'An email address is needed for email reminders.',
  err_contact_required: 'Please give a phone number or an email.',
  err_invalid_request: 'Please check the form.',
};

export type Key = keyof typeof en;
type Dictionary = Record<Key, string>;

const fr: Dictionary = {
  loading: 'Chargement…',
  error_generic: 'Une erreur est survenue. Veuillez réessayer.',
  retry: 'Réessayer',
  not_found_title: 'Page introuvable',
  not_found_body: 'Vérifiez le lien fourni par l’établissement.',
  home_title: 'Réservation en ligne',
  home_body: 'Ouvrez le lien de réservation que l’établissement vous a envoyé.',
  not_accepting:
    'La réservation en ligne n’est pas disponible pour le moment. Veuillez contacter l’établissement directement.',
  call: 'Appeler',
  step_service: 'Choisissez une prestation',
  step_staff: 'Choisissez avec qui',
  step_time: 'Choisissez un horaire',
  step_details: 'Vos coordonnées',
  anyone: 'Sans préférence',
  minutes: '{n} min',
  hours: '{h} h',
  hours_minutes: '{h} h {m}',
  deposit: 'Acompte {amount}',
  back: 'Retour',
  no_slots_day: 'Aucun créneau libre ce jour-là.',
  no_slots_range: 'Aucun créneau libre sur ces deux semaines.',
  earlier: 'Plus tôt',
  later: 'Plus tard',
  with_staff: 'avec {name}',
  full_name: 'Nom complet',
  phone: 'Numéro de téléphone',
  email: 'E-mail',
  email_optional: 'E-mail (facultatif)',
  note: 'Une précision ? (facultatif)',
  reminders_by: 'Recevoir les rappels par',
  channel_whatsapp: 'WhatsApp',
  channel_sms: 'SMS',
  channel_email: 'E-mail',
  channel_none: 'Pas de rappel',
  book_button: 'Confirmer la réservation',
  booking: 'Réservation…',
  summary: 'Récapitulatif',
  success_confirmed_title: 'C’est réservé !',
  success_pending_title: 'Demande envoyée',
  success_pending_body: '{business} confirmera votre rendez-vous prochainement.',
  reminders_info: 'Vous recevrez vos rappels par {channel}.',
  add_to_calendar: 'Ajouter au calendrier',
  manage_booking: 'Gérer ma réservation',
  keep_link: 'Conservez ce lien pour modifier ou annuler votre rendez-vous.',
  manage_title: 'Votre rendez-vous',
  status_pending: 'En attente de confirmation',
  status_confirmed: 'Confirmé',
  status_cancelled: 'Annulé',
  status_completed: 'Terminé',
  status_no_show: 'Absent',
  confirm_attendance: 'Je serai là',
  attendance_confirmed: 'Merci, votre présence est confirmée.',
  reschedule: 'Changer l’horaire',
  cancel_booking: 'Annuler le rendez-vous',
  cancel_reason: 'Motif (facultatif)',
  cancel_confirm: 'Oui, annuler',
  keep_booking: 'Garder mon rendez-vous',
  cancelled_done: 'Votre rendez-vous est annulé.',
  book_again: 'Reprendre rendez-vous',
  rescheduled_done: 'Votre rendez-vous a été déplacé.',
  too_late: 'Il est trop tard pour modifier ce rendez-vous en ligne. Veuillez appeler {business}.',
  address: 'Adresse',
  language: 'Langue',
  field_required: 'Obligatoire',
  err_slot_unavailable: 'Ce créneau vient d’être pris. Veuillez en choisir un autre.',
  err_invalid_phone: 'Veuillez vérifier le numéro de téléphone.',
  err_too_many_active_bookings:
    'Vous avez déjà des rendez-vous à venir ici. Utilisez le lien de votre message de confirmation pour les gérer.',
  err_rate_limited: 'Trop de tentatives. Patientez une minute puis réessayez.',
  err_invalid_token: 'Ce lien n’est pas valide ou a expiré.',
  err_phone_required: 'Un numéro de téléphone est nécessaire pour les rappels par SMS ou WhatsApp.',
  err_email_required: 'Une adresse e-mail est nécessaire pour les rappels par e-mail.',
  err_contact_required: 'Indiquez un numéro de téléphone ou un e-mail.',
  err_invalid_request: 'Veuillez vérifier le formulaire.',
};

const ar: Dictionary = {
  loading: 'جارٍ التحميل…',
  error_generic: 'حدث خطأ. يرجى المحاولة مرة أخرى.',
  retry: 'إعادة المحاولة',
  not_found_title: 'الصفحة غير موجودة',
  not_found_body: 'تحقق من الرابط الذي أرسله لك مقدّم الخدمة.',
  home_title: 'الحجز عبر الإنترنت',
  home_body: 'افتح رابط الحجز الذي أرسله لك مقدّم الخدمة.',
  not_accepting: 'الحجز عبر الإنترنت غير متاح حالياً. يرجى التواصل مع مقدّم الخدمة مباشرة.',
  call: 'اتصال',
  step_service: 'اختر الخدمة',
  step_staff: 'اختر الشخص',
  step_time: 'اختر الموعد',
  step_details: 'معلوماتك',
  anyone: 'أي شخص متاح',
  minutes: '{n} دقيقة',
  hours: '{h} ساعة',
  hours_minutes: '{h} ساعة و{m} دقيقة',
  deposit: 'عربون {amount}',
  back: 'رجوع',
  no_slots_day: 'لا توجد مواعيد متاحة في هذا اليوم.',
  no_slots_range: 'لا توجد مواعيد متاحة خلال هذين الأسبوعين.',
  earlier: 'السابق',
  later: 'التالي',
  with_staff: 'مع {name}',
  full_name: 'الاسم الكامل',
  phone: 'رقم الهاتف',
  email: 'البريد الإلكتروني',
  email_optional: 'البريد الإلكتروني (اختياري)',
  note: 'هل هناك ما يجب أن نعرفه؟ (اختياري)',
  reminders_by: 'أرسل لي التذكيرات عبر',
  channel_whatsapp: 'واتساب',
  channel_sms: 'رسالة نصية',
  channel_email: 'البريد الإلكتروني',
  channel_none: 'بدون تذكير',
  book_button: 'تأكيد الحجز',
  booking: 'جارٍ الحجز…',
  summary: 'الملخص',
  success_confirmed_title: 'تم الحجز!',
  success_pending_title: 'تم إرسال الطلب',
  success_pending_body: 'سيؤكد {business} موعدك قريباً.',
  reminders_info: 'ستصلك التذكيرات عبر {channel}.',
  add_to_calendar: 'أضف إلى التقويم',
  manage_booking: 'إدارة الحجز',
  keep_link: 'احتفظ بهذا الرابط لتغيير موعدك أو إلغائه.',
  manage_title: 'موعدك',
  status_pending: 'في انتظار التأكيد',
  status_confirmed: 'مؤكد',
  status_cancelled: 'ملغى',
  status_completed: 'تم',
  status_no_show: 'لم يحضر',
  confirm_attendance: 'سأحضر',
  attendance_confirmed: 'شكراً، تم تأكيد حضورك.',
  reschedule: 'تغيير الموعد',
  cancel_booking: 'إلغاء الحجز',
  cancel_reason: 'السبب (اختياري)',
  cancel_confirm: 'نعم، ألغِ الحجز',
  keep_booking: 'الاحتفاظ بالحجز',
  cancelled_done: 'تم إلغاء حجزك.',
  book_again: 'حجز موعد جديد',
  rescheduled_done: 'تم تغيير موعدك.',
  too_late: 'فات وقت تعديل هذا الحجز عبر الإنترنت. يرجى الاتصال بـ {business}.',
  address: 'العنوان',
  language: 'اللغة',
  field_required: 'مطلوب',
  err_slot_unavailable: 'تم حجز هذا الموعد للتو. يرجى اختيار موعد آخر.',
  err_invalid_phone: 'يرجى التحقق من رقم الهاتف.',
  err_too_many_active_bookings: 'لديك مواعيد قادمة هنا بالفعل. استخدم الرابط في رسالة التأكيد لإدارتها.',
  err_rate_limited: 'محاولات كثيرة. يرجى الانتظار دقيقة ثم المحاولة مرة أخرى.',
  err_invalid_token: 'هذا الرابط غير صالح أو منتهي الصلاحية.',
  err_phone_required: 'رقم الهاتف مطلوب للتذكير عبر الرسائل النصية أو واتساب.',
  err_email_required: 'البريد الإلكتروني مطلوب للتذكير عبر البريد.',
  err_contact_required: 'يرجى إدخال رقم هاتف أو بريد إلكتروني.',
  err_invalid_request: 'يرجى التحقق من النموذج.',
};

export const DICTIONARIES: Record<Lang, Dictionary> = { en, fr, ar };

export function translate(lang: Lang, key: Key, vars: Record<string, string | number> = {}): string {
  const template = DICTIONARIES[lang][key] ?? en[key];
  return template.replace(/\{(\w+)\}/g, (_, name: string) => String(vars[name] ?? ''));
}

// Error codes from the API that have their own message; anything else is generic.
export function errorMessage(lang: Lang, code: string | undefined): string {
  const key = `err_${code}` as Key;
  return key in en ? translate(lang, key) : translate(lang, 'error_generic');
}

export function toLang(value: string | null | undefined): Lang | null {
  const short = value?.slice(0, 2).toLowerCase();
  return short === 'en' || short === 'fr' || short === 'ar' ? short : null;
}

const STORAGE_KEY = 'booking.lang';

export function savedLang(): Lang | null {
  try {
    return toLang(localStorage.getItem(STORAGE_KEY));
  } catch {
    return null;
  }
}

export function saveLang(lang: Lang): void {
  try {
    localStorage.setItem(STORAGE_KEY, lang);
  } catch {
    // Private mode or blocked storage: the choice just is not remembered.
  }
}

// ?lang=xx, then the visitor's saved choice, then the page's own default
// (business or customer language), then the browser, then English.
export function initialLang(fallback?: string | null): Lang {
  const query = toLang(new URLSearchParams(location.search).get('lang'));
  return query ?? savedLang() ?? toLang(fallback) ?? toLang(navigator.language) ?? 'en';
}

export function applyDocumentLang(lang: Lang): void {
  document.documentElement.lang = lang;
  document.documentElement.dir = lang === 'ar' ? 'rtl' : 'ltr';
}

export interface I18n {
  lang: Lang;
  setLang: (lang: Lang) => void;
  t: (key: Key, vars?: Record<string, string | number>) => string;
}

export const I18nContext = createContext<I18n>({
  lang: 'en',
  setLang: () => {},
  t: (key, vars) => translate('en', key, vars),
});

export function useI18n(): I18n {
  return useContext(I18nContext);
}
