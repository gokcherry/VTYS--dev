import { sql } from "@/lib/db";

/** Cihaz formundaki açılır listeler için seçenekler */
export async function cihazSecenekleri() {
  const [modeller, kabinler, personeller] = await Promise.all([
    sql<{ id: number; ad: string }>(
      `SELECT m.model_id AS id, u.uretici_adi || ' ' || m.model_adi || ' (' || m.unit_yuksekligi || 'U)' AS ad
         FROM ag.cihaz_modeli m JOIN ag.uretici u USING (uretici_id) ORDER BY 2`),
    sql<{ id: number; ad: string }>(
      `SELECT k.kabin_id AS id, l.lokasyon_adi || ' / ' || k.kabin_adi AS ad
         FROM ag.kabin k JOIN ag.lokasyon l USING (lokasyon_id) ORDER BY 2`),
    sql<{ id: number; ad: string }>(
      `SELECT personel_id AS id, ad || ' ' || soyad || ' - ' || unvan AS ad FROM ag.personel ORDER BY 2`),
  ]);
  return { modeller, kabinler, personeller };
}
