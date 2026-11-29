import { AppData, Course, ScheduleTemplate, SectionTime, cloneData, defaultData, currentWeek, weekDates, dateText, localDate, validTime } from '../model/Models';
import { GlassTheme, GlassMaterial, GlassButton, GlassToggle } from './GlassTheme';

class ClockOccurrence {
  course: Course = new Course();
  start: number = 0;
  end: number = 0;
  week: number = 1;
}

@Component
export struct ClockPanel {
  @Prop @Watch('receiveData') data: AppData = defaultData();
  @Prop @Watch('drawAnalog') dark: boolean = false;
  @Prop saving: boolean = false;
  @Prop locked: boolean = false;
  @Prop immersive: boolean = false;
  @Prop @Watch('revealUnlock') unlockRequest: number = 0;
  onSave: (data: AppData) => void = () => {};
  onError: (message: string) => void = () => {};
  onLock: (locked: boolean) => void = () => {};
  onImmersive: (immersive: boolean) => void = () => {};
  onWide: (wide: boolean) => void = () => {};
  onExit: () => void = () => {};
  @State private controlsVisible: boolean = true;
  @State private unlockVisible: boolean = false;
  @State private wide: boolean = false;
  @State private now: number = Date.now();
  @State private ongoing: ClockOccurrence = new ClockOccurrence();
  @State private upcoming: ClockOccurrence = new ClockOccurrence();
  @State private todayCount: number = 0;
  @State private week: number = 1;
  @State private state: string = '';
  @State private detail: string = '';
  private timer: number = -1;
  private lastError: string = '';
  private dialContext: CanvasRenderingContext2D = new CanvasRenderingContext2D(new RenderingContextSettings(true));
  private dialReady: boolean = false;

  aboutToAppear(): void {
    this.tick();
    if (this.timer !== -1) { clearInterval(this.timer); }
    this.timer = setInterval(() => { this.tick(); }, 1000);
  }

  aboutToDisappear(): void {
    if (this.timer !== -1) { clearInterval(this.timer); this.timer = -1; }
    this.dialReady = false;
  }

  private tick(): void {
    this.now = Date.now();
    this.refresh();
    this.drawAnalog();
  }

  private receiveData(): void {
    if (this.data.settings.clockStyle !== 'analog') { this.dialReady = false; }
    this.tick();
  }

  private revealUnlock(): void { if (this.locked) { this.unlockVisible = true; } }

  private changeClock(style: string, seconds: boolean): void {
    if (this.locked || this.saving || !['digital', 'flip', 'analog'].includes(style)) { return; }
    if (style === this.data.settings.clockStyle && seconds === this.data.settings.clockShowSeconds) { return; }
    const next = cloneData(this.data); next.settings.clockStyle = style; next.settings.clockShowSeconds = seconds;
    this.onSave(next);
  }

  private lockClock(): void {
    if (this.saving) { return; }
    this.controlsVisible = false; this.unlockVisible = false; this.onLock(true);
  }

  private unlockClock(): void {
    this.controlsVisible = true; this.unlockVisible = false; this.onLock(false);
  }

  private text(): string { return GlassTheme.ink(this.dark); }
  private muted(): string { return GlassTheme.muted(this.dark); }
  private surface(): string { return GlassTheme.surface(this.dark); }
  private accent(): string { return GlassTheme.accent(this.dark); }
  private weight(value: number = 400): number { return this.dark ? value - 40 : value; }

  private timePart(part: string): string {
    const date = new Date(this.now);
    const value = part === 'hours' ? date.getHours() : part === 'minutes' ? date.getMinutes() : date.getSeconds();
    return value.toString().padStart(2, '0');
  }

  private drawHand(angle: number, length: number, width: number, color: string, centerX: number, centerY: number): void {
    this.dialContext.beginPath();
    this.dialContext.strokeStyle = color;
    this.dialContext.lineWidth = width;
    this.dialContext.moveTo(centerX, centerY);
    this.dialContext.lineTo(centerX + Math.cos(angle) * length, centerY + Math.sin(angle) * length);
    this.dialContext.stroke();
  }

