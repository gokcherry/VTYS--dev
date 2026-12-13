-- AğEnvanter - Tüm kurulum betiği (01 + 02 + 03 + 04)
-- pgAdmin Query Tool veya: psql -U postgres -d agenvanter -f tum_kurulum.sql

-- ################ 01_tablolar.sql ################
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

-- ################ 02_fonksiyonlar.sql ################
-- =====================================================================
--  02_fonksiyonlar.sql : İşlevler (function) ve saklı yordamlar (procedure)
--  Tetikleyici fonksiyonları 03_tetikleyiciler.sql dosyasındadır.
--  Buradakilerin tamamı web uygulamasından çağrılır.
-- =====================================================================
SET search_path TO ag;

-- ---------------------------------------------------------------------
-- F1) fn_cihaz_ara : Hostname, seri no, IP, model, üretici veya lokasyona göre
--     cihaz arar. İsteğe bağlı olarak cihaz tipine göre süzer.
--     Kullanım: SELECT * FROM ag.fn_cihaz_ara('core', 'R');
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_cihaz_ara(p_arama TEXT DEFAULT '', p_tip CHAR(1) DEFAULT NULL)
RETURNS TABLE (
    cihaz_id     INTEGER,
    hostname     VARCHAR,
    cihaz_tipi   CHAR(1),
    tip_adi      TEXT,
    uretici_adi  VARCHAR,
    model_adi    VARCHAR,
    lokasyon_adi VARCHAR,
    kabin_adi    VARCHAR,
    yonetim_ip   TEXT,
    durum        VARCHAR,
    son_gorulme  TIMESTAMP
)
LANGUAGE plpgsql STABLE SET search_path = ag, public AS $$
BEGIN
    RETURN QUERY
    SELECT c.cihaz_id, c.hostname, c.cihaz_tipi,
           CASE c.cihaz_tipi WHEN 'R' THEN 'Router' WHEN 'S' THEN 'Switch'
                             WHEN 'F' THEN 'Firewall' ELSE 'Erişim Noktası' END,
           u.uretici_adi, m.model_adi, l.lokasyon_adi, k.kabin_adi,
           host(c.yonetim_ip), c.durum, c.son_gorulme
    FROM cihaz c
    JOIN cihaz_modeli m ON m.model_id = c.model_id
    JOIN uretici u      ON u.uretici_id = m.uretici_id
    LEFT JOIN kabin k    ON k.kabin_id = c.kabin_id
    LEFT JOIN lokasyon l ON l.lokasyon_id = k.lokasyon_id
    WHERE (p_tip IS NULL OR c.cihaz_tipi = p_tip)
      AND (coalesce(p_arama, '') = ''
           OR c.hostname      ILIKE '%' || p_arama || '%'
           OR c.seri_no       ILIKE '%' || p_arama || '%'
           OR host(c.yonetim_ip) LIKE p_arama || '%'
           OR m.model_adi     ILIKE '%' || p_arama || '%'
           OR u.uretici_adi   ILIKE '%' || p_arama || '%'
           OR l.lokasyon_adi  ILIKE '%' || p_arama || '%')
    ORDER BY c.hostname;
END;
$$;

-- ---------------------------------------------------------------------
-- F2) fn_alt_ag_doluluk : Her alt ağın toplam/kullanılan IP sayısını ve
--     doluluk yüzdesini döndürür (IPv4).
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_alt_ag_doluluk()
RETURNS TABLE (
    alt_ag_id     INTEGER,
    ag_adresi     TEXT,
    vlan_no       SMALLINT,
    vlan_adi      VARCHAR,
    lokasyon_adi  VARCHAR,
    ag_gecidi     TEXT,
    aciklama      VARCHAR,
    toplam_ip     BIGINT,
    kullanilan_ip BIGINT,
    doluluk_yuzde NUMERIC
)
LANGUAGE plpgsql STABLE SET search_path = ag, public AS $$
BEGIN
    RETURN QUERY
    WITH t AS (
        SELECT a.alt_ag_id, a.ag_adresi, v.vlan_no, v.vlan_adi, l.lokasyon_adi,
               a.ag_gecidi, a.aciklama,
               -- /31 ve /32 hariç, ağ ve yayın adresleri kullanılamaz
               GREATEST((2::BIGINT ^ (32 - masklen(a.ag_adresi)))::BIGINT - 2, 1) AS toplam,
               (SELECT count(*) FROM ip_atama i WHERE i.alt_ag_id = a.alt_ag_id)
               + CASE WHEN a.ag_gecidi IS NULL THEN 0 ELSE 1 END AS kullanilan
        FROM alt_ag a
        LEFT JOIN vlan v     ON v.vlan_id = a.vlan_id
        LEFT JOIN lokasyon l ON l.lokasyon_id = a.lokasyon_id
    )
    SELECT t.alt_ag_id, t.ag_adresi::TEXT, t.vlan_no, t.vlan_adi, t.lokasyon_adi,
           host(t.ag_gecidi), t.aciklama, t.toplam, t.kullanilan,
           round(100.0 * t.kullanilan / t.toplam, 1)
    FROM t
    ORDER BY t.ag_adresi;
END;
$$;

-- ---------------------------------------------------------------------
-- F3) fn_bos_ip_bul : Verilen alt ağdaki ilk boş IP adresini bulur.
--     Ağ geçidini, atanmış IP'leri ve cihaz yönetim IP'lerini atlar.
--     Boş IP yoksa NULL döner.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_bos_ip_bul(p_alt_ag_id INTEGER)
RETURNS INET
LANGUAGE plpgsql STABLE SET search_path = ag, public AS $$
DECLARE
    v_ag    CIDR;
    v_gw    INET;
    v_aday  INET;
    v_adet  BIGINT;
