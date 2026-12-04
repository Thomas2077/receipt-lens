import { addMonths, fmt, yen } from './format';
import {
  cheapestStores,
  priceChange,
  products,
  receiptsIn,
  receiptTotal,
  recentHistory,
  storeVisits,
  totalIn,
} from './stats';
import { CATEGORIES, GROUPS, groupOf, type Category, type CategoryGroup, type Receipt, type ReceiptItem } from './types';

/**
 * 本地版「AI 助手」：先识别问题意图，再决定调用哪个查询工具（查支出、查价格走势、比较店铺、查预算），
 * 最后把结果组织成文字 + 小图表。以后接入后台的大模型 agent 时，只需要替换 `ask()`，
 * 工具函数可以原样作为 agent 的 tools。
 */

export type Segment = string | { bold: string };

export interface ChartBar {
  label: string;
  value: number;
  highlight?: boolean;
}

export interface AnswerChart {
  title: string;
  bars: ChartBar[];
}

export interface Answer {
  segments: Segment[];
  chart?: AnswerChart;
  /** 调用过的工具名，便于调试。 */
  tools: string[];
}

export interface Context {
  receipts: Receipt[];
  budget: number;
  now?: Date;
}

export const SUGGESTIONS = ['这个月零食花了多少？', '哪家超市最常去？', '外食怎么省一点？', '这个月还能花多少？'];

const ALIASES: Record<string, Category | CategoryGroup> = {
  交通: '交通',
  电车: '交通',
  车费: '交通',
  衣服: '服装',
  服装: '服装',
  零食: '零食',
  饮料: '饮料',
  外食: '外食',
  外卖: '外食',
  餐厅: '外食',
  吃饭: '外食',
  食材: '食材',
  买菜: '食材',
  日用: '日用品',
  肉: '肉类',
  菜: '蔬菜',
  鸡蛋: '蛋',
};

// MARK: - 工具

/** 工具：查某个分类在某段时间的支出。 */
function querySpending(ctx: Context, month: Date, match: (i: ReceiptItem) => boolean, upToDay?: number) {
  const items = receiptsIn(ctx.receipts, month, upToDay).flatMap((r) => r.items.filter(match));
  const total = items.reduce((s, i) => s + i.price, 0);
  const counts = new Map<string, number>();
  for (const i of items) counts.set(i.originalName, (counts.get(i.originalName) ?? 0) + i.quantity);
  const top = [...counts.entries()].sort((a, b) => b[1] - a[1])[0];
  return { total, count: items.length, top };
}

/** 工具：查预算。 */
function queryBudget(ctx: Context, now: Date) {
  const spent = totalIn(ctx.receipts, now);
  const daysInMonth = new Date(now.getFullYear(), now.getMonth() + 1, 0).getDate();
  const daysLeft = daysInMonth - now.getDate() + 1;
  const remaining = ctx.budget - spent;
  return { spent, remaining, daysLeft, perDay: Math.floor(Math.max(remaining, 0) / daysLeft) };
}

/** 工具：比较店铺。 */
function compareStores(ctx: Context, month?: Date) {
  return storeVisits(month ? receiptsIn(ctx.receipts, month) : ctx.receipts);
}

/** 工具：查价格走势。 */
function queryPrice(ctx: Context, keyword: string) {
  const all = products(ctx.receipts);
  return all.find((p) => p.japaneseName.includes(keyword) || p.chineseName.includes(keyword)) ?? null;
}

// MARK: - 意图识别

function findCategory(q: string): { label: string; match: (i: ReceiptItem) => boolean } | null {
  for (const g of GROUPS) {
    if (q.includes(g)) return { label: g, match: (i) => groupOf(i.category) === g };
  }
  for (const [alias, target] of Object.entries(ALIASES)) {
    if (!q.includes(alias)) continue;
    if ((GROUPS as readonly string[]).includes(target)) return { label: target, match: (i) => groupOf(i.category) === target };
    return { label: target, match: (i) => i.category === target };
  }
  const c = CATEGORIES.find((c) => q.includes(c));
  return c ? { label: c, match: (i) => i.category === c } : null;
}

