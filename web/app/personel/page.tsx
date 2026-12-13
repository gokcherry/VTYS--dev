import Link from "next/link";
import { sql, sqlOne } from "@/lib/db";
import { al, islem } from "@/lib/actions";
import OnayButon from "@/components/OnayButon";
import { Arama, Baslik, Bildirim, Bos, tekil } from "@/components/ui";

async function personelKaydet(fd: FormData) {
  "use server";
  const id = al(fd, "personel_id");
  const d = [al(fd, "ad"), al(fd, "soyad"), al(fd, "eposta"), al(fd, "telefon"), al(fd, "unvan")];
  if (id) await islem(`/personel?duzenle=${id}`, "Personel güncellendi.", () =>
    sql("UPDATE ag.personel SET ad=$2, soyad=$3, eposta=$4, telefon=$5, unvan=$6 WHERE personel_id=$1", [id, ...d]), "/personel");
  else await islem("/personel", "Personel eklendi.", () =>
    sql("INSERT INTO ag.personel (ad, soyad, eposta, telefon, unvan) VALUES ($1,$2,$3,$4,$5)", d));
}
async function personelSil(fd: FormData) {
  "use server";
  await islem("/personel", "Personel silindi.", () => sql("DELETE FROM ag.personel WHERE personel_id=$1", [al(fd, "personel_id")]));
}

export default async function Personel({ searchParams }: { searchParams: Arama }) {
  const sp = await searchParams;
  const q = tekil(sp.q);
  const duzenle = tekil(sp.duzenle);
  const liste = await sql(
    `SELECT p.*,
            (SELECT count(*) FROM ag.cihaz c WHERE c.sorumlu_id = p.personel_id) AS cihaz_sayisi,
            (SELECT count(*) FROM ag.alarm a WHERE a.cozen_personel_id = p.personel_id) AS cozulen_alarm
       FROM ag.personel p
      WHERE $1 = '' OR (p.ad || ' ' || p.soyad) ILIKE '%' || $1 || '%' OR p.eposta ILIKE '%' || $1 || '%' OR p.unvan ILIKE '%' || $1 || '%'
      ORDER BY p.ad, p.soyad`, [q]);
  const d = duzenle ? await sqlOne("SELECT * FROM ag.personel WHERE personel_id=$1", [duzenle]) : undefined;

  return (
    <>
      <Baslik baslik="Personel" aciklama="Cihazlardan sorumlu, alarmları çözen ve bakım yürüten ağ ekibi" />
      <Bildirim ok={tekil(sp.ok)} hata={tekil(sp.hata)} />

      <form action={personelKaydet} className="kart mb-6 grid gap-3 p-5 md:grid-cols-6">
        {d && <input type="hidden" name="personel_id" value={d.personel_id} />}
        <div><label className="etiket">Ad *</label><input name="ad" required defaultValue={d?.ad} className="girdi" /></div>
        <div><label className="etiket">Soyad *</label><input name="soyad" required defaultValue={d?.soyad} className="girdi" /></div>
        <div><label className="etiket">E-posta *</label><input name="eposta" type="email" required defaultValue={d?.eposta} className="girdi" /></div>
        <div><label className="etiket">Telefon</label><input name="telefon" defaultValue={d?.telefon ?? ""} className="girdi" /></div>
        <div><label className="etiket">Unvan</label><input name="unvan" defaultValue={d?.unvan ?? "Ağ Teknisyeni"} className="girdi" /></div>
        <div className="flex items-end gap-2"><button className="btn-ana flex-1">{d ? "Kaydet" : "Ekle"}</button>
          {d && <Link href="/personel" className="btn-ikincil">İptal</Link>}</div>
      </form>

      <form className="mb-3 flex gap-2">
        <input name="q" defaultValue={q} placeholder="Ad, e-posta veya unvan ara" className="girdi max-w-sm" />
        <button className="btn-ikincil">Ara</button>
      </form>

      <div className="kart overflow-hidden">
        {liste.length === 0 ? <Bos /> : (
          <table className="tablo">
            <thead><tr><th>Ad Soyad</th><th>Unvan</th><th>E-posta</th><th>Telefon</th><th>Sorumlu cihaz</th><th>Çözülen alarm</th><th></th></tr></thead>
            <tbody>
              {liste.map((p) => (
                <tr key={p.personel_id}>
                  <td className="font-medium">{p.ad} {p.soyad}</td>
                  <td>{p.unvan}</td>
                  <td className="text-slate-500">{p.eposta}</td>
                  <td className="text-slate-500">{p.telefon ?? "-"}</td>
                  <td>{p.cihaz_sayisi}</td>
                  <td>{p.cozulen_alarm}</td>
                  <td className="whitespace-nowrap text-right">
                    <Link href={`/personel?duzenle=${p.personel_id}`} className="btn-ikincil btn-kucuk mr-1">Düzenle</Link>
                    <form action={personelSil} className="inline"><input type="hidden" name="personel_id" value={p.personel_id} /><OnayButon>Sil</OnayButon></form>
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
