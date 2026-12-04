import { router } from 'expo-router';
import { useMemo, useState } from 'react';
import { Pressable, ScrollView, Text, TextInput, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { Sheet } from '@/components/Editors';
import { Card, EmptyText, Icon, Mono, NavHeader, PrimaryButton, SecondaryButton, Tag } from '@/components/ui';
import { findDuplicateGroups } from '@/lib/duplicates';
import { fmt, yen } from '@/lib/format';
import { goBack } from '@/lib/nav';
import { useStore } from '@/lib/store';
import { makeStyles, useTheme } from '@/lib/useTheme';
import { itemsCount, itemsTotal, type Receipt } from '@/lib/types';

interface MergeState {
  group: Receipt[];
  keepId: string;
  store: string;
}

/** 默认保留的那张：已确认的、商品多的优先。 */
function bestOf(group: Receipt[]): Receipt {
  return [...group].sort((a, b) => Number(b.isConfirmed) - Number(a.isConfirmed) || b.items.length - a.items.length)[0];
}

/** 设置 → 检查全部重复：扫描历史数据，逐组确认合并还是保留。 */
export default function DuplicatesScreen() {
  const { receipts, ignoredDuplicates, mergeExisting, ignoreDuplicates, accent } = useStore();
  const { palette } = useTheme();
  const styles = useStyles();
  const groups = useMemo(() => findDuplicateGroups(receipts, ignoredDuplicates), [receipts, ignoredDuplicates]);
  const [merging, setMerging] = useState<MergeState | null>(null);

  const startMerge = (group: Receipt[]) => {
    const keep = bestOf(group);
    setMerging({ group, keepId: keep.id, store: keep.store });
  };

  const confirmMerge = () => {
    if (!merging) return;
    mergeExisting(
      merging.keepId,
      merging.group.filter((r) => r.id !== merging.keepId).map((r) => r.id),
      merging.store,
    );
    setMerging(null);
  };

  return (
    <SafeAreaView style={styles.container} edges={['top', 'bottom']}>
      <NavHeader title="检查重复小票" onBack={goBack} />
      <ScrollView contentContainerStyle={{ paddingHorizontal: 20, paddingBottom: 32, gap: 14 }}>
        <Text style={styles.text}>
          结账时间精确到秒相同、并且金额相同的小票，会被当成可能重复（店名不看，因为最容易识别错）。合并后会留一份备份，在小票详情里可以撤销。
        </Text>
        {groups.length === 0 ? (
          <Card style={{ alignItems: 'center', gap: 8, paddingVertical: 28 }}>
            <Icon name="check-circle" size={28} color={accent} />
            <EmptyText>没有发现重复的小票</EmptyText>
          </Card>
        ) : (
          <Text style={styles.label}>发现 {groups.length} 组</Text>
        )}

        {groups.map((group) => (
          <Card key={group.map((r) => r.id).join('|')} style={{ gap: 10 }}>
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 8 }}>
              <Icon name="copy" size={16} color={palette.warning} />
              <Text style={styles.groupTitle}>
                {fmt.fullSec(new Date(group[0].date))} · {yen(itemsTotal(group[0].items))}
              </Text>
            </View>
            {group.map((r) => (
              <Pressable key={r.id} onPress={() => router.push(`/receipt/${r.id}`)} style={styles.row} accessibilityRole="button">
                <View style={{ flex: 1, gap: 3 }}>
                  <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
                    <Text style={styles.store} numberOfLines={1}>
                      {r.store}
                    </Text>
                    {r.mergeBackup ? <Tag text="已合并" kind="success" /> : null}
                    {!r.isConfirmed ? <Tag text="待确认" /> : null}
                  </View>
                  <Text style={styles.label}>
                    {itemsCount(r.items)} 件商品 · {r.paymentMethod}
                  </Text>
                </View>
                <Mono size={15} weight="bold">
                  {yen(itemsTotal(r.items))}
                </Mono>
                <Icon name="chevron-right" size={16} color={palette.muted} />
              </Pressable>
            ))}
            <View style={{ flexDirection: 'row', gap: 10 }}>
              <SecondaryButton title="不是重复" style={{ flex: 1 }} onPress={() => ignoreDuplicates(group.map((r) => r.id))} />
              <PrimaryButton title="合并…" icon="git-merge" style={{ flex: 1 }} onPress={() => startMerge(group)} />
            </View>
          </Card>
        ))}
      </ScrollView>

      {merging ? (
        <Sheet visible title="合并重复小票" onClose={() => setMerging(null)}>
          <Text style={styles.label}>保留哪一张的商品明细（其他的会删掉，但留有备份可以撤销）：</Text>
          {merging.group.map((r) => {
            const active = r.id === merging.keepId;
            return (
              <Pressable
                key={r.id}
                onPress={() => setMerging({ ...merging, keepId: r.id })}
                style={[styles.option, active ? { borderColor: accent } : null]}
                accessibilityRole="radio"
                accessibilityState={{ selected: active }}
              >
                <Icon name={active ? 'check-circle' : 'circle'} size={18} color={active ? accent : palette.muted} />
                <View style={{ flex: 1, gap: 2 }}>
                  <Text style={styles.store} numberOfLines={1}>
                    {r.store}
                  </Text>
                  <Text style={styles.label}>{itemsCount(r.items)} 件商品</Text>
                </View>
                <Mono size={14} weight="bold">
                  {yen(itemsTotal(r.items))}
                </Mono>
              </Pressable>
            );
          })}
          <Text style={styles.label}>合并后用哪个店名</Text>
          <View style={styles.chips}>
            {[...new Set(merging.group.map((r) => r.store))].map((s) => {
              const active = s === merging.store;
              return (
                <Pressable
                  key={s}
                  onPress={() => setMerging({ ...merging, store: s })}
                  style={[styles.chip, active ? { backgroundColor: accent, borderColor: accent } : null]}
                  accessibilityRole="button"
                >
                  <Text style={{ color: active ? palette.onAccent : palette.text, fontSize: 14 }}>{s}</Text>
                </Pressable>
              );
            })}
          </View>
          <TextInput
            value={merging.store}
            onChangeText={(store) => setMerging({ ...merging, store })}
            placeholder="店名"
            placeholderTextColor={palette.muted}
            style={styles.input}
          />
          <PrimaryButton title="确定合并" icon="git-merge" onPress={confirmMerge} />
          <SecondaryButton title="取消" onPress={() => setMerging(null)} />
        </Sheet>
      ) : null}
    </SafeAreaView>
  );
}