  private drawAnalog(): void {
    if (!this.dialReady || this.data.settings.clockStyle !== 'analog') { return; }
    const width = this.dialContext.width;
    const height = this.dialContext.height;
    if (!Number.isFinite(width) || !Number.isFinite(height) || width < 24 || height < 24) { return; }
    const centerX = width / 2;
    const centerY = height / 2;
    const radius = Math.min(width, height) / 2 - 8;
    const context = this.dialContext;
    context.clearRect(0, 0, width, height);
    context.beginPath();
    context.fillStyle = this.dark ? '#2B2635' : '#F3EDF9';
    context.arc(centerX, centerY, radius, 0, Math.PI * 2);
    context.fill();
    context.lineCap = 'round';
    for (let tick = 0; tick < 60; tick++) {
      const angle = tick * Math.PI / 30 - Math.PI / 2;
      const hour = tick % 5 === 0;
      const outer = radius * 0.9;
      const inner = radius * (hour ? 0.81 : 0.87);
      context.beginPath();
      context.lineWidth = hour ? 2.5 : 1;
      context.strokeStyle = hour ? this.accent() : (this.dark ? '#6F647E' : '#C0B2D0');
      context.moveTo(centerX + Math.cos(angle) * inner, centerY + Math.sin(angle) * inner);
      context.lineTo(centerX + Math.cos(angle) * outer, centerY + Math.sin(angle) * outer);
      context.stroke();
    }
    context.textAlign = 'center';
    context.textBaseline = 'middle';
    context.fillStyle = this.muted();
    context.font = `${this.weight(500)} ${Math.max(12, radius * 0.13)}px sans-serif`;
    for (let hour = 3; hour <= 12; hour += 3) {
      const angle = hour * Math.PI / 6 - Math.PI / 2;
      context.fillText(hour.toString(), centerX + Math.cos(angle) * radius * 0.67,
        centerY + Math.sin(angle) * radius * 0.67);
    }
    const date = new Date(this.now);
    const seconds = date.getSeconds();
    const minutes = date.getMinutes() + seconds / 60;
    const hours = date.getHours() % 12 + minutes / 60;
    this.drawHand(hours * Math.PI / 6 - Math.PI / 2, radius * 0.44, Math.max(4, radius * 0.055), this.text(), centerX, centerY);
    this.drawHand(minutes * Math.PI / 30 - Math.PI / 2, radius * 0.65, Math.max(3, radius * 0.035), this.accent(), centerX, centerY);
    if (this.data.settings.clockShowSeconds) {
      this.drawHand(seconds * Math.PI / 30 - Math.PI / 2, radius * 0.75, 1.5,
        this.dark ? '#F0AACB' : '#B95582', centerX, centerY);
    }
    context.beginPath();
    context.fillStyle = this.accent();
    context.arc(centerX, centerY, Math.max(4, radius * 0.045), 0, Math.PI * 2);
    context.fill();
  }

  private report(message: string): void {
    this.state = '课表时间需要修正';
    this.detail = message;
    if (this.lastError !== message) { this.lastError = message; this.onError(message); }
  }

  private templateProblem(template: ScheduleTemplate): string {
    if (!template.times.length) { return '当前作息没有节次，请在设置中添加'; }
    for (let index = 0; index < template.times.length; index++) {
      const time = template.times[index];
      if (time.index !== index + 1 || !validTime(time.start) || !validTime(time.end) || time.end <= time.start) {
        return `第 ${index + 1} 节时间无效，请在设置中修正`;
      }
      if (index > 0 && time.start < template.times[index - 1].end) { return '当前作息的节次时间重叠，请在设置中修正'; }
    }
    return '';
  }

