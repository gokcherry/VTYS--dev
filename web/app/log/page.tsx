import Link from "next/link";
import { sql } from "@/lib/db";
import { Arama, Baslik, Bos, tarih, tekil } from "@/components/ui";

export default async function Log({ searchParams }: { searchParams: Arama }) {
  const sp = await searchParams;
  const islemF = tekil(sp.islem);
  const q = tekil(sp.q);
  const loglar = await sql(
    `SELECT l.*, EXISTS (SELECT 1 FROM ag.cihaz c WHERE c.cihaz_id = l.cihaz_id) AS var_mi
       FROM ag.degisiklik_log l
      WHERE ($1 = '' OR l.islem = $1) AND ($2 = '' OR l.hostname ILIKE '%' || $2 || '%')
      ORDER BY l.zaman DESC LIMIT 200`, [islemF, q]);

  return (
    <>
      <Baslik baslik="Değişiklik Günlüğü" aciklama="Cihaz kayıtlarındaki tüm ekleme, güncelleme ve silme işlemlerinin denetim geçmişi" />
      <form className="mb-4 flex gap-2">
        <select name="islem" defaultValue={islemF} className="girdi w-44">
          <option value="">Tüm işlemler</option>{["EKLEME", "GÜNCELLEME", "SİLME"].map((i) => <option key={i}>{i}</option>)}
        </select>
        <input name="q" defaultValue={q} placeholder="hostname" className="girdi max-w-xs" />
        <button className="btn-ikincil">Süz</button>
      </form>
      <div className="kart overflow-hidden">
        {loglar.length === 0 ? <Bos /> : (
          <table className="tablo">
            <thead><tr><th>Zaman</th><th>Cihaz</th><th>İşlem</th><th>Eski değer</th><th>Yeni değer</th><th>DB kullanıcısı</th></tr></thead>
            <tbody>
              {loglar.map((l) => (
                <tr key={l.log_id}>
                  <td className="whitespace-nowrap text-xs">{tarih(l.zaman)}</td>
                  <td>{l.var_mi ? <Link href={`/cihazlar/${l.cihaz_id}`} className="link mono">{l.hostname}</Link> : <span className="mono text-slate-400 line-through">{l.hostname}</span>}</td>
                  <td className="text-xs font-semibold">{l.islem}</td>
                  <td className="mono max-w-xs truncate text-xs text-slate-500" title={l.eski_deger ?? ""}>{l.eski_deger ?? "-"}</td>
                  <td className="mono max-w-xs truncate text-xs" title={l.yeni_deger ?? ""}>{l.yeni_deger ?? "-"}</td>
                  <td className="text-xs text-slate-400">{l.db_kullanici}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>
    </>
  );
}
