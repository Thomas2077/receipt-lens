import type { Category } from './types';

/**
 * 本地的日文商品名 → 中文 + 分类词典。没有后台时用它做翻译；
 * 词典里没有的商品会标成「不确定」，让用户自己改。
 * 匹配前会做 NFKC 归一化，所以半角片假名（ﾀﾏｺﾞ）也能命中全角词条。
 */
const ENTRIES: { keys: string[]; zh: string; category: Category }[] = [
  { keys: ['鶏むね', '鶏ムネ', 'ムネ肉'], zh: '鸡胸肉', category: '肉类' },
  { keys: ['鶏もも', '鶏モモ', 'モモ肉'], zh: '鸡腿肉', category: '肉类' },
  { keys: ['豚バラ'], zh: '五花肉', category: '肉类' },
  { keys: ['豚こま', '豚コマ', '豚小間'], zh: '猪肉片', category: '肉类' },
  { keys: ['ひき肉', '挽肉', 'ミンチ'], zh: '肉末', category: '肉类' },
  { keys: ['牛肉', '牛カルビ', '牛こま'], zh: '牛肉', category: '肉类' },
  { keys: ['ベーコン'], zh: '培根', category: '肉类' },
  { keys: ['ウインナー', 'ソーセージ'], zh: '香肠', category: '肉类' },
  { keys: ['卵', 'たまご', '玉子', 'タマゴ'], zh: '鸡蛋', category: '蛋' },
  { keys: ['ブロッコリー'], zh: '西兰花', category: '蔬菜' },
  { keys: ['キャベツ'], zh: '卷心菜', category: '蔬菜' },
  { keys: ['玉ねぎ', '玉葱', 'たまねぎ', 'タマネギ'], zh: '洋葱', category: '蔬菜' },
  { keys: ['にんじん', '人参', 'ニンジン'], zh: '胡萝卜', category: '蔬菜' },
  { keys: ['じゃがいも', 'ジャガイモ', '馬鈴薯'], zh: '土豆', category: '蔬菜' },
  { keys: ['もやし', 'モヤシ'], zh: '豆芽', category: '蔬菜' },
  { keys: ['トマト'], zh: '番茄', category: '蔬菜' },
  { keys: ['ほうれん草', 'ホウレンソウ'], zh: '菠菜', category: '蔬菜' },
  { keys: ['きゅうり', 'キュウリ', '胡瓜'], zh: '黄瓜', category: '蔬菜' },
  { keys: ['ねぎ', 'ネギ'], zh: '葱', category: '蔬菜' },
  { keys: ['バナナ'], zh: '香蕉', category: '蔬菜' },
  { keys: ['りんご', 'リンゴ'], zh: '苹果', category: '蔬菜' },
  { keys: ['豆腐', 'トウフ'], zh: '豆腐', category: '豆制品' },
  { keys: ['納豆', 'ナットウ'], zh: '纳豆', category: '豆制品' },
  { keys: ['油揚', '厚揚'], zh: '油豆腐', category: '豆制品' },
  { keys: ['鮭', 'サーモン'], zh: '三文鱼', category: '海鲜' },
  { keys: ['えび', '海老', 'エビ'], zh: '虾', category: '海鲜' },
  { keys: ['さば', '鯖', 'サバ'], zh: '鲭鱼', category: '海鲜' },
  { keys: ['牛乳', 'ミルク'], zh: '牛奶', category: '乳制品' },
  { keys: ['ヨーグルト'], zh: '酸奶', category: '乳制品' },
  { keys: ['チーズ'], zh: '奶酪', category: '乳制品' },
  { keys: ['食パン', 'パン'], zh: '面包', category: '主食' },
  { keys: ['うどん', 'ウドン'], zh: '乌冬面', category: '主食' },
  { keys: ['パスタ', 'スパゲ'], zh: '意面', category: '主食' },
  { keys: ['ラーメン'], zh: '拉面', category: '主食' },
  { keys: ['米', 'ごはん', 'ゴハン'], zh: '大米', category: '主食' },
  { keys: ['ポテトチップス', 'ポテチ'], zh: '薯片', category: '零食' },
  { keys: ['チョコ'], zh: '巧克力', category: '零食' },
  { keys: ['アイス'], zh: '冰淇淋', category: '零食' },
  { keys: ['クッキー', 'ビスケット'], zh: '饼干', category: '零食' },
  { keys: ['お茶', '緑茶', 'オチャ'], zh: '茶饮料', category: '饮料' },
  { keys: ['コーヒー'], zh: '咖啡', category: '饮料' },
  { keys: ['ジュース'], zh: '果汁', category: '饮料' },
  { keys: ['ビール'], zh: '啤酒', category: '饮料' },
  { keys: ['天然水', '水'], zh: '矿泉水', category: '饮料' },
  { keys: ['醤油', 'しょうゆ', 'ショウユ'], zh: '酱油', category: '调味料' },
  { keys: ['味噌', 'みそ', 'ミソ'], zh: '味噌', category: '调味料' },
  { keys: ['砂糖', 'サトウ'], zh: '白糖', category: '调味料' },
  { keys: ['マヨネーズ'], zh: '蛋黄酱', category: '调味料' },
  { keys: ['塩'], zh: '盐', category: '调味料' },
  { keys: ['油', 'オイル'], zh: '食用油', category: '调味料' },
  { keys: ['トイレットペーパー', 'トイレット'], zh: '卫生纸', category: '日用品' },
  { keys: ['ティッシュ'], zh: '纸巾', category: '日用品' },
  { keys: ['洗剤'], zh: '洗涤剂', category: '日用品' },
  { keys: ['シャンプー'], zh: '洗发水', category: '日用品' },
  { keys: ['ゴミ袋'], zh: '垃圾袋', category: '日用品' },
  { keys: ['ラップ'], zh: '保鲜膜', category: '日用品' },
  { keys: ['弁当', 'ベントウ'], zh: '便当', category: '外食' },
  { keys: ['おにぎり', 'オニギリ'], zh: '饭团', category: '外食' },
];