  private refresh(): void {
    this.ongoing = new ClockOccurrence();
    this.upcoming = new ClockOccurrence();
    this.todayCount = 0;
    // Snapshot prevents traversing parent-owned objects while finding occurrences.
    const snapshot = cloneData(this.data);
    const settings = snapshot.settings;
    const today = new Date(this.now);
    if (!Number.isInteger(settings.maxWeek) || settings.maxWeek < 1 || settings.maxWeek > 52 ||
      (!settings.startDate && (!Number.isInteger(settings.currentWeek) || settings.currentWeek < 1 || settings.currentWeek > settings.maxWeek))) {
      this.report('请先设置有效的总周数与当前周'); return;
    }
    let firstDay = 0;
    let lastDay = 0;
    try {
      this.week = currentWeek(settings, today);
      if (settings.startDate) {
        firstDay = localDate(settings.startDate).getTime();
        const last = weekDates(settings, settings.maxWeek)[6];
        last.setDate(last.getDate() + 1);
        lastDay = last.getTime();
      }
    } catch {
      this.report('开学日期无效，请在设置中修正'); return;
    }
    if (lastDay > 0 && this.now >= lastDay) {
      this.state = '本学期已结束';
      this.detail = '本学期的课程已全部结束，请在设置中调整新学期。';
      this.lastError = '';
      return;
    }
    const template = snapshot.templates.find((item: ScheduleTemplate): boolean => item.id === settings.activeScheduleId);
    if (!template) { this.report('找不到启用的作息模板，请在设置中重新启用'); return; }
    const problem = this.templateProblem(template);
    if (problem) { this.report(problem); return; }
    const invalid = snapshot.courses.some((course: Course): boolean => !Number.isInteger(course.dayIndex) || course.dayIndex < 0 || course.dayIndex > 6 ||
      !Number.isInteger(course.startSection) || !Number.isInteger(course.endSection) || course.startSection < 1 || course.endSection < course.startSection ||
      course.endSection > template.times.length || !course.weeks.length || course.weeks.some((week: number): boolean => !Number.isInteger(week) || week < 1 || week > settings.maxWeek));
    if (invalid) { this.report('有课程的星期、周数或节次超出当前设置，请先编辑课程'); return; }
    const active: ClockOccurrence[] = [];
    let next = new ClockOccurrence();
    for (let week = this.week; week <= settings.maxWeek; week++) {
      const dates = weekDates(settings, week);
      for (const course of snapshot.courses) {
        if (!course.weeks.includes(week)) { continue; }
        const day = dates[course.dayIndex];
        const startTime: SectionTime = template.times[course.startSection - 1];
        const endTime: SectionTime = template.times[course.endSection - 1];
        const start = new Date(`${dateText(day)}T${startTime.start}:00`).getTime();
        const end = new Date(`${dateText(day)}T${endTime.end}:00`).getTime();
        if (!Number.isFinite(start) || !Number.isFinite(end) || end <= start) { this.report('课程时间无法计算，请检查作息'); return; }
        if (firstDay > 0 && start < firstDay) { continue; }
        if (dateText(day) === dateText(today)) { this.todayCount++; }
        const occurrence = new ClockOccurrence();
        occurrence.course = course;
        occurrence.start = start;
        occurrence.end = end;
        occurrence.week = week;
        if (start <= this.now && end > this.now) { active.push(occurrence); }
        if (start > this.now && (next.start === 0 || start < next.start || (start === next.start && course.id < next.course.id))) { next = occurrence; }
      }
      // Every later week starts after this week's nearest future class.
      if (next.start > 0) { break; }
    }
    active.sort((left: ClockOccurrence, right: ClockOccurrence): number => left.start - right.start || left.course.id - right.course.id);
    if (active.length) { this.ongoing = active[0]; }
    this.upcoming = next;
    this.lastError = '';
    if (firstDay > this.now) {
      this.state = '学期尚未开始';
      this.detail = `${settings.startDate} 开学${next.start > 0 ? '，下一堂课已为你排好' : '，暂未安排本学期课程'}。`;
    } else if (active.length) {
      this.state = '上课中';
      this.detail = active.length > 1 ? `同时有 ${active.length} 门课，请检查课程时间冲突。` : '专注此刻，也给自己留一点从容。';
    } else if (next.start > 0) {
      this.state = this.todayCount > 0 ? '课间时光' : '今天没有课';
      this.detail = dateText(new Date(next.start)) === dateText(today) ? '下一堂课即将开始。' : '下一堂课见下方安排。';
    } else {
      this.state = this.todayCount > 0 ? '今天的课程已结束' : '今天没有课';
      this.detail = '本学期剩余教学周没有待上的课程。';
    }
  }

