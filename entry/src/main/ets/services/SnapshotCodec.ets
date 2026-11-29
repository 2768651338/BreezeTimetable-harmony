import { AppData, Course, Exam, ScheduleTemplate, SectionTime, Settings, defaultData, localDate, validateCourse, validateExam } from '../model/Models';

/** JSON is parsed by the platform library; these checks validate business fields only. */
export class SnapshotJson {
  static readonly MAX_BYTES: number = 4000000;
  static readonly MAX_SECTIONS: number = 256;

  static byteLength(text: string): number {
    return encodeURIComponent(text).replace(/%[0-9A-F]{2}/g, 'x').length;
  }

  static checkSize(text: string): void {
    // encodeURIComponent is a standard UTF-8 encoder. Counting its encoded octets also
    // works without depending on a device-specific TextEncoder overload.
    if (text.length > SnapshotJson.MAX_BYTES ||
      SnapshotJson.byteLength(text) > SnapshotJson.MAX_BYTES) {
      throw new Error('数据超过 4 MB 上限，整批未导入');
    }
  }

  static object(value: Object | null | undefined, field: string): Record<string, Object> {
    if (value === null || value === undefined || typeof value !== 'object' || Array.isArray(value)) {
      throw new Error(`${field}必须是对象，整批未导入`);
    }
    return value as Record<string, Object>;
  }

  static array(value: Object | null | undefined, field: string): Object[] {
    if (!Array.isArray(value)) { throw new Error(`${field}必须是数组，整批未导入`); }
    return value as Object[];
  }

  static has(obj: Record<string, Object>, key: string): boolean {
    return Object.keys(obj).includes(key) && obj[key] !== null && obj[key] !== undefined;
  }

  static text(obj: Record<string, Object>, key: string, fallback: string = ''): string {
    if (!SnapshotJson.has(obj, key)) { return fallback; }
    const value = obj[key];
    if (typeof value !== 'string') { throw new Error(`${key}必须是字符串，整批未导入`); }
    return value as string;
  }

  static integer(value: Object | null | undefined, field: string, min: number, max: number): number {
    if (typeof value !== 'number' || !Number.isSafeInteger(value) || value < min || value > max) {
      throw new Error(`${field}须为 ${min} 至 ${max} 的整数，整批未导入`);
    }
    return value as number;
  }

  static number(obj: Record<string, Object>, key: string, fallback: number, min: number, max: number): number {
    return SnapshotJson.has(obj, key) ? SnapshotJson.integer(obj[key], key, min, max) : fallback;
  }

  static flag(obj: Record<string, Object>, key: string, fallback: boolean): boolean {
    if (!SnapshotJson.has(obj, key)) { return fallback; }
    if (typeof obj[key] !== 'boolean') { throw new Error(`${key}必须是布尔值，整批未导入`); }
    return obj[key] as boolean;
  }

  static time(text: string): string {
    if (!/^([01]\d|2[0-3]):[0-5]\d(:[0-5]\d(\.\d{1,9})?)?$/.test(text)) {
      throw new Error('时间格式无效，须为 HH:mm 或 HH:mm:ss，整批未导入');
    }
    // Local UI uses minute precision. Never silently discard nonzero seconds.
    if (text.length > 5 && Number(text.substring(6)) !== 0) {
      throw new Error('该时间含非零秒数，当前课表仅支持分钟精度，整批未导入');
    }
    return text.substring(0, 5);
  }
}

class CellCount {
  key: string = '';
  course: Course = new Course();
  nativeStart: number = 0;
  nativeEnd: number = 0;
  count: number = 0;
  starts: number[] = [];
}

/** Android/H5 grid with native span extensions; no persistence occurs in this codec. */
export class SnapshotCodec {
  static share(data: AppData, week: number, onlyCurrentWeek: boolean, hideRemarks: boolean): string {
    const shared = SnapshotCodec.decode(JSON.stringify(data));
    SnapshotJson.integer(week, '分享周次', 1, shared.settings.maxWeek);
    shared.settings.currentWeek = week;
    shared.settings.customBgImage = '';
    // Sharing follows the Android course-and-schedule contract. Personal exams
    // remain in full backups and are never added to a course sharing code.
    shared.exams = [];
    if (onlyCurrentWeek) {
      shared.courses = shared.courses.filter((course: Course): boolean => course.weeks.includes(week));
      shared.courses.forEach((course: Course): void => { course.weeks = [week]; });
    }
    return SnapshotCodec.encode(shared, hideRemarks);
  }

