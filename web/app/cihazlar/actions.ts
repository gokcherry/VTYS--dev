"use server";
import { pool, sql } from "@/lib/db";
import { al, islem } from "@/lib/actions";

/** Alt tipe özgü iki alanı (ozellik1, ozellik2) form verisinden okur */
function ozellikler(fd: FormData, tip: string): [string | null, string | null] {
  switch (tip) {
    case "R": return [al(fd, "protokol"), al(fd, "bgp_as_no")];
    case "S": return [al(fd, "katman"), fd.get("poe") ? "true" : "false"];
    case "F": return [al(fd, "kural_sayisi"), fd.get("vpn") ? "true" : "false"];
    case "A": return [al(fd, "frekans"), al(fd, "ssid_sayisi")];
    default: return [null, null];
  }
}

// EKLEME: saklı yordam sp_cihaz_ekle (üst + alt tabloya tek işlemde kayıt, kalıtım)
export async function cihazEkle(fd: FormData) {
  const tip = al(fd, "cihaz_tipi") ?? "";
  const [o1, o2] = ozellikler(fd, tip);
  await islem(
    "/cihazlar/yeni",
    "Cihaz eklendi (sp_cihaz_ekle).",
    async () => {
      const r = await sql<{ p_cihaz_id: number }>(
        "CALL ag.sp_cihaz_ekle($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11,NULL)",
        [
          al(fd, "hostname"), tip, al(fd, "model_id"), al(fd, "kabin_id"), al(fd, "sorumlu_id"),
          al(fd, "seri_no"), al(fd, "yonetim_ip"), al(fd, "firmware_surumu"), al(fd, "satin_alma_tarihi"),
          o1, o2,
        ],
      );
      return r[0].p_cihaz_id; // INOUT parametresiyle dönen yeni id
    },
    (yeniId) => `/cihazlar/${yeniId}`,
  );
}

// GÜNCELLEME: üst tablo + tipine göre alt tablo (tek transaction içinde atomik)
export async function cihazGuncelle(fd: FormData) {
  const id = Number(al(fd, "cihaz_id"));
  const tip = al(fd, "cihaz_tipi") ?? "";
  const [o1, o2] = ozellikler(fd, tip);
  await islem(`/cihazlar/${id}/duzenle`, "Cihaz güncellendi.", async () => {
    const client = await pool.connect();
    try {
      await client.query("BEGIN");
      await client.query(
        `UPDATE ag.cihaz SET hostname=$2, model_id=$3, kabin_id=$4, sorumlu_id=$5, seri_no=$6,
                yonetim_ip=$7, firmware_surumu=$8, satin_alma_tarihi=$9, durum=$10
          WHERE cihaz_id=$1`,
        [id, al(fd, "hostname"), al(fd, "model_id"), al(fd, "kabin_id"), al(fd, "sorumlu_id"),
         al(fd, "seri_no"), al(fd, "yonetim_ip"), al(fd, "firmware_surumu"), al(fd, "satin_alma_tarihi"),
         al(fd, "durum")],
      );
      if (tip === "R")
        await client.query("UPDATE ag.router SET yonlendirme_protokolu=$2, bgp_as_no=$3 WHERE cihaz_id=$1", [id, o1, o2]);
      if (tip === "S")
        await client.query("UPDATE ag.switch_cihaz SET katman=$2, poe_destegi=$3 WHERE cihaz_id=$1", [id, o1, o2]);
      if (tip === "F")
        await client.query("UPDATE ag.firewall SET kural_sayisi=$2, vpn_destegi=$3 WHERE cihaz_id=$1", [id, o1, o2]);
      if (tip === "A")
        await client.query("UPDATE ag.erisim_noktasi SET frekans_bandi=$2, ssid_sayisi=$3 WHERE cihaz_id=$1", [id, o1, o2]);
      await client.query("COMMIT");
    } catch (e) {
      await client.query("ROLLBACK");
      throw e;
    } finally {
      client.release();
    }
  }, `/cihazlar/${id}`);
}

// SİLME: alt tablo kaydı ON DELETE CASCADE ile silinir, tetikleyici log yazar
export async function cihazSil(fd: FormData) {
  const id = Number(al(fd, "cihaz_id"));
  await islem(`/cihazlar/${id}`, "Cihaz silindi.", () => sql("DELETE FROM ag.cihaz WHERE cihaz_id=$1", [id]), "/cihazlar");
}

// Arayüz ekle / sil
export async function arayuzEkle(fd: FormData) {
  const id = Number(al(fd, "cihaz_id"));
  await islem(`/cihazlar/${id}`, "Arayüz eklendi.", () =>
    sql("INSERT INTO ag.arayuz (cihaz_id, arayuz_adi, hiz_mbps, mac_adresi) VALUES ($1,$2,$3,$4)", [
      id, al(fd, "arayuz_adi"), al(fd, "hiz_mbps") ?? 1000, al(fd, "mac_adresi"),
    ]),
  );
}

export async function arayuzSil(fd: FormData) {
  const id = Number(al(fd, "cihaz_id"));
  await islem(`/cihazlar/${id}`, "Arayüz silindi.", () =>
    sql("DELETE FROM ag.arayuz WHERE arayuz_id=$1", [al(fd, "arayuz_id")]),
  );
}

export async function arayuzDurum(fd: FormData) {
  const id = Number(al(fd, "cihaz_id"));
  await islem(`/cihazlar/${id}`, "Arayüz durumu değişti.", () =>
    sql("UPDATE ag.arayuz SET acik_mi = NOT acik_mi WHERE arayuz_id=$1", [al(fd, "arayuz_id")]),
  );
}

// Bağlantı (kablo) ekle / sil
export async function baglantiEkle(fd: FormData) {
  const id = Number(al(fd, "cihaz_id"));
  await islem(`/cihazlar/${id}`, "Bağlantı eklendi.", () =>
    sql("INSERT INTO ag.baglanti (arayuz_a_id, arayuz_b_id, kablo_tipi) VALUES ($1,$2,$3)", [
      al(fd, "arayuz_a_id"), al(fd, "arayuz_b_id"), al(fd, "kablo_tipi"),
    ]),
  );
}

export async function baglantiSil(fd: FormData) {
  const id = Number(al(fd, "cihaz_id"));
  await islem(`/cihazlar/${id}`, "Bağlantı silindi.", () =>
    sql("DELETE FROM ag.baglanti WHERE baglanti_id=$1", [al(fd, "baglanti_id")]),
  );
}

// Cihaz <-> VLAN
export async function vlanEkle(fd: FormData) {
  const id = Number(al(fd, "cihaz_id"));
  await islem(`/cihazlar/${id}`, "VLAN eklendi.", () =>
    sql("INSERT INTO ag.cihaz_vlan (cihaz_id, vlan_id) VALUES ($1,$2)", [id, al(fd, "vlan_id")]),
  );
}

export async function vlanCikar(fd: FormData) {
  const id = Number(al(fd, "cihaz_id"));
  await islem(`/cihazlar/${id}`, "VLAN çıkarıldı.", () =>
    sql("DELETE FROM ag.cihaz_vlan WHERE cihaz_id=$1 AND vlan_id=$2", [id, al(fd, "vlan_id")]),
  );
}
