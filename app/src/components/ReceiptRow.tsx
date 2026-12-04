import { Pressable, Text, View } from 'react-native';
import { fmt, yen } from '@/lib/format';
import { receiptTotal } from '@/lib/stats';
import { isUncertain, itemsCount, type Receipt } from '@/lib/types';
import { makeStyles, useTheme } from '@/lib/useTheme';
import { Card, Mono, Tag } from './ui';

/** 一行小票：左边日期块，中间店名和件数，右边金额（同设计稿的「最近小票」）。 */
export function ReceiptRow({ receipt, onPress }: { receipt: Receipt; onPress: () => void }) {
  const theme = useTheme();
  const styles = useStyles();
  const needsReview = !receipt.isConfirmed || receipt.items.some(isUncertain);
  const first = receipt.items[0];
  return (
    <Pressable onPress={onPress} accessibilityRole="button" style={({ pressed }) => ({ opacity: pressed ? 0.8 : 1 })}>
      <Card style={styles.row}>
        <View style={styles.date}>
          <Text style={styles.dateText}>{fmt.monthDay(new Date(receipt.date))}</Text>
        </View>
        <View style={{ flex: 1, gap: 3 }}>
          <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
            <Text style={styles.store} numberOfLines={1}>
              {receipt.store}
            </Text>
            {needsReview ? <Tag text="待确认" /> : null}
          </View>
          <Text style={styles.meta} numberOfLines={1}>
            {first ? `${first.translatedName} 等 ` : ''}
            {itemsCount(receipt.items)} 件
          </Text>
        </View>
        <Mono size={15} weight="bold" color={theme.palette.amount}>
          {yen(receiptTotal(receipt))}
        </Mono>
      </Card>
    </Pressable>
  );
}

const useStyles = makeStyles(({ palette, accent }) => ({
  row: { flexDirection: 'row', alignItems: 'center', gap: 12, paddingVertical: 12, paddingHorizontal: 14, borderRadius: 18 },
  date: { width: 44, height: 44, borderRadius: 12, alignItems: 'center', justifyContent: 'center', backgroundColor: palette.chip },
  dateText: { fontSize: 12, fontWeight: '700', color: accent },
  store: { fontSize: 14, fontWeight: '700', color: palette.text, flexShrink: 1 },
  meta: { fontSize: 12, color: palette.secondary },
}));
