import { ImageManipulator, SaveFormat } from 'expo-image-manipulator';
import * as ImagePicker from 'expo-image-picker';
import { router } from 'expo-router';
import { useState } from 'react';
import { ActivityIndicator, Alert, Platform, Text, View } from 'react-native';
import { SafeAreaView } from 'react-native-safe-area-context';
import { Icon, NavHeader, PrimaryButton, SecondaryButton, TextLink } from '@/components/ui';
import { goBack } from '@/lib/nav';
import { recognizeReceiptImage, visionAvailable } from '@/lib/receiptVision';
import { useStore } from '@/lib/store';
import { makeStyles } from '@/lib/useTheme';
import type { DraftReceipt } from '@/lib/types';

const MAX_SIDE = 1568;

/** 拍小票：拍照或从相册选 → Claude 识别 → 进入确认页。 */
export default function ScanScreen() {
  const { accent, setDraft } = useStore();
  const styles = useStyles();
  const [busy, setBusy] = useState(false);

  const goConfirm = (draft: DraftReceipt) => {
    setDraft(draft);
    router.replace('/confirm');
  };

  const [error, setError] = useState<string | null>(null);
  const [failedUri, setFailedUri] = useState<string | null>(null);

  /** 没法自动识别时：带着照片进入确认页，手动录入商品。 */
  const manualEntry = (uri: string | null) =>
    goConfirm({ store: '', date: new Date().toISOString(), paymentMethod: '现金', imageUri: uri, printedTotal: 0, items: [] });

  const handleImage = async (asset: ImagePicker.ImagePickerAsset) => {
    setError(null);
    if (!visionAvailable) {
      manualEntry(asset.uri);
      return;
    }
    setBusy(true);
    try {
      // 缩小到长边 1568 像素（Claude 看图的推荐上限），上传更快、更省钱。
      const longSide = Math.max(asset.width, asset.height);
      const context = ImageManipulator.manipulate(asset.uri);
      if (longSide > MAX_SIDE) {
        context.resize(asset.width >= asset.height ? { width: MAX_SIDE } : { height: MAX_SIDE });
      }
      const image = await (await context.renderAsync()).saveAsync({
        format: SaveFormat.JPEG,
        compress: 0.8,
        base64: true,
      });
      if (!image.base64) throw new Error('图片读取失败');
      goConfirm(await recognizeReceiptImage(image.base64, image.uri));
    } catch (e) {
      setError(e instanceof Error ? e.message : '识别失败，换个角度再拍一次吧');
      setFailedUri(asset.uri);
    } finally {
      setBusy(false);
    }
  };

  const takePhoto = async () => {
    const perm = await ImagePicker.requestCameraPermissionsAsync();
    if (!perm.granted) {
      Alert.alert('需要相机权限', '请在系统设置里允许「小票记账」使用相机');
      return;
    }
    const result = await ImagePicker.launchCameraAsync({ mediaTypes: ['images'], quality: 0.8 });
    if (!result.canceled && result.assets[0]) await handleImage(result.assets[0]);
  };

  const pickPhoto = async () => {
    const result = await ImagePicker.launchImageLibraryAsync({ mediaTypes: ['images'], quality: 0.8 });
    if (!result.canceled && result.assets[0]) await handleImage(result.assets[0]);
  };

  return (
    <SafeAreaView style={styles.container} edges={['top', 'bottom']}>
      <NavHeader title="拍小票" backIcon="x" onBack={goBack} />
      <View style={styles.center}>
        {busy ? (
          <>
            <ActivityIndicator size="large" color={accent} />
            <Text style={styles.hint}>正在识别小票，大约 10 秒…</Text>
          </>
        ) : (
          <>
            <View style={[styles.frame, { borderColor: accent }]}>
              <Icon name="file-text" size={56} color={accent} />
            </View>
            <Text style={styles.hint}>把整张小票放进画面，光线充足效果更好</Text>
            {!visionAvailable ? (
              <Text style={styles.warn}>还没配置 Claude API Key，拍照后需要手动录入商品</Text>
            ) : null}
            {error ? (
              <View style={{ alignItems: 'center', gap: 4 }}>
                <Text style={styles.warn}>{error}</Text>
                {failedUri ? <TextLink title="改为手动录入" onPress={() => manualEntry(failedUri)} /> : null}
              </View>
            ) : null}
          </>
        )}
      </View>
      <View style={styles.actions}>
        {Platform.OS !== 'web' ? <PrimaryButton title="拍照" icon="camera" onPress={takePhoto} disabled={busy} /> : null}
        <SecondaryButton title="从相册选择" icon="image" onPress={busy ? () => {} : pickPhoto} />
        <View style={{ alignItems: 'center' }}>
          <TextLink title="不拍照，手动记一笔" onPress={() => manualEntry(null)} />
        </View>
      </View>
    </SafeAreaView>
  );
}

const useStyles = makeStyles(({ palette }) => ({
  container: { flex: 1, backgroundColor: palette.background },
  center: { flex: 1, alignItems: 'center', justifyContent: 'center', gap: 20, paddingHorizontal: 32 },
  frame: {
    width: 180,
    height: 240,
    borderRadius: 20,
    borderWidth: 2,
    borderStyle: 'dashed',
    alignItems: 'center',
    justifyContent: 'center',
    backgroundColor: palette.card,
  },
  hint: { fontSize: 14, color: palette.secondary, textAlign: 'center' },
  warn: { fontSize: 13, color: palette.warning, textAlign: 'center' },
  actions: { paddingHorizontal: 20, paddingBottom: 8, gap: 12 },
}));