  static encode(data: AppData, hideRemarks: boolean = false): string {
    // Validate a detached copy before constructing or returning any export.
    const checked = SnapshotCodec.decode(JSON.stringify(data));
    const settings = checked.settings;
    const active = checked.templates.find((t: ScheduleTemplate): boolean => t.id === settings.activeScheduleId);
    const sectionCount = Math.max(active ? active.times.length : 0,
      ...checked.courses.map((c: Course): number => c.endSection), 1);
    const all: Record<string, Object> = {};
    const weeks: number[] = [];
    let minimumBytes = 0;
    checked.courses.forEach((c: Course): void => {
      const cell: Record<string, Object> = {
        'name': c.name, 'location': c.location, 'teacher': c.teacher, 'remark': hideRemarks ? '' : c.remark,
        'nativeStartSection': c.startSection, 'nativeEndSection': c.endSection
      };
      minimumBytes += SnapshotJson.byteLength(JSON.stringify(cell)) * (c.endSection - c.startSection + 1) * c.weeks.length;
      if (minimumBytes > SnapshotJson.MAX_BYTES) { throw new Error('完整课程网格超过 4 MB，无法完整导出'); }
      c.weeks.forEach((w: number): void => { if (!weeks.includes(w)) { weeks.push(w); } });
    });
    weeks.sort((a: number, b: number): number => a - b);
    weeks.forEach((w: number): void => { all[w.toString()] = SnapshotCodec.weekTable(checked.courses, w, sectionCount, hideRemarks); });
    const semester: Record<string, Object> = { 'year': settings.semesterYear, 'term': settings.semesterTerm };
    const display: Record<string, Object> = {
      'cardShowLocation': settings.showLocation, 'cardShowTeacher': settings.showTeacher,
      'cardShowRemark': !hideRemarks && settings.showRemark, 'cardShowOtherWeek': settings.showOtherWeek
    };
    const schedules: Record<string, Object>[] = checked.templates.map((t: ScheduleTemplate): Record<string, Object> => {
      const items: Record<string, Object>[] = t.times.map((s: SectionTime): Record<string, Object> => {
        const item: Record<string, Object> = { 'index': s.index - 1, 'start': s.start, 'end': s.end };
        return item;
      });
      const schedule: Record<string, Object> = { 'id': t.id, 'name': t.name, 'isDefault': t.isDefault, 'items': items };
      return schedule;
    });
    const sections: string[] = [];
    for (let i = 1; i <= sectionCount; i++) { sections.push(`第${i}节`); }
    const exams = checked.exams.map((exam: Exam): Exam => {
      if (hideRemarks) { exam.remark = ''; }
      return exam;
    });
    const root: Record<string, Object> = {
      'sections': sections, 'allTimetables': all,
      'timetable': all[settings.currentWeek.toString()] || SnapshotCodec.weekTable(checked.courses, settings.currentWeek, sectionCount, hideRemarks),
      'currentWeek': settings.currentWeek, 'maxWeek': settings.maxWeek, 'startDate': settings.startDate,
      'semesterInfo': semester, 'scheduleList': schedules, 'activeScheduleId': settings.activeScheduleId,
      'showTimeInfo': settings.showTimeInfo, 'cardDisplaySettings': display, 'weekStartsOnSunday': settings.weekStartsOnSunday,
      // Android ignores these optional fields. They retain Harmony exams and theme on a Harmony round trip.
      'exams': exams, 'themeMode': settings.themeMode,
      'clockStyle': settings.clockStyle, 'clockShowSeconds': settings.clockShowSeconds,
      'customBgImage': hideRemarks ? '' : settings.customBgImage,
      'backgroundOpacity': settings.backgroundOpacity, 'gridSpacing': settings.gridSpacing
    };
    const text = JSON.stringify(root);
    SnapshotJson.checkSize(text);
    return text;
  }

  static decode(text: string): AppData {
    SnapshotJson.checkSize(text);
    let parsed: Object;
    try { parsed = JSON.parse(text) as Object; } catch (_) { throw new Error('JSON 格式无效，整批未导入'); }
    const root = SnapshotJson.object(parsed, '备份');
    return SnapshotJson.has(root, 'schemaVersion') ? SnapshotCodec.native(root) : SnapshotCodec.android(root);
  }

