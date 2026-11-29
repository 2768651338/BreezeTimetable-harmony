import { AppData, Exam, cloneData, defaultData, dateText, localDate, validTime, validateExam } from '../model/Models';
import { GlassTheme, GlassMaterial, GlassEditorMaterial, GlassButton, GlassInput, GlassTextArea } from './GlassTheme';

@Component
export struct ExamPanel {
  @Prop @Watch('receiveData') data: AppData = defaultData();
  @Prop dark: boolean = false;
  onSave: (data: AppData) => void = () => {};
  onError: (message: string) => void = () => {};
  onDirty: (dirty: boolean) => void = () => {};
  @State private form: AppData = defaultData();
  @State private editorOpen: boolean = false;
  @State private editingId: number = -1;
  @State private deleteId: number = -1;
  @State private discardConfirm: boolean = false;
  @State private error: string = '';
  @State private focusedId: string = '';
  @State private now: number = Date.now();
  private timer: number = -1;
  private original: string = '';
  private formBaseline: string = '';
  private submitted: string = '';
  private submittedForm: string = '';
  private reservedId: number = -1;
  private submittedDeleteId: number = -1;
  private nameInput: TextInputController = new TextInputController();
  private typeInput: TextInputController = new TextInputController();
  private dateInput: TextInputController = new TextInputController();
  private startInput: TextInputController = new TextInputController();
  private endInput: TextInputController = new TextInputController();
  private roomInput: TextInputController = new TextInputController();
  private remarkInput: TextAreaController = new TextAreaController();
  private lastInput: string = '';

  aboutToAppear(): void {
    this.now = Date.now();
    if (this.timer !== -1) { clearInterval(this.timer); }
    this.timer = setInterval(() => { if (!this.editorOpen) { this.now = Date.now(); } }, 1000);
    this.reportDirty();
  }

  aboutToDisappear(): void {
    this.finishEditing();
    if (this.timer !== -1) { clearInterval(this.timer); this.timer = -1; }
  }

  private inputController(field: string): TextInputController {
    if (field === 'name') { return this.nameInput; }
    if (field === 'type') { return this.typeInput; }
    if (field === 'date') { return this.dateInput; }
    if (field === 'start') { return this.startInput; }
    if (field === 'end') { return this.endInput; }
    return this.roomInput;
  }

  private finishEditing(): void {
    // End the native IME session while its node is still mounted, including
    // when the keyboard was hidden but the editor kept its native focus.
    if (this.lastInput === 'remark') { this.remarkInput.stopEditing(); }
    else if (this.lastInput) { this.inputController(this.lastInput).stopEditing(); }
    this.lastInput = '';
    this.focusedId = '';
  }

  private text(): string { return GlassTheme.ink(this.dark); }
  private muted(): string { return GlassTheme.muted(this.dark); }
  private surface(): string { return GlassTheme.surface(this.dark); }
  private field(): string { return GlassTheme.field(this.dark); }
  private accent(): string { return GlassTheme.accent(this.dark); }
  private weight(value: number = 400): number { return this.dark ? value - 40 : value; }

  private fail(message: string): void { this.error = message; this.onError(message); }

  private reportDirty(): void {
    this.onDirty(this.editorOpen || this.deleteId !== -1 || this.submittedDeleteId !== -1);
  }

  private receiveData(): void {
    if (this.submittedDeleteId !== -1 && !this.data.exams.some((exam: Exam): boolean => exam.id === this.submittedDeleteId)) {
      this.submittedDeleteId = -1;
      this.reportDirty();
    }
    if (!this.editorOpen || !this.submitted) { return; }
    const saved = this.data.exams.find((exam: Exam): boolean => JSON.stringify(exam) === this.submitted);
    if (!saved) { return; }
    this.submitted = '';
    if (JSON.stringify(this.editor()) === this.submittedForm) { this.closeEditor(); return; }
    // A successful save must not discard edits typed while persistence was pending.
    const next = cloneData(this.form);
    next.exams[0].id = saved.id;
    next.exams[0].source = 'local';
    this.form = next;
    this.editingId = saved.id;
    this.original = JSON.stringify(saved);
    this.formBaseline = this.original;
    this.reportDirty();
  }

