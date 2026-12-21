import 'package:flutter_test/flutter_test.dart';
import 'package:neta_khel/data/models/leaderboard_entry.dart';
import 'package:neta_khel/data/services/score_service.dart';
import 'package:neta_khel/shared/validators.dart';

void main() {
  group('isValidIndianMobile', () {
    test('accepts 10-digit numbers starting 6-9', () {
      expect(isValidIndianMobile('9876543210'), isTrue);
      expect(isValidIndianMobile('6123456789'), isTrue);
      expect(isValidIndianMobile('7000000000'), isTrue);
      expect(isValidIndianMobile('8999999999'), isTrue);
    });

    test('accepts +91 / 91 / 0 prefixes and spaces', () {
      expect(isValidIndianMobile('+919876543210'), isTrue);
      expect(isValidIndianMobile('+91 98765 43210'), isTrue);
      expect(isValidIndianMobile('919876543210'), isTrue);
      expect(isValidIndianMobile('09876543210'), isTrue);
    });

    test('rejects invalid numbers', () {
      expect(isValidIndianMobile(''), isFalse);
      expect(isValidIndianMobile('1234567890'), isFalse); // starts with 1
      expect(isValidIndianMobile('5876543210'), isFalse); // starts with 5
      expect(isValidIndianMobile('987654321'), isFalse); // too short
      expect(isValidIndianMobile('98765432101'), isFalse); // too long
      expect(isValidIndianMobile('98765abc10'), isFalse);
    });

    test('normalizeIndianMobile strips prefixes', () {
      expect(normalizeIndianMobile('+91 98765 43210'), '9876543210');
      expect(normalizeIndianMobile('09876543210'), '9876543210');
      expect(normalizeIndianMobile('9876543210'), '9876543210');
    });
  });

  group('isValidEmail', () {
    test('accepts normal emails', () {
      expect(isValidEmail('mohit@example.com'), isTrue);
      expect(isValidEmail('a.b+tag@sub.domain.co.in'), isTrue);
      expect(isValidEmail('  spaced@example.org  '), isTrue);
    });

    test('rejects invalid emails', () {
      expect(isValidEmail(''), isFalse);
      expect(isValidEmail('no-at-sign.com'), isFalse);
      expect(isValidEmail('a@b'), isFalse);
      expect(isValidEmail('a@b.c'), isFalse);
      expect(isValidEmail('@example.com'), isFalse);
      expect(isValidEmail('a b@example.com'), isFalse);
    });
  });

  group('isValidAge', () {
    test('accepts 5..120 inclusive', () {
      expect(isValidAge(5), isTrue);
      expect(isValidAge(30), isTrue);
      expect(isValidAge(120), isTrue);
      expect(isValidAge('25'), isTrue);
    });

    test('rejects out of range / non-numeric', () {
      expect(isValidAge(4), isFalse);
      expect(isValidAge(121), isFalse);
      expect(isValidAge(0), isFalse);
      expect(isValidAge(-3), isFalse);
      expect(isValidAge('abc'), isFalse);
      expect(isValidAge(''), isFalse);
      expect(isValidAge(null), isFalse);
    });
  });

  group('passwordOk / isValidName', () {
    test('password needs at least 8 characters', () {
      expect(passwordOk('1234567'), isFalse);
      expect(passwordOk('12345678'), isTrue);
      expect(passwordOk('a longer passphrase'), isTrue);
      expect(passwordOk(''), isFalse);
    });

    test('name must be 2-60 trimmed characters', () {
      expect(isValidName('Al'), isTrue);
      expect(isValidName('A'), isFalse);
      expect(isValidName('  '), isFalse);
      expect(isValidName('x' * 60), isTrue);
      expect(isValidName('x' * 61), isFalse);
    });
  });

  group('ScoreService.sortLeaderboard', () {
    test('sorts by score descending and re-ranks', () {
      final sorted = ScoreService.sortLeaderboard(const <LeaderboardEntry>[
        LeaderboardEntry(rank: 9, name: 'Low', score: 10, gameId: 'g'),
        LeaderboardEntry(rank: 9, name: 'High', score: 99, gameId: 'g'),
        LeaderboardEntry(rank: 9, name: 'Mid', score: 50, gameId: 'g'),
      ]);
      expect(sorted.map((e) => e.name).toList(), <String>['High', 'Mid', 'Low']);
      expect(sorted.map((e) => e.rank).toList(), <int>[1, 2, 3]);
    });

    test('handles empty list', () {
      expect(ScoreService.sortLeaderboard(const <LeaderboardEntry>[]), isEmpty);
    });
  });
}
