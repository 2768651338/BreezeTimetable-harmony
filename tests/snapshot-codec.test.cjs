// Runs the actual pure business source through DevEco's bundled TypeScript compiler.
// No network/device API is replaced. These are codec checks, not Harmony device E2E.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { test } = require('node:test');
const sdkHome = process.env.DEVECO_SDK_HOME || 'D:/Program Files/DevEco Studio/sdk';
const ts = require(path.join(sdkHome, 'default/openharmony/ets/build-tools/ets-loader/node_modules/typescript'));
require.extensions['.ets'] = (module, filename) => {
  const compiled = ts.transpileModule(fs.readFileSync(filename, 'utf8'), {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2021 }
  });
  module._compile(compiled.outputText, filename);
};
const { SnapshotCodec, SnapshotJson } = require('../entry/src/main/ets/services/SnapshotCodec.ets');
const { Course, Exam, ScheduleTemplate, defaultData } = require('../entry/src/main/ets/model/Models.ets');

function addCourse(data, start, end, weeks = [1, 2], name = '跨度校验课程') {
  const course = new Course();
  course.id = data.courses.length + 1;
  course.name = name;
  course.location = '教学楼';
  course.teacher = '教师';
  course.remark = '不公开的备注';
  course.startSection = start;
  course.endSection = end;
  course.weeks = weeks;
  data.courses.push(course);
  return course;
}

function courseKeys(data) {
  return data.courses.map(c => JSON.stringify([
    c.name, c.location, c.teacher, c.remark, c.dayIndex, c.startSection, c.endSection, c.weeks
  ])).sort();
}

function androidData() {
  const data = defaultData();
  addCourse(data, 1, 2);
  return JSON.parse(SnapshotCodec.encode(data));
}

test('native local validation retains every Settings field, courses, exams and templates', () => {
  const data = defaultData();
  Object.assign(data.settings, {
    currentWeek: 3, maxWeek: 52, startDate: '2026-09-01', semesterYear: '2026-2027',
    semesterTerm: 2, weekStartsOnSunday: true, showTimeInfo: false, showLocation: false,
    showTeacher: false, showRemark: false, showOtherWeek: true, themeMode: 'dark',
    cloudUpdatedAt: 1793270000, reminderEnabled: true, reminderMinutes: 30, clockShowSeconds: false
  });
  const alternate = new ScheduleTemplate();
  alternate.id = 7; alternate.name = '另一套作息'; alternate.isDefault = false;
  alternate.times = data.templates[0].times;
  data.templates.push(alternate);
  data.settings.activeScheduleId = 7;
  const course = addCourse(data, 1, 3, [1, 3, 52]);
  course.updatedAt = 1793270000000;
  const exam = new Exam();
  Object.assign(exam, {
    id: 30, source: 'edu', courseName: '课程考试', examDate: '2026-12-30',
    startTime: '09:00', endTime: '11:00', room: '教学楼', remark: '考试备注'
  });
  data.exams = [exam];
  assert.deepEqual(JSON.parse(JSON.stringify(SnapshotCodec.decode(JSON.stringify(data)))), JSON.parse(JSON.stringify(data)));
});

test('Android round trip retains adjacent names, exact duplicate overlaps and changing overlap multiplicity', () => {
  const data = defaultData();
  addCourse(data, 1, 2);
  addCourse(data, 3, 4);
  addCourse(data, 1, 2);
  addCourse(data, 2, 3, [2]);
  const before = JSON.stringify(data);
  const restored = SnapshotCodec.decode(SnapshotCodec.encode(data));
  assert.equal(restored.courses.length, 4);
  assert.deepEqual(courseKeys(restored), courseKeys(data));
  assert.equal(JSON.stringify(data), before);
});

