import { isCurrencyCode, type CurrencyCode } from './currency';
import { fmt } from './format';
import {
  CATEGORIES,
  INCOME_CATEGORIES,
  type Category,
  type Fx,
  type Income,
  type IncomeCategory,
  type MergeBackup,
  type Receipt,
  type ReceiptItem,
} from './types';

/**
 * 备份文件格式。以后改了数据结构就把 SCHEMA_VERSION 加一，并在 parseBackup 里把旧版本转换过来。
 *
 * 版本 1：小票（含明细和合并备份）、收入、设置、「不是重复」记录、分类表；
 * 选了「包含图片」时 images 里是 { 图片引用: base64 JPEG }。
 */
export const SCHEMA_VERSION = 1;
const APP_ID = 'receipt-lens';

export interface BackupSettings {
  monthlyBudget: number;
  accent: string;
  /** 旧备份没有这个字段，按日元 */
  currency?: CurrencyCode;
}

export interface BackupData {
  receipts: Receipt[];
  incomes: Income[];
  settings: BackupSettings | null;
  ignoredDuplicates: string[];
  images: Record<string, string>;
}

export interface BackupFile extends BackupData {
  app: typeof APP_ID;
  schemaVersion: number;
  exportedAt: string;
  categories: { expense: readonly string[]; income: readonly string[] };
}

export interface BackupSummary {
  receipts: number;
  incomes: number;
  images: number;
  exportedAt: Date | null;
  from: Date | null;
  to: Date | null;
}

export class BackupError extends Error {}

export function backupFileName(now = new Date(), withImages = false): string {
  return `backup_${fmt.isoDate(now)}${withImages ? '_images' : ''}.json`;
}

export function buildBackup(data: BackupData, now = new Date()): string {
  const file: BackupFile = {
    app: APP_ID,
    schemaVersion: SCHEMA_VERSION,
    exportedAt: now.toISOString(),
    categories: { expense: CATEGORIES, income: INCOME_CATEGORIES },
    ...data,
  };
  return JSON.stringify(file);
}

// MARK: - 读取与校验

const isObj = (v: unknown): v is Record<string, unknown> => typeof v === 'object' && v !== null && !Array.isArray(v);
const str = (v: unknown, fallback = '') => (typeof v === 'string' ? v : fallback);
const num = (v: unknown, fallback = 0) => (typeof v === 'number' && Number.isFinite(v) ? v : fallback);
const validDate = (v: unknown) => typeof v === 'string' && !Number.isNaN(new Date(v).getTime());

function sanitizeFx(v: unknown): Fx | undefined {
  if (!isObj(v) || typeof v.code !== 'string' || num(v.rate) <= 0) return undefined;
  const rates = isObj(v.rates) ? Object.fromEntries(Object.entries(v.rates).filter(([, n]) => num(n) > 0)) : undefined;
  return { code: v.code, rate: num(v.rate), rates: rates as Record<string, number> | undefined };
}

function sanitizeItem(v: unknown): ReceiptItem | null {
  if (!isObj(v) || typeof v.id !== 'string') return null;
  const name = str(v.originalName) || str(v.translatedName);
  if (!name) return null;
  return {
    id: v.id,
    originalName: name,
    translatedName: str(v.translatedName, name),
    category: (CATEGORIES as readonly string[]).includes(str(v.category)) ? (v.category as Category) : '其他',
    price: Math.round(num(v.price)),
    quantity: Math.max(1, Math.round(num(v.quantity, 1))),
    confidence: num(v.confidence, 1),
    productId: typeof v.productId === 'string' ? v.productId : null,
    ...(typeof v.origPrice === 'number' ? { origPrice: v.origPrice } : null),
  };
}

function sanitizeReceipt(v: unknown, depth = 0): Receipt | null {
  if (!isObj(v) || typeof v.id !== 'string' || !validDate(v.date) || !Array.isArray(v.items)) return null;
  const receipt: Receipt = {
    id: v.id,
    store: str(v.store, '未知店铺') || '未知店铺',
    date: v.date as string,
    paymentMethod: str(v.paymentMethod, '现金'),
    imageUri: typeof v.imageUri === 'string' ? v.imageUri : null,
    printedTotal: Math.round(num(v.printedTotal)),
    isConfirmed: v.isConfirmed !== false,
    items: v.items.map(sanitizeItem).filter((i): i is ReceiptItem => i !== null),
  };
  const fx = sanitizeFx(v.fx);
  if (fx) receipt.fx = fx;
  if (typeof v.origTotal === 'number') receipt.origTotal = v.origTotal;
  // 合并备份最多保留几层，防止坏文件无限嵌套。
  if (depth < 20 && isObj(v.mergeBackup)) {
    const previous = sanitizeReceipt(v.mergeBackup.previous, depth + 1);
    if (previous) {
      const removed = Array.isArray(v.mergeBackup.removed) ? v.mergeBackup.removed : [];
      const backup: MergeBackup = {
        at: validDate(v.mergeBackup.at) ? (v.mergeBackup.at as string) : new Date().toISOString(),
        previous,
        removed: removed.map((r) => sanitizeReceipt(r, depth + 1)).filter((r): r is Receipt => r !== null),
      };
      receipt.mergeBackup = backup;
    }
  }
  return receipt;
}

