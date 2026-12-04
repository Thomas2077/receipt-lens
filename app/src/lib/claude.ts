import Anthropic from '@anthropic-ai/sdk';
import { betaTool } from '@anthropic-ai/sdk/helpers/beta/json-schema';
import type { Answer, AnswerChart, Segment } from './assistant';
import { currencyName, homeCurrency, homeInfo, toMajor } from './currency';
import { addMonths, fmt } from './format';
import { recordTools, type ChatRecord } from './recordTools';
import {
  categoryTags,
  changeRate,
  cheapestStores,
  displayHistory,
  groupTotals,
  itemMatches,
  priceChange,
  productMatches,
  products,
  receiptMatches,
  receiptsIn,
  receiptTotal,
  storeVisits,
  totalIn,
} from './stats';
import { CATEGORIES, GROUPS, groupOf, type Receipt } from './types';

/**
 * AI 助手接 Claude：模型根据问题自己决定调用哪些查询工具（查支出、查价格走势、比较店铺、查预算），
 * 工具在手机本地对小票数据做计算，模型只拿到计算结果。
 *
 * 注意：没有后台时 API Key 会被打包进 app，只适合自己测试。要给别人用，需要一个后台来保管 Key。
 */
export const CLAUDE_MODEL = 'claude-haiku-5-5';

const apiKey = process.env.EXPO_PUBLIC_ANTHROPIC_API_KEY;

export const claudeConfigured = !!apiKey;

let client: Anthropic | null = null;
export function getClient(): Anthropic {
  if (!client) {
    // React Native 和网页预览都算「客户端环境」，SDK 默认不允许，需要显式打开。
    client = new Anthropic({ apiKey, dangerouslyAllowBrowser: true, maxRetries: 1, timeout: 60_000 });
  }
  return client;
}

export class ClaudeError extends Error {}

/** 把 SDK 的错误换成给用户看的中文说明。 */
export function toClaudeError(error: unknown): ClaudeError {
  if (error instanceof ClaudeError) return error;
  if (error instanceof Anthropic.AuthenticationError) return new ClaudeError('API Key 不对，请检查 .env.local 里的 EXPO_PUBLIC_ANTHROPIC_API_KEY。');
  if (error instanceof Anthropic.PermissionDeniedError) return new ClaudeError('这个 API Key 没有权限使用这个模型。');
  if (error instanceof Anthropic.RateLimitError) return new ClaudeError('请求太频繁了，稍等一下再试。');
  if (error instanceof Anthropic.BadRequestError) return new ClaudeError(`请求有问题：${error.message}`);
  if (error instanceof Anthropic.APIConnectionError) return new ClaudeError('连不上 Claude，检查一下网络。');
  if (error instanceof Anthropic.APIError) return new ClaudeError(`Claude 出错了（${error.status ?? '未知'}），稍后再试。`);
  return new ClaudeError('出错了，稍后再试。');
}

export interface ChatTurn {
  question: string;
  answer: string;
}

interface Context {
  receipts: Receipt[];
  budget: number;
  now?: Date;
  /** 大饼帮忙记账时调用 */
  onRecord?: (r: ChatRecord) => void;
}

const monthOffsetSchema = {
  type: 'integer',
  description: '哪个月：0 = 本月，-1 = 上个月，-2 = 两个月前，以此类推',
  minimum: -60,
  maximum: 0,
} as const;

const allTimeSchema = { type: 'boolean', description: 'true = 查全部记录，不限月份（这时忽略 month_offset）' } as const;

/** 给模型看的金额换成「元」：存储用的整数在美元等货币里是「分」。 */
function toJson(value: unknown): string {
  return JSON.stringify(value, function (this: unknown, key: string, v: unknown) {
    if (!/_amount$/.test(key)) return v;
    if (typeof v === 'number') return toMajor(v);
    return v && typeof v === 'object' ? Object.fromEntries(Object.entries(v).map(([k, n]) => [k, toMajor(n as number)])) : v;
  });
}

/** 告诉模型手里有哪些数据：小票数量、日期范围、有数据的月份、出现过的分类标签。 */
function dataSummary(receipts: Receipt[]): string {
  if (!receipts.length) return '用户还没有任何小票记录。';
  const dates = receipts.map((r) => r.date).sort();
  const months = [...new Set(receipts.map((r) => fmt.yearMonth(new Date(r.date))))];
  const tags = categoryTags(receipts).map((t) => `${t.category}(${t.count})`);
  return [
    `用户一共有 ${receipts.length} 张小票，日期从 ${fmt.yearMonth(new Date(dates[0]))} 到 ${fmt.yearMonth(new Date(dates[dates.length - 1]))}。`,
    `有记录的月份：${months.join('、')}。`,
    `出现过的分类标签（括号里是商品件数）：${tags.join('、')}。`,
  ].join('\n');
}

