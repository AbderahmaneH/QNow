import { type CountryCode, parsePhoneNumberFromString } from './deps.ts';

// Turns what a customer types ("0551 23 45 67", "+33 6 12 34 56 78") into
// E.164 ("+213551234567"), using the business's country for local numbers.
// Returns null when the number is not valid.
export function normalizePhone(input: string | undefined | null, defaultCountry: string): string | null {
  const raw = input?.trim();
  if (!raw) return null;
  const parsed = parsePhoneNumberFromString(raw, defaultCountry.toUpperCase() as CountryCode);
  if (!parsed || !parsed.isValid()) return null;
  return parsed.number;
}
