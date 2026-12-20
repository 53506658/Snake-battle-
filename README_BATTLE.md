# BATTLE mode implementation

The Flutter app remains the application shell and retains its existing store, currency, settings, audio preference, and ad services. The Godot 4.7.2 project is rooted at the repository's `project.godot` and uses `godot_battle/main.tscn`.

## Current Godot prototype

- 3D open arena and follow camera.
- Procedural cartoon dragon head and a growing chain of body segments.
- Food pickups add body segments and score.
- AI dragon opponents roam the arena.
- A held flame button roasts opponents in front of the player; a roasted opponent can be eaten when the player is larger.
- Left-side touch drag steers the player; right-side flame button triggers fire.

## Android embedding

The Godot source is prepared for the Godot Android Library export (AAR) workflow. The Flutter Android host still needs the generated project AAR and the Godot host Activity/PlatformView wiring before this source can run inside the published Flutter APK. Do not treat this source commit as a completed Android integration or release build.

Official integration procedure: https://docs.godotengine.org/en/stable/tutorials/platform/android/embedding_in_android_projects.html
