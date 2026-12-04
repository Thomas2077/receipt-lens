import { addMonths, sameMonth } from './format';
import {
  GROUPS,
  groupOf,
  itemsTotal,
  unitPrice,
  type Category,
  type CategoryGroup,
  type Income,
  type Receipt,
  type ReceiptItem,
} from './types';

export const receiptTotal = (r: Receipt) => itemsTotal(r.items);

export function receiptsIn(receipts: Receipt[], month: Date, upToDay?: number): Receipt[] {
  return receipts
    .filter((r) => {
      const d = new Date(r.date);
      return sameMonth(d, month) && (upToDay === undefined || d.getDate() <= upToDay);
    })
    .sort((a, b) => b.date.localeCompare(a.date));
}

export function totalIn(receipts: Receipt[], month: Date, upToDay?: number): number {
  return receiptsIn(receipts, month, upToDay).reduce((s, r) => s + receiptTotal(r), 0);
}

/** 与上月相比的变化率；本月还没过完时和上月同期比。上月没有数据时为 null。 */
export function changeRate(receipts: Receipt[], month: Date, now = new Date()): number | null {
  const upToDay = sameMonth(month, now) ? now.getDate() : undefined;
  const prev = totalIn(receipts, addMonths(month, -1), upToDay);
  if (prev <= 0) return null;
  return (totalIn(receipts, month, upToDay) - prev) / prev;
}

function groupTotalsOf(receipts: Receipt[]): Map<CategoryGroup, number> {
  const totals = new Map<CategoryGroup, number>();
  for (const r of receipts) {
    for (const i of r.items) totals.set(groupOf(i.category), (totals.get(groupOf(i.category)) ?? 0) + i.price);
  }
  return totals;
}

export function groupTotals(receipts: Receipt[], month: Date): [CategoryGroup, number][] {
  return [...groupTotalsOf(receiptsIn(receipts, month)).entries()].filter(([, v]) => v > 0).sort((a, b) => b[1] - a[1]);
}

// MARK: - 收入

export function incomesIn(incomes: Income[], month: Date): Income[] {
  return incomes.filter((i) => sameMonth(new Date(i.date), month)).sort((a, b) => b.date.localeCompare(a.date));
}

export function incomeTotalIn(incomes: Income[], month: Date): number {
  return incomesIn(incomes, month).reduce((s, i) => s + i.amount, 0);
}

// MARK: - 日历

export interface DayTotal {
  expense: number;
  income: number;
  receipts: Receipt[];
  incomes: Income[];
}

/** 这个月每一天的支出和收入（key 是几号）。 */
export function dailyTotals(receipts: Receipt[], incomes: Income[], month: Date): Map<number, DayTotal> {
  const days = new Map<number, DayTotal>();
  const day = (d: Date) => {
    const k = d.getDate();
    const v = days.get(k) ?? { expense: 0, income: 0, receipts: [], incomes: [] };
    days.set(k, v);
    return v;
  };
  for (const r of receiptsIn(receipts, month)) {
    const v = day(new Date(r.date));
    v.expense += receiptTotal(r);
    v.receipts.push(r);
  }
  for (const i of incomesIn(incomes, month)) {
    const v = day(new Date(i.date));
    v.income += i.amount;
    v.incomes.push(i);
  }
  return days;
}

// MARK: - 统计图表

export interface GroupRow {
  group: CategoryGroup;
  value: number;
  /** 对比期（上个月 / 上一年）的金额 */
  prev: number;
  /** 占总额的比例 0..1 */
  share: number;
  /** 变化率；对比期为 0 时是 null */
  change: number | null;
}

export interface GroupComparison {
  total: number;
  prevTotal: number;
  change: number | null;
  rows: GroupRow[];
}

const rate = (now: number, prev: number) => (prev > 0 ? (now - prev) / prev : null);

