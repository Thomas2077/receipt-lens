import type { StyleProp, ViewStyle } from 'react-native';
import { View } from 'react-native';
import Svg, { Circle, Ellipse, G, Path, Rect } from 'react-native-svg';
import { useTheme } from '@/lib/useTheme';

/**
 * 狸花猫「大饼」的各种小元素，照着设计稿画的：
 * 头像（两种风格）、猫爪、卡片上的猫耳朵、底部探头的猫。
 */

/** 猫爪印（24×24 画布）。 */
export function Paw({ size = 18, color }: { size?: number; color?: string }) {
  const theme = useTheme();
  return (
    <Svg width={size} height={size} viewBox="0 0 24 24">
      <G fill={color ?? theme.accent}>
        <Ellipse cx={12} cy={16} rx={5.2} ry={4.4} />
        <Circle cx={5.8} cy={10} r={2.3} />
        <Circle cx={9.8} cy={6} r={2.3} />
        <Circle cx={14.2} cy={6} r={2.3} />
        <Circle cx={18.2} cy={10} r={2.3} />
      </G>
    </Svg>
  );
}

/** 一个猫爪的形状，放进别的 Svg 里用（x、y 是左上角，scale 相对 24×24）。 */
function PawShape({ x, y, scale, color, rotate = 0 }: { x: number; y: number; scale: number; color: string; rotate?: number }) {
  return (
    <G transform={`translate(${x} ${y}) rotate(${rotate} 12 12) scale(${scale})`} fill={color}>
      <Ellipse cx={12} cy={16} rx={5.2} ry={4.4} />
      <Circle cx={5.8} cy={10} r={2.3} />
      <Circle cx={9.8} cy={6} r={2.3} />
      <Circle cx={14.2} cy={6} r={2.3} />
      <Circle cx={18.2} cy={10} r={2.3} />
    </G>
  );
}

/**
 * 首页大卡片上方的一对猫耳朵。放在卡片后面（同一个父元素里），父元素要留出 26 的上边距；
 * 耳朵根部盖住卡片的上描边，看起来像从卡片里长出来的。
 */
export function CatEars() {
  const theme = useTheme();
  const fill = theme.palette.card;
  return (
    <View pointerEvents="none" style={{ position: 'absolute', top: -26, left: 0, right: 0, alignItems: 'center' }}>
      <Svg width={120} height={30} viewBox="0 0 120 30">
        <Path d="M8 30 L22 2 L44 30 Z" fill={fill} stroke={theme.cat.earStroke} strokeWidth={2} strokeLinejoin="round" />
        <Path d="M76 30 L98 2 L112 30 Z" fill={fill} stroke={theme.cat.earStroke} strokeWidth={2} strokeLinejoin="round" />
        <Path d="M17 28 L23 12 L34 28 Z" fill={theme.cat.earInner} />
        <Path d="M86 28 L97 12 L103 28 Z" fill={theme.cat.earInner} />
        {/* 盖住耳朵根部下面卡片的上描边 */}
        <Rect x={9} y={25.5} width={34} height={4.5} fill={fill} />
        <Rect x={77} y={25.5} width={34} height={4.5} fill={fill} />
      </Svg>
    </View>
  );
}

/** 从底部导航栏上沿探出头的猫。 */
export function PeekCat({ style }: { style?: StyleProp<ViewStyle> }) {
  const { cat } = useTheme();
  return (
    <View pointerEvents="none" style={style}>
      <Svg width={90} height={34} viewBox="0 0 90 34">
        <Path d="M6 34 C6 14 20 6 45 6 C70 6 84 14 84 34 Z" fill={cat.peekBody} stroke={cat.earStroke} strokeWidth={2} />
        <Path d="M12 22 L16 0 L32 10 Z" fill={cat.peekBody} stroke={cat.earStroke} strokeWidth={2} strokeLinejoin="round" />
        <Path d="M78 22 L74 0 L58 10 Z" fill={cat.peekBody} stroke={cat.earStroke} strokeWidth={2} strokeLinejoin="round" />
        <Path d="M36 10 L40 17 L45 12 L50 17 L54 10" fill="none" stroke={cat.stripe} strokeWidth={2.5} strokeLinecap="round" strokeLinejoin="round" />
        <Ellipse cx={32} cy={25} rx={5} ry={5.5} fill={cat.eye} />
        <Ellipse cx={58} cy={25} rx={5} ry={5.5} fill={cat.eye} />
        <Ellipse cx={32} cy={26} rx={1.8} ry={4} fill="#1A1614" />
        <Ellipse cx={58} cy={26} rx={1.8} ry={4} fill="#1A1614" />
      </Svg>
    </View>
  );
}

