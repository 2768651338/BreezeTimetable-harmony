import { AppData, Course, ScheduleTemplate, cloneData, defaultData, validateCourse } from '../model/Models';
import { SnapshotCodec, SnapshotJson } from './SnapshotCodec';

/** Pure validation for the timetable course protocol. No network or storage. */
export class AiCourseCodec {
  /** 与 Android 及服务端 ai.maxInputBytes 默认值一致；运行时以 eduAiInfo 下发为准。 */
  static readonly MAX_INPUT_BYTES: number = 256 * 1024;

  static validateInput(text: string, maxInputBytes: number = AiCourseCodec.MAX_INPUT_BYTES): void {
    if (!text.trim()) { throw new Error('课表内容为空，请打开当前学期课表后重试'); }
    if (text.length > maxInputBytes || SnapshotJson.byteLength(text) > maxInputBytes) {
      throw new Error('课表内容超过服务器限制，请仅打开当前学期课表后重试，本次未上传课表');
    }
  }

  /** Accept a raw model JSON document or the actual gpt/aiSuggest response envelope. */
  static decode(text: string, base: AppData = defaultData()): AppData {
    const value = AiCourseCodec.parseJson(text);
    if (!Array.isArray(value)) {
      const root = SnapshotJson.object(value, 'AI 结果');
      if (Object.keys(root).includes('code')) { return AiCourseCodec.decodeResponse(root, base); }
    }
    return AiCourseCodec.courses(value, base);
  }

  /** Backend contract: {code:1, data:{content:string, truncated?:boolean}}. */
  static decodeResponse(body: Record<string, Object>, base: AppData = defaultData()): AppData {
    if (body['code'] !== 1 && body['code'] !== '1') { throw new Error('AI 解析请求未成功，本批未导入'); }
    AiCourseCodec.requireComplete(body);
    const data = SnapshotJson.object(body['data'], 'AI 响应 data');
    AiCourseCodec.requireComplete(data);
    if (typeof data['content'] !== 'string' || !(data['content'] as string).trim()) {
      throw new Error('AI 响应缺少有效 data.content，本批未导入');
    }
    // Do not scan arbitrary provider prose/choices for a JSON-looking substring.
    // The content is parsed once as a complete document and then batch validated.
    return AiCourseCodec.courses(AiCourseCodec.parseJson(data['content'] as string), base);
  }

  private static parseJson(text: string): Object {
    SnapshotJson.checkSize(text);
    const document = text.trim();
    // The protocol requires a complete pure JSON document. Do not interpret
    // Markdown, extract substrings or repair the provider's output.
    let value: Object;
    try { value = JSON.parse(document) as Object; }
    catch (_) { throw new Error('AI 未返回约定的完整纯 JSON，本批未导入，请重新识别'); }
    return value;
  }

  private static requireComplete(root: Record<string, Object>): void {
    if (Object.keys(root).includes('truncated')) {
      if (typeof root['truncated'] !== 'boolean' || root['truncated'] === true) {
        throw new Error('AI 输出已截断或完整性标记无效，本批未导入，请重新解析');
      }
    }
    if (Object.keys(root).includes('finish_reason') && root['finish_reason'] !== 'stop') {
      throw new Error('AI 输出未正常完成，本批未导入，请重新解析');
    }
    if (SnapshotJson.has(root, 'error')) { throw new Error('AI 返回错误信息，本批未导入'); }
  }

  /**
   * 服务端 timetable/parseEduAi 的 notices：未注明星期节次的安排等。
   * 空白项直接跳过（没有可提示的内容），非字符串项按结构损坏整批拒绝——
   * 宁可失败也不能静默丢掉一条真实提醒。超长逐条截断。
   */
  static notices(payload: Record<string, Object>): string[] {
    if (!SnapshotJson.has(payload, 'notices')) { return []; }
    const result: string[] = [];
    SnapshotJson.array(payload['notices'], 'AI 提示').forEach((item: Object): void => {
      if (typeof item !== 'string') { throw new Error('AI 提示格式无效，本批未导入'); }
      const text = (item as string).trim();
      if (text) { result.push(text.substring(0, 300)); }
    });
    return result;
  }

