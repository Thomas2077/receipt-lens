import type Anthropic from '@anthropic-ai/sdk';
import { CLAUDE_MODEL, ClaudeError, claudeConfigured, getClient, toClaudeError } from './claude';
import { homeCurrency, toMajor, toMinor } from './currency';
import { fetchRate } from './exchangeRate';
import { findOverlaps, type ShotLine } from './overlap';
import { includeTax, taxToAdd, toItem, type RecordedItem } from './receiptVision';
import { CATEGORIES, type DraftReceipt } from './types';

/**
 * 截图识别：订单列表、支付账单详情、小票截图。手机上能做 OCR 时只发文字，否则发图片。
 * 多张截图分别照抄，重复的在手机上判断。
 */
export type ShotInput = { texts: string[] } | { images: string[] };

const PAYMENTS = ['现金', '信用卡', 'PayPay', '交通卡', '电子钱包'] as const;

type RecordedLine = RecordedItem & { image_index: number; order_id: string; order_date: string };

interface Recorded {
  is_record: boolean;
  store: string;
  payment_method: string;
  currency: string;
  total: number;
  tax_amount: number;
  prices_include_tax: boolean;
  items: RecordedLine[];
}

const text = (description: string) => ({ type: 'string' as const, description });
const int = (description: string) => ({ type: 'integer' as const, description });
const num = (description: string) => ({ type: 'number' as const, description });

const ITEM_PROPERTIES = {
  image_index: int('这一行来自第几张截图，从 1 开始'),
  order_id: text('订单号；这张图里看不到就写空字符串'),
  order_date: text('下单或支付日期 YYYY-MM-DD；这张图里看不到就写空字符串'),
  original_name: text('截图上的商品名，原样照抄'),
  chinese_name: text('简短的简体中文商品名'),
  category: { type: 'string' as const, enum: [...CATEGORIES] },
  price: num('这件商品的金额合计（单价 × 数量），用截图上的币种，可以有小数，写正数'),
  quantity: int('数量，没写就是 1'),
  confidence: num('读得准不准的把握，0 到 1'),
};

const PROPERTIES = {
  is_record: { type: 'boolean' as const, description: '是不是一笔或多笔消费记录（订单、支付账单、小票）' },
  store: text('商家名；订单列表写平台名（淘宝、亚马逊等）'),
  payment_method: { type: 'string' as const, enum: [...PAYMENTS], description: '支付方式；微信、支付宝等写 电子钱包' },
  currency: text('价格的币种，ISO 4217 代码，例如 CNY、JPY、USD'),
  total: num('单张小票或账单上印的合计；多个订单或看不到写 0'),
  tax_amount: num('小票上印的税额；没有写 0'),
  prices_include_tax: { type: 'boolean' as const, description: '商品价格是否已含税' },
  items: {
    type: 'array' as const,
    items: {
      type: 'object' as const,
      additionalProperties: false,
      required: Object.keys(ITEM_PROPERTIES),
      properties: ITEM_PROPERTIES,
    },
  },
};

const RECORD_TOOL: Anthropic.Tool = {
  name: 'record_screenshot',
  description: '记录从消费截图里读出来的内容。',
  strict: true,
  input_schema: { type: 'object', additionalProperties: false, required: Object.keys(PROPERTIES), properties: PROPERTIES },
};

const INSTRUCTIONS = [
  '上面是按顺序给出的消费截图（可能是手机 OCR 出来的文字，会有错字和顺序错乱）。读出花了什么钱，调用 record_screenshot 记录。',
  '规则：',
  '- 支付账单详情页（微信支付、支付宝、PayPay、楽天ペイ 等）只有一笔金额时，记一件商品，名字用商品说明或商家名。',
  '- 每张截图单独照抄。相邻截图可能有重叠，同一件商品在两张图里都出现时，两次都要记录，不要自己去重。',
  '- 只记买到的商品。不要记推荐、广告、状态栏时间、按钮文字、已取消或已退款的订单、合计和优惠行。',
  '- 收款、收入、转入的记录现在不支持，不要当成支出。',
  '- 看不清的内容不要瞎编，confidence 写低一些。',
  '- 如果不是消费记录，is_record 写 false，items 写空数组。',
].join('\n');

/** `cnyRate` 是用户手动填的 1 元人民币合多少记账货币，0 表示按消费日期自动查。 */
export async function recognizeScreenshots(input: ShotInput, imageUri: string, cnyRate: number): Promise<DraftReceipt> {
  if (!claudeConfigured) throw new ClaudeError('还没配置 Claude API Key，暂时不能自动识别。');

  const shots =
    'texts' in input
      ? input.texts.map((t, i): Anthropic.ContentBlockParam => ({ type: 'text', text: `第 ${i + 1} 张截图的文字：\n${t}` }))
      : input.images.flatMap((data, i): Anthropic.ContentBlockParam[] => [
          { type: 'text', text: `第 ${i + 1} 张截图：` },
          { type: 'image', source: { type: 'base64', media_type: 'image/jpeg', data } },
        ]);

  let response: Anthropic.Message;
  try {
    response = await getClient().messages.create(
      {
        model: CLAUDE_MODEL,
        max_tokens: 16000,
        tools: [RECORD_TOOL],
        tool_choice: { type: 'tool', name: RECORD_TOOL.name },
        messages: [{ role: 'user', content: [...shots, { type: 'text', text: INSTRUCTIONS }] }],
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
  if (!r.is_record || !r.items.length) throw new ClaudeError('截图里没找到消费记录。');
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

  // 多个订单记在一张小票里，日期用最近的那天。
  const latest = lines
    .map((l) => l.order_date.trim())
    .filter((d) => /^\d{4}-\d{2}-\d{2}$/.test(d))
    .sort()
    .pop();
  const date = (latest ? new Date(`${latest}T12:00:00`) : new Date()).toISOString();
  // 手动填的汇率优先，否则用消费当天的。
  const rate = foreign && code === 'CNY' && cnyRate > 0 ? cnyRate : await fetchRate(code, home, date);
  if (rate === null) throw new ClaudeError(`拿不到 ${code} 的汇率，检查网络后再试一次。`);
  const convert = (n: number) => toMinor((n || 0) * rate);

  const printedTotal = Math.max(0, convert(r.total));
  const converted = lines.map((l, i) => ({
    ...toItem({ ...l, price: convert(l.price) }),
    ...(foreign ? { origPrice: l.price } : null),
    ...(overlaps[i] ? { maybeDuplicate: true } : null),
  }));
  const tax = taxToAdd(converted, printedTotal, convert(r.tax_amount), r.prices_include_tax);
  const items = includeTax(converted, tax);
  if (foreign && tax > 0) for (const i of items) i.origPrice = Math.round((toMajor(i.price) / rate) * 100) / 100;

  return {
    store: r.store.trim(),
    date,
    paymentMethod: r.payment_method || '电子钱包',
    imageUri,
    printedTotal,
    ...(foreign ? { fx: { code, rate }, origTotal: r.total || undefined } : null),
    items,
  };
}
