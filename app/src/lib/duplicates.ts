import { itemsTotal, type Receipt } from './types';

/**
 * 重复小票检测。
 *
 * 同一张小票被拍了两次时，店名常常被 OCR 读成不一样的，所以不看店名，只看：
 * 结账时间精确到秒完全相同，并且总金额相同。
 */

type Comparable = Pick<Receipt, 'date' | 'items' | 'printedTotal'> & { id?: string };

const second = (iso: string) => Math.floor(new Date(iso).getTime() / 1000);

export const pairKey = (a: string, b: string) => (a < b ? `${a}|${b}` : `${b}|${a}`);

/** 一组 ID 两两组成的「不是重复」记录。 */
export function pairsOf(ids: string[]): string[] {
  const out: string[] = [];
  for (let i = 0; i < ids.length; i++) for (let j = i + 1; j < ids.length; j++) out.push(pairKey(ids[i], ids[j]));
  return out;
}

function sameAmount(a: Comparable, b: Comparable): boolean {
  if (itemsTotal(a.items) === itemsTotal(b.items)) return true;
  return a.printedTotal > 0 && a.printedTotal === b.printedTotal;
}

export function isDuplicate(a: Comparable, b: Comparable): boolean {
  return second(a.date) === second(b.date) && sameAmount(a, b);
}

/** 保存新小票前：找出和它重复的已有小票（用户说过「保留两张」的不算）。 */
export function findDuplicatesFor(candidate: Comparable, receipts: Receipt[], ignored: Set<string>): Receipt[] {
  return receipts.filter(
    (r) => r.id !== candidate.id && isDuplicate(candidate, r) && !(candidate.id && ignored.has(pairKey(candidate.id, r.id))),
  );
}

/** 扫描全部历史数据，返回疑似重复的组合（每组至少两张）。 */
export function findDuplicateGroups(receipts: Receipt[], ignored: Set<string>): Receipt[][] {
  const bySecond = new Map<number, Receipt[]>();
  for (const r of receipts) {
    const k = second(r.date);
    bySecond.set(k, [...(bySecond.get(k) ?? []), r]);
  }
  const groups: Receipt[][] = [];
  for (const list of bySecond.values()) {
    if (list.length < 2) continue;
    // 同一秒里可能有好几张：把两两重复的连成一组。
    const parent = list.map((_, i) => i);
    const find = (i: number): number => (parent[i] === i ? i : (parent[i] = find(parent[i])));
    for (let i = 0; i < list.length; i++) {
      for (let j = i + 1; j < list.length; j++) {
        if (sameAmount(list[i], list[j]) && !ignored.has(pairKey(list[i].id, list[j].id))) parent[find(i)] = find(j);
      }
    }
    const sets = new Map<number, Receipt[]>();
    list.forEach((r, i) => sets.set(find(i), [...(sets.get(find(i)) ?? []), r]));
    for (const g of sets.values()) if (g.length > 1) groups.push(g);
  }
  return groups.sort((a, b) => b[0].date.localeCompare(a[0].date));
}
