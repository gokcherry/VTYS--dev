"use server";
import { sql } from "@/lib/db";
import { al, islem } from "@/lib/actions";

export async function altAgKaydet(fd: FormData) {
  const id = al(fd, "alt_ag_id");
  const d = [al(fd, "ag_adresi"), al(fd, "vlan_id"), al(fd, "lokasyon_id"), al(fd, "ag_gecidi"), al(fd, "aciklama")];
  if (id) {
    await islem(`/alt-aglar?duzenle=${id}`, "Alt ağ güncellendi.", () =>
      sql(`UPDATE ag.alt_ag SET ag_adresi=$2, vlan_id=$3, lokasyon_id=$4, ag_gecidi=$5, aciklama=$6 WHERE alt_ag_id=$1`, [id, ...d]),
      "/alt-aglar");
  } else {
    await islem("/alt-aglar", "Alt ağ eklendi.", () =>
      sql(`INSERT INTO ag.alt_ag (ag_adresi, vlan_id, lokasyon_id, ag_gecidi, aciklama) VALUES ($1,$2,$3,$4,$5)`, d));
  }
}

export async function altAgSil(fd: FormData) {
  await islem("/alt-aglar", "Alt ağ ve IP atamaları silindi.", () =>
    sql("DELETE FROM ag.alt_ag WHERE alt_ag_id=$1", [al(fd, "alt_ag_id")]));
}

// IP atama: tetikleyici trg_ip_atama_kontrol alt ağ/yayın/ağ geçidi kontrolü yapar
export async function ipAta(fd: FormData) {
  const ag = al(fd, "alt_ag_id");
  await islem(`/alt-aglar/${ag}`, "IP atandı.", () =>
    sql(`INSERT INTO ag.ip_atama (alt_ag_id, arayuz_id, ip_adresi, aciklama) VALUES ($1,$2,$3,$4)`,
      [ag, al(fd, "arayuz_id"), al(fd, "ip_adresi"), al(fd, "aciklama")]));
}

export async function ipGuncelle(fd: FormData) {
  const ag = al(fd, "alt_ag_id");
  await islem(`/alt-aglar/${ag}`, "IP ataması güncellendi.", () =>
    sql(`UPDATE ag.ip_atama SET ip_adresi=$2, arayuz_id=$3, aciklama=$4 WHERE ip_atama_id=$1`,
      [al(fd, "ip_atama_id"), al(fd, "ip_adresi"), al(fd, "arayuz_id"), al(fd, "aciklama")]), `/alt-aglar/${ag}`);
}

export async function ipSil(fd: FormData) {
  const ag = al(fd, "alt_ag_id");
  await islem(`/alt-aglar/${ag}`, "IP serbest bırakıldı.", () =>
    sql("DELETE FROM ag.ip_atama WHERE ip_atama_id=$1", [al(fd, "ip_atama_id")]));
}
