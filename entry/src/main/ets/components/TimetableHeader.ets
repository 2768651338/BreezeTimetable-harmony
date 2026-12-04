import { common } from '@kit.AbilityKit';
import { Course } from '../model/Models';
import { GlassTheme } from './GlassTheme';
import { GlassNoise } from './FlowGlassViews';
import { TimetableBreakpoint, TimetableMetrics } from '../utils/TimetableLayout';

/**
 * 顶部星期行（玻璃表头）。
 *
 * 关键约束：月份块的宽度、左右留白必须与网格使用同一组 [TimetableMetrics] 值，
 * 否则表头 7 列与下方 7 天列会错位——这正是改造前 44vp/10vp 对 42vp/8vp 的偏差来源。
 */
@Component
export struct TimetableHeader {
  @Prop weekDates: Date[];
  @Prop todayIndex: number = -1;
  @Prop weekStartsOnSunday: boolean = false;
  @Prop dark: boolean = false;
  @Prop breakpoint: TimetableBreakpoint = TimetableBreakpoint.REGULAR;
  @Prop accentColor: string = '#3C77BA';
  @Prop inkColor: string = '#17233B';
  @Prop mutedColor: string = '#586B88';
  @Prop backgroundEnabled: boolean = false;

  private dayLabels(): string[] {
    return this.weekStartsOnSunday
      ? ['日', '一', '二', '三', '四', '五', '六']
      : ['一', '二', '三', '四', '五', '六', '日'];
  }

  private isToday(date: Date): boolean {
    const now = new Date();
    return date.getFullYear() === now.getFullYear() && date.getMonth() === now.getMonth()
      && date.getDate() === now.getDate();
  }

  build() {
    Row() {
      // 月份块：宽度与网格时间轴一致
      Column({ space: 2 }) {
        Text(`${this.weekDates.length ? this.weekDates[0].getMonth() + 1 : new Date().getMonth() + 1}`)
          .fontSize(TimetableHeaderSize.month(this.breakpoint))
          .fontColor(this.inkColor)
          .fontFeature('"tnum" 1')
          .fontWeight(this.dark ? 660 : 700, { enableVariableFontWeight: true })
        Text('月').fontSize(9).fontColor(this.mutedColor)
          .fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
      }
      .width(TimetableMetrics.axisWidth(this.breakpoint))
      .justifyContent(FlexAlign.Center)

      ForEach(this.weekDates, (date: Date, day: number) => {
        Column({ space: 2 }) {
          Text(this.dayLabels()[day] ?? '')
            .fontSize(TimetableHeaderSize.day(this.breakpoint))
            .fontColor(this.isToday(date) ? this.accentColor : this.mutedColor)
            .fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
          Text(`${date.getDate()}`)
            .id(`week-date-${day}`)
            .fontSize(TimetableHeaderSize.date(this.breakpoint))
            .fontFeature('"tnum" 1')
            .fontWeight((this.isToday(date) ? 600 : 400) - (this.dark ? 40 : 0), { enableVariableFontWeight: true })
            .fontColor(this.isToday(date) ? '#FFFFFF' : this.mutedColor)
            .width(TimetableHeaderSize.pill(this.breakpoint))
            .height(TimetableHeaderSize.pill(this.breakpoint))
            .textAlign(TextAlign.Center)
            .borderRadius(8)
            .backgroundColor(this.isToday(date) ? GlassTheme.today(this.dark) : Color.Transparent)
        }
        .layoutWeight(1)
      }, (date: Date): string => `${date.getFullYear()}-${date.getMonth()}-${date.getDate()}`)
    }
    .padding({
      left: TimetableMetrics.horizontalPadding(this.breakpoint),
      right: TimetableMetrics.horizontalPadding(this.breakpoint),
      top: 4,
      bottom: 4
    })
    .width('100%')
    .backgroundColor(this.backgroundEnabled ? (this.dark ? '#66181D26' : '#73FFFFFF') : Color.Transparent)
    .borderRadius(14)
  }
}

class TimetableHeaderSize {
  static month(bp: TimetableBreakpoint): number {
    return bp === TimetableBreakpoint.COMPACT ? 15 : 17;
  }

  static day(bp: TimetableBreakpoint): number {
    if (bp === TimetableBreakpoint.COMPACT) { return 11; }
    if (bp === TimetableBreakpoint.WIDE) { return 13; }
    if (bp === TimetableBreakpoint.EXPANDED) { return 14; }
    return 12;
  }

  static date(bp: TimetableBreakpoint): number {
    return (bp === TimetableBreakpoint.COMPACT || bp === TimetableBreakpoint.REGULAR) ? 12 : 13;
  }

  static pill(bp: TimetableBreakpoint): number {
    return bp === TimetableBreakpoint.COMPACT ? 22 : 26;
  }
}

/** 课程卡内容布局参数（供卡片组件复用，避免重复计算）。 */
export class CourseCardMetrics {
  static titleLines(heightPx: number, breakpoint: TimetableBreakpoint): number {
    const line = TimetableMetrics.titleLine(breakpoint);
    return Math.max(1, Math.min(3, Math.floor((heightPx - 10) / line)));
  }

  static visibleDetails(course: Course, heightPx: number, breakpoint: TimetableBreakpoint, details: string[]): string[] {
    const line = TimetableMetrics.titleLine(breakpoint);
    const detailLine = TimetableMetrics.detailLine(breakpoint);
    const available = heightPx - 10 - CourseCardMetrics.titleLines(heightPx, breakpoint) * line;
    return details.slice(0, Math.max(0, Math.floor(available / detailLine)));
  }
}
