import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snake_battle/main.dart' show GameSettings;

void main() {
  test('restores valid player progress and ignores unknown store IDs', () async {
    SharedPreferences.setMockInitialValues({
      'snake_battle.coins': 340,
      'snake_battle.high_score': 1250,
      'snake_battle.sound_enabled': false,
      'snake_battle.vibration_enabled': false,
      'snake_battle.current_skin': 'ocean',
      'snake_battle.current_background': 'desert',
      'snake_battle.unlocked_skins': ['default', 'ocean', 'unknown-skin'],
      'snake_battle.unlocked_backgrounds': [
        'forest',
        'desert',
        'unknown-background',
      ],
    });

    await GameSettings.loadProgress();

    expect(GameSettings.coins, 340);
    expect(GameSettings.highScore, 1250);
    expect(GameSettings.soundEnabled, isFalse);
    expect(GameSettings.vibrationEnabled, isFalse);
    expect(GameSettings.currentSkinId, 'ocean');
    expect(GameSettings.currentBackground, 'desert');
    expect(GameSettings.unlockedSkins.keys, containsAll(['default', 'ocean']));
    expect(
      GameSettings.unlockedSkins.keys,
      isNot(contains('unknown-skin')),
    );
    expect(
      GameSettings.unlockedBackgrounds.keys,
      isNot(contains('unknown-background')),
    );
  });

  test('saves coins, score, settings, and unlocked store items', () async {
    SharedPreferences.setMockInitialValues({});
    await GameSettings.loadProgress();

    GameSettings.coins = 225;
    GameSettings.highScore = 900;
    GameSettings.soundEnabled = false;
    GameSettings.vibrationEnabled = true;
    GameSettings.currentSkinId = 'ocean';
    GameSettings.currentBackground = 'desert';
    GameSettings.unlockedSkins['ocean'] = true;
    GameSettings.unlockedBackgrounds['desert'] = true;

    await GameSettings.saveProgress();

    final preferences = await SharedPreferences.getInstance();
    expect(preferences.getInt('snake_battle.coins'), 225);
    expect(preferences.getInt('snake_battle.high_score'), 900);
    expect(preferences.getBool('snake_battle.sound_enabled'), isFalse);
    expect(preferences.getBool('snake_battle.vibration_enabled'), isTrue);
    expect(preferences.getString('snake_battle.current_skin'), 'ocean');
    expect(
      preferences.getString('snake_battle.current_background'),
      'desert',
    );
    expect(
      preferences.getStringList('snake_battle.unlocked_skins'),
      contains('ocean'),
    );
    expect(
      preferences.getStringList('snake_battle.unlocked_backgrounds'),
      contains('desert'),
    );
  });
}
