import { common } from '@kit.AbilityKit';
import { reminderAgentManager, workScheduler } from '@kit.BackgroundTasksKit';
import { notificationManager } from '@kit.NotificationKit';
import { preferences } from '@kit.ArkData';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { fileIo } from '@kit.CoreFileKit';
import { AppData, Course, ScheduleTemplate, SectionTime, cloneData, dateText, localDate, validTime, validateCourse, weekDates } from '../model/Models';
import { SnapshotCodec } from './SnapshotCodec';
import { buildReminderPlan, PlannedReminder, registeredSummaryDates } from './ReminderPlan';

export class CourseOccurrence {
  course: Course = new Course();
  startTime: number = 0;
  endTime: number = 0;
  startText: string = '';
  endText: string = '';
}

// Both native exports and forms use exactly the same teaching-week/date mapping.
export function courseOccurrences(data: AppData): CourseOccurrence[] {
  if (!data.settings.startDate) { throw new Error('请先在课表设置中填写开学日期，再使用系统课程能力'); }
  if (!Number.isInteger(data.settings.maxWeek) || data.settings.maxWeek < 1 || data.settings.maxWeek > 52) {
    throw new Error('教学周数须为 1–52');
  }
  const semesterStart = localDate(data.settings.startDate).getTime();
  const template = data.templates.find((item: ScheduleTemplate): boolean => item.id === data.settings.activeScheduleId);
  if (!template) { throw new Error('当前作息不存在，请重新选择作息'); }
  const result: CourseOccurrence[] = [];
  const keys: Set<string> = new Set<string>();
  for (const course of data.courses) {
    validateCourse(course, data.settings, template.times.length);
    const first = template.times.find((time: SectionTime): boolean => time.index === course.startSection);
    const last = template.times.find((time: SectionTime): boolean => time.index === course.endSection);
    if (!first || !last || !validTime(first.start) || !validTime(last.end)) {
      throw new Error(`课程“${course.name}”的作息时间无效`);
    }
    for (const week of course.weeks) {
      const day = weekDates(data.settings, week)[course.dayIndex];
      if (day.getTime() < semesterStart) { continue; }
      const start = new Date(day.getTime());
      const end = new Date(day.getTime());
      start.setHours(Number(first.start.substring(0, 2)), Number(first.start.substring(3)), 0, 0);
      end.setHours(Number(last.end.substring(0, 2)), Number(last.end.substring(3)), 0, 0);
      if (end.getTime() <= start.getTime()) { throw new Error(`课程“${course.name}”的结束时间须晚于开始时间`); }
      const key = JSON.stringify([course.id, start.getTime(), end.getTime()]);
      if (keys.has(key)) { continue; }
      keys.add(key);
      const occurrence = new CourseOccurrence();
      occurrence.course = course;
      occurrence.startTime = start.getTime();
      occurrence.endTime = end.getTime();
      occurrence.startText = first.start;
      occurrence.endText = last.end;
      result.push(occurrence);
    }
  }
  return result.sort((left: CourseOccurrence, right: CourseOccurrence): number => left.startTime - right.startTime || left.course.id - right.course.id);
}

class ReminderRecord {
  id: number = -1;
  slot: number = -1;
  key: string = '';
  trigger: number = 0;
  summaryDate: string = '';
}

export class ReminderCoverage {
  scheduled: number = 0;
  pending: number = 0;
  through: number = 0;
  updatedAt: number = 0;
  backgroundRegistered: boolean = false;
  backgroundInterval: number = 7200000;
  backgroundMessage: string = '';
  message: string = '尚未安排课程提醒';
}

export class ReminderService {
  private static queue: Promise<void> = Promise.resolve();
  private static readonly GROUP_PREFIX: string = 'yunshu-time-course-v1:';
  private static readonly RECORDS_KEY: string = 'native_reminders_v1';
  private static readonly COVERAGE_KEY: string = 'native_reminder_coverage_v1';
  private static readonly SUMMARY_DATES_KEY: string = 'native_summary_registered_dates_v1';
  private static readonly PREFS_NAME: string = 'yunshu_time_native_reminders';
  static readonly WORK_ID: number = 730031;
  private static readonly WORK_ABILITY: string = 'ReminderWorkAbility';

