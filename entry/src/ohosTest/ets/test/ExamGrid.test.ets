import { common } from '@kit.AbilityKit';
import { abilityDelegatorRegistry, MatchPattern, ON } from '@kit.TestKit';
import { preferences } from '@kit.ArkData';
import { fileIo } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { describe, it } from '@ohos/hypium';
import { Exam, ScheduleTemplate, cloneData, dateText, weekDates } from '../../../main/ets/model/Models';
import { SnapshotCodec } from '../../../main/ets/services/SnapshotCodec';
import { SessionVault } from '../../../main/ets/services/SessionVault';
import { HomeViewPreference } from '../../../main/ets/services/HomeViewPreference';
import { LocalOnlyUi } from './LocalOnlyUi';
import { examSection } from '../../../main/ets/services/ExamSchedule';

class ExamGridState {
  run: string = ''; raw: string = ''; session: string = ''; originalMode: string = '';
  names: string[] = []; nearDate: string = ''; farDate: string = ''; start: string = ''; end: string = '';
  week: number = 0; day: number = -1; section: number = 0; exams: Exam[] = []; prepared: boolean = false;
}

class ExamGridUi {
  private ui: LocalOnlyUi;
  private context: common.UIAbilityContext;
  private state: ExamGridState;
  constructor(ui: LocalOnlyUi, context: common.UIAbilityContext, state: ExamGridState) {
    this.ui = ui; this.context = context; this.state = state;
  }

