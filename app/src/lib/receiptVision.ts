import type Anthropic from '@anthropic-ai/sdk';
import { CLAUDE_MODEL, ClaudeError, claudeConfigured, getClient, toClaudeError } from './claude';
import { homeCurrency, toMajor, toMinor } from './currency';
import { fetchRate } from './exchangeRate';
import { CATEGORIES, newId,type Category, type DraftReceipt, type ReceiptItem } from './types';

/**
 * 小票识别：把照片发给 Claude（Haiku 5.5 能看图），让它按固定格式返回店铺、日期、商品和合计。
 * 用 strict 工具 + 强制调用这个工具，保证拿回来的一定是符合下面格式的 JSON。
 * （强制调用工具时 Haiku 5.5 会跳过思考，直接抄写小票，正好适合这里。）
 */
export const visionAvailable = claudeConfigured;

const PAYMENTS = ['现金', '信用卡', 'PayPay', '交通卡', '电子钱包'] as const;

const RECORD_TOOL: Anthropic.Tool = {
  name: 'record_receipt',
  description: '记录从小票照片里读出来的内容。',
  strict: true,
  input_schema: {
    type: 'object',
    additionalProperties: false,
    required: [
      'is_receipt',
      'store',
      'datetime',
      'payment_method',
      'currency',
      'printed_total',
      'tax_amount',
      'prices_include_tax',
      'items',
    ],
    properties: {
      is_receipt: { type: 'boolean', description: '照片里是不是一张购物小票' },
      store: { type: 'string', description: '店名，按小票上印的写（日文就写日文），读不出来写空字符串' },
      datetime: { type: 'string', description: '结账时间，格式 YYYY-MM-DD HH:mm:ss（小票上印了秒就一定写上秒，没有秒写 HH:mm）；没有时间写 YYYY-MM-DD；读不出来写空字符串' },
      payment_method: { type: 'string', enum: [...PAYMENTS], description: '支付方式；看不出来就写 现金' },
      currency: { type: 'string', description: '小票金额的币种，ISO 4217 代码，例如 JPY、USD、CNY' },
      printed_total: { type: 'number', description: '小票上印的合计（含税，用小票的币种）；读不出来写 0' },
      tax_amount: {
        type: 'number',
        description: '小票上印的税额（多个税率加在一起，用小票的币种）；没有印就写 0',
      },
      prices_include_tax: {
        type: 'boolean',
        description: '商品价格是否已经含税：「内税」「税込」写 true；「外税」或合计时另外加税写 false',
      },
      items: {
        type: 'array',
        items: {
          type: 'object',
          additionalProperties: false,
          required: ['original_name', 'chinese_name', 'category', 'price', 'quantity', 'confidence'],
          properties: {
            original_name: { type: 'string', description: '小票上印的商品名，原样照抄（包括半角片假名）' },
            chinese_name: { type: 'string', description: '翻译成简体中文的商品名，保留规格，例如 鸡蛋 10个装' },
            category: { type: 'string', enum: [...CATEGORIES] },
            price: { type: 'number', description: '这一行的金额（用小票的币种，可以有小数），已减去这件商品的折扣' },
            quantity: { type: 'integer', description: '数量，没写就是 1' },
            confidence: { type: 'number', description: '对这一行读得准不准的把握，0 到 1；字迹模糊或猜的写 0.5 以下' },
          },
        },
      },
    },
  },
};

const INSTRUCTIONS = [
  '这是一张超市或商店的小票照片（多半是日本的）。读出上面的内容，调用 record_receipt 记录下来。',
  '规则：',
  '- 币种以货币符号和店铺所在地为准，语言只作参考（英文小票可能是美元，也可能是英镑）。',
  '- 每件商品一行。「値引」「割引」这类折扣行不要单独列出，把金额从它上面那件商品里减掉。',
  '- 不要把 小計、合計、消費税、外税、内税、お預り、お釣り、ポイント 这些行当成商品，items 里只放商品。',
  '- 商品价格按小票上印的写（税前就写税前价），不要自己加税。消费税金额写在 tax_amount，并用 prices_include_tax 说明价格是否已含税。',
  '- 看不清的字不要瞎编：尽量按看到的写，confidence 写低一些。',
  '- 如果照片不是小票，is_receipt 写 false，items 写空数组。',
].join('\n');

function parseDatetime(s: string): Date | null {
  const m = s.match(/(\d{4})-(\d{1,2})-(\d{1,2})(?:[ T](\d{1,2}):(\d{2})(?::(\d{2}))?)?/);
  if (!m) return null;
  // 秒要保留：重复小票检测按结账时间精确到秒比较。
  const d = new Date(+m[1], +m[2] - 1, +m[3], m[4] ? +m[4] : 12, m[5] ? +m[5] : 0, m[6] ? +m[6] : 0);
  return Number.isNaN(d.getTime()) ? null : d;
}

interface RecordedReceipt {
  is_receipt: boolean;
  store: string;
  datetime: string;
  payment_method: string;
  currency: string;
  printed_total: number;
  tax_amount: number;
  prices_include_tax: boolean;
  items: RecordedItem[];
}

export interface RecordedItem {
  original_name: string;
  chinese_name: string;
  category: string;
  price: number;
  quantity: number;
  confidence: number;
}

