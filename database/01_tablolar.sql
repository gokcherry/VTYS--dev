-- =====================================================================
--  AğEnvanter - Ağ Envanteri ve İzleme Sistemi
--  01_tablolar.sql : Şema ve tablolar (Database-First)
--  PostgreSQL 14+
-- =====================================================================

DROP SCHEMA IF EXISTS ag CASCADE;
CREATE SCHEMA ag;
SET search_path TO ag;

-- 1) lokasyon : Kampüs / bina / şube
CREATE TABLE lokasyon (
    lokasyon_id   SERIAL PRIMARY KEY,
    lokasyon_adi  VARCHAR(80)  NOT NULL UNIQUE,
    il            VARCHAR(40)  NOT NULL,
    adres         VARCHAR(200)
);

-- 2) kabin : Bir lokasyondaki sistem odası kabinleri (rack)
CREATE TABLE kabin (
    kabin_id      SERIAL PRIMARY KEY,
    lokasyon_id   INTEGER NOT NULL REFERENCES lokasyon(lokasyon_id) ON DELETE CASCADE,
    kabin_adi     VARCHAR(30) NOT NULL,
    unit_sayisi   SMALLINT NOT NULL DEFAULT 42 CHECK (unit_sayisi BETWEEN 1 AND 60),
    UNIQUE (lokasyon_id, kabin_adi)
);

-- 3) uretici : Cihaz üreticisi (Cisco, Juniper, Aruba ...)
CREATE TABLE uretici (
    uretici_id    SERIAL PRIMARY KEY,
    uretici_adi   VARCHAR(50) NOT NULL UNIQUE,
    destek_eposta VARCHAR(100)
);

-- 4) cihaz_modeli : Üreticiye ait model kataloğu
CREATE TABLE cihaz_modeli (
    model_id        SERIAL PRIMARY KEY,
    uretici_id      INTEGER NOT NULL REFERENCES uretici(uretici_id),
    model_adi       VARCHAR(60) NOT NULL,
    unit_yuksekligi SMALLINT NOT NULL DEFAULT 1 CHECK (unit_yuksekligi BETWEEN 0 AND 10),
    port_sayisi     SMALLINT NOT NULL DEFAULT 0 CHECK (port_sayisi >= 0),
    UNIQUE (uretici_id, model_adi)
);

-- 5) personel : Ağ ekibi (cihazlardan sorumlu, alarmları çözer, bakım yapar)
CREATE TABLE personel (
    personel_id   SERIAL PRIMARY KEY,
    ad            VARCHAR(50)  NOT NULL,
    soyad         VARCHAR(50)  NOT NULL,
    eposta        VARCHAR(100) NOT NULL UNIQUE,
    telefon       VARCHAR(15),
    unvan         VARCHAR(40)  NOT NULL DEFAULT 'Ağ Teknisyeni'
);

-- ---------------------------------------------------------------------
-- 6) cihaz : KALITIM (genelleme) ÜST VARLIĞI
--    cihaz_tipi : 'R' Router, 'S' Switch, 'F' Firewall, 'A' Erişim Noktası
--    Ayrık (disjoint) ve tam (total) kalıtım: her cihaz tam olarak bir alt tiptedir.
-- ---------------------------------------------------------------------
CREATE TABLE cihaz (
    cihaz_id          SERIAL PRIMARY KEY,
    hostname          VARCHAR(63) NOT NULL UNIQUE,
    cihaz_tipi        CHAR(1)     NOT NULL CHECK (cihaz_tipi IN ('R','S','F','A')),
    model_id          INTEGER     NOT NULL REFERENCES cihaz_modeli(model_id),
    kabin_id          INTEGER     REFERENCES kabin(kabin_id) ON DELETE SET NULL,
    sorumlu_id        INTEGER     REFERENCES personel(personel_id) ON DELETE SET NULL,
    seri_no           VARCHAR(40) NOT NULL UNIQUE,
    yonetim_ip        INET        UNIQUE,
    firmware_surumu   VARCHAR(30),
    durum             VARCHAR(12) NOT NULL DEFAULT 'Aktif'
                      CHECK (durum IN ('Aktif','Çevrimdışı','Bakımda','Hurda')),
    satin_alma_tarihi DATE,
    son_gorulme       TIMESTAMP
);

-- 7) router : cihaz alt tipi
CREATE TABLE router (
    cihaz_id           INTEGER PRIMARY KEY REFERENCES cihaz(cihaz_id) ON DELETE CASCADE,
    yonlendirme_protokolu VARCHAR(20) NOT NULL DEFAULT 'OSPF'
                       CHECK (yonlendirme_protokolu IN ('Statik','OSPF','BGP','EIGRP','RIP')),
    bgp_as_no          INTEGER CHECK (bgp_as_no BETWEEN 1 AND 4294967295)
);

