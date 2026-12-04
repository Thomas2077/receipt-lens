import Feather from '@expo/vector-icons/Feather';
import { useId, type ComponentProps, type ReactNode } from 'react';
import { Pressable, Text, View, type StyleProp, type TextStyle, type ViewStyle } from 'react-native';
import Svg, { Defs, LinearGradient, Rect, Stop } from 'react-native-svg';
import { useTween } from '@/lib/anim';
import { makeStyles, useTheme } from '@/lib/useTheme';
import { Paw } from './Cat';

export type IconName = ComponentProps<typeof Feather>['name'];

export function Icon({ name, size = 20, color }: { name: IconName; size?: number; color?: string }) {
  const theme = useTheme();
  return <Feather name={name} size={size} color={color ?? theme.palette.text} />;
}

/** 金额、数字：普通风格是 Nunito，赛博风格是 Orbitron；赛博风格下大数字会发品红光。 */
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
        size >= 24 ? theme.glow(theme.accent2, 12) : null,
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
  const fg = kind === 'warning' ? palette.warning : kind === 'success' ? palette.good : palette.onAccent;
  const bg = kind === 'warning' ? palette.warningBg : kind === 'success' ? palette.chip : accent;
  return (
    <View style={[styles.tag, { backgroundColor: bg }]}>
      {icon ? <Icon name={icon} size={12} color={fg} /> : null}
      <Text style={[styles.tagText, { color: fg }]}>{text}</Text>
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
        theme.neon ? styles.neonButton : null,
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

/** 44×44 圆形图标按钮。 */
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
  const iconColor = filled ? theme.palette.onAccent : theme.neon ? theme.accent : theme.palette.text;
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
      <Icon name={icon} size={19} color={iconColor} />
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
        <Icon name={backIcon} size={22} color={theme.neon ? theme.accent : theme.palette.text} />
      </Pressable>
      <Text style={styles.navTitle} numberOfLines={1}>
        {title}
      </Text>
      <View style={{ flex: 1 }} />
      {right}
    </View>
  );
}

/**
 * 横向条形：第一次出现时从 0 长出来，数值变化时平滑过渡。
 * gradient：赛博风格下画成青 → 品红渐变；paw：在进度末端放一个猫爪（预算条）。
 */
export function HBar({
  fraction,
  color,
  height = 6,
  gradient,
  paw,
}: {
  fraction: number;
  color: string;
  height?: number;
  gradient?: boolean;
  paw?: boolean;
}) {
  const theme = useTheme();
  const id = useId().replace(/:/g, '');
  const target = Math.max(0, Math.min(1, Number.isFinite(fraction) ? fraction : 0));
  const f = useTween(target, 800);
  const stops = gradient ? theme.gradient : null;
  const glow = theme.neon
    ? { shadowColor: stops ? stops[1] : color, shadowOpacity: 0.7, shadowRadius: 6, shadowOffset: { width: 0, height: 0 } }
    : null;
  return (
    <View style={{ flex: 1, height, borderRadius: height / 2, backgroundColor: theme.palette.track }}>
      <View
        style={[
          { width: `${f * 100}%`, height, borderRadius: height / 2, overflow: 'hidden', backgroundColor: stops ? undefined : color },
          glow,
        ]}
      >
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
      {paw ? (
        <View pointerEvents="none" style={{ position: 'absolute', left: `${f * 100}%`, top: height / 2 - 12, marginLeft: -12 }}>
          <Paw size={24} color={theme.accent} />
        </View>
      ) : null}
    </View>
  );
}

/** 小节标题：前面有个猫爪。 */
export function SectionHeader({ title, right }: { title: string; right?: ReactNode }) {
  const styles = useStyles();
  return (
    <View style={styles.sectionHeader}>
      <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
        <Paw size={18} />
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
      <Text style={[{ color: theme.accent, fontSize: 14, fontWeight: '600' }, theme.glow(theme.accent, 6)]}>{title}</Text>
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
  const arrow = theme.neon ? theme.accent : theme.palette.text;
  return (
    <View style={{ flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 4 }}>
      <Pressable onPress={onPrev} accessibilityLabel="上一个" accessibilityRole="button" style={styles.backButton}>
        <Icon name="chevron-left" size={20} color={arrow} />
      </Pressable>
      <Text style={styles.stepperLabel}>{label}</Text>
      <Pressable
        onPress={onNext}
        disabled={nextDisabled}
        accessibilityLabel="下一个"
        accessibilityRole="button"
        style={[styles.backButton, { opacity: nextDisabled ? 0.3 : 1 }]}
      >
        <Icon name="chevron-right" size={20} color={arrow} />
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
            <Text style={{ fontSize: 14, color: active ? theme.palette.onAccent : theme.palette.secondary, fontWeight: active ? '700' : '500' }}>
              {o.label}
            </Text>
          </Pressable>
        );
      })}
    </View>
  );
}

/** 变化率小标签：涨了用警告色，降了用「好消息」色。 */
export function ChangeText({ rate, size = 12 }: { rate: number | null; size?: number }) {
  const theme = useTheme();
  if (rate === null) return <Text style={{ fontSize: size, color: theme.palette.muted }}>—</Text>;
  const p = Math.round(Math.abs(rate) * 100);
  const color = p === 0 ? theme.palette.secondary : rate > 0 ? theme.palette.warning : theme.palette.good;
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

const useStyles = makeStyles(({ palette, radius, accent, neon }) => ({
  tag: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 4,
    paddingHorizontal: 10,
    paddingVertical: 4,
    borderRadius: radius.tag,
    alignSelf: 'flex-start',
  },
  tagText: { fontSize: 12, fontWeight: '700' },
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
  secondaryText: { color: palette.text, fontSize: 16, fontWeight: '600' },
  circle: {
    width: 44,
    height: 44,
    borderRadius: 22,
    backgroundColor: palette.card,
    borderWidth: 1,
    borderColor: neon ? 'rgba(34,230,242,0.45)' : palette.divider,
    alignItems: 'center',
    justifyContent: 'center',
  },
  navHeader: {
    flexDirection: 'row',
    alignItems: 'center',
    paddingHorizontal: 8,
    paddingRight: 16,
    minHeight: 52,
  },
  backButton: { width: 44, height: 44, alignItems: 'center', justifyContent: 'center' },
  navTitle: { fontSize: 18, fontWeight: '800', color: palette.text, marginLeft: 4 },
  sectionHeader: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
    minHeight: 44,
  },
  sectionTitle: { fontSize: 16, fontWeight: '700', color: palette.text },
  textLink: { minWidth: 44, minHeight: 44, alignItems: 'flex-end', justifyContent: 'center' },
  stepperLabel: { fontSize: 16, fontWeight: '800', color: palette.text, minWidth: 110, textAlign: 'center' },
  segmented: {
    flexDirection: 'row',
    backgroundColor: neon ? palette.card : palette.chip,
    borderRadius: 999,
    padding: 3,
    borderWidth: 1,
    borderColor: palette.divider,
  },
  segment: { flex: 1, minHeight: 36, alignItems: 'center', justifyContent: 'center', borderRadius: 999 },
  segmentActive: { backgroundColor: accent },
}));
