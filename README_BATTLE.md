# Snake Battle — CrazyGames Web

This branch is the standalone Flutter Web edition of Snake Battle for submission to CrazyGames. It is intentionally separate from the Android release branch.

## Web build

Requirements: Flutter stable with Web support enabled.

```bash
flutter pub get
flutter build web --release
```

The upload folder is `build/web/`. Zip the contents of that folder (not the parent folder) for the CrazyGames Developer Portal.

## CrazyGames SDK v3

- SDK script: `https://sdk.crazygames.com/crazygames-sdk-v3.js`
- Initialization is awaited before the game starts.
- Gameplay start/stop events are sent when entering/leaving active game sessions.
- Optional rewarded video placements use the CrazyGames `rewarded` ad type. Rewards are granted only after the SDK's `adFinished` callback; `adError` never grants a reward.
- No third-party mobile advertising SDKs or mobile ad placements are included.
- The former one-hour ad-free offer and banner ad areas have been removed.

## Validation before submission

1. Run `flutter analyze` and `flutter test`.
2. Run the web build and test on localhost.
3. Upload to the CrazyGames Preview tool and verify gameplay, pause/resume, rewarded ads and the complete UI in portrait and landscape.
4. Submit for the appropriate CrazyGames launch review. Ads are disabled during Basic Launch; monetization requires Full Launch approval.

The SDK integration follows the official CrazyGames documentation:
https://docs.crazygames.com/sdk/intro/
https://docs.crazygames.com/sdk/video-ads/
https://docs.crazygames.com/sdk/game/
