import { Platform, type TextStyle, type ViewStyle } from 'react-native';

/**
 * 界面风格（主题），按「大饼记账」设计稿：
 *
 * - minimal（普通）：奶油色底、咖啡棕主色、圆润的 Nunito 数字。
 * - cyber（赛博）：深蓝网格底、霓虹青 / 品红 / 荧光绿、Orbitron 数字、发光描边。
 *
 * 两套都有猫咪元素（猫耳卡片、猫爪、探头猫），颜色在 cat 里。
 * 组件不要直接写颜色，统一从 useTheme() 取；样式表用 makeStyles（见 useTheme.ts）。
 * key 沿用 'minimal'，这样以前保存的设置不用迁移。
 */
export type ThemeKey = 'minimal' | 'cyber';

export const THEME_OPTIONS = [
  { key: 'minimal', name: '普通', desc: '奶油色底、咖啡棕，温暖可爱' },
  { key: 'cyber', name: '赛博', desc: '深蓝网格、霓虹发光，未来感' },
] as const;

export interface Palette {
  /** 页面背景 */
  background: string;
  /** 卡片、输入框 */
  card: string;
  text: string;
  secondary: string;
  divider: string;
  warning: string;
  warningBg: string;
  /** 进度条底色 */
  track: string;
  muted: string;
  orange: string;
  /** 主色按钮上的文字 */
  onAccent: string;
  /** 小票列表里金额的颜色 */
  amount: string;
  /** 小标题等点缀色 */
  highlight: string;
  /** 「比上月少了」这类好消息的颜色 */
  good: string;
  /** 主色淡底（小标签、日期块） */
  chip: string;
  /** 弹窗后面的遮罩 */
  backdrop: string;
}

/** 猫咪元素和拍小票按钮的颜色。 */
export interface CatColors {
  earStroke: string;
  earInner: string;
  peekBody: string;
  stripe: string;
  eye: string;
  fabBg: string;
  fabFg: string;
  fabBorder: string;
}

export interface Theme {
  key: ThemeKey;
  /** 赛博风格：深色、霓虹发光 */
  neon: boolean;
  palette: Palette;
  cat: CatColors;
  accent: string;
  /** 第二、第三点缀色（品红 / 荧光绿；普通风格是红和橄榄绿） */
  accent2: string;
  accent3: string;
  /** 收入的颜色 */
  income: string;
  /** 统计图表里每个大类的颜色（和 GROUPS 一一对应） */
  groupColors: Record<string, string>;
  /** 金额、数字用的字体 */
  mono: { regular: string; medium: string; bold: string };
  /** 不同字体视觉大小不一样，统一乘这个系数 */
  monoScale: number;
  /** 标题字体 */
  display: string | undefined;
  radius: { card: number; cardLarge: number; button: number; tag: number };
  cardShadow: ViewStyle;
  statusBar: 'dark' | 'light';
  /** 预算进度条等用的渐变色；null 表示用纯色 */
  gradient: [string, string] | null;
  /** 文字发光；普通风格下是空样式 */
  glow: (color: string, radius?: number) => TextStyle;
  /** 图标等小元素的主色发光（只在赛博风格下有效果） */
  glowBox: ViewStyle;
  /** 卡片描边和发光（large 是首页大卡片） */
  cardFrame: (large: boolean) => ViewStyle;
}

/** 以前的「主色」设置；现在两套风格的颜色都是固定的，只为读旧设置保留。 */
export const ACCENTS = [
  { key: 'green', name: '深绿', color: '#1F6F4A' },
  { key: 'blue', name: '蓝', color: '#2457C5' },
  { key: 'orange', name: '橙', color: '#C2410C' },
  { key: 'black', name: '黑', color: '#1C1B19' },
] as const;

export type AccentKey = (typeof ACCENTS)[number]['key'];

/** 赛博风格的霓虹色（来自设计稿）。 */
export const NEON = {
  cyan: '#22E6F2',
  magenta: '#FF3DA8',
  lime: '#C6FF3D',
  yellow: '#FFE066',
  orange: '#FF9F3D',
  red: '#FF5C8A',
  purple: '#9D7BFF',
} as const;

/** 字体没加载好时的后备等宽字体。 */
export const monoFallback = Platform.select({ ios: 'Menlo', android: 'monospace', default: 'monospace' });

const NUNITO = { regular: 'Nunito_700Bold', medium: 'Nunito_700Bold', bold: 'Nunito_800ExtraBold' };
const ORBITRON = { regular: 'Orbitron_500Medium', medium: 'Orbitron_600SemiBold', bold: 'Orbitron_800ExtraBold' };

