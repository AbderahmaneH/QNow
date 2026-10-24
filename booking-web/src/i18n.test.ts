import { describe, expect, it } from 'vitest';
import { DICTIONARIES, errorMessage, LANGS, toLang, translate } from './i18n';

const placeholders = (text: string) => [...text.matchAll(/\{(\w+)\}/g)].map((m) => m[1]).sort();

describe('translations', () => {
  it('every language has every key, with the same placeholders, and none is empty', () => {
    const keys = Object.keys(DICTIONARIES.en) as (keyof typeof DICTIONARIES.en)[];
    for (const lang of LANGS) {
      expect(Object.keys(DICTIONARIES[lang]).sort()).toEqual([...keys].sort());
      for (const key of keys) {
        expect(DICTIONARIES[lang][key].trim(), `${lang}.${key}`).not.toBe('');
        expect(placeholders(DICTIONARIES[lang][key]), `${lang}.${key}`).toEqual(placeholders(DICTIONARIES.en[key]));
      }
    }
  });

  it('fills placeholders', () => {
    expect(translate('fr', 'with_staff', { name: 'Amine' })).toBe('avec Amine');
  });

  it('maps API error codes to messages and falls back to a generic one', () => {
    expect(errorMessage('en', 'slot_unavailable')).toMatch(/just taken/);
    expect(errorMessage('ar', 'something_unexpected')).toBe(DICTIONARIES.ar.error_generic);
    expect(errorMessage('fr', undefined)).toBe(DICTIONARIES.fr.error_generic);
  });

  it('reads language codes leniently', () => {
    expect(toLang('fr-DZ')).toBe('fr');
    expect(toLang('AR')).toBe('ar');
    expect(toLang('de')).toBeNull();
  });
});
