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

## Daily Zoom Japa
- In admin Events, create an active recurring daily event titled exactly `Daily Zoom Japa`. Set correct congregation/group, programme timezone, start/end times, occurrence count and approved HTTPS Zoom join URL (Zoom /j/ or /my/). No production event or URL is created by this branch.
- Home displays next available/ongoing session and Join Zoom; Profile > Daily Zoom Japa shows schedule and settings. Verify joining only after fresh authorization.
- Test 5/10/15/30-minute alerts, permission denial, actual pending count, closed-app delivery and cancellation/reschedule on refresh. Up to 14 occurrences within 14 days, fewer if iOS capacity is limited. Home revisit/foreground renews opted-in schedules with 30-minute throttle. Changes while app stays closed require a subsequent refresh. No link in notification.
- Verify logout/switch clears Japa alerts without clearing calendar alerts. Previously scheduled general programme alerts may need manual calendar refresh to remove old Japa duplicates.

## Leadership Centre (Phase 1)
- Requires backend PR #8, GET /sadhana/leadership/overview. Until deployed the new overview shows a retry message; the existing reports and attendance remain available.
- Sign in with each of Super Admin, Circle, Sector, Servant Leader and a regular devotee. Home/Profile links only appear for leaders. Verify the API's current-role checks and assigned roster scope, including inactive devotees and cross-scope users.
- Check 7/30 day ranges, today's submitted count, group chart metric switches, directory search/status filter and individual history charts; compare with existing reports. Library-only logs count in combined reading, missing hearing is not recorded, and missing entries do not indicate missed practice.
- Check retry, empty roster, logout and re-entry with another account, reduced motion, small devices and all four themes. No confidential notes are returned in the new summary. No follow-up scheduling, announcements or Zoom attendance syncing in Phase 1.

## Leadership remaining phases
- Requires updated backend PR #8 schema/API, plus Zoom reporter PR #2 and shared server signing secret for imports. No migration applied to production during development.
- Care: schedule a synthetic member meeting, verify due list, complete/remove and reject unrelated members. Reminders shown in app, not scheduled OS alerts.
- Announcements: select explicit test members, review and send; check their inbox/read state and opt-in generic push with consenting test devices. Retry a confirmed request without duplication. Circle global read does not imply write scope.
- Zoom: copy signed export from authenticated reporter, explicitly map test participants, import and retry duplicate. Reject tampering and wrong-scope mappings. No automatic matching or synchronization.
- Reports: export 7/30 days; inspect Overview, Members, Daily trends and Reviewed Zoom Japa worksheets. Verify optional consolidated email goes only to the current leader's account. Existing reports retained. Verify no private notes or contact fields.

## Leadership workspace (additional features)
- Requires backend PR #9 and approved additive schema. Use synthetic data for test checklists. Member search: confirm Home/Profile and Leadership Centre links, search names/email/phone, filter by real Bhakti Steps group in directory and My Members for sector/circle leaders. No regular devotee access.
- Module checklist: Super Admin creates official title and questions, facilitator, Sector Leader and Circle Leader select an authorised active Bhakti Steps batch and member, complete/save/export the same record, verify new appended questions after refresh and old answers remain. Confirm Sector Leaders see their own and directly supervised facilitator batches; Circle Leaders see their own and active subordinate sector/facilitator batches in their tree. No cross-tree or inactive batch access. Super Admin manages templates but cannot complete member checklists; ordinary devotees cannot access either. No seed official module content supplied.
- Initiation checklist: circle leader only, assigned candidate, 61 fields (source sample labels only). Verify saved PDF and Excel, deny other roles and cross-scope IDs, check conflict on concurrent edits, ensure sample personal answers never seeded. PDF English/Latin only; Excel preserves all scripts.
- Team meetings: create meeting with assigned participants, record attendance/minutes/actions/status. Invited leaders read agenda; minutes/actions owner-only. Reject unrelated invite or edit.
- Sadhana reminder: select current missing entries, confirm one daily scoped action and check test inbox. Optional push requires member opt-in and device permission. No automatic sends to real members.

- Personal daily Sadhana reminder: opt-in time (default suggestion 20:00), actual local date, permission denial, iOS capacity, pending schedule, same-day successful save cancels that day's reminder, logout clears only Sadhana reminder IDs. Home refresh reconciles up to 14 local days; no guarantee of renewal while app remains closed. Test independently from Zoom/calendar reminders.
