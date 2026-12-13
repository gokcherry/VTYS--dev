import { redirect } from "next/navigation";
import { revalidatePath } from "next/cache";

/** PostgreSQL hatasını kullanıcıya gösterilecek Türkçe mesaja çevirir */
export function hataMesaji(e: unknown): string {
  const err = e as { code?: string; message?: string; detail?: string; constraint?: string };
  switch (err.code) {
    case "23505":
      return `Bu kayıt zaten var (benzersizlik kısıtı: ${err.constraint}).`;
    case "23503":
      return "Bu kayıt başka kayıtlar tarafından kullanılıyor ya da bağlı kayıt bulunamadı (yabancı anahtar kısıtı).";
    case "23514":
      return `Girilen değer kurala uymuyor (CHECK kısıtı: ${err.constraint}).`;
    case "23P01":
      return "Bu alt ağ mevcut bir alt ağ ile çakışıyor.";
    case "22P02":
      return "Geçersiz değer biçimi: " + err.message;
    case "P0001": // RAISE EXCEPTION ile tetikleyici/yordamdan gelen mesaj
      return err.message ?? "Veritabanı kuralı ihlali.";
    default:
      return err.message ?? "Bilinmeyen hata";
  }
}

/**
 * Bir veritabanı işlemini çalıştırır; başarıda ?ok=..., hatada ?hata=... ile
 * ilgili sayfaya yönlendirir. Böylece tetikleyicilerden gelen hatalar ekranda görünür.
 */
export async function islem<T>(
  donus: string,
  basariMesaji: string,
  fn: () => Promise<T>,
  basariDonus?: string | ((sonuc: T) => string),
): Promise<never> {
  let hedef: string;
  try {
    const sonuc = await fn();
    revalidatePath("/", "layout");
    const yer = typeof basariDonus === "function" ? basariDonus(sonuc) : (basariDonus ?? donus);
    hedef = ekle(yer, "ok", basariMesaji);
  } catch (e) {
    hedef = ekle(donus, "hata", hataMesaji(e));
  }
  redirect(hedef);
}

function ekle(url: string, k: string, v: string) {
  return url + (url.includes("?") ? "&" : "?") + k + "=" + encodeURIComponent(v);
}

/** FormData'dan boş string'leri null'a çevirerek değer okur */
export function al(fd: FormData, ad: string): string | null {
  const v = fd.get(ad);
  if (v === null) return null;
  const s = String(v).trim();
  return s === "" ? null : s;
}
