import { common } from '@kit.AbilityKit';
import { abilityDelegatorRegistry, Component, MatchPattern, ON, On, Rect } from '@kit.TestKit';
import { preferences } from '@kit.ArkData';
import { window } from '@kit.ArkUI';
import { calendarManager } from '@kit.CalendarKit';
import { notificationManager } from '@kit.NotificationKit';
import { reminderAgentManager, workScheduler } from '@kit.BackgroundTasksKit';
import { describe, it } from '@ohos/hypium';
import { AppData, AuthSession, Course, ScheduleTemplate, SectionTime, dateText, localDate } from '../../../main/ets/model/Models';
import { CourseOccurrence, ReminderCoverage, courseOccurrences } from '../../../main/ets/services/ReminderService';
import { SnapshotCodec } from '../../../main/ets/services/SnapshotCodec';
import { SessionVault } from '../../../main/ets/services/SessionVault';
import { LocalOnlyUi } from './LocalOnlyUi';

const NATIVE_APP: string = 'com.yunshu.timetable';
const CALENDAR_ACCOUNT: string = 'com.yunshu.timetable.courses.v1';
class NativeEvidence {
  phase: string = ''; bundle: string = ''; title: string = ''; text: string = '';
  bounds: Rect | null = null; path: string = ''; captured: boolean = false;
}
class NativeRegistrationEvidence {
  calendarIds: number[] = []; reminderIds: number[] = []; workId: number = 730031;
  deliveryVerified: boolean = false; periodicCallbackVerified: boolean = false;
}
class NativeDeliveryEvidence {
  triggerAt: number = 0; observedAt: number = 0; notificationId: number = -1;
  activeCount: number = 0; contentType: number = -1; titleLength: number = 0; delivered: boolean = false;
}

