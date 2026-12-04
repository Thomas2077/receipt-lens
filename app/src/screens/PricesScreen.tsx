import { useMemo, useState } from 'react';
import { Pressable, ScrollView, Text, TextInput, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { LineChart } from '@/components/LineChart';
import { CategoryPixelIcon } from '@/components/PixelIcon';
import { Card, EmptyText, Icon, Mono, SectionHeader, Tag } from '@/components/ui';
import { fmt, yen } from '@/lib/format';
import { TagChips } from '@/components/TagChips';
import {
  cheapestStores,
  displayHistory,
  monthlySeries,
  priceChange,
  productMatches,
  products,
  recentHistory,
  type ProductSummary,
} from '@/lib/stats';
import { useStore } from '@/lib/store';
import { makeStyles, useTheme } from '@/lib/useTheme';
import type { Category } from '@/lib/types';

/** 页面三：单品价格追踪。 */
export function PricesScreen() {
  const { receipts, accent } = useStore();
  const { palette } = useTheme();
  const styles = useStyles();
  const insets = useSafeAreaInsets();
  const [query, setQuery] = useState('');
  const [tag, setTag] = useState<Category | null>(null);
  const [selectedId, setSelectedId] = useState<string | null>(null);

  // 所有买过的商品（包括很久以前买的）。
  const all = useMemo(() => products(receipts), [receipts]);
  const tags = useMemo(() => {
    const counts = new Map<Category, number>();
    for (const p of all) counts.set(p.category, (counts.get(p.category) ?? 0) + 1);
    return [...counts.entries()].sort((a, b) => b[1] - a[1]).map(([t, count]) => ({ tag: t, count }));
  }, [all]);
  // 默认展示价格变化最大的常买商品。
  const featured = useMemo(
    () =>
      [...all]
        .filter((p) => recentHistory(p).length >= 3)
        .sort((a, b) => Math.abs(priceChange(recentHistory(b)) ?? 0) - Math.abs(priceChange(recentHistory(a)) ?? 0))[0],
    [all],
  );
  const selected = all.find((p) => p.id === selectedId) ?? featured ?? all[0] ?? null;
  const q = query.trim();
  const filtering = !!q || tag !== null;
  // 关键字能搜商品名（中文/日文）和分类标签，例如「日用品」。
  const results = filtering ? all.filter((p) => (!tag || p.category === tag) && productMatches(p, q)) : [];

  return (
    <ScrollView
      style={{ flex: 1 }}
      keyboardShouldPersistTaps="handled"
      contentContainerStyle={{ paddingTop: insets.top + 12, paddingHorizontal: 20, paddingBottom: 32, gap: 16 }}
    >
      <Text style={styles.title}>价格追踪</Text>
      <View style={styles.search}>
        <Icon name="search" size={17} color={palette.secondary} />
        <TextInput
          value={query}
          onChangeText={setQuery}
          placeholder="搜索商品名或标签，例如 日用品"
          placeholderTextColor={palette.secondary}
          style={styles.searchInput}
          returnKeyType="search"
          clearButtonMode="while-editing"
        />
      </View>
      {tags.length > 0 ? <TagChips tags={tags} value={tag} onChange={setTag} /> : null}

      {filtering ? (
        <View style={{ gap: 8 }}>
          <Text style={styles.meta}>
            {results.length === 0
              ? `没有找到${tag ? `「${tag}」里` : ''}${q ? `「${q}」` : '的商品'}`
              : `找到 ${results.length} 样商品`}
          </Text>
          {results.map((p) => (
            <ProductRow
              key={p.id}
              product={p}
              onPress={() => {
                setSelectedId(p.id);
                setQuery('');
                setTag(null);
              }}
            />
          ))}
        </View>
      ) : selected ? (
        <>
          <ProductCard product={selected} accent={accent} />
          <CheapestList product={selected} />
          <View style={{ gap: 8 }}>
            <SectionHeader title="常买的商品" />
            {all
              .filter((p) => p.id !== selected.id)
              .slice(0, 8)
              .map((p) => (
                <ProductRow key={p.id} product={p} onPress={() => setSelectedId(p.id)} />
              ))}
          </View>
        </>
      ) : (
        <EmptyText>保存几张小票之后，这里会显示商品的价格变化和哪家最便宜</EmptyText>
      )}
    </ScrollView>
  );
}

function ProductCard({ product, accent }: { product: ProductSummary; accent: string }) {
  const styles = useStyles();
  // 近 6 个月没买过的话，显示最后一次购买前的 6 个月。
  const { history, anchor, recent } = displayHistory(product);
  const series = monthlySeries(history, 6, anchor);
  const change = priceChange(history, anchor);
  const last = history[history.length - 1];
  const rounded = change === null ? 0 : Math.round(change * 100);

  return (
    <Card large style={{ gap: 6 }}>
      <View style={{ flexDirection: 'row', justifyContent: 'space-between', alignItems: 'flex-start', gap: 8 }}>
        <View style={{ flex: 1, gap: 4 }}>
          <Text style={styles.productName}>{product.japaneseName}</Text>
          <Text style={styles.meta}>
            {product.chineseName} · {product.category} · {recent ? '近 6 个月' : `截至 ${fmt.yearMonth(anchor)}`} · 买了{' '}
            {history.length} 次
          </Text>
        </View>
        {change !== null && rounded !== 0 ? (
          <Tag text={rounded > 0 ? `涨了 ${rounded}%` : `降了 ${-rounded}%`} kind={rounded > 0 ? 'warning' : 'success'} />
        ) : null}
      </View>
      <View style={{ flexDirection: 'row', alignItems: 'baseline', gap: 8, marginTop: 10, marginBottom: 12 }}>
        <Mono size={30} weight="bold">
          {yen(last.price)}
        </Mono>
        <Text style={styles.meta}>最近一次</Text>
      </View>
      <LineChart points={series.map((s) => ({ label: fmt.month(s.month), value: s.price }))} color={accent} />
    </Card>
  );
}

function CheapestList({ product }: { product: ProductSummary }) {
  const styles = useStyles();
  const stores = cheapestStores(displayHistory(product).history);
  return (
    <View style={{ gap: 8 }}>
      <SectionHeader title="哪家最便宜" />
      {stores.map((s, i) => (
        <Card key={s.store} style={styles.storeRow}>
          <Text style={styles.storeName}>{s.store}</Text>
          {i === 0 && stores.length > 1 ? <Tag text="最低" kind="solid" /> : null}
          <Mono size={15} weight="bold" style={{ minWidth: 64, textAlign: 'right' }}>
            {yen(s.price)}
          </Mono>
        </Card>
      ))}
    </View>
  );
}

function ProductRow({ product, onPress }: { product: ProductSummary; onPress: () => void }) {
  const { palette, pixel } = useTheme();
  const styles = useStyles();
  const history = product.history;
  const last = history[history.length - 1];
  return (
    <Pressable onPress={onPress} accessibilityRole="button" style={({ pressed }) => ({ opacity: pressed ? 0.7 : 1 })}>
      <Card style={styles.storeRow}>
        {pixel ? <CategoryPixelIcon category={product.category} size={24} /> : null}
        <View style={{ flex: 1, gap: 2 }}>
          <Text style={styles.storeName} numberOfLines={1}>
            {product.japaneseName}
          </Text>
          <Text style={styles.meta} numberOfLines={1}>
            {product.chineseName} · {product.category} · {history.length} 次
            {last ? ` · ${fmt.yearMonth(new Date(last.date))}` : ''}
          </Text>
        </View>
        <Mono size={15}>{last ? yen(last.price) : '—'}</Mono>
        <Icon name="chevron-right" size={16} color={palette.muted} />
      </Card>
    </Pressable>
  );
}

const useStyles = makeStyles(({ palette }) => ({
  title: { fontSize: 26, fontWeight: '700', color: palette.text, marginTop: 8 },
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
  productName: { fontSize: 17, fontWeight: '700', color: palette.text },
  meta: { fontSize: 12, color: palette.secondary },
  storeRow: { flexDirection: 'row', alignItems: 'center', gap: 10, paddingVertical: 12, minHeight: 48, borderRadius: 14 },
  storeName: { flex: 1, fontSize: 15, color: palette.text },
}));