function systemPrompt(now: Date, receipts: Receipt[]): string {
  return [
    '你是「大饼记账」App 里的小猫「大饼」，用聊天的方式帮用户记账、查账。语气亲切，偶尔带一点猫的口吻。',
    '用户说花了钱或收到钱时，直接调用 add_expense / add_income 记下来，再用一句话说记了什么。用户的话可能来自语音输入，有错别字时按意思理解；金额不清楚就先问，不要猜。只记用户这一条消息里说的账，之前记过的不要重复记。',
    `记账货币是${currencyName(homeCurrency())}（${homeCurrency()}），工具返回的金额都是这个货币。`,
    `今天是 ${now.getFullYear()}年${now.getMonth() + 1}月${now.getDate()}日。`,
    '小票按上面印的购物日期记账，所以有些小票可能是很久以前的。',
    dataSummary(receipts),
    '回答用户关于自己支出的问题。凡是涉及金额、次数、价格的内容，都先调用工具查询，不要自己估算或编造数字。',
    `首页的大类是：${GROUPS.join('、')}。细分类（标签）有：${CATEGORIES.join('、')}。`,
    '商品名在小票上是日文，用户可能用中文问。关键字可以是中文名、日文名，也可以是分类标签（例如 日用品）。',
    '用户问某类东西买了什么、花了多少，但没说时间时：先用 search_items 查全部记录。用户说了「这个月」「上个月」等时间，就按那个月查；如果那个月没有记录，告诉用户，并说明记录在哪些月份。',
    `用简体中文回答，1 到 3 句话，口语化。金额写成 ${homeInfo().symbol}3,420 这样的格式，并用 **…** 包起来加粗。不要用标题、列表或表格。`,
    '如果用户问的和记账无关，简单说明你只能帮忙记账和查账。',
  ].join('\n');
}