function findProductKeyword(ctx: Context, q: string): string | null {
  for (const p of products(ctx.receipts)) {
    const zhCore = p.chineseName.split(' ')[0];
    const jpCore = p.japaneseName.split(' ')[0];
    if ((zhCore.length >= 2 && q.includes(zhCore)) || (jpCore.length >= 1 && q.includes(jpCore))) return jpCore;
  }
  return null;
}

export function ask(question: string, ctx: Context): Answer {
  const now = ctx.now ?? new Date();
  const q = question.replace(/\s/g, '');
  const lastMonth = /上个?月/.test(q);
  const month = lastMonth ? addMonths(now, -1) : now;
  const monthName = fmt.month(month);

  // 预算
  if (/预算|还能花|剩多少|还剩/.test(q)) {
    const b = queryBudget(ctx, now);
    if (b.remaining >= 0) {
      return {
        tools: ['queryBudget'],
        segments: [
          `这个月预算 `, { bold: yen(ctx.budget) }, `，已经花了 `, { bold: yen(b.spent) }, `，还能花 `,
          { bold: yen(b.remaining) }, `。离月底还有 ${b.daysLeft} 天，平均每天可以花 `, { bold: yen(b.perDay) }, `。`,
        ],
        chart: {
          title: '本月预算',
          bars: [
            { label: '已花', value: b.spent, highlight: true },
            { label: '剩余', value: b.remaining },
          ],
        },
      };
    }
    return {
      tools: ['queryBudget'],
      segments: [`这个月已经花了 `, { bold: yen(b.spent) }, `，超出预算 `, { bold: yen(-b.remaining) }, `。剩下 ${b.daysLeft} 天尽量只买必需品吧。`],
    };
  }

  // 店铺
  if (/哪家|超市|店|常去/.test(q) && !/便宜|价格/.test(q)) {
    const visits = compareStores(ctx, month).slice(0, 4);
    if (!visits.length) return { tools: ['compareStores'], segments: [`${monthName}还没有小票记录。`] };
    const top = visits[0];
    return {
      tools: ['compareStores'],
      segments: [
        `${monthName}去得最多的是 ${top.store}，一共 ${top.visits} 次，花了 `, { bold: yen(top.total) },
        `。平均每次 `, { bold: yen(Math.round(top.total / top.visits)) }, `。`,
      ],
      chart: {
        title: `${monthName} · 各店铺去的次数`,
        bars: visits.map((v, i) => ({ label: v.store, value: v.visits, highlight: i === 0 })),
      },
    };
  }

  // 商品价格
  const productWord = findProductKeyword(ctx, q);
  if (productWord && /价格|多少钱|涨|便宜|贵|最低/.test(q)) {
    const p = queryPrice(ctx, productWord);
    if (p) {
      const hist = recentHistory(p, 6, now);
      const stores = cheapestStores(hist);
      const change = priceChange(hist);
      const last = hist[hist.length - 1];
      const segs: Segment[] = [`${p.japaneseName}（${p.chineseName}）最近一次是 `, { bold: yen(last.price) }, `（${last.store}）。`];
      if (change !== null) segs.push(`近 6 个月${change >= 0 ? '涨了' : '降了'} `, { bold: `${Math.abs(Math.round(change * 100))}%` }, `。`);
      if (stores.length > 1) segs.push(`最便宜的是 ${stores[0].store}，`, { bold: yen(stores[0].price) }, `。`);
      return {
        tools: ['queryPrice', 'compareStores'],
        segments: segs,
        chart: { title: `${p.japaneseName} · 各店价格`, bars: stores.map((s, i) => ({ label: s.store, value: s.price, highlight: i === 0 })) },
      };
    }
  }

  // 外食怎么省
  if (/省|节约|少花/.test(q)) {
    const cat = findCategory(q) ?? { label: '外食', match: (i: ReceiptItem) => i.category === '外食' };
    const cur = querySpending(ctx, now, cat.match);
    const prev = querySpending(ctx, addMonths(now, -1), cat.match);
    const visits = receiptsIn(ctx.receipts, now).filter((r) => r.items.some(cat.match));
    const avg = visits.length ? Math.round(cur.total / visits.length) : 0;
    const dining = cat.label === '外食';
    const saving = dining ? avg * 4 : Math.round(cur.total * 0.15);
    return {
      tools: ['querySpending'],
      segments: [
        `这个月${cat.label}花了 `, { bold: yen(cur.total) }, `，共 ${visits.length} 次，平均每次 `, { bold: yen(avg) }, `。`,
        dining ? `如果每周少出去吃一次，一个月大约能省 ` : `如果常买的东西换到更便宜的店，一个月大约能省 `,
        { bold: yen(saving) },
        dining ? `。也可以把午饭换成自己带便当。` : `。可以在「价格」页看哪家最便宜。`,
      ],
      chart: {
        title: `${cat.label} · 本月 vs 上月`,
        bars: [
          { label: fmt.month(now), value: cur.total, highlight: true },
          { label: fmt.month(addMonths(now, -1)), value: prev.total },
        ],
      },
    };
  }

  // 分类支出
  const cat = findCategory(q);
  if (cat || productWord) {
    const target = cat ?? { label: productWord!, match: (i: ReceiptItem) => i.originalName.includes(productWord!) };
    const day = lastMonth ? undefined : now.getDate();
    const cur = querySpending(ctx, month, target.match, day);
    const prevMonth = addMonths(month, -1);
    const prev = querySpending(ctx, prevMonth, target.match, day);
    const diff = cur.total - prev.total;
    const period = lastMonth ? `${monthName}` : `${monthName}到现在`;
    const segs: Segment[] = [`${period}${target.label}一共花了 `, { bold: yen(cur.total) }];
    if (diff === 0 && cur.total > 0) {
      segs.push(`，和 ${fmt.month(prevMonth)}${lastMonth ? '' : '同期'}一样`);
    } else if (prev.total > 0 || cur.total > 0) {
      segs.push(`，比 ${fmt.month(prevMonth)}${lastMonth ? '' : '同期'}${diff >= 0 ? '多了' : '少了'} `, { bold: yen(Math.abs(diff)) });
    }
    segs.push('。');
    if (cur.top && cur.top[1] > 1) segs.push(`主要是 ${cur.top[0]} 买了 ${cur.top[1]} 次。`);
    return {
      tools: ['querySpending'],
      segments: segs,
      chart: {
        title: `${target.label} · ${lastMonth ? '上月 vs 前月' : '本月 vs 上月同期'}`,
        bars: [
          { label: monthName, value: cur.total, highlight: true },
          { label: fmt.month(prevMonth), value: prev.total },
        ],
      },
    };
  }

  // 总支出
  if (/花了|多少|支出|总共|一共/.test(q)) {
    const total = totalIn(ctx.receipts, month);
    const prevTotal = totalIn(ctx.receipts, addMonths(month, -1));
    const list = receiptsIn(ctx.receipts, month);
    const biggest = [...list].sort((a, b) => receiptTotal(b) - receiptTotal(a))[0];
    const segs: Segment[] = [`${monthName}一共花了 `, { bold: yen(total) }, `，${list.length} 张小票。`];
    if (biggest) segs.push(`最大的一笔是 ${fmt.monthDay(new Date(biggest.date))} 在 ${biggest.store} 的 `, { bold: yen(receiptTotal(biggest)) }, `。`);
    return {
      tools: ['querySpending'],
      segments: segs,
      chart: {
        title: '总支出 · 本月 vs 上月',
        bars: [
          { label: monthName, value: total, highlight: true },
          { label: fmt.month(addMonths(month, -1)), value: prevTotal },
        ],
      },
    };
  }

  return {
    tools: [],
    segments: ['我可以帮你查支出、预算、店铺和商品价格。比如问我「这个月外食花了多少？」「鸡蛋哪家最便宜？」「这个月还能花多少？」'],
  };
}
