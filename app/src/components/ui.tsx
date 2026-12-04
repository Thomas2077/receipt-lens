import Feather from '@expo/vector-icons/Feather';
import { useId, type ComponentProps, type ReactNode } from 'react';
import { Pressable, Text, View, type StyleProp, type TextStyle, type ViewStyle } from 'react-native';
import Svg, { Defs, LinearGradient, Rect, Stop } from 'react-native-svg';
import { UI_ICONS } from '@/lib/icons';
import { makeStyles, useTheme } from '@/lib/useTheme';
import { PixelIcon } from './PixelIcon';

export type IconName = ComponentProps<typeof Feather>['name'];

/** 图标：赛博像素风格下有像素版的就用像素版，否则用 Feather。 */
export function Icon({ name, size = 20, color }: { name: IconName; size?: number; color?: string }) {
  const theme = useTheme();
  const c = color ?? theme.palette.text;
  const pixel = theme.pixel ? UI_ICONS[name] : undefined;
  if (pixel) return <PixelIcon rows={pixel} size={size} color={c} />;
  return <Feather name={name} size={size} color={c} />;
}

/** 金额、数字：等宽字体（像素风格下是像素字体，大数字会发光）。 */
export function Mono({
  children,
  size = 14,
  weight = 'regular',
  color,
  style,
}: {
  children: ReactNode;
  size?: number;
  weight?: 'regular' | 'medium' | 'bold';
  color?: string;
  style?: StyleProp<TextStyle>;
}) {
  const theme = useTheme();
  const c = color ?? theme.palette.text;
  return (
    <Text
      style={[
        { fontFamily: theme.mono[weight], fontSize: Math.round(size * theme.monoScale), color: c },
        size >= 24 ? theme.glow(c, 10) : null,
        style,
      ]}
      numberOfLines={1}
    >
      {children}
    </Text>
  );
}

export function Card({
  children,
  style,
  large,
}: {
  children: ReactNode;
  style?: StyleProp<ViewStyle>;
  large?: boolean;
}) {
  const theme = useTheme();
  return (
    <View
      style={[
        {
          backgroundColor: theme.palette.card,
          borderRadius: large ? theme.radius.cardLarge : theme.radius.card,
          padding: large ? 20 : 16,
        },
        theme.cardShadow,
        theme.cardFrame(!!large),
        style,
      ]}
    >
      {children}
    </View>
  );
}

export type TagKind = 'warning' | 'success' | 'solid';

export function Tag({ text, kind = 'warning', icon }: { text: string; kind?: TagKind; icon?: IconName }) {
  const theme = useTheme();
  const styles = useStyles();
  const { palette, accent } = theme;
  const fg = kind === 'warning' ? palette.warning : kind === 'success' ? accent : palette.onAccent;
  const bg = kind === 'warning' ? palette.warningBg : kind === 'success' ? `${accent}1A` : accent;
  return (
    <View style={[styles.tag, { backgroundColor: bg }, theme.pixel && kind !== 'solid' ? { borderWidth: 1, borderColor: fg } : null]}>
      {icon ? <Icon name={icon} size={12} color={fg} /> : null}
      <Text style={[styles.tagText, { color: fg }, theme.pixel ? { fontFamily: theme.mono.regular, fontSize: 15 } : null]}>
        {text}
      </Text>
    </View>
  );
}

export function PrimaryButton({
  title,
  onPress,
  icon,
  style,
  disabled,
}: {
  title: string;
  onPress: () => void;
  icon?: IconName;
  style?: StyleProp<ViewStyle>;
  disabled?: boolean;
}) {
  const theme = useTheme();
  const styles = useStyles();
  return (
    <Pressable
      onPress={onPress}
      disabled={disabled}
      accessibilityRole="button"
      style={({ pressed }) => [
        styles.button,
        { backgroundColor: theme.accent, opacity: disabled ? 0.4 : pressed ? 0.85 : 1 },
        theme.pixel ? styles.neonButton : null,
        style,
      ]}
    >
      {icon ? <Icon name={icon} size={18} color={theme.palette.onAccent} /> : null}
      <Text style={styles.primaryText}>{title}</Text>
    </Pressable>
  );
}

export function SecondaryButton({
  title,
  onPress,
  icon,
  style,
}: {
  title: string;
  onPress: () => void;
  icon?: IconName;
  style?: StyleProp<ViewStyle>;
}) {
  const styles = useStyles();
  return (
    <Pressable
      onPress={onPress}
      accessibilityRole="button"
      style={({ pressed }) => [styles.button, styles.secondary, { opacity: pressed ? 0.7 : 1 }, style]}
    >
      {icon ? <Icon name={icon} size={18} /> : null}
      <Text style={styles.secondaryText}>{title}</Text>
    </Pressable>
  );
}