  private editor(): Exam { return this.form.exams.length ? this.form.exams[0] : new Exam(); }

  private examFor(id: number): Exam {
    return this.data.exams.find((exam: Exam): boolean => exam.id === id) || new Exam();
  }

  private localCount(): number { return this.data.exams.filter((exam: Exam): boolean => exam.source === 'local').length; }

  private openNew(): void {
    if (this.editorOpen) { return; }
    if (this.localCount() >= 100) { this.fail('最多保存 100 场本地考试，请先删除不需要的本地考试'); return; }
    const next = cloneData(this.data);
    const exam = new Exam();
    exam.examDate = dateText(new Date());
    next.exams = [exam];
    this.form = next;
    this.editingId = -1;
    this.original = '';
    this.reservedId = -1;
    this.submitted = '';
    this.formBaseline = JSON.stringify(exam);
    this.error = '';
    this.deleteId = -1;
    this.discardConfirm = false;
    this.editorOpen = true;
    this.reportDirty();
  }

  private openEdit(id: number): void {
    if (this.editorOpen) { return; }
    const next = cloneData(this.data);
    const exam = next.exams.find((item: Exam): boolean => item.id === id);
    if (!exam || exam.source !== 'local') { this.fail('只能编辑仍存在的本地考试'); return; }
    next.exams = [exam];
    this.form = next;
    this.editingId = id;
    this.original = JSON.stringify(exam);
    this.submitted = '';
    this.formBaseline = this.original;
    this.error = '';
    this.deleteId = -1;
    this.discardConfirm = false;
    this.editorOpen = true;
    this.reportDirty();
  }

  private edit(field: string, value: string): void {
    const next = cloneData(this.form);
    if (!next.exams.length) { return; }
    const exam = next.exams[0];
    if (field === 'name') { exam.courseName = value; }
    if (field === 'type') { exam.examType = value; }
    if (field === 'date') { exam.examDate = value; }
    if (field === 'start') { exam.startTime = value; }
    if (field === 'end') { exam.endTime = value; }
    if (field === 'room') { exam.room = value; }
    if (field === 'remark') { exam.remark = value; }
    this.form = next;
    this.error = '';
    this.discardConfirm = false;
    this.reportDirty();
  }

  private cancelEdit(): void {
    this.finishEditing();
    if (JSON.stringify(this.editor()) !== this.formBaseline) { this.discardConfirm = true; }
    else { this.closeEditor(); }
  }

  private closeEditor(): void {
    this.finishEditing();
    this.editorOpen = false;
    this.now = Date.now();
    this.discardConfirm = false;
    this.editingId = -1;
    this.error = '';
    this.submitted = '';
    this.reportDirty();
  }

  private order(exams: Exam[]): Exam[] {
    return exams.slice().sort((left: Exam, right: Exam): number => {
      const a = `${left.examDate} ${left.startTime}`;
      const b = `${right.examDate} ${right.startTime}`;
      return a === b ? left.id - right.id : a < b ? -1 : 1;
    });
  }

  private save(): void {
    const edited = cloneData(this.form).exams[0];
    if (!edited) { this.fail('考试表单未就绪，请重新打开'); return; }
    edited.courseName = edited.courseName.trim();
    edited.examType = edited.examType.trim();
    edited.examDate = edited.examDate.trim();
    edited.startTime = edited.startTime.trim();
    edited.endTime = edited.endTime.trim();
    edited.room = edited.room.trim();
    edited.remark = edited.remark.trim();
    if (edited.examType.length > 100 || edited.room.length > 1000 || edited.remark.length > 5000) {
      this.fail('考试类型最多 100 字，地点最多 1000 字，备注最多 5000 字'); return;
    }
    try { validateExam(edited); }
    catch (error) { this.fail((error as Error).message); return; }
    const next = cloneData(this.data);
    if (this.editingId === -1) {
      if (this.localCount() >= 100) { this.fail('最多保存 100 场本地考试'); return; }
      if (this.reservedId === -1) {
        this.reservedId = Math.max(Date.now(), next.exams.reduce((maximum: number, item: Exam): number => Math.max(maximum, item.id), 0) + 1);
      }
      edited.id = this.reservedId;
      edited.source = 'local';
      next.exams.push(edited);
    } else {
      const index = next.exams.findIndex((item: Exam): boolean => item.id === this.editingId);
      if (index < 0 || next.exams[index].source !== 'local') { this.fail('此考试已删除或不再是本地考试'); return; }
      if (JSON.stringify(next.exams[index]) !== this.original) { this.fail('此考试已更新，请取消编辑后重新打开'); return; }
      edited.id = this.editingId;
      edited.source = 'local';
      next.exams[index] = edited;
    }
    next.exams = this.order(next.exams);
    this.submitted = JSON.stringify(edited);
    this.submittedForm = JSON.stringify(this.editor());
    this.finishEditing();
    this.onSave(next);
  }