test('week 52 and seven weekday positions survive export and import', () => {
  const data = defaultData();
  for (let day = 0; day < 7; day++) {
    addCourse(data, 1, 2, [1, 52], `星期${day}`).dayIndex = day;
  }
  const restored = SnapshotCodec.decode(SnapshotCodec.encode(data));
  assert.deepEqual(courseKeys(restored), courseKeys(data));
  assert.equal(restored.settings.maxWeek, 52);
});

test('hidden remarks do not leak through course overlaps or exam extensions', () => {
  const data = defaultData();
  addCourse(data, 1, 2);
  addCourse(data, 1, 2);
  const exam = new Exam();
  exam.id = 1; exam.source = 'edu'; exam.courseName = '考试'; exam.remark = '不公开的备注';
  data.exams = [exam];
  const text = SnapshotCodec.encode(data, true);
  assert.equal(text.includes('不公开的备注'), false);
  assert.equal(SnapshotCodec.decode(text).exams[0].remark, '');
  assert.equal(SnapshotCodec.decode(SnapshotCodec.encode(data)).exams[0].remark, '不公开的备注');
});

test('default empty course data exports and imports without inventing a course', () => {
  assert.equal(SnapshotCodec.decode(SnapshotCodec.encode(defaultData())).courses.length, 0);
});

test('legacy current-table format and absent templates use the real default schedule', () => {
  const root = androidData();
  delete root.allTimetables;
  delete root.scheduleList;
  const decoded = SnapshotCodec.decode(JSON.stringify(root));
  assert.equal(decoded.courses.length, 1);
  assert.deepEqual(decoded.courses[0].weeks, [1]);
  assert.deepEqual(decoded.templates, defaultData().templates);
});

test('legacy spans without native metadata retain continuous multiplicities', () => {
  const root = androidData();
  for (const rows of Object.values(root.allTimetables)) {
    for (const row of rows) {
      for (const cell of row) {
        if (cell) { delete cell.nativeStartSection; delete cell.nativeEndSection; }
      }
    }
  }
  assert.deepEqual(SnapshotCodec.decode(JSON.stringify(root)).courses[0].weeks, [1, 2]);
});

test('template string IDs are mapped, and active ID and zero-based sections are preserved', () => {
  const root = androidData();
  root.scheduleList[0].id = 'morning-and-afternoon';
  root.activeScheduleId = 'morning-and-afternoon';
  const decoded = SnapshotCodec.decode(JSON.stringify(root));
  assert.equal(decoded.settings.activeScheduleId, decoded.templates[0].id);
  assert.deepEqual(decoded.templates[0].times, defaultData().templates[0].times);
});

const invalidAndroid = [
  ['week 53', x => { x.allTimetables['53'] = x.allTimetables['1']; }],
  ['six weekday columns', x => { x.allTimetables['1'][0].pop(); }],
  ['nonobject overlap', x => { x.allTimetables['1'][0][0].overlaps = [7]; }],
  ['blank course name', x => { x.allTimetables['1'][0][0].name = ''; }],
  ['half native span', x => { delete x.allTimetables['1'][0][0].nativeEndSection; }],
  ['native span inconsistent with grid', x => { x.allTimetables['1'][0][0].nativeEndSection = 12; }],
  ['current table conflicting with allTimetables', x => { x.timetable[0][0].name = '不一致的课程'; }],
  ['current table with orphaned courses', x => { x.currentWeek = 3; }],
  ['duplicate template ID', x => { x.scheduleList.push(x.scheduleList[0]); }],
  ['noncontinuous template', x => { x.scheduleList[0].items[0].index = 1; }],
  ['reversed schedule time', x => { x.scheduleList[0].items[0].end = '00:00'; }],
  ['nonzero unsupported seconds', x => { x.scheduleList[0].items[0].start = '08:20:01'; }]
];
for (const [name, mutate] of invalidAndroid) {
  test(`rejects ${name} as a complete batch`, () => {
    const root = androidData(); mutate(root);
    assert.throws(() => SnapshotCodec.decode(JSON.stringify(root)));
  });
}