function makeTools(ctx: Context, onChart: (c: AnswerChart) => void, onUse: (tool: string) => void) {
  const now = ctx.now ?? new Date();
  const monthOf = (offset = 0) => addMonths(now, offset);

  const overview = betaTool({
    name: 'get_month_overview',
    description: '查某个月的总支出、预算、剩余预算、和上月同期相比的变化，以及各大类的金额。',
    inputSchema: {
      type: 'object',
      properties: { month_offset: monthOffsetSchema },
      additionalProperties: false,
    },
    run: ({ month_offset }) => {
      onUse('get_month_overview');
      const month = monthOf(month_offset ?? 0);
      const isCurrent = (month_offset ?? 0) === 0;
      const total = totalIn(ctx.receipts, month);
      const daysInMonth = new Date(month.getFullYear(), month.getMonth() + 1, 0).getDate();
      const groups = groupTotals(ctx.receipts, month);
      onChart({
        title: `${fmt.month(month)} · 各分类`,
        bars: groups.map(([g, v], i) => ({ label: g, value: v, highlight: i === 0 })),
      });
      return toJson({
        month: fmt.yearMonth(month),
        total_amount: total,
        receipt_count: receiptsIn(ctx.receipts, month).length,
        monthly_budget_amount: ctx.budget,
        remaining_budget_amount: ctx.budget - total,
        days_left_in_month: isCurrent ? daysInMonth - now.getDate() + 1 : 0,
        change_vs_previous_month: changeRate(ctx.receipts, month, now),
        compared_to: isCurrent ? '上月同期' : '上月整月',
        by_group_amount: Object.fromEntries(groups),
      });
    },
  });

  const spending = betaTool({
    name: 'query_spending',
    description:
      '查某个分类或某样商品在某个月花了多少钱、买了几次、最常买什么，并和上个月对比。category 和 keyword 至少给一个。',
    inputSchema: {
      type: 'object',
      properties: {
        category: { type: 'string', description: '大类或细分类，例如 零食、外食、食材、日用品、肉类' },
        keyword: { type: 'string', description: '关键词：商品的中文名、日文名或分类标签，例如 鸡蛋、卵、日用品' },
        month_offset: monthOffsetSchema,
      },
      additionalProperties: false,
    },
    run: ({ category, keyword, month_offset }) => {
      onUse('query_spending');
      const month = monthOf(month_offset ?? 0);
      const prevMonth = addMonths(month, -1);
      const isCurrent = (month_offset ?? 0) === 0;
      const upToDay = isCurrent ? now.getDate() : undefined;
      const match = (i: Receipt['items'][number]) =>
        (!category || i.category === category || groupOf(i.category) === category) &&
        (!keyword || itemMatches(i, keyword));
      const summarize = (m: Date, day?: number) => {
        const items = receiptsIn(ctx.receipts, m, day).flatMap((r) => r.items.filter(match));
        const counts = new Map<string, number>();
        for (const i of items) counts.set(i.originalName, (counts.get(i.originalName) ?? 0) + i.quantity);
        return {
          total_amount: items.reduce((s, i) => s + i.price, 0),
          purchases: items.length,
          top_items: [...counts.entries()]
            .sort((a, b) => b[1] - a[1])
            .slice(0, 3)
            .map(([name, times]) => ({ name, times })),
        };
      };
      const cur = summarize(month, upToDay);
      const prev = summarize(prevMonth, upToDay);
      const label = category ?? keyword ?? '';
      onChart({
        title: `${label} · ${isCurrent ? '本月 vs 上月同期' : `${fmt.month(month)} vs ${fmt.month(prevMonth)}`}`,
        bars: [
          { label: fmt.month(month), value: cur.total_amount, highlight: true },
          { label: fmt.month(prevMonth), value: prev.total_amount },
        ],
      });
      return toJson({
        filter: { category, keyword },
        period: isCurrent ? `${fmt.month(month)}1日到今天` : fmt.yearMonth(month),
        current: cur,
        previous_month_same_period: prev,
      });
    },
  });

  const stores = betaTool({
    name: 'compare_stores',
    description: '比较各家店铺：去了几次、一共花了多少。不给 month_offset 时统计全部记录。',
    inputSchema: {
      type: 'object',
      properties: { month_offset: monthOffsetSchema },
      additionalProperties: false,
    },
    run: ({ month_offset }) => {
      onUse('compare_stores');
      const list = month_offset === undefined ? ctx.receipts : receiptsIn(ctx.receipts, monthOf(month_offset));
      const visits = storeVisits(list).slice(0, 6);
      onChart({
        title: `${month_offset === undefined ? '全部' : fmt.month(monthOf(month_offset))} · 各店铺去的次数`,
        bars: visits.map((v, i) => ({ label: v.store, value: v.visits, highlight: i === 0 })),
      });
      return toJson(visits.map((v) => ({ store: v.store, visits: v.visits, total_amount: v.total })));
    },
  });

  const price = betaTool({
    name: 'query_price',
    description: '查某样商品的单价变化、最近一次价格，以及各家店的价格（哪家最便宜）。近 6 个月没买过时，用最后一次购买前 6 个月的记录。',
    inputSchema: {
      type: 'object',
      properties: { keyword: { type: 'string', description: '商品名关键词，中文或日文，例如 鸡蛋、卵' } },
      required: ['keyword'],
      additionalProperties: false,
    },
    run: ({ keyword }) => {
      onUse('query_price');
      const matches = products(ctx.receipts).filter((p) => productMatches(p, keyword));
      if (!matches.length) return JSON.stringify({ found: false, keyword });
      const p = matches[0];
      const { history: hist, anchor, recent } = displayHistory(p, now);
      const cheapest = cheapestStores(hist);
      onChart({
        title: `${p.japaneseName} · 各店价格`,
        bars: cheapest.map((s, i) => ({ label: s.store, value: s.price, highlight: i === 0 })),
      });
      const last = hist[hist.length - 1];
      return toJson({
        found: true,
        product: { japanese: p.japaneseName, chinese: p.chineseName },
        other_matches: matches.slice(1, 4).map((m) => m.japaneseName),
        period: recent ? '近 6 个月' : `${fmt.yearMonth(anchor)}之前的 6 个月（近 6 个月没买过）`,
        times_bought: hist.length,
        latest: last ? { price_amount: last.price, store: last.store, date: fmt.full(new Date(last.date)).slice(0, 10) } : null,
        change: priceChange(hist, anchor),
        latest_price_by_store: cheapest.map((s) => ({ store: s.store, price_amount: s.price })),
      });
    },
  });

  const receipts = betaTool({
    name: 'list_receipts',
    description: '列出小票（店铺、日期、金额），按金额从大到小，最多 10 张。可以按月份或全部记录，可以用关键词筛选店名或商品。',
    inputSchema: {
      type: 'object',
      properties: {
        month_offset: monthOffsetSchema,
        all_time: allTimeSchema,
        keyword: { type: 'string', description: '可选：店名、商品名或分类标签' },
      },
      additionalProperties: false,
    },
    run: ({ month_offset, all_time, keyword }) => {
      onUse('list_receipts');
      const base = all_time ? ctx.receipts : receiptsIn(ctx.receipts, monthOf(month_offset ?? 0));
      const list = base
        .filter((r) => !keyword || receiptMatches(r, keyword))
        .sort((a, b) => receiptTotal(b) - receiptTotal(a))
        .slice(0, 10);
      return toJson(
        list.map((r) => ({ store: r.store, date: fmt.full(new Date(r.date)).slice(0, 10), total_amount: receiptTotal(r), items: r.items.length })),
      );
    },
  });

  const search = betaTool({
    name: 'search_items',
    description:
      '按关键词在全部小票里搜商品：关键词可以是中文名、日文名或分类标签（例如 日用品、零食、鸡蛋）。返回一共花了多少、买了几次、按月份的金额，以及最近买的商品明细。',
    inputSchema: {
      type: 'object',
      properties: {
        keyword: { type: 'string', description: '中文名、日文名或分类标签' },
        month_offset: monthOffsetSchema,
        all_time: { ...allTimeSchema, description: '默认 true：查全部记录。只查某个月时写 false 并给 month_offset' },
      },
      required: ['keyword'],
      additionalProperties: false,
    },
    run: ({ keyword, month_offset, all_time }) => {
      onUse('search_items');
      const allTime = all_time !== false;
      const base = allTime ? ctx.receipts : receiptsIn(ctx.receipts, monthOf(month_offset ?? 0));
      const hits = base.flatMap((r) => r.items.filter((i) => itemMatches(i, keyword)).map((i) => ({ r, i })));
      const byMonth = new Map<string, number>();
      for (const { r, i } of hits) {
        const m = fmt.yearMonth(new Date(r.date));
        byMonth.set(m, (byMonth.get(m) ?? 0) + i.price);
      }
      const total = hits.reduce((s, h) => s + h.i.price, 0);
      onChart({
        title: `${keyword} · 按月份`,
        bars: [...byMonth.entries()].slice(0, 6).map(([m, v], idx) => ({ label: m, value: v, highlight: idx === 0 })),
      });
      return toJson({
        keyword,
        period: allTime ? '全部记录' : fmt.yearMonth(monthOf(month_offset ?? 0)),
        found: hits.length,
        total_amount: total,
        by_month_amount: Object.fromEntries(byMonth),
        items: hits
          .sort((a, b) => b.r.date.localeCompare(a.r.date))
          .slice(0, 20)
          .map(({ r, i }) => ({
            date: fmt.full(new Date(r.date)).slice(0, 10),
            store: r.store,
            japanese: i.originalName,
            chinese: i.translatedName,
            tag: i.category,
            price_amount: i.price,
          })),
      });
    },
  });

  return [overview, spending, stores, price, receipts, search];
}