  private static weekTable(courses: Course[], week: number, size: number, hide: boolean): (Object | null)[][] {
    const rows: (Object | null)[][] = [];
    for (let i = 0; i < size; i++) {
      const row: (Object | null)[] = [];
      for (let d = 0; d < 7; d++) { row.push(null); }
      rows.push(row);
    }
    courses.filter((c: Course): boolean => c.weeks.includes(week)).forEach((c: Course): void => {
      for (let s = c.startSection; s <= c.endSection; s++) {
        const cell: Record<string, Object> = {
          'name': c.name, 'location': c.location, 'teacher': c.teacher, 'remark': hide ? '' : c.remark,
          'nativeStartSection': c.startSection, 'nativeEndSection': c.endSection
        };
        const existing = rows[s - 1][c.dayIndex];
        if (existing === null) { rows[s - 1][c.dayIndex] = cell; } else {
          const holder = existing as Record<string, Object>;
          if (!SnapshotJson.has(holder, 'overlaps')) { holder['overlaps'] = []; }
          (holder['overlaps'] as Object[]).push(cell);
        }
      }
    });
    return rows;
  }

  private static settings(root: Record<string, Object>, native: boolean): Settings {
    const result = new Settings();
    result.currentWeek = SnapshotJson.number(root, 'currentWeek', 1, 1, 52);
    result.maxWeek = SnapshotJson.number(root, 'maxWeek', 20, 1, 52);
    result.maxWeek = Math.max(result.maxWeek, result.currentWeek);
    result.startDate = SnapshotJson.text(root, 'startDate');
    if (result.startDate) { localDate(result.startDate); }
    const semester = native ? root : (SnapshotJson.has(root, 'semesterInfo') ? SnapshotJson.object(root['semesterInfo'], '学期') : {} as Record<string, Object>);
    result.semesterYear = SnapshotJson.text(semester, native ? 'semesterYear' : 'year');
    result.semesterTerm = SnapshotJson.number(semester, native ? 'semesterTerm' : 'term', 1, 1, 3);
    result.weekStartsOnSunday = SnapshotJson.flag(root, 'weekStartsOnSunday', false);
    result.showTimeInfo = SnapshotJson.flag(root, 'showTimeInfo', true);
    const display = native ? root : (SnapshotJson.has(root, 'cardDisplaySettings') ? SnapshotJson.object(root['cardDisplaySettings'], '课程卡片设置') : {} as Record<string, Object>);
    result.showLocation = SnapshotJson.flag(display, native ? 'showLocation' : 'cardShowLocation', true);
    result.showTeacher = SnapshotJson.flag(display, native ? 'showTeacher' : 'cardShowTeacher', true);
    result.showRemark = SnapshotJson.flag(display, native ? 'showRemark' : 'cardShowRemark', true);
    result.showOtherWeek = SnapshotJson.flag(display, native ? 'showOtherWeek' : 'cardShowOtherWeek', false);
    result.themeMode = SnapshotJson.text(root, 'themeMode', 'system');
    if (!['system', 'light', 'dark'].includes(result.themeMode)) { throw new Error('主题设置无效，整批未导入'); }
    result.clockStyle = SnapshotJson.text(root, 'clockStyle', 'digital');
    if (!['digital', 'flip', 'analog'].includes(result.clockStyle)) { throw new Error('课程时钟样式无效，整批未导入'); }
    result.clockShowSeconds = SnapshotJson.flag(root, 'clockShowSeconds', true);
    result.customBgImage = SnapshotJson.text(root, 'customBgImage');
    if (result.customBgImage.length > 700000 || /[\x00-\x1f\x7f]/.test(result.customBgImage)) { throw new Error('背景图片数据无效或过大，整批未导入'); }
    result.backgroundOpacity = SnapshotJson.number(root, 'backgroundOpacity', 20, 5, 45);
    result.gridSpacing = SnapshotJson.number(root, 'gridSpacing', 4, 0, 20);
    if (native) {
      result.cloudUpdatedAt = SnapshotJson.number(root, 'cloudUpdatedAt', 0, 0, Number.MAX_SAFE_INTEGER);
      result.autoSyncEnabled = SnapshotJson.flag(root, 'autoSyncEnabled', false);
      result.reminderEnabled = SnapshotJson.flag(root, 'reminderEnabled', false);
      result.reminderMinutes = SnapshotJson.number(root, 'reminderMinutes', 15, 0, 1440);
      result.reminderUntilStart = SnapshotJson.flag(root, 'reminderUntilStart', false);
      result.nextDaySummaryEnabled = SnapshotJson.flag(root, 'nextDaySummaryEnabled', false);
    }
    return result;
  }

