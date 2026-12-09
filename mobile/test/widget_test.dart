import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nova_mobile/core/cache_storage.dart';
import 'package:nova_mobile/core/session_storage.dart';
import 'package:nova_mobile/features/home/main_shell.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Admin sees Admin tab and member does not', (tester) async {
    SharedPreferences.setMockInitialValues({});

    const memberSession = UserSession(
      userId: 1,
      fullName: 'Demo Member',
      email: 'member@nova.test',
      role: 'member',
      permissions: ['announcement:read', 'event:read', 'event:register', 'sparrow:apply'],
      token: 'tok',
    );

    await tester.pumpWidget(const MaterialApp(home: MainShell(session: memberSession)));
    expect(find.text('Admin'), findsNothing);
    expect(find.text('Sparrow'), findsOneWidget);

    const adminSession = UserSession(
      userId: 3,
      fullName: 'Demo Admin',
      email: 'admin@nova.test',
      role: 'admin',
      permissions: ['announcement:read', 'announcement:manage'],
      token: 'tok',
    );

    await tester.pumpWidget(const MaterialApp(home: MainShell(session: adminSession)));
    expect(find.text('Admin'), findsOneWidget);
  });

  test('CacheStorage isolates per user and SessionStorage.clear removes cache', () async {
    SharedPreferences.setMockInitialValues({});

    const session = UserSession(
      userId: 42,
      fullName: 'Test User',
      email: 'test@nova.test',
      role: 'member',
      permissions: ['announcement:read'],
      token: 'jwt-token',
    );
    await SessionStorage.save(session);
    await CacheStorage.saveAnnouncements(42, [
      {'id': 1, 'title': 'Hello'}
    ]);
    await CacheStorage.saveEvents(42, [
      {'id': 2, 'title': 'Meetup'}
    ]);
    await CacheStorage.saveProfile(42, {'id': 42, 'full_name': 'Test User'});

    expect((await CacheStorage.readAnnouncements(42))?.length, 1);
    expect((await CacheStorage.readEvents(42))?.length, 1);
    expect((await CacheStorage.readProfile(42))?['full_name'], 'Test User');
    expect(await CacheStorage.readAnnouncements(99), isNull);

    await SessionStorage.clear();
    expect(await CacheStorage.readAnnouncements(42), isNull);
    expect(await CacheStorage.readEvents(42), isNull);
    expect(await CacheStorage.readProfile(42), isNull);
    expect(await SessionStorage.load(), isNull);
  });
}
