// Pure actual-source business checks. No network, provider, device or API is mocked.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const ts = require(process.env.YUNSHU_TYPESCRIPT ||
  'D:/Program Files/DevEco Studio/sdk/default/openharmony/ets/build-tools/ets-loader/node_modules/typescript');
require.extensions['.ets'] = (module, filename) => {
  const compiled = ts.transpileModule(fs.readFileSync(filename, 'utf8'), {
    fileName: filename,
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2021 }
  });
  module._compile(compiled.outputText, filename);
};
const { AiCourseCodec } = require('../entry/src/main/ets/services/AiCourseCodec.ets');
const { SnapshotCodec } = require('../entry/src/main/ets/services/SnapshotCodec.ets');
const { Course, Exam, ScheduleTemplate, SectionTime, defaultData, cloneData } = require('../entry/src/main/ets/model/Models.ets');

function record() {
  // Explicit protocol inputs test business boundaries; these are not API responses
  // supplied to a substituted transport, and do not establish provider correctness.
  return {
    courseName: '高等数学', teacher: '张老师', location: '教学楼 101', remark: '备注 😀',
    dayIndex: 0, sectionIndex: 0, courseCode: 'MATH', classInfo: '教学班',
    sections: { start: 1, end: 2 }, weeks: [{ start: 1, end: 2 }, { start: 4, end: 4 }]
  };
}

function envelope(content, extra = {}) {
  return { code: 1, msg: '', data: { content, ...extra } };
}

test('raw JSON array, course object and Android data wrapper decode the complete course protocol', () => {
  const course = record();
  for (const document of [[course], { courses: [course] }, { data: { courses: [course] } }]) {
    const data = AiCourseCodec.decode(JSON.stringify(document));
    assert.equal(data.courses.length, 1);
    assert.deepEqual(data.courses[0].weeks, [1, 2, 4]);
    assert.equal(data.courses[0].name, course.courseName);
    assert.equal(data.courses[0].location, course.location);
    assert.equal(data.courses[0].teacher, course.teacher);
    assert.equal(data.courses[0].remark, course.remark);
    assert.equal(data.courses[0].id, 1);
    assert.equal(data.settings.cloudUpdatedAt, 0);
    assert.equal(data.settings.startDate, '');
    assert.deepEqual(data.exams, []);
    assert.equal(data.templates[0].times.length, 12);
    assert.deepEqual(SnapshotCodec.decode(JSON.stringify(data)), data);
  }
});

test('backend data.content and legacy cached content are preferred over unrelated provider fields', () => {
  const body = envelope(JSON.stringify({ courses: [record()] }), { truncated: false });
  body.choices = [{ message: { content: 'unrelated provider prose' } }];
  assert.equal(AiCourseCodec.decodeResponse(body).courses.length, 1);
  assert.equal(AiCourseCodec.decode(JSON.stringify(body)).courses.length, 1);
  delete body.data.truncated;
  assert.equal(AiCourseCodec.decodeResponse(body).courses.length, 1);
});

test('Markdown fences and explanatory prose are rejected as whole documents', () => {
  const content = JSON.stringify({ courses: [record()] });
  for (const document of ['```json\n' + content + '\n```', '```\n' + content + '\n```',
    '```JSON\r\n' + content + '\r\n```', '识别结果如下：\n' + content, content + '\n以上是全部课程。']) {
    assert.throws(() => AiCourseCodec.decode(document), /完整纯 JSON.*重新识别/);
    assert.throws(() => AiCourseCodec.decodeResponse(envelope(document)), /完整纯 JSON.*重新识别/);
  }
  assert.equal(AiCourseCodec.decode(' \r\n' + content + '\n\t ').courses.length, 1);
});

test('JSON escaped quotes, braces, newlines and Markdown inside field text are preserved literally', () => {
  const course = record(); course.remark = '引号 " 与 { }\n```json\n示例```';
  assert.equal(AiCourseCodec.decode(JSON.stringify([course])).courses[0].remark, course.remark);
});

