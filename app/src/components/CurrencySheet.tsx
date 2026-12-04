import { useEffect, useRef, useState } from 'react';
import { Pressable, Text, TextInput, View } from 'react-native';
import { CURRENCIES, homeCurrency, type CurrencyCode } from '@/lib/currency';
import { fetchRate } from '@/lib/exchangeRate';
import { useTheme } from '@/lib/useTheme';
import { Sheet } from './Editors';
import { PrimaryButton } from './ui';

/** 确认页：改小票的原币种和汇率（识别错了的时候用）。打开时才挂载。 */
export function CurrencySheet({
  code,
  rate,
  date,
  onSave,
  onClose,
}: {
  code: string;
  rate: number;
  date: string;
  onSave: (code: string, rate: number) => void;
  onClose: () => void;
}) {
  const { palette, accent } = useTheme();
  const [picked, setPicked] = useState(code);
  const [text, setText] = useState(String(rate));
  const latest = useRef(code);

  useEffect(() => {
    latest.current = picked;
    if (picked === code) return;
    fetchRate(picked, homeCurrency(), date).then((r) => {
      if (latest.current === picked) setText(r === null ? '' : String(r));
    });
  }, [picked, code, date]);

  const pick = (next: string) => {
    if (next === picked) return;
    setPicked(next);
    setText(next === code ? String(rate) : '');
  };

  const value = picked === homeCurrency() ? 1 : Number(text.replace(',', '.')) || 0;

  return (
    <Sheet visible title="小票的币种" onClose={onClose}>
      <View style={{ flexDirection: 'row', flexWrap: 'wrap', gap: 8 }}>
        {(Object.keys(CURRENCIES) as CurrencyCode[]).map((c) => (
          <Pressable
            key={c}
            onPress={() => pick(c)}
            accessibilityRole="button"
            accessibilityState={{ selected: c === picked }}
            style={{
              minHeight: 36,
              justifyContent: 'center',
              paddingHorizontal: 12,
              borderRadius: 18,
              borderWidth: 1,
              borderColor: c === picked ? accent : palette.divider,
              backgroundColor: c === picked ? accent : palette.card,
            }}
          >
            <Text style={{ color: c === picked ? palette.onAccent : palette.text, fontSize: 14 }}>{CURRENCIES[c].name}</Text>
          </Pressable>
        ))}
      </View>
      {picked === homeCurrency() ? null : (
        <View style={{ gap: 6 }}>
          <Text style={{ color: palette.secondary, fontSize: 13 }}>
            汇率：1 外币 = 多少{CURRENCIES[homeCurrency()].name}（默认消费当天，可以改）
          </Text>
          <TextInput
            value={text}
            onChangeText={setText}
            keyboardType="decimal-pad"
            placeholder="汇率"
            placeholderTextColor={palette.muted}
            accessibilityLabel="汇率"
            style={{
              minHeight: 44,
              borderRadius: 12,
              borderWidth: 1,
              borderColor: palette.divider,
              backgroundColor: palette.card,
              paddingHorizontal: 12,
              color: palette.text,
              fontSize: 15,
            }}
          />
        </View>
      )}
      <PrimaryButton title="确定" onPress={() => onSave(picked, value)} disabled={value <= 0} />
    </Sheet>
  );
}