  static async reschedule(context: common.Context, data: AppData, foreground: boolean = true,
    shouldStop: () => boolean = (): boolean => false): Promise<void> {
    const snapshot = cloneData(data);
    const task = ReminderService.queue.then((): Promise<void> => ReminderService.runLocked(context, snapshot, foreground, shouldStop));
    ReminderService.queue = task.catch((): void => {});
    await task;
  }

  static async getCoverage(context: common.Context): Promise<ReminderCoverage> {
    const task = ReminderService.queue.then((): Promise<ReminderCoverage> => ReminderService.readCoverageLocked(context));
    ReminderService.queue = task.then((): void => {}, (): void => {});
    return await task;
  }

  private static async readCoverageLocked(context: common.Context): Promise<ReminderCoverage> {
    const lock = await fileIo.open(`${context.filesDir}/yunshu_reminder_scheduler.lock`, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE);
    try {
      await lock.lock(true);
      const prefs = await ReminderService.freshPreferences(context);
      const raw = await prefs.get(ReminderService.COVERAGE_KEY, '') as string;
      return raw ? JSON.parse(raw) as ReminderCoverage : new ReminderCoverage();
    } finally { await fileIo.close(lock); }
  }

  private static async freshPreferences(context: common.Context): Promise<preferences.Preferences> {
    // Only this service owns this file; AppStore keeps its shared data/session preferences untouched.
    await preferences.removePreferencesFromCache(context, { name: ReminderService.PREFS_NAME });
    return await preferences.getPreferences(context, { name: ReminderService.PREFS_NAME });
  }

  private static describe(coverage: ReminderCoverage, summary: string): string {
    let through: string = '；尚无已确认的提醒覆盖日期';
    if (coverage.through > 0) {
      const date = new Date(coverage.through);
      through = `；已安排提醒最晚触发 ${dateText(date)} ${date.getHours().toString().padStart(2, '0')}:${date.getMinutes().toString().padStart(2, '0')}`;
    }
    return summary + through + (coverage.backgroundMessage ? `；${coverage.backgroundMessage}` : '');
  }

  static async recordBackgroundFailure(context: common.Context, message: string): Promise<void> {
    const task = ReminderService.queue.then((): Promise<void> => ReminderService.writeBackgroundFailureLocked(context, message));
    ReminderService.queue = task.catch((): void => {});
    await task;
  }

  private static async writeBackgroundFailureLocked(context: common.Context, message: string): Promise<void> {
    const lock = await fileIo.open(`${context.filesDir}/yunshu_reminder_scheduler.lock`, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE);
    try {
      await lock.lock(true);
      const prefs = await ReminderService.freshPreferences(context);
      const raw = await prefs.get(ReminderService.COVERAGE_KEY, '') as string;
      const coverage = raw ? JSON.parse(raw) as ReminderCoverage : new ReminderCoverage();
      coverage.updatedAt = Date.now();
      coverage.backgroundMessage = message;
      coverage.message = ReminderService.describe(coverage, `后台补充未完成；覆盖日期沿用上次确认记录。请打开应用检查通知授权及提醒状态`);
      await prefs.put(ReminderService.COVERAGE_KEY, JSON.stringify(coverage));
      await prefs.flush();
    } finally { await fileIo.close(lock); }
  }

  private static checkStopped(shouldStop: () => boolean): void {
    if (shouldStop()) { throw new Error('系统已停止本次后台任务，后续提醒未完成补充'); }
  }

