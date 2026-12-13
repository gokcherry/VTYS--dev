"use client";

/** Silme gibi geri alınamaz işlemlerden önce onay ister */
export default function OnayButon({
  children,
  mesaj = "Bu kaydı silmek istediğinize emin misiniz?",
  className = "btn-tehlike btn-kucuk",
}: {
  children: React.ReactNode;
  mesaj?: string;
  className?: string;
}) {
  return (
    <button
      type="submit"
      className={className}
      onClick={(e) => {
        if (!confirm(mesaj)) e.preventDefault();
      }}
    >
      {children}
    </button>
  );
}
