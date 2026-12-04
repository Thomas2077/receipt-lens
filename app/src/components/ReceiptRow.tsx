import { Pressable, Text, View } from 'react-native';
import { fmt, yen } from '@/lib/format';
import { receiptTotal } from '@/lib/stats';
import { isUncertain, itemsCount, type Receipt } from '@/lib/types';
import { makeStyles, useTheme } from '@/lib/useTheme';
import { Card, Icon, Mono, Tag } from './ui';

export function ReceiptRow({ receipt, onPress }: { receipt: Receipt; onPress: () => void }) {
  const theme = useTheme();
  const styles = useStyles();
  const needsReview = !receipt.isConfirmed || receipt.items.some(isUncertain);
  return (
    <Pressable onPress={onPress} accessibilityRole="button" style={({ pressed }) => ({ opacity: pressed ? 0.8 : 1 })}>
      <Card style={styles.row}>
        <View style={styles.icon}>
          <Icon name="file-text" size={theme.pixel ? 24 : 17} color={theme.accent} />
        </View>
        <View style={{ flex: 1, gap: 4 }}>
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
            <Text style={styles.store} numberOfLines={1}>
              {receipt.store}
            </Text>
            {needsReview ? <Tag text="待确认" /> : null}
          </View>
          <Text style={styles.meta}>
            {fmt.monthDay(new Date(receipt.date))} · {itemsCount(receipt.items)} 件商品
          </Text>
        </View>
        <Mono size={16} weight="bold" color={theme.palette.amount} style={theme.glow(theme.palette.amount, 6)}>
          {yen(receiptTotal(receipt))}
        </Mono>
      </Card>
    </Pressable>
  );
}

const useStyles = makeStyles(({ palette, accent, pixel }) => ({
  row: { flexDirection: 'row', alignItems: 'center', gap: 14, padding: 14, borderRadius: 14 },
  icon: {
    width: pixel ? 44 : 36,
    height: pixel ? 44 : 36,
    borderRadius: 10,
    alignItems: 'center',
    justifyContent: 'center',
    backgroundColor: `${accent}1A`,
    ...(pixel ? { borderWidth: 1.5, borderColor: accent } : null),
  },
  store: { fontSize: 15, fontWeight: '600', color: palette.text, flexShrink: 1 },
  meta: { fontSize: 12, color: palette.secondary },
}));