  private deleteExam(): void {
    const next = cloneData(this.data);
    const exam = next.exams.find((item: Exam): boolean => item.id === this.deleteId);
    if (!exam || exam.source !== 'local') {
      this.deleteId = -1;
      this.reportDirty();
      this.fail('考试已删除，或无法在此删除非本地考试');
      return;
    }
    next.exams = this.order(next.exams.filter((item: Exam): boolean => item.id !== this.deleteId));
    this.submittedDeleteId = this.deleteId;
    this.deleteId = -1;
    this.error = '';
    this.reportDirty();
    this.onSave(next);
  }

  private confirmDelete(id: number): void {
    this.deleteId = id;
    this.error = '';
    this.reportDirty();
  }

  private cancelDelete(): void {
    this.deleteId = -1;
    this.submittedDeleteId = -1;
    this.reportDirty();
  }

  private timestamp(exam: Exam, end: boolean): number {
    const time = end ? exam.endTime : exam.startTime;
    if (!validTime(time)) { return NaN; }
    try { localDate(exam.examDate); }
    catch { return NaN; }
    return new Date(`${exam.examDate}T${time}:00`).getTime();
  }

  private status(exam: Exam): string {
    const start = this.timestamp(exam, false);
    const end = this.timestamp(exam, true);
    if (!Number.isFinite(start) || !Number.isFinite(end) || end <= start) { return '时间待修正'; }
    if (this.now >= end) { return '已结束'; }
    if (this.now >= start) { return '考试中'; }
    return '即将到来';
  }

  private fieldValue(field: string): string {
    const exam = this.editor();
    if (field === 'name') { return exam.courseName; }
    if (field === 'type') { return exam.examType; }
    if (field === 'date') { return exam.examDate; }
    if (field === 'start') { return exam.startTime; }
    if (field === 'end') { return exam.endTime; }
    return exam.room;
  }

  private fieldFocus(id: string, editing: boolean): void {
    if (editing) { this.focusedId = id; this.lastInput = id; }
    else if (this.focusedId === id) { this.focusedId = ''; }
  }

  @Builder
  private input(label: string, field: string, placeholder: string, limit: number) {
    Column({ space: 7 }) {
      Text(label).fontSize(14).fontWeight(this.weight(500), { enableVariableFontWeight: true }).fontColor(this.text())
      TextInput({ text: this.fieldValue(field), placeholder: placeholder, controller: this.inputController(field) }).id(`exam-input-${field}`)
        .height(48).width('100%').maxLength(limit).fontSize(16).fontWeight(this.weight())
        .attributeModifier(new GlassInput(this.dark, this.focusedId === field)).borderRadius(14).accessibilityText(label)
        .onFocus(() => this.fieldFocus(field, true)).onBlur(() => this.fieldFocus(field, false))
        .onEditChange((editing: boolean) => this.fieldFocus(field, editing))
        .onChange((text: string) => { this.edit(field, text); })
    }.width('100%').alignItems(HorizontalAlign.Start).padding(3)
  }

