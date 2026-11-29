class WeekSource implements IDataSource {
  private count: number = 0;
  private listeners: DataChangeListener[] = [];

  totalCount(): number { return this.count; }
  getData(index: number): number { return index + 1; }
  registerDataChangeListener(listener: DataChangeListener): void {
    if (!this.listeners.includes(listener)) { this.listeners.push(listener); }
  }
  unregisterDataChangeListener(listener: DataChangeListener): void {
    const index = this.listeners.indexOf(listener);
    if (index >= 0) { this.listeners.splice(index, 1); }
  }
  setCount(count: number): void {
    if (this.count === count) { return; }
    this.count = count;
    this.listeners.forEach((listener: DataChangeListener): void => { listener.onDataReloaded(); });
  }
}

@Component
export struct WeekPager {
  @Link week: number;
  @Prop @Watch('rangeChanged') maxWeek: number = 20;
  @Prop interactive: boolean = true;
  @BuilderParam content: (week: number) => void = this.emptyPage;
  private weeks: WeekSource = new WeekSource();

  @Builder private emptyPage(week: number) { Text(`第 ${week} 周`) }

  aboutToAppear(): void { this.rangeChanged(); }
  private rangeChanged(): void {
    const count = Math.max(1, Math.min(52, Math.floor(this.maxWeek)));
    this.week = Math.max(1, Math.min(count, this.week));
    this.weeks.setCount(count);
  }

  build() {
    Swiper() {
      LazyForEach(this.weeks, (week: number) => {
        Column() {
          this.content(week)
        }.id(`timetable-week-${week}`).width('100%').height('100%')
          .enabled(this.interactive && week === this.week)
          .accessibilityLevel(week === this.week ? 'auto' : 'no-hide-descendants')
      }, (week: number): string => week.toString())
    }.id('timetable-week-pager').width('100%').height('100%')
      .index(this.week - 1).loop(false).indicator(false).cachedCount(1)
      .disableSwipe(!this.interactive).duration(220)
      .onChange((index: number): void => {
        if (index >= 0 && index < this.weeks.totalCount()) { this.week = index + 1; }
      })
  }
}
