class TimetableCardCourse {
  key: string = '';
  name: string = '';
  time: string = '';
  location: string = '';
}

@Entry
@Component
struct TimetableCard {
  @LocalStorageProp('heading') heading: string = '今日课表';
  @LocalStorageProp('dateLabel') dateLabel: string = '';
  @LocalStorageProp('todayCount') todayCount: number = 0;
  @LocalStorageProp('courses') courses: TimetableCardCourse[] = [];
  @LocalStorageProp('nextName') nextName: string = '暂无后续课程';
  @LocalStorageProp('nextDetail') nextDetail: string = '';
  @LocalStorageProp('status') status: string = '打开晚风课表添加课程';
  @LocalStorageProp('updated') updated: string = '';
  @LocalStorageProp('dark') dark: boolean = false;

  private foreground(): string { return this.dark ? '#ECE8F3' : '#302B3B'; }
  private muted(): string { return this.dark ? '#BFB7CB' : '#73697F'; }
  private weight(value: number): number { return this.dark ? value - 40 : value; }

  build() {
    Column({ space: 3 }) {
      Row() {
        Text(this.heading).fontSize(14).fontWeight(this.weight(600)).fontColor(this.foreground())
        Blank()
        Text(this.dateLabel).fontSize(12).fontWeight(this.dark ? 360 : 400).fontColor(this.muted()).fontFeature('"tnum" 1')
      }.width('100%')
      Text(this.status).fontSize(10).lineHeight(12).fontWeight(this.dark ? 360 : 400).fontColor(this.muted()).fontFeature('"tnum" 1').maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')
      Column({ space: this.courses.length > 3 ? 1 : 3 }) {
        ForEach(this.courses, (course: TimetableCardCourse) => {
          Row({ space: 8 }) {
            Text(course.time).fontSize(this.courses.length > 3 ? 9 : 10).lineHeight(13).fontWeight(this.dark ? 360 : 400).fontFeature('"tnum" 1').fontColor(this.muted()).width(75)
            Column({ space: 1 }) {
              Text(course.name).fontSize(this.courses.length > 3 ? 11 : 12).lineHeight(this.courses.length > 3 ? 13 : 14).fontWeight(this.weight(500)).fontColor(this.foreground())
                .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')
              if (course.location && this.courses.length <= 3) {
                Text(course.location).fontSize(10).fontWeight(this.dark ? 360 : 400).fontColor(this.muted()).maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')
              }
            }.layoutWeight(1).alignItems(HorizontalAlign.Start)
          }.width('100%').accessibilityText(`${course.name}，${course.time}，${course.location}`)
        }, (course: TimetableCardCourse): string => JSON.stringify([course.key, course.name, course.time, course.location]))
      }.id('timetable-wide-list').width('100%').layoutWeight(1).justifyContent(FlexAlign.Center).clip(true)
      if (this.courses.length <= 3) { Column({ space: 3 }) {
        Row({ space: 6 }) {
          Text('下一堂').fontSize(10).fontWeight(this.dark ? 360 : 400).fontColor(this.muted())
          Text(this.nextName).fontSize(12).fontWeight(this.weight(500)).fontColor(this.foreground())
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).layoutWeight(1)
        }.width('100%')
        if (this.nextDetail && this.courses.length <= 3) {
          Text(this.nextDetail).fontSize(10).fontWeight(this.dark ? 360 : 400).fontColor(this.muted()).fontFeature('"tnum" 1')
            .maxLines(1).textOverflow({ overflow: TextOverflow.Ellipsis }).width('100%')
        }
      }.padding(5).width('100%').borderRadius(10).backgroundColor(this.dark ? '#2B2634' : '#EEE9F5') }
      Text(this.updated).fontSize(9).fontWeight(this.dark ? 360 : 400).fontColor(this.muted()).width('100%').textAlign(TextAlign.End).fontFeature('"tnum" 1')
    }
    .id('timetable-wide-card')
    .padding(10)
    .width('100%')
    .height('100%')
    .alignItems(HorizontalAlign.Start)
    .backgroundColor(this.dark ? '#25212E' : '#F8F5FC')
    .borderRadius(20)
    .accessibilityText(`${this.heading}，${this.status}，下一堂${this.nextName}，${this.nextDetail}。点击打开晚风课表`)
    .onClick((): void => {
      postCardAction(this, { action: 'router', abilityName: 'EntryAbility', params: { source: 'timetable_card' } });
    })
  }
}
