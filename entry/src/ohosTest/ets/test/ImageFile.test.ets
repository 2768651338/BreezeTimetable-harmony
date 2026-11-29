import { abilityDelegatorRegistry, MatchPattern, ON } from '@kit.TestKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { describe, it } from '@ohos/hypium';
import { LocalOnlyUi } from './LocalOnlyUi';

export default function imageFileTest(): void {
  describe('YunshuImageFile', (): void => {
    it('observe_actual_png_export_and_native_save_surface', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi();
      const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      await ui.launch();
      await ui.tab(3);
      await ui.tap(ON.text('导入、备份与分享', MatchPattern.STARTS_WITH), 'open actual file export page');
      await ui.tap(ON.text('导出完整课表图片', MatchPattern.STARTS_WITH), 'render and encode the actual saved timetable');
      await ui.required(ON.type('TextInput').text('课表-第', MatchPattern.STARTS_WITH), 'actual PNG filename in the native document save extension');
      await ui.required(ON.text('将文件保存至', MatchPattern.STARTS_WITH), 'actual native save directory heading');
      if (!await ui.driver.waitForIdle(1000, 15000)) { throw new Error('PNG export surface did not become idle'); }
      const path = `${delegator.getAppContext().filesDir}/e2e-${ui.run}-png-save-surface.png`;
      if (!await ui.driver.screenCap(path)) { throw new Error('Actual PNG export surface capture failed'); }
      await delegator.print(`[E2E_IMAGE_SCREENSHOT] ${JSON.stringify({ path: path })}`);
      for (const type of ['Image', 'Button', 'TextInput']) {
        const nodes = await ui.driver.findComponents(ON.type(type));
        if (!nodes) { continue; }
        for (const node of nodes) {
          try {
            const text = await node.getText();
            const description = await node.getDescription();
            await delegator.print(`[E2E_IMAGE_NODE] ${JSON.stringify({ type: type, text: text, description: description, id: await node.getId(), bounds: await node.getBounds() })}`);
          } catch (err) {
            const failure = err as BusinessError;
            if (failure.code !== 17000004 || !failure.message.includes('NoCandidates')) {
              throw new Error(`Native save metadata failed (${failure.code}): ${failure.message}`);
            }
            await delegator.print(`[E2E_IMAGE_STALE] ${type} changed during read-only metadata collection; no control was clicked`);
          }
        }
      }
      // Diagnostic completion only. This marker does not assert that the user
      // selected a destination, that a PNG was saved, or that its pixels are valid.
      await delegator.print(`E2E_IMAGE_SURFACE_OBSERVED ${ui.run}`);
    });
  });
}
