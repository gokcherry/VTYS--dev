import { Pool, type QueryResultRow } from "pg";
import { connection } from "next/server";

// Tek bir bağlantı havuzu (geliştirme modunda yeniden yüklemelerde çoğalmasın diye global'de tutulur)
const globalForPg = globalThis as unknown as { pgPool?: Pool };

export const pool =
  globalForPg.pgPool ??
  new Pool({
    connectionString:
      process.env.DATABASE_URL ?? "postgres://postgres:postgres@localhost:5432/agenvanter",
    max: 10,
  });

if (process.env.NODE_ENV !== "production") globalForPg.pgPool = pool;

/**
 * Parametreli SQL sorgusu çalıştırır ve satırları döndürür.
 * Tüm sorgular elle yazılmış SQL'dir (Database-First, ORM yok).
 * Değerler her zaman $1, $2 ... parametreleriyle gönderilir (SQL injection'a karşı).
 */
export async function sql<T extends QueryResultRow = QueryResultRow>(
  text: string,
  params: unknown[] = [],
): Promise<T[]> {
  await connection(); // sayfanın derleme sırasında değil, her istekte veritabanından okunmasını sağlar
  const res = await pool.query<T>(text, params);
  return res.rows;
}

/** Tek satır döndüren sorgular için kısayol */
export async function sqlOne<T extends QueryResultRow = QueryResultRow>(
  text: string,
  params: unknown[] = [],
): Promise<T | undefined> {
  const rows = await sql<T>(text, params);
  return rows[0];
}
