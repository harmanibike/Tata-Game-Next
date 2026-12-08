# Tata Game — Unity Edition

Tata Game is a single-APK Android game hub. The launcher and included games are packaged together; the first release is designed to work offline.

## Product direction
- Unity project targeting Android (landscape).
- Nintendo Switch-inspired game library and home screen (original UI, not copied assets).
- All included games ship inside one APK; no per-game downloads.
- Touch controls first, optional Bluetooth gamepad support.
- Local save data for progress, scores and settings.

## Initial game modules
1. Super Pixel Adventure — 2D platform adventure.
2. Galaxy War — 2D arcade shooter.
3. Turbo Race — top-down arcade racing.
4. Tata Fighter — local versus 2D fighting prototype.
5. Tata Soccer — compact arcade football.
6. Tata Puzzle — casual puzzle collection.

## Project layout
- `Assets/Core`: app lifecycle, save system, input and scene routing.
- `Assets/Launcher`: home screen, library and game cards.
- `Assets/Games`: self-contained game modules.
- `Assets/UI`: shared UI styles and components.
- `Assets/Scenes`: boot and launcher scenes.

## Open in Unity
Use a Unity 6 LTS editor with Android Build Support, Android SDK & NDK tools, and OpenJDK installed. Open this folder as a Unity project. The Android package ID is `com.harmanibike.tatagame`.

## Build status
This branch contains the Unity foundation, runtime launcher prototype, local save system, and the first 2D platformer prototype. Unity scene assets are generated from the Editor menu and have not yet been tested in a Unity editor session. A distributable APK is not available yet. Automated Android builds require a configured Unity license/activation secret in GitHub Actions; do not add license credentials to the repository.

## Repository strategy
The existing `main` branch is preserved as a backup. Development starts on `unity-rebuild`; merge it into `main` only after the Unity foundation and first playable game are verified.
