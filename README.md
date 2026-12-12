# SweepClean

A free, honest phone storage cleaner for **Android (APK)** and **iPhone (IPA)**. Everything runs on the phone; nothing is uploaded.

## Android (`android/`, Kotlin + Jetpack Compose, Android 8–16)
- Storage dashboard: total / used / free bar and a breakdown (Videos, Photos, Audio, APKs, Documents, Downloads, Other)
- One-tap **All files access** prompt (Android 11–16), with a photos/videos/music-only fallback through MediaStore
- Large files (25 MB+, sort by size/name/date, filter by type)
- Exact duplicates (size → head/tail hash → full SHA-256; extra copies pre-selected, one original always kept)
- Junk & leftovers: temp, logs, backups, caches, thumbnail caches, leftover APK installers, empty folders
- WhatsApp / Telegram / social media & Downloads quick filter
- Review list with the exact amount to free, confirmation, progress and a "Freed X" summary
- Never touches `/system`, `/proc`, `/data`, `Android/data` or `Android/obb`
- Shortcut to Android's App Storage list for clearing other apps' caches

## iPhone (`ios/`, SwiftUI, iOS 16+)
- Real device storage (total / used / available for important usage) and reclaimable space found by scans
- PhotoKit: huge videos, duplicate & similar photos (dHash), screenshots & screen recordings, blurry photos (Laplacian variance)
- Duplicate & empty contacts
- Files folder scanner: large files and exact SHA-256 duplicates in any folder you pick
- Honest note: iOS sandboxes other apps' caches, plus tips for clearing Safari and app data in Settings

## Build
GitHub Actions (`.github/workflows/build.yml`) runs both test suites and produces `SweepClean-apk` and `SweepClean-ipa` (unsigned) artifacts.
