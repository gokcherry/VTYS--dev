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
