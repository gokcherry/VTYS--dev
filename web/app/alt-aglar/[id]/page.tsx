import Link from "next/link";
import { notFound } from "next/navigation";
import { sql, sqlOne } from "@/lib/db";
import OnayButon from "@/components/OnayButon";
import { Arama, Baslik, Bildirim, Bos, GeriLink, tarih, tekil } from "@/components/ui";
import { ipAta, ipGuncelle, ipSil } from "../actions";

export default async function AltAgDetay({ params, searchParams }: {
  params: Promise<{ id: string }>; searchParams: Arama;
}) {
  const { id } = await params;
  const sp = await searchParams;
  const duzenle = tekil(sp.duzenle);

  const a = await sqlOne("SELECT * FROM ag.fn_alt_ag_doluluk() WHERE alt_ag_id = $1", [id]);
  if (!a) notFound();

  const [ipler, arayuzler, bos] = await Promise.all([
    sql(
      `SELECT i.ip_atama_id, host(i.ip_adresi) AS ip, i.aciklama, i.atama_tarihi, i.arayuz_id,
              ar.arayuz_adi, c.hostname, c.cihaz_id
         FROM ag.ip_atama i
         LEFT JOIN ag.arayuz ar USING (arayuz_id)
         LEFT JOIN ag.cihaz c ON c.cihaz_id = ar.cihaz_id
        WHERE i.alt_ag_id = $1 ORDER BY i.ip_adresi`, [id]),
    sql(`SELECT a.arayuz_id, c.hostname || ' ' || a.arayuz_adi AS ad FROM ag.arayuz a JOIN ag.cihaz c USING (cihaz_id) ORDER BY 2`),
    // İşlev: fn_bos_ip_bul -> formu ilk boş IP ile doldurur
    sqlOne<{ ip: string | null }>("SELECT host(ag.fn_bos_ip_bul($1)) AS ip", [id]),
  ]);

  return (
    <>
      <GeriLink href="/alt-aglar">Alt ağlar</GeriLink>
      <Baslik baslik={a.ag_adresi} aciklama={`${a.aciklama ?? ""} · VLAN ${a.vlan_no ?? "-"} · Ağ geçidi ${a.ag_gecidi ?? "-"}`} />
      <Bildirim ok={tekil(sp.ok)} hata={tekil(sp.hata)} />

      <div className="mb-6 grid gap-4 md:grid-cols-3">
        <div className="kart p-5"><div className="text-xs text-slate-500">Kullanılabilir IP</div><div className="mt-1 text-3xl font-semibold">{a.toplam_ip}</div></div>
        <div className="kart p-5"><div className="text-xs text-slate-500">Kullanılan (ağ geçidi dahil)</div><div className="mt-1 text-3xl font-semibold">{a.kullanilan_ip}</div></div>
        <div className="kart p-5"><div className="text-xs text-slate-500">Doluluk</div><div className="mt-1 text-3xl font-semibold">%{a.doluluk_yuzde}</div></div>
      </div>

      <form action={ipAta} className="kart mb-6 p-5">
        <div className="mb-3 text-sm font-semibold text-slate-700">IP Ataması <span className="font-normal text-slate-400">· ilk boş adres otomatik önerildi</span></div>
        <input type="hidden" name="alt_ag_id" value={id} />
        <div className="grid gap-3 md:grid-cols-4">
          <div><label className="etiket">IP adresi *</label><input name="ip_adresi" required defaultValue={bos?.ip ?? ""} className="girdi mono" /></div>
          <div><label className="etiket">Arayüz (opsiyonel)</label>
            <select name="arayuz_id" className="girdi"><option value="">- rezerve -</option>
              {arayuzler.map((x) => <option key={x.arayuz_id} value={x.arayuz_id}>{x.ad}</option>)}</select></div>
          <div><label className="etiket">Açıklama</label><input name="aciklama" className="girdi" /></div>
          <div className="flex items-end"><button className="btn-ana w-full" disabled={!bos?.ip}>{bos?.ip ? "Ata" : "Alt ağ dolu"}</button></div>
        </div>
      </form>

      <div className="kart overflow-hidden">
        <div className="kart-baslik">Atanmış IP adresleri</div>
        {ipler.length === 0 ? <Bos mesaj="Bu alt ağda atanmış IP yok." /> : (
          <table className="tablo">
            <thead><tr><th>IP</th><th>Cihaz / Arayüz</th><th>Açıklama</th><th>Atama tarihi</th><th></th></tr></thead>
            <tbody>
              {ipler.map((i) => duzenle === String(i.ip_atama_id) ? (
                <tr key={i.ip_atama_id}>
                  <td colSpan={5}>
                    <form action={ipGuncelle} className="flex flex-wrap items-end gap-2">
                      <input type="hidden" name="alt_ag_id" value={id} />
                      <input type="hidden" name="ip_atama_id" value={i.ip_atama_id} />
                      <input name="ip_adresi" defaultValue={i.ip} className="girdi mono w-40" />
                      <select name="arayuz_id" defaultValue={i.arayuz_id ?? ""} className="girdi w-56"><option value="">- rezerve -</option>
                        {arayuzler.map((x) => <option key={x.arayuz_id} value={x.arayuz_id}>{x.ad}</option>)}</select>
                      <input name="aciklama" defaultValue={i.aciklama ?? ""} className="girdi w-56" />
                      <button className="btn-ana btn-kucuk">Kaydet</button>
                      <Link href={`/alt-aglar/${id}`} className="btn-ikincil btn-kucuk">İptal</Link>
                    </form>
                  </td>
                </tr>
              ) : (
                <tr key={i.ip_atama_id}>
                  <td className="mono font-medium">{i.ip}</td>
                  <td>{i.hostname ? <><Link href={`/cihazlar/${i.cihaz_id}`} className="link mono">{i.hostname}</Link> <span className="mono text-slate-500">{i.arayuz_adi}</span></> : <span className="text-slate-400">rezerve</span>}</td>
                  <td className="text-slate-500">{i.aciklama}</td>
                  <td className="text-xs text-slate-500">{tarih(i.atama_tarihi)}</td>
                  <td className="whitespace-nowrap text-right">
                    <Link href={`/alt-aglar/${id}?duzenle=${i.ip_atama_id}`} className="btn-ikincil btn-kucuk mr-1">Düzenle</Link>
                    <form action={ipSil} className="inline">
                      <input type="hidden" name="alt_ag_id" value={id} />
                      <input type="hidden" name="ip_atama_id" value={i.ip_atama_id} />
                      <OnayButon mesaj="IP serbest bırakılsın mı?">Sil</OnayButon>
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
