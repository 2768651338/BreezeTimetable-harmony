import { abilityDelegatorRegistry, ON } from '@kit.TestKit';
import { window } from '@kit.ArkUI';
import { preferences } from '@kit.ArkData';
import { describe, it } from '@ohos/hypium';
import { dateText } from '../../../main/ets/model/Models';
import { SnapshotCodec } from '../../../main/ets/services/SnapshotCodec';
import { SessionVault } from '../../../main/ets/services/SessionVault';
import { LocalOnlyUi } from './LocalOnlyUi';

export default function semesterDateTest(): void {
  describe('YunshuSemesterDate', (): void => {
    it('native_date_picker_cancel_confirm_explicit_save_two_themes_and_exact_restore', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi(); await ui.launch();
      const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const context = (await delegator.getCurrentTopAbility()).context;
      const read = async (): Promise<string> => {
        const prefs = await preferences.getPreferences(context, { name: 'yunshu_time_native' });
        return await prefs.get('data', '') as string;
      };
      let raw = await read();
      if (!raw) {
        // AppStore opens with valid defaults but persists only on a normal save.
        // Establish the exact-restore baseline through the user-facing settings path.
        await ui.tab(3);
        await ui.saveSettings();
        raw = await read();
        if (!raw) { throw new Error('Normal settings save did not establish the semester-date baseline'); }
      }
      const baseline = SnapshotCodec.decode(raw);
      const vault = JSON.stringify(await SessionVault.read()); const errors: Error[] = [];
      if (baseline.settings.autoSyncEnabled || baseline.settings.reminderEnabled || baseline.settings.nextDaySummaryEnabled) {
        throw new Error('Semester date acceptance requires automatic operations initially disabled');
      }
      const picker = ON.type('DatePicker');
      const discardDraft = async (): Promise<void> => {
        if (await ui.search(ON.id('settings-discard'), 'any remaining semester draft')) {
          await ui.tap(ON.id('settings-discard'), 'normal settings draft discard');
          await ui.tap(ON.id('settings-discard-confirm'), 'confirm owned semester draft discard');
          await ui.dismissed(ON.id('settings-discard'), 'semester draft discarded');
        }
      };
      try {
        await ui.tab(3);
        for (const mode of ['light', 'dark']) {
          await ui.tap(ON.id(`settings-theme-${mode}`), 'normal semester picker theme');
          await ui.saveSettings(); const before = await read();
          await ui.fill(ON.id('settings-start-date'), '2026-02-30', 'incomplete date draft before native selection');
          await ui.tap(ON.id('settings-choose-start-date'), 'actual native date picker entry');
          await ui.required(picker, 'native date picker overlay');
          const nativeWindow = await window.getLastWindow((await delegator.getCurrentTopAbility()).context);
          const settleDeadline = Date.now() + 5000;
          while (nativeWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_KEYBOARD).bottomRect.height > 0) {
            if (Date.now() >= settleDeadline) {
              throw new Error(`${mode} date picker remained covered by the software keyboard`);
            }
            await ui.driver.delayMs(100);
          }
          if (!await ui.driver.waitForIdle(300, 5000)) {
            throw new Error(`${mode} date picker did not become idle before visual capture`);
          }
          const frame = `${context.filesDir}/e2e-${ui.run}-semester-date-${mode}.png`;
          if (!await ui.driver.screenCap(frame)) { throw new Error('Native semester picker screenshot unavailable'); }
          await delegator.print(`[E2E_SEMESTER_DATE_FRAME] theme=${mode}; path=${frame}`);
          await ui.tap(ON.text('取消'), 'normal date picker cancel');
          await ui.dismissed(picker, 'cancelled date picker');
          await ui.value(ON.id('settings-start-date'), '2026-02-30', 'cancel preserves full unsaved date text');
          if (await read() !== before) { throw new Error('Cancelling date picker persisted an incomplete draft'); }
          await ui.fill(ON.id('settings-start-date'), '', 'blank date selects current day by default');
          const today = dateText(new Date());
          await ui.tap(ON.id('settings-choose-start-date'), 'reopen actual native date picker');
          await ui.required(picker, 'native date picker reopened after cancel');
          await ui.tap(ON.text('确定'), 'explicitly accept native current date');
          await ui.dismissed(picker, 'confirmed date picker');
          await ui.value(ON.id('settings-start-date'), today, 'native confirmed local calendar date');
          if (dateText(new Date()) !== today) { throw new Error('Date changed during acceptance; rerun on one local date'); }
          if (await read() !== before) { throw new Error('Picker confirmation persisted without settings save'); }
          await ui.saveSettings();
          if (SnapshotCodec.decode(await read()).settings.startDate !== today) { throw new Error('Explicit settings save did not persist selected date'); }
          await ui.value(ON.id('settings-start-date'), today, 'selected date survives normal settings remount');
          await ui.fill(ON.id('settings-start-date'), baseline.settings.startDate, 'restore original start date through normal field');
          await ui.saveSettings();
        }
      } catch (error) {
        errors.push(error as Error);
        const frame = `${context.filesDir}/e2e-${ui.run}-semester-date-failure.png`;
        await delegator.print(`[E2E_SEMESTER_DATE_FAILURE] captured=${await ui.driver.screenCap(frame)}; path=${frame}`);
      } finally {
        try {
          if (await ui.driver.findComponent(picker)) { await ui.driver.pressBack(); await ui.dismissed(picker, 'normal picker Back before cleanup'); }
          await ui.tab(3); await discardDraft();
          const current = SnapshotCodec.decode(await read());
          if (current.settings.startDate !== baseline.settings.startDate || current.settings.themeMode !== baseline.settings.themeMode) {
            await ui.fill(ON.id('settings-start-date'), baseline.settings.startDate, 'restore original persisted semester date');
            await ui.tap(ON.id(`settings-theme-${baseline.settings.themeMode}`), 'restore original semester theme');
            await ui.saveSettings();
          }
          await ui.tab(0);
          if (await read() !== raw || JSON.stringify(await SessionVault.read()) !== vault) {
            throw new Error('Semester picker acceptance did not restore exact business raw and Vault');
          }
        } catch (error) { errors.push(error as Error); }
      }
      if (errors.length) { throw new Error(errors.map((error: Error): string => error.message).join('; ')); }
      await delegator.print(`E2E_SEMESTER_DATE_VERIFIED ${ui.run}`);
    });
  });
}
