import { CURRENCIES, type CurrencyCode } from './currency';
import type { Income, Receipt, ReceiptItem } from './types';

/**
 * 切换记账货币。每笔记录都记住原币种和原金额，永远从原始金额换算，
 * 用过的汇率也记下来，所以来回切换不会累积误差。
 */
export type RateLookup = (from: string, to: string, date: string) => Promise<number>;

const minor = (major: number, c: CurrencyCode) => Math.round(major * 10 ** CURRENCIES[c].decimals);
const major = (value: number, c: CurrencyCode) => value / 10 ** CURRENCIES[c].decimals;

/** 原金额还对得上现在的金额就用它；改过金额的从现在的金额反算。 */
function original(value: number, orig: number | undefined, rate: number, from: CurrencyCode): number {
  if (orig !== undefined && Math.abs(minor(orig * rate, from) - value) <= 1) return orig;
  return Math.round((major(value, from) / rate) * 100) / 100;
}

type Shape = Pick<Receipt, 'items' | 'printedTotal' | 'fx' | 'origTotal'>;

/**
 * 把一张小票从记账货币 `from` 换到 `to`。`code` 是原币种，`rate` 是 1 个原币种合多少 `to`。
 */
export function applyRate<T extends Shape>(r: T, from: CurrencyCode, to: CurrencyCode, code: string, rate: number): T {
  const old = r.fx?.rate ?? 1;
  const items: ReceiptItem[] = r.items.map((i) => {
    const orig = original(i.price, i.origPrice, old, from);
    return { ...i, origPrice: orig, price: minor(orig * rate, to) };
  });
  const origTotal = r.printedTotal ? original(r.printedTotal, r.origTotal, old, from) : undefined;
  const matched = r.printedTotal === r.items.reduce((s, i) => s + i.price, 0);
  // 原来对得上的合计，换算后也要对得上（逐项四舍五入会差零头）。
  const printedTotal = !r.printedTotal
    ? 0
    : matched
      ? items.reduce((s, i) => s + i.price, 0)
      : minor((origTotal ?? 0) * rate, to);
  const rates = { ...r.fx?.rates, ...(r.fx ? { [from]: r.fx.rate } : null), [to]: rate };
  return { ...r, items, printedTotal, origTotal, fx: { code, rate, rates } };
}

async function convertReceipt(r: Receipt, from: CurrencyCode, to: CurrencyCode, lookup: RateLookup): Promise<Receipt> {
  const code = r.fx?.code ?? from;
  const rate = code === to ? 1 : (r.fx?.rates?.[to] ?? (await lookup(code, to, r.date)));
  const next = applyRate(r, from, to, code, rate);
  if (r.mergeBackup) {
    const removed: Receipt[] = [];
    for (const x of r.mergeBackup.removed) removed.push(await convertReceipt(x, from, to, lookup));
    next.mergeBackup = {
      at: r.mergeBackup.at,
      previous: await convertReceipt(r.mergeBackup.previous, from, to, lookup),
      removed,
    };
  }
  return next;
}

async function convertIncome(i: Income, from: CurrencyCode, to: CurrencyCode, lookup: RateLookup): Promise<Income> {
  const code = i.orig?.code ?? from;
  const old = i.orig?.rate ?? 1;
  const amount = original(i.amount, i.orig?.amount, old, from);
  const rate = code === to ? 1 : (i.orig?.rates?.[to] ?? (await lookup(code, to, i.date)));
  const rates = { ...i.orig?.rates, [from]: old, [to]: rate };
  return { ...i, amount: minor(amount * rate, to), orig: { code, amount, rate, rates } };
}

/** 全部换算成功才返回；任何一个汇率拿不到就抛错，数据保持原样。 */
export async function convertAll(
  data: { receipts: Receipt[]; incomes: Income[] },
  from: CurrencyCode,
  to: CurrencyCode,
  lookup: RateLookup,
): Promise<{ receipts: Receipt[]; incomes: Income[] }> {
  const cache = new Map<string, Promise<number>>();
  const cached: RateLookup = (a, b, date) => {
    const key = `${a}-${b}-${date.slice(0, 10)}`;
    let hit = cache.get(key);
    if (!hit) cache.set(key, (hit = lookup(a, b, date)));
    return hit;
  };
  const receipts: Receipt[] = [];
  for (const r of data.receipts) receipts.push(await convertReceipt(r, from, to, cached));
  const incomes: Income[] = [];
  for (const i of data.incomes) incomes.push(await convertIncome(i, from, to, cached));
  return { receipts, incomes };
}
