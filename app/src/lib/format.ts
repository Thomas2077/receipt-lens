import { homeInfo, toMajor } from './currency';

/** 按记账货币显示金额（名字是历史遗留，不只是日元）。`value` 是存储用的整数。 */
export function yen(value: number): string {
  const sign = value < 0 ? '-' : '';
  const { symbol, decimals } = homeInfo();
  const [int, frac] = toMajor(Math.abs(Math.round(value))).toFixed(decimals).split('.');
  return `${sign}${symbol}${int.replace(/\B(?=(\d{3})+(?!\d))/g, ',')}${frac ? `.${frac}` : ''}`;
}

/** 窄格子里用的金额：不带货币符号和小数，一万以上写成「1.2万」。 */
export function compact(value: number): string {
  const n = Math.round(toMajor(Math.abs(value)));
  const sign = value < 0 ? '-' : '';
  if (n < 10_000) return sign + n.toString().replace(/\B(?=(\d{3})+(?!\d))/g, ',');
  const wan = n / 10_000;
  return `${sign}${wan < 100 ? wan.toFixed(1).replace(/\.0$/, '') : Math.round(wan)}万`;
}

export function percent(rate: number): string {
  const p = Math.round(rate * 100);
  return `${p >= 0 ? '+' : ''}${p}%`;
}

const pad = (n: number) => n.toString().padStart(2, '0');
const WEEKDAYS = ['星期日', '星期一', '星期二', '星期三', '星期四', '星期五', '星期六'];

export const fmt = {
  monthDay: (d: Date) => `${pad(d.getMonth() + 1)}/${pad(d.getDate())}`,
  full: (d: Date) =>
    `${d.getFullYear()}/${pad(d.getMonth() + 1)}/${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}`,
  /** 带秒：2026/12/01 18:42:05 */
  fullSec: (d: Date) =>
    `${d.getFullYear()}/${pad(d.getMonth() + 1)}/${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}:${pad(d.getSeconds())}`,
  date: (d: Date) => `${d.getFullYear()}/${pad(d.getMonth() + 1)}/${pad(d.getDate())}`,
  /** 文件名用：2026-12-04 */
  isoDate: (d: Date) => `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())}`,
  /** URL 参数用：2026-12 */
  monthParam: (d: Date) => `${d.getFullYear()}-${pad(d.getMonth() + 1)}`,
  yearMonth: (d: Date) => `${d.getFullYear()}年${d.getMonth() + 1}月`,
  month: (d: Date) => `${d.getMonth() + 1}月`,
  dayHeader: (d: Date) => `${d.getMonth() + 1}月${d.getDate()}日 ${WEEKDAYS[d.getDay()]}`,
};

export function startOfMonth(d: Date): Date {
  return new Date(d.getFullYear(), d.getMonth(), 1);
}

export function addMonths(d: Date, n: number): Date {
  return new Date(d.getFullYear(), d.getMonth() + n, 1);
}

/** 读 URL 参数「2026-12」，读不出来就用本月。 */
export function parseMonthParam(s: string | undefined): Date {
  const m = s?.match(/^(\d{4})-(\d{1,2})$/);
  return m ? new Date(+m[1], +m[2] - 1, 1) : startOfMonth(new Date());
}

export function sameDay(a: Date, b: Date): boolean {
  return sameMonth(a, b) && a.getDate() === b.getDate();
}

export function sameMonth(a: Date, b: Date): boolean {
  return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth();
}
