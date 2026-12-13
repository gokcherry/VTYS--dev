import Link from "next/link";
import { sql, sqlOne } from "@/lib/db";
import { al, islem } from "@/lib/actions";
import OnayButon from "@/components/OnayButon";
import { Arama, Baslik, Bildirim, Bos, tekil } from "@/components/ui";

async function lokasyonKaydet(fd: FormData) {
  "use server";
  const id = al(fd, "lokasyon_id");
  const d = [al(fd, "lokasyon_adi"), al(fd, "il"), al(fd, "adres")];
  if (id) await islem(`/lokasyonlar?duzenle=${id}`, "Lokasyon güncellendi.", () =>
    sql("UPDATE ag.lokasyon SET lokasyon_adi=$2, il=$3, adres=$4 WHERE lokasyon_id=$1", [id, ...d]), "/lokasyonlar");
  else await islem("/lokasyonlar", "Lokasyon eklendi.", () =>
    sql("INSERT INTO ag.lokasyon (lokasyon_adi, il, adres) VALUES ($1,$2,$3)", d));
}
async function lokasyonSil(fd: FormData) {
  "use server";
  await islem("/lokasyonlar", "Lokasyon silindi.", () => sql("DELETE FROM ag.lokasyon WHERE lokasyon_id=$1", [al(fd, "lokasyon_id")]));
}
async function kabinEkle(fd: FormData) {
  "use server";
  await islem("/lokasyonlar", "Kabin eklendi.", () =>
    sql("INSERT INTO ag.kabin (lokasyon_id, kabin_adi, unit_sayisi) VALUES ($1,$2,$3)", [al(fd, "lokasyon_id"), al(fd, "kabin_adi"), al(fd, "unit_sayisi")]));
}
// Kabin adı ve kapasitesi güncellenir (unit_sayisi CHECK kısıtı 1-60 arası olmalı)
async function kabinGuncelle(fd: FormData) {
  "use server";
  await islem("/lokasyonlar", "Kabin güncellendi.", () =>
    sql("UPDATE ag.kabin SET kabin_adi=$2, unit_sayisi=$3 WHERE kabin_id=$1", [al(fd, "kabin_id"), al(fd, "kabin_adi"), al(fd, "unit_sayisi")]));
}
async function kabinSil(fd: FormData) {
  "use server";
  await islem("/lokasyonlar", "Kabin silindi (içindeki cihazlar kabin dışına alındı).", () =>
    sql("DELETE FROM ag.kabin WHERE kabin_id=$1", [al(fd, "kabin_id")]));
}

