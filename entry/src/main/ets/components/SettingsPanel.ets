import { AppData, ScheduleTemplate, SectionTime, Course, cloneData, defaultData, localDate, dateText, validTime } from '../model/Models';
import { GlassTheme, GlassButton, GlassInput, GlassToggle } from './GlassTheme';

@Component
export struct SettingsPanel {
  @Prop @Watch('receiveData') data: AppData = defaultData();
  @Prop dark: boolean = false;
  @Prop section: string = 'all';
  onSave: (data: AppData) => void = () => {};
  onError: (message: string) => void = () => {};
  onDirty: (dirty: boolean) => void = () => {};
  // Theme application belongs to the parent's successful-save path.
  onTheme: (mode: string) => void = () => {};
  @State private draft: AppData = defaultData();
  @State private maxWeekText: string = '20';
  @State private currentWeekText: string = '1';
  @State private selectedId: number = 1;
  @State private dirty: boolean = false;
  @State private externalChange: boolean = false;
  @State private discardConfirm: boolean = false;
  @State private deleteId: number = -1;
  @State private focusedId: string = '';
  @State private error: string = '';
  @State private datePickerOpen: boolean = false;
  private datePickerGeneration: number = 0;
  private baseline: string = '';
  private submitted: string = '';
  private submittedDraft: string = '';

  aboutToAppear(): void { this.reload(); }

  aboutToDisappear(): void {
    this.datePickerGeneration++;
    this.datePickerOpen = false;
  }

  private signature(data: AppData): string {
    const normalized = cloneData(data);
    // Cloud acknowledgements update metadata without changing the settings draft.
    normalized.settings.cloudUpdatedAt = 0;
    return JSON.stringify(normalized.settings) + JSON.stringify(normalized.templates);
  }

  private fingerprint(): string {
    return this.signature(this.data);
  }

  private receiveData(): void {
    if (this.submitted && this.fingerprint() === this.submitted) {
      this.submitted = '';
      if (this.draftSignature() === this.submittedDraft) { this.reload(); }
      else {
        this.baseline = this.fingerprint();
        this.externalChange = false;
        this.setDirty(true);
      }
    } else if (!this.dirty) { this.reload(); }
    else if (this.fingerprint() !== this.baseline) { this.externalChange = true; }
  }

  private draftSignature(): string {
    return this.signature(this.draft) + this.maxWeekText + '/' + this.currentWeekText;
  }

  private reload(): void {
    this.datePickerGeneration++;
    this.datePickerOpen = false;
    this.draft = cloneData(this.data);
    this.maxWeekText = this.draft.settings.maxWeek.toString();
    this.currentWeekText = this.draft.settings.currentWeek.toString();
    this.selectedId = this.draft.settings.activeScheduleId;
    if (!this.draft.templates.some((item: ScheduleTemplate): boolean => item.id === this.selectedId)) {
      this.selectedId = this.draft.templates.length ? this.draft.templates[0].id : -1;
    }
    this.baseline = this.fingerprint();
    this.externalChange = false;
    this.deleteId = -1;
    this.discardConfirm = false;
    this.submitted = '';
    this.error = '';
    this.setDirty(false);
  }

  private setDirty(value: boolean): void {
    this.dirty = value;
    this.onDirty(value);
  }

  private refreshDirty(): void {
    this.setDirty(this.signature(this.draft) !== this.baseline ||
      this.maxWeekText !== this.data.settings.maxWeek.toString() ||
      this.currentWeekText !== this.data.settings.currentWeek.toString());
  }

  private changed(next: AppData): void {
    if (this.signature(next) === this.signature(this.draft)) { return; }
    this.draft = next;
    this.discardConfirm = false;
    this.error = '';
    this.refreshDirty();
  }

  private fail(message: string): void {
    this.error = message;
    this.onError(message);
  }

  private text(): string { return GlassTheme.ink(this.dark); }
  private muted(): string { return GlassTheme.muted(this.dark); }
  private surface(): string { return GlassTheme.surface(this.dark); }
  private field(): string { return GlassTheme.field(this.dark); }
  private accent(): string { return GlassTheme.accent(this.dark); }
  private weight(value: number = 400): number { return this.dark ? value - 40 : value; }

