import { common } from '@kit.AbilityKit';
import { abilityDelegatorRegistry, Component, MatchPattern, ON, On, Rect } from '@kit.TestKit';
import { preferences } from '@kit.ArkData';
import { describe, it } from '@ohos/hypium';
import { AppData, AuthSession } from '../../../main/ets/model/Models';
import { SessionVault } from '../../../main/ets/services/SessionVault';
import { SnapshotCodec } from '../../../main/ets/services/SnapshotCodec';
import { LocalOnlyUi } from './LocalOnlyUi';

const FILE_APP: string = 'com.yunshu.timetable';
const EXPORTED_JSON_PREFIX: string = '云枢课表-1793332910062';

class FileProbeState {
  data: AppData = new AppData();
  session: AuthSession = new AuthSession();
}

class FileSurfaceEvidence {
  phase: string = '';
  at: string = '';
  bundle: string = '';
  title: string = '';
  bounds: Rect | null = null;
  path: string = '';
  captured: boolean = false;
}

class FileNodeEvidence {
  phase: string = '';
  type: string = '';
  text: string = '';
  textLength: number = 0;
  id: string = '';
  bounds: Rect | null = null;
  enabled: boolean = false;
}

class FileCoverageEvidence {
  run: string = '';
  file: string = `${EXPORTED_JSON_PREFIX}.json`;
  previewVerified: boolean = false;
  cancelVerified: boolean = false;
  preferencesUnchanged: boolean = false;
  sessionUnchanged: boolean = false;
  replacementVerified: boolean = false;
  replacementStatus: string = 'NOT_COVERED';
  replacementReason: string = 'The known document predates G cleanup; replacement requires a new current-state export made through UI in the same run';
}

class FilesProbeUi {
  private ui: LocalOnlyUi;
  private context: common.UIAbilityContext;

  constructor(ui: LocalOnlyUi, context: common.UIAbilityContext) {
    this.ui = ui;
    this.context = context;
  }

  private async print(prefix: string, value: Object): Promise<void> {
    const message = `${prefix} ${JSON.stringify(value)}`;
    console.info(message);
    await abilityDelegatorRegistry.getAbilityDelegator().print(message);
  }

  async readState(): Promise<FileProbeState> {
    // Keep the real EntryAbility context captured before opening the system
    // extension. Its focused window may retain the caller's bundle name.
    const store = await preferences.getPreferences(this.context, { name: 'yunshu_time_native' });
    const raw = await store.get('data', '') as string;
    if (!raw) { throw new Error('Files probe requires actual saved native timetable data'); }
    const state = new FileProbeState();
    state.data = SnapshotCodec.decode(raw);
    state.session = await SessionVault.read();
    return state;
  }

  async unchanged(before: FileProbeState, label: string): Promise<void> {
    const actual = await this.readState();
    if (JSON.stringify(actual.data) !== JSON.stringify(before.data)) {
      throw new Error(`File picker/preview changed persisted business data: ${label}`);
    }
    if (JSON.stringify(actual.session) !== JSON.stringify(before.session)) {
      throw new Error(`File picker/preview changed the native session: ${label}`);
    }
  }

  private async visible(on: On): Promise<boolean> {
    return !!await this.ui.driver.findComponent(on);
  }

  private async documentBrowserVisible(): Promise<boolean> {
    return await this.visible(ON.id('top_title').text('我的手机')) || await this.visible(ON.type('Text').text('Documents'));
  }

  private async pickerVisible(): Promise<boolean> {
    return await this.documentBrowserVisible() || await this.visible(ON.type('Text').text('浏览')) ||
      await this.visible(ON.text('已选', MatchPattern.STARTS_WITH)) ||
      await this.visible(ON.type('Text').text(EXPORTED_JSON_PREFIX, MatchPattern.STARTS_WITH));
  }

  private async returnedPreview(): Promise<boolean> {
    // The tree includes underlying app nodes. Caller bundle or an app node
    // alone does not establish that the picker has actually dismissed.
    return !await this.pickerVisible() && await this.visible(ON.text('导入前确认').inWindow(FILE_APP)) &&
      await this.visible(ON.id('import-replace').inWindow(FILE_APP));
  }

