const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const ts = require(process.env.YUNSHU_TYPESCRIPT || 'D:/Program Files/DevEco Studio/sdk/default/openharmony/ets/build-tools/ets-loader/node_modules/typescript');

// Compile the actual pure ArkTS modules in memory. No platform APIs are replaced.
require.extensions['.ets'] = (module, filename) => {
  const source = fs.readFileSync(filename, 'utf8');
  const compiled = ts.transpileModule(source, {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2021 },
    fileName: filename
  });
  module._compile(compiled.outputText, filename);
};

const models = require('../entry/src/main/ets/model/Models.ets');
const { SnapshotCodec } = require('../entry/src/main/ets/services/SnapshotCodec.ets');

function course(id, start, end, weeks, name = '课程') {
  const value = new models.Course();
  value.id = id;
  value.name = name;
  value.startSection = start;
  value.endSection = end;
  value.weeks = weeks;
  return value;
}

function summary(data) {
  return data.courses.map(c => [c.name, c.dayIndex, c.startSection, c.endSection, c.weeks.join(','), c.location, c.teacher, c.remark].join('|')).sort();
}

test('default schedule matches the Android twelve sections and contains no sample courses', () => {
  const data = models.defaultData();
  assert.equal(data.templates[0].times.length, 12);
  assert.equal(data.templates[0].times[0].start, '08:20');
  assert.equal(data.templates[0].times[11].end, '21:40');
  assert.deepEqual(data.courses, []);
  assert.deepEqual(SnapshotCodec.decode(JSON.stringify(data)), data);
});

test('week computation respects calendar week anchor and semester bounds', () => {
  const settings = new models.Settings();
  settings.startDate = '2026-09-02';
  assert.equal(models.currentWeek(settings, new Date(2026, 7, 30)), 1);
  assert.equal(models.currentWeek(settings, new Date(2026, 8, 6)), 1);
  assert.equal(models.currentWeek(settings, new Date(2026, 8, 7)), 2);
  assert.equal(models.currentWeek(settings, new Date(2028, 0, 1)), 20);
  assert.equal(models.dateText(models.weekDates(settings, 1)[0]), '2026-08-31');
  settings.weekStartsOnSunday = true;
  assert.equal(models.currentWeek(settings, new Date(2026, 8, 6)), 2);
  assert.equal(models.dateText(models.weekDates(settings, 1)[0]), '2026-08-30');
});

test('manual teaching week changes visible dates by exactly seven calendar days', () => {
  const settings = new models.Settings();
  settings.currentWeek = 9;
  const current = models.weekDates(settings, 9)[0];
  const next = models.weekDates(settings, 10)[0];
  current.setDate(current.getDate() + 7);
  assert.equal(models.dateText(next), models.dateText(current));
});

test('course validation rejects missing weeks, invalid slots and excessive text', () => {
  const settings = new models.Settings();
  const value = course(1, 1, 2, [1, 3]);
  assert.doesNotThrow(() => models.validateCourse(value, settings, 12));
  value.weeks = [];
  assert.throws(() => models.validateCourse(value, settings, 12));
  value.weeks = [21];
  assert.throws(() => models.validateCourse(value, settings, 12));
  value.weeks = [1];
  value.endSection = 13;
  assert.throws(() => models.validateCourse(value, settings, 12));
  value.endSection = 2;
  value.name = 'x'.repeat(201);
  assert.throws(() => models.validateCourse(value, settings, 12));
});

test('conflicts require common day, common week and intersecting inclusive slots', () => {
  const a = course(1, 1, 2, [1, 3]);
  const b = course(2, 2, 3, [3]);
  const c = course(3, 1, 2, [2]);
  const d = course(4, 3, 4, [3]);
  assert.deepEqual(models.conflicts(a, [a, b, c, d]).map(c => c.id), [2]);
  b.dayIndex = 1;
  assert.deepEqual(models.conflicts(a, [b]), []);
});

