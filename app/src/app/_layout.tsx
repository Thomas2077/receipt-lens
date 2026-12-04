import {
  IBMPlexMono_400Regular,
  IBMPlexMono_500Medium,
  IBMPlexMono_700Bold,
  useFonts,
} from '@expo-google-fonts/ibm-plex-mono';
import { PressStart2P_400Regular } from '@expo-google-fonts/press-start-2p';
import { VT323_400Regular } from '@expo-google-fonts/vt323';
import { Stack } from 'expo-router';
import { StatusBar } from 'expo-status-bar';
import { ActivityIndicator, View } from 'react-native';
import { SafeAreaProvider } from 'react-native-safe-area-context';
import { CrtOverlay } from '@/components/CrtOverlay';
import { StoreProvider, useStore } from '@/lib/store';

function Navigator() {
  const { ready, theme } = useStore();
  const [fontsLoaded, fontError] = useFonts({
    IBMPlexMono_400Regular,
    IBMPlexMono_500Medium,
    IBMPlexMono_700Bold,
    // 赛博像素风格用的像素字体
    VT323_400Regular,
    PressStart2P_400Regular,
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
        <Stack.Screen name="confirm" options={{ presentation: 'fullScreenModal', gestureEnabled: false }} />
        <Stack.Screen name="assistant" />
        <Stack.Screen name="receipt/[id]" />
        {/* 设置页里还要打开「检查重复」，所以用普通页面而不是弹窗。 */}
        <Stack.Screen name="settings" />
        <Stack.Screen name="calendar" />
        <Stack.Screen name="stats" />
        <Stack.Screen name="duplicates" />
      </Stack>
      {theme.pixel ? <CrtOverlay /> : null}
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
