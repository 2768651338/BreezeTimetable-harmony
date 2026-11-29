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
const { defaultData } = require('../entry/src/main/ets/model/Models.ets');
const { SnapshotCodec } = require('../entry/src/main/ets/services/SnapshotCodec.ets');

test('old native backups receive appearance defaults without migration data loss', () => {
  const old = JSON.parse(JSON.stringify(defaultData()));
  for (const key of ['clockStyle', 'customBgImage', 'backgroundOpacity', 'gridSpacing']) { delete old.settings[key]; }
  const restored = SnapshotCodec.decode(JSON.stringify(old));
  assert.equal(restored.settings.clockStyle, 'digital');
  assert.equal(restored.settings.customBgImage, '');
  assert.equal(restored.settings.backgroundOpacity, 20);
  assert.equal(restored.settings.gridSpacing, 4);
});

test('Android export and native persistence keep appearance preferences', () => {
  const data = defaultData();
  data.settings.clockStyle = 'analog';
  data.settings.clockShowSeconds = false;
  data.settings.customBgImage = 'https://example.com/background.jpg';
  data.settings.backgroundOpacity = 35;
  data.settings.gridSpacing = 12;
  for (const text of [JSON.stringify(data), SnapshotCodec.encode(data)]) {
    const restored = SnapshotCodec.decode(text);
    for (const key of ['clockStyle', 'clockShowSeconds', 'customBgImage', 'backgroundOpacity', 'gridSpacing']) {
      assert.equal(restored.settings[key], data.settings[key]);
    }
  }
});

test('public sharing excludes background image while preserving local copy', () => {
  const data = defaultData();
  data.settings.customBgImage = 'https://example.com/private-background.jpg';
  const shared = JSON.parse(SnapshotCodec.encode(data, true));
  assert.equal(shared.customBgImage, '');
  assert.equal(data.settings.customBgImage, 'https://example.com/private-background.jpg');
});

for (const [key, value] of [['clockStyle', 'invalid'], ['gridSpacing', 21], ['gridSpacing', -1], ['backgroundOpacity', 0], ['backgroundOpacity', 46], ['customBgImage', 'x'.repeat(700001)], ['customBgImage', 'https://example.com/a\n.jpg']]) {
  test(`invalid appearance ${key} is rejected before storage`, () => {
    const data = defaultData();
    data.settings[key] = value;
    assert.throws(() => SnapshotCodec.decode(JSON.stringify(data)));
  });
}
