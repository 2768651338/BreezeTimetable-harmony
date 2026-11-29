import { abilityAccessCtrl, common, Permissions } from '@kit.AbilityKit';
import { calendarManager } from '@kit.CalendarKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { AppData, cloneData, dateText } from '../model/Models';
import { CourseOccurrence } from './ReminderService';
import { CalendarPlan } from './CalendarPlan';

export class CalendarService {
  private static queue: Promise<void> = Promise.resolve();
  private static readonly ACCOUNT: string = 'com.yunshu.timetable.courses.v1';
  private static readonly PREFIX: string = 'yunshu-time-course-v1:';

  private static sameManagedContent(previous: calendarManager.Event, desired: calendarManager.Event): boolean {
    const previousId = previous.identifier || ''; const desiredId = desired.identifier || '';
    const previousDescription = previous.description || ''; const desiredDescription = desired.description || '';
    if (!previousId.startsWith(CalendarService.PREFIX) || !previousDescription.endsWith('\n' + previousId) || !desiredId ||
      previous.title !== desired.title || previous.startTime !== desired.startTime || previous.endTime !== desired.endTime ||
      previous.type !== desired.type || !!previous.isAllDay !== !!desired.isAllDay ||
      (previous.location?.location || '') !== (desired.location?.location || '')) { return false; }
    return previousDescription.substring(0, previousDescription.length - previousId.length) ===
      desiredDescription.substring(0, desiredDescription.length - desiredId.length);
  }

  // Returns the number of new native events written by this invocation; repeated exports return 0.
  static async export(context: common.UIAbilityContext, data: AppData, week: number = 0): Promise<number> {
    const snapshot = cloneData(data);
    const plan = CalendarPlan.create(snapshot, week);
    if (!plan.occurrences.length) { throw new Error('所选范围没有今天及以后的课程，未写入系统日历'); }
    const task = CalendarService.queue.then((): Promise<number> => CalendarService.write(context, plan));
    CalendarService.queue = task.then((): void => {}, (): void => {});
    return await task;
  }

  private static async authorize(context: common.UIAbilityContext): Promise<void> {
    const permissions: Permissions[] = ['ohos.permission.READ_CALENDAR', 'ohos.permission.WRITE_CALENDAR'];
    hilog.info(0x0000, 'YunshuCalendar', 'permission source=foreground UI calendar export; requesting READ_CALENDAR,WRITE_CALENDAR');
    const result = await abilityAccessCtrl.createAtManager().requestPermissionsFromUser(context, permissions);
    if (result.authResults.length !== permissions.length || result.authResults.some((value: number): boolean => value !== 0)) {
      hilog.warn(0x0000, 'YunshuCalendar', 'calendar authorization denied; native write not started');
      throw new Error('未获得日历读写权限，未写入课程。请在系统设置 → 应用 → 晚风课表 → 权限中允许日历后重试');
    }
    hilog.info(0x0000, 'YunshuCalendar', 'calendar authorization granted by system permission result');
  }

  private static event(occurrence: CourseOccurrence): calendarManager.Event {
    const course = occurrence.course;
    const identifier = `${CalendarService.PREFIX}${course.id}:${occurrence.startTime}`;
    return {
      type: calendarManager.EventType.NORMAL,
      title: course.name,
      startTime: occurrence.startTime,
      endTime: occurrence.endTime,
      isAllDay: false,
      location: { location: course.location },
      description: `晚风课表课程\n${course.teacher ? '教师：' + course.teacher + '\n' : ''}${course.remark}\n${identifier}`,
      identifier: identifier
    };
  }