export default async function Lokasyonlar({ searchParams }: { searchParams: Arama }) {
  const sp = await searchParams;
  const duzenle = tekil(sp.duzenle);
  const q = tekil(sp.q);
  const lokasyonlar = await sql(
    `SELECT l.*, (SELECT count(*) FROM ag.kabin k WHERE k.lokasyon_id = l.lokasyon_id) AS kabin_sayisi
       FROM ag.lokasyon l
      WHERE $1 = '' OR l.lokasyon_adi ILIKE '%' || $1 || '%' OR l.il ILIKE '%' || $1 || '%'
      ORDER BY l.lokasyon_adi`, [q]);
  const kabinler = await sql(
    `SELECT k.*, coalesce(sum(m.unit_yuksekligi) FILTER (WHERE c.durum <> 'Hurda'), 0) AS dolu_u, count(c.cihaz_id) AS cihaz_sayisi
       FROM ag.kabin k
       LEFT JOIN ag.cihaz c ON c.kabin_id = k.kabin_id
       LEFT JOIN ag.cihaz_modeli m ON m.model_id = c.model_id
      GROUP BY k.kabin_id ORDER BY k.kabin_adi`);
  const d = duzenle ? await sqlOne("SELECT * FROM ag.lokasyon WHERE lokasyon_id=$1", [duzenle]) : undefined;

  return (
    <>
      <Baslik baslik="Lokasyon ve Kabinler" aciklama="Kampüs, şube ve sistem odası kabinlerinin kapasite yönetimi" />
      <Bildirim ok={tekil(sp.ok)} hata={tekil(sp.hata)} />

      <form action={lokasyonKaydet} className="kart mb-6 grid gap-3 p-5 md:grid-cols-5">
        {d && <input type="hidden" name="lokasyon_id" value={d.lokasyon_id} />}
        <div className="md:col-span-2"><label className="etiket">Lokasyon adı *</label><input name="lokasyon_adi" required defaultValue={d?.lokasyon_adi} className="girdi" /></div>
        <div><label className="etiket">İl *</label><input name="il" required defaultValue={d?.il} className="girdi" /></div>
        <div><label className="etiket">Adres</label><input name="adres" defaultValue={d?.adres ?? ""} className="girdi" /></div>
        <div className="flex items-end gap-2"><button className="btn-ana flex-1">{d ? "Kaydet" : "Lokasyon ekle"}</button>
          {d && <Link href="/lokasyonlar" className="btn-ikincil">İptal</Link>}</div>
      </form>

      <form className="mb-3 flex gap-2">
        <input name="q" defaultValue={q} placeholder="Lokasyon veya il ara" className="girdi max-w-sm" />
        <button className="btn-ikincil">Ara</button>
      </form>

      {lokasyonlar.length === 0 && <div className="kart"><Bos /></div>}
      <div className="grid gap-5 lg:grid-cols-2">
        {lokasyonlar.map((l) => (
          <div key={l.lokasyon_id} className="kart">
            <div className="flex items-start justify-between border-b border-slate-100 px-5 py-3">
              <div>
                <div className="font-semibold text-slate-800">{l.lokasyon_adi}</div>
                <div className="text-xs text-slate-500">{l.il} · {l.adres}</div>
              </div>
              <div className="flex gap-1">
                <Link href={`/lokasyonlar?duzenle=${l.lokasyon_id}`} className="btn-ikincil btn-kucuk">Düzenle</Link>
                <form action={lokasyonSil}><input type="hidden" name="lokasyon_id" value={l.lokasyon_id} />
                  <OnayButon mesaj="Lokasyon ve kabinleri silinecek. Emin misiniz?">Sil</OnayButon></form>
              </div>
            </div>
            <div className="space-y-3 p-5">
              {kabinler.filter((k) => k.lokasyon_id === l.lokasyon_id).map((k) => {
                const oran = (Number(k.dolu_u) / k.unit_sayisi) * 100;
                return (
                  <form key={k.kabin_id} action={kabinGuncelle} className="flex items-center gap-2 text-sm">
                    <input type="hidden" name="kabin_id" value={k.kabin_id} />
                    <input name="kabin_adi" defaultValue={k.kabin_adi} className="girdi mono w-32 py-1" />
                    <input name="unit_sayisi" type="number" defaultValue={k.unit_sayisi} className="girdi w-16 py-1" title="Unit (U)" />
                    <div className="h-2 flex-1 overflow-hidden rounded-full bg-slate-100" title={`${k.dolu_u}/${k.unit_sayisi} U`}>
                      <div className={`h-full ${oran > 85 ? "bg-[#dd6b78]" : "bg-[#5c92db]"}`} style={{ width: `${Math.max(oran, 1)}%` }} />
                    </div>
                    <span className="w-28 text-right text-xs text-slate-500">{k.dolu_u}/{k.unit_sayisi}U · {k.cihaz_sayisi} cihaz</span>
                    <button className="btn-ikincil btn-kucuk">Kaydet</button>
                    <button formAction={kabinSil} className="btn-tehlike btn-kucuk">Sil</button>
                  </form>
                );
              })}
              <form action={kabinEkle} className="flex gap-2 pt-1">
                <input type="hidden" name="lokasyon_id" value={l.lokasyon_id} />
                <input name="kabin_adi" required placeholder="Yeni kabin adı" className="girdi py-1" />
                <input name="unit_sayisi" type="number" defaultValue={42} className="girdi w-20 py-1" />
                <button className="btn-ikincil btn-kucuk whitespace-nowrap">+ Kabin</button>
              </form>
            </div>
          </div>
        ))}
      </div>
    </>
  );
}
