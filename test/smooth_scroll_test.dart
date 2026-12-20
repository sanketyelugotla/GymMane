import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gymmane/app/gymmane_app.dart';
import 'package:gymmane/l10n/l10n.dart';
import 'package:gymmane/services/local_store.dart';
import 'package:gymmane/services/progress_reminder.dart';
import 'package:gymmane/state/fit_state.dart';
import 'package:gymmane/widgets/fairy_lights.dart';
import 'package:gymmane/widgets/glass.dart';
import 'package:gymmane/widgets/snow.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final snow = SnowLayerState.controller;

  tearDown(() {
    pageMoving.value = false;
    fineEffects = false;
    snow.flakes.clear();
    snow.setBar(null);
  });

  int liveBlurs(WidgetTester tester) =>
      tester.widgetList<BackdropFilter>(find.byType(BackdropFilter)).where((b) => b.enabled).length;

  Future<void> snowing(WidgetTester tester) => tester.pumpWidget(const Directionality(
        textDirection: TextDirection.ltr,
        child: SnowLayer(active: true, bar: null, front: false),
      ));

  testWidgets('snow moves about 30 times a second, not on every frame', (tester) async {
    await snowing(tester);
    var steps = 0;
    void count() => steps++;
    snow.addListener(count);
    for (var i = 0; i < 125; i++) {
      await tester.pump(const Duration(milliseconds: 8));
    }
    snow.removeListener(count);
    expect(steps, inInclusiveRange(20, 34));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('snow waits while the page moves and goes on afterwards', (tester) async {
    await snowing(tester);
    for (var i = 0; i < 100; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    List<double> spots() => [for (final f in snow.flakes) f.y];
    expect(spots(), isNotEmpty);
    pageMoving.value = true;
    await tester.pump(const Duration(milliseconds: 40));
    final held = spots();
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(spots(), held);
    pageMoving.value = false;
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(spots(), isNot(held));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('fairy lights at rest leave most frames free', (tester) async {
    await tester.pumpWidget(const Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: SizedBox(width: 300, height: 90, child: FairyLights(child: SizedBox.expand()))),
    ));
    for (var i = 0; i < 900; i++) {
      await tester.pump(const Duration(milliseconds: 8));
    }
    var busy = 0;
    for (var i = 0; i < 125; i++) {
      if (tester.binding.hasScheduledFrame) busy++;
      await tester.pump(const Duration(milliseconds: 8));
    }
    expect(busy, lessThan(40));
    await tester.pumpWidget(const SizedBox());
  });

  group('blur', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await Store.instance.init();
      ProgressReminder.instance.enabled = false;
      setAppLanguage('en');
      fit.onboarded = true;
      fit.session = null;
      fit.festiveOn = false;
      fit.route = 'exercises';
    });

    tearDown(() {
      fit.festiveOn = true;
      fit.persistNow();
    });

    for (final fine in [false, true]) {
      testWidgets(fine ? 'the best quality keeps the blur live' : 'the blur rests while the list scrolls', (tester) async {
        await tester.pumpWidget(const GymManeApp());
        await tester.pumpAndSettle();
        fineEffects = fine;
        final still = liveBlurs(tester);
        expect(still, greaterThan(0));
        final drag = await tester.startGesture(const Offset(400, 400));
        await drag.moveBy(const Offset(0, -60));
        await drag.moveBy(const Offset(0, -60));
        await tester.pump();
        expect(liveBlurs(tester), fine ? greaterThan(0) : 0);
        await drag.up();
        await tester.pumpAndSettle();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pump();
        expect(liveBlurs(tester), greaterThanOrEqualTo(still));
      });
    }

    testWidgets('the blur rests while tabs change and comes back', (tester) async {
      await tester.pumpWidget(const GymManeApp());
      await tester.pumpAndSettle();
      fit.goProgress();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(liveBlurs(tester), 0);
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump();
      expect(liveBlurs(tester), greaterThan(0));
    });
  });
}
