/**
 * 1 个 `from` 合多少 `to`（欧洲央行参考汇率）。给了 `date` 就用消费当天的
 * （周末和节假日是之前最近的工作日）；没给或是今天以后，用最新的。拿不到返回 null。
 */
export async function fetchRate(from: string, to: string, date?: string): Promise<number | null> {
  if (from === to) return 1;
  if (!/^[A-Z]{3}$/.test(from)) return null;
  const d = date ? new Date(date) : null;
  const pad = (n: number) => String(n).padStart(2, '0');
  const day = d && d.getTime() < Date.now() ? `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}` : 'latest';
  const abort = new AbortController();
  const timer = setTimeout(() => abort.abort(), 8000);
  try {
    const res = await fetch(`https://api.frankfurter.dev/v1/${day}?base=${from}&symbols=${to}`, { signal: abort.signal });
    if (!res.ok) return null;
    const rate = ((await res.json()) as { rates?: Record<string, number> }).rates?.[to];
    return typeof rate === 'number' && rate > 0 ? rate : null;
  } catch {
    return null;
  } finally {
    clearTimeout(timer);
  }
}
