import { AppData, Course, ScheduleTemplate, cloneData, validateCourse } from '../model/Models';
import { SnapshotCodec, SnapshotJson } from './SnapshotCodec';

export class EduParsedPage {
  data: AppData;
  notices: string[];

  constructor(data: AppData, notices: string[]) {
    this.data = data;
    this.notices = notices;
  }
}

/** Deterministic course protocol validation. No authentication, network or persistence. */
export class EduCourseCodec {
  static collectedPage(text: string, base: AppData): EduParsedPage {
    SnapshotJson.checkSize(text);
    let value: Object;
    try { value = JSON.parse(text) as Object; }
    catch (_) { throw new Error('课表采集结果不是完整 JSON，本批未导入'); }
    const root = SnapshotJson.object(value, '课表采集结果');
    if (SnapshotJson.has(root, 'error')) {
      const code = SnapshotJson.text(root, 'error');
      if (code === 'NONE') { throw new Error('请登录后进入「教学安排 → 个人课表」，选择学期并切换「二维表」后重试'); }
      if (code === 'GUAT_AMBIGUOUS') { throw new Error('检测到多张可见课表，请仅保留需要导入的学期二维表'); }
      if (code === 'GUAT_EMPTY') { throw new Error('当前学期没有已排定时间的课程，本批未导入'); }
      throw new Error('课表中有无法完整识别的课程，本批未导入，请重新打开个人课表二维表');
    }
    const notices = SnapshotJson.array(root['notices'], '课表备注').map((item: Object): string => {
      if (typeof item !== 'string' || !(item as string).trim()) { throw new Error('课表备注格式无效，本批未导入'); }
      return item as string;
    });
    return new EduParsedPage(EduCourseCodec.courses(SnapshotJson.array(root['courses'], '教务课程'), base), notices);
  }

  static courses(entries: Object[], base: AppData): AppData {
    if (!entries.length) { throw new Error('未解析到课程，请打开有课的当前学期课表，本批未导入'); }
    const result = SnapshotCodec.decode(JSON.stringify(cloneData(base)));
    const template = result.templates.find((item: ScheduleTemplate): boolean => item.id === result.settings.activeScheduleId) as ScheduleTemplate;
    result.courses = entries.map((value: Object, index: number): Course => {
      const entry = SnapshotJson.object(value, `第${index + 1}条课程`);
      const course = new Course();
      course.id = index + 1;
      course.name = SnapshotJson.text(entry, 'courseName');
      if (!course.name.trim()) { throw new Error(`第${index + 1}条课程名称为空，本批未导入`); }
      course.location = SnapshotJson.text(entry, 'location');
      course.teacher = SnapshotJson.text(entry, 'teacher');
      course.remark = SnapshotJson.text(entry, 'remark');
      const mondayIndex = SnapshotJson.integer(entry['dayIndex'], '星期', 0, 6);
      course.dayIndex = (mondayIndex + (result.settings.weekStartsOnSunday ? 1 : 0)) % 7;
      const sections = SnapshotJson.object(entry['sections'], '课程节次');
      course.startSection = SnapshotJson.integer(sections['start'], '开始节次', 1, template.times.length);
      course.endSection = SnapshotJson.integer(sections['end'], '结束节次', course.startSection, template.times.length);
      const ranges = SnapshotJson.array(entry['weeks'], '课程周次段');
      if (!ranges.length) { throw new Error(`第${index + 1}条课程周次为空，本批未导入`); }
      ranges.forEach((item: Object): void => {
        const range = SnapshotJson.object(item, '周次段');
        if (Object.keys(range).some((key: string): boolean => key !== 'start' && key !== 'end')) {
          throw new Error('课程周次段含不支持的标记，本批未导入，请提供明确周次段');
        }
        const first = SnapshotJson.integer(range['start'], '开始周次', 1, 52);
        const last = SnapshotJson.integer(range['end'], '结束周次', first, 52);
        for (let week = first; week <= last; week++) {
          if (!course.weeks.includes(week)) { course.weeks.push(week); }
          result.settings.maxWeek = Math.max(result.settings.maxWeek, week);
        }
      });
      course.weeks.sort((a: number, b: number): number => a - b);
      validateCourse(course, result.settings, template.times.length);
      course.colorIndex = index % 8;
      return course;
    });
    return SnapshotCodec.decode(JSON.stringify(result));
  }
}
