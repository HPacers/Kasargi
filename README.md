# KASARGI

Godot 4.5.1 project for the KASARGI open-world mobile game.

## Current status

This repository contains a playable vertical slice, not a finished AAA game. It includes a main menu with New Game/Continue, a generated 3D city with multiple districts, CC0 low-poly models, animated humanoid player and NPCs, patrolling pedestrians, player and AI vehicles, a quest chain with world-space markers, a side quest, dialogue, a cafe interior, touch controls, a minimap, a full-screen pan/zoom map, settings, save/load, synthesized audio, fog/reflections and Android export configuration.

The city layout is inspired by the supplied Kasargi reference: two large water bodies on the north/east side, a western street grid, district labels, wide roads, and northern park/market/station/business quest locations. The southern districts are primarily for exploration. The visual style is stylized low-poly. Photorealistic AAA art, a full campaign, production-scale optimization and device-tested performance are not claimed.

## Run

Open the project in Godot 4.5.1 or newer and run `scenes/main.tscn`.

Desktop controls:

- WASD or arrow keys: move
- Shift: run
- Mouse drag: rotate camera
- E or Enter: interact
- F: enter/exit a vehicle
- Escape: pause
- F5/F9: save/load

Touch controls are provided by the on-screen joystick and buttons. Camera rotation uses screen drag. Tap the minimap to open the full-screen map; drag to pan, use the wheel or a pinch gesture to zoom, and use **К игроку** to recenter.

The project is configured for landscape Android play with an expanding stretch aspect ratio.

## Project structure

- `scenes/`: main menu, main, player, NPC, vehicle, building and HUD scenes
- `scripts/`: world generation, shared city map data, player, camera, NPCs, vehicles, quests, UI, audio and settings
- `assets/kenney/`: CC0 models and original license files
- `assets/quaternius/`: CC0 humanoid characters and animation library
- `assets/audio/`: original synthesized audio cues
- `tests/smoke_test.gd`: headless gameplay smoke test
- `tests/map_controls_test.gd`: map, orientation and directional-control checks
- `export_presets.cfg`: Android ARM64 export preset
- `dist/KASARGI.apk`: signed debug APK when included in a delivery

## Validation

```bash
godot --headless --path . --editor --quit
godot --headless --path . --script res://tests/smoke_test.gd
godot --headless --path . --script res://tests/map_controls_test.gd
godot --headless --path . --script res://tests/continue_test.gd
```

The smoke test checks world/player creation, skeletal animation, movement, the complete Aina quest chain, save/load, the side quest, cafe entrance/exit and vehicle enter/exit/driving. The map/control test checks landscape settings, northern quest locations, wide roads, model facing, W/A/S/D directions, camera-relative movement, joystick input, vehicle steering, and full-screen map opening/panning/zooming. The continue test checks main-menu save detection and restoration of player position and quest progress.

## Android build

Android export requires Godot 4.5.1 export templates, Java 17, Android platform-tools and build-tools. ETC2/ASTC texture compression is enabled in `project.godot` because Godot's headless Android exporter requires it.

```bash
godot --headless --path . --export-release Android build/KASARGI-unsigned.apk
apksigner sign --ks debug.keystore --ks-pass pass:android --key-pass pass:android \
  --out dist/KASARGI.apk build/KASARGI-unsigned.apk
apksigner verify --verbose dist/KASARGI.apk
```

The included APK is signed with a debug certificate and is intended for installation/testing, not public distribution.
