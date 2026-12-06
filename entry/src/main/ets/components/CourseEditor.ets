import { AppData, AuthSession, Course, COURSE_COLORS, defaultData, validateCourse, conflicts } from '../model/Models';
import { AppStore } from '../services/AppStore';
import { CloudService } from '../services/CloudService';
import { GlassTheme, GlassButton, GlassInput, GlassMaterial } from './GlassTheme';

@Component
export struct CourseEditor {
  @Prop data: AppData = defaultData();
  @Prop @Watch('invalidateClassmates') initial: Course = new Course();
  @Prop dark: boolean = false;
  @Prop status: string = '';
  @State @Watch('invalidateClassmates') draft: Course = new Course();
  @State @Watch('invalidateClassmates') selectedSections: number[] = [];
  @State error: string = '';
  @State focusedField: string = '';
  @State private classmatesBusy: boolean = false;
  @State private classmatesText: string = '';
  @State private classmatesMessage: string = '';
  private classmatesActive: boolean = false;
  private classmatesGeneration: number = 0;
  private classmatesRevision: number = 0;
  onSave: (courses: Course[]) => void = (): void => {};
  onDelete: (id: number) => void = (): void => {};
  onCancel: () => void = (): void => {};

  aboutToAppear(): void {
    this.classmatesActive = true;
    this.classmatesGeneration += 1;
    this.classmatesBusy = false;
    this.invalidateClassmates();
    this.draft = JSON.parse(JSON.stringify(this.initial)) as Course;
    this.selectedSections = Array.from({ length: Math.max(0, this.draft.endSection - this.draft.startSection + 1) },
      (_: Object, index: number): number => this.draft.startSection + index);
    if (!this.draft.weeks.length) {
      this.draft.weeks = Array.from({ length: this.data.settings.maxWeek }, (_: Object, i: number): number => i + 1);
    }
  }

  aboutToDisappear(): void {
    this.classmatesActive = false;
    this.classmatesGeneration += 1;
    this.classmatesBusy = false;
    this.invalidateClassmates();
  }

  private invalidateClassmates(): void {
    this.classmatesRevision += 1;
    this.classmatesText = '';
    this.classmatesMessage = '';
    // Keep an in-flight request busy until it settles. Editing invalidates its
    // result but must not allow repeated requests to overlap.
  }

  private classmatesCurrent(generation: number, revision: number, course: string, session: AuthSession): boolean {
    if (!this.classmatesActive || generation !== this.classmatesGeneration || revision !== this.classmatesRevision ||
      JSON.stringify(this.draft) + JSON.stringify(this.selectedSections) !== course) { return false; }
    const current = AppStore.shared().auth();
    return current.uid === session.uid && current.token === session.token;
  }

  private async queryClassmates(): Promise<void> {
    if (!this.classmatesActive || this.classmatesBusy) { return; }
    this.classmatesText = '';
    this.classmatesMessage = '';
    const session = AppStore.shared().auth();
    if (!session.token || session.uid <= 0) {
      this.classmatesMessage = '请先在设置中登录晚风账号，再查询共同上课人数';
      return;
    }
    const generation = this.classmatesGeneration;
    const revision = this.classmatesRevision;
    const signature = JSON.stringify(this.draft) + JSON.stringify(this.selectedSections);
    this.classmatesBusy = true;
    try {
      const blocks = this.blocks();
      const results: string[] = [];
      for (const block of blocks) {
        const sectionLabel = block.startSection === block.endSection ? `第${block.startSection}节` : `第${block.startSection}-${block.endSection}节`;
        const result = await new CloudService().classmatesCount(block.name, sectionLabel, block.teacher, session);
        if (!this.classmatesCurrent(generation, revision, signature, session)) { return; }
        results.push(blocks.length === 1 ? result : `${sectionLabel}：${result}`);
      }
      if (this.classmatesCurrent(generation, revision, signature, session)) { this.classmatesText = results.join('\n'); }
    } catch (err) {
      if (this.classmatesCurrent(generation, revision, signature, session)) { this.classmatesMessage = (err as Error).message; }
    } finally {
      if (this.classmatesActive && generation === this.classmatesGeneration) { this.classmatesBusy = false; }
    }
  }

  private labels(): string[] {
    return this.data.settings.weekStartsOnSunday ? ['周日','周一','周二','周三','周四','周五','周六'] : ['周一','周二','周三','周四','周五','周六','周日'];
  }

  private sections(): number {
    return (this.data.templates.find((t): boolean => t.id === this.data.settings.activeScheduleId) || this.data.templates[0]).times.length;
  }

  private selectRange(start: number, end: number): void {
    const next = JSON.parse(JSON.stringify(this.draft)) as Course;
    next.startSection = start;
    next.endSection = end;
    this.draft = next;
    this.selectedSections = Array.from({ length: Math.max(0, end - start + 1) },
      (_: Object, index: number): number => start + index);
    this.error = '';
  }

