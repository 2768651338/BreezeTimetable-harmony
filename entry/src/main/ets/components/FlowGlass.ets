import { TimetableBreakpoint } from '../utils/TimetableLayout';

/**
 * 流光玻璃的视觉基元（时间轴刻度、噪点、静态高光）。
 *
 * 约束与 Android 的 FlowGlass.kt 对齐：
 * - 噪点用 Canvas 绘制固定种子的点阵，一次性生成、按尺寸缓存；不使用位图资源，无第三方依赖。
 * - 流光只在静态高光层面表达：卡片只保留静止的斜向反光与边缘高光，
 *   动态光带由页面级单一组件承担，且位于内容之下、不参与命中测试。
 * - 系统开启「减少动态效果」时（MotionPrefs.reduceMotion）不启动任何循环动画。
 */
export class FlowGlass {
  /** 时间轴竖轨颜色。 */
  static axisRail(dark: boolean): string {
    return dark ? '#24FFFFFF' : '#1A17233B';
  }

  /** 时间轴刻度与格子分隔线颜色。 */
  static tickLine(dark: boolean): string {
    return dark ? '#1FFFFFFF' : '#14000000';
  }

  /** 背景格填充（比课程卡更淡，保证课程卡是视觉主体）。 */
  static cellSurface(dark: boolean): string {
    return dark ? '#09E6EAF2' : '#0617233B';
  }

  /** 卡片边缘高光（上亮下暗的细线）。 */
  static edgeTop(dark: boolean): string {
    return dark ? '#33FFFFFF' : '#9EFFFFFF';
  }

  static edgeBottom(dark: boolean): string {
    return dark ? '#0DFFFFFF' : '#1A17233B';
  }

  /** 流光光带颜色：深色用冷蓝青，浅色用近白，透明度上限很低。 */
  static flowWarm(dark: boolean): string {
    return dark ? '#9BD8FF' : '#FFFFFF';
  }

  static flowCool(dark: boolean): string {
    return dark ? '#B9F6E0' : '#FFE3F1';
  }

  /** 噪点墨色：深色背景用白点，浅色背景用极淡的墨点。 */
  static noiseColor(dark: boolean): string {
    return dark ? '#FFFFFF' : '#17233B';
  }

  /** 噪点基础透明度。 */
  static noiseAlpha(dark: boolean, scale: number = 1): number {
    return (dark ? 0.05 : 0.035) * scale;
  }

  /** 表头/轴在紧凑档收紧字号。 */
  static headerDaySize(bp: TimetableBreakpoint): number {
    if (bp === TimetableBreakpoint.COMPACT) { return 11; }
    if (bp === TimetableBreakpoint.WIDE) { return 13; }
    if (bp === TimetableBreakpoint.EXPANDED) { return 14; }
    return 12;
  }

  static headerDateSize(bp: TimetableBreakpoint): number {
    return (bp === TimetableBreakpoint.COMPACT || bp === TimetableBreakpoint.REGULAR) ? 12 : 13;
  }

  static headerPillSize(bp: TimetableBreakpoint): number {
    return bp === TimetableBreakpoint.COMPACT ? 22 : 26;
  }

  static headerMonthSize(bp: TimetableBreakpoint): number {
    return bp === TimetableBreakpoint.COMPACT ? 15 : 17;
  }
}

/**
 * 固定种子伪随机序列（与 Compose 的 Random(seed) 同思路：线性同余，够用且零依赖）。
 * 返回 0..1 的归一化数组。
 */
export function seededPoints(seed: number, count: number): number[] {
  const values: number[] = [];
  let state = (seed % 2147483647);
  if (state <= 0) { state += 2147483646; }
  for (let i = 0; i < count * 2; i += 1) {
    state = (state * 16807) % 2147483647;
    values.push(state / 2147483647);
  }
  return values;
}
