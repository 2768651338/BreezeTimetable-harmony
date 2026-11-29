import { abilityDelegatorRegistry, MatchPattern, ON, On, Rect } from '@kit.TestKit';
import { preferences } from '@kit.ArkData';
import { beforeAll, describe, it } from '@ohos/hypium';
import { AppData, Course, ScheduleTemplate, dateText, validTime, weekStart } from '../../../main/ets/model/Models';
import { CourseOccurrence, courseOccurrences } from '../../../main/ets/services/ReminderService';
import { SnapshotCodec } from '../../../main/ets/services/SnapshotCodec';
import { LocalOnlyUi } from './LocalOnlyUi';

const TRANSITION_APP: string = 'com.yunshu.timetable';

async function nativeState(): Promise<AppData> {
  const ability = await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility();
  if (ability.context.applicationInfo.name !== TRANSITION_APP || ability.context.abilityInfo.name !== 'EntryAbility') {
    throw new Error('Clock transition observer requires the actual foreground EntryAbility');
  }
  // Observe the real flushed product state, not entry_test's AppStore instance.
  // No puts, cache removal, preference replacement, or synthetic AppData input.
  const store = await preferences.getPreferences(ability.context, { name: 'yunshu_time_native' });
  const raw = await store.get('data', '') as string;
  if (!raw) { throw new Error('Clock transition requires an existing saved native timetable'); }
  return SnapshotCodec.decode(raw);
}

class TransitionPlan {
  plannedAt: number = 0;
  section: number = 0;
  weekday: number = 0;
  startDate: string = '';
  aStart: number = 0;
  aEnd: number = 0;
  bStart: number = 0;
  bEnd: number = 0;
}

class TransitionEvidence {
  run: string = '';
  phase: string = '';
  at: string = '';
  aStart: number = 0;
  expectedNextStart: number = 0;
  expectedNextNameLength: number = 0;
  observedNextNameLength: number = 0;
  nextBounds: Rect | null = null;
  path: string = '';
  captured: boolean = false;
}

class TransitionProgress {
  phase: string = '';
  run: string = '';
  at: string = '';
  aStart: number = 0;
  section: number = 0;
  remainingMs: number = 0;
}

class ClockTransitionUi {
  private ui: LocalOnlyUi;
  private original: AppData;
  private plan: TransitionPlan = new TransitionPlan();
  private mutationAttempted: boolean = false;
  private temporaryId: number = -1;
  private saved: AppData | null = null;
  private initialNext: CourseOccurrence | null = null;
  private templateName: string;
  private nameA: string;
  private nameB: string;

  constructor(ui: LocalOnlyUi, original: AppData) {
    this.ui = ui;
    this.original = original;
    this.templateName = ui.name('ClockSchedule');
    this.nameA = ui.name('ClockA');
    this.nameB = ui.name('ClockB');
  }

  private async fact(phase: string, now: number = Date.now()): Promise<void> {
    const progress = new TransitionProgress();
    progress.phase = phase;
    progress.run = this.ui.run;
    progress.at = new Date(now).toISOString();
    progress.aStart = this.plan.aStart;
    progress.section = this.plan.section;
    progress.remainingMs = this.plan.aStart ? this.plan.aStart - now : 0;
    const message = `[E2E_CLOCK_TRANSITION] ${JSON.stringify(progress)}`;
    console.info(message);
    await abilityDelegatorRegistry.getAbilityDelegator().print(message);
  }

  private time(value: number): string {
    const date = new Date(value);
    return `${date.getHours().toString().padStart(2, '0')}:${date.getMinutes().toString().padStart(2, '0')}`;
  }

  private todayTime(value: string, today: Date): number {
    if (!validTime(value)) { throw new Error('Clock transition prerequisite: original template has an invalid time'); }
    return new Date(`${dateText(today)}T${value}:00`).getTime();
  }