for (const weeks of [[], [0], [53], [1.5], ['1']]) {
  test(`rejects invalid native course weeks ${JSON.stringify(weeks)}`, () => {
    const data = defaultData(); addCourse(data, 1, 2, weeks);
    assert.throws(() => SnapshotCodec.decode(JSON.stringify(data)));
  });
}

test('invalid schema, date and native course range are rejected', () => {
  const data = defaultData();
  data.schemaVersion = 2;
  assert.throws(() => SnapshotCodec.decode(JSON.stringify(data)));
  data.schemaVersion = 1; data.settings.startDate = '2026-02-30';
  assert.throws(() => SnapshotCodec.decode(JSON.stringify(data)));
  data.settings.startDate = ''; addCourse(data, 4, 2);
  assert.throws(() => SnapshotCodec.decode(JSON.stringify(data)));
});

for (const id of [0, -1, 1.5, '1']) {
  test(`saved native course IDs reject ${JSON.stringify(id)}`, () => {
    const data = defaultData(); addCourse(data, 1, 2).id = id;
    assert.throws(() => SnapshotCodec.decode(JSON.stringify(data)));
  });
}

test('native saved course, exam and schedule IDs must each be unique', () => {
  const data = defaultData();
  addCourse(data, 1, 2); addCourse(data, 3, 4).id = 1;
  assert.throws(() => SnapshotCodec.decode(JSON.stringify(data)), /编号重复/);
  data.courses = [];
  const exam = new Exam(); exam.id = 1; exam.source = 'edu'; exam.courseName = '待定考试';
  data.exams = [exam, exam];
  assert.throws(() => SnapshotCodec.decode(JSON.stringify(data)), /编号重复/);
  data.exams = []; data.templates.push(data.templates[0]);
  assert.throws(() => SnapshotCodec.decode(JSON.stringify(data)), /编号重复/);
});

for (const [field, limit] of [['name', 200], ['location', 1000], ['teacher', 200], ['remark', 5000]]) {
  test(`native course ${field} uses model limit ${limit}`, () => {
    const data = defaultData(), course = addCourse(data, 1, 2);
    course[field] = '字'.repeat(limit);
    SnapshotCodec.decode(JSON.stringify(data));
    course[field] += '字';
    assert.throws(() => SnapshotCodec.decode(JSON.stringify(data)));
  });
}

test('local exams require complete dates and times; education exams may remain pending', () => {
  const data = defaultData(), exam = new Exam();
  exam.id = 1; exam.courseName = '考试'; data.exams = [exam];
  assert.throws(() => SnapshotCodec.decode(JSON.stringify(data)));
  exam.source = 'edu'; SnapshotCodec.decode(JSON.stringify(data));
  exam.source = 'unexpected'; assert.throws(() => SnapshotCodec.decode(JSON.stringify(data)));
  exam.source = 'local'; exam.examDate = '2026-12-30'; exam.startTime = '09:00'; exam.endTime = '11:00';
  SnapshotCodec.decode(JSON.stringify(data));
});

test('100 local exam limit excludes education exams', () => {
  const data = defaultData();
  for (let i = 1; i <= 201; i++) {
    const exam = new Exam();
    Object.assign(exam, {
      id: i, source: i <= 100 ? 'local' : 'edu', courseName: `考试${i}`,
      examDate: '2026-12-30', startTime: '09:00', endTime: '11:00'
    });
    data.exams.push(exam);
  }
  assert.equal(SnapshotCodec.decode(JSON.stringify(data)).exams.length, 201);
  data.exams[100].source = 'local';
  assert.throws(() => SnapshotCodec.decode(JSON.stringify(data)), /100/);
});

