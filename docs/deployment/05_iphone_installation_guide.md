# CALORI — Windows Üzerinden iPhone'a Kurulum Rehberi

Bu rehber, **Mac bilgisayar veya ücretli Apple Developer hesabı (\$99/yıl) olmadan** CALORI uygulamasını kendi iPhone'una kurman için en pratik ve ücretsiz akışı açıklar.

---

## 1. Backend ve Gemini AI Aktivasyonu (Canlı Sunucu)

Release modundaki iOS uygulaması güvenlik gereği yalnızca **HTTPS** backend adresine bağlanır.

1. **Supabase:**
   - Supabase projenin **Authentication → URL Configuration → Redirect URLs** listesine şu adresi ekle:
     ```text
     com.calori.app://auth-callback
     ```
   - Migration'ları uygula: `alembic upgrade head`

2. **Backend (Render.com Free Tier — `backend/Dockerfile`):**
   - Render üzerinde yeni bir **Web Service (Docker)** oluştur ve şu ortam değişkenlerini tanımla:
     ```env
     APP_ENV=production
     DEBUG=false
     DATABASE_URL=postgresql+asyncpg://...
     DATABASE_SYNC_URL=postgresql+psycopg://...
     SUPABASE_URL=https://<PROJE>.supabase.co
     SUPABASE_ANON_KEY=<ANON_KEY>
     SUPABASE_SERVICE_ROLE_KEY=<SERVICE_ROLE_KEY>

     # Google Gemini (Yemek Fotoğrafı Analizi + Kibo AI Sohbet)
     GEMINI_API_KEY=<GOOGLE_AI_STUDIO_KEY>
     GEMINI_MODEL=gemini-2.5-flash-lite
     VISION_PROVIDER=gemini
     VISION_PROVIDER_ENABLED=true
     VISION_LIVE_CALLS_ENABLED=true

     KIBO_PROVIDER=gemini
     KIBO_PROVIDER_ENABLED=true
     KIBO_LIVE_CALLS_ENABLED=true
     KIBO_GEMINI_MODEL=gemini-2.5-flash-lite
     ```
   - *(Not: Gemini API anahtarını henüz girmek istemezsen `*_ENABLED=false` bırakabilirsin; anahtarı ekleyip `true` yaptığın anda her iki özellik de otomatik açılır.)*

---

## 2. GitHub Actions ile `CALORI-iOS-unsigned.ipa` Derleme

Projedeki [.github/workflows/ios-ipa.yml](../../.github/workflows/ios-ipa.yml) iş akışı macOS runner üzerinde imzasız `.ipa` dosyasını otomatik üretir.

1. GitHub deponda **Settings → Secrets and variables → Actions → New repository secret** bölümüne şu 3 değeri ekle:
   - `CALORI_API_BASE_URL` → `https://<senin-backend>.onrender.com`
   - `SUPABASE_URL` → `https://<senin-projen>.supabase.co`
   - `SUPABASE_ANON_KEY` → Supabase public anon key
2. GitHub'da **Actions → Build CALORI iOS IPA → Run workflow** butonuna tıkla.
3. İşlem (~6–8 dk) bitince **Artifacts** bölümünden `CALORI-iOS-unsigned-ipa` arşivini indir ve içindeki `CALORI-iOS-unsigned.ipa` dosyasını çıkar.

---

## 3. Sideloadly ile iPhone'a Yükleme (Windows)

1. Windows'a **iTunes** (Apple'ın sitesinden, Microsoft Store değil) ve **Sideloadly** kur.
2. iPhone'unu USB kablo ile bilgisayara bağla ve telefonda **"Bu Bilgisayara Güven"** onayı ver.
3. Sideloadly'yi aç:
   - **IPA** alanına `CALORI-iOS-unsigned.ipa` dosyasını sürükle.
   - **Apple Account** alanına kendi Apple ID e-postanı gir.
   - **Start** butonuna bas (ilk seferde Apple ID şifresi ve 2FA kodu ister; ücretsiz kişisel imza oluşturur).
4. Kurulum bitince iPhone'da:
   - **Ayarlar → Genel → VPN ve Aygıt Yönetimi** → kendi Apple ID profiline dokun → **Güven**.
   - **Ayarlar → Gizlilik ve Güvenlik → Geliştirici Modu (Developer Mode)** seçeneğini aç (iOS 16+ için gereklidir; telefon yeniden başlar).
5. Ana ekrandan **CALORI** ikonuna dokunup uygulamayı kullanmaya başla!

> **Not (Ücretsiz Apple ID Sınırı):** Ücretsiz Apple ID ile imzalanan uygulamalar 7 günde bir yenilenir. Sideloadly'de **Wi-Fi Refresh** açarsan aynı Wi-Fi'dayken otomatik yeniler. İleride **Apple Developer Program (\$99/yıl)** alırsan, mevcut proje (`Bundle ID: com.calori.app`, gerçek hesap silme, `ITSAppUsesNonExemptEncryption=false`, 1024x1024 opak ikon) doğrudan **TestFlight / App Store** yüklemesine hazırdır.
