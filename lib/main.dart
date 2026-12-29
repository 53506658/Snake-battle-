import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:audioplayers/audioplayers.dart';
import 'package:vibration/vibration.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'ad_service.dart';
import 'ad_consent_manager.dart';
import 'gamedistribution_ads.dart' as game_distribution_ads;

class GameAssets {
  static const loading = 'assets/images/loading.png';
  static const snakeHead = 'assets/images/head.png';
  static const snakeBody1 = 'assets/images/body1.png';
  static const snakeBody2 = 'assets/images/body2.png';
  static const snakeTail = 'assets/images/tail.png';

  static const snakeSprites = [snakeHead, snakeBody1, snakeBody2, snakeTail];
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await GameSettings.load();
  unawaited(_initializeAdService());
  if (kIsWeb) {
    unawaited(_initializeGameDistributionAds());
  }
  runApp(const SnakeProGame());
}

Future<void> _initializeGameDistributionAds() async {
  try {
    await game_distribution_ads.initialize();
  } catch (error, stackTrace) {
    debugPrint(
      'GameDistribution SDK initialization failed: $error\n$stackTrace',
    );
  }
}

Future<void> _initializeAdService() async {
  try {
    // The selected provider owns its privacy gate: Google UMP applies to
    // AdMob only. Direct Yandex requests remain independent of Google UMP.
    await AdService.instance.initialize();
  } catch (error, stackTrace) {
    debugPrint(
      'Ad service initialization failed; continuing without ads: '
      '$error\\n$stackTrace',
    );
  }
}

class SnakeProGame extends StatelessWidget {
  const SnakeProGame({super.key});

  @override
  Widget build(BuildContext context) {
    final darkTheme = ThemeData.dark();
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Snake Battle',
      theme: darkTheme.copyWith(
        textTheme: darkTheme.textTheme.apply(fontFamily: 'NotoSansArabic'),
        primaryTextTheme: darkTheme.primaryTextTheme.apply(
          fontFamily: 'NotoSansArabic',
        ),
      ),
      home: const SplashScreen(),
    );
  }
}

// شاشة البداية مع تحميل الأصول
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;
  double _loadingProgress = 0.0;
  bool _assetsLoaded = false;
  String? _assetLoadError;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );

    _fadeAnimation = Tween<double>(
      begin: 0.0,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeIn));

    _scaleAnimation = Tween<double>(
      begin: 0.5,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.elasticOut));

    _controller.forward();
    _loadAssets();
  }

  Future<void> _loadAssets() async {
    // Preload only the small player sprites. Background packs are loaded
    // on demand when a game starts, avoiding a large startup memory spike.
    final assets = GameAssets.snakeSprites;
    setState(() {
      _loadingProgress = 0;
      _assetsLoaded = false;
      _assetLoadError = null;
    });

    try {
      for (var index = 0; index < assets.length; index++) {
        await rootBundle.load(assets[index]);
        if (mounted) {
          setState(() => _loadingProgress = (index + 1) / assets.length);
        }
      }
    } catch (error) {
      debugPrint('Asset initialization failed: $error');
      if (mounted) {
        setState(() => _assetLoadError = error.toString());
      }
      return;
    }

    if (mounted) {
      setState(() => _assetsLoaded = true);
      await Future.delayed(const Duration(seconds: 1));
      if (mounted) {
        // Always enter through the original main menu on a fresh app
        // launch. Battle recovery markers are session hints, not launch routes.
        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (context) => const StartScreen()),
        );
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            GameAssets.loading,
            fit: BoxFit.cover,
            cacheWidth: 768,
            cacheHeight: 768,
            errorBuilder: (context, error, stackTrace) {
              debugPrint('Loading image failed: $error');
              return const ColoredBox(color: Color(0xFF004D40));
            },
          ),
          const ColoredBox(color: Color(0x99000000)),
          Center(
            child: FadeTransition(
              opacity: _fadeAnimation,
              child: ScaleTransition(
                scale: _scaleAnimation,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(30),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withAlpha(30),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.green.shade400,
                            blurRadius: 50,
                            spreadRadius: 10,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.catching_pokemon,
                        size: 100,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 40),
                    const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'SNAKE BATTLE',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 4,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Loading... ${(_loadingProgress * 100).toInt()}%',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Container(
                      width: 200,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.white24,
                        borderRadius: BorderRadius.circular(2),
                      ),
                      child: FractionallySizedBox(
                        widthFactor: _loadingProgress,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.green,
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 30),
                    if (_assetsLoaded)
                      const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Assets loaded!',
                          style: TextStyle(color: Colors.green, fontSize: 14),
                        ),
                      ),
                    if (_assetLoadError != null) ...[
                      const SizedBox(height: 16),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Could not load game assets: $_assetLoadError',
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.redAccent),
                        ),
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: _loadAssets,
                        child: const FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('Retry'),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class SnakeSkin {
  final String id;
  final String name;
  final Color color;
  final int price;
  final int bodyStyle;

  const SnakeSkin({
    required this.id,
    required this.name,
    required this.color,
    required this.price,
    required this.bodyStyle,
  });
}

class BackgroundPack {
  final String id;
  final String asset;
  final String name;
  final int price;

  const BackgroundPack({
    required this.id,
    required this.asset,
    required this.name,
    required this.price,
  });
}

class BattleDragonPack { final String id, name, model, preview; final int price; const BattleDragonPack({required this.id, required this.name, required this.model, required this.preview, required this.price}); }
class BattleMusicPack { final String id, name, asset; final int price; const BattleMusicPack({required this.id, required this.name, required this.asset, required this.price}); }
class BattleWorldPack {
  final String id, name, description, preview;
  final int price;
  final IconData icon;
  final Color color;
  const BattleWorldPack({required this.id, required this.name, required this.description, required this.preview, required this.price, required this.icon, required this.color});
}
Color _bannerBackgroundColor(String backgroundId) {
  switch (backgroundId) {
    case 'forest': return Colors.green.shade900;
    case 'desert': return Colors.orange.shade900;
    case 'city': return Colors.blueGrey.shade900;
    case 'night': return Colors.indigo.shade900;
    case 'space': return Colors.purple.shade900;
    case 'ocean': return Colors.blue.shade900;
    case 'volcano': return Colors.red.shade900;
    case 'iceworld': return Colors.cyan.shade900;
    default: return Colors.teal.shade900;
  }
}

class GameSettings {
  // Legacy session markers are cleared on every fresh launch. They must
  // never decide the initial route; the original main menu is always first.
  static bool resumeBattleArena = false;
  static bool battleGameOverConfirmed = false;
  static bool showRecoveredBattleGameOver = false;
  static int totalPoints = 0;
  static int coins = 0;
  static int highScore = 0;
  static int level = 1;
  static int maxUnlockedStage = 1;
  static bool soundEnabled = true;
  static bool vibrationEnabled = true;
  static String currentBackground = 'forest';
  static String currentSkinId = 'default';
  static final Map<String, bool> unlockedSkins = {'default': true};
  static final Map<String, bool> unlockedBackgrounds = {'forest': true};
  static String selectedBattleDragonId = 'wyvern';
  static String selectedBattleMusicId = 'dragon_dance';
  static String selectedBattleWorldId = 'tropical_forest';
  static final Map<String, bool> unlockedBattleDragons = {'wyvern': true};
  static final Map<String, bool> unlockedBattleMusic = {'dragon_dance': true};
  static final Map<String, bool> unlockedBattleWorlds = {'tropical_forest': true};

  static Future<void> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      // Every fresh Flutter process starts at the original main menu.
      // Clear legacy Battle markers so an interrupted session cannot
      // bypass the menu or leave a stale recovery destination.
      resumeBattleArena = false;
      battleGameOverConfirmed = false;
      showRecoveredBattleGameOver = false;
      await p.setBool('sb_resume_battle_arena', false);
      await p.setBool('sb_battle_game_over_confirmed', false);
      coins = p.getInt('sb_coins') ?? coins;
      highScore = p.getInt('sb_high_score') ?? highScore;
      maxUnlockedStage = (p.getInt('sb_max_unlocked_stage') ?? maxUnlockedStage).clamp(1, 5000).toInt();
      soundEnabled = p.getBool('sb_sound') ?? soundEnabled;
      vibrationEnabled = p.getBool('sb_vibration') ?? vibrationEnabled;
      currentBackground = p.getString('sb_background') ?? currentBackground;
      currentSkinId = p.getString('sb_skin') ?? currentSkinId;
      selectedBattleDragonId = p.getString('sb_battle_dragon') ?? selectedBattleDragonId;
      selectedBattleMusicId = p.getString('sb_battle_music') ?? selectedBattleMusicId;
      selectedBattleWorldId = p.getString('sb_battle_world') ?? selectedBattleWorldId;
      // Rebuild ownership from known catalog IDs only. This prevents stale or
      // invalid preference values from unlocking nonexistent store entries.
      unlockedSkins
        ..clear()
        ..addAll({'default': true});
      unlockedBackgrounds
        ..clear()
        ..addAll({'forest': true});
      unlockedBattleDragons
        ..clear()
        ..addAll({'wyvern': true});
      unlockedBattleMusic
        ..clear()
        ..addAll({'dragon_dance': true});
      unlockedBattleWorlds
        ..clear()
        ..addAll({'tropical_forest': true});

      for (final id in p.getStringList('sb_unlocked_skins') ?? const <String>[]) {
        if (skins.any((item) => item.id == id)) unlockedSkins[id] = true;
      }
      for (final id in p.getStringList('sb_unlocked_backgrounds') ?? const <String>[]) {
        if (backgrounds.any((item) => item.id == id)) unlockedBackgrounds[id] = true;
      }
      for (final id in p.getStringList('sb_unlocked_battle_dragons') ?? const <String>[]) {
        if (battleDragons.any((item) => item.id == id)) unlockedBattleDragons[id] = true;
      }
      for (final id in p.getStringList('sb_unlocked_battle_music') ?? const <String>[]) {
        if (battleMusic.any((item) => item.id == id)) unlockedBattleMusic[id] = true;
      }
      for (final id in p.getStringList('sb_unlocked_battle_worlds') ?? const <String>[]) {
        if (battleWorlds.any((item) => item.id == id)) unlockedBattleWorlds[id] = true;
      }

      if (!skins.any((item) => item.id == currentSkinId) ||
          !(unlockedSkins[currentSkinId] ?? false)) {
        currentSkinId = 'default';
      }
      if (!backgrounds.any((item) => item.id == currentBackground) ||
          !(unlockedBackgrounds[currentBackground] ?? false)) {
        currentBackground = 'forest';
      }
      if (!battleDragons.any((item) => item.id == selectedBattleDragonId) ||
          !(unlockedBattleDragons[selectedBattleDragonId] ?? false)) {
        selectedBattleDragonId = 'wyvern';
      }
      if (!battleMusic.any((item) => item.id == selectedBattleMusicId) ||
          !(unlockedBattleMusic[selectedBattleMusicId] ?? false)) {
        selectedBattleMusicId = 'dragon_dance';
      }
      if (!battleWorlds.any((item) => item.id == selectedBattleWorldId) ||
          !(unlockedBattleWorlds[selectedBattleWorldId] ?? false)) {
        selectedBattleWorldId = 'tropical_forest';
      }
    } catch (error) { debugPrint('Game progress load failed: $error'); }
  }
  static Future<void> save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setInt('sb_coins', coins);
      await p.setInt('sb_high_score', highScore);
      await p.setInt('sb_max_unlocked_stage', maxUnlockedStage);
      await p.setBool('sb_sound', soundEnabled);
      await p.setBool('sb_vibration', vibrationEnabled);
      await p.setString('sb_background', currentBackground);
      await p.setString('sb_skin', currentSkinId);
      await p.setString('sb_battle_dragon', selectedBattleDragonId);
      await p.setString('sb_battle_music', selectedBattleMusicId);
      await p.setString('sb_battle_world', selectedBattleWorldId);
      await p.setStringList('sb_unlocked_battle_worlds', unlockedBattleWorlds.keys.toList());
      await p.setStringList('sb_unlocked_skins', unlockedSkins.keys.toList());
      await p.setStringList('sb_unlocked_backgrounds', unlockedBackgrounds.keys.toList());
      await p.setStringList('sb_unlocked_battle_dragons', unlockedBattleDragons.keys.toList());
      await p.setStringList('sb_unlocked_battle_music', unlockedBattleMusic.keys.toList());
    } catch (error) { debugPrint('Game progress save failed: $error'); }
  }

  static void spendCoins(int amount) { coins = math.max(0, coins - amount); unawaited(save()); }
  static void addCoins(int amount) { coins += amount; unawaited(save()); }

  static final List<BattleDragonPack> battleDragons = [
    const BattleDragonPack(id: 'wyvern', name: 'Wyvern', model: 'pack1/dragons/wyvern.glb', preview: 'godot_battle/assets/external/dragons/pack1/dragons/previews/wyvern.webp', price: 0),
    const BattleDragonPack(id: 'fire', name: 'Fire Dragon', model: 'pack1/dragons/fire-dragon.glb', preview: 'godot_battle/assets/external/dragons/pack1/dragons/previews/fire-dragon.webp', price: 180),
    const BattleDragonPack(id: 'ice', name: 'Ice Dragon', model: 'pack1/dragons/ice-dragon.glb', preview: 'godot_battle/assets/external/dragons/pack1/dragons/previews/ice-dragon.webp', price: 180),
    const BattleDragonPack(id: 'eastern', name: 'Eastern Dragon', model: 'pack1/dragons/eastern-dragon.glb', preview: 'godot_battle/assets/external/dragons/pack1/dragons/previews/eastern-dragon.webp', price: 220),
    const BattleDragonPack(id: 'saddled', name: 'Saddled Drake', model: 'pack1/dragons/saddled-drake.glb', preview: 'godot_battle/assets/external/dragons/pack1/dragons/previews/saddled-drake.webp', price: 220),
    const BattleDragonPack(id: 'sleeping', name: 'Sleeping Dragon', model: 'pack1/dragons/sleeping-dragon.glb', preview: 'godot_battle/assets/external/dragons/pack1/dragons/previews/sleeping-dragon.webp', price: 120),
    const BattleDragonPack(id: 'forest', name: 'Forest Dragon', model: 'pack2/dragons/forest-dragon.glb', preview: 'godot_battle/assets/external/dragons/pack2/dragons/previews/forest-dragon.webp', price: 240),
    const BattleDragonPack(id: 'sea', name: 'Sea Dragon', model: 'pack2/dragons/sea-dragon.glb', preview: 'godot_battle/assets/external/dragons/pack2/dragons/previews/sea-dragon.webp', price: 240),
    const BattleDragonPack(id: 'shadow', name: 'Shadow Dragon', model: 'pack2/dragons/shadow-dragon.glb', preview: 'godot_battle/assets/external/dragons/pack2/dragons/previews/shadow-dragon.webp', price: 280),
    const BattleDragonPack(id: 'bone', name: 'Bone Dragon', model: 'pack2/dragons/bone-dragon.glb', preview: 'godot_battle/assets/external/dragons/pack2/dragons/previews/bone-dragon.webp', price: 280),
    const BattleDragonPack(id: 'hydra', name: 'Three-headed Hydra', model: 'pack2/dragons/three-headed-hydra.glb', preview: 'godot_battle/assets/external/dragons/pack2/dragons/previews/three-headed-hydra.webp', price: 450),
    const BattleDragonPack(id: 'hatchling', name: 'Dragon Hatchling', model: 'pack2/dragons/dragon-hatchling.glb', preview: 'godot_battle/assets/external/dragons/pack2/dragons/previews/dragon-hatchling.webp', price: 150),
  ];
  static final List<BattleMusicPack> battleMusic = [
    const BattleMusicPack(id: 'dragon_dance', name: 'Dragon Dance', asset: 'godot_battle/assets/external/audio/music/extracted/Dragon Dance - Loop.wav', price: 0),
    const BattleMusicPack(id: 'lotus_pond', name: 'Lotus Pond', asset: 'godot_battle/assets/external/audio/music/extracted/Lotus Pond - Loop.wav', price: 180),
  ];
  static const List<BattleWorldPack> battleWorlds = [
    BattleWorldPack(id: 'tropical_forest', name: 'Tropical Forest', description: 'Dense palms, banana plants, jungle trees, rocks and a waterfall.', preview: 'assets/images/battle_world_tropical.jpg', price: 0, icon: Icons.forest, color: Color(0xFF176B3A)),
    BattleWorldPack(id: 'farm_village', name: 'Countryside Village', description: 'Farmhouses, barns, windmill, fences and rural trees.', preview: 'assets/images/battle_world_village.jpg', price: 250, icon: Icons.cottage, color: Color(0xFF8B633C)),
    BattleWorldPack(id: 'snowy_mountains', name: 'Snowy Highlands', description: 'Snow-covered pines, mountain cabin and icy rocks.', preview: 'assets/images/battle_world_snow.jpg', price: 300, icon: Icons.ac_unit, color: Color(0xFF527F9E)),
    BattleWorldPack(id: 'river_waterfall', name: 'River & Waterfall', description: 'Waterfall, pond, reeds, rocks and a wooden pier.', preview: 'assets/images/battle_world_river.jpg', price: 280, icon: Icons.water, color: Color(0xFF247E9B)),
    BattleWorldPack(id: 'bridges_dam', name: 'Bridges & Dam', description: 'Stone and concrete bridges, dam and rocky banks.', preview: 'assets/images/battle_world_bridges.jpg', price: 320, icon: Icons.architecture, color: Color(0xFF68747A)),
    BattleWorldPack(id: 'railway_tunnel', name: 'Railway Pass', description: 'Railway tracks, tunnel portal and countryside signals.', preview: 'assets/images/battle_world_railway.jpg', price: 300, icon: Icons.train, color: Color(0xFF75614B)),
    BattleWorldPack(id: 'brazilian_wetlands', name: 'Brazilian Wetlands', description: 'Buriti palms, tropical plants, huts and native rocks.', preview: 'assets/images/battle_world_wetlands.jpg', price: 350, icon: Icons.park, color: Color(0xFF477B36)),
  ];
  static final List<SnakeSkin> skins = [
    const SnakeSkin(
      id: 'default',
      name: 'Emerald',
      color: Color(0xFF4CAF50),
      price: 0,
      bodyStyle: 1,
    ),
    const SnakeSkin(
      id: 'ocean',
      name: 'Ocean',
      color: Color(0xFF2196F3),
      price: 100,
      bodyStyle: 1,
    ),
    const SnakeSkin(
      id: 'sunset',
      name: 'Sunset',
      color: Color(0xFFFF5722),
      price: 200,
      bodyStyle: 2,
    ),
    const SnakeSkin(
      id: 'neon',
      name: 'Neon',
      color: Color(0xFF9C27B0),
      price: 300,
      bodyStyle: 2,
    ),
    const SnakeSkin(
      id: 'gold',
      name: 'Gold',
      color: Color(0xFFFFC107),
      price: 500,
      bodyStyle: 1,
    ),
    const SnakeSkin(
      id: 'ice',
      name: 'Ice',
      color: Color(0xFF00BCD4),
      price: 400,
      bodyStyle: 2,
    ),
  ];

  static final List<BackgroundPack> backgrounds = [
    const BackgroundPack(
      id: 'forest',
      asset: 'assets/background/1.jpg',
      name: 'Forest',
      price: 0,
    ),
    const BackgroundPack(
      id: 'desert',
      asset: 'assets/background/2.jpg',
      name: 'Desert',
      price: 50,
    ),
    const BackgroundPack(
      id: 'city',
      asset: 'assets/background/3.jpg',
      name: 'City',
      price: 100,
    ),
    const BackgroundPack(
      id: 'night',
      asset: 'assets/background/4.jpg',
      name: 'Night City',
      price: 150,
    ),
    const BackgroundPack(
      id: 'space',
      asset: 'assets/background/5.jpg',
      name: 'Space',
      price: 200,
    ),
    const BackgroundPack(
      id: 'ocean',
      asset: 'assets/background/6.jpg',
      name: 'Deep Ocean',
      price: 250,
    ),
  ];

  static SnakeSkin get currentSkin => skins.firstWhere(
        (skin) => skin.id == currentSkinId,
        orElse: () => skins.first,
      );
}

