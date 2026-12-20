# BATTLE mode — Flutter + Godot

Flutter remains the app shell and owns the existing store, currency, selected skin/background, audio preference, and ad services. Godot 4.7.2 runs as an Android library hosted by `GodotApp`; the app does not launch a second unrelated game package.

## Android build integration

The Android Gradle build runs the installed Godot editor in headless import mode, then stages the Godot project, imported Godot cache, shared background images, and dragon GLB into the app's Android assets before `preBuild`. The app uses the Godot Android library and `GodotActivity`.

This depends on the existing local Godot binary at:
`/home/karim/Tools/Godot-4.7.2-32/Godot_v4.7.2-stable_linux.x86_32`

No separate editor installation is requested. Android SDK / JDK / Godot Android export dependencies and the Godot Maven artifact still need to resolve in the user's existing environment before a successful APK can be confirmed.

## Current BATTLE prototype

- Open 3D arena with top-down follow camera.
- Uses the generated cartoon dragon GLB head, with a growing chain of body segments.
- Uses the same Flutter shop skin color and selected background, passed to Godot at launch.
- Food pickups grow the player.
- AI dragons roam the arena.
- A player at least as large as an opponent can eat it; a smaller player is defeated on collision.
- Hold the flame button to roast dragons in front; roasted prey awards a larger score.
- Left-side touch drag steers; flame button sits on the right.
- Original procedural Chinese-pentatonic zither-like melody, bass pulse, and drum accents are synthesized in Godot; respects the Flutter sound setting.

## Still requiring device validation

- Compile the Flutter/Android app and launch the Godot activity on the Xiaomi device.
- Verify ad banner behavior in the Godot gameplay activity (the Flutter banner remains in the BATTLE lobby; a native in-game banner overlay is not yet wired).
- Connect the existing rewarded-life flow to a BATTLE defeat/revive event.
- Replace the procedural music sketch with a polished, mastered Chinese orchestral track.
- Balance AI, collision, flame cooldown, and gameplay performance on the target device.
