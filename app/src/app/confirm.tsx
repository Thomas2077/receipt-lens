import { router } from 'expo-router';
import { useState } from 'react';
import { Alert, Image, Pressable, ScrollView, StyleSheet, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { DuplicateDialog } from '@/components/DuplicateDialog';
import { CategoryPixelIcon } from '@/components/PixelIcon';
import { ItemEditor, ReceiptInfoEditor, type ReceiptInfo } from '@/components/Editors';
import { Card, Icon, Mono, NavHeader, PrimaryButton, SecondaryButton, Tag } from '@/components/ui';
import { fmt, sameMonth, yen } from '@/lib/format';
import { resolveImage } from '@/lib/images';
import { goBack } from '@/lib/nav';
import { findDuplicatesFor } from '@/lib/duplicates';
import { useStore, type SaveOptions } from '@/lib/store';
import { makeStyles, useTheme } from '@/lib/useTheme';
import { isUncertain, itemsCount, itemsTotal, totalMatches, type Receipt, type ReceiptItem } from '@/lib/types';

const COLLAPSED_COUNT = 5;

/** 页面二：识别结果确认。 */
export default function ConfirmScreen() {
  const { draft, setDraft, saveDraft, accent, receipts, ignoredDuplicates } = useStore();
  const { palette } = useTheme();
  const styles = useStyles();
  const [dupes, setDupes] = useState<{ confirmed: boolean; candidates: Receipt[]; key: number } | null>(null);
  const [expanded, setExpanded] = useState(false);
  const [editing, setEditing] = useState<ReceiptItem | 'new' | null>(null);
  const [editingInfo, setEditingInfo] = useState(false);

  // 草稿为空：刚保存/放弃后正在关闭，或者是直接打开了这个页面。只显示空白，不在这里再跳转，
  // 否则会和关闭页面的跳转撞在一起。
  if (!draft) {
    return (
      <SafeAreaView style={styles.container} edges={['top', 'bottom']}>
        <NavHeader title="" onBack={goBack} />
      </SafeAreaView>
    );
  }

  const isEdit = !!draft.id;
  const items = draft.items;
  const total = itemsTotal(items);
  const uncertain = items.filter(isUncertain).length;
  const matches = totalMatches(draft);
  const needsCollapse = !expanded && items.length > COLLAPSED_COUNT + 1;
  const visible = needsCollapse ? items.slice(0, COLLAPSED_COUNT) : items;
  const hidden = needsCollapse ? items.slice(COLLAPSED_COUNT) : [];
  // 不确定的项目不要藏进折叠里。
  const hiddenUncertain = hidden.filter(isUncertain);
  const shown = [...visible, ...hiddenUncertain];
  const rest = hidden.filter((i) => !isUncertain(i));

  const close = () => {
    goBack();
    setDraft(null);
  };

  const back = () => {
    if (isEdit || items.length === 0) return close();
    Alert.alert('放弃这张小票？', '识别结果不会保存', [
      { text: '继续核对', style: 'cancel' },
      { text: '放弃', style: 'destructive', onPress: close },
    ]);
  };

  const save = (confirmed: boolean, opts?: SaveOptions) => {
    // 新小票先查重：结账时间到秒相同、金额相同。修改已有小票时不查，免得反复弹窗。
    if (!isEdit && !opts) {
      const found = findDuplicatesFor(draft, receipts, ignoredDuplicates);
      if (found.length) {
        setDupes({ confirmed, candidates: found, key: Date.now() });
        return;
      }
    }
    setDupes(null);
    // 没认出店名也照样保存（存成「未知店铺」），之后在详情页可以改。
    const saved = saveDraft(draft, confirmed && uncertain === 0, opts);
    if (isEdit) {
      close();
      return;
    }
    // 保存后直接打开这张小票的详情，让人看到确实存好了（小票日期可能不在本月，首页看不到）。
    router.replace(`/receipt/${saved.id}`);
    setDraft(null);
  };

  const updateItem = (item: ReceiptItem) => {
    const exists = items.some((i) => i.id === item.id);
    setDraft({ ...draft, items: exists ? items.map((i) => (i.id === item.id ? item : i)) : [...items, item] });
    setEditing(null);
  };

  const deleteItem = (id: string) => {
    setDraft({ ...draft, items: items.filter((i) => i.id !== id) });
    setEditing(null);
  };

  const updateInfo = (info: ReceiptInfo) => {
    setDraft({ ...draft, ...info });
    setEditingInfo(false);
  };

  return (
    <SafeAreaView style={styles.container} edges={['top', 'bottom']}>
      <NavHeader
        title={isEdit ? '修改小票' : '确认识别结果'}
        onBack={back}
        right={
          !isEdit ? (
            <Pressable onPress={() => router.replace('/scan')} style={styles.retake} accessibilityRole="button">
              <Text style={{ fontSize: 15, color: palette.secondary }}>重拍</Text>
            </Pressable>
          ) : null
        }
      />

      <ScrollView contentContainerStyle={{ paddingHorizontal: 20, paddingBottom: 24, gap: 16 }}>
        <Pressable onPress={() => setEditingInfo(true)} style={styles.info} accessibilityRole="button" accessibilityHint="修改小票信息">
          <View style={styles.thumb}>
            {draft.imageUri ? (
              <Image source={{ uri: resolveImage(draft.imageUri) ?? undefined }} style={StyleSheet.absoluteFill} resizeMode="cover" />
            ) : (
              <>
                {Array.from({ length: 7 }, (_, i) => (
                  <View key={i} style={[styles.thumbLine, { top: 14 + i * 12 }]} />
                ))}
                <Text style={styles.thumbText}>小票图片</Text>
              </>
            )}
          </View>
          <View style={{ flex: 1, gap: 6, justifyContent: 'center' }}>
            <View style={{ flexDirection: 'row', alignItems: 'center', gap: 6 }}>
              <Text style={[styles.store, !draft.store ? { color: palette.muted } : null]} numberOfLines={1}>
                {draft.store || '点这里填写店铺'}
              </Text>
              <Icon name="edit-2" size={14} color={palette.muted} />
            </View>
            <Text style={styles.meta}>
              {fmt.full(new Date(draft.date))} · {draft.paymentMethod}
            </Text>
            {items.length > 0 && draft.printedTotal > 0 ? (
              matches ? (
                <Tag text="合计与小票一致" kind="success" icon="check" />
              ) : (
                <Tag text={`小票合计 ${yen(draft.printedTotal)}，相差 ${yen(Math.abs(draft.printedTotal - total))}`} icon="alert-circle" />
              )
            ) : null}
          </View>
        </Pressable>

        {!sameMonth(new Date(draft.date), new Date()) ? (
          <View style={styles.notice}>
            <Icon name="calendar" size={15} color={palette.warning} />
            <Text style={{ color: palette.warning, fontSize: 13, flex: 1 }}>
              这是 {fmt.yearMonth(new Date(draft.date))} 的小票，会记在那个月，不算进本月支出。日期不对的话点上面修改。
            </Text>
          </View>
        ) : null}

        <Card style={{ paddingVertical: 4 }}>
          {items.length === 0 ? (
            <View style={{ paddingVertical: 20, gap: 6, alignItems: 'center' }}>
              <Text style={{ color: palette.text, fontSize: 15, fontWeight: '600' }}>还没有商品</Text>
              <Text style={{ color: palette.secondary, fontSize: 13, textAlign: 'center' }}>
                点下面的「添加商品」，一件一件记下来
              </Text>
            </View>
          ) : null}
          {shown.map((item) => (
            <ItemRow key={item.id} item={item} onPress={() => setEditing(item)} />
          ))}
          {rest.length > 0 ? (
            <Pressable onPress={() => setExpanded(true)} style={styles.itemRow} accessibilityRole="button">
              <View style={{ flex: 1, gap: 4 }}>
                <Text style={styles.itemName}>…其他 {rest.length} 件</Text>
                <Text style={styles.itemSub}>展开查看全部 · {itemsCount(rest)} 件</Text>
              </View>
              <Mono size={15} weight="bold">
                {yen(itemsTotal(rest))}
              </Mono>
            </Pressable>
          ) : null}
          <Pressable onPress={() => setEditing('new')} style={styles.addRow} accessibilityRole="button">
            <Icon name="plus" size={16} color={accent} />
            <Text style={{ color: accent, fontSize: 14, fontWeight: '500' }}>添加商品</Text>
          </Pressable>
          <View style={[styles.itemRow, styles.totalRow]}>
            <Text style={styles.totalLabel}>合计（{itemsCount(items)} 件）</Text>
            <Mono size={16} weight="bold">
              {yen(total)}
            </Mono>
          </View>
        </Card>

        {uncertain > 0 ? (
          <View style={styles.notice}>
            <Icon name="alert-circle" size={15} color={palette.warning} />
            <Text style={{ color: palette.warning, fontSize: 13 }}>有 {uncertain} 项识别不确定，点一下就能修改</Text>
          </View>
        ) : null}
      </ScrollView>

      <View style={styles.bottom}>
        <SecondaryButton title={isEdit ? '取消' : '稍后再改'} style={{ flex: 1 }} onPress={isEdit ? close : () => save(false)} />
        <PrimaryButton title="保存这张小票" style={{ flex: 2 }} onPress={() => save(true)} disabled={items.length === 0} />
      </View>

      <ItemEditor
        key={`item-${editing === null ? 'closed' : editing === 'new' ? 'new' : editing.id}`}
        item={editing}
        onSave={updateItem}
        onDelete={deleteItem}
        onClose={() => setEditing(null)}
      />
      {dupes ? (
        <DuplicateDialog
          key={dupes.key}
          visible
          incoming={draft}
          candidates={dupes.candidates}
          onMerge={(targetId, store) => save(dupes.confirmed, { mergeInto: targetId, store })}
          onKeepBoth={() => save(dupes.confirmed, { notDuplicateOf: dupes.candidates.map((c) => c.id) })}
          onCancel={() => setDupes(null)}
        />
      ) : null}
      <ReceiptInfoEditor
        key={`info-${editingInfo ? 'open' : 'closed'}`}
        visible={editingInfo}
        info={draft}
        onSave={updateInfo}
        onClose={() => setEditingInfo(false)}
      />
    </SafeAreaView>
  );
}

function ItemRow({ item, onPress }: { item: ReceiptItem; onPress: () => void }) {
  const { palette, pixel } = useTheme();
  const styles = useStyles();
  const unsure = isUncertain(item);
  return (
    <Pressable
      onPress={onPress}
      accessibilityRole="button"
      style={({ pressed }) => [styles.itemRow, unsure ? styles.unsure : null, { opacity: pressed ? 0.7 : 1 }]}
    >
      {pixel ? <CategoryPixelIcon category={item.category} size={24} /> : null}
      <View style={{ flex: 1, gap: 4 }}>
        <Text style={styles.itemName} numberOfLines={1}>
          {item.originalName}
          {item.quantity > 1 ? ` ×${item.quantity}` : ''}
        </Text>
        <Text style={[styles.itemSub, unsure ? { color: palette.warning } : null]} numberOfLines={1}>
          {item.translatedName} · {unsure ? '不确定，点击修改' : item.category}
        </Text>
      </View>
      <Mono size={15} weight="bold">
        {yen(item.price)}
      </Mono>
    </Pressable>
  );
}

const useStyles = makeStyles(({ palette }) => ({
  container: { flex: 1, backgroundColor: palette.background },
  retake: { minWidth: 44, minHeight: 44, alignItems: 'flex-end', justifyContent: 'center' },
  info: { flexDirection: 'row', gap: 14 },
  thumb: {
    width: 84,
    height: 110,
    borderRadius: 12,
    backgroundColor: palette.card,
    borderWidth: 1,
    borderColor: palette.divider,
    overflow: 'hidden',
    alignItems: 'center',
    justifyContent: 'flex-end',
    paddingBottom: 6,
  },
  thumbLine: { position: 'absolute', left: 0, right: 0, height: 1, backgroundColor: palette.divider },
  thumbText: { fontSize: 10, color: palette.secondary },
  store: { fontSize: 19, fontWeight: '700', color: palette.text, flexShrink: 1 },
  meta: { fontSize: 13, color: palette.secondary },
  itemRow: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 12,
    minHeight: 60,
    paddingVertical: 10,
    paddingHorizontal: 16,
    marginHorizontal: -16,
    borderBottomWidth: StyleSheet.hairlineWidth,
    borderBottomColor: palette.divider,
  },
  unsure: { backgroundColor: palette.warningBg },
  itemName: { fontSize: 15, color: palette.text },
  itemSub: { fontSize: 12, color: palette.secondary },
  addRow: {
    flexDirection: 'row',
    alignItems: 'center',
    justifyContent: 'center',
    gap: 6,
    minHeight: 48,
    borderBottomWidth: StyleSheet.hairlineWidth,
    borderBottomColor: palette.divider,
  },
  totalRow: { borderBottomWidth: 0 },
  totalLabel: { flex: 1, fontSize: 16, fontWeight: '700', color: palette.text },
  notice: { flexDirection: 'row', alignItems: 'center', gap: 6 },
  bottom: { flexDirection: 'row', gap: 12, paddingHorizontal: 20, paddingTop: 8, paddingBottom: 8 },
}));
