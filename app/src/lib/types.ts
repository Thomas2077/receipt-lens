export const CATEGORIES = [
  '肉类',
  '蛋',
  '蔬菜',
  '豆制品',
  '海鲜',
  '乳制品',
  '主食',
  '调味料',
  '零食',
  '饮料',
  '日用品',
  '交通',
  '服装',
  '外食',
  '税',
  '其他',
] as const;

export type Category = (typeof CATEGORIES)[number];

/** 首页和统计图表用的大类（顺序固定，图表颜色按这个顺序分配）。 */
export const GROUPS = ['食材', '零食饮料', '日用品', '交通', '服装', '外食', '其他'] as const;
export type CategoryGroup = (typeof GROUPS)[number];

export function groupOf(c: Category): CategoryGroup {
  switch (c) {
    case '零食':
    case '饮料':
      return '零食饮料';
    case '日用品':
      return '日用品';
    case '交通':
      return '交通';
    case '服装':
      return '服装';
    case '外食':
      return '外食';
    case '税':
    case '其他':
      return '其他';
    default:
      return '食材';
  }
}

/** 识别置信度低于这个值就算「不确定」。 */
export const UNCERTAIN_THRESHOLD = 0.6;

export interface ReceiptItem {
  id: string;
  /** 小票上的日文原名 */
  originalName: string;
  /** 中文翻译 */
  translatedName: string;
  category: Category;
  /** 这一行的金额（日元） */
  price: number;
  quantity: number;
  /** 识别置信度 0..1 */
  confidence: number;
  /** 商品主表 ID：跨小票合并同一商品（归一化后的日文名） */
  productId: string | null;
  /** 截图重叠造成的疑似重复（只在草稿里有） */
  maybeDuplicate?: boolean;
  /** 换算前的外币金额（元，可带小数）；外币订单或小票才有 */
  origPrice?: number;
}

export interface Receipt {
  id: string;
  store: string;
  /** ISO 时间 */
  date: string;
  paymentMethod: string;
  /** 原图的本地 URI */
  imageUri: string | null;
  /** 小票上印的合计（0 表示未知） */
  printedTotal: number;
  /** 「稍后再改」保存的小票为 false */
  isConfirmed: boolean;
  items: ReceiptItem[];
  /** 合并重复小票时留的备份；有它就算「已合并」，可以撤销。 */
  mergeBackup?: MergeBackup;
  /** 外币换算信息：1 个外币合多少记账货币 */
  fx?: Fx;
  /** 原币种的小票合计 */
  origTotal?: number;
}

export interface Fx {
  /** 原币种 */
  code: string;
  /** 1 个原币种合多少记账货币 */
  rate: number;
  /** 以前用过的汇率，按记账货币记，切回去时沿用（包括手动填的） */
  rates?: Record<string, number>;
}

export interface MergeBackup {
  /** 合并的时间（ISO） */
  at: string;
  /** 合并前这条记录本来的样子 */
  previous: Receipt;
  /** 合并时被删掉的其他重复记录 */
  removed: Receipt[];
}

/** 识别结果草稿：确认前不写入存储。 */
export type DraftReceipt = Omit<Receipt, 'id' | 'isConfirmed' | 'mergeBackup'> & { id?: string;
  mergeBackup?: MergeBackup;
  /** 导入的全部截图，只用来在确认页放大查看，不保存 */
  previewUris?: string[];
};

export const INCOME_CATEGORIES = ['工资', '奖金', '其他'] as const;
export type IncomeCategory = (typeof INCOME_CATEGORIES)[number];

/** 一笔收入（手动记录）。 */
export interface Income {
  id: string;
  amount: number;
  /** ISO 时间 */
  date: string;
  category: IncomeCategory;
  note: string;
  /** 切换过记账货币后保留的原币种金额 */
  orig?: Fx & { amount: number };
}

export const isUncertain = (i: { confidence: number }) => i.confidence < UNCERTAIN_THRESHOLD;
export const itemsTotal = (items: { price: number }[]) => items.reduce((s, i) => s + i.price, 0);
export const itemsCount = (items: { quantity: number }[]) => items.reduce((s, i) => s + i.quantity, 0);
export const totalMatches = (r: { printedTotal: number; items: { price: number }[] }) =>
  r.printedTotal === 0 || r.printedTotal === itemsTotal(r.items);
export const unitPrice = (i: ReceiptItem) => (i.quantity > 0 ? Math.round(i.price / i.quantity) : i.price);

let counter = 0;
export function newId(): string {
  counter += 1;
  return `${Date.now().toString(36)}-${counter.toString(36)}-${Math.random().toString(36).slice(2, 8)}`;
}
