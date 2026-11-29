import { GlassTheme, GlassCourseMaterial } from './GlassTheme';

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
  onOpen: (id: number) => void = (_id: number): void => {};

  private titleLines(): number { return Math.max(1, Math.min(3, Math.floor((this.heightPx - 10) / 13))); }
  private visibleDetails(): string[] {
    const available = this.heightPx - 10 - this.titleLines() * 13;
    return this.details.slice(0, Math.max(0, Math.floor(available / 12)));
  }

  build() {
    ForEach([this.courseId], (id: number) => {
      Button() {
        Column() {
          Text(this.name).fontSize(10).lineHeight(13)
            .fontWeight(this.dark ? 660 : 700, { enableVariableFontWeight: true })
            .fontColor(GlassTheme.courseText(this.colorIndex, this.dark)).fontFeature('"tnum" 1')
            .maxLines(this.titleLines()).textOverflow({ overflow: TextOverflow.Ellipsis })
          ForEach(this.visibleDetails(), (detail: string) => {
            Text(detail).fontSize(9).lineHeight(12).height(12).fontColor(GlassTheme.courseText(this.colorIndex, this.dark)).opacity(0.85)
              .fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
              .fontFeature('"tnum" 1').maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis })
          }, (detail: string, index: number): string => `${index}-${detail}`)
        }.alignItems(HorizontalAlign.Start).width('100%').constraintSize({ maxHeight: Math.max(1, this.heightPx - 10) }).clip(true)
      }.id(this.partner ? `partner-course-card-${id}` : `course-card-${id}`)
        .type(ButtonType.Normal).padding({ left: 4, right: 4, top: 3, bottom: 3 })
        .width('calc(100% - 4vp)').height(Math.max(1, this.heightPx - 4)).borderRadius(14)
        .position({ x: 2, y: (this.startSection - 1) * this.rowStride + 2 }).align(Alignment.TopStart)
        .zIndex(this.currentWeek ? 1 : 0).attributeModifier(new GlassCourseMaterial(this.dark, this.cardBackground))
        .opacity(this.currentWeek ? 1 : 0.45).accessibilityText(this.description)
        .onClick((): void => this.onOpen(this.courseId))
    }, (id: number): string => id.toString())
  }
}
