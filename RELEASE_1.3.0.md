# Bhakti Steps 1.3.0 — release checklist

Candidate version: **1.3.0+7**. Verify that build 7 has not already been used in App Store Connect or on any Google Play track before uploading; increase the build number if required.

## Before distribution

- Confirm the production backend and admin portal are healthy. The Events database migration and backend release are already deployed.
- Verify authenticated login, Sadhana save/read, library progress and reading timer, profile themes (change/restart), Vani playback, calendar reminders, event/RSVP access, recurring events and cancellation on physical devices. Use a test account and a clearly scoped approved test event; do not announce a test programme to the congregation.
- Confirm current app privacy disclosures, review instructions, age rating and foreground audio service declarations in the stores.
- Public builds must exclude downloaded cover artwork unless redistribution rights are confirmed. Use a clean checkout containing only tracked assets. The app intentionally falls back to styled book cards when cover artwork is unavailable.
- Release requires the existing Android upload keystore and Apple distribution signing. Do not commit these or upload credentials into chat.
- CI validates source analysis/tests, Android debug APK compilation, and unsigned iOS release compilation; these do not replace signed binaries or store approval.

## Build using the existing signed local checkout on macOS

Check branch/working tree and free space first. Use Flutter 3.41.9 (the CI version) and Xcode 26 or later with iOS SDK 26 or later. Android targets at least API 36. Keep the existing application ID: com.kanaisys.bhaktisteps.

With clean approved assets and the existing signing configuration:

```bash
flutter pub get
flutter test
flutter build appbundle --release --dart-define=API_BASE_URL=https://bhaktistepsbackend-production.up.railway.app
flutter build ipa --release --dart-define=API_BASE_URL=https://bhaktistepsbackend-production.up.railway.app
```

Android: upload build/app/outputs/bundle/release/app-release.aab to the existing Play Console app, test via internal testing, then promote the verified release to production.

iOS: upload the signed IPA from build/ios/ipa via Transporter, or distribute the archive from Xcode Organizer. Select the processed build in App Store Connect version 1.3.0 and submit for review.

If signing or SDK validation fails, resolve it locally rather than changing the app identifiers or using debug signing. Store submission, approval and public availability are separate milestones.

## Store notes

Discover a refreshed Bhakti Steps experience with four selectable colour themes, enhanced daily Sadhana and reading progress, a Spiritual Library, Prabhupada Vani, a devotional calendar and improved programme discovery and RSVP. Enjoy a clearer, more personal devotional journey.
