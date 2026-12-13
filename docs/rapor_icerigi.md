# AğEnvanter: Rapor İçeriği (Taslak)

Bu dosya Rapor.pdf için hazırlanmış içeriği, ödevde istenen sırayla verir. Kapak sayfasına öğrenci numarası, ad, soyad ve e-posta bilgilerini senin eklemen gerekiyor.

---

## a) Uygulamanın kısa tanıtımı ve iş kuralları

**AğEnvanter**, bir kurumun (ör. üniversite kampüsü ve şubeleri) ağ altyapısını yönetmek için geliştirilmiş web tabanlı bir envanter ve izleme sistemidir. Sistem şu bilgileri tutar:

- ağ cihazlarının hangi lokasyonda ve hangi kabinde durduğu,
- cihazların modeli, üreticisi ve sorumlu personeli,
- cihazların arayüzleri ve aralarındaki kablo bağlantıları (topoloji),
- VLAN'lar, IP alt ağları ve IP adresi atamaları.

Cihazlardan toplanan ölçümler (erişilebilirlik, gecikme, CPU ve bellek) kaydedilir. Bir eşik aşıldığında veritabanı tetikleyicisi otomatik olarak alarm üretir. Ağ ekibi alarmları çözer ve cihazlara yaptığı bakımları sisteme işler. Cihaz tablosundaki her değişiklik denetim amacıyla günlüğe yazılır.

### İş kuralları

**Lokasyon ve kabin**
1. Bir lokasyonda sıfır veya daha fazla kabin bulunabilir. Her kabin tam olarak bir lokasyona aittir.
2. Kabin adı aynı lokasyon içinde tekrar edemez. Kabin kapasitesi 1 ile 60 unit (U) arasındadır.
3. Bir kabindeki cihazların toplam yüksekliği kabin kapasitesini aşamaz.

**Üretici, model ve cihaz**
4. Bir üreticinin birden çok modeli olabilir. Her model tek bir üreticiye aittir.
5. Her cihaz tam olarak bir modele aittir. Bir modelden birden çok cihaz olabilir.
6. Bir cihaz en fazla bir kabine yerleştirilir. Tavana monte erişim noktaları gibi cihazlar kabin dışında olabilir.
7. Her cihazın en fazla bir sorumlu personeli vardır. Bir personel birden çok cihazdan sorumlu olabilir.
8. Hostname, seri numarası ve yönetim IP adresi benzersizdir.
9. Cihaz durumu *Aktif*, *Çevrimdışı*, *Bakımda* veya *Hurda* değerlerinden biridir.

**Kalıtım**
10. Her cihaz tam olarak bir alt tipe aittir: Router, Switch, Firewall veya Erişim Noktası. Kalıtım ayrık (disjoint) ve tamdır (total).
11. Router için yönlendirme protokolü ve BGP AS numarası tutulur. Switch için katman (L2/L3) ve PoE desteği tutulur. Firewall için kural sayısı ve VPN desteği tutulur. Erişim noktası için frekans bandı ve SSID sayısı tutulur.

**Arayüz ve bağlantı**
12. Bir cihazın sıfır veya daha fazla arayüzü olabilir. Arayüz adı aynı cihazda tekrar edemez.
13. Bir bağlantı (kablo) iki farklı arayüzü birbirine bağlar. Bir arayüz en fazla bir bağlantıda yer alabilir.

**VLAN, alt ağ ve IP**
14. Bir cihazda birden çok VLAN tanımlı olabilir. Bir VLAN birden çok cihazda bulunabilir (çoka çok ilişki).
15. Bir alt ağ en fazla bir VLAN'a ve en fazla bir lokasyona bağlıdır.
16. Alt ağlar birbiriyle çakışamaz.
17. Bir IP adresi tek bir alt ağa aittir ve sistem genelinde benzersizdir. IP bir arayüze atanabilir ya da rezerve edilebilir.
18. Ağ adresi, yayın (broadcast) adresi ve ağ geçidi bir cihaza atanamaz. Atanan IP, seçilen alt ağın içinde olmalıdır.

**İzleme, alarm ve bakım**
19. Bir cihaz için zaman içinde çok sayıda ölçüm kaydedilir.
20. Cihaz erişilemez olduğunda *Kritik*, CPU %90 ve üstüne çıktığında ya da bellek %95 ve üstüne çıktığında *Uyarı*, gecikme 200 ms ve üstüne çıktığında *Bilgi* seviyesinde alarm açılır. Aynı türden açık bir alarm varsa yenisi açılmaz.
21. Bir alarm en fazla bir personel tarafından çözülür. Çözülmüş bir alarm yeniden açılamaz.
22. Bir bakım kaydı tek bir cihaza ve onu yapan tek bir personele aittir. Devam eden bakımı olan cihaz *Bakımda* durumuna geçer.
23. Cihaz tablosundaki her ekleme, güncelleme ve silme işlemi değişiklik günlüğüne kaydedilir.

---

## b) Varlık Bağıntı Modeli ve İlişkisel Şema

