import * as ImagePicker from 'expo-image-picker';
import { router, useLocalSearchParams } from 'expo-router';
import { useEffect, useRef, useState } from 'react';
import { Keyboard, KeyboardAvoidingView, Platform, ScrollView,Text, TextInput, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { LoadingCat } from '@/components/LoadingCat';
import { NavHeader, PrimaryButton, TextLink } from '@/components/ui';
import { currencyName } from '@/lib/currency';
import { fetchRate } from '@/lib/exchangeRate';
import { goBack } from '@/lib/nav';
import { visionAvailable } from '@/lib/receiptVision';
import { ocrAvailable, readText } from '@/lib/screenOcr';
import { recognizeScreenshots } from '@/lib/screenshotVision';
import { removeShot } from '@/lib/shots';
import { shrinkImage } from '@/lib/shrinkImage';
import { useStore } from '@/lib/store';
import { makeStyles, useTheme } from '@/lib/useTheme';

const MAX_SHOTS = 8;

type Asset = { uri: string; width: number; height: number };

/**
 * 上传截图：订单、支付账单、小票截图都行，识别后进入确认页。
 * 带 `shot` 参数时（快捷指令传进来的截图）直接开始识别。
 */
export default function ScreenshotsScreen() {
  const { setDraft, settings } = useStore();
  const { palette } = useTheme();
  const styles = useStyles();
  const { shot } = useLocalSearchParams<{ shot?: string }>();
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
  const showRate = settings.currency !== 'CNY';

  const pick = async () => {
    const result = await ImagePicker.launchImageLibraryAsync({
      mediaTypes: ['images'],
      allowsMultipleSelection: true,
      orderedSelection: true,
      selectionLimit: MAX_SHOTS,
      quality: 0.9,
    });
    if (result.canceled || !result.assets.length) return;
    await recognize(result.assets.slice(0, MAX_SHOTS), edited.current ? cnyRate : 0);
  };

  const recognize = async (assets: Asset[], manualRate: number) => {
    setError(null);
    setBusy(true);
    try {
      const images = [];
      const texts: string[] = [];
      for (const asset of assets) {
        // OCR 用原图，缩小后的图只用来预览和保存。
        if (ocrAvailable) texts.push(await readText(asset.uri, settings.currency));
        images.push(await shrinkImage(asset));
      }
      if (ocrAvailable && !texts.join('').trim()) throw new Error('截图里没识别到文字');
      const draft = await recognizeScreenshots(
        ocrAvailable ? { texts } : { images: images.map((i) => i.base64) },
        images[0].uri,
        manualRate,
      );
      // 确认页放大查看时能翻到每一张。
      setDraft({ ...draft, previewUris: images.map((i) => i.uri) });
      router.replace('/confirm');
    } catch (e) {
      setError(e instanceof Error ? e.message : '识别失败，再试一次吧');
      setBusy(false);
    }
  };

  // 快捷指令传进来的截图：识别一次。失败了停在这一页显示原因。
  const handled = useRef<string | null>(null);
  const run = useRef(recognize);
  useEffect(() => {
    run.current = recognize;
  });
  useEffect(() => {
    if (!shot || handled.current === shot) return;
    handled.current = shot;
    void run.current([{ uri: shot, width: 0, height: 0 }], 0).finally(() => removeShot(shot));
  }, [shot]);

  return (
    <SafeAreaView style={styles.container} edges={['top', 'bottom']}>
      <NavHeader title="上传截图"backIcon="x" onBack={goBack} />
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
              订单、支付账单、小票截图都可以，最多 {MAX_SHOTS} 张，按从上到下的顺序选。重叠的商品会标出来让你删。
            </Text>
            <Text style={styles.hint}>
              {ocrAvailable ? '文字在手机上识别，只把文字发给模型。' : '这个版本没有本地文字识别，会把图片发给模型。'}
            </Text>
            {ocrAvailable ? (
              <Text style={styles.hint}>
                背面双击记账：在「快捷指令」里新建「截屏」+「识别截图记账」，再到 设置 → 辅助功能 → 触控 → 轻点背面 → 轻点两下 里选它。
              </Text>
            ) : null}
            {!visionAvailable ? <Text style={styles.warn}>还没配置 Claude API Key，暂时不能识别截图</Text> : null}
            {error ? <Text style={styles.warn}>{error}</Text> : null}
          </>
        )}
      </ScrollView>
      {busy ? null : (
        <View style={styles.actions}>
          <PrimaryButton title="上传截图" icon="image" onPress={pick} disabled={!visionAvailable} />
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