  private changeText(field: string, value: string): void {
    const next = cloneData(this.draft);
    if (field === 'startDate') { next.settings.startDate = value; }
    if (field === 'year') { next.settings.semesterYear = value; }
    if (field === 'name') {
      const template = next.templates.find((item: ScheduleTemplate): boolean => item.id === this.selectedId);
      if (template) { template.name = value; }
    }
    this.changed(next);
  }

  private chooseStartDate(): void {
    if (this.datePickerOpen) { return; }
    let selected = new Date();
    const entered = this.draft.settings.startDate.trim();
    if (entered) {
      try { selected = localDate(entered); }
      catch { /* An incomplete text draft stays unchanged unless the user confirms a date. */ }
    }
    const generation = ++this.datePickerGeneration;
    const fingerprint = this.fingerprint();
    this.datePickerOpen = true;
    try {
      this.getUIContext().showDatePickerDialog({
        start: new Date(1900, 0, 1), end: new Date(2100, 11, 31), selected: selected,
        lunar: false, lunarSwitch: false, showTime: false,
        backgroundColor: this.surface(), backgroundBlurStyle: BlurStyle.NONE,
        textStyle: { color: this.muted(), font: { size: 16, weight: this.weight() } },
        selectedTextStyle: { color: this.accent(), font: { size: 20, weight: this.weight(500) } },
        disappearTextStyle: { color: this.muted(), font: { size: 14, weight: this.weight() } },
        acceptButtonStyle: { fontColor: this.accent(), fontWeight: this.weight(500) },
        cancelButtonStyle: { fontColor: this.text(), fontWeight: this.weight() },
        onDateAccept: (value: Date): void => {
          if (generation !== this.datePickerGeneration) { return; }
          this.datePickerOpen = false;
          if (this.externalChange || this.fingerprint() !== fingerprint) {
            this.fail('设置已更新，请重新载入后选择开学日期'); return;
          }
          if (!Number.isFinite(value.getTime())) { this.fail('未能取得所选日期，请重新选择'); return; }
          this.changeText('startDate', dateText(value));
        },
        onCancel: (): void => {
          if (generation === this.datePickerGeneration) { this.datePickerOpen = false; }
        }
      });
    } catch {
      this.datePickerOpen = false;
      this.fail('未能打开日期选择器，可重试或手动填写日期');
    }
  }

  private changeFlag(field: string, value: boolean): void {
    const next = cloneData(this.draft);
    if (field === 'sunday') { next.settings.weekStartsOnSunday = value; }
    if (field === 'teacher') { next.settings.showTeacher = value; }
    if (field === 'location') { next.settings.showLocation = value; }
    if (field === 'remark') { next.settings.showRemark = value; }
    if (field === 'otherWeek') { next.settings.showOtherWeek = value; }
    if (field === 'time') { next.settings.showTimeInfo = value; }
    if (field === 'seconds') { next.settings.clockShowSeconds = value; }
    this.changed(next);
  }

  private selectTheme(mode: string): void {
    const next = cloneData(this.draft);
    next.settings.themeMode = mode;
    this.changed(next);
  }

  private selectClockStyle(style: string): void {
    if (!['digital', 'flip', 'analog'].includes(style)) { this.fail('请选择有效的课程时钟样式'); return; }
    const next = cloneData(this.draft);
    next.settings.clockStyle = style;
    this.changed(next);
  }

  private selectTerm(term: number): void {
    const next = cloneData(this.draft);
    next.settings.semesterTerm = term;
    this.changed(next);
  }

  private selectedTemplate(): ScheduleTemplate {
    const template = this.draft.templates.find((item: ScheduleTemplate): boolean => item.id === this.selectedId);
    return template ? template : new ScheduleTemplate();
  }

  private templateLabel(id: number): string {
    const template = this.draft.templates.find((item: ScheduleTemplate): boolean => item.id === id);
    if (!template) { return ''; }
    return `${template.name || '未命名作息'}${id === this.draft.settings.activeScheduleId ? ' · 已启用' : ''}${template.isDefault ? ' · 默认' : ''}`;
  }

