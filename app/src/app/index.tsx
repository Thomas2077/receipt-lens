import { router } from 'expo-router';
import { useState } from 'react';
import { View } from 'react-native';
import { BottomBar, type TabKey } from '@/components/BottomBar';
import { DetailsScreen } from '@/screens/DetailsScreen';
import { HomeScreen } from '@/screens/HomeScreen';
import { PricesScreen } from '@/screens/PricesScreen';
import { useTheme } from '@/lib/useTheme';

/** 主界面：三个标签页 + 底部导航。拍小票和 AI 助手是单独的全屏页面。 */
export default function Main() {
  const [tab, setTab] = useState<TabKey>('home');
  const { palette } = useTheme();

  return (
    <View style={{ flex: 1, backgroundColor: palette.background }}>
      <View style={{ flex: 1 }}>
        {tab === 'home' ? <HomeScreen onShowAll={() => setTab('details')} /> : null}
        {tab === 'prices' ? <PricesScreen /> : null}
        {tab === 'details' ? <DetailsScreen /> : null}
      </View>
      <BottomBar
        tab={tab}
        onTab={setTab}
        onScan={() => router.push('/scan')}
        onAssistant={() => router.push('/assistant')}
      />
    </View>
  );
}