  private timeText(): string {
    const date = new Date(this.now);
    const base = `${date.getHours().toString().padStart(2, '0')}:${date.getMinutes().toString().padStart(2, '0')}`;
    return this.data.settings.clockShowSeconds ? `${base}:${date.getSeconds().toString().padStart(2, '0')}` : base;
  }

  private calendarText(): string {
    const date = new Date(this.now);
    const weekdays: string[] = ['星期日', '星期一', '星期二', '星期三', '星期四', '星期五', '星期六'];
    return `${dateText(date)}  ${weekdays[date.getDay()]}`;
  }

  private countdown(target: number): string {
    const seconds = Math.max(0, Math.ceil((target - this.now) / 1000));
    if (!this.data.settings.clockShowSeconds) {
      const totalMinutes = Math.ceil(seconds / 60);
      const days = Math.floor(totalMinutes / 1440);
      const hours = Math.floor((totalMinutes % 1440) / 60);
      const minutes = totalMinutes % 60;
      return `${days > 0 ? `${days}天 ` : ''}${hours.toString().padStart(2, '0')}:${minutes.toString().padStart(2, '0')}`;
    }
    const days = Math.floor(seconds / 86400);
    const hours = Math.floor((seconds % 86400) / 3600);
    const minutes = Math.floor((seconds % 3600) / 60);
    return `${days > 0 ? `${days}天 ` : ''}${hours.toString().padStart(2, '0')}:${minutes.toString().padStart(2, '0')}:${(seconds % 60).toString().padStart(2, '0')}`;
  }

  private occurrenceText(occurrence: ClockOccurrence): string {
    const start = new Date(occurrence.start);
    const end = new Date(occurrence.end);
    return `${dateText(start)}  ${start.getHours().toString().padStart(2, '0')}:${start.getMinutes().toString().padStart(2, '0')}–${end.getHours().toString().padStart(2, '0')}:${end.getMinutes().toString().padStart(2, '0')}`;
  }

  @Builder
  private digitalClock() {
    Text(this.timeText()).id('clock-time').width('100%').fontSize(this.wide ? 46 : 58).minFontSize(30).maxFontSize(this.wide ? 46 : 58).maxLines(1)
      .fontFeature('"tnum" 1').textAlign(TextAlign.Center).fontColor(this.text())
      .fontWeight(this.weight(500), { enableVariableFontWeight: true }).accessibilityText(`数字时钟，${this.timeText()}`)
  }

  @Builder
  private flipPart(part: string, label: string) {
    Column({ space: 8 }) {
      // Split-card appearance only; no flip animation is applied.
      Stack() {
        Column() {
          Blank().width('100%').height(44).backgroundColor(GlassTheme.selected(this.dark))
          Blank().width('100%').height(44).backgroundColor(GlassTheme.field(this.dark))
        }.width('100%')
        Text(this.timePart(part)).id(`clock-flip-${part}`).width('100%').padding({ left: 4, right: 4 })
          .fontSize(46).minFontSize(22).maxFontSize(46).maxLines(1).textAlign(TextAlign.Center)
          .fontFeature('"tnum" 1').fontColor(this.text()).fontWeight(this.weight(600), { enableVariableFontWeight: true })
          .accessibilityText(`${this.timePart(part)}${label}`)
      }.width('100%').height(88).borderRadius(14).clip(true)
      Text(label).fontSize(12).fontColor(this.muted()).fontWeight(this.weight(), { enableVariableFontWeight: true })
    }.layoutWeight(1)
  }

