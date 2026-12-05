import { AppData, Exam, SectionTime, ScheduleTemplate, defaultData, dateText, weekDates } from '../model/Models';
import { examSection, upcomingExamCount } from '../services/ExamSchedule';
import { GlassTheme } from './GlassTheme';

@Component
export struct ExamSummary {
  @Prop exams: Exam[] = [];
  @Prop dark: boolean = false;
  onManage: () => void = () => {};
  @State private now: number = Date.now();
  private timer: number = -1;

  aboutToAppear(): void { this.now = Date.now(); this.timer = setInterval((): void => { this.now = Date.now(); }, 30000); }
  aboutToDisappear(): void { if (this.timer >= 0) { clearInterval(this.timer); this.timer = -1; } }

  build() {
    Button() {
      Text(`未来 30 天还有 ${upcomingExamCount(this.exams, this.now)} 场考试，点击管理查看全部`).id('exam-upcoming-count')
        .fontSize(12).fontFeature('"tnum" 1').fontColor(GlassTheme.accent(this.dark))
        .fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).textAlign(TextAlign.Center)
    }.id('exam-upcoming-summary').type(ButtonType.Normal).width('100%').padding({ top: 4, bottom: 4, left: 16, right: 16 })
      .backgroundColor(Color.Transparent).onClick((): void => { this.onManage(); })
  }
}

@Component
export struct ExamGrid {
  @Prop data: AppData = defaultData();
  @Prop week: number = 1;
  @Prop dark: boolean = false;
  @Prop spacing: number = 4;
  @Prop rowHeight: number = 76;
  /** 滚动信号：正数向上、负数向下，首页据此收起切换栏。 */
  onScroll: (offsetY: number) => void = (): void => {};
  onManage: () => void = () => {};
  private ink(): string { return GlassTheme.ink(this.dark); }
  private muted(): string { return GlassTheme.muted(this.dark); }
  private surface(): string { return GlassTheme.surface(this.dark); }
  private accent(): string { return GlassTheme.accent(this.dark); }
  private times(): SectionTime[] {
    const template = this.data.templates.find((item: ScheduleTemplate): boolean => item.id === this.data.settings.activeScheduleId) || this.data.templates[0];
    return template ? template.times : [];
  }
  private cell(day: number, section: number): Exam[] {
    const date = dateText(weekDates(this.data.settings, this.week)[day]);
    return this.data.exams.filter((exam: Exam): boolean => exam.examDate === date && examSection(exam, this.times()) === section)
      .sort((left: Exam, right: Exam): number => left.startTime === right.startTime ? left.id - right.id : left.startTime < right.startTime ? -1 : 1);
  }
  private label(day: number, section: number): string {
    const exams = this.cell(day, section); const date = dateText(weekDates(this.data.settings, this.week)[day]);
    return exams.length ? `${date}，第${section}节，${exams.length}场考试，${exams.slice(0, 3).map((exam: Exam): string => `${exam.courseName} ${exam.startTime}`).join('，')}，点击管理全部考试` :
      `${date}，第${section}节暂无考试，点击管理考试`;
  }
  private open(day: number, section: number): void {
    const exams = this.cell(day, section);
    if (exams.length < 2) { this.onManage(); return; }
    ActionSheet.show({ title: '此时段的考试', message: `${exams.length} 场考试，选择后进入考试管理`,
      sheets: exams.map((exam: Exam): SheetInfo => ({ title: `${exam.courseName} · ${exam.startTime}–${exam.endTime}`, action: (): void => { this.onManage(); } })) });
  }

  build() {
    Column({ space: 10 }) {
      Scroll() {
        Row() {
          Column({ space: this.spacing }) {
            ForEach(this.times(), (time: SectionTime) => {
              Column() {
                Text(time.index.toString()).fontSize(13).fontFeature('"tnum" 1').fontColor(this.muted())
                  .fontWeight(this.dark ? 560 : 600, { enableVariableFontWeight: true })
              }.width(42).height(this.rowHeight).justifyContent(FlexAlign.Center)
            }, (time: SectionTime): string => time.index.toString())
          }
          ForEach([0, 1, 2, 3, 4, 5, 6], (day: number) => {
            Column({ space: 0 }) {
              ForEach(this.times(), (time: SectionTime) => {
                Button() {
                  Column({ space: 2 }) {
                    if (this.cell(day, time.index).length) {
                      Text(this.cell(day, time.index).length > 1 ? `${this.cell(day, time.index).length} 场考试` : `考 ${this.cell(day, time.index)[0].courseName}`)
                        .id(`exam-grid-label-${day}-${time.index}`)
                        .fontSize(10).lineHeight(12).fontColor(this.ink()).maxLines(this.rowHeight < 60 ? 2 : 3).textOverflow({ overflow: TextOverflow.Ellipsis })
                        .fontWeight(this.dark ? 510 : 550, { enableVariableFontWeight: true }).fontFeature('"tnum" 1')
                      Text(this.cell(day, time.index)[0].startTime).fontSize(9).lineHeight(10).height(10).maxLines(1).fontFeature('"tnum" 1').fontColor(this.accent())
                        .fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
                    }
                  }.width('100%').constraintSize({ maxHeight: Math.max(1, this.rowHeight - 8) }).clip(true).alignItems(HorizontalAlign.Start)
                }.id(`exam-grid-cell-${day}-${time.index}`).type(ButtonType.Normal).width('100%').height(this.rowHeight).padding(4)
                  .margin({ bottom: this.spacing }).borderRadius(14).backgroundColor(this.cell(day, time.index).length ? GlassTheme.selected(this.dark) : GlassTheme.quietSurface(this.dark))
                  .accessibilityText(this.label(day, time.index)).onClick((): void => { this.open(day, time.index); })
              }, (time: SectionTime): string => time.index.toString())
            }.padding({ left: 1.5, right: 1.5 }).layoutWeight(1)
          })
        }.width('100%').padding({ left: 8, right: 8, top: 2, bottom: 86 }).alignItems(VerticalAlign.Top)
      }.id('exam-week-grid').layoutWeight(1).width('100%')
        .onDidScroll((_x: number, y: number, _state: ScrollState): void => { this.onScroll(y); })
    }.id('exam-grid-panel').width('100%').height('100%')
  }
}