class StartScreen extends StatefulWidget {
  const StartScreen({super.key});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  bool _startingGame = false;
  bool _oneHourAdFreeInProgress = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      AdService.instance.showBannerAd(context);
    });
  }

  Future<void> _watchAdForOneHourNoAds() async {
    if (_oneHourAdFreeInProgress || AdService.instance.isAdFreeActive) return;
    setState(() => _oneHourAdFreeInProgress = true);
    var rewardEarned = false;
    var activated = false;
    try {
      rewardEarned = await AdService.instance.showNoAdsRewardedAd();
      if (rewardEarned) {
        activated = await AdService.instance.activateAdFreeForOneHour();
      }
    } catch (error, stackTrace) {
      debugPrint('One-hour ad-free reward failed: $error\\n$stackTrace');
    }
    if (!mounted) return;
    setState(() => _oneHourAdFreeInProgress = false);
    final message = activated
        ? 'Ads disabled for 1 hour!'
        : rewardEarned
            ? 'Reward received, but the one-hour benefit could not be saved. Please try again.'
            : 'Ad unavailable. Please try again later.';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: activated ? Colors.green : Colors.blueGrey,
      ),
    );
  }

  Future<void> _startGame() async {
    if (_startingGame) return;
    setState(() => _startingGame = true);
    try {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      await Navigator.push(context, MaterialPageRoute(builder: (_) => const GameModeScreen()));
    } finally {
      if (mounted) setState(() => _startingGame = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Colors.green.shade900, Colors.teal.shade900],
          ),
        ),
        child: Column(
          children: [
            Container(
              color: _bannerBackgroundColor(GameSettings.currentBackground),
              height: 40,
              width: double.infinity,
              child: _startingGame
                  ? const SizedBox.shrink()
                  : AdService.instance.buildBannerAd(context),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withAlpha(50),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 20,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.catching_pokemon,
                    size: 80,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 20),
                const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'SNAKE BATTLE',
                    style: TextStyle(
                      fontSize: 42,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                      letterSpacing: 2,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Classic Snake Game with Modern Twist',
                    style: TextStyle(color: Colors.white70, fontSize: 16),
                  ),
                ),
                const SizedBox(height: 40),
                _btn(
                  context,
                  AdService.instance.isAdFreeActive
                      ? 'AD-FREE ACTIVE'
                      : 'WATCH AD • 1 HOUR NO ADS',
                  Colors.purple,
                  Icons.play_circle_fill,
                  _oneHourAdFreeInProgress
                      ? () {}
                      : () => unawaited(_watchAdForOneHourNoAds()),
                ),
                const SizedBox(height: 15),
                _btn(
                  context,
                  'BATTLE',
                  Colors.deepOrange,
                  Icons.local_fire_department,
                  () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (context) => const BattleScreen()),
                  ),
                ),
                const SizedBox(height: 15),
                _btn(
                  context,
                  'START GAME',
                  Colors.green,
                  Icons.play_arrow,
                  () => unawaited(_startGame()),
                ),
                const SizedBox(height: 30),
                const SizedBox(height: 30),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'High Score: ${GameSettings.highScore}',
                          style: const TextStyle(
                            color: Colors.yellow,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'Coins: ${GameSettings.coins}',
                          style: const TextStyle(
                            color: Colors.lightGreenAccent,
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _btn(
    BuildContext context,
    String text,
    Color color,
    IconData icon,
    VoidCallback onPressed,
  ) =>
      ElevatedButton.icon(
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          minimumSize: const Size(250, 55),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
          elevation: 5,
        ),
        onPressed: onPressed,
        icon: Icon(icon, color: Colors.white),
        label: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
        ),
      );
}

class StageProfile {
  final int challengeId, difficulty, seed, biome, mapStyle, enemyCount, foodCount, obstacleCount, objective;
  final int targetPoints, targetKills, targetFood, surviveSeconds, targetLength, playerLives;
  final double enemySpeed, playerSpeed, aggression;
  const StageProfile({required this.challengeId, required this.difficulty, required this.seed,
    required this.biome, required this.mapStyle, required this.enemyCount, required this.foodCount,
    required this.obstacleCount, required this.objective, required this.targetPoints,
    required this.targetKills, required this.targetFood, required this.surviveSeconds,
    required this.targetLength, required this.enemySpeed, required this.playerSpeed,
    required this.aggression, required this.playerLives});
  String get challengeLabel {
    final theme = switch (objective) {
      0 => 'SCORE RUSH',
      1 => 'DRAGON HUNTER',
      2 => 'SURVIVAL TRIAL',
      3 => 'FOOD EXPEDITION',
      4 => 'GROWTH CHALLENGE',
      5 => 'HUNT & HARVEST',
      6 => 'FLAWLESS SURVIVAL',
      _ => 'RIVAL ELIMINATION',
    };
    final variant = ((challengeId - 1) % 25) + 1;
    return '$theme • TRIAL ${variant.toString().padLeft(2, '0')} • ${challengeId.toString().padLeft(3, '0')}/1000';
  }
  String get difficultyLabel => 'DIFFICULTY ${difficulty + 1}/5';
  String get objectiveLabel => switch (objective) {
    0 => 'SCORE $targetPoints POINTS',
    1 => 'DEFEAT $targetKills RIVAL SNAKES',
    2 => 'SURVIVE $surviveSeconds SECONDS',
    3 => 'COLLECT $targetFood FOOD ITEMS',
    4 => 'GROW TO LENGTH $targetLength',
    5 => 'KILL $targetKills + COLLECT $targetFood',
    6 => 'SURVIVE WITHOUT DAMAGE',
    _ => 'KILL ALL RIVALS',
  };
  String get shortObjectiveLabel => switch (objective) {
    0 => 'SCORE $targetPoints',
    1 => 'DEFEAT $targetKills',
    2 => 'SURVIVE ${surviveSeconds}s',
    3 => 'COLLECT $targetFood',
    4 => 'LENGTH $targetLength',
    5 => 'KILLS $targetKills + FOOD $targetFood',
    6 => 'NO DAMAGE',
    _ => 'ELIMINATE ALL',
  };
}

class StageCampaign {
  static const int count = 5000;
  static const int challengeCount = 1000;

  // The 1,000 challenge archetypes are generated from a stable catalogue ID.
  // Each archetype combines objective, map pattern, enemy pressure, resources,
  // speed and survival rules. The five campaign cycles remix the same catalogue
  // with a new deterministic seed, so replaying a stage never changes it.
  static StageProfile profile(int stage) {
    final safeStage = stage.clamp(1, count).toInt();
    final challengeId = ((safeStage - 1) % challengeCount) + 1;
    final cycle = (safeStage - 1) ~/ challengeCount;
    final seed = (challengeId * 7919 + 104729 + cycle * 15485863) & 0x7fffffff;
    final random = math.Random(seed);
    final difficulty = random.nextInt(5);
    final enemyCount = 2 + random.nextInt(3 + difficulty * 2);
    return StageProfile(
      challengeId: challengeId,
      difficulty: difficulty,
      seed: seed,
      biome: random.nextInt(6),
      mapStyle: random.nextInt(12),
      enemyCount: enemyCount,
      foodCount: 6 + random.nextInt(17),
      obstacleCount: 7 + random.nextInt(8 + difficulty * 5),
      objective: random.nextInt(8),
      targetPoints: 120 + random.nextInt(1300),
      targetKills: 1 + random.nextInt(enemyCount),
      targetFood: 3 + random.nextInt(16),
      surviveSeconds: 20 + random.nextInt(141),
      targetLength: 10 + random.nextInt(21),
      enemySpeed: 0.32 + random.nextDouble() * (0.22 + difficulty * 0.14),
      playerSpeed: 0.82 + random.nextDouble() * 0.42,
      aggression: 0.55 + random.nextDouble() * (0.55 + difficulty * 0.40),
      playerLives: 1 + random.nextInt(5),
    );
  }

  static String backgroundId(int stage) => GameSettings.backgrounds[profile(stage).biome].id;
  static String objectiveFor(int stage) => profile(stage).objectiveLabel;
  static String shortObjectiveFor(int stage) => profile(stage).shortObjectiveLabel;
  static String challengeLabelFor(int stage) => profile(stage).challengeLabel;
  static String difficultyLabelFor(int stage) => profile(stage).difficultyLabel;
  static int goalFor(int stage) => profile(stage).targetPoints;
}
class GameModeScreen extends StatefulWidget {
  const GameModeScreen({super.key});

  @override
  State<GameModeScreen> createState() => _GameModeScreenState();
}

class _GameModeScreenState extends State<GameModeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      AdService.instance.showBannerAd(context);
    });
  }

  Future<void> _launchOpenBattle(BuildContext context) async {
    AdService.instance.setGameplayActive(true);
    try {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => const GamePlayScreen()));
    } finally {
      AdService.instance.setGameplayActive(false);
    }
  }

  Future<void> _startCampaign(BuildContext context) async {
    final stage = GameSettings.maxUnlockedStage.clamp(1, StageCampaign.count).toInt();
    AdService.instance.setGameplayActive(true);
    try {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => GamePlayScreen(stageNumber: stage)),
      );
    } finally {
      AdService.instance.setGameplayActive(false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('CHOOSE GAME MODE'), backgroundColor: Colors.green.shade900),
    body: Container(
      decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Colors.green.shade900, Colors.teal.shade900])),
      child: Column(
        children: [
          Container(
            color: _bannerBackgroundColor(GameSettings.currentBackground),
            height: 40,
            width: double.infinity,
            child: AdService.instance.buildBannerAd(context),
          ),
          Expanded(
            child: SafeArea(
              top: false,
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: constraints.maxHeight - 56),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.sports_esports, color: Colors.white, size: 72),
                const SizedBox(height: 28),
                SizedBox(width: 280, height: 64, child: ElevatedButton.icon(
                  onPressed: () => _launchOpenBattle(context),
                  icon: const Icon(Icons.local_fire_department),
                  label: const Text('BATTLE', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.deepOrange, foregroundColor: Colors.white),
                )),
                const SizedBox(height: 18),
                SizedBox(width: 280, height: 64, child: ElevatedButton.icon(
                  onPressed: () => _startCampaign(context),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('START', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                )),
                const SizedBox(height: 18),
                SizedBox(width: 280, height: 64, child: ElevatedButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StageSelectScreen())),
                  icon: const Icon(Icons.flag),
                  label: const Text('STAGES', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.blue, foregroundColor: Colors.white),
                )),
                const SizedBox(height: 18),
                SizedBox(width: 280, height: 58, child: ElevatedButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const StoreScreen())),
                  icon: const Icon(Icons.store),
                  label: const Text('SNAKE BATTLE SHOP', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.orange, foregroundColor: Colors.white),
                )),
                const SizedBox(height: 12),
                SizedBox(width: 280, height: 58, child: ElevatedButton.icon(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())),
                  icon: const Icon(Icons.settings),
                  label: const Text('SNAKE BATTLE SETTINGS', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(backgroundColor: Colors.blueGrey, foregroundColor: Colors.white),
                )),
                const SizedBox(height: 18),
                Text('START continues from your latest unlocked stage. STAGES lets you replay any unlocked stage.', textAlign: TextAlign.center, style: TextStyle(color: Colors.white.withValues(alpha: 0.8))),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class StageSelectScreen extends StatefulWidget {
  const StageSelectScreen({super.key});
  @override
  State<StageSelectScreen> createState() => _StageSelectScreenState();
}

class _StageSelectScreenState extends State<StageSelectScreen> {
  late int _selectedStage = GameSettings.maxUnlockedStage.clamp(1, StageCampaign.count).toInt();
  bool _starting = false;

  Future<void> _startSelectedStage() async {
    if (_starting || _selectedStage > GameSettings.maxUnlockedStage) return;
    setState(() => _starting = true);
    AdService.instance.setGameplayActive(true);
    try {
      await Navigator.push(context, MaterialPageRoute(builder: (_) => GamePlayScreen(stageNumber: _selectedStage)));
    } finally {
      AdService.instance.setGameplayActive(false);
      if (mounted) setState(() => _starting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final unlocked = GameSettings.maxUnlockedStage;
    return Scaffold(
      appBar: AppBar(title: const Text('STAGE SELECT'), backgroundColor: Colors.green.shade900),
      body: Container(
        decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Colors.green.shade900, Colors.teal.shade900])),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final landscape = constraints.maxWidth > constraints.maxHeight;
            final compact = constraints.maxHeight < 430;
            final details = Padding(
              padding: EdgeInsets.fromLTRB(landscape ? 12 : 18, 6, landscape ? 12 : 18, landscape ? 8 : 14),
              child: landscape
                  ? Row(children: [
                      Expanded(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('STAGE ${_selectedStage} • ${StageCampaign.challengeLabelFor(_selectedStage)} • ${StageCampaign.difficultyLabelFor(_selectedStage)}',
                          maxLines: 1, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.bold, fontSize: 12)),
                        const SizedBox(height: 3),
                        Text(StageCampaign.objectiveFor(_selectedStage), maxLines: 2, overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                      ])),
                      const SizedBox(width: 12),
                      SizedBox(width: 190, height: 46, child: ElevatedButton.icon(
                        onPressed: _starting ? null : _startSelectedStage,
                        icon: _starting ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.play_arrow),
                        label: Text(_starting ? 'LOADING...' : 'START STAGE ${_selectedStage}', maxLines: 1, overflow: TextOverflow.ellipsis),
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                      )),
                    ])
                  : Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('STAGE ${_selectedStage} • ${StageCampaign.challengeLabelFor(_selectedStage)} • ${StageCampaign.difficultyLabelFor(_selectedStage)}',
                        textAlign: TextAlign.center, style: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.bold, fontSize: 12)),
                      const SizedBox(height: 4),
                      Text(StageCampaign.objectiveFor(_selectedStage), textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      SizedBox(width: double.infinity, height: 50, child: ElevatedButton.icon(
                        onPressed: _starting ? null : _startSelectedStage,
                        icon: _starting ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.play_arrow),
                        label: Text(_starting ? 'LOADING...' : 'START STAGE ${_selectedStage}'),
                        style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                      )),
                    ]),
            );
            return Column(children: [
              Padding(
                padding: EdgeInsets.fromLTRB(16, compact ? 5 : 10, 16, 4),
                child: Text('UNLOCKED: ${unlocked} / 5000', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
              ),
              Expanded(child: GridView.builder(
                padding: EdgeInsets.all(landscape ? 8 : 12),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: landscape ? 6 : 3,
                  crossAxisSpacing: landscape ? 7 : 10,
                  mainAxisSpacing: landscape ? 7 : 10,
                  childAspectRatio: landscape ? 1.55 : 1.15,
                ),
                itemCount: StageCampaign.count,
                itemBuilder: (context, index) {
                  final stage = index + 1;
                  final isUnlocked = stage <= unlocked;
                  final isSelected = stage == _selectedStage;
                  final isCompleted = stage < unlocked;
                  return InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: isUnlocked ? () => setState(() => _selectedStage = stage) : null,
                    child: Container(
                      decoration: BoxDecoration(
                        color: isSelected ? Colors.amber.shade700 : Colors.black.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: isSelected ? Colors.white : (isUnlocked ? Colors.white30 : Colors.white12), width: isSelected ? 2.5 : 1),
                      ),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(!isUnlocked ? Icons.lock : (isCompleted ? Icons.check_circle : Icons.flag), color: !isUnlocked ? Colors.white38 : Colors.white, size: landscape ? 19 : 25),
                        SizedBox(height: landscape ? 2 : 5),
                        Text('STAGE ${stage}', style: TextStyle(color: isUnlocked ? Colors.white : Colors.white38, fontWeight: FontWeight.bold, fontSize: landscape ? 11 : 14)),
                        Text(isUnlocked ? StageCampaign.shortObjectiveFor(stage) : 'LOCKED', maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: isUnlocked ? Colors.white70 : Colors.white30, fontSize: landscape ? 9 : 11)),
                      ]),
                    ),
                  );
                },
              )),
              details,
            ]);
          },
        ),
      ),
    );
  }
}

class SnakeBodyGeometry {
  const SnakeBodyGeometry._();

  static double tailTaper(double progress) =>
      (0.18 + progress / 0.18 * 0.82).clamp(0.18, 1.0).toDouble();

  static double neckTaper(double progress) =>
      (0.62 + (1.0 - progress) / 0.16 * 0.38)
          .clamp(0.62, 1.0)
          .toDouble();

  static double taper(SnakeEntity snake, int index) {
    if (snake.body.length < 2) return 1.0;
    final progress =
        (index / (snake.body.length - 1)).clamp(0.0, 1.0).toDouble();
    return math.min(tailTaper(progress), neckTaper(progress)).toDouble();
  }

  static double spriteCrossSection(double baseSize, double taper) =>
      baseSize * 0.90 * taper;
}

class SnakeEntity {
  final List<Offset> body;
  final Color color;
  final String skinId;
  final int bodyStyle;
  double angle;
  double movementProgress = 0;
  bool isPlayer;
  bool alive;
  DateTime? respawnAt;

  SnakeEntity({
    required this.body,
    required this.color,
    required this.skinId,
    this.bodyStyle = 1,
    this.angle = 0,
    this.isPlayer = false,
    this.alive = true,
  });

  Offset get head => body.last;
  int get length => body.length;
}

class FoodItem {
  Offset pos;
  final Color color;

  FoodItem({required this.pos, required this.color});
}

const List<Color> _fruitColors = [
  Colors.red,
  Colors.orange,
  Colors.purple,
  Colors.green,
  Colors.yellow,
  Colors.pink,
  Colors.blue,
];

class GamePlayScreen extends StatefulWidget {
  const GamePlayScreen({super.key, this.stageNumber});
  final int? stageNumber;
  @override
  State<GamePlayScreen> createState() => _GamePlayScreenState();
}