test('size counts UTF-8 bytes, including Chinese and Emoji, at the exact 4 MB boundary', () => {
  assert.equal(SnapshotJson.byteLength('中文😀'), Buffer.byteLength('中文😀'));
  SnapshotJson.checkSize(' '.repeat(4000000));
  assert.throws(() => SnapshotJson.checkSize(' '.repeat(4000001)));
  assert.throws(() => SnapshotCodec.decode(JSON.stringify({ text: '中'.repeat(1400000) })));
});

test('oversized grid expansion is refused before allocating its repeated course cells', () => {
  const data = defaultData();
  addCourse(data, 1, 12, Array.from({ length: 52 }, (_, i) => i + 1)).remark = '字'.repeat(3000);
  assert.throws(() => SnapshotCodec.encode(data), /4 MB/);
});

test('real historical Android cloud response retains every course through Harmony export', {
  skip: !process.env.YUNSHU_ANDROID_SNAPSHOT
}, () => {
  const response = JSON.parse(fs.readFileSync(process.env.YUNSHU_ANDROID_SNAPSHOT, 'utf8'));
  const payload = typeof response.data.data === 'string' ? response.data.data : JSON.stringify(response.data.data);
  const data = SnapshotCodec.decode(payload);
  const restored = SnapshotCodec.decode(SnapshotCodec.encode(data));
  assert.deepEqual(courseKeys(restored), courseKeys(data));
  assert.equal(restored.templates.length, data.templates.length);
});

test('current-week share retains all overlapping courses for that week without altering the source', () => {
  const data = defaultData();
  addCourse(data, 1, 2, [1, 3], '跨周课程');
  addCourse(data, 1, 2, [3], '同格重叠课程');
  addCourse(data, 4, 4, [2], '其它周课程');
  const before = JSON.stringify(data);
  const shared = SnapshotCodec.decode(SnapshotCodec.share(data, 3, true, true));
  assert.deepEqual(shared.courses.map(c => c.name).sort(), ['同格重叠课程', '跨周课程'].sort());
  assert.ok(shared.courses.every(c => c.weeks.length === 1 && c.weeks[0] === 3 && c.remark === ''));
  assert.equal(shared.settings.currentWeek, 3);
  assert.equal(shared.settings.maxWeek, data.settings.maxWeek);
  assert.equal(JSON.stringify(data), before);
});

test('full-term course share can retain remarks while excluding exams and personal background', () => {
  const data = defaultData();
  addCourse(data, 1, 2, [1, 3]);
  data.settings.customBgImage = 'content://media/external/images/media/42';
  const exam = new Exam();
  Object.assign(exam, { id: 1, courseName: '私人考试安排', examDate: '2026-12-30', startTime: '09:00', endTime: '10:00' });
  data.exams.push(exam);
  const shared = SnapshotCodec.decode(SnapshotCodec.share(data, 2, false, false));
  assert.deepEqual(courseKeys(shared), courseKeys(data));
  assert.equal(shared.exams.length, 0);
  assert.equal(shared.settings.customBgImage, '');
  const backup = SnapshotCodec.decode(SnapshotCodec.encode(data));
  assert.equal(backup.exams[0].courseName, exam.courseName);
  assert.equal(backup.settings.customBgImage, data.settings.customBgImage);
});

test('sharing an empty displayed week does not leak courses from other weeks', () => {
  const data = defaultData();
  addCourse(data, 1, 2, [1, 3]);
  const shared = SnapshotCodec.decode(SnapshotCodec.share(data, 2, true, true));
  assert.equal(shared.courses.length, 0);
  assert.equal(shared.settings.currentWeek, 2);
  assert.equal(data.courses.length, 1);
});

test('share rejects invalid displayed weeks without changing original data', () => {
  const data = defaultData();
  addCourse(data, 1, 2);
  const before = JSON.stringify(data);
  for (const week of [0, 21, 1.5, NaN]) {
    assert.throws(() => SnapshotCodec.share(data, week, true, true));
    assert.equal(JSON.stringify(data), before);
  }
});