  private requiredSections(): number {
    return this.data.courses.reduce((maximum: number, course: Course): number => Math.max(maximum, course.endSection), 1);
  }

  private addTemplate(): void {
    const next = cloneData(this.draft);
    const template = new ScheduleTemplate();
    template.id = Math.max(Date.now(), next.templates.reduce((maximum: number, item: ScheduleTemplate): number => Math.max(maximum, item.id), 0) + 1);
    template.name = `作息 ${next.templates.length + 1}`;
    while (next.templates.some((item: ScheduleTemplate): boolean => item.name === template.name)) {
      template.name += '（新）';
    }
    template.isDefault = next.templates.length === 0;
    const source = this.selectedTemplate().times;
    template.times = source.map((item: SectionTime): SectionTime => {
      const time = new SectionTime();
      time.index = item.index;
      time.start = item.start;
      time.end = item.end;
      return time;
    });
    if (!template.times.length) {
      const time = new SectionTime();
      time.start = '08:00';
      time.end = '08:40';
      template.times = [time];
    }
    next.templates.push(template);
    if (next.templates.length === 1) { next.settings.activeScheduleId = template.id; }
    this.selectedId = template.id;
    this.changed(next);
  }

  private deleteTemplate(): void {
    if (this.draft.templates.length <= 1) { this.fail('至少保留一个作息模板'); return; }
    const next = cloneData(this.draft);
    next.templates = next.templates.filter((item: ScheduleTemplate): boolean => item.id !== this.deleteId);
    if (!next.templates.some((item: ScheduleTemplate): boolean => item.id === next.settings.activeScheduleId)) {
      next.settings.activeScheduleId = next.templates[0].id;
    }
    if (!next.templates.some((item: ScheduleTemplate): boolean => item.isDefault)) { next.templates[0].isDefault = true; }
    this.selectedId = next.settings.activeScheduleId;
    this.deleteId = -1;
    this.changed(next);
  }

  private timeProblem(template: ScheduleTemplate, required: number): string {
    if (!template.name.trim() || template.name.trim().length > 60) { return '模板名称须为 1–60 字'; }
    if (template.times.length < required) { return `“${template.name}”至少需要 ${required} 节，以覆盖已有课程`; }
    for (let index = 0; index < template.times.length; index++) {
      const time = template.times[index];
      if (time.index !== index + 1 || !validTime(time.start) || !validTime(time.end) || time.end <= time.start) {
        return `“${template.name}”第 ${index + 1} 节须使用 HH:mm，且结束晚于开始`;
      }
      if (index > 0 && time.start < template.times[index - 1].end) {
        return `“${template.name}”第 ${index + 1} 节与上一节时间重叠`;
      }
    }
    return '';
  }

  private activateTemplate(): void {
    const problem = this.timeProblem(this.selectedTemplate(), this.requiredSections());
    if (problem) { this.fail(problem); return; }
    const next = cloneData(this.draft);
    next.settings.activeScheduleId = this.selectedId;
    this.changed(next);
  }

  private editTime(index: number, start: boolean, value: string): void {
    const next = cloneData(this.draft);
    const template = next.templates.find((item: ScheduleTemplate): boolean => item.id === this.selectedId);
    if (!template || index < 0 || index >= template.times.length) { return; }
    if (start) { template.times[index].start = value; }
    else { template.times[index].end = value; }
    this.changed(next);
  }

  private addSection(): void {
    const next = cloneData(this.draft);
    const template = next.templates.find((item: ScheduleTemplate): boolean => item.id === this.selectedId);
    if (!template) { this.fail('请先添加作息模板'); return; }
    const previous = template.times.length ? template.times[template.times.length - 1].end : '08:00';
    if (!validTime(previous)) { this.fail('请先填写上一节的有效结束时间'); return; }
    const start = new Date(`2000-01-01T${previous}:00`);
    const end = new Date(start.getTime() + 40 * 60000);
    if (end.getDate() !== start.getDate()) { this.fail('当天剩余时间不足 40 分钟，请先调整上一节'); return; }
    const time = new SectionTime();
    time.index = template.times.length + 1;
    time.start = previous;
    time.end = `${end.getHours().toString().padStart(2, '0')}:${end.getMinutes().toString().padStart(2, '0')}`;
    template.times.push(time);
    this.changed(next);
  }