const QUANTITY_RULES: [RegExp, (m: RegExpMatchArray) => string][] = [
  [/(\d+)\s*個入/, (m) => `${m[1]}个装`],
  [/(\d+(?:\.\d+)?)\s*kg/i, (m) => `${m[1]}公斤`],
  [/(\d+)\s*g(?![a-z])/i, (m) => `${m[1]}克`],
  [/(\d+)\s*P(?![a-z])/, (m) => `${m[1]}盒装`],
  [/(\d+)\s*ロール/, (m) => `${m[1]}卷`],
  [/(\d+)\s*枚/, (m) => `${m[1]}片`],
  [/(\d+)\s*本/, (m) => `${m[1]}根`],
  [/(\d+)\s*ml/i, (m) => `${m[1]}毫升`],
  [/(\d+(?:\.\d+)?)\s*L(?![a-z])/, (m) => `${m[1]}升`],
];

export function quantitySuffix(text: string): string | null {
  const t = text.normalize('NFKC');
  for (const [re, make] of QUANTITY_RULES) {
    const m = t.match(re);
    if (m) return make(m);
  }
  return null;
}

export interface Translation {
  zh: string;
  category: Category;
  confident: boolean;
}

export function translate(japanese: string): Translation {
  const t = japanese.normalize('NFKC');
  const entry = ENTRIES.find((e) => e.keys.some((k) => t.includes(k)));
  if (!entry) return { zh: japanese, category: '其他', confident: false };
  const suffix = quantitySuffix(t);
  return { zh: suffix ? `${entry.zh} ${suffix}` : entry.zh, category: entry.category, confident: true };
}

/** 商品主表的合并键：NFKC、平假名转片假名、去空格和问号。 */
export function productKey(name: string): string {
  return name
    .normalize('NFKC')
    .replace(/[ぁ-ゖ]/g, (ch) => String.fromCharCode(ch.charCodeAt(0) + 0x60))
    .replace(/[\s?？]/g, '')
    .toLowerCase();
}
