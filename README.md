# AğEnvanter: Ağ Envanteri ve İzleme Sistemi

BSM 211 Veritabanı Yönetim Sistemleri dersi proje çalışması.

Kurumun ağ cihazlarını (router, switch, firewall, Wi-Fi erişim noktası), bu cihazların kabin ve lokasyonlarını, arayüzlerini ve kablo bağlantılarını, VLAN ve IP alt ağlarını tutan bir web uygulaması. Uygulama cihazlardan gelen ölçümleri (ping, CPU, bellek, gecikme) de kaydeder. Eşik aşıldığında veritabanı tetikleyicisi otomatik olarak alarm açar.

| Katman | Teknoloji |
|---|---|
| Veritabanı | PostgreSQL 14+ (`ag` şeması, 20 tablo) |
| Uygulama | Next.js 16 (App Router, React 19, TypeScript, Server Actions) |
| Arayüz | Tailwind CSS 4 |
| Veritabanı erişimi | `pg` (node-postgres). **ORM yok**, tüm SQL elle yazıldı (Database-First) |

## Klasör yapısı

```
agenvanter/
├── database/
│   ├── 01_tablolar.sql        20 tablo, kısıtlar, indeksler
│   ├── 02_fonksiyonlar.sql    5 işlev + 3 saklı yordam
│   ├── 03_tetikleyiciler.sql  7 tetikleyici (10 trigger tanımı)
│   ├── 04_ornek_veri.sql      örnek veriler
│   └── tum_kurulum.sql        yukarıdaki 4 dosyanın birleşimi (pgAdmin için)
├── docs/
│   ├── rapor_icerigi.md       rapor için iş kuralları, ilişkisel şema, yordam/tetikleyici açıklamaları
│   └── ER_diyagrami.drawio    Crow's Foot ER diyagramı (draw.io ile açılır)
└── web/                       Next.js uygulaması
    ├── app/                   sayfalar ve server action'lar
    ├── components/            ortak arayüz bileşenleri
    └── lib/db.ts              PostgreSQL bağlantı havuzu
```

## Kurulum

Gerekenler: **PostgreSQL** (sende kurulu) ve **Node.js 20.9 veya üstü** (https://nodejs.org adresinden LTS sürümünü kurabilirsin).

### 1) Veritabanını oluştur

**pgAdmin ile:** `agenvanter` adında yeni bir veritabanı oluştur. Bu veritabanında Query Tool'u aç, `database/tum_kurulum.sql` dosyasını yükle ve çalıştır (F5).

**Komut satırı ile:**

```bash
createdb -U postgres agenvanter
psql -U postgres -d agenvanter -f database/tum_kurulum.sql
```

> Betik `ag` şemasını silip yeniden oluşturur. Veritabanını örnek verilere sıfırlamak için betiği tekrar çalıştırman yeterli.

### 2) Uygulamayı çalıştır

```bash
cd web
copy .env.example .env.local      # Windows (macOS/Linux: cp .env.example .env.local)
```

`.env.local` dosyasındaki şifreyi kendi PostgreSQL şifrenle değiştir:

```
DATABASE_URL=postgres://postgres:SIFREN@localhost:5432/agenvanter
```

Ardından:

```bash
npm install
npm run dev
```

Tarayıcıda **http://localhost:3000** adresini aç.

## Sayfalar ve işlemler

| Sayfa | Arama | Ekleme | Güncelleme | Silme | Kullanılan DB nesneleri |
|---|---|---|---|---|---|
| Gösterge Paneli | | | | | `fn_ag_ozeti`, `fn_alt_ag_doluluk`, `sp_izleme_simule` |
| Cihazlar | ✓ | ✓ | ✓ | ✓ | `fn_cihaz_ara`, `sp_cihaz_ekle`, `fn_cihaz_erisilebilirlik`, `trg_cihaz_denetim`, `trg_kabin_kapasite`, `trg_alt_tip_kontrol_*` |
| Cihaz detayı | | arayüz, bağlantı, VLAN | arayüz aç/kapa | ✓ | |
| Alt Ağlar & IP | ✓ | ✓ | ✓ | ✓ | `fn_alt_ag_doluluk`, `fn_bos_ip_bul`, `trg_ip_atama_kontrol` |
| İzleme | süzme | ✓ | | ✓ | `sp_izleme_simule`, `trg_izleme_degerlendir` |
| Alarmlar | ✓ | ✓ | çözme | ✓ | `sp_alarm_coz`, `trg_alarm_durum` |
| Bakım Kayıtları | | ✓ | bitirme | ✓ | `trg_bakim_cihaz_durum` |
| Lokasyon & Kabin | ✓ | ✓ | ✓ | ✓ | |
| Personel | ✓ | ✓ | ✓ | ✓ | |
| Tanımlar (üretici, model, VLAN) | | ✓ | ✓ | ✓ | |
| Değişiklik Günlüğü | ✓ | | | | `trg_cihaz_denetim` çıktısı |

## Savunmada gösterilebilecek senaryolar

1. **Kalıtım:** Cihazlar → Yeni cihaz. Tip seçildiğinde alt tipe özgü alanlar değişir. Kayıt `CALL ag.sp_cihaz_ekle(...)` ile hem `cihaz` hem alt tablo (ör. `firewall`) tablosuna tek işlemde eklenir.
2. **Tetikleyici ile alarm:** İzleme sayfasında `ist-sw-01` için "Erişilebilir: Hayır" ölçümü gir. Cihaz *Çevrimdışı* olur ve Kritik alarm açılır. Sonra "Evet" ölçümü girince alarm otomatik kapanır.
3. **IP doğrulama:** Alt ağ detayında başka bir ağa ait IP'yi (ör. 10.10.99.5) atamayı dene. Tetikleyici bunu reddeder ve mesaj ekranda görünür. Formdaki önerilen IP `fn_bos_ip_bul` işlevinden gelir.
4. **Kabin kapasitesi:** 4U'luk `DUVAR-M2` kabininde 1U dolu. Cihazlar sayfasından `edge-rtr-01` ve `ist-rtr-01` (2U'luk) cihazlarını sırayla bu kabine taşı. İkincisinde kapasite aşılır ve `trg_kabin_kapasite` hata verir.
5. **Alarm kuralı:** Çözülmüş bir alarmda "Yeniden aç" butonuna bas. `trg_alarm_durum` buna izin vermez.
6. **Bakım:** Bakım başlatınca cihaz *Bakımda* olur, bakımı bitirince yeniden *Aktif* olur (`trg_bakim_cihaz_durum`).
7. **Denetim:** Herhangi bir değişiklikten sonra Değişiklik Günlüğü sayfasında eski ve yeni değerler JSON olarak görünür.
8. **Yabancı anahtar:** Bakım kaydı olan bir personeli silmeyi dene. Silme FK kısıtı yüzünden engellenir.
