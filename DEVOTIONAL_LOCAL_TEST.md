# Bhakti Steps 1.2.0 — local testing

This branch defaults to http://127.0.0.1:3000, **not production**. Use the matching backend branch feature/v1.2.0-devotional-enhancements and a separate local PostgreSQL database. Use a test user and test-only OTP/email configuration. Do not reuse production JWT secrets or DATABASE_URL. For Android emulator, use --dart-define=API_BASE_URL=http://10.0.2.2:3000 (debug build permits local HTTP). iOS Simulator: flutter run -d <simulator-id> --dart-define=API_BASE_URL=http://127.0.0.1:3000. For physical devices use an isolated HTTPS test endpoint.

Test: preserve the four existing switches; enter 4 before 6 AM, 12 by 10 AM and 16 total; invalid 12/4/16 is rejected. Save and reopen selected date; blank optional values remain unknown. Book log 25 min plus 10 manual min shows 35 combined; saving 25 twice does not add it twice. Open Vedabase, update status, manually bookmark a chapter, revisit history. Verify completed/reading filters and leader report scope. Goals: Monday-Sunday service, rolling 14-day preaching/mentee meeting, calendar-month morning programme and humility service. No production deployment or migration from this branch. Book Marathon remains distinct.

Backend repository includes a separate Docker Compose database and seed instructions in DEVOTIONAL_LOCAL_TEST.md. Use simulator-only accounts; do not sign in with real devotee accounts. The local URL is a deliberate test default, not a production release configuration. An explicit production HTTPS API_BASE_URL will be required for the final release. Startup animation respects the device's Reduce Motion setting.

## Official Vedabase cover images (local preview)

The Books list, Continue Reading card and book detail screen now prefer bundled JPEGs from assets/book_covers/ (e.g. bg.jpg). They keep the styled placeholder if a cover is missing. No live cover hotlink is needed.

From the mobile repository on your Mac:

```bash
python3 -m venv .cover-venv
source .cover-venv/bin/activate
python -m pip install -r scripts/requirements-book-covers.txt
python -m playwright install chromium
python scripts/import_vedabase_covers.py
flutter pub get
```

Restart/rebuild Flutter after importing new assets. The script uses the official English Vedabase library page, matches images to exact catalogue links, resizes and saves them as JPEG, and records sources in sources.json. If a book cover cannot be matched unambiguously, it is skipped. You can supply verified official URLs with --overrides path/to/overrides.json (a JSON object such as key bg mapped to a verified cover URL). Inspect each image before release. The artwork is ignored by Git for now; Vedabase states BBT content is used with permission, so confirm permission for redistribution in Bhakti Steps before adding the artwork to version control or the public app.
