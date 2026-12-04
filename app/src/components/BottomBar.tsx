import { Pressable, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { makeStyles, useTheme } from '@/lib/useTheme';
import { Paw, PeekCat } from './Cat';
import { Icon, type IconName } from './ui';

export type TabKey = 'home' | 'prices' | 'details';

/**
 * 底部导航栏：首页、价格、扫小票（中间的猫爪大圆按钮）、AI助手、明细。
 * 左边有一只狸花猫从导航栏上沿探出头来（同设计稿）。
 */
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
  const { palette, accent, cat } = theme;

  const item = (title: string, icon: IconName, selected: boolean, onPress: () => void) => {
    const color = selected ? accent : palette.secondary;
    return (
      <Pressable
        key={title}
        onPress={onPress}
        accessibilityRole="tab"
        accessibilityState={{ selected }}
        accessibilityLabel={title}
        style={styles.item}
      >
        {selected && title === '首页' ? <Paw size={22} color={color} /> : <Icon name={icon} size={21} color={color} />}
        <Text style={[styles.label, { color, fontWeight: selected ? '700' : '400' }, selected ? theme.glow(color, 6) : null]}>
          {title}
        </Text>
      </Pressable>
    );
  };

  return (
    <View>
      <PeekCat style={styles.peek} />
      <View style={[styles.bar, { paddingBottom: Math.max(insets.bottom, 8) }]}>
        {item('首页', 'home', tab === 'home', () => onTab('home'))}
        {item('价格', 'trending-up', tab === 'prices', () => onTab('prices'))}
        <View style={styles.item}>
          <Pressable
            onPress={onScan}
            accessibilityLabel="扫小票"
            accessibilityRole="button"
            style={({ pressed }) => [styles.scan, { opacity: pressed ? 0.9 : 1 }]}
          >
            <Paw size={26} color={cat.fabFg} />
            <Text style={[styles.scanLabel, { color: cat.fabFg }]}>扫小票</Text>
          </Pressable>
        </View>
        {item('AI助手', 'message-square', false, onAssistant)}
        {item('明细', 'list', tab === 'details', () => onTab('details'))}
      </View>
    </View>
  );
}

const useStyles = makeStyles(({ palette, cat, neon }) => ({
  bar: {
    flexDirection: 'row',
    backgroundColor: neon ? 'rgba(10,10,22,0.96)' : palette.card,
    borderTopWidth: 1,
    borderTopColor: palette.divider,
    paddingTop: 8,
  },
  peek: { position: 'absolute', left: 18, top: -33 },
  item: { flex: 1, alignItems: 'center', justifyContent: 'flex-start', minHeight: 48, gap: 3 },
  label: { fontSize: 11 },
  scan: {
    width: 64,
    height: 64,
    borderRadius: 32,
    alignItems: 'center',
    justifyContent: 'center',
    gap: 1,
    marginTop: -34,
    backgroundColor: cat.fabBg,
    borderWidth: neon ? 2 : 0,
    borderColor: cat.fabBorder,
    shadowColor: cat.fabBg,
    shadowOpacity: neon ? 0.8 : 0.35,
    shadowRadius: neon ? 16 : 10,
    shadowOffset: { width: 0, height: neon ? 0 : 6 },
    elevation: 6,
  },
  scanLabel: { fontSize: 10, fontWeight: '700' },
}));
