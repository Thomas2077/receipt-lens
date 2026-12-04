import { router } from 'expo-router';
import { useMemo, useState } from 'react';
import { Modal, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { IncomeEditor } from '@/components/Editors';
import { ReceiptRow } from '@/components/ReceiptRow';
import { Card, CircleButton, EmptyText, HBar, Icon, Mono, SectionHeader, Tag, TextLink } from '@/components/ui';
import { addMonths, fmt, percent, sameMonth, startOfMonth, yen } from '@/lib/format';
import { changeRate, groupTotals, incomesIn, receiptsIn, totalIn } from '@/lib/stats';
import { GroupPixelIcon } from '@/components/PixelIcon';
import { useStore } from '@/lib/store';
import type { Income } from '@/lib/types';
import { makeStyles, useTheme } from '@/lib/useTheme';

/** 页面一：首页 · 本月收支。 */
export function HomeScreen({ onShowAll }: { onShowAll: () => void }) {
  const { receipts, incomes, settings, accent, saveIncome, deleteIncome } = useStore();
  const insets = useSafeAreaInsets();
  const [month, setMonth] = useState(() => startOfMonth(new Date()));
  const [picking, setPicking] = useState(false);
  const [editing, setEditing] = useState<Income | 'new' | null>(null);
  const theme = useTheme();
  const { palette, pixel } = theme;
  const styles = useStyles();
  const income = theme.income;

  const total = useMemo(() => totalIn(receipts, month), [receipts, month]);
  const monthIncomes = useMemo(() => incomesIn(incomes, month), [incomes, month]);
  const earned = monthIncomes.reduce((s, i) => s + i.amount, 0);
  const rate = useMemo(() => changeRate(receipts, month), [receipts, month]);
  const groups = useMemo(() => groupTotals(receipts, month), [receipts, month]);
  const recent = useMemo(() => receiptsIn(receipts, month).slice(0, 5), [receipts, month]);
  const budget = settings.monthlyBudget;
  const remaining = budget - total;
  const maxGroup = Math.max(1, ...groups.map(([, v]) => v));
  const barColors = [accent, `${accent}B3`, palette.orange, palette.muted, `${palette.muted}B3`];
  // 像素风格下每个大类用自己的霓虹色。
  const barColor = (group: string, index: number) =>
    pixel ? (theme.groupColors[group] ?? accent) : barColors[Math.min(index, barColors.length - 1)];
  // 可选的月份：最近 12 个月，加上所有有小票的月份（比如一年多以前的小票）。
  const months = useMemo(() => {
    const keys = new Map<string, Date>();
    const add = (d: Date) => {
      const m = startOfMonth(d);
      keys.set(`${m.getFullYear()}-${m.getMonth()}`, m);
    };
    for (let i = 0; i < 12; i++) add(addMonths(new Date(), -i));
    for (const r of receipts) add(new Date(r.date));
    for (const i of incomes) add(new Date(i.date));
    return [...keys.values()].sort((a, b) => b.getTime() - a.getTime());
  }, [receipts, incomes]);
  const isCurrentMonth = sameMonth(month, new Date());
  // 当前月份没有小票、但别的月份有时，提示跳到最近一张小票所在的月份。
  const latestMonth = useMemo(() => {
    if (recent.length > 0 || receipts.length === 0) return null;
    const latest = receipts.reduce((a, b) => (a.date > b.date ? a : b));
    return startOfMonth(new Date(latest.date));
  }, [recent.length, receipts]);

  return (
    <ScrollView
      style={{ flex: 1 }}
      contentContainerStyle={{ paddingTop: insets.top + 8, paddingHorizontal: 20, paddingBottom: 32, gap: 24 }}
    >
      <View style={styles.topBar}>
        <View style={{ gap: 6 }}>
          {pixel ? <Text style={styles.appTitle}>MY LEDGER</Text> : null}
          <Pressable onPress={() => setPicking(true)} style={styles.monthButton} accessibilityRole="button" accessibilityLabel="切换月份">
            <Text style={styles.month}>{pixel ? fmt.monthParam(month).replace('-', '.') : fmt.yearMonth(month)}</Text>
            <Icon name="chevron-down" size={pixel ? 12 : 16} color={pixel ? accent : undefined} />
          </Pressable>
        </View>
        <View style={{ flexDirection: 'row', gap: 8 }}>
          <CircleButton icon="calendar" label="日历" onPress={() => router.push(`/calendar?m=${fmt.monthParam(month)}`)} />
          <CircleButton icon="pie-chart" label="统计" onPress={() => router.push(`/stats?m=${fmt.monthParam(month)}`)} />
          <CircleButton icon="settings" label="设置" onPress={() => router.push('/settings')} />
        </View>
      </View>

      <Card large style={{ gap: 14 }}>
        <Text style={styles.caption}>{isCurrentMonth ? '本月收支' : `${fmt.yearMonth(month)}收支`} · 支出</Text>
        <View style={styles.totalRow}>
          <Mono size={40} weight="bold" style={{ flexShrink: 1 }}>
            {yen(total)}
          </Mono>
          {rate !== null ? <Tag text={`比上月 ${percent(rate)}`} kind={rate > 0 ? 'warning' : 'success'} /> : null}
        </View>
        <View style={styles.flowRow}>
          <View style={{ flex: 1, gap: 2 }}>
            <Text style={styles.caption}>收入</Text>
            <Mono size={17} weight="bold" color={income}>
              {yen(earned)}
            </Mono>
          </View>
          <View style={{ flex: 1, gap: 2 }}>
            <Text style={styles.caption}>结余（收入 − 支出）</Text>
            <Mono size={17} weight="bold" color={earned - total < 0 ? palette.warning : palette.text}>
              {yen(earned - total)}
            </Mono>
          </View>
        </View>
        <HBar
          fraction={budget > 0 ? total / budget : 0}
          color={remaining < 0 ? palette.warning : accent}
          height={8}
          gradient={remaining >= 0}
        />
        <View style={styles.budgetRow}>
          <Mono size={12} color={palette.secondary}>
            预算 {yen(budget)}
          </Mono>
          <View style={{ flexDirection: 'row', alignItems: 'baseline' }}>
            <Text style={{ fontSize: 12, color: palette.secondary }}>{remaining >= 0 ? '还剩 ' : '超支 '}</Text>
            <Mono size={12} weight="bold" color={remaining >= 0 ? palette.amount : palette.warning}>
              {yen(Math.abs(remaining))}
            </Mono>
          </View>
        </View>
      </Card>

      <View style={{ gap: 10 }}>
        <SectionHeader title="收入" right={<TextLink title="+ 记一笔" onPress={() => setEditing('new')} />} />
        {monthIncomes.length === 0 ? <EmptyText>这个月还没有记收入</EmptyText> : null}
        {monthIncomes.map((i) => (
          <Pressable key={i.id} onPress={() => setEditing(i)} accessibilityRole="button" style={({ pressed }) => ({ opacity: pressed ? 0.8 : 1 })}>
            <Card style={styles.incomeRow}>
              <View style={[styles.incomeIcon, { backgroundColor: `${income}1A` }]}>
                <Icon name="arrow-down-left" size={17} color={income} />
              </View>
              <View style={{ flex: 1, gap: 3 }}>
                <Text style={styles.incomeTitle}>{i.category}</Text>
                <Text style={{ fontSize: 12, color: palette.secondary }} numberOfLines={1}>
                  {fmt.monthDay(new Date(i.date))}
                  {i.note ? ` · ${i.note}` : ''}
                </Text>
              </View>
              <Mono size={16} weight="bold" color={income}>
                +{yen(i.amount)}
              </Mono>
            </Card>
          </Pressable>
        ))}
      </View>

      <View style={{ gap: 12 }}>
        <SectionHeader
          title="分类"
          right={<TextLink title="统计图表" onPress={() => router.push(`/stats?m=${fmt.monthParam(month)}`)} />}
        />
        {groups.length === 0 ? <EmptyText>这个月还没有记录</EmptyText> : null}
        {groups.length > 0 ? (
          <View style={styles.categoryList}>
            {groups.map(([group, value], index) => (
              <View key={group} style={[styles.categoryRow, pixel && index > 0 ? styles.categoryDivider : null]}>
                {pixel ? <GroupPixelIcon group={group} size={24} /> : null}
                <Text style={styles.categoryName}>{group}</Text>
                <HBar fraction={value / maxGroup} color={barColor(group, index)} height={pixel ? 8 : 6} />
                <Mono size={14} style={styles.categoryValue}>
                  {yen(value)}
                </Mono>
              </View>
            ))}
          </View>
        ) : null}
      </View>

      <View style={{ gap: 10 }}>
        <SectionHeader title="最近小票" right={<TextLink title="全部" onPress={onShowAll} />} />
        {recent.length === 0 && !latestMonth ? <EmptyText>点下方相机按钮，拍第一张小票</EmptyText> : null}
        {latestMonth ? (
          <Card style={{ gap: 4 }}>
            <Text style={{ fontSize: 14, color: palette.text }}>
              {fmt.yearMonth(month)}还没有小票。小票按上面印的购物日期记账，最近一张是 {fmt.yearMonth(latestMonth)} 的。
            </Text>
            <TextLink title={`查看 ${fmt.yearMonth(latestMonth)}`} onPress={() => setMonth(latestMonth)} />
          </Card>
        ) : null}
        {recent.map((r) => (
          <ReceiptRow key={r.id} receipt={r} onPress={() => router.push(`/receipt/${r.id}`)} />
        ))}
      </View>

      <IncomeEditor
        key={`income-${editing === null ? 'closed' : editing === 'new' ? 'new' : editing.id}`}
        income={editing}
        defaultDate={isCurrentMonth ? new Date() : new Date(month.getFullYear(), month.getMonth(), 1, 12)}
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

      <Modal visible={picking} transparent animationType="fade" onRequestClose={() => setPicking(false)}>
        <Pressable style={styles.backdrop} onPress={() => setPicking(false)}>
          <ScrollView style={[styles.menu, { marginTop: insets.top + 60 }]}>
            {months.map((m) => {
              const active = sameMonth(m, month);
              return (
                <Pressable
                  key={m.toISOString()}
                  onPress={() => {
                    setMonth(startOfMonth(m));
                    setPicking(false);
                  }}
                  style={styles.menuItem}
                >
                  <Text style={{ fontSize: 15, color: active ? accent : palette.text, fontWeight: active ? '700' : '400' }}>
                    {fmt.yearMonth(m)}
                  </Text>
                  {active ? <Icon name="check" size={16} color={accent} /> : null}
                </Pressable>
              );
            })}
          </ScrollView>
        </Pressable>
      </Modal>
    </ScrollView>
  );
}

const useStyles = makeStyles(({ palette, pixel, display, accent }) => ({
  topBar: { flexDirection: 'row', alignItems: pixel ? 'flex-start' : 'center', justifyContent: 'space-between' },
  appTitle: {
    fontFamily: display,
    fontSize: 18,
    color: accent,
    textShadowColor: accent,
    textShadowRadius: 10,
    textShadowOffset: { width: 0, height: 0 },
    marginTop: 4,
  },
  monthButton: { flexDirection: 'row', alignItems: 'center', gap: 6, minHeight: 44 },
  month: pixel
    ? { fontFamily: display, fontSize: 15, color: accent, textShadowColor: accent, textShadowRadius: 6 }
    : { fontSize: 19, fontWeight: '700', color: palette.text },
  caption: { fontSize: 13, color: palette.secondary },
  totalRow: { flexDirection: 'row', alignItems: 'center', gap: 10, flexWrap: 'wrap' },
  flowRow: {
    flexDirection: 'row',
    gap: 12,
    paddingTop: 12,
    borderTopWidth: StyleSheet.hairlineWidth,
    borderTopColor: palette.divider,
  },
  incomeRow: { flexDirection: 'row', alignItems: 'center', gap: 14, padding: 14, borderRadius: 14 },
  incomeIcon: { width: 36, height: 36, borderRadius: 10, alignItems: 'center', justifyContent: 'center' },
  incomeTitle: { fontSize: 15, fontWeight: '600', color: palette.text },
  budgetRow: { flexDirection: 'row', justifyContent: 'space-between', alignItems: 'baseline' },
  // 像素风格下分类放在一张卡片里，每行之间有分隔线（同设计稿）。
  categoryList: pixel
    ? { backgroundColor: palette.card, borderRadius: 16, borderWidth: 1, borderColor: palette.divider, paddingHorizontal: 16, paddingVertical: 6 }
    : { gap: 12 },
  categoryRow: { flexDirection: 'row', alignItems: 'center', gap: 12, minHeight: pixel ? 52 : 28 },
  categoryDivider: { borderTopWidth: 1, borderTopColor: palette.divider },
  categoryName: { width: 64, fontSize: 14, color: palette.text },
  categoryValue: { width: 86, textAlign: 'right' },
  backdrop: { flex: 1, backgroundColor: pixel ? palette.backdrop : 'rgba(0,0,0,0.15)' },
  menu: {
    marginHorizontal: 20,
    backgroundColor: palette.card,
    borderRadius: 16,
    ...(pixel ? { borderWidth: 1, borderColor: accent } : null),
    paddingVertical: 6,
    width: 220,
    maxHeight: 420,
    overflow: 'hidden',
  },
  menuItem: {
    minHeight: 44,
    paddingHorizontal: 16,
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'space-between',
  },
}));