BEGIN
    SELECT ag_adresi, ag_gecidi INTO v_ag, v_gw FROM alt_ag WHERE alt_ag_id = p_alt_ag_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Alt ağ bulunamadı: %', p_alt_ag_id;
    END IF;

    v_adet := (2::BIGINT ^ (32 - masklen(v_ag)))::BIGINT - 2;
    FOR i IN 1 .. v_adet LOOP
        v_aday := v_ag::INET + i;
        CONTINUE WHEN v_gw IS NOT NULL AND host(v_aday) = host(v_gw);
        CONTINUE WHEN EXISTS (SELECT 1 FROM ip_atama WHERE host(ip_adresi) = host(v_aday));
        CONTINUE WHEN EXISTS (SELECT 1 FROM cihaz    WHERE host(yonetim_ip) = host(v_aday));
        RETURN v_aday;
    END LOOP;
    RETURN NULL;
END;
$$;

-- ---------------------------------------------------------------------
-- F4) fn_cihaz_erisilebilirlik : Bir cihazın son N saatteki erişilebilirlik
--     (uptime) yüzdesini izleme kayıtlarından hesaplar. Ölçüm yoksa NULL.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_cihaz_erisilebilirlik(p_cihaz_id INTEGER, p_saat INTEGER DEFAULT 24)
RETURNS NUMERIC
LANGUAGE sql STABLE AS $$
    SELECT round(100.0 * count(*) FILTER (WHERE erisilebilir) / NULLIF(count(*), 0), 2)
    FROM ag.izleme_kaydi
    WHERE cihaz_id = p_cihaz_id
      AND olcum_zamani >= now() - make_interval(hours => p_saat);
$$;

-- ---------------------------------------------------------------------
-- F5) fn_ag_ozeti : Gösterge paneli için tek satırlık genel durum özeti.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_ag_ozeti()
RETURNS TABLE (
    toplam_cihaz   BIGINT,
    aktif          BIGINT,
    cevrimdisi     BIGINT,
    bakimda        BIGINT,
    acik_alarm     BIGINT,
    kritik_alarm   BIGINT,
    alt_ag_sayisi  BIGINT,
    atanan_ip      BIGINT,
    ort_gecikme_ms NUMERIC
)
LANGUAGE sql STABLE AS $$
    SELECT
        (SELECT count(*) FROM ag.cihaz WHERE durum <> 'Hurda'),
        (SELECT count(*) FROM ag.cihaz WHERE durum = 'Aktif'),
        (SELECT count(*) FROM ag.cihaz WHERE durum = 'Çevrimdışı'),
        (SELECT count(*) FROM ag.cihaz WHERE durum = 'Bakımda'),
        (SELECT count(*) FROM ag.alarm WHERE durum = 'Açık'),
        (SELECT count(*) FROM ag.alarm WHERE durum = 'Açık' AND seviye = 'Kritik'),
        (SELECT count(*) FROM ag.alt_ag),
        (SELECT count(*) FROM ag.ip_atama),
        (SELECT round(avg(gecikme_ms), 1) FROM ag.izleme_kaydi
          WHERE erisilebilir AND olcum_zamani >= now() - interval '1 hour');
$$;

-- ---------------------------------------------------------------------
-- P1) sp_cihaz_ekle : KALITIM'a uygun ekleme. Üst tablo (cihaz) ile
--     tipine göre alt tabloya (router / switch_cihaz / firewall /
--     erisim_noktasi) tek işlemde kayıt açar. Yeni cihaz_id INOUT ile döner.
--     Kullanım: CALL ag.sp_cihaz_ekle('sw-01','S',3,1,1,'SN123','10.0.0.5',
--                                     '17.3',NULL, NULL,NULL,NULL);
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_cihaz_ekle(
    p_hostname    VARCHAR,
    p_tip         CHAR(1),
    p_model_id    INTEGER,
    p_kabin_id    INTEGER,
    p_sorumlu_id  INTEGER,
    p_seri_no     VARCHAR,
    p_yonetim_ip  INET,
    p_firmware    VARCHAR,
    p_satin_alma  DATE,
    -- alt tipe özgü alanlar (ilgisiz olanlar NULL geçilir)
    p_ozellik1    TEXT,     -- R: protokol | S: katman | F: kural sayısı | A: frekans bandı
    p_ozellik2    TEXT,     -- R: BGP AS   | S: PoE    | F: VPN desteği  | A: SSID sayısı
    INOUT p_cihaz_id INTEGER DEFAULT NULL
)
LANGUAGE plpgsql SET search_path = ag, public AS $$
BEGIN
    INSERT INTO cihaz (hostname, cihaz_tipi, model_id, kabin_id, sorumlu_id, seri_no,
                       yonetim_ip, firmware_surumu, satin_alma_tarihi)
    VALUES (p_hostname, p_tip, p_model_id, p_kabin_id, p_sorumlu_id, p_seri_no,
            p_yonetim_ip, p_firmware, p_satin_alma)
    RETURNING cihaz_id INTO p_cihaz_id;

    CASE p_tip
        WHEN 'R' THEN
            INSERT INTO router (cihaz_id, yonlendirme_protokolu, bgp_as_no)
            VALUES (p_cihaz_id, coalesce(NULLIF(p_ozellik1, ''), 'OSPF'), NULLIF(p_ozellik2, '')::INTEGER);
        WHEN 'S' THEN
            INSERT INTO switch_cihaz (cihaz_id, katman, poe_destegi)
            VALUES (p_cihaz_id, coalesce(NULLIF(p_ozellik1, '')::SMALLINT, 2),
                    coalesce(NULLIF(p_ozellik2, '')::BOOLEAN, FALSE));
        WHEN 'F' THEN
            INSERT INTO firewall (cihaz_id, kural_sayisi, vpn_destegi)
            VALUES (p_cihaz_id, coalesce(NULLIF(p_ozellik1, '')::INTEGER, 0),
                    coalesce(NULLIF(p_ozellik2, '')::BOOLEAN, TRUE));
        WHEN 'A' THEN
            INSERT INTO erisim_noktasi (cihaz_id, frekans_bandi, ssid_sayisi)
            VALUES (p_cihaz_id, coalesce(NULLIF(p_ozellik1, ''), '2.4/5 GHz'),
                    coalesce(NULLIF(p_ozellik2, '')::SMALLINT, 1));
        ELSE
            RAISE EXCEPTION 'Geçersiz cihaz tipi: %', p_tip;
    END CASE;