  private async clickNative(on: On, label: string): Promise<void> {
    // All known picker controls are already on screen. Never scroll the
    // underlying app through LocalOnlyUi.search when a picker node is missing.
    const component = await this.ui.required(on, label);
    const bounds = await component.getBounds();
    if (bounds.right <= bounds.left || bounds.bottom <= bounds.top || !await component.isEnabled()) {
      throw new Error(`Native file control is not actionable: ${label}`);
    }
    await component.click();
  }

  async evidence(phase: string): Promise<void> {
    if (!await this.ui.driver.waitForIdle(300, 5000)) { throw new Error(`Native file surface did not settle: ${phase}`); }
    const report = new FileSurfaceEvidence();
    report.phase = phase;
    report.at = new Date().toISOString();
    const focused = await this.ui.driver.findWindow({ focused: true });
    if (focused) {
      report.bundle = await focused.getBundleName();
      report.title = await focused.getTitle();
      report.bounds = await focused.getBounds();
    }
    report.path = `${this.context.filesDir}/e2e-${this.ui.run}-file-${phase}-${Date.now()}.png`;
    report.captured = await this.ui.driver.screenCap(report.path);
    await this.print('[E2E_FILE_SCREENSHOT]', report);
    if (!report.captured) { throw new Error(`Native file evidence capture failed: ${phase}`); }
    // Per-node native calls are expensive and include the underlying app.
    // Keep full metadata only where the selected-file surface is unresolved.
    if (phase !== 'after-file-select' && phase !== 'selection-unresolved' && phase !== 'failure') { return; }
    const texts = await this.ui.driver.findComponents(ON.type('Text'));
    const buttons = await this.ui.driver.findComponents(ON.type('Button'));
    if ((!texts || !texts.length) && (!buttons || !buttons.length)) {
      throw new Error('No actual native Text or Button nodes in the observed file surface');
    }
    const nodes: Component[] = [];
    if (texts) { for (const component of texts) { nodes.push(component); } }
    if (buttons) { for (const component of buttons) { nodes.push(component); } }
    let reported = 0;
    for (const component of nodes) {
      const text = await component.getText();
      if (!text) { continue; }
      const node = new FileNodeEvidence();
      node.phase = phase;
      node.type = await component.getType();
      node.text = text.substring(0, 200);
      node.textLength = text.length;
      node.id = await component.getId();
      node.bounds = await component.getBounds();
      node.enabled = await component.isEnabled();
      await this.print('[E2E_FILE_NODE]', node);
      if (++reported >= 120) { break; }
    }
  }

  private async completeKnownSelection(): Promise<boolean> {
    // The observed parent picker has Text 完成 and 已选(0). Require its real
    // count to become one and the Documents browser to disappear first.
    if (await this.documentBrowserVisible()) { return false; }
    const selected = await this.ui.driver.findComponents(ON.text('已选', MatchPattern.STARTS_WITH));
    let oneSelected = false;
    if (selected) {
      for (const component of selected) {
        if (/^已选\s*[（(]\s*1\s*[)）]\s*$/.test(await component.getText())) { oneSelected = true; }
      }
    }
    if (!oneSelected) { return false; }
    const complete = await this.ui.driver.findComponents(ON.type('Text').text('完成'));
    if (!complete || complete.length !== 1) { return false; }
    const bounds = await complete[0].getBounds();
    if (bounds.right <= bounds.left || bounds.bottom <= bounds.top || !await complete[0].isEnabled()) { return false; }
    await this.evidence('one-selected-before-done');
    await this.clickNative(ON.type('Text').text('完成'), 'complete one real JSON selection');
    return true;
  }