  private static native(root: Record<string, Object>): AppData {
    if (SnapshotJson.integer(root['schemaVersion'], '备份版本', 1, Number.MAX_SAFE_INTEGER) !== 1) {
      throw new Error('不支持此原生备份版本，请升级应用');
    }
    const result = new AppData();
    result.settings = SnapshotCodec.settings(SnapshotJson.object(root['settings'], '设置'), true);
    result.courses = SnapshotJson.array(root['courses'], '课程').map((value: Object, i: number): Course => {
      const entry = SnapshotJson.object(value, `第${i + 1}条课程`);
      const course = SnapshotCodec.details(entry);
      course.id = SnapshotJson.integer(entry['id'], '课程编号', 1, Number.MAX_SAFE_INTEGER);
      course.dayIndex = SnapshotJson.integer(entry['dayIndex'], '星期', 0, 6);
      course.startSection = SnapshotJson.integer(entry['startSection'], '开始节次', 1, SnapshotJson.MAX_SECTIONS);
      course.endSection = SnapshotJson.integer(entry['endSection'], '结束节次', course.startSection, SnapshotJson.MAX_SECTIONS);
      const weeks = SnapshotJson.array(entry['weeks'], '课程周次');
      if (!weeks.length) { throw new Error(`第${i + 1}条课程周次为空，整批未导入`); }
      course.weeks = [];
      weeks.forEach((w: Object): void => {
        const week = SnapshotJson.integer(w, '课程周次', 1, 52);
        if (!course.weeks.includes(week)) { course.weeks.push(week); }
        result.settings.maxWeek = Math.max(result.settings.maxWeek, week);
      });
      course.weeks.sort((a: number, b: number): number => a - b);
      course.colorIndex = SnapshotJson.number(entry, 'colorIndex', i % 8, 0, Number.MAX_SAFE_INTEGER);
      course.updatedAt = SnapshotJson.number(entry, 'updatedAt', 0, 0, Number.MAX_SAFE_INTEGER);
      return course;
    });
    if (new Set(result.courses.map((course: Course): number => course.id)).size !== result.courses.length) {
      throw new Error('课程编号重复，整批未导入');
    }
    result.exams = SnapshotCodec.exams(root['exams']);
    SnapshotCodec.templates(root, result, true);
    const active = result.templates.find((t: ScheduleTemplate): boolean => t.id === result.settings.activeScheduleId) as ScheduleTemplate;
    result.courses.forEach((course: Course): void => { validateCourse(course, result.settings, active.times.length); });
    return result;
  }

  private static details(entry: Record<string, Object>): Course {
    const course = new Course();
    course.name = SnapshotJson.text(entry, 'name');
    if (!course.name.trim()) { throw new Error('课程名称为空，无法保证完整恢复，整批未导入'); }
    course.location = SnapshotJson.text(entry, 'location');
    course.teacher = SnapshotJson.text(entry, 'teacher');
    course.remark = SnapshotJson.text(entry, 'remark');
    if (course.name.length > 200 || course.location.length > 1000 || course.teacher.length > 200 || course.remark.length > 5000) {
      throw new Error('课程信息过长，整批未导入');
    }
    return course;
  }

