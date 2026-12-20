import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruqyahhealing/admin/admin_repository.dart';
import 'package:ruqyahhealing/admin/admin_resources.dart';
import 'package:ruqyahhealing/screens/admin/admin_edit_screen.dart';
import 'package:ruqyahhealing/screens/admin/admin_home_screen.dart';
import 'package:ruqyahhealing/screens/admin/admin_list_screen.dart';
import 'package:ruqyahhealing/theme/app_theme.dart';

/// In-memory documents, so no test touches Firebase.
class _FakeRepo implements AdminRepository {
  final Map<String, Map<String, Map<String, dynamic>>> data = {};
  final updates = <String>[];
  final created = <Map<String, dynamic>>[];
  bool failReads = false;
  bool failWrites = false;

  void seed(String collection, String id, Map<String, dynamic> doc) =>
      (data[collection] ??= {})[id] = doc;

  @override
  Future<int> count(String collection) async {
    if (failReads) throw StateError('offline');
    return (data[collection] ?? {}).length;
  }

  @override
  Future<List<AdminDoc>> list(String collection, {int limit = 300}) async {
    if (failReads) throw StateError('offline');
    return [
      for (final e in (data[collection] ?? {}).entries)
        AdminDoc(e.key, Map<String, dynamic>.from(e.value)),
    ];
  }

  @override
  Future<void> update(String c, String id, Map<String, dynamic> d) async {
    if (failWrites) throw StateError('denied');
    updates.add('$c/$id ${d.keys.toList()..sort()}');
    (data[c] ??= {})[id] = {...?data[c]?[id], ...d};
  }

  @override
  Future<String> create(String c, Map<String, dynamic> d) async {
    if (failWrites) throw StateError('denied');
    created.add(d);
    final id = 'new${created.length}';
    (data[c] ??= {})[id] = d;
    return id;
  }

  @override
  Future<void> delete(String c, String id) async {
    if (failWrites) throw StateError('denied');
    data[c]?.remove(id);
  }
}

AdminResource _res(String key) => kAdminResources.firstWhere((r) => r.key == key);

