/**
 * 记账货币。所有存下来的金额都是这个货币「最小单位」的整数：
 * 日元、韩元就是元本身，美元、人民币等是「分」。所以以前的日元数据不用转换。
 */
export const CURRENCIES = {
  JPY: { name: '日元', symbol: '¥', decimals: 0, budget: 60_000 },
  CNY: { name: '人民币', symbol: '¥', decimals: 2, budget: 3_000 },
  USD: { name: '美元', symbol: '$', decimals: 2, budget: 400 },
  EUR: { name: '欧元', symbol: '€', decimals: 2, budget: 400 },
  GBP: { name: '英镑', symbol: '£', decimals: 2, budget: 300 },
  HKD: { name: '港币', symbol: 'HK$', decimals: 2, budget: 3_000 },
  KRW: { name: '韩元', symbol: '₩', decimals: 0, budget: 500_000 },
  SGD: { name: '新加坡元', symbol: 'S$', decimals: 2, budget: 500 },
  AUD: { name: '澳元', symbol: 'A$', decimals: 2, budget: 600 },
  CAD: { name: '加元', symbol: 'C$', decimals: 2, budget: 500 },
  CHF: { name: '瑞士法郎', symbol: 'CHF ', decimals: 2, budget: 400 },
  THB: { name: '泰铢', symbol: '฿', decimals: 2, budget: 12_000 },
} as const;

export type CurrencyCode = keyof typeof CURRENCIES;

export const isCurrencyCode = (c: unknown): c is CurrencyCode => typeof c === 'string' && Object.hasOwn(CURRENCIES, c);

let home: CurrencyCode = 'JPY';
/** 由 StoreProvider 按设置同步。 */
export function setHomeCurrency(code: CurrencyCode): void {
  home = code;
}
export const homeCurrency = () => home;
export const homeInfo = () => CURRENCIES[home];
export const currencyName = (code: string) => (isCurrencyCode(code) ? CURRENCIES[code].name : code);

const factor = () => 10 ** CURRENCIES[home].decimals;

/** 元 → 存储用的整数。 */
export const toMinor = (major: number) => Math.round(major * factor());
/** 存储用的整数 → 元。 */
export const toMajor = (minor: number) => minor / factor();

/** 输入框里的初始文字。 */
export const moneyInput = (minor: number) => String(toMajor(minor));

/** 读输入框里的金额，返回存储用的整数；读不出来是 0。 */
export function parseMoney(s: string): number {
  // 没有小数的货币里，逗号和点都当分隔符去掉；有小数的货币，单个「,2 位」按小数点算。
  const cleaned =
    CURRENCIES[home].decimals === 0
      ? s.replace(/[^\d]/g, '')
      : s.replace(/,(\d{1,2})$/, '.$1').replace(/[^\d.]/g, '');
  const n = Number(cleaned);
  return Number.isFinite(n) ? toMinor(n) : 0;
}