  private choosePlan(): void {
    if (this.original.settings.autoSyncEnabled || this.original.settings.reminderEnabled) {
      throw new Error('Clock transition prerequisite: automatic cloud backup and native course reminders must both be disabled');
    }
    if (this.original.courses.some((course: Course): boolean => course.name === this.nameA || course.name === this.nameB) ||
      this.original.templates.some((template: ScheduleTemplate): boolean => template.name === this.templateName)) {
      throw new Error('Clock transition prerequisite: this run already has records; supply a fresh e2eRun');
    }
    const template = this.original.templates.find((item: ScheduleTemplate): boolean => item.id === this.original.settings.activeScheduleId);
    if (!template || template.times.length < 4) { throw new Error('Clock transition prerequisite: active template needs at least four sections'); }
    const now = Date.now();
    const today = new Date(now);
    const minute = new Date(now);
    minute.setSeconds(0, 0);
    this.plan.plannedAt = now;
    this.plan.aStart = minute.getTime() + 8 * 60000;
    this.plan.aEnd = minute.getTime() + 9 * 60000;
    this.plan.bStart = minute.getTime() + 10 * 60000;
    this.plan.bEnd = minute.getTime() + 11 * 60000;
    this.plan.weekday = today.getDay();
    this.plan.startDate = dateText(weekStart(today, this.original.settings.weekStartsOnSunday));
    if (dateText(new Date(this.plan.bEnd)) !== dateText(today)) {
      throw new Error('Clock transition prerequisite: the complete real-time window must fit in the current local day');
    }
    // n and n+1 are changed. n-1 and n+2 stay untouched and bound the gap.
    // Require the latter to start after now+11 min, as well as after B ends.
    for (let index = 1; index + 2 < template.times.length; index++) {
      const previousEnd = this.todayTime(template.times[index - 1].end, today);
      const followingStart = this.todayTime(template.times[index + 2].start, today);
      if (previousEnd < this.plan.aStart && followingStart > now + 11 * 60000) {
        this.plan.section = index + 1;
        return;
      }
    }
    throw new Error('Clock transition prerequisite: no adjacent sections n/n+1 (n >= 2) fit between unchanged neighboring times for the +8/+11 minute window');
  }

  private async idle(): Promise<AppData> {
    const deadline = Date.now() + 30000;
    while (Date.now() < deadline) {
      // Read first, including when a prior save's UI acknowledgement was lost.
      const actual = await nativeState();
      const busy = await this.ui.driver.findComponent(ON.type('Progress').inWindow(TRANSITION_APP));
      const editor = await this.ui.driver.findComponent(ON.id('course-save').inWindow(TRANSITION_APP));
      const navigation = await this.ui.driver.findComponent(ON.id('tab-0').inWindow(TRANSITION_APP));
      const control = editor || navigation;
      if (!busy && control && await control.isEnabled()) { return actual; }
      await this.ui.driver.delayMs(150);
    }
    throw new Error('Clock transition cleanup cannot determine an idle, acknowledged UI save state');
  }

