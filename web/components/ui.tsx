import Link from "next/link";

export type Arama = Promise<Record<string, string | string[] | undefined>>;

export function tekil(v: string | string[] | undefined): string {
  return Array.isArray(v) ? (v[0] ?? "") : (v ?? "");
}

export function Baslik({
  baslik,
  aciklama,
  children,
}: {
  baslik: string;
  aciklama?: string;
  children?: React.ReactNode;
}) {
  return (
    <div className="mb-6 flex flex-wrap items-end justify-between gap-4">
      <div>
        <h1 className="text-[26px] font-semibold tracking-[-0.02em] text-[#1a2e47]">{baslik}</h1>
        {aciklama && <p className="mt-1 text-[14px] leading-relaxed text-[#5c728c]">{aciklama}</p>}
      </div>
      <div className="flex gap-2">{children}</div>
    </div>
  );
}

/** Server action sonrası URL'deki ?ok= / ?hata= mesajını gösterir */
export function Bildirim({ ok, hata }: { ok?: string; hata?: string }) {
  if (!ok && !hata) return null;
  return (
    <div
      className={`mb-5 rounded-lg border px-4 py-3 text-sm ${
        hata ? "border-[#f5c8ce] bg-[#fef2f3] text-[#a93847]" : "border-[#c4e8d8] bg-[#eefaf4] text-[#22664b]"
      }`}
    >
      {hata ? <b>Hata: </b> : <b>✓ </b>}
      {hata || ok}
    </div>
  );
}

const renkler: Record<string, string> = {
  Aktif: "bg-[#ebf8f2] text-[#267355] ring-[#c4ead9]",
  "Çevrimdışı": "bg-[#fef1f2] text-[#be4352] ring-[#f7cdd2]",
  "Bakımda": "bg-[#fef7eb] text-[#a36a1f] ring-[#f5dfb8]",
  Hurda: "bg-[#f1f5f9] text-[#64748b] ring-[#dce4ee]",
  Kritik: "bg-[#fef1f2] text-[#be4352] ring-[#f7cdd2]",
  "Uyarı": "bg-[#fef7eb] text-[#a36a1f] ring-[#f5dfb8]",
  Bilgi: "bg-[#edf5fe] text-[#3368ad] ring-[#cbe0fa]",
  "Açık": "bg-[#fef1f2] text-[#be4352] ring-[#f7cdd2]",
  "Çözüldü": "bg-[#ebf8f2] text-[#267355] ring-[#c4ead9]",
  Router: "bg-[#f1f0fe] text-[#5750a8] ring-[#d8d5fa]",
  Switch: "bg-[#ebf4fe] text-[#2f66ad] ring-[#c6defa]",
  Firewall: "bg-[#fef3ee] text-[#b45537] ring-[#f7d5c6]",
  "Erişim Noktası": "bg-[#ebf8f7] text-[#267170] ring-[#c1e6e4]",
};

export function Rozet({ deger }: { deger: string | null | undefined }) {
  if (!deger) return <span className="text-slate-400">-</span>;
  return (
    <span
      className={`inline-flex items-center rounded-full px-2 py-0.5 text-xs font-medium ring-1 ring-inset ${
        renkler[deger] ?? "bg-slate-50 text-slate-600 ring-slate-200"
      }`}
    >
      {deger}
    </span>
  );
}

export function Bos({ mesaj = "Kayıt bulunamadı." }: { mesaj?: string }) {
  return <div className="px-5 py-10 text-center text-sm text-slate-400">{mesaj}</div>;
}

export function GeriLink({ href, children }: { href: string; children: React.ReactNode }) {
  return (
    <Link href={href} className="mb-3 inline-block text-sm text-slate-500 hover:text-slate-800">
      ← {children}
    </Link>
  );
}

export const tipAdi: Record<string, string> = {
  R: "Router",
  S: "Switch",
  F: "Firewall",
  A: "Erişim Noktası",
};

export function tarih(d: Date | string | null | undefined, saatli = true): string {
  if (!d) return "-";
  const t = new Date(d);
  return saatli
    ? t.toLocaleString("tr-TR", { dateStyle: "short", timeStyle: "short" })
    : t.toLocaleDateString("tr-TR");
}

/** <input type="date"> için YYYY-MM-DD */
export function tarihGirdi(d: Date | string | null | undefined): string {
  if (!d) return "";
  const t = new Date(d);
  const p = (n: number) => String(n).padStart(2, "0");
  return `${t.getFullYear()}-${p(t.getMonth() + 1)}-${p(t.getDate())}`;
}