END;
$$;

-- ---------------------------------------------------------------------
-- P2) sp_alarm_coz : Bir alarmı çözüldü olarak işaretler; çözen personeli
--     ve çözüm notunu kaydeder. Zaten çözülmüşse hata verir.
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_alarm_coz(p_alarm_id INTEGER, p_personel_id INTEGER, p_not VARCHAR)
LANGUAGE plpgsql SET search_path = ag, public AS $$
BEGIN
    UPDATE alarm
       SET durum = 'Çözüldü', cozen_personel_id = p_personel_id, cozum_notu = p_not
     WHERE alarm_id = p_alarm_id AND durum = 'Açık';
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Alarm % bulunamadı ya da zaten çözülmüş.', p_alarm_id;
    END IF;
END;
$$;

-- ---------------------------------------------------------------------
-- P3) sp_izleme_simule : Gerçek bir izleme sunucusunu (ping/SNMP) taklit eder.
--     Aktif ve çevrimdışı tüm cihazlar için rastgele bir ölçüm ekler.
--     p_ariza_olasiligi (0-1) cihazın erişilemez çıkma olasılığıdır.
--     Eklenen ölçümler tetikleyiciler sayesinde alarm üretir.
-- ---------------------------------------------------------------------
CREATE OR REPLACE PROCEDURE sp_izleme_simule(p_ariza_olasiligi NUMERIC DEFAULT 0.1)
LANGUAGE plpgsql SET search_path = ag, public AS $$
DECLARE
    r RECORD;
    v_erisilebilir BOOLEAN;
BEGIN
    FOR r IN SELECT cihaz_id FROM cihaz WHERE durum IN ('Aktif','Çevrimdışı') LOOP
        v_erisilebilir := random() >= p_ariza_olasiligi;
        INSERT INTO izleme_kaydi (cihaz_id, erisilebilir, gecikme_ms, cpu_yuzde, bellek_yuzde)
        VALUES (r.cihaz_id, v_erisilebilir,
                CASE WHEN v_erisilebilir THEN round((1 + random() * random() * 260)::NUMERIC, 2) END,
                CASE WHEN v_erisilebilir THEN round((5 + random() * random() * 95)::NUMERIC, 2) END,
                CASE WHEN v_erisilebilir THEN round((20 + random() * 78)::NUMERIC, 2) END);
    END LOOP;
END;
$$;

-- ################ 03_tetikleyiciler.sql ################
-- =====================================================================
--  03_tetikleyiciler.sql : Tetikleyiciler (trigger) ve tetikleyici fonksiyonları
-- =====================================================================
SET search_path TO ag;

-- ---------------------------------------------------------------------
-- T1) trg_izleme_degerlendir  (AFTER INSERT ON izleme_kaydi)
--     Yeni ölçüm geldiğinde:
--       * cihazın son_gorulme ve durum (Aktif/Çevrimdışı) alanını günceller
--         (Bakımda veya Hurda olan cihazlara dokunmaz),
--       * erişilemezlik, yüksek CPU/bellek/gecikme durumunda alarm açar
--         (aynı türde açık alarm varsa tekrar açmaz),
--       * cihaz yeniden erişilebilir olunca açık "Erişilemiyor" alarmını kapatır.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION tf_izleme_degerlendir() RETURNS TRIGGER
LANGUAGE plpgsql SET search_path = ag, public AS $$
DECLARE
    v_host VARCHAR;
