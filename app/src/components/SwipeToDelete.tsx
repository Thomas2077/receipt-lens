import { useMemo, useState, type ReactNode } from 'react';
import { Animated, PanResponder, StyleSheet, Text, View } from 'react-native';
import { useTheme } from '@/lib/useTheme';

/** 划过这么远再松手就删除。 */
const THRESHOLD = 96;

/** 向左一划删除一行。只用 React Native 自带的手势，不用加原生依赖。 */
export function SwipeToDelete({ children, onDelete }: { children: ReactNode; onDelete: () => void }) {
  const { palette } = useTheme();
  const [x] = useState(() => new Animated.Value(0));

  const responder = useMemo(() => {
    const reset = () => Animated.spring(x, { toValue: 0, useNativeDriver: true }).start();
    return PanResponder.create({
      // 只接管明显的向左横划，上下滚动和点击照常。
      onMoveShouldSetPanResponderCapture: (_, g) => g.dx < -10 && Math.abs(g.dx) > Math.abs(g.dy) * 1.5,
      onPanResponderMove: (_, g) => x.setValue(Math.min(0, g.dx)),
      onPanResponderTerminationRequest: () => false,
      onPanResponderRelease: (_, g) => {
        if (g.dx > -THRESHOLD) return reset();
        Animated.timing(x, { toValue: -500, duration: 160, useNativeDriver: true }).start(onDelete);
      },
      onPanResponderTerminate: reset,
    });
  }, [x, onDelete]);

  return (
    <View style={styles.wrap}>
      <View style={[StyleSheet.absoluteFill, styles.behind, { backgroundColor: palette.warning }]}>
        <Text style={{ color: palette.onAccent, fontWeight: '700' }}>删除</Text>
      </View>
      <Animated.View style={{ backgroundColor: palette.card, transform: [{ translateX: x }] }} {...responder.panHandlers}>
        <View style={styles.content}>{children}</View>
      </Animated.View>
    </View>
  );
}

const styles = StyleSheet.create({
  // 和卡片同宽：抵消 Card 的左右内边距。
  wrap: { marginHorizontal: -16, overflow: 'hidden' },
  behind: { alignItems: 'flex-end', justifyContent: 'center', paddingRight: 24 },
  content: { paddingHorizontal: 16 },
});
