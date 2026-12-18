# CALORI Sağlık & Adım Senkronizasyonu Tasarım Dokümanı

**Tarih:** 2026-12-18  
**Seçilen Yaklaşım:** Yaklaşım A — Hibrit Gerçek Senkronizasyon (Android Health Connect + iOS CoreMotion) + Backend Upsert

---

## 1. Amaç ve Kapsam

Kullanıcıların iOS ve Android cihazlarından günlük **adım sayısı** ve **yürüyüş/aktivite kaynaklı yakılan toplam kalori** verilerini otomatik olarak çekmek, **Fiziksel Aktiviteler** ekranında seçili güne göre göstermek ve mevcut `DailyActivityLog` altyapısına mükerrer kayıt oluşturmadan senkronize etmek.

### Hedefler
- **Günlük otomatik takip:** İşletim sistemi sensörleri (Android Health Connect, iOS CoreMotion `CMPedometer`) gün boyu arka planda veri toplar; kullanıcı uygulamayı veya Fiziksel Aktiviteler ekranını açtığında, tarih değiştirdiğinde veya yenilediğinde o günün güncel adım ve kalori toplamını görür.
- **Sideloadly / AltStore uyumluluğu (iOS):** Ücretli Apple Developer hesabı gerektirmediği için `com.apple.developer.healthkit` entitlement eklenmez; bunun yerine iOS yerleşik `CoreMotion` (`CMPedometer`) native Swift kanalı kullanılır (`NSMotionUsageDescription` yeterlidir).
- **Gerçek Google Health Connect (Android):** `health` Flutter paketi ile Android Health Connect izin akışı, günlük adım (`STEPS`), mesafe (`DISTANCE_DELTA`) ve aktif yakılan kalori (`ACTIVE_ENERGY_BURNED`) okunur.
- **Mükerrer kayıt korumalı Backend senkronu:** Mevcut `daily_activity_logs` tablosunun `source` (`apple_health` / `health_connect`) ve benzersiz `(user_id, source, external_sync_id)` kısıtını kullanan idempotent `POST /api/v1/activities/sync` upsert endpoint'i eklenir. Yeni veritabanı migration'ı gerekmez.

### Kapsam Dışı (Non-Goals)
- Ücretli Apple Developer hesabı gerektiren Apple HealthKit entitlement ve Apple Watch özel antrenman (yüzme/ağırlık vb.) senkronu.
- Arka planda sürekli çalışan (background fetch / silent push) sunucu tetiklemeli senkronizasyon (uygulama açılışında, ekran ziyaretinde ve manuel yenilemede anlık senkron yapılır; son 2 gün otomatik güncellenerek gün sonu verilerinin eksiksiz kapanması sağlanır).

---

## 2. Değerlendirilen Yaklaşımlar

| Yaklaşım | Özet | Ödünleşim | Karar |
|---|---|---|---|
| **Saf Apple HealthKit + Health Connect** | Her iki platformda `health` paketi | iOS'ta ücretli Apple Developer hesabı olmadan Sideloadly imzalama hatası verir | Elendi |
| **Yaklaşım B (Sadece Cihaz İçi)** | Sensörden okuyup yalnızca `SharedPreferences`'ta göstermek | Backend/Kibo/çoklu cihaz entegrasyonu olmaz | Elendi |
| **Yaklaşım A (Hibrit + Backend Upsert)** | Android Health Connect + iOS CoreMotion + `POST /api/v1/activities/sync` | iOS'ta sadece telefon sensörlü adım/yürüyüş kalorisi gelir; ancak Sideloadly uyumlu ve backend'le tam tutarlı | **Seçildi** |

---

## 3. Teknik Mimari

### 3.1 Native Katman (Platform Köprüleri)
1. **Android (`health` paketi — Google Health Connect)**
   - `mobile/android/app/build.gradle.kts`: `minSdk = 26` (Health Connect minimum gereksinimi).
   - `mobile/android/app/src/main/kotlin/.../MainActivity.kt`: `FlutterFragmentActivity` kalıtımı (Health Connect izin penceresi için gerekli).
   - `mobile/android/app/src/main/AndroidManifest.xml`: `READ_STEPS`, `READ_ACTIVE_CALORIES_BURNED`, `READ_DISTANCE`, `ACTIVITY_RECOGNITION` izinleri, `com.google.android.apps.healthdata` `<queries>` tanımı ve `ACTION_SHOW_PERMISSIONS_RATIONALE` intent-filter.
   - Seçili gün (`00:00:00` – `23:59:59` veya bugün için `now`) için toplam adım, aktif yakılan kalori ve mesafe çekilir. Health Connect'ten kalori 0/null dönerse (sadece adım sayacı bağlıysa) adım+kilo formülüyle yedek hesap yapılır.