  static courses(value: Object, base: AppData): AppData {
    let records: Object[];
    if (Array.isArray(value)) {
      records = SnapshotJson.array(value, 'AI 课程');
    } else {
      const root = SnapshotJson.object(value, 'AI 课程结果');
      AiCourseCodec.requireComplete(root);
      // Android also accepts {data:{courses:[]}} besides {courses:[]} and [].
      let source = root;
      if (SnapshotJson.has(root, 'data')) {
        source = SnapshotJson.object(root['data'], 'AI 课程 data');
        AiCourseCodec.requireComplete(source);
        if (SnapshotJson.has(root, 'courses')) {
          throw new Error('AI 返回多份课程数组，无法确认完整课程，本批未导入');
        }
      }
      records = SnapshotJson.array(source['courses'], 'AI 课程');
      if (Object.keys(source).includes('total')) {
        const total = SnapshotJson.integer(source['total'], 'AI 课程总数', 0, Number.MAX_SAFE_INTEGER);
        if (total !== records.length) { throw new Error('AI 课程数量与声明不一致，本批未导入'); }
      }
    }
    if (!records.length) { throw new Error('AI 未返回课程，请打开有课的当前学期课表后重试，本批未导入'); }
    const result = cloneData(base);
    // Validate the entire base before replacing its courses. Use the validated
    // active template so imported/unsorted section arrays use their actual indices.
    const validated = SnapshotCodec.decode(JSON.stringify(result));
    const template = validated.templates.find((t: ScheduleTemplate): boolean => t.id === validated.settings.activeScheduleId) as ScheduleTemplate;
    result.courses = [];
    result.courses = records.map((value: Object, index: number): Course => {
      const entry = SnapshotJson.object(value, `AI 第${index + 1}条课程`);
      AiCourseCodec.requireComplete(entry);
      if (Object.keys(entry).includes('overlaps')) {
        throw new Error(`AI 第${index + 1}条课程含非协议的嵌套重叠课程，本批未导入，请返回独立课程记录`);
      }
      const course = new Course();
      course.id = index + 1;
      course.name = SnapshotJson.text(entry, 'courseName');
      course.location = SnapshotJson.text(entry, 'location');
      course.teacher = SnapshotJson.text(entry, 'teacher');
      course.remark = SnapshotJson.text(entry, 'remark');
      const mondayIndex = SnapshotJson.integer(entry['dayIndex'], `第${index + 1}条课程星期`, 0, 6);
      course.dayIndex = (mondayIndex + (result.settings.weekStartsOnSunday ? 1 : 0)) % 7;
      const sections = SnapshotJson.object(entry['sections'], `第${index + 1}条课程节次`);
      course.startSection = SnapshotJson.integer(sections['start'], '课程开始节次', 1, template.times.length);
      course.endSection = SnapshotJson.integer(sections['end'], '课程结束节次', course.startSection, template.times.length);
      const ranges = SnapshotJson.array(entry['weeks'], `第${index + 1}条课程周次`);
      if (!ranges.length) { throw new Error(`AI 第${index + 1}条课程周次为空，本批未导入`); }
      ranges.forEach((value: Object): void => {
        const range = SnapshotJson.object(value, 'AI 课程周次段');
        // Unknown modifiers such as odd/even/step must never become all weeks.
        if (Object.keys(range).some((key: string): boolean => key !== 'start' && key !== 'end')) {
          throw new Error('AI 周次段含不支持的单双周或步长标记，本批未导入，请返回明确周次段');
        }
        const first = SnapshotJson.integer(range['start'], '开始周次', 1, 52);
        const last = SnapshotJson.integer(range['end'], '结束周次', first, 52);
        for (let week = first; week <= last; week++) {
          if (!course.weeks.includes(week)) { course.weeks.push(week); }
          result.settings.maxWeek = Math.max(result.settings.maxWeek, week);
        }
      });
      course.weeks.sort((a: number, b: number): number => a - b);
      AiCourseCodec.checkTimes(entry, course, template);
      validateCourse(course, result.settings, template.times.length);
      course.colorIndex = index % 8;
      // Overlap is valid timetable data. Preserve all independent records,
      // including exact duplicates and adjacent records with the same name.
      return course;
    });
    return SnapshotCodec.decode(JSON.stringify(result));
  }

  private static checkTimes(entry: Record<string, Object>, course: Course, template: ScheduleTemplate): void {
    const hasStart = Object.keys(entry).includes('startTime');
    const hasEnd = Object.keys(entry).includes('endTime');
    if (!hasStart && !hasEnd) { return; }
    if (!hasStart || !hasEnd || typeof entry['startTime'] !== 'string' || typeof entry['endTime'] !== 'string') {
      throw new Error('AI 课程时刻不完整，本批未导入');
    }
    const start = SnapshotJson.time(entry['startTime'] as string);
    const end = SnapshotJson.time(entry['endTime'] as string);
    if (end <= start) { throw new Error('AI 课程结束时刻须晚于开始时刻，本批未导入'); }
    if (start !== template.times[course.startSection - 1].start || end !== template.times[course.endSection - 1].end) {
      throw new Error('AI 返回的学校时间与当前选定作息不一致，学校时间模板无法从 AI 返回内容完整重建，本批未导入；不会修改作息模板或忽略时间');
    }
  }
}
