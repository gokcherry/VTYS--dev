import Link from "next/link";
import { sql, sqlOne } from "@/lib/db";
import { islem } from "@/lib/actions";
import { Arama, Baslik, Bildirim, Rozet, tarih, tekil } from "@/components/ui";

type Ozet = {
  toplam_cihaz: string; aktif: string; cevrimdisi: string; bakimda: string;
  acik_alarm: string; kritik_alarm: string; alt_ag_sayisi: string; atanan_ip: string;
  ort_gecikme_ms: string | null;
};

// Saklı yordam: sp_izleme_simule -> ölçüm ekler, tetikleyiciler alarm üretir
async function izlemeTuru() {
  "use server";
  await islem("/", "İzleme turu çalıştırıldı, yeni ölçümler kaydedildi.", () =>
    sql("CALL ag.sp_izleme_simule(0.1)"),
  );
}

export default async function Panel({ searchParams }: { searchParams: Arama }) {
  const sp = await searchParams;
  // İşlev: fn_ag_ozeti
  const o = (await sqlOne<Ozet>("SELECT * FROM ag.fn_ag_ozeti()"))!;
  const alarmlar = await sql(
    `SELECT a.alarm_id, a.seviye, a.alarm_turu, a.mesaj, a.olusma_zamani, c.hostname, c.cihaz_id
       FROM ag.alarm a JOIN ag.cihaz c USING (cihaz_id)
      WHERE a.durum = 'Açık'
      ORDER BY CASE a.seviye WHEN 'Kritik' THEN 0 WHEN 'Uyarı' THEN 1 ELSE 2 END, a.olusma_zamani DESC
      LIMIT 6`,
  );
  // İşlev: fn_alt_ag_doluluk
  const altAglar = await sql("SELECT * FROM ag.fn_alt_ag_doluluk() ORDER BY doluluk_yuzde DESC LIMIT 6");
  const tipler = await sql(
    `SELECT cihaz_tipi, count(*) AS adet FROM ag.cihaz WHERE durum <> 'Hurda' GROUP BY cihaz_tipi ORDER BY cihaz_tipi`,
  );

  const kutular = [
    { ad: "Toplam Cihaz", deger: o.toplam_cihaz, alt: `${o.aktif} aktif`, renk: "text-slate-900" },
    { ad: "Çevrimdışı", deger: o.cevrimdisi, alt: `${o.bakimda} bakımda`, renk: "text-rose-600" },
    { ad: "Açık Alarm", deger: o.acik_alarm, alt: `${o.kritik_alarm} kritik`, renk: "text-amber-600" },
    { ad: "Atanan IP", deger: o.atanan_ip, alt: `${o.alt_ag_sayisi} alt ağda`, renk: "text-slate-900" },
    { ad: "Ort. Gecikme", deger: o.ort_gecikme_ms ? `${o.ort_gecikme_ms} ms` : "-", alt: "son 1 saat", renk: "text-slate-900" },
  ];
  const tipAd: Record<string, string> = { R: "Router", S: "Switch", F: "Firewall", A: "Erişim Noktası" };

  return (
    <>
      <Baslik baslik="Gösterge Paneli" aciklama="Ağ cihazları, açık alarmlar ve alt ağ doluluk özeti">
        <form action={izlemeTuru}>
          <button className="btn-ana">İzleme Turu Çalıştır</button>
        </form>
      </Baslik>
      <Bildirim ok={tekil(sp.ok)} hata={tekil(sp.hata)} />

      <div className="grid grid-cols-2 gap-4 lg:grid-cols-5">
        {kutular.map((k) => (
          <div key={k.ad} className="kart p-5">
            <div className="text-xs font-medium text-slate-500">{k.ad}</div>
            <div className={`mt-1 text-3xl font-semibold ${k.renk}`}>{k.deger}</div>
            <div className="mt-1 text-xs text-slate-400">{k.alt}</div>
          </div>
        ))}
      </div>

      <div className="mt-6 grid gap-6 lg:grid-cols-3">
        <div className="kart lg:col-span-2">
          <div className="kart-baslik flex justify-between">
            Açık Alarmlar <Link href="/alarmlar" className="link text-xs">Tümü →</Link>
          </div>
          {alarmlar.length === 0 ? (
            <div className="px-5 py-10 text-center text-sm text-emerald-600">Açık alarm yok, her şey yolunda.</div>
          ) : (
            <ul className="divide-y divide-slate-100">
              {alarmlar.map((a) => (
                <li key={a.alarm_id} className="flex items-center gap-3 px-5 py-3 text-sm">
                  <Rozet deger={a.seviye} />
                  <Link href={`/cihazlar/${a.cihaz_id}`} className="link mono">{a.hostname}</Link>
                  <span className="flex-1 truncate text-slate-600">{a.mesaj}</span>
                  <span className="text-xs text-slate-400">{tarih(a.olusma_zamani)}</span>
                </li>
              ))}
            </ul>
          )}
        </div>

        <div className="kart">
          <div className="kart-baslik">Cihaz Dağılımı</div>
          <div className="space-y-3 p-5">
            {tipler.map((t) => (
              <div key={t.cihaz_tipi} className="flex items-center justify-between text-sm">
                <Rozet deger={tipAd[t.cihaz_tipi]} />
                <span className="font-semibold">{t.adet}</span>
              </div>
            ))}
          </div>
        </div>
      </div>

      <div className="kart mt-6">
        <div className="kart-baslik flex justify-between">
          En Dolu Alt Ağlar <Link href="/alt-aglar" className="link text-xs">Tümü →</Link>
        </div>
        <div className="grid gap-x-8 gap-y-4 p-5 md:grid-cols-2">
          {altAglar.map((a) => (
            <Link key={a.alt_ag_id} href={`/alt-aglar/${a.alt_ag_id}`} className="block">
              <div className="mb-1 flex justify-between text-sm">
                <span className="mono font-medium">{a.ag_adresi}</span>
                <span className="text-slate-500">
                  {a.kullanilan_ip}/{a.toplam_ip} · %{a.doluluk_yuzde}
                </span>
              </div>
              <div className="h-2 overflow-hidden rounded-full bg-slate-100">
                <div
                  className={`h-full rounded-full ${Number(a.doluluk_yuzde) > 80 ? "bg-[#dd6b78]" : Number(a.doluluk_yuzde) > 50 ? "bg-[#e2a04f]" : "bg-[#5c92db]"}`}
                  style={{ width: `${Math.max(Number(a.doluluk_yuzde), 1)}%` }}
                />
              </div>
            </Link>
          ))}
        </div>
      </div>
    </>
  );
}
