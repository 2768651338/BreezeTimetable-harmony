import { abilityDelegatorRegistry, MatchPattern, ON } from '@kit.TestKit';
import { bundleManager, ConfigurationConstant } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { http } from '@kit.NetworkKit';
import { url } from '@kit.ArkTS';
import { window } from '@kit.ArkUI';
import { fileIo } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { describe, it } from '@ohos/hypium';
import { SessionVault } from '../../../main/ets/services/SessionVault';
import { SnapshotCodec, SnapshotJson } from '../../../main/ets/services/SnapshotCodec';
import { LocalOnlyUi } from './LocalOnlyUi';

const ABOUT_APP: string = 'com.yunshu.timetable';

async function actualPublicData(): Promise<Record<string, Object>> {
  const client = http.createHttp();
  try {
    const response = await client.request('https://api.yuncampus.cn/system/app?key=ebBPeQnm', {
      method: http.RequestMethod.GET, expectDataType: http.HttpDataType.STRING, usingCache: false,
      connectTimeout: 10000, readTimeout: 20000, maxLimit: 200000
    });
    if (response.responseCode !== 200 || typeof response.result !== 'string') { throw new Error('Actual public application configuration unavailable'); }
    const envelope = SnapshotJson.object(JSON.parse(response.result as string) as Object, 'actual public response');
    if (Number(envelope['code']) !== 1) { throw new Error('Actual public response rejected'); }
    const data = SnapshotJson.object(envelope['data'], 'actual public configuration');
    if (data['keyKey'] !== 'ebBPeQnm') { throw new Error('Actual public configuration belongs to another application'); }
    return data;
  } finally { client.destroy(); }
}

async function aboutSettings(ui: LocalOnlyUi): Promise<void> {
  if (await ui.driver.findComponent(ON.id('about-panel').inWindow(ABOUT_APP))) {
    await ui.tap(ON.type('Button').text('‹ 返回').inWindow(ABOUT_APP), 'normal About return');
  }
  await ui.required(ON.id('tab-3').inWindow(ABOUT_APP), 'actual settings navigation after About');
  await ui.tab(3);
}

async function aboutOpen(ui: LocalOnlyUi): Promise<void> {
  await ui.tap(ON.type('Text').text('关于应用').inWindow(ABOUT_APP), 'actual native About entry');
  await ui.required(ON.id('about-panel').inWindow(ABOUT_APP), 'actual native About panel');
  await ui.value(ON.id('page-title').inWindow(ABOUT_APP), '关于应用', 'native About title');
}

