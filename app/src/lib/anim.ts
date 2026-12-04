import { useEffect, useRef, useState } from 'react';

/** 缓动：先快后慢。 */
export const easeOutCubic = (t: number) => 1 - (1 - t) ** 3;
export const easeInOut = (t: number) => (t < 0.5 ? 2 * t * t : 1 - (-2 * t + 2) ** 2 / 2);

/**
 * 数字补间：target 变了就从当前值平滑过渡过去；第一次从 from（默认 0）开始，
 * 所以图表、进度条第一次出现时会从 0 长出来。
 */
export function useTween(target: number, duration = 700, from = 0): number {
  const [value, setValue] = useState(from);
  const current = useRef(from);
  useEffect(() => {
    const start = current.current;
    if (start === target) return;
    const t0 = Date.now();
    let frame = 0;
    const step = () => {
      const p = Math.min(1, (Date.now() - t0) / duration);
      const v = start + (target - start) * easeOutCubic(p);
      current.current = v;
      setValue(v);
      if (p < 1) frame = requestAnimationFrame(step);
    };
    frame = requestAnimationFrame(step);
    return () => cancelAnimationFrame(frame);
  }, [target, duration]);
  return value;
}

/** 0 → 1 的进度；key 变化时重新播放（换月份、换年份时图表重新展开）。 */
export function useReplay(key: string, duration = 800): number {
  const [state, setState] = useState({ key: '', p: 0 });
  useEffect(() => {
    const t0 = Date.now();
    let frame = 0;
    const step = () => {
      const p = Math.min(1, (Date.now() - t0) / duration);
      setState({ key, p: easeOutCubic(p) });
      if (p < 1) frame = requestAnimationFrame(step);
    };
    frame = requestAnimationFrame(step);
    return () => cancelAnimationFrame(frame);
  }, [key, duration]);
  return state.key === key ? state.p : 0;
}

/** 动画时钟：返回开始后经过的毫秒数，每帧更新。running 为 false 时停在当前帧。 */
export function useClock(running = true): number {
  const [ms, setMs] = useState(0);
  const base = useRef(0);
  useEffect(() => {
    if (!running) return;
    const t0 = Date.now() - base.current;
    let frame = 0;
    const step = () => {
      base.current = Date.now() - t0;
      setMs(base.current);
      frame = requestAnimationFrame(step);
    };
    frame = requestAnimationFrame(step);
    return () => cancelAnimationFrame(frame);
  }, [running]);
  return ms;
}

/**
 * 关键帧插值：frames 是 [百分比 0..1, 数值][]，t 是这一圈里的位置（0..1）。
 * 每两帧之间用 easeInOut，和设计稿里的 CSS 动画一样。
 */
export function keyframes(t: number, frames: [number, number][]): number {
  if (t <= frames[0][0]) return frames[0][1];
  for (let i = 1; i < frames.length; i++) {
    const [p1, v1] = frames[i];
    const [p0, v0] = frames[i - 1];
    if (t <= p1) {
      const k = p1 === p0 ? 1 : (t - p0) / (p1 - p0);
      return v0 + (v1 - v0) * easeInOut(k);
    }
  }
  return frames[frames.length - 1][1];
}

/** 来回摆动（像 CSS 的 alternate）：返回 0..1..0 往返的位置。 */
export function pingPong(ms: number, period: number): number {
  const x = (ms % (period * 2)) / period;
  return easeInOut(x <= 1 ? x : 2 - x);
}

/** 一圈里的位置 0..1。 */
export const cycle = (ms: number, period: number) => (ms % period) / period;
