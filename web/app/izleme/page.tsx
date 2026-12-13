import Link from "next/link";
import { sql } from "@/lib/db";
import { al, islem } from "@/lib/actions";
import { Arama, Baslik, Bildirim, Bos, tarih, tekil } from "@/components/ui";

// Elle ölçüm ekleme: trg_izleme_degerlendir tetikleyicisi cihaz durumunu günceller / alarm açar
async function olcumEkle(fd: FormData) {
  "use server";
  await islem("/izleme", "Ölçüm kaydedildi. Eşik aşıldıysa tetikleyici alarm açtı.", () =>
    sql(`INSERT INTO ag.izleme_kaydi (cihaz_id, erisilebilir, gecikme_ms, cpu_yuzde, bellek_yuzde) VALUES ($1,$2,$3,$4,$5)`, [
      al(fd, "cihaz_id"), fd.get("erisilebilir") === "1",
      fd.get("erisilebilir") === "1" ? al(fd, "gecikme_ms") : null,
      fd.get("erisilebilir") === "1" ? al(fd, "cpu_yuzde") : null,
      fd.get("erisilebilir") === "1" ? al(fd, "bellek_yuzde") : null,
    ]));
}

// Saklı yordam: sp_izleme_simule
async function simule(fd: FormData) {
  "use server";
  const olasilik = Number(al(fd, "olasilik") ?? 10) / 100;
  await islem("/izleme", "Simülasyon turu tamamlandı (sp_izleme_simule).", () =>
    sql("CALL ag.sp_izleme_simule($1)", [olasilik]));
}

async function olcumSil(fd: FormData) {
  "use server";
  await islem("/izleme", "Ölçüm silindi.", () => sql("DELETE FROM ag.izleme_kaydi WHERE kayit_id=$1", [al(fd, "kayit_id")]));
}

export default async function Izleme({ searchParams }: { searchParams: Arama }) {
  const sp = await searchParams;
  const cihazFiltre = tekil(sp.cihaz);
  const [cihazlar, olcumler] = await Promise.all([
    sql("SELECT cihaz_id, hostname, durum FROM ag.cihaz ORDER BY hostname"),
    sql(`SELECT k.*, c.hostname FROM ag.izleme_kaydi k JOIN ag.cihaz c USING (cihaz_id)
          WHERE ($1 = '' OR k.cihaz_id::text = $1)
          ORDER BY k.olcum_zamani DESC LIMIT 60`, [cihazFiltre]),
  ]);

  return (
    <>
      <Baslik baslik="İzleme" aciklama="Cihazlardan toplanan ping ve SNMP ölçümleri; eşik aşımlarında otomatik alarm üretilir." />
      <Bildirim ok={tekil(sp.ok)} hata={tekil(sp.hata)} />

      <div className="mb-6 grid gap-6 lg:grid-cols-3">
        <form action={olcumEkle} className="kart p-5 lg:col-span-2">
          <div className="mb-3 text-sm font-semibold text-slate-700">Elle ölçüm gir</div>
          <div className="grid gap-3 md:grid-cols-5">
            <div className="md:col-span-2"><label className="etiket">Cihaz</label>
              <select name="cihaz_id" className="girdi">{cihazlar.map((c) => <option key={c.cihaz_id} value={c.cihaz_id}>{c.hostname} ({c.durum})</option>)}</select></div>
            <div><label className="etiket">Erişilebilir</label>
              <select name="erisilebilir" className="girdi"><option value="1">Evet</option><option value="0">Hayır</option></select></div>
            <div><label className="etiket">Gecikme (ms)</label><input name="gecikme_ms" type="number" step="0.01" defaultValue="5" className="girdi" /></div>
            <div><label className="etiket">CPU %</label><input name="cpu_yuzde" type="number" step="0.01" defaultValue="30" className="girdi" /></div>
            <div><label className="etiket">Bellek %</label><input name="bellek_yuzde" type="number" step="0.01" defaultValue="50" className="girdi" /></div>
          </div>
          <p className="mt-3 text-xs text-slate-400">Eşikler: erişilemez → Kritik, CPU ≥ 90 → Uyarı, Bellek ≥ 95 → Uyarı, Gecikme ≥ 200 ms → Bilgi</p>
          <button className="btn-ana mt-3">Kaydet</button>
        </form>
        <form action={simule} className="kart p-5">
          <div className="mb-3 text-sm font-semibold text-slate-700">Otomatik İzleme Turu</div>
          <p className="mb-3 text-sm text-slate-500">Aktif ve çevrimdışı tüm cihazlar için anlık ölçüm turu çalıştırır.</p>
          <label className="etiket">Arıza olasılığı (%)</label>
          <input name="olasilik" type="number" min="0" max="100" defaultValue="10" className="girdi mb-3" />
          <button className="btn-ana w-full">Turu Çalıştır</button>
        </form>
      </div>

      <form className="mb-3 flex gap-2">
        <select name="cihaz" defaultValue={cihazFiltre} className="girdi max-w-xs">
          <option value="">Tüm cihazlar</option>
          {cihazlar.map((c) => <option key={c.cihaz_id} value={c.cihaz_id}>{c.hostname}</option>)}
        </select>
        <button className="btn-ikincil">Süz</button>
      </form>

      <div className="kart overflow-hidden">
        {olcumler.length === 0 ? <Bos /> : (
          <table className="tablo">
            <thead><tr><th>Zaman</th><th>Cihaz</th><th>Erişim</th><th>Gecikme</th><th>CPU</th><th>Bellek</th><th></th></tr></thead>
            <tbody>
              {olcumler.map((o) => (
                <tr key={o.kayit_id}>
                  <td className="text-xs">{tarih(o.olcum_zamani)}</td>
                  <td><Link href={`/cihazlar/${o.cihaz_id}`} className="link mono">{o.hostname}</Link></td>
                  <td>{o.erisilebilir ? <span className="text-emerald-600">● erişilebilir</span> : <span className="text-rose-600">● erişilemiyor</span>}</td>
                  <td className={Number(o.gecikme_ms) >= 200 ? "font-medium text-amber-600" : ""}>{o.gecikme_ms != null ? `${o.gecikme_ms} ms` : "-"}</td>
                  <td className={Number(o.cpu_yuzde) >= 90 ? "font-medium text-rose-600" : ""}>{o.cpu_yuzde != null ? `%${o.cpu_yuzde}` : "-"}</td>
                  <td className={Number(o.bellek_yuzde) >= 95 ? "font-medium text-rose-600" : ""}>{o.bellek_yuzde != null ? `%${o.bellek_yuzde}` : "-"}</td>
                  <td className="text-right">
                    <form action={olcumSil}><input type="hidden" name="kayit_id" value={o.kayit_id} />
                      <button className="text-xs text-slate-400 hover:text-rose-600">sil</button></form>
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