class _GamePlayScreenState extends State<GamePlayScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final math.Random _rnd = math.Random();
  math.Random? _stageRandom;
  late List<SnakeEntity> snakes;
  List<Offset> stageObstacles = <Offset>[];
  int _defeatedEnemies = 0;
  int _foodsCollected = 0;
  int _maxPlayerHealth = 3;
  late List<FoodItem> foods;
  bool _gameInitialized = false;
  bool _gameOverInProgress = false;
  int? _activeStageNumber;
  bool _stageCompletionInProgress = false;
  bool _rewardRequestInProgress = false;
  double angle = 0;
  bool isTurbo = false;
  Offset _movementJoystickOffset = Offset.zero;
  Offset _turboJoystickOffset = Offset.zero;
  bool isDanger = false;
  DateTime? gameStartTime;
  Timer? gameTimer;
  Ticker? _movementTicker;
  Timer? _invincibilityTimer;
  DateTime? _invincibilityDeadline;
  Duration? _pausedInvincibilityRemaining;
  DateTime? _gamePausedAt;
  Duration _lastMovementElapsed = Duration.zero;

  static const Size _worldSize = Size(3000, 3000);
  static const double _worldCellSize = 20;
  int _playerHealth = 3;
  bool _isInvincible = true;
  DateTime? _lastDamageTime;

  double _baseSpeed = 3.5;
  double _currentSpeed = 3.5;

  double _shakeOffset = 0;
  DateTime? _shakeEndTime;

  AudioPlayer? backgroundMusic;
  bool _musicInitializationAttempted = false;
  bool _musicPlaybackStarted = false;
  bool _musicCompleted = false;
  bool _musicRestartPending = false;
  bool? _lastSoundEnabled;
  StreamSubscription<void>? _backgroundMusicCompletion;
  StreamSubscription<PlayerState>? _backgroundMusicState;
  Timer? _musicRetryTimer;
  final Set<String> _audioPauseReasons = <String>{};
  ui.Image? backgroundImage;
  ui.Image? snakeHeadImage;
  ui.Image? snakeBody1Image;
  ui.Image? snakeBody2Image;
  ui.Image? snakeTailImage;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _lastSoundEnabled = GameSettings.soundEnabled;
    _activeStageNumber = widget.stageNumber;
    AdService.instance.setAdAudioCallbacks(
      onAdOpened: _onGameApiPause,
      onAdClosed: _onGameApiResume,
    );

    _resetGame();
    _startGameLoop();
    _loadBackgroundImage(_currentBackgroundAsset);
    _loadSnakeImages();
    _startMusic();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      AdService.instance.showBannerAd(context);
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      final pausedAt = _gamePausedAt;
      if (pausedAt != null) {
        final pauseDuration = DateTime.now().difference(pausedAt);
        if (gameStartTime != null) {
          gameStartTime = gameStartTime!.add(pauseDuration);
        }
        _gamePausedAt = null;
      }
      _resumeInvincibility();
      _resumeBackgroundMusic('lifecycle');
      if (_gameInitialized &&
          !_gameOverInProgress &&
          !_stageCompletionInProgress) {
        _startGameLoop();
      }
    } else if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _gamePausedAt ??= DateTime.now();
      gameTimer?.cancel();
      _movementTicker?.stop();
      _pauseInvincibility();
      _pauseBackgroundMusic('lifecycle');
    }
  }

  void _scheduleInvincibility(Duration duration) {
    _invincibilityTimer?.cancel();
    _isInvincible = true;
    _pausedInvincibilityRemaining = null;
    _invincibilityDeadline = DateTime.now().add(duration);
    _invincibilityTimer = Timer(duration, () {
      _invincibilityDeadline = null;
      _pausedInvincibilityRemaining = null;
      if (mounted) setState(() => _isInvincible = false);
    });
  }

  void _pauseInvincibility() {
    final deadline = _invincibilityDeadline;
    if (deadline == null || _invincibilityTimer?.isActive != true) return;
    final remaining = deadline.difference(DateTime.now());
    _pausedInvincibilityRemaining =
        remaining.isNegative ? Duration.zero : remaining;
    _invincibilityTimer?.cancel();
    _invincibilityTimer = null;
    _invincibilityDeadline = null;
  }

  void _resumeInvincibility() {
    final remaining = _pausedInvincibilityRemaining;
    if (remaining == null) return;
    _pausedInvincibilityRemaining = null;
    if (remaining == Duration.zero) {
      _isInvincible = false;
      return;
    }
    _scheduleInvincibility(remaining);
  }

  void _onGameApiPause() => _pauseBackgroundMusic('ad');

  void _onGameApiResume() => _resumeBackgroundMusic('ad');

  void _pauseBackgroundMusic(String reason) {
    if (!_audioPauseReasons.add(reason)) return;
    final player = backgroundMusic;
    if (player != null) unawaited(_pauseMusic(player));
  }

  Future<void> _pauseMusic(AudioPlayer player) async {
    try {
      await player.pause();
    } catch (error, stackTrace) {
      debugPrint('Background music pause failed: $error\n$stackTrace');
    }
  }

  void _resumeBackgroundMusic(String reason) {
    _audioPauseReasons.remove(reason);
    if (_audioPauseReasons.isNotEmpty || !GameSettings.soundEnabled) return;
    final player = backgroundMusic;
    if (player == null) {
      _startMusic();
    } else if (_musicCompleted) {
      _scheduleMusicRestart(player);
    } else {
      unawaited(_resumeMusic(player));
    }
  }

  void _syncMusicPreference() {
    final soundEnabled = GameSettings.soundEnabled;
    if (_lastSoundEnabled == soundEnabled) return;
    _lastSoundEnabled = soundEnabled;
    if (soundEnabled) {
      _resumeBackgroundMusic('settings');
    } else {
      _pauseBackgroundMusic('settings');
    }
  }

  Future<void> _resumeMusic(AudioPlayer player) async {
    try {
      await player.resume();
    } catch (error, stackTrace) {
      debugPrint('Background music resume failed: $error\n$stackTrace');
      _scheduleMusicRestart(player);
    }
  }

  AudioContext get _backgroundMusicAudioContext => AudioContext(
        android: const AudioContextAndroid(
          contentType: AndroidContentType.music,
          usageType: AndroidUsageType.media,
          // Ad SDK callbacks own pause/resume; do not retain focus while paused.
          audioFocus: AndroidAudioFocus.none,
        ),
      );

  void _startMusic() {
    if (!GameSettings.soundEnabled ||
        _audioPauseReasons.isNotEmpty ||
        _musicInitializationAttempted) {
      return;
    }
    _musicInitializationAttempted = true;
    _musicRetryTimer?.cancel();

    try {
      final player = AudioPlayer();
      backgroundMusic = player;
      unawaited(_initializeBackgroundMusic(player));
    } catch (error, stackTrace) {
      _musicInitializationAttempted = false;
      debugPrint('Background music initialization failed: $error\n$stackTrace');
      _scheduleMusicInitializationRetry();
    }
  }

  Future<void> _initializeBackgroundMusic(AudioPlayer player) async {
    var operation = 'configuring loop mode';
    try {
      await player
          .setPlayerMode(PlayerMode.mediaPlayer)
          .timeout(const Duration(seconds: 5));
      operation = 'configuring the music audio session';
      await player
          .setAudioContext(_backgroundMusicAudioContext)
          .timeout(const Duration(seconds: 5));
      _listenForMusicCompletion(player);
      await player
          .setReleaseMode(ReleaseMode.loop)
          .timeout(const Duration(seconds: 5));
      operation = 'loading assets/audio/music.mp3';
      await player
          .play(AssetSource('audio/music.mp3'))
          .timeout(const Duration(seconds: 5));
      if (!mounted || !identical(backgroundMusic, player)) return;
      _musicPlaybackStarted = true;
      if (_audioPauseReasons.isNotEmpty) await player.pause();
    } on TimeoutException catch (error) {
      debugPrint(
        'Background music $operation timed out; gameplay will continue '
        'without music. Verify the bundled asset path and audio platform '
        'plugin: $error',
      );
      await _disposeBackgroundMusic(player);
      _scheduleMusicInitializationRetry();
    } catch (error, stackTrace) {
      debugPrint(
        'Background music $operation failed; gameplay will continue without '
        'music. Verify the bundled asset path and audio platform plugin: '
        '$error\n$stackTrace',
      );
      await _disposeBackgroundMusic(player);
      _scheduleMusicInitializationRetry();
    }
  }

  void _listenForMusicCompletion(AudioPlayer player) {
    _backgroundMusicCompletion?.cancel();
    _backgroundMusicState?.cancel();
    _backgroundMusicCompletion = player.onPlayerComplete.listen(
      (_) {
        _musicCompleted = true;
        _scheduleMusicRestart(player);
      },
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('Background music completion listener failed: $error');
        _scheduleMusicRestart(player);
      },
    );
    _backgroundMusicState = player.onPlayerStateChanged.listen(
      (state) {
        if (state == PlayerState.completed ||
            (state == PlayerState.stopped && _musicPlaybackStarted)) {
          _musicCompleted = true;
          _scheduleMusicRestart(player);
        } else if (state == PlayerState.paused &&
            _musicPlaybackStarted &&
            _audioPauseReasons.isEmpty &&
            GameSettings.soundEnabled) {
          unawaited(_resumeMusic(player));
        }
      },
      onError: (Object error, StackTrace stackTrace) {
        debugPrint('Background music state listener failed: $error');
        _scheduleMusicRestart(player);
      },
    );
  }

  void _scheduleMusicRestart(AudioPlayer player) {
    if (_musicRestartPending ||
        !mounted ||
        !identical(backgroundMusic, player) ||
        !GameSettings.soundEnabled ||
        _audioPauseReasons.isNotEmpty) {
      return;
    }
    _musicRestartPending = true;
    unawaited(_restartBackgroundMusic(player));
  }

  Future<void> _restartBackgroundMusic(AudioPlayer player) async {
    _musicPlaybackStarted = false;
    try {
      await player.setAudioContext(_backgroundMusicAudioContext);
      await player.setReleaseMode(ReleaseMode.loop);
      await player.play(AssetSource('audio/music.mp3'));
      _musicCompleted = false;
      _musicPlaybackStarted = true;
      if (_audioPauseReasons.isNotEmpty || !GameSettings.soundEnabled) {
        await player.pause();
      }
    } catch (error, stackTrace) {
      debugPrint('Background music restart failed: $error\n$stackTrace');
      _musicRetryTimer?.cancel();
      _musicRetryTimer = Timer(const Duration(seconds: 2), () {
        _musicRestartPending = false;
        _scheduleMusicRestart(player);
      });
    } finally {
      if (_musicRetryTimer?.isActive != true) _musicRestartPending = false;
    }
  }

  void _scheduleMusicInitializationRetry() {
    if (!mounted || !GameSettings.soundEnabled) return;
    _musicRetryTimer?.cancel();
    _musicRetryTimer = Timer(const Duration(seconds: 2), _startMusic);
  }

  Future<void> _disposeBackgroundMusic(AudioPlayer player) async {
    if (identical(backgroundMusic, player)) {
      backgroundMusic = null;
      _musicInitializationAttempted = false;
      _musicPlaybackStarted = false;
      _musicCompleted = false;
    }
    await _backgroundMusicCompletion?.cancel();
    _backgroundMusicCompletion = null;
    await _backgroundMusicState?.cancel();
    _backgroundMusicState = null;
    try {
      await player.dispose();
    } catch (error, stackTrace) {
      debugPrint('Background music cleanup failed: $error\n$stackTrace');
    }
  }

  Future<void> _playSound(String asset) async {
    AudioPlayer? player;
    try {
      if (!GameSettings.soundEnabled) return;
      player = AudioPlayer();
      final completion = player.onPlayerComplete.first;
      await player.play(AssetSource(asset)).timeout(const Duration(seconds: 5));
      await completion.timeout(const Duration(seconds: 15));
    } catch (error, stackTrace) {
      debugPrint(
        'Sound effect initialization failed ($asset): $error\n$stackTrace',
      );
    } finally {
      try {
        await player?.dispose();
      } catch (disposeError, disposeStackTrace) {
        debugPrint(
          'Sound effect cleanup failed: $disposeError\n$disposeStackTrace',
        );
      }
    }
  }

  Future<void> _safeVibrate(int duration) async {
    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      return;
    }

    try {
      if (!await Vibration.hasVibrator()) return;
      await Vibration.vibrate(duration: duration);
    } on MissingPluginException {
      debugPrint('Vibration is unavailable on this platform; skipping.');
    } catch (error, stackTrace) {
      debugPrint('Vibration failed: $error\n$stackTrace');
    }
  }

  Future<ui.Image> _loadAssetImage(
    String path, {
    int targetSize = 768,
  }) async {
    final data = await rootBundle.load(path);
    final codec = await ui.instantiateImageCodec(
      data.buffer.asUint8List(),
      targetWidth: targetSize,
      targetHeight: targetSize,
      allowUpscaling: false,
    );
    try {
      final frame = await codec.getNextFrame();
      return frame.image;
    } finally {
      codec.dispose();
    }
  }

  Future<void> _loadSnakeImages() async {
    try {
      // Decode small sprites one at a time to avoid a simultaneous image
      // decoder spike on devices with a constrained app heap.
      final images = <ui.Image>[];
      try {
        images.add(
          await _loadAssetImage(GameAssets.snakeHead, targetSize: 256),
        );
        images.add(
          await _loadAssetImage(GameAssets.snakeBody1, targetSize: 256),
        );
        images.add(
          await _loadAssetImage(GameAssets.snakeBody2, targetSize: 256),
        );
        images.add(
          await _loadAssetImage(GameAssets.snakeTail, targetSize: 256),
        );
      } catch (_) {
        for (final image in images) {
          image.dispose();
        }
        rethrow;
      }
      if (!mounted) {
        for (final image in images) {
          image.dispose();
        }
        return;
      }
      snakeHeadImage = images[0];
      snakeBody1Image = images[1];
      snakeBody2Image = images[2];
      snakeTailImage = images[3];
      setState(() {});
    } catch (error) {
      debugPrint('Snake sprite initialization failed: $error');
    }
  }

  Future<void> _loadBackgroundImage(String asset) async {
    try {
      final image = await _loadAssetImage(asset, targetSize: 2048);
      if (!mounted) {
        image.dispose();
        return;
      }
      backgroundImage?.dispose();
      backgroundImage = image;
      setState(() {});
    } catch (error) {
      debugPrint('Background image initialization failed: $error');
    }
  }

  String get _currentBackgroundAsset {
    final stage = _activeStageNumber;
    final id = stage == null ? GameSettings.currentBackground : StageCampaign.backgroundId(stage);
    return GameSettings.backgrounds.firstWhere((background) => background.id == id,
      orElse: () => GameSettings.backgrounds.first).asset;
  }
  StageProfile? get _stageProfile {
    final stage = _activeStageNumber;
    return stage == null ? null : StageCampaign.profile(stage);
  }
  bool _isStageObjectiveComplete() {
    final profile = _stageProfile;
    if (profile == null) return false;
    switch (profile.objective) {
      case 0: return GameSettings.totalPoints >= profile.targetPoints;
      case 1: return _defeatedEnemies >= profile.targetKills;
      case 2: return gameStartTime != null && DateTime.now().difference(gameStartTime!).inSeconds >= profile.surviveSeconds;
      case 3: return _foodsCollected >= profile.targetFood;
      case 4: return snakes.firstWhere((snake) => snake.isPlayer).length >= profile.targetLength;
      case 5: return _defeatedEnemies >= profile.targetKills && _foodsCollected >= profile.targetFood;
      case 6: return gameStartTime != null && _playerHealth == _maxPlayerHealth &&
        DateTime.now().difference(gameStartTime!).inSeconds >= profile.surviveSeconds;
      default: return _defeatedEnemies >= profile.enemyCount;
    }
  }

  void _startGameLoop() {
    gameTimer?.cancel();
    _movementTicker?.stop();

    if (!mounted || !_gameInitialized) return;

    for (final snake in snakes) {
      snake.movementProgress = 0;
    }
    _lastMovementElapsed = Duration.zero;
    _updateGame();

    gameTimer = Timer.periodic(const Duration(milliseconds: 80), (_) {
      if (mounted && _gameInitialized) _updateGame();
    });

    _movementTicker ??= createTicker((elapsed) {
      if (!mounted || !_gameInitialized) return;

      final frameDuration = elapsed - _lastMovementElapsed;
      _lastMovementElapsed = elapsed;
      final elapsedFrames = (frameDuration.inMicroseconds /
              const Duration(milliseconds: 16).inMicroseconds)
          .clamp(0.0, 8.0)
          .toDouble();
      if (elapsedFrames > 0) _updateMovement(elapsedFrames);
    });
    _movementTicker!.start();
  }

  void _resetGame() {
    _gameOverInProgress = false;
    _stageCompletionInProgress = false;
    _invincibilityTimer?.cancel();
    _invincibilityDeadline = null;
    _pausedInvincibilityRemaining = null;
    _gamePausedAt = null;
    gameStartTime = DateTime.now();
    GameSettings.totalPoints = 0;
    GameSettings.level = 1;
    final profile = _stageProfile;
    _maxPlayerHealth = profile?.playerLives ?? 3;
    _playerHealth = _maxPlayerHealth;
    _defeatedEnemies = 0;
    _foodsCollected = 0;
    _stageRandom = profile == null ? null : math.Random(profile.seed);
    _currentSpeed = _baseSpeed * (profile?.playerSpeed ?? 1.0);
    stageObstacles = <Offset>[];
    if (profile != null) {
      final mapRandom = math.Random(profile.seed ^ 0x45D9F3B);
      var attempts = 0;
      while (stageObstacles.length < profile.obstacleCount && attempts < profile.obstacleCount * 30) {
        attempts++;
        final index = attempts - 1;
        Offset candidate;
        switch (profile.mapStyle) {
          case 1: // Parallel barrier rows with deliberate openings.
            final column = index % 4;
            final row = index ~/ 4;
            final gap = 1 + ((profile.seed >> (column + 2)) % 3);
            candidate = Offset(420 + column * 720.0, 260 + row * 155.0 + (row >= gap ? 260 : 0));
            break;
          case 2: // Circular ring barriers.
            final a = index * (math.pi * 2 / profile.obstacleCount);
            final radius = index.isEven ? 780.0 : 1080.0;
            candidate = Offset(_worldSize.width / 2 + math.cos(a) * radius,
              _worldSize.height / 2 + math.sin(a) * radius);
            break;
          case 3: // Four obstacle clusters.
            final quadrant = index % 4;
            final clusterX = quadrant.isEven ? 620.0 : 2380.0;
            final clusterY = quadrant < 2 ? 620.0 : 2380.0;
            candidate = Offset(clusterX + (mapRandom.nextDouble() - 0.5) * 430,
              clusterY + (mapRandom.nextDouble() - 0.5) * 430);
            break;
          case 4: // Multi-row zig-zag lanes with safe gaps.
            final column = index % 10;
            final row = index ~/ 10;
            candidate = Offset(
              180 + column * 290.0,
              380 + row * 720.0 + (column.isEven ? 0 : 180),
            );
            break;
          case 5: // Maze-like alternating corridors.
            final row = index ~/ 4;
            final column = index % 4;
            final gapColumn = (row + profile.seed % 4) % 4;
            candidate = Offset(200 + column * 800.0, 160 + row * 280.0 + (column == gapColumn ? 100 : 0));
            break;
          case 6: // Diagonal staggered lanes.
            candidate = Offset(220 + (index * 187.0) % 2560,
              240 + (index * 293.0 + (index.isEven ? 0 : 420)) % 2520);
            break;
          case 7: // Expanding spiral route.
            final angle = index * 2.399963229728653;
            final radius = 520.0 + (index % 7) * 105.0;
            candidate = Offset(_worldSize.width / 2 + math.cos(angle) * radius,
              _worldSize.height / 2 + math.sin(angle) * radius);
            break;
          case 8: // Four cross-lanes with alternating gaps.
            final lane = index % 4;
            final step = index ~/ 4;
            final offset = 250.0 + step * 260.0;
            candidate = switch (lane) {
              0 => Offset(offset, 420 + (step.isEven ? 0 : 520)),
              1 => Offset(2580 - offset, 2580 - (step.isEven ? 520 : 0)),
              2 => Offset(420 + (step.isEven ? 0 : 520), offset),
              _ => Offset(2580 - (step.isEven ? 520 : 0), 2580 - offset),
            };
            break;
          case 9: // Perimeter route with broken corners.
            final side = index % 4;
            final step = index ~/ 4;
            final along = 420.0 + step * 245.0;
            candidate = switch (side) {
              0 => Offset(along, 220),
              1 => Offset(2780, along),
              2 => Offset(2780 - along, 2780),
              _ => Offset(220, 2780 - along),
            };
            break;
          case 10: // Dense grid with offset openings.
            final row = index ~/ 6;
            final column = index % 6;
            final gap = (row * 3 + profile.seed % 6) % 6;
            candidate = Offset(220 + column * 480.0,
              180 + row * 380.0 + (column == gap ? 120 : 0));
            break;
          case 11: // Uneven island groups.
            final island = index % 5;
            final centers = <Offset>[
              const Offset(520, 520), const Offset(2480, 520),
              const Offset(520, 2480), const Offset(2480, 2480),
              const Offset(1500, 1500),
            ];
            final centerPoint = centers[island];
            candidate = centerPoint + Offset(
              (mapRandom.nextDouble() - 0.5) * 560,
              (mapRandom.nextDouble() - 0.5) * 560,
            );
            break;
          default: // Scattered rocks.
            candidate = Offset(180 + mapRandom.nextDouble() * (_worldSize.width - 360),
              180 + mapRandom.nextDouble() * (_worldSize.height - 360));
        }

        // Keep the designed pattern as the primary layout. If a dense pattern
        // runs out of valid unique positions, fill the remaining slots with
        // deterministic seeded positions instead of silently creating a
        // shorter obstacle course.
        if (attempts > profile.obstacleCount * 10) {
          candidate = Offset(
            180 + mapRandom.nextDouble() * (_worldSize.width - 360),
            180 + mapRandom.nextDouble() * (_worldSize.height - 360),
          );
        }
        if ((candidate - Offset(_worldSize.width / 2, _worldSize.height / 2)).distance < 470) continue;
        if (candidate.dx < 100 || candidate.dx > 2900 || candidate.dy < 100 || candidate.dy > 2900) continue;
        if (stageObstacles.any((point) => (point - candidate).distance < 92)) continue;
        stageObstacles.add(candidate);
      }
    }
    _shakeOffset = 0;
    _isInvincible = true; // ✅ Set invincibility flag when resetting
    angle = 0;

    final center = Offset(_worldSize.width / 2, _worldSize.height / 2);

    final playerBody = <Offset>[
      Offset(center.dx - _worldCellSize * 4, center.dy),
      Offset(center.dx - _worldCellSize * 3, center.dy),
      Offset(center.dx - _worldCellSize * 2, center.dy),
      Offset(center.dx - _worldCellSize, center.dy),
      Offset(center.dx, center.dy),
    ];

    final enemyCount = profile?.enemyCount ?? 6;
    final enemyPositions = profile == null
        ? <Offset>[center + const Offset(-240, -240), center + const Offset(240, -240),
            center + const Offset(-240, 240), center + const Offset(240, 240),
            center + const Offset(0, -300), center + const Offset(0, 300)]
        : List<Offset>.generate(enemyCount, (index) {
            final a = math.pi * 2 * index / enemyCount + (profile.seed % 100) / 100;
            final radius = 520.0 + (index % 3) * 85.0;
            return center + Offset(math.cos(a) * radius, math.sin(a) * radius);
          });

    final List<Color> enemyColors = [Colors.blueAccent, Colors.pinkAccent, Colors.orangeAccent,
      Colors.purpleAccent, Colors.redAccent, Colors.tealAccent, Colors.cyanAccent,
      Colors.limeAccent, Colors.deepOrangeAccent];

    final List<String> enemySkins = ['ocean', 'sunset', 'gold', 'neon', 'ice'];
    final List<double> enemyAngles = profile == null
        ? <double>[math.pi / 2, -math.pi / 2, math.pi, 0, math.pi / 3, -math.pi / 3]
        : List<double>.generate(enemyCount, (index) => math.pi * 2 * index / enemyCount + math.pi / 2);

    snakes = [
      SnakeEntity(
        body: playerBody,
        color: GameSettings.currentSkin.color,
        skinId: GameSettings.currentSkin.id,
        bodyStyle: GameSettings.currentSkin.bodyStyle,
        angle: 0,
        isPlayer: true,
        alive: true,
      ),
    ];

    for (int i = 0; i < enemyCount; i++) {
      final startPos = enemyPositions[i % enemyPositions.length];
      final body = <Offset>[];
      for (int j = 0; j < 5; j++) {
        body.add(
          Offset(
            startPos.dx + (j * _worldCellSize) * math.cos(enemyAngles[i]),
            startPos.dy + (j * _worldCellSize) * math.sin(enemyAngles[i]),
          ),
        );
      }
      snakes.add(
        SnakeEntity(
          body: body,
          color: enemyColors[(i + (profile?.seed ?? 0)) % enemyColors.length],
          skinId: enemySkins[(i + (profile?.seed ?? 0)) % enemySkins.length],
          bodyStyle: GameSettings.skins
              .firstWhere(
                (skin) => skin.id == enemySkins[(i + (profile?.seed ?? 0)) % enemySkins.length],
                orElse: () => GameSettings.skins.first,
              )
              .bodyStyle,
          angle: enemyAngles[i],
          isPlayer: false,
          alive: true,
        ),
      );
    }

    foods = List.generate(profile?.foodCount ?? 15, (_) => _randomFood());
    isDanger = false;
    _gameInitialized = true;

    // ✅ Extend invincibility period to 3 seconds
    _scheduleInvincibility(const Duration(seconds: 3));
  }

  FoodItem _randomFood() {
    final random = _stageRandom ?? _rnd;
    var position = Offset.zero;
    var attempts = 0;
    do {
      position = Offset(
        random.nextDouble() * (_worldSize.width - 80) + 40,
        random.nextDouble() * (_worldSize.height - 80) + 40,
      );
      attempts++;
    } while (_activeStageNumber != null && attempts < 30 &&
        stageObstacles.any((obstacle) => _wrappedDistance(position, obstacle) < 72));
    return FoodItem(pos: position, color: _fruitColors[random.nextInt(_fruitColors.length)]);
  }

  void _updateGame() {
    // A queued timer tick must not mutate the arena after a terminal dialog
    // or stage-complete transition has already stopped the game loop.
    if (!mounted || !_gameInitialized || _gameOverInProgress || _stageCompletionInProgress) return;
    _respawnBattleEnemies();

    final profile = _stageProfile;
    _currentSpeed = (_baseSpeed + (GameSettings.totalPoints / 150) * 0.4) * (profile?.playerSpeed ?? 1.0);
    if (_currentSpeed > 8.5) _currentSpeed = 8.5;
    if (_activeStageNumber != null && !_gameOverInProgress && !_stageCompletionInProgress &&
        _playerHealth > 0 && _isStageObjectiveComplete()) {
      unawaited(_completeStage());
      return;
    }

    final int newLevel = (GameSettings.totalPoints ~/ 100) + 1;
    if (newLevel > GameSettings.level) {
      GameSettings.level = newLevel;
      foods.addAll(List.generate(2, (_) => _randomFood()));

      if (GameSettings.soundEnabled) {
        unawaited(_playSound('audio/eat.mp3'));
      }
    }

    final playerSnake = snakes.firstWhere((s) => s.isPlayer);

    isDanger = snakes.where((s) => !s.isPlayer && s.alive).any(
          (enemy) =>
              _wrappedDistance(
                _currentHeadPosition(playerSnake),
                _currentHeadPosition(enemy),
              ) <
              150,
        );

    if (_shakeEndTime != null && DateTime.now().isAfter(_shakeEndTime!)) {
      _shakeOffset = 0;
      _shakeEndTime = null;
    } else if (_shakeEndTime != null) {
      _shakeOffset = (_rnd.nextDouble() - 0.5) * 4;
    }

    setState(() {});
  }





  void _setDirection(double requestedAngle) {
    _syncMusicPreference();
    _startMusic();
    final currentDirection = snakes.firstWhere((snake) => snake.isPlayer).angle;
    if (math.cos(requestedAngle - currentDirection) < -1e-6) return;
    if (requestedAngle == angle) return;
    setState(() => angle = requestedAngle);
  }

  void _updateMovement(double elapsedFrames) {
    // Ticker callbacks already queued for this frame may arrive after the
    // game-over dialog starts; keep the terminal board completely frozen.
    if (!mounted || !_gameInitialized || _gameOverInProgress || _stageCompletionInProgress) return;
    _syncMusicPreference();

    if (snakes.isEmpty) return;

    final playerSnake = snakes.firstWhere(
      (s) => s.isPlayer,
      orElse: () => snakes.first,
    );

    var moved = false;
    for (final snake in snakes) {
      if (!snake.alive) continue;

      final double speedMultiplier = snake.isPlayer ? 1.0 : (_stageProfile?.enemySpeed ?? 0.55);
      final double turboMultiplier = (isTurbo && snake.isPlayer) ? 1.9 : 1.0;
      final double speed = _currentSpeed * speedMultiplier * turboMultiplier;
      snake.movementProgress += speed * elapsedFrames;

      while (snake.movementProgress >= _worldCellSize) {
        snake.movementProgress -= _worldCellSize;
        final head = snake.head;
        final nextHead = Offset(
          _wrapCoordinate(
            head.dx + math.cos(snake.angle) * _worldCellSize,
            _worldSize.width,
          ),
          _wrapCoordinate(
            head.dy + math.sin(snake.angle) * _worldCellSize,
            _worldSize.height,
          ),
        );
        if (_activeStageNumber != null && stageObstacles.any((obstacle) => _wrappedDistance(nextHead, obstacle) < 34)) {
          if (snake.isPlayer) {
            _applyDamage();
            if (_gameOverInProgress) return;
            angle += math.pi / 2;
            snake.angle = angle;
          } else {
            snake.angle += (snake.body.length.isEven ? 1 : -1) * math.pi / 2;
          }
          continue;
        }
        snake.body.add(nextHead);
        moved = true;

        var ate = false;
        for (int i = 0; i < foods.length; i++) {
          if (_wrappedDistance(nextHead, foods[i].pos) < _worldCellSize * 1.4) {
            foods.removeAt(i);
            foods.add(_randomFood());

            if (snake.isPlayer) {
              _foodsCollected++;
              GameSettings.totalPoints += 10;
              GameSettings.addCoins(5);
              if (GameSettings.totalPoints > GameSettings.highScore) {
                GameSettings.highScore = GameSettings.totalPoints;
              }

              if (GameSettings.soundEnabled) {
                unawaited(_playSound('audio/eat.mp3'));
              }
              if (GameSettings.vibrationEnabled) {
                unawaited(_safeVibrate(50));
              }

              _shakeEndTime = DateTime.now().add(
                const Duration(milliseconds: 100),
              );
            }

            ate = true;
            break;
          }
        }

        if (!ate && snake.body.length > 3) {
          snake.body.removeAt(0);
        }

        if (snake.isPlayer) {
          snake.angle = angle;
        } else {
          _updateEnemyAngle(snake);
        }
      }
    }

    if (moved) {
      _checkCollisionsByLength();
      if (_gameOverInProgress) return;
      final stage = _activeStageNumber;
      if (stage != null && !_gameOverInProgress && !_stageCompletionInProgress &&
          _playerHealth > 0 && _isStageObjectiveComplete()) {
        unawaited(_completeStage());
        return;
      }
      if (_playerLost(playerSnake)) {
        unawaited(_gameOver());
        return;
      }
    }
    if (!_gameOverInProgress && !_stageCompletionInProgress) setState(() {});
  }


  double _wrappedDistance(Offset first, Offset second) {
    final dx = _wrappedDelta(first.dx - second.dx, _worldSize.width);
    final dy = _wrappedDelta(first.dy - second.dy, _worldSize.height);
    return Offset(dx, dy).distance;
  }

  Offset _currentHeadPosition(SnakeEntity snake) => Offset(
        _wrapCoordinate(
          snake.head.dx + math.cos(snake.angle) * snake.movementProgress,
          _worldSize.width,
        ),
        _wrapCoordinate(
          snake.head.dy + math.sin(snake.angle) * snake.movementProgress,
          _worldSize.height,
        ),
      );

  Offset _wrappedDirection(Offset from, Offset to) => Offset(
        _wrappedDelta(to.dx - from.dx, _worldSize.width),
        _wrappedDelta(to.dy - from.dy, _worldSize.height),
      );

  double _wrappedDelta(double delta, double extent) =>
      ((delta + extent / 2) % extent + extent) % extent - extent / 2;

  void _checkCollisionsByLength() {
    if (_isInvincible || _gameOverInProgress || _stageCompletionInProgress) return;

    final activeSnakes = snakes.where((s) => s.alive).toList();

    for (int i = 0; i < activeSnakes.length; i++) {
      if (_gameOverInProgress || _stageCompletionInProgress) return;
      for (int j = i + 1; j < activeSnakes.length; j++) {
        if (_gameOverInProgress || _stageCompletionInProgress) return;
        final snakeA = activeSnakes[i];
        final snakeB = activeSnakes[j];
        if (!snakeA.alive || !snakeB.alive) continue;
        final headA = _currentHeadPosition(snakeA);
        final headB = _currentHeadPosition(snakeB);

        if (_wrappedDistance(headA, headB) < 25) {
          if (snakeA.length > snakeB.length) {
            _eatSnake(snakeA, snakeB);
          } else if (snakeB.length > snakeA.length) {
            _eatSnake(snakeB, snakeA);
          } else {
            if (snakeA.isPlayer || snakeB.isPlayer) {
              _applyDamage();
              if (_gameOverInProgress || _isInvincible) return;
            }

            final pushBack = _wrappedDirection(headB, headA) * 0.3;
            if (snakeA.body.length > 2) {
              final newHeadA = Offset(
                _wrapCoordinate(headA.dx + pushBack.dx, _worldSize.width),
                _wrapCoordinate(headA.dy + pushBack.dy, _worldSize.height),
              );
              snakeA.body.add(newHeadA);
              snakeA.body.removeAt(0);
            }
            if (snakeB.body.length > 2) {
              final newHeadB = Offset(
                _wrapCoordinate(headB.dx - pushBack.dx, _worldSize.width),
                _wrapCoordinate(headB.dy - pushBack.dy, _worldSize.height),
              );
              snakeB.body.add(newHeadB);
              snakeB.body.removeAt(0);
            }
          }
          // A player hit applies knockback and starts invulnerability. Stop
          // this collision pass immediately so another pair cannot damage the
          // same player during the same movement frame.
          if ((snakeA.isPlayer || snakeB.isPlayer) && _isInvincible) return;
        }

        // Resolve head-to-body contact across the full opponent body. The
        // longer snake wins; a shorter enemy must not damage a longer player.
        if (!snakeA.alive || !snakeB.alive) continue;

        final aHitsB = snakeB.body
            .take(snakeB.body.length > 4 ? snakeB.body.length - 4 : 0)
            .any((segment) => _wrappedDistance(headA, segment) < 25);
        if (aHitsB) {
          if (snakeA.length > snakeB.length) {
            _eatSnake(snakeA, snakeB);
          } else if (snakeB.length > snakeA.length) {
            _eatSnake(snakeB, snakeA);
          } else if (snakeA.isPlayer || snakeB.isPlayer) {
            // Equal-sized snakes are not allowed to consume one another.
            // Treat a tie as a non-lethal contact, matching head-to-head rules.
            _applyDamage();
            if (_gameOverInProgress || _isInvincible) return;
          }
          if (_gameOverInProgress || _isInvincible) return;
          continue;
        }

        final bHitsA = snakeA.body
            .take(snakeA.body.length > 4 ? snakeA.body.length - 4 : 0)
            .any((segment) => _wrappedDistance(headB, segment) < 25);
        if (bHitsA) {
          if (snakeB.length > snakeA.length) {
            _eatSnake(snakeB, snakeA);
          } else if (snakeA.length > snakeB.length) {
            _eatSnake(snakeA, snakeB);
          } else if (snakeA.isPlayer || snakeB.isPlayer) {
            _applyDamage();
            if (_gameOverInProgress || _isInvincible) return;
          }
          if (_gameOverInProgress || _isInvincible) return;
        }
      }
    }
  }


  void _respawnBattleEnemies() {
    if (_activeStageNumber != null) return;
    final now = DateTime.now();
    final player = snakes.firstWhere((snake) => snake.isPlayer);
    for (final enemy in snakes) {
      if (enemy.isPlayer || enemy.alive || enemy.respawnAt == null ||
          now.isBefore(enemy.respawnAt!)) {
        continue;
      }

      var spawn = Offset.zero;
      var angle = 0.0;
      var safe = false;
      for (var attempt = 0; attempt < 40 && !safe; attempt++) {
        spawn = Offset(
          100 + _rnd.nextDouble() * (_worldSize.width - 200),
          100 + _rnd.nextDouble() * (_worldSize.height - 200),
        );
        angle = _rnd.nextDouble() * math.pi * 2;
        safe = _wrappedDistance(spawn, _currentHeadPosition(player)) > 280 &&
            snakes.where((other) => other.alive && other != enemy).every(
              (other) => _wrappedDistance(spawn, _currentHeadPosition(other)) > 180,
            );
      }
      if (!safe) {
        enemy.respawnAt = now.add(const Duration(seconds: 1));
        continue;
      }

      enemy.body
        ..clear()
        ..addAll(List<Offset>.generate(
          5,
          (index) => Offset(
            _wrapCoordinate(spawn.dx - index * _worldCellSize * math.cos(angle), _worldSize.width),
            _wrapCoordinate(spawn.dy - index * _worldCellSize * math.sin(angle), _worldSize.height),
          ),
        ));
      enemy
        ..angle = angle
        ..movementProgress = 0
        ..alive = true
        ..respawnAt = null;
    }
  }

  void _eatSnake(SnakeEntity winner, SnakeEntity loser) {
    if (!winner.alive || !loser.alive) return;

    // The larger snake grows regardless of whether the winner is the player
    // or an AI enemy. A player that is eaten loses a life through the
    // existing health system; an AI snake is removed from the arena.
    final loserLength = loser.body.length;
    final growAmount = math.min(8, loserLength ~/ 2);
    for (int i = 0; i < growAmount; i++) {
      winner.body.insert(0, winner.body.first);
    }

    if (loser.isPlayer) {
      _applyDamage();
    } else {
      loser.alive = false;
      if (_activeStageNumber == null) {
        loser.respawnAt = DateTime.now().add(const Duration(seconds: 4));
      }
      if (_activeStageNumber != null) _defeatedEnemies++;
    }

    if (winner.isPlayer && !loser.isPlayer) {
      GameSettings.totalPoints += loserLength * 10;
      GameSettings.addCoins(loserLength * 3);

      if (GameSettings.soundEnabled) {
        unawaited(_playSound('audio/eat.mp3'));
      }

      _shakeEndTime = DateTime.now().add(const Duration(milliseconds: 150));
    }
  }

  bool _playerLost(SnakeEntity player) {
    if (!player.alive) return true;

    // ✅ Don't check collision if invincible
    if (_isInvincible) return false;

    final head = _currentHeadPosition(player);

    // ✅ Only check self-collision for segments far from head (at least 5 segments back)
    for (int i = 0; i < player.body.length - 5; i++) {
      if (_wrappedDistance(head, player.body[i]) < 15) {
        _applyDamage();
        return !player.alive || _gameOverInProgress;
      }
    }

    return false;
  }

  void _applyDamage() {
    // All damage sources (including stage obstacles) must honor the same
    // invulnerability window. Previously obstacle hits bypassed the flag and
    // could remove a life before the one-second protection expired.
    if (!mounted || _gameOverInProgress || _stageCompletionInProgress || _isInvincible) {
      return;
    }
    if (_lastDamageTime != null &&
        DateTime.now().difference(_lastDamageTime!).inMilliseconds < 800) {
      return;
    }

    _lastDamageTime = DateTime.now();
    _playerHealth--;

    if (GameSettings.vibrationEnabled) {
      unawaited(_safeVibrate(200));
    }

    if (GameSettings.soundEnabled) {
      unawaited(_playSound('audio/die.mp3'));
    }

    _shakeEndTime = DateTime.now().add(const Duration(milliseconds: 200));

    if (_playerHealth <= 0) {
      final playerSnake = snakes.firstWhere((s) => s.isPlayer);
      playerSnake.alive = false;
      unawaited(_gameOver());
    } else {
      final playerSnake = snakes.firstWhere((s) => s.isPlayer);
      final knockbackDirection = Offset(
        -math.cos(playerSnake.angle) * 35,
        -math.sin(playerSnake.angle) * 35,
      );

      for (var index = 0; index < playerSnake.body.length; index++) {
        final point = playerSnake.body[index] + knockbackDirection;
        playerSnake.body[index] = Offset(
          _wrapCoordinate(point.dx, _worldSize.width),
          _wrapCoordinate(point.dy, _worldSize.height),
        );
      }
      playerSnake.movementProgress = 0;

      _scheduleInvincibility(const Duration(seconds: 1));
      setState(() {});

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.favorite, color: Colors.red),
              const SizedBox(width: 10),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Health: $_playerHealth / $_maxPlayerHealth',
                    style: const TextStyle(color: Colors.white, fontSize: 16),
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: Colors.red.shade800,
          duration: const Duration(milliseconds: 600),
        ),
      );
    }
  }

  // Limit enemy steering to a gradual turn so each body segment follows
  // the previous one instead of folding across the snake's own body.
  double _turnAngleToward(double currentAngle, double targetAngle) {
    final delta = (targetAngle - currentAngle + math.pi) %
            (math.pi * 2) -
        math.pi;
    const maxTurnPerSegment = math.pi / 10; // 18 degrees per body segment.
    final limitedDelta = delta
        .clamp(-maxTurnPerSegment, maxTurnPerSegment)
        .toDouble();
    return currentAngle + limitedDelta;
  }

  void _updateEnemyAngle(SnakeEntity enemy) {
    if (foods.isEmpty || !enemy.alive) return;

    final enemyHead = _currentHeadPosition(enemy);
    var steerX = 0.0;
    var steerY = 0.0;

    void addDirection(Offset direction, double weight) {
      final magnitude = direction.distance;
      if (magnitude < 0.001) return;
      steerX += direction.dx / magnitude * weight;
      steerY += direction.dy / magnitude * weight;
    }

    // Food is the default objective; avoid random target switching so the
    // enemy follows a readable path instead of twitching between updates.
    final nearestFood = foods.reduce((a, b) =>
        _wrappedDistance(a.pos, enemyHead) <
                _wrappedDistance(b.pos, enemyHead)
            ? a
            : b);
    final aggression = _stageProfile?.aggression ?? 1.0;
    addDirection(_wrappedDirection(enemyHead, nearestFood.pos), aggression);

    for (final other in snakes) {
      if (other == enemy || !other.alive) continue;

      final otherHead = _currentHeadPosition(other);
      final distance = _wrappedDistance(enemyHead, otherHead);
      if (distance > 300) continue;

      final towardOther = _wrappedDirection(enemyHead, otherHead);
      final isLarger = other.length > enemy.length;
      final isSmaller = other.length < enemy.length;

      // A smaller enemy actively escapes a larger snake instead of
      // suicidally chasing it. Threat avoidance takes priority over food.
      if (isLarger && distance < 190) {
        final away = Offset(-towardOther.dx, -towardOther.dy);
        addDirection(away, distance < 85 ? 5.0 : 3.2);
      } else if (isSmaller && distance < 230) {
        // Hunt a nearby weaker opponent, including the player, but only
        // when there is a safe size advantage.
        addDirection(towardOther, (distance < 120 ? 2.0 : 1.25) * aggression);
      }

      // Avoid the entire body, not just the opponent's head. This reduces
      // head-on traps and prevents the AI from steering through long bodies.
      for (var index = 0; index < other.body.length - 3; index++) {
        final segment = other.body[index];
        final away = _wrappedDirection(segment, enemyHead);
        final bodyDistance = away.distance;
        if (bodyDistance > 72 || bodyDistance < 0.001) continue;
        final strength = (72 - bodyDistance) / 72;
        addDirection(away, strength * (isLarger ? 4.5 : 2.8));
      }
    }

    if (steerX.abs() + steerY.abs() < 0.001) return;

    // Tiny stable variation keeps enemies from moving in identical lines
    // without introducing abrupt random turns.
    final desiredAngle = math.atan2(steerY, steerX) +
        (_rnd.nextDouble() - 0.5) * (0.035 / (_stageProfile?.aggression ?? 1.0));
    enemy.angle = _turnAngleToward(enemy.angle, desiredAngle);
  }

  Future<void> _reviveAfterReward() async {
    if (_rewardRequestInProgress || !mounted) return;
    setState(() => _rewardRequestInProgress = true);
    var rewarded = false;
    try {
      rewarded = await AdService.instance.showRewardedAd();
    } catch (error, stackTrace) {
      debugPrint('Extra-life rewarded flow failed: $error\\n$stackTrace');
    }
    if (!mounted) return;
    setState(() => _rewardRequestInProgress = false);
    if (!rewarded) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Reward unavailable. Please try again later.')),
      );
      return;
    }

    _gameOverInProgress = false;
    final player = snakes.firstWhere((snake) => snake.isPlayer);
    player.alive = true;
    _playerHealth = 1;
    _lastDamageTime = DateTime.now();
    _scheduleInvincibility(const Duration(seconds: 3));
    final retreat = Offset(
      -math.cos(player.angle) * 100,
      -math.sin(player.angle) * 100,
    );
    for (var i = 0; i < player.body.length; i++) {
      final point = player.body[i] + retreat;
      player.body[i] = Offset(
        _wrapCoordinate(point.dx, _worldSize.width),
        _wrapCoordinate(point.dy, _worldSize.height),
      );
    }
    player.movementProgress = 0;
    if (mounted) {
      Navigator.of(context).pop();
      setState(() {});
      _startGameLoop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Extra life activated! Keep playing.'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  Future<void> _skipStageAfterReward() async {
    if (_rewardRequestInProgress || !mounted) return;
    final stage = _activeStageNumber;
    if (stage == null) return;
    setState(() => _rewardRequestInProgress = true);
    var rewarded = false;
    try {
      rewarded = await AdService.instance.showRewardedAd();
    } catch (error, stackTrace) {
      debugPrint('Stage-skip rewarded flow failed: $error\\n$stackTrace');
    }
    if (!mounted) return;
    setState(() => _rewardRequestInProgress = false);
    if (!rewarded) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Reward unavailable. The stage was not skipped.')),
      );
      return;
    }

    // A rewarded skip counts as completing this stage and permanently
    // unlocks the next one, so campaign progress remains consistent.
    if (stage < StageCampaign.count) {
      final nextStage = stage + 1;
      GameSettings.maxUnlockedStage =
          math.max(GameSettings.maxUnlockedStage, nextStage).toInt();
      await GameSettings.save();
      if (!mounted) return;
      _gameOverInProgress = false;
      Navigator.of(context).pop();
      _activeStageNumber = nextStage;
      _resetGame();
      _loadBackgroundImage(_currentBackgroundAsset);
      _startGameLoop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Stage $stage skipped. Stage $nextStage unlocked.')),
      );
    } else {
      await GameSettings.save();
      if (!mounted) return;
      _gameOverInProgress = false;
      Navigator.of(context).pop();
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Campaign completed!')),
      );
    }
  }

  Future<void> _completeStage() async {
    final stage = _activeStageNumber;
    if (stage == null || _stageCompletionInProgress || !mounted) return;
    _stageCompletionInProgress = true;
    gameTimer?.cancel();
    _movementTicker?.stop();
    _invincibilityTimer?.cancel();
    if (stage < StageCampaign.count) {
      GameSettings.maxUnlockedStage = math.max(GameSettings.maxUnlockedStage, stage + 1).toInt();
    }
    await GameSettings.save();
    if (!mounted) return;
    final nextStage = stage + 1;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: const Text('STAGE COMPLETE!', style: TextStyle(color: Colors.green)),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Stage $stage completed', style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Text('Points: ${GameSettings.totalPoints}'),
          Text(StageCampaign.objectiveFor(stage)),
          Text(stage < StageCampaign.count ? 'Stage $nextStage is now unlocked.' : 'You completed the entire campaign!', textAlign: TextAlign.center),
        ]),
        actions: [
          TextButton(onPressed: () {
            Navigator.of(dialogContext).pop();
            Navigator.of(context).pop();
          }, child: const Text('STAGE LIST')),
          TextButton(onPressed: () {
            Navigator.of(dialogContext).pop();
            _resetGame();
            _loadBackgroundImage(_currentBackgroundAsset);
            _startGameLoop();
          }, child: const Text('REPLAY')),
          if (stage < StageCampaign.count)
            ElevatedButton(onPressed: () {
              Navigator.of(dialogContext).pop();
              _activeStageNumber = nextStage;
              _resetGame();
              _loadBackgroundImage(_currentBackgroundAsset);
              _startGameLoop();
            }, child: const Text('NEXT STAGE')),
        ],
      ),
    );
  }

  Future<void> _gameOver() async {
    if (_gameOverInProgress || _stageCompletionInProgress) return;
    _gameOverInProgress = true;
    gameTimer?.cancel();
    _movementTicker?.stop();
    _invincibilityTimer?.cancel();

    if (GameSettings.soundEnabled) {
      unawaited(_playSound('audio/die.mp3'));
    }
    if (GameSettings.vibrationEnabled) {
      unawaited(_safeVibrate(500));
    }

    if (!mounted) return;

    if (mounted) {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            final isLandscape =
                MediaQuery.orientationOf(dialogContext) == Orientation.landscape;

            Widget extraLifeButton() => SizedBox(
                  height: 48,
                  child: TextButton.icon(
                    onPressed: _rewardRequestInProgress
                        ? null
                        : () async {
                            setDialogState(() {});
                            await _reviveAfterReward();
                            if (dialogContext.mounted) setDialogState(() {});
                          },
                    icon: _rewardRequestInProgress
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.favorite),
                    label: Text(
                      _rewardRequestInProgress
                          ? 'LOADING AD...'
                          : 'WATCH AD — EXTRA LIFE',
                      textAlign: TextAlign.center,
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: Colors.deepPurple,
                      disabledBackgroundColor: Colors.grey,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                  ),
                );

            Widget skipStageButton() => SizedBox(
                  height: 48,
                  child: TextButton.icon(
                    onPressed: _rewardRequestInProgress
                        ? null
                        : () async {
                            setDialogState(() {});
                            await _skipStageAfterReward();
                            if (dialogContext.mounted) setDialogState(() {});
                          },
                    icon: const Icon(Icons.skip_next),
                    label: Text(
                      _rewardRequestInProgress
                          ? 'LOADING AD...'
                          : 'WATCH AD — SKIP STAGE',
                      textAlign: TextAlign.center,
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      backgroundColor: Colors.teal.shade800,
                      disabledBackgroundColor: Colors.grey,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                  ),
                );

            Widget retryButton() => SizedBox(
                  height: 46,
                  child: TextButton(
                    onPressed: _rewardRequestInProgress
                        ? null
                        : () {
                            Navigator.of(dialogContext).pop();
                            _resetGame();
                            _startGameLoop();
                          },
                    style: TextButton.styleFrom(
                      backgroundColor: Colors.green,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('RETRY'),
                  ),
                );

            Widget homeButton() => SizedBox(
                  height: 46,
                  child: TextButton(
                    onPressed: _rewardRequestInProgress
                        ? null
                        : () => Navigator.of(dialogContext)
                            .popUntil((route) => route.isFirst),
                    child: const Text('HOME'),
                  ),
                );

            Widget pair(Widget first, Widget second) => Row(
                  children: [
                    Expanded(child: first),
                    const SizedBox(width: 10),
                    Expanded(child: second),
                  ],
                );

            return AlertDialog(
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 10,
              ),
              titlePadding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
              contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              title: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('GAME OVER', style: TextStyle(color: Colors.red)),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Points: ${GameSettings.totalPoints}',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Level: ${GameSettings.level}',
                        style: const TextStyle(fontSize: 16),
                      ),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'High Score: ${GameSettings.highScore}',
                        style: const TextStyle(color: Colors.yellow),
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Watch a rewarded video to continue with one extra life.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 10),
                    if (isLandscape) ...[
                      if (_activeStageNumber != null)
                        pair(extraLifeButton(), skipStageButton())
                      else
                        SizedBox(
                          width: double.infinity,
                          child: extraLifeButton(),
                        ),
                      const SizedBox(height: 8),
                      pair(retryButton(), homeButton()),
                    ] else ...[
                      SizedBox(width: double.infinity, child: extraLifeButton()),
                      if (_activeStageNumber != null) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: skipStageButton(),
                        ),
                      ],
                      const SizedBox(height: 8),
                      pair(retryButton(), homeButton()),
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      );
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AdService.instance.clearAdAudioCallbacks();
    _musicRetryTimer?.cancel();
    final player = backgroundMusic;
    if (player != null) unawaited(_disposeBackgroundMusic(player));
    gameTimer?.cancel();
    _movementTicker?.dispose();
    _invincibilityTimer?.cancel();
    snakeHeadImage?.dispose();
    snakeBody1Image?.dispose();
    snakeBody2Image?.dispose();
    snakeTailImage?.dispose();
    backgroundImage?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final playerSnake = snakes.firstWhere((s) => s.isPlayer);
    final displayedHealth = _playerHealth.clamp(0, _maxPlayerHealth).toInt();
    final missingHealth = (_maxPlayerHealth - displayedHealth)
        .clamp(0, _maxPlayerHealth)
        .toInt();
    final viewPadding = MediaQuery.viewPaddingOf(context);
    final rightSafeInset = viewPadding.right;
    final topSafeInset = viewPadding.top;
    final bottomSafeInset = viewPadding.bottom;
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          const adHeight = 40.0;
          final boardWidth = constraints.maxWidth;
          final boardTop = topSafeInset + adHeight;
          final boardHeight =
              math.max(0.0, constraints.maxHeight - boardTop - bottomSafeInset);
          return Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                top: boardTop,
                left: 0,
                right: 0,
                bottom: 0,
                child: Column(
                  children: [
                    Expanded(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        return Column(
                          children: [
                            Expanded(
                              child: LayoutBuilder(
                                builder: (context, constraints) {
                                  return Align(
                                    alignment: Alignment.topCenter,
                                    child: SizedBox(
                                      width: boardWidth,
                                      height: boardHeight,
                                      child: LayoutBuilder(
                                        builder: (context, constraints) {
                                          final viewportSize =
                                              constraints.biggest;
                                          final viewportScale =
                                              viewportSize.shortestSide / 400;
                                          final controlScale = viewportScale
                                              .clamp(0.55, 1.0)
                                              .toDouble();
                                          return Stack(
                                            children: [
                                              Positioned.fill(
                                                child: CustomPaint(
                                                  painter: GamePainter(
                                                    snakes,
                                                    foods,
                                                    worldSize: _worldSize,
                                                    worldCellSize:
                                                        _worldCellSize,
                                                    backgroundImage:
                                                        backgroundImage,
                                                    backgroundColor:
                                                        _getBackgroundColor(),
                                                    stageObstacles: stageObstacles,
                                                    stageBiome: _stageProfile?.biome ?? -1,
                                                    stageMapStyle: _stageProfile?.mapStyle ?? -1,
                                                    headImage: snakeHeadImage,
                                                    body1Image: snakeBody1Image,
                                                    body2Image: snakeBody2Image,
                                                    tailImage: snakeTailImage,
                                                    shakeOffset: _shakeOffset *
                                                        viewportScale,
                                                  ),
                                                ),
                                              ),
                                              Positioned(
                                                top: 48 * controlScale,
                                                left: 16 * controlScale,
                                                child: Container(
                                                  padding: EdgeInsets.symmetric(
                                                    horizontal: 12,
                                                    vertical: 8,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: Colors.black54,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      20,
                                                    ),
                                                  ),
                                                  child: Row(
                                                    children: [
                                                      ...List.generate(
                                                        displayedHealth,
                                                        (index) => Padding(
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                            horizontal: 2,
                                                          ),
                                                          child: Icon(
                                                            Icons.favorite,
                                                            color: Colors.red,
                                                            size: 24 *
                                                                controlScale,
                                                          ),
                                                        ),
                                                      ),
                                                      ...List.generate(
                                                        missingHealth,
                                                        (index) => Padding(
                                                          padding:
                                                              const EdgeInsets
                                                                  .symmetric(
                                                            horizontal: 2,
                                                          ),
                                                          child: Icon(
                                                            Icons
                                                                .favorite_border,
                                                            color: Colors.grey,
                                                            size: 24 *
                                                                controlScale,
                                                          ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                              Positioned(
                                                top: 48 * controlScale,
                                                right: 16 * controlScale +
                                                    rightSafeInset,
                                                child: Container(
                                                  key: const ValueKey(
                                                    'game-stats-panel',
                                                  ),
                                                  padding: EdgeInsets.symmetric(
                                                    horizontal:
                                                        16 * controlScale,
                                                    vertical: 8 * controlScale,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: Colors.black54,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      20,
                                                    ),
                                                  ),
                                                  child: FittedBox(
                                                    fit: BoxFit.scaleDown,
                                                    alignment:
                                                        Alignment.centerRight,
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .end,
                                                      children: [
                                                        Text(
                                                          'Score: ${GameSettings.totalPoints}',
                                                          style:
                                                              const TextStyle(
                                                            color: Colors.white,
                                                            fontSize: 18,
                                                            fontWeight:
                                                                FontWeight.bold,
                                                          ),
                                                        ),
                                                        Text(
                                                          'Level ${GameSettings.level}',
                                                          style:
                                                              const TextStyle(
                                                            color: Colors.yellow,
                                                            fontSize: 14,
                                                            fontWeight: FontWeight.bold,
                                                          ),
                                                        ),
                                                        Text(
                                                          'Enemies: ${snakes.where((s) => !s.isPlayer && s.alive).length}',
                                                          style:
                                                              const TextStyle(
                                                            color: Colors.orange,
                                                            fontSize: 12,
                                                            fontWeight: FontWeight.bold,
                                                          ),
                                                        ),
                                                        Text(
                                                          'Length: ${playerSnake.body.length}',
                                                          style:
                                                              const TextStyle(
                                                            color:
                                                                Colors.white70,
                                                            fontSize: 12,
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              Positioned(
                                                top: 118 * controlScale,
                                                left: 18 * controlScale,
                                                child: IgnorePointer(
                                                  child: SizedBox(
                                                    key: const ValueKey(
                                                      'game-minimap',
                                                    ),
                                                    width: 74 * controlScale,
                                                    height: 74 * controlScale,
                                                    child: CustomPaint(
                                                      painter: MinimapPainter(
                                                        snakes: snakes,
                                                        foods: foods,
                                                        worldSize: _worldSize,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              Positioned(
                                                top: 198 * controlScale,
                                                left: 18 * controlScale,
                                                child: Container(
                                                  padding: EdgeInsets.symmetric(
                                                    horizontal:
                                                        12 * controlScale,
                                                    vertical: 6 * controlScale,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: Colors.black54,
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                      15,
                                                    ),
                                                  ),
                                                  child: FittedBox(
                                                    fit: BoxFit.scaleDown,
                                                    child: Text(
                                                      'Speed: ${((_currentSpeed / _baseSpeed) * (isTurbo ? 1.9 : 1.0)).toStringAsFixed(1)}x',
                                                      style: const TextStyle(
                                                        color: Colors.cyan,
                                                        fontSize: 12,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              Positioned(
                                                top: 155 * controlScale,
                                                left: 0,
                                                right: 0,
                                                child: IgnorePointer(
                                                  ignoring: !_isInvincible,
                                                  child: AnimatedOpacity(
                                                    opacity:
                                                        _isInvincible ? 1 : 0,
                                                    duration: const Duration(
                                                      milliseconds: 200,
                                                    ),
                                                    child: Center(
                                                      child: Container(
                                                        padding: EdgeInsets
                                                            .symmetric(
                                                          horizontal:
                                                              20 * controlScale,
                                                          vertical:
                                                              8 * controlScale,
                                                        ),
                                                        decoration:
                                                            BoxDecoration(
                                                          color: Colors
                                                              .yellow.shade800,
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(
                                                            20,
                                                          ),
                                                        ),
                                                        child: const FittedBox(
                                                          fit: BoxFit.scaleDown,
                                                          child: Text(
                                                            'INVINCIBLE',
                                                            style: TextStyle(
                                                              color:
                                                                  Colors.white,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .bold,
                                                            ),
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              Positioned(
                                                top: 0,
                                                left: 0,
                                                right: 0,
                                                child: IgnorePointer(
                                                  ignoring: !isDanger ||
                                                      _isInvincible,
                                                  child: AnimatedOpacity(
                                                    opacity: isDanger &&
                                                            !_isInvincible
                                                        ? 1
                                                        : 0,
                                                    duration: const Duration(
                                                      milliseconds: 300,
                                                    ),
                                                    child: Container(
                                                      key: const ValueKey(
                                                        'danger-indicator',
                                                      ),
                                                      padding:
                                                          EdgeInsets.symmetric(
                                                        horizontal:
                                                            12 * controlScale,
                                                        vertical:
                                                            4 * controlScale,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: Colors
                                                            .red.shade700
                                                            .withAlpha(220),
                                                        borderRadius:
                                                            BorderRadius
                                                                .vertical(
                                                          bottom:
                                                              Radius.circular(
                                                            8 * controlScale,
                                                          ),
                                                        ),
                                                        boxShadow: [
                                                          BoxShadow(
                                                            color: Colors.red,
                                                            blurRadius: 10 *
                                                                controlScale,
                                                            spreadRadius: 1,
                                                          ),
                                                        ],
                                                      ),
                                                      child: Row(
                                                        mainAxisAlignment:
                                                            MainAxisAlignment
                                                                .center,
                                                        children: [
                                                          Icon(
                                                            Icons.warning,
                                                            color: Colors.white,
                                                            size: 20 *
                                                                controlScale,
                                                          ),
                                                          SizedBox(
                                                            width: 10 *
                                                                controlScale,
                                                          ),
                                                          Expanded(
                                                            child: FittedBox(
                                                              fit: BoxFit
                                                                  .scaleDown,
                                                              child: Text(
                                                                'DANGER: ENEMY NEARBY!',
                                                                style:
                                                                    TextStyle(
                                                                  color: Colors
                                                                      .white,
                                                                  fontSize: 14 *
                                                                      controlScale,
                                                                  fontWeight:
                                                                      FontWeight
                                                                          .bold,
                                                                ),
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          );
                                        },
                                      ),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                  ],
                ),
              ),
              Positioned(
                top: topSafeInset,
                left: 0,
                right: 0,
                height: adHeight,
                child: Stack(
                  key: const ValueKey('game-ad-banner-slot'),
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: ColoredBox(color: _getBackgroundColor()),
                    ),
                    Positioned.fill(
                      child: AdService.instance.buildBannerAd(context),
                    ),
                  ],
                ),
              ),
              Positioned(
                bottom: (boardWidth > boardHeight ? 10.0 : 24.0) + bottomSafeInset,
                left: boardWidth > boardHeight ? 14.0 : 20.0,
                child: _joystickPad(
                  boardWidth > boardHeight
                      ? (boardHeight / 190).clamp(0.58, 0.78).toDouble()
                      : 1.0,
                  turbo: true,
                ),
              ),
              Positioned(
                bottom: (boardWidth > boardHeight ? 10.0 : 24.0) + bottomSafeInset,
                right: (boardWidth > boardHeight ? 14.0 : 20.0) + rightSafeInset,
                child: _joystickPad(
                  boardWidth > boardHeight
                      ? (boardHeight / 190).clamp(0.58, 0.78).toDouble()
                      : 1.0,
                  turbo: false,
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  ignoring: _gameInitialized,
                  child: AnimatedOpacity(
                    opacity: _gameInitialized ? 0 : 1,
                    duration: const Duration(milliseconds: 200),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Colors.green.shade900, Colors.teal.shade900],
                        ),
                      ),
                      child: const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            CircularProgressIndicator(color: Colors.white),
                            SizedBox(height: 20),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                'Initializing Game...',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _joystickPad(double scale, {required bool turbo}) {
    const padSize = 120.0;
    const knobSize = 52.0;
    final size = padSize * scale;
    final knobDiameter = knobSize * scale;
    final travel = (size - knobDiameter) / 2;
    final offset = turbo ? _turboJoystickOffset : _movementJoystickOffset;

    void updateJoystick(Offset localPosition) {
      final center = Offset(size / 2, size / 2);
      final displacement = localPosition - center;
      final distance = displacement.distance;
      final normalizedOffset = distance > travel && distance > 0
          ? displacement / distance
          : displacement / travel;

      setState(() {
        if (turbo) {
          _turboJoystickOffset = normalizedOffset;
          isTurbo = true;
        } else {
          _movementJoystickOffset = normalizedOffset;
        }
      });

      if (distance > travel * 0.05) {
        _setDirection(math.atan2(displacement.dy, displacement.dx));
      }
    }

    void resetJoystick() {
      setState(() {
        if (turbo) {
          _turboJoystickOffset = Offset.zero;
          isTurbo = false;
        } else {
          _movementJoystickOffset = Offset.zero;
        }
      });
    }

    return Semantics(
      key: ValueKey(turbo ? 'turbo-joystick' : 'movement-joystick'),
      label: turbo ? 'Movement and turbo joystick' : 'Movement joystick',
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (event) => updateJoystick(event.localPosition),
        onPointerMove: (event) => updateJoystick(event.localPosition),
        onPointerUp: (_) => resetJoystick(),
        onPointerCancel: (_) => resetJoystick(),
        child: SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.black.withValues(alpha: 0.38),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.48),
                    width: 1.5 * scale,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.35),
                      blurRadius: 8 * scale,
                    ),
                  ],
                ),
                child: SizedBox(width: size, height: size),
              ),
              Transform.translate(
                offset: Offset(offset.dx * travel, offset.dy * travel),
                child: Container(
                  width: knobDiameter,
                  height: knobDiameter,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: const RadialGradient(
                      colors: [
                        Color(0xFFF4FAFF),
                        Color(0xFFB7CFDC),
                        Color(0xFF8197A4),
                      ],
                      stops: [0, 0.72, 1],
                    ),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.85),
                      width: 1.2 * scale,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.35),
                        blurRadius: 5 * scale,
                      ),
                    ],
                  ),
                  child: turbo
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.flash_on,
                              size: 16 * scale,
                              color: Colors.deepOrange,
                            ),
                            Text(
                              'TURBO',
                              style: TextStyle(
                                color: Colors.black87,
                                fontSize: 6 * scale,
                                height: 1,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        )
                      : null,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  double _wrapCoordinate(double coordinate, double extent) =>
      (coordinate % extent + extent) % extent;

  Color _getBackgroundColor() => _bannerBackgroundColor(
    _activeStageNumber == null ? GameSettings.currentBackground : StageCampaign.backgroundId(_activeStageNumber!));
}

class GamePainter extends CustomPainter {
  final List<SnakeEntity> snakes;
  final List<FoodItem> foods;
  final Size worldSize;
  final double worldCellSize;
  final ui.Image? backgroundImage;
  final Color backgroundColor;
  final List<Offset> stageObstacles;
  final int stageBiome;
  final int stageMapStyle;
  final ui.Image? headImage;
  final ui.Image? body1Image;
  final ui.Image? body2Image;
  final ui.Image? tailImage;
  final double shakeOffset;

  GamePainter(
    this.snakes,
    this.foods, {
    required this.worldSize,
    required this.worldCellSize,
    required this.backgroundImage,
    required this.backgroundColor,
    this.stageObstacles = const <Offset>[],
    this.stageBiome = -1,
    this.stageMapStyle = -1,
    this.headImage,
    this.body1Image,
    this.body2Image,
    this.tailImage,
    required this.shakeOffset,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final double cameraZoom = size.shortestSide / 400;
    final double cellSize = worldCellSize * cameraZoom;
    final playableRect = Offset.zero & size;
    final viewportCenter = Offset(size.width / 2, size.height / 2);
    final playerSnake = snakes.firstWhere((snake) => snake.isPlayer);
    final playerHead = _renderedHeadPosition(playerSnake);

    Offset toCanvas(Offset worldPosition) => Offset(
          viewportCenter.dx +
              _wrappedDelta(worldPosition.dx - playerHead.dx, worldSize.width) *
                  cameraZoom +
              shakeOffset,
          viewportCenter.dy +
              _wrappedDelta(
                      worldPosition.dy - playerHead.dy, worldSize.height) *
                  cameraZoom +
              shakeOffset,
        );

    canvas.save();
    canvas.clipRect(playableRect);
    canvas.drawRect(playableRect, Paint()..color = backgroundColor);

    final image = backgroundImage;
    if (image != null) {
      final imageSize = Size(image.width.toDouble(), image.height.toDouble());
      final worldPixelSize = Size(worldSize.width, worldSize.height);
      // Keep the entire selected artwork visible without cropping or
      // stretching it. Any unused tile area shows the selected background color.
      final fittedSizes = applyBoxFit(BoxFit.contain, imageSize, worldPixelSize);
      final sourceRect = Offset.zero & imageSize;
      final worldOrigin = Offset(
        viewportCenter.dx +
            _wrappedDelta(-playerHead.dx, worldSize.width) * cameraZoom +
            shakeOffset,
        viewportCenter.dy +
            _wrappedDelta(-playerHead.dy, worldSize.height) * cameraZoom +
            shakeOffset,
      );
      final tileSize = Size(
        worldSize.width * cameraZoom,
        worldSize.height * cameraZoom,
      );
      final destinationSize = fittedSizes.destination * cameraZoom;
      final inset = Offset(
        (tileSize.width - destinationSize.width) / 2,
        (tileSize.height - destinationSize.height) / 2,
      );
      for (var tileX = -1; tileX <= 1; tileX++) {
        for (var tileY = -1; tileY <= 1; tileY++) {
          final tileOrigin = Offset(
            worldOrigin.dx + tileX * tileSize.width,
            worldOrigin.dy + tileY * tileSize.height,
          );
          final destination = Rect.fromLTWH(
            tileOrigin.dx + inset.dx,
            tileOrigin.dy + inset.dy,
            destinationSize.width,
            destinationSize.height,
          );
          canvas.drawImageRect(
            image,
            sourceRect,
            destination,
            Paint()..filterQuality = FilterQuality.high,
          );
        }
      }
    }
    if (stageBiome >= 0) {
      final biomeColors = <Color>[const Color(0xFF315B38), const Color(0xFFB8793C), const Color(0xFF53616E), const Color(0xFF26354D), const Color(0xFF3B315D), const Color(0xFF176A78)];
      final terrainPaint = Paint()..color = biomeColors[stageBiome % biomeColors.length].withValues(alpha: 0.16)
        ..style = PaintingStyle.stroke..strokeWidth = (stageMapStyle % 3 + 1) * cameraZoom;
      for (var ring = 1; ring <= 7; ring++) {
        canvas.drawCircle(viewportCenter, (180.0 + ring * 150.0) * cameraZoom, terrainPaint);
      }
      for (var index = 0; index < stageObstacles.length; index++) {
        final pos = toCanvas(stageObstacles[index]);
        final radius = (24.0 + (index % 4) * 7.0) * cameraZoom;
        final rockColor = biomeColors[(stageBiome + index) % biomeColors.length];
        if (stageMapStyle == 1 || stageMapStyle == 4 || stageMapStyle == 5) {
          final horizontal = stageMapStyle == 4;
          final rect = Rect.fromCenter(center: pos,
            width: (horizontal ? 78.0 : 46.0) * cameraZoom,
            height: (horizontal ? 46.0 : 78.0) * cameraZoom);
          canvas.drawRRect(RRect.fromRectAndRadius(rect.shift(Offset(0, 3 * cameraZoom)), Radius.circular(7 * cameraZoom)), Paint()..color = Colors.black.withValues(alpha: 0.4));
          canvas.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(7 * cameraZoom)), Paint()..color = rockColor);
          canvas.drawLine(Offset(rect.left + 5 * cameraZoom, rect.center.dy), Offset(rect.right - 5 * cameraZoom, rect.center.dy), Paint()..color = Colors.white.withValues(alpha: 0.5)..strokeWidth = 2 * cameraZoom);
        } else {
          final rect = Rect.fromCenter(center: pos, width: radius * 2, height: radius * 1.55);
          canvas.drawOval(rect.shift(Offset(0, 3 * cameraZoom)), Paint()..color = Colors.black.withValues(alpha: 0.35));
          canvas.drawOval(rect, Paint()..color = rockColor.withValues(alpha: 0.95));
          canvas.drawOval(rect.deflate(radius * 0.22), Paint()..color = Colors.white.withValues(alpha: 0.16)..style = PaintingStyle.stroke..strokeWidth = 2 * cameraZoom);
        }
      }
    }
    for (final food in foods) {
      final pos = toCanvas(food.pos);
      final glowPaint = Paint()
        ..color = food.color.withAlpha(40)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 12 * cameraZoom);
      canvas.drawCircle(pos, 22 * cameraZoom, glowPaint);
      canvas.drawCircle(pos, 10 * cameraZoom, Paint()..color = food.color);
      canvas.drawCircle(
        pos + Offset(-3, -3) * cameraZoom,
        2.5 * cameraZoom,
        Paint()..color = Colors.white.withAlpha(150),
      );
      canvas.drawLine(
        pos + Offset(0, -8) * cameraZoom,
        pos + Offset(2, -13) * cameraZoom,
        Paint()
          ..color = Colors.brown
          ..strokeWidth = 2 * cameraZoom
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: pos + Offset(5, -11) * cameraZoom,
          width: 7 * cameraZoom,
          height: 4 * cameraZoom,
        ),
        Paint()..color = Colors.lightGreenAccent,
      );
    }

    final renderOrder = <SnakeEntity>[
      ...snakes.where((snake) => !snake.isPlayer),
      ...snakes.where((snake) => snake.isPlayer),
    ];
    final spritePaint = Paint()
      ..isAntiAlias = true
      ..filterQuality = FilterQuality.high;
    for (final snake in renderOrder) {
      if (!snake.alive) continue;

      canvas.save();
      if (snake.body.length > 1) {
        // Fill the body with a smooth, continuous tapered ribbon sampled along its path.
        // Keep the main body broad; taper only the tail and neck.
        final bodyPaint = Paint()
          ..isAntiAlias = true
          ..style = PaintingStyle.fill;
        final shadowPaint = Paint()
          ..isAntiAlias = true
          ..color = Colors.black.withValues(alpha: 0.24)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, cellSize * 0.07)
          ..style = PaintingStyle.fill;

        final points = <Offset>[];
        var isFirstChunk = true;
        void drawSmoothChunk({
          bool taperTail = false,
          bool taperNeck = false,
        }) {
          if (points.length < 2) {
            points.clear();
            return;
          }
          final bodyPath = Path()..moveTo(points.first.dx, points.first.dy);
          for (var i = 1; i < points.length - 1; i++) {
            final current = points[i];
            final next = points[i + 1];
            final midpoint = Offset(
              (current.dx + next.dx) * 0.5,
              (current.dy + next.dy) * 0.5,
            );
            bodyPath.quadraticBezierTo(
              current.dx,
              current.dy,
              midpoint.dx,
              midpoint.dy,
            );
          }
          bodyPath.lineTo(points.last.dx, points.last.dy);

          final bodyBounds = bodyPath.getBounds();
          final baseColor = snake.color;
          final bodyGradient = ui.Gradient.linear(
            bodyBounds.topLeft,
            bodyBounds.bottomRight,
            [
              Color.lerp(baseColor, Colors.black, 0.24)!,
              Color.lerp(baseColor, Colors.white, 0.22)!,
              baseColor,
              Color.lerp(baseColor, Colors.black, 0.16)!,
            ],
            const [0.0, 0.32, 0.62, 1.0],
          );
          bodyPaint
            ..shader = bodyGradient
            ..color = Colors.white;

          // Build a continuous mask from the full-width body cross-section.
          // The selected skin color is painted only inside this silhouette,
          // while the transparent sprite edges and alpha remain untouched.
          final bodyMask = Path();
          for (final metric in bodyPath.computeMetrics()) {
            if (metric.length <= 0) continue;
            final sampleSpacing = math.max(1.0, cellSize * 0.10);
            final steps = math.max(2, (metric.length / sampleSpacing).ceil()).toInt();
            for (var step = 0; step <= steps; step++) {
              final progress = step / steps;
              final distance = metric.length * progress;
              final tangent = metric.getTangentForOffset(distance);
              if (tangent == null) continue;

              final tailScale =
                  taperTail ? SnakeBodyGeometry.tailTaper(progress) : 1.0;
              final neckScale =
                  taperNeck ? SnakeBodyGeometry.neckTaper(progress) : 1.0;
              final taper = math.min(tailScale, neckScale).toDouble();
              final radius =
                  SnakeBodyGeometry.spriteCrossSection(cellSize, taper) * 0.5;
              final position = tangent.position;

              bodyMask.addOval(Rect.fromCircle(center: position, radius: radius));
              canvas.drawCircle(
                position + Offset(0, cellSize * 0.07),
                radius * 1.08,
                shadowPaint,
              );
            }
          }

          // Clip the gradient to the union of the original-width body samples.
          // This changes only the color boundary; no body dimensions are scaled.
          canvas.save();
          canvas.clipPath(bodyMask);
          canvas.drawRect(bodyBounds.inflate(cellSize), bodyPaint);
          canvas.restore();
          points.clear();
        }

        var previous = toCanvas(_renderedSegmentPosition(snake, 0));
        points.add(previous);
        for (var i = 1; i < snake.body.length; i++) {
          final center = toCanvas(_renderedSegmentPosition(snake, i));
          if ((center - previous).distance > cellSize * 1.5) {
            drawSmoothChunk(taperTail: isFirstChunk);
            isFirstChunk = false;
          }
          points.add(center);
          previous = center;
        }
        drawSmoothChunk(taperTail: isFirstChunk, taperNeck: true);
      }

      for (int i = 0; i < snake.body.length - 1; i++) {
        _drawSegment(canvas, snake, i, false, cellSize, toCanvas, spritePaint);
      }
      if (snake.body.isNotEmpty) {
        _drawSegment(
          canvas,
          snake,
          snake.body.length - 1,
          true,
          cellSize,
          toCanvas,
          spritePaint,
        );
      }
      canvas.restore();
    }
    canvas.restore();
  }

  double _wrappedDelta(double delta, double extent) =>
      ((delta + extent / 2) % extent + extent) % extent - extent / 2;



  Offset _wrapPosition(Offset position) => Offset(
        (position.dx % worldSize.width + worldSize.width) % worldSize.width,
        (position.dy % worldSize.height + worldSize.height) % worldSize.height,
      );

  Offset _wrappedPathDelta(Offset from, Offset to) => Offset(
        _wrappedDelta(to.dx - from.dx, worldSize.width),
        _wrappedDelta(to.dy - from.dy, worldSize.height),
      );

  Offset _renderedHeadPosition(SnakeEntity snake) => _wrapPosition(
        snake.head +
            Offset(
              math.cos(snake.angle) * snake.movementProgress,
              math.sin(snake.angle) * snake.movementProgress,
            ),
      );

  Offset _renderedSegmentPosition(SnakeEntity snake, int index) {
    final current = snake.body[index];
    if (index >= snake.body.length - 1) return _renderedHeadPosition(snake);

    final movementFraction =
        (snake.movementProgress / worldCellSize).clamp(0.0, 1.0).toDouble();
    return _wrapPosition(
      current +
          _wrappedPathDelta(current, snake.body[index + 1]) * movementFraction,
    );
  }

  static final Map<int, ColorFilter> _skinColorFilters = {};

  // Apply the selected hue without erasing the sprite's original shading,
  // markings and highlights. This is shared by every snake in every mode.
  ColorFilter _skinColorFilter(Color color) {
    return _skinColorFilters.putIfAbsent(color.toARGB32(), () {
      // Preserve subtle texture shading while making the selected skin hue
      // clearly dominant; the sprite alpha and silhouette remain unchanged.
      const sourceDetail = 0.10;
      const tintStrength = 1.0 - sourceDetail;
      final red = color.r;
      final green = color.g;
      final blue = color.b;

      return ColorFilter.matrix([
        sourceDetail + 0.2126 * red * tintStrength,
        0.7152 * red * tintStrength,
        0.0722 * red * tintStrength,
        0,
        0,
        0.2126 * green * tintStrength,
        sourceDetail + 0.7152 * green * tintStrength,
        0.0722 * green * tintStrength,
        0,
        0,
        0.2126 * blue * tintStrength,
        0.7152 * blue * tintStrength,
        sourceDetail + 0.0722 * blue * tintStrength,
        0,
        0,
        0,
        0,
        0,
        1,
        0,
      ]);
    });
  }

  void _drawSegment(
    Canvas canvas,
    SnakeEntity snake,
    int index,
    bool isHead,
    double cellSize,
    Offset Function(Offset) toCanvas,
    Paint spritePaint,
  ) {
    final isTail = !isHead && index == 0;
    final worldPos = isHead
        ? _renderedHeadPosition(snake)
        : _renderedSegmentPosition(snake, index);
    final pos = toCanvas(worldPos);

    final angle = _segmentAngle(snake, index);

    final ui.Image? image = isHead
        ? headImage
        : isTail
            ? tailImage
            : snake.bodyStyle == 2
                ? (body2Image ?? body1Image)
                : (body1Image ?? body2Image);
    if (image != null) {
      final spriteSize = cellSize * 1.20;
      final sourceSize = math.min(image.width, image.height).toDouble();
      final sourceRect = isHead || isTail
          ? Rect.fromLTWH(
              0,
              0,
              image.width.toDouble(),
              image.height.toDouble(),
            )
          : Rect.fromLTWH(
              (image.width - sourceSize) / 2,
              (image.height - sourceSize) / 2,
              sourceSize,
              sourceSize,
            );
      final spriteWidth = isHead
          ? spriteSize * image.width / image.height
          : isTail
              ? spriteSize * 1.7
              : spriteSize;
      final spriteHeight = isHead
          ? spriteSize
          : isTail
              ? spriteWidth * image.height / image.width
              : spriteSize;
      final destinationRect = Rect.fromCenter(
        center: pos,
        width: spriteWidth,
        height: spriteHeight,
      );
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      final spriteAngle = isHead
          ? angle + math.pi
          : isTail
              ? angle + math.pi
              : angle;
      canvas.rotate(spriteAngle);
      if (!isHead && !isTail) {
        canvas.clipRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: spriteSize,
              height: spriteSize,
            ),
            Radius.circular(spriteSize / 2),
          ),
        );
      }
      canvas.translate(-pos.dx, -pos.dy);
      canvas.drawImageRect(
        image,
        sourceRect,
        destinationRect,
        spritePaint..colorFilter = _skinColorFilter(snake.color),
      );
      canvas.restore();
      return;
    }

    canvas.save();
    canvas.translate(pos.dx, pos.dy);
    if (isHead) canvas.rotate(angle - math.pi / 2);

    final baseSize = isHead ? 28.0 : 22.0;
    canvas.scale(cellSize / baseSize);
    final shadowPaint = Paint()
      ..color = Colors.black38
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: const Offset(2, 2),
          width: baseSize,
          height: baseSize,
        ),
        Radius.circular(isHead ? 14 : 11),
      ),
      shadowPaint,
    );

    final paint = Paint()..color = snake.color;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset.zero, width: baseSize, height: baseSize),
        Radius.circular(isHead ? 14 : 11),
      ),
      paint,
    );

    if (!isHead) {
      final highlightPaint = Paint()
        ..color = Colors.white.withAlpha(40)
        ..style = PaintingStyle.fill;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: const Offset(-3, -3),
            width: baseSize - 6,
            height: baseSize - 6,
          ),
          Radius.circular((baseSize - 6) / 2),
        ),
        highlightPaint,
      );
    }

    if (isHead) {
      final eyePaint = Paint()..color = Colors.white;
      canvas.drawCircle(const Offset(-9, -8), 5, eyePaint);
      canvas.drawCircle(const Offset(9, -8), 5, eyePaint);

      final pupilPaint = Paint()..color = Colors.black;
      canvas.drawCircle(const Offset(-8, -8), 3, pupilPaint);
      canvas.drawCircle(const Offset(10, -8), 3, pupilPaint);

      final tonguePaint = Paint()..color = Colors.red;
      canvas.drawLine(
        const Offset(0, 12),
        const Offset(0, 20),
        tonguePaint..strokeWidth = 3,
      );
    }

    canvas.restore();
  }

  double _segmentAngle(SnakeEntity snake, int index) {
    if (index >= snake.body.length - 1) return snake.angle;
    if (index == 0) {
      return _wrappedPathDelta(snake.body[0], snake.body[1]).direction;
    }

    final incoming = _wrappedPathDelta(
      snake.body[index - 1],
      snake.body[index],
    );
    final outgoing = _wrappedPathDelta(
      snake.body[index],
      snake.body[index + 1],
    );
    final directionX =
        math.cos(incoming.direction) + math.cos(outgoing.direction);
    final directionY =
        math.sin(incoming.direction) + math.sin(outgoing.direction);
    if (directionX.abs() + directionY.abs() < 1e-8) {
      return outgoing.direction;
    }
    return math.atan2(directionY, directionX);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}

class MinimapPainter extends CustomPainter {
  final List<SnakeEntity> snakes;
  final List<FoodItem> foods;
  final Size worldSize;

  const MinimapPainter({
    required this.snakes,
    required this.foods,
    required this.worldSize,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    canvas.save();
    canvas.clipRect(bounds);
    canvas.drawColor(
      Colors.black.withValues(alpha: 0.4),
      BlendMode.src,
    );

    Offset toMinimap(Offset worldPosition) => Offset(
          worldPosition.dx / worldSize.width * size.width,
          worldPosition.dy / worldSize.height * size.height,
        );

    final foodPaint = Paint()..color = const Color(0xFFFFE335);
    for (final food in foods) {
      canvas.drawCircle(
          toMinimap(food.pos), size.shortestSide * 0.025, foodPaint);
    }

    final minimapScaleX = size.width / worldSize.width;
    final minimapScaleY = size.height / worldSize.height;
    Offset wrappedMinimapDelta(Offset from, Offset to) => Offset(
          (((to.dx - from.dx + worldSize.width / 2) % worldSize.width +
                          worldSize.width) %
                      worldSize.width -
                  worldSize.width / 2) *
              minimapScaleX,
          (((to.dy - from.dy + worldSize.height / 2) % worldSize.height +
                          worldSize.height) %
                      worldSize.height -
                  worldSize.height / 2) *
              minimapScaleY,
        );

    final dotRadius = size.shortestSide * 0.018;
    final lineWidth = size.shortestSide * 0.026;
    final dotPaint = Paint();
    for (final snake in snakes) {
      if (!snake.alive) continue;
      final snakeColor = snake.isPlayer ? Colors.green : Colors.red;
      dotPaint.color = snakeColor;
      final snakePaint = Paint()
        ..color = snakeColor
        ..strokeWidth = lineWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      for (var index = 0; index + 1 < snake.body.length; index++) {
        final start = toMinimap(snake.body[index]);
        final end = start +
            wrappedMinimapDelta(
              snake.body[index],
              snake.body[index + 1],
            );
        for (var tileX = -1; tileX <= 1; tileX++) {
          for (var tileY = -1; tileY <= 1; tileY++) {
            final offset = Offset(
              tileX * size.width,
              tileY * size.height,
            );
            canvas.drawLine(start + offset, end + offset, snakePaint);
          }
        }
      }
      for (final segment in snake.body) {
        canvas.drawCircle(
          toMinimap(segment),
          dotRadius,
          dotPaint,
        );
      }
    }

    canvas.restore();
    canvas.drawRect(
      bounds,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant MinimapPainter oldDelegate) => true;
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _privacyOptionsRequired = false;

  @override
  void initState() {
    super.initState();
    _refreshPrivacyOptionsRequirement();
  }

  Future<void> _refreshPrivacyOptionsRequirement() async {
    await AdConsentManager.requestConsent();
    final required =
        await AdConsentManager.refreshPrivacyOptionsRequirement();
    if (mounted) setState(() => _privacyOptionsRequired = required);
  }

  Future<void> _openPrivacyOptions() async {
    final canRequestAds = await AdConsentManager.showPrivacyOptionsForm();
    if (!mounted) return;
    if (canRequestAds) {
      await AdService.instance.initialize();
    } else {
      AdService.instance.disableAds();
    }
    await _refreshPrivacyOptionsRequirement();
  }

  void _resetProgress() {
    setState(() {
      GameSettings.highScore = 0;
      GameSettings.coins = 0;
      GameSettings.totalPoints = 0;
      GameSettings.level = 1;
      GameSettings.maxUnlockedStage = 1;
      GameSettings.currentSkinId = 'default';
      GameSettings.currentBackground = 'forest';
      GameSettings.unlockedSkins
        ..clear()
        ..addAll({'default': true});
      GameSettings.unlockedBackgrounds
        ..clear()
        ..addAll({'forest': true});
      GameSettings.selectedBattleDragonId = 'wyvern';
      GameSettings.selectedBattleMusicId = 'dragon_dance';
      GameSettings.selectedBattleWorldId = 'tropical_forest';
      GameSettings.unlockedBattleDragons..clear()..addAll({'wyvern': true});
      GameSettings.unlockedBattleMusic..clear()..addAll({'dragon_dance': true});
      GameSettings.unlockedBattleWorlds..clear()..addAll({'tropical_forest': true});
    });
    unawaited(GameSettings.save());
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text('Progress reset successfully.'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const FittedBox(fit: BoxFit.scaleDown, child: Text('Settings')),
        backgroundColor: Colors.transparent,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.green.shade900, Colors.teal.shade900],
          ),
        ),
        child: ListView(
          children: [
            ListTile(
              leading: const Icon(Icons.palette, color: Colors.white),
              title: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Selected Skin',
                  style: TextStyle(color: Colors.white),
                ),
              ),
              subtitle: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  GameSettings.currentSkin.name,
                  style: const TextStyle(color: Colors.white70),
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.landscape, color: Colors.white),
              title: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Selected Background',
                  style: TextStyle(color: Colors.white),
                ),
              ),
              subtitle: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  GameSettings.backgrounds
                      .firstWhere(
                        (bg) => bg.id == GameSettings.currentBackground,
                      )
                      .name,
                  style: const TextStyle(color: Colors.white70),
                ),
              ),
            ),
            const Divider(color: Colors.white24),
            SwitchListTile(
              secondary: const Icon(Icons.volume_up),
              title: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Sound'),
              ),
              value: GameSettings.soundEnabled,
              onChanged: (v) { setState(() => GameSettings.soundEnabled = v); unawaited(GameSettings.save()); },
            ),
            SwitchListTile(
              secondary: const Icon(Icons.vibration),
              title: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Vibration'),
              ),
              value: GameSettings.vibrationEnabled,
              onChanged: (v) { setState(() => GameSettings.vibrationEnabled = v); unawaited(GameSettings.save()); },
            ),
            if (_privacyOptionsRequired)
              ListTile(
                leading: const Icon(Icons.privacy_tip, color: Colors.white),
                title: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Privacy options',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
                onTap: _openPrivacyOptions,
              ),
            const Divider(color: Colors.white24),
            ListTile(
              leading: const Icon(Icons.monetization_on, color: Colors.white),
              title: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Coins', style: TextStyle(color: Colors.white)),
              ),
              trailing: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${GameSettings.coins}',
                  style: const TextStyle(
                    color: Colors.lightGreenAccent,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                ),
                icon: const Icon(Icons.restore, color: Colors.white),
                label: const FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Reset Progress',
                    style: TextStyle(color: Colors.white),
                  ),
                ),
                onPressed: _resetProgress,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class StoreScreen extends StatefulWidget {
  final bool battleOnly;
  const StoreScreen({super.key, this.battleOnly = false});

  @override
  State<StoreScreen> createState() => _StoreScreenState();
}

class _StoreScreenState extends State<StoreScreen> {
  int _storeTab = 0;

  void _buySkin(SnakeSkin skin) {
    final unlocked = GameSettings.unlockedSkins[skin.id] ?? false;
    if (unlocked) {
      setState(() => GameSettings.currentSkinId = skin.id);
      unawaited(GameSettings.save());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('Selected skin: ${skin.name}'),
          ),
        ),
      );
      return;
    }

    if (GameSettings.coins >= skin.price) {
      setState(() {
        GameSettings.spendCoins(skin.price);
        GameSettings.unlockedSkins[skin.id] = true;
        GameSettings.currentSkinId = skin.id;
      });
      unawaited(GameSettings.save());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('Purchased skin: ${skin.name}'),
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('Not enough coins to purchase this skin.'),
          ),
        ),
      );
    }
  }

  void _buyBackground(BackgroundPack pack) {
    final unlocked = GameSettings.unlockedBackgrounds[pack.id] ?? false;
    if (unlocked) {
      setState(() => GameSettings.currentBackground = pack.id);
      unawaited(GameSettings.save());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('Selected background: ${pack.name}'),
          ),
        ),
      );
      return;
    }

    if (GameSettings.coins >= pack.price) {
      setState(() {
        GameSettings.spendCoins(pack.price);
        GameSettings.unlockedBackgrounds[pack.id] = true;
        GameSettings.currentBackground = pack.id;
      });
      unawaited(GameSettings.save());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('Purchased background: ${pack.name}'),
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text('Not enough coins to purchase this background.'),
          ),
        ),
      );
    }
  }

  Widget _buildSkinCard(SnakeSkin skin) {
    final unlocked = GameSettings.unlockedSkins[skin.id] ?? false;
    final selected = GameSettings.currentSkinId == skin.id;
    final canBuy = GameSettings.coins >= skin.price;
    final buttonLabel =
        unlocked ? (selected ? 'SELECTED' : 'SELECT') : 'BUY ${skin.price}';

    return Card(
      color: Colors.black54,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 90,
              width: double.infinity,
              decoration: BoxDecoration(
                color: skin.color.withAlpha(180),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    skin.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'Price: ${skin.price} coins',
                style: const TextStyle(color: Colors.white70),
              ),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: selected ? Colors.green : Colors.blue,
                minimumSize: const Size.fromHeight(42),
              ),
              onPressed: unlocked || canBuy ? () => _buySkin(skin) : null,
              child: FittedBox(fit: BoxFit.scaleDown, child: Text(buttonLabel)),
            ),
          ],
        ),
      ),
    );
  }

  void _buyBattleDragon(BattleDragonPack pack) {
    final unlocked = GameSettings.unlockedBattleDragons[pack.id] ?? false;
    if (!unlocked && GameSettings.coins < pack.price) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Not enough coins.'))); return; }
    setState(() { if (!unlocked) { GameSettings.spendCoins(pack.price); GameSettings.unlockedBattleDragons[pack.id] = true; } GameSettings.selectedBattleDragonId = pack.id; });
    unawaited(GameSettings.save());
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text((unlocked ? 'Selected ' : 'Purchased ') + pack.name)));
  }
  void _buyBattleMusic(BattleMusicPack pack) {
    final unlocked = GameSettings.unlockedBattleMusic[pack.id] ?? false;
    if (!unlocked && GameSettings.coins < pack.price) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Not enough coins.'))); return; }
    setState(() { if (!unlocked) { GameSettings.spendCoins(pack.price); GameSettings.unlockedBattleMusic[pack.id] = true; } GameSettings.selectedBattleMusicId = pack.id; });
    unawaited(GameSettings.save());
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text((unlocked ? 'Selected ' : 'Purchased ') + pack.name)));
  }
  void _buyBattleWorld(BattleWorldPack world) {
    final unlocked = GameSettings.unlockedBattleWorlds[world.id] ?? false;
    if (!unlocked && GameSettings.coins < world.price) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Not enough coins.'))); return; }
    setState(() {
      if (!unlocked) { GameSettings.spendCoins(world.price); GameSettings.unlockedBattleWorlds[world.id] = true; }
      GameSettings.selectedBattleWorldId = world.id;
    });
    unawaited(GameSettings.save());
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text((unlocked ? 'Selected ' : 'Unlocked ') + world.name)));
  }
  Widget _buildBattleWorldCard(BattleWorldPack world) {
    final unlocked = GameSettings.unlockedBattleWorlds[world.id] ?? false;
    final selected = GameSettings.selectedBattleWorldId == world.id;
    return Card(color: Colors.black54, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(14), child: Stack(fit: StackFit.expand, children: [
        ColoredBox(color: world.color),
        Image.asset(world.preview, fit: BoxFit.contain, errorBuilder: (_, __, ___) => ColoredBox(color: world.color)),
        // Keep the arena artwork unobscured; the label and selection state
        // below the image already identify the world.
        const SizedBox.shrink(),
      ]))),
      const SizedBox(height: 9),
      Text(world.name, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
      Text(world.description, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 12)),
      const SizedBox(height: 7),
      SizedBox(width: double.infinity, child: ElevatedButton(onPressed: unlocked || GameSettings.coins >= world.price ? () => _buyBattleWorld(world) : null, style: ElevatedButton.styleFrom(backgroundColor: selected ? Colors.green : Colors.blue), child: Text(selected ? 'SELECTED FOR BATTLE' : unlocked ? 'SELECT' : 'UNLOCK ${world.price} COINS'))),
    ])));
  }
  Widget _buildDragonCard(BattleDragonPack pack) {
    final unlocked = GameSettings.unlockedBattleDragons[pack.id] ?? false;
    final selected = GameSettings.selectedBattleDragonId == pack.id;
    return Card(color: Colors.black54, child: Padding(padding: const EdgeInsets.all(10), child: Column(children: [
      Expanded(child: Image.asset(pack.preview, fit: BoxFit.contain, errorBuilder: (_, error, __) => const Icon(Icons.pets, size: 48))),
      Text(pack.name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      SizedBox(width: double.infinity, child: ElevatedButton(onPressed: unlocked || GameSettings.coins >= pack.price ? () => _buyBattleDragon(pack) : null, child: Text(selected ? 'EQUIPPED' : unlocked ? 'EQUIP' : 'BUY ' + pack.price.toString()))),
    ])));
  }
  Widget _buildMusicCard(BattleMusicPack pack) {
    final unlocked = GameSettings.unlockedBattleMusic[pack.id] ?? false;
    final selected = GameSettings.selectedBattleMusicId == pack.id;
    return Card(color: Colors.black54, child: Padding(padding: const EdgeInsets.all(16), child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      Icon(Icons.music_note, size: 54, color: selected ? Colors.amber : Colors.white70),
      Text(pack.name, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
      const Text('Battle soundtrack', style: TextStyle(color: Colors.white70)),
      SizedBox(width: double.infinity, child: ElevatedButton(onPressed: unlocked || GameSettings.coins >= pack.price ? () => _buyBattleMusic(pack) : null, child: Text(selected ? 'PLAYING' : unlocked ? 'SELECT' : 'BUY ' + pack.price.toString()))),
    ])));
  }
  Widget _buildBackgroundCard(BackgroundPack pack) {
    final unlocked = GameSettings.unlockedBackgrounds[pack.id] ?? false;
    final selected = GameSettings.currentBackground == pack.id;
    final canBuy = GameSettings.coins >= pack.price;
    final buttonLabel =
        unlocked ? (selected ? 'SELECTED' : 'SELECT') : 'BUY ${pack.price}';

    return Card(
      color: Colors.black54,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 90,
              width: double.infinity,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    const ColoredBox(color: Colors.blueGrey),
                    Image.asset(
                      pack.asset,
                      fit: BoxFit.contain,
                      // Show the complete background artwork without cropping.
                      // backgrounds at their original resolution.
                      cacheWidth: 512,
                      cacheHeight: 256,
                      errorBuilder: (context, error, stackTrace) {
                        debugPrint('Store background image failed: $error');
                        return const ColoredBox(color: Colors.blueGrey);
                      },
                    ),
                    Align(
                      alignment: Alignment.bottomCenter,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: const Color(0x55000000),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          child: Text(
                            pack.name,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              shadows: [
                                Shadow(color: Colors.black87, blurRadius: 3),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Snake gameplay background',
              style: TextStyle(color: Colors.white70, fontSize: 12),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                'Price: ${pack.price} coins',
                style: const TextStyle(color: Colors.white70),
              ),
            ),
            const SizedBox(height: 8),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: selected ? Colors.green : Colors.blue,
                minimumSize: const Size.fromHeight(42),
              ),
              onPressed: unlocked || canBuy ? () => _buyBackground(pack) : null,
              child: FittedBox(fit: BoxFit.scaleDown, child: Text(buttonLabel)),
            ),
          ],
        ),
      ),
    );
  }

  bool _storeRewardInProgress = false;

  Future<void> _watchStoreReward() async {
    if (_storeRewardInProgress) return;
    setState(() => _storeRewardInProgress = true);
    var rewarded = false;
    try {
      rewarded = await AdService.instance.showRewardedAd();
    } catch (error, stackTrace) {
      debugPrint('Store rewarded flow failed: $error\\n$stackTrace');
    }
    if (!mounted) return;
    setState(() {
      _storeRewardInProgress = false;
      if (rewarded) GameSettings.addCoins(100);
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          rewarded
              ? '+100 store coins added!'
              : 'Reward unavailable. You can try again later.',
        ),
        backgroundColor: rewarded ? Colors.green : Colors.blueGrey,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tabs = widget.battleOnly
        ? const ['BATTLE DRAGONS', 'BATTLE MUSIC', 'BATTLE ARENAS']
        : const ['SNAKE COLORS', 'SNAKE BACKGROUNDS'];
    final List<dynamic> items = widget.battleOnly
        ? switch (_storeTab) {
            0 => GameSettings.battleDragons,
            1 => GameSettings.battleMusic,
            _ => GameSettings.battleWorlds,
          }
        : switch (_storeTab) {
            0 => GameSettings.skins,
            _ => GameSettings.backgrounds,
          };

    return Scaffold(
      appBar: AppBar(
        title: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(widget.battleOnly ? 'BATTLE STORE' : 'SNAKE BATTLE STORE'),
        ),
        backgroundColor: Colors.transparent,
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.green.shade900, Colors.teal.shade900],
          ),
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Card(
                color: Colors.deepPurple.shade700,
                child: ListTile(
                  leading: const Icon(Icons.monetization_on, color: Colors.amber, size: 30),
                  title: const Text('Free store coins', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                  subtitle: const Text('Optional: watch a video to earn 100 coins.', style: TextStyle(color: Colors.white70)),
                  trailing: _storeRewardInProgress
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(Icons.play_circle_fill, color: Colors.white),
                  onTap: _storeRewardInProgress ? null : _watchStoreReward,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
              child: SingleChildScrollView(scrollDirection: Axis.horizontal, child: Row(children: [
                for (var i = 0; i < tabs.length; i++) ...[
                  if (i > 0) const SizedBox(width: 5),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10), foregroundColor: _storeTab == i ? Colors.white : Colors.white70, backgroundColor: _storeTab == i ? Colors.green.shade700 : Colors.transparent, side: const BorderSide(color: Colors.white24)),
                    onPressed: () => setState(() => _storeTab = i),
                    child: Text(tabs[i]),
                  ),
                ],
              ])),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Coins: ${GameSettings.coins}',
                        style: const TextStyle(
                          color: Colors.yellow,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        tabs[_storeTab],
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 16,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: GridView.count(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                crossAxisCount: 1,
                childAspectRatio: 3 / 2,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                children: items.map((item) {
                  if (widget.battleOnly) {
                    switch (_storeTab) {
                      case 0: return _buildDragonCard(item as BattleDragonPack);
                      case 1: return _buildMusicCard(item as BattleMusicPack);
                      default: return _buildBattleWorldCard(item as BattleWorldPack);
                    }
                  }
                  return _storeTab == 0
                      ? _buildSkinCard(item as SnakeSkin)
                      : _buildBackgroundCard(item as BackgroundPack);
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}


class BattleScreen extends StatefulWidget {
  const BattleScreen({super.key});

  @override
  State<BattleScreen> createState() => _BattleScreenState();
}

class _BattleScreenState extends State<BattleScreen>
    with WidgetsBindingObserver {
  static const MethodChannel _godotChannel =
      MethodChannel('snake_battle/godot');
  bool _launching = false;
  bool _inBattle = false;
  bool _rewardInProgress = false;
  bool _gameOverDialogOpen = false;

  Future<void> _watchLifeReward() async {
    if (_rewardInProgress) return;
    setState(() => _rewardInProgress = true);
    var earned = false;
    try {
      earned = await AdService.instance.showRewardedAd();
    } catch (error, stackTrace) {
      debugPrint('BATTLE extra-life reward failed: $error\\n$stackTrace');
    }
    if (!mounted) return;
    setState(() => _rewardInProgress = false);
    if (earned) {
      await _launchBattle(extraLives: 1);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('No reward was earned. The extra life was not added.'),
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (mounted) _showGameOverDialog();
  }

  Future<void> _clearBattleRecoveryMarker() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool('sb_resume_battle_arena', false);
    await preferences.setBool('sb_battle_game_over_confirmed', false);
    GameSettings.resumeBattleArena = false;
    GameSettings.battleGameOverConfirmed = false;
    GameSettings.showRecoveredBattleGameOver = false;
  }

  Future<void> _showGameOverDialog() async {
    if (!mounted || _gameOverDialogOpen) return;
    _gameOverDialogOpen = true;
    // Keep the Battle session state until the player chooses HOME, RETRY,
    // or an extra life. A fresh app launch intentionally clears legacy
    // recovery markers and starts from the original main menu.
    final dialogFuture = showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => PopScope(
        canPop: false,
        child: AlertDialog(
          backgroundColor: const Color(0xFF101A2A),
          title: const Text(
            'YOU LOST',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.deepOrangeAccent,
              fontWeight: FontWeight.w900,
            ),
          ),
          content: const Text(
            'Choose what you want to do next.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white70),
          ),
          actionsAlignment: MainAxisAlignment.spaceEvenly,
          actions: [
            TextButton(
              onPressed: () async {
                await _clearBattleRecoveryMarker();
                AdService.instance.setGameplayActive(false);
                if (!mounted || !dialogContext.mounted) return;
                final navigator = Navigator.of(context);
                Navigator.of(dialogContext).pop();
                // HOME must return to the original app home screen, not
                // the intermediate game-mode selector. Rebuild the route
                // stack so a stale native Activity route cannot leave a
                // blank screen behind.
                navigator.pushAndRemoveUntil(
                  MaterialPageRoute(builder: (_) => const StartScreen()),
                  (route) => false,
                );
              },
              child: const Text('HOME'),
            ),
            TextButton.icon(
              onPressed: _launching
                  ? null
                  : () {
                      // _launchBattle writes the marker again before opening
                      // Godot, so recovery remains enabled throughout retry.
                      Navigator.of(dialogContext).pop();
                      _launchBattle();
                    },
              icon: const Icon(Icons.refresh),
              label: const Text('RETRY'),
            ),
            ElevatedButton.icon(
              onPressed: _rewardInProgress
                  ? null
                  : () {
                      // Keep recovery active while the reward flow is open.
                      // A failed reward returns to this same game-over dialog.
                      Navigator.of(dialogContext).pop();
                      _watchLifeReward();
                    },
              icon: const Icon(Icons.favorite),
              label: const Text('WATCH AD +1 LIFE'),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepOrange,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
    await dialogFuture;
    _gameOverDialogOpen = false;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (GameSettings.showRecoveredBattleGameOver) {
      // A restored defeat dialog is still part of the Battle session. Keep
      // App Open ads suppressed before banner initialization can start.
      AdService.instance.setGameplayActive(true);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      AdService.instance.showBannerAd(context);
      if (GameSettings.showRecoveredBattleGameOver) {
        GameSettings.showRecoveredBattleGameOver = false;
        _showGameOverDialog();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Battle runs in a separate Android Activity. A normal app resume (for
    // example after a notification) is not proof that the match has ended.
    // Keep fullscreen ads disabled until MainActivity reports that Godot
    // actually returned through its activity result.
    if (_inBattle) AdService.instance.setGameplayActive(true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // This route owns the Battle gameplay gate, including a restored or
    // newly displayed YOU LOST dialog. Always release it when leaving.
    AdService.instance.setGameplayActive(false);
    super.dispose();
  }

  Future<void> _launchBattle({int extraLives = 0}) async {
    if (_launching) return;
    setState(() => _launching = true);
    _inBattle = true;
    AdService.instance.setGameplayActive(true);
    try {
      // Mark the active Godot handoff while this Flutter session is alive.
      // The marker is legacy compatibility state only: a fresh app launch
      // clears it and always enters through the original main menu.
      GameSettings.resumeBattleArena = true;
      GameSettings.battleGameOverConfirmed = false;
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool('sb_resume_battle_arena', true);
      await preferences.setBool('sb_battle_game_over_confirmed', false);
      final adAllowed = AdService.instance.canRequestAds;
      final gameOver = await _godotChannel.invokeMethod<bool>('launchBattle', {
        // Keep the six selected Snake backgrounds linked to Battle's
        // transition artwork and terrain theme. The Battle banner palette
        // remains independent and is still selected by worldId in GodotApp.
        'backgroundId': GameSettings.currentBackground,
        'dragonId': GameSettings.selectedBattleDragonId,
        'musicId': GameSettings.selectedBattleMusicId,
        'worldId': GameSettings.selectedBattleWorldId,
        'soundEnabled': GameSettings.soundEnabled,
        'adAllowed': adAllowed,
        'extraLives': extraLives,
      });
      // MainActivity completes this call only after GodotApp has closed.
      _inBattle = false;
      if (gameOver != true) {
        AdService.instance.setGameplayActive(false);
        // The player used the phone Back button. This is an ordinary exit,
        // not a defeat: clear recovery state and return to the Battle menu.
        await _clearBattleRecoveryMarker();
        if (mounted) setState(() => _launching = false);
        return;
      }
      // A normal Godot exit is a real match end. Keep the recovery marker
      // until the player chooses HOME, RETRY, or the rewarded extra life.
      if (mounted) {
        setState(() => _launching = false);
        await _showGameOverDialog();
      }
    } on PlatformException catch (error) {
      _inBattle = false;
      AdService.instance.setGameplayActive(false);
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool('sb_resume_battle_arena', false);
      await preferences.setBool('sb_battle_game_over_confirmed', false);
      GameSettings.resumeBattleArena = false;
      GameSettings.battleGameOverConfirmed = false;
      GameSettings.showRecoveredBattleGameOver = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not start BATTLE: ${error.message ?? error.code}')),
        );
      }
    } on MissingPluginException {
      _inBattle = false;
      AdService.instance.setGameplayActive(false);
      final preferences = await SharedPreferences.getInstance();
      await preferences.setBool('sb_resume_battle_arena', false);
      await preferences.setBool('sb_battle_game_over_confirmed', false);
      GameSettings.resumeBattleArena = false;
      GameSettings.battleGameOverConfirmed = false;
      GameSettings.showRecoveredBattleGameOver = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Godot Android bridge is not available in this build.')),
        );
      }
    } finally {
      if (mounted) setState(() => _launching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final worldIndex = GameSettings.battleWorlds.indexWhere(
      (item) => item.id == GameSettings.selectedBattleWorldId,
    );
    final world = GameSettings.battleWorlds[
      worldIndex < 0 ? 0 : worldIndex
    ];
    final dragon = GameSettings.battleDragons.firstWhere(
      (item) => item.id == GameSettings.selectedBattleDragonId,
      orElse: () => GameSettings.battleDragons.first,
    );
    final canReturnToPreviousRoute = Navigator.of(context).canPop();
    return PopScope<Object?>(
      canPop: canReturnToPreviousRoute,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop || canReturnToPreviousRoute) return;
        // Android system Back can arrive while Battle is the root route
        // after Activity recreation. Route it to the original menu instead
        // of allowing the root Navigator to close into a blank surface.
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const StartScreen()),
          (route) => false,
        );
      },
      child: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Battle uses its own arena color and preview only. Snake store
          // backgrounds (assets/background/1.jpg ... 6.jpg) never paint this
          // screen, preventing the selected Snake background from bleeding
          // underneath or overlapping the Battle menu.
          ColoredBox(color: const Color(0xFF07111F)),
          SafeArea(
            child: Column(
              children: [
                Container(
                  color: world.color,
                  height: 40,
                  width: double.infinity,
                  child: AdService.instance.buildBannerAd(context),
                ),
                Row(
                  children: [
                    IconButton(
                      onPressed: () {
                        final navigator = Navigator.of(context);
                        if (navigator.canPop()) {
                          navigator.pop();
                        } else {
                          // Battle can be the root route after Android
                          // recreation. Never pop the root into a blank screen.
                          navigator.pushAndRemoveUntil(
                            MaterialPageRoute(
                              builder: (_) => const StartScreen(),
                            ),
                            (route) => false,
                          );
                        }
                      },
                      icon: const Icon(Icons.arrow_back, color: Colors.white),
                    ),
                    const Expanded(
                      child: Text(
                        'BATTLE ARENA',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 23,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 2,
                        ),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
                Expanded(
                  child: SingleChildScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(0, 14, 0, 24),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                const Icon(Icons.local_fire_department,
                    color: Colors.deepOrangeAccent, size: 74),
                const SizedBox(height: 12),
                const Text(
                  'DRAGON BATTLE',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 30,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.5,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'Dragon: ${dragon.name} • Arena: ${world.name}',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: world.color, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 14),
                const SizedBox(height: 18),
                SizedBox(
                  width: 280,
                  height: 64,
                  child: ElevatedButton.icon(
                    onPressed: _launching ? null : _launchBattle,
                    icon: _launching
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.local_fire_department),
                    label: const Text('BATTLE', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.deepOrange, foregroundColor: Colors.white),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: 280,
                  height: 64,
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DragonStageSelectScreen())),
                    icon: const Icon(Icons.play_arrow),
                    label: const Text('START', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green, foregroundColor: Colors.white),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: 280,
                  height: 64,
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const DragonStageSelectScreen())),
                    icon: const Icon(Icons.flag),
                    label: const Text('STAGES', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.blue, foregroundColor: Colors.white),
                  ),
                ),
                const SizedBox(height: 20),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: Row(children: [
                    Expanded(child: OutlinedButton.icon(
                      onPressed: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => const StoreScreen(battleOnly: true))); if (mounted) setState(() {}); },
                      icon: const Icon(Icons.storefront), label: const Text('SHOP'),
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.amber)),
                    )),
                    const SizedBox(width: 12),
                    Expanded(child: OutlinedButton.icon(
                      onPressed: () async { await Navigator.push(context, MaterialPageRoute(builder: (_) => const SettingsScreen())); if (mounted) setState(() {}); },
                      icon: const Icon(Icons.settings), label: const Text('SETTINGS'),
                      style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: const BorderSide(color: Colors.white54)),
                    )),
                  ]),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Fly • Fight • Breathe fire • Become the strongest dragon',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70),
                ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          ],
        ),
      ),
    );
  }
}


