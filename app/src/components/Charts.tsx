import { useState } from 'react';
import { Pressable, StyleSheet, Text, View } from 'react-native';
import Svg, { Circle, G, Line, Path, Polyline, Text as SvgText } from 'react-native-svg';
import { useReplay } from '@/lib/anim';
import { compact } from '@/lib/format';
import { useTheme } from '@/lib/useTheme';

// MARK: - 环形饼图

export interface Slice {
  key: string;
  value: number;
  color: string;
}

function arc(cx: number, cy: number, outer: number, inner: number, a0: number, a1: number): string {
  // 整圈的时候画成两段，避免起点终点重合画不出来。
  const sweep = Math.min(a1 - a0, Math.PI * 2 - 0.0001);
  const end = a0 + sweep;
  const large = sweep > Math.PI ? 1 : 0;
  const p = (r: number, a: number) => `${cx + r * Math.cos(a)},${cy + r * Math.sin(a)}`;
  return [
    `M${p(outer, a0)}`,
    `A${outer},${outer} 0 ${large} 1 ${p(outer, end)}`,
    `L${p(inner, end)}`,
    `A${inner},${inner} 0 ${large} 0 ${p(inner, a0)}`,
    'Z',
  ].join(' ');
}

/** 环形饼图：点扇区选中（再点一次取消），中间显示总额或选中的那一块。 */
export function DonutChart({
  slices,
  size = 220,
  selected,
  onSelect,
  centerTitle,
  centerValue,
  replayKey,
}: {
  slices: Slice[];
  size?: number;
  selected: string | null;
  onSelect: (key: string | null) => void;
  centerTitle: string;
  centerValue: string;
  /** 变了就重新播放展开动画（例如换月份） */
  replayKey: string;
}) {
  const { palette, mono, monoScale, glow, accent2 } = useTheme();
  // 扇形从 12 点方向顺时针依次展开。
  const progress = useReplay(replayKey, 900);
  const total = slices.reduce((s, x) => s + x.value, 0);
  const cx = size / 2;
  const outer = size / 2 - 8;
  const inner = outer * 0.62;
  // 每块的起止角度（从 12 点方向顺时针）。
  const visible = slices.filter((s) => s.value > 0);
  const starts = visible.reduce<number[]>(
    (acc, s, i) => [...acc, (i === 0 ? -Math.PI / 2 : acc[i - 1]) + (s.value / total) * Math.PI * 2 * progress],
    [],
  );

  return (
    <View style={{ width: size, height: size, alignSelf: 'center' }}>
      <Svg width={size} height={size}>
        {total <= 0 ? <Circle cx={cx} cy={cx} r={(outer + inner) / 2} stroke={palette.track} strokeWidth={outer - inner} fill="none" /> : null}
        {visible.map((s, i) => {
            const a0 = i === 0 ? -Math.PI / 2 : starts[i - 1];
            const a1 = starts[i];
            if (a1 - a0 < 0.002) return null;
            const active = selected === s.key;
            const dim = selected !== null && !active;
            return (
              <Path
                key={s.key}
                d={arc(cx, cx, active ? outer + 6 : outer, inner, a0, a1)}
                fill={s.color}
                opacity={dim ? 0.35 : 1}
                stroke={palette.card}
                strokeWidth={1.5}
                onPress={() => onSelect(active ? null : s.key)}
              />
            );
          })}
      </Svg>
      <View pointerEvents="none" style={[StyleSheet.absoluteFill, { alignItems: 'center', justifyContent: 'center' }]}>
        <Text style={{ fontSize: 12, color: palette.secondary }} numberOfLines={1}>
          {centerTitle}
        </Text>
        <Text
          style={[{ fontFamily: mono.bold, fontSize: Math.round(20 * monoScale), color: palette.text, marginTop: 2 }, glow(accent2, 10)]}
          numberOfLines={1}
        >
          {centerValue}
        </Text>
      </View>
    </View>
  );
}

// MARK: - 多条折线

export interface Series {
  key: string;
  color: string;
  values: number[];
}

/** 把最大值往上取整到 1、2、5 开头的整数（例如 12,360 → 20,000），刻度好读。 */
function niceMax(v: number): number {
  const p = 10 ** Math.floor(Math.log10(v));
  const f = v / p;
  return (f <= 1 ? 1 : f <= 2 ? 2 : f <= 5 ? 5 : 10) * p;
}

