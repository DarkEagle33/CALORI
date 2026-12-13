# CALORI Deployment — 04: Samsung Galaxy Tab Installation Guide

**Date:** 2026-11-20 | **ADB Status:** **NO DEVICE ATTACHED (`adb devices -l` empty)**

## 1. Current Local APK Artifacts (Verified on Disk)
| Artifact | Path | Size | SHA-256 | Notes |
| :--- | :--- | :--- | :--- | :--- |
| **Debug APK** | `C:\Users\vahat\OneDrive\Desktop\PROJECTS\CALORI\mobile\build\app\outputs\flutter-apk\app-debug.apk` | `158.13 MB` | `53EA2CC3F089CFA918D55D95B8D916B5517AB2FC010EE553B8319B5E053F2E12` | Local dev/UI preview only |
| **Test-Signed Release APK (Placeholder Staging URL)** | `C:\Users\vahat\OneDrive\Desktop\PROJECTS\CALORI\mobile\build\app\outputs\flutter-apk\app-release.apk` | `62.66 MB` | `DFB8B108F28AB8CCFC0C26C20964198A5172969C274D5F7BE7EB1A9BF977224D` | R8/manifest validated; **must be rebuilt with real staging URLs before tablet daily use** |

## 2. Rebuild With Your Real Staging URLs (Once Packages B & E Complete)
```powershell
cd C:\Users\vahat\OneDrive\Desktop\PROJECTS\CALORI\mobile
flutter build apk --release `
  --dart-define=CALORI_API_BASE_URL=https://<YOUR-STAGING-BACKEND-HOST> `
  --dart-define=SUPABASE_URL=https://<NEW_STAGING_PROJECT_REF>.supabase.co `
  --dart-define=SUPABASE_ANON_KEY=<NEW_STAGING_PUBLIC_ANON_KEY>
```

## 3. Installing on Your Samsung Galaxy Tab
- **Option A — USB + ADB (Recommended):**
  1. On Samsung Galaxy Tab: **Settings → About tablet → Software information** → tap **Build number** 7 times → **Developer options → USB debugging (ON)**.
  2. Connect tablet via USB-C and tap **Allow USB debugging**.
  3. Run:
     ```powershell
     & "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" devices -l
     & "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe" install -r "C:\Users\vahat\OneDrive\Desktop\PROJECTS\CALORI\mobile\build\app\outputs\flutter-apk\app-release.apk"
     ```
- **Option B — Manual File Transfer:** Copy `app-release.apk` to the tablet, open it in **My Files**, allow **Install unknown apps**, and tap **Install**.
