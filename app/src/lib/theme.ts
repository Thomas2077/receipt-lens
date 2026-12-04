import { Platform, type TextStyle, type ViewStyle } from 'react-native';

/**
 * 界面风格（主题）。
 *
 * - minimal：「小票极简」，浅色背景 + 一个主色（可以在设置里换）。
 * - cyber：赛博朋克像素风，深色背景、霓虹描边和发光、像素字体和像素图标。
 *
 * 组件不要直接写颜色，统一从 useTheme() 取；样式表用 makeStyles（见 useTheme.ts）。
 */
export type ThemeKey = 'minimal' | 'cyber';

export const THEME_OPTIONS = [
  { key: 'minimal', name: '极简', desc: '浅色、干净，默认风格' },
  { key: 'cyber', name: '赛博像素', desc: '深色霓虹、像素字体和图标' },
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
  /** 弹窗后面的遮罩 */
  backdrop: string;
}

export interface Theme {
  key: ThemeKey;
  /** 像素风：用像素图标、像素字体、霓虹效果 */
  pixel: boolean;
  palette: Palette;
  accent: string;
  /** 收入的颜色 */
  income: string;
  /** 统计图表里每个大类的颜色（和 GROUPS 一一对应） */
  groupColors: Record<string, string>;
  /** 金额、数字用的等宽字体 */
  mono: { regular: string; medium: string; bold: string };
  /** 像素字体看起来偏小，统一放大一点 */
  monoScale: number;
  /** 标题用的像素字体（只有英文和数字，中文会自动用系统字体） */
  display: string | undefined;
  radius: { card: number; cardLarge: number; button: number; tag: number };
  cardShadow: ViewStyle;
  statusBar: 'dark' | 'light';
  /** 预算进度条等用的渐变色；null 表示用纯色 */
  gradient: [string, string] | null;
  /** 文字发光；极简风格下是空样式 */
  glow: (color: string, radius?: number) => TextStyle;
  /** 图标等小元素的主色发光（只在像素风格下有效果） */
  glowBox: ViewStyle;
  /** 卡片的霓虹描边和发光（large 是首页大卡片） */
  cardFrame: (large: boolean) => ViewStyle;
}

export const ACCENTS = [
  { key: 'green', name: '深绿', color: '#1F6F4A' },
  { key: 'blue', name: '蓝', color: '#2457C5' },
  { key: 'orange', name: '橙', color: '#C2410C' },
  { key: 'black', name: '黑', color: '#1C1B19' },
] as const;

export type AccentKey = (typeof ACCENTS)[number]['key'];

export function accentColor(key: AccentKey): string {
  return ACCENTS.find((a) => a.key === key)?.color ?? ACCENTS[0].color;
}

const MINIMAL_PALETTE: Palette = {
  background: '#F6F4EF',
  card: '#FFFFFF',
  text: '#1C1B19',
  secondary: '#6B675F',
  divider: '#E2DED5',
  warning: '#9A3412',
  warningBg: '#FDEBDD',
  track: '#EEEBE4',
  muted: '#A8A196',
  orange: '#C2410C',
  onAccent: '#FFFFFF',
  amount: '#1C1B19',
  highlight: '#1C1B19',
  backdrop: 'rgba(0,0,0,0.25)',
};

/** 赛博像素风的颜色（来自设计稿）。 */
export const NEON = {
  cyan: '#3ff3ff',
  magenta: '#ff3dbd',
  lime: '#b6ff3d',
  yellow: '#ffe066',
  orange: '#ff9f3d',
  red: '#ff3d6e',
  purple: '#b57bff',
} as const;

const CYBER_PALETTE: Palette = {
  background: '#07061a',
  card: '#120a2e',
  text: '#e9e6ff',
  secondary: '#8c85b8',
  divider: '#2a1f5c',
  warning: NEON.red,
  warningBg: 'rgba(255,61,110,0.12)',
  track: '#1d1442',
  muted: '#5d5690',
  orange: NEON.orange,
  onAccent: '#07061a',
  amount: NEON.lime,
  highlight: NEON.magenta,
  backdrop: 'rgba(3,2,12,0.7)',
};

const IBM = { regular: 'IBMPlexMono_400Regular', medium: 'IBMPlexMono_500Medium', bold: 'IBMPlexMono_700Bold' };
const VT = { regular: 'VT323_400Regular', medium: 'VT323_400Regular', bold: 'VT323_400Regular' };

/** 字体没加载好时的后备等宽字体。 */
export const monoFallback = Platform.select({ ios: 'Menlo', android: 'monospace', default: 'monospace' });

const cache = new Map<string, Theme>();

/** 同样的参数返回同一个对象（makeStyles 用它做缓存）。 */
export function getTheme(key: ThemeKey, accentKey: AccentKey): Theme {
  const id = key === 'cyber' ? 'cyber' : `minimal-${accentKey}`;
  const hit = cache.get(id);
  if (hit) return hit;
  const theme = key === 'cyber' ? cyberTheme() : minimalTheme(accentColor(accentKey), accentKey);
  cache.set(id, theme);
  return theme;
}

function minimalTheme(accent: string, accentKey: AccentKey): Theme {
  return {
    key: 'minimal',
    pixel: false,
    palette: MINIMAL_PALETTE,
    accent,
    income: accentKey === 'blue' ? '#7C3AED' : '#2457C5',
    groupColors: {
      食材: '#2F7D5B',
      零食饮料: '#CA8A04',
      日用品: '#2457C5',
      交通: '#7C3AED',
      服装: '#BE185D',
      外食: '#C2410C',
      其他: '#8A8478',
    },
    mono: IBM,
    monoScale: 1,
    display: undefined,
    radius: { card: 16, cardLarge: 20, button: 14, tag: 8 },
    cardShadow: { shadowColor: '#000', shadowOpacity: 0.03, shadowRadius: 6, shadowOffset: { width: 0, height: 2 }, elevation: 1 },
    statusBar: 'dark',
    gradient: null,
    glow: () => ({}),
    glowBox: {},
    cardFrame: () => ({}),
  };
}

function cyberTheme(): Theme {
  const accent = NEON.cyan;
  return {
    key: 'cyber',
    pixel: true,
    palette: CYBER_PALETTE,
    accent,
    income: NEON.magenta,
    groupColors: {
      食材: NEON.lime,
      零食饮料: NEON.yellow,
      日用品: NEON.cyan,
      交通: NEON.purple,
      服装: NEON.red,
      外食: NEON.magenta,
      其他: NEON.orange,
    },
    mono: VT,
    monoScale: 1.3,
    display: 'PressStart2P_400Regular',
    radius: { card: 16, cardLarge: 18, button: 12, tag: 6 },
    cardShadow: {},
    statusBar: 'light',
    gradient: [NEON.cyan, NEON.magenta],
    glow: (color, radius = 8) => ({ textShadowColor: color, textShadowRadius: radius, textShadowOffset: { width: 0, height: 0 } }),
    glowBox: { shadowColor: accent, shadowOpacity: 0.8, shadowRadius: 6, shadowOffset: { width: 0, height: 0 } },
    cardFrame: (large) =>
      large
        ? {
            borderWidth: 1.5,
            borderColor: accent,
            shadowColor: accent,
            shadowOpacity: 0.55,
            shadowRadius: 14,
            shadowOffset: { width: 0, height: 0 },
          }
        : { borderWidth: 1, borderColor: CYBER_PALETTE.divider },
  };
}
