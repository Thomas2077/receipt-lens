import { useState } from 'react';
import { Text, View } from 'react-native';
import Svg, { Circle, Line, Polyline } from 'react-native-svg';
import { useReplay } from '@/lib/anim';
import { useTheme } from '@/lib/useTheme';
import { drawnPoints } from './Charts';

export interface LinePoint {
  label: string;
  value: number | null;
}

/** 价格走势折线图：缺数据的月份跳过，最后一个点加粗。 */
export function LineChart({ points, color, height = 120 }: { points: LinePoint[]; color: string; height?: number }) {
  const { palette, mono, monoScale } = useTheme();
  const [width, setWidth] = useState(0);
  const values = points.map((p) => p.value).filter((v): v is number => v !== null);
  const min = values.length ? Math.min(...values) : 0;
  const max = values.length ? Math.max(...values) : 1;
  const span = max - min || 1;
  const padX = 8;
  const padY = 14;
  const step = points.length > 1 ? (width - padX * 2) / (points.length - 1) : 0;
  const coords = points
    .map((p, i) =>
      p.value === null ? null : { x: padX + i * step, y: padY + (1 - (p.value - min) / span) * (height - padY * 2) },
    )
    .filter((c): c is { x: number; y: number } => c !== null);
  // 换商品时从左往右重新画一遍。
  const reach = useReplay(points.map((p) => `${p.label}:${p.value}`).join('|'), 1000) * Math.max(0, coords.length - 1);
  const last = reach >= coords.length - 1 ? coords[coords.length - 1] : undefined;

  return (
    <View>
      <View style={{ height }} onLayout={(e) => setWidth(e.nativeEvent.layout.width)}>
        {width > 0 ? (
          <Svg width={width} height={height}>
            {[0, 0.5, 1].map((f) => (
              <Line key={f} x1={0} x2={width} y1={padY / 2 + f * (height - padY)} y2={padY / 2 + f * (height - padY)} stroke={palette.divider} strokeWidth={1} />
            ))}
            {coords.length > 1 ? (
              <Polyline
                points={drawnPoints(
                  coords.map((c) => c.y),
                  reach,
                  (i) => coords[i].x,
                  (v) => v,
                )}
                fill="none"
                stroke={color}
                strokeWidth={2}
                strokeLinejoin="round"
                strokeLinecap="round"
              />
            ) : null}
            {last ? <Circle cx={last.x} cy={last.y} r={5} fill={color} /> : null}
          </Svg>
        ) : null}
      </View>
      <View style={{ flexDirection: 'row', justifyContent: 'space-between', marginTop: 10 }}>
        {points.map((p) => (
          <Text key={p.label} style={{ fontFamily: mono.regular, fontSize: Math.round(11 * monoScale), color: palette.secondary }}>
            {p.label}
          </Text>
        ))}
      </View>
    </View>
  );
}