test('Android JSON round trip preserves adjacent names, overlaps, repeated names and weeks', () => {
  const data = models.defaultData();
  data.settings.startDate = '2026-09-01';
  data.courses = [course(1, 1, 2, [1, 3, 20]), course(2, 3, 4, [1, 3, 20]), course(3, 2, 3, [1, 3]), course(4, 1, 2, [1, 3, 20])];
  data.courses[2].location = 'A101';
  data.courses[2].teacher = '教师';
  data.courses[2].remark = '请带教材';
  const encoded = SnapshotCodec.encode(data);
  const json = JSON.parse(encoded);
  assert.equal(json.scheduleList[0].items[0].index, 0);
  assert.equal(json.allTimetables['1'][1][0].overlaps.length, 2);
  const decoded = SnapshotCodec.decode(encoded);
  assert.deepEqual(summary(decoded), summary(data));
  assert.equal(decoded.settings.startDate, data.settings.startDate);
});

test('sharing excludes remarks and preserves every course block', () => {
  const data = models.defaultData();
  data.courses = [course(1, 1, 2, [1])];
  data.courses[0].remark = 'private remark';
  const text = SnapshotCodec.encode(data, true);
  assert.equal(text.includes('private remark'), false);
  assert.equal(SnapshotCodec.decode(text).courses.length, 1);
});

test('native persistence preserves theme, cloud version, reminders and clock preferences', () => {
  const data = models.defaultData();
  data.settings.themeMode = 'dark';
  data.settings.cloudUpdatedAt = 1793278375;
  data.settings.reminderEnabled = true;
  data.settings.reminderMinutes = 10;
  data.settings.clockShowSeconds = false;
  assert.deepEqual(SnapshotCodec.decode(JSON.stringify(data)).settings, data.settings);
});

test('malformed backups fail before any caller-owned data is mutated', () => {
  const data = models.defaultData();
  data.courses = [course(1, 1, 2, [1])];
  const before = JSON.stringify(data);
  const invalidNative = JSON.parse(before);
  invalidNative.courses[0].weeks = [0];
  assert.throws(() => SnapshotCodec.decode(JSON.stringify(invalidNative)));
  const invalidGrid = JSON.parse(SnapshotCodec.encode(data));
  invalidGrid.allTimetables['1'][0] = [null];
  assert.throws(() => SnapshotCodec.decode(JSON.stringify(invalidGrid)));
  assert.throws(() => SnapshotCodec.decode('{ broken json'));
  assert.throws(() => SnapshotCodec.decode(' '.repeat(4000001)));
  assert.equal(JSON.stringify(data), before);
});

test('invalid date and exam time boundaries are rejected', () => {
  assert.throws(() => models.localDate('2026-02-29'));
  assert.throws(() => models.localDate('2026-13-01'));
  assert.equal(models.dateText(models.localDate('2024-02-29')), '2024-02-29');
  const exam = new models.Exam();
  exam.courseName = '期末考试';
  exam.examDate = '2026-12-01';
  exam.startTime = '09:00';
  exam.endTime = '11:00';
  assert.doesNotThrow(() => models.validateExam(exam));
  exam.endTime = '09:00';
  assert.throws(() => models.validateExam(exam));
  exam.endTime = '25:00';
  assert.throws(() => models.validateExam(exam));
});

test('exam merge gives imported rows unique IDs, preserves local exams and replaces education rows', () => {
  const local = new models.Exam();
  local.id = 1;
  local.courseName = '本地考试';
  const remote = new models.Exam();
  remote.id = 1;
  remote.source = 'edu';
  remote.courseName = '教务考试';
  const merged = models.mergeExams([local], [remote]);
  assert.equal(merged.length, 2);
  assert.equal(new Set(merged.map(e => e.id)).size, 2);
  assert.equal(models.mergeExams(merged, [remote]).length, 2);
  assert.deepEqual(models.mergeExams(merged, [], true).map(e => e.courseName), ['本地考试']);
  const hundred = Array.from({ length: 100 }, (_, i) => {
    const exam = new models.Exam();
    exam.id = i + 1;
    exam.courseName = '考试' + i;
    return exam;
  });
  assert.throws(() => models.mergeExams(hundred, [local]));
});
