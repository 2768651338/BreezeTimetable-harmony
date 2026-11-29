// Actual pure business source; no network or storage API is substituted.
const assert = require('node:assert/strict');
const fs = require('node:fs');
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
const { SyncPolicy } = require('../entry/src/main/ets/services/SyncPolicy.ets');
const { Course, Exam, defaultData, cloneData } = require('../entry/src/main/ets/model/Models.ets');

function business() {
  const data = defaultData();
  const course = new Course();
  course.id = 1; course.name = '数学'; course.weeks = [1, 2, 3];
  data.courses = [course];
  const exam = new Exam();
  exam.id = 2; exam.source = 'edu'; exam.courseName = '数学考试';
  data.exams = [exam];
  data.settings.autoSyncEnabled = true;
  return data;
}

for (const [field, value] of [
  ['cloudUpdatedAt', 1793270000], ['themeMode', 'dark'], ['clockStyle', 'flip'],
  ['clockShowSeconds', false], ['reminderEnabled', true], ['reminderMinutes', 30], ['autoSyncEnabled', false]
]) {
  test(`business fingerprint ignores ${field}`, () => {
    const original = business(), changed = cloneData(original);
    changed.settings[field] = value;
    assert.equal(SyncPolicy.fingerprint(changed), SyncPolicy.fingerprint(original));
  });
}

const edits = [
  ['course title', d => { d.courses[0].name = '大学数学'; }],
  ['course weeks', d => { d.courses[0].weeks.push(4); }],
  ['course sections', d => { d.courses[0].endSection = 3; }],
  ['course weekday', d => { d.courses[0].dayIndex = 1; }],
  ['course teacher', d => { d.courses[0].teacher = '教师'; }],
  ['course remark', d => { d.courses[0].remark = '备注'; }],
  ['removing courses', d => { d.courses = []; }],
  ['exam course', d => { d.exams[0].courseName = '新增考试'; }],
  ['exam date', d => { d.exams[0].examDate = '2026-12-30'; }],
  ['removing exams', d => { d.exams = []; }],
  ['template start time', d => { d.templates[0].times[0].start = '08:00'; }],
  ['template name', d => { d.templates[0].name = '学校作息'; }],
  ['active template', d => { d.settings.activeScheduleId = 7; }],
  ['current week', d => { d.settings.currentWeek = 2; }],
  ['semester weeks', d => { d.settings.maxWeek = 24; }],
  ['semester date', d => { d.settings.startDate = '2026-09-01'; }],
  ['semester year', d => { d.settings.semesterYear = '2026-2027'; }],
  ['semester term', d => { d.settings.semesterTerm = 2; }],
  ['week starts Sunday', d => { d.settings.weekStartsOnSunday = true; }],
  ['time display', d => { d.settings.showTimeInfo = false; }],
  ['location display', d => { d.settings.showLocation = false; }],
  ['teacher display', d => { d.settings.showTeacher = false; }],
  ['remark display', d => { d.settings.showRemark = false; }],
  ['other-week display', d => { d.settings.showOtherWeek = true; }],
  ['background image', d => { d.settings.customBgImage = 'https://example.com/campus.png'; }],
  ['background opacity', d => { d.settings.backgroundOpacity = 40; }],
  ['grid spacing', d => { d.settings.gridSpacing = 8; }]
];
for (const [name, mutate] of edits) {
  test(`business fingerprint detects ${name}`, () => {
    const original = business(), changed = cloneData(original);
    mutate(changed);
    assert.notEqual(SyncPolicy.fingerprint(changed), SyncPolicy.fingerprint(original));
  });
}

test('fingerprinting is deterministic and leaves every caller-owned field untouched', () => {
  const data = business();
  data.settings.cloudUpdatedAt = 1793270000; data.settings.themeMode = 'dark';
  data.settings.reminderEnabled = true; data.settings.reminderMinutes = 30;
  const before = JSON.stringify(data);
  assert.equal(SyncPolicy.fingerprint(data), SyncPolicy.fingerprint(cloneData(data)));
  assert.equal(JSON.stringify(data), before);
});

test('an ignored UI edit cannot conceal a simultaneous real course edit', () => {
  const original = business(), changed = cloneData(original);
  changed.settings.themeMode = 'dark'; changed.settings.cloudUpdatedAt = 1793270000;
  changed.settings.clockStyle = 'flip'; changed.courses[0].weeks.push(52);
  assert.notEqual(SyncPolicy.fingerprint(changed), SyncPolicy.fingerprint(original));
});