  private async home(): Promise<void> {
    await this.idle();
    if (await this.ui.driver.findComponent(ON.text('此时段的课程').inWindow(TRANSITION_APP))) {
      await this.ui.driver.pressBack();
      await this.ui.dismissed(ON.text('此时段的课程').inWindow(TRANSITION_APP), 'course chooser canceled normally');
    }
    if (await this.ui.driver.findComponent(ON.text('课程时间重叠').inWindow(TRANSITION_APP))) {
      await this.ui.tap(ON.text('继续编辑').inWindow(TRANSITION_APP), 'cancel unacknowledged overlap save');
      await this.ui.dismissed(ON.text('课程时间重叠').inWindow(TRANSITION_APP), 'overlap dialog');
    }
    if (await this.ui.driver.findComponent(ON.text('删除课程？').inWindow(TRANSITION_APP))) {
      await this.ui.tap(ON.text('取消').inWindow(TRANSITION_APP), 'cancel unfinished course delete dialog');
      await this.ui.dismissed(ON.text('删除课程？').inWindow(TRANSITION_APP), 'unfinished delete dialog');
    }
    if (await this.ui.driver.findComponent(ON.text('放弃本次编辑？').inWindow(TRANSITION_APP))) {
      await this.ui.tap(ON.text('放弃').inWindow(TRANSITION_APP), 'confirm existing course discard dialog');
      await this.ui.dismissed(ON.text('放弃本次编辑？').inWindow(TRANSITION_APP), 'existing course discard dialog');
    }
    if (await this.ui.driver.findComponent(ON.id('course-save').inWindow(TRANSITION_APP))) {
      await this.ui.tap(ON.type('Button').text('取消').inWindow(TRANSITION_APP), 'leave unfinished transition course form');
      await this.ui.required(ON.text('放弃本次编辑？').inWindow(TRANSITION_APP), 'normal transition course discard dialog');
      await this.ui.tap(ON.text('放弃').inWindow(TRANSITION_APP), 'discard unfinished transition course');
      await this.ui.dismissed(ON.text('放弃本次编辑？').inWindow(TRANSITION_APP), 'course discard dialog');
    }
    await this.ui.tap(ON.id('tab-0').inWindow(TRANSITION_APP), 'return to timetable for transition cleanup');
    const discard = await this.ui.driver.waitForComponent(ON.text('放弃未保存的修改？').inWindow(TRANSITION_APP), 700);
    if (discard) {
      await this.ui.tap(ON.text('放弃并离开').inWindow(TRANSITION_APP), 'discard only this transition draft');
      await this.ui.dismissed(ON.text('放弃未保存的修改？').inWindow(TRANSITION_APP), 'settings navigation discard dialog');
    }
    await this.ui.required(ON.id('add-course').inWindow(TRANSITION_APP), 'timetable ready after normal navigation');
  }

  private assertSame(expected: AppData, actual: AppData, label: string): void {
    if (JSON.stringify(expected) !== JSON.stringify(actual)) { throw new Error(`Native business state differs: ${label}`); }
  }

  private checkOnlyOwnedChanges(actual: AppData): void {
    // Normalize only this test's allowed mutations on a detached observation.
    // This comparison copy is never submitted to the app or native storage.
    const observed = SnapshotCodec.decode(JSON.stringify(actual));
    observed.courses = observed.courses.filter((course: Course): boolean => course.name !== this.nameA && course.name !== this.nameB);
    observed.templates = observed.templates.filter((template: ScheduleTemplate): boolean => template.id !== this.temporaryId);
    observed.settings.startDate = this.original.settings.startDate;
    observed.settings.activeScheduleId = this.original.settings.activeScheduleId;
    this.assertSame(this.original, observed, 'setup may change only this run courses/template, active template and startDate');
  }

  private checkSavedTemplate(actual: AppData): void {
    const template = actual.templates.find((item: ScheduleTemplate): boolean => item.name === this.templateName);
    if (!template || this.original.templates.some((item: ScheduleTemplate): boolean => item.id === template.id)) {
      throw new Error('UI did not save a distinct transition template');
    }
    this.temporaryId = template.id;
    if (actual.settings.activeScheduleId !== template.id || actual.settings.startDate !== this.plan.startDate) {
      throw new Error('UI did not persist the temporary active template and current-week start date');
    }
    const index = this.plan.section - 1;
    if (template.times[index].start !== this.time(this.plan.aStart) || template.times[index].end !== this.time(this.plan.aEnd) ||
      template.times[index + 1].start !== this.time(this.plan.bStart) || template.times[index + 1].end !== this.time(this.plan.bEnd)) {
      throw new Error('The four real UI section-time edits did not persist exactly');
    }
    const source = this.original.templates.find((item: ScheduleTemplate): boolean => item.id === this.original.settings.activeScheduleId);
    if (!source || source.times.length !== template.times.length) { throw new Error('Temporary template was not copied from the original active template'); }
    for (let offset = 0; offset < source.times.length; offset++) {
      if (offset !== index && offset !== index + 1 && JSON.stringify(source.times[offset]) !== JSON.stringify(template.times[offset])) {
        throw new Error('Copying the temporary template changed an unselected section');
      }
    }
    this.checkOnlyOwnedChanges(actual);
  }