/// Sequential Dragon Battle campaign. Only the next unlocked stage is playable;
/// the 1,000 deterministic challenge archetypes repeat across five cycles.
class DragonStageSelectScreen extends StatefulWidget {
  const DragonStageSelectScreen({super.key});

  @override
  State<DragonStageSelectScreen> createState() => _DragonStageSelectScreenState();
}

class _DragonStageSelectScreenState extends State<DragonStageSelectScreen> {
  static const int _stageCount = 5000;
  static const MethodChannel _godotChannel = MethodChannel('snake_battle/godot');
  int _selectedStage = 1;
  int _maxUnlockedStage = 1;
  bool _starting = false;

  StageProfile get _profile => StageCampaign.profile(_selectedStage);
  int get _challengeId => _profile.challengeId;
  int get _difficulty => _profile.difficulty + 1;
  int get _enemyCount => _profile.enemyCount.clamp(2, 12).toInt();
  // Keep the first encounters survivable; challenge difficulty is expressed
  // through enemy count/speed and objectives, not oversized enemies at spawn.
  int get _enemyStartSize => 6;

  @override
  void initState() {
    super.initState();
    _restoreLastStage();
  }

  Future<void> _restoreLastStage() async {
    final preferences = await SharedPreferences.getInstance();
    // One-time migration from Open Mode to sequential progression.
    final progressionV2 = preferences.getBool('sb_dragon_progression_v2') ?? false;
    if (!progressionV2) {
      await preferences.setInt('sb_dragon_max_unlocked_stage', 1);
      await preferences.setInt('sb_dragon_last_stage', 1);
      await preferences.setBool('sb_dragon_progression_v2', true);
    }
    final unlocked = (preferences.getInt('sb_dragon_max_unlocked_stage') ?? 1)
        .clamp(1, _stageCount).toInt();
    final lastStage = (preferences.getInt('sb_dragon_last_stage') ?? 1)
        .clamp(1, unlocked).toInt();
    if (!mounted) return;
    setState(() {
      _maxUnlockedStage = unlocked;
      _selectedStage = lastStage;
    });
  }