/** 44×44 图标按钮（像素风格下是霓虹描边的方块）。 */
export function CircleButton({
  icon,
  onPress,
  filled,
  label,
  disabled,
}: {
  icon: IconName;
  onPress: () => void;
  filled?: boolean;
  label: string;
  disabled?: boolean;
}) {
  const theme = useTheme();
  const styles = useStyles();
  const iconColor = filled ? theme.palette.onAccent : theme.pixel ? theme.palette.highlight : theme.palette.text;
  return (
    <Pressable
      onPress={onPress}
      disabled={disabled}
      accessibilityLabel={label}
      accessibilityRole="button"
      style={({ pressed }) => [
        styles.circle,
        filled ? { backgroundColor: theme.accent, borderColor: theme.accent } : null,
        { opacity: disabled ? 0.5 : pressed ? 0.7 : 1 },
      ]}
    >
      <Icon name={icon} size={theme.pixel ? 24 : 19} color={iconColor} />
    </Pressable>
  );
}

/** 页面顶部栏：返回按钮 + 标题 + 右侧操作。 */
export function NavHeader({
  title,
  onBack,
  backIcon = 'chevron-left',
  right,
}: {
  title: string;
  onBack: () => void;
  backIcon?: IconName;
  right?: ReactNode;
}) {
  const theme = useTheme();
  const styles = useStyles();
  return (
    <View style={styles.navHeader}>
      <Pressable onPress={onBack} accessibilityLabel="返回" accessibilityRole="button" hitSlop={4} style={styles.backButton}>
        <Icon name={backIcon} size={theme.pixel ? 24 : 22} color={theme.pixel ? theme.accent : theme.palette.text} />
      </Pressable>
      <Text style={styles.navTitle} numberOfLines={1}>
        {title}
      </Text>
      <View style={{ flex: 1 }} />
      {right}
    </View>
  );
}

/** 横向条形。gradient 为 true 时在像素风格下画成青 → 洋红的渐变。 */
export function HBar({
  fraction,
  color,
  height = 6,
  gradient,
}: {
  fraction: number;
  color: string;
  height?: number;
  gradient?: boolean;
}) {
  const theme = useTheme();
  const id = useId().replace(/:/g, '');
  const f = Math.max(0, Math.min(1, Number.isFinite(fraction) ? fraction : 0));
  const stops = gradient ? theme.gradient : null;
  const glow = theme.pixel
    ? { shadowColor: stops ? stops[1] : color, shadowOpacity: 0.8, shadowRadius: 6, shadowOffset: { width: 0, height: 0 } }
    : null;
  return (
    <View style={{ flex: 1, height, borderRadius: height / 2, backgroundColor: theme.palette.track }}>
      <View style={[{ width: `${f * 100}%`, height, borderRadius: height / 2, overflow: 'hidden', backgroundColor: stops ? undefined : color }, glow]}>
        {stops && f > 0 ? (
          <Svg width="100%" height={height}>
            <Defs>
              <LinearGradient id={`g${id}`} x1="0" y1="0" x2="1" y2="0">
                <Stop offset="0" stopColor={stops[0]} />
                <Stop offset="1" stopColor={stops[1]} />
              </LinearGradient>
            </Defs>
            <Rect x={0} y={0} width="100%" height={height} rx={height / 2} fill={`url(#g${id})`} />
          </Svg>
        ) : null}
      </View>
    </View>
  );
}

export function SectionHeader({ title, right }: { title: string; right?: ReactNode }) {
  const theme = useTheme();
  const styles = useStyles();
  return (
    <View style={styles.sectionHeader}>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
        {theme.pixel ? <Icon name="list" size={24} color={theme.palette.highlight} /> : null}
        <Text style={styles.sectionTitle}>{title}</Text>
      </View>
      {right}
    </View>
  );
}

export function TextLink({ title, onPress }: { title: string; onPress: () => void }) {
  const theme = useTheme();
  const styles = useStyles();
  return (
    <Pressable onPress={onPress} accessibilityRole="button" style={styles.textLink} hitSlop={6}>
      <Text style={[{ color: theme.accent, fontSize: 14, fontWeight: '500' }, theme.glow(theme.accent, 6)]}>{title}</Text>
    </Pressable>
  );
}

/** 「‹ 2026年12月 ›」这种左右切换。 */
export function Stepper({
  label,
  onPrev,
  onNext,
  nextDisabled,
}: {
  label: string;
  onPrev: () => void;
  onNext: () => void;
  nextDisabled?: boolean;
}) {
  const theme = useTheme();
  const styles = useStyles();
  const arrow = theme.pixel ? theme.accent : theme.palette.text;
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 4 }}>
      <Pressable onPress={onPrev} accessibilityLabel="上一个" accessibilityRole="button" style={styles.backButton}>
        <Icon name="chevron-left" size={theme.pixel ? 24 : 20} color={arrow} />
      </Pressable>
      <Text style={styles.stepperLabel}>{label}</Text>
      <Pressable
        onPress={onNext}
        disabled={nextDisabled}
        accessibilityLabel="下一个"
        accessibilityRole="button"
        style={[styles.backButton, { opacity: nextDisabled ? 0.3 : 1 }]}
      >
        <Icon name="chevron-right" size={theme.pixel ? 24 : 20} color={arrow} />
      </Pressable>
    </View>
  );
}

