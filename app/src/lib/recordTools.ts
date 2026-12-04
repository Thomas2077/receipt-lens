import { betaTool } from '@anthropic-ai/sdk/helpers/beta/json-schema';
import { homeCurrency, toMinor } from './currency';
import { fetchRate } from './exchangeRate';
import { CATEGORIES, INCOME_CATEGORIES, newId, type DraftReceipt, type Income, type IncomeCategory, type Category } from './types';

/** 大饼记下的一笔账，交给界面去保存。 */
export type ChatRecord = { kind: 'expense'; draft: DraftReceipt } | { kind: 'income'; income: Income };

/** 「2026-12-03」→ 当天中午；没说日期就是现在。 */
function toDate(s: string | undefined, now: Date): string {
  const m = s?.match(/^(\d{4})-(\d{2})-(\d{2})$/);
  if (!m) return now.toISOString();
  const d = new Date(+m[1], +m[2] - 1, +m[3], 12);
  return (d.toDateString() === now.toDateString() ? now : d).toISOString();
}

const dateSchema = { type: 'string', description: '日期 YYYY-MM-DD；用户没说就不填（按今天）' } as const;

export function recordTools(onRecord: (r: ChatRecord) => void, onUse: (tool: string) => void, now: Date) {
  const expense = betaTool({
    name: 'add_expense',
    description: '帮用户记一笔支出。只在用户明确说花了钱、买了东西并给出金额时用。一次购物的多件东西放在同一次调用里。',
    inputSchema: {
      type: 'object',
      properties: {
        store: { type: 'string', description: '店名；没说就不填' },
        date: dateSchema,
        currency: { type: 'string', description: '用户明确说了别的币种才填，ISO 4217 代码，例如 CNY' },
        items: {
          type: 'array',
          items: {
            type: 'object',
            properties: {
              name: { type: 'string', description: '商品或花销的中文名，例如 午饭、鸡蛋' },
              category: { type: 'string', enum: [...CATEGORIES] },
              amount: { type: 'number', description: '这一项的总金额（元）' },
              quantity: { type: 'integer' },
            },
            required: ['name', 'category', 'amount'],
            additionalProperties: false,
          },
        },
      },
      required: ['items'],
      additionalProperties: false,
    },
    run: async ({ store, date, currency, items }) => {
      onUse('add_expense');
      if (!items.length || items.some((i) => !(i.amount > 0))) return '没有记：金额不清楚，请问用户花了多少。';
      const when = toDate(date, now);
      const home = homeCurrency();
      const code = currency?.trim().toUpperCase() || home;
      const rate = await fetchRate(code, home, when);
      if (rate === null) return `没有记：拿不到 ${code} 的汇率。`;
      const foreign = code !== home;
      onRecord({
        kind: 'expense',
        draft: {
          store: store?.trim() || '随手记',
          date: when,
          paymentMethod: '现金',
          imageUri: null,
          printedTotal: 0,
          ...(foreign ? { fx: { code, rate } } : null),
          items: items.map((i) => ({
            id: newId(),
            originalName: i.name,
            translatedName: i.name,
            category: i.category as Category,
            price: toMinor(i.amount * rate),
            quantity: Math.max(1, Math.round(i.quantity ?? 1)),
            confidence: 1,
            productId: null,
            ...(foreign ? { origPrice: i.amount } : null),
          })),
        },
      });
      return '已经记好了。';
    },
  });

  const income = betaTool({
    name: 'add_income',
    description: '帮用户记一笔收入（工资、奖金等）。只在用户明确说收到了钱并给出金额时用。',
    inputSchema: {
      type: 'object',
      properties: {
        amount: { type: 'number', description: '金额（元，记账货币）' },
        category: { type: 'string', enum: [...INCOME_CATEGORIES] },
        date: dateSchema,
        note: { type: 'string' },
      },
      required: ['amount', 'category'],
      additionalProperties: false,
    },
    run: ({ amount, category, date, note }) => {
      onUse('add_income');
      if (!(amount > 0)) return '没有记：金额不清楚。';
      onRecord({
        kind: 'income',
        income: {
          id: newId(),
          amount: toMinor(amount),
          date: toDate(date, now),
          category: category as IncomeCategory,
          note: note?.trim() ?? '',
        },
      });
      return '已经记好了。';
    },
  });

  return [expense, income];
}