BEGIN
    SELECT hostname INTO v_host FROM cihaz WHERE cihaz_id = NEW.cihaz_id;

    IF NEW.erisilebilir THEN
        UPDATE cihaz SET son_gorulme = NEW.olcum_zamani,
                         durum = CASE WHEN durum = 'Çevrimdışı' THEN 'Aktif' ELSE durum END
         WHERE cihaz_id = NEW.cihaz_id;

        UPDATE alarm SET durum = 'Çözüldü', cozum_notu = 'Cihaz yeniden erişilebilir (otomatik).'
         WHERE cihaz_id = NEW.cihaz_id AND durum = 'Açık' AND alarm_turu = 'Erişilemiyor';
    ELSE
        UPDATE cihaz SET durum = 'Çevrimdışı'
         WHERE cihaz_id = NEW.cihaz_id AND durum = 'Aktif';

        INSERT INTO alarm (cihaz_id, seviye, alarm_turu, mesaj)
        SELECT NEW.cihaz_id, 'Kritik', 'Erişilemiyor', v_host || ' cihazına ulaşılamıyor (ping yanıtı yok).'
        WHERE NOT EXISTS (SELECT 1 FROM alarm WHERE cihaz_id = NEW.cihaz_id
                            AND durum = 'Açık' AND alarm_turu = 'Erişilemiyor');
    END IF;

    IF NEW.cpu_yuzde >= 90 THEN
        INSERT INTO alarm (cihaz_id, seviye, alarm_turu, mesaj)
        SELECT NEW.cihaz_id, 'Uyarı', 'Yüksek CPU', v_host || ' CPU kullanımı %' || NEW.cpu_yuzde
        WHERE NOT EXISTS (SELECT 1 FROM alarm WHERE cihaz_id = NEW.cihaz_id
                            AND durum = 'Açık' AND alarm_turu = 'Yüksek CPU');
    END IF;

    IF NEW.bellek_yuzde >= 95 THEN
        INSERT INTO alarm (cihaz_id, seviye, alarm_turu, mesaj)
        SELECT NEW.cihaz_id, 'Uyarı', 'Yüksek Bellek', v_host || ' bellek kullanımı %' || NEW.bellek_yuzde
        WHERE NOT EXISTS (SELECT 1 FROM alarm WHERE cihaz_id = NEW.cihaz_id
                            AND durum = 'Açık' AND alarm_turu = 'Yüksek Bellek');
    END IF;

    IF NEW.gecikme_ms >= 200 THEN
        INSERT INTO alarm (cihaz_id, seviye, alarm_turu, mesaj)
        SELECT NEW.cihaz_id, 'Bilgi', 'Yüksek Gecikme', v_host || ' gecikme ' || NEW.gecikme_ms || ' ms'
        WHERE NOT EXISTS (SELECT 1 FROM alarm WHERE cihaz_id = NEW.cihaz_id
                            AND durum = 'Açık' AND alarm_turu = 'Yüksek Gecikme');
    END IF;

    RETURN NULL;   -- AFTER tetikleyicisinde dönüş değeri kullanılmaz
END;
$$;

CREATE TRIGGER trg_izleme_degerlendir
AFTER INSERT ON izleme_kaydi
FOR EACH ROW EXECUTE FUNCTION tf_izleme_degerlendir();

-- ---------------------------------------------------------------------
-- T2) trg_ip_atama_kontrol  (BEFORE INSERT OR UPDATE ON ip_atama)
--     * IP adresi seçilen alt ağın içinde olmalıdır,
--     * ağ adresi, yayın (broadcast) adresi ve ağ geçidi atanamaz,
--     * IP, alt ağın maske uzunluğuyla normalize edilir (10.0.1.5 -> 10.0.1.5/24).
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION tf_ip_atama_kontrol() RETURNS TRIGGER
LANGUAGE plpgsql SET search_path = ag, public AS $$
DECLARE
    v_ag CIDR;
    v_gw INET;
BEGIN
    SELECT ag_adresi, ag_gecidi INTO v_ag, v_gw FROM alt_ag WHERE alt_ag_id = NEW.alt_ag_id;

    IF NOT (set_masklen(NEW.ip_adresi, 32) <<= v_ag) THEN
        RAISE EXCEPTION '% adresi % alt ağına ait değil.', host(NEW.ip_adresi), v_ag;
    END IF;

    IF masklen(v_ag) < 31 AND (host(NEW.ip_adresi) = host(network(v_ag))
                              OR host(NEW.ip_adresi) = host(broadcast(v_ag))) THEN
        RAISE EXCEPTION '% ağ veya yayın adresidir, cihaza atanamaz.', host(NEW.ip_adresi);
    END IF;

    IF v_gw IS NOT NULL AND host(NEW.ip_adresi) = host(v_gw) THEN
        RAISE EXCEPTION '% bu alt ağın ağ geçidi adresidir.', host(v_gw);
    END IF;

    NEW.ip_adresi := set_masklen(NEW.ip_adresi, masklen(v_ag));
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_ip_atama_kontrol
BEFORE INSERT OR UPDATE ON ip_atama
FOR EACH ROW EXECUTE FUNCTION tf_ip_atama_kontrol();

-- ---------------------------------------------------------------------
-- T3) trg_kabin_kapasite  (BEFORE INSERT OR UPDATE OF kabin_id, model_id, durum ON cihaz)
--     Bir kabine konan cihazların toplam unit (U) yüksekliği kabinin
--     kapasitesini aşamaz (Hurda cihazlar kabinde yer tutmaz).
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION tf_kabin_kapasite() RETURNS TRIGGER
LANGUAGE plpgsql SET search_path = ag, public AS $$
DECLARE
    v_kapasite  SMALLINT;
    v_dolu      INTEGER;
    v_yeni      SMALLINT;
