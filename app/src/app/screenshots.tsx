import * as ImagePicker from 'expo-image-picker';
import { router } from 'expo-router';
import { useEffect, useRef, useState } from 'react';
import { Keyboard, KeyboardAvoidingView, Platform, Pressable, ScrollView, Text, TextInput, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { LoadingCat } from '@/components/LoadingCat';
import { NavHeader, PrimaryButton, TextLink } from '@/components/ui';
import { currencyName } from '@/lib/currency';
import { fetchRate } from '@/lib/exchangeRate';
import { goBack } from '@/lib/nav';
import { visionAvailable } from '@/lib/receiptVision';
import { recognizeOrderScreenshots, type Shop } from '@/lib/screenshotVision';
import { shrinkImage } from '@/lib/shrinkImage';
import { useStore } from '@/lib/store';
import { makeStyles, useTheme } from '@/lib/useTheme';

const SHOPS: readonly Shop[] = ['淘宝', '亚马逊'];
const MAX_SHOTS = 8;

/** 导入网购订单截图：可以一次选多张，识别后进入确认页。 */
export default function ScreenshotsScreen() {
  const { accent, setDraft, settings } = useStore();
  const { palette } = useTheme();
  const styles = useStyles();
  const [shop, setShop] = useState<Shop>('淘宝');
  const [rate, setRate] = useState('');
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  // 数字键盘没有收起键，输入时在旁边给一个「完成」。
  const [typing, setTyping] = useState(false);

  // 默认显示最新汇率；没改的话识别时按下单当天的汇率，改过就用填的。
  const edited = useRef(false);
  const [live, setLive] = useState<number | null>(null);
  useEffect(() => {
    if (settings.currency === 'CNY') return;
    fetchRate('CNY', settings.currency).then((r) => {
      if (r === null || edited.current) return;
      setRate(String(r));
      setLive(r);
    });
  }, [settings.currency]);

  const cnyRate = Number(rate.replace(',', '.')) || 0;
  const showRate = shop === '淘宝' && settings.currency !== 'CNY';

  const pick = async () => {
    const result = await ImagePicker.launchImageLibraryAsync({
      mediaTypes: ['images'],
      allowsMultipleSelection: true,
      orderedSelection: true,
      selectionLimit: MAX_SHOTS,
      quality: 0.9,
    });
    if (result.canceled || !result.assets.length) return;
    setError(null);
    setBusy(true);
    try {
      const images = [];
      for (const asset of result.assets.slice(0, MAX_SHOTS)) images.push(await shrinkImage(asset));
      const draft = await recognizeOrderScreenshots(
        shop,
        images.map((i) => i.base64),
        images[0].uri,
        edited.current ? cnyRate : 0,
      );
      // 确认页放大查看时能翻到每一张。
      setDraft({ ...draft, previewUris: images.map((i) => i.uri) });
      router.replace('/confirm');
    } catch (e) {
      setError(e instanceof Error ? e.message : '识别失败，再试一次吧');
      setBusy(false);
    }
  };

  return (
    <SafeAreaView style={styles.container} edges={['top', 'bottom']}>
      <NavHeader title="导入网购截图" backIcon="x" onBack={goBack} />
      <KeyboardAvoidingView style={{ flex: 1 }} behavior={Platform.OS === 'ios' ? 'padding' : undefined}>
      {/* 点空白处或往下拖，键盘就收起来。 */}
      <ScrollView
        contentContainerStyle={styles.center}
        keyboardShouldPersistTaps="handled"
        keyboardDismissMode="on-drag"
        alwaysBounceVertical>
        {busy ? (
          <LoadingCat done={false} />
        ) : (
          <>
            <View style={styles.row}>
              {SHOPS.map((s) => (
                <Pressable
                  key={s}
                  onPress={() => setShop(s)}
                  accessibilityRole="button"
                  accessibilityState={{ selected: s === shop }}
                  style={[styles.chip, s === shop ? { backgroundColor: accent, borderColor: accent } : null]}
                >
                  <Text style={{ color: s === shop ? palette.onAccent : palette.text, fontSize: 15 }}>{s}</Text>
                </Pressable>
              ))}
            </View>
            {showRate ? (
              <View style={styles.row}>
                <Text style={styles.hint}>1 元人民币 =</Text>
                <TextInput
                  value={rate}
                  onChangeText={(s) => {
                    edited.current = true;
                    setLive(null);
                    setRate(s);
                  }}
                  keyboardType="decimal-pad"
                  placeholder="汇率"
                  placeholderTextColor={palette.muted}
                  style={styles.input}
                  accessibilityLabel="人民币汇率"
                  onFocus={() => setTyping(true)}
                  onBlur={() => setTyping(false)}
                />
                <Text style={styles.hint}>{currencyName(settings.currency)}</Text>
                {typing ? <TextLink title="完成" onPress={Keyboard.dismiss} /> : null}
              </View>
            ) : null}
            {showRate && live ? <Text style={styles.hint}>这是最新汇率。不改的话按下单当天的汇率换算</Text> : null}
            <Text style={styles.hint}>
              按从上到下的顺序选择截图，最多 {MAX_SHOTS} 张。截图之间有重叠没关系，重复的商品会标出来让你删。
            </Text>
            {!visionAvailable ? <Text style={styles.warn}>还没配置 Claude API Key，暂时不能识别截图</Text> : null}
            {error ? <Text style={styles.warn}>{error}</Text> : null}
          </>
        )}
      </ScrollView>
      {busy ? null : (
        <View style={styles.actions}>
          <PrimaryButton title="选择截图" icon="image" onPress={pick} disabled={!visionAvailable} />
        </View>
      )}
      </KeyboardAvoidingView>
    </SafeAreaView>
  );
}

const useStyles = makeStyles(({ palette }) => ({
  container: { flex: 1, backgroundColor: palette.background },
  center: { flexGrow: 1,alignItems: 'center', justifyContent: 'center', gap: 20, paddingHorizontal: 32 },
  row: { flexDirection: 'row', alignItems: 'center', gap: 10 },
  chip: {
    minHeight: 44,
    paddingHorizontal: 24,
    borderRadius: 22,
    borderWidth: 1,
    borderColor: palette.divider,
    backgroundColor: palette.card,
    justifyContent: 'center',
  },
  input: {
    minWidth: 90,
    minHeight: 44,
    borderRadius: 12,
    borderWidth: 1,
    borderColor: palette.divider,
    backgroundColor: palette.card,
    paddingHorizontal: 12,
    fontSize: 16,
    color: palette.text,
    textAlign: 'center',
  },
  hint: { fontSize: 14, color: palette.secondary, textAlign: 'center' },
  warn: { fontSize: 13, color: palette.warning, textAlign: 'center' },
  actions: { paddingHorizontal: 20, paddingBottom: 8 },
}));
