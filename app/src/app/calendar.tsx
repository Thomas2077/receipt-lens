import { router, useLocalSearchParams } from 'expo-router';
import { useMemo, useState } from 'react';
import { PanResponder, Pressable, ScrollView, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { IncomeEditor, Sheet } from '@/components/Editors';
import { Card, Icon, Mono, NavHeader, SecondaryButton, Stepper } from '@/components/ui';
import { addMonths, compact, fmt, parseMonthParam, sameDay, yen } from '@/lib/format';
import { goBack } from '@/lib/nav';
import { dailyTotals, incomeTotalIn, receiptTotal, totalIn, type DayTotal } from '@/lib/stats';
import { useStore } from '@/lib/store';
import { makeStyles, useTheme } from '@/lib/useTheme';
import { groupOf, type Income } from '@/lib/types';

const WEEK = ['日', '一', '二', '三', '四', '五', '六'];

/** 透明度 0..1 → 两位十六进制。 */
const alpha = (f: number) =>
  Math.round(Math.max(0, Math.min(1, f)) * 255)
    .toString(16)
    .padStart(2, '0');

/** 日历：每天花了多少（越多颜色越深），点某一天看明细。 */
export default function CalendarScreen() {
  const params = useLocalSearchParams<{ m?: string }>();
  const { receipts, incomes, accent, saveIncome, deleteIncome } = useStore();
  const [month, setMonth] = useState(() => parseMonthParam(params.m));
  const [day, setDay] = useState<number | null>(null);
  const [editing, setEditing] = useState<Income | 'new' | null>(null);
  const theme = useTheme();
  const { palette } = theme;
  const styles = useStyles();
  const income = theme.income;
  // 颜色很深的格子上，文字用主色按钮上的文字颜色。
  const onDark = palette.onAccent;

  const days = useMemo(() => dailyTotals(receipts, incomes, month), [receipts, incomes, month]);
  const expense = useMemo(() => totalIn(receipts, month), [receipts, month]);
  const earned = useMemo(() => incomeTotalIn(incomes, month), [incomes, month]);
  const maxDay = Math.max(1, ...[...days.values()].map((d) => d.expense));

  const first = month.getDay();
  const count = new Date(month.getFullYear(), month.getMonth() + 1, 0).getDate();
  const cells: (number | null)[] = [
    ...Array<null>(first).fill(null),
    ...Array.from({ length: count }, (_, i) => i + 1),
  ];
  while (cells.length % 7) cells.push(null);
  const today = new Date();

  // 左右滑动切换月份。
  const pan = useMemo(() => {
    const shift = (n: number) => {
      setMonth((m) => addMonths(m, n));
      setDay(null);
    };
    return PanResponder.create({
      onMoveShouldSetPanResponder: (_, g) => Math.abs(g.dx) > 20 && Math.abs(g.dx) > Math.abs(g.dy) * 1.5,
      onPanResponderRelease: (_, g) => {
        if (g.dx < -50) shift(1);
        else if (g.dx > 50) shift(-1);
      },
    });
  }, []);
  const shiftMonth = (n: number) => {
    setMonth((m) => addMonths(m, n));
    setDay(null);
  };

  const selected: DayTotal | undefined = day ? days.get(day) : undefined;
  const selectedDate = day ? new Date(month.getFullYear(), month.getMonth(), day, 12) : null;

  return (
    <SafeAreaView style={styles.container} edges={['top', 'bottom']}>
      <NavHeader title="日历" onBack={goBack} />
      <ScrollView contentContainerStyle={{ paddingHorizontal: 16, paddingBottom: 24, gap: 14 }}>
        <Stepper label={fmt.yearMonth(month)} onPrev={() => shiftMonth(-1)} onNext={() => shiftMonth(1)} />

        <Card style={styles.summary}>
          <SummaryItem label="支出" value={yen(expense)} />
          <SummaryItem label="收入" value={yen(earned)} color={income} />
          <SummaryItem label="结余" value={yen(earned - expense)} color={earned - expense < 0 ? palette.warning : palette.text} />
        </Card>

        <View {...pan.panHandlers}>
          <View style={styles.weekRow}>
            {WEEK.map((w, i) => (
              <Text key={w} style={[styles.week, i === 0 || i === 6 ? { color: palette.muted } : null]}>
                {w}
              </Text>
            ))}
          </View>
          <View style={styles.grid}>
            {cells.map((d, i) => {
              if (d === null) return <View key={`e${i}`} style={styles.cell} />;
              const v = days.get(d);
              const level = v && v.expense > 0 ? 0.12 + 0.78 * Math.sqrt(v.expense / maxDay) : 0;
              const dark = level > 0.55;
              const isToday = sameDay(new Date(month.getFullYear(), month.getMonth(), d), today);
              return (
                <View key={d} style={styles.cell}>
                  <Pressable
                    onPress={() => setDay(d)}
                    accessibilityRole="button"
                    accessibilityLabel={`${d}日${v?.expense ? `，支出${yen(v.expense)}` : ''}${v?.income ? `，收入${yen(v.income)}` : ''}`}
                    style={({ pressed }) => [
                      styles.cellInner,
                      { backgroundColor: level > 0 ? `${accent}${alpha(level)}` : palette.card, opacity: pressed ? 0.7 : 1 },
                      isToday ? { borderColor: palette.text, borderWidth: 1.5 } : null,
                    ]}
                  >
                    <Text style={[styles.dayNum, dark ? { color: onDark } : null]}>{d}</Text>
                    <View style={{ gap: 1 }}>
                      {v?.income ? (
                        <Text style={[styles.amount, { color: dark ? onDark : income }]} numberOfLines={1}>
                          +{compact(v.income)}
                        </Text>
                      ) : null}
                      {v?.expense ? (
                        <Text style={[styles.amount, { color: dark ? onDark : palette.text }]} numberOfLines={1}>
                          {compact(v.expense)}
                        </Text>
                      ) : null}
                    </View>
                  </Pressable>
                </View>
              );
            })}
          </View>
        </View>

        <View style={styles.legend}>
          <Text style={styles.legendText}>少</Text>
          {[0.15, 0.35, 0.55, 0.75, 0.9].map((f) => (
            <View key={f} style={[styles.legendBox, { backgroundColor: `${accent}${alpha(f)}` }]} />
          ))}
          <Text style={styles.legendText}>多</Text>
          <View style={{ flex: 1 }} />
          <Text style={[styles.legendText, { color: income }]}>+ 收入</Text>
        </View>
        <Text style={styles.hint}>左右滑动切换月份，点某一天查看明细</Text>
      </ScrollView>

      {selectedDate ? (
        <Sheet visible={!editing} title={fmt.dayHeader(selectedDate)} onClose={() => setDay(null)}>
          <View style={{ flexDirection: 'row', gap: 16 }}>
            <SummaryItem label="支出" value={yen(selected?.expense ?? 0)} />
            <SummaryItem label="收入" value={yen(selected?.income ?? 0)} color={income} />
          </View>
          {!selected || (selected.receipts.length === 0 && selected.incomes.length === 0) ? (
            <Text style={styles.hint}>这一天没有记录</Text>
          ) : null}
          {selected?.receipts.map((r) => {
            const groups = [...new Set(r.items.map((i) => groupOf(i.category)))].join(' · ');
            return (
              <Pressable
                key={r.id}
                onPress={() => {
                  setDay(null);
                  router.push(`/receipt/${r.id}`);
                }}
                style={styles.row}
                accessibilityRole="button"
              >
                <Icon name="file-text" size={17} color={accent} />
                <View style={{ flex: 1, gap: 3 }}>
                  <Text style={styles.rowTitle} numberOfLines={1}>
                    {r.store}
                  </Text>
                  <Text style={styles.rowSub} numberOfLines={1}>
                    {fmt.full(new Date(r.date)).slice(11)} · {groups || '没有商品'}
                  </Text>
                </View>
                <Mono size={15} weight="bold">
                  {yen(receiptTotal(r))}
                </Mono>
              </Pressable>
            );
          })}
          {selected?.incomes.map((i) => (
            <Pressable key={i.id} onPress={() => setEditing(i)} style={styles.row} accessibilityRole="button">
              <Icon name="arrow-down-left" size={17} color={income} />
              <View style={{ flex: 1, gap: 3 }}>
                <Text style={styles.rowTitle}>{i.category}</Text>
                {i.note ? (
                  <Text style={styles.rowSub} numberOfLines={1}>
                    {i.note}
                  </Text>
                ) : null}
              </View>
              <Mono size={15} weight="bold" color={income}>
                +{yen(i.amount)}
              </Mono>
            </Pressable>
          ))}
          <SecondaryButton title="这一天记一笔收入" icon="plus" onPress={() => setEditing('new')} />
        </Sheet>
      ) : null}

      <IncomeEditor
        key={`income-${editing === null ? 'closed' : editing === 'new' ? `new-${day}` : editing.id}`}
        income={editing}
        defaultDate={selectedDate ?? undefined}
        onSave={(i) => {
          saveIncome(i);
          setEditing(null);
        }}
        onDelete={(id) => {
          deleteIncome(id);
          setEditing(null);
        }}
        onClose={() => setEditing(null)}
      />
    </SafeAreaView>
  );
}

function SummaryItem({ label, value, color }: { label: string; value: string; color?: string }) {
  const { palette, mono, monoScale, glow } = useTheme();
  const c = color ?? palette.text;
  return (
    <View style={{ flex: 1, gap: 4 }}>
      <Text style={{ fontSize: 12, color: palette.secondary }}>{label}</Text>
      <Text
        style={[{ fontFamily: mono.bold, fontSize: Math.round(16 * monoScale), color: c }, glow(c, 6)]}
        numberOfLines={1}
        adjustsFontSizeToFit
      >
        {value}
      </Text>
    </View>
  );
}

const useStyles = makeStyles(({ palette, mono, monoScale }) => ({
  container: { flex: 1, backgroundColor: palette.background },
  summary: { flexDirection: 'row', gap: 12 },
  weekRow: { flexDirection: 'row', marginBottom: 6 },
  week: { width: `${100 / 7}%`, textAlign: 'center', fontSize: 12, color: palette.secondary },
  grid: { flexDirection: 'row', flexWrap: 'wrap' },
  cell: { width: `${100 / 7}%`, aspectRatio: 0.78, padding: 2 },
  cellInner: { flex: 1, borderRadius: 10, padding: 4, justifyContent: 'space-between', borderWidth: 1, borderColor: 'transparent' },
  dayNum: { fontSize: 13, fontWeight: '600', color: palette.text },
  amount: { fontFamily: mono.medium, fontSize: Math.round(9.5 * monoScale * 2) / 2, textAlign: 'right' },
  legend: { flexDirection: 'row', alignItems: 'center', gap: 4 },
  legendBox: { width: 14, height: 14, borderRadius: 4 },
  legendText: { fontSize: 12, color: palette.secondary },
  hint: { fontSize: 12, color: palette.secondary, textAlign: 'center' },
  row: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 12,
    minHeight: 56,
    paddingHorizontal: 14,
    borderRadius: 14,
    backgroundColor: palette.card,
  },
  rowTitle: { fontSize: 15, fontWeight: '600', color: palette.text },
  rowSub: { fontSize: 12, color: palette.secondary },
}));