  private path(): string { return `${this.context.filesDir}/e2e-${this.ui.run}-exam-grid-state.json`; }
  async raw(): Promise<string> {
    const prefs = await preferences.getPreferences(this.context, { name: 'yunshu_time_native' });
    const value = await prefs.get('data', '') as string;
    if (!value) { throw new Error('Exam grid acceptance requires actual saved business data'); } return value;
  }
  private async writeState(): Promise<void> {
    const bytes = new util.TextEncoder().encodeInto(JSON.stringify(this.state));
    const file = await fileIo.open(this.path(), fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC | fileIo.OpenMode.WRITE_ONLY);
    try {
      let offset = 0;
      while (offset < bytes.length) {
        const written = await fileIo.write(file.fd, bytes.buffer.slice(offset));
        if (written <= 0) { throw new Error('Actual exam restart evidence was not completely written'); } offset += written;
      }
      await fileIo.fsync(file.fd);
    } finally { await fileIo.close(file); }
  }
  private async unchangedExceptOwn(): Promise<void> {
    const actual = SnapshotCodec.decode(await this.raw()); const baseline = SnapshotCodec.decode(this.state.raw);
    const owned = actual.exams.filter((exam: Exam): boolean => this.state.names.includes(exam.courseName));
    if (owned.some((exam: Exam): boolean => exam.source !== 'local') ||
      this.state.names.some((name: string): boolean => owned.filter((exam: Exam): boolean => exam.courseName === name).length > 1)) {
      throw new Error('Own exam attribution is ambiguous; unrelated or duplicated records are retained');
    }
    const compared = cloneData(actual); compared.exams = compared.exams.filter((exam: Exam): boolean => !this.state.names.includes(exam.courseName));
    compared.settings.themeMode = baseline.settings.themeMode;
    if (JSON.stringify(compared) !== JSON.stringify(baseline) || JSON.stringify(await SessionVault.read()) !== this.state.session) {
      throw new Error('Exam grid actions changed unrelated complete business data or Vault');
    }
  }
  private async mode(value: string): Promise<void> {
    await this.ui.tab(0); await this.ui.tap(ON.id(`home-view-${value}`), `actual home ${value} view`);
    await this.ui.required(ON.id(value === 'exam' ? 'exam-grid-panel' : 'add-course'), 'actual selected home presentation');
    if (await HomeViewPreference.read(this.context) !== value) { throw new Error('The selected home mode was not persisted by the actual product UI'); }
  }
  private async pickWeek(week: number): Promise<void> {
    await this.ui.tap(ON.id('week-picker'), 'normal exam week picker');
    await this.ui.tap(ON.id(`week-choice-${week}`).inWindow('com.yunshu.timetable'), `actual exam week ${week}`);
    await this.ui.dismissed(ON.id('week-picker-current'), 'actual exam week sheet closed');
    if (!await this.ui.driver.waitForIdle(500, 5000)) { throw new Error('Exam week did not settle after selection'); }
    await this.ui.value(ON.id('page-title'), `第 ${week} 周`, 'actual selected exam week');
  }
  private async grid(): Promise<void> {
    await this.ui.required(ON.id('exam-grid-panel'), 'actual exam week panel');
    await this.pickWeek(this.state.week);
    const near = new Date(`${this.state.nearDate}T12:00:00`);
    await this.ui.value(ON.id(`week-date-${this.state.day}`), `${near.getDate()}`, 'actual matching exam date header');
    await this.ui.value(ON.id('exam-upcoming-count'), this.summaryText(), 'actual day31 exclusion, baseline exams and two near exams');
    const nearCount = this.baselineCellCount(this.state.week, this.state.day) + 2;
    await this.ui.value(ON.id(`exam-grid-label-${this.state.day}-${this.state.section}`), `${nearCount} 场考试`, 'both actual owned same-cell exams and existing exams retained');
    await this.unchangedExceptOwn();
  }
  private summaryText(): string {
    const today = new Date(); const end = new Date(today); end.setDate(end.getDate() + 30);
    const startDate = dateText(today); const endDate = dateText(end);
    if (this.state.nearDate < startDate || this.state.nearDate > endDate || this.state.farDate <= endDate) {
      throw new Error('The actual 30-day acceptance dates changed during the run');
    }
    const baseline = SnapshotCodec.decode(this.state.raw);
    const count = baseline.exams.filter((exam: Exam): boolean => exam.examDate >= startDate && exam.examDate <= endDate).length + 2;
    return `未来 30 天还有 ${count} 场考试，点击管理查看全部`;
  }
  private baselineCellCount(week: number, day: number): number {
    const baseline = SnapshotCodec.decode(this.state.raw);
    const template = baseline.templates.find((item: ScheduleTemplate): boolean => item.id === baseline.settings.activeScheduleId);
    if (!template) { throw new Error('The baseline schedule is missing'); }
    const date = dateText(weekDates(baseline.settings, week)[day]);
    return baseline.exams.filter((exam: Exam): boolean => exam.examDate === date && examSection(exam, template.times) === this.state.section).length;
  }
  private async setTheme(mode: string): Promise<void> {
    await this.ui.settingsEntry('appearance', 'theme'); await this.ui.tap(ON.id(`settings-theme-${mode}`), `actual ${mode} exam theme`); await this.ui.saveSettings(); await this.ui.tab(0);
  }
  async prepare(): Promise<void> {
    const raw = await this.raw(); const baseline = SnapshotCodec.decode(raw); const session = await SessionVault.read();
    if (baseline.settings.autoSyncEnabled || baseline.settings.reminderEnabled || baseline.settings.nextDaySummaryEnabled ||
      baseline.exams.filter((exam: Exam): boolean => exam.source === 'local').length > 97) {
      throw new Error('Exam grid acceptance requires three available exam slots and automatic backup/reminders disabled; existing exams and login remain intact');
    }
    this.state.originalMode = await HomeViewPreference.read(this.context);
    this.state.raw = raw; this.state.session = JSON.stringify(session); this.state.run = this.ui.run;
    this.state.names = [this.ui.name('WeekExamA'), this.ui.name('WeekExamB'), this.ui.name('WeekExamFar')];
    if (baseline.exams.some((exam: Exam): boolean => this.state.names.includes(exam.courseName))) {
      throw new Error('This run already has exam records; recover its explicitly identified records before rerunning');
    }
    const near = new Date(); near.setDate(near.getDate() + 1); this.state.nearDate = dateText(near);
    const far = new Date(); far.setDate(far.getDate() + 31); this.state.farDate = dateText(far);
    const template = baseline.templates.find((item: ScheduleTemplate): boolean => item.id === baseline.settings.activeScheduleId);
    if (!template || !template.times.length) { throw new Error('Exam grid acceptance requires a real configured schedule'); }
    const first = template.times[0]; this.state.start = first.start; this.state.end = first.end; this.state.section = first.index;
    for (let week = 1; week <= baseline.settings.maxWeek; week++) {
      const day = weekDates(baseline.settings, week).findIndex((date: Date): boolean => dateText(date) === this.state.nearDate);
      if (day >= 0) { this.state.week = week; this.state.day = day; break; }
    }
    if (!this.state.week || baseline.settings.maxWeek < 2) { throw new Error('The actual semester does not include tomorrow and another selectable week'); }
    await this.writeState();
    for (let index = 0; index < this.state.names.length; index++) {
      await this.ui.tab(1); await this.ui.tap(ON.id('exam-add'), 'create one own local exam through its real form');
      await this.ui.examField('name', this.state.names[index]); await this.ui.examField('date', index < 2 ? this.state.nearDate : this.state.farDate);
      await this.ui.examField('start', this.state.start); await this.ui.examField('end', this.state.end); await this.ui.saveExam(this.state.names[index]);
      await this.unchangedExceptOwn(); this.state.exams = SnapshotCodec.decode(await this.raw()).exams; await this.writeState();
    }
    if (this.state.exams.length !== baseline.exams.length + 3) { throw new Error('The actual forms did not retain the baseline and persist exactly three own exams'); }
    for (const mode of ['light', 'dark']) {
      await this.setTheme(mode); await this.mode('exam'); await this.grid();
      const expected = mode === 'light' ? 1 : 0; const deadline = Date.now() + 5000;
      while (this.context.config.colorMode !== expected) {
        if (Date.now() >= deadline) { throw new Error('Actual native exam theme did not match its setting'); } await this.ui.driver.delayMs(100);
      }
      const path = `${this.context.filesDir}/e2e-${this.ui.run}-exam-grid-${mode}.png`;
      if (!await this.ui.driver.screenCap(path)) { throw new Error('Actual exam grid frame was not captured'); }
      await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_EXAM_GRID_FRAME] mode=${mode} nativeColor=${this.context.config.colorMode} path=${path} retainedOwnedSameCellExams=2 baselineExams=${baseline.exams.length} excludedDay31=true`);
    }
    await this.ui.tap(ON.id(`exam-grid-cell-${this.state.day}-${this.state.section}`), 'open the actual two-exam cell');
    await this.ui.required(ON.text('此时段的考试'), 'actual same-cell exam chooser');
    for (const name of this.state.names.slice(0, 2)) { await this.ui.required(ON.text(`${name} · ${this.state.start}–${this.state.end}`), 'each actual overlapping exam is selectable'); }
    const beforeCancel = await this.raw(); await this.ui.driver.pressBack();
    await this.ui.dismissed(ON.text('此时段的考试'), 'actual exam chooser canceled');
    await this.ui.driver.waitForIdle(500, 5000);
    await this.ui.required(ON.id('exam-grid-panel'), 'normal chooser cancellation');
    if (await this.raw() !== beforeCancel) { throw new Error('Canceling the actual exam chooser changed saved data'); }
    await this.ui.tap(ON.id(`exam-grid-cell-${this.state.day}-${this.state.section}`), 'reopen the actual same-cell chooser');
    await this.ui.tap(ON.text(`${this.state.names[1]} · ${this.state.start}–${this.state.end}`), 'normal choice opens actual exam management');
    await this.ui.required(ON.id('exam-add'), 'actual exam manager');
    for (const name of this.state.names) { await this.ui.seek(ON.text(name), 'all own exams retained in management'); }
    const otherWeek = this.state.week < baseline.settings.maxWeek ? this.state.week + 1 : this.state.week - 1;
    await this.mode('exam'); await this.pickWeek(otherWeek);
    const otherCount = this.baselineCellCount(otherWeek, this.state.day);
    const otherLabel = ON.id(`exam-grid-label-${this.state.day}-${this.state.section}`);
    if (!otherCount) { await this.ui.absent(otherLabel, 'owned near exams do not leak into the empty baseline cell of another week'); }
    else if (otherCount > 1) { await this.ui.value(otherLabel, `${otherCount} 场考试`, 'another week retains its actual existing exam count'); }
    else {
      const otherDate = dateText(weekDates(baseline.settings, otherWeek)[this.state.day]);
      const existing = baseline.exams.find((exam: Exam): boolean => exam.examDate === otherDate && examSection(exam, template.times) === this.state.section);
      if (!existing) { throw new Error('The existing exam-cell baseline is inconsistent'); }
      await this.ui.value(otherLabel, `考 ${existing.courseName}`, 'another week retains its actual existing exam');
    }
    await this.ui.value(ON.id('exam-upcoming-count'), this.summaryText(), 'upcoming count is independent of viewed week');
    await this.ui.tap(ON.id('exam-upcoming-summary'), 'actual upcoming-summary management entry'); await this.ui.required(ON.id('exam-add'), 'summary opens management');
    await this.setTheme(baseline.settings.themeMode); await this.mode('exam'); await this.grid();
    this.state.prepared = true; await this.writeState();
    await abilityDelegatorRegistry.getAbilityDelegator().print(`E2E_EXAM_GRID_READY ${this.ui.run}`);
  }
  async readState(requirePrepared: boolean = true): Promise<void> {
    const loaded = JSON.parse(await fileIo.readText(this.path())) as ExamGridState;
    if (loaded.run !== this.ui.run || (requirePrepared && (!loaded.prepared || loaded.exams.length !== SnapshotCodec.decode(loaded.raw).exams.length + 3)) || loaded.names.length !== 3 ||
      JSON.stringify(loaded.names) !== JSON.stringify([this.ui.name('WeekExamA'), this.ui.name('WeekExamB'), this.ui.name('WeekExamFar')]) ||
      !['class', 'exam'].includes(loaded.originalMode) || !loaded.raw) { throw new Error('Actual restart evidence does not identify this prepared run'); }
    SnapshotCodec.decode(loaded.raw); this.state = loaded;
  }
  async verify(): Promise<void> {
    if (await HomeViewPreference.read(this.context) !== 'exam') { throw new Error('The real home exam mode did not survive process restart'); }
    await this.ui.required(ON.id('exam-grid-panel'), 'exam grid visible immediately after actual process restart');
    if (JSON.stringify(SnapshotCodec.decode(await this.raw()).exams) !== JSON.stringify(this.state.exams)) { throw new Error('The three real saved exams changed across restart'); }
    await this.grid();
    await abilityDelegatorRegistry.getAbilityDelegator().print('[E2E_EXAM_GRID_RESTART] persistedMode=exam sameActualThreeExams=true nativeGridVisible=true');
  }
  async cleanup(): Promise<void> {
    if (!this.state.raw) { return; }
    if (await this.ui.driver.findComponent(ON.id('exam-editor'))) {
      await this.ui.tap(ON.id('exam-editor-cancel'), 'normal cancellation of this unfinished own exam form');
      if (await this.ui.driver.findComponent(ON.id('exam-discard-confirm'))) { await this.ui.tap(ON.id('exam-discard-confirm'), 'normal own form discard'); }
      await this.ui.dismissed(ON.id('exam-editor'), 'unfinished own exam editor closed');
    }
    await this.ui.launch();
    await this.unchangedExceptOwn(); await this.ui.tab(1);
    let removed = 0;
    for (const name of this.state.names) {
      if (SnapshotCodec.decode(await this.raw()).exams.some((exam: Exam): boolean => exam.courseName === name)) {
        await this.ui.deleteExam(name); removed++;
      }
    }
    const baseline = SnapshotCodec.decode(this.state.raw);
    if (SnapshotCodec.decode(await this.raw()).settings.themeMode !== baseline.settings.themeMode) { await this.setTheme(baseline.settings.themeMode); }
    await this.mode(this.state.originalMode);
    if (await this.raw() !== this.state.raw || JSON.stringify(await SessionVault.read()) !== this.state.session) { throw new Error('Exam grid cleanup did not restore complete original Preferences and Vault'); }
    await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_EXAM_GRID_RESTORED] exactPreferences=true exactVault=true originalEffectiveHomeMode=true onlyOwnExamsRemoved=true ownedRemoved=${removed}`);
  }
}

