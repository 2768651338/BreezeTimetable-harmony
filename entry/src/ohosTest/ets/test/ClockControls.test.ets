import { abilityDelegatorRegistry, ON } from '@kit.TestKit';
import { preferences } from '@kit.ArkData';
import { window } from '@kit.ArkUI';
import { describe, it } from '@ohos/hypium';
import { AppData } from '../../../main/ets/model/Models';
import { SnapshotCodec } from '../../../main/ets/services/SnapshotCodec';
import { SessionVault } from '../../../main/ets/services/SessionVault';
import { LocalOnlyUi } from './LocalOnlyUi';

function assertClockOnly(actual: AppData, baseline: AppData): void {
  actual.settings.clockStyle = baseline.settings.clockStyle; actual.settings.clockShowSeconds = baseline.settings.clockShowSeconds;
  actual.settings.themeMode = baseline.settings.themeMode;
  if (JSON.stringify(actual) !== JSON.stringify(baseline)) { throw new Error('Clock controls changed unrelated complete business data'); }
}

export default function clockControlsTest(): void {
  describe('YunshuClockControls', (): void => {
    it('actual_inline_styles_seconds_hide_lock_back_fullscreen_landscape_two_themes_and_restore', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi(); await ui.launch(); const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const context = (await delegator.getCurrentTopAbility()).context; const main = await window.getLastWindow(context);
      const originalOrientation = main.getPreferredOrientation();
      const read = async (): Promise<string> => {
        const prefs = await preferences.getPreferences(context, { name: 'yunshu_time_native' }); return await prefs.get('data', '') as string;
      };
      const raw = await read(); if (!raw) { throw new Error('Clock controls require actual persisted data'); }
      const baseline = SnapshotCodec.decode(raw); const session = await SessionVault.read();
      if (baseline.settings.autoSyncEnabled || baseline.settings.reminderEnabled) { throw new Error('Clock controls E2E requires automatic side effects disabled'); }
      const errors: Error[] = [];
      const saved = async (style: string, seconds: boolean): Promise<void> => {
        const deadline = Date.now() + 30000;
        while (true) {
          const actual = SnapshotCodec.decode(await read());
          if (actual.settings.clockStyle === style && actual.settings.clockShowSeconds === seconds) { assertClockOnly(actual, baseline); break; }
          if (Date.now() >= deadline) { throw new Error(`Actual clock settings did not persist: ${style}/${seconds}`); }
          await ui.driver.delayMs(150);
        }
        await ui.required(ON.id('clock-style-digital').enabled(true), 'clock persistence complete and controls re-enabled');
      };
      const restoreVisibleControls = async (): Promise<void> => {
        if (await ui.driver.findComponent(ON.id('clock-locked-cover'))) {
          await ui.tap(ON.id('clock-locked-cover'), 'normal tap reveals unlock'); await ui.tap(ON.id('clock-unlock'), 'normal clock unlock');
        }
        if (await ui.driver.findComponent(ON.id('clock-show-controls'))) { await ui.tap(ON.id('clock-show-controls'), 'show actual hidden controls'); }
        if (await ui.driver.findComponent(ON.id('clock-immersive').text('恢复窗口'))) { await ui.tap(ON.id('clock-immersive'), 'restore normal clock window'); }
      };
      try {
        for (const mode of ['light', 'dark']) {
          await ui.tab(3); await ui.tap(ON.id(`settings-theme-${mode}`), `actual ${mode} clock theme`); await ui.saveSettings(); await ui.tab(2);
          await ui.required(ON.id('clock-controls'), 'actual inline clock controls');
          if (context.config.colorMode !== (mode === 'light' ? 1 : 0)) { throw new Error('Actual native clock theme differs from the selected mode'); }
          const keepDeadline = Date.now() + 5000;
          while (!main.getWindowProperties().isKeepScreenOn) {
            if (Date.now() >= keepDeadline) { throw new Error('Actual clock window did not enable keep-screen-on'); } await ui.driver.delayMs(100);
          }
          for (const style of ['flip', 'analog', 'digital']) {
            const seconds = SnapshotCodec.decode(await read()).settings.clockShowSeconds;
            await ui.tap(ON.id(`clock-style-${style}`), `actual inline ${style} selection`); await saved(style, seconds);
            await ui.required(ON.id(style === 'digital' ? 'clock-time' : style === 'flip' ? 'clock-flip' : 'clock-analog'), 'actual selected clock face');
          }
          if (!SnapshotCodec.decode(await read()).settings.clockShowSeconds) { await ui.tap(ON.id('clock-seconds'), 'show seconds for actual toggle check'); await saved('digital', true); }
          await ui.tap(ON.id('clock-seconds'), 'hide actual clock seconds'); await saved('digital', false);
          const withoutSeconds = await (await ui.required(ON.id('clock-time'), 'actual no-seconds clock')).getText();
          if (!/^\d{2}:\d{2}$/.test(withoutSeconds)) { throw new Error('Actual digital clock still shows seconds after hiding them'); }
          await ui.tap(ON.id('clock-seconds'), 'show actual clock seconds'); await saved('digital', true);
          const withSeconds = await (await ui.required(ON.id('clock-time'), 'actual seconds clock')).getText();
          if (!/^\d{2}:\d{2}:\d{2}$/.test(withSeconds)) { throw new Error('Actual digital clock does not show seconds'); }
          await ui.tap(ON.id('clock-hide-controls'), 'hide only the native clock controls');
          if (await ui.driver.findComponent(ON.id('clock-controls'))) { throw new Error('Hidden clock controls still accept native focus'); }
          await ui.tap(ON.id('clock-show-controls'), 'normal accessible reveal of clock controls');
          const normalBounds = await (await ui.required(ON.id('clock-panel'), 'normal clock bounds')).getBounds();
          await ui.tap(ON.id('clock-immersive'), 'actual fullscreen clock');
          await ui.required(ON.id('clock-immersive').text('恢复窗口'), 'actual fullscreen toggle state');
          if (await ui.driver.findComponent(ON.id('tab-0')) || await ui.driver.findComponent(ON.id('page-title'))) { throw new Error('Fullscreen clock retained application navigation'); }
          const fullBounds = await (await ui.required(ON.id('clock-panel'), 'fullscreen clock bounds')).getBounds();
          if (fullBounds.bottom - fullBounds.top <= normalBounds.bottom - normalBounds.top) { throw new Error('Fullscreen clock did not gain actual viewport height'); }
          const lockedRaw = await read(); await ui.tap(ON.id('clock-lock'), 'actual clock lock');
          await ui.required(ON.id('clock-lock-status'), 'actual lock status');
          if (await ui.driver.findComponent(ON.id('clock-controls')) || await ui.driver.findComponent(ON.id('clock-unlock')) || await ui.driver.findComponent(ON.id('tab-0'))) {
            throw new Error('Locked clock retained editing/navigation controls or exposed unlock before interaction');
          }
          const beforeTick = await (await ui.required(ON.id('clock-time'), 'real locked clock')).getText(); await ui.driver.delayMs(1600);
          const afterTick = await (await ui.required(ON.id('clock-time'), 'real locked clock after time passed')).getText();
          if (beforeTick === afterTick || await read() !== lockedRaw) { throw new Error('Lock stopped real clock updates or changed persisted settings'); }
          await ui.driver.pressBack(); await ui.required(ON.id('clock-unlock'), 'system Back reveals actual unlock without leaving clock');
          await ui.tap(ON.id('clock-unlock'), 'actual unlock after Back'); await ui.required(ON.id('clock-controls'), 'clock editing controls restored after unlock');
          await ui.driver.pressBack(); await ui.required(ON.id('tab-0'), 'Back exits fullscreen and restores navigation');
          await ui.tap(ON.id('clock-lock'), 'lock again in normal presentation'); await ui.tap(ON.id('clock-locked-cover'), 'tap locked canvas to reveal unlock');
          await ui.tap(ON.id('clock-unlock'), 'tap-driven native unlock'); await ui.required(ON.id('tab-0'), 'normal navigation restored after unlock');
          const portraitPath = `${context.filesDir}/e2e-${ui.run}-clock-controls-${mode}-portrait.png`;
          if (!await ui.driver.screenCap(portraitPath)) { throw new Error('Actual portrait clock screenshot failed'); }
          await main.setPreferredOrientation(window.Orientation.LANDSCAPE);
          await ui.required(ON.id('clock-layout-wide'), 'real native landscape layout after actual window rotation');
          const rotated = main.getWindowProperties().windowRect;
          for (const style of ['digital', 'flip', 'analog']) {
            await ui.tap(ON.id(`clock-style-${style}`), `actual landscape ${style} selection`); await saved(style, true);
            const faceBounds = await (await ui.required(ON.id('clock-face'), 'actual landscape clock face')).getBounds();
            const viewport = await (await ui.required(ON.id('clock-face-scroll'), 'actual left landscape viewport')).getBounds();
            const coursesBounds = await (await ui.required(ON.id('clock-courses-scroll'), 'actual landscape course column')).getBounds();
            const nativeComponents = main.getUIContext().getComponentUtils();
            const nativeFace = nativeComponents.getRectangleById('clock-face');
            const nativeViewport = nativeComponents.getRectangleById('clock-face-scroll');
            const nativeTerm = nativeComponents.getRectangleById('clock-term');
            const nativeBottom = nativeViewport.windowOffset.y + nativeViewport.size.height;
            await delegator.print(`[E2E_CLOCK_NATIVE_LAYOUT] ${JSON.stringify({ mode: mode, style: style, face: nativeFace, viewport: nativeViewport, term: nativeTerm })}`);
            if (nativeFace.size.height <= 0 || nativeFace.windowOffset.y < nativeViewport.windowOffset.y ||
              nativeFace.windowOffset.y + nativeFace.size.height > nativeBottom + 1 ||
              nativeTerm.windowOffset.y + nativeTerm.size.height > nativeBottom + 1) {
              throw new Error(`Actual unclipped ${style} layout or term text extends beyond the native landscape viewport`);
            }
            if (rotated.width <= rotated.height || faceBounds.right > coursesBounds.left || faceBounds.top >= coursesBounds.bottom || coursesBounds.top >= faceBounds.bottom ||
              faceBounds.top < viewport.top || faceBounds.bottom > viewport.bottom || faceBounds.left < viewport.left || faceBounds.right > viewport.right) {
              throw new Error(`Actual ${style} clock face overflows its landscape viewport or overlaps the course column`);
            }
            if (await ui.driver.findComponent(ON.id('tab-0')) || await ui.driver.findComponent(ON.id('page-title'))) { throw new Error('Landscape clock retained space-consuming application navigation'); }
            const widePath = `${context.filesDir}/e2e-${ui.run}-clock-controls-${mode}-landscape-${style}.png`;
            if (!await ui.driver.screenCap(widePath)) { throw new Error('Actual landscape clock screenshot failed'); }
            await delegator.print(`[E2E_CLOCK_CONTROLS_MODE] ${JSON.stringify({ mode: mode, style: style, nativeColorMode: context.config.colorMode, normalBounds: normalBounds,
              fullBounds: fullBounds, actualRotatedWindow: rotated, actualClockColumn: faceBounds, actualClockViewport: viewport, actualCourseColumn: coursesBounds, portraitPath: portraitPath, landscapePath: widePath,
              nativeUnclippedFace: nativeFace, nativeUnclippedViewport: nativeViewport, nativeUnclippedTerm: nativeTerm,
              realLockedTimeBefore: beforeTick, realLockedTimeAfter: afterTick, nativeKeepScreenOn: main.getWindowProperties().isKeepScreenOn })}`);
          }
          await main.setPreferredOrientation(originalOrientation); await ui.required(ON.id('clock-layout-portrait'), 'actual original portrait orientation restored');
          await ui.tap(ON.id('clock-exit'), 'normal clock exit'); await ui.required(ON.id('add-course'), 'clock exit returns to timetable');
          const offDeadline = Date.now() + 5000;
          while (main.getWindowProperties().isKeepScreenOn) {
            if (Date.now() >= offDeadline) { throw new Error('Clock exit retained native keep-screen-on'); } await ui.driver.delayMs(100);
          }
        }
      } catch (error) { errors.push(error as Error); }
      finally {
        try {
          await main.setPreferredOrientation(originalOrientation); await restoreVisibleControls();
          if (await ui.driver.findComponent(ON.id('clock-panel'))) {
            await ui.tap(ON.id(`clock-style-${baseline.settings.clockStyle}`), 'restore original clock style through actual inline controls');
            await saved(baseline.settings.clockStyle, SnapshotCodec.decode(await read()).settings.clockShowSeconds);
            if (SnapshotCodec.decode(await read()).settings.clockShowSeconds !== baseline.settings.clockShowSeconds) {
              await ui.tap(ON.id('clock-seconds'), 'restore original seconds setting'); await saved(baseline.settings.clockStyle, baseline.settings.clockShowSeconds);
            }
            await ui.tap(ON.id('clock-exit'), 'normal final clock exit');
          } else {
            await ui.tab(2); await ui.tap(ON.id(`clock-style-${baseline.settings.clockStyle}`), 'restore original saved clock style');
            await saved(baseline.settings.clockStyle, SnapshotCodec.decode(await read()).settings.clockShowSeconds);
            if (SnapshotCodec.decode(await read()).settings.clockShowSeconds !== baseline.settings.clockShowSeconds) {
              await ui.tap(ON.id('clock-seconds'), 'restore original saved seconds'); await saved(baseline.settings.clockStyle, baseline.settings.clockShowSeconds);
            }
            await ui.tap(ON.id('clock-exit'), 'normal exit after clock restoration');
          }
          await ui.tab(3); await ui.tap(ON.id(`settings-theme-${baseline.settings.themeMode}`), 'restore original theme'); await ui.saveSettings(); await ui.tab(0);
          if (await read() !== raw || JSON.stringify(await SessionVault.read()) !== JSON.stringify(session) || main.getPreferredOrientation() !== originalOrientation || main.getWindowProperties().isKeepScreenOn) {
            throw new Error('Clock E2E did not restore complete Preferences, Vault, orientation, and ordinary window screen policy');
          }
          await delegator.print('[E2E_CLOCK_CONTROLS_RESTORED] exactPreferences=true exactVault=true originalOrientation=true nativeKeepScreenOn=false');
        } catch (error) { errors.push(error as Error); }
      }
      if (errors.length) { throw new Error(errors.map((error: Error): string => error.message).join('; ')); }
      await delegator.print(`E2E_CLOCK_CONTROLS_VERIFIED ${ui.run}`);
    });
  });
}