function sanitizeIncome(v: unknown): Income | null {
  if (!isObj(v) || typeof v.id !== 'string' || !validDate(v.date)) return null;
  const amount = Math.round(num(v.amount));
  if (amount <= 0) return null;
  const orig = sanitizeFx(v.orig);
  return {
    ...(orig && isObj(v.orig) ? { orig: { ...orig, amount: num(v.orig.amount) } } : null),
    id: v.id,
    amount,
    date: v.date as string,
    category: (INCOME_CATEGORIES as readonly string[]).includes(str(v.category)) ? (v.category as IncomeCategory) : '其他',
    note: str(v.note),
  };
}

/** 解析备份文件；格式不对时抛出 BackupError，消息直接给用户看。 */
export function parseBackup(text: string): BackupData {
  let raw: unknown;
  try {
    raw = JSON.parse(text);
  } catch {
    throw new BackupError('文件内容不是有效的 JSON，可能不是备份文件，或者文件已经损坏。');
  }
  if (!isObj(raw) || raw.app !== APP_ID) {
    throw new BackupError('这不是「大饼记账」导出的备份文件。请选择文件名类似 backup_2026-12-04.json 的文件。');
  }
  const version = num(raw.schemaVersion, -1);
  if (version < 1) throw new BackupError('备份文件缺少版本号（schemaVersion），无法确认格式。');
  if (version > SCHEMA_VERSION) {
    throw new BackupError(`这个备份来自更新版本的 App（格式版本 ${version}），请先更新 App 再导入。`);
  }
  if (!Array.isArray(raw.receipts)) throw new BackupError('备份文件里没有小票数据（receipts），文件可能不完整。');

  const receipts = raw.receipts.map((r) => sanitizeReceipt(r)).filter((r): r is Receipt => r !== null);
  const incomes = (Array.isArray(raw.incomes) ? raw.incomes : []).map(sanitizeIncome).filter((i): i is Income => i !== null);
  if (raw.receipts.length > 0 && receipts.length === 0) {
    throw new BackupError('备份文件里的小票格式都不对，没有可以导入的记录。');
  }
  const settings = isObj(raw.settings)
    ? { monthlyBudget: Math.max(1, Math.round(num(raw.settings.monthlyBudget, 60_000))), accent: str(raw.settings.accent, 'green'), currency: isCurrencyCode(raw.settings.currency) ? raw.settings.currency : undefined }
    : null;
  const ignoredDuplicates = Array.isArray(raw.ignoredDuplicates)
    ? raw.ignoredDuplicates.filter((k): k is string => typeof k === 'string')
    : [];
  const images: Record<string, string> = {};
  if (isObj(raw.images)) for (const [k, v] of Object.entries(raw.images)) if (typeof v === 'string') images[k] = v;
  return { receipts, incomes, settings, ignoredDuplicates, images };
}

export function summarize(data: BackupData, text?: string): BackupSummary {
  const dates = [...data.receipts.map((r) => r.date), ...data.incomes.map((i) => i.date)].sort();
  let exportedAt: Date | null = null;
  if (text) {
    try {
      const at = (JSON.parse(text) as { exportedAt?: string }).exportedAt;
      if (at && validDate(at)) exportedAt = new Date(at);
    } catch {
      // 上面已经校验过了。
    }
  }
  return {
    receipts: data.receipts.length,
    incomes: data.incomes.length,
    images: Object.keys(data.images).length,
    exportedAt,
    from: dates.length ? new Date(dates[0]) : null,
    to: dates.length ? new Date(dates[dates.length - 1]) : null,
  };
}

/** 合并导入：按 ID 去重，已有的记录保持不变，只加入备份里新的记录。 */
export function mergeData(
  current: { receipts: Receipt[]; incomes: Income[]; ignoredDuplicates: string[] },
  incoming: BackupData,
): { receipts: Receipt[]; incomes: Income[]; ignoredDuplicates: string[]; added: { receipts: number; incomes: number } } {
  const receiptIds = new Set(current.receipts.map((r) => r.id));
  const incomeIds = new Set(current.incomes.map((i) => i.id));
  const newReceipts = incoming.receipts.filter((r) => !receiptIds.has(r.id));
  const newIncomes = incoming.incomes.filter((i) => !incomeIds.has(i.id));
  return {
    receipts: [...current.receipts, ...newReceipts],
    incomes: [...current.incomes, ...newIncomes],
    ignoredDuplicates: [...new Set([...current.ignoredDuplicates, ...incoming.ignoredDuplicates])],
    added: { receipts: newReceipts.length, incomes: newIncomes.length },
  };
}

/** 一张小票和它合并备份里所有用到的图片引用。 */
export function imageRefsOf(r: Receipt): string[] {
  const refs = r.imageUri ? [r.imageUri] : [];
  if (r.mergeBackup) {
    refs.push(...imageRefsOf(r.mergeBackup.previous));
    for (const x of r.mergeBackup.removed) refs.push(...imageRefsOf(x));
  }
  return refs;
}