ER diyagramı `docs/ER_diyagrami.drawio` dosyasındadır. Dosyayı https://app.diagrams.net adresinde *File → Open* ile açabilirsin. Diyagram Crow's Foot gösterimini ve kalıtımı (cihaz → 4 alt tip, "d" = ayrık, çift çizgi = tam katılım) içeriyor. Kutuların yerini istediğin gibi düzenleyip *File → Export as → PNG* ile rapora ekleyebilirsin.

### İlişkisel şema (metinsel gösterim)

Altı çizili alanlar birincil anahtardır, *italik* alanlar yabancı anahtardır.

- **lokasyon** (<u>lokasyon_id</u>, lokasyon_adi, il, adres)
- **kabin** (<u>kabin_id</u>, *lokasyon_id*, kabin_adi, unit_sayisi)
- **uretici** (<u>uretici_id</u>, uretici_adi, destek_eposta)
- **cihaz_modeli** (<u>model_id</u>, *uretici_id*, model_adi, unit_yuksekligi, port_sayisi)
- **personel** (<u>personel_id</u>, ad, soyad, eposta, telefon, unvan)
- **cihaz** (<u>cihaz_id</u>, hostname, cihaz_tipi, *model_id*, *kabin_id*, *sorumlu_id*, seri_no, yonetim_ip, firmware_surumu, durum, satin_alma_tarihi, son_gorulme)
- **router** (<u>*cihaz_id*</u>, yonlendirme_protokolu, bgp_as_no)
- **switch_cihaz** (<u>*cihaz_id*</u>, katman, poe_destegi)
- **firewall** (<u>*cihaz_id*</u>, kural_sayisi, vpn_destegi)
- **erisim_noktasi** (<u>*cihaz_id*</u>, frekans_bandi, ssid_sayisi)
- **arayuz** (<u>arayuz_id</u>, *cihaz_id*, arayuz_adi, hiz_mbps, mac_adresi, acik_mi)
- **baglanti** (<u>baglanti_id</u>, *arayuz_a_id*, *arayuz_b_id*, kablo_tipi)
- **vlan** (<u>vlan_id</u>, vlan_no, vlan_adi, aciklama)
- **cihaz_vlan** (<u>*cihaz_id*, *vlan_id*</u>)
- **alt_ag** (<u>alt_ag_id</u>, ag_adresi, *vlan_id*, *lokasyon_id*, ag_gecidi, aciklama)
- **ip_atama** (<u>ip_atama_id</u>, *alt_ag_id*, *arayuz_id*, ip_adresi, aciklama, atama_tarihi)
- **izleme_kaydi** (<u>kayit_id</u>, *cihaz_id*, olcum_zamani, erisilebilir, gecikme_ms, cpu_yuzde, bellek_yuzde)
- **alarm** (<u>alarm_id</u>, *cihaz_id*, seviye, alarm_turu, mesaj, durum, olusma_zamani, cozulme_zamani, *cozen_personel_id*, cozum_notu)
- **bakim_kaydi** (<u>bakim_id</u>, *cihaz_id*, *personel_id*, bakim_turu, baslangic, bitis, aciklama)
- **degisiklik_log** (<u>log_id</u>, cihaz_id, hostname, islem, eski_deger, yeni_deger, zaman, db_kullanici)

Toplam **20 tablo** var. `degisiklik_log.cihaz_id` bilerek yabancı anahtar yapılmadı: cihaz silindikten sonra da silme kaydı günlükte kalmalı.

---

## c) Veritabanını oluşturan SQL ifadeleri

Bu bölüme `database/tum_kurulum.sql` dosyasının içeriğini (ya da 01–04 dosyalarını sırayla) ekleyebilirsin.

---

## d) Saklı yordamlar / işlevler ve tetikleyiciler

### İşlevler ve saklı yordamlar (tetikleyici fonksiyonları hariç 8 adet)