  private toggleSection(section: number): void {
    this.selectedSections = this.selectedSections.includes(section)
      ? this.selectedSections.filter((value: number): boolean => value !== section)
      : this.selectedSections.concat([section]).sort((a: number, b: number): number => a - b);
    if (this.selectedSections.length) {
      const next = JSON.parse(JSON.stringify(this.draft)) as Course;
      next.startSection = this.selectedSections[0];
      next.endSection = this.selectedSections[this.selectedSections.length - 1];
      this.draft = next;
    }
    this.error = '';
  }

  private blocks(): Course[] {
    if (!this.selectedSections.length) { throw new Error('至少选择一个上课节次'); }
    if (this.selectedSections.some((section: number): boolean => !Number.isInteger(section) || section < 1 || section > this.sections())) {
      throw new Error('课程节次超出当前作息范围');
    }
    const sections = this.selectedSections.slice().sort((a: number, b: number): number => a - b);
    const blocks: Course[] = [];
    for (const section of sections) {
      const previous = blocks.length ? blocks[blocks.length - 1] : undefined;
      if (previous && section <= previous.endSection + 1) { previous.endSection = section; }
      else {
        const block = JSON.parse(JSON.stringify(this.draft)) as Course;
        block.name = block.name.trim();
        block.id = blocks.length ? 0 : this.initial.id;
        block.startSection = section;
        block.endSection = section;
        blocks.push(block);
      }
    }
    blocks.forEach((block: Course): void => { validateCourse(block, this.data.settings, this.sections()); });
    return blocks;
  }

  private submit(): void {
    try {
      const blocks = this.blocks();
      const others = this.data.courses.filter((course: Course): boolean => course.id !== this.initial.id);
      const collisions = others.filter((course: Course): boolean => blocks.some((block: Course): boolean => conflicts(block, [course]).length > 0));
      if (collisions.length) {
        AlertDialog.show({
          title: '课程时间重叠',
          message: `与「${collisions.map((c: Course): string => c.name).join('、')}」重叠。保存后可在同一时段查看所有课程。`,
          primaryButton: { value: '继续编辑', action: (): void => {} },
          secondaryButton: { value: '仍然保存', action: (): void => { this.onSave(blocks); } }
        });
      } else { this.onSave(blocks); }
    } catch (err) { this.error = (err as Error).message; }
  }

  private fieldText(field: string): string {
    if (field === 'name') { return this.draft.name; }
    if (field === 'location') { return this.draft.location; }
    if (field === 'teacher') { return this.draft.teacher; }
    return this.draft.remark;
  }

  private changeText(field: string, value: string): void {
    if (this.fieldText(field) === value) { return; }
    const next = JSON.parse(JSON.stringify(this.draft)) as Course;
    if (field === 'name') { next.name = value; }
    else if (field === 'location') { next.location = value; }
    else if (field === 'teacher') { next.teacher = value; }
    else { next.remark = value; }
    this.draft = next;
  }

  private fieldFocus(label: string, editing: boolean): void {
    if (editing) { this.focusedField = label; }
    else if (this.focusedField === label) { this.focusedField = ''; }
  }

