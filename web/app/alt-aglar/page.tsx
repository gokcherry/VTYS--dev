import Link from "next/link";
import { sql, sqlOne } from "@/lib/db";
import OnayButon from "@/components/OnayButon";
import { Arama, Baslik, Bildirim, Bos, tekil } from "@/components/ui";
import { altAgKaydet, altAgSil } from "./actions";

export default async function AltAglar({ searchParams }: { searchParams: Arama }) {
  const sp = await searchParams;
  const duzenleId = tekil(sp.duzenle);
  const q = tekil(sp.q);
  // İşlev: fn_alt_ag_doluluk (doluluk yüzdesi hesaplar)
  const liste = await sql(
    `SELECT * FROM ag.fn_alt_ag_doluluk()
      WHERE $1 = '' OR ag_adresi LIKE $1 || '%' OR aciklama ILIKE '%' || $1 || '%' OR lokasyon_adi ILIKE '%' || $1 || '%'`, [q]);
  const [vlanlar, lokasyonlar] = await Promise.all([
    sql("SELECT vlan_id, vlan_no, vlan_adi FROM ag.vlan ORDER BY vlan_no"),
    sql("SELECT lokasyon_id, lokasyon_adi FROM ag.lokasyon ORDER BY lokasyon_adi"),
  ]);
  const d = duzenleId
    ? await sqlOne("SELECT alt_ag_id, ag_adresi::text, vlan_id, lokasyon_id, host(ag_gecidi) AS ag_gecidi, aciklama FROM ag.alt_ag WHERE alt_ag_id=$1", [duzenleId])
    : undefined;

  return (
    <>
      <Baslik baslik="Alt Ağlar ve IP Yönetimi" aciklama="IPv4 alt ağları, VLAN eşleşmeleri ve IP doluluk oranları" />
      <Bildirim ok={tekil(sp.ok)} hata={tekil(sp.hata)} />

      <form action={altAgKaydet} className="kart mb-6 p-5">
        <div className="mb-3 text-sm font-semibold text-slate-700">{d ? `Alt ağı düzenle: ${d.ag_adresi}` : "Yeni alt ağ"}</div>
        {d && <input type="hidden" name="alt_ag_id" value={d.alt_ag_id} />}
        <div className="grid gap-3 md:grid-cols-6">
          <div><label className="etiket">Ağ adresi (CIDR) *</label><input name="ag_adresi" required defaultValue={d?.ag_adresi} placeholder="10.10.50.0/24" className="girdi mono" /></div>
          <div><label className="etiket">Ağ geçidi</label><input name="ag_gecidi" defaultValue={d?.ag_gecidi ?? ""} placeholder="10.10.50.1" className="girdi mono" /></div>
          <div><label className="etiket">VLAN</label>
            <select name="vlan_id" defaultValue={d?.vlan_id ?? ""} className="girdi"><option value="">-</option>
              {vlanlar.map((v) => <option key={v.vlan_id} value={v.vlan_id}>{v.vlan_no} {v.vlan_adi}</option>)}</select></div>
          <div><label className="etiket">Lokasyon</label>
            <select name="lokasyon_id" defaultValue={d?.lokasyon_id ?? ""} className="girdi"><option value="">-</option>
              {lokasyonlar.map((l) => <option key={l.lokasyon_id} value={l.lokasyon_id}>{l.lokasyon_adi}</option>)}</select></div>
          <div><label className="etiket">Açıklama</label><input name="aciklama" defaultValue={d?.aciklama ?? ""} className="girdi" /></div>
          <div className="flex items-end gap-2">
            <button className="btn-ana flex-1">{d ? "Kaydet" : "Ekle"}</button>
            {d && <Link href="/alt-aglar" className="btn-ikincil">İptal</Link>}
          </div>
        </div>
      </form>

      <form className="mb-3 flex gap-2">
        <input name="q" defaultValue={q} placeholder="Ağ adresi, açıklama veya lokasyon ara" className="girdi max-w-sm" />
        <button className="btn-ikincil">Ara</button>
      </form>

      <div className="kart overflow-hidden">
        {liste.length === 0 ? <Bos /> : (
          <table className="tablo">
            <thead><tr><th>Alt ağ</th><th>VLAN</th><th>Lokasyon</th><th>Ağ geçidi</th><th className="w-64">Doluluk</th><th>Açıklama</th><th></th></tr></thead>
            <tbody>
              {liste.map((a) => (
                <tr key={a.alt_ag_id}>
                  <td><Link href={`/alt-aglar/${a.alt_ag_id}`} className="link mono">{a.ag_adresi}</Link></td>
                  <td>{a.vlan_no ? `${a.vlan_no} · ${a.vlan_adi}` : "-"}</td>
                  <td className="text-slate-500">{a.lokasyon_adi ?? "-"}</td>
                  <td className="mono">{a.ag_gecidi ?? "-"}</td>
                  <td>
                    <div className="flex items-center gap-2">
                      <div className="h-2 flex-1 overflow-hidden rounded-full bg-slate-100">
                        <div className={`h-full ${Number(a.doluluk_yuzde) > 80 ? "bg-[#dd6b78]" : Number(a.doluluk_yuzde) > 50 ? "bg-[#e2a04f]" : "bg-[#5c92db]"}`}
                          style={{ width: `${Math.max(Number(a.doluluk_yuzde), 1)}%` }} />
                      </div>
                      <span className="w-24 text-right text-xs text-slate-500">{a.kullanilan_ip}/{a.toplam_ip} (%{a.doluluk_yuzde})</span>
                    </div>
                  </td>
                  <td className="text-slate-500">{a.aciklama}</td>
                  <td className="whitespace-nowrap text-right">
                    <Link href={`/alt-aglar?duzenle=${a.alt_ag_id}`} className="btn-ikincil btn-kucuk mr-1">Düzenle</Link>
                    <form action={altAgSil} className="inline">
                      <input type="hidden" name="alt_ag_id" value={a.alt_ag_id} />
                      <OnayButon mesaj="Alt ağ ve içindeki tüm IP atamaları silinecek. Emin misiniz?">Sil</OnayButon>
                    </form>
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