  @Builder
  private flipClock() {
    Column({ space: 12 }) {
      Row({ space: 8 }) {
        this.flipPart('hours', '时')
        this.flipPart('minutes', '分')
        if (this.data.settings.clockShowSeconds) { this.flipPart('seconds', '秒') }
      }.id('clock-flip').width('100%').alignItems(VerticalAlign.Top)
      Text(this.timeText()).id('clock-time-flip').fontSize(16).fontFeature('"tnum" 1')
        .fontColor(this.muted()).fontWeight(this.weight(), { enableVariableFontWeight: true })
        .accessibilityText(`翻页卡片时钟，${this.timeText()}`)
    }.width('100%')
  }

  @Builder
  private analogClock() {
    Column({ space: 8 }) {
      Canvas(this.dialContext).id('clock-analog').width('100%').height(this.wide ? 132 : 264)
        .accessibilityText(`指针时钟，当前时间 ${this.timeText()}`)
        .onReady(() => { this.dialReady = true; this.drawAnalog(); })
        .onAreaChange(() => { this.drawAnalog(); })
      Text(this.timeText()).id('clock-time-analog').fontSize(20).fontFeature('"tnum" 1')
        .fontColor(this.text()).fontWeight(this.weight(500), { enableVariableFontWeight: true })
    }.width('100%')
  }

  private cardOccurrence(ongoing: boolean): ClockOccurrence {
    return ongoing ? this.ongoing : this.upcoming;
  }

  @Builder
  private courseCard(ongoing: boolean) {
    Column({ space: 14 }) {
      Text(ongoing ? '正在上课' : '下一堂课').fontSize(14).fontColor(this.accent())
        .fontWeight(this.weight(500), { enableVariableFontWeight: true })
      Text(this.cardOccurrence(ongoing).course.name).id(ongoing ? 'clock-current-course' : 'clock-next-course').fontSize(24)
        .fontColor(this.text()).fontWeight(this.weight(600), { enableVariableFontWeight: true })
      Text(`第 ${this.cardOccurrence(ongoing).week} 周 · 第 ${this.cardOccurrence(ongoing).course.startSection}–${this.cardOccurrence(ongoing).course.endSection} 节`).fontSize(14).fontFeature('"tnum" 1')
        .fontColor(this.muted()).fontWeight(this.weight(), { enableVariableFontWeight: true })
      Text(this.occurrenceText(this.cardOccurrence(ongoing))).fontSize(15).fontFeature('"tnum" 1')
        .fontColor(this.text()).fontWeight(this.weight(), { enableVariableFontWeight: true })
      if (this.data.settings.showTeacher && this.cardOccurrence(ongoing).course.teacher) {
        Text(`教师：${this.cardOccurrence(ongoing).course.teacher}`).fontSize(15).fontColor(this.muted()).fontWeight(this.weight(), { enableVariableFontWeight: true })
      }
      if (this.data.settings.showLocation && this.cardOccurrence(ongoing).course.location) {
        Text(`地点：${this.cardOccurrence(ongoing).course.location}`).fontSize(15).fontColor(this.muted()).fontWeight(this.weight(), { enableVariableFontWeight: true })
      }
      if (this.data.settings.showRemark && this.cardOccurrence(ongoing).course.remark) {
        Text(this.cardOccurrence(ongoing).course.remark).fontSize(14).fontColor(this.muted()).fontWeight(this.weight(), { enableVariableFontWeight: true })
      }
      Text(ongoing ? '距离下课' : '距离上课').fontSize(13).fontColor(this.muted()).fontWeight(this.weight(), { enableVariableFontWeight: true })
      Text(this.countdown(ongoing ? this.cardOccurrence(ongoing).end : this.cardOccurrence(ongoing).start)).id(ongoing ? 'clock-current-countdown' : 'clock-next-countdown')
        .width('100%').fontSize(36).minFontSize(20).maxFontSize(36).maxLines(1).fontFeature('"tnum" 1')
        .fontWeight(this.weight(500), { enableVariableFontWeight: true }).fontColor(this.accent())
        .accessibilityText(`${ongoing ? '距离下课' : '距离上课'}，${this.countdown(ongoing ? this.cardOccurrence(ongoing).end : this.cardOccurrence(ongoing).start)}，${this.data.settings.clockShowSeconds ? '时分秒' : '时分'}`)
    }.id(ongoing ? 'clock-current-card' : 'clock-next-card').width('100%').padding(22).alignItems(HorizontalAlign.Start)
      .borderRadius(26).attributeModifier(new GlassMaterial(this.dark, false, ongoing ? GlassTheme.selected(this.dark) : this.surface()))
  }