  private static android(root: Record<string, Object>): AppData {
    const result = new AppData();
    result.settings = SnapshotCodec.settings(root, false);
    let tables: Record<string, Object> = {};
    if (SnapshotJson.has(root, 'allTimetables')) {
      tables = SnapshotJson.object(root['allTimetables'], '逐周课表');
    } else {
      tables[result.settings.currentWeek.toString()] = SnapshotJson.array(root['timetable'], '当前课表');
    }
    const blocks = new Map<string, Course>();
    const colors = new Map<string, number>();
    let sectionCount = SnapshotJson.has(root, 'sections') ? SnapshotJson.array(root['sections'], '节次标签').length : 0;
    if (sectionCount > SnapshotJson.MAX_SECTIONS) { throw new Error('课表节次数过多，整批未导入'); }
    Object.keys(tables).forEach((weekKey: string): void => {
      if (!/^[1-9]\d?$/.test(weekKey)) { throw new Error('备份包含无效周次，整批未导入'); }
      const week = SnapshotJson.integer(Number(weekKey), '课表周次', 1, 52);
      result.settings.maxWeek = Math.max(result.settings.maxWeek, week);
      const rows = SnapshotJson.array(tables[weekKey], '周课表').map((row: Object): Object[] => {
        const cells = SnapshotJson.array(row, '课表行');
        if (cells.length !== 7) { throw new Error('每行课表必须恰好包含七列，整批未导入'); }
        return cells;
      });
      if (rows.length > SnapshotJson.MAX_SECTIONS) { throw new Error('课表节次数过多，整批未导入'); }
      sectionCount = Math.max(sectionCount, rows.length);
      for (let day = 0; day < 7; day++) {
        SnapshotCodec.column(rows, day, week, blocks, colors);
      }
    });
    // An empty allTimetables is valid only when the current table has no courses.
    // Otherwise accepting it would silently discard the only available courses.
    if (!Object.keys(tables).length && SnapshotJson.has(root, 'timetable')) {
      const single: Record<string, Object> = {};
      Object.keys(root).forEach((key: string): void => { if (key !== 'allTimetables') { single[key] = root[key]; } });
      return SnapshotCodec.android(single);
    }
    if (SnapshotJson.has(root, 'allTimetables') && SnapshotJson.has(root, 'timetable')) {
      const currentRows = SnapshotJson.array(root['timetable'], '当前课表').map((row: Object): Object[] => {
        const cells = SnapshotJson.array(row, '当前课表行');
        if (cells.length !== 7) { throw new Error('当前课表必须恰好包含七列，整批未导入'); }
        return cells;
      });
      if (currentRows.length > SnapshotJson.MAX_SECTIONS) { throw new Error('当前课表节次数过多，整批未导入'); }
      const currentBlocks = new Map<string, Course>();
      for (let day = 0; day < 7; day++) {
        SnapshotCodec.column(currentRows, day, result.settings.currentWeek, currentBlocks, new Map<string, number>());
      }
      const expected: string[] = [];
      blocks.forEach((course: Course, key: string): void => {
        if (course.weeks.includes(result.settings.currentWeek)) { expected.push(key); }
      });
      if (JSON.stringify(expected.sort()) !== JSON.stringify(Array.from(currentBlocks.keys()).sort())) {
        throw new Error('当前课表与逐周课表内容不一致，无法保证课程完整，整批未导入');
      }
    }
    result.courses = Array.from(blocks.values());
    result.exams = SnapshotJson.has(root, 'exams') ? SnapshotCodec.exams(root['exams']) : [];
    SnapshotCodec.templates(root, result, false);
    const active = result.templates.find((t: ScheduleTemplate): boolean => t.id === result.settings.activeScheduleId);
    if (active && sectionCount > active.times.length && result.courses.some((c: Course): boolean => c.endSection > active.times.length)) {
      throw new Error('课程节次超出作息模板范围，请补全原课表时间模板后再导入，整批未导入');
    }
    return result;
  }

