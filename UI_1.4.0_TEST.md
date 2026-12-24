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

- Deploy the backend's updated `feature/v1.4.0-daily-verse-source` change before
  testing against that API. The app calls `GET /daily-verse?day=YYYY-MM-DD`.
- Verify dates 2026-12-24 through 2026-12-28 (in a backend/API test) rotate
  between Bhagavad-gita, Srimad-Bhagavatam, Caitanya-caritamrta, Sri Isopanisad
  and Nectar of Instruction. Verify a grouped and supplementary verse URL.
- Check the reference and then read the exact Sanskrit/Bengali, translation and
  purport on the original Vedabase page inside the app. The app does not hold
  separately copied scripture text. No independently written summaries exist.
- Check that Bhāgavatam daily readings never include chapters beyond 10.13
  (the remainder was translated by Srila Prabhupada's disciples).
- Copy the reference; confirm the clipboard contains the reference and official
  source link only. Test missing endpoint, offline mode, retry and reopening
  after midnight. No previous-day or generated fallback should appear.
- The short books rotate regularly and each individual book exhausts its own
  catalogue before repeating. Full source text is read directly from Vedabase.
