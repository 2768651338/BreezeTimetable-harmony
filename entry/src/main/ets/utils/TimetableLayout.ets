/**
 * 时间轴与课程卡的分栏布局计算（纯函数，便于单元测试）。
 *
 * 与 Android 的 TimetableGrid.kt 保持一致：
 * - 断点按可用宽度（vp）判定，table 见 TimetableBreakpoint；
 * - 同列时间重叠的课程按「簇」贪心分配到车道，宽度 = 1/lanes，
 *   因此两门课叠在同一节次时并排显示，不会互相压盖。
 */

export enum TimetableBreakpoint {
  COMPACT = 'compact',
  REGULAR = 'regular',
  WIDE = 'wide',
  EXPANDED = 'expanded'
}

/** < 360vp 紧凑、< 600vp 常规、< 840vp 宽、其余超宽。 */
export function breakpointOf(widthVp: number): TimetableBreakpoint {
  if (!Number.isFinite(widthVp) || widthVp < 360) { return TimetableBreakpoint.COMPACT; }
  if (widthVp < 600) { return TimetableBreakpoint.REGULAR; }
  if (widthVp < 840) { return TimetableBreakpoint.WIDE; }
  return TimetableBreakpoint.EXPANDED;
}

export class TimetableMetrics {
  /** 左侧时间轴宽度（vp）。 */
  static axisWidth(bp: TimetableBreakpoint): number {
    if (bp === TimetableBreakpoint.COMPACT) { return 34; }
    if (bp === TimetableBreakpoint.WIDE) { return 50; }
    if (bp === TimetableBreakpoint.EXPANDED) { return 56; }
    return 42;
  }

  /** 网格与表头共用的左右留白（vp）。 */
  static horizontalPadding(bp: TimetableBreakpoint): number {
    if (bp === TimetableBreakpoint.COMPACT) { return 6; }
    if (bp === TimetableBreakpoint.WIDE) { return 14; }
    if (bp === TimetableBreakpoint.EXPANDED) { return 20; }
    return 8;
  }

  /** 行高下限（vp）：紧凑档更矮，保证手机竖屏能看到足够节次。 */
  static minRowHeight(bp: TimetableBreakpoint): number {
    return bp === TimetableBreakpoint.COMPACT ? 40 : 45;
  }

  /** 课程卡标题字号（fp）。 */
  static titleSize(bp: TimetableBreakpoint): number {
    if (bp === TimetableBreakpoint.COMPACT) { return 9; }
    if (bp === TimetableBreakpoint.WIDE) { return 11; }
    if (bp === TimetableBreakpoint.EXPANDED) { return 12; }
    return 10;
  }

  /** 课程卡标题行高（fp）。 */
  static titleLine(bp: TimetableBreakpoint): number {
    if (bp === TimetableBreakpoint.COMPACT) { return 11; }
    if (bp === TimetableBreakpoint.WIDE) { return 14; }
    if (bp === TimetableBreakpoint.EXPANDED) { return 15; }
    return 13;
  }

  /** 课程卡明细字号（fp）。 */
  static detailSize(bp: TimetableBreakpoint): number {
    if (bp === TimetableBreakpoint.COMPACT) { return 8; }
    if (bp === TimetableBreakpoint.WIDE) { return 10; }
    return 9;
  }

  /** 课程卡明细行高（fp）。 */
  static detailLine(bp: TimetableBreakpoint): number {
    if (bp === TimetableBreakpoint.COMPACT) { return 10; }
    if (bp === TimetableBreakpoint.WIDE) { return 13; }
    if (bp === TimetableBreakpoint.EXPANDED) { return 14; }
    return 12;
  }

  /** 紧凑档收起「开始时间」，避免轴宽挤压节次号。 */
  static showStartTime(bp: TimetableBreakpoint): boolean {
    return bp !== TimetableBreakpoint.COMPACT;
  }

  /** 轴上的节次号字号（fp）。 */
  static axisIndexSize(bp: TimetableBreakpoint): number {
    return bp === TimetableBreakpoint.COMPACT ? 11 : (bp === TimetableBreakpoint.WIDE ? 14 : 13);
  }
}

/** 一门课的落位：lane 为第几车道（从 0 起），lanes 为该簇总车道数。 */
export interface CourseLane {
  lane: number;
  lanes: number;
}

/**
 * 计算同列重叠课程的车道分配。
 *
 * 输入是同一列（同一天、同一周）可见课程的起始/结束节次；
 * 输出 courseId → CourseLane。互不重叠的课程不产生条目（按整列宽度渲染）。
 */
export function overlapLanes(
  startSection: number[],
  endSection: number[],
  ids: number[]
): Map<number, CourseLane> {
  const result = new Map<number, CourseLane>();
  const size = ids.length;
  if (size <= 1) { return result; }

  const order: number[] = [];
  for (let i = 0; i < size; i += 1) { order.push(i); }
  order.sort((a: number, b: number): number => {
    if (startSection[a] !== startSection[b]) { return startSection[a] - startSection[b]; }
    if (endSection[a] !== endSection[b]) { return endSection[a] - endSection[b]; }
    return ids[a] - ids[b];
  });

  let cursor = 0;
  while (cursor < size) {
    let clusterEnd = endSection[order[cursor]];
    let probe = cursor + 1;
    while (probe < size && startSection[order[probe]] <= clusterEnd) {
      clusterEnd = Math.max(clusterEnd, endSection[order[probe]]);
      probe += 1;
    }
    const count = probe - cursor;
    if (count > 1) {
      const laneEnds: number[] = [];
      const laneOf: number[] = [];
      for (let k = 0; k < count; k += 1) {
        const idx = order[cursor + k];
        let lane = -1;
        for (let l = 0; l < laneEnds.length; l += 1) {
          if (laneEnds[l] < startSection[idx]) { lane = l; break; }
        }
        if (lane < 0) {
          lane = laneEnds.length;
          laneEnds.push(endSection[idx]);
        } else {
          laneEnds[lane] = endSection[idx];
        }
        laneOf.push(lane);
      }
      const lanes = laneEnds.length;
      for (let k = 0; k < count; k += 1) {
        result.set(ids[order[cursor + k]], { lane: laneOf[k], lanes: lanes });
      }
    }
    cursor = probe;
  }
  return result;
}
