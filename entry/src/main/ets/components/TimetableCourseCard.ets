import { GlassTheme, GlassCourseMaterial } from './GlassTheme';
import { GlassNoise, GlassEdge } from './FlowGlassViews';
import { TimetableBreakpoint, TimetableMetrics, CourseLane } from '../utils/TimetableLayout';

/**
 * 课程卡。
 *
 * 本轮改造点：
 * - 支持同列重叠课程的分栏：传入 [lane]/[lanes]，按 `100%/lanes` 定宽并横向平移，
 *   叠在同一节次的两门课并排显示而不是互相压盖（改造前它们共用同一个 Stack 原点）。
 * - 字号与行高由断点派生，紧凑档更小，宽屏更大。
 * - 玻璃面叠加固定种子细噪点与边缘高光；噪点与高光都在内容之下、不参与命中测试。
 */
@Component
export struct TimetableCourseCard {
  @Prop courseId: number = 0;
  @Prop name: string = '';
  @Prop details: string[] = [];
  @Prop dark: boolean = false;
  @Prop partner: boolean = false;
  @Prop currentWeek: boolean = true;
  @Prop cardBackground: string = '#EFEDF6';
  @Prop colorIndex: number = 0;
  @Prop heightPx: number = 80;
  @Prop rowStride: number = 80;
  @Prop startSection: number = 1;
  @Prop description: string = '';
  /** 第几车道（从 0 起）。 */
  @Prop lane: number = 0;
  /** 该簇总车道数：1 表示无重叠。 */
  @Prop lanes: number = 1;
  @Prop breakpoint: TimetableBreakpoint = TimetableBreakpoint.REGULAR;
  onOpen: (id: number) => void = (_id: number): void => {};

  private titleLine(): number {
    return TimetableMetrics.titleLine(this.breakpoint);
  }

  private titleLines(): number {
    const line = this.titleLine();
    const cap = this.lanes > 1 ? 2 : 3;
    return Math.max(1, Math.min(cap, Math.floor((this.heightPx - 10) / line)));
  }

  private visibleDetails(): string[] {
    const available = this.heightPx - 10 - this.titleLines() * this.titleLine();
    return this.details.slice(0, Math.max(0, Math.floor(available / TimetableMetrics.detailLine(this.breakpoint))));
  }

  /** 分栏后的横向偏移与宽度（vp）。 */
  private laneOffset(): string {
    if (this.lanes <= 1 || this.lane <= 0) { return '0vp'; }
    return `calc(${this.lane} * (100% / ${this.lanes}))`;
  }

  private laneWidth(): string {
    if (this.lanes <= 1) { return 'calc(100% - 4vp)'; }
    return `calc((100% / ${this.lanes}) - 4vp)`;
  }

  build() {
    ForEach([this.courseId], (id: number) => {
      Button() {
        Stack({ alignContent: Alignment.TopStart }) {
          // 噪点与边缘高光在文字之下
          GlassNoise({ seed: id + this.colorIndex * 31, dark: this.dark, count: 120, noiseScale: this.lanes > 1 ? 0.7 : 1 })
          GlassEdge({ dark: this.dark, radius: 14, intensity: 0.9 })
          Column() {
            Text(this.name)
              .fontSize(TimetableMetrics.titleSize(this.breakpoint))
              .lineHeight(this.titleLine())
              .fontWeight(this.dark ? 660 : 700, { enableVariableFontWeight: true })
              .fontColor(GlassTheme.courseText(this.colorIndex, this.dark))
              .fontFeature('"tnum" 1')
              .maxLines(this.titleLines())
              .textOverflow({ overflow: TextOverflow.Ellipsis })
            ForEach(this.visibleDetails(), (detail: string) => {
              Text(detail)
                .fontSize(TimetableMetrics.detailSize(this.breakpoint))
                .lineHeight(TimetableMetrics.detailLine(this.breakpoint))
                .height(TimetableMetrics.detailLine(this.breakpoint))
                .fontColor(GlassTheme.courseText(this.colorIndex, this.dark))
                .opacity(0.85)
                .fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
                .fontFeature('"tnum" 1')
                .maxLines(1)
                .textOverflow({ overflow: TextOverflow.Ellipsis })
            }, (detail: string, index: number): string => `${index}-${detail}`)
          }
          .alignItems(HorizontalAlign.Start)
          .width('100%')
          .padding({ left: this.lanes > 1 ? 3 : 4, right: this.lanes > 1 ? 3 : 4, top: 3, bottom: 3 })
          .constraintSize({ maxHeight: Math.max(1, this.heightPx - 10) })
          .clip(true)
        }
        .width('100%')
        .height('100%')
      }
      .id(this.partner ? `partner-course-card-${id}` : `course-card-${id}`)
        .type(ButtonType.Normal)
        .padding(0)
        .width(this.laneWidth())
        .height(Math.max(1, this.heightPx - 4))
        .borderRadius(14)
        .position({ x: this.laneOffset(), y: (this.startSection - 1) * this.rowStride + 2 })
        .align(Alignment.TopStart)
        .zIndex(this.currentWeek ? 1 : 0)
        .attributeModifier(new GlassCourseMaterial(this.dark, this.cardBackground))
        .opacity(this.currentWeek ? 1 : 0.45)
        .accessibilityText(this.description)
        .onClick((): void => this.onOpen(this.courseId))
    }, (id: number): string => id.toString())
  }
}