  private static column(rows: Object[][], day: number, week: number, blocks: Map<string, Course>, colors: Map<string, number>): void {
    const active = new Map<string, CellCount>();
    const occurrences = new Map<string, number>();
    for (let r = 0; r <= rows.length; r++) {
      const counts = new Map<string, CellCount>();
      if (r < rows.length && rows[r][day] !== null) {
        const pending: Object[] = [rows[r][day]];
        let cursor = 0;
        while (cursor < pending.length) {
          if (pending.length > 20000) { throw new Error('单格重叠课程过多，整批未导入'); }
          const entry = SnapshotJson.object(pending[cursor++], '课程格');
          const course = SnapshotCodec.details(entry);
          const start = SnapshotJson.number(entry, 'nativeStartSection', 0, 1, r + 1);
          const end = SnapshotJson.number(entry, 'nativeEndSection', 0, r + 1, rows.length);
          if ((start === 0) !== (end === 0)) { throw new Error('原生课程跨度不完整，整批未导入'); }
          const key = JSON.stringify([course.name, course.location, course.teacher, course.remark, start, end]);
          let count = counts.get(key);
          if (!count) {
            count = new CellCount(); count.key = key; count.course = course;
            count.nativeStart = start; count.nativeEnd = end; counts.set(key, count);
          }
          count.count++;
          if (SnapshotJson.has(entry, 'overlaps')) {
            SnapshotJson.array(entry['overlaps'], '重叠课程').forEach((item: Object): void => { pending.push(item); });
          }
        }
      }
      const keys = Array.from(active.keys());
      counts.forEach((value: CellCount, key: string): void => { if (!active.has(key)) { keys.push(key); active.set(key, value); } });
      keys.forEach((key: string): void => {
        const state = active.get(key) as CellCount;
        const current = counts.get(key);
        const count = current ? current.count : 0;
        while (state.starts.length > count) {
          const start = state.starts.pop() as number;
          if (state.nativeStart && (start !== state.nativeStart || r !== state.nativeEnd)) {
            throw new Error('原生课程跨度与网格内容不一致，整批未导入');
          }
          const c = state.course;
          const baseKey = JSON.stringify([day, start, r, c.name, c.location, c.teacher, c.remark]);
          const occurrence = occurrences.get(baseKey) || 0;
          occurrences.set(baseKey, occurrence + 1);
          const blockKey = JSON.stringify([baseKey, occurrence]);
          let block = blocks.get(blockKey);
          if (!block) {
            block = new Course(); block.id = blocks.size + 1;
            block.name = c.name; block.location = c.location; block.teacher = c.teacher; block.remark = c.remark;
            block.dayIndex = day; block.startSection = start; block.endSection = r;
            if (!colors.has(c.name)) { colors.set(c.name, colors.size % 8); }
            block.colorIndex = colors.get(c.name) as number;
            blocks.set(blockKey, block);
          }
          if (!block.weeks.includes(week)) { block.weeks.push(week); block.weeks.sort((a: number, b: number): number => a - b); }
        }
        while (state.starts.length < count) { state.starts.push(r + 1); }
        if (!state.starts.length) { active.delete(key); }
      });
    }
  }

  private static templateId(value: Object | undefined): string {
    if (typeof value === 'number' && Number.isSafeInteger(value)) { return value.toString(); }
    if (typeof value === 'string' && value.trim()) { return value as string; }
    throw new Error('时间模板缺少有效编号，整批未导入');
  }

