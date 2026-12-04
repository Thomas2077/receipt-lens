import { memo } from 'react';
import Svg, { Rect } from 'react-native-svg';
import { CATEGORY_ICONS, COLOR_ICONS, GROUP_ICONS, PIXEL_PALETTE, type PixelRows } from '@/lib/icons';
import type { Category, CategoryGroup } from '@/lib/types';

interface Run {
  x: number;
  y: number;
  w: number;
  fill: string;
}

const runCache = new WeakMap<PixelRows, Map<string, Run[]>>();

/** 同一行里连续同色的格子合成一个矩形，减少要画的元素。 */
function runsOf(rows: PixelRows, color: string | undefined): Run[] {
  const key = color ?? '';
  let byColor = runCache.get(rows);
  if (!byColor) runCache.set(rows, (byColor = new Map()));
  const hit = byColor.get(key);
  if (hit) return hit;
  const runs: Run[] = [];
  rows.forEach((row, y) => {
    let x = 0;
    while (x < row.length) {
      const c = row[x];
      if (c === '.') {
        x += 1;
        continue;
      }
      // 传了颜色就整个图标单色（例如导航栏），否则按调色板上色。
      const fill = color ?? PIXEL_PALETTE[c] ?? '#ffffff';
      let w = 1;
      while (x + w < row.length && row[x + w] !== '.' && (color ? true : row[x + w] === c)) w += 1;
      runs.push({ x, y, w, fill });
      x += w;
    }
  });
  byColor.set(key, runs);
  return runs;
}

/** 画一个 12×12 像素图标。color 不传时用图标自己的颜色。 */
export const PixelIcon = memo(function PixelIcon({ rows, size = 24, color }: { rows: PixelRows; size?: number; color?: string }) {
  const n = rows.length;
  return (
    <Svg width={size} height={size} viewBox={`0 0 ${n} ${n}`}>
      {runsOf(rows, color).map((r) => (
        <Rect key={`${r.x}-${r.y}`} x={r.x} y={r.y} width={r.w} height={1} fill={r.fill} />
      ))}
    </Svg>
  );
});

/** 商品分类的像素图标；找不到就用「其他」箱子。 */
export function CategoryPixelIcon({ category, size = 24 }: { category: Category; size?: number }) {
  return <PixelIcon rows={COLOR_ICONS[CATEGORY_ICONS[category] ?? 'box'] ?? COLOR_ICONS.box} size={size} />;
}

export function GroupPixelIcon({ group, size = 24 }: { group: CategoryGroup; size?: number }) {
  return <PixelIcon rows={COLOR_ICONS[GROUP_ICONS[group] ?? 'box'] ?? COLOR_ICONS.box} size={size} />;
}
