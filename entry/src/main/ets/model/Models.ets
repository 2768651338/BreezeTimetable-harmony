export class Course {
  id: number = 0;
  name: string = '';
  location: string = '';
  teacher: string = '';
  remark: string = '';
  dayIndex: number = 0;
  startSection: number = 1;
  endSection: number = 2;
  weeks: number[] = [];
  colorIndex: number = 0;
  updatedAt: number = 0;
}

export class SectionTime {
  index: number = 1;
  start: string = '';
  end: string = '';
}

export class ScheduleTemplate {
  id: number = 1;
  name: string = '默认作息';
  isDefault: boolean = true;
  times: SectionTime[] = [];
}

export class Exam {
  id: number = 0;
  source: string = 'local';
  courseName: string = '';
  examType: string = '';
  examDate: string = '';
  startTime: string = '';
  endTime: string = '';
  room: string = '';
  remark: string = '';
}

export class Settings {
  currentWeek: number = 1;
  maxWeek: number = 20;
  startDate: string = '';
  semesterYear: string = '';
  semesterTerm: number = 1;
  weekStartsOnSunday: boolean = false;
  activeScheduleId: number = 1;
  showTimeInfo: boolean = true;
  showLocation: boolean = true;
  showTeacher: boolean = true;
  showRemark: boolean = true;
  showOtherWeek: boolean = false;
  themeMode: string = 'system';
  cloudUpdatedAt: number = 0;
  autoSyncEnabled: boolean = false;
  reminderEnabled: boolean = false;
  reminderMinutes: number = 15;
  reminderUntilStart: boolean = false;
  nextDaySummaryEnabled: boolean = false;
  clockShowSeconds: boolean = true;
  clockStyle: string = 'digital';
  customBgImage: string = '';
  backgroundOpacity: number = 20;
  gridSpacing: number = 4;
}

export class AppData {
  schemaVersion: number = 1;
  courses: Course[] = [];
  exams: Exam[] = [];
  templates: ScheduleTemplate[] = [];
  settings: Settings = new Settings();
}

export class AuthSession {
  token: string = '';
  uid: number = 0;
  name: string = '';
}

export class PartnerRelation {
  hasRelation: boolean = false;
  partnerUid: number = 0;
  relationType: string = '';
  customLabel: string = '';
  shareTimetable: boolean = false;
}

export const COURSE_COLORS: string[] = ['#C8AAE6', '#96C3F0', '#96DCD2', '#F0D7A0', '#F0B4BE',
  '#F5C396', '#B4E1AF', '#AAE1DC', '#DCBEDC', '#C8D2F0'];

export function defaultData(): AppData {
  const data = new AppData();
  const template = new ScheduleTemplate();
  const starts = ['08:20','09:05','09:50','10:45','11:30','14:30','15:15','16:10','16:55','19:30','20:15','21:00'];
  const ends = ['09:00','09:45','10:35','11:25','12:10','15:10','15:55','16:50','17:35','20:10','20:55','21:40'];
  template.times = starts.map((start: string, index: number): SectionTime => {
    const time = new SectionTime();
    time.index = index + 1;
    time.start = start;
    time.end = ends[index];
    return time;
  });
  data.templates = [template];
  return data;
}

export function cloneData(data: AppData): AppData {
  return JSON.parse(JSON.stringify(data)) as AppData;
}

export function dateText(date: Date): string {
  return `${date.getFullYear()}-${(date.getMonth() + 1).toString().padStart(2, '0')}-${date.getDate().toString().padStart(2, '0')}`;
}

export function localDate(text: string): Date {
  if (!/^\d{4}-\d{2}-\d{2}$/.test(text)) {
    throw new Error('日期格式应为 YYYY-MM-DD');
  }
  const date = new Date(`${text}T00:00:00`);
  if (!Number.isFinite(date.getTime()) || dateText(date) !== text) {
    throw new Error('日期不存在');
  }
  return date;
}

export function weekStart(date: Date, sunday: boolean): Date {
  const result = new Date(date.getFullYear(), date.getMonth(), date.getDate());
  result.setDate(result.getDate() - (sunday ? result.getDay() : (result.getDay() + 6) % 7));
  return result;
}