  async selectKnownJson(): Promise<void> {
    await this.ui.tap(ON.text('从文件导入', MatchPattern.STARTS_WITH).inWindow(FILE_APP), 'open actual JSON document picker');
    await this.ui.required(ON.type('Text').text('浏览'), 'actual document picker browse tab');
    await this.clickNative(ON.type('Text').text('浏览'), 'system picker browse tab');
    await this.clickNative(ON.text('我的手机'), 'system picker local device');
    await this.clickNative(ON.text('Documents'), 'open actual Documents directory');
    await this.ui.required(ON.type('Text').text(EXPORTED_JSON_PREFIX, MatchPattern.STARTS_WITH), 'known previously exported JSON');
    await this.evidence('documents-before-select');
    await this.clickNative(ON.type('Text').text(EXPORTED_JSON_PREFIX, MatchPattern.STARTS_WITH), 'select the real exported JSON file');
    await this.evidence('after-file-select');
    const deadline = Date.now() + 20000;
    let completed = false;
    while (Date.now() < deadline) {
      if (await this.returnedPreview()) { return; }
      if (!completed && await this.completeKnownSelection()) { completed = true; }
      await this.ui.driver.delayMs(150);
    }
    await this.evidence('selection-unresolved');
    throw new Error('JSON selection did not return to an unobscured app preview; inspect actual nodes before adding any new picker action');
  }

  async cancelPreview(): Promise<void> {
    if (!await this.returnedPreview()) { throw new Error('Refusing to click the underlying app while a picker surface may still be present'); }
    await this.clickNative(ON.text('取消导入').inWindow(FILE_APP), 'cancel real JSON import preview');
    const deadline = Date.now() + 15000;
    while (Date.now() < deadline) {
      if (!await this.pickerVisible() && !await this.visible(ON.id('import-replace').inWindow(FILE_APP)) &&
        await this.visible(ON.text('从文件导入', MatchPattern.STARTS_WITH).inWindow(FILE_APP))) { return; }
      await this.ui.driver.delayMs(150);
    }
    throw new Error('JSON preview cancellation did not return to the actual transfer page');
  }
}

export default function filesProbeTest(): void {
  describe('YunshuFilesProbe', (): void => {
    it('select_existing_json_preview_cancel_preserve_native_business_and_session', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi();
      await ui.launch();
      const ability = await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility();
      if (ability.context.applicationInfo.name !== FILE_APP || ability.context.abilityInfo.name !== 'EntryAbility') {
        throw new Error('Files probe requires the actual product EntryAbility context');
      }
      const actions = new FilesProbeUi(ui, ability.context);
      const baseline = await actions.readState();
      try {
        await ui.tab(3);
        await ui.tap(ON.text('导入、备份与分享', MatchPattern.STARTS_WITH).inWindow(FILE_APP), 'open native file transfer page');
        await actions.selectKnownJson();
        await actions.unchanged(baseline, 'opening the real JSON preview');
        await actions.evidence('app-preview-before-cancel');
        await actions.cancelPreview();
        await actions.unchanged(baseline, 'canceling the real JSON preview');
        await actions.evidence('app-after-preview-cancel');
      } catch (err) {
        const failures: Error[] = [err as Error];
        try { await actions.evidence('failure'); }
        catch (diagnosticError) { failures.push(diagnosticError as Error); }
        try { await actions.unchanged(baseline, 'failed file-selection or preview flow'); }
        catch (stateError) { failures.push(stateError as Error); }
        if (failures.length === 1) { throw failures[0]; }
        throw new Error(failures.map((failure: Error, index: number): string => `${index + 1}. ${failure.message}`).join('\n'));
      }
      const coverage = new FileCoverageEvidence();
      coverage.run = ui.run;
      coverage.previewVerified = true;
      coverage.cancelVerified = true;
      coverage.preferencesUnchanged = true;
      coverage.sessionUnchanged = true;
      // This historical JSON may contain G records already removed locally.
      // Never press import-replace or claim replacement coverage for this file.
      const message = `[E2E_FILE_COVERAGE] ${JSON.stringify(coverage)}`;
      console.info(message);
      const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      await delegator.print(message);
      await delegator.print(`E2E_FILE_PREVIEW_CANCEL_VERIFIED ${ui.run}`);
      // Existing probe-phase marker denotes preview/cancel only, not replace.
      await delegator.print(`E2E_FILE_PROBE_VERIFIED ${ui.run}`);
    });
  });
}
