import { abilityDelegatorRegistry, MatchPattern, ON } from '@kit.TestKit';
import { LocalOnlyUi } from './LocalOnlyUi';

/** Actual QA24 document-save extension, with the caller's UI still underneath. */
export class NativeSaveUi {
  static async save(ui: LocalOnlyUi, prefix: string, suffix: string, success: string): Promise<string> {
    const input = ON.type('TextInput').text(prefix, MatchPattern.STARTS_WITH);
    const filename = await (await ui.required(input, 'actual system save filename')).getText();
    if (!filename.endsWith(suffix)) { throw new Error('System save filename has the wrong extension'); }
    await ui.required(ON.text('将文件保存至', MatchPattern.STARTS_WITH), 'actual native save heading');
    const title = ON.text('将文件保存至 "Documents"');
    if (!await ui.driver.findComponent(title)) {
      await (await ui.required(ON.type('Text').text('Documents'), 'actual Documents destination')).click();
    }
    await ui.required(title, 'native save destination is Documents');
    if (!await ui.driver.waitForIdle(600, 5000)) { throw new Error('Native save destination did not settle'); }
    const focused = await ui.driver.findWindow({ focused: true });
    if (!focused) { throw new Error('Native save window is missing'); }
    const bounds = await focused.getBounds();
    let saveX = 0;
    const saveY = 260;
    if (bounds.left === 0 && bounds.top === 0 && bounds.right === 1256 && bounds.bottom === 2760) {
      saveX = 1135;
    } else if (bounds.left === 0 && bounds.top === 0 && bounds.right === 1320 && bounds.bottom === 2856) {
      saveX = 1200;
    } else {
      throw new Error('Native save coordinates require an actually observed QA24 or QA24Signed window');
    }
    if (await (await ui.required(input, 'unchanged filename before actual save')).getText() !== filename) {
      throw new Error('Filename changed before native save confirmation');
    }
    const path = `${abilityDelegatorRegistry.getAbilityDelegator().getAppContext().filesDir}/e2e-${ui.run}-save-before-tick-${Date.now()}.png`;
    if (!await ui.driver.screenCap(path)) { throw new Error('Native save confirmation evidence capture failed'); }
    // QA24's toolbar tick exposes no clickable accessibility node. The sole
    // Computer Use agent verified real PNG saves at (1135,260), 1256x2760,
    // on 2026-10-30 and (1200,260), 1320x2856, on 2026-10-31. Replay the
    // observed public UiTest click only after directory, filename and window checks.
    // No file API or business-store write replaces the user's Save action.
    await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_SAVE_TICK] ${JSON.stringify({ x: saveX, y: saveY, bounds: bounds, evidence: path })}`);
    await ui.driver.click(saveX, saveY);
    await ui.required(ON.id('status-message').text(success), 'actual product fsync/stat success acknowledgement');
    await ui.dismissed(title, 'system save extension after successful write');
    await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_DOCUMENT_SAVED] ${JSON.stringify({ filename: filename, directory: 'Documents', suffix: suffix })}`);
    return filename;
  }
}
