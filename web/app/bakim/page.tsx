import Link from "next/link";
import { sql } from "@/lib/db";
import { al, islem } from "@/lib/actions";
import OnayButon from "@/components/OnayButon";
import { Arama, Baslik, Bildirim, Bos, Rozet, tarih, tekil } from "@/components/ui";

const turler = ["Firmware Güncelleme", "Donanım Değişimi", "Yapılandırma", "Temizlik", "Arıza Giderme"];

// trg_bakim_cihaz_durum: bitişi olmayan bakım cihazı "Bakımda" yapar
async function bakimEkle(fd: FormData) {
  "use server";
  await islem("/bakim", "Bakım kaydı açıldı, cihaz 'Bakımda' durumuna alındı.", () =>
    sql("INSERT INTO ag.bakim_kaydi (cihaz_id, personel_id, bakim_turu, aciklama) VALUES ($1,$2,$3,$4)",
      [al(fd, "cihaz_id"), al(fd, "personel_id"), al(fd, "bakim_turu"), al(fd, "aciklama")]));
}

// bitiş girilince tetikleyici cihazı tekrar "Aktif" yapar
async function bakimBitir(fd: FormData) {
  "use server";
  await islem("/bakim", "Bakım tamamlandı, cihaz tekrar 'Aktif'.", () =>
    sql("UPDATE ag.bakim_kaydi SET bitis = now(), aciklama = coalesce($2, aciklama) WHERE bakim_id = $1",
      [al(fd, "bakim_id"), al(fd, "aciklama")]));
}

async function bakimSil(fd: FormData) {
  "use server";
  await islem("/bakim", "Bakım kaydı silindi.", () => sql("DELETE FROM ag.bakim_kaydi WHERE bakim_id=$1", [al(fd, "bakim_id")]));
}

export default async function Bakim({ searchParams }: { searchParams: Arama }) {
  const sp = await searchParams;
  const secili = tekil(sp.cihaz);
  const [kayitlar, cihazlar, personeller] = await Promise.all([
    sql(`SELECT b.*, c.hostname, c.durum, p.ad || ' ' || p.soyad AS personel
           FROM ag.bakim_kaydi b JOIN ag.cihaz c USING (cihaz_id) JOIN ag.personel p USING (personel_id)
          ORDER BY (b.bitis IS NULL) DESC, b.baslangic DESC`),
    sql("SELECT cihaz_id, hostname FROM ag.cihaz WHERE durum <> 'Hurda' ORDER BY hostname"),
    sql("SELECT personel_id, ad || ' ' || soyad AS ad FROM ag.personel ORDER BY 2"),
  ]);

  return (
    <>
      <Baslik baslik="Bakım Kayıtları" aciklama="Planlı ve arıza giderme bakımları; devam eden işlemler cihazı otomatik Bakımda durumuna alır." />
      <Bildirim ok={tekil(sp.ok)} hata={tekil(sp.hata)} />

      <form action={bakimEkle} className="kart mb-6 grid gap-3 p-5 md:grid-cols-5">
        <div><label className="etiket">Cihaz</label>
          <select name="cihaz_id" defaultValue={secili} className="girdi">{cihazlar.map((c) => <option key={c.cihaz_id} value={c.cihaz_id}>{c.hostname}</option>)}</select></div>
        <div><label className="etiket">Personel</label>
          <select name="personel_id" className="girdi">{personeller.map((p) => <option key={p.personel_id} value={p.personel_id}>{p.ad}</option>)}</select></div>
        <div><label className="etiket">Tür</label>
          <select name="bakim_turu" className="girdi">{turler.map((t) => <option key={t}>{t}</option>)}</select></div>
        <div><label className="etiket">Açıklama</label><input name="aciklama" className="girdi" /></div>
        <div className="flex items-end"><button className="btn-ana w-full">Bakım başlat</button></div>
      </form>

      <div className="kart overflow-hidden">
        {kayitlar.length === 0 ? <Bos /> : (
          <table className="tablo">
            <thead><tr><th>Cihaz</th><th>Tür</th><th>Personel</th><th>Başlangıç</th><th>Bitiş</th><th>Açıklama</th><th></th></tr></thead>
            <tbody>
              {kayitlar.map((b) => (
                <tr key={b.bakim_id}>
                  <td><Link href={`/cihazlar/${b.cihaz_id}`} className="link mono">{b.hostname}</Link></td>
                  <td>{b.bakim_turu}</td>
                  <td>{b.personel}</td>
                  <td className="text-xs">{tarih(b.baslangic)}</td>
                  <td className="text-xs">{b.bitis ? tarih(b.bitis) : <Rozet deger="Bakımda" />}</td>
                  <td className="text-slate-500">{b.aciklama}</td>
                  <td className="whitespace-nowrap text-right">
                    {!b.bitis && (
                      <form action={bakimBitir} className="mr-1 inline-flex gap-1">
                        <input type="hidden" name="bakim_id" value={b.bakim_id} />
                        <input name="aciklama" placeholder="sonuç notu" className="girdi w-36 py-1 text-xs" />
                        <button className="btn-ana btn-kucuk">Bitir</button>
                      </form>
                    )}
                    <form action={bakimSil} className="inline"><input type="hidden" name="bakim_id" value={b.bakim_id} /><OnayButon>Sil</OnayButon></form>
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