function compareGroups(current: Receipt[], previous: Receipt[]): GroupComparison {
  const now = groupTotalsOf(current);
  const before = groupTotalsOf(previous);
  const total = [...now.values()].reduce((s, v) => s + v, 0);
  const prevTotal = [...before.values()].reduce((s, v) => s + v, 0);
  const rows = GROUPS.map((group) => {
    const value = now.get(group) ?? 0;
    const prev = before.get(group) ?? 0;
    return { group, value, prev, share: total > 0 ? value / total : 0, change: rate(value, prev) };
  })
    .filter((r) => r.value > 0 || r.prev > 0)
    .sort((a, b) => b.value - a.value || b.prev - a.prev);
  return { total, prevTotal, change: rate(total, prevTotal), rows };
}

/** 月度分类：和上个月比。本月还没过完时，上个月只算到同一天（同期对比）。 */
export function monthComparison(receipts: Receipt[], month: Date, now = new Date()): GroupComparison & { samePeriod: boolean } {
  const samePeriod = sameMonth(month, now);
  const upToDay = samePeriod ? now.getDate() : undefined;
  return {
    ...compareGroups(receiptsIn(receipts, month), receiptsIn(receipts, addMonths(month, -1), upToDay)),
    samePeriod,
  };
}

const inYear = (receipts: Receipt[], year: number) => receipts.filter((r) => new Date(r.date).getFullYear() === year);

/** 年度分类汇总：和上一年比。 */
export function yearComparison(receipts: Receipt[], year: number): GroupComparison {
  return compareGroups(inYear(receipts, year), inYear(receipts, year - 1));
}

/** 一年 12 个月里每个大类的支出。 */
export function yearMonthly(receipts: Receipt[], year: number): Record<CategoryGroup, number[]> {
  const out = Object.fromEntries(GROUPS.map((g) => [g, Array<number>(12).fill(0)])) as Record<CategoryGroup, number[]>;
  for (const r of inYear(receipts, year)) {
    const m = new Date(r.date).getMonth();
    for (const i of r.items) out[groupOf(i.category)][m] += i.price;
  }
  return out;
}

/** 有数据的年份（从新到旧），至少包含今年。 */
export function dataYears(receipts: Receipt[], now = new Date()): number[] {
  const years = new Set([now.getFullYear(), ...receipts.map((r) => new Date(r.date).getFullYear())]);
  return [...years].sort((a, b) => b - a);
}

/** 某个月某个大类的全部商品（饼图点开后的明细）。 */
export function groupItems(receipts: Receipt[], month: Date, group: CategoryGroup): { receipt: Receipt; item: ReceiptItem }[] {
  return receiptsIn(receipts, month).flatMap((receipt) =>
    receipt.items.filter((i) => groupOf(i.category) === group).map((item) => ({ receipt, item })),
  );
}

export function storeVisits(receipts: Receipt[]): { store: string; visits: number; total: number }[] {
  const map = new Map<string, { visits: number; total: number }>();
  for (const r of receipts) {
    const v = map.get(r.store) ?? { visits: 0, total: 0 };
    map.set(r.store, { visits: v.visits + 1, total: v.total + receiptTotal(r) });
  }
  return [...map.entries()].map(([store, v]) => ({ store, ...v })).sort((a, b) => b.visits - a.visits);
}

// MARK: - 商品主表与价格历史

export interface PricePoint {
  store: string;
  date: string;
  price: number;
}

export interface ProductSummary {
  id: string;
  japaneseName: string;
  chineseName: string;
  /** 分类标签（取最近一次购买时的分类）。 */
  category: Category;
  history: PricePoint[];
}

export function products(receipts: Receipt[]): ProductSummary[] {
  const map = new Map<string, ProductSummary>();
  const latest = new Map<string, string>();
  for (const r of receipts) {
    for (const i of r.items) {
      if (!i.productId) continue;
      const p: ProductSummary = map.get(i.productId) ?? {
        id: i.productId,
        japaneseName: i.originalName,
        chineseName: i.translatedName,
        category: i.category,
        history: [],
      };
      p.history.push({ store: r.store, date: r.date, price: unitPrice(i) });
      if (r.date >= (latest.get(i.productId) ?? '')) {
        latest.set(i.productId, r.date);
        p.category = i.category;
      }
      map.set(i.productId, p);
    }
  }
  for (const p of map.values()) p.history.sort((a, b) => a.date.localeCompare(b.date));
  return [...map.values()].sort((a, b) => b.history.length - a.history.length);
}