Future<void> _pump(WidgetTester tester, Widget home, {double textScale = 1}) async {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: home,
    ),
  );
  await tester.pump(const Duration(milliseconds: 100));
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  late _FakeRepo repo;
  setUp(() => repo = _FakeRepo());

  group('form reading', () {
    final lessons = _res('lessons');

    test('an edit returns only what changed', () {
      final r = collectAdminForm(
        _res('courses'),
        original: {'title': 'Tajweed', 'price_bdt': 1200, 'syllabus': [1]},
        text: {
          'title': 'Tajweed',
          'description': '',
          'price_bdt': '1200',
          'level': '',
          'instructor_name': '',
          'thumbnail_url': '',
          'preview_video_url': '',
        },
        choices: {'category_id': null, 'instructor_verified': false},
      );
      expect(r.errors, isEmpty);
      expect(r.changes, isEmpty);

      final changed = collectAdminForm(
        _res('courses'),
        original: {'title': 'Tajweed', 'price_bdt': 1200},
        text: {'title': ' New ', 'price_bdt': '999.5'},
        choices: {'instructor_verified': true},
      );
      expect(changed.changes, {'title': 'New', 'price_bdt': 999.5, 'instructor_verified': true});
      // Fields the form does not show are never in the changes.
      expect(changed.changes.containsKey('syllabus'), isFalse);
    });

    test('a bad form says what is wrong', () {
      final r = collectAdminForm(
        lessons,
        original: null,
        text: {'title': '', 'duration_minutes': '2.5', 'order': 'x', 'thumbnail_url': 'nope'},
        choices: {'category_id': 'quran', 'kind': 'video'},
      );
      expect(r.errors.keys, containsAll(['title', 'duration_minutes', 'order', 'thumbnail_url']));
    });

    test('a create returns every filled field', () {
      final r = collectAdminForm(
        _res('wallpapers'),
        original: null,
        text: {'title': 'Mosque', 'image_url': 'https://x/m.jpg', 'thumb_url': '', 'category': ''},
        choices: {'active': true},
      );
      expect(r.errors, isEmpty);
      expect(r.changes, {'title': 'Mosque', 'image_url': 'https://x/m.jpg', 'active': true});
    });

    test('a list is split into lines', () {
      final r = collectAdminForm(
        _res('therapists'),
        original: {'name': 'A', 'verified_status': 'pending', 'price_per_session': 500, 'specialties': ['x']},
        text: {
          'name': 'A',
          'specialties': 'Hijama\n\n Ruqyah ',
          'price_per_session': '500',
          'profile_image_url': '',
          'experience_years': '',
          'rating': '',
        },
        choices: {'verified_status': 'pending'},
      );
      expect(r.changes, {'specialties': ['Hijama', 'Ruqyah']});
    });
  });

  group('screens', () {
    testWidgets('home shows each collection with its count', (tester) async {
      repo.seed('users', 'u1', {'name': 'A'});
      repo.seed('users', 'u2', {'name': 'B'});
      repo.seed('courses', 'c1', {'title': 'T'});
      await _pump(tester, AdminHomeScreen(repository: repo));
      expect(find.text('Users'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('Wallpapers'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('home says when counts cannot be read', (tester) async {
      repo.failReads = true;
      await _pump(tester, AdminHomeScreen(repository: repo));
      expect(find.textContaining('Some counts could not be read'), findsOneWidget);
    });

    testWidgets('list searches, opens a document and saves an edit', (tester) async {
      repo.seed('learn_lessons', 'l1', {'title': 'Noon sakinah', 'category_id': 'quran', 'kind': 'video', 'order': 2});
      repo.seed('learn_lessons', 'l2', {'title': 'Cupping safety', 'category_id': 'hijama', 'kind': 'article', 'order': 1});
      await _pump(tester, AdminListScreen(resource: _res('lessons'), repository: repo));
      // Sorted by `order`.
      expect(tester.getTopLeft(find.text('Cupping safety')).dy, lessThan(tester.getTopLeft(find.text('Noon sakinah')).dy));

      await tester.enterText(find.byType(TextField).first, 'noon');
      await tester.pump();
      expect(find.text('Cupping safety'), findsNothing);

      await tester.tap(find.text('Noon sakinah'));
      await tester.pumpAndSettle();
      expect(find.text('Edit lesson'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'Title *'), 'Noon sakinah and tanween');
      await tester.tap(find.text('Save changes'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(repo.updates, ["learn_lessons/l1 [title]"]);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      await tester.pumpAndSettle();
      expect(find.text('Noon sakinah and tanween'), findsOneWidget);
    });

    testWidgets('a new wallpaper is created with a date, and a bad one is refused', (tester) async {
      await _pump(tester, AdminEditScreen(resource: _res('wallpapers'), repository: repo));
      await tester.tap(find.text('Create'));
      await tester.pump();
      expect(find.text('Required.'), findsNWidgets(2));
      expect(repo.created, isEmpty);

      await tester.enterText(find.widgetWithText(TextField, 'Title *'), 'Mosque');
      await tester.enterText(find.widgetWithText(TextField, 'Image URL *'), 'https://x/m.jpg');
      await tester.tap(find.text('Create'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(repo.created.single['title'], 'Mosque');
      expect(repo.created.single['active'], true);
      expect(repo.created.single['created_at'], isA<String>());
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
    });

    testWidgets('a new Ruqyah topic starts shown in the app', (tester) async {
      await _pump(tester, AdminEditScreen(resource: _res('ruqyah_topics'), repository: repo));
      await tester.enterText(find.widgetWithText(TextField, 'Title *'), 'Morning adhkar');
      await tester.enterText(find.widgetWithText(TextField, 'Verses and duas *'), '2:255\n113:1');
      await tester.tap(find.text('Create'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(repo.created.single['published'], true);
      expect(repo.created.single['refs'], ['2:255', '113:1']);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
    });

    testWidgets('delete asks first, then removes', (tester) async {
      repo.seed('wallpapers', 'w1', {'title': 'Mosque'});
      await _pump(tester, AdminListScreen(resource: _res('wallpapers'), repository: repo));
      await tester.tap(find.byTooltip('Delete Mosque'));
      await tester.pumpAndSettle();
      expect(find.text('Delete this wallpaper?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(repo.data['wallpapers']!.containsKey('w1'), isTrue);

      await tester.tap(find.byTooltip('Delete Mosque'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(repo.data['wallpapers']!.containsKey('w1'), isFalse);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
    });

    testWidgets('revoking a practitioner code clears it from the profile', (tester) async {
      repo.seed('doctor_codes', 'ABCD2345', {'uid': 'dr1', 'name': 'Dr', 'role': 'doctor'});
      repo.seed('users', 'dr1', {'name': 'Dr', 'share_code': 'ABCD2345'});
      await _pump(tester, AdminListScreen(resource: _res('doctor_codes'), repository: repo));
      await tester.tap(find.byTooltip('Delete Dr'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(repo.data['users']!['dr1']!['share_code'], '');
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
    });

    testWidgets('a failed load offers Retry; a failed save keeps the form', (tester) async {
      repo.failReads = true;
      await _pump(tester, AdminListScreen(resource: _res('orders'), repository: repo));
      expect(find.text('Retry'), findsOneWidget);
      repo.failReads = false;
      repo.seed('orders', 'o1', {'order_id': 'o1', 'order_status': 'processing'});
      await tester.tap(find.text('Retry'));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('o1'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());

      repo.failWrites = true;
      await _pump(
        tester,
        AdminEditScreen(
          resource: _res('orders'),
          repository: repo,
          doc: const AdminDoc('o1', {'order_id': 'o1', 'order_status': 'processing'}),
        ),
      );
      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('shipped').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save changes'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Save changes'), findsOneWidget);
      expect(find.text('Not saved'), findsOneWidget);
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
    });

    testWidgets('fits a small phone with large text', (tester) async {
      repo.seed('courses', 'c1', {'title': 'A rather long course title for a small screen', 'price_bdt': 1200});
      await _pump(tester, AdminHomeScreen(repository: repo), textScale: 2);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, AdminListScreen(resource: _res('courses'), repository: repo), textScale: 2);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await _pump(
        tester,
        AdminEditScreen(
          resource: _res('courses'),
          repository: repo,
          doc: const AdminDoc('c1', {'title': 'A rather long course title', 'price_bdt': 1200}),
        ),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