  private async createCourse(name: string, section: number): Promise<void> {
    await this.ui.tab(0);
    await this.ui.tap(ON.id('add-course').inWindow(TRANSITION_APP), 'create this run transition course');
    await this.ui.fill(this.ui.courseName().inWindow(TRANSITION_APP), name, 'transition course name');
    const weekday = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'][this.plan.weekday];
    await this.ui.tap(ON.type('Button').text(weekday, MatchPattern.STARTS_WITH).inWindow(TRANSITION_APP), 'actual device weekday');
    const select: On = ON.type('Select').isAfter(ON.text('节次')).isBefore(ON.text('至')).inWindow(TRANSITION_APP);
    await this.ui.tap(select, 'open actual course start-section menu');
    await this.ui.tap(ON.text(`第 ${section} 节`).inWindow(TRANSITION_APP), 'choose actual single-section start');
    await this.ui.tap(ON.type('Button').text('全选').inWindow(TRANSITION_APP), 'all teaching weeks for transition course');
    await this.ui.saveCourse();
    const actual = await nativeState();
    const matches = actual.courses.filter((course: Course): boolean => course.name === name);
    const dayIndex = (this.plan.weekday + (actual.settings.weekStartsOnSunday ? 0 : 6)) % 7;
    if (matches.length !== 1 || matches[0].startSection !== section || matches[0].endSection !== section ||
      matches[0].dayIndex !== dayIndex || matches[0].weeks.length !== actual.settings.maxWeek ||
      matches[0].weeks.some((week: number): boolean => week < 1 || week > actual.settings.maxWeek)) {
      throw new Error('UI did not save exactly one single-section course for the actual weekday and all teaching weeks');
    }
  }

  async setup(): Promise<void> {
    this.choosePlan();
    await this.fact('preconditions-verified');
    await this.ui.tab(3);
    await this.ui.tap(ON.id(`settings-template-${this.original.settings.activeScheduleId}`).inWindow(TRANSITION_APP), 'select original active template as copy source');
    this.mutationAttempted = true;
    await this.ui.addTemplate(this.templateName);
    // Activate while the untouched copy is valid, then edit and save once.
    await this.ui.tap(ON.id('settings-template-activate').inWindow(TRANSITION_APP), 'activate temporary template in draft');
    await this.ui.fill(ON.id(`settings-section-${this.plan.section}-start`).inWindow(TRANSITION_APP), this.time(this.plan.aStart), 'transition A start');
    await this.ui.fill(ON.id(`settings-section-${this.plan.section}-end`).inWindow(TRANSITION_APP), this.time(this.plan.aEnd), 'transition A end');
    await this.ui.fill(ON.id(`settings-section-${this.plan.section + 1}-start`).inWindow(TRANSITION_APP), this.time(this.plan.bStart), 'transition B start');
    await this.ui.fill(ON.id(`settings-section-${this.plan.section + 1}-end`).inWindow(TRANSITION_APP), this.time(this.plan.bEnd), 'transition B end');
    await this.ui.fill(ON.id('settings-start-date').inWindow(TRANSITION_APP), this.plan.startDate, 'temporary current-week start date');
    await this.capture('before-settings-save');
    await this.ui.saveSettings();
    this.checkSavedTemplate(await nativeState());
    await this.capture('after-settings-save');
    await this.createCourse(this.nameA, this.plan.section);
    await this.createCourse(this.nameB, this.plan.section + 1);
    this.saved = await nativeState();
    this.checkSavedTemplate(this.saved);
    const occurrences = courseOccurrences(this.saved);
    if (!occurrences.some((item: CourseOccurrence): boolean => item.course.name === this.nameA && item.startTime === this.plan.aStart && item.endTime === this.plan.aEnd) ||
      !occurrences.some((item: CourseOccurrence): boolean => item.course.name === this.nameB && item.startTime === this.plan.bStart && item.endTime === this.plan.bEnd)) {
      throw new Error('The real saved timetable does not contain the planned A/B occurrences today');
    }
    if (Date.now() >= this.plan.aStart) { throw new Error('Transition setup exceeded the real A start; clock was not altered'); }
  }