const NORMAL: Theme = {
  key: 'minimal',
  neon: false,
  palette: {
    background: '#FBF6EE',
    card: '#FFFFFF',
    text: '#2A2420',
    secondary: '#6B5E52',
    divider: '#EADFCF',
    warning: '#B8322A',
    warningBg: '#F8E1DC',
    track: '#F1E6D6',
    muted: '#B3A493',
    orange: '#C8784A',
    onAccent: '#FFFFFF',
    amount: '#2A2420',
    highlight: '#2A2420',
    good: '#4E7A1E',
    chip: '#F6ECDD',
    backdrop: 'rgba(42,36,32,0.3)',
  },
  cat: {
    earStroke: '#EADFCF',
    earInner: '#F3C9BC',
    peekBody: '#C8A77B',
    stripe: '#3B2F25',
    eye: '#D3DE5E',
    fabBg: '#B8322A',
    fabFg: '#FFFFFF',
    fabBorder: 'transparent',
  },
  accent: '#A65E22',
  accent2: '#B8322A',
  accent3: '#5E7A1E',
  income: '#4E7A1E',
  groupColors: {
    食材: '#A65E22',
    零食饮料: '#D9A441',
    日用品: '#5E7A1E',
    交通: '#3E6E8E',
    服装: '#B8322A',
    外食: '#E08A5A',
    其他: '#A8998A',
  },
  mono: NUNITO,
  monoScale: 1,
  display: 'Nunito_800ExtraBold',
  radius: { card: 20, cardLarge: 24, button: 16, tag: 999 },
  cardShadow: { shadowColor: '#785A32', shadowOpacity: 0.1, shadowRadius: 10, shadowOffset: { width: 0, height: 6 }, elevation: 2 },
  statusBar: 'dark',
  gradient: null,
  glow: () => ({}),
  glowBox: {},
  cardFrame: () => ({ borderWidth: 1, borderColor: '#EADFCF' }),
};

const CYBER_DIVIDER = '#2E2A55';

const CYBER: Theme = {
  key: 'cyber',
  neon: true,
  palette: {
    background: '#0A0A16',
    card: '#15132A',
    text: '#F2F0FF',
    secondary: '#A9A6C8',
    divider: CYBER_DIVIDER,
    warning: NEON.red,
    warningBg: 'rgba(255,92,138,0.14)',
    track: '#2A2650',
    muted: '#5F5A8C',
    orange: NEON.orange,
    onAccent: '#0A0A16',
    amount: '#FFFFFF',
    highlight: NEON.cyan,
    good: NEON.lime,
    chip: 'rgba(34,230,242,0.12)',
    backdrop: 'rgba(5,4,14,0.72)',
  },
  cat: {
    earStroke: NEON.cyan,
    earInner: NEON.magenta,
    peekBody: '#231B3F',
    stripe: NEON.magenta,
    eye: NEON.lime,
    fabBg: NEON.magenta,
    fabFg: '#0A0A16',
    fabBorder: NEON.cyan,
  },
  accent: NEON.cyan,
  accent2: NEON.magenta,
  accent3: NEON.lime,
  income: NEON.lime,
  groupColors: {
    食材: NEON.lime,
    零食饮料: NEON.yellow,
    日用品: NEON.cyan,
    交通: NEON.purple,
    服装: NEON.red,
    外食: NEON.magenta,
    其他: NEON.orange,
  },
  mono: ORBITRON,
  monoScale: 0.86,
  display: 'Orbitron_800ExtraBold',
  radius: { card: 20, cardLarge: 24, button: 16, tag: 999 },
  cardShadow: {},
  statusBar: 'light',
  gradient: [NEON.cyan, NEON.magenta],
  glow: (color, radius = 10) => ({ textShadowColor: color, textShadowRadius: radius, textShadowOffset: { width: 0, height: 0 } }),
  glowBox: { shadowColor: NEON.cyan, shadowOpacity: 0.8, shadowRadius: 6, shadowOffset: { width: 0, height: 0 } },
  cardFrame: (large) =>
    large
      ? {
          borderWidth: 1,
          borderColor: 'rgba(34,230,242,0.45)',
          shadowColor: NEON.cyan,
          shadowOpacity: 0.35,
          shadowRadius: 16,
          shadowOffset: { width: 0, height: 0 },
        }
      : { borderWidth: 1, borderColor: CYBER_DIVIDER },
};

export function getTheme(key: ThemeKey): Theme {
  return key === 'cyber' ? CYBER : NORMAL;
}