export function weekDates(settings: Settings, week: number): Date[] {
  const anchor = weekStart(settings.startDate ? localDate(settings.startDate) : new Date(), settings.weekStartsOnSunday);
  return Array.from({ length: 7 }, (_: Object, i: number): Date => {
    const date = new Date(anchor.getTime());
    date.setDate(date.getDate() + (settings.startDate ? week - 1 : week - settings.currentWeek) * 7 + i);
    return date;
  });
}

export function currentWeek(settings: Settings, today: Date = new Date()): number {
  if (!settings.startDate) { return settings.currentWeek; }
  const anchor = weekStart(localDate(settings.startDate), settings.weekStartsOnSunday);
  const now = weekStart(today, settings.weekStartsOnSunday);
  const days = Math.round((Date.UTC(now.getFullYear(), now.getMonth(), now.getDate()) - Date.UTC(anchor.getFullYear(), anchor.getMonth(), anchor.getDate())) / 86400000);
  return Math.min(settings.maxWeek, Math.max(1, Math.floor(days / 7) + 1));
}

export function termStatus(settings: Settings): string {
  if (!settings.startDate) { return '设置开学日期，自动计算教学周'; }
  const today = dateText(new Date());
  if (today < settings.startDate) { return '尚未开学'; }
  const last = weekDates(settings, settings.maxWeek)[6];
  return today > dateText(last) ? '本学期已结束' : `${settings.semesterYear || '本学期'} · 第 ${currentWeek(settings)} 周`;
}

export function validateCourse(course: Course, settings: Settings, sectionCount: number): void {
  if (!course.name.trim() || course.name.length > 200) { throw new Error('课程名称须为 1–200 字'); }
  if (!Number.isInteger(course.dayIndex) || course.dayIndex < 0 || course.dayIndex > 6) { throw new Error('请选择有效的星期'); }
  if (!Number.isInteger(course.startSection) || !Number.isInteger(course.endSection) || course.startSection < 1 || course.endSection < course.startSection || course.endSection > sectionCount) { throw new Error('课程节次超出当前作息范围'); }
  if (!course.weeks.length || course.weeks.some((week: number): boolean => !Number.isInteger(week) || week < 1 || week > settings.maxWeek)) { throw new Error('至少选择一个有效教学周'); }
  if (course.location.length > 1000 || course.teacher.length > 200 || course.remark.length > 5000) { throw new Error('课程信息过长'); }
}

export function conflicts(course: Course, others: Course[]): Course[] {
  return others.filter((other: Course): boolean => other.id !== course.id && other.dayIndex === course.dayIndex && other.startSection <= course.endSection && other.endSection >= course.startSection && other.weeks.some((week: number): boolean => course.weeks.includes(week)));
}

export function validTime(text: string): boolean {
  return /^([01]\d|2[0-3]):[0-5]\d$/.test(text);
}

export function validateExam(exam: Exam): void {
  if (!exam.courseName.trim() || exam.courseName.length > 200) { throw new Error('请输入有效的考试名称'); }
  localDate(exam.examDate);
  if (!validTime(exam.startTime) || !validTime(exam.endTime) || exam.endTime <= exam.startTime) { throw new Error('考试结束时间必须晚于开始时间'); }
}

/** 外部考试并入本地前统一编号，避免教务 ID 与手动 ID 相互覆盖。 */
export function mergeExams(existing: Exam[], incoming: Exam[], replaceEdu: boolean = false): Exam[] {
  const result: Exam[] = JSON.parse(JSON.stringify(existing.filter((exam: Exam): boolean => !replaceEdu || exam.source !== 'edu'))) as Exam[];
  let nextId = Math.max(Date.now(), ...result.map((exam: Exam): number => exam.id), 0) + 1;
  for (const entry of incoming) {
    if (result.some((exam: Exam): boolean => exam.courseName === entry.courseName && exam.examDate === entry.examDate && exam.startTime === entry.startTime && exam.endTime === entry.endTime && exam.room === entry.room && exam.source === entry.source)) { continue; }
    const exam = JSON.parse(JSON.stringify(entry)) as Exam;
    exam.id = nextId++;
    result.push(exam);
  }
  if (result.filter((exam: Exam): boolean => exam.source === 'local').length > 100) { throw new Error('合并后手动考试超过 100 场，未修改本地数据'); }
  return result.sort((a: Exam, b: Exam): number => `${a.examDate} ${a.startTime}`.localeCompare(`${b.examDate} ${b.startTime}`));
}
