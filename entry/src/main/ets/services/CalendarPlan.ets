import { AppData, weekDates, dateText } from '../model/Models';
import { CourseOccurrence, courseOccurrences } from './ReminderService';
import { IcsRecord } from './IcsBridge';

export class CalendarRecord implements IcsRecord {
  uid: string = ''; title: string = ''; location: string = ''; description: string = '';
  start: number = 0; end: number = 0;
}

export class CalendarPlan {
  week: number = 0;
  start: number = 0;
  end: number = 0;
  label: string = '';
  date: string = '';
  occurrences: CourseOccurrence[] = [];

  static create(data: AppData, week: number = 0, now: number = Date.now()): CalendarPlan {
    if (!data.settings.startDate) { throw new Error('请先设置开学日期，再导出课程日历'); }
    if (!Number.isInteger(week) || week < 0 || week > data.settings.maxWeek) { throw new Error('导出周次已变化，请重新选择'); }
    const plan = new CalendarPlan(); plan.week = week;
    const first = weekDates(data.settings, week || 1)[0];
    const last = weekDates(data.settings, week || data.settings.maxWeek)[6];
    first.setHours(0, 0, 0, 0); last.setDate(last.getDate() + 1); last.setHours(0, 0, 0, 0);
    plan.start = first.getTime(); plan.end = last.getTime();
    plan.label = week ? `查看的第 ${week} 周` : '整个学期'; plan.date = dateText(new Date(now));
    const today = new Date(now); today.setHours(0, 0, 0, 0);
    plan.occurrences = courseOccurrences(data).filter((item: CourseOccurrence): boolean =>
      item.startTime >= plan.start && item.startTime < plan.end && item.startTime >= today.getTime());
    if (plan.occurrences.length > 5000) { throw new Error('所选范围超过 5000 条课程，本次未导出；请选择单周范围'); }
    return plan;
  }

  records(): CalendarRecord[] {
    return this.occurrences.map((item: CourseOccurrence): CalendarRecord => {
      const record = new CalendarRecord(); const course = item.course;
      record.uid = `yunshu-time-course-v1:${course.id}:${item.startTime}`;
      record.title = course.name; record.location = course.location;
      record.description = [course.teacher ? `教师：${course.teacher}` : '', course.remark,
        `第${course.startSection}–${course.endSection}节`].filter((value: string): boolean => !!value).join('\n');
      record.start = item.startTime; record.end = item.endTime;
      return record;
    });
  }
}
