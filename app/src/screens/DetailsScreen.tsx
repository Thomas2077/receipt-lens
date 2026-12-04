import { router } from 'expo-router';
import { useMemo, useState } from 'react';
import { Pressable, SectionList, Text, TextInput, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { ReceiptRow } from '@/components/ReceiptRow';
import { TagChips } from '@/components/TagChips';
import { EmptyText, Icon, Mono } from '@/components/ui';
import { fmt, yen } from '@/lib/format';
import { categoryTags, itemMatches, receiptMatches, receiptTotal } from '@/lib/stats';
import { useStore } from '@/lib/store';
import { makeStyles, useTheme } from '@/lib/useTheme';
import { isUncertain, type Category, type Receipt } from '@/lib/types';

type Filter = 'all' | 'review';

/** 明细：所有小票按天分组；可以只看待确认的。 */
export function DetailsScreen() {
  const { receipts, accent } = useStore();
  const { palette, pixel } = useTheme();
  const styles = useStyles();
  const insets = useSafeAreaInsets();
  const [filter, setFilter] = useState<Filter>('all');
  const [query, setQuery] = useState('');
  const [tag, setTag] = useState<Category | null>(null);

  const reviewCount = receipts.filter((r) => !r.isConfirmed || r.items.some(isUncertain)).length;
  const tags = useMemo(() => categoryTags(receipts).map((t) => ({ tag: t.category, count: t.count })), [receipts]);
  const q = query.trim();
  const searching = !!q || tag !== null;
  // 一件商品是否符合当前的标签和关键字（关键字也能搜店名）。
  const itemHit = (r: Receipt, i: Receipt['items'][number]) =>
    (!tag || i.category === tag) && (!q || itemMatches(i, q) || receiptMatches({ ...r, items: [] }, q));

  const { sections, hitCount, hitTotal, receiptCount } = useMemo(() => {
    const list = receipts
      .filter((r) => filter === 'all' || !r.isConfirmed || r.items.some(isUncertain))
      .filter((r) => !searching || r.items.some((i) => itemHit(r, i)))
      .sort((a, b) => b.date.localeCompare(a.date));
    const hits = searching ? list.flatMap((r) => r.items.filter((i) => itemHit(r, i))) : [];
    const map = new Map<string, Receipt[]>();
    for (const r of list) {
      const d = new Date(r.date);
      const key = `${d.getFullYear()}-${d.getMonth()}-${d.getDate()}`;
      map.set(key, [...(map.get(key) ?? []), r]);
    }
    const thisYear = new Date().getFullYear();
    return {
      receiptCount: list.length,
      hitCount: hits.length,
      hitTotal: hits.reduce((s, i) => s + i.price, 0),
      sections: [...map.values()].map((data) => {
        const d = new Date(data[0].date);
        return {
          title: d.getFullYear() === thisYear ? fmt.dayHeader(d) : `${d.getFullYear()}年${fmt.dayHeader(d)}`,
          total: data.reduce((s, r) => s + receiptTotal(r), 0),
          data,
        };
      }),
    };
    // itemHit 只依赖 q 和 tag。
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [receipts, filter, q, tag, searching]);

  const chip = (key: Filter, label: string) => {
    const active = filter === key;
    return (
      <Pressable
        onPress={() => setFilter(key)}
        style={[
          styles.chip,
          active ? { backgroundColor: pixel ? accent : palette.text, borderColor: pixel ? accent : palette.text } : null,
        ]}
        accessibilityRole="button"
        accessibilityState={{ selected: active }}
      >
        <Text style={{ color: active ? (pixel ? palette.onAccent : palette.card) : palette.text, fontSize: 14 }}>{label}</Text>
      </Pressable>
    );
  };

  return (
    <SectionList
      sections={sections}
      keyExtractor={(r) => r.id}
      stickySectionHeadersEnabled={false}
      contentContainerStyle={{ paddingTop: insets.top + 12, paddingHorizontal: 20, paddingBottom: 32 }}
      ListHeaderComponent={
        <View style={{ gap: 14, marginBottom: 4 }}>
          <Text style={styles.title}>明细</Text>
          <View style={styles.search}>
            <Icon name="search" size={17} color={palette.secondary} />
            <TextInput
              value={query}
              onChangeText={setQuery}
              placeholder="搜索店名、商品或标签，例如 日用品"
              placeholderTextColor={palette.secondary}
              style={styles.searchInput}
              returnKeyType="search"
              clearButtonMode="while-editing"
            />
          </View>
          {tags.length > 0 ? <TagChips tags={tags} value={tag} onChange={setTag} allLabel="全部标签" /> : null}
          <View style={{ flexDirection: 'row', gap: 8 }}>
            {chip('all', `全部 ${receipts.length}`)}
            {chip('review', `待确认 ${reviewCount}`)}
          </View>
          {searching ? (
            <View style={styles.summary}>
              <Text style={{ fontSize: 13, color: palette.secondary, flex: 1 }}>
                {receiptCount} 张小票里有 {hitCount} 件{tag ? `「${tag}」` : ''}
                {q ? `「${q}」` : ''}相关商品
              </Text>
              <Mono size={15} weight="bold">
                {yen(hitTotal)}
              </Mono>
            </View>
          ) : null}
        </View>
      }
      ListEmptyComponent={
        <EmptyText>
          {searching ? '没有找到相关的小票' : filter === 'review' ? '没有需要确认的小票' : '还没有小票'}
        </EmptyText>
      }
      renderSectionHeader={({ section }) => (
        <View style={styles.sectionHeader}>
          <Text style={styles.sectionTitle}>{section.title}</Text>
          <Mono size={13} color={palette.secondary}>
            {yen(section.total)}
          </Mono>
        </View>
      )}
      renderItem={({ item }) => (
        <View style={{ marginBottom: 8 }}>
          <ReceiptRow receipt={item} onPress={() => router.push(`/receipt/${item.id}`)} />
        </View>
      )}
      extraData={`${accent}-${pixel}`}
    />
  );
}

const useStyles = makeStyles(({ palette }) => ({
  title: { fontSize: 26, fontWeight: '700', color: palette.text, marginTop: 8 },
  chip: {
    minHeight: 36,
    paddingHorizontal: 14,
    borderRadius: 18,
    borderWidth: 1,
    borderColor: palette.divider,
    backgroundColor: palette.card,
    justifyContent: 'center',
  },
  sectionHeader: {
    flexDirection: 'row',
    justifyContent: 'space-between',
    alignItems: 'center',
    marginTop: 18,
    marginBottom: 8,
  },
  sectionTitle: { fontSize: 14, fontWeight: '600', color: palette.secondary },
  search: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 10,
    minHeight: 46,
    paddingHorizontal: 14,
    borderRadius: 14,
    backgroundColor: palette.card,
    borderWidth: 1,
    borderColor: palette.divider,
  },
  searchInput: { flex: 1, fontSize: 15, color: palette.text, minHeight: 44 },
  summary: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 10,
    paddingHorizontal: 14,
    paddingVertical: 10,
    borderRadius: 12,
    backgroundColor: palette.card,
  },
}));