class NativeSystemUi {
  private ui: LocalOnlyUi; private context: common.UIAbilityContext;
  private before: AppData | null = null; private session: AuthSession | null = null;
  private started: boolean = false; private calendarAttempted: boolean = false;
  private backgrounded: boolean = false;
  private ownId: number = -1; private occurrences: CourseOccurrence[] = [];
  private leadMinutes: number = 0; private triggerAt: number = 0; private leadEdited: boolean = false;
  private otherRows: calendarManager.Event[] | null = null;
  private otherReminders: reminderAgentManager.ReminderInfo[] = [];
  constructor(ui: LocalOnlyUi, context: common.UIAbilityContext) { this.ui = ui; this.context = context; }
  private name(): string { return this.ui.name('NativeCourse'); }
  private key(): string { return `yunshu-time-course-v1:${this.ownId}:`; }
  private async data(): Promise<AppData> {
    const prefs = await preferences.getPreferences(this.context, { name: 'yunshu_time_native' });
    const raw = await prefs.get('data', '') as string;
    if (!raw) { throw new Error('NativeSystem requires actual persisted timetable data'); }
    return SnapshotCodec.decode(raw);
  }
  private managed(info: reminderAgentManager.ReminderInfo): boolean {
    return info.reminderReq.groupId?.startsWith('yunshu-time-course-v1:') === true &&
      info.reminderReq.wantAgent?.pkgName === NATIVE_APP && info.reminderReq.wantAgent?.abilityName === 'EntryAbility';
  }
  private rows(events: calendarManager.Event[]): string {
    return JSON.stringify(events.slice().sort((a: calendarManager.Event, b: calendarManager.Event): number => (a.id || 0) - (b.id || 0)));
  }
  private async events(): Promise<calendarManager.Event[]> {
    const calendars = await calendarManager.getCalendarManager(this.context).getAllCalendars();
    const own = calendars.find((item: calendarManager.Calendar): boolean =>
      item.getAccount().name === CALENDAR_ACCOUNT && item.getAccount().type === calendarManager.CalendarType.LOCAL);
    if (!own) { throw new Error('UI calendar export did not create its dedicated native account'); }
    return await own.getEvents();
  }
  private async diagnostic(phase: string): Promise<void> {
    const report = new NativeEvidence(); report.phase = phase;
    const focused = await this.ui.driver.findWindow({ focused: true });
    if (focused) { report.bundle = await focused.getBundleName(); report.title = await focused.getTitle(); }
    report.path = `${this.context.filesDir}/e2e-${this.ui.run}-native-${Date.now()}.png`;
    report.captured = await this.ui.driver.screenCap(report.path);
    await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_NATIVE_SURFACE] ${JSON.stringify(report)}`);
    const nodes = await this.ui.driver.findComponents(ON.type('Text').inWindow(report.bundle || NATIVE_APP));
    if (nodes) {
      for (let index = 0; index < Math.min(nodes.length, 40); index++) {
        const node = new NativeEvidence(); node.phase = phase;
        node.text = (await nodes[index].getText()).substring(0, 200); node.bounds = await nodes[index].getBounds();
        await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_NATIVE_NODE] ${JSON.stringify(node)}`);
      }
    }
  }
  private async permission(topic: string, allow: boolean = true): Promise<boolean> {
    const focused = await this.ui.driver.findWindow({ focused: true });
    if (!focused) { return false; }
    const bundle = await focused.getBundleName();
    if (!bundle) { return false; }
    const buttons = await this.ui.driver.findComponents(ON.text(allow ? '允许' : '不允许').inWindow(bundle));
    if (bundle === NATIVE_APP && (!buttons || !buttons.length)) { return false; }
    const topics = await this.ui.driver.findComponents(ON.text(topic, MatchPattern.CONTAINS).inWindow(bundle));
    let target = false;
    if (topics) { for (const node of topics) {
      const text = await node.getText(); const bounds = await node.getBounds();
      if (text !== '导出到系统日历' && text !== '仅同步晚风课表专属日历中的未来课程' &&
        bounds.right > bounds.left && bounds.bottom > bounds.top) { target = true; break; }
    } }
    const bounds = buttons && buttons.length === 1 ? await buttons[0].getBounds() : null;
    if (!target || !buttons || buttons.length !== 1 || !bounds || bounds.right <= bounds.left || bounds.bottom <= bounds.top || !await buttons[0].isEnabled()) {
      await this.diagnostic(`unknown-${topic}-permission`);
      throw new Error('Unknown native permission surface/label; no guessed button was clicked');
    }
    await buttons[0].click();
    await this.ui.driver.delayMs(300);
    return true;
  }
  private async completed(topic: string, zero: boolean = false, enabled: boolean = false): Promise<void> {
    const deadline = Date.now() + 45000;
    while (Date.now() < deadline) {
      await this.permission(topic);
      const status = await this.ui.driver.findComponent(ON.id('status-message').inWindow(NATIVE_APP));
      const text = status ? await status.getText() : '';
      const busy = await this.ui.driver.findComponent(ON.type('Progress').inWindow(NATIVE_APP));
      const success = topic === '日历' ? (zero ? text === '系统日历同步完成，本次新增 0 条课程' :
        /^系统日历同步完成，本次新增 \d+ 条课程$/.test(text)) : text === '提醒设置已保存';
      if (!busy && success && (topic === '日历' || (await this.data()).settings.reminderEnabled === enabled)) { return; }
      await this.ui.driver.delayMs(150);
    }
    await this.diagnostic(`incomplete-${topic}`);
    throw new Error('Native UI operation did not complete; inspect permission/status evidence');
  }
  private async home(): Promise<void> {
    const nativeWindow = await window.getLastWindow(this.context);
    if (nativeWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_KEYBOARD).bottomRect.height > 0) {
      await this.ui.driver.pressBack();
      const deadline = Date.now() + 3000;
      while (nativeWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_KEYBOARD).bottomRect.height > 0) {
        if (Date.now() >= deadline) { throw new Error('Native keyboard did not close before navigation'); }
        await this.ui.driver.delayMs(100);
      }
    }
    for (let attempt = 0; attempt < 3; attempt++) {
      const discard = ON.text('放弃本次编辑？').inWindow(NATIVE_APP);
      if (await this.ui.driver.findComponent(discard)) {
        await this.ui.tap(ON.text('放弃').inWindow(NATIVE_APP), 'confirm unfinished course discard');
        await this.ui.dismissed(discard, 'course discard dialog');
        break;
      }
      if (!await this.ui.driver.findComponent(ON.id('course-save').inWindow(NATIVE_APP))) { break; }
      // An open native Select menu can consume the first outside tap. Observe
      // the editor again instead of assuming every Cancel must open a dialog.
      await this.ui.tap(ON.type('Button').text('取消').inWindow(NATIVE_APP), 'cancel unfinished native test course');
      await this.ui.driver.waitForComponent(discard, 2000);
      if (!await this.ui.driver.waitForIdle(300, 3000)) { throw new Error('Native course cancellation did not settle'); }
    }
    if (await this.ui.driver.findComponent(ON.id('course-save').inWindow(NATIVE_APP))) {
      throw new Error('Native course editor remained after bounded normal cancellation');
    }
    if (!await this.ui.driver.findComponent(ON.id('tab-0').inWindow(NATIVE_APP))) {
      await this.ui.tap(ON.id('header-back').inWindow(NATIVE_APP), 'normal native test page return');
    }
    await this.ui.tab(0);
  }
  private async exportCalendar(zero: boolean = false): Promise<void> {
    await this.home(); await this.ui.tab(3);
    await this.ui.tap(ON.text('导入、备份与分享', MatchPattern.STARTS_WITH).inWindow(NATIVE_APP), 'calendar transfer entry');
    this.calendarAttempted = true;
    await this.ui.tap(ON.text('导出到系统日历', MatchPattern.STARTS_WITH).inWindow(NATIVE_APP), 'actual UI calendar export');
    await this.completed('日历', zero);
  }
  private async reminder(enabled: boolean): Promise<void> {
    await this.home(); await this.ui.tab(3);
    if (!this.before) { throw new Error('Missing original reminder settings'); }
    await this.fillLead(enabled ? this.leadMinutes : this.before.settings.reminderMinutes);
    const button = await this.ui.seek(ON.id('reminder-toggle').inWindow(NATIVE_APP), 'actual reminder toggle');
    if (await button.getText() !== (enabled ? '开启课程提醒' : '关闭课程提醒')) { throw new Error('Reminder toggle state differs from actual native settings'); }
    if (enabled && this.triggerAt <= Date.now() + 15000) { throw new Error('Real reminder trigger became too close during UI preparation'); }
    await this.ui.tap(ON.id('reminder-toggle').inWindow(NATIVE_APP), 'toggle reminders through product UI');
    await this.completed('通知', false, enabled);
    if ((await this.data()).settings.reminderMinutes !== (enabled ? this.leadMinutes : this.before.settings.reminderMinutes)) { throw new Error('UI reminder lead minutes did not persist'); }
    if (!enabled) { this.leadEdited = false; }
  }
  private async fillLead(minutes: number): Promise<void> {
    this.leadEdited = true;
    await this.ui.fill(ON.id('reminder-minutes').inWindow(NATIVE_APP), minutes.toString(), 'actual reminder lead minutes');
  }
  private async selectSection(selector: On, index: number, label: string): Promise<void> {
    const caption = `第 ${index} 节`;
    const field = await this.ui.seek(selector.inWindow(NATIVE_APP), label);
    if (await field.getText() === caption) { return; }
    await field.click();
    const menu = await this.ui.required(ON.type('Menu'), `${label} actual native menu`);
    const menuArea = await menu.getBounds();
    const deadline = Date.now() + 15000;
    while (Date.now() < deadline) {
      // The real tree exposes both Option and its nested Text with this same
      // caption, as well as the other Select's value. Only Option is actionable.
      const matches = await this.ui.driver.findComponents(ON.type('Option').text(caption));
      const options: Component[] = []; const positions: string[] = [];
      if (matches) {
        for (const match of matches) {
          const bounds = await match.getBounds();
          if (bounds.right <= bounds.left || bounds.bottom <= bounds.top || !await match.isEnabled() ||
            bounds.left < menuArea.left || bounds.right > menuArea.right ||
            bounds.top < menuArea.top || bounds.bottom > menuArea.bottom) {
            continue;
          }
          const key = JSON.stringify(bounds);
          if (!positions.includes(key)) { positions.push(key); options.push(match); }
        }
      }
      if (options.length === 1) {
        const option = options[0];
        await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_NATIVE_SECTION_OPTION] ${JSON.stringify({
          label: label, expected: index, type: await option.getType(), id: await option.getId(), bounds: await option.getBounds()
        })}`);
        await option.click();
        await this.ui.required(selector.text(caption).inWindow(NATIVE_APP), `${label} selected actual dropdown option`);
        return;
      }
      await this.ui.driver.delayMs(150);
    }
    const screenshot = `${this.context.filesDir}/e2e-${this.ui.run}-section-option-unobservable.png`;
    await this.ui.driver.screenCap(screenshot);
    throw new Error(`No unique actual Option inside the native menu: ${label}; ${screenshot}`);
  }
  private async todayCourse(): Promise<void> {
    const data = await this.data(); const now = new Date();
    const template = data.templates.find((item: ScheduleTemplate): boolean => item.id === data.settings.activeScheduleId);
    if (!template) { throw new Error('Native delivery prerequisite: active timetable template is missing'); }
    const section = template.times.find((time: SectionTime): boolean => (time.index >= 2 || template.times.length === 1) &&
      new Date(`${dateText(now)}T${time.start}:00`).getTime() > now.getTime() + 10 * 60000);
    if (!section) { throw new Error('Native delivery prerequisite: no existing single section begins today more than ten minutes from now'); }
    await this.ui.openCourse(this.name());
    await this.ui.tap(ON.type('Button').text(['周日','周一','周二','周三','周四','周五','周六'][now.getDay()], MatchPattern.STARTS_WITH), 'edit NativeCourse to actual today');
    await this.selectSection(ON.type('Select').isAfter(ON.text('节次')).isBefore(ON.text('至')),
      section.index, 'actual future start section');
    await this.selectSection(ON.type('Select').isAfter(ON.text('至')).isBefore(ON.id('course-input-location')),
      section.index, 'actual future end section');
    await this.ui.tap(ON.type('Button').text('全选'), 'keep all teaching weeks'); await this.ui.saveCourse();
    const saved = await this.data(); const own = saved.courses.find((course: Course): boolean => course.id === this.ownId);
    const day = (now.getDay() + (saved.settings.weekStartsOnSunday ? 0 : 6)) % 7;
    await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_NATIVE_SAVED_COURSE] ${JSON.stringify({
      found: !!own, actualDay: own ? own.dayIndex : -1, expectedDay: day,
      actualStart: own ? own.startSection : -1, actualEnd: own ? own.endSection : -1, expectedSection: section.index,
      actualWeeks: own ? own.weeks.length : -1, expectedWeeks: saved.settings.maxWeek
    })}`);
    if (!own || own.startSection !== section.index || own.endSection !== section.index || own.dayIndex !== day || own.weeks.length !== saved.settings.maxWeek) { throw new Error('UI did not save today/single-section/all-weeks course'); }
    if (dateText(new Date()) !== dateText(now)) { throw new Error('Local day changed during NativeCourse editing'); }
  }
  private async delivery(notificationId: number): Promise<void> {
    const report = new NativeDeliveryEvidence(); report.triggerAt = this.triggerAt; report.notificationId = notificationId;
    const before = await notificationManager.getActiveNotifications();
    if (Date.now() < this.triggerAt && before.some((item: notificationManager.NotificationRequest): boolean => item.id === notificationId && item.content.normal?.title === this.name())) { throw new Error('Own notification appeared before its real trigger'); }
    let lastLog = 0;
    while (Date.now() < this.triggerAt) {
      if (Date.now() - lastLog >= 30000) { await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_NATIVE_WAIT] now=${Date.now()} trigger=${this.triggerAt}`); lastLog = Date.now(); }
      await this.ui.driver.delayMs(Math.min(1000, Math.max(1, this.triggerAt - Date.now())));
    }
    while (Date.now() <= this.triggerAt + 15000) {
      const active = await notificationManager.getActiveNotifications(); report.observedAt = Date.now(); report.activeCount = active.length;
      for (const item of active.filter((entry: notificationManager.NotificationRequest): boolean => entry.id === notificationId)) {
        report.contentType = item.content.contentType === undefined ? -1 : item.content.contentType; report.titleLength = item.content.normal?.title.length || 0;
        if (!item.content.normal || (item.content.contentType !== undefined && Number(item.content.contentType) !== Number(notificationManager.ContentType.NOTIFICATION_CONTENT_BASIC_TEXT))) { await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_NATIVE_DELIVERY] ${JSON.stringify(report)}`); throw new Error('Actual delivered notification has no basic normal content; alternate types were not accepted'); }
        report.delivered = item.content.normal.title === this.name() && report.observedAt <= this.triggerAt + 15000;
        if (report.delivered) { await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_NATIVE_DELIVERY] ${JSON.stringify(report)}`); return; }
      }
      await this.ui.driver.delayMs(500);
    }
    await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_NATIVE_DELIVERY] ${JSON.stringify(report)}`);
    throw new Error('Own native notificationId and exact normal title were not observed within fifteen seconds of the real trigger');
  }
  async run(): Promise<void> {
    this.before = await this.data(); this.session = await SessionVault.read();
    if (this.before.settings.autoSyncEnabled || this.before.settings.reminderEnabled || !this.before.settings.startDate) {
      throw new Error('NativeSystem prerequisite: autoSync=false, reminder=false and an existing valid startDate');
    }
    localDate(this.before.settings.startDate);
    if (this.before.courses.some((course: Course): boolean => course.name === this.name())) { throw new Error('Use a fresh e2eRun for NativeCourse'); }
    const existing = await reminderAgentManager.getAllValidReminders();
    if (existing.some((item: reminderAgentManager.ReminderInfo): boolean => this.managed(item)) ||
      (await workScheduler.obtainAllWorks()).some((work: workScheduler.WorkInfo): boolean => work.workId === 730031)) {
      throw new Error('Disabled reminder baseline still has managed reminders/work; no cleanup was assumed');
    }
    this.otherReminders = existing;
    this.started = true;
    await this.ui.createCourse(this.name());
    const created = await this.data(); const ours = created.courses.filter((course: Course): boolean => course.name === this.name());
    if (ours.length !== 1) { throw new Error('UI did not save exactly one NativeCourse'); }
    this.ownId = ours[0].id;
    await this.todayCourse(); const data = await this.data();
    this.occurrences = courseOccurrences(data).filter((item: CourseOccurrence): boolean => item.course.id === this.ownId && item.endTime > Date.now());
    if (!this.occurrences.length || this.occurrences.some((item: CourseOccurrence): boolean => item.startTime <= Date.now() + 10 * 60000)) {
      throw new Error('NativeCourse requires future occurrences more than ten minutes away; original timetable/time were not changed');
    }
    await this.exportCalendar();
    const first = await this.events(); const ownRows = first.filter((event: calendarManager.Event): boolean => event.identifier?.startsWith(this.key()) === true);
    if (ownRows.length !== this.occurrences.length) { throw new Error('Native calendar occurrence count differs from saved UI course'); }
    for (const occurrence of this.occurrences) {
      const matches = ownRows.filter((event: calendarManager.Event): boolean => event.identifier === `${this.key()}${occurrence.startTime}`);
      if (matches.length !== 1 || matches[0].id === undefined || matches[0].title !== this.name() ||
        matches[0].startTime !== occurrence.startTime || matches[0].endTime !== occurrence.endTime) { throw new Error('Native calendar id/title/start/end readback failed'); }
    }
    // First export legitimately syncs all baseline courses; preserve its other rows thereafter.
    this.otherRows = first.filter((event: calendarManager.Event): boolean => !event.identifier?.startsWith(this.key()));
    await this.exportCalendar(true);
    if (this.rows(first) !== this.rows(await this.events())) { throw new Error('Second UI export duplicated or changed actual native event rows/ids'); }
    const next = this.occurrences.find((item: CourseOccurrence): boolean => dateText(new Date(item.startTime)) === dateText(new Date()) && item.startTime > Date.now());
    if (!next) { throw new Error('No actual today occurrence remains for native notification delivery'); }
    this.leadMinutes = Math.floor((next.startTime - Date.now() - 120000) / 60000);
    if (this.leadMinutes < 0 || this.leadMinutes > 1440) { throw new Error('Real delivery lead is outside 0..1440 minutes'); }
    const lead = this.leadMinutes * 60000; this.triggerAt = next.startTime - lead;
    const desired = courseOccurrences(data).filter((item: CourseOccurrence): boolean => item.startTime - lead > Date.now()).slice(0, Math.max(0, 30 - existing.length));
    if (!desired.some((item: CourseOccurrence): boolean => item.course.id === this.ownId)) { throw new Error('NativeCourse is outside the real reminder capacity window'); }
    await this.reminder(true);
    const native = await reminderAgentManager.getAllValidReminders();
    const reminders = native.filter((item: reminderAgentManager.ReminderInfo): boolean => this.managed(item));
    await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_NATIVE_COUNT] ${JSON.stringify({ expected: desired.length, total: native.length, managed: reminders.length })}`);
    const systemStatus = await this.ui.driver.findComponent(ON.id('system-status'));
    if (systemStatus) { await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_NATIVE_SYSTEM_STATUS] ${await systemStatus.getText()}`); }
    if (reminders.length !== desired.length) { throw new Error('Native reminder registration count differs from the actual eligible window'); }
    for (const occurrence of desired) {
      if (!reminders.some((item: reminderAgentManager.ReminderInfo): boolean => {
        const request = item.reminderReq;
        return request.reminderType === reminderAgentManager.ReminderType.REMINDER_TYPE_CALENDAR && request.title === occurrence.course.name &&
          request.autoDeletedTime === (lead === 0 ? occurrence.endTime : occurrence.startTime);
      })) { throw new Error('Native reminder title/calendar expiry does not match a real course occurrence'); }
    }
    const work = await workScheduler.getWorkStatus(730031);
    if (work.bundleName !== NATIVE_APP || work.abilityName !== 'ReminderWorkAbility' || work.repeatCycleTime !== 7200000 ||
      work.isRepeat !== true || work.isPersisted !== true) { throw new Error('Native periodic refill registration was not confirmed'); }
    const proof = new NativeRegistrationEvidence();
    proof.calendarIds = ownRows.map((event: calendarManager.Event): number => event.id as number);
    proof.reminderIds = reminders.map((item: reminderAgentManager.ReminderInfo): number => item.reminderId);
    await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_NATIVE_REGISTRATION] ${JSON.stringify(proof)}`);
    const ownReminder = reminders.filter((item: reminderAgentManager.ReminderInfo): boolean => item.reminderReq.title === this.name() && item.reminderReq.autoDeletedTime === (lead === 0 ? next.endTime : next.startTime));
    if (ownReminder.length !== 1 || ownReminder[0].reminderReq.notificationId === undefined) { throw new Error('Native query did not return a unique own notificationId for today'); }
    this.backgrounded = true;
    await this.ui.driver.pressHome();
    const foreground = await this.ui.driver.findWindow({ focused: true });
    if (!foreground || await foreground.getBundleName() === NATIVE_APP) { throw new Error('Native reminder delivery requires the app actually in the background'); }
    await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_NATIVE_BACKGROUND] ${await foreground.getBundleName()}`);
    await this.delivery(ownReminder[0].reminderReq.notificationId as number); proof.deliveryVerified = true;
    await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_NATIVE_DELIVERY_VERIFIED] ${JSON.stringify(proof)}`);
    await this.ui.launch(); this.backgrounded = false;
    await this.reminder(false); await this.checkReminderCleanup();
  }
  private async checkReminderCleanup(): Promise<void> {
    const remaining = await reminderAgentManager.getAllValidReminders();
    if (remaining.some((item: reminderAgentManager.ReminderInfo): boolean => this.managed(item)) ||
      (await workScheduler.obtainAllWorks()).some((work: workScheduler.WorkInfo): boolean => work.workId === 730031)) { throw new Error('UI disable left managed native reminders/work'); }
    for (const other of this.otherReminders) {
      if (!remaining.some((item: reminderAgentManager.ReminderInfo): boolean => item.reminderId === other.reminderId)) { throw new Error('NativeSystem removed another feature reminder'); }
    }
  }
  async cleanup(): Promise<void> {
    if (!this.started || !this.before || !this.session) { return; }
    const errors: string[] = [];
    try {
      if (this.backgrounded) { await this.ui.launch(); this.backgrounded = false; }
      const focused = await this.ui.driver.findWindow({ focused: true });
      if (focused) {
        const notice = await this.ui.driver.findComponent(ON.text('通知', MatchPattern.CONTAINS).inWindow(await focused.getBundleName()));
        await this.permission(notice ? '通知' : '日历', false);
      }
      if ((await this.data()).settings.reminderEnabled) { await this.reminder(false); }
      else if (this.leadEdited) { await this.home(); await this.ui.tab(3); await this.fillLead(this.before.settings.reminderMinutes); this.leadEdited = false; }
      await this.checkReminderCleanup();
    } catch (err) { errors.push(`Reminder cleanup: ${(err as Error).message}`); }
    try {
      await this.home(); const actual = await this.data();
      if (actual.courses.some((course: Course): boolean => course.name === this.name() && !this.before?.courses.some((old: Course): boolean => old.id === course.id))) {
        await this.ui.deleteCourse(this.name());
      }
      if (this.calendarAttempted) {
        await this.exportCalendar(true); const finalRows = await this.events();
        if (this.ownId !== -1 && finalRows.some((event: calendarManager.Event): boolean => event.identifier?.startsWith(this.key()) === true)) { throw new Error('UI re-export retained this run future calendar rows'); }
        if (this.otherRows && this.rows(this.otherRows) !== this.rows(finalRows)) { throw new Error('Calendar cleanup changed other native rows'); }
      }
    } catch (err) { errors.push(`Course/calendar cleanup: ${(err as Error).message}`); }
    try { if (JSON.stringify(await this.data()) !== JSON.stringify(this.before)) { errors.push('Actual native Preferences did not return to the complete baseline'); } }
    catch (err) { errors.push(`Preferences readback: ${(err as Error).message}`); }
    try { if (JSON.stringify(await SessionVault.read()) !== JSON.stringify(this.session)) { errors.push('Native session changed during system integration'); } }
    catch (err) { errors.push(`Session readback: ${(err as Error).message}`); }
    if (errors.length) { throw new Error(errors.join('\n')); }
  }
}

export default function nativeSystemTest(): void {
  describe('YunshuNativeToggleObserve', (): void => {
    it('observe_actual_UI_reminder_enable_native_shape_errors_and_restore_baseline', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi(); await ui.launch(); const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const ability = await delegator.getCurrentTopAbility();
      if (ability.context.applicationInfo.name !== NATIVE_APP || ability.context.abilityInfo.name !== 'EntryAbility') { throw new Error('Toggle observation requires actual EntryAbility'); }
      const read = async (): Promise<string> => { const prefs = await preferences.getPreferences(ability.context, { name: 'yunshu_time_native' }); return await prefs.get('data', '') as string; };
      const raw = await read(); if (!raw) { throw new Error('Toggle observation requires saved native Preferences'); }
      const baseline = SnapshotCodec.decode(raw); const session = await SessionVault.read();
      if (baseline.settings.autoSyncEnabled || baseline.settings.reminderEnabled) { throw new Error('Toggle observation requires autoSync=false and reminder=false'); }
      const settled = async (enabled: boolean): Promise<void> => {
        const deadline = Date.now() + 30000;
        while (Date.now() < deadline) {
          const state = SnapshotCodec.decode(await read());
          const done = await ui.driver.findComponent(ON.id('status-message').text('提醒设置已保存').inWindow(NATIVE_APP));
          const busy = await ui.driver.findComponent(ON.type('Progress').inWindow(NATIVE_APP));
          if (state.settings.reminderEnabled === enabled && done && !busy) { return; }
          await ui.driver.delayMs(150);
        }
        throw new Error('Real reminder toggle did not acknowledge native persistence within thirty seconds');
      };
      const errors: Error[] = []; let observed = false; let restored = false;
      try {
        await ui.tab(3); await ui.tap(ON.id('reminder-toggle').enabled(true).inWindow(NATIVE_APP), 'observe real reminder enable'); await settled(true);
        const status = await ui.driver.findComponent(ON.id('system-status').inWindow(NATIVE_APP)); const systemStatus = status ? await status.getText() : '';
        await delegator.print(`[E2E_NATIVE_TOGGLE_SYSTEM_STATUS] ${JSON.stringify(systemStatus)}`);
        const native = await reminderAgentManager.getAllValidReminders(); await delegator.print(`[E2E_NATIVE_TOGGLE_COUNT] ${native.length}`);
        for (const info of native) {
          const request = info.reminderReq;
          await delegator.print(`[E2E_NATIVE_TOGGLE_REMINDER] ${JSON.stringify({ keys: Object.keys(info), requestKeys: request ? Object.keys(request) : [], id: info.reminderId ?? null, type: request?.reminderType ?? null, groupId: request?.groupId ?? null, notificationId: request?.notificationId ?? null, autoDeletedTime: request?.autoDeletedTime ?? null, pkgName: request?.wantAgent?.pkgName ?? null, abilityName: request?.wantAgent?.abilityName ?? null, titleLength: typeof request?.title === 'string' ? request.title.length : null })}`);
        }
        const prefs = await preferences.getPreferences(ability.context, { name: 'yunshu_time_native_reminders' });
        const coverageRaw = await prefs.get('native_reminder_coverage_v1', '') as string; const coverage = coverageRaw ? JSON.parse(coverageRaw) as ReminderCoverage : null;
        await delegator.print(`[E2E_NATIVE_TOGGLE_COVERAGE] ${JSON.stringify(coverage ? { scheduled: coverage.scheduled, pending: coverage.pending, through: coverage.through, updatedAt: coverage.updatedAt, backgroundRegistered: coverage.backgroundRegistered } : null)}`);
        await delegator.print(`[E2E_NATIVE_TOGGLE_WORK_COUNT] ${(await workScheduler.obtainAllWorks()).length}`); observed = true;
        if (native.length === 0 && systemStatus) { throw new Error('Actual native reminders are zero while system-status reports failure; see the unmodified platform error above'); }
      } catch (err) { errors.push(err as Error); }
      finally {
        try {
          if (SnapshotCodec.decode(await read()).settings.reminderEnabled) { await ui.tap(ON.id('reminder-toggle').enabled(true).inWindow(NATIVE_APP), 'disable observed reminders through UI'); await settled(false); }
          if (await read() !== raw) { throw new Error('Toggle observation did not restore complete actual Preferences'); }
          if (JSON.stringify(await SessionVault.read()) !== JSON.stringify(session)) { throw new Error('Toggle observation changed the actual session'); }
          restored = true;
        } catch (err) { errors.push(err as Error); }
      }
      // This marker denotes completed observation/restoration, even if the preserved product error fails the case.
      if (observed && restored) { await delegator.print(`E2E_NATIVE_TOGGLE_OBSERVED ${ui.run}`); }
      if (errors.length === 1) { throw errors[0]; }
      if (errors.length) { throw new Error(errors.map((err: Error): string => err.message).join('\n')); }
    });
  });

  describe('YunshuNativeObserve', (): void => {
    it('read_actual_reminder_query_shape_without_writing_business_or_system_state', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi(); await ui.launch();
      const native = await reminderAgentManager.getAllValidReminders();
      const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      await delegator.print(`[E2E_NATIVE_OBSERVE_COUNT] ${JSON.stringify({ reminders: native.length, works: (await workScheduler.obtainAllWorks()).length, activeNotifications: (await notificationManager.getActiveNotifications()).length })}`);
      for (const info of native) {
        const request = info.reminderReq;
        await delegator.print(`[E2E_NATIVE_QUERY] ${JSON.stringify({ id: info.reminderId, keys: Object.keys(request), type: request.reminderType, groupId: request.groupId, notificationId: request.notificationId, autoDeletedTime: request.autoDeletedTime, pkgName: request.wantAgent?.pkgName, abilityName: request.wantAgent?.abilityName, titleLength: request.title?.length })}`);
      }
      await delegator.print(`E2E_NATIVE_QUERY_OBSERVED ${ui.run}`);
    });
  });

  describe('YunshuNativeSystem', (): void => {
    it('UI_calendar_dedup_real_reminder_delivery_disable_and_cleanup', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi(); await ui.launch();
      const ability = await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility();
      if (ability.context.applicationInfo.name !== NATIVE_APP || ability.context.abilityInfo.name !== 'EntryAbility') { throw new Error('NativeSystem requires the actual product EntryAbility'); }
      const actions = new NativeSystemUi(ui, ability.context); const errors: Error[] = [];
      try { await actions.run(); } catch (err) { errors.push(err as Error); }
      finally { try { await actions.cleanup(); } catch (err) { errors.push(err as Error); } }
      if (errors.length === 1) { throw errors[0]; }
      if (errors.length) { throw new Error(errors.map((err: Error): string => err.message).join('\n')); }
      await abilityDelegatorRegistry.getAbilityDelegator().print(`E2E_NATIVE_SYSTEM_VERIFIED ${ui.run}`);
    });
  });
}