/** 把回答里的 **粗体** 拆成段落，和本地版的回答格式一致。 */
function toSegments(text: string): Segment[] {
  return text
    .split(/(\*\*[^*]+\*\*)/g)
    .filter(Boolean)
    .map((part) => (part.startsWith('**') && part.endsWith('**') ? { bold: part.slice(2, -2) } : part));
}

export async function askClaude(question: string, history: ChatTurn[], ctx: Context): Promise<Answer> {
  let chart: AnswerChart | undefined;
  const toolsUsed: string[] = [];
  const tools = makeTools(
    ctx,
    (c) => {
      chart = c;
    },
    (name) => toolsUsed.push(name),
  );

  // 只带最近几轮的问答文字，保持请求小。
  const messages: Anthropic.Beta.BetaMessageParam[] = history.slice(-4).flatMap((t) => [
    { role: 'user' as const, content: t.question },
    { role: 'assistant' as const, content: t.answer },
  ]);
  messages.push({ role: 'user', content: question });

  try {
    const final = await getClient().beta.messages.toolRunner({
      model: CLAUDE_MODEL,
      // Haiku 5.5 默认会先思考，思考也算在 max_tokens 里，所以要留足空间。
      max_tokens: 8000,
      // 日常查账问题不需要深度推理，用 low 更快、更省。
      output_config: { effort: 'low' },
      system: systemPrompt(ctx.now ?? new Date(), ctx.receipts),
      tools: [...tools, ...(ctx.onRecord ? recordTools(ctx.onRecord, (n) => toolsUsed.push(n), ctx.now ?? new Date()) : [])],
      messages,
      max_iterations: 6,
    });

    if (final.stop_reason === 'refusal') throw new ClaudeError('这个问题我回答不了，换个问法试试吧。');
    const text = final.content
      .filter((b): b is Anthropic.Beta.BetaTextBlock => b.type === 'text')
      .map((b) => b.text)
      .join('')
      .trim();
    if (!text) throw new ClaudeError('没有拿到回答，再问一次试试。');
    return { segments: toSegments(text), chart: toolsUsed.length ? chart : undefined, tools: toolsUsed };
  } catch (error) {
    throw toClaudeError(error);
  }
}