test('overlaps, adjacent names and exact duplicate course records are all retained', () => {
  const first = record(), adjacent = record(), overlap = record(), duplicate = record();
  adjacent.sections = { start: 3, end: 4 };
  overlap.sections = { start: 2, end: 3 };
  overlap.weeks = [{ start: 2, end: 2 }];
  const source = { courses: [first, adjacent, overlap, duplicate] };
  const before = JSON.stringify(source), data = AiCourseCodec.decode(before);
  assert.equal(JSON.stringify(source), before);
  assert.equal(data.courses.length, 4);
  assert.equal(new Set(data.courses.map(c => c.id)).size, 4);
  assert.deepEqual(data.courses.map(c => [c.startSection, c.endSection, c.weeks]), [
    [1, 2, [1, 2, 4]], [3, 4, [1, 2, 4]], [2, 3, [2]], [1, 2, [1, 2, 4]]
  ]);
  assert.equal(SnapshotCodec.decode(SnapshotCodec.encode(data)).courses.length, 4);
});

test('explicit individual odd weeks and duplicate ranges are retained without inventing even weeks', () => {
  const course = record();
  course.weeks = [{ start: 1, end: 1 }, { start: 3, end: 3 }, { start: 3, end: 3 }, { start: 52, end: 52 }];
  const data = AiCourseCodec.decode(JSON.stringify([course]));
  assert.deepEqual(data.courses[0].weeks, [1, 3, 52]);
  assert.equal(data.settings.maxWeek, 52);
});

test('all seven days and the existing last schedule section are supported', () => {
  const courses = Array.from({ length: 7 }, (_, dayIndex) => ({ ...record(), dayIndex, sections: { start: 12, end: 12 } }));
  assert.deepEqual(AiCourseCodec.decode(JSON.stringify(courses)).courses.map(c => c.dayIndex), [0, 1, 2, 3, 4, 5, 6]);
});

test('optional empty teacher, location and remark match Android behavior', () => {
  const course = record(); course.teacher = null; delete course.location; delete course.remark;
  const decoded = AiCourseCodec.decode(JSON.stringify([course])).courses[0];
  assert.equal(decoded.teacher, ''); assert.equal(decoded.location, ''); assert.equal(decoded.remark, '');
});

const invalidRecords = [
  ['missing name', c => { delete c.courseName; }],
  ['blank name', c => { c.courseName = '  '; }],
  ['numeric name', c => { c.courseName = 1; }],
  ['day as string', c => { c.dayIndex = '0'; }],
  ['day beyond Sunday', c => { c.dayIndex = 7; }],
  ['fractional day', c => { c.dayIndex = 1.5; }],
  ['missing sections', c => { delete c.sections; }],
  ['missing start section', c => { delete c.sections.start; }],
  ['string section', c => { c.sections.start = '1'; }],
  ['zero section', c => { c.sections.start = 0; }],
  ['inverted sections', c => { c.sections = { start: 3, end: 2 }; }],
  ['section past actual template', c => { c.sections.end = 13; }],
  ['missing weeks', c => { delete c.weeks; }],
  ['empty weeks', c => { c.weeks = []; }],
  ['native weeks in AI protocol', c => { c.weeks = [1, 2]; }],
  ['null week range', c => { c.weeks = [null]; }],
  ['missing range end', c => { c.weeks = [{ start: 1 }]; }],
  ['zero week', c => { c.weeks = [{ start: 0, end: 2 }]; }],
  ['week 53', c => { c.weeks = [{ start: 1, end: 53 }]; }],
  ['string weeks', c => { c.weeks = [{ start: '1', end: '2' }]; }],
  ['inverted week range', c => { c.weeks = [{ start: 4, end: 3 }]; }],
  ['fractional week range', c => { c.weeks = [{ start: 1.5, end: 2 }]; }],
  ['implicit odd week modifier', c => { c.weeks = [{ start: 1, end: 10, type: 'odd' }]; }],
  ['implicit step modifier', c => { c.weeks = [{ start: 1, end: 10, step: 2 }]; }],
  ['nested overlaps', c => { c.overlaps = [record()]; }],
  ['nonstrings in optional fields', c => { c.teacher = {}; }],
  ['partial model record', c => { c.truncated = true; }]
];
for (const [label, mutate] of invalidRecords) {
  test(`rejects ${label} without returning the preceding valid course`, () => {
    const course = record(); mutate(course);
    assert.throws(() => AiCourseCodec.decode(JSON.stringify({ courses: [record(), course] })));
  });
}