  private removeSection(): void {
    const next = cloneData(this.draft);
    const template = next.templates.find((item: ScheduleTemplate): boolean => item.id === this.selectedId);
    if (!template) { return; }
    if (template.times.length <= this.requiredSections()) {
      this.fail(`至少保留 ${this.requiredSections()} 节，以覆盖已有课程`);
      return;
    }
    template.times.pop();
    this.changed(next);
  }

  private save(): void {
    if (this.externalChange || this.fingerprint() !== this.baseline) {
      this.externalChange = true;
      this.fail('设置或作息已在其他入口更新，请重新载入后修改');
      return;
    }
    if (!/^\d+$/.test(this.maxWeekText) || Number(this.maxWeekText) < 1 || Number(this.maxWeekText) > 52) {
      this.fail('总周数须为 1–52 的整数'); return;
    }
    const maxWeek = Number(this.maxWeekText);
    if (this.data.courses.some((course: Course): boolean => course.weeks.some((week: number): boolean => week > maxWeek))) {
      this.fail('总周数不能小于已有课程的授课周，请先修改对应课程'); return;
    }
    const startDate = this.draft.settings.startDate.trim();
    if (startDate) {
      try { localDate(startDate); }
      catch { this.fail('开学日期不存在，请使用 YYYY-MM-DD'); return; }
    } else if (!/^\d+$/.test(this.currentWeekText) || Number(this.currentWeekText) < 1 || Number(this.currentWeekText) > maxWeek) {
      this.fail('手动当前周须在第 1 周与总周数之间'); return;
    }
    const year = this.draft.settings.semesterYear.trim();
    if (year) {
      if (!/^\d{4}-\d{4}$/.test(year)) { this.fail('学年格式应为 2026-2027，也可留空'); return; }
      const firstYear = Number(year.substring(0, 4));
      if (firstYear < 1900 || firstYear > 9998 || Number(year.substring(5)) !== firstYear + 1) {
        this.fail('学年须为相邻的两个年份'); return;
      }
    }
    if (!this.draft.templates.length) { this.fail('至少保留一个作息模板'); return; }
    const names: string[] = [];
    for (const template of this.draft.templates) {
      const problem = this.timeProblem(template, this.requiredSections());
      if (problem) { this.fail(problem); return; }
      if (names.includes(template.name.trim())) { this.fail('作息模板名称不能重复'); return; }
      names.push(template.name.trim());
    }
    if (!this.draft.templates.some((item: ScheduleTemplate): boolean => item.id === this.draft.settings.activeScheduleId)) {
      this.fail('请启用一个有效的作息模板'); return;
    }
    // Merge into the latest parent data so exam/course edits are preserved.
    const next = cloneData(this.data);
    const edited = cloneData(this.draft);
    next.settings = edited.settings;
    next.settings.cloudUpdatedAt = this.data.settings.cloudUpdatedAt;
    next.templates = edited.templates;
    next.settings.startDate = startDate;
    next.settings.semesterYear = year;
    next.settings.maxWeek = maxWeek;
    next.settings.currentWeek = startDate ? Math.min(maxWeek, Math.max(1, next.settings.currentWeek)) : Number(this.currentWeekText);
    const shift = this.data.settings.weekStartsOnSunday === next.settings.weekStartsOnSunday ? 0 : next.settings.weekStartsOnSunday ? 1 : 6;
    next.courses.forEach((course: Course): void => { course.dayIndex = (course.dayIndex + shift) % 7; });
    let foundDefault = false;
    next.templates.forEach((template: ScheduleTemplate): void => {
      template.name = template.name.trim();
      if (template.isDefault && !foundDefault) { foundDefault = true; }
      else { template.isDefault = false; }
    });
    if (!foundDefault) { next.templates[0].isDefault = true; }
    this.error = '';
    this.submitted = this.signature(next);
    this.submittedDraft = this.draftSignature();
    this.onSave(next);
  }