/** 分段选择（统计页的 月度 / 趋势 / 年度）。 */
export function Segmented<T extends string>({
  options,
  value,
  onChange,
}: {
  options: readonly { key: T; label: string }[];
  value: T;
  onChange: (v: T) => void;
}) {
  const theme = useTheme();
  const styles = useStyles();
  return (
    <View style={styles.segmented}>
      {options.map((o) => {
        const active = o.key === value;
        return (
          <Pressable
            key={o.key}
            onPress={() => onChange(o.key)}
            accessibilityRole="tab"
            accessibilityState={{ selected: active }}
            style={[styles.segment, active ? styles.segmentActive : null]}
          >
            <Text
              style={{
                fontSize: 14,
                color: active ? (theme.pixel ? theme.accent : theme.palette.text) : theme.palette.secondary,
                fontWeight: active ? '600' : '400',
              }}
            >
              {o.label}
            </Text>
          </Pressable>
        );
      })}
    </View>
  );
}

/** 变化率小标签：涨了用警告色，降了用主色。 */
export function ChangeText({ rate, size = 12 }: { rate: number | null; size?: number }) {
  const theme = useTheme();
  if (rate === null) return <Text style={{ fontSize: size, color: theme.palette.muted }}>—</Text>;
  const p = Math.round(Math.abs(rate) * 100);
  const color = p === 0 ? theme.palette.secondary : rate > 0 ? theme.palette.warning : theme.accent;
  return (
    <Text style={{ fontFamily: theme.mono.medium, fontSize: Math.round(size * theme.monoScale), color }} numberOfLines={1}>
      {p === 0 ? '持平' : `${rate > 0 ? '↑' : '↓'}${p}%`}
    </Text>
  );
}

export function EmptyText({ children }: { children: ReactNode }) {
  const theme = useTheme();
  return <Text style={{ color: theme.palette.secondary, fontSize: 14, paddingVertical: 8 }}>{children}</Text>;
}

const useStyles = makeStyles(({ palette, radius, accent, pixel }) => ({
  tag: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 4,
    paddingHorizontal: 8,
    paddingVertical: pixel ? 2 : 4,
    borderRadius: radius.tag,
    alignSelf: 'flex-start',
  },
  tagText: { fontSize: 12, fontWeight: '500' },
  button: {
    minHeight: 52,
    borderRadius: radius.button,
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'center',
    gap: 8,
    paddingHorizontal: 16,
  },
  neonButton: { shadowColor: accent, shadowOpacity: 0.6, shadowRadius: 10, shadowOffset: { width: 0, height: 0 } },
  primaryText: { color: palette.onAccent, fontSize: 16, fontWeight: '700' },
  secondary: { backgroundColor: palette.card, borderWidth: 1, borderColor: palette.divider },
  secondaryText: { color: palette.text, fontSize: 16, fontWeight: '500' },
  circle: {
    width: 44,
    height: 44,
    borderRadius: pixel ? 12 : 22,
    backgroundColor: palette.card,
    borderWidth: pixel ? 1.5 : 1,
    borderColor: pixel ? palette.highlight : palette.divider,
    alignItems: 'center',
    justifyContent: 'center',
    ...(pixel ? { shadowColor: palette.highlight, shadowOpacity: 0.6, shadowRadius: 8, shadowOffset: { width: 0, height: 0 } } : null),
  },
  navHeader: {
    flexDirection: 'row',
    alignItems: 'center',
    paddingHorizontal: 8,
    paddingRight: 16,
    minHeight: 52,
  },
  backButton: { width: 44, height: 44, alignItems: 'center', justifyContent: 'center' },
  navTitle: { fontSize: 18, fontWeight: '700', color: palette.text, marginLeft: 4 },
  sectionHeader: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    minHeight: 44,
  },
  sectionTitle: pixel
    ? { fontSize: 15, fontWeight: '600', color: palette.highlight, textShadowColor: palette.highlight, textShadowRadius: 6 }
    : { fontSize: 16, fontWeight: '700', color: palette.text },
  textLink: { minWidth: 44, minHeight: 44, alignItems: 'flex-end', justifyContent: 'center' },
  stepperLabel: { fontSize: 16, fontWeight: '700', color: palette.text, minWidth: 110, textAlign: 'center' },
  segmented: {
    flexDirection: 'row',
    backgroundColor: palette.track,
    borderRadius: 12,
    padding: 3,
    ...(pixel ? { borderWidth: 1, borderColor: palette.divider } : null),
  },
  segment: { flex: 1, minHeight: 36, alignItems: 'center', justifyContent: 'center', borderRadius: 10 },
  segmentActive: pixel
    ? { backgroundColor: palette.card, borderWidth: 1, borderColor: accent }
    : { backgroundColor: palette.card, shadowColor: '#000', shadowOpacity: 0.03, shadowRadius: 6, shadowOffset: { width: 0, height: 2 } },
}));
