import { notFound } from "next/navigation";
import CihazForm, { type CihazVeri } from "@/components/CihazForm";
import { sqlOne } from "@/lib/db";
import { cihazSecenekleri } from "@/lib/secenekler";
import { Arama, Baslik, Bildirim, GeriLink, tarihGirdi, tekil } from "@/components/ui";
import { cihazGuncelle } from "../../actions";

export default async function CihazDuzenle({ params, searchParams }: {
  params: Promise<{ id: string }>; searchParams: Arama;
}) {
  const { id } = await params;
  const sp = await searchParams;
  // Üst tablo + tüm alt tablolar LEFT JOIN ile (kalıtım)
  const c = await sqlOne(
    `SELECT c.*, host(c.yonetim_ip) AS yonetim_ip, r.yonlendirme_protokolu, r.bgp_as_no, s.katman, s.poe_destegi,
            f.kural_sayisi, f.vpn_destegi, e.frekans_bandi, e.ssid_sayisi
       FROM ag.cihaz c
       LEFT JOIN ag.router r         USING (cihaz_id)
       LEFT JOIN ag.switch_cihaz s   USING (cihaz_id)
       LEFT JOIN ag.firewall f       USING (cihaz_id)
       LEFT JOIN ag.erisim_noktasi e USING (cihaz_id)
      WHERE c.cihaz_id = $1`, [id]);
  if (!c) notFound();
  const s = await cihazSecenekleri();
  const veri = { ...c, satin_alma_tarihi: tarihGirdi(c.satin_alma_tarihi) } as CihazVeri;

  return (
    <div className="max-w-4xl">
      <GeriLink href={`/cihazlar/${id}`}>{c.hostname}</GeriLink>
      <Baslik baslik={`${c.hostname} düzenle`} />
      <Bildirim ok={tekil(sp.ok)} hata={tekil(sp.hata)} />
      <CihazForm action={cihazGuncelle} {...s} veri={veri} duzenleme />
    </div>
  );
}