BEGIN
    IF NEW.kabin_id IS NULL OR NEW.durum = 'Hurda' THEN
        RETURN NEW;
    END IF;

    SELECT unit_sayisi INTO v_kapasite FROM kabin WHERE kabin_id = NEW.kabin_id;
    SELECT unit_yuksekligi INTO v_yeni FROM cihaz_modeli WHERE model_id = NEW.model_id;

    SELECT coalesce(sum(m.unit_yuksekligi), 0) INTO v_dolu
      FROM cihaz c JOIN cihaz_modeli m ON m.model_id = c.model_id
     WHERE c.kabin_id = NEW.kabin_id
       AND c.cihaz_id <> coalesce(NEW.cihaz_id, -1)
       AND c.durum <> 'Hurda';

    IF v_dolu + v_yeni > v_kapasite THEN
        RAISE EXCEPTION 'Kabin kapasitesi yetersiz: % U dolu, % U gerekiyor, kapasite % U.',
                        v_dolu, v_yeni, v_kapasite;
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_kabin_kapasite
BEFORE INSERT OR UPDATE OF kabin_id, model_id, durum ON cihaz
FOR EACH ROW EXECUTE FUNCTION tf_kabin_kapasite();

-- ---------------------------------------------------------------------
-- T4) trg_cihaz_denetim  (AFTER INSERT OR UPDATE OR DELETE ON cihaz)
--     Cihaz tablosundaki her değişikliği degisiklik_log tablosuna yazar.
--     Güncellemede yalnızca değişen sütunlar kaydedilir; yalnızca
--     son_gorulme değiştiyse (izleme kaydı) log yazılmaz.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION tf_cihaz_denetim() RETURNS TRIGGER
LANGUAGE plpgsql SET search_path = ag, public AS $$
DECLARE
    v_eski JSONB;
    v_yeni JSONB;
BEGIN
    IF TG_OP = 'INSERT' THEN
        INSERT INTO degisiklik_log (cihaz_id, hostname, islem, yeni_deger)
        VALUES (NEW.cihaz_id, NEW.hostname, 'EKLEME', to_jsonb(NEW)::TEXT);
        RETURN NEW;

    ELSIF TG_OP = 'UPDATE' THEN
        -- sadece değişen anahtarları al
        SELECT jsonb_object_agg(o.key, o.value), jsonb_object_agg(o.key, n.value)
          INTO v_eski, v_yeni
          FROM jsonb_each(to_jsonb(OLD)) o
          JOIN jsonb_each(to_jsonb(NEW)) n ON n.key = o.key
         WHERE o.value IS DISTINCT FROM n.value
           AND o.key <> 'son_gorulme';

        IF v_yeni IS NOT NULL THEN
            INSERT INTO degisiklik_log (cihaz_id, hostname, islem, eski_deger, yeni_deger)
            VALUES (NEW.cihaz_id, NEW.hostname, 'GÜNCELLEME', v_eski::TEXT, v_yeni::TEXT);
        END IF;
        RETURN NEW;

    ELSE
        INSERT INTO degisiklik_log (cihaz_id, hostname, islem, eski_deger)
        VALUES (OLD.cihaz_id, OLD.hostname, 'SİLME', to_jsonb(OLD)::TEXT);
        RETURN OLD;
    END IF;
END;
$$;

CREATE TRIGGER trg_cihaz_denetim
AFTER INSERT OR UPDATE OR DELETE ON cihaz
FOR EACH ROW EXECUTE FUNCTION tf_cihaz_denetim();

-- ---------------------------------------------------------------------
-- T5) trg_alarm_durum  (BEFORE UPDATE ON alarm)
--     * Alarm "Çözüldü" yapılınca cozulme_zamani otomatik doldurulur,
--     * Çözülmüş bir alarm yeniden "Açık" yapılamaz.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION tf_alarm_durum() RETURNS TRIGGER
LANGUAGE plpgsql SET search_path = ag, public AS $$
BEGIN
    IF OLD.durum = 'Çözüldü' AND NEW.durum = 'Açık' THEN
        RAISE EXCEPTION 'Çözülmüş alarm (%) yeniden açılamaz; yeni alarm oluşturun.', OLD.alarm_id;
    END IF;

    IF OLD.durum = 'Açık' AND NEW.durum = 'Çözüldü' THEN
        NEW.cozulme_zamani := now();
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_alarm_durum
BEFORE UPDATE ON alarm
FOR EACH ROW EXECUTE FUNCTION tf_alarm_durum();

-- ---------------------------------------------------------------------
-- T6) trg_bakim_cihaz_durum  (AFTER INSERT OR UPDATE OR DELETE ON bakim_kaydi)
--     Bitiş zamanı olmayan (devam eden) bakım açılınca cihaz "Bakımda" olur;
--     bakım bitince veya silinince ve başka devam eden bakımı yoksa "Aktif" olur.
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION tf_bakim_cihaz_durum() RETURNS TRIGGER
LANGUAGE plpgsql SET search_path = ag, public AS $$
DECLARE
    v_cihaz_id INTEGER;
BEGIN
    v_cihaz_id := CASE WHEN TG_OP = 'DELETE' THEN OLD.cihaz_id ELSE NEW.cihaz_id END;

    IF TG_OP <> 'DELETE' AND NEW.bitis IS NULL THEN
        UPDATE cihaz SET durum = 'Bakımda'
         WHERE cihaz_id = v_cihaz_id AND durum <> 'Hurda';
    ELSIF NOT EXISTS (SELECT 1 FROM bakim_kaydi
                       WHERE cihaz_id = v_cihaz_id AND bitis IS NULL) THEN
        UPDATE cihaz SET durum = 'Aktif'
         WHERE cihaz_id = v_cihaz_id AND durum = 'Bakımda';
    END IF;
    RETURN NULL;
END;
$$;

CREATE TRIGGER trg_bakim_cihaz_durum
AFTER INSERT OR UPDATE OR DELETE ON bakim_kaydi
FOR EACH ROW EXECUTE FUNCTION tf_bakim_cihaz_durum();

