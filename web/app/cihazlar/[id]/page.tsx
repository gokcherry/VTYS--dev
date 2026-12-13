import Link from "next/link";
import { notFound } from "next/navigation";
import { sql, sqlOne } from "@/lib/db";
import OnayButon from "@/components/OnayButon";
import { Arama, Baslik, Bildirim, Bos, GeriLink, Rozet, tarih, tekil, tipAdi } from "@/components/ui";
import {
  arayuzDurum, arayuzEkle, arayuzSil, baglantiEkle, baglantiSil, cihazSil, vlanCikar, vlanEkle,
} from "../actions";

export default async function CihazDetay({ params, searchParams }: {
  params: Promise<{ id: string }>; searchParams: Arama;
}) {
  const { id } = await params;
  const sp = await searchParams;

  const c = await sqlOne(
    `SELECT c.*, host(c.yonetim_ip) AS ip, u.uretici_adi, m.model_adi, m.unit_yuksekligi, m.port_sayisi,
            k.kabin_adi, l.lokasyon_adi, p.ad || ' ' || p.soyad AS sorumlu,
            r.yonlendirme_protokolu, r.bgp_as_no, s.katman, s.poe_destegi,
            f.kural_sayisi, f.vpn_destegi, e.frekans_bandi, e.ssid_sayisi,
            ag.fn_cihaz_erisilebilirlik(c.cihaz_id, 24)  AS uptime_24,
            ag.fn_cihaz_erisilebilirlik(c.cihaz_id, 168) AS uptime_7g
       FROM ag.cihaz c
       JOIN ag.cihaz_modeli m USING (model_id)
       JOIN ag.uretici u USING (uretici_id)
       LEFT JOIN ag.kabin k USING (kabin_id)
       LEFT JOIN ag.lokasyon l ON l.lokasyon_id = k.lokasyon_id
       LEFT JOIN ag.personel p ON p.personel_id = c.sorumlu_id
       LEFT JOIN ag.router r         ON r.cihaz_id = c.cihaz_id
       LEFT JOIN ag.switch_cihaz s   ON s.cihaz_id = c.cihaz_id
       LEFT JOIN ag.firewall f       ON f.cihaz_id = c.cihaz_id
       LEFT JOIN ag.erisim_noktasi e ON e.cihaz_id = c.cihaz_id
      WHERE c.cihaz_id = $1`, [id]);
  if (!c) notFound();

  const [arayuzler, bosArayuzler, vlanlar, tumVlanlar, olcumler, alarmlar, bakimlar, loglar] = await Promise.all([
    sql(
      `SELECT a.*, ARRAY(SELECT host(i.ip_adresi) || '/' || masklen(i.ip_adresi) FROM ag.ip_atama i WHERE i.arayuz_id = a.arayuz_id) AS ipler,
              b.baglanti_id, b.kablo_tipi, kc.cihaz_id AS karsi_cihaz_id, kc.hostname AS karsi_host, ka.arayuz_adi AS karsi_arayuz
         FROM ag.arayuz a
         LEFT JOIN ag.baglanti b ON a.arayuz_id IN (b.arayuz_a_id, b.arayuz_b_id)
         LEFT JOIN ag.arayuz ka ON ka.arayuz_id = CASE WHEN b.arayuz_a_id = a.arayuz_id THEN b.arayuz_b_id ELSE b.arayuz_a_id END
         LEFT JOIN ag.cihaz kc ON kc.cihaz_id = ka.cihaz_id
        WHERE a.cihaz_id = $1 ORDER BY a.arayuz_adi`, [id]),
    // başka cihazlarda, henüz bağlantısı olmayan arayüzler
    sql(
      `SELECT a.arayuz_id, c.hostname || ' ' || a.arayuz_adi AS ad
         FROM ag.arayuz a JOIN ag.cihaz c USING (cihaz_id)
        WHERE a.cihaz_id <> $1
          AND NOT EXISTS (SELECT 1 FROM ag.baglanti b WHERE a.arayuz_id IN (b.arayuz_a_id, b.arayuz_b_id))
        ORDER BY 2`, [id]),
    sql(`SELECT v.* FROM ag.cihaz_vlan cv JOIN ag.vlan v USING (vlan_id) WHERE cv.cihaz_id = $1 ORDER BY v.vlan_no`, [id]),
    sql(`SELECT * FROM ag.vlan ORDER BY vlan_no`),
    sql(`SELECT * FROM ag.izleme_kaydi WHERE cihaz_id = $1 ORDER BY olcum_zamani DESC LIMIT 8`, [id]),
    sql(`SELECT * FROM ag.alarm WHERE cihaz_id = $1 ORDER BY olusma_zamani DESC LIMIT 8`, [id]),
    sql(`SELECT b.*, p.ad || ' ' || p.soyad AS personel FROM ag.bakim_kaydi b JOIN ag.personel p USING (personel_id)
          WHERE b.cihaz_id = $1 ORDER BY b.baslangic DESC LIMIT 5`, [id]),
    sql(`SELECT * FROM ag.degisiklik_log WHERE cihaz_id = $1 ORDER BY zaman DESC LIMIT 6`, [id]),
  ]);

  const bagliOlmayan = arayuzler.filter((a) => !a.baglanti_id);
  const altTip: [string, string][] =
    c.cihaz_tipi === "R" ? [["Protokol", c.yonlendirme_protokolu], ["BGP AS", c.bgp_as_no ?? "-"]]
    : c.cihaz_tipi === "S" ? [["Katman", `L${c.katman}`], ["PoE", c.poe_destegi ? "Var" : "Yok"]]
    : c.cihaz_tipi === "F" ? [["Kural sayısı", c.kural_sayisi], ["VPN", c.vpn_destegi ? "Var" : "Yok"]]
    : [["Frekans", c.frekans_bandi], ["SSID sayısı", c.ssid_sayisi]];

  return (
    <>
      <GeriLink href="/cihazlar">Cihazlar</GeriLink>
      <Baslik baslik={c.hostname} aciklama={`${c.uretici_adi} ${c.model_adi} · Seri: ${c.seri_no}`}>
        <Link href={`/cihazlar/${id}/duzenle`} className="btn-ikincil">Düzenle</Link>
        <form action={cihazSil}>
          <input type="hidden" name="cihaz_id" value={id} />
          <OnayButon className="btn-tehlike" mesaj="Cihaz ve tüm arayüz/IP/ölçüm kayıtları silinecek. Emin misiniz?">Sil</OnayButon>
        </form>
      </Baslik>
      <Bildirim ok={tekil(sp.ok)} hata={tekil(sp.hata)} />

      <div className="grid items-start gap-4 lg:grid-cols-4">
        <div className="kart p-5 lg:col-span-2">
          <dl className="grid grid-cols-2 gap-x-6 gap-y-3 text-sm">
            <Bilgi k="Tip"><Rozet deger={tipAdi[c.cihaz_tipi]} /></Bilgi>
            <Bilgi k="Durum"><Rozet deger={c.durum} /></Bilgi>
            <Bilgi k="Yönetim IP"><span className="mono">{c.ip ?? "-"}</span></Bilgi>
            <Bilgi k="Firmware">{c.firmware_surumu ?? "-"}</Bilgi>
            <Bilgi k="Konum">{c.lokasyon_adi ? `${c.lokasyon_adi} / ${c.kabin_adi}` : "Kabin dışı"}</Bilgi>
            <Bilgi k="Yükseklik / Port">{c.unit_yuksekligi}U · {c.port_sayisi} port</Bilgi>
            <Bilgi k="Sorumlu">{c.sorumlu ?? "-"}</Bilgi>
            <Bilgi k="Satın alma">{tarih(c.satin_alma_tarihi, false)}</Bilgi>
            {altTip.map(([k, v]) => <Bilgi key={k} k={k}>{v}</Bilgi>)}
          </dl>
        </div>
        <UptimeKart baslik="Erişilebilirlik (24 saat)" deger={c.uptime_24} />
        <UptimeKart baslik="Erişilebilirlik (7 gün)" deger={c.uptime_7g} />
      </div>

      {/* Arayüzler */}
      <div className="kart mt-6">
        <div className="kart-baslik">Arayüzler ve Bağlantılar</div>
        {arayuzler.length === 0 ? <Bos mesaj="Henüz arayüz yok." /> : (
          <table className="tablo">
            <thead><tr><th>Arayüz</th><th>Hız</th><th>MAC</th><th>IP</th><th>Bağlı olduğu</th><th>Durum</th><th></th></tr></thead>
            <tbody>
              {arayuzler.map((a) => (
                <tr key={a.arayuz_id}>
                  <td className="mono font-medium">{a.arayuz_adi}</td>
                  <td>{a.hiz_mbps >= 1000 ? `${a.hiz_mbps / 1000} Gbps` : `${a.hiz_mbps} Mbps`}</td>
                  <td className="mono text-slate-500">{a.mac_adresi ?? "-"}</td>
                  <td className="mono">{a.ipler.length ? a.ipler.join(", ") : "-"}</td>
                  <td>
                    {a.baglanti_id ? (
                      <span className="flex items-center gap-2">
                        <Link href={`/cihazlar/${a.karsi_cihaz_id}`} className="link mono">{a.karsi_host}</Link>
                        <span className="mono text-slate-500">{a.karsi_arayuz}</span>
                        <span className="text-xs text-slate-400">({a.kablo_tipi})</span>
                        <form action={baglantiSil}>
                          <input type="hidden" name="cihaz_id" value={id} />
                          <input type="hidden" name="baglanti_id" value={a.baglanti_id} />
                          <OnayButon className="text-xs text-rose-500 hover:underline" mesaj="Bağlantı silinsin mi?">kopar</OnayButon>
                        </form>
                      </span>
                    ) : <span className="text-slate-400">-</span>}
                  </td>
                  <td>
                    <form action={arayuzDurum}>
                      <input type="hidden" name="cihaz_id" value={id} />
                      <input type="hidden" name="arayuz_id" value={a.arayuz_id} />
                      <button className={`text-xs font-medium ${a.acik_mi ? "text-emerald-600" : "text-slate-400"}`}>
                        {a.acik_mi ? "● açık" : "○ kapalı"}
                      </button>
                    </form>
                  </td>
                  <td className="text-right">
                    <form action={arayuzSil}>
                      <input type="hidden" name="cihaz_id" value={id} />
                      <input type="hidden" name="arayuz_id" value={a.arayuz_id} />
                      <OnayButon>Sil</OnayButon>
                    </form>
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
        <div className="grid gap-4 border-t border-slate-100 p-4 lg:grid-cols-2">
          <form action={arayuzEkle} className="flex flex-wrap items-end gap-2">
            <input type="hidden" name="cihaz_id" value={id} />
            <div className="w-32"><label className="etiket">Arayüz adı</label><input name="arayuz_adi" required placeholder="Gi1/0/2" className="girdi" /></div>
            <div className="w-24"><label className="etiket">Hız (Mbps)</label><input name="hiz_mbps" type="number" defaultValue={1000} className="girdi" /></div>
            <div className="w-40"><label className="etiket">MAC</label><input name="mac_adresi" placeholder="00:11:22:33:44:55" className="girdi" /></div>
            <button className="btn-ikincil">+ Arayüz</button>
          </form>
          {bagliOlmayan.length > 0 && bosArayuzler.length > 0 && (
            <form action={baglantiEkle} className="flex flex-wrap items-end gap-2">
              <input type="hidden" name="cihaz_id" value={id} />
              <div className="w-28"><label className="etiket">Bu cihazdan</label>
                <select name="arayuz_a_id" className="girdi">{bagliOlmayan.map((a) => <option key={a.arayuz_id} value={a.arayuz_id}>{a.arayuz_adi}</option>)}</select></div>
              <div className="w-48"><label className="etiket">Karşı arayüz</label>
                <select name="arayuz_b_id" className="girdi">{bosArayuzler.map((a) => <option key={a.arayuz_id} value={a.arayuz_id}>{a.ad}</option>)}</select></div>
              <div className="w-28"><label className="etiket">Kablo</label>
                <select name="kablo_tipi" className="girdi">{["Cat5e", "Cat6", "Cat6a", "Fiber SM", "Fiber MM", "DAC"].map((k) => <option key={k}>{k}</option>)}</select></div>
              <button className="btn-ikincil">+ Bağla</button>
            </form>
          )}
        </div>
      </div>

      <div className="mt-6 grid gap-6 lg:grid-cols-2">
        {/* VLAN'lar */}
        <div className="kart">
          <div className="kart-baslik">VLAN&apos;lar</div>
          <div className="flex flex-wrap gap-2 p-4">
            {vlanlar.length === 0 && <span className="text-sm text-slate-400">Tanımlı VLAN yok.</span>}
            {vlanlar.map((v) => (
              <form key={v.vlan_id} action={vlanCikar} className="inline-flex items-center gap-1 rounded-full bg-slate-100 py-1 pl-3 pr-1.5 text-xs">
                <input type="hidden" name="cihaz_id" value={id} />
                <input type="hidden" name="vlan_id" value={v.vlan_id} />
                <b>{v.vlan_no}</b> {v.vlan_adi}
                <button className="ml-1 rounded-full px-1 text-slate-400 hover:bg-slate-200 hover:text-rose-600" title="Çıkar">×</button>
              </form>
            ))}
          </div>
          <form action={vlanEkle} className="flex gap-2 border-t border-slate-100 p-4">
            <input type="hidden" name="cihaz_id" value={id} />
            <select name="vlan_id" className="girdi">
              {tumVlanlar.filter((v) => !vlanlar.some((x) => x.vlan_id === v.vlan_id)).map((v) => (
                <option key={v.vlan_id} value={v.vlan_id}>{v.vlan_no} - {v.vlan_adi}</option>
              ))}
            </select>
            <button className="btn-ikincil whitespace-nowrap">+ VLAN</button>
          </form>
        </div>

        {/* Son ölçümler */}
        <div className="kart">
          <div className="kart-baslik">Son Ölçümler</div>
          {olcumler.length === 0 ? <Bos mesaj="Ölçüm yok." /> : (
            <table className="tablo">
              <thead><tr><th>Zaman</th><th>Erişim</th><th>Gecikme</th><th>CPU</th><th>Bellek</th></tr></thead>
              <tbody>
                {olcumler.map((o) => (
                  <tr key={o.kayit_id}>
                    <td className="text-xs">{tarih(o.olcum_zamani)}</td>
                    <td>{o.erisilebilir ? <span className="text-emerald-600">●</span> : <span className="text-rose-600">● yok</span>}</td>
                    <td>{o.gecikme_ms ?? "-"} {o.gecikme_ms && "ms"}</td>
                    <td>{o.cpu_yuzde != null ? `%${o.cpu_yuzde}` : "-"}</td>
                    <td>{o.bellek_yuzde != null ? `%${o.bellek_yuzde}` : "-"}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </div>

        {/* Alarmlar */}
        <div className="kart">
          <div className="kart-baslik">Alarmlar</div>
          {alarmlar.length === 0 ? <Bos mesaj="Alarm yok." /> : (
            <ul className="divide-y divide-slate-100">
              {alarmlar.map((a) => (
                <li key={a.alarm_id} className="flex items-center gap-2 px-5 py-2.5 text-sm">
                  <Rozet deger={a.seviye} /><span className="flex-1">{a.mesaj}</span><Rozet deger={a.durum} />
                </li>
              ))}
            </ul>
          )}
        </div>

        {/* Bakım */}
        <div className="kart">
          <div className="kart-baslik flex justify-between">Bakım Kayıtları <Link href={`/bakim?cihaz=${id}`} className="link text-xs">Bakım ekle →</Link></div>
          {bakimlar.length === 0 ? <Bos mesaj="Bakım kaydı yok." /> : (
            <ul className="divide-y divide-slate-100">
              {bakimlar.map((b) => (
                <li key={b.bakim_id} className="px-5 py-2.5 text-sm">
                  <div className="flex justify-between"><b>{b.bakim_turu}</b><span className="text-xs text-slate-400">{tarih(b.baslangic)}</span></div>
                  <div className="text-slate-500">{b.aciklama} · {b.personel} {!b.bitis && <Rozet deger="Bakımda" />}</div>
                </li>
              ))}
            </ul>
          )}
        </div>
      </div>

      <div className="kart mt-6">
        <div className="kart-baslik">Değişiklik Günlüğü</div>
        {loglar.length === 0 ? <Bos /> : (
          <table className="tablo">
            <thead><tr><th>Zaman</th><th>İşlem</th><th>Eski</th><th>Yeni</th></tr></thead>
            <tbody>
              {loglar.map((l) => (
                <tr key={l.log_id}>
                  <td className="whitespace-nowrap text-xs">{tarih(l.zaman)}</td>
                  <td>{l.islem}</td>
                  <td className="mono max-w-xs truncate text-xs text-slate-500">{l.eski_deger ?? "-"}</td>
                  <td className="mono max-w-xs truncate text-xs">{l.yeni_deger ?? "-"}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>
    </>
  );
}

function Bilgi({ k, children }: { k: string; children: React.ReactNode }) {
  return (<div><dt className="text-xs text-slate-400">{k}</dt><dd className="mt-0.5 text-slate-800">{children}</dd></div>);
}

function UptimeKart({ baslik, deger }: { baslik: string; deger: string | null }) {
  const n = deger == null ? null : Number(deger);
  const renk = n == null ? "text-slate-400" : n >= 99 ? "text-emerald-600" : n >= 90 ? "text-amber-600" : "text-rose-600";
  return (
    <div className="kart p-5">
      <div className="text-xs font-medium text-slate-500">{baslik}</div>
      <div className={`mt-2 text-3xl font-semibold ${renk}`}>{n == null ? "-" : `%${n}`}</div>
      <div className="mt-1 text-xs text-slate-400">Ölçüm kayıtlarına göre</div>
    </div>
  );
}