  Future<String?> _showDragonStageGameOverDialog(int stage) {
    return showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        var rewardInProgress = false;
        return StatefulBuilder(
          builder: (dialogContext, setDialogState) {
            Future<void> claimReward(String action) async {
              if (rewardInProgress) return;
              setDialogState(() => rewardInProgress = true);
              var rewarded = false;
              try {
                rewarded = await AdService.instance.showRewardedAd();
              } catch (error, stackTrace) {
                debugPrint('Dragon stage $action reward failed: $error\\n$stackTrace');
              }
              if (!dialogContext.mounted) return;
              if (rewarded) {
                Navigator.of(dialogContext).pop(action);
              } else {
                setDialogState(() => rewardInProgress = false);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(action == 'life'
                        ? 'Reward unavailable. No extra life was added.'
                        : 'Reward unavailable. The stage was not skipped.'),
                  ),
                );
              }
            }

            final landscape =
                MediaQuery.orientationOf(dialogContext) == Orientation.landscape;
            Widget actionButton({
              required String label,
              required IconData icon,
              required Color color,
              required VoidCallback? onPressed,
            }) => SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: ElevatedButton.icon(
                    onPressed: rewardInProgress ? null : onPressed,
                    icon: rewardInProgress
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Icon(icon),
                    label: Text(
                      rewardInProgress ? 'LOADING REWARDED AD...' : label,
                      textAlign: TextAlign.center,
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: color,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor: Colors.blueGrey,
                    ),
                  ),
                );

