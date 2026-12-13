import CihazForm from "@/components/CihazForm";
import { cihazSecenekleri } from "@/lib/secenekler";
import { Arama, Baslik, Bildirim, GeriLink, tekil } from "@/components/ui";
import { cihazEkle } from "../actions";

export default async function YeniCihaz({ searchParams }: { searchParams: Arama }) {
  const sp = await searchParams;
  const s = await cihazSecenekleri();
  return (
    <div className="max-w-4xl">
      <GeriLink href="/cihazlar">Cihazlar</GeriLink>
      <Baslik baslik="Yeni Cihaz" aciklama="Cihaz bilgileri ve seçilen tipe özgü teknik özellikler tek işlemde kaydedilir." />
      <Bildirim ok={tekil(sp.ok)} hata={tekil(sp.hata)} />
      <CihazForm action={cihazEkle} {...s} />
    </div>
  );
}