-- ---------------------------------------------------------------------
-- T7) trg_alt_tip_kontrol_*  (BEFORE INSERT OR UPDATE ON router, switch_cihaz,
--     firewall, erisim_noktasi)
--     Kalıtım bütünlüğü: alt tabloya eklenen cihazın üst tablodaki
--     cihaz_tipi değeri o alt tabloya uygun olmalıdır. Böylece örneğin bir
--     Switch, router tablosuna kaydedilemez (ayrık kalıtım).
-- ---------------------------------------------------------------------
CREATE OR REPLACE FUNCTION tf_alt_tip_kontrol() RETURNS TRIGGER
LANGUAGE plpgsql SET search_path = ag, public AS $$
DECLARE
    v_beklenen CHAR(1);
    v_gercek   CHAR(1);
BEGIN
    v_beklenen := CASE TG_TABLE_NAME
                      WHEN 'router'         THEN 'R'
                      WHEN 'switch_cihaz'   THEN 'S'
                      WHEN 'firewall'       THEN 'F'
                      WHEN 'erisim_noktasi' THEN 'A'
                  END;
    SELECT cihaz_tipi INTO v_gercek FROM cihaz WHERE cihaz_id = NEW.cihaz_id;

    IF v_gercek IS DISTINCT FROM v_beklenen THEN
        RAISE EXCEPTION 'Cihaz % tipi "%" olduğu için % tablosuna eklenemez.',
                        NEW.cihaz_id, v_gercek, TG_TABLE_NAME;
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_alt_tip_kontrol_router   BEFORE INSERT OR UPDATE ON router
    FOR EACH ROW EXECUTE FUNCTION tf_alt_tip_kontrol();
CREATE TRIGGER trg_alt_tip_kontrol_switch   BEFORE INSERT OR UPDATE ON switch_cihaz
    FOR EACH ROW EXECUTE FUNCTION tf_alt_tip_kontrol();
CREATE TRIGGER trg_alt_tip_kontrol_firewall BEFORE INSERT OR UPDATE ON firewall
    FOR EACH ROW EXECUTE FUNCTION tf_alt_tip_kontrol();
CREATE TRIGGER trg_alt_tip_kontrol_ap       BEFORE INSERT OR UPDATE ON erisim_noktasi
    FOR EACH ROW EXECUTE FUNCTION tf_alt_tip_kontrol();

-- ################ 04_ornek_veri.sql ################
-- =====================================================================
--  04_ornek_veri.sql : Örnek veriler
-- =====================================================================
SET search_path TO ag;

INSERT INTO lokasyon (lokasyon_adi, il, adres) VALUES
 ('Merkez Kampüs - Bilgi İşlem', 'Sakarya',  'Esentepe Kampüsü, Serdivan'),
 ('Mühendislik Fakültesi',       'Sakarya',  'Esentepe Kampüsü M Blok'),
 ('İstanbul Şube Ofisi',         'İstanbul', 'Maslak, Sarıyer'),
 ('Felaket Kurtarma Merkezi',    'Ankara',   'ODTÜ Teknokent');

INSERT INTO kabin (lokasyon_id, kabin_adi, unit_sayisi) VALUES
 (1, 'RACK-A1', 42), (1, 'RACK-A2', 42), (2, 'RACK-M1', 24),
 (3, 'RACK-IST1', 24), (4, 'RACK-DR1', 42), (2, 'DUVAR-M2', 4);

INSERT INTO uretici (uretici_adi, destek_eposta) VALUES
 ('Cisco', 'tac@cisco.example'), ('Juniper', 'support@juniper.example'),
 ('Fortinet', 'support@fortinet.example'), ('Aruba', 'support@aruba.example'),
 ('MikroTik', 'support@mikrotik.example');

INSERT INTO cihaz_modeli (uretici_id, model_adi, unit_yuksekligi, port_sayisi) VALUES
 (1, 'ISR 4331',          2, 3),    -- 1 router
 (2, 'MX204',             1, 8),    -- 2 router
 (1, 'Catalyst 9300-48P', 1, 52),   -- 3 switch
 (1, 'Catalyst 9200-24T', 1, 28),   -- 4 switch
 (5, 'CRS326-24G',        1, 26),   -- 5 switch
 (3, 'FortiGate 100F',    1, 22),   -- 6 firewall
 (3, 'FortiGate 60F',     0, 10),   -- 7 firewall (masaüstü)
 (4, 'AP-515',            0, 2),    -- 8 AP (tavana monte)
 (4, 'AP-635',            0, 2);    -- 9 AP

INSERT INTO personel (ad, soyad, eposta, telefon, unvan) VALUES
 ('Gökçe', 'Çiçek',  'gokce.cicek@agenvanter.local', '05550000001', 'Ağ Yöneticisi'),
 ('Mert',  'Yılmaz', 'mert.yilmaz@agenvanter.local', '05550000002', 'Ağ Mühendisi'),
 ('Elif',  'Kaya',   'elif.kaya@agenvanter.local',   '05550000003', 'Güvenlik Uzmanı'),
 ('Can',   'Demir',  'can.demir@agenvanter.local',   '05550000004', 'Ağ Teknisyeni');

INSERT INTO vlan (vlan_no, vlan_adi, aciklama) VALUES
 (10,  'YONETIM',  'Ağ cihazları yönetim ağı'),
 (20,  'PERSONEL', 'Personel bilgisayarları'),
 (30,  'MISAFIR',  'Misafir Wi-Fi'),
 (40,  'SUNUCU',   'Sunucu ağı'),
 (99,  'DMZ',      'Dışa açık servisler');