  private static async write(context: common.UIAbilityContext, plan: CalendarPlan): Promise<number> {
    if (plan.date !== dateText(new Date())) { throw new Error('日期已变化，请重新确认日历导出范围'); }
    const occurrences = plan.occurrences;
    let added: number = 0;
    let updated: number = 0;
    let removed: number = 0;
    try {
      await CalendarService.authorize(context);
      const manager = calendarManager.getCalendarManager(context);
      const calendars = await manager.getAllCalendars();
      let calendar: calendarManager.Calendar | undefined = calendars.find((item: calendarManager.Calendar): boolean => {
        const account = item.getAccount();
        return account.name === CalendarService.ACCOUNT && account.type === calendarManager.CalendarType.LOCAL;
      });
      if (!calendar) {
        if (!occurrences.length) { return 0; }
        calendar = await manager.createCalendar({ name: CalendarService.ACCOUNT,
          type: calendarManager.CalendarType.LOCAL, displayName: '晚风课表 · 课程' });
      }
      // Query the dedicated account itself, so process restarts or a lost local cache cannot duplicate events.
      const existing = await calendar.getEvents();
      const handled: Set<string> = new Set<string>();
      const retainedIds: Set<number> = new Set<number>();
      for (const occurrence of occurrences) {
        const event = CalendarService.event(occurrence);
        const identifier = event.identifier as string;
        if (handled.has(identifier)) { continue; }
        handled.add(identifier);
        // Imports/restores can renumber local course IDs. A unique identical
        // app-managed occurrence keeps its native event ID while its marker is
        // updated. Never infer ownership from a title or time alone.
        const identical = existing.filter((item: calendarManager.Event): boolean => item.id !== undefined &&
          !retainedIds.has(item.id) && CalendarService.sameManagedContent(item, event));
        const previous = identical.length === 1 ? identical[0] : existing.find((item: calendarManager.Event): boolean =>
          item.id !== undefined && !retainedIds.has(item.id) && (item.identifier === identifier ||
          (item.description !== undefined && item.description.endsWith('\n' + identifier))));
        if (previous) {
          if (previous.id === undefined) { throw new Error('系统日历未返回已有课程的事件 ID，已停止以避免重复导出'); }
          retainedIds.add(previous.id);
          if (previous.title !== event.title || previous.startTime !== event.startTime || previous.endTime !== event.endTime ||
            previous.description !== event.description || previous.location?.location !== event.location?.location || previous.identifier !== identifier) {
            event.id = previous.id;
            await calendar.updateEvent(event);
            const confirmed = await calendar.getEvents(calendarManager.EventFilter.filterById([previous.id]));
            if (!confirmed.some((item: calendarManager.Event): boolean => item.id === previous.id &&
              item.title === event.title && item.startTime === event.startTime && item.endTime === event.endTime &&
              item.description === event.description && item.location?.location === event.location?.location && item.identifier === identifier)) {
              throw new Error('系统日历未确认已有课程更新，请重试');
            }
            updated++;
          }
          continue;
        }
        const id = await calendar.addEvent(event);
        if (!Number.isInteger(id) || id < 0) { throw new Error('系统日历未确认事件写入'); }
        retainedIds.add(id);
        // Read back the actual native row before counting it as successful.
        const confirmed = await calendar.getEvents(calendarManager.EventFilter.filterById([id]));
        if (!confirmed.some((item: calendarManager.Event): boolean => item.id === id && item.startTime === event.startTime)) {
          throw new Error('系统日历写入后未能查询到课程，请重试确认');
        }
        added++;
      }
      // Delete only our own not-yet-started rows in this dedicated calendar. User events and history are retained.
      const desired = occurrences.map((item: CourseOccurrence): string => `${CalendarService.PREFIX}${item.course.id}:${item.startTime}`);
      for (const previous of existing) {
        if (previous.id !== undefined && retainedIds.has(previous.id)) { continue; }
        if (previous.startTime <= Date.now() || previous.startTime < plan.start || previous.startTime >= plan.end) { continue; }
        const owned = previous.identifier !== undefined && previous.identifier.startsWith(CalendarService.PREFIX) &&
          previous.description !== undefined && previous.description.endsWith('\n' + previous.identifier);
        if (!owned) { continue; }
        const keep = desired.some((identifier: string): boolean => previous.identifier === identifier ||
          (previous.description !== undefined && previous.description.endsWith('\n' + identifier)));
        if (keep) { continue; }
        if (previous.id === undefined) { throw new Error('系统日历未返回待清理课程的事件 ID'); }
        await calendar.deleteEvent(previous.id);
        const confirmed = await calendar.getEvents(calendarManager.EventFilter.filterById([previous.id]));
        if (confirmed.some((item: calendarManager.Event): boolean => item.id === previous.id)) {
          throw new Error('系统日历未确认旧课程删除，请重试');
        }
        removed++;
      }
      hilog.info(0x0000, 'YunshuCalendar', 'native export completed added=%{public}d updated=%{public}d removed=%{public}d', added, updated, removed);
      return added;
    } catch (error) {
      const failure = error as BusinessError;
      hilog.error(0x0000, 'YunshuCalendar', 'native export failed code=%{public}s confirmedAdded=%{public}d updated=%{public}d',
        String(failure.code), added, updated);
      throw new Error(`日历导出未完成（本次已确认新增 ${added} 条、更新 ${updated} 条、清理 ${removed} 条）。${failure.message || '请检查日历权限与系统日历服务后重试'}${failure.code ? '，错误码 ' + failure.code : ''}`);
    }
  }
}