  private nextAt(data: AppData, at: number): CourseOccurrence {
    // Production pure calculation excludes dates before startDate and sorts
    // startTime ascending, then course.id ascending, matching ClockPanel.
    const next = courseOccurrences(data).find((item: CourseOccurrence): boolean => item.startTime > at);
    if (!next) { throw new Error('Saved timetable has no actual future occurrence at the observed device time'); }
    return next;
  }

  private async checkNext(expected: CourseOccurrence): Promise<boolean> {
    const title = await this.ui.driver.findComponent(ON.id('clock-next-course').inWindow(TRANSITION_APP));
    if (!title || await title.getText() !== expected.course.name) { return false; }
    const bounds = await title.getBounds();
    if (bounds.right <= bounds.left || bounds.bottom <= bounds.top) { return false; }
    const section = `第 ${this.occurrenceWeek(expected)} 周 · 第 ${expected.course.startSection}–${expected.course.endSection} 节`;
    const detail = await this.ui.driver.findComponent(ON.text(section).within(ON.id('clock-next-card')).inWindow(TRANSITION_APP));
    // Metadata also detects stale objects when two real courses share a name.
    return !!detail;
  }

  private occurrenceWeek(item: CourseOccurrence): number {
    if (!this.saved) { throw new Error('No actual saved timetable for occurrence week'); }
    const start = new Date(`${this.saved.settings.startDate}T00:00:00`);
    const day = new Date(item.startTime);
    const first = weekStart(start, this.saved.settings.weekStartsOnSunday);
    const current = weekStart(day, this.saved.settings.weekStartsOnSunday);
    const days = Math.round((Date.UTC(current.getFullYear(), current.getMonth(), current.getDate()) -
      Date.UTC(first.getFullYear(), first.getMonth(), first.getDate())) / 86400000);
    return Math.floor(days / 7) + 1;
  }

