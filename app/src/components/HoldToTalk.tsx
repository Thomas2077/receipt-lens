import { requireOptionalNativeModule } from 'expo';
import { useEffect, useRef, useState } from 'react';
import { Alert, Pressable, Text, View } from 'react-native';
import { useTheme } from '@/lib/useTheme';

type Speech = typeof import('expo-speech-recognition').ExpoSpeechRecognitionModule;

// Expo Go 里没有这个原生模块，直接 import 会崩，所以先探测再加载。
const speech: Speech | null = requireOptionalNativeModule('ExpoSpeechRecognition')
  ? // eslint-disable-next-line @typescript-eslint/no-require-imports
    (require('expo-speech-recognition') as typeof import('expo-speech-recognition')).ExpoSpeechRecognitionModule
  : null;

/** 按住说话，松手后把识别出的文字交给 onText。没有语音模块时只显示一行说明。 */
export function HoldToTalk({ onText, disabled }: { onText: (text: string) => void; disabled?: boolean }) {
  const { palette, accent } = useTheme();
  const [listening, setListening] = useState(false);
  const [heard, setHeard] = useState('');
  const holding = useRef(false);
  const finals = useRef('');
  const interim = useRef('');
  const deliver = useRef(onText);
  useEffect(() => {
    deliver.current = onText;
  }, [onText]);

  useEffect(() => {
    if (!speech) return;
    const subs = [
      speech.addListener('result', (e) => {
        const text = e.results[0]?.transcript ?? '';
        if (e.isFinal) {
          finals.current += text;
          interim.current = '';
        } else {
          interim.current = text;
        }
        setHeard(finals.current + interim.current);
      }),
      speech.addListener('error', (e) => {
        if (e.error !== 'aborted' && e.error !== 'no-speech') Alert.alert('没听清', e.message);
      }),
      speech.addListener('end', () => {
        const text = (finals.current + interim.current).trim();
        finals.current = '';
        interim.current = '';
        setHeard('');
        setListening(false);
        if (text) deliver.current(text);
      }),
    ];
    return () => {
      subs.forEach((s) => s.remove());
      speech.abort();
    };
  }, []);

  if (!speech) {
    return (
      <Text style={{ color: palette.muted, fontSize: 12, textAlign: 'center', paddingTop: 6 }}>
        按住说话在 Expo Go 里用不了，可以点键盘上的麦克风
      </Text>
    );
  }

  const start = async () => {
    holding.current = true;
    const before = await speech.getPermissionsAsync();
    if (!before.granted) {
      // 授权弹窗会打断按住，授权完再按一次。
      const after = await speech.requestPermissionsAsync();
      if (!after.granted) Alert.alert('需要权限', '请在系统设置里允许使用麦克风和语音识别。');
      return;
    }
    if (!holding.current) return;
    finals.current = '';
    interim.current = '';
    setListening(true);
    speech.start({ lang: 'zh-CN', interimResults: true, continuous: true });
  };

  const stop = () => {
    holding.current = false;
    speech.stop();
  };

  return (
    <View style={{ gap: 6, paddingHorizontal: 16, paddingTop: 8 }}>
      {heard ? <Text style={{ color: palette.secondary, fontSize: 14 }}>{heard}</Text> : null}
      <Pressable
        onPressIn={start}
        onPressOut={stop}
        disabled={disabled}
        accessibilityRole="button"
        accessibilityLabel="按住说话"
        style={{
          minHeight: 48,
          borderRadius: 24,
          alignItems: 'center',
          justifyContent: 'center',
          borderWidth: 1,
          borderColor: accent,
          backgroundColor: listening ? accent : palette.card,
          opacity: disabled ? 0.5 : 1,
        }}
      >
        <Text style={{ color: listening ? palette.onAccent : accent, fontSize: 15, fontWeight: '700' }}>
          {listening ? '松开发送' : '按住说话'}
        </Text>
      </Pressable>
    </View>
  );
}
