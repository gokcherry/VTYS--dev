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
