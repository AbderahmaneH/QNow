import 'package:flutter_test/flutter_test.dart';
import 'package:qnow/core/errors.dart';
import 'package:qnow/core/l10n/l10n.dart';
import 'package:qnow/core/utils/validators.dart';
import 'package:qnow/data/models/models.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  group('translations', () {
    final en = L10n.tables['en']!;

    for (final lang in ['fr', 'ar']) {
      test('$lang has exactly the English keys', () {
        final t = L10n.tables[lang]!;
        expect(t.keys.toSet().difference(en.keys.toSet()), isEmpty, reason: 'extra keys');
        expect(en.keys.toSet().difference(t.keys.toSet()), isEmpty, reason: 'missing keys');
      });

      test('$lang keeps every {placeholder}', () {
        final t = L10n.tables[lang]!;
        final ph = RegExp(r'\{(\w+)\}');
        for (final key in en.keys) {
          final a = ph.allMatches(en[key]!).map((m) => m[1]).toSet();
          final b = ph.allMatches(t[key]!).map((m) => m[1]).toSet();
          expect(b, a, reason: '$lang:$key');
        }
      });
    }

    test('no empty strings', () {
      for (final e in L10n.tables.entries) {
        for (final kv in e.value.entries) {
          expect(kv.value.trim(), isNotEmpty, reason: '${e.key}:${kv.key}');
        }
      }
    });

    test('every error code and category has a label', () {
      for (final code in [
        'unknown', 'network', 'forbidden', 'queue_full', 'already_in_queue', 'max_active_queues', 'queue_paused',
        'customers_only', 'entry_not_active', 'invalid_credentials', 'email_taken', 'wrong_password',
      ]) {
        expect(en.containsKey('err_$code'), isTrue, reason: code);
      }
      for (final c in BusinessCategory.values) {
        expect(en.containsKey(c.l10nKey), isTrue, reason: c.name);
      }
    });

    test('plural and placeholder replacement', () {
      expect(L10n.plural('en', 'people_ahead', 1), '1 person ahead');
      expect(L10n.plural('en', 'people_ahead', 3), '3 people ahead');
      expect(L10n.plural('fr', 'n_waiting', 7), '7 en attente');
      expect(L10n.translate('en', 'missing_key'), 'missing_key');
    });
  });

  group('validators', () {
    test('Algerian and international phone numbers', () {
      for (final ok in ['0550123456', '0661 22 33 44', '07-70-33-44-55', '+213550123456', '+33612345678', '']) {
        expect(Validators.phone(ok), isNull, reason: ok);
      }
      for (final bad in ['0450123456', '055012345', '+2134501234', 'abc', '12']) {
        expect(Validators.phone(bad), 'v_phone', reason: bad);
      }
      expect(Validators.phone('', required: true), 'v_required');
    });

    test('email, password, confirm', () {
      expect(Validators.email('a@b.dz'), isNull);
      expect(Validators.email('nope'), 'v_email');
      expect(Validators.password('1234567'), 'v_password_short');
      expect(Validators.password('12345678'), isNull);
      expect(Validators.confirm(() => 'abc')('abd'), 'v_password_match');
      expect(Validators.intInRange('0', 1, 10), 'v_range');
      expect(Validators.intInRange('x', 1, 10), 'v_number');
    });
  });

  group('models', () {
    test('MyEntry progress grows as the line moves', () {
      MyEntry entry(int ahead) => MyEntry.fromRow({
            'entry_id': 'e', 'queue_id': 'q', 'status': 'waiting', 'position': ahead + 1, 'people_ahead': ahead,
            'ahead_at_join': 5, 'est_wait_minutes': ahead * 4, 'notify': true,
            'joined_at': DateTime.now().toUtc().toIso8601String(), 'queue_name': 'Q', 'queue_active': true,
            'waiting_count': 6, 'business_id': 'b', 'business_name': 'B', 'category': 'post_office',
          });
      expect(entry(5).progress, lessThan(entry(2).progress));
      expect(entry(0).progress, lessThan(1));
      expect(entry(5).category, BusinessCategory.postOffice);
    });

    test('unknown category falls back to other', () {
      expect(BusinessCategory.parse('spaceport'), BusinessCategory.other);
      expect(EntryStatus.parse('no_show'), EntryStatus.noShow);
      expect(EntryStatus.parse('called').isActive, isTrue);
    });

    test('ServiceQueue shows the real average wait, else an estimate', () {
      final q = ServiceQueue.fromRow({'id': 'q', 'business_id': 'b', 'name': 'Q', 'waiting_count': 3, 'minutes_per_person': 5});
      expect(q.displayWaitMinutes, 15);
      final q2 = ServiceQueue.fromRow({'id': 'q', 'business_id': 'b', 'name': 'Q', 'avg_wait_minutes': 6});
      expect(q2.displayWaitMinutes, 6);
    });
  });

  group('errors', () {
    test('database error codes map to translations', () {
      final e = AppException.from(const PostgrestException(message: 'queue_full', code: 'P0001'));
      expect(e.code, 'queue_full');
      expect(e.l10nKey, 'err_queue_full');
      expect(AppException.from(const PostgrestException(message: 'boom')).l10nKey, 'err_unknown');
      expect(AppException.from(const PostgrestException(message: 'denied', code: '42501')).l10nKey, 'err_forbidden');
    });

    test('auth errors', () {
      expect(AppException.from(const AuthException('Invalid login credentials', code: 'invalid_credentials')).code,
          'invalid_credentials');
      expect(AppException.from(const AuthException('x', code: 'user_already_exists')).code, 'email_taken');
      expect(AppException.from(Exception('SocketException: Failed host lookup')).code, 'network');
    });
  });
}
