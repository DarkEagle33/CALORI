<div align="center">

<img src="mobile/assets/calori_app_icon.png" alt="CALORI Uygulama İkonu" width="92" />
&nbsp;&nbsp;&nbsp;
<img src="mobile/assets/kibo/kibo_encouraging.jpg" alt="Kibo 3D Maskot" width="92" style="border-radius: 50%;" />

# CALORI

### Yapay Zeka Destekli Fitness, Beslenme ve Kişisel Yol Arkadaşı Platformu

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?style=flat-square&logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.x-0175C2?style=flat-square&logo=dart&logoColor=white)](https://dart.dev)
[![FastAPI](https://img.shields.io/badge/FastAPI-Async-009688?style=flat-square&logo=fastapi&logoColor=white)](https://fastapi.tiangolo.com)
[![Python](https://img.shields.io/badge/Python-3.12-3776AB?style=flat-square&logo=python&logoColor=white)](https://python.org)
[![Supabase](https://img.shields.io/badge/Supabase-PostgreSQL%20%2B%20RLS-3ECF8E?style=flat-square&logo=supabase&logoColor=white)](https://supabase.com)
[![Gemini AI](https://img.shields.io/badge/Google%20Gemini-Vision%20%26%20Kibo-4285F4?style=flat-square&logo=google&logoColor=white)](https://ai.google.dev)
[![Dil](https://img.shields.io/badge/Dil-TR%20%7C%20EN-C85A17?style=flat-square)](#)

[English](README.md) · **Türkçe**

[Latest](#-latest) · [Özellikler](#-öne-çıkan-özellikler) · [Kibo 3D](#-kibo-ile-tanışın--3d-aksiyon-alabilen-ai-koç) · [3D Kas Haritası](#-antrenman--v2-3d-anatomik-kas-haritası) · [Mimari](#-sistem-mimarisi) · [Kurulum](#-hızlı-kurulum) · [Güvenlik & Test](#-güvenlik-testler--cicd)

</div>

---

**CALORI**, akıllı beslenme takibi, kişiselleştirilebilir su takibi, yapılandırılmış kuvvet antrenmanları, fiziksel aktivite kaydı ve **Kibo** (3D kızıl panda yol arkadaşı) üzerinden etkileşimli yapay zeka koçluğu sunan uçtan uca bir mobil (**Flutter**) ve asenkron backend (**FastAPI + Supabase PostgreSQL**) platformudur.

---

## 📦 Latest

Güncel Android APK dosyasını doğrudan GitHub Releases üzerinden indirebilirsiniz:

[![Güncel APK İndir](https://img.shields.io/badge/%C4%B0ndir-G%C3%BCncel%20Android%20APK-1E5631?style=for-the-badge&logo=android&logoColor=white)](https://github.com/DarkEagle33/CALORI/releases/latest)
&nbsp;
[![GitHub Actions Derlemeleri](https://img.shields.io/badge/GitHub%20Actions-iOS%20IPA%20%26%20CI-24292F?style=for-the-badge&logo=githubactions&logoColor=white)](https://github.com/DarkEagle33/CALORI/actions)

- **Android (`.apk`):** [Güncel Sürüm (Latest Release)](https://github.com/DarkEagle33/CALORI/releases/latest)
- **iOS (`.ipa`):** [GitHub Actions — iOS IPA Derlemeleri](https://github.com/DarkEagle33/CALORI/actions/workflows/ios-ipa.yml)

---

## ✨ Öne Çıkan Özellikler

| Modül | Öne Çıkan Yetenekler |
| :--- | :--- |
| **🐾 Kibo 3D AI Koç** | **6 tutarlı 3D ruh hali pozu**, canlı Günlük Özet kartı ve sohbet içinden **tek dokunuşla onaylanan aksiyon kartları** (akşam yemeği/öğün ekleme, antrenman hareket ve set güncelleme, su kaydı ve günlük hedef düzenleme). |
| **🍽️ Akıllı Beslenme & Yerel Katalog** | Günlük kalori ve makro besinler için dairesel geri sayım halkaları, **AI yemek fotoğrafı analizi**, hızlı kalori girişi ve **USDA temel gıdalar, Türk ev yemekleri, KYK menüleri ve Dışarıdan** (Kayseri usulü peynirli/sebzeli ve kıymalı pide gibi ürünlerde **adet usulü seçim**) içeren kapsamlı TR/EN katalog. |
| **💧 Kişiselleştirilebilir Su & Aktivite** | Kiloya ve spor gününe göre otomatik su hedefi (`kilo × 35 ml`, aktif günlerde `+500 ml`), özelleştirilebilir kap kısayolları, gün içi geçmiş & geri alma, akıllı yerel bildirimler (hedefe ulaşınca otomatik susturma), seri (streak) ve hem su hem fiziksel aktivite için **dairesel ilerleme grafikleri**. |
| **🏋️ Antrenman & V2 3D Kas Haritası** | Tüm kas grupları ve ekipmanları kapsayan **40+ çeşitlendirilmiş egzersiz**, **2 kareli gerçek sporcu uygulama fotoğrafları** (hem listede küçük önizleme hem detayda otomatik oynatıcı), alt kas başlarına ayrılmış **V2 3D ön/arka anatomik kas haritası** ve Progressive Overload koçluğu. |
| **📊 Analitik & Adaptif Hedefler** | Kilo trendi analizi, antrenman tutarlılığı ve hacim takibi, adaptif kalori önerileri, **4 farklı tema** ve tam **Türkçe (`tr`) / İngilizce (`en`)** dil desteği. |

---

## 🐾 Kibo ile Tanışın — 3D Aksiyon Alabilen AI Koç

Kibo her ekranda ilerlemene göre 3D duruşunu ve vurgu rengini uyarlar; doğal dille yazdığın cümleleri **tek dokunuşla onaylanabilir uygulama aksiyonlarına** dönüştürür:

> *"Akşam yemeğinde 2 adet Kayseri usulü kıymalı pide yedim"* → Akşam Yemeği ekleme kartı (`520 g`, hesaplanmış kalori & makro)  
> *"Bugün 4x10 60 kg bench press ve 3x12 alna triceps yaptım"* → Günün antrenman listesini set/tekrar/kg ile günceller  
> *"Günlük su hedefimi 3200 ml yap"* → Kişisel su hedefini tek dokunuşla günceller

<div align="center">

| Motive Edici | Kutlama (Hedef OK) | Düşünen (AI Analiz) | Antrenman | Dinlenme | Hidrasyon (Su) |
| :---: | :---: | :---: | :---: | :---: | :---: |
| <img src="mobile/assets/kibo/kibo_encouraging.jpg" width="105" /> | <img src="mobile/assets/kibo/kibo_happy.jpg" width="105" /> | <img src="mobile/assets/kibo/kibo_thinking.jpg" width="105" /> | <img src="mobile/assets/kibo/kibo_workout.jpg" width="105" /> | <img src="mobile/assets/kibo/kibo_resting.jpg" width="105" /> | <img src="mobile/assets/kibo/kibo_hydration.jpg" width="105" /> |

</div>

---

## 🏋️ Antrenman & V2 3D Anatomik Kas Haritası

Her egzersiz kartında:
- **V2 3D Heykelsi Ön & Arka Anatomi:** Stüdyo ışıklı 3D alabaster modeller üzerinde `BlendMode.multiply` ile kas liflerini koruyan, alt bölgelere ayrılmış kas vurguları (üst/alt göğüs, 3 başlı kuadriseps, 6-pack & oblikler, uzun/yan triceps, trapez/kanat/alt sırt, gluteus medius/maximus, hamstring ve baldırlar).
- **2 Kareli Gerçek Egzersiz Fotoğrafları:** Başlangıç ↔ Tepe noktası otomatik geçişli gerçek spor salonu fotoğrafları, `Kare 1 / Kare 2` & `Oynat / Duraklat` kontrolleri ve katalog listesinde anında tanıma sağlayan küçük önizlemeler.

<div align="center">

| Ön Görünüm (3D Anatomi Modeli) | Arka Görünüm (3D Anatomi Modeli) |
| :---: | :---: |
| <img src="mobile/assets/anatomy/male_front.jpg" width="170" /> | <img src="mobile/assets/anatomy/male_back.jpg" width="170" /> |

</div>

---

## 🏛️ Sistem Mimarisi

```mermaid
flowchart LR
    subgraph Mobile["Flutter Mobil Uygulama (iOS & Android)"]
        UI["Ekranlar & Bileşenler\n(Ana Sayfa, Beslenme, Antrenman, Aktivite, Analitik, Kibo)"]
        RP["Riverpod Controller'lar\n(Çevrimdışı Geliştirme & Uzak Senkronizasyon)"]
        LN["Yerel Bildirimler\n& SharedPreferences"]
        UI --> RP
        RP --> LN
    end

    subgraph Backend["FastAPI Asenkron Backend (Python 3.12)"]
        API["REST API v1\n(JWT Doğrulama & RLS Oturumu)"]
        SVC["Alan Servisleri\n(Enerji Motoru, Beslenme, Antrenman, Kibo)"]
        API --> SVC
    end

    subgraph Cloud["Veri & Yapay Zeka"]
        DB[("Supabase PostgreSQL\nRow Level Security (RLS)")]
        AI["Google Gemini\n(Yemek Fotoğrafı & Kibo Koç)"]
    end

    RP <-->|"HTTPS + Bearer JWT"| API
    SVC <-->|"SQLAlchemy 2.0 Async"| DB
    SVC <-->|"Güvenlik Sınırları"| AI
```

---

## 🚀 Hızlı Kurulum

### 1. Backend (`backend/`)

```bash
cd backend
python -m venv .venv
# Windows PowerShell: .\.venv\Scripts\Activate.ps1
# macOS / Linux:      source .venv/bin/activate

pip install -r requirements.txt
cp .env.example .env

# Veritabanı migrasyonları ve yemek/egzersiz katalog seed işlemi
alembic upgrade head
python -m app.db.seed_catalog

# Geliştirme sunucusunu başlat
uvicorn app.main:app --reload
```

### 2. Mobil (`mobile/`)

```bash
cd mobile
flutter pub get
flutter analyze
flutter test
flutter run
```

### 3. Üretim Ortamı (Docker)

```bash
docker compose -f docker-compose.prod.yml up --build -d
```

---

## 🛡️ Güvenlik, Testler & CI/CD

- **Veri İzolasyonu:** Tüm kullanıcı tabloları PostgreSQL **Row Level Security (RLS)** ile yalnızca oturum açmış JWT `user_id` kapsamına kilitlidir.
- **Güvenli Yapay Zeka Sınırları:** Kibo yalnızca onaylanmış kullanıcı verilerini okur (eksik veriyi uydurmaz, onaylanmamış AI yemek taslaklarını toplama dahil etmez), tıbbi tavsiye vermez ve kullanıcı onayı olmadan veri değiştirmez.
- **Otomatik Doğrulama:**
  - Mobil: `cd mobile && flutter analyze && flutter test`
  - Backend: `cd backend && pytest`
  - CI/CD: GitHub Actions her push sonrasında iOS `.ipa` paketini otomatik olarak derler.