  @Builder
  private heading(title: string, subtitle: string) {
    Column({ space: 5 }) {
      Text(title).fontSize(14).fontWeight(this.weight(600), { enableVariableFontWeight: true }).fontColor(this.text())
      Text(subtitle).fontSize(11).fontWeight(this.weight(), { enableVariableFontWeight: true }).fontColor(this.muted())
    }.alignItems(HorizontalAlign.Start).width('100%')
  }

  private inputValue(id: string): string {
    if (id === 'settings-start-date') { return this.draft.settings.startDate; }
    if (id === 'settings-max-week') { return this.maxWeekText; }
    if (id === 'settings-current-week') { return this.currentWeekText; }
    if (id === 'settings-semester-year') { return this.draft.settings.semesterYear; }
    return this.selectedTemplate().name;
  }

  private flagValue(field: string): boolean {
    if (field === 'sunday') { return this.draft.settings.weekStartsOnSunday; }
    if (field === 'teacher') { return this.draft.settings.showTeacher; }
    if (field === 'location') { return this.draft.settings.showLocation; }
    if (field === 'remark') { return this.draft.settings.showRemark; }
    if (field === 'time') { return this.draft.settings.showTimeInfo; }
    if (field === 'otherWeek') { return this.draft.settings.showOtherWeek; }
    return this.draft.settings.clockShowSeconds;
  }

  private sectionAt(index: number): SectionTime {
    return this.selectedTemplate().times[index] || new SectionTime();
  }

  private fieldFocus(id: string, editing: boolean): void {
    if (editing) { this.focusedId = id; }
    else if (this.focusedId === id) { this.focusedId = ''; }
  }

  @Builder
  private input(label: string, placeholder: string, id: string, change: (value: string) => void) {
    Column({ space: 7 }) {
      Text(label).fontSize(14).fontWeight(this.weight(500), { enableVariableFontWeight: true }).fontColor(this.text())
      TextInput({ text: this.inputValue(id), placeholder: placeholder })
        .id(id).height(48).width('100%').fontSize(16).fontWeight(this.weight())
        .attributeModifier(new GlassInput(this.dark, this.focusedId === id))
        .borderRadius(14).maxLength(80).accessibilityText(label)
        .onFocus(() => this.fieldFocus(id, true)).onBlur(() => this.fieldFocus(id, false))
        .onEditChange((editing: boolean) => this.fieldFocus(id, editing))
        .onChange(change)
    }.width('100%').alignItems(HorizontalAlign.Start).padding(3)
  }

  @Builder
  private toggle(label: string, description: string, field: string) {
    Row({ space: 12 }) {
      Column({ space: 3 }) {
        Text(label).fontSize(14).fontWeight(this.weight(500), { enableVariableFontWeight: true }).fontColor(this.text())
        if (description) {
          Text(description).fontSize(11).fontWeight(this.weight(), { enableVariableFontWeight: true }).fontColor(this.muted())
        }
      }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      Toggle({ type: ToggleType.Switch, isOn: this.flagValue(field) }).id(`settings-toggle-${field}`)
        .attributeModifier(new GlassToggle(this.dark)).accessibilityText(label).onChange((checked: boolean) => { this.changeFlag(field, checked); })
    }.width('100%').constraintSize({ minHeight: 58 }).padding({ left: 14, right: 14, top: 12, bottom: 12 })
      .borderRadius(14).backgroundColor(GlassTheme.quietSurface(this.dark))
  }