  @Builder
  private editorForm() {
    Column({ space: 16 }) {
      Text(this.editingId === -1 ? '新增本地考试' : '编辑本地考试').fontSize(20)
        .fontWeight(this.weight(600), { enableVariableFontWeight: true }).fontColor(this.text())
      this.input('考试名称（必填）', 'name', '例如 高等数学', 200)
      this.input('考试类型', 'type', '例如 期末考试', 100)
      this.input('考试日期（必填）', 'date', 'YYYY-MM-DD', 10)
      this.input('开始时间（必填）', 'start', 'HH:mm，例如 09:00', 5)
      this.input('结束时间（必填）', 'end', 'HH:mm，须晚于开始时间', 5)
      this.input('考试地点', 'room', '楼栋、教室或线上地址', 1000)
      Column({ space: 7 }) {
        Text('备注').fontSize(14).fontWeight(this.weight(500), { enableVariableFontWeight: true }).fontColor(this.text())
        TextArea({ text: this.editor().remark, placeholder: '考试要求、携带物品等', controller: this.remarkInput }).id('exam-input-remark')
          .height(120).width('100%').maxLength(5000).fontSize(16).fontWeight(this.weight())
          .attributeModifier(new GlassTextArea(this.dark, this.focusedId === 'remark')).borderRadius(14).accessibilityText('考试备注')
          .onFocus(() => this.fieldFocus('remark', true)).onBlur(() => this.fieldFocus('remark', false))
          .onEditChange((editing: boolean) => this.fieldFocus('remark', editing))
          .onChange((value: string) => { this.edit('remark', value); })
      }.width('100%').alignItems(HorizontalAlign.Start).padding(3)
      Text('开始和结束时间均为考试当天的本地时间。').fontSize(12).fontColor(this.muted())
        .fontWeight(this.weight(), { enableVariableFontWeight: true })
      Row({ space: 10 }) {
        Button('取消').id('exam-editor-cancel').height(48).layoutWeight(1).fontWeight(this.weight(500))
          .fontColor(this.text()).backgroundColor(this.field()).onClick(() => { this.cancelEdit(); })
        Button('保存考试').id('exam-save').height(48).layoutWeight(1).fontWeight(this.weight(600))
          .attributeModifier(new GlassButton(this.dark, true)).onClick(() => { this.save(); })
      }
      if (this.discardConfirm) {
        Text('放弃尚未保存的考试修改？').fontColor(this.text()).fontWeight(this.weight(), { enableVariableFontWeight: true })
        Row({ space: 8 }) {
          Button('继续编辑').id('exam-discard-cancel').height(48).layoutWeight(1).fontWeight(this.weight(500))
            .fontColor(this.text()).backgroundColor(this.field()).onClick(() => { this.discardConfirm = false; })
          Button('放弃修改').id('exam-discard-confirm').height(48).layoutWeight(1).fontWeight(this.weight(500))
            .fontColor(this.text()).backgroundColor(this.dark ? '#513241' : '#F0CCDC').onClick(() => { this.closeEditor(); })
        }
      }
    }.id('exam-editor').width('100%').padding(18).alignItems(HorizontalAlign.Start).borderRadius(24).attributeModifier(new GlassEditorMaterial(this.dark))
  }

