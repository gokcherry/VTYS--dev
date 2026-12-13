import Link from "next/link";
import { sql } from "@/lib/db";
import { Arama, Baslik, Bildirim, Bos, Rozet, tarih, tekil } from "@/components/ui";

export default async function Cihazlar({ searchParams }: { searchParams: Arama }) {
  const sp = await searchParams;
  const q = tekil(sp.q);
  const tip = tekil(sp.tip);
  // ARAMA: fn_cihaz_ara işlevi
  const cihazlar = await sql("SELECT * FROM ag.fn_cihaz_ara($1, $2)", [q, tip || null]);

  return (
    <>
      <Baslik baslik="Cihazlar" aciklama="Router, switch, firewall ve erişim noktalarının merkezi envanteri">
        <Link href="/cihazlar/yeni" className="btn-ana">+ Yeni Cihaz</Link>
      </Baslik>
      <Bildirim ok={tekil(sp.ok)} hata={tekil(sp.hata)} />

      <form className="kart mb-5 flex flex-wrap items-end gap-3 p-4">
        <div className="min-w-64 flex-1">
          <label className="etiket">Ara (hostname, seri no, IP, model, üretici, lokasyon)</label>
          <input name="q" defaultValue={q} placeholder="ör. core, 10.10.10, Cisco, İstanbul" className="girdi" />
        </div>
        <div className="w-48">
          <label className="etiket">Tip</label>
          <select name="tip" defaultValue={tip} className="girdi">
            <option value="">Tümü</option>
            <option value="R">Router</option><option value="S">Switch</option>
            <option value="F">Firewall</option><option value="A">Erişim Noktası</option>
          </select>
        </div>
        <button className="btn-ana">Ara</button>
        {(q || tip) && <Link href="/cihazlar" className="btn-ikincil">Temizle</Link>}
      </form>

      <div className="kart overflow-hidden">
        {cihazlar.length === 0 ? <Bos /> : (
          <table className="tablo">
            <thead><tr>
              <th>Hostname</th><th>Tip</th><th>Model</th><th>Lokasyon / Kabin</th>
              <th>Yönetim IP</th><th>Durum</th><th>Son görülme</th>
            </tr></thead>
            <tbody>
              {cihazlar.map((c) => (
                <tr key={c.cihaz_id}>
                  <td><Link href={`/cihazlar/${c.cihaz_id}`} className="link mono">{c.hostname}</Link></td>
                  <td><Rozet deger={c.tip_adi} /></td>
                  <td>{c.uretici_adi} {c.model_adi}</td>
                  <td className="text-slate-500">{c.lokasyon_adi ? `${c.lokasyon_adi} / ${c.kabin_adi}` : "-"}</td>
                  <td className="mono">{c.yonetim_ip ?? "-"}</td>
                  <td><Rozet deger={c.durum} /></td>
                  <td className="text-xs text-slate-500">{tarih(c.son_gorulme)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </div>
      <p className="mt-3 text-xs text-slate-400">{cihazlar.length} cihaz listelendi.</p>
    </>
  );
}
