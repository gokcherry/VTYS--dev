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
