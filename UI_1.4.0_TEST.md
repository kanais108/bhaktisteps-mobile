# Bhakti Steps 1.4.0 UI test branch

This branch is a presentation refresh, with the same backend, user roles,
saved data and device-specific theme preference. It is not a store release.

## Run on a test device
From the Flutter project directory, using Flutter 3.41.9:
```sh
flutter pub get
flutter analyze --no-fatal-warnings --no-fatal-infos
flutter test
flutter devices
flutter run --dart-define=API_BASE_URL=https://bhaktistepsbackend-production.up.railway.app
```

The configured API is production, so use a test devotee/account and avoid
submitting unwanted records or RSVPs for real users.

## Device checks
- Home: change user, check current day and current week history, compare saved
  chanting/reading/hearing and the Record/Update Sadhana button. Check the
  four shortcuts and event carousel on narrow screens.
- Sadhana: submit/edit a test entry, change date, chanting target, quick round +/- controls (0–64), wake/sleep
  clock picker, optional fields, goals, notes, and clear form. Compare saved values.
- Library: search, filters, grid/list, actual covers, resume and reading timer.
- Vani: open archives and My Vani, resume supported audio, play/pause,
  seek, favourites, playback speed, and lock-screen playback.
- Calendar: city, month/agenda, Today, filters, reminders, and event details.
- Events: featured poster, upcoming/past/My Events, filtering, RSVP details.
- Profile: sign in/out, selected user, history, role-specific tools and all four
  appearance options. Existing Royal remains default; Peacock matches the approved
  visual direction. Verify selection persists after restart.
- Test large accessibility text, small Android phones, iPhone, and iOS/Android
  Reduce Motion/Remove Animations. Transitions should be brief and nonblocking.

The weekly strip marks saved record dates, not achievement of every practice.
Automatic hearing-to-Sadhana synchronization and global audio playback after
closing the player are not introduced by this UI branch.

## Daily verse (backend-managed)

- Deploy the backend's `feature/v1.4.0-daily-verse-source` change before testing
  against that API. The app calls `GET /daily-verse?day=YYYY-MM-DD`.
- Check the Sanskrit and reference, then open the original translation and purport
  inside the app; match the official Vedabase page. No independently written
  summaries or translations are available, even if the network is unavailable.
- Copy the verse; confirm the clipboard contains only the reference, Sanskrit and
  official source link. Test missing endpoint, offline mode, retry and reopening
  the app after midnight. The app must not fall back to v1.3.0 summaries.
- The English translation is intentionally read from the original page rather than
  copied into the app or API. Direct excerpt display requires appropriate BBT
  permissions and approved exact source text.
