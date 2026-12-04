import { Pressable, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import Svg, { Circle, Defs, LinearGradient, Stop } from 'react-native-svg';
import { makeStyles, useTheme } from '@/lib/useTheme';
import { Icon, type IconName } from './ui';

export type TabKey = 'home' | 'prices' | 'details';

/** 底部导航栏：首页、价格、拍小票（中间大圆按钮）、AI助手、明细。 */
export function BottomBar({
  tab,
  onTab,
  onScan,
  onAssistant,
}: {
  tab: TabKey;
  onTab: (t: TabKey) => void;
  onScan: () => void;
  onAssistant: () => void;
}) {
  const theme = useTheme();
  const styles = useStyles();
  const insets = useSafeAreaInsets();
  const { palette, accent, pixel, gradient } = theme;

  const item = (title: string, icon: IconName, selected: boolean, onPress: () => void) => {
    const color = selected ? (pixel ? accent : palette.text) : palette.secondary;
    return (
      <Pressable
        key={title}
        onPress={onPress}
        accessibilityRole="tab"
        accessibilityState={{ selected }}
        accessibilityLabel={title}
        style={styles.item}
      >
        <View style={selected && pixel ? theme.glowBox : null}>
          <Icon name={icon} size={pixel ? 24 : 20} color={color} />
        </View>
        <Text style={[styles.label, { color, fontWeight: selected ? '600' : '400' }, selected ? theme.glow(color, 6) : null]}>
          {title}
        </Text>
      </Pressable>
    );
  };

  return (
    <View style={[styles.bar, { paddingBottom: Math.max(insets.bottom, 8) }]}>
      {item('首页', 'home', tab === 'home', () => onTab('home'))}
      {item('价格', 'trending-up', tab === 'prices', () => onTab('prices'))}
      <View style={styles.item}>
        <Pressable
          onPress={onScan}
          accessibilityLabel="拍小票"
          accessibilityRole="button"
          style={({ pressed }) => [
            styles.scan,
            { backgroundColor: gradient ? palette.card : accent, shadowColor: gradient ? gradient[1] : accent, opacity: pressed ? 0.9 : 1 },
          ]}
        >
          {gradient ? (
            <Svg width={64} height={64} style={{ position: 'absolute' }}>
              <Defs>
                <LinearGradient id="scanGradient" x1="0" y1="0" x2="1" y2="1">
                  <Stop offset="0" stopColor={gradient[1]} />
                  <Stop offset="1" stopColor={gradient[0]} />
                </LinearGradient>
              </Defs>
              <Circle cx={32} cy={32} r={30} fill="url(#scanGradient)" stroke={palette.background} strokeWidth={3} />
            </Svg>
          ) : null}
          {/* 图标放在渐变圆的上面（网页里绝对定位的元素会盖住后面的普通元素） */}
          <View style={{ zIndex: 1 }}>
            <Icon name="camera" size={24} color={pixel ? '#ffffff' : palette.onAccent} />
          </View>
        </Pressable>
      </View>
      {item('AI助手', 'message-square', false, onAssistant)}
      {item('明细', 'list', tab === 'details', () => onTab('details'))}
    </View>
  );
}

const useStyles = makeStyles(({ palette, pixel }) => ({
  bar: {
    flexDirection: 'row',
    backgroundColor: palette.card,
    borderTopWidth: pixel ? 1 : 0.5,
    borderTopColor: palette.divider,
    paddingTop: 8,
  },
  item: { flex: 1, alignItems: 'center', justifyContent: 'flex-start', minHeight: 48, gap: 4 },
  label: { fontSize: 11 },
  scan: {
    width: pixel ? 64 : 60,
    height: pixel ? 64 : 60,
    borderRadius: 32,
    alignItems: 'center',
    justifyContent: 'center',
    marginTop: -34,
    shadowOpacity: pixel ? 0.7 : 0.35,
    shadowRadius: pixel ? 16 : 10,
    shadowOffset: { width: 0, height: pixel ? 0 : 4 },
    elevation: 6,
  },
}));