INSERT INTO alt_ag (ag_adresi, vlan_id, lokasyon_id, ag_gecidi, aciklama) VALUES
 ('10.10.10.0/24', 1, 1, '10.10.10.1', 'Merkez yönetim ağı'),
 ('10.10.20.0/23', 2, 1, '10.10.20.1', 'Merkez personel'),
 ('10.10.30.0/24', 3, 2, '10.10.30.1', 'Mühendislik misafir Wi-Fi'),
 ('10.10.40.0/26', 4, 1, '10.10.40.1', 'Sunucu ağı'),
 ('172.16.99.0/28', 5, 1, '172.16.99.1', 'DMZ'),
 ('10.20.10.0/27', 1, 3, '10.20.10.1', 'İstanbul yönetim'),
 ('10.30.10.0/29', 1, 4, '10.30.10.1', 'DR yönetim');

-- ---- Cihazlar: kalıtım nedeniyle sp_cihaz_ekle yordamıyla eklenir ----
-- (hostname, tip, model, kabin, sorumlu, seri, yönetim ip, firmware, satın alma, özellik1, özellik2)
CALL sp_cihaz_ekle('core-rtr-01',  'R', 2, 1, 2, 'JN1001AA', '10.10.10.2',  '22.4R1',   '2023-02-10', 'BGP',  '65010');
CALL sp_cihaz_ekle('edge-rtr-01',  'R', 1, 1, 2, 'FDO2201X', '10.10.10.3',  '17.9.4',   '2022-09-01', 'OSPF', NULL);
CALL sp_cihaz_ekle('ist-rtr-01',   'R', 1, 4, 2, 'FDO2202Y', '10.20.10.2',  '17.9.4',   '2023-05-15', 'OSPF', NULL);
CALL sp_cihaz_ekle('dr-rtr-01',    'R', 2, 5, 2, 'JN1002BB', '10.30.10.2',  '22.4R1',   '2024-01-20', 'BGP',  '65020');
CALL sp_cihaz_ekle('core-sw-01',   'S', 3, 1, 2, 'FOC2301A', '10.10.10.10', '17.12.1',  '2023-02-10', '3', 'true');
CALL sp_cihaz_ekle('core-sw-02',   'S', 3, 2, 2, 'FOC2301B', '10.10.10.11', '17.12.1',  '2023-02-10', '3', 'true');
CALL sp_cihaz_ekle('muh-sw-01',    'S', 4, 3, 4, 'FOC2402C', '10.10.10.20', '17.9.3',   '2022-03-11', '2', 'false');
CALL sp_cihaz_ekle('muh-sw-02',    'S', 5, 6, 4, 'MT7A3F21', '10.10.10.21', '7.14',     '2024-06-02', '2', 'false');
CALL sp_cihaz_ekle('ist-sw-01',    'S', 4, 4, 4, 'FOC2402D', '10.20.10.10', '17.9.3',   '2023-05-15', '2', 'true');
CALL sp_cihaz_ekle('srv-sw-01',    'S', 3, 2, 2, 'FOC2301E', '10.10.10.12', '17.12.1',  '2023-02-10', '3', 'false');
CALL sp_cihaz_ekle('fw-01',        'F', 6, 1, 3, 'FG100F01', '10.10.10.5',  '7.4.3',    '2023-02-10', '412', 'true');
CALL sp_cihaz_ekle('fw-02',        'F', 6, 2, 3, 'FG100F02', '10.10.10.6',  '7.4.3',    '2023-02-10', '412', 'true');
CALL sp_cihaz_ekle('ist-fw-01',    'F', 7, 4, 3, 'FG60F001', '10.20.10.5',  '7.2.8',    '2023-05-15', '86',  'true');
CALL sp_cihaz_ekle('muh-ap-01',    'A', 8, NULL, 4, 'CNH5K001', '10.10.10.50', '8.11.2', '2024-06-02', '2.4/5 GHz', '3');
CALL sp_cihaz_ekle('muh-ap-02',    'A', 8, NULL, 4, 'CNH5K002', '10.10.10.51', '8.11.2', '2024-06-02', '2.4/5 GHz', '3');
CALL sp_cihaz_ekle('muh-ap-03',    'A', 9, NULL, 4, 'CNJ6E003', '10.10.10.52', '10.5.1', '2025-03-10', '6 GHz',     '2');
CALL sp_cihaz_ekle('ist-ap-01',    'A', 8, NULL, 4, 'CNH5K004', '10.20.10.50', '8.11.2', '2023-05-15', '2.4/5 GHz', '2');

-- Arayüzler
INSERT INTO arayuz (cihaz_id, arayuz_adi, hiz_mbps, mac_adresi) VALUES
 (1,  'et-0/0/0',          100000, '00:1a:2b:00:01:00'),
 (1,  'et-0/0/1',          100000, '00:1a:2b:00:01:01'),
 (2,  'Gi0/0/0',             1000, '00:1a:2b:00:02:00'),
 (2,  'Gi0/0/1',             1000, '00:1a:2b:00:02:01'),
 (5,  'Te1/1/1',            10000, '00:1a:2b:00:05:01'),
 (5,  'Te1/1/2',            10000, '00:1a:2b:00:05:02'),
 (5,  'Gi1/0/1',             1000, '00:1a:2b:00:05:11'),
 (6,  'Te1/1/1',            10000, '00:1a:2b:00:06:01'),
 (6,  'Te1/1/2',            10000, '00:1a:2b:00:06:02'),
 (7,  'Gi1/0/24',            1000, '00:1a:2b:00:07:18'),
 (7,  'Gi1/0/1',             1000, '00:1a:2b:00:07:01'),
 (11, 'port1',               1000, '00:1a:2b:00:0b:01'),
 (11, 'port2',               1000, '00:1a:2b:00:0b:02'),
 (14, 'eth0',                1000, '00:1a:2b:00:0e:00'),
 (10, 'Gi1/0/1',             1000, '00:1a:2b:00:0a:01');

