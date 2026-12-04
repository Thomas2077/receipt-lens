import type Anthropic from '@anthropic-ai/sdk';
import { CLAUDE_MODEL, ClaudeError, claudeConfigured, getClient, toClaudeError } from './claude';
import { homeCurrency, toMinor } from './currency';
import { fetchRate } from './exchangeRate';
import { findOverlaps,type ShotLine } from './overlap';
import { toItem, type RecordedItem } from './receiptVision';
import { CATEGORIES, type DraftReceipt } from './types';

/** 淘宝 / 亚马逊订单截图识别：多张图一次发给 Claude，每张图分别照抄，重复的在手机上判断。 */
export type Shop = '淘宝' | '亚马逊';

type RecordedLine = RecordedItem & { image_index: number; order_id: string; order_date: string };

interface Recorded {
  is_order: boolean;
  currency: string;
  items: RecordedLine[];
}

const text = (description: string) => ({ type: 'string' as const, description });
const int = (description: string) => ({ type: 'integer' as const, description });

const ITEM_PROPERTIES = {
  image_index: int('这一行来自第几张截图，从 1 开始'),
  order_id: text('订单号；这张图里看不到就写空字符串'),
  order_date: text('下单日期 YYYY-MM-DD；这张图里看不到就写空字符串'),
  original_name: text('截图上的商品名，原样照抄'),
  chinese_name: text('简短的简体中文商品名'),
  category: { type: 'string' as const, enum: [...CATEGORIES] },
  price: { type: 'number' as const, description: '这件商品的金额合计（单价 × 数量），用截图上的币种，可以有小数' },
  quantity: int('数量，没写就是 1'),
  confidence: { type: 'number' as const, description: '读得准不准的把握，0 到 1' },
};

const RECORD_TOOL: Anthropic.Tool = {
  name: 'record_orders',
  description: '记录从网购订单截图里读出来的商品。',
  strict: true,
  input_schema: {
    type: 'object',
    additionalProperties: false,
    required: ['is_order', 'currency', 'items'],
    properties: {
      is_order: { type: 'boolean', description: '这些图是不是网购订单截图' },
      currency: { type: 'string', description: '价格的币种，ISO 4217 代码，例如 CNY、JPY、USD' },
      items: {
        type: 'array',
        items: {
          type: 'object',
          additionalProperties: false,
          required: Object.keys(ITEM_PROPERTIES),
          properties: ITEM_PROPERTIES,
        },
      },
    },
  },
};

const instructions = (shop: Shop) =>
  [
    `上面是按顺序给出的${shop}订单截图。读出买了哪些商品，调用 record_orders 记录。`,
    '规则：',
    '- 每张截图单独照抄。相邻截图可能有重叠，同一件商品在两张图里都出现时，两次都要记录，不要自己去重。',
    '- 只记买到的商品。不要记推荐商品、广告、「再次购买」列表、已取消或已退款的订单、订单合计和优惠行。',
    '- 在屏幕边缘被切掉、看不到名字或价格的商品不要记。',
    '- 看不清的字不要瞎编，confidence 写低一些。',
    '- 如果不是订单截图，is_order 写 false，items 写空数组。',
  ].join('\n');

/**
 * `images` 是 JPEG base64（按截图顺序）。`cnyRate` 是用户手动填的 1 元人民币合多少记账货币，0 表示按下单日期自动查。
 */
export async function recognizeOrderScreenshots(
  shop: Shop,
  images: string[],
  imageUri: string,
  cnyRate: number,
): Promise<DraftReceipt> {
  if (!claudeConfigured) throw new ClaudeError('还没配置 Claude API Key，暂时不能自动识别。');

  let response: Anthropic.Message;
  try {
    response = await getClient().messages.create(
      {
        model: CLAUDE_MODEL,
        max_tokens: 16000,
        tools: [RECORD_TOOL],
        tool_choice: { type: 'tool', name: RECORD_TOOL.name },
        messages: [
          {
            role: 'user',
            content: [
              ...images.flatMap((data, i): Anthropic.ContentBlockParam[] => [
                { type: 'text', text: `第 ${i + 1} 张截图：` },
                { type: 'image', source: { type: 'base64', media_type: 'image/jpeg', data } },
              ]),
              { type: 'text', text: instructions(shop) },
            ],
          },
        ],
      },
      { timeout: 180_000 },
    );
  } catch (error) {
    throw toClaudeError(error);
  }

  if (response.stop_reason === 'refusal') throw new ClaudeError('这些截图识别不了，换几张试试。');
  if (response.stop_reason === 'max_tokens') throw new ClaudeError('商品太多了，没读完。请少选几张分批导入。');
  const call = response.content.find((b): b is Anthropic.ToolUseBlock => b.type === 'tool_use');
  if (!call) throw new ClaudeError('没有拿到识别结果，再试一次。');

  const r = call.input as Recorded;
  if (!r.is_order || !r.items.length) throw new ClaudeError('截图里没找到订单商品。');
  const home = homeCurrency();
  const code = r.currency.trim().toUpperCase() || home;
  const foreign = code !== home;
  const lines = [...r.items].sort((a, b) => a.image_index - b.image_index);
  const overlaps = findOverlaps(
    lines.map(
      (l): ShotLine => ({
        image: l.image_index,
        name: l.original_name,
        price: l.price,
        quantity: l.quantity,
        orderId: l.order_id.trim(),
        orderDate: l.order_date.trim(),
      }),
    ),
  );

  // 多个订单记在一张小票里，日期用最近的下单日期。
  const latest = lines
    .map((l) => l.order_date.trim())
    .filter((d) => /^\d{4}-\d{2}-\d{2}$/.test(d))
    .sort()
    .pop();
  const date = (latest ? new Date(`${latest}T12:00:00`) : new Date()).toISOString();
  // 手动填的汇率优先，否则用下单当天的。
  const rate = foreign && code === 'CNY' && cnyRate > 0 ? cnyRate : await fetchRate(code, home, date);
  if (rate === null) throw new ClaudeError(`拿不到 ${code} 的汇率，检查网络后再试一次。`);

  return {
    store: shop,
    date,
    paymentMethod: '电子钱包',
    imageUri,
    printedTotal: 0,
    ...(foreign ? { fx: { code, rate } } : null),
    items: lines.map((l, i) => ({
      ...toItem({ ...l, price: toMinor(l.price * rate) }),
      ...(foreign ? { origPrice: l.price } : null),
      ...(overlaps[i] ? { maybeDuplicate: true } : null),
    })),
  };
}