| # | Ad | Tür | Ne yapar | Uygulamada nerede kullanılıyor |
|---|---|---|---|---|
| 1 | `fn_cihaz_ara(arama, tip)` | İşlev (tablo döndürür) | Hostname, seri no, IP, model, üretici veya lokasyona göre cihaz arar. İsteğe bağlı olarak cihaz tipine göre süzer. | Cihazlar sayfasındaki arama |
| 2 | `fn_alt_ag_doluluk()` | İşlev (tablo döndürür) | Her alt ağın kullanılabilir IP sayısını, kullanılan IP sayısını ve doluluk yüzdesini hesaplar. | Gösterge paneli, Alt Ağlar sayfası |
| 3 | `fn_bos_ip_bul(alt_ag_id)` | İşlev (INET döndürür) | Alt ağdaki ilk boş IP adresini bulur. Ağ geçidini, atanmış IP'leri ve cihaz yönetim IP'lerini atlar. | Alt ağ detayında IP atama formunu doldurur |
| 4 | `fn_cihaz_erisilebilirlik(cihaz_id, saat)` | İşlev (NUMERIC döndürür) | Cihazın son N saatteki erişilebilirlik (uptime) yüzdesini ölçümlerden hesaplar. | Cihaz detayı (24 saat ve 7 gün) |
| 5 | `fn_ag_ozeti()` | İşlev (tablo döndürür) | Toplam, aktif, çevrimdışı ve bakımdaki cihaz sayısını, açık ve kritik alarm sayısını, alt ağ ve IP sayısını, ortalama gecikmeyi tek satırda döndürür. | Gösterge paneli kartları |
| 6 | `sp_cihaz_ekle(...)` | Saklı yordam (INOUT) | Kalıtıma uygun ekleme yapar: `cihaz` üst tablosuna ve tipine göre alt tabloya tek işlemde kayıt açar, yeni `cihaz_id` değerini döndürür. | Yeni cihaz formu |
| 7 | `sp_alarm_coz(alarm_id, personel_id, not)` | Saklı yordam | Açık bir alarmı çözülmüş olarak işaretler, çözen personeli ve notu kaydeder. Alarm yoksa ya da zaten çözülmüşse hata verir. | Alarmlar sayfasındaki "Çöz" butonu |
| 8 | `sp_izleme_simule(ariza_olasiligi)` | Saklı yordam | İzleme sunucusunu taklit eder: aktif ve çevrimdışı tüm cihazlara rastgele ölçüm ekler. Bu ölçümler tetikleyiciyi çalıştırır. | Gösterge paneli ve İzleme sayfasındaki "İzleme turu" butonu |

### Tetikleyiciler (7 adet)

| # | Tetikleyici | Ne zaman | Ne yapar |
|---|---|---|---|
| 1 | `trg_izleme_degerlendir` | `izleme_kaydi` AFTER INSERT | Cihazın son görülme zamanını ve durumunu (Aktif/Çevrimdışı) günceller. Eşik aşıldığında alarm açar, aynı türde açık alarm varsa açmaz. Cihaz yeniden erişilebilir olunca "Erişilemiyor" alarmını otomatik kapatır. |
| 2 | `trg_ip_atama_kontrol` | `ip_atama` BEFORE INSERT/UPDATE | IP adresinin seçilen alt ağın içinde olduğunu, ağ adresi, yayın adresi ya da ağ geçidi olmadığını kontrol eder. IP'yi alt ağın maske uzunluğuyla kaydeder. |
| 3 | `trg_kabin_kapasite` | `cihaz` BEFORE INSERT/UPDATE OF kabin_id, model_id, durum | Kabindeki aktif cihazların toplam unit yüksekliği kapasiteyi aşarsa işlemi reddeder (Hurda cihazlar hariç). |
| 4 | `trg_cihaz_denetim` | `cihaz` AFTER INSERT/UPDATE/DELETE | Her değişikliği `degisiklik_log` tablosuna yazar. Güncellemede yalnızca değişen sütunları JSON olarak saklar. |
| 5 | `trg_alarm_durum` | `alarm` BEFORE UPDATE | Alarm çözüldüğünde çözülme zamanını doldurur. Çözülmüş bir alarmın yeniden açılmasını engeller. |
| 6 | `trg_bakim_cihaz_durum` | `bakim_kaydi` AFTER INSERT/UPDATE/DELETE | Devam eden bakım varsa cihazı *Bakımda* yapar. Bakım bitince veya silinince başka devam eden bakım yoksa cihazı *Aktif* yapar. |
| 7 | `trg_alt_tip_kontrol_*` | `router`, `switch_cihaz`, `firewall`, `erisim_noktasi` BEFORE INSERT/UPDATE | Kalıtım bütünlüğünü korur: alt tabloya eklenen cihazın `cihaz_tipi` değeri o alt tipe uymalıdır. Örneğin bir switch, router tablosuna eklenemez. |

### Diğer veritabanı özellikleri (savunmada bahsedilebilir)

- PostgreSQL'e özgü ağ veri tipleri kullanıldı: `INET`, `CIDR`, `MACADDR`.
- Alt ağların çakışması `EXCLUDE USING gist (ag_adresi inet_ops WITH &&)` kısıtıyla engelleniyor.
- Değer aralıkları için `CHECK` kısıtları var (VLAN 1–4094, CPU 0–100 vb.).
- Silme davranışları için `ON DELETE CASCADE` ve `SET NULL` kullanıldı.
- Sık kullanılan sorgular için indeksler tanımlandı.

---

## e) Ekran görüntüleri

Arama, ekleme, silme ve güncelleme işlemlerinin ekran görüntülerini uygulamayı çalıştırıp kendin almalısın. Önerilen görüntüler:

- **Arama:** Cihazlar sayfasında "Cisco" araması ve Switch filtresi
- **Ekleme:** Yeni cihaz formu (Firewall seçili) ve ekleme sonrası açılan detay sayfası
- **Güncelleme:** Cihaz düzenleme formu ve başarı mesajı
- **Silme:** Cihaz silme onayı ve ardından Değişiklik Günlüğü'ndeki SİLME kaydı
- **Ek olarak:** Tetikleyici hata mesajları (yanlış IP, yeniden açılmaya çalışılan alarm)

## f) Kaynak kodları

Kodu GitHub'a yükleyip bağlantısını rapora ekleyebilirsin.