-- Bağlantılar (topoloji)
INSERT INTO baglanti (arayuz_a_id, arayuz_b_id, kablo_tipi) VALUES
 (1, 5,  'Fiber SM'),   -- core-rtr-01 et-0/0/0  <-> core-sw-01 Te1/1/1
 (2, 8,  'Fiber SM'),   -- core-rtr-01 et-0/0/1  <-> core-sw-02 Te1/1/1
 (6, 9,  'DAC'),        -- core-sw-01 Te1/1/2   <-> core-sw-02 Te1/1/2
 (7, 10, 'Fiber MM'),   -- core-sw-01 Gi1/0/1   <-> muh-sw-01 Gi1/0/24
 (11, 14, 'Cat6'),      -- muh-sw-01 Gi1/0/1    <-> muh-ap-01 eth0
 (3, 12, 'Cat6a');      -- edge-rtr-01 Gi0/0/0 <-> fw-01 port1

-- IP atamaları (tetikleyici alt ağ kontrolü yapar)
INSERT INTO ip_atama (alt_ag_id, arayuz_id, ip_adresi, aciklama) VALUES
 (1, 1,  '10.10.10.100', 'core-rtr-01 uplink'),
 (1, 5,  '10.10.10.101', 'core-sw-01 L3'),
 (2, 7,  '10.10.20.2',   'Personel SVI'),
 (3, 14, '10.10.30.10',  'AP yönetim'),
 (4, 15, '10.10.40.2',   'Sunucu SVI'),
 (4, NULL,'10.10.40.10', 'Dosya sunucusu (rezerve)'),
 (4, NULL,'10.10.40.11', 'Veritabanı sunucusu (rezerve)'),
 (5, 12, '172.16.99.2',  'fw-01 DMZ arayüzü'),
 (5, NULL,'172.16.99.10','Web sunucusu'),
 (7, NULL,'10.30.10.3',  'DR yedek'),
 (7, NULL,'10.30.10.4',  'DR depolama');

INSERT INTO cihaz_vlan (cihaz_id, vlan_id) VALUES
 (5,1),(5,2),(5,3),(5,4),(6,1),(6,2),(6,4),(7,1),(7,2),(7,3),(8,1),(8,3),(9,1),(9,2),(10,1),(10,4);

-- Geçmiş izleme kayıtları: son 24 saat, her cihaz için saatte bir ölçüm
INSERT INTO izleme_kaydi (cihaz_id, olcum_zamani, erisilebilir, gecikme_ms, cpu_yuzde, bellek_yuzde)
SELECT c.cihaz_id,
       now() - (s * interval '1 hour'),
       NOT (c.hostname = 'ist-ap-01' AND s BETWEEN 3 AND 6),
       round((2 + random() * 40)::NUMERIC, 2),
       round((5 + random() * 60)::NUMERIC, 2),
       round((30 + random() * 50)::NUMERIC, 2)
FROM cihaz c CROSS JOIN generate_series(24, 1, -1) s
ORDER BY s DESC, c.cihaz_id;

-- Şu anki durumu üreten son ölçümler (tetikleyiciler alarm üretecek)
INSERT INTO izleme_kaydi (cihaz_id, erisilebilir, gecikme_ms, cpu_yuzde, bellek_yuzde) VALUES
 (3,  FALSE, NULL, NULL, NULL),     -- ist-rtr-01 erişilemiyor  -> Kritik alarm
 (7,  TRUE,  12.4, 96.5, 71.0),     -- muh-sw-01 CPU yüksek     -> Uyarı
 (13, TRUE, 245.0, 35.0, 52.0);     -- ist-fw-01 gecikme yüksek -> Bilgi

-- Bakım kayıtları (tetikleyici cihaz durumunu günceller)
INSERT INTO bakim_kaydi (cihaz_id, personel_id, bakim_turu, baslangic, bitis, aciklama) VALUES
 (11, 3, 'Firmware Güncelleme', now() - interval '20 days', now() - interval '20 days' + interval '2 hours', 'FortiOS 7.4.3 sürümüne yükseltildi'),
 (7,  4, 'Temizlik',            now() - interval '10 days', now() - interval '10 days' + interval '1 hour',  'Fan ve filtre temizliği'),
 (16, 4, 'Donanım Değişimi',    now() - interval '2 hours', NULL,                                          'Arızalı PoE enjektör değişiyor');

-- Örnek çözülmüş alarm
INSERT INTO alarm (cihaz_id, seviye, alarm_turu, mesaj, olusma_zamani)
VALUES (2, 'Uyarı', 'Yüksek CPU', 'edge-rtr-01 CPU kullanımı %93', now() - interval '3 days');
CALL sp_alarm_coz(currval('alarm_alarm_id_seq')::INTEGER, 2, 'BGP tablosu filtrelendi, CPU normale döndü.');

SET search_path TO ag, public;
