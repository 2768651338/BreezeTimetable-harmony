const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const test = require('node:test');
const ts = require(process.env.YUNSHU_TYPESCRIPT || 'D:/Program Files/DevEco Studio/sdk/default/openharmony/ets/build-tools/ets-loader/node_modules/typescript');

// 内存里编译真实的 ArkTS 模块；不替换任何平台 API（TimetableLayout 是纯函数模块）。
require.extensions['.ets'] = (module, filename) => {
  const source = fs.readFileSync(filename, 'utf8');
  const compiled = ts.transpileModule(source, {
    compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2021 },
    fileName: filename
  });
  module._compile(compiled.outputText, filename);
};

const layout = require('../entry/src/main/ets/utils/TimetableLayout.ets');
const { breakpointOf, TimetableBreakpoint, TimetableMetrics, overlapLanes } = layout;

test('断点按宽度单调切换，边界值归属下一档', () => {
  assert.equal(breakpointOf(320), TimetableBreakpoint.COMPACT);
  assert.equal(breakpointOf(359.9), TimetableBreakpoint.COMPACT);
  assert.equal(breakpointOf(360), TimetableBreakpoint.REGULAR);
  assert.equal(breakpointOf(599.9), TimetableBreakpoint.REGULAR);
  assert.equal(breakpointOf(600), TimetableBreakpoint.WIDE);
  assert.equal(breakpointOf(839.9), TimetableBreakpoint.WIDE);
  assert.equal(breakpointOf(840), TimetableBreakpoint.EXPANDED);
  assert.equal(breakpointOf(1024), TimetableBreakpoint.EXPANDED);
});

test('非法宽度回落到紧凑档而不是抛错', () => {
  assert.equal(breakpointOf(Number.NaN), TimetableBreakpoint.COMPACT);
  assert.equal(breakpointOf(0), TimetableBreakpoint.COMPACT);
  assert.equal(breakpointOf(-100), TimetableBreakpoint.COMPACT);
});

test('轴宽与留白随断点单调不减，且留白小于轴宽', () => {
  const order = [
    TimetableBreakpoint.COMPACT,
    TimetableBreakpoint.REGULAR,
    TimetableBreakpoint.WIDE,
    TimetableBreakpoint.EXPANDED
  ];
  for (let i = 1; i < order.length; i += 1) {
    assert.ok(TimetableMetrics.axisWidth(order[i]) >= TimetableMetrics.axisWidth(order[i - 1]));
    assert.ok(
      TimetableMetrics.horizontalPadding(order[i]) >=
        TimetableMetrics.horizontalPadding(order[i - 1])
    );
  }
  for (const bp of order) {
    assert.ok(TimetableMetrics.horizontalPadding(bp) < TimetableMetrics.axisWidth(bp));
    assert.ok(TimetableMetrics.minRowHeight(bp) >= 40);
  }
});

test('紧凑档不显示开始时间，其余档显示', () => {
  assert.equal(TimetableMetrics.showStartTime(TimetableBreakpoint.COMPACT), false);
  assert.equal(TimetableMetrics.showStartTime(TimetableBreakpoint.REGULAR), true);
  assert.equal(TimetableMetrics.showStartTime(TimetableBreakpoint.WIDE), true);
  assert.equal(TimetableMetrics.showStartTime(TimetableBreakpoint.EXPANDED), true);
});

test('互不重叠的课程不产生车道，整列渲染', () => {
  const lanes = overlapLanes([1, 3, 5, 7], [2, 4, 6, 8], [10, 11, 12, 13]);
  assert.equal(lanes.size, 0);
});

test('单门课程不产生车道', () => {
  const lanes = overlapLanes([1], [3], [10]);
  assert.equal(lanes.size, 0);
});

test('两门课叠在同一节次时各占一条车道', () => {
  const lanes = overlapLanes([2, 2], [3, 4], [10, 11]);
  assert.deepEqual(lanes.get(10), { lane: 0, lanes: 2 });
  assert.deepEqual(lanes.get(11), { lane: 1, lanes: 2 });
});

test('三重叠部分相交时按结束节次贪心复用车道', () => {
  // A 1-2, B 2-3, C 2-2：三者两两在 2 节相交，必须三条车道。
  const lanes = overlapLanes([1, 2, 2], [2, 3, 2], [10, 11, 12]);
  assert.deepEqual(lanes.get(10), { lane: 0, lanes: 3 });
  assert.deepEqual(lanes.get(12), { lane: 1, lanes: 3 });
  assert.deepEqual(lanes.get(11), { lane: 2, lanes: 3 });
});

test('后一门课可以复用已结束的车道', () => {
  // A 1-2、B 2-3 相交占两车道；C 3-4 与 B 在 3 节相交，但与 A 不重叠，可复用 A 的车道。
  const lanes = overlapLanes([1, 2, 3], [2, 3, 4], [10, 11, 12]);
  assert.deepEqual(lanes.get(10), { lane: 0, lanes: 2 });
  assert.deepEqual(lanes.get(11), { lane: 1, lanes: 2 });
  assert.deepEqual(lanes.get(12), { lane: 0, lanes: 2 });
});

test('两簇互相独立的课程分别计算车道宽度', () => {
  // 1-4 与 2-3 重叠；6-7 与 6-8 重叠。两簇各 2 车道，互不影响。
  const lanes = overlapLanes([1, 2, 6, 6], [4, 3, 7, 8], [10, 11, 12, 13]);
  assert.deepEqual(lanes.get(10), { lane: 0, lanes: 2 });
  assert.deepEqual(lanes.get(11), { lane: 1, lanes: 2 });
  assert.deepEqual(lanes.get(12), { lane: 0, lanes: 2 });
  assert.deepEqual(lanes.get(13), { lane: 1, lanes: 2 });
});

test('车道编号始终落在这条车道数范围内', () => {
  const starts = [1, 1, 1, 2, 3, 4, 5, 5, 6];
  const ends = [2, 3, 4, 3, 4, 5, 6, 7, 8];
  const ids = [1, 2, 3, 4, 5, 6, 7, 8, 9];
  const lanes = overlapLanes(starts, ends, ids);
  for (const [id, info] of lanes) {
    assert.ok(info.lane >= 0, `course ${id} lane >= 0`);
    assert.ok(info.lane < info.lanes, `course ${id} lane < lanes`);
    assert.ok(info.lanes >= 2, `course ${id} participates in a cluster`);
  }
});