  @Builder
  private clockFace() {
    Column({ space: this.wide ? 8 : 12 }) {
          Text(this.calendarText()).id('clock-date').fontSize(this.wide ? 14 : 16).fontFeature('"tnum" 1')
            .fontColor(this.muted()).fontWeight(this.weight(), { enableVariableFontWeight: true })
          if (this.data.settings.clockStyle === 'analog') { this.analogClock() }
          else if (this.data.settings.clockStyle === 'flip') { this.flipClock() }
          else { this.digitalClock() }
          Text(`${this.data.settings.semesterYear || '本学期'} · 第 ${this.data.settings.semesterTerm} 学期 · 第 ${this.week} 周`)
            .id('clock-term').fontSize(this.wide ? 12 : 14).fontFeature('"tnum" 1').fontColor(this.muted()).fontWeight(this.weight(), { enableVariableFontWeight: true })
    }.id('clock-face').width('100%').padding({ left: 16, right: 16, top: this.wide ? 12 : 30, bottom: this.wide ? 12 : 30 })
      .borderRadius(28).attributeModifier(new GlassMaterial(this.dark, true))
  }

  @Builder
  private courseContent() {
    Column({ space: 20 }) {
      Column({ space: 8 }) {
          Text(this.state).id('clock-status').fontSize(20).fontColor(this.accent()).fontWeight(this.weight(600), { enableVariableFontWeight: true })
          Text(this.detail).id('clock-status-detail').fontSize(15).fontColor(this.muted()).fontWeight(this.weight(), { enableVariableFontWeight: true })
          if (!this.data.settings.startDate) {
            Text('未设置开学日期，按手动当前周计算；跨周后请更新当前周。').fontSize(13).fontColor(this.muted())
              .fontWeight(this.weight(), { enableVariableFontWeight: true })
          }
      }.width('100%').alignItems(HorizontalAlign.Start).padding({ left: 6, right: 6 })
      if (this.ongoing.start > 0) { this.courseCard(true) }
      if (this.upcoming.start > 0) { this.courseCard(false) }
    }.id('clock-course-content').width('100%')
  }

