# Snake Battle — Godot BATTLE mode

This is the Godot 4.7.2 3D gameplay project intended to run as the BATTLE engine inside the existing Flutter app.

- Open arena with a top-down follow camera.
- Procedural 3D dragon head and independently-following body segments.
- Food pickup grows the player.
- Smaller enemies can be roasted with the flame button and eaten.
- Touch movement on the left half of the screen; flame button at lower-right.
- Uses the existing Flutter shop selections as the shared source of truth in the planned Android host bridge.

The Android embedding uses Godot's Android library export (AAR). The Godot project must be exported as **AAR** for the Android host; do not package it as a second unrelated APK. The Godot 4.x embedding guide describes the required Godot AAR export and host Activity lifecycle:
https://docs.godotengine.org/en/stable/tutorials/platform/android/embedding_in_android_projects.html

The current gameplay source is a first playable prototype. Network multiplayer, persistent shop synchronization, the shared Flutter banner overlay, and final original Chinese orchestral music are integration tasks, not claimed as completed here.
