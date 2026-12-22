# Snake Battle — Godot BATTLE mode

This folder contains the isolated 3D Battle mode. The original Flutter Snake Battle gameplay and its assets remain outside this folder and are not changed by the dragon integration.

## Battle visuals and behavior

- Player dragon: animated, full-body Eastern Dragon GLB from the Vinish dragon pack.
- Enemies: full-body animated dragon GLBs (fire, ice, wyvern, forest, sea, shadow and bone dragons).
- Food pickups grow the player's gameplay size; growth also lengthens the visible player dragon.
- The FIRE button plays the bundled flame-particle VFX and dragon roar, damages/kills enemies in the forward flame cone, awards score and grows the player.
- Battle music uses the looping "Dragon Dance" track. Additional Chinese instrument and combat SFX are bundled under `assets/external/audio/chinese/extracted/`.
- Existing dual touch joysticks, turbo behavior, lives, score and Flutter return flow are retained.

## Bundled assets

All newly integrated assets live under `godot_battle/assets/external/` so they remain isolated from the original Snake game.

- Dragon models: `dragons/pack1/dragons/` and `dragons/pack2/dragons/`
- Music and dragon roar: `audio/music/extracted/` and `audio/dragons/`
- Chinese instrument/combat sounds: `audio/chinese/extracted/`
- Flame FX scene, shaders and scripts: `vfx/flame/extracted/`

Dragon models by vinish.dev, licensed CC BY 4.0. Attribution: "Dragons" by vinish.dev (https://vinish.dev/free-3d-models/dragons/), CC BY 4.0. See the included `CREDITS.txt` and `LICENSE.txt`. The flame VFX license is included with its source files.

## Android embedding

The Android embedding uses Godot's Android library export (AAR); do not package it as a second unrelated APK. See the Godot 4.x Android embedding guide:
https://docs.godotengine.org/en/stable/tutorials/platform/android/embedding_in_android_projects.html

The Godot project root is the repository root and its main scene is `res://godot_battle/main.tscn`.
