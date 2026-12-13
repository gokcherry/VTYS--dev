"use client";
import { useState } from "react";

type Secenek = { id: number; ad: string };
export type CihazVeri = {
  cihaz_id?: number; hostname?: string; cihaz_tipi?: string; model_id?: number; kabin_id?: number | null;
  sorumlu_id?: number | null; seri_no?: string; yonetim_ip?: string | null; firmware_surumu?: string | null;
  satin_alma_tarihi?: string; durum?: string;
  // alt tip alanları
  yonlendirme_protokolu?: string; bgp_as_no?: number | null; katman?: number; poe_destegi?: boolean;
  kural_sayisi?: number; vpn_destegi?: boolean; frekans_bandi?: string; ssid_sayisi?: number;
};

export default function CihazForm({
  action, modeller, kabinler, personeller, veri = {}, duzenleme = false,
}: {
  action: (fd: FormData) => void;
  modeller: Secenek[]; kabinler: Secenek[]; personeller: Secenek[];
  veri?: CihazVeri; duzenleme?: boolean;
}) {
  const [tip, setTip] = useState(veri.cihaz_tipi ?? "S");

  return (
    <form action={action} className="kart space-y-6 p-6">
      {duzenleme && <input type="hidden" name="cihaz_id" value={veri.cihaz_id} />}

      <div>
        <label className="etiket">Cihaz Tipi</label>
        <div className="grid grid-cols-4 gap-2">
          {[["R", "Router"], ["S", "Switch"], ["F", "Firewall"], ["A", "Erişim Noktası"]].map(([k, ad]) => (
            <label key={k}
              className={`cursor-pointer rounded-lg border px-3 py-2.5 text-center text-sm transition ${
                tip === k ? "border-[#5b8fd9] bg-[#eef5fe] font-medium text-[#285696]" : "border-[#d4e1f0] text-[#516782] hover:bg-[#f6fafe]"
              } ${duzenleme && tip !== k ? "pointer-events-none opacity-40" : ""}`}>
              <input type="radio" name="cihaz_tipi" value={k} checked={tip === k}
                onChange={() => setTip(k)} className="sr-only" />
              {ad}
            </label>
          ))}
        </div>
        {duzenleme && <p className="mt-1 text-xs text-slate-400">Mevcut cihazın tipi sonradan değiştirilemez.</p>}
      </div>

      <div className="grid gap-4 md:grid-cols-3">
        <Alan ad="hostname" etiket="Hostname *" v={veri.hostname} gerekli />
        <Alan ad="seri_no" etiket="Seri No *" v={veri.seri_no} gerekli />
        <Alan ad="yonetim_ip" etiket="Yönetim IP" v={veri.yonetim_ip} ph="10.10.10.25" />
        <Secim ad="model_id" etiket="Model *" ops={modeller} v={veri.model_id} gerekli />
        <Secim ad="kabin_id" etiket="Kabin" ops={kabinler} v={veri.kabin_id} />
        <Secim ad="sorumlu_id" etiket="Sorumlu personel" ops={personeller} v={veri.sorumlu_id} />
        <Alan ad="firmware_surumu" etiket="Firmware sürümü" v={veri.firmware_surumu} />
        <Alan ad="satin_alma_tarihi" etiket="Satın alma tarihi" v={veri.satin_alma_tarihi} tip="date" />
        {duzenleme && (
          <div>
            <label className="etiket">Durum</label>
            <select name="durum" defaultValue={veri.durum} className="girdi">
              {["Aktif", "Çevrimdışı", "Bakımda", "Hurda"].map((d) => <option key={d}>{d}</option>)}
            </select>
          </div>
        )}
      </div>

      <div className="rounded-lg border border-[#e3edf8] bg-[#f7fbff] p-4">
        <div className="mb-3 text-xs font-semibold uppercase tracking-wide text-slate-500">
          Seçilen Tipe Özgü Özellikler
        </div>
        <div className="grid gap-4 md:grid-cols-3">
          {tip === "R" && (<>
            <div>
              <label className="etiket">Yönlendirme protokolü</label>
              <select name="protokol" defaultValue={veri.yonlendirme_protokolu ?? "OSPF"} className="girdi">
                {["Statik", "OSPF", "BGP", "EIGRP", "RIP"].map((p) => <option key={p}>{p}</option>)}
              </select>
            </div>
            <Alan ad="bgp_as_no" etiket="BGP AS No" v={veri.bgp_as_no} tip="number" />
          </>)}
          {tip === "S" && (<>
            <div>
              <label className="etiket">Katman</label>
              <select name="katman" defaultValue={veri.katman ?? 2} className="girdi">
                <option value="2">Katman 2</option><option value="3">Katman 3</option>
              </select>
            </div>
            <Kutu ad="poe" etiket="PoE desteği" v={veri.poe_destegi} />
          </>)}
          {tip === "F" && (<>
            <Alan ad="kural_sayisi" etiket="Kural sayısı" v={veri.kural_sayisi ?? 0} tip="number" />
            <Kutu ad="vpn" etiket="VPN desteği" v={veri.vpn_destegi ?? true} />
          </>)}
          {tip === "A" && (<>
            <div>
              <label className="etiket">Frekans bandı</label>
              <select name="frekans" defaultValue={veri.frekans_bandi ?? "2.4/5 GHz"} className="girdi">
                {["2.4 GHz", "5 GHz", "2.4/5 GHz", "6 GHz"].map((p) => <option key={p}>{p}</option>)}
              </select>
            </div>
            <Alan ad="ssid_sayisi" etiket="SSID sayısı" v={veri.ssid_sayisi ?? 1} tip="number" />
          </>)}
        </div>
      </div>

      <div className="flex justify-end">
        <button className="btn-ana">{duzenleme ? "Değişiklikleri kaydet" : "Cihazı ekle"}</button>
      </div>
    </form>
  );
}

function Alan({ ad, etiket, v, tip = "text", gerekli, ph }: {
  ad: string; etiket: string; v?: string | number | null; tip?: string; gerekli?: boolean; ph?: string;
}) {
  return (
    <div>
      <label className="etiket">{etiket}</label>
      <input name={ad} type={tip} defaultValue={v ?? ""} required={gerekli} placeholder={ph} className="girdi" />
    </div>
  );
}

function Secim({ ad, etiket, ops, v, gerekli }: {
  ad: string; etiket: string; ops: Secenek[]; v?: number | null; gerekli?: boolean;
}) {
  return (
    <div>
      <label className="etiket">{etiket}</label>
      <select name={ad} defaultValue={v ?? ""} required={gerekli} className="girdi">
        <option value="">- seçiniz -</option>
        {ops.map((o) => <option key={o.id} value={o.id}>{o.ad}</option>)}
      </select>
    </div>
  );
}

function Kutu({ ad, etiket, v }: { ad: string; etiket: string; v?: boolean }) {
  return (
    <label className="flex items-center gap-2 pt-6 text-sm text-slate-700">
      <input type="checkbox" name={ad} defaultChecked={v} className="h-4 w-4 accent-[#4f83cc]" />
      {etiket}
    </label>
  );
}