  @Builder
  field(label: string, field: string, placeholder: string) {
    Column({ space: 7 }) {
      Text(label).fontSize(13).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).fontColor(this.dark ? '#B8B7C6' : '#747184')
      TextInput({ text: this.fieldText(field), placeholder: placeholder }).id(`course-input-${field}`).height(48).borderRadius(14)
        .attributeModifier(new GlassInput(this.dark, this.focusedField === label)).fontWeight(this.dark ? 360 : 400).fontFeature('"tnum" 1')
        .onChange((value: string): void => { this.changeText(field, value); })
        .onFocus((): void => this.fieldFocus(label, true)).onBlur((): void => this.fieldFocus(label, false))
        .onEditChange((editing: boolean): void => this.fieldFocus(label, editing))
    }.alignItems(HorizontalAlign.Start).width('100%')
  }

  @Builder
  private classmates() {
    Column({ space: 8 }) {
      Text('共同上课').fontSize(15).fontWeight(this.dark ? 460 : 500, { enableVariableFontWeight: true })
        .fontColor(this.dark ? '#EEEDF5' : '#2F2C40')
      Text('按课程名称、教师和节次统计，少量人数由服务端模糊显示。').fontSize(13)
        .fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).fontColor(this.dark ? '#B8B7C6' : '#747184')
      Button(this.classmatesBusy ? '正在查询…' : '查询共同上课人数').id('course-classmates-query')
        .width('100%').height(48).fontWeight(this.dark ? 460 : 500)
        .attributeModifier(new GlassButton(this.dark))
        .enabled(!this.classmatesBusy).accessibilityText(this.classmatesBusy ? '共同上课人数查询中' : '查询当前课程的共同上课人数')
        .onClick((): void => { this.queryClassmates(); })
      if (this.classmatesText) {
        Text(this.classmatesText).id('course-classmates-result').fontSize(16).fontFeature('"tnum" 1')
          .fontWeight(this.dark ? 460 : 500, { enableVariableFontWeight: true }).fontColor(this.dark ? '#C5BEFF' : '#6760C7')
          .accessibilityText(`共同上课，${this.classmatesText}`)
      }
      if (this.classmatesMessage) {
        Text(this.classmatesMessage).id('course-classmates-message').fontSize(14)
          .fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).fontColor(this.dark ? '#F2B8CA' : '#A03960')
      }
    }.width('100%').alignItems(HorizontalAlign.Start)
  }

  build() {
    Column() {
      Row() {
        Button('取消').type(ButtonType.Normal).backgroundColor(Color.Transparent).fontColor(GlassTheme.accent(this.dark)).fontWeight(this.dark ? 360 : 400).onClick(this.onCancel)
        Text(this.initial.id ? '编辑课程' : '添加课程').fontSize(21).fontColor(GlassTheme.ink(this.dark)).fontWeight(this.dark ? 560 : 600, { enableVariableFontWeight: true }).layoutWeight(1).textAlign(TextAlign.Center)
        Button('保存').id('course-save').attributeModifier(new GlassButton(this.dark, true)).fontWeight(this.dark ? 360 : 400).onClick((): void => this.submit())
      }.width('100%').padding({ top: 8, bottom: 16 })
      Scroll() {
        Column({ space: 20 }) {
          if (this.error || this.status) { Text(this.error || this.status).fontColor('#C94657').fontSize(14).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).fontFeature('"tnum" 1').id('course-error') }
          this.field('课程名称', 'name', '例如：高等数学')
          Row({ space: 8 }) {
            ForEach(this.labels(), (label: string, i: number) => {
              Button(label).fontSize(13).fontWeight(this.dark ? 360 : 400).layoutWeight(1).padding(0).height(40)
                .attributeModifier(new GlassButton(this.dark, this.draft.dayIndex === i))
                .accessibilityText(`${label}，${this.draft.dayIndex === i ? '已选择' : '未选择'}`)
                .onClick((): void => { this.draft.dayIndex = i; })
            })
          }
          Row({ space: 12 }) {
            Text('连续节次').fontSize(15).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
            Select(Array.from({ length: this.sections() }, (_: Object, i: number): SelectOption => ({ value: `第 ${i + 1} 节` })))
              .selected(this.draft.startSection - 1).value(`第 ${this.draft.startSection} 节`).layoutWeight(1)
              .font({ weight: this.dark ? 360 : 400 }).optionFont({ weight: this.dark ? 360 : 400 }).selectedOptionFont({ weight: this.dark ? 360 : 400 })
              .onSelect((i: number): void => { this.selectRange(i + 1, Math.max(this.draft.endSection, i + 1)); })
            Text('至').fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
            Select(Array.from({ length: this.sections() }, (_: Object, i: number): SelectOption => ({ value: `第 ${i + 1} 节` })))
              .selected(this.draft.endSection - 1).value(`第 ${this.draft.endSection} 节`).layoutWeight(1)
              .font({ weight: this.dark ? 360 : 400 }).optionFont({ weight: this.dark ? 360 : 400 }).selectedOptionFont({ weight: this.dark ? 360 : 400 })
              .onSelect((i: number): void => { this.selectRange(this.draft.startSection, i + 1); })
          }.width('100%')
          Column({ space: 8 }) {
            Row() {
              Text(`逐节选择 · 已选 ${this.selectedSections.length} 节`).id('course-section-count').fontSize(15)
                .fontFeature('"tnum" 1').fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).layoutWeight(1)
              Button('清空节次').id('course-sections-clear').height(40).fontSize(12).fontWeight(this.dark ? 360 : 400)
                .attributeModifier(new GlassButton(this.dark))
                .onClick((): void => { this.selectedSections = []; this.error = ''; })
            }.width('100%')
            Text('可选择不连续的节次，保存时连续节次合为一块，间隔节次分别保存。').fontSize(13)
              .fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).fontColor(this.dark ? '#B8B7C6' : '#747184')
            Flex({ wrap: FlexWrap.Wrap }) {
              ForEach(Array.from({ length: this.sections() }, (_: Object, index: number): number => index + 1), (section: number) => {
                Button() {
                  Text(`第${section}节`).fontFeature('"tnum" 1').fontSize(13)
                    .fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
                    .fontColor(this.selectedSections.includes(section) ? '#FFFFFF' : GlassTheme.ink(this.dark))
                }.id(`course-section-${section}`).height(44).constraintSize({ minWidth: 68 }).margin({ right: 6, bottom: 6 })
                  .attributeModifier(new GlassButton(this.dark, this.selectedSections.includes(section)))
                  .accessibilityText(`第${section}节，${this.selectedSections.includes(section) ? '已选择' : '未选择'}`)
                  .onClick((): void => { this.toggleSection(section); })
              })
            }.width('100%')
          }.alignItems(HorizontalAlign.Start).width('100%')
          this.field('上课地点', 'location', '教学楼 / 教室')
          this.field('任课教师', 'teacher', '选填')
          this.field('备注', 'remark', '选填')
          this.classmates()
          Column({ space: 8 }) {
            Text('教学周').fontSize(15).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
            Flex({ wrap: FlexWrap.Wrap }) {
              Button('全选').attributeModifier(new GlassButton(this.dark)).fontSize(12).fontWeight(this.dark ? 360 : 400).height(44).constraintSize({ minWidth: 56 }).margin({ right: 8, bottom: 8 }).onClick((): void => { this.draft.weeks = Array.from({ length: this.data.settings.maxWeek }, (_: Object, i: number): number => i + 1); })
              Button('单周').attributeModifier(new GlassButton(this.dark)).fontSize(12).fontWeight(this.dark ? 360 : 400).height(44).constraintSize({ minWidth: 56 }).margin({ right: 8, bottom: 8 }).onClick((): void => { this.draft.weeks = Array.from({ length: this.data.settings.maxWeek }, (_: Object, i: number): number => i + 1).filter((w: number): boolean => w % 2 === 1); })
              Button('双周').attributeModifier(new GlassButton(this.dark)).fontSize(12).fontWeight(this.dark ? 360 : 400).height(44).constraintSize({ minWidth: 56 }).margin({ right: 8, bottom: 8 }).onClick((): void => { this.draft.weeks = Array.from({ length: this.data.settings.maxWeek }, (_: Object, i: number): number => i + 1).filter((w: number): boolean => w % 2 === 0); })
              Button('清空').id('course-weeks-clear').fontSize(12).fontWeight(this.dark ? 360 : 400).height(44).constraintSize({ minWidth: 56 }).margin({ right: 8, bottom: 8 })
                .attributeModifier(new GlassButton(this.dark))
                .accessibilityText('清空所有已选教学周').onClick((): void => { this.draft.weeks = []; })
            }.width('100%')
          }.width('100%').alignItems(HorizontalAlign.Start)
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(Array.from({ length: this.data.settings.maxWeek }, (_: Object, i: number): number => i + 1), (week: number) => {
              Button() {
                Text(week.toString()).id(`course-week-label-${week}`).fontSize(14).fontFeature('"tnum" 1')
                  .fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
                  .fontColor(this.draft.weeks.includes(week) ? '#FFFFFF' : GlassTheme.ink(this.dark))
              }.id(`course-week-${week}`).width(44).height(44).margin(2).padding(0)
                .attributeModifier(new GlassButton(this.dark, this.draft.weeks.includes(week)))
                .accessibilityText(`第${week}周，${this.draft.weeks.includes(week) ? '已选择' : '未选择'}`)
                .onClick((): void => { this.draft.weeks = this.draft.weeks.includes(week) ? this.draft.weeks.filter((w: number): boolean => w !== week) : this.draft.weeks.concat([week]).sort((a: number, b: number): number => a - b); })
            })
          }.width('100%')
          Flex({ wrap: FlexWrap.Wrap }) {
            ForEach(COURSE_COLORS, (color: string, index: number) => {
              Button(this.draft.colorIndex === index ? '✓' : '').id(`course-color-${index}`).width(44).height(44).margin(2)
                .padding(7).backgroundColor(color).fontColor(GlassTheme.courseText(index, false)).fontWeight(this.dark ? 360 : 400)
                .accessibilityText(`课程颜色 ${index + 1}${this.draft.colorIndex === index ? '，已选择' : ''}`)
                .onClick((): void => { this.draft.colorIndex = index; })
            })
          }.width('100%')
          if (this.initial.id) {
            Button('删除课程').id('course-delete').attributeModifier(new GlassButton(this.dark, false, true)).width('100%').fontWeight(this.dark ? 360 : 400)
              .onClick((): void => { AlertDialog.show({ title: '删除课程？', message: `「${this.draft.name}」的所有教学周记录将一并删除。`, primaryButton: { value: '取消', action: (): void => {} }, secondaryButton: { value: '删除', action: (): void => this.onDelete(this.initial.id) } }); })
          }
        }.padding({ left: 8, right: 8, bottom: 30 }).width('100%').alignItems(HorizontalAlign.Start)
      }.layoutWeight(1).width('100%')
    }.padding(16).width('100%').height('100%')
  }
}