  @Builder
  private controls() {
    Flex({ wrap: FlexWrap.Wrap, alignItems: ItemAlign.Center }) {
      ForEach(['digital', 'flip', 'analog'], (style: string) => {
        Button(style === 'digital' ? '数字' : style === 'flip' ? '翻页' : '指针').id(`clock-style-${style}`)
          .height(44).margin({ right: 6, bottom: 6 }).fontSize(13).fontWeight(this.weight())
          .attributeModifier(new GlassButton(this.dark, this.data.settings.clockStyle === style)).enabled(!this.saving)
          .accessibilityText(`${style === 'digital' ? '数字' : style === 'flip' ? '翻页' : '指针'}时钟，${this.data.settings.clockStyle === style ? '已选择' : '未选择'}`)
          .onClick((): void => { this.changeClock(style, this.data.settings.clockShowSeconds); })
      })
      Row({ space: 6 }) {
        Text('显示秒').fontSize(13).fontColor(this.text()).fontWeight(this.weight(), { enableVariableFontWeight: true })
        Toggle({ type: ToggleType.Switch, isOn: this.data.settings.clockShowSeconds }).id('clock-seconds')
          .attributeModifier(new GlassToggle(this.dark))
          .enabled(!this.saving).accessibilityText('时钟显示秒')
          .onChange((seconds: boolean): void => { this.changeClock(this.data.settings.clockStyle, seconds); })
      }.height(44).margin({ right: 8, bottom: 6 })
      if (!this.wide) {
        Button(this.immersive ? '恢复窗口' : '全屏').id('clock-immersive').height(44).fontSize(13).fontWeight(this.weight())
          .margin({ right: 6, bottom: 6 }).attributeModifier(new GlassButton(this.dark)).enabled(!this.saving)
          .onClick((): void => { this.onImmersive(!this.immersive); })
      }
      Button('锁定').id('clock-lock').height(44).fontSize(13).fontWeight(this.weight())
        .margin({ right: 6, bottom: 6 }).attributeModifier(new GlassButton(this.dark)).enabled(!this.saving)
        .onClick((): void => { this.lockClock(); })
      Button('隐藏控件').id('clock-hide-controls').height(44).fontSize(13).fontWeight(this.weight())
        .margin({ right: 6, bottom: 6 }).attributeModifier(new GlassButton(this.dark)).enabled(!this.saving)
        .onClick((): void => { this.controlsVisible = false; })
      Button('退出时钟').id('clock-exit').height(44).fontSize(13).fontWeight(this.weight())
        .margin({ bottom: 6 }).attributeModifier(new GlassButton(this.dark)).enabled(!this.saving).onClick(this.onExit)
    }.id('clock-controls').width('100%').padding({ left: 16, right: 16, top: 10 })
  }

  build() {
    Column() {
      if (this.controlsVisible && !this.locked) { this.controls() }
      Stack({ alignContent: Alignment.BottomEnd }) {
        if (this.wide) {
          Row({ space: 20 }) {
            Scroll() { this.clockFace() }.id('clock-face-scroll').layoutWeight(1).height('100%').enableScrollInteraction(!this.locked)
              .align(Alignment.TopStart)
            Scroll() { this.courseContent() }.id('clock-courses-scroll').layoutWeight(1).height('100%').enableScrollInteraction(!this.locked)
          }.id('clock-layout-wide').width('100%').height('100%').padding({ left: 16, right: 16, top: 12, bottom: 20 })
            .onClick((): void => { if (!this.locked) { this.controlsVisible = true; } })
        } else {
          Scroll() {
            Column({ space: 20 }) { this.clockFace(); this.courseContent() }
              .width('100%').padding({ left: 16, right: 16, top: 18, bottom: 32 })
          }.id('clock-layout-portrait').width('100%').height('100%').enableScrollInteraction(!this.locked)
            .onClick((): void => { if (!this.locked) { this.controlsVisible = true; } })
        }
        if (this.locked) {
          Button('').id('clock-locked-cover').type(ButtonType.Normal).width('100%').height('100%')
            .backgroundColor(Color.Transparent).accessibilityText('时钟已锁定，点击显示解锁按钮')
            .onClick((): void => { this.unlockVisible = true; })
          if (this.unlockVisible) {
            Button('解锁时钟').id('clock-unlock').height(48).margin(20).fontWeight(this.weight(500))
              .attributeModifier(new GlassButton(this.dark, true)).onClick((): void => { this.unlockClock(); })
          }
        }
      }.layoutWeight(1).width('100%')
      if (this.locked) {
        Text('时钟已锁定 · 点击画面或按返回显示解锁按钮').id('clock-lock-status').fontSize(13).fontColor(this.muted())
          .fontWeight(this.weight(), { enableVariableFontWeight: true }).width('100%').padding(12)
      } else if (!this.controlsVisible) {
        Button('显示控件').id('clock-show-controls').height(44).margin({ bottom: 8 }).fontWeight(this.weight())
          .attributeModifier(new GlassButton(this.dark)).onClick((): void => { this.controlsVisible = true; })
      }
    }.id('clock-panel').width('100%').height('100%')
      .onSizeChange((_: SizeOptions, size: SizeOptions): void => {
        const wide = Number(size.width) > Number(size.height);
        if (wide !== this.wide) { this.wide = wide; this.onWide(wide); }
      })
  }
}