export default function examGridTest(): void {
  describe('YunshuExamGridPrepare', (): void => {
    it('three_real_exam_forms_week_grid_overlap_thirty_days_both_themes_and_prepare_restart', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi(); await ui.launch(); const context = (await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility()).context;
      const flow = new ExamGridUi(ui, context, new ExamGridState());
      try { await flow.prepare(); }
      catch (error) {
        try { await flow.cleanup(); }
        catch (cleanupError) { throw new Error(`${(error as Error).message}; cleanup: ${(cleanupError as Error).message}`); }
        throw error as Error;
      }
    });
  });
  describe('YunshuExamGridVerify', (): void => {
    it('actual_process_restart_retains_exam_mode_and_records_then_normal_owned_cleanup', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi(); await ui.launch(); const context = (await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility()).context;
      const flow = new ExamGridUi(ui, context, new ExamGridState()); await flow.readState();
      const errors: Error[] = [];
      try { await flow.verify(); } catch (error) { errors.push(error as Error); }
      finally { try { await flow.cleanup(); } catch (error) { errors.push(error as Error); } }
      if (errors.length) { throw new Error(errors.map((error: Error): string => error.message).join('; ')); }
      await abilityDelegatorRegistry.getAbilityDelegator().print(`E2E_EXAM_GRID_VERIFIED ${ui.run}`);
    });
  });
  describe('YunshuExamGridRecovery', (): void => {
    it('normal_UI_cleanup_of_only_the_explicit_prior_exam_grid_run', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi(); await ui.launch(); const context = (await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility()).context;
      const flow = new ExamGridUi(ui, context, new ExamGridState()); await flow.readState(false); await flow.cleanup();
      await abilityDelegatorRegistry.getAbilityDelegator().print(`E2E_EXAM_GRID_RECOVERED ${ui.run}`);
    });
  });
}
