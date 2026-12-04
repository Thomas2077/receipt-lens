import { useState } from 'react';
import { Pressable, Text, TextInput, View } from 'react-native';
import { fmt, yen } from '@/lib/format';
import { makeStyles, useTheme } from '@/lib/useTheme';
import { itemsCount, itemsTotal, type Receipt } from '@/lib/types';
import { Sheet } from './Editors';
import { Icon, PrimaryButton, SecondaryButton, Tag, TextLink } from './ui';

type Summary = Pick<Receipt, 'store' | 'date' | 'items'> & { mergeBackup?: Receipt['mergeBackup'] };

/** 一张小票的摘要卡片（店铺、时间、金额、件数）。 */
export function ReceiptSummary({ title, receipt, highlight }: { title: string; receipt: Summary; highlight?: boolean }) {
  const { accent } = useTheme();
  const styles = useStyles();
  return (
    <View style={[styles.summary, highlight ? { borderColor: accent } : null]}>
      <Text style={styles.summaryTitle}>{title}</Text>
      <Text style={styles.summaryStore} numberOfLines={2}>
        {receipt.store || '（没有店名）'}
      </Text>
      <Text style={styles.summaryMeta}>{fmt.fullSec(new Date(receipt.date))}</Text>
      <Text style={styles.summaryAmount}>{yen(itemsTotal(receipt.items))}</Text>
      <Text style={styles.summaryMeta}>{itemsCount(receipt.items)} 件商品</Text>
      {receipt.mergeBackup ? <Tag text="已合并" kind="success" /> : null}
    </View>
  );
}

/** 保存新小票时发现结账时间（到秒）和金额都一样的已有小票。 */
export function DuplicateDialog({
  visible,
  incoming,
  candidates,
  onMerge,
  onKeepBoth,
  onCancel,
}: {
  visible: boolean;
  incoming: Summary;
  candidates: Receipt[];
  onMerge: (targetId: string, store: string) => void;
  onKeepBoth: () => void;
  onCancel: () => void;
}) {
  const { accent, palette } = useTheme();
  const styles = useStyles();
  // 调用方每次打开都换 key，这里只在挂载时读取初始值。
  const [targetId, setTargetId] = useState(candidates[0]?.id ?? '');
  // 默认用新小票的店名（通常识别得更准），也可以改。
  const [store, setStore] = useState(incoming.store || candidates[0]?.store || '');
  const target = candidates.find((c) => c.id === targetId) ?? candidates[0];
  if (!target) return null;
  const storeOptions = [...new Set([incoming.store, ...candidates.map((c) => c.store)].filter(Boolean))];

  return (
    <Sheet visible={visible} title="发现可能重复的小票" onClose={onCancel}>
      <Text style={styles.text}>
        结账时间（精确到秒）和金额都和已有的小票一样，可能是同一张小票拍了两次。店名不一样可能只是识别错了。
      </Text>

      {candidates.length > 1 ? (
        <View style={{ gap: 8 }}>
          <Text style={styles.label}>同一秒有 {candidates.length} 张已有小票，选要合并的那张：</Text>
          {candidates.map((c) => {
            const active = c.id === target.id;
            return (
              <Pressable
                key={c.id}
                onPress={() => setTargetId(c.id)}
                style={[styles.option, active ? { borderColor: accent } : null]}
                accessibilityRole="radio"
                accessibilityState={{ selected: active }}
              >
                <Icon name={active ? 'check-circle' : 'circle'} size={18} color={active ? accent : palette.muted} />
                <Text style={{ flex: 1, fontSize: 14, color: palette.text }} numberOfLines={1}>
                  {c.store} · {itemsCount(c.items)} 件
                </Text>
                <Text style={{ fontSize: 14, color: palette.text }}>{yen(itemsTotal(c.items))}</Text>
              </Pressable>
            );
          })}
        </View>
      ) : null}

      <View style={{ flexDirection: 'row', gap: 10 }}>
        <ReceiptSummary title="已有记录" receipt={target} />
        <ReceiptSummary title="新小票" receipt={incoming} highlight />
      </View>

      <View style={{ gap: 8 }}>
        <Text style={styles.label}>合并后用哪个店名</Text>
        <View style={styles.chips}>
          {storeOptions.map((s) => {
            const active = s === store;
            return (
              <Pressable
                key={s}
                onPress={() => setStore(s)}
                style={[styles.chip, active ? { backgroundColor: accent, borderColor: accent } : null]}
                accessibilityRole="button"
                accessibilityState={{ selected: active }}
              >
                <Text style={{ color: active ? palette.onAccent : palette.text, fontSize: 14 }} numberOfLines={1}>
                  {s === incoming.store ? `新：${s}` : `旧：${s}`}
                </Text>
              </Pressable>
            );
          })}
        </View>
        <TextInput value={store} onChangeText={setStore} placeholder="店名" placeholderTextColor={palette.muted} style={styles.input} />
      </View>

      <PrimaryButton title="合并（替换旧记录）" icon="git-merge" onPress={() => onMerge(target.id, store)} />
      <SecondaryButton title="保留两张" onPress={onKeepBoth} />
      <View style={{ alignItems: 'center' }}>
        <TextLink title="取消（这张先不保存）" onPress={onCancel} />
      </View>
    </Sheet>
  );
}

const useStyles = makeStyles(({ palette }) => ({
  text: { fontSize: 14, color: palette.secondary, lineHeight: 20 },
  label: { fontSize: 13, color: palette.secondary },
  summary: {
    flex: 1,
    gap: 4,
    padding: 12,
    borderRadius: 14,
    backgroundColor: palette.card,
    borderWidth: 1.5,
    borderColor: palette.divider,
  },
  summaryTitle: { fontSize: 12, color: palette.secondary },
  summaryStore: { fontSize: 15, fontWeight: '700', color: palette.text },
  summaryMeta: { fontSize: 12, color: palette.secondary },
  summaryAmount: { fontSize: 17, fontWeight: '700', color: palette.text },
  option: {
    flexDirection: 'row',
    alignItems: 'center',
    gap: 10,
    minHeight: 44,
    paddingHorizontal: 12,
    borderRadius: 12,
    borderWidth: 1.5,
    borderColor: palette.divider,
    backgroundColor: palette.card,
  },
  chips: { flexDirection: 'row', flexWrap: 'wrap', gap: 8 },
  chip: {
    minHeight: 36,
    maxWidth: '100%',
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
