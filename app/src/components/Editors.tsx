import { useState } from 'react';
import {
  KeyboardAvoidingView,
  Modal,
  Platform,
  Pressable,
  ScrollView,
  Text,
  TextInput,
  View,
} from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { fmt } from '@/lib/format';
import { makeStyles, useTheme } from '@/lib/useTheme';
import { translate } from '@/lib/translator';
import {
  CATEGORIES,
  INCOME_CATEGORIES,
  newId,
  type Category,
  type Income,
  type IncomeCategory,
  type ReceiptItem,
} from '@/lib/types';
import { PrimaryButton, SecondaryButton } from './ui';

/** 从底部弹出的面板。 */
export function Sheet({ visible, title, onClose, children }: { visible: boolean; title: string; onClose: () => void; children: React.ReactNode }) {
  const insets = useSafeAreaInsets();
  const styles = useStyles();
  return (
    <Modal visible={visible} transparent animationType="slide" onRequestClose={onClose}>
      <KeyboardAvoidingView style={{ flex: 1 }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
        <Pressable style={styles.backdrop} onPress={onClose} accessibilityLabel="关闭" />
        <View style={[styles.sheet, { paddingBottom: Math.max(insets.bottom, 16) }]}>
          <View style={styles.grabber} />
          <Text style={styles.sheetTitle}>{title}</Text>
          <ScrollView keyboardShouldPersistTaps="handled" contentContainerStyle={{ gap: 14 }}>
            {children}
          </ScrollView>
        </View>
      </KeyboardAvoidingView>
    </Modal>
  );
}

function Field({
  label,
  value,
  onChangeText,
  placeholder,
  numeric,
}: {
  label: string;
  value: string;
  onChangeText: (s: string) => void;
  placeholder?: string;
  numeric?: boolean;
}) {
  const { palette, mono } = useTheme();
  const styles = useStyles();
  return (
    <View style={{ gap: 6 }}>
      <Text style={styles.label}>{label}</Text>
      <TextInput
        value={value}
        onChangeText={onChangeText}
        placeholder={placeholder}
        placeholderTextColor={palette.muted}
        keyboardType={numeric ? 'number-pad' : 'default'}
        style={[styles.input, numeric ? { fontFamily: mono.regular } : null]}
      />
    </View>
  );
}

function Chips<T extends string>({ options, value, onChange }: { options: readonly T[]; value: T; onChange: (v: T) => void }) {
  const { accent, palette } = useTheme();
  const styles = useStyles();
  return (
    <View style={styles.chips}>
      {options.map((o) => {
        const active = o === value;
        return (
          <Pressable
            key={o}
            onPress={() => onChange(o)}
            style={[styles.chip, active ? { backgroundColor: accent, borderColor: accent } : null]}
            accessibilityRole="button"
            accessibilityState={{ selected: active }}
          >
            <Text style={{ color: active ? palette.onAccent : palette.text, fontSize: 14 }}>{o}</Text>
          </Pressable>
        );
      })}
    </View>
  );
}

const toInt = (s: string) => {
  const n = parseInt(s.replace(/[^\d]/g, ''), 10);
  return Number.isFinite(n) ? n : 0;
};

/** 修改 / 添加一件商品。 */
export function ItemEditor({
  item,
  onSave,
  onDelete,
  onClose,
}: {
  item: ReceiptItem | 'new' | null;
  onSave: (i: ReceiptItem) => void;
  onDelete: (id: string) => void;
  onClose: () => void;
}) {
  const styles = useStyles();
  // 调用方用 key 区分正在编辑的商品，所以这里只在挂载时读取初始值。
  const existing = item && item !== 'new' ? item : null;
  const [jp, setJp] = useState(existing?.originalName ?? '');
  const [zh, setZh] = useState(existing?.translatedName.replace(/[?？]$/, '') ?? '');
  const [category, setCategory] = useState<Category>(existing?.category ?? '其他');
  const [price, setPrice] = useState(existing ? String(existing.price) : '');
  const [quantity, setQuantity] = useState(existing ? String(existing.quantity) : '1');

  // 输入日文名时自动补中文和分类。
  const onJp = (s: string) => {
    setJp(s);
    const tr = translate(s);
    if (tr.confident) {
      if (!zh || zh === translate(jp).zh) setZh(tr.zh);
      setCategory(tr.category);
    }
  };

  const save = () => {
    const name = jp.trim() || zh.trim();
    if (!name) return;
    onSave({
      id: existing?.id ?? newId(),
      originalName: name,
      translatedName: zh.trim() || name,
      category,
      price: toInt(price),
      quantity: Math.max(1, toInt(quantity)),
      confidence: 1,
      productId: null,
    });
  };

  return (
    <Sheet visible={item !== null} title={existing ? '修改商品' : '添加商品'} onClose={onClose}>
      <Field label="小票上的名字（日文）" value={jp} onChangeText={onJp} placeholder="例如 卵 10個入" />
      <Field label="中文" value={zh} onChangeText={setZh} placeholder="例如 鸡蛋 10个装" />
      <View style={{ flexDirection: 'row', gap: 12 }}>
        <View style={{ flex: 2 }}>
          <Field label="金额（日元）" value={price} onChangeText={setPrice} placeholder="0" numeric />
        </View>
        <View style={{ flex: 1 }}>
          <Field label="数量" value={quantity} onChangeText={setQuantity} numeric />
        </View>
      </View>
      <View style={{ gap: 6 }}>
        <Text style={styles.label}>分类</Text>
        <Chips options={CATEGORIES} value={category} onChange={setCategory} />
      </View>
      <View style={{ flexDirection: 'row', gap: 12, marginTop: 4 }}>
        {existing ? (
          <SecondaryButton title="删除" icon="trash-2" style={{ flex: 1 }} onPress={() => onDelete(existing.id)} />
        ) : (
          <SecondaryButton title="取消" style={{ flex: 1 }} onPress={onClose} />
        )}
        <PrimaryButton title="确定" style={{ flex: 2 }} onPress={save} disabled={!(jp.trim() || zh.trim())} />
      </View>
    </Sheet>
  );
}

export interface ReceiptInfo {
  store: string;
  date: string;
  paymentMethod: string;
  printedTotal: number;
}

const PAYMENTS = ['现金', '信用卡', 'PayPay', '交通卡', '电子钱包'] as const;

function parseDate(s: string): Date | null {
  const m = s.match(/(\d{4})\D+(\d{1,2})\D+(\d{1,2})(?:\D+(\d{1,2}):(\d{2})(?::(\d{2}))?)?/);
  if (!m) return null;
  const d = new Date(+m[1], +m[2] - 1, +m[3], m[4] ? +m[4] : 12, m[5] ? +m[5] : 0, m[6] ? +m[6] : 0);
  return Number.isNaN(d.getTime()) || d.getMonth() !== +m[2] - 1 ? null : d;
}

/** 修改店铺、日期、支付方式和小票合计。 */
export function ReceiptInfoEditor({
  visible,
  info,
  onSave,
  onClose,
}: {
  visible: boolean;
  info: ReceiptInfo;
  onSave: (i: ReceiptInfo) => void;
  onClose: () => void;
}) {
  const { palette } = useTheme();
  const styles = useStyles();
  // 调用方每次打开时换 key，这里只在挂载时读取初始值。
  const [store, setStore] = useState(info.store);
  const [date, setDate] = useState(fmt.fullSec(new Date(info.date)));
  const [payment, setPayment] = useState(info.paymentMethod);
  const [total, setTotal] = useState(info.printedTotal ? String(info.printedTotal) : '');

  const parsed = parseDate(date);
  const payments: readonly string[] = PAYMENTS.includes(payment as (typeof PAYMENTS)[number])
    ? PAYMENTS
    : [...PAYMENTS, payment];

  return (
    <Sheet visible={visible} title="小票信息" onClose={onClose}>
      <Field label="店铺" value={store} onChangeText={setStore} placeholder="例如 業務スーパー" />
      <Field label="结账时间（2026/12/01 18:42:05）" value={date} onChangeText={setDate} />
      {!parsed ? <Text style={{ color: palette.warning, fontSize: 12 }}>日期格式不对</Text> : null}
      <View style={{ gap: 6 }}>
        <Text style={styles.label}>支付方式</Text>
        <Chips options={payments} value={payment} onChange={setPayment} />
      </View>
      <Field label="小票上印的合计（不填就不核对）" value={total} onChangeText={setTotal} numeric placeholder="0" />
      <View style={{ flexDirection: 'row', gap: 12, marginTop: 4 }}>
        <SecondaryButton title="取消" style={{ flex: 1 }} onPress={onClose} />
        <PrimaryButton
          title="确定"
          style={{ flex: 2 }}
          disabled={!parsed}
          onPress={() =>
            parsed && onSave({ store: store.trim(), date: parsed.toISOString(), paymentMethod: payment, printedTotal: toInt(total) })
          }
        />
      </View>
    </Sheet>
  );
}

/** 记一笔收入 / 修改收入。item 为 'new' 时新建，defaultDate 是新建时的日期。 */
export function IncomeEditor({
  income,
  defaultDate,
  onSave,
  onDelete,
  onClose,
}: {
  income: Income | 'new' | null;
  defaultDate?: Date;
  onSave: (i: Income) => void;
  onDelete: (id: string) => void;
  onClose: () => void;
}) {
  const { palette } = useTheme();
  const styles = useStyles();
  // 调用方用 key 区分，这里只在挂载时读取初始值。
  const existing = income && income !== 'new' ? income : null;
  const [amount, setAmount] = useState(existing ? String(existing.amount) : '');
  const [date, setDate] = useState(fmt.date(existing ? new Date(existing.date) : (defaultDate ?? new Date())));
  const [category, setCategory] = useState<IncomeCategory>(existing?.category ?? '工资');
  const [note, setNote] = useState(existing?.note ?? '');

  const parsed = parseDate(date);
  const value = toInt(amount);

  const save = () => {
    if (!parsed || value <= 0) return;
    // 只填日期时，时间用 12:00，避免时区让它跑到前一天。
    onSave({ id: existing?.id ?? newId(), amount: value, date: parsed.toISOString(), category, note: note.trim() });
  };

  return (
    <Sheet visible={income !== null} title={existing ? '修改收入' : '记一笔收入'} onClose={onClose}>
      <Field label="金额（日元）" value={amount} onChangeText={setAmount} placeholder="例如 250000" numeric />
      <Field label="日期（2026/12/25）" value={date} onChangeText={setDate} />
      {!parsed ? <Text style={{ color: palette.warning, fontSize: 12 }}>日期格式不对</Text> : null}
      <View style={{ gap: 6 }}>
        <Text style={styles.label}>类别</Text>
        <Chips options={INCOME_CATEGORIES} value={category} onChange={setCategory} />
      </View>
      <Field label="备注（可以不填）" value={note} onChangeText={setNote} placeholder="例如 12月工资" />
      <View style={{ flexDirection: 'row', gap: 12, marginTop: 4 }}>
        {existing ? (
          <SecondaryButton title="删除" icon="trash-2" style={{ flex: 1 }} onPress={() => onDelete(existing.id)} />
        ) : (
          <SecondaryButton title="取消" style={{ flex: 1 }} onPress={onClose} />
        )}
        <PrimaryButton title="确定" style={{ flex: 2 }} onPress={save} disabled={!parsed || value <= 0} />
      </View>
    </Sheet>
  );
}

const useStyles = makeStyles(({ palette, accent, pixel }) => ({
  backdrop: { flex: 1, backgroundColor: palette.backdrop },
  sheet: {
    backgroundColor: palette.background,
    ...(pixel ? { borderTopWidth: 1.5, borderColor: accent, shadowColor: accent, shadowOpacity: 0.5, shadowRadius: 14 } : null),
    borderTopLeftRadius: 20,
    borderTopRightRadius: 20,
    paddingHorizontal: 20,
    paddingTop: 8,
    maxHeight: '85%',
  },
  grabber: { alignSelf: 'center', width: 36, height: 5, borderRadius: 3, backgroundColor: palette.divider, marginBottom: 12 },
  sheetTitle: { fontSize: 17, fontWeight: '700', color: palette.text, marginBottom: 14 },
  label: { fontSize: 13, color: palette.secondary },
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
}));