  async observeBoundary(): Promise<void> {
    if (!this.saved) { throw new Error('Transition courses have not been saved'); }
    await this.ui.tab(2);
    // This is the sole entry to ClockPanel. Subsequent operations only observe
    // or scroll this same native page; no navigation/remount forces a refresh.
    await this.ui.seek(ON.id('clock-next-course').inWindow(TRANSITION_APP), 'initial real next course');
    const initialAt = Date.now();
    if (initialAt >= this.plan.aStart) { throw new Error('A already started before the initial native clock node was recorded'); }
    this.initialNext = this.nextAt(this.saved, initialAt);
    if (!await this.checkNext(this.initialNext)) { throw new Error('Initial native next-course node differs from real saved occurrences'); }
    await this.capture('clock-before-boundary', this.initialNext);
    if (Date.now() >= this.plan.aStart) { throw new Error('A started before initial clock evidence completed'); }
    let lastReport = Date.now();
    while (Date.now() < this.plan.aStart + 1000) {
      if (!await this.ui.driver.findComponent(ON.id('clock-panel').inWindow(TRANSITION_APP))) {
        throw new Error('ClockPanel disappeared during the real-time boundary wait');
      }
      if (Date.now() - lastReport >= 30000) { await this.fact('waiting-real-device-time'); lastReport = Date.now(); }
      await this.ui.driver.delayMs(Math.min(1000, Math.max(1, this.plan.aStart + 1000 - Date.now())));
    }
    const actual = await nativeState();
    this.assertSame(this.saved, actual, 'business data changed while waiting on the clock page');
    await this.ui.seek(ON.id('clock-next-course').inWindow(TRANSITION_APP), 'next-course node after real A start');
    const deadline = Date.now() + 5000;
    let expected = this.nextAt(actual, Date.now());
    while (!await this.checkNext(expected)) {
      if (Date.now() >= deadline) {
        await this.capture('clock-stale-next-course', expected);
        throw new Error('Native clock-next-course or its section metadata stayed stale after the real A start');
      }
      await this.ui.driver.delayMs(150);
      expected = this.nextAt(actual, Date.now());
    }
    if (expected.startTime === this.initialNext.startTime && expected.course.id === this.initialNext.course.id) {
      throw new Error('No actual next-occurrence transition was exercised at A start');
    }
    const now = Date.now();
    if (now >= this.plan.aEnd) { throw new Error('Boundary observation missed the entire real A lesson'); }
    const active = courseOccurrences(actual).filter((item: CourseOccurrence): boolean => item.startTime <= now && item.endTime > now);
    if (!active.length) { throw new Error('Real A start produced no ongoing occurrence'); }
    const current = await this.ui.seek(ON.id('clock-current-course').inWindow(TRANSITION_APP), 'actual ongoing course after A start');
    if (await current.getText() !== active[0].course.name) { throw new Error('Native current course differs from actual ongoing occurrence ordering'); }
    await this.capture('clock-current-after-boundary');
    await this.ui.seek(ON.id('clock-next-course').inWindow(TRANSITION_APP), 'visible next-course evidence after boundary');
    expected = this.nextAt(actual, Date.now());
    if (!await this.checkNext(expected)) { throw new Error('Next-course evidence no longer matches the actual saved occurrence'); }
    await this.capture('clock-after-boundary', expected);
    await this.fact('real-boundary-verified');
  }

  async capture(phase: string, expected: CourseOccurrence | null = null): Promise<void> {
    const ability = await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility();
    const evidence = new TransitionEvidence();
    evidence.run = this.ui.run;
    evidence.phase = phase;
    evidence.at = new Date().toISOString();
    evidence.aStart = this.plan.aStart;
    if (expected) {
      evidence.expectedNextStart = expected.startTime;
      evidence.expectedNextNameLength = expected.course.name.length;
    }
    const next = await this.ui.driver.findComponent(ON.id('clock-next-course').inWindow(TRANSITION_APP));
    if (next) { evidence.observedNextNameLength = (await next.getText()).length; evidence.nextBounds = await next.getBounds(); }
    evidence.path = `${ability.context.filesDir}/e2e-clock-${this.ui.run}-${phase}-${Date.now()}.png`;
    evidence.captured = await this.ui.driver.screenCap(evidence.path);
    const message = `[E2E_CLOCK_TRANSITION_SCREENSHOT] ${JSON.stringify(evidence)}`;
    console.info(message);
    await abilityDelegatorRegistry.getAbilityDelegator().print(message);
    if (!evidence.captured) { throw new Error(`Native transition screenshot failed: ${phase}`); }
  }