/** App 头像：普通风格是咖啡色底的狸花猫；赛博风格戴透明护目镜、穿高科技夹克。 */
export function CatAvatar({ size = 44, round = true, variant }: { size?: number; round?: boolean; variant?: 'minimal' | 'cyber' }) {
  const theme = useTheme();
  const cyber = (variant ?? theme.key) === 'cyber';
  return (
    <View style={{ width: size, height: size, borderRadius: round ? size / 2 : size * 0.225, overflow: 'hidden' }}>
      <Svg width={size} height={size} viewBox="0 0 200 200">{cyber ? <CyberCat /> : <NormalCat />}</Svg>
    </View>
  );
}

function NormalCat() {
  return (
    <G>
      <Rect width={200} height={200} fill="#6B4226" />
      <Circle cx={100} cy={108} r={86} fill="#8A5A34" />
      <Path d="M44 82 L58 24 L96 56 Z" fill="#B08D63" stroke="#3B2F25" strokeWidth={4} strokeLinejoin="round" />
      <Path d="M156 82 L142 24 L104 56 Z" fill="#B08D63" stroke="#3B2F25" strokeWidth={4} strokeLinejoin="round" />
      <Path d="M56 64 L62 38 L80 54 Z" fill="#E7B3A3" />
      <Path d="M144 64 L138 38 L120 54 Z" fill="#E7B3A3" />
      <Ellipse cx={100} cy={110} rx={70} ry={58} fill="#C8A77B" stroke="#3B2F25" strokeWidth={4} />
      <Path d="M80 62 L88 80 L100 68 L112 80 L120 62" fill="none" stroke="#3B2F25" strokeWidth={5} strokeLinecap="round" strokeLinejoin="round" />
      <Path d="M91 55 L93 64 M109 55 L107 64" stroke="#3B2F25" strokeWidth={4} strokeLinecap="round" />
      <Path d="M32 104 L52 108 M31 118 L50 119 M168 104 L148 108 M169 118 L150 119" stroke="#3B2F25" strokeWidth={4} strokeLinecap="round" />
      <Ellipse cx={100} cy={134} rx={32} ry={22} fill="#F3E4C8" />
      <Ellipse cx={73} cy={106} rx={15} ry={16} fill="#D3DE5E" stroke="#2A221C" strokeWidth={3.5} />
      <Ellipse cx={127} cy={106} rx={15} ry={16} fill="#D3DE5E" stroke="#2A221C" strokeWidth={3.5} />
      <Ellipse cx={73} cy={107} rx={6} ry={10} fill="#1E1915" />
      <Ellipse cx={127} cy={107} rx={6} ry={10} fill="#1E1915" />
      <Circle cx={78} cy={100} r={3.5} fill="#FFFFFF" />
      <Circle cx={132} cy={100} r={3.5} fill="#FFFFFF" />
      <Path d="M93 124 Q100 120 107 124 L100 132 Z" fill="#D88A7A" stroke="#3B2F25" strokeWidth={2.5} strokeLinejoin="round" />
      <Path d="M100 132 Q99 141 90 140 M100 132 Q101 141 110 140" fill="none" stroke="#3B2F25" strokeWidth={3} strokeLinecap="round" />
      <Path d="M66 132 L36 128 M66 138 L38 142 M134 132 L164 128 M134 138 L162 142" stroke="#3B2F25" strokeWidth={2} strokeLinecap="round" opacity={0.45} />
      <Path d="M52 154 Q100 184 148 154" fill="none" stroke="#C0392B" strokeWidth={9} strokeLinecap="round" />
      <Path
        d="M100 169 C108 166 113 172 110 177 C115 181 110 189 104 186 C101 190 95 190 93 186 C87 188 84 181 89 177 C86 171 93 166 100 169 Z"
        fill="#E8607E"
        stroke="#F2C14E"
        strokeWidth={2.5}
      />
    </G>
  );
}

