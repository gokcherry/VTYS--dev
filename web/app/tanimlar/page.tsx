import { sql } from "@/lib/db";
import { al, islem } from "@/lib/actions";
import { Arama, Baslik, Bildirim, tekil } from "@/components/ui";

async function ureticiEkle(fd: FormData) {
  "use server";
  await islem("/tanimlar", "Üretici eklendi.", () =>
    sql("INSERT INTO ag.uretici (uretici_adi, destek_eposta) VALUES ($1,$2)", [al(fd, "uretici_adi"), al(fd, "destek_eposta")]));
}
async function ureticiGuncelle(fd: FormData) {
  "use server";
  await islem("/tanimlar", "Üretici güncellendi.", () =>
    sql("UPDATE ag.uretici SET uretici_adi=$2, destek_eposta=$3 WHERE uretici_id=$1", [al(fd, "id"), al(fd, "uretici_adi"), al(fd, "destek_eposta")]));
}
async function ureticiSil(fd: FormData) {
  "use server";
  await islem("/tanimlar", "Üretici silindi.", () => sql("DELETE FROM ag.uretici WHERE uretici_id=$1", [al(fd, "id")]));
}
async function modelEkle(fd: FormData) {
  "use server";
  await islem("/tanimlar", "Model eklendi.", () =>
    sql("INSERT INTO ag.cihaz_modeli (uretici_id, model_adi, unit_yuksekligi, port_sayisi) VALUES ($1,$2,$3,$4)",
      [al(fd, "uretici_id"), al(fd, "model_adi"), al(fd, "unit_yuksekligi"), al(fd, "port_sayisi")]));
}
async function modelGuncelle(fd: FormData) {
  "use server";
  await islem("/tanimlar", "Model güncellendi.", () =>
    sql("UPDATE ag.cihaz_modeli SET model_adi=$2, unit_yuksekligi=$3, port_sayisi=$4 WHERE model_id=$1",
      [al(fd, "id"), al(fd, "model_adi"), al(fd, "unit_yuksekligi"), al(fd, "port_sayisi")]));
}
async function modelSil(fd: FormData) {
  "use server";
  await islem("/tanimlar", "Model silindi.", () => sql("DELETE FROM ag.cihaz_modeli WHERE model_id=$1", [al(fd, "id")]));
}
async function vlanEkle(fd: FormData) {
  "use server";
  await islem("/tanimlar", "VLAN eklendi.", () =>
    sql("INSERT INTO ag.vlan (vlan_no, vlan_adi, aciklama) VALUES ($1,$2,$3)", [al(fd, "vlan_no"), al(fd, "vlan_adi"), al(fd, "aciklama")]));
}
async function vlanGuncelle(fd: FormData) {
  "use server";
  await islem("/tanimlar", "VLAN güncellendi.", () =>
    sql("UPDATE ag.vlan SET vlan_no=$2, vlan_adi=$3, aciklama=$4 WHERE vlan_id=$1", [al(fd, "id"), al(fd, "vlan_no"), al(fd, "vlan_adi"), al(fd, "aciklama")]));
}
async function vlanSil(fd: FormData) {
  "use server";
  await islem("/tanimlar", "VLAN silindi.", () => sql("DELETE FROM ag.vlan WHERE vlan_id=$1", [al(fd, "id")]));
}

