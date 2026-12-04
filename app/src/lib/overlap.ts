/**
 * 连续截图时屏幕有重叠，同一件商品会出现在两张图里。这里只做标记，删不删由用户决定。
 */
export interface ShotLine {
  /** 来自第几张截图 */
  image: number;
  name: string;
  /** 这一行的金额（截图上的原币种） */
  price: number;
  quantity: number;
  /** 订单号 / 下单日期，截图里看不到就是空字符串 */
  orderId: string;
  orderDate: string;
}

const normalize = (s: string) =>
  s
    .normalize('NFKC')
    .toLowerCase()
    .replace(/[\s.…·,，、()（）[\]【】-]/g, '');

/** 名字可能在某一张图里被截断成「…」，所以长一点的前缀相同也算。 */
function sameName(a: string, b: string): boolean {
  const x = normalize(a);
  const y = normalize(b);
  if (x === y) return true;
  const [short, long] = x.length < y.length ? [x, y] : [y, x];
  return short.length >= 8 && long.startsWith(short);
}

/** 两边都读到了才比较。 */
const compatible = (a: string, b: string) => !a || !b || a === b;

const sameLine = (a: ShotLine, b: ShotLine) =>
  a.price === b.price &&
  a.quantity === b.quantity &&
  compatible(a.orderId, b.orderId) &&
  compatible(a.orderDate, b.orderDate) &&
  sameName(a.name, b.name);

/**
 * 返回和 lines 一一对应的数组：true 表示这一行很可能是前面某张截图里已经出现过的。
 * 同一张截图里的两行相同商品不算重复；前面的一行在后面每张图里最多对上一次。
 */
export function findOverlaps(lines: ShotLine[]): boolean[] {
  const flags = lines.map(() => false);
  const claimed = new Set<string>();
  lines.forEach((line, i) => {
    const match = lines.findIndex(
      (other, j) => !flags[j] && other.image < line.image && !claimed.has(`${line.image}:${j}`) && sameLine(other, line),
    );
    if (match >= 0) {
      flags[i] = true;
      claimed.add(`${line.image}:${match}`);
    }
  });
  return flags;
}