/** 只画到第 reach 个点（小数部分画半截线段），用来做「从左往右画出来」的动画。 */
export function drawnPoints(values: (number | null)[], reach: number, x: (i: number) => number, y: (v: number) => number): string {
  const pts: string[] = [];
  const whole = Math.floor(reach);
  for (let i = 0; i <= Math.min(whole, values.length - 1); i++) {
    const v = values[i];
    if (v !== null) pts.push(`${x(i)},${y(v)}`);
  }
  const next = values[whole + 1];
  const last = values[whole];
  if (whole + 1 < values.length && next !== null && next !== undefined && last !== null && last !== undefined) {
    const f = reach - whole;
    pts.push(`${x(whole) + (x(whole + 1) - x(whole)) * f},${y(last + (next - last) * f)}`);
  }
  return pts.join(' ');
}

/** 1～12 月的多条折线：Y 轴从 0 开始；点某个月显示那个月的数值。 */
export function MultiLineChart({
  series,
  labels,
  height = 200,
  selectedIndex,
  onSelectIndex,
  replayKey,
}: {
  series: Series[];
  labels: string[];
  height?: number;
  selectedIndex: number | null;
  onSelectIndex: (i: number | null) => void;
  /** 变了就重新从左往右画一遍（例如换年份、加减分类） */
  replayKey: string;
}) {
  const { palette, mono, neon } = useTheme();
  const [width, setWidth] = useState(0);
  // 折线从左往右画出来：reach 是已经画到第几个点（可以是小数）。
  const reach = useReplay(replayKey, 1100) * (labels.length - 1);
  const max = niceMax(Math.max(1, ...series.flatMap((s) => s.values)));
  const axis = 40;
  const padTop = 10;
  const padBottom = 6;
  const plotW = Math.max(0, width - axis - 8);
  const plotH = height - padTop - padBottom;
  const n = labels.length;
  const x = (i: number) => axis + (n > 1 ? (i / (n - 1)) * plotW : plotW / 2);
  const y = (v: number) => padTop + (1 - v / max) * plotH;

  return (
    <View>
      <View style={{ height }} onLayout={(e) => setWidth(e.nativeEvent.layout.width)}>
        {width > 0 ? (
          <Svg width={width} height={height}>
            {[0, 0.5, 1].map((f) => (
              <G key={f}>
                <Line x1={axis} x2={width} y1={y(max * f)} y2={y(max * f)} stroke={palette.divider} strokeWidth={1} />
                <SvgText x={axis - 6} y={y(max * f) + 4} fontSize={10} fill={palette.secondary} textAnchor="end" fontFamily={mono.regular}>
                  {compact(max * f)}
                </SvgText>
              </G>
            ))}
            {selectedIndex !== null ? (
              <Line x1={x(selectedIndex)} x2={x(selectedIndex)} y1={padTop} y2={padTop + plotH} stroke={palette.muted} strokeWidth={1} strokeDasharray="3,3" />
            ) : null}
            {series.map((s) => (
              <G key={s.key}>
                <Polyline
                  points={drawnPoints(s.values, reach, x, y)}
                  fill="none"
                  stroke={s.color}
                  strokeWidth={neon ? 2.5 : 2}
                  strokeLinejoin="round"
                  strokeLinecap="round"
                />
                {s.values.map((v, i) =>
                  i <= reach && (v > 0 || i === selectedIndex) ? (
                    <Circle key={i} cx={x(i)} cy={y(v)} r={i === selectedIndex ? 4.5 : 2.5} fill={s.color} />
                  ) : null,
                )}
              </G>
            ))}
          </Svg>
        ) : null}
        {/* 透明的按月点击区域 */}
        {width > 0 ? (
          <View style={[StyleSheet.absoluteFill, { flexDirection: 'row', left: axis - plotW / (2 * Math.max(1, n - 1)) }]}>
            {labels.map((l, i) => (
              <Pressable
                key={l}
                style={{ width: plotW / Math.max(1, n - 1), height }}
                onPress={() => onSelectIndex(selectedIndex === i ? null : i)}
                accessibilityLabel={`${l}月`}
              />
            ))}
          </View>
        ) : null}
      </View>
      <View style={{ flexDirection: 'row', marginTop: 6, height: 14 }}>
        {width > 0
          ? labels.map((l, i) => (
              <Text
                key={l}
                style={{
                  position: 'absolute',
                  left: x(i) - 12,
                  width: 24,
                  textAlign: 'center',
                  fontFamily: mono.regular,
                  fontSize: 10,
                  color: i === selectedIndex ? palette.text : palette.secondary,
                }}
              >
                {l}
              </Text>
            ))
          : null}
      </View>
    </View>
  );
}