export function toItem(i: RecordedItem): ReceiptItem {
  const name = i.chinese_name.trim();
  return {
    id: newId(),
    originalName: i.original_name.trim(),
    translatedName: i.confidence < 0.6 ? `${name}？` : name,
    category: (CATEGORIES as readonly string[]).includes(i.category) ? (i.category as Category) : '其他',
    price: Math.round(i.price),
    quantity: Math.max(1, Math.round(i.quantity || 1)),
    confidence: Math.max(0, Math.min(1, i.confidence)),
    productId: null,
  };
}

/** 识别一张小票。`base64` 是 JPEG 图片数据（不带 data: 前缀）。 */
export async function recognizeReceiptImage(base64: string, imageUri: string): Promise<DraftReceipt> {
  if (!claudeConfigured) throw new ClaudeError('还没配置 Claude API Key，暂时不能自动识别。');

  let response: Anthropic.Message;
  try {
    response = await getClient().messages.create({
      model: CLAUDE_MODEL,
      max_tokens: 8000,
      tools: [RECORD_TOOL],
      tool_choice: { type: 'tool', name: RECORD_TOOL.name },
      messages: [
        {
          role: 'user',
          content: [
            { type: 'image', source: { type: 'base64', media_type: 'image/jpeg', data: base64 } },
            { type: 'text', text: INSTRUCTIONS },
          ],
        },
      ],
    });
  } catch (error) {
    throw toClaudeError(error);
  }

  if (response.stop_reason === 'refusal') throw new ClaudeError('这张照片识别不了，换一张试试。');
  if (response.stop_reason === 'max_tokens') throw new ClaudeError('小票太长了，没读完。可以分两次拍。');
  const call = response.content.find((b): b is Anthropic.ToolUseBlock => b.type === 'tool_use');
  if (!call) throw new ClaudeError('没有拿到识别结果，再试一次。');

  const r = call.input as RecordedReceipt;
  if (!r.is_receipt) throw new ClaudeError('照片里好像不是小票，换一张试试。');

  // 外币小票按最新汇率换成记账货币。
  const home = homeCurrency();
  const code = r.currency.trim().toUpperCase() || home;
  const date = (parseDatetime(r.datetime) ?? new Date()).toISOString();
  const rate = await fetchRate(code, home, date);
  if (rate === null) throw new ClaudeError(`拿不到 ${code} 的汇率，检查网络后再试一次。`);
  const convert = (n: number) => toMinor((n || 0) * rate);
  const foreign = code !== home;

  const printedTotal = Math.max(0, convert(r.printed_total));
  const lines = r.items
    .filter((i) => !isTaxLine(i.original_name) && i.category !== '税')
    .map((i) => ({ ...toItem({ ...i, price: convert(i.price) }), ...(foreign ? { origPrice: i.price } : null) }));
  // 消费税不单独记一行，按金额比例摊进每件商品里。
  const items = includeTax(lines, taxToAdd(lines, printedTotal, convert(r.tax_amount), r.prices_include_tax));
  // 摊进税以后，外币原价也要跟着含税。
  if (foreign) for (const i of items) i.origPrice = Math.round((toMajor(i.price) / rate) * 100) / 100;

  return {
    store: r.store.trim(),
    date,
    paymentMethod: r.payment_method || '现金',
    imageUri,
    printedTotal,
    items,
    ...(foreign ? { fx: { code, rate }, origTotal: r.printed_total || undefined } : null),
  };
}

// MARK: - 消费税

/** 小票上的税额行（消費税、外税、内税、(8%対象) 税 等），不算商品。 */
function isTaxLine(name: string): boolean {
  const n = name.normalize('NFKC').replace(/\s/g, '');
  return /^[(（]?(内|外)?(消費)?税(額|等)?[)）]?(\d+%)?/.test(n) && !/税込|税抜/.test(n);
}

/** 把税额按金额比例分到每件商品上（最大余数法，保证加起来一日元不差）。 */
export function includeTax<T extends { price: number }>(items: T[], tax: number): T[] {
  const base = items.reduce((s, i) => s + Math.max(0, i.price), 0);
  if (tax <= 0 || base <= 0) return items;
  const exact = items.map((i) => (Math.max(0, i.price) * tax) / base);
  const share = exact.map(Math.floor);
  let left = tax - share.reduce((s, n) => s + n, 0);
  const order = exact.map((_, i) => i).sort((a, b) => exact[b] - share[b] - (exact[a] - share[a]));
  for (const i of order) {
    if (left <= 0) break;
    share[i] += 1;
    left -= 1;
  }
  return items.map((item, i) => ({ ...item, price: item.price + share[i] }));
}

/**
 * 需要摊进商品里的消费税金额。价格是税前价（外税）时，税要算进支出：
 * 优先用小票上印的税额；没读到税额时，如果合计比商品加起来多一点（不超过 10% 的税），就把差额当成税。
 * 价格已含税（内税）时不再加，免得算两遍。
 */
export function taxToAdd(items: { price: number }[], printedTotal: number, taxAmount: number, pricesIncludeTax: boolean): number {
  if (pricesIncludeTax) return 0;
  const sum = items.reduce((s, i) => s + i.price, 0);
  if (taxAmount > 0) return taxAmount;
  const diff = printedTotal - sum;
  if (printedTotal > 0 && diff > 0 && diff <= Math.ceil(sum * 0.1) + 2) return diff;
  return 0;
}