            return AlertDialog(
              insetPadding: EdgeInsets.symmetric(
                horizontal: landscape ? 28 : 18,
                vertical: 12,
              ),
              title: const Text(
                'STAGE FAILED',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.deepOrangeAccent,
                  fontWeight: FontWeight.w900,
                ),
              ),
              content: SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'DRAGON STAGE $stage',
                        style: const TextStyle(
                          color: Colors.amber,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Watch a rewarded video to continue with one extra life or skip this stage.',
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 14),
                      actionButton(
                        label: 'WATCH AD — EXTRA LIFE',
                        icon: Icons.favorite,
                        color: Colors.deepPurple,
                        onPressed: () => claimReward('life'),
                      ),
                      const SizedBox(height: 8),
                      actionButton(
                        label: 'WATCH AD — SKIP STAGE',
                        icon: Icons.skip_next,
                        color: Colors.teal.shade800,
                        onPressed: () => claimReward('skip'),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: rewardInProgress
                                  ? null
                                  : () => Navigator.of(dialogContext).pop('retry'),
                              icon: const Icon(Icons.refresh),
                              label: const Text('RETRY'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: rewardInProgress
                                  ? null
                                  : () => Navigator.of(dialogContext).pop('list'),
                              icon: const Icon(Icons.list),
                              label: const Text('STAGE LIST'),
                            ),
                          ),
                        ],
                      ),
                      TextButton(
                        onPressed: rewardInProgress
                            ? null
                            : () => Navigator.of(dialogContext).pop('home'),
                        child: const Text('HOME'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _startSelectedStage({int extraLives = 0}) async {
    if (_starting) return;
    final stage = _selectedStage;
    if (stage > _maxUnlockedStage) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Complete the previous stage to unlock this one.')),
      );
      return;
    }
    setState(() => _starting = true);
    final profile = StageCampaign.profile(stage);
    final challenge = profile.challengeId;
    final difficulty = profile.difficulty + 1;
    final enemyCount = profile.enemyCount.clamp(2, 12).toInt();
    final enemyStartSize = 4 + (difficulty * 2) + (challenge % 4);
    final preferences = await SharedPreferences.getInstance();
    String? postGameAction;
    await preferences.setInt('sb_dragon_last_stage', stage);
    await preferences.setBool('sb_dragon_stage_completed', false);
    AdService.instance.setGameplayActive(true);
    try {
      final gameOver = await _godotChannel.invokeMethod<bool>('launchBattle', {
        'backgroundId': GameSettings.currentBackground,
        'dragonId': GameSettings.selectedBattleDragonId,
        'musicId': GameSettings.selectedBattleMusicId,
        'worldId': GameSettings.selectedBattleWorldId,
        'soundEnabled': GameSettings.soundEnabled,
        'adAllowed': AdService.instance.canRequestAds,
        'extraLives': extraLives,
        'dragonStageMode': true,
        'dragonStage': stage,
        'dragonChallenge': challenge,
        'dragonDifficulty': difficulty,
        'dragonBiome': profile.biome,
        'dragonMapStyle': profile.mapStyle,
        'dragonEnemySpeed': profile.enemySpeed,
        'dragonPlayerSpeed': profile.playerSpeed,
        'dragonAggression': profile.aggression,
        'dragonEnemyCount': enemyCount,
        'dragonObstacleCount': profile.obstacleCount,
        'dragonEnemySize': enemyStartSize,
        'dragonFoodCount': profile.foodCount,
        'dragonObjective': profile.objective,
        'dragonTargetPoints': profile.targetPoints,
        'dragonTargetKills': profile.targetKills,
        'dragonTargetFood': profile.targetFood,
        'dragonSurviveSeconds': profile.surviveSeconds,
        'dragonTargetLength': profile.targetLength,
        'dragonPlayerLives': profile.playerLives,
        'dragonSeed': profile.seed,
      });
      await preferences.reload();
      final completed = preferences.getBool('sb_dragon_stage_completed') ?? false;
      final completedStage = preferences.getInt('sb_dragon_completed_stage') ?? 0;
      final defeatConfirmed = gameOver == true ||
          (preferences.getBool('sb_battle_game_over_confirmed') ?? false);
      if (completed && completedStage == stage) {
        final unlocked = preferences.getInt('sb_dragon_max_unlocked_stage') ?? 1;
        final nextUnlocked =
            math.max(unlocked, math.min(_stageCount, stage + 1)).toInt();
        await preferences.setInt('sb_dragon_max_unlocked_stage', nextUnlocked);
        await preferences.setInt('sb_dragon_last_stage', nextUnlocked);
        await preferences.setBool('sb_dragon_stage_completed', false);
        if (mounted) {
          setState(() {
            _maxUnlockedStage = nextUnlocked;
            _selectedStage = nextUnlocked;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(stage < _stageCount
                ? 'STAGE $stage COMPLETE • STAGE $nextUnlocked UNLOCKED'
                : 'DRAGON CAMPAIGN COMPLETED')),
          );
        }
      } else if (defeatConfirmed && mounted) {
        // Android's Activity result can be lost during Godot teardown on some
        // devices. The committed native defeat marker is the fallback signal.
        await preferences.setBool('sb_battle_game_over_confirmed', false);
        postGameAction = await _showDragonStageGameOverDialog(stage);
      }
    } on PlatformException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not start stage $stage: ${error.message ?? error.code}')),
        );
      }
    } on MissingPluginException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Dragon Battle is unavailable in this build.')),
        );
      }
    } finally {
      AdService.instance.setGameplayActive(false);
      if (mounted) setState(() => _starting = false);
    }

    if (!mounted) return;
    switch (postGameAction) {
      case 'retry':
        await _startSelectedStage();
        break;
      case 'life':
        // The rewarded life resumes the saved match state, rather than
        // granting an unrelated fresh-stage bonus.
        await _startSelectedStage(extraLives: 1);
        break;
      case 'skip':
        final nextStage = math.min(_stageCount, stage + 1).toInt();
        final unlocked = preferences.getInt('sb_dragon_max_unlocked_stage') ?? 1;
        final newlyUnlocked = math.max(unlocked, nextStage).toInt();
        await preferences.setInt('sb_dragon_max_unlocked_stage', newlyUnlocked);
        await preferences.setBool('sb_dragon_stage_completed', false);
        if (stage < _stageCount) {
          await preferences.setInt('sb_dragon_last_stage', nextStage);
          if (mounted) {
            setState(() {
              _maxUnlockedStage = newlyUnlocked;
              _selectedStage = nextStage;
            });
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('STAGE $stage SKIPPED • STAGE $nextStage UNLOCKED')),
            );
          }
        } else if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('DRAGON CAMPAIGN COMPLETED')),
          );
        }
        break;
      case 'home':
        Navigator.of(context).popUntil((route) => route.isFirst);
        break;
      case 'list':
      case null:
        // Keep the stage selector open; only unlocked stages are selectable.
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final progress = _selectedStage / _stageCount;
    return Scaffold(
      backgroundColor: const Color(0xFF07111F),
      appBar: AppBar(
        title: const Text('DRAGON STAGES'),
        backgroundColor: Colors.deepOrange.shade900,
        foregroundColor: Colors.white,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFF172B43), Color(0xFF07111F), Color(0xFF321B18)],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'DRAGON CAMPAIGN • SEQUENTIAL PROGRESSION',
                      style: TextStyle(
                        color: Colors.amberAccent,
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'UNLOCKED: $_maxUnlockedStage / $_stageCount  •  SELECTED: $_selectedStage',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 7),
                    LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      backgroundColor: Colors.white24,
                      color: Colors.deepOrangeAccent,
                    ),
                    const SizedBox(height: 7),
                    Text(
                      'CHALLENGE ${_challengeId.toString().padLeft(3, '0')} / 1000  •  DIFFICULTY $_difficulty / 5',
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _profile.shortObjectiveLabel,
                      style: const TextStyle(color: Colors.amberAccent, fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$_enemyCount rival dragons • starting size $_enemyStartSize',
                      style: const TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                  itemCount: _stageCount,
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 88,
                    mainAxisSpacing: 9,
                    crossAxisSpacing: 9,
                    childAspectRatio: 1,
                  ),
                  itemBuilder: (context, index) {
                    final stage = index + 1;
                    final selected = stage == _selectedStage;
                    final unlocked = stage <= _maxUnlockedStage;
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: (_starting || !unlocked)
                          ? null
                          : () => setState(() => _selectedStage = stage),
                      child: Container(
                        decoration: BoxDecoration(
                          color: selected
                              ? Colors.deepOrange
                              : unlocked
                                  ? Colors.white.withValues(alpha: 0.09)
                                  : Colors.black26,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: selected
                                ? Colors.amberAccent
                                : unlocked ? Colors.white24 : Colors.white10,
                            width: selected ? 2 : 1,
                          ),
                        ),
                        child: Center(
                          child: unlocked
                              ? Text(
                                  '$stage',
                                  style: TextStyle(
                                    color: selected ? Colors.white : Colors.white70,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                )
                              : const Icon(Icons.lock, color: Colors.white30, size: 19),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: ElevatedButton.icon(
                    onPressed: (_starting || _selectedStage > _maxUnlockedStage)
                        ? null
                        : _startSelectedStage,
                    icon: _starting
                        ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Icon(Icons.play_arrow),
                    label: Text(_starting ? 'STARTING...' : 'PLAY STAGE $_selectedStage'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.deepOrange,
                      foregroundColor: Colors.white,
                      textStyle: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
