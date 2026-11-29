import { abilityDelegatorRegistry, ON } from '@kit.TestKit';
import { bundleManager } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { describe, it } from '@ohos/hypium';
import { SnapshotCodec } from '../../../main/ets/services/SnapshotCodec';
import { SessionVault } from '../../../main/ets/services/SessionVault';
import { LocalOnlyUi } from './LocalOnlyUi';

export default function appUpdateTest(): void {
  describe('YunshuAppUpdate', (): void => {
    it('normal_about_store_check_real_result_two_themes_and_full_restore_without_installing', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi(); await ui.launch(); const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const context = (await delegator.getCurrentTopAbility()).context;
      const read = async (): Promise<string> => {
        const prefs = await preferences.getPreferences(context, { name: 'yunshu_time_native' }); return await prefs.get('data', '') as string;
      };
      const raw = await read(); const baseline = SnapshotCodec.decode(raw); const vault = JSON.stringify(await SessionVault.read());
      if (baseline.settings.autoSyncEnabled || baseline.settings.reminderEnabled || baseline.settings.nextDaySummaryEnabled) {
        throw new Error('Store update acceptance requires automatic business operations initially disabled');
      }
      const installed = await bundleManager.getBundleInfoForSelf(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT);
      const errors: Error[] = [];
      const dismissOffer = async (): Promise<void> => {
        const later = await ui.driver.findComponent(ON.type('Button').text('稍后再说'));
        if (later) { await later.click(); }
      };
      const settings = async (): Promise<void> => {
        await dismissOffer();
        if (await ui.driver.findComponent(ON.id('about-panel'))) {
          await ui.tap(ON.type('Button').text('‹ 返回'), 'normal update About return');
          await ui.required(ON.id('tab-3'), 'actual settings navigation after About return');
        }
        await ui.tab(3);
      };
      try {
        for (const mode of ['light', 'dark']) {
          await settings();
          await ui.tap(ON.id(`settings-theme-${mode}`), 'normal update acceptance theme'); await ui.saveSettings();
          await ui.tap(ON.type('Text').text('关于应用'), 'normal About entry for store update');
          await ui.value(ON.id('about-version'), `${installed.versionName} (${installed.versionCode}) · HarmonyOS`, 'actual installed Harmony version');
          await ui.seek(ON.id('about-check-update'), 'normal store update entry');
          await ui.required(ON.id('about-check-update').enabled(true), 'startup check no longer pending');
          await ui.tap(ON.id('about-check-update'), 'actual manual AppGallery update check');
          const deadline = Date.now() + 35000;
          let message = '';
          while (true) {
            await dismissOffer();
            const status = await ui.driver.findComponent(ON.id('about-update-status'));
            message = status ? await status.getText() : '';
            if (message && !message.includes('正在') && !message.includes('暂未完成') &&
              await ui.driver.findComponent(ON.id('about-check-update').enabled(true))) { break; }
            if (Date.now() >= deadline) { throw new Error('Actual AppGallery check has no terminal native result; no success may be inferred'); }
            await ui.driver.delayMs(150);
          }
          const available = message === '发现鸿蒙新版本，可查看应用市场中的版本说明';
          const current = message === '华为应用市场未发现可更新的鸿蒙版本';
          const failure = /^未能检查鸿蒙版更新，.+（-?[0-9]+）$/.test(message);
          if (!available && !current && !failure) { throw new Error(`Unconfirmed store result: ${message}`); }
          if (!!await ui.driver.findComponent(ON.id('about-show-update')) !== available) { throw new Error('Store update action does not match actual available status'); }
          const path = `${context.filesDir}/e2e-${ui.run}-app-update-${mode}.png`;
          if (!await ui.driver.screenCap(path)) { throw new Error('Actual update status frame unavailable'); }
          await delegator.print(`[E2E_APP_UPDATE_NATIVE] theme=${mode}; message=${message}; updateInstalled=false; frame=${path}`);
        }
      } catch (error) {
        errors.push(error as Error);
        const path = `${context.filesDir}/e2e-${ui.run}-app-update-failure.png`;
        await delegator.print(`[E2E_APP_UPDATE_FAILURE_FRAME] captured=${await ui.driver.screenCap(path)} path=${path}`);
      }
      finally {
        try {
          await settings();
          const after = SnapshotCodec.decode(await read());
          if (after.settings.themeMode !== baseline.settings.themeMode) {
            await ui.tap(ON.id(`settings-theme-${baseline.settings.themeMode}`), 'restore original store update theme'); await ui.saveSettings();
          }
          await ui.tab(0);
          if (await read() !== raw || JSON.stringify(await SessionVault.read()) !== vault) { throw new Error('Store update acceptance did not restore exact business raw and Vault'); }
        } catch (error) { errors.push(error as Error); }
      }
      if (errors.length) { throw new Error(errors.map((error: Error): string => error.message).join('; ')); }
      await delegator.print(`E2E_APP_UPDATE_VERIFIED ${ui.run}`);
    });
  });
}