  @Builder
  private examCard(id: number) {
    Column({ space: 12 }) {
      Text(this.examFor(id).courseName).fontSize(20).fontWeight(this.weight(600), { enableVariableFontWeight: true }).fontColor(this.text())
      Row({ space: 8 }) {
        Text(this.status(this.examFor(id))).id(`exam-status-${id}`).fontSize(13)
          .fontWeight(this.weight(500), { enableVariableFontWeight: true }).fontColor(this.accent())
          .padding({ left: 10, right: 10, top: 6, bottom: 6 }).backgroundColor(this.field()).borderRadius(10)
        if (this.examFor(id).examType) {
          Text(this.examFor(id).examType).fontSize(13).fontColor(this.muted()).layoutWeight(1)
            .fontWeight(this.weight(), { enableVariableFontWeight: true })
        }
      }.width('100%')
      Text(`${this.examFor(id).examDate}  ${this.examFor(id).startTime}–${this.examFor(id).endTime}`).fontSize(16).fontFeature('"tnum" 1')
        .fontWeight(this.weight(500), { enableVariableFontWeight: true }).fontColor(this.text())
      if (this.examFor(id).room) {
        Text(`地点：${this.examFor(id).room}`).fontSize(15).fontColor(this.muted()).fontWeight(this.weight(), { enableVariableFontWeight: true })
      }
      if (this.examFor(id).remark) {
        Text(this.examFor(id).remark).fontSize(14).fontColor(this.muted()).fontWeight(this.weight(), { enableVariableFontWeight: true }).copyOption(CopyOptions.InApp)
      }
      if (this.examFor(id).source === 'local') {
        Row({ space: 10 }) {
          Button('编辑').id(`exam-edit-${id}`).height(48).layoutWeight(1).fontWeight(this.weight(500))
            .fontColor(this.text()).backgroundColor(this.field()).enabled(!this.editorOpen).onClick(() => { this.openEdit(id); })
          Button('删除').id(`exam-delete-${id}`).height(48).layoutWeight(1).fontWeight(this.weight(500))
            .fontColor(this.dark ? '#F0B8CB' : '#9D4465').backgroundColor(this.dark ? '#3B2933' : '#F7E8EE')
            .enabled(!this.editorOpen).onClick(() => { this.confirmDelete(id); })
        }
      } else {
        Text('来自导入的考试').fontSize(12).fontColor(this.muted()).fontWeight(this.weight(), { enableVariableFontWeight: true })
      }
      if (this.deleteId === id) {
        Text(`确认删除“${this.examFor(id).courseName}”？保存后无法撤销。`).fontSize(14)
          .fontColor(this.text()).fontWeight(this.weight(), { enableVariableFontWeight: true })
        Row({ space: 8 }) {
          Button('保留考试').id('exam-delete-cancel').height(48).layoutWeight(1).fontWeight(this.weight(500))
            .fontColor(this.text()).backgroundColor(this.field()).onClick(() => { this.cancelDelete(); })
          Button('确认删除').id('exam-delete-confirm').height(48).layoutWeight(1).fontWeight(this.weight(500))
            .fontColor(this.text()).backgroundColor(this.dark ? '#513241' : '#F0CCDC').onClick(() => { this.deleteExam(); })
        }
      }
    }.id(`exam-card-${id}`).width('100%').padding(18).alignItems(HorizontalAlign.Start)
      .borderRadius(24).attributeModifier(new GlassMaterial(this.dark))
  }

  build() {
    Scroll() {
      Column({ space: 18 }) {
        Column({ space: 7 }) {
          Text(`本地 ${this.localCount()}/100 场 · 教务 ${this.data.exams.length - this.localCount()} 场 · 按日期与开始时间排序`).fontSize(13).fontFeature('"tnum" 1')
            .fontWeight(this.weight(), { enableVariableFontWeight: true }).fontColor(this.muted())
        }.width('100%').alignItems(HorizontalAlign.Start)
        Button('新增本地考试').id('exam-add').width('100%').height(52).fontSize(17).fontWeight(this.weight(600))
          .attributeModifier(new GlassButton(this.dark, true))
          .enabled(!this.editorOpen && this.localCount() < 100).onClick(() => { this.openNew(); })
        if (this.localCount() >= 100) {
          Text('已达 100 场本地考试上限，删除不需要的本地考试后可继续添加。').fontSize(14).fontColor(this.muted())
            .fontWeight(this.weight(), { enableVariableFontWeight: true })
        }
        if (this.editorOpen) { this.editorForm() }
        if (this.error) {
          Text(this.error).id('exam-error').fontColor(this.dark ? '#F2B8CA' : '#A03960').width('100%')
            .fontWeight(this.weight(), { enableVariableFontWeight: true }).accessibilityText(`考试错误，${this.error}`)
        }
        if (!this.data.exams.length && !this.editorOpen) {
          Column({ space: 10 }) {
            Text('还没有考试安排').fontSize(20).fontWeight(this.weight(500), { enableVariableFontWeight: true }).fontColor(this.text())
            Text('添加考试名称、日期和时间，把接下来的安排记在这里。').fontSize(15)
              .fontWeight(this.weight(), { enableVariableFontWeight: true }).fontColor(this.muted())
          }.id('exam-empty').width('100%').padding(28).alignItems(HorizontalAlign.Start).borderRadius(24).attributeModifier(new GlassMaterial(this.dark))
        }
        if (!this.editorOpen) {
          ForEach(this.order(this.data.exams), (exam: Exam) => { this.examCard(exam.id) }, (exam: Exam): string => exam.id.toString())
        }
      }.width('100%').padding({ left: 16, right: 16, top: 18, bottom: 32 })
    }.id('exam-panel').width('100%').height('100%').align(Alignment.TopStart)
  }
}
