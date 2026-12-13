import Link from "next/link";
import { sql } from "@/lib/db";
import { al, islem } from "@/lib/actions";
import OnayButon from "@/components/OnayButon";
import { Arama, Baslik, Bildirim, Bos, Rozet, tarih, tekil } from "@/components/ui";

// Saklı yordam: sp_alarm_coz (trg_alarm_durum çözülme zamanını doldurur)
async function alarmCoz(fd: FormData) {
  "use server";
  await islem("/alarmlar", "Alarm çözüldü (sp_alarm_coz).", () =>
    sql("CALL ag.sp_alarm_coz($1, $2, $3)", [al(fd, "alarm_id"), al(fd, "personel_id"), al(fd, "cozum_notu")]));
}

async function alarmEkle(fd: FormData) {
  "use server";
  await islem("/alarmlar", "Alarm oluşturuldu.", () =>
    sql("INSERT INTO ag.alarm (cihaz_id, seviye, alarm_turu, mesaj) VALUES ($1,$2,'Diğer',$3)",
      [al(fd, "cihaz_id"), al(fd, "seviye"), al(fd, "mesaj")]));
}

// Tetikleyici çözülmüş alarmın yeniden açılmasını engeller; bu buton bunu göstermek içindir
async function alarmYenidenAc(fd: FormData) {
  "use server";
  await islem("/alarmlar?durum=Çözüldü", "Alarm yeniden açıldı.", () =>
    sql("UPDATE ag.alarm SET durum = 'Açık' WHERE alarm_id = $1", [al(fd, "alarm_id")]));
}

async function alarmSil(fd: FormData) {
  "use server";
  await islem("/alarmlar", "Alarm silindi.", () => sql("DELETE FROM ag.alarm WHERE alarm_id=$1", [al(fd, "alarm_id")]));
}

export default async function Alarmlar({ searchParams }: { searchParams: Arama }) {
  const sp = await searchParams;
  const durum = tekil(sp.durum) || "Açık";
  const seviye = tekil(sp.seviye);
  const q = tekil(sp.q);

  const [alarmlar, personeller, cihazlar] = await Promise.all([
    sql(
      `SELECT a.*, c.hostname, p.ad || ' ' || p.soyad AS cozen
         FROM ag.alarm a JOIN ag.cihaz c USING (cihaz_id)
         LEFT JOIN ag.personel p ON p.personel_id = a.cozen_personel_id
        WHERE ($1 = 'Tümü' OR a.durum = $1) AND ($2 = '' OR a.seviye = $2)
          AND ($3 = '' OR c.hostname ILIKE '%' || $3 || '%' OR a.mesaj ILIKE '%' || $3 || '%')
        ORDER BY a.olusma_zamani DESC LIMIT 100`, [durum, seviye, q]),
    sql("SELECT personel_id, ad || ' ' || soyad AS ad FROM ag.personel ORDER BY 2"),
    sql("SELECT cihaz_id, hostname FROM ag.cihaz ORDER BY hostname"),
  ]);

  return (
    <>
      <Baslik baslik="Alarmlar" aciklama="Otomatik üretilen ve elle oluşturulan ağ uyarıları" />
      <Bildirim ok={tekil(sp.ok)} hata={tekil(sp.hata)} />

      <div className="mb-5 flex flex-wrap items-end justify-between gap-4">
        <form className="flex flex-wrap items-end gap-2">
          <div><label className="etiket">Durum</label>
            <select name="durum" defaultValue={durum} className="girdi">{["Açık", "Çözüldü", "Tümü"].map((d) => <option key={d}>{d}</option>)}</select></div>
          <div><label className="etiket">Seviye</label>
            <select name="seviye" defaultValue={seviye} className="girdi"><option value="">Tümü</option>{["Kritik", "Uyarı", "Bilgi"].map((d) => <option key={d}>{d}</option>)}</select></div>
          <div><label className="etiket">Ara</label><input name="q" defaultValue={q} placeholder="hostname / mesaj" className="girdi" /></div>
          <button className="btn-ikincil">Süz</button>
        </form>
        <form action={alarmEkle} className="flex flex-wrap items-end gap-2">
          <div><label className="etiket">Cihaz</label>
            <select name="cihaz_id" className="girdi">{cihazlar.map((c) => <option key={c.cihaz_id} value={c.cihaz_id}>{c.hostname}</option>)}</select></div>
          <div><label className="etiket">Seviye</label>
            <select name="seviye" className="girdi">{["Bilgi", "Uyarı", "Kritik"].map((d) => <option key={d}>{d}</option>)}</select></div>
          <div><label className="etiket">Mesaj</label><input name="mesaj" required className="girdi" /></div>
          <button className="btn-ana">+ Elle alarm</button>
        </form>
      </div>

      <div className="kart overflow-hidden">
        {alarmlar.length === 0 ? <Bos mesaj="Bu filtreye uyan alarm yok." /> : (
          <table className="tablo">
            <thead><tr><th>Seviye</th><th>Cihaz</th><th>Tür / Mesaj</th><th>Oluşma</th><th>Durum</th><th>Çözüm</th></tr></thead>
            <tbody>
              {alarmlar.map((a) => (
                <tr key={a.alarm_id}>
                  <td><Rozet deger={a.seviye} /></td>
                  <td><Link href={`/cihazlar/${a.cihaz_id}`} className="link mono">{a.hostname}</Link></td>
                  <td><div className="text-xs text-slate-400">{a.alarm_turu}</div>{a.mesaj}</td>
                  <td className="whitespace-nowrap text-xs">{tarih(a.olusma_zamani)}</td>
                  <td><Rozet deger={a.durum} /></td>
                  <td className="min-w-80">
                    {a.durum === "Açık" ? (
                      <form action={alarmCoz} className="flex gap-1.5">
                        <input type="hidden" name="alarm_id" value={a.alarm_id} />
                        <select name="personel_id" className="girdi w-36 py-1 text-xs">{personeller.map((p) => <option key={p.personel_id} value={p.personel_id}>{p.ad}</option>)}</select>
                        <input name="cozum_notu" placeholder="Çözüm notu" className="girdi py-1 text-xs" />
                        <button className="btn-ana btn-kucuk">Çöz</button>
                      </form>
                    ) : (
                      <div className="flex items-start justify-between gap-2 text-xs">
                        <div>
                          <div className="text-slate-600">{a.cozum_notu}</div>
                          <div className="text-slate-400">{a.cozen ?? "otomatik"} · {tarih(a.cozulme_zamani)}</div>
                        </div>
                        <div className="flex gap-1">
                          <form action={alarmYenidenAc}><input type="hidden" name="alarm_id" value={a.alarm_id} />
                            <button className="btn-ikincil btn-kucuk" title="Tetikleyici bunu engeller">Yeniden aç</button></form>
                          <form action={alarmSil}><input type="hidden" name="alarm_id" value={a.alarm_id} /><OnayButon>Sil</OnayButon></form>
                        </div>
                      </div>
                    )}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>
    </>
  );
}
