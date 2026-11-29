class SmallCardCourse {
  key: string = ''; name: string = ''; start: string = ''; time: string = ''; location: string = '';
}

@Entry
@Component
struct TimetableSmallCard {
  @LocalStorageProp('smallMode') smallMode: string = 'next';
  @LocalStorageProp('dateLabel') dateLabel: string = '';
  @LocalStorageProp('smallCourses') courses: SmallCardCourse[] = [];
  @LocalStorageProp('smallNextName') nextName: string = '';
  @LocalStorageProp('smallNextDetail') nextDetail: string = '';
  @LocalStorageProp('smallNextLabel') nextLabel: string = '下一节课';
  @LocalStorageProp('status') status: string = '打开晚风课表添加课程';
  @LocalStorageProp('updated') updated: string = '';
  @LocalStorageProp('dark') dark: boolean = false;

  private ink(): string { return this.dark ? '#ECE8F3' : '#302B3B'; }
  private muted(): string { return this.dark ? '#BFB7CB' : '#73697F'; }

  build() {
    Column({ space: 3 }) {
      Text(this.smallMode === 'next' ? this.nextLabel : '今日列表').fontSize(13).fontWeight(this.dark ? 560 : 600).fontColor(this.ink()).width('100%')
      Text(this.dateLabel).fontSize(10).fontWeight(this.dark ? 360 : 400).fontColor(this.muted()).fontFeature('"tnum" 1').width('100%')
      if (this.smallMode === 'next') {
        Column({ space: 6 }) {
          Text(this.nextName || this.status).fontSize(this.nextName ? 18 : 13).fontWeight(this.dark ? 460 : 500).fontColor(this.ink())
            .maxLines(3).textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')
          if (this.nextDetail) {
            Text(this.nextDetail).fontSize(11).fontWeight(this.dark ? 360 : 400).fontColor(this.muted()).fontFeature('"tnum" 1').maxLines(2).textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')
          }
        }.width('100%').layoutWeight(1).justifyContent(FlexAlign.Center).alignItems(HorizontalAlign.Start)
      } else {
        Column({ space: 1 }) {
          if (!this.courses.length) { Text(this.status).fontSize(12).fontWeight(this.dark ? 360 : 400).fontColor(this.muted()).width('100%') }
          ForEach(this.courses, (course: SmallCardCourse) => {
            Row({ space: 5 }) {
              Text(course.name).fontSize(11).lineHeight(13).fontWeight(this.dark ? 460 : 500).fontColor(this.ink()).maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
              Text(course.start).fontSize(10).lineHeight(13).fontWeight(this.dark ? 360 : 400).fontColor(this.muted()).fontFeature('"tnum" 1')
            }.width('100%').accessibilityText(`${course.name}，${course.time}，${course.location}`)
          }, (course: SmallCardCourse): string => JSON.stringify([course.key, course.name, course.start, course.location]))
        }.id('timetable-small-list').width('100%').layoutWeight(1).justifyContent(FlexAlign.Center)
      }
      Text(this.updated).fontSize(9).fontWeight(this.dark ? 360 : 400).fontColor(this.muted()).fontFeature('"tnum" 1').width('100%')
    }.id('timetable-small-card').padding(12).width('100%').height('100%').alignItems(HorizontalAlign.Start).borderRadius(20).backgroundColor(this.dark ? '#25212E' : '#F8F5FC')
    .accessibilityText(`课表小卡片，${this.smallMode === 'next' ? this.nextLabel : '今日列表'}，${this.status}。点击打开晚风课表`)
    .onClick((): void => { postCardAction(this, { action: 'router', abilityName: 'EntryAbility', params: { source: 'timetable_small_card' } }); })
  }
}