const useStyles = makeStyles(({ palette }) => ({
  container: { flex: 1, backgroundColor: palette.background },
  text: { fontSize: 13, color: palette.secondary, lineHeight: 19 },
  label: { fontSize: 12, color: palette.secondary },
  groupTitle: { fontSize: 14, fontWeight: '600', color: palette.text },
  row: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 10,
    minHeight: 54,
    paddingHorizontal: 12,
    borderRadius: 12,
    backgroundColor: palette.background,
  },
  store: { fontSize: 15, fontWeight: '600', color: palette.text, flexShrink: 1 },
  option: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 10,
    minHeight: 54,
    paddingHorizontal: 12,
    borderRadius: 12,
    borderWidth: 1.5,
    borderColor: palette.divider,
    backgroundColor: palette.card,
  },
  chips: { flexDirection: 'row', flexWrap: 'wrap', gap: 8 },
  chip: {
    minHeight: 36,
    paddingHorizontal: 12,
    borderRadius: 18,
    borderWidth: 1,
    borderColor: palette.divider,
    backgroundColor: palette.card,
    justifyContent: 'center',
  },
  input: {
    minHeight: 44,
    borderRadius: 12,
    backgroundColor: palette.card,
    borderWidth: 1,
    borderColor: palette.divider,
    paddingHorizontal: 12,
    fontSize: 15,
    color: palette.text,
  },
}));