  async cleanup(): Promise<void> {
    // Inspect committed reality even after failed/unknown save acknowledgements.
    let actual = await this.idle();
    if (!this.mutationAttempted) {
      this.assertSame(this.original, actual, 'precondition failure must leave business data untouched');
      await this.fact('cleanup-no-mutation');
      return;
    }
    const errors: string[] = [];
    await this.home();
    for (const name of [this.nameA, this.nameB]) {
      actual = await nativeState();
      const owned = actual.courses.filter((course: Course): boolean => course.name === name &&
        !this.original.courses.some((source: Course): boolean => source.id === course.id));
      for (let index = 0; index < owned.length; index++) {
        try { await this.ui.deleteCourse(name); }
        catch (err) {
          errors.push(`UI course cleanup: ${(err as Error).message}`);
          // Do not repeat an uncertain delete. Inspect actual saved state first.
          actual = await this.idle();
          if (actual.courses.some((course: Course): boolean => course.id === owned[index].id)) { break; }
        }
      }
    }
    try {
      await this.home();
      actual = await nativeState();
      const temporary = actual.templates.filter((item: ScheduleTemplate): boolean => item.name === this.templateName &&
        !this.original.templates.some((source: ScheduleTemplate): boolean => source.id === item.id));
      if (actual.settings.activeScheduleId !== this.original.settings.activeScheduleId ||
        actual.settings.startDate !== this.original.settings.startDate || temporary.length) {
        await this.ui.tab(3);
        await this.ui.tap(ON.id(`settings-template-${this.original.settings.activeScheduleId}`).inWindow(TRANSITION_APP), 'restore original selected template');
        const activate = await this.ui.seek(ON.id('settings-template-activate').inWindow(TRANSITION_APP), 'original template activation state');
        if (await activate.isEnabled()) { await this.ui.tap(ON.id('settings-template-activate').inWindow(TRANSITION_APP), 'reactivate original template'); }
        for (const item of temporary) {
          if (this.temporaryId !== -1 && item.id !== this.temporaryId) { throw new Error('Cleanup template identity differs from the saved transition template'); }
          await this.ui.tap(ON.id(`settings-template-${item.id}`).inWindow(TRANSITION_APP), 'select only this run temporary template');
          await this.ui.tap(ON.id('settings-template-delete').inWindow(TRANSITION_APP), 'delete only this run temporary template');
          await this.ui.tap(ON.id('settings-template-delete-confirm').inWindow(TRANSITION_APP), 'confirm transition template deletion');
        }
        await this.ui.fill(ON.id('settings-start-date').inWindow(TRANSITION_APP), this.original.settings.startDate, 'restore original semester start date');
        await this.ui.saveSettings();
      }
    } catch (err) { errors.push(`UI template/date cleanup: ${(err as Error).message}`); }
    actual = await this.idle();
    try { this.assertSame(this.original, actual, 'final cleanup must restore every original business field'); }
    catch (err) { errors.push((err as Error).message); }
    await this.fact(errors.length ? 'cleanup-failed' : 'cleanup-verified');
    if (errors.length) { throw new Error(errors.join('\n')); }
  }
}

export default function clockTransitionTest(): void {
  describe('YunshuClockTransition', (): void => {
    let ui: LocalOnlyUi;
    beforeAll(async (): Promise<void> => { ui = new LocalOnlyUi(); await ui.launch(); });

    it('real_time_next_course_boundary_and_restore_original_business_state', 0, async (): Promise<void> => {
      const actions = new ClockTransitionUi(ui, await nativeState());
      const failures: Error[] = [];
      try { await actions.setup(); await actions.observeBoundary(); }
      catch (err) {
        failures.push(err as Error);
        try { await actions.capture('failure-before-cleanup'); }
        catch (captureError) { failures.push(captureError as Error); }
      } finally {
        try { await actions.cleanup(); }
        catch (cleanupError) {
          failures.push(cleanupError as Error);
          const progress = new TransitionProgress();
          progress.phase = 'cleanup-incomplete';
          progress.run = ui.run;
          progress.at = new Date().toISOString();
          const message = `[E2E_CLOCK_TRANSITION] ${JSON.stringify(progress)}`;
          console.info(message);
          try { await abilityDelegatorRegistry.getAbilityDelegator().print(message); }
          catch (reportError) { failures.push(reportError as Error); }
        }
      }
      if (failures.length === 1) { throw failures[0]; }
      if (failures.length > 1) {
        throw new Error(failures.map((error: Error, index: number): string => `${index + 1}. ${error.message}`).join('\n'));
      }
      await abilityDelegatorRegistry.getAbilityDelegator().print(`E2E_CLOCK_TRANSITION_VERIFIED ${ui.run}`);
    });
  });
}