for (const [field, limit] of [['courseName', 200], ['location', 1000], ['teacher', 200], ['remark', 5000]]) {
  test(`AI ${field} enforces existing model limit ${limit}`, () => {
    const course = record(); course[field] = '字'.repeat(limit);
    AiCourseCodec.decode(JSON.stringify([course]));
    course[field] += '字'; assert.throws(() => AiCourseCodec.decode(JSON.stringify([course])));
  });
}

test('optional concrete clock times must agree with actual section times', () => {
  const course = record(); course.startTime = '08:20'; course.endTime = '09:45';
  AiCourseCodec.decode(JSON.stringify([course]));
  course.startTime = '08:20:00'; AiCourseCodec.decode(JSON.stringify([course]));
  course.startTime = '08:20:01'; assert.throws(() => AiCourseCodec.decode(JSON.stringify([course])));
  course.startTime = '09:00';
  assert.throws(() => AiCourseCodec.decode(JSON.stringify([course])), /学校时间模板无法从 AI 返回内容完整重建/);
  course.startTime = '11:00';
  assert.throws(() => AiCourseCodec.decode(JSON.stringify([course])), /结束时刻须晚于开始时刻/);
  delete course.startTime; assert.throws(() => AiCourseCodec.decode(JSON.stringify([course])));
});

function customBase() {
  const base = defaultData();
  const custom = new ScheduleTemplate();
  custom.id = 7; custom.name = '学校 08:00 作息'; custom.isDefault = false;
  custom.times = cloneData(base).templates[0].times;
  custom.times[0].start = '08:00'; custom.times[0].end = '08:40';
  custom.times[1].start = '08:50'; custom.times[1].end = '09:30';
  const last = new SectionTime(); last.index = 13; last.start = '22:00'; last.end = '22:40';
  custom.times.push(last);
  base.templates.push(custom);
  base.settings.activeScheduleId = custom.id;
  base.settings.maxWeek = 16; base.settings.startDate = '2026-09-01';
  base.settings.themeMode = 'dark'; base.settings.reminderEnabled = true;
  base.settings.clockStyle = 'flip'; base.settings.gridSpacing = 6;
  const old = new Course(); old.id = 100; old.name = '原课程'; old.weeks = [1];
  base.courses = [old];
  const exam = new Exam(); exam.id = 101; exam.source = 'edu'; exam.courseName = '已有考试';
  base.exams = [exam];
  return base;
}

test('custom active 08:00 school template is used and preserved by all decode entry points', () => {
  const base = customBase(), course = record(); course.startTime = '08:00'; course.endTime = '09:30';
  const before = JSON.stringify(base), defaultBefore = JSON.stringify(defaultData());
  const content = JSON.stringify({ courses: [course] }), body = envelope(content);
  for (const decoded of [AiCourseCodec.decode(content, base), AiCourseCodec.decodeResponse(body, base),
    AiCourseCodec.decode(JSON.stringify(body), base)]) {
    assert.equal(decoded.courses.length, 1);
    assert.equal(decoded.courses[0].name, course.courseName);
    assert.deepEqual(JSON.parse(JSON.stringify(decoded.templates)), JSON.parse(JSON.stringify(base.templates)));
    assert.deepEqual(decoded.settings, base.settings);
    assert.deepEqual(decoded.exams, base.exams);
    assert.notEqual(decoded.templates, base.templates);
    assert.notEqual(decoded.templates[1].times, base.templates[1].times);
  }
  assert.equal(JSON.stringify(base), before);
  assert.equal(JSON.stringify(defaultData()), defaultBefore);
  assert.equal(defaultData().templates[0].times[0].start, '08:20');
});

test('wrong concrete clock times fail against the selected custom template without mutating the base', () => {
  const base = customBase(), before = JSON.stringify(base), course = record();
  course.startTime = '08:20'; course.endTime = '09:45';
  const content = JSON.stringify({ courses: [course] });
  assert.throws(() => AiCourseCodec.decode(content, base), /当前选定作息不一致/);
  assert.throws(() => AiCourseCodec.decodeResponse(envelope(content), base), /当前选定作息不一致/);
  assert.equal(JSON.stringify(base), before);
});

