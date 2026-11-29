import { common } from '@kit.AbilityKit';
import { abilityDelegatorRegistry, MatchPattern, ON } from '@kit.TestKit';
import { preferences } from '@kit.ArkData';
import { describe, it } from '@ohos/hypium';
import { AppData, AuthSession } from '../../../main/ets/model/Models';
import { SessionVault } from '../../../main/ets/services/SessionVault';
import { SnapshotCodec } from '../../../main/ets/services/SnapshotCodec';
import { LocalOnlyUi } from './LocalOnlyUi';
import { NativeSaveUi } from './NativeSaveUi';

const JSON_APP: string = 'com.yunshu.timetable';
class JsonRoundTripEvidence {
  run: string = ''; filename: string = ''; at: string = ''; phase: string = '';
  preferencesObserved: boolean = false; preferencesChanged: boolean = false;
  protocolObserved: boolean = false; protocolChanged: boolean = false;
  sessionObserved: boolean = false; sessionChanged: boolean = false;
  beforeCourses: number = 0; afterCourses: number = -1;
  beforeExams: number = 0; afterExams: number = -1;
  beforeTemplates: number = 0; afterTemplates: number = -1;
}

async function readJsonPrefs(context: common.UIAbilityContext): Promise<string> {
  const prefs = await preferences.getPreferences(context, { name: 'yunshu_time_native' });
  const raw = await prefs.get('data', '') as string;
  if (!raw) { throw new Error('JSON round trip requires actual saved product Preferences'); }
  return raw;
}

export function compatibleBusiness(data: AppData): string {
  // The actual Android-compatible export normalizes course internal ids and
  // metadata. This checks every exported business field, not native-id equality.
  return SnapshotCodec.encode(SnapshotCodec.decode(SnapshotCodec.encode(data)));
}

async function unchangedJsonState(context: common.UIAbilityContext, raw: string, session: AuthSession): Promise<void> {
  if (await readJsonPrefs(context) !== raw) { throw new Error('Export/preview/cancel changed actual native Preferences'); }
  if (JSON.stringify(await SessionVault.read()) !== JSON.stringify(session)) { throw new Error('Export/preview/cancel changed the native session'); }
}

export async function selectRoundTripJson(ui: LocalOnlyUi, filename: string): Promise<void> {
  await ui.tap(ON.text('从文件导入', MatchPattern.STARTS_WITH).inWindow(JSON_APP), 'open actual JSON import picker');
  // Known QA24 browser controls are already visible: do not scroll the app
  // underneath the system extension when a picker control is missing.
  for (const label of ['浏览', '我的手机', 'Documents']) {
    await (await ui.required(ON.type('Text').text(label), `native JSON browser ${label}`)).click();
  }
  await (await ui.required(ON.type('Text').text(filename), 'exact JSON exported by this run')).click();
  // QA24 returns automatically after selecting the file; no extra 完成 action.
  await ui.required(ON.id('page-title').text('课表预览').inWindow(JSON_APP), 'actual import preview title');
  await ui.required(ON.id('import-replace').enabled(true).inWindow(JSON_APP), 'actual import preview controls');
  await ui.dismissed(ON.type('Text').text(filename), 'selected native document browser');
  await ui.dismissed(ON.id('top_title').text('我的手机'), 'native document picker surface');
}