function CyberCat() {
  return (
    <G>
      <Rect width={200} height={200} fill="#0B0A1F" />
      <Path d="M0 40H200M0 80H200M0 120H200M0 160H200M40 0V200M80 0V200M120 0V200M160 0V200" stroke="#1D1A44" strokeWidth={1} />
      <Circle cx={100} cy={108} r={84} fill="none" stroke="#FF3DA8" strokeWidth={1.5} strokeDasharray="4 6" opacity={0.7} />
      <PawShape x={10} y={8} scale={1.15} color="#FF3DA8" />
      <PawShape x={8} y={160} scale={1.2} rotate={-18} color="#22E6F2" />
      <PawShape x={164} y={158} scale={1.2} rotate={16} color="#C6FF3D" />
      <Path d="M156 40 L170 16" stroke="#22E6F2" strokeWidth={3} strokeLinecap="round" />
      <Circle cx={171} cy={14} r={5} fill="#C6FF3D" />
      <Path d="M44 82 L58 24 L96 56 Z" fill="#231B3F" stroke="#22E6F2" strokeWidth={4} strokeLinejoin="round" />
      <Path d="M156 82 L142 24 L104 56 Z" fill="#231B3F" stroke="#22E6F2" strokeWidth={4} strokeLinejoin="round" />
      <Path d="M56 64 L62 38 L80 54 Z" fill="#FF3DA8" opacity={0.85} />
      <Path d="M144 64 L138 38 L120 54 Z" fill="#FF3DA8" opacity={0.85} />
      <Ellipse cx={100} cy={110} rx={70} ry={58} fill="#231B3F" stroke="#22E6F2" strokeWidth={4} />
      <Path d="M80 62 L88 80 L100 68 L112 80 L120 62" fill="none" stroke="#FF3DA8" strokeWidth={5} strokeLinecap="round" strokeLinejoin="round" />
      <Path d="M32 104 L52 108 M31 118 L50 119 M168 104 L148 108 M169 118 L150 119" stroke="#FF3DA8" strokeWidth={4} strokeLinecap="round" />
      <Path d="M40 132 H54 L60 138" fill="none" stroke="#22E6F2" strokeWidth={2} />
      <Circle cx={61} cy={139} r={2.5} fill="#22E6F2" />
      <Ellipse cx={100} cy={134} rx={32} ry={22} fill="#2E2552" />
      <Ellipse cx={73} cy={106} rx={15} ry={16} fill="#C6FF3D" />
      <Ellipse cx={127} cy={106} rx={15} ry={16} fill="#C6FF3D" />
      <Ellipse cx={73} cy={107} rx={4} ry={11} fill="#0B0A1F" />
      <Ellipse cx={127} cy={107} rx={4} ry={11} fill="#0B0A1F" />
      <Circle cx={78} cy={100} r={3} fill="#FFFFFF" />
      <Circle cx={132} cy={100} r={3} fill="#FFFFFF" />
      <Path
        d="M44 92 Q44 82 56 82 H144 Q156 82 156 92 V112 Q156 126 140 126 H114 Q100 118 86 126 H60 Q44 126 44 112 Z"
        fill="rgba(34,230,242,0.26)"
        stroke="#22E6F2"
        strokeWidth={3.5}
      />
      <Path d="M52 90 L66 90 M130 90 H148" stroke="#F2F0FF" strokeWidth={2.5} strokeLinecap="round" opacity={0.8} />
      <Path d="M132 116 H150 M138 110 H150 M50 116 L58 116" stroke="#C6FF3D" strokeWidth={1.8} strokeLinecap="round" />
      <Path d="M44 100 H30 M156 100 H170" stroke="#22E6F2" strokeWidth={3} strokeLinecap="round" />
      <Path d="M93 124 Q100 120 107 124 L100 132 Z" fill="#FF3DA8" />
      <Path d="M100 132 Q99 141 90 140 M100 132 Q101 141 110 140" fill="none" stroke="#22E6F2" strokeWidth={3} strokeLinecap="round" />
      <Path d="M66 132 L36 128 M66 138 L38 142 M134 132 L164 128 M134 138 L162 142" stroke="#22E6F2" strokeWidth={2} strokeLinecap="round" opacity={0.8} />
      <Path d="M8 202 L26 170 Q100 198 174 170 L192 202 Z" fill="#1A1530" stroke="#22E6F2" strokeWidth={3} strokeLinejoin="round" />
      <Path d="M22 178 L42 168 L46 202 L14 202 Z M178 178 L158 168 L154 202 L186 202 Z" fill="#FF3DA8" opacity={0.9} />
      <Path d="M30 166 L56 150 L100 178 L144 150 L170 166 L100 198 Z" fill="#2A2048" stroke="#22E6F2" strokeWidth={3} strokeLinejoin="round" />
      <Path d="M100 180 V200" stroke="#22E6F2" strokeWidth={3} />
      <Rect x={118} y={184} width={20} height={9} rx={2} fill="#0B0A1F" stroke="#C6FF3D" strokeWidth={1.8} />
      <Path d="M121 188.5 H135" stroke="#C6FF3D" strokeWidth={2} />
    </G>
  );
}