-- 8) switch_cihaz : cihaz alt tipi ("switch" PostgreSQL'de anahtar kelime olmadığı halde okunabilirlik için)
CREATE TABLE switch_cihaz (
    cihaz_id       INTEGER PRIMARY KEY REFERENCES cihaz(cihaz_id) ON DELETE CASCADE,
    katman         SMALLINT NOT NULL DEFAULT 2 CHECK (katman IN (2,3)),
    poe_destegi    BOOLEAN  NOT NULL DEFAULT FALSE
);

-- 9) firewall : cihaz alt tipi
CREATE TABLE firewall (
    cihaz_id        INTEGER PRIMARY KEY REFERENCES cihaz(cihaz_id) ON DELETE CASCADE,
    kural_sayisi    INTEGER NOT NULL DEFAULT 0 CHECK (kural_sayisi >= 0),
    vpn_destegi     BOOLEAN NOT NULL DEFAULT TRUE
);

-- 10) erisim_noktasi : cihaz alt tipi (Wi-Fi Access Point)
CREATE TABLE erisim_noktasi (
    cihaz_id        INTEGER PRIMARY KEY REFERENCES cihaz(cihaz_id) ON DELETE CASCADE,
    frekans_bandi   VARCHAR(12) NOT NULL DEFAULT '2.4/5 GHz'
                    CHECK (frekans_bandi IN ('2.4 GHz','5 GHz','2.4/5 GHz','6 GHz')),
    ssid_sayisi     SMALLINT NOT NULL DEFAULT 1 CHECK (ssid_sayisi BETWEEN 1 AND 16)
);

-- 11) arayuz : Cihazın fiziksel/mantıksal portları
CREATE TABLE arayuz (
    arayuz_id    SERIAL PRIMARY KEY,
    cihaz_id     INTEGER NOT NULL REFERENCES cihaz(cihaz_id) ON DELETE CASCADE,
    arayuz_adi   VARCHAR(40) NOT NULL,                 -- Gi0/1, eth0 ...
    hiz_mbps     INTEGER NOT NULL DEFAULT 1000 CHECK (hiz_mbps > 0),
    mac_adresi   MACADDR UNIQUE,
    acik_mi      BOOLEAN NOT NULL DEFAULT TRUE,
    UNIQUE (cihaz_id, arayuz_adi)
);

-- 12) baglanti : İki arayüz arasındaki fiziksel kablo/bağlantı (topoloji)
CREATE TABLE baglanti (
    baglanti_id   SERIAL PRIMARY KEY,
    arayuz_a_id   INTEGER NOT NULL UNIQUE REFERENCES arayuz(arayuz_id) ON DELETE CASCADE,
    arayuz_b_id   INTEGER NOT NULL UNIQUE REFERENCES arayuz(arayuz_id) ON DELETE CASCADE,
    kablo_tipi    VARCHAR(20) NOT NULL DEFAULT 'Cat6'
                  CHECK (kablo_tipi IN ('Cat5e','Cat6','Cat6a','Fiber SM','Fiber MM','DAC')),
    CHECK (arayuz_a_id <> arayuz_b_id)
);

-- 13) vlan
CREATE TABLE vlan (
    vlan_id     SERIAL PRIMARY KEY,
    vlan_no     SMALLINT NOT NULL UNIQUE CHECK (vlan_no BETWEEN 1 AND 4094),
    vlan_adi    VARCHAR(40) NOT NULL,
    aciklama    VARCHAR(150)
);

-- 14) alt_ag : IP alt ağları (subnet). cidr tipi ağ adresini doğrular.
CREATE TABLE alt_ag (
    alt_ag_id    SERIAL PRIMARY KEY,
    ag_adresi    CIDR NOT NULL UNIQUE,                 -- 10.10.1.0/24
    vlan_id      INTEGER REFERENCES vlan(vlan_id) ON DELETE SET NULL,
    lokasyon_id  INTEGER REFERENCES lokasyon(lokasyon_id) ON DELETE SET NULL,
    ag_gecidi    INET,                                 -- default gateway
    aciklama     VARCHAR(150),
    -- Alt ağlar birbiriyle çakışamaz (ör. 10.0.0.0/16 ile 10.0.1.0/24 birlikte olamaz)
    CONSTRAINT alt_ag_cakisma_yok EXCLUDE USING gist (ag_adresi inet_ops WITH &&)
);

