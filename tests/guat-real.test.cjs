// Real captured school data only. No generated timetable, network replacement or login bypass.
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
const { EduCourseCodec } = require('../entry/src/main/ets/services/EduCourseCodec.ets');
const { EDU_SCHOOLS } = require('../entry/src/main/ets/services/EduSchools.ets');
const { SnapshotCodec } = require('../entry/src/main/ets/services/SnapshotCodec.ets');

const captured = process.env.GUAT_REAL_RESULT;
const baseline = process.env.HARMONY_REAL_BASELINE;
const enabled = Boolean(captured && baseline && fs.existsSync(captured) && fs.existsSync(baseline));
const unavailable = enabled ? false : 'Set GUAT_REAL_RESULT and HARMONY_REAL_BASELINE to actual captured artifacts';

function wireFields(record) {
  return {
    name: record.courseName, teacher: record.teacher, location: record.location,
    day: record.dayIndex, start: record.sections.start, end: record.sections.end,
    weeks: [...new Set(record.weeks.flatMap(range =>
      Array.from({ length: range.end - range.start + 1 }, (_, index) => range.start + index)))].sort((a, b) => a - b)
  };
}

function nativeFields(course, sunday) {
  return {
    name: course.name, teacher: course.teacher, location: course.location,
    day: (course.dayIndex + (sunday ? 6 : 0)) % 7,
    start: course.startSection, end: course.endSection, weeks: course.weeks
  };
}

function occurrences(data) {
  return data.courses.flatMap(course => course.weeks.flatMap(week =>
    Array.from({ length: course.endSection - course.startSection + 1 }, (_, index) => JSON.stringify({
      name: course.name, teacher: course.teacher, room: course.location,
      day: (course.dayIndex + (data.settings.weekStartsOnSunday ? 6 : 0)) % 7,
      week, section: course.startSection + index, start: course.startSection, end: course.endSection
    })))).sort();
}

test('real GUAT page fields and notices survive native validation in both week-start preferences', { skip: unavailable }, () => {
  const text = fs.readFileSync(captured, 'utf8');
  const source = JSON.parse(text);
  assert.equal(source.courses.length, 49);
  assert.equal(source.notices.length, 2);
  for (const sunday of [false, true]) {
    const base = SnapshotCodec.decode(fs.readFileSync(baseline, 'utf8'));
    // This is the normal app preference, applied to real course records, not a synthetic timetable.
    base.settings.weekStartsOnSunday = sunday;
    const before = JSON.stringify(base);
    const result = EduCourseCodec.collectedPage(text, base);
    assert.deepEqual(result.data.courses.map(course => nativeFields(course, sunday)), source.courses.map(wireFields));
    assert.deepEqual(result.notices, source.notices);
    assert.deepEqual(result.data.templates, base.templates);
    assert.deepEqual(result.data.exams, base.exams);
    assert.equal(result.data.settings.startDate, base.settings.startDate);
    assert.equal(result.data.settings.semesterYear, base.settings.semesterYear);
    assert.equal(result.data.settings.semesterTerm, base.settings.semesterTerm);
    assert.equal(JSON.stringify(base), before);
    assert.deepEqual(occurrences(SnapshotCodec.decode(SnapshotCodec.encode(result.data))), occurrences(result.data));
  }
});

test('both school routes accept their real HTTPS hostnames and reject domain lookalikes', () => {
  const original = EDU_SCHOOLS.find(school => school.id === 'gxstnu');
  const guat = EDU_SCHOOLS.find(school => school.id === 'guat');
  assert.ok(original.allowsHost(new URL(original.entryUrl).hostname));
  assert.ok(guat.allowsHost(new URL(guat.entryUrl).hostname));
  assert.ok(guat.allowsHost('webvpn.guat.edu.cn'));
  assert.ok(guat.allowsHost('bcs.guat.edu.cn'));
  assert.equal(guat.allowsHost('guat.edu.cn.example.com'), false);
  assert.equal(guat.allowsHost('evilguat.edu.cn'), false);
  assert.equal(original.allowsHost('webvpn.guat.edu.cn'), false);
  assert.equal(guat.allowsHost('jw.gxstnu.edu.cn'), false);
});

const originalResult = process.env.GXSTNU_REAL_RESULT;
test('the shared course validator preserves the original school actual response', {
  skip: !(enabled && originalResult && fs.existsSync(originalResult)) && 'Set GXSTNU_REAL_RESULT to the actual response'
}, () => {
  const source = JSON.parse(fs.readFileSync(originalResult, 'utf8'));
  assert.equal(source.code, 1);
  const base = SnapshotCodec.decode(fs.readFileSync(baseline, 'utf8'));
  const before = JSON.stringify(base);
  const result = EduCourseCodec.courses(source.data.courses, base);
  assert.deepEqual(result.courses.map(course => nativeFields(course, base.settings.weekStartsOnSunday)), source.data.courses.map(wireFields));
  assert.deepEqual(result.templates, base.templates);
  assert.deepEqual(result.exams, base.exams);
  assert.equal(JSON.stringify(base), before);
});