export default function jsonRoundTripTest(): void {
  describe('YunshuJsonRoundTrip', (): void => {
    it('UI_export_current_JSON_preview_cancel_then_confirm_replace_preserves_business_and_session', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi(); await ui.launch();
      const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const ability = await delegator.getCurrentTopAbility();
      if (ability.context.applicationInfo.name !== JSON_APP || ability.context.abilityInfo.name !== 'EntryAbility') {
        throw new Error('JSON round trip requires the actual product EntryAbility context');
      }
      const context = ability.context;
      const originalRaw = await readJsonPrefs(context);
      const original = SnapshotCodec.decode(originalRaw);
      const originalSession = await SessionVault.read();
      if (original.settings.autoSyncEnabled || original.settings.reminderEnabled) {
        throw new Error('JSON round trip prerequisite: automatic cloud backup and course reminders must both be disabled');
      }
      let filename = '';
      const report = new JsonRoundTripEvidence(); report.run = ui.run;
      report.beforeCourses = original.courses.length; report.beforeExams = original.exams.length;
      report.beforeTemplates = original.templates.length;
      try {
        await ui.tab(3);
        await ui.tap(ON.text('导入、备份与分享', MatchPattern.STARTS_WITH).inWindow(JSON_APP), 'JSON transfer entry');
        await ui.tap(ON.text('导出课表备份', MatchPattern.STARTS_WITH).inWindow(JSON_APP), 'export current real JSON backup');
        filename = await NativeSaveUi.save(ui, '晚风课表-', '.json', '备份文件已导出');
        report.filename = filename;
        await unchangedJsonState(context, originalRaw, originalSession);
        await selectRoundTripJson(ui, filename);
        await unchangedJsonState(context, originalRaw, originalSession);
        await ui.tap(ON.text('取消导入').inWindow(JSON_APP), 'cancel current JSON preview');
        await ui.dismissed(ON.id('import-replace').inWindow(JSON_APP), 'canceled JSON preview');
        await ui.required(ON.text('从文件导入', MatchPattern.STARTS_WITH).inWindow(JSON_APP), 'transfer page after cancel');
        await unchangedJsonState(context, originalRaw, originalSession);
        await selectRoundTripJson(ui, filename);
        await unchangedJsonState(context, originalRaw, originalSession);
        await ui.tap(ON.id('import-replace').inWindow(JSON_APP), 'request current-file replacement');
        await ui.required(ON.text('替换本机课表？').inWindow(JSON_APP), 'real replacement AlertDialog');
        await (await ui.required(ON.type('Text').text('确认替换').inWindow(JSON_APP), 'actual replacement confirmation Text')).click();
        await ui.required(ON.id('status-message').text('课表导入成功').inWindow(JSON_APP), 'native import persistence acknowledged');
        const deadline = Date.now() + 15000;
        while (await ui.driver.findComponent(ON.type('Progress').inWindow(JSON_APP))) {
          if (Date.now() >= deadline) { throw new Error('JSON import remained busy after success acknowledgement'); }
          await ui.driver.delayMs(100);
        }
        await ui.required(ON.id('tab-0').enabled(true).inWindow(JSON_APP), 'normal tab navigation after import');
        await ui.required(ON.id('add-course').enabled(true).inWindow(JSON_APP), 'actual timetable after replacement');
        const actual = SnapshotCodec.decode(await readJsonPrefs(context));
        if (compatibleBusiness(actual) !== compatibleBusiness(original)) { throw new Error('Actual persisted JSON round-trip business differs from the exported baseline'); }
        if (actual.settings.autoSyncEnabled || actual.settings.reminderEnabled) { throw new Error('JSON import unexpectedly enabled background features'); }
        if (JSON.stringify(await SessionVault.read()) !== JSON.stringify(originalSession)) { throw new Error('JSON replacement changed the native session'); }
      } catch (err) {
        const failures: Error[] = [err as Error]; report.phase = 'failure'; report.at = new Date().toISOString();
        try {
          const raw = await readJsonPrefs(context); report.preferencesObserved = true; report.preferencesChanged = raw !== originalRaw;
          const actual = SnapshotCodec.decode(raw); report.afterCourses = actual.courses.length;
          report.afterExams = actual.exams.length; report.afterTemplates = actual.templates.length;
          report.protocolChanged = compatibleBusiness(actual) !== compatibleBusiness(original); report.protocolObserved = true;
        } catch (stateError) { failures.push(stateError as Error); }
        try { report.sessionChanged = JSON.stringify(await SessionVault.read()) !== JSON.stringify(originalSession); report.sessionObserved = true; }
        catch (sessionError) { failures.push(sessionError as Error); }
        const message = `[E2E_JSON_ROUNDTRIP_STATE] ${JSON.stringify(report)}`; console.info(message);
        try { await delegator.print(message); } catch (reportError) { failures.push(reportError as Error); }
        // Keep the failed UI and actual data for inspection; never restore via Preferences or hide a mutation.
        if (failures.length === 1) { throw failures[0]; }
        throw new Error(failures.map((failure: Error, index: number): string => `${index + 1}. ${failure.message}`).join('\n'));
      }
      await delegator.print(`E2E_JSON_ROUNDTRIP_VERIFIED ${ui.run}`);
    });
  });
}
