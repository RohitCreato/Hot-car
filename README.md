# Hotspot Racer

Godot 4.3 Android prototype for a top-down local-network obstacle racer.

## Current state
- Android debug APK is built by GitHub Actions and uploaded as a workflow artifact.
- Up to six player slots are supported.
- Host creates an ENet room on UDP port 24567; clients enter the host phone's local IP.
- Touch controls steer the car around track hazards.

## Build
Push to `main` or manually run **Build Android APK** from the Actions tab. Download the `Hotspot-Racer-Android-APK` artifact from the completed workflow run.

## Important
This is an early prototype, not a release-ready multiplayer game. Test on actual Android phones before relying on LAN multiplayer. The prototype still needs stronger authoritative networking, race completion/winner logic, reconnect handling, device-specific hotspot testing, and gameplay polish. Host and clients must be on a network that permits device-to-device traffic.
