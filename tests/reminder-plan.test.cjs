const assert = require('node:assert/strict');
const fs = require('node:fs');
const test = require('node:test');
const ts = require(process.env.YUNSHU_TYPESCRIPT || 'D:/Program Files/DevEco Studio/sdk/default/openharmony/ets/build-tools/ets-loader/node_modules/typescript');
require.extensions['.ets'] = (module, filename) => {
  const compiled = ts.transpileModule(fs.readFileSync(filename, 'utf8'), {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2021 }, fileName: filename
  });
  module._compile(compiled.outputText, filename);
};
const { defaultData, Course } = require('../entry/src/main/ets/model/Models.ets');
const { SnapshotCodec } = require('../entry/src/main/ets/services/SnapshotCodec.ets');
const { buildReminderPlan, registeredSummaryDates } = require('../entry/src/main/ets/services/ReminderPlan.ets');
const at = (day, hour, minute = 0) => new Date(2026, 9, day, hour, minute).getTime();
function occurrence(id, day, hour, name = `课程${id}`) {
  const course = new Course(); course.id = id; course.name = name; course.location = '第一教学楼';
  return { course, startTime: at(day, hour), endTime: at(day, hour + 1), startText: `${hour.toString().padStart(2, '0')}:00`, endText: `${(hour + 1).toString().padStart(2, '0')}:00` };
}

test('course lead time and default manual dismissal preserve every overlapping course', () => {
  const data = defaultData(); data.settings.reminderEnabled = true;
  const plan = buildReminderPlan(data, [occurrence(2, 31, 8), occurrence(1, 31, 8)], at(30, 20));
  assert.equal(plan.length, 2); assert.deepEqual(plan.map(item => item.trigger), [at(31, 7, 45), at(31, 7, 45)]);
  assert(plan.every(item => item.expiresAt === 0)); assert.notEqual(plan[0].key, plan[1].key);
});

test('automatic dismissal follows the reminded start, with a readable one-minute zero-lead notification', () => {
  const data = defaultData(); data.settings.reminderEnabled = true; data.settings.reminderUntilStart = true;
  const lesson = occurrence(1, 31, 8);
  const before = buildReminderPlan(data, [lesson], at(30, 20))[0]; assert.equal(before.expiresAt, lesson.startTime);
  data.settings.reminderMinutes = 0;
  const onTime = buildReminderPlan(data, [lesson], at(30, 20))[0]; assert.equal(onTime.trigger, lesson.startTime); assert.equal(onTime.expiresAt, at(31, 8, 1));
  assert.notEqual(before.key, onTime.key);
});

test('summary works independently at previous local day 21:00, including month rollover and full overlap count', () => {
  const data = defaultData(); data.settings.nextDaySummaryEnabled = true;
  const tomorrow = [occurrence(2, 32, 10), occurrence(1, 32, 8), occurrence(3, 32, 8)];
  const plan = buildReminderPlan(data, tomorrow, at(31, 20));
  assert.equal(plan.length, 1); assert.equal(plan[0].kind, 'summary'); assert.equal(plan[0].trigger, at(31, 21));
  assert.equal(plan[0].title, '明天有 3 节课'); assert.match(plan[0].content, /^08:00.*课程1.*\n08:00.*课程3.*\n10:00.*课程2/s);
  assert.equal(plan[0].expiresAt, 0);
});

test('empty days stay empty and an unregistered due evening catches up without replaying past course reminders', () => {
  const data = defaultData(); data.settings.nextDaySummaryEnabled = true; data.settings.reminderEnabled = true;
  assert.deepEqual(buildReminderPlan(data, [], at(30, 20)), []);
  const plan = buildReminderPlan(data, [occurrence(1, 31, 8), occurrence(2, 33, 8)], at(30, 21));
  assert.equal(plan.filter(item => item.kind === 'summary').length, 2);
  assert.equal(plan.filter(item => item.kind === 'summary')[1].trigger, at(32, 21));
  assert(plan.every(item => item.trigger > at(30, 21)));
});