  // Read the shared AppStore snapshot only after obtaining the cross-process lock. An old worker cannot re-enable
  // reminders after the foreground has already saved the disabled setting and canceled them.
  static async refillFromStore(context: common.Context, shouldStop: () => boolean): Promise<void> {
    const task = ReminderService.queue.then((): Promise<void> => ReminderService.runLocked(context, undefined, false, shouldStop));
    ReminderService.queue = task.catch((): void => {});
    await task;
  }

  private static async syncWork(context: common.Context, enabled: boolean): Promise<void> {
    const works = await workScheduler.obtainAllWorks();
    const previous = works.find((work: workScheduler.WorkInfo): boolean => work.workId === ReminderService.WORK_ID);
    if (previous && (previous.abilityName !== ReminderService.WORK_ABILITY || previous.bundleName !== context.applicationInfo.name)) {
      throw new Error('后台任务 ID 已被本应用其他功能占用');
    }
    if (!enabled) {
      if (previous) { workScheduler.stopWork(previous, true); }
      const remaining = await workScheduler.obtainAllWorks();
      if (remaining.some((work: workScheduler.WorkInfo): boolean => work.workId === ReminderService.WORK_ID)) {
        throw new Error('系统尚未确认自动补充任务取消');
      }
      return;
    }
    if (!previous || previous.repeatCycleTime !== 7200000 || previous.isRepeat !== true || previous.isPersisted !== true) {
      if (previous) { workScheduler.stopWork(previous, true); }
      const work: workScheduler.WorkInfo = {
        workId: ReminderService.WORK_ID,
        bundleName: context.applicationInfo.name,
        abilityName: ReminderService.WORK_ABILITY,
        isRepeat: true,
        repeatCycleTime: 7200000,
        isPersisted: true
      };
      workScheduler.startWork(work);
    }
    const confirmed = await workScheduler.getWorkStatus(ReminderService.WORK_ID);
    if (confirmed.bundleName !== context.applicationInfo.name || confirmed.abilityName !== ReminderService.WORK_ABILITY ||
      confirmed.isRepeat !== true || confirmed.repeatCycleTime !== 7200000 || confirmed.isPersisted !== true) {
      throw new Error('系统未确认两小时周期自动补充任务');
    }
  }

  private static async runLocked(context: common.Context, data: AppData | undefined, foreground: boolean,
    shouldStop: () => boolean): Promise<void> {
    const lock = await fileIo.open(`${context.filesDir}/yunshu_reminder_scheduler.lock`, fileIo.OpenMode.CREATE | fileIo.OpenMode.READ_WRITE);
    try {
      await lock.lock(true);
      ReminderService.checkStopped(shouldStop);
      let effectiveData = data;
      if (!effectiveData) {
        // Only refillFromStore, called by the independent WorkScheduler process, invalidates the shared read cache.
        await preferences.removePreferencesFromCache(context, { name: 'yunshu_time_native' });
        const appPrefs = await preferences.getPreferences(context, { name: 'yunshu_time_native' });
        const raw = await appPrefs.get('data', '') as string;
        if (!raw) { throw new Error('本机课表尚未保存，无法后台补充'); }
        effectiveData = SnapshotCodec.decode(raw);
      }
      const prefs = await ReminderService.freshPreferences(context);
      const coverage = await ReminderService.apply(context, effectiveData, prefs, foreground, shouldStop);
      const enabled = (effectiveData.settings.reminderEnabled || effectiveData.settings.nextDaySummaryEnabled) && (coverage.scheduled > 0 || coverage.pending > 0);
      try {
        ReminderService.checkStopped(shouldStop);
        await ReminderService.syncWork(context, enabled);
        coverage.backgroundRegistered = enabled;
        coverage.backgroundMessage = enabled ? '已注册系统自动补充，申请周期两小时；实际执行受系统调度限制，可能延迟或不执行' : '系统自动补充任务已取消';
        coverage.message += `；${coverage.backgroundMessage}`;
      } catch (error) {
        const failure = error as BusinessError;
        coverage.backgroundRegistered = false;
        coverage.backgroundMessage = `自动补充任务${enabled ? '注册' : '取消'}未确认（${failure.code || failure.message}）`;
        coverage.message += `；${coverage.backgroundMessage}，已安排的提醒保留，请打开应用补充`;
        await prefs.put(ReminderService.COVERAGE_KEY, JSON.stringify(coverage));
        await prefs.flush();
        throw new Error(coverage.message);
      }
      await prefs.put(ReminderService.COVERAGE_KEY, JSON.stringify(coverage));
      await prefs.flush();
    } finally { await fileIo.close(lock); }
  }