export default async function Tanimlar({ searchParams }: { searchParams: Arama }) {
  const sp = await searchParams;
  const [ureticiler, modeller, vlanlar] = await Promise.all([
    sql("SELECT u.*, (SELECT count(*) FROM ag.cihaz_modeli m WHERE m.uretici_id=u.uretici_id) AS model_sayisi FROM ag.uretici u ORDER BY uretici_adi"),
    sql(`SELECT m.*, u.uretici_adi, (SELECT count(*) FROM ag.cihaz c WHERE c.model_id=m.model_id) AS cihaz_sayisi
           FROM ag.cihaz_modeli m JOIN ag.uretici u USING (uretici_id) ORDER BY u.uretici_adi, m.model_adi`),
    sql("SELECT v.*, (SELECT count(*) FROM ag.cihaz_vlan cv WHERE cv.vlan_id=v.vlan_id) AS cihaz_sayisi FROM ag.vlan v ORDER BY vlan_no"),
  ]);

  return (
    <>
      <Baslik baslik="Tanımlar" aciklama="Üretici, cihaz modeli ve VLAN katalogları; ilgili satırı düzenleyip Kaydet ile güncelleyebilirsiniz." />
      <Bildirim ok={tekil(sp.ok)} hata={tekil(sp.hata)} />

      <div className="grid gap-6 xl:grid-cols-2">
        <section className="kart">
          <div className="kart-baslik">Üreticiler</div>
          <div className="space-y-2 p-4">
            {ureticiler.map((u) => (
              <form key={u.uretici_id} action={ureticiGuncelle} className="flex items-center gap-2">
                <input type="hidden" name="id" value={u.uretici_id} />
                <input name="uretici_adi" defaultValue={u.uretici_adi} className="girdi py-1" />
                <input name="destek_eposta" defaultValue={u.destek_eposta ?? ""} className="girdi py-1" />
                <span className="w-16 text-xs text-slate-400">{u.model_sayisi} model</span>
                <button className="btn-ikincil btn-kucuk">Kaydet</button>
                <button formAction={ureticiSil} className="btn-tehlike btn-kucuk">Sil</button>
              </form>
            ))}
            <form action={ureticiEkle} className="flex gap-2 border-t border-slate-100 pt-3">
              <input name="uretici_adi" required placeholder="Üretici adı" className="girdi py-1" />
              <input name="destek_eposta" placeholder="Destek e-postası" className="girdi py-1" />
              <button className="btn-ana btn-kucuk whitespace-nowrap">+ Ekle</button>
            </form>
          </div>
        </section>

        <section className="kart">
          <div className="kart-baslik">VLAN&apos;lar</div>
          <div className="space-y-2 p-4">
            {vlanlar.map((v) => (
              <form key={v.vlan_id} action={vlanGuncelle} className="flex items-center gap-2">
                <input type="hidden" name="id" value={v.vlan_id} />
                <input name="vlan_no" type="number" defaultValue={v.vlan_no} className="girdi w-20 py-1" />
                <input name="vlan_adi" defaultValue={v.vlan_adi} className="girdi w-32 py-1" />
                <input name="aciklama" defaultValue={v.aciklama ?? ""} className="girdi py-1" />
                <span className="w-16 text-xs text-slate-400">{v.cihaz_sayisi} cihaz</span>
                <button className="btn-ikincil btn-kucuk">Kaydet</button>
                <button formAction={vlanSil} className="btn-tehlike btn-kucuk">Sil</button>
              </form>
            ))}
            <form action={vlanEkle} className="flex gap-2 border-t border-slate-100 pt-3">
              <input name="vlan_no" type="number" required placeholder="No" className="girdi w-20 py-1" />
              <input name="vlan_adi" required placeholder="Ad" className="girdi w-32 py-1" />
              <input name="aciklama" placeholder="Açıklama" className="girdi py-1" />
              <button className="btn-ana btn-kucuk whitespace-nowrap">+ Ekle</button>
            </form>
          </div>
        </section>

        <section className="kart xl:col-span-2">
          <div className="kart-baslik">Cihaz Modelleri</div>
          <div className="space-y-2 p-4">
            <div className="flex gap-2 text-xs text-slate-400"><span className="w-28">Üretici</span><span className="flex-1">Model</span><span className="w-20">Unit (U)</span><span className="w-20">Port</span><span className="w-52"></span></div>
            {modeller.map((m) => (
              <form key={m.model_id} action={modelGuncelle} className="flex items-center gap-2">
                <input type="hidden" name="id" value={m.model_id} />
                <span className="w-28 text-sm text-slate-600">{m.uretici_adi}</span>
                <input name="model_adi" defaultValue={m.model_adi} className="girdi flex-1 py-1" />
                <input name="unit_yuksekligi" type="number" defaultValue={m.unit_yuksekligi} className="girdi w-20 py-1" />
                <input name="port_sayisi" type="number" defaultValue={m.port_sayisi} className="girdi w-20 py-1" />
                <span className="w-16 text-xs text-slate-400">{m.cihaz_sayisi} cihaz</span>
                <button className="btn-ikincil btn-kucuk">Kaydet</button>
                <button formAction={modelSil} className="btn-tehlike btn-kucuk">Sil</button>
              </form>
            ))}
            <form action={modelEkle} className="flex gap-2 border-t border-slate-100 pt-3">
              <select name="uretici_id" className="girdi w-40 py-1">{ureticiler.map((u) => <option key={u.uretici_id} value={u.uretici_id}>{u.uretici_adi}</option>)}</select>
              <input name="model_adi" required placeholder="Model adı" className="girdi flex-1 py-1" />
              <input name="unit_yuksekligi" type="number" defaultValue={1} className="girdi w-20 py-1" />
              <input name="port_sayisi" type="number" defaultValue={24} className="girdi w-20 py-1" />
              <button className="btn-ana btn-kucuk whitespace-nowrap">+ Ekle</button>
            </form>
          </div>
        </section>
      </div>
    </>
  );
}
