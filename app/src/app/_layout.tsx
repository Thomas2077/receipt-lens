import { Nunito_700Bold, Nunito_800ExtraBold } from '@expo-google-fonts/nunito';
import { Orbitron_500Medium, Orbitron_600SemiBold, Orbitron_800ExtraBold } from '@expo-google-fonts/orbitron';
import { useFonts } from 'expo-font';
import { Stack } from 'expo-router';
import { StatusBar } from 'expo-status-bar';
import { ActivityIndicator, StyleSheet, View } from 'react-native';
import { SafeAreaProvider } from 'react-native-safe-area-context';
import Svg, { Defs, Path, Pattern, Rect } from 'react-native-svg';
import { ShotWatcher } from '@/components/ShotWatcher';
import { StoreProvider, useStore } from '@/lib/store';

/** 赛博风格：整屏叠一层很淡的青色网格（设计稿的背景），不挡点击。 */
function GridOverlay() {
  return (
    <View pointerEvents="none" style={StyleSheet.absoluteFill}>
      <Svg width="100%" height="100%">
        <Defs>
          <Pattern id="neonGrid" x="0" y="0" width="24" height="24" patternUnits="userSpaceOnUse">
            <Path d="M24 0 H0 V24" fill="none" stroke="#22E6F2" strokeWidth={1} opacity={0.07} />
          </Pattern>
        </Defs>
        <Rect x="0" y="0" width="100%" height="100%" fill="url(#neonGrid)" />
      </Svg>
    </View>
  );
}

function Navigator() {
  const { ready, theme } = useStore();
  const [fontsLoaded, fontError] = useFonts({
    // 普通风格的数字和标题
    Nunito_700Bold,
    Nunito_800ExtraBold,
    // 赛博风格的数字和标题
    Orbitron_500Medium,
    Orbitron_600SemiBold,
    Orbitron_800ExtraBold,
  });
  const background = theme.palette.background;

  if (!ready || (!fontsLoaded && !fontError)) {
    return (
      <View style={{ flex: 1, alignItems: 'center', justifyContent: 'center', backgroundColor: background }}>
        <ActivityIndicator color={theme.accent} />
      </View>
    );
  }

  return (
    <View style={{ flex: 1, backgroundColor: background }}>
      <StatusBar style={theme.statusBar} />
      <Stack screenOptions={{ headerShown: false, contentStyle: { backgroundColor: background } }}>
        <Stack.Screen name="index" />
        <Stack.Screen name="scan" options={{ presentation: 'fullScreenModal' }} />
        <Stack.Screen name="screenshots" options={{ presentation: 'fullScreenModal' }} />
        <Stack.Screen name="confirm" options={{ presentation: 'fullScreenModal', gestureEnabled: false }} />
        <Stack.Screen name="assistant" />
        <Stack.Screen name="receipt/[id]" />
        {/* 设置页里还要打开「检查重复」，所以用普通页面而不是弹窗。 */}
        <Stack.Screen name="settings" />
        <Stack.Screen name="calendar" />
        <Stack.Screen name="stats" />
        <Stack.Screen name="duplicates" />
      </Stack>
      <ShotWatcher />
      {theme.neon ?<GridOverlay /> : null}
    </View>
  );
}

export default function RootLayout() {
  return (
    <SafeAreaProvider>
      <StoreProvider>
        <Navigator />
      </StoreProvider>
    </SafeAreaProvider>
  );
}
