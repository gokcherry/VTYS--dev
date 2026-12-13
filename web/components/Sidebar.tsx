"use client";
import Link from "next/link";
import { usePathname } from "next/navigation";

const menu = [
  { href: "/", ad: "Gösterge Paneli" },
  { href: "/cihazlar", ad: "Cihazlar" },
  { href: "/alt-aglar", ad: "Alt Ağlar" },
  { href: "/izleme", ad: "İzleme" },
  { href: "/alarmlar", ad: "Alarmlar" },
  { href: "/bakim", ad: "Bakım Kayıtları" },
  { href: "/lokasyonlar", ad: "Lokasyonlar" },
  { href: "/personel", ad: "Personel" },
  { href: "/tanimlar", ad: "Tanımlar" },
  { href: "/log", ad: "Değişiklik Günlüğü" },
];

export default function Sidebar() {
  const yol = usePathname();
  return (
    <header className="sticky top-0 z-30 border-b border-[#dce6f2] bg-white/95 backdrop-blur">
      <div className="mx-auto max-w-7xl px-6">
        <div className="flex h-15 items-center justify-between border-b border-[#edf3fa]">
          <Link href="/" className="flex items-center gap-3">
            <div className="flex h-9 w-9 items-center justify-center rounded-xl bg-gradient-to-br from-[#6da0e6] to-[#4a7ec7] text-[13px] font-semibold tracking-wide text-white shadow-xs">
              AE
            </div>
            <div>
              <div className="text-[15px] font-semibold tracking-[-0.01em] text-[#1c314d]">Ağ Envanter</div>
              <div className="text-[12px] text-[#6b819c]">Ağ Envanteri ve İzleme Sistemi</div>
            </div>
          </Link>
          <span className="rounded-full bg-[#edf4fc] px-3 py-1 text-[11.5px] font-medium text-[#3b6bb0] ring-1 ring-inset ring-[#d5e5f8]">
            PostgreSQL · BSM 211
          </span>
        </div>

        <nav className="flex items-center gap-1 overflow-x-auto py-2">
          {menu.map((m) => {
            const aktif = m.href === "/" ? yol === "/" : yol.startsWith(m.href);
            return (
              <Link
                key={m.href}
                href={m.href}
                className={`shrink-0 rounded-lg px-3.5 py-1.5 text-[13.5px] transition ${
                  aktif
                    ? "bg-[#e8f1fc] font-medium text-[#24508e] ring-1 ring-inset ring-[#c9dff8]"
                    : "text-[#4f6580] hover:bg-[#f2f7fd] hover:text-[#24508e]"
                }`}
              >
                {m.ad}
              </Link>
            );
          })}
        </nav>
      </div>
    </header>
  );
}
