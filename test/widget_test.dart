// Smoke test: ensure app boots without crashing.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:snake_battle/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('snake tail and neck sprites stay narrower than the body', () {
    final snake = SnakeEntity(
      body: List<Offset>.generate(
        10,
        (index) => Offset(400 + index * 20.0, 500),
      ),
      color: Colors.green,
      skinId: 'default',
      isPlayer: true,
    );

    final tailTaper = SnakeBodyGeometry.taper(snake, 0);
    final middleTaper = SnakeBodyGeometry.taper(snake, 4);
    final neckTaper = SnakeBodyGeometry.taper(snake, 9);
    final tailWidth = SnakeBodyGeometry.spriteCrossSection(20, tailTaper);
    final middleWidth = SnakeBodyGeometry.spriteCrossSection(20, middleTaper);
    final neckWidth = SnakeBodyGeometry.spriteCrossSection(20, neckTaper);

    expect(tailTaper, lessThan(middleTaper));
    expect(neckTaper, lessThan(middleTaper));
    expect(tailWidth, lessThan(middleWidth));
    expect(neckWidth, lessThan(middleWidth));
    expect(middleWidth, 16.4);
  });

  test('all 5000 campaign profiles are deterministic and bounded', () {
    expect(StageCampaign.count, 5000);
    for (var stage = 1; stage <= StageCampaign.count; stage++) {
      final profile = StageCampaign.profile(stage);
      final repeated = StageCampaign.profile(stage);

      expect(profile.challengeId, ((stage - 1) % StageCampaign.challengeCount) + 1);
      expect(profile.seed, repeated.seed);
      expect(profile.objective, inInclusiveRange(0, 7));
      expect(profile.biome, inInclusiveRange(0, 5));
      expect(profile.mapStyle, inInclusiveRange(0, 11));
      expect(profile.enemyCount, inInclusiveRange(2, 12));
      expect(profile.foodCount, inInclusiveRange(6, 22));
      expect(profile.obstacleCount, inInclusiveRange(7, 34));
      expect(profile.targetKills, inInclusiveRange(1, profile.enemyCount));
      expect(profile.targetPoints, inInclusiveRange(120, 1419));
      expect(profile.targetFood, inInclusiveRange(3, 18));
      expect(profile.surviveSeconds, inInclusiveRange(20, 160));
      expect(profile.targetLength, inInclusiveRange(7, 26));
      expect(profile.playerLives, inInclusiveRange(1, 5));
      expect(profile.enemySpeed, inInclusiveRange(0.32, 1.10));
      expect(profile.playerSpeed, inInclusiveRange(0.82, 1.24));
      expect(profile.aggression, inInclusiveRange(0.55, 2.70));
      expect(profile.objective, repeated.objective);
      expect(profile.enemyCount, repeated.enemyCount);
      expect(profile.obstacleCount, repeated.obstacleCount);
    }
  });

  test('bundled game images decode and audio files are present', () async {
    final imageAssets = <String>{
      GameAssets.loading,
      ...GameAssets.snakeSprites,
      ...GameSettings.backgrounds.map((background) => background.asset),
      'assets/icon.png',
    };

    for (final asset in imageAssets) {
      final data = await rootBundle.load(asset);
      final codec = await ui.instantiateImageCodec(
        data.buffer.asUint8List(),
        targetWidth: 256,
        targetHeight: 256,
        allowUpscaling: false,
      );
      try {
        final frame = await codec.getNextFrame();
        expect(frame.image.width, greaterThan(0), reason: asset);
        expect(frame.image.height, greaterThan(0), reason: asset);
        frame.image.dispose();
      } finally {
        codec.dispose();
      }
    }

    for (final asset in [
      'assets/audio/music.mp3',
      'assets/audio/eat.mp3',
      'assets/audio/die.mp3',
    ]) {
      final data = await rootBundle.load(asset);
      expect(data.lengthInBytes, greaterThan(0), reason: asset);
    }
  });

  testWidgets('Arabic-capable Noto font is bundled for the app', (
    WidgetTester tester,
  ) async {
    // The font is declared in pubspec.yaml and loaded by Flutter's asset
    // font manifest. Avoid registering it a second time in the test binding.
    await tester.pumpWidget(const SnakeProGame());
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.theme!.textTheme.bodyMedium!.fontFamily, 'NotoSansArabic');
    final font = await rootBundle.load(
      'assets/fonts/NotoSansArabic[wdth,wght].ttf',
    );
    expect(font.lengthInBytes, greaterThan(100000));

    final arabicAndLatinText = TextPainter(
      text: TextSpan(
        text: 'Snake Battle العربية ١٢٣',
        style: app.theme!.textTheme.bodyMedium,
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    expect(arabicAndLatinText.width, greaterThan(0));
    expect(arabicAndLatinText.height, greaterThan(0));
  });

  testWidgets('App builds smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const SnakeProGame());
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.byType(MaterialApp), findsOneWidget);
  });

  testWidgets('Game board fills the viewport and player advances', (
    WidgetTester tester,
  ) async {
    final soundWasEnabled = GameSettings.soundEnabled;
    GameSettings.soundEnabled = false;
    addTearDown(() => GameSettings.soundEnabled = soundWasEnabled);

    await tester.pumpWidget(const MaterialApp(home: GamePlayScreen()));

    final gameCanvas = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is GamePainter,
    );
    final initialPainter =
        tester.widget<CustomPaint>(gameCanvas).painter as GamePainter;
    final initialHead =
        initialPainter.snakes.firstWhere((snake) => snake.isPlayer).head;
    final canvasSize = tester.getSize(gameCanvas);
    expect(canvasSize.width, 800);
    expect(canvasSize.height, greaterThan(300));
    expect(canvasSize.height, lessThan(canvasSize.width));

    await tester.pump(const Duration(milliseconds: 32));

    final interpolatedPainter =
        tester.widget<CustomPaint>(gameCanvas).painter as GamePainter;
    final interpolatingSnake = interpolatedPainter.snakes.firstWhere(
      (snake) => snake.isPlayer,
    );
    expect(interpolatingSnake.movementProgress, greaterThan(0));
    expect(interpolatingSnake.movementProgress, lessThan(20));

    await tester.pump(const Duration(milliseconds: 218));

    final updatedPainter =
        tester.widget<CustomPaint>(gameCanvas).painter as GamePainter;
    final updatedHead =
        updatedPainter.snakes.firstWhere((snake) => snake.isPlayer).head;
    expect(updatedHead, isNot(initialHead));

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Game board adapts to portrait and wide layouts', (
    WidgetTester tester,
  ) async {
    final soundWasEnabled = GameSettings.soundEnabled;
    GameSettings.soundEnabled = false;
    addTearDown(() => GameSettings.soundEnabled = soundWasEnabled);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const MaterialApp(home: GamePlayScreen()));

    Finder gameCanvas() => find.byWidgetPredicate(
          (widget) => widget is CustomPaint && widget.painter is GamePainter,
        );

    var size = tester.getSize(gameCanvas());
    expect(size.width, 390);
    expect(size.height, greaterThan(size.width));
    expect(tester.takeException(), isNull);

    tester.view.physicalSize = const Size(844, 390);
    await tester.pump();

    size = tester.getSize(gameCanvas());
    expect(size.width, 844);
    expect(size.height, closeTo(350, 0.1));
    final leftJoystick =
        tester.getRect(find.byKey(const ValueKey('turbo-joystick')));
    final rightJoystick =
        tester.getRect(find.byKey(const ValueKey('movement-joystick')));
    final dangerBanner =
        tester.getRect(find.byKey(const ValueKey('danger-indicator')));
    final statsPanel =
        tester.getRect(find.byKey(const ValueKey('game-stats-panel')));
    expect(leftJoystick.size.width, closeTo(93.6, 0.1));
    expect(leftJoystick.size.height, closeTo(93.6, 0.1));
    expect(rightJoystick.size.width, closeTo(93.6, 0.1));
    expect(rightJoystick.size.height, closeTo(93.6, 0.1));
    expect(leftJoystick.left, closeTo(14, 0.1));
    expect(rightJoystick.right, closeTo(844 - 14, 0.1));
    expect(leftJoystick.bottom, closeTo(390 - 10, 0.1));
    expect(dangerBanner.bottom, lessThan(statsPanel.top));
    expect(find.text('Advertisement'), findsNothing);
    final bannerRect =
        tester.getRect(find.byKey(const ValueKey('game-ad-banner-slot')));
    expect(bannerRect.height, 40);
    expect(bannerRect.top, closeTo(0, 0.1));
    final canvasRect = tester.getRect(gameCanvas());
    expect(canvasRect.top, closeTo(40, 0.1));
    expect(bannerRect.bottom, closeTo(canvasRect.top, 0.1));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Campaign stages with four or five lives render safely', (
    WidgetTester tester,
  ) async {
    final soundWasEnabled = GameSettings.soundEnabled;
    final vibrationWasEnabled = GameSettings.vibrationEnabled;
    GameSettings.soundEnabled = false;
    GameSettings.vibrationEnabled = false;
    addTearDown(() {
      GameSettings.soundEnabled = soundWasEnabled;
      GameSettings.vibrationEnabled = vibrationWasEnabled;
    });

    final stage = List<int>.generate(StageCampaign.count, (index) => index + 1)
        .firstWhere(
          (number) => StageCampaign.profile(number).playerLives > 3,
        );
    expect(StageCampaign.profile(stage).playerLives, greaterThan(3));

    await tester.pumpWidget(
      MaterialApp(home: GamePlayScreen(stageNumber: stage)),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Dense campaign maps place the requested obstacle count', (
    WidgetTester tester,
  ) async {
    final soundWasEnabled = GameSettings.soundEnabled;
    final vibrationWasEnabled = GameSettings.vibrationEnabled;
    GameSettings.soundEnabled = false;
    GameSettings.vibrationEnabled = false;
    addTearDown(() {
      GameSettings.soundEnabled = soundWasEnabled;
      GameSettings.vibrationEnabled = vibrationWasEnabled;
    });

    final gameCanvas = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is GamePainter,
    );
    for (final mapStyle in [5, 10]) {
      final stage = List<int>.generate(StageCampaign.count, (index) => index + 1)
          .firstWhere((number) {
        final profile = StageCampaign.profile(number);
        return profile.mapStyle == mapStyle && profile.obstacleCount >= 30;
      });
      final profile = StageCampaign.profile(stage);

      await tester.pumpWidget(
        MaterialApp(home: GamePlayScreen(stageNumber: stage)),
      );
      await tester.pump();

      final painter =
          tester.widget<CustomPaint>(gameCanvas).painter as GamePainter;
      expect(
        painter.stageObstacles.length,
        profile.obstacleCount,
        reason: 'Map style $mapStyle on stage $stage',
      );
      expect(
        painter.stageObstacles.every(
          (point) =>
              point.dx >= 100 &&
              point.dx <= 2900 &&
              point.dy >= 100 &&
              point.dy <= 2900,
        ),
        isTrue,
        reason: 'Map style $mapStyle must keep obstacles inside the arena',
      );

      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('Right HUD and joystick respect the system navigation inset', (
    WidgetTester tester,
  ) async {
    final soundWasEnabled = GameSettings.soundEnabled;
    GameSettings.soundEnabled = false;
    addTearDown(() => GameSettings.soundEnabled = soundWasEnabled);
    tester.view.physicalSize = const Size(844, 390);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(
            viewPadding: EdgeInsets.only(right: 32),
            padding: EdgeInsets.only(right: 32),
          ),
          child: const GamePlayScreen(),
        ),
      ),
    );

    final rightJoystick =
        tester.getRect(find.byKey(const ValueKey('movement-joystick')));
    final statsPanel =
        tester.getRect(find.byKey(const ValueKey('game-stats-panel')));
    expect(rightJoystick.right, lessThanOrEqualTo(844 - 14 - 32));
    expect(statsPanel.right, lessThanOrEqualTo(844 - 32));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Player collects food and grows at the next cell', (
    WidgetTester tester,
  ) async {
    final soundWasEnabled = GameSettings.soundEnabled;
    final vibrationWasEnabled = GameSettings.vibrationEnabled;
    GameSettings.soundEnabled = false;
    GameSettings.vibrationEnabled = false;
    addTearDown(() {
      GameSettings.soundEnabled = soundWasEnabled;
      GameSettings.vibrationEnabled = vibrationWasEnabled;
    });

    await tester.pumpWidget(const MaterialApp(home: GamePlayScreen()));
    final gameCanvas = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is GamePainter,
    );
    final painter =
        tester.widget<CustomPaint>(gameCanvas).painter as GamePainter;
    final player = painter.snakes.firstWhere((snake) => snake.isPlayer);
    final originalLength = player.length;
    final originalPoints = GameSettings.totalPoints;

    for (final food in painter.foods) {
      food.pos = const Offset(100, 100);
    }
    painter.foods.first.pos = player.head + const Offset(20, 0);

    await tester.pump(const Duration(milliseconds: 150));

    expect(GameSettings.totalPoints, originalPoints + 10);
    expect(player.length, originalLength + 1);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Stage obstacles respect the initial invulnerability window', (
    WidgetTester tester,
  ) async {
    final soundWasEnabled = GameSettings.soundEnabled;
    final vibrationWasEnabled = GameSettings.vibrationEnabled;
    GameSettings.soundEnabled = false;
    GameSettings.vibrationEnabled = false;
    addTearDown(() {
      GameSettings.soundEnabled = soundWasEnabled;
      GameSettings.vibrationEnabled = vibrationWasEnabled;
    });

    await tester.pumpWidget(
      const MaterialApp(home: GamePlayScreen(stageNumber: 1)),
    );
    final gameCanvas = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is GamePainter,
    );
    final painter =
        tester.widget<CustomPaint>(gameCanvas).painter as GamePainter;
    final player = painter.snakes.firstWhere((snake) => snake.isPlayer);

    // Put an obstacle directly in the player's first movement cell while the
    // three-second spawn protection is active.
    painter.stageObstacles
      ..clear()
      ..add(player.head + const Offset(20, 0));
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.textContaining('Health:'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Player collision reduces health after invincibility ends', (
    WidgetTester tester,
  ) async {
    final soundWasEnabled = GameSettings.soundEnabled;
    final vibrationWasEnabled = GameSettings.vibrationEnabled;
    GameSettings.soundEnabled = false;
    GameSettings.vibrationEnabled = false;
    addTearDown(() {
      GameSettings.soundEnabled = soundWasEnabled;
      GameSettings.vibrationEnabled = vibrationWasEnabled;
    });

    await tester.pumpWidget(const MaterialApp(home: GamePlayScreen()));
    var gameCanvas = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is GamePainter,
    );
    var painter = tester.widget<CustomPaint>(gameCanvas).painter as GamePainter;
    final player = painter.snakes.firstWhere((snake) => snake.isPlayer);
    final enemies = painter.snakes.where((snake) => !snake.isPlayer).toList();
    for (final enemy in enemies) {
      enemy.alive = false;
    }
    for (final food in painter.foods) {
      food.pos = const Offset(100, 100);
    }

    await tester.pump(const Duration(seconds: 3, milliseconds: 100));

    gameCanvas = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is GamePainter,
    );
    painter = tester.widget<CustomPaint>(gameCanvas).painter as GamePainter;
    final collisionTarget = player.head + const Offset(20, 0);
    final enemy = enemies.first;
    enemy.alive = true;
    enemy.body
      ..clear()
      ..addAll(List<Offset>.filled(5, collisionTarget));

    await tester.pump(const Duration(milliseconds: 150));

    expect(find.text('Health: 2 / 3'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Equal-sized body contact does not grow the enemy', (
    WidgetTester tester,
  ) async {
    final soundWasEnabled = GameSettings.soundEnabled;
    final vibrationWasEnabled = GameSettings.vibrationEnabled;
    GameSettings.soundEnabled = false;
    GameSettings.vibrationEnabled = false;
    addTearDown(() {
      GameSettings.soundEnabled = soundWasEnabled;
      GameSettings.vibrationEnabled = vibrationWasEnabled;
    });

    await tester.pumpWidget(const MaterialApp(home: GamePlayScreen()));
    var gameCanvas = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is GamePainter,
    );
    var painter = tester.widget<CustomPaint>(gameCanvas).painter as GamePainter;
    final player = painter.snakes.firstWhere((snake) => snake.isPlayer);
    final enemies = painter.snakes.where((snake) => !snake.isPlayer).toList();
    for (final enemy in enemies) {
      enemy.alive = false;
    }
    for (final food in painter.foods) {
      food.pos = const Offset(100, 100);
    }

    await tester.pump(const Duration(seconds: 3, milliseconds: 100));
    gameCanvas = find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is GamePainter,
    );
    painter = tester.widget<CustomPaint>(gameCanvas).painter as GamePainter;
    final enemy = enemies.first;
    final originalLength = player.length;
    final collisionTarget = player.head + const Offset(20, 0);
    enemy
      ..alive = true
      ..angle = 0;
    enemy.body
      ..clear()
      ..addAll([
        collisionTarget,
        collisionTarget + const Offset(20, 0),
        collisionTarget + const Offset(40, 0),
        collisionTarget + const Offset(60, 0),
        collisionTarget + const Offset(80, 0),
      ]);

    await tester.pump(const Duration(milliseconds: 150));

    expect(enemy.length, originalLength);
    expect(find.text('Health: 2 / 3'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test(
      'Enemy skin replaces source sprite color without affecting food or background',
      () async {
    final textureRecorder = ui.PictureRecorder();
    Canvas(textureRecorder).drawRect(
      const Rect.fromLTWH(0, 0, 32, 32),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF102008),
            Color(0xFF40C020),
            Color(0xFFE0FF69),
          ],
          stops: [0, 0.55, 1],
        ).createShader(const Rect.fromLTWH(0, 0, 32, 32)),
    );
    final texture = await textureRecorder.endRecording().toImage(32, 32);
    final player = SnakeEntity(
      body: const [Offset(460, 500), Offset(480, 500), Offset(500, 500)],
      color: Colors.green,
      skinId: 'default',
      isPlayer: true,
    );
    final enemy = SnakeEntity(
      body: const [Offset(580, 500), Offset(600, 500), Offset(620, 500)],
      color: Colors.blue,
      skinId: 'ocean',
    );
    final painter = GamePainter(
      [player, enemy],
      [FoodItem(pos: const Offset(520, 500), color: Colors.yellow)],
      worldSize: const Size(1000, 1000),
      worldCellSize: 20,
      backgroundImage: null,
      backgroundColor: Colors.purple,
      headImage: texture,
      body1Image: texture,
      body2Image: texture,
      tailImage: texture,
      shakeOffset: 0,
    );
    final recorder = ui.PictureRecorder();
    painter.paint(Canvas(recorder), const Size(400, 400));
    final rendered = await recorder.endRecording().toImage(400, 400);
    final pixels =
        await rendered.toByteData(format: ui.ImageByteFormat.rawRgba);
    expect(pixels, isNotNull);

    Color pixelAt(int x, int y) {
      final offset = (y * 400 + x) * 4;
      return Color.fromARGB(
        pixels!.getUint8(offset + 3),
        pixels.getUint8(offset),
        pixels.getUint8(offset + 1),
        pixels.getUint8(offset + 2),
      );
    }

    final playerBodyColor = pixelAt(180, 200);
    final enemyBodyColor = pixelAt(300, 200);
    final backgroundColor = pixelAt(10, 10);
    final foodColor = pixelAt(220, 200);
    final playerArgb = playerBodyColor.toARGB32();
    final enemyArgb = enemyBodyColor.toARGB32();
    expect((playerArgb >> 8) & 0xFF, greaterThan(playerArgb & 0xFF));
    expect((playerArgb >> 8) & 0xFF, greaterThan((playerArgb >> 16) & 0xFF));
    expect(enemyArgb & 0xFF, greaterThan((enemyArgb >> 8) & 0xFF));
    expect(enemyArgb & 0xFF, greaterThan((enemyArgb >> 16) & 0xFF));
    expect(backgroundColor.toARGB32(), Colors.purple.toARGB32());
    expect(foodColor.toARGB32(), Colors.yellow.toARGB32());

    expect(enemyBodyColor, isNot(const Color(0xFFAAAAAA)));
    final enemyShading = [
      for (var y = 190; y < 211; y++)
        for (var x = 290; x < 311; x++)
          if (pixelAt(x, y).b > pixelAt(x, y).g)
            pixelAt(x, y).computeLuminance(),
    ];
    expect(enemyShading, isNotEmpty);
    expect(
      enemyShading.reduce(math.max) - enemyShading.reduce(math.min),
      greaterThan(0.1),
    );

    texture.dispose();
    rendered.dispose();
  });

  test('Selected Ocean skin tints player head body and tail', () async {
    final textureRecorder = ui.PictureRecorder();
    Canvas(textureRecorder).drawRect(
      const Rect.fromLTWH(0, 0, 32, 32),
      Paint()..color = const Color(0xFFC0C0C0),
    );
    final texture = await textureRecorder.endRecording().toImage(32, 32);
    final player = SnakeEntity(
      body: const [Offset(460, 500), Offset(480, 500), Offset(500, 500)],
      color: const Color(0xFF2196F3),
      skinId: 'ocean',
      isPlayer: true,
    );
    final painter = GamePainter(
      [player],
      const [],
      worldSize: const Size(1000, 1000),
      worldCellSize: 20,
      backgroundImage: null,
      backgroundColor: Colors.purple,
      headImage: texture,
      body1Image: texture,
      body2Image: texture,
      tailImage: texture,
      shakeOffset: 0,
    );
    final recorder = ui.PictureRecorder();
    painter.paint(Canvas(recorder), const Size(400, 400));
    final rendered = await recorder.endRecording().toImage(400, 400);
    final pixels =
        await rendered.toByteData(format: ui.ImageByteFormat.rawRgba);
    expect(pixels, isNotNull);

    Color pixelAt(int x, int y) {
      final offset = (y * 400 + x) * 4;
      return Color.fromARGB(
        pixels!.getUint8(offset + 3),
        pixels.getUint8(offset),
        pixels.getUint8(offset + 1),
        pixels.getUint8(offset + 2),
      );
    }

    for (final sample in [
      pixelAt(160, 200),
      pixelAt(180, 200),
      pixelAt(200, 200),
    ]) {
      expect(sample.b, greaterThan(sample.g));
      expect(sample.g, greaterThan(sample.r));
    }

    texture.dispose();
    rendered.dispose();
  });

  test('Minimap colors stay fixed and repaint clears old player positions',
      () async {
    final player = SnakeEntity(
      body: [const Offset(200, 500), const Offset(220, 500)],
      color: Colors.blue,
      skinId: 'default',
      isPlayer: true,
    );
    final enemy = SnakeEntity(
      body: [const Offset(300, 500)],
      color: Colors.green,
      skinId: 'ocean',
    );
    final painter = MinimapPainter(
      snakes: [player, enemy],
      foods: const [],
      worldSize: const Size(1000, 1000),
    );
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    painter.paint(canvas, const Size(100, 100));
    player.body
      ..[0] = const Offset(700, 500)
      ..[1] = const Offset(720, 500);
    painter.paint(canvas, const Size(100, 100));
    final rendered = await recorder.endRecording().toImage(100, 100);
    final pixels =
        await rendered.toByteData(format: ui.ImageByteFormat.rawRgba);
    expect(pixels, isNotNull);

    Color pixelAt(int x, int y) {
      final offset = (y * 100 + x) * 4;
      return Color.fromARGB(
        pixels!.getUint8(offset + 3),
        pixels.getUint8(offset),
        pixels.getUint8(offset + 1),
        pixels.getUint8(offset + 2),
      );
    }

    expect(pixelAt(20, 50).g, 0);
    expect(pixelAt(70, 50).toARGB32(), Colors.green.toARGB32());
    expect(pixelAt(71, 50).g, greaterThan(0.5));
    expect(pixelAt(30, 50).toARGB32(), Colors.red.toARGB32());
    rendered.dispose();
  });

  testWidgets('Movement joystick turns without allowing an immediate reverse', (
    WidgetTester tester,
  ) async {
    final soundWasEnabled = GameSettings.soundEnabled;
    GameSettings.soundEnabled = false;
    addTearDown(() => GameSettings.soundEnabled = soundWasEnabled);

    await tester.pumpWidget(const MaterialApp(home: GamePlayScreen()));

    Future<double> playerAngle() async {
      final gameCanvas = find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.painter is GamePainter,
      );
      final painter =
          tester.widget<CustomPaint>(gameCanvas).painter as GamePainter;
      return painter.snakes.firstWhere((snake) => snake.isPlayer).angle;
    }

    Future<void> dragToDirection(double expectedAngle) async {
      final joystick = find.byKey(const ValueKey('movement-joystick'));
      final center = tester.getRect(joystick).center;
      final direction = Offset(
        math.cos(expectedAngle) * 20,
        math.sin(expectedAngle) * 20,
      );
      final gesture = await tester.startGesture(center);
      await gesture.moveTo(center + direction);
      await tester.pump();
      await gesture.up();
      for (var frame = 0; frame < 30; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        if ((await playerAngle() - expectedAngle).abs() < 0.01) return;
      }
      expect(await playerAngle(), closeTo(expectedAngle, 0.01));
    }

    final movementJoystick = find.byKey(const ValueKey('movement-joystick'));
    final turboJoystick = find.byKey(const ValueKey('turbo-joystick'));
    final minimap = find.byKey(const ValueKey('game-minimap'));
    expect(movementJoystick, findsOneWidget);
    expect(turboJoystick, findsOneWidget);
    expect(minimap, findsOneWidget);
    expect(tester.getSize(minimap).width, greaterThan(60));
    final movementJoystickSize = tester.getSize(movementJoystick);
    final turboJoystickSize = tester.getSize(turboJoystick);
    // Joysticks intentionally scale down in landscape layouts to preserve
    // usable board space; verify their responsive bounds and matching sizes.
    expect(movementJoystickSize.width, inInclusiveRange(69.6, 120.0));
    expect(movementJoystickSize.height, movementJoystickSize.width);
    expect(turboJoystickSize, movementJoystickSize);

    await dragToDirection(0);
    expect(await playerAngle(), closeTo(0, 0.01));

    final joystickCenter =
        tester.getRect(find.byKey(const ValueKey('movement-joystick'))).center;
    final shortDrag = await tester.startGesture(joystickCenter);
    await shortDrag.moveTo(joystickCenter + const Offset(0, -8));
    await tester.pump();
    for (var frame = 0; frame < 30; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      if ((await playerAngle() + math.pi / 2).abs() < 0.01) break;
    }
    expect(await playerAngle(), closeTo(-math.pi / 2, 0.01));
    await shortDrag.up();

    await dragToDirection(-math.pi / 2);
    expect(await playerAngle(), closeTo(-math.pi / 2, 0.01));

    await dragToDirection(math.pi);
    expect(await playerAngle(), closeTo(math.pi, 0.01));

    await dragToDirection(math.pi / 2);
    expect(await playerAngle(), closeTo(math.pi / 2, 0.01));

    await dragToDirection(0);
    expect(await playerAngle(), closeTo(0, 0.01));

    await dragToDirection(0);
    expect(await playerAngle(), closeTo(0, 0.01));

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Direction changes move the player and turbo increases speed', (
    WidgetTester tester,
  ) async {
    final soundWasEnabled = GameSettings.soundEnabled;
    final vibrationWasEnabled = GameSettings.vibrationEnabled;
    GameSettings.soundEnabled = false;
    GameSettings.vibrationEnabled = false;
    addTearDown(() {
      GameSettings.soundEnabled = soundWasEnabled;
      GameSettings.vibrationEnabled = vibrationWasEnabled;
    });

    await tester.pumpWidget(const MaterialApp(home: GamePlayScreen()));

    Finder gameCanvas() => find.byWidgetPredicate(
          (widget) => widget is CustomPaint && widget.painter is GamePainter,
        );
    SnakeEntity player() =>
        (tester.widget<CustomPaint>(gameCanvas()).painter! as GamePainter)
            .snakes
            .firstWhere((snake) => snake.isPlayer);

    Future<void> turnAndMove(
      double expectedAngle, {
      double? dxDirection,
      double? dyDirection,
    }) async {
      final joystick = find.byKey(const ValueKey('movement-joystick'));
      final center = tester.getRect(joystick).center;
      final gesture = await tester.startGesture(center);
      await gesture.moveTo(
        center +
            Offset(math.cos(expectedAngle) * 20, math.sin(expectedAngle) * 20),
      );
      await tester.pump();
      await gesture.up();
      for (var frame = 0; frame < 30; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        if ((player().angle - expectedAngle).abs() < 0.01) break;
      }
      expect(player().angle, closeTo(expectedAngle, 0.01));

      final start = player().head;
      await tester.pump(const Duration(milliseconds: 220));
      final end = player().head;
      if (dxDirection != null) {
        expect((end.dx - start.dx) * dxDirection, greaterThan(10));
      }
      if (dyDirection != null) {
        expect((end.dy - start.dy) * dyDirection, greaterThan(10));
      }
    }

    await turnAndMove(-math.pi / 2, dyDirection: -1);
    await turnAndMove(math.pi, dxDirection: -1);
    await turnAndMove(math.pi / 2, dyDirection: 1);
    await turnAndMove(0, dxDirection: 1);

    await tester.pump(const Duration(milliseconds: 250));
    final normalHead = player().head;
    final normalProgress = player().movementProgress;
    await tester.pump(const Duration(milliseconds: 250));
    final normalDistance = player().head.dx -
        normalHead.dx +
        player().movementProgress -
        normalProgress;

    final turboCenter =
        tester.getRect(find.byKey(const ValueKey('turbo-joystick'))).center;
    final turboGesture = await tester.startGesture(turboCenter);
    await turboGesture.moveTo(turboCenter + const Offset(20, 0));
    final movementCenter =
        tester.getRect(find.byKey(const ValueKey('movement-joystick'))).center;
    final movementGesture = await tester.startGesture(movementCenter);
    await movementGesture.moveTo(movementCenter + const Offset(20, 0));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    final turboHead = player().head;
    final turboProgress = player().movementProgress;
    await tester.pump(const Duration(milliseconds: 250));
    final turboDistance = player().head.dx -
        turboHead.dx +
        player().movementProgress -
        turboProgress;
    await turboGesture.up();
    await movementGesture.up();
    await tester.pump();

    expect(turboDistance, greaterThan(normalDistance * 1.5));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
