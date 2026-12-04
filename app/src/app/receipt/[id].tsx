import { router, useLocalSearchParams } from 'expo-router';
import { Image, ScrollView, StyleSheet, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { Card, EmptyText, Mono, NavHeader, PrimaryButton, SecondaryButton, Tag, TextLink } from '@/components/ui';
import { showDialog } from '@/lib/dialog';
import { fmt, yen } from '@/lib/format';
import { resolveImage } from '@/lib/images';
import { goBack } from '@/lib/nav';
import { receiptTotal } from '@/lib/stats';
import { useStore } from '@/lib/store';
import { makeStyles, useTheme } from '@/lib/useTheme';
import { CategoryPixelIcon } from '@/components/PixelIcon';
import { isUncertain, itemsCount, totalMatches } from '@/lib/types';

/** 一张小票的详情：可以修改或删除。 */
export default function ReceiptDetail() {
  const { id } = useLocalSearchParams<{ id: string }>();
  const { receipts, deleteReceipt, setDraft, undoMerge } = useStore();
  const { palette, pixel } = useTheme();
  const styles = useStyles();
  const receipt = receipts.find((r) => r.id === id);

  if (!receipt) {
    return (
      <SafeAreaView style={styles.container}>
        <NavHeader title="小票" onBack={goBack} />
        <View style={{ padding: 20 }}>
          <EmptyText>这张小票已经删除了</EmptyText>
        </View>
      </SafeAreaView>
    );
  }

  const edit = () => {
    const { isConfirmed: _ignored, ...rest } = receipt;
    setDraft(rest);
    router.push('/confirm');
  };

  const remove = () =>
    showDialog('删除这张小票？', '删除后不能恢复', [
      { text: '取消', style: 'cancel' },
      {
        text: '删除',
        style: 'destructive',
        onPress: () => {
          deleteReceipt(receipt.id);
          goBack();
        },
      },
    ]);

  const undo = () =>
    showDialog('撤销合并？', '会恢复合并前的记录，以后不会再把它们当成重复提醒。', [
      { text: '取消', style: 'cancel' },
      { text: '撤销合并', onPress: () => undoMerge(receipt.id) },
    ]);

  const uncertain = receipt.items.filter(isUncertain).length;

  return (
    <SafeAreaView style={styles.container} edges={['top', 'bottom']}>
      <NavHeader title={receipt.store} onBack={goBack} />
      <ScrollView contentContainerStyle={{ paddingHorizontal: 20, paddingBottom: 24, gap: 16 }}>
        <View style={{ gap: 6 }}>
          <Text style={styles.meta}>
            {fmt.fullSec(new Date(receipt.date))} · {receipt.paymentMethod}
          </Text>
          <View style={{ flexDirection: 'row', gap: 8, flexWrap: 'wrap' }}>
            {receipt.mergeBackup ? <Tag text="已合并" kind="success" icon="git-merge" /> : null}
            {totalMatches(receipt) && receipt.printedTotal > 0 ? <Tag text="合计与小票一致" kind="success" icon="check" /> : null}
            {!totalMatches(receipt) ? <Tag text={`小票合计 ${yen(receipt.printedTotal)}`} icon="alert-circle" /> : null}
            {!receipt.isConfirmed || uncertain > 0 ? <Tag text={uncertain > 0 ? `${uncertain} 项待确认` : '待确认'} /> : null}
          </View>
        </View>

        {receipt.imageUri ? (
          <Image source={{ uri: resolveImage(receipt.imageUri) ?? undefined }} style={styles.image} resizeMode="contain" />
        ) : null}

        <Card style={{ paddingVertical: 4 }}>
          {receipt.items.map((item) => {
            const unsure = isUncertain(item);
            return (
              <View key={item.id} style={[styles.row, unsure ? { backgroundColor: palette.warningBg } : null]}>
                {pixel ? <CategoryPixelIcon category={item.category} size={24} /> : null}
                <View style={{ flex: 1, gap: 4 }}>
                  <Text style={styles.name} numberOfLines={1}>
                    {item.originalName}
                    {item.quantity > 1 ? ` ×${item.quantity}` : ''}
                  </Text>
                  <Text style={[styles.sub, unsure ? { color: palette.warning } : null]} numberOfLines={1}>
                    {item.translatedName} · {item.category}
                  </Text>
                </View>
                <Mono size={15} weight="bold">
                  {yen(item.price)}
                </Mono>
              </View>
            );
          })}
          <View style={[styles.row, { borderBottomWidth: 0 }]}>
            <Text style={[styles.name, { flex: 1, fontWeight: '700', fontSize: 16 }]}>合计（{itemsCount(receipt.items)} 件）</Text>
            <Mono size={16} weight="bold">
              {yen(receiptTotal(receipt))}
            </Mono>
          </View>
        </Card>

        {receipt.mergeBackup ? (
          <Card style={{ gap: 6 }}>
            <Text style={styles.name}>这张小票是合并来的</Text>
            <Text style={styles.sub}>
              {fmt.full(new Date(receipt.mergeBackup.at))} 合并。合并前是「{receipt.mergeBackup.previous.store}」
              {yen(receiptTotal(receipt.mergeBackup.previous))}
              {receipt.mergeBackup.removed.length ? `，另外删掉了 ${receipt.mergeBackup.removed.length} 张重复的` : ''}。
            </Text>
            <TextLink title="撤销合并，恢复原来的记录" onPress={undo} />
          </Card>
        ) : null}
      </ScrollView>
      <View style={styles.bottom}>
        <SecondaryButton title="删除" icon="trash-2" style={{ flex: 1 }} onPress={remove} />
        <PrimaryButton title="修改" icon="edit-2" style={{ flex: 2 }} onPress={edit} />
      </View>
    </SafeAreaView>
  );
}

const useStyles = makeStyles(({ palette }) => ({
  container: { flex: 1, backgroundColor: palette.background },
  meta: { fontSize: 13, color: palette.secondary },
  image: { width: '100%', height: 320, borderRadius: 14, backgroundColor: palette.card },
  row: {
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
  name: { fontSize: 15, color: palette.text },
  sub: { fontSize: 12, color: palette.secondary },
  bottom: { flexDirection: 'row', gap: 12, paddingHorizontal: 20, paddingTop: 8, paddingBottom: 8 },
}));
