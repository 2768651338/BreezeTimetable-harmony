const assert = require('node:assert/strict');
const fs = require('node:fs');
const test = require('node:test');
const ts = require(process.env.YUNSHU_TYPESCRIPT || 'D:/Program Files/DevEco Studio/sdk/default/openharmony/ets/build-tools/ets-loader/node_modules/typescript');

// Exercise the actual pure production modules, without replacing platform APIs.
require.extensions['.ets'] = (module, filename) => {
  const compiled = ts.transpileModule(fs.readFileSync(filename, 'utf8'), {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2021 }, fileName: filename
  });
  module._compile(compiled.outputText, filename);
};
const { Exam, SectionTime } = require('../entry/src/main/ets/model/Models.ets');
const { examSection, upcomingExamCount } = require('../entry/src/main/ets/services/ExamSchedule.ets');

function exam(date, start = '08:20') {
  const value = new Exam(); value.examDate = date; value.startTime = start; return value;
}

test('exam grid anchors to the containing section, preserving gap/end fallback semantics', () => {
  const first = new SectionTime(); first.index = 1; first.start = '08:20'; first.end = '09:00';
  const second = new SectionTime(); second.index = 2; second.start = '09:05'; second.end = '09:45';
  const times = [first, second];
  assert.equal(examSection(exam('2026-10-31', '09:05'), times), 2);
  assert.equal(examSection(exam('2026-10-31', '09:44'), times), 2);
  assert.equal(examSection(exam('2026-10-31', '09:45'), times), 1);
  assert.equal(examSection(exam('2026-10-31', '09:02'), times), 1);
  assert.equal(examSection(exam('2026-10-31', '25:00'), times), 1);
  assert.equal(examSection(exam('2026-10-31'), []), 1);
});

test('thirty-day date count includes today and day30, excludes yesterday, day31 and malformed dates', () => {
  const now = new Date(2026, 9, 31, 23, 59).getTime();
  const values = [exam('2026-10-30'), exam('2026-10-31'), exam('2026-11-01'), exam('2026-11-30'),
    exam('2026-12-01'), exam('2026-11-31'), exam(''), exam('not-a-date')];
  assert.equal(upcomingExamCount(values, now), 3);
});

test('month and leap-day boundaries use calendar dates without dropping same-day ended exams', () => {
  assert.equal(upcomingExamCount([exam('2028-02-28'), exam('2028-02-29'), exam('2028-03-30'), exam('2028-03-31')],
    new Date(2028, 1, 29, 23, 59).getTime()), 2);
  const sameDay = exam('2026-12-01', '00:00'); sameDay.endTime = '00:01';
  assert.equal(upcomingExamCount([sameDay], new Date(2026, 11, 1, 23, 59).getTime()), 1);
});