  @Builder
  private themeButton(label: string, mode: string) {
    Button() {
      Row({ space: 12 }) {
        Image($r('app.media.layout_palette')).width(19).height(19).fillColor(this.accent()).accessibilityLevel('no')
        Column() {
          Text(label).fontSize(14).fontWeight(this.weight(500), { enableVariableFontWeight: true }).fontColor(this.text())
          Text(mode === 'system' ? '根据系统设置自动切换' : mode === 'light' ? '始终使用浅色界面' : '始终使用深色界面')
            .fontSize(11).fontWeight(this.weight(), { enableVariableFontWeight: true }).fontColor(this.muted())
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        Text(this.draft.settings.themeMode === mode ? '●' : '○').fontSize(20).fontColor(this.accent()).accessibilityLevel('no')
      }.width('100%')
    }.id(`settings-theme-${mode}`).type(ButtonType.Normal).width('100%').constraintSize({ minHeight: 58 })
      .padding({ left: 14, right: 14, top: 12, bottom: 12 }).borderRadius(14).backgroundColor(GlassTheme.quietSurface(this.dark))
      .accessibilityText(`${label}${this.draft.settings.themeMode === mode ? '，已选择' : ''}`)
      .onClick(() => { this.selectTheme(mode); })
  }

  @Builder
  private clockStyleButton(label: string, style: string) {
    Button(label).id(`settings-clock-style-${style}`).constraintSize({ minHeight: 48 }).layoutWeight(1).padding({ left: 6, right: 6 })
      .fontSize(14).fontWeight(this.weight(500))
      .attributeModifier(new GlassButton(this.dark, this.draft.settings.clockStyle === style))
      .accessibilityText(`${label}时钟${this.draft.settings.clockStyle === style ? '，已选择' : ''}`)
      .onClick(() => { this.selectClockStyle(style); })
  }

  @Builder
  private sectionTime(index: number) {
    Column({ space: 7 }) {
      Text(`第 ${index + 1} 节`).fontSize(14).fontWeight(this.weight(500), { enableVariableFontWeight: true }).fontColor(this.text())
      Row({ space: 8 }) {
        TextInput({ text: this.sectionAt(index).start, placeholder: '08:00' }).id(`settings-section-${index + 1}-start`)
          .height(48).layoutWeight(1).maxLength(5).fontSize(16).fontWeight(this.weight()).attributeModifier(new GlassInput(this.dark, this.focusedId === `start-${index}`))
          .borderRadius(12).accessibilityText(`第 ${index + 1} 节开始时间，HH:mm`)
          .onFocus(() => this.fieldFocus(`start-${index}`, true)).onBlur(() => this.fieldFocus(`start-${index}`, false))
          .onEditChange((editing: boolean) => this.fieldFocus(`start-${index}`, editing))
          .onChange((value: string) => { this.editTime(index, true, value); })
        Text('至').fontColor(this.muted()).fontWeight(this.weight(), { enableVariableFontWeight: true })
        TextInput({ text: this.sectionAt(index).end, placeholder: '08:40' }).id(`settings-section-${index + 1}-end`)
          .height(48).layoutWeight(1).maxLength(5).fontSize(16).fontWeight(this.weight()).attributeModifier(new GlassInput(this.dark, this.focusedId === `end-${index}`))
          .borderRadius(12).accessibilityText(`第 ${index + 1} 节结束时间，HH:mm`)
          .onFocus(() => this.fieldFocus(`end-${index}`, true)).onBlur(() => this.fieldFocus(`end-${index}`, false))
          .onEditChange((editing: boolean) => this.fieldFocus(`end-${index}`, editing))
          .onChange((value: string) => { this.editTime(index, false, value); })
      }.width('100%')
    }.width('100%').alignItems(HorizontalAlign.Start).padding(3)
  }

  build() {
    Column({ space: 18 }) {
        if (this.dirty) {
          Text('有尚未保存的修改。保存失败时，填写内容会继续保留在这里。').id('settings-dirty')
            .fontSize(14).fontColor(this.accent()).fontWeight(this.weight(), { enableVariableFontWeight: true })
          Button('放弃当前修改').id('settings-discard').height(48).width('100%').fontWeight(this.weight(500))
            .fontColor(this.text()).backgroundColor(this.field()).onClick(() => { this.discardConfirm = true; })
          if (this.discardConfirm) {
            Text('确认放弃未保存的设置和作息修改？').fontColor(this.text()).fontWeight(this.weight(), { enableVariableFontWeight: true })
            Row({ space: 8 }) {
              Button('继续编辑').id('settings-discard-cancel').height(48).layoutWeight(1).fontWeight(this.weight(500))
                .fontColor(this.text()).backgroundColor(this.field()).onClick(() => { this.discardConfirm = false; })
              Button('确认放弃').id('settings-discard-confirm').height(48).layoutWeight(1).fontWeight(this.weight(500))
                .fontColor(this.text()).backgroundColor(this.dark ? '#513241' : '#F0CCDC').onClick(() => { this.reload(); })
            }
          }
        }
        if (this.externalChange) {
          Text('设置或作息已更新，请重新载入后修改。').fontColor(this.accent()).fontWeight(this.weight(), { enableVariableFontWeight: true })
          Button('重新载入设置').id('settings-reload').height(48).onClick(() => { this.reload(); })
        }
        if (this.section === 'all' || this.section === 'semester') {
        Column({ space: 16 }) {
          this.heading('学期', '开学日期留空时，可手动指定当前周')
          this.input('学期起始日期', 'YYYY-MM-DD，可留空', 'settings-start-date', (value: string) => { this.changeText('startDate', value); })
          Button('选择开学日期').id('settings-choose-start-date').height(48).width('100%')
            .fontSize(15).fontWeight(this.weight(500)).fontColor(this.accent()).backgroundColor(this.field())
            .enabled(!this.datePickerOpen).accessibilityText('选择开学日期，确认后仍需保存设置')
            .onClick(() => { this.chooseStartDate(); })
          this.input('总周数', '1–52', 'settings-max-week', (value: string) => { if (value !== this.maxWeekText) { this.maxWeekText = value; this.refreshDirty(); } })
          if (!this.draft.settings.startDate.trim()) {
            this.input('手动当前周', '1 至总周数', 'settings-current-week', (value: string) => { if (value !== this.currentWeekText) { this.currentWeekText = value; this.refreshDirty(); } })
          }
          this.input('学年', '例如 2026-2027，可留空', 'settings-semester-year', (value: string) => { this.changeText('year', value); })
          Row({ space: 10 }) {
            Button('第一学期').id('settings-term-1').height(48).layoutWeight(1).fontWeight(this.weight(500))
              .attributeModifier(new GlassButton(this.dark, this.draft.settings.semesterTerm === 1))
              .onClick(() => { this.selectTerm(1); })
            Button('第二学期').id('settings-term-2').height(48).layoutWeight(1).fontWeight(this.weight(500))
              .attributeModifier(new GlassButton(this.dark, this.draft.settings.semesterTerm === 2))
              .onClick(() => { this.selectTerm(2); })
          }
          this.toggle('以周日作为一周开始', '同时调整课程排列，保留实际星期', 'sunday')
        }.width('100%')
        }
        if (['all', 'theme', 'display'].includes(this.section)) {
        Column({ space: 14 }) {
          this.heading(this.section === 'display' ? '课程卡片' : '主题模式', '修改后点击保存设置')
          if (this.section !== 'display') {
          Column({ space: 6 }) {
            this.themeButton('跟随系统', 'system')
            this.themeButton('浅色', 'light')
            this.themeButton('深色', 'dark')
          }.width('100%')
          }
          if (this.section !== 'theme') {
          this.toggle('显示教师', '', 'teacher')
          this.toggle('显示地点', '', 'location')
          this.toggle('显示备注', '', 'remark')
          this.toggle('显示节次时间', '', 'time')
          this.toggle('显示非本周课程', '', 'otherWeek')
          }
        }.width('100%')
        }
        if (this.section === 'all' || this.section === 'clock') {
        Column({ space: 14 }) {
          this.heading('课程时钟', '选择显示样式，保存后在时钟页生效')
          Row({ space: 8 }) {
            this.clockStyleButton('数字', 'digital')
            this.clockStyleButton('翻页卡片', 'flip')
            this.clockStyleButton('指针', 'analog')
          }.width('100%')
          this.toggle('课程时钟显示秒数', '控制数字秒数、指针秒针和倒计时精度', 'seconds')
        }.width('100%')
        }
        if (this.section === 'all' || this.section === 'schedule') {
        Column({ space: 16 }) {
          this.heading('作息模板', '按顺序填写各节时间，不允许重叠')
          ForEach(this.draft.templates, (template: ScheduleTemplate) => {
            Button(this.templateLabel(template.id))
              .id(`settings-template-${template.id}`).width('100%').constraintSize({ minHeight: 48 })
              .fontWeight(this.weight(500)).attributeModifier(new GlassButton(this.dark, template.id === this.selectedId))
              .onClick(() => { this.selectedId = template.id; this.deleteId = -1; })
          }, (template: ScheduleTemplate): string => template.id.toString())
          Button('添加作息模板').id('settings-template-add').width('100%').height(48)
            .fontWeight(this.weight(500)).fontColor(this.accent()).backgroundColor(this.field()).onClick(() => { this.addTemplate(); })
          if (this.draft.templates.length) {
            this.input('模板名称', '1–60 字', 'settings-template-name', (value: string) => { this.changeText('name', value); })
            Row({ space: 8 }) {
              Button(this.selectedId === this.draft.settings.activeScheduleId ? '已启用' : '启用此作息').id('settings-template-activate')
                .height(48).layoutWeight(1).fontWeight(this.weight(500)).fontColor(this.text()).backgroundColor(this.field())
                .enabled(this.selectedId !== this.draft.settings.activeScheduleId).onClick(() => { this.activateTemplate(); })
              Button('删除模板').id('settings-template-delete').height(48).layoutWeight(1).fontWeight(this.weight(500))
                .fontColor(this.dark ? '#F0B8CB' : '#9D4465').backgroundColor(this.dark ? '#3B2933' : '#F7E8EE')
                .enabled(this.draft.templates.length > 1).onClick(() => { this.deleteId = this.selectedId; })
            }
            if (this.deleteId !== -1) {
              Text('删除此模板？删除正在启用的模板时会启用保留的模板，保存后生效。')
                .fontSize(14).fontColor(this.text()).fontWeight(this.weight(), { enableVariableFontWeight: true })
              Row({ space: 8 }) {
                Button('取消删除').id('settings-template-delete-cancel').height(48).layoutWeight(1)
                  .fontWeight(this.weight(500)).fontColor(this.text()).backgroundColor(this.field()).onClick(() => { this.deleteId = -1; })
                Button('确认删除').id('settings-template-delete-confirm').height(48).layoutWeight(1)
                  .fontWeight(this.weight(500)).fontColor(this.text()).backgroundColor(this.dark ? '#513241' : '#F0CCDC').onClick(() => { this.deleteTemplate(); })
              }
            }
            ForEach(this.selectedTemplate().times, (time: SectionTime, index: number) => {
              this.sectionTime(index)
            }, (time: SectionTime): string => `${this.selectedId}-${time.index}`)
            Row({ space: 8 }) {
              Button('添加一节').id('settings-section-add').height(48).layoutWeight(1).fontWeight(this.weight(500))
                .fontColor(this.text()).backgroundColor(this.field()).onClick(() => { this.addSection(); })
              Button('删除末节').id('settings-section-remove').height(48).layoutWeight(1).fontWeight(this.weight(500))
                .fontColor(this.text()).backgroundColor(this.field())
                .enabled(this.selectedTemplate().times.length > this.requiredSections()).onClick(() => { this.removeSection(); })
            }
          }
        }.width('100%')
        }
        if (this.error) {
          Text(this.error).id('settings-error').width('100%').fontColor(this.dark ? '#F2B8CA' : '#A03960')
            .fontWeight(this.weight(), { enableVariableFontWeight: true }).accessibilityText(`设置错误，${this.error}`)
        }
        Button('保存设置').id('settings-save').width('100%').height(52).fontSize(17).fontWeight(this.weight(600))
          .attributeModifier(new GlassButton(this.dark, true)).enabled(!this.externalChange)
          .onClick(() => { this.save(); })
    }.id('settings-panel').width('100%').padding({ top: 4, bottom: 32 })
  }
}