  private static templates(root: Record<string, Object>, result: AppData, native: boolean): void {
    const key = native ? 'templates' : 'scheduleList';
    if (!SnapshotJson.has(root, key)) {
      if (native) { throw new Error('原生备份缺少时间模板，整批未导入'); }
      result.templates = defaultData().templates;
      result.settings.activeScheduleId = result.templates[0].id;
      return;
    }
    const entries = SnapshotJson.array(root[key], '时间模板').map((item: Object): Record<string, Object> => SnapshotJson.object(item, '时间模板'));
    if (!entries.length) { throw new Error('时间模板不能为空，整批未导入'); }
    const sourceIds = entries.map((item: Record<string, Object>): string => native ?
      SnapshotJson.integer(item['id'], '时间模板编号', 1, Number.MAX_SAFE_INTEGER).toString() : SnapshotCodec.templateId(item['id']));
    if (new Set(sourceIds).size !== sourceIds.length) { throw new Error('时间模板编号重复，整批未导入'); }
    const reserved = sourceIds.map((id: string): number => Number(id)).filter((id: number): boolean => Number.isSafeInteger(id) && id > 0);
    const mapping = new Map<string, number>();
    let nextId = 1;
    result.templates = entries.map((entry: Record<string, Object>, i: number): ScheduleTemplate => {
      const template = new ScheduleTemplate();
      const numeric = Number(sourceIds[i]);
      if (Number.isSafeInteger(numeric) && numeric > 0 && !Array.from(mapping.values()).includes(numeric)) {
        template.id = numeric;
      } else {
        while (reserved.includes(nextId) || Array.from(mapping.values()).includes(nextId)) { nextId++; }
        template.id = nextId++;
      }
      mapping.set(sourceIds[i], template.id);
      template.name = SnapshotJson.text(entry, 'name', '导入作息');
      template.isDefault = SnapshotJson.flag(entry, 'isDefault', false);
      const times = SnapshotJson.array(entry[native ? 'times' : 'items'], '作息节次').map((item: Object): Record<string, Object> => SnapshotJson.object(item, '作息节次'));
      if (!times.length || times.length > SnapshotJson.MAX_SECTIONS) { throw new Error('作息节次数无效，整批未导入'); }
      const zeroBased = !native && times.some((item: Record<string, Object>): boolean => item['index'] === 0);
      template.times = times.map((item: Record<string, Object>, index: number): SectionTime => {
        const time = new SectionTime();
        time.index = SnapshotJson.number(item, 'index', zeroBased ? index : index + 1, zeroBased ? 0 : 1, SnapshotJson.MAX_SECTIONS) + (zeroBased ? 1 : 0);
        time.start = SnapshotJson.time(SnapshotJson.text(item, 'start'));
        time.end = SnapshotJson.time(SnapshotJson.text(item, 'end'));
        if (time.end <= time.start) { throw new Error('作息结束时间须晚于开始时间，整批未导入'); }
        return time;
      }).sort((a: SectionTime, b: SectionTime): number => a.index - b.index);
      template.times.forEach((time: SectionTime, index: number): void => {
        if (time.index !== index + 1) { throw new Error('作息节次必须从第一节起连续且不重复，整批未导入'); }
      });
      return template;
    });
    const sourceSettings = native ? SnapshotJson.object(root['settings'], '设置') : root;
    const selected = SnapshotJson.has(sourceSettings, 'activeScheduleId') ? mapping.get(SnapshotCodec.templateId(sourceSettings['activeScheduleId'])) : undefined;
    if (native && !selected) { throw new Error('当前作息模板编号不存在，整批未导入'); }
    result.settings.activeScheduleId = selected || (result.templates.find((t: ScheduleTemplate): boolean => t.isDefault) || result.templates[0]).id;
    const active = result.templates.find((t: ScheduleTemplate): boolean => t.id === result.settings.activeScheduleId) as ScheduleTemplate;
    if (result.courses.some((c: Course): boolean => c.endSection > active.times.length)) {
      throw new Error('课程节次超出当前作息范围，整批未导入');
    }
  }

  private static exams(value: Object | undefined): Exam[] {
    const exams = SnapshotJson.array(value, '考试').map((item: Object): Exam => {
      const entry = SnapshotJson.object(item, '考试');
      const exam = new Exam();
      exam.id = SnapshotJson.integer(entry['id'], '考试编号', 1, Number.MAX_SAFE_INTEGER);
      exam.source = SnapshotJson.text(entry, 'source', 'local');
      if (!['local', 'edu'].includes(exam.source)) { throw new Error('考试来源无效，整批未导入'); }
      exam.courseName = SnapshotJson.text(entry, 'courseName');
      if (!exam.courseName.trim() || exam.courseName.length > 200) { throw new Error('考试课程名称无效，整批未导入'); }
      exam.examType = SnapshotJson.text(entry, 'examType');
      exam.examDate = SnapshotJson.text(entry, 'examDate');
      if (exam.examDate) { localDate(exam.examDate); }
      exam.startTime = SnapshotJson.text(entry, 'startTime');
      exam.endTime = SnapshotJson.text(entry, 'endTime');
      if (exam.startTime) { exam.startTime = SnapshotJson.time(exam.startTime); }
      if (exam.endTime) { exam.endTime = SnapshotJson.time(exam.endTime); }
      if (exam.startTime && exam.endTime && exam.endTime <= exam.startTime) { throw new Error('考试时间顺序无效，整批未导入'); }
      exam.room = SnapshotJson.text(entry, 'room'); exam.remark = SnapshotJson.text(entry, 'remark');
      if (exam.source === 'local') { validateExam(exam); }
      return exam;
    });
    if (new Set(exams.map((exam: Exam): number => exam.id)).size !== exams.length) { throw new Error('考试编号重复，整批未导入'); }
    if (exams.filter((exam: Exam): boolean => exam.source === 'local').length > 100) { throw new Error('本地考试最多保存 100 条，整批未导入'); }
    return exams;
  }
}
