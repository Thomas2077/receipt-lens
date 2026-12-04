import { router, useLocalSearchParams } from 'expo-router';
import { useMemo, useState } from 'react';
import { Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { DonutChart, MultiLineChart } from '@/components/Charts';
import { Card, ChangeText, EmptyText, HBar, Mono, NavHeader, SectionHeader, Segmented, Stepper } from '@/components/ui';
import { useTween } from '@/lib/anim';
import { addMonths, fmt, parseMonthParam, yen } from '@/lib/format';
import { goBack } from '@/lib/nav';
import { dataYears, groupItems, monthComparison, yearComparison, yearMonthly, type GroupRow } from '@/lib/stats';
import { useStore } from '@/lib/store';
import { makeStyles, useTheme } from '@/lib/useTheme';
import { GROUPS, type CategoryGroup } from '@/lib/types';

type Tab = 'month' | 'trend' | 'year';
const TABS = [
  { key: 'month', label: '月度分类' },
  { key: 'trend', label: '年度趋势' },
  { key: 'year', label: '年度汇总' },
] as const;

const pct = (f: number) => `${Math.round(f * 1000) / 10}%`;

/** 统计图表：月度饼图、分类年度折线、年度分类汇总。所有数据都在本地算。 */
export default function StatsScreen() {
  const params = useLocalSearchParams<{ m?: string }>();
  const styles = useStyles();
  const [tab, setTab] = useState<Tab>('month');
  const [month, setMonth] = useState(() => parseMonthParam(params.m));
  const [year, setYear] = useState(() => parseMonthParam(params.m).getFullYear());

  return (
    <SafeAreaView style={styles.container} edges={['top', 'bottom']}>
      <NavHeader title="统计" onBack={goBack} />
      <View style={{ paddingHorizontal: 20, paddingBottom: 8 }}>
        <Segmented options={TABS} value={tab} onChange={setTab} />
      </View>
      <ScrollView contentContainerStyle={{ paddingHorizontal: 20, paddingBottom: 32, gap: 16 }}>
        {tab === 'month' ? <MonthTab month={month} setMonth={setMonth} /> : null}
        {tab === 'trend' ? <TrendTab year={year} setYear={setYear} /> : null}
        {tab === 'year' ? <YearTab year={year} setYear={setYear} /> : null}
      </ScrollView>
    </SafeAreaView>
  );
}

function Dot({ color }: { color: string }) {
  return <View style={{ width: 10, height: 10, borderRadius: 5, backgroundColor: color }} />;
}

// MARK: - 月度分类饼图

function MonthTab({ month, setMonth }: { month: Date; setMonth: (d: Date) => void }) {
  const { receipts } = useStore();
  const { groupColors: GROUP_COLORS } = useTheme();
  const styles = useStyles();
  const [selected, setSelected] = useState<CategoryGroup | null>(null);
  const data = useMemo(() => monthComparison(receipts, month), [receipts, month]);
  const rows = data.rows;
  const active = selected ? rows.find((r) => r.group === selected) : undefined;
  // 中间的金额从 0 数上去；切换分类、换月份时平滑变化。
  const centerAmount = Math.round(useTween(active ? active.value : data.total, 900));
  const items = useMemo(() => (selected ? groupItems(receipts, month, selected) : []), [receipts, month, selected]);
  const prevLabel = data.samePeriod ? '上月同期' : '上月';

  const change = (n: number) => {
    setMonth(addMonths(month, n));
    setSelected(null);
  };

  return (
    <>
      <Stepper label={fmt.yearMonth(month)} onPrev={() => change(-1)} onNext={() => change(1)} />
      <Card large style={{ gap: 16 }}>
        <DonutChart
          slices={rows.filter((r) => r.value > 0).map((r) => ({ key: r.group, value: r.value, color: GROUP_COLORS[r.group] }))}
          selected={selected}
          onSelect={(k) => setSelected(k as CategoryGroup | null)}
          centerTitle={active ? `${active.group} · ${pct(active.share)}` : '总支出'}
          centerValue={yen(centerAmount)}
          replayKey={fmt.monthParam(month)}
        />
        <View style={styles.compareRow}>
          <Text style={styles.small}>
            比{prevLabel}（{yen(data.prevTotal)}）
          </Text>
          <ChangeText rate={data.change} size={14} />
        </View>
      </Card>

      {rows.length === 0 ? <EmptyText>这个月和上个月都还没有支出</EmptyText> : null}
      <Card style={{ paddingVertical: 4 }}>
        {rows.map((r, i) => (
          <Pressable
            key={r.group}
            onPress={() => setSelected(selected === r.group ? null : r.group)}
            style={[styles.legendRow, i === rows.length - 1 ? { borderBottomWidth: 0 } : null, selected === r.group ? styles.activeRow : null]}
            accessibilityRole="button"
            accessibilityState={{ selected: selected === r.group }}
          >
            <Dot color={GROUP_COLORS[r.group]} />
            <Text style={styles.groupName}>{r.group}</Text>
            <Text style={styles.share}>{pct(r.share)}</Text>
            <View style={{ flex: 1 }} />
            <View style={{ alignItems: 'flex-end', gap: 2 }}>
              <Mono size={14} weight="bold">
                {yen(r.value)}
              </Mono>
              <DiffText row={r} />
            </View>
          </Pressable>
        ))}
      </Card>

      {selected ? (
        <View style={{ gap: 8 }}>
          <SectionHeader title={`${selected}明细（${items.length} 件）`} />
          {items.length === 0 ? <EmptyText>这个月没有买{selected}</EmptyText> : null}
          <Card style={{ paddingVertical: 4 }}>
            {items.map(({ receipt, item }, i) => (
              <Pressable
                key={`${receipt.id}-${item.id}`}
                onPress={() => router.push(`/receipt/${receipt.id}`)}
                style={[styles.itemRow, i === items.length - 1 ? { borderBottomWidth: 0 } : null]}
                accessibilityRole="button"
              >
                <View style={{ flex: 1, gap: 3 }}>
                  <Text style={styles.itemName} numberOfLines={1}>
                    {item.translatedName}
                    {item.quantity > 1 ? ` ×${item.quantity}` : ''}
                  </Text>
                  <Text style={styles.small} numberOfLines={1}>
                    {item.category} · {receipt.store} · {fmt.monthDay(new Date(receipt.date))}
                  </Text>
                </View>
                <Mono size={14} weight="bold">
                  {yen(item.price)}
                </Mono>
              </Pressable>
            ))}
          </Card>
        </View>
      ) : rows.length ? (
        <Text style={[styles.small, { textAlign: 'center' }]}>点饼图或分类查看明细</Text>
      ) : null}
    </>
  );
}

/** 「↑12% +¥1,200」这种增减。 */
function DiffText({ row }: { row: GroupRow }) {
  const styles = useStyles();
  const diff = row.value - row.prev;
  if (row.prev === 0) return <Text style={styles.small}>{row.value > 0 ? '新增' : '—'}</Text>;
  return (
    <View style={{ flexDirection: 'row', gap: 6, alignItems: 'center' }}>
      <Text style={styles.small}>
        {diff >= 0 ? '+' : '-'}
        {yen(Math.abs(diff))}
      </Text>
      <ChangeText rate={row.change} />
    </View>
  );
}

// MARK: - 分类年度趋势

function YearStepper({ year, setYear }: { year: number; setYear: (y: number) => void }) {
  const { receipts } = useStore();
  const years = dataYears(receipts);
  return (
    <Stepper
      label={`${year}年`}
      onPrev={() => setYear(year - 1)}
      onNext={() => setYear(year + 1)}
      nextDisabled={year >= Math.max(...years)}
    />
  );
}

function TrendTab({ year, setYear }: { year: number; setYear: (y: number) => void }) {
  const { receipts, accent } = useStore();
  const { palette, groupColors: GROUP_COLORS } = useTheme();
  const styles = useStyles();
  const monthly = useMemo(() => yearMonthly(receipts, year), [receipts, year]);
  const ranked = useMemo(
    () =>
      GROUPS.map((g) => ({ g, total: monthly[g].reduce((s, v) => s + v, 0) }))
        .filter((x) => x.total > 0)
        .sort((a, b) => b.total - a.total),
    [monthly],
  );
  const [picked, setPicked] = useState<CategoryGroup[] | null>(null);
  const [monthIndex, setMonthIndex] = useState<number | null>(null);
  // 没选过时默认显示这一年花得最多的 3 类。
  const shown = picked ?? ranked.slice(0, 3).map((x) => x.g);
  const toggle = (g: CategoryGroup) =>
    setPicked(shown.includes(g) ? shown.filter((x) => x !== g) : [...shown, g]);

  return (
    <>
      <YearStepper
        year={year}
        setYear={(y) => {
          setYear(y);
          setMonthIndex(null);
        }}
      />
      <View style={styles.chips}>
        {GROUPS.map((g) => {
          const on = shown.includes(g);
          return (
            <Pressable
              key={g}
              onPress={() => toggle(g)}
              style={[styles.chip, on ? { backgroundColor: `${GROUP_COLORS[g]}1A`, borderColor: GROUP_COLORS[g] } : null]}
              accessibilityRole="checkbox"
              accessibilityState={{ checked: on }}
            >
              <Dot color={on ? GROUP_COLORS[g] : palette.divider} />
              <Text style={{ fontSize: 14, color: on ? palette.text : palette.secondary }}>{g}</Text>
            </Pressable>
          );
        })}
      </View>

      <Card style={{ gap: 12 }}>
        {shown.length === 0 ? (
          <EmptyText>选一个或几个分类看每月走势</EmptyText>
        ) : (
          <MultiLineChart
            series={shown.map((g) => ({ key: g, color: GROUP_COLORS[g], values: monthly[g] }))}
            labels={Array.from({ length: 12 }, (_, i) => String(i + 1))}
            selectedIndex={monthIndex}
            replayKey={`${year}-${shown.join(',')}`}
            onSelectIndex={setMonthIndex}
          />
        )}
        <Text style={[styles.small, { textAlign: 'center' }]}>
          {monthIndex === null ? '点图上的某个月查看金额（横轴是月份）' : `${year}年${monthIndex + 1}月`}
        </Text>
      </Card>

      <Card style={{ paddingVertical: 4 }}>
        {shown.map((g, i) => {
          const total = monthly[g].reduce((s, v) => s + v, 0);
          return (
            <View key={g} style={[styles.legendRow, i === shown.length - 1 ? { borderBottomWidth: 0 } : null]}>
              <Dot color={GROUP_COLORS[g]} />
              <Text style={styles.groupName}>{g}</Text>
              <View style={{ flex: 1 }} />
              <View style={{ alignItems: 'flex-end', gap: 2 }}>
                <Mono size={14} weight="bold" color={monthIndex === null ? palette.text : accent}>
                  {yen(monthIndex === null ? total : monthly[g][monthIndex])}
                </Mono>
                <Text style={styles.small}>{monthIndex === null ? '全年' : `${monthIndex + 1}月`}</Text>
              </View>
            </View>
          );
        })}
      </Card>
    </>
  );
}

// MARK: - 年度分类汇总

function YearTab({ year, setYear }: { year: number; setYear: (y: number) => void }) {
  const { receipts } = useStore();
  const { palette, groupColors: GROUP_COLORS } = useTheme();
  const styles = useStyles();
  const data = useMemo(() => yearComparison(receipts, year), [receipts, year]);
  const max = Math.max(1, ...data.rows.map((r) => Math.max(r.value, r.prev)));

  return (
    <>
      <YearStepper year={year} setYear={setYear} />
      <Card large style={{ gap: 8 }}>
        <Text style={styles.small}>{year}年总支出</Text>
        <Mono size={32} weight="bold">
          {yen(data.total)}
        </Mono>
        <View style={styles.compareRow}>
          <Text style={styles.small}>
            比{year - 1}年（{yen(data.prevTotal)}）
          </Text>
          <ChangeText rate={data.change} size={14} />
        </View>
      </Card>

      {data.rows.length === 0 ? <EmptyText>{year}年和{year - 1}年都还没有支出</EmptyText> : null}
      <Card style={{ gap: 18 }}>
        {data.rows.map((r) => (
          <View key={r.group} style={{ gap: 6 }}>
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
              <Dot color={GROUP_COLORS[r.group]} />
              <Text style={styles.groupName}>{r.group}</Text>
              <Text style={styles.share}>{pct(r.share)}</Text>
              <View style={{ flex: 1 }} />
              <Mono size={14} weight="bold">
                {yen(r.value)}
              </Mono>
            </View>
            <HBar fraction={r.value / max} color={GROUP_COLORS[r.group]} height={10} />
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
              <View style={{ flex: 1 }}>
                <HBar fraction={r.prev / max} color={palette.muted} height={4} />
              </View>
              <Text style={styles.small}>
                {year - 1}年 {yen(r.prev)}
              </Text>
              <ChangeText rate={r.change} />
            </View>
          </View>
        ))}
      </Card>
      {data.rows.length ? <Text style={[styles.small, { textAlign: 'center' }]}>粗条是今年，细灰条是上一年</Text> : null}
    </>
  );
}

const useStyles = makeStyles(({ palette }) => ({
  container: { flex: 1, backgroundColor: palette.background },
  small: { fontSize: 12, color: palette.secondary },
  compareRow: { flexDirection: 'row', alignItems: 'center', justifyContent: 'center', gap: 8 },
  legendRow: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 10,
    minHeight: 56,
    paddingHorizontal: 16,
    marginHorizontal: -16,
    borderBottomWidth: StyleSheet.hairlineWidth,
    borderBottomColor: palette.divider,
  },
  activeRow: { backgroundColor: palette.track },
  groupName: { fontSize: 15, color: palette.text, fontWeight: '500' },
  share: { fontSize: 12, color: palette.secondary },
  itemRow: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 12,
    minHeight: 54,
    paddingVertical: 8,
    paddingHorizontal: 16,
    marginHorizontal: -16,
    borderBottomWidth: StyleSheet.hairlineWidth,
    borderBottomColor: palette.divider,
  },
  itemName: { fontSize: 15, color: palette.text },
  chips: { flexDirection: 'row', flexWrap: 'wrap', gap: 8 },
  chip: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 6,
    minHeight: 36,
    paddingHorizontal: 12,
    borderRadius: 18,
    borderWidth: 1,
    borderColor: palette.divider,
    backgroundColor: palette.card,
  },
}));
