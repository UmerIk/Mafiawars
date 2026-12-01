// Created by Hamza Ali on 2026-11-27.
import 'package:flutter_test/flutter_test.dart';
import 'package:my_flutter_app/features/auth/data/models/user_model.dart';
import 'package:my_flutter_app/features/auth/domain/display_name_search.dart';

void main() {
  test('a saved profile keeps its spelling and indexes the lowercase name', () {
    final profile = UserModel(
      uid: 'agent',
      displayName: 'Hamza Ali',
      avatarUrl: '',
      createdAt: DateTime.utc(2026),
    );

    final data = profile.toFirestore();
    expect(data['displayName'], 'Hamza Ali');
    expect(data[UserModel.displayNameSearchField], 'hamza ali');
    expect(normalizeDisplayName('  HAMZA Al  '), 'hamza al');
  });

  test('legacy queries include common casing and preserve the typed spelling',
      () {
    expect(legacyDisplayNamePrefixes('  hAmZa aL '), {
      'hAmZa aL',
      'hamza al',
      'Hamza Al',
      'HAMZA AL',
    });
    expect(legacyDisplayNamePrefixes('   '), isEmpty);
  });

  test('exclusive prefix bound includes full names and Unicode suffixes', () {
    const prefix = 'Hamza';
    final end = displayNamePrefixEnd(prefix)!;
    expect(end, 'Hamzb');
    expect('Hamza Ali'.compareTo(end), lessThan(0));
    expect('Hamza🚀'.compareTo(end), lessThan(0));
    expect('Hamzb'.compareTo(end), 0);
    expect(displayNamePrefixEnd('A\u{10FFFF}'), 'B');
    expect(displayNamePrefixEnd('\uD7FF'), '\uE000');
    expect(displayNamePrefixEnd('\u{10FFFF}'), isNull);
  });
}