2. **iOS (`CoreMotion` / `CMPedometer` Native Swift MethodChannel)**
   - `mobile/ios/Runner/Info.plist`: `NSMotionUsageDescription` izni eklenir (`HealthKit` entitlement eklenmez).
   - `mobile/ios/Runner/AppDelegate.swift`: `com.calori.app/ios_motion` `FlutterMethodChannel` kaydı.
   - Desteklenen metotlar:
     - `isAvailable` → `CMPedometer.isStepCountingAvailable()`
     - `queryDay(startMs, endMs)` → `CMPedometer().queryPedometerData(from:to:)` ile `{steps, distanceMeters}` döner (iOS son 7 günü donanım belleğinden anlık verir).
   - **Kalori Hesabı (iOS & Android fallback):** Kullanıcının profilindeki son kilo (`weightKg`, yoksa 70 kg varsayılan) ile:
     - Mesafe varsa: `kcal = (distanceMeters / 1000.0) * weightKg * 0.72` (standart yürüyüş net enerji harcaması)
     - Mesafe yoksa: `kcal = steps * weightKg * 0.00057`
     - Süre tahmini: `durationMinutes = max(1, (steps / 100).round())` (~100 adım/dk yürüyüş temposu).

### 3.2 Mobil Uygulama Katmanı (Flutter / Riverpod)
- `HealthDataSource` soyutlaması (unit test edilebilir):
  - `AndroidHealthConnectDataSource` (`health` paketi)
  - `IosCoreMotionDataSource` (`MethodChannel('com.calori.app/ios_motion')`)
  - `UnsupportedPlatformHealthDataSource` (web/desktop için güvenli fallback)
- `HealthSyncState` & `HealthSyncController`:
  - Gün bazlı yerel önbellek (`Map<String, DailyHealthSnapshot>` — `SharedPreferences` JSON): `dateKey`, `steps`, `distanceMeters`, `caloriesKcal`, `estimatedWalkingMinutes`, `source`, `isCalorieEstimated`, `lastSyncedIso`.
  - `connectAndSync({required String dateKey, double? userWeightKg})`: İzin ister, seçili günü (ve bugünse dünün kapanışını da) çeker, yerel önbelleği günceller ve bağlı kullanıcıda backend `syncActivity` çağrısını tetikler.
  - `syncDateIfConnected(String dateKey, {double? userWeightKg})`: Kullanıcı bağlıysa seçili günün verisini sessizce günceller.

### 3.3 Backend Katmanı (FastAPI — Migration Gerektirmez)
- `backend/app/schemas/activity.py`: `DailyActivitySyncUpsert` şeması (`source` ∈ `{'apple_health', 'health_connect'}`, `external_sync_id`, `external_origin`, `log_date`, `activity_category`, `activity_label`, `duration_minutes`, `gross_energy_kcal`).
- `backend/app/services/activity_service.py`: `upsert_synced_activity_log(...)` — `(user_id, source, external_sync_id)` ile mevcut kaydı arar; varsa günceller, yoksa oluşturur.
- `backend/app/api/v1/activity.py`: `POST /api/v1/activities/sync` endpoint'i.
- `DailyActivity` Flutter modeli ve `ActivityRepository` arayüzüne `syncActivity(...)` metodu eklenir.

### 3.4 Kullanıcı Arayüzü
- **Fiziksel Aktiviteler ([activity_screen.dart](file:///c:/Users/vahat/OneDrive/Desktop/PROJECTS/CALORI/mobile/lib/features/activity/activity_screen.dart)):**
  - Tarih çubuğunun hemen altında yeni **Sağlık & Adım Senkronizasyonu** kartı (`PremiumSectionCard` stiliyle uyumlu):
    - Bağlı değilse: Platform adı (*Apple Hareket & Fitness* / *Google Health Connect*), kısa açıklama ve **"Bağlan & Senkronize Et"** aksiyonu.
    - Bağlıysa:
      - Seçili güne ait **Adım Sayısı** (örn. `7.840 / 10.000 adım` + ilerleme çubuğu),
      - **Yürüyüş & Aktivite Kalorisi** (örn. `312 kcal`),
      - Mesafe (örn. `5.9 km`) + son senkron saati + **"Senkronize Et"** ikonu.
  - Ekran açıldığında, yenilendiğinde veya tarih değiştiğinde bağlıysa otomatik senkron tetiklenir.
  - `Günlük Hareket Özeti` hero kartında o günün toplam aktif kalorisi (manuel + senkronize yürüyüş) özet bilgi olarak görünür.
- **Profil Ekranı ([profile_screen.dart](file:///c:/Users/vahat/OneDrive/Desktop/PROJECTS/CALORI/mobile/lib/features/profile/profile_screen.dart)):**
  - Mevcut "Sağlık Bağlantısı" bento kartı manuel adım girme dialog'u yerine gerçek `connectAndSync` / bağlantı durumu & bağlantı kesme sheet'ine bağlanır.

---

## 4. Test & Doğrulama Stratejisi
- **Backend pytest:** `POST /api/v1/activities/sync` için oluşturma, aynı `external_sync_id` ile idempotent güncelleme, geçersiz source reddi ve kullanıcı izolasyonu testleri.
- **Flutter unit & widget testleri:**
  - Kalori/süre hesaplama formülü testleri.
  - `HealthSyncController` sahte `HealthDataSource` ile bağlanma, tarih bazlı önbellekleme, backend upsert tetikleme testleri.
  - `ActivityScreen` widget testi: bağlı değil / bağlı + adım ve kalori görünümü.
- `flutter analyze` + `flutter test` + `pytest` çalıştırılarak tüm testlerin geçtiği doğrulanır.
