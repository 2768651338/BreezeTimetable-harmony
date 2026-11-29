import { AppData, Course, dateText, localDate } from '../model/Models';

export interface ReminderOccurrence {
  course: Course;
  startTime: number;
  endTime: number;
  startText: string;
  endText: string;
}

export interface SummaryRegistrationReceipt {
  trigger: number;
  summaryDate: string;
}

/** Accepted registration history prevents another alert; it never asserts delivery. */
export function registeredSummaryDates(dates: string[], receipts: SummaryRegistrationReceipt[], now: number): string[] {
  if (!Number.isFinite(now)) { throw new Error('当前系统时间无效'); }
  if (!Array.isArray(dates) || dates.some((date: string): boolean => typeof date !== 'string' || dateText(localDate(date)) !== date)) {
    throw new Error('汇总登记记录损坏，已停止操作以避免重复提醒');
  }
  const today = new Date(now);
  const cutoff = dateText(new Date(today.getFullYear(), today.getMonth(), today.getDate() - 8));
  const accepted: Set<string> = new Set<string>(dates.filter((date: string): boolean => date >= cutoff));
  receipts.forEach((receipt: SummaryRegistrationReceipt): void => {
    // Earlier versions have no summary metadata; their ordinary course records remain valid.
    if (!receipt.summaryDate) { return; }
    if (dateText(localDate(receipt.summaryDate)) !== receipt.summaryDate || !Number.isFinite(receipt.trigger) || receipt.trigger <= 0) {
      throw new Error('汇总登记记录损坏，已停止操作以避免重复提醒');
    }
    if (receipt.summaryDate >= cutoff && receipt.trigger <= now) { accepted.add(receipt.summaryDate); }
  });
  return Array.from(accepted).sort();
}

export class PlannedReminder {
  trigger: number = 0;
  through: number = 0;
  title: string = '';
  content: string = '';
  expiresAt: number = 0;
  key: string = '';
  kind: string = 'course';
  summaryDate: string = '';
}

/** Pure business plan; the caller supplies real timetable occurrences and publishes through the native API. */
export function buildReminderPlan(data: AppData, occurrences: ReminderOccurrence[], now: number,
  registeredSummaryDates: string[] = []): PlannedReminder[] {
  if (!Number.isFinite(now)) { throw new Error('当前系统时间无效'); }
  const settings = data.settings;
  if (!Number.isInteger(settings.reminderMinutes) || settings.reminderMinutes < 0 || settings.reminderMinutes > 1440) {
    throw new Error('课前提醒须为 0–1440 分钟');
  }
  const ordered = occurrences.slice().sort((left: ReminderOccurrence, right: ReminderOccurrence): number => left.startTime - right.startTime || left.course.id - right.course.id);
  const result: PlannedReminder[] = [];
  if (settings.reminderEnabled) {
    for (const occurrence of ordered) {
      const trigger = occurrence.startTime - settings.reminderMinutes * 60000;
      if (trigger <= now) { continue; }
      const item = new PlannedReminder(); item.trigger = trigger; item.through = occurrence.startTime;
      item.title = occurrence.course.name;
      item.content = `${occurrence.startText} 上课${occurrence.course.location ? ' · ' + occurrence.course.location : ''}`;
      // With a zero-minute lead there must still be time to read the notification.
      item.expiresAt = settings.reminderUntilStart ? occurrence.startTime + (settings.reminderMinutes === 0 ? 60000 : 0) : 0;
      item.key = JSON.stringify(['course', occurrence.course.id, occurrence.startTime, occurrence.endTime,
        item.title, item.content, settings.reminderMinutes, item.expiresAt]);
      result.push(item);
    }
  }
  if (settings.nextDaySummaryEnabled) {
    const days: Map<string, ReminderOccurrence[]> = new Map<string, ReminderOccurrence[]>();
    for (const occurrence of ordered) {
      const date = dateText(new Date(occurrence.startTime));
      const group = days.get(date) || []; group.push(occurrence); days.set(date, group);
    }
    days.forEach((tomorrow: ReminderOccurrence[], date: string): void => {
      const day = new Date(tomorrow[0].startTime);
      const at = new Date(day.getFullYear(), day.getMonth(), day.getDate() - 1, 21, 0, 0, 0);
      let trigger = at.getTime();
      if (trigger <= now) {
        const current = new Date(now);
        const nextDay = new Date(current.getFullYear(), current.getMonth(), current.getDate() + 1);
        // Catch up only during the intended evening. Previously accepted registrations
        // suppress a second alert even after the user has dismissed the notification.
        if (date !== dateText(nextDay) || registeredSummaryDates.includes(date)) { return; }
        trigger = Math.ceil((now + 1000) / 1000) * 1000;
        if (trigger >= nextDay.getTime()) { return; }
      }
      const item = new PlannedReminder(); item.kind = 'summary'; item.summaryDate = date;
      item.trigger = trigger; item.through = tomorrow[tomorrow.length - 1].startTime;
      item.title = `明天有 ${tomorrow.length} 节课`;
      // Bound the system notification, while making undisplayed courses explicit.
      const lines = tomorrow.slice(0, 5).map((candidate: ReminderOccurrence): string => {
        const name = Array.from(candidate.course.name).slice(0, 40).join('');
        const location = Array.from(candidate.course.location || '未填教室').slice(0, 30).join('');
        return `${candidate.startText} 第${candidate.course.startSection}节 ${name} @${location}`;
      });
      item.content = lines.join('\n') + (tomorrow.length > 5 ? `\n另有 ${tomorrow.length - 5} 节，打开课表查看` : '');
      item.key = JSON.stringify(['summary', date, tomorrow.map((candidate: ReminderOccurrence): Object[] => [candidate.course.id, candidate.startTime, candidate.endTime, candidate.course.name, candidate.course.location]), item.content]);
      result.push(item);
    });
  }
  return result.sort((left: PlannedReminder, right: PlannedReminder): number => left.trigger - right.trigger || left.key.localeCompare(right.key));
}