test('late summary registration uses the same daily identity and suppresses repeats after a native accepted receipt', () => {
  const data = defaultData(); data.settings.nextDaySummaryEnabled = true;
  const lessons = [occurrence(1, 31, 8)];
  const before = buildReminderPlan(data, lessons, at(30, 20))[0];
  const late = buildReminderPlan(data, lessons, at(30, 22) + 321)[0];
  assert.equal(late.key, before.key); assert.equal(late.summaryDate, '2026-10-31');
  assert.equal(late.trigger, at(30, 22) + 2000);
  assert.deepEqual(buildReminderPlan(data, lessons, at(30, 22), ['2026-10-31']), []);
  assert.deepEqual(buildReminderPlan(data, lessons, at(31, 0)), []);
  assert.deepEqual(buildReminderPlan(data, lessons, at(31, 0) - 500), []);
  // A previous day's receipt cannot suppress tomorrow's actual overview.
  assert.equal(buildReminderPlan(data, lessons, at(30, 22), ['2026-10-30']).length, 1);
});

test('due accepted receipts survive native expiry while canceled future registrations never suppress later catch-up', () => {
  const future = { trigger: at(30, 21), summaryDate: '2026-10-31' };
  assert.deepEqual(registeredSummaryDates([], [future], at(30, 20)), []);
  const due = registeredSummaryDates([], [future], at(30, 21));
  assert.deepEqual(due, ['2026-10-31']);
  assert.deepEqual(registeredSummaryDates(due, [], at(30, 22)), due);
  assert.deepEqual(registeredSummaryDates([], [], at(30, 22)), []);
  assert.deepEqual(registeredSummaryDates(['2026-10-01', '2026-10-22'], [], at(30, 22)), ['2026-10-22']);
  assert.deepEqual(registeredSummaryDates(due, [future, future, { trigger: 0, summaryDate: '' }], at(30, 22)), due);
});

test('malformed registration history stops before a repeat reminder can be planned', () => {
  assert.throws(() => registeredSummaryDates(['2026-02-30'], [], at(30, 22)));
  assert.throws(() => registeredSummaryDates([], [{ trigger: NaN, summaryDate: '2026-10-31' }], at(30, 22)), /登记记录损坏/);
  assert.throws(() => registeredSummaryDates([], [], NaN), /系统时间无效/);
});

test('mixed plans are chronological so native capacity does not push tomorrow summaries behind an entire term', () => {
  const data = defaultData(); data.settings.reminderEnabled = true; data.settings.nextDaySummaryEnabled = true;
  const plan = buildReminderPlan(data, [occurrence(1, 31, 8), occurrence(2, 32, 8)], at(30, 20));
  assert.deepEqual(plan.map(item => item.kind), ['summary', 'course', 'summary', 'course']);
  assert.deepEqual(plan.map(item => item.trigger), [at(30, 21), at(31, 7, 45), at(31, 21), at(32, 7, 45)]);
});

test('bounded notification reports undisplayed courses and changes its identity when later course details change', () => {
  const data = defaultData(); data.settings.nextDaySummaryEnabled = true;
  const lessons = Array.from({ length: 8 }, (_, index) => occurrence(index + 1, 31, 8, '😀'.repeat(100)));
  const original = buildReminderPlan(data, lessons, at(30, 20))[0];
  assert.equal(original.title, '明天有 8 节课'); assert.match(original.content, /另有 3 节/);
  assert.equal(original.content.split('\n').length, 6); assert(!/[\uD800-\uDBFF](?![\uDC00-\uDFFF])/.test(original.content));
  lessons[7].course.location = '真实教室变更';
  assert.notEqual(buildReminderPlan(data, lessons, at(30, 20))[0].key, original.key);
});

test('native old snapshots default both new options off and reject malformed flags before import', () => {
  const data = defaultData(); const old = JSON.parse(JSON.stringify(data));
  delete old.settings.reminderUntilStart; delete old.settings.nextDaySummaryEnabled;
  const migrated = SnapshotCodec.decode(JSON.stringify(old));
  assert.equal(migrated.settings.reminderUntilStart, false); assert.equal(migrated.settings.nextDaySummaryEnabled, false);
  data.settings.reminderUntilStart = true; data.settings.nextDaySummaryEnabled = true;
  assert.deepEqual(SnapshotCodec.decode(JSON.stringify(data)).settings, data.settings);
  old.settings.nextDaySummaryEnabled = 'true'; assert.throws(() => SnapshotCodec.decode(JSON.stringify(old)), /布尔/);
});

test('invalid time and lead configurations never produce a publishable plan', () => {
  const data = defaultData(); data.settings.reminderEnabled = true;
  assert.throws(() => buildReminderPlan(data, [], NaN), /时间/);
  for (const value of [-1, 1441, 0.5]) { data.settings.reminderMinutes = value; assert.throws(() => buildReminderPlan(data, [], at(30, 20)), /0–1440/); }
});
