import 'package:flutter_inspector_kit/src/models/database_entry.dart';
import 'package:flutter_inspector_kit/src/models/database_operation.dart';
import 'package:flutter_inspector_kit/src/models/timestamped_entry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DatabaseEntry', () {
    final fixedTime = DateTime(2026, 6, 27, 14, 30, 1, 123);

    test('implements TimestampedEntry', () {
      final entry = DatabaseEntry(
        operation: DatabaseOperation.query,
        tableName: 'users',
        timestamp: fixedTime,
      );
      expect(entry, isA<TimestampedEntry>());
    });

    test('displayTime returns HH:mm:ss.mmm format', () {
      final entry = DatabaseEntry(
        operation: DatabaseOperation.query,
        tableName: 'users',
        timestamp: fixedTime,
      );
      // fixedTime = DateTime(2026, 6, 27, 14, 30, 1, 123) → 14:30:01.123
      expect(entry.displayTime, '14:30:01.123');
    });

    test('displayTime pads single-digit components', () {
      final entry = DatabaseEntry(
        operation: DatabaseOperation.insert,
        tableName: 'orders',
        timestamp: DateTime(2026, 1, 1, 9, 5, 3, 7),
      );
      expect(entry.displayTime, '09:05:03.007');
    });

    group('id', () {
      test('generates monotonically increasing db_<seq> ids', () {
        final a = DatabaseEntry(
          operation: DatabaseOperation.query,
          tableName: 'users',
          timestamp: fixedTime,
        );
        final b = DatabaseEntry(
          operation: DatabaseOperation.query,
          tableName: 'orders',
          timestamp: fixedTime,
        );
        expect(a.id, matches(RegExp(r'^db_\d+$')));
        expect(b.id, matches(RegExp(r'^db_\d+$')));
        expect(
          int.parse(b.id.split('_').last),
          greaterThan(int.parse(a.id.split('_').last)),
        );
      });

      test('copyWith inherits original id', () {
        final original = DatabaseEntry(
          operation: DatabaseOperation.query,
          tableName: 'users',
          timestamp: fixedTime,
        );
        final copy = original.copyWith(affectedRows: 3);
        expect(copy.id, original.id);
      });

      test('excluded from operator == and hashCode', () {
        final a = DatabaseEntry(
          operation: DatabaseOperation.query,
          tableName: 'users',
          timestamp: fixedTime,
        );
        final b = DatabaseEntry(
          operation: DatabaseOperation.query,
          tableName: 'users',
          timestamp: fixedTime,
        );
        expect(a.id, isNot(b.id));
        expect(a, equals(b));
        expect(a.hashCode, b.hashCode);
      });
    });
  });
}