// MARK: - 标签与关键字搜索

const norm = (s: string) => s.normalize('NFKC').toLowerCase().replace(/\s/g, '');

/** 商品是否匹配关键字：日文名、中文名、分类标签（如 日用品）和大类（如 食材）都能搜。 */
export function itemMatches(i: Pick<ReceiptItem, 'originalName' | 'translatedName' | 'category'>, keyword: string): boolean {
  const k = norm(keyword);
  if (!k) return true;
  return [i.originalName, i.translatedName, i.category, groupOf(i.category)].some((f) => norm(f).includes(k));
}

export function productMatches(p: ProductSummary, keyword: string): boolean {
  return itemMatches({ originalName: p.japaneseName, translatedName: p.chineseName, category: p.category }, keyword);
}

/** 小票是否匹配关键字：店名或任何一件商品匹配就算。 */
export function receiptMatches(r: Receipt, keyword: string): boolean {
  const k = norm(keyword);
  if (!k) return true;
  return norm(r.store).includes(k) || r.items.some((i) => itemMatches(i, keyword));
}

/** 数据里出现过的分类标签，按商品数量从多到少。 */
export function categoryTags(receipts: Receipt[]): { category: Category; count: number }[] {
  const counts = new Map<Category, number>();
  for (const r of receipts) for (const i of r.items) counts.set(i.category, (counts.get(i.category) ?? 0) + 1);
  return [...counts.entries()].map(([category, count]) => ({ category, count })).sort((a, b) => b.count - a.count);
}

/**
 * 价格页用的历史：近 6 个月有记录就用近 6 个月；否则用最后一次购买前的 6 个月
 * （很久以前买的东西也能看到）。
 */
export function displayHistory(p: ProductSummary, now = new Date()): { history: PricePoint[]; anchor: Date; recent: boolean } {
  const recent = recentHistory(p, 6, now);
  if (recent.length) return { history: recent, anchor: now, recent: true };
  const last = p.history.length ? new Date(p.history[p.history.length - 1].date) : now;
  return { history: recentHistory(p, 6, last), anchor: last, recent: false };
}

/** 近 n 个月的历史。 */
export function recentHistory(p: ProductSummary, months = 6, now = new Date()): PricePoint[] {
  const from = addMonths(now, -(months - 1));
  return p.history.filter((h) => new Date(h.date) >= from);
}

/** 每月一个点：取当月的最低单价。 */
export function monthlySeries(history: PricePoint[], months = 6, now = new Date()) {
  return Array.from({ length: months }, (_, k) => {
    const month = addMonths(now, k - (months - 1));
    const prices = history.filter((h) => sameMonth(new Date(h.date), month)).map((h) => h.price);
    return { month, price: prices.length ? Math.min(...prices) : null };
  });
}

/** 每家店最近一次的价格，从低到高。 */
export function cheapestStores(history: PricePoint[]): { store: string; price: number }[] {
  const latest = new Map<string, number>();
  for (const h of history) latest.set(h.store, h.price);
  return [...latest.entries()].map(([store, price]) => ({ store, price })).sort((a, b) => a.price - b.price);
}

/** 最早一次 → 最近一次的涨跌幅。 */
export function priceChange(history: PricePoint[], now = new Date()): number | null {
  const series = monthlySeries(history, 6, now).filter((s) => s.price !== null) as { price: number }[];
  if (series.length < 2) return null;
  const first = series[0].price;
  const last = series[series.length - 1].price;
  return first > 0 ? (last - first) / first : null;
}

export function matchItems(receipts: Receipt[], keyword: string): ReceiptItem[] {
  if (!keyword.trim()) return [];
  return receipts.flatMap((r) => r.items.filter((i) => itemMatches(i, keyword)));
}