test('custom additional sections are accepted only within the validated selected template', () => {
  const base = customBase(), course = record();
  course.sections = { start: 13, end: 13 }; course.startTime = '22:00'; course.endTime = '22:40';
  assert.equal(AiCourseCodec.decode(JSON.stringify([course]), base).courses[0].endSection, 13);
  assert.throws(() => AiCourseCodec.decode(JSON.stringify([course])));
  course.sections.end = 14;
  assert.throws(() => AiCourseCodec.decode(JSON.stringify([course]), base));
});

test('invalid base templates, IDs and existing records are rejected before rebuilding AI courses', () => {
  const content = JSON.stringify([record()]);
  for (const mutate of [
    b => { b.settings.activeScheduleId = 99; },
    b => { b.templates[1].times[0].end = '07:00'; },
    b => { b.templates[1].times[1].index = 1; },
    b => { b.templates.push(b.templates[1]); },
    b => { b.courses[0].id = 0; },
    b => { b.exams[0].source = 'invalid'; }
  ]) {
    const base = customBase(); mutate(base); const before = JSON.stringify(base);
    assert.throws(() => AiCourseCodec.decode(content, base));
    assert.equal(JSON.stringify(base), before);
  }
});

test('validated custom section indices work even when the base stores times out of order', () => {
  const base = customBase(), before = JSON.stringify(base), course = record();
  base.templates[1].times.reverse(); course.startTime = '08:00'; course.endTime = '09:30';
  const submitted = JSON.stringify(base);
  const decoded = AiCourseCodec.decode(JSON.stringify([course]), base);
  assert.equal(decoded.templates[1].times[0].start, '08:00');
  assert.equal(JSON.stringify(base), submitted);
  assert.notEqual(submitted, before);
});

test('preserving Sunday-first base settings maps the Monday-first AI protocol to the correct columns', () => {
  const base = customBase(); base.settings.weekStartsOnSunday = true;
  const courses = [record(), { ...record(), dayIndex: 6 }];
  const decoded = AiCourseCodec.decode(JSON.stringify(courses), base);
  assert.equal(decoded.settings.weekStartsOnSunday, true);
  assert.deepEqual(decoded.courses.map(course => course.dayIndex), [1, 0]);
  assert.deepEqual(courses.map(course => course.dayIndex), [0, 6]);
});

test('declared totals and multiple course arrays cannot conceal partial results', () => {
  assert.equal(AiCourseCodec.decode(JSON.stringify({ courses: [record()], total: 1 })).courses.length, 1);
  assert.throws(() => AiCourseCodec.decode(JSON.stringify({ courses: [record()], total: 2 })));
  assert.throws(() => AiCourseCodec.decode(JSON.stringify({ courses: [record()], data: { courses: [record()] } })));
});

for (const document of ['', 'null', '{}', '[]', '{"courses":[]}', '{"courses":[', '{"courses":[{}],}',
  '这是结果：{"courses":[]}', '```json\n{"courses":[]}', '```json\n{}\n```\n```json\n{}\n```',
  '{"error":"无法识别"}', '{"choices":[{"message":{"content":"{}"}}]}']) {
  test(`rejects incomplete, empty or nonprotocol JSON ${JSON.stringify(document)}`, () => {
    assert.throws(() => AiCourseCodec.decode(document));
  });
}

test('backend failure, truncation and malformed content reject even syntactically valid course JSON', () => {
  const content = JSON.stringify({ courses: [record()] });
  for (const body of [
    { code: 0, data: { content } }, { code: 401, data: { content } }, { code: 1 },
    { code: 1, data: { courses: [record()] } }, envelope(null), envelope({ courses: [record()] }),
    envelope(content, { truncated: true }), envelope(content, { truncated: 'false' }),
    envelope(content, { truncated: null }), envelope(content, { finish_reason: 'length' })
  ]) { assert.throws(() => AiCourseCodec.decodeResponse(body)); }
});

