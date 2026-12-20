# BATTLE mode — Flutter + Godot

Flutter remains the app shell and owns the existing store, currency, selected skin/background, audio preference, and ad services. Godot 4.7.2 runs as an Android library hosted by `GodotApp`; BATTLE does not launch a separate package.

## Android build integration

The Android Gradle build runs the installed Godot editor in headless import mode, then stages the Godot project, imported Godot cache, shared background images, and dragon GLB into the Android app assets before `preBuild`. The app uses the Godot Android library and `GodotActivity`.

This uses the existing local Godot binary:
`/home/karim/Tools/Godot-4.7.2-32/Godot_v4.7.2-stable_linux.x86_32`

No separate editor installation is requested. The Godot Android Maven library is `org.godotengine:godot:4.7.2.stable`.

## Current BATTLE prototype

- Open 3D arena with a top-down follow camera.
- Uses the generated cartoon dragon GLB head, with a growing chain of body segments.
- Uses the same Flutter shop skin color and selected background, passed to Godot at launch.
- Food pickups grow the player.
- AI dragons roam the arena.
- A player at least as large as an opponent can eat it; a smaller player loses a life on collision.
- Hold the flame button to roast dragons in front; roasted prey awards a larger score.
- Left-side on-screen joystick and right-side flame button.
- Original procedural Chinese-pentatonic zither-like melody, bass pulse, and drum accents; follows the Flutter sound setting.
- The existing AdMob banner unit is displayed at 40dp over gameplay and is hidden when the one-hour ad-free entitlement is active.
- One starting life plus any extra lives earned with the rewarded-ad button in the Flutter BATTLE lobby; lives are consumed on defeat and the game-over panel offers a retry.
- App Open ads are suppressed while BATTLE is active.

## Still requiring device validation / polish

- Compile and launch on the Xiaomi Android device; no APK build has been run from this remote GitHub edit session.
- Verify native banner rendering and ad requests on device. The native Godot overlay currently uses the existing AdMob banner unit; it does not yet invoke the Yandex fallback if the AdMob banner request fails.
- The current procedural music is an original prototype score, not a finished mastered Chinese orchestral recording.
- Balance AI, collision, flame cooldown, and gameplay performance on the target device.