  private static async saveRecords(prefs: preferences.Preferences, records: ReminderRecord[]): Promise<void> {
    await prefs.put(ReminderService.RECORDS_KEY, JSON.stringify(records));
    await prefs.flush();
  }

  private static async apply(context: common.Context, data: AppData, prefs: preferences.Preferences, foreground: boolean,
    shouldStop: () => boolean): Promise<ReminderCoverage> {
    const active = data.settings.reminderEnabled || data.settings.nextDaySummaryEnabled;
    if (active) {
      try {
        if (!await notificationManager.isNotificationEnabled()) {
          if (!foreground) { throw new Error('通知权限已关闭，后台不能弹出授权对话框'); }
          hilog.info(0x0000, 'YunshuReminder', 'permission source=foreground UI; requesting notification authorization');
          await notificationManager.requestEnableNotification(context as common.UIAbilityContext);
        }
        if (!await notificationManager.isNotificationEnabled()) {
          throw new Error('通知权限未开启，请在系统设置 → 通知 → 晚风课表中允许通知后重试');
        }
      } catch (error) {
        const failure = error as BusinessError;
        hilog.error(0x0000, 'YunshuReminder', 'notification authorization failed code=%{public}s', String(failure.code));
        const raw = await prefs.get(ReminderService.COVERAGE_KEY, '') as string;
        const coverage = raw ? JSON.parse(raw) as ReminderCoverage : new ReminderCoverage();
        coverage.updatedAt = Date.now();
        coverage.message = ReminderService.describe(coverage,
          `通知授权未完成，覆盖日期沿用上次记录；请在系统设置 → 通知 → 晚风课表中允许通知后重试（${failure.code || failure.message}）`);
        await prefs.put(ReminderService.COVERAGE_KEY, JSON.stringify(coverage));
        await prefs.flush();
        throw new Error(coverage.message);
      }
    }

    try {
      const raw = await prefs.get(ReminderService.RECORDS_KEY, '[]') as string;
      const saved = JSON.parse(raw) as ReminderRecord[];
      if (!Array.isArray(saved)) { throw new Error('提醒记录损坏，已停止操作以保护现有提醒'); }
      const native = await reminderAgentManager.getAllValidReminders();
      const bundleName = context.applicationInfo.name;
      const managed = native.filter((info: reminderAgentManager.ReminderInfo): boolean => {
        const request = info.reminderReq;
        return request.groupId !== undefined && request.groupId.startsWith(ReminderService.GROUP_PREFIX) &&
          request.wantAgent?.pkgName === bundleName && request.wantAgent?.abilityName === 'EntryAbility';
      });
      const now = Date.now();
      const today = new Date(now);
      const tomorrowDate = dateText(new Date(today.getFullYear(), today.getMonth(), today.getDate() + 1));
      const dates = JSON.parse(await prefs.get(ReminderService.SUMMARY_DATES_KEY, '[]') as string) as string[];
      // These are successful native registration receipts, not proof of delivery.
      // Preserve a due receipt before reconciling native IDs: fired reminders may
      // already be absent from getAllValidReminders, including after a restart.
      const registeredDates: Set<string> = new Set<string>(registeredSummaryDates(dates, saved, now));
      const occurrences = active ? courseOccurrences(data) : [];
      const eveningStart = new Date(today.getFullYear(), today.getMonth(), today.getDate(), 21).getTime();
      const beforeEvening = data.settings.nextDaySummaryEnabled && now >= eveningStart ?
        buildReminderPlan(data, occurrences, eveningStart - 1) : [];
      const recovered: Map<number, ReminderRecord> = new Map<number, ReminderRecord>();
      // Recover the accepted native request if the process died between publish
      // and flushing its receipt. Require our owner marker and the exact real
      // timetable content/date; unrelated reminders cannot suppress the summary.
      managed.forEach((info: reminderAgentManager.ReminderInfo): void => {
        const request = info.reminderReq as reminderAgentManager.ReminderRequestCalendar;
        const time = request.dateTime;
        if (!time || request.reminderType !== reminderAgentManager.ReminderType.REMINDER_TYPE_CALENDAR) { return; }
        const trigger = new Date(time.year, time.month - 1, time.day, time.hour, time.minute, time.second || 0).getTime();
        const match = beforeEvening.find((item: PlannedReminder): boolean => item.kind === 'summary' && item.summaryDate === tomorrowDate &&
          trigger >= eveningStart && trigger <= now && item.title === request.title && item.content === request.content);
        if (match) {
          registeredDates.add(match.summaryDate);
          const record = new ReminderRecord(); record.id = info.reminderId; record.key = match.key;
          record.trigger = trigger; record.summaryDate = match.summaryDate;
          recovered.set(info.reminderId, record);
        }
      });
      await prefs.put(ReminderService.SUMMARY_DATES_KEY, JSON.stringify(Array.from(registeredDates).sort()));
      await prefs.flush();
      const planned: PlannedReminder[] = active ? buildReminderPlan(data, occurrences, now, Array.from(registeredDates)) : [];
      // API 12 devices support at most 30 active reminders per app. Other features' reminders retain their slots.
      let records: ReminderRecord[] = managed.map((info: reminderAgentManager.ReminderInfo): ReminderRecord => {
        const record = new ReminderRecord();
        record.id = info.reminderId;
        record.slot = Number(info.reminderReq.groupId?.substring(ReminderService.GROUP_PREFIX.length));
        const previous = recovered.get(record.id) || saved.find((item: ReminderRecord): boolean => item.id === record.id && item.slot === record.slot);
        if (previous) {
          record.key = previous.key; record.trigger = previous.trigger || 0; record.summaryDate = previous.summaryDate || '';
        }
        return record;
      });
      const dueSummary = (record: ReminderRecord): boolean => data.settings.nextDaySummaryEnabled && record.summaryDate === tomorrowDate &&
        record.trigger > 0 && record.trigger <= now && registeredDates.has(record.summaryDate);
      const capacity = Math.max(0, 30 - (native.length - managed.length) - records.filter(dueSummary).length);
      const desired = planned.slice(0, capacity);
      // Recover IDs from the native owner marker after a crash between publishReminder and preferences.flush.
      await ReminderService.saveRecords(prefs, records);
      const retained: Set<string> = new Set<string>();
      for (const record of records.slice()) {
        ReminderService.checkStopped(shouldStop);
        // Let an accepted summary finish its native dispatch during this evening;
        // refreshing at 21:00 must not cancel it just because its trigger is past.
        const keep = (dueSummary(record) || desired.some((item: PlannedReminder): boolean => item.key === record.key)) && !retained.has(record.key);
        if (keep) { retained.add(record.key); continue; }
        try { await reminderAgentManager.cancelReminder(record.id); }
        catch (error) { if ((error as BusinessError).code !== 1700003) { throw new Error((error as Error).message); } }
        records = records.filter((item: ReminderRecord): boolean => item.id !== record.id);
        await ReminderService.saveRecords(prefs, records);
      }
      for (const item of desired) {
        ReminderService.checkStopped(shouldStop);
        if (records.some((record: ReminderRecord): boolean => record.key === item.key)) { continue; }
        const publishNow = Date.now();
        if (item.trigger <= publishNow) {
          if (!item.summaryDate || item.summaryDate !== tomorrowDate || registeredDates.has(item.summaryDate)) { continue; }
          item.trigger = Math.ceil((publishNow + 1000) / 1000) * 1000;
          if (item.trigger >= localDate(tomorrowDate).getTime()) { continue; }
        }
        let slot: number = 0;
        while (records.some((record: ReminderRecord): boolean => record.slot === slot)) { slot++; }
        const when = new Date(item.trigger);
        const request: reminderAgentManager.ReminderRequestCalendar = {
          reminderType: reminderAgentManager.ReminderType.REMINDER_TYPE_CALENDAR,
          dateTime: { year: when.getFullYear(), month: when.getMonth() + 1, day: when.getDate(),
            hour: when.getHours(), minute: when.getMinutes(), second: when.getSeconds() },
          title: item.title,
          content: item.content,
          // This text is used after ringing ends, independently of class start.
          expiredContent: item.content,
          wantAgent: { pkgName: bundleName, abilityName: 'EntryAbility' },
          groupId: `${ReminderService.GROUP_PREFIX}${slot}`,
          notificationId: 730000 + slot,
          slotType: notificationManager.SlotType.SOCIAL_COMMUNICATION,
          ringDuration: 1,
          snoozeTimes: 0,
          tapDismissed: true,
          autoDeletedTime: item.expiresAt
        };
        const record = new ReminderRecord();
        record.id = await reminderAgentManager.publishReminder(request);
        record.slot = slot;
        record.key = item.key;
        record.trigger = item.trigger;
        record.summaryDate = item.summaryDate;
        records.push(record);
        await ReminderService.saveRecords(prefs, records);
      }
      const coverage = new ReminderCoverage();
      coverage.scheduled = records.length;
      const confirmed = planned.filter((item: PlannedReminder): boolean => records.some((record: ReminderRecord): boolean => record.key === item.key));
      coverage.pending = Math.max(0, planned.length - confirmed.length);
      coverage.through = confirmed.length ? confirmed[confirmed.length - 1].trigger : 0;
      coverage.updatedAt = Date.now();
      coverage.message = ReminderService.describe(coverage, !active ? '课程提醒与次日汇总已关闭' :
        `已安排 ${coverage.scheduled} 次提醒${coverage.pending ? `，另有 ${coverage.pending} 次待补充` : '，无遗漏的待安排提醒'}`);
      await prefs.put(ReminderService.COVERAGE_KEY, JSON.stringify(coverage));
      await prefs.flush();
      hilog.info(0x0000, 'YunshuReminder', 'scheduled=%{public}d pending=%{public}d through=%{public}d',
        coverage.scheduled, coverage.pending, coverage.through);
      if (planned.length > 0 && capacity === 0) { throw new Error('本应用的系统提醒名额已被占满，未能安排课程提醒'); }
      return coverage;
    } catch (error) {
      const failure = error as BusinessError;
      const previous = await prefs.get(ReminderService.COVERAGE_KEY, '') as string;
      const status = previous ? JSON.parse(previous) as ReminderCoverage : new ReminderCoverage();
      status.updatedAt = Date.now();
      const limited = failure.code === 1700002;
      status.message = ReminderService.describe(status, limited ?
        '系统代理提醒名额受限，本次未完整安排课程提醒；数量及覆盖日期沿用上次确认记录' :
        '提醒同步未完成，数量及覆盖日期沿用上次记录；本次系统状态未确认，请重试');
      await prefs.put(ReminderService.COVERAGE_KEY, JSON.stringify(status));
      await prefs.flush();
      hilog.error(0x0000, 'YunshuReminder', 'native scheduling failed code=%{public}s', String(failure.code));
      if (limited) { throw new Error('系统代理提醒名额受限，本次课程提醒未完整安排。可导出到系统日历查看课程，或联系应用支持处理提醒能力（1700002）'); }
      throw new Error(`课程提醒未完整更新，请确认已配置 PUBLISH_AGENT_REMINDER 权限及系统通知授权后重试（${failure.code || failure.message}）`);
    }
  }
}