test('input permits visible math text, cleaned table HTML and exactly 256 KiB, rejects empty and oversized', () => {
  AiCourseCodec.validateInput('星期一\t高等数学 1-2节 1-16周\n数学表达式：1 < 2，3 > 2');
  AiCourseCodec.validateInput('A'.repeat(256 * 1024));
  AiCourseCodec.validateInput('中'.repeat(87381));
  // 与 Android 同口径：AI 导入发送清理后的课表表格 HTML，不再只接受 innerText。
  AiCourseCodec.validateInput('<table class="qz-weeklyTable"><tr><td rowspan="2">课程</td></tr></table>');
  for (const text of ['', '  \n\t', 'A'.repeat(256 * 1024 + 1), '中'.repeat(87382)]) {
    assert.throws(() => AiCourseCodec.validateInput(text));
  }
  assert.throws(() => AiCourseCodec.validateInput('中'.repeat(87381) + 'A  '), /256 KiB/);
});

test('model output remains limited to 4 MB before JSON parsing', () => {
  assert.throws(() => AiCourseCodec.decode(' '.repeat(4000001)));
  assert.throws(() => AiCourseCodec.decode(JSON.stringify({ text: '中'.repeat(1400000) })));
});

test('external captured model output passes the actual codec (offline artifact check, not live provider)', {
  skip: process.env.YUNSHU_AI_OUTPUT ? false : 'YUNSHU_AI_OUTPUT not supplied; no real model output was checked'
}, () => {
  const text = fs.readFileSync(process.env.YUNSHU_AI_OUTPUT, 'utf8');
  const data = AiCourseCodec.decode(text);
  assert.ok(data.courses.length > 0);
  assert.deepEqual(SnapshotCodec.decode(JSON.stringify(data)), data);
  if (process.env.YUNSHU_AI_COURSE_COUNT) {
    assert.equal(data.courses.length, Number(process.env.YUNSHU_AI_COURSE_COUNT));
  }
});

test('server timetable/parseEduAi payload yields courses plus notices', () => {
  const course = record();
  const payload = { courses: [course], notices: [' 第9周 形势与政策 未注明星期节次 ', ''] };
  const data = AiCourseCodec.courses(payload.courses, defaultData());
  assert.equal(data.courses.length, 1);
  assert.deepEqual(AiCourseCodec.notices(payload), ['第9周 形势与政策 未注明星期节次']);
  // 无 notices 键或空数组都不应产生提示，也不能因此丢弃课程。
  assert.deepEqual(AiCourseCodec.notices({ courses: [course] }), []);
  assert.deepEqual(AiCourseCodec.notices({ courses: [course], notices: [] }), []);
});

test('malformed notices reject the batch instead of silently dropping a warning', () => {
  const course = record();
  for (const notices of [[1], [null], [{}], ['ok', 2], [['']]]) {
    assert.throws(() => AiCourseCodec.notices({ courses: [course], notices }), /提示格式无效/);
  }
});

test('notice text is bounded so one long line cannot flood the confirm dialog', () => {
  const long = '甲'.repeat(5000);
  const notices = AiCourseCodec.notices({ notices: [long] });
  assert.equal(notices.length, 1);
  assert.equal(notices[0].length, 300);
});

test('server batch validation bounds sections and weeks before import', () => {
  const sectioned = record();
  sectioned.sections = { start: 1, end: 40 };
  assert.throws(() => AiCourseCodec.courses([sectioned], defaultData()), /节次/);
  const beyond = record();
  beyond.weeks = [{ start: 1, end: 53 }];
  assert.throws(() => AiCourseCodec.courses([beyond], defaultData()), /周次/);
  const inverted = record();
  inverted.sections = { start: 5, end: 3 };
  assert.throws(() => AiCourseCodec.courses([inverted], defaultData()));
  // 已知行为（非本次改动）：周次在 1..52 内但超出本地 maxWeek 时，编码器会抬高
  // result.settings.maxWeek 以容纳该课程，因此客户端不在此处拒绝；学期总周数由
  // 服务端按请求下发的 maxWeek 先判，避免保存阶段才失败。
  const longer = record();
  longer.weeks = [{ start: 1, end: 30 }];
  assert.equal(AiCourseCodec.courses([longer], defaultData()).settings.maxWeek, 30);
});