export default function aboutTest(): void {
  describe('YunshuAbout', (): void => {
    it('real_public_configuration_installed_version_copy_refresh_two_themes_and_full_restore', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi(); await ui.launch(); const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const context = (await delegator.getCurrentTopAbility()).context;
      const read = async (): Promise<string> => {
        const prefs = await preferences.getPreferences(context, { name: 'yunshu_time_native' });
        return await prefs.get('data', '') as string;
      };
      const raw = await read(); if (!raw) { throw new Error('About E2E needs actual saved business data'); }
      const baseline = SnapshotCodec.decode(raw); const session = await SessionVault.read();
      if (baseline.settings.autoSyncEnabled || baseline.settings.reminderEnabled || session.token) {
        throw new Error('About E2E requires a normally logged-out baseline with automatic operations off');
      }
      const actual = await actualPublicData(); const info = await bundleManager.getBundleInfoForSelf(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT);
      const name = SnapshotJson.text(actual, 'name'); const description = SnapshotJson.text(actual, 'description');
      const installed = `${info.versionName} (${info.versionCode}) · HarmonyOS`;
      let website = SnapshotJson.text(actual, 'website').trim();
      if (!website && ['1', 'true'].includes(String(actual['aboutYunshuWebsiteShow']))) { website = SnapshotJson.text(actual, 'aboutYunshuWebsite'); }
      if (!website) { throw new Error('This real public response does not provide the expected official website'); }
      website = new url.URL(website).toString();
      const errors: Error[] = [];
      try {
        for (const mode of ['light', 'dark']) {
          await aboutSettings(ui);
          await ui.tap(ON.id(`settings-theme-${mode}`).inWindow(ABOUT_APP), `actual About ${mode} theme`); await ui.saveSettings();
          const current = SnapshotCodec.decode(await read());
          if (current.settings.themeMode !== mode) { throw new Error('Actual theme was not saved'); }
          current.settings.themeMode = baseline.settings.themeMode;
          if (JSON.stringify(current) !== JSON.stringify(baseline)) { throw new Error('About theme setup changed unrelated business data'); }
          await aboutOpen(ui);
          await ui.value(ON.id('about-name').inWindow(ABOUT_APP), name, 'actual remote application name');
          await ui.value(ON.id('about-version').inWindow(ABOUT_APP), installed, 'actual installed version rather than remote release metadata');
          await ui.value(ON.id('about-description').inWindow(ABOUT_APP), description, 'actual public application description');
          const logo = await ui.seek(ON.id('about-logo').inWindow(ABOUT_APP), 'actual logo surface');
          const bounds = await logo.getBounds(); if (bounds.right <= bounds.left || bounds.bottom <= bounds.top) { throw new Error('About logo has no actual render bounds'); }
          const nativeMode = (await delegator.getCurrentTopAbility()).context.config.colorMode;
          const expectedMode = mode === 'dark' ? ConfigurationConstant.ColorMode.COLOR_MODE_DARK : ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT;
          if (nativeMode !== expectedMode) { throw new Error('About page native theme disagrees with the saved setting'); }
          const screenshot = `${context.filesDir}/e2e-${ui.run}-about-${mode}.png`;
          if (!await ui.driver.screenCap(screenshot)) { throw new Error('Actual About screenshot failed'); }
          const file = await fileIo.open(screenshot, fileIo.OpenMode.READ_ONLY);
          const source = image.createImageSource(file.fd);
          let logoSamples = 0; let channelSpread = 0;
          try {
            const pixels = await source.createPixelMap({ desiredPixelFormat: image.PixelMapFormat.RGBA_8888 });
            try {
              const size = (await pixels.getImageInfo()).size; const bytes = new ArrayBuffer(size.width * size.height * 4);
              await pixels.readPixelsToBuffer(bytes); const rgba = new Uint8Array(bytes);
              const min: number[] = [255, 255, 255]; const max: number[] = [0, 0, 0];
              const width = bounds.right - bounds.left; const height = bounds.bottom - bounds.top;
              for (let y = Math.max(0, Math.ceil(bounds.top + height * 0.15)); y < Math.min(size.height, bounds.bottom - height * 0.15); y += 2) {
                for (let x = Math.max(0, Math.ceil(bounds.left + width * 0.15)); x < Math.min(size.width, bounds.right - width * 0.15); x += 2) {
                  const offset = (y * size.width + x) * 4;
                  for (let channel = 0; channel < 3; channel++) {
                    min[channel] = Math.min(min[channel], rgba[offset + channel]); max[channel] = Math.max(max[channel], rgba[offset + channel]);
                  }
                  logoSamples++;
                }
              }
              channelSpread = max.reduce((sum: number, value: number, index: number): number => sum + value - min[index], 0);
            } finally { await pixels.release(); }
          } finally { try { await source.release(); } finally { await fileIo.close(file); } }
          if (logoSamples < 100 || channelSpread < 90) { throw new Error('Actual screenshot has no visible logo detail inside the image area'); }
          await delegator.print(`[E2E_ABOUT_FRAME] ${JSON.stringify({ mode: mode, screenshot: screenshot, nativeMode: nativeMode, logoBounds: bounds })}`);
          await delegator.print(`[E2E_ABOUT_LOGO_PIXELS] ${JSON.stringify({ mode: mode, actualSamples: logoSamples, actualChannelSpread: channelSpread })}`);
          await ui.tap(ON.id('about-copy-version').inWindow(ABOUT_APP), 'native installed-version copy');
          await ui.required(ON.id('status-message').text('版本信息已复制').inWindow(ABOUT_APP), 'actual awaited system clipboard write acknowledgement');
          await ui.seek(ON.text(website).within(ON.id('about-website')).inWindow(ABOUT_APP), 'actual official website from public response');
          const mail = SnapshotJson.text(actual, 'mail').trim();
          if (mail) {
            await ui.seek(ON.text(mail).within(ON.id('about-mail')).inWindow(ABOUT_APP), 'actual public contact mail');
            await ui.tap(ON.id('about-copy-mail').inWindow(ABOUT_APP), 'normal public-mail clipboard copy');
            await ui.required(ON.id('status-message').text('邮箱已复制').inWindow(ABOUT_APP), 'actual public mail copy acknowledgement');
          }
          const partnerValue = actual['aboutPartners'];
          const partners = typeof partnerValue === 'string' ? JSON.parse(partnerValue as string) as Object : partnerValue;
          if (Array.isArray(partners)) {
            for (let index = 0; index < (partners as Object[]).length; index++) {
              const partner = SnapshotJson.object((partners as Object[])[index], 'actual partner');
              await ui.seek(ON.text(SnapshotJson.text(partner, 'name')).within(ON.id(`about-partner-${index}`)).inWindow(ABOUT_APP), 'actual public partner');
            }
          }
          let noticeIndex = 0;
          for (const key of ['aboutRecordNumber', 'aboutPoliceRecordNumber', 'aboutAlgorithmRecordNumber', 'aboutCopyright']) {
            if (!['1', 'true'].includes(String(actual[`${key}Show`]))) { continue; }
            const text = SnapshotJson.text(actual, key).trim(); if (!text) { continue; }
            await ui.value(ON.id(`about-notice-${noticeIndex}`).inWindow(ABOUT_APP), text, 'actual enabled public notice'); noticeIndex++;
          }
          const footerScroll = await ui.required(ON.id('about-panel').type('Scroll').inWindow(ABOUT_APP), 'actual About scroll before footer');
          await footerScroll.scrollToBottom(4000);
          const footer = await ui.required(ON.id('about-refresh').inWindow(ABOUT_APP), 'actual refresh control at the real scroll bottom');
          const footerBounds = await footer.getBounds(); const scrollBounds = await footerScroll.getBounds();
          const appWindow = await ui.driver.findWindow({ bundleName: ABOUT_APP });
          if (!appWindow) { throw new Error('Actual About window missing at the footer'); }
          const appBounds = await appWindow.getBounds(); const nativeWindow = await window.getLastWindow(context);
          const navInset = nativeWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_NAVIGATION_INDICATOR).bottomRect.height;
          if (scrollBounds.bottom > appBounds.bottom - navInset || footerBounds.top < scrollBounds.top || footerBounds.bottom > scrollBounds.bottom) {
            throw new Error('About refresh control extends beyond its actual scroll viewport or into system navigation');
          }
          await delegator.print(`[E2E_ABOUT_FOOTER_BOUNDS] ${JSON.stringify({ mode: mode, footerBounds: footerBounds, scrollBounds: scrollBounds, appBounds: appBounds, nativeNavigationInset: navInset })}`);
          await ui.tap(ON.id('about-refresh').inWindow(ABOUT_APP), 'real public metadata refresh');
          if (!await ui.driver.waitForComponent(ON.id('status-message').text('应用信息已刷新').inWindow(ABOUT_APP), 45000)) {
            throw new Error('Actual metadata refresh did not acknowledge its network response and cache flush');
          }
          await delegator.print(`[E2E_ABOUT_VERIFIED_MODE] ${JSON.stringify({ mode: mode, actualNotices: noticeIndex, actualInstalledVersion: installed,
            clipboardWriteAcknowledged: true, independentClipboardReadExecuted: false, browserNavigationExecuted: false })}`);
        }
      } catch (error) { errors.push(error as Error); }
      finally {
        try {
          await aboutSettings(ui); await ui.tap(ON.id(`settings-theme-${baseline.settings.themeMode}`).inWindow(ABOUT_APP), 'restore original theme after About');
          await ui.saveSettings(); await ui.tab(0);
          if (await read() !== raw || JSON.stringify(await SessionVault.read()) !== JSON.stringify(session)) {
            throw new Error('About E2E did not restore complete actual Preferences and Vault');
          }
        } catch (error) { errors.push(error as Error); }
      }
      if (errors.length) { throw new Error(errors.map((error: Error): string => error.message).join('; ')); }
      await delegator.print(`E2E_ABOUT_VERIFIED ${ui.run}`);
    });
  });
}
