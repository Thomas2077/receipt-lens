import { useState } from 'react';
import { Image, Modal, Pressable, ScrollView, StyleSheet, Text, useWindowDimensions, View } from 'react-native';
import { useSafeAreaInsets } from 'react-native-safe-area-context';
import { Icon } from './ui';

/** 全屏看照片：左右滑换张，双指放大（iOS）。打开时才挂载。 */
export function PhotoViewer({ uris, onClose }: { uris: string[]; onClose: () => void }) {
  const { width, height } = useWindowDimensions();
  const insets = useSafeAreaInsets();
  const [page, setPage] = useState(0);

  return (
    <Modal visible transparent animationType="fade" onRequestClose={onClose}>
      <View style={styles.backdrop}>
        <ScrollView
          horizontal
          pagingEnabled
          showsHorizontalScrollIndicator={false}
          onMomentumScrollEnd={(e) => setPage(Math.round(e.nativeEvent.contentOffset.x / width))}
        >
          {uris.map((uri) => (
            <ScrollView
              key={uri}
              style={{ width, height }}
              maximumZoomScale={5}
              minimumZoomScale={1}
              centerContent
              showsHorizontalScrollIndicator={false}
              showsVerticalScrollIndicator={false}
            >
              <Image source={{ uri }} style={{ width, height }} resizeMode="contain" />
            </ScrollView>
          ))}
        </ScrollView>
        <Pressable
          onPress={onClose}
          style={[styles.close, { top: insets.top + 8 }]}
          accessibilityRole="button"
          accessibilityLabel="关闭照片"
        >
          <Icon name="x" size={22} color="#fff" />
        </Pressable>
        <Text style={[styles.hint, { bottom: insets.bottom + 12 }]}>
          {uris.length > 1 ? `${page + 1} / ${uris.length} · 左右滑换张 · ` : ''}双指放大
        </Text>
      </View>
    </Modal>
  );
}

const styles = StyleSheet.create({
  backdrop: { flex: 1, backgroundColor: '#000' },
  close: {
    position: 'absolute',
    left: 16,
    width: 44,
    height: 44,
    borderRadius: 22,
    backgroundColor: 'rgba(0,0,0,0.6)',
    alignItems: 'center',
    justifyContent: 'center',
  },
  hint: { position: 'absolute', alignSelf: 'center', color: '#fff', fontSize: 13 },
});