-- 15) ip_atama : Bir arayüze atanmış IP adresleri
CREATE TABLE ip_atama (
    ip_atama_id  SERIAL PRIMARY KEY,
    alt_ag_id    INTEGER NOT NULL REFERENCES alt_ag(alt_ag_id) ON DELETE CASCADE,
    arayuz_id    INTEGER REFERENCES arayuz(arayuz_id) ON DELETE SET NULL,
    ip_adresi    INET NOT NULL UNIQUE,
    aciklama     VARCHAR(100),
    atama_tarihi TIMESTAMP NOT NULL DEFAULT now()
);

-- 16) izleme_kaydi : Cihazlardan periyodik toplanan ölçümler (ping/SNMP)
CREATE TABLE izleme_kaydi (
    kayit_id      BIGSERIAL PRIMARY KEY,
    cihaz_id      INTEGER NOT NULL REFERENCES cihaz(cihaz_id) ON DELETE CASCADE,
    olcum_zamani  TIMESTAMP NOT NULL DEFAULT now(),
    erisilebilir  BOOLEAN   NOT NULL,
    gecikme_ms    NUMERIC(7,2) CHECK (gecikme_ms >= 0),
    cpu_yuzde     NUMERIC(5,2) CHECK (cpu_yuzde BETWEEN 0 AND 100),
    bellek_yuzde  NUMERIC(5,2) CHECK (bellek_yuzde BETWEEN 0 AND 100)
);

-- 17) alarm : Trigger tarafından üretilen veya elle açılan uyarılar
CREATE TABLE alarm (
    alarm_id         SERIAL PRIMARY KEY,
    cihaz_id         INTEGER NOT NULL REFERENCES cihaz(cihaz_id) ON DELETE CASCADE,
    seviye           VARCHAR(10) NOT NULL CHECK (seviye IN ('Bilgi','Uyarı','Kritik')),
    alarm_turu       VARCHAR(20) NOT NULL CHECK (alarm_turu IN ('Erişilemiyor','Yüksek CPU','Yüksek Bellek','Yüksek Gecikme','Diğer')),
    mesaj            VARCHAR(250) NOT NULL,
    durum            VARCHAR(10) NOT NULL DEFAULT 'Açık' CHECK (durum IN ('Açık','Çözüldü')),
    olusma_zamani    TIMESTAMP NOT NULL DEFAULT now(),
    cozulme_zamani   TIMESTAMP,
    cozen_personel_id INTEGER REFERENCES personel(personel_id) ON DELETE SET NULL,
    cozum_notu       VARCHAR(250)
);

-- 18) bakim_kaydi : Cihazlara yapılan bakım/değişiklik işleri
CREATE TABLE bakim_kaydi (
    bakim_id      SERIAL PRIMARY KEY,
    cihaz_id      INTEGER NOT NULL REFERENCES cihaz(cihaz_id) ON DELETE CASCADE,
    personel_id   INTEGER NOT NULL REFERENCES personel(personel_id),
    bakim_turu    VARCHAR(20) NOT NULL CHECK (bakim_turu IN ('Firmware Güncelleme','Donanım Değişimi','Yapılandırma','Temizlik','Arıza Giderme')),
    baslangic     TIMESTAMP NOT NULL DEFAULT now(),
    bitis         TIMESTAMP,
    aciklama      VARCHAR(300),
    CHECK (bitis IS NULL OR bitis >= baslangic)
);

-- 19) degisiklik_log : Cihaz tablosundaki değişikliklerin denetim kaydı (trigger ile yazılır)
CREATE TABLE degisiklik_log (
    log_id        BIGSERIAL PRIMARY KEY,
    cihaz_id      INTEGER,                              -- cihaz silinse de log kalsın diye FK yok
    hostname      VARCHAR(63),
    islem         VARCHAR(10) NOT NULL CHECK (islem IN ('EKLEME','GÜNCELLEME','SİLME')),
    eski_deger    TEXT,
    yeni_deger    TEXT,
    zaman         TIMESTAMP NOT NULL DEFAULT now(),
    db_kullanici  VARCHAR(63) NOT NULL DEFAULT current_user
);

-- 20) cihaz_vlan : Switch/Router üzerinde tanımlı VLAN'lar (M:N)
CREATE TABLE cihaz_vlan (
    cihaz_id   INTEGER NOT NULL REFERENCES cihaz(cihaz_id) ON DELETE CASCADE,
    vlan_id    INTEGER NOT NULL REFERENCES vlan(vlan_id) ON DELETE CASCADE,
    PRIMARY KEY (cihaz_id, vlan_id)
);

-- İndeksler
CREATE INDEX idx_izleme_cihaz_zaman ON izleme_kaydi(cihaz_id, olcum_zamani DESC);
CREATE INDEX idx_alarm_durum        ON alarm(durum);
CREATE INDEX idx_ip_alt_ag          ON ip_atama(alt_ag_id);
CREATE INDEX idx_cihaz_kabin        ON cihaz(kabin_id);
