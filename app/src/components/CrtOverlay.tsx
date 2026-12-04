import { StyleSheet, View } from 'react-native';
import Svg, { Defs, LinearGradient, Pattern, Rect, Stop } from 'react-native-svg';

/**
 * 赛博像素风格的屏幕效果：顶部一层淡淡的洋红光 + 细扫描线。
 * 盖在整个 App 上面，不挡点击。
 */
export function CrtOverlay() {
  return (
    <View pointerEvents="none" style={StyleSheet.absoluteFill}>
      <Svg width="100%" height="100%">
        <Defs>
          <LinearGradient id="crtGlow" x1="0" y1="0" x2="0" y2="1">
            <Stop offset="0" stopColor="#ff3dbd" stopOpacity={0.14} />
            <Stop offset="0.35" stopColor="#7a2cff" stopOpacity={0.05} />
            <Stop offset="1" stopColor="#3ff3ff" stopOpacity={0.03} />
          </LinearGradient>
          <Pattern id="scanlines" x="0" y="0" width="4" height="4" patternUnits="userSpaceOnUse">
            <Rect x="0" y="0" width="4" height="1" fill="#000000" opacity={0.22} />
          </Pattern>
        </Defs>
        <Rect x="0" y="0" width="100%" height="100%" fill="url(#crtGlow)" />
        <Rect x="0" y="0" width="100%" height="100%" fill="url(#scanlines)" />
      </Svg>
    </View>
  );
}
