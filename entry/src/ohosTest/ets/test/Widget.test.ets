import { common } from '@kit.AbilityKit';
import { abilityDelegatorRegistry, Component, MatchPattern, ON, On, Rect } from '@kit.TestKit';
import { preferences } from '@kit.ArkData';
import { fileIo } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { formInfo, formProvider } from '@kit.FormKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { describe, it } from '@ohos/hypium';
import { cloneData } from '../../../main/ets/model/Models';
import { SnapshotCodec } from '../../../main/ets/services/SnapshotCodec';
import { SessionVault } from '../../../main/ets/services/SessionVault';
import { LocalOnlyUi } from './LocalOnlyUi';

const WIDGET_APP: string = 'com.yunshu.timetable';

class WidgetFrame {
  path: string = '';
  mean: number = 0;
  pixels: number = 0;
}

class WidgetPublication {
  available: boolean = true;
  forms: formInfo.RunningFormInfo[] = [];
  errorCode: number = 0;
}

async function widgetLog(stage: string, value: string): Promise<void> {
  await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_WIDGET_${stage}] ${value}`);
}

async function widgetEvidence(ui: LocalOnlyUi, context: common.UIAbilityContext, stage: string, inspect: boolean = false): Promise<void> {
  const path = `${context.filesDir}/e2e-${ui.run}-widget-${stage}.png`;
  await widgetLog('SCREENSHOT', JSON.stringify({ stage: stage, path: path, captured: await ui.driver.screenCap(path) }));
  if (!inspect) { return; }
  const active = await ui.driver.findWindow({ active: true });
  if (!active) { return; }
  const bundle = await active.getBundleName();
  const nodes = await ui.driver.findComponents(ON.inWindow(bundle));
  if (!nodes) { return; }
  const labels: string[] = ['晚风课表', '服务卡片', '添加到桌面', '今日课表', '应用库', '所有应用', '继续', '完成', '确定', '取消'];
  for (let index = 0; index < Math.min(nodes.length, 100); index++) {
    const node = nodes[index]; const text = await node.getText(); const description = await node.getDescription();
    await widgetLog('NODE', JSON.stringify({ bundle: bundle, type: await node.getType(), id: await node.getId(),
      label: labels.includes(text) ? text : '', textLength: text.length,
      knownDescription: labels.filter((label: string): boolean => description.includes(label)).join(','),
      descriptionLength: description.length, bounds: await node.getBounds(), clickable: await node.isClickable() }));
  }
}

async function widgetRaw(context: common.UIAbilityContext): Promise<string> {
  const prefs = await preferences.getPreferences(context, { name: 'yunshu_time_native' });
  const raw = await prefs.get('data', '') as string;
  if (!raw) { throw new Error('Widget E2E requires actual saved Preferences'); }
  return raw;
}

async function widgetIds(context: common.UIAbilityContext): Promise<string[]> {
  await preferences.removePreferencesFromCache(context, { name: 'yunshu_time_native_form_ids' });
  const prefs = await preferences.getPreferences(context, { name: 'yunshu_time_native_form_ids' });
  const value = JSON.parse(await prefs.get('timetable_form_ids_v1', '[]') as string) as string[];
  if (!Array.isArray(value) || value.some((id: string): boolean => typeof id !== 'string' || !id)) {
    throw new Error('Actual form extension ID file is invalid');
  }
  return value;
}

async function widgetDesktopForms(): Promise<WidgetPublication> {
  const observation = new WidgetPublication();
  try {
    observation.forms = (await formProvider.getPublishedRunningFormInfos()).filter((form: formInfo.RunningFormInfo): boolean =>
      form.bundleName === WIDGET_APP && form.moduleName === 'entry' && form.formLocation === formInfo.FormLocation.DESKTOP);
  } catch (error) {
    observation.errorCode = (error as BusinessError).code;
    if (observation.errorCode !== 16500100) { throw error as Error; }
    observation.available = false;
  }
  // Unavailable is deliberately distinct from an observed empty desktop list.
  // The genuine rendered card, course content, refresh and router remain required.
  await widgetLog('PUBLISHED', JSON.stringify(observation)); return observation;
}

async function widgetControl(ui: LocalOnlyUi, on: On, label: string, timeout: number = 15000): Promise<Component> {
  const found = await ui.driver.waitForComponent(on, timeout);
  if (!found || !await found.isEnabled()) { throw new Error(`Widget actual UI control missing: ${label}`); }
  const bounds = await found.getBounds();
  if (bounds.right <= bounds.left || bounds.bottom <= bounds.top) { throw new Error(`Widget control has no actual bounds: ${label}`); }
  return found;
}

export async function widgetHome(ui: LocalOnlyUi): Promise<string> {
  await ui.driver.pressHome();
  const idle = await ui.driver.waitForIdle(500, 5000);
  const bundle = 'com.ohos.sceneboard';
  const root = await widgetControl(ui, ON.id('SCBDesktop_Flex_Desktop').inWindow(bundle), 'observed native desktop surface');
  const bounds = await root.getBounds(); await ui.driver.delayMs(500);
  const stable = await (await widgetControl(ui, ON.id('SCBDesktop_Flex_Desktop').inWindow(bundle), 'stable native desktop surface')).getBounds();
  if (JSON.stringify(stable) !== JSON.stringify(bounds)) { throw new Error('Actual desktop geometry did not settle after Home'); }
  await widgetLog('DESKTOP', JSON.stringify({ bundle: bundle, bounds: stable, globalIdle: idle }));
  return bundle;
}

export async function widgetDesktopNode(ui: LocalOnlyUi, bundle: string, on: On, label: string): Promise<Component | undefined> {
  const root = await widgetControl(ui, ON.id('SCBDesktop_Flex_Desktop').inWindow(bundle), 'actual desktop paging surface');
  const bounds = await root.getBounds();
  for (let page = 0; page < 7; page++) {
    await ui.driver.waitForComponent(on.inWindow(bundle), 2000);
    const nodes = await ui.driver.findComponents(on.inWindow(bundle));
    if (nodes && nodes.length === 1) { return nodes[0]; }
    if (nodes && nodes.length > 1) { throw new Error(`Multiple actual launcher targets for ${label}`); }
    if (page < 6) {
      const width = bounds.right - bounds.left; const height = bounds.bottom - bounds.top;
      const from = page < 2 ? 0.85 : 0.15; const to = page < 2 ? 0.15 : 0.85;
      await ui.driver.swipe(Math.round(bounds.left + width * from), Math.round(bounds.top + height * 0.55),
        Math.round(bounds.left + width * to), Math.round(bounds.top + height * 0.55), 1200);
      await ui.driver.waitForIdle(500, 5000);
      await ui.driver.delayMs(1000);
    }
  }
  return undefined;
}

async function widgetAdd(ui: LocalOnlyUi, context: common.UIAbilityContext, small: boolean = false): Promise<void> {
  const bundle = await widgetHome(ui);
  await widgetEvidence(ui, context, 'desktop-before-add');
  const icon = await widgetDesktopNode(ui, bundle,
    ON.id('AppIconCommonView_com.yunshu.timetable.EntryAbility'), 'observed launcher icon for the actual EntryAbility');
  if (!icon) { throw new Error('Actual application icon absent after desktop search in both directions'); }
  await widgetLog('ADD_STAGE', 'actual application icon acquired; opening normal context menu');
  await icon.longClick();
  await widgetLog('ADD_STAGE', 'normal icon context menu requested; selecting actual card entry');
  await (await widgetControl(ui, ON.text('卡片').inWindow(bundle), 'observed QA24 launcher card entry')).click();
  await widgetLog('ADD_STAGE', 'normal card entry requested; waiting for actual picker add control');
  await widgetControl(ui, ON.id('SwiperLayout_AddToDesktopButton').inWindow(bundle), 'actual card picker ready after normal navigation');
  if (small) {
    const active = await ui.driver.findWindow({ active: true });
    if (!active) { throw new Error('Actual card picker window unavailable'); }
    const bounds = await active.getBounds(); let selected = false;
    for (let page = 0; page < 3; page++) {
      const titles = await ui.driver.findComponents(ON.text('课表小卡片').inWindow(bundle));
      for (const title of titles || []) {
        const rect = await title.getBounds();
        if (rect.left >= bounds.left && rect.right <= bounds.right && rect.top >= bounds.top && rect.bottom <= bounds.bottom) { selected = true; }
      }
      if (selected) { break; }
      if (page < 2) {
        const width = bounds.right - bounds.left; const height = bounds.bottom - bounds.top;
        await ui.driver.swipe(Math.round(bounds.left + width * 0.8), Math.round(bounds.top + height * 0.62),
          Math.round(bounds.left + width * 0.2), Math.round(bounds.top + height * 0.62), 1000);
        await ui.driver.waitForIdle(500, 5000);
      }
    }
    if (!selected) { throw new Error('The actual 2x2 small-card page was not visible; no add was requested'); }
    await widgetEvidence(ui, context, 'small-selected-before-add');
  }
  await (await widgetControl(ui, ON.id('SwiperLayout_AddToDesktopButton').inWindow(bundle), 'observed QA24 add-to-desktop button')).click();
  await ui.driver.delayMs(800);
  await widgetEvidence(ui, context, 'after-add-click');
  const deadline = Date.now() + 30000;
  while (Date.now() < deadline) {
    if (small) {
      const actual = await formProvider.getPublishedRunningFormInfos();
      if (actual.some((form: formInfo.RunningFormInfo): boolean => form.bundleName === WIDGET_APP && form.formName === 'TimetableSmallCard' &&
        form.dimension === formInfo.FormDimension.Dimension_2_2 && form.formLocation === formInfo.FormLocation.DESKTOP)) {
        await widgetLog('SMALL_ADD_PUBLISHED', JSON.stringify(actual.filter((form: formInfo.RunningFormInfo): boolean => form.bundleName === WIDGET_APP)));
        if (await ui.driver.findComponent(ON.id('SwiperLayout_AddToDesktopButton'))) { await ui.driver.pressBack(); }
        return;
      }
      await ui.driver.delayMs(500); continue;
    }
    if (!await ui.driver.findComponent(ON.id('SwiperLayout_AddToDesktopButton'))) {
      await widgetLog('ADD_CLICK_COMPLETED', JSON.stringify(await widgetDesktopForms())); return;
    }
    await ui.driver.delayMs(200);
  }
  throw new Error('Add-to-desktop was clicked once, but no actual published DESKTOP form was observed; previews are excluded and no duplicate add attempted');
}

async function widgetTitle(ui: LocalOnlyUi): Promise<Component> {
  const bundle = await widgetHome(ui);
  const title = await ui.driver.waitForComponent(ON.text('今日课表'), 3000);
  if (title) { return title; }
  const found = await widgetDesktopNode(ui, bundle, ON.text('今日课表'), 'actual native timetable card');
  if (!found) { throw new Error('Actual native timetable card not found after desktop search in both directions'); }
  return found;
}

async function widgetFrame(ui: LocalOnlyUi, context: common.UIAbilityContext, bounds: Rect, mode: string): Promise<WidgetFrame> {
  const frame = new WidgetFrame(); frame.path = `${context.filesDir}/e2e-${ui.run}-widget-${mode}.png`;
  if (!await ui.driver.screenCap(frame.path)) { throw new Error('Actual desktop screenshot failed'); }
  const file = await fileIo.open(frame.path, fileIo.OpenMode.READ_ONLY);
  const source = image.createImageSource(file.fd);
  try {
    const options: image.DecodingOptions = { desiredPixelFormat: image.PixelMapFormat.RGBA_8888 };
    const pixels = await source.createPixelMap(options);
    try {
      const info = await pixels.getImageInfo(); const buffer = new ArrayBuffer(info.size.width * info.size.height * 4);
      await pixels.readPixelsToBuffer(buffer); const rgba = new Uint8Array(buffer); let sum = 0;
      const left = Math.max(0, Math.floor(bounds.left)); const right = Math.min(info.size.width, Math.ceil(bounds.right));
      const top = Math.max(0, Math.floor(bounds.top)); const bottom = Math.min(info.size.height, Math.ceil(bounds.bottom));
      for (let y = top; y < bottom; y += 2) {
        for (let x = left; x < right; x += 2) {
          const offset = (y * info.size.width + x) * 4;
          sum += rgba[offset] * 0.2126 + rgba[offset + 1] * 0.7152 + rgba[offset + 2] * 0.0722; frame.pixels++;
        }
      }
      if (frame.pixels < 20) { throw new Error('Actual card title has too few decoded pixels for visual comparison'); }
      frame.mean = sum / frame.pixels;
    } finally { await pixels.release(); }
  } finally { try { await source.release(); } finally { await fileIo.close(file); } }
  await widgetLog('FRAME', JSON.stringify({ mode: mode, path: frame.path, mean: frame.mean, pixels: frame.pixels })); return frame;
}

export async function widgetTheme(ui: LocalOnlyUi, mode: string): Promise<void> {
  await abilityDelegatorRegistry.getAbilityDelegator().startAbility({ bundleName: WIDGET_APP, moduleName: 'entry', abilityName: 'EntryAbility' });
  await ui.required(ON.id('tab-0').inWindow(WIDGET_APP), 'genuine application after desktop');
  await ui.tab(3); await ui.tap(ON.id(`settings-theme-${mode}`).inWindow(WIDGET_APP), `actual widget refresh via ${mode} settings`);
  await ui.saveSettings();
}

export default function widgetTest(): void {
  describe('YunshuWidgetSmallAdd', (): void => {
    it('real_launcher_selects_2x2_once_then_requires_actual_DESKTOP_publication_and_preserves_original_wide_card', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi(); await ui.launch(); const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const context = (await delegator.getCurrentTopAbility()).context; const raw = await widgetRaw(context); const vault = JSON.stringify(await SessionVault.read());
      const before = await widgetDesktopForms();
      if (!before.available) { throw new Error('Desktop publication is unavailable; no add will be attempted with an unknown initial state'); }
      const existing = before.forms.filter((form: formInfo.RunningFormInfo): boolean => form.formName === 'TimetableSmallCard' && form.dimension === formInfo.FormDimension.Dimension_2_2);
      if (existing.length > 1) { throw new Error('Multiple small cards already exist; no duplicate add will be attempted'); }
      try {
        if (!existing.length) { await widgetAdd(ui, context, true); }
        const after = await widgetDesktopForms();
        if (!after.available || after.forms.filter((form: formInfo.RunningFormInfo): boolean => form.formName === 'TimetableSmallCard' && form.dimension === formInfo.FormDimension.Dimension_2_2).length !== 1 ||
          before.forms.some((form: formInfo.RunningFormInfo): boolean => !after.forms.some((actual: formInfo.RunningFormInfo): boolean => actual.formId === form.formId && actual.formName === form.formName && actual.dimension === form.dimension))) {
          throw new Error('Actual small-card desktop publication did not preserve all original desktop forms');
        }
      } catch (error) {
        await widgetLog('SMALL_ADD_FAILURE', JSON.stringify({ code: (error as BusinessError).code, message: (error as Error).message }));
        await widgetEvidence(ui, context, 'small-add-failure', true);
        throw error as Error;
      } finally {
        await delegator.startAbility({ bundleName: WIDGET_APP, moduleName: 'entry', abilityName: 'EntryAbility' });
        await ui.required(ON.id('tab-0'), 'normal app after actual launcher addition');
        if (await widgetRaw(context) !== raw || JSON.stringify(await SessionVault.read()) !== vault) { throw new Error('Native launcher addition changed saved business data or Vault'); }
      }
      await delegator.print(`E2E_WIDGET_SMALL_ADD_VERIFIED ${ui.run}`);
    });
  });
  describe('YunshuWidget', (): void => {
    it('system_launcher_add_live_form_refresh_by_actual_theme_and_click_open_then_restore', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi(); await ui.launch(); const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const context = (await delegator.getCurrentTopAbility()).context;
      const beforeRaw = await widgetRaw(context); const before = SnapshotCodec.decode(beforeRaw); const session = await SessionVault.read();
      if (before.settings.autoSyncEnabled || before.settings.reminderEnabled || !before.courses.length) {
        throw new Error('Widget E2E needs real courses and autoSync/reminders disabled');
      }
      const errors: Error[] = []; let originalForms = -1; let actualForms = -1; let cardRendered = false;
      try {
        const initial = await widgetDesktopForms();
        originalForms = initial.available ? initial.forms.length : -1;
        let existing = originalForms > 0;
        if (!initial.available) {
          const bundle = await widgetHome(ui);
          existing = (await widgetDesktopNode(ui, bundle, ON.text('今日课表'), 'existing actual desktop card')) !== undefined;
        }
        await widgetTheme(ui, 'light');
        if (!existing) { await widgetAdd(ui, context); }
        const lightTitle = await widgetTitle(ui);
        let courseVisible = false;
        for (const course of before.courses) {
          if (await ui.driver.findComponent(ON.text(course.name, MatchPattern.CONTAINS))) { courseVisible = true; break; }
        }
        if (!courseVisible) { throw new Error('Real native card did not expose any actual saved course name'); }
        cardRendered = true;
        const light = await widgetFrame(ui, context, await lightTitle.getBounds(), 'light');
        await lightTitle.click();
        await ui.required(ON.id('tab-0').inWindow(WIDGET_APP), 'card router action actually opened the application');
        await widgetTheme(ui, 'dark');
        const darkTitle = await widgetTitle(ui);
        const dark = await widgetFrame(ui, context, await darkTitle.getBounds(), 'dark');
        if (light.mean - dark.mean < 20) { throw new Error('Actual desktop form did not visibly refresh from the real light-to-dark save'); }
        const published = await widgetDesktopForms(); actualForms = published.available ? published.forms.length : -1;
        if ((published.available && actualForms === 0) || !(await widgetIds(context)).length) {
          throw new Error('Actual rendered card lacks owned native IDs or contradicts an available publication query');
        }
        await widgetLog('LIVE', JSON.stringify({ originalForms: originalForms, actualForms: actualForms, actualCourseVisible: courseVisible, themeRefreshed: true, clickOpenedApp: true }));
      } catch (error) {
        errors.push(error as Error);
        await widgetLog('FAILURE', JSON.stringify({ code: (error as BusinessError).code, message: (error as Error).message }));
        try { await widgetEvidence(ui, context, 'failure', true); } catch (captureError) { errors.push(captureError as Error); }
      }
      finally {
        try {
          await widgetTheme(ui, before.settings.themeMode);
          if (await widgetRaw(context) !== beforeRaw) { throw new Error('Widget test did not restore complete actual Preferences'); }
          if (JSON.stringify(await SessionVault.read()) !== JSON.stringify(session)) { throw new Error('Widget test changed actual Vault'); }
          const published = await widgetDesktopForms(); actualForms = published.available ? published.forms.length : -1;
          await widgetLog('CLEANUP', JSON.stringify({ fullPreferencesRestored: true, vaultUnchanged: true, nativeCardKept: cardRendered,
            publishedQueryAvailable: published.available, actualForms: actualForms }));
        } catch (cleanupError) { errors.push(cleanupError as Error); }
      }
      if (errors.length === 1) { throw errors[0]; }
      if (errors.length) { throw new Error(errors.map((error: Error): string => error.message).join('; ')); }
      await delegator.print(`E2E_WIDGET_VERIFIED ${ui.run}`);
    });
  });
  describe('YunshuWidgetRecovery', (): void => {
    it('restore_explicit_observed_original_theme_through_normal_settings_after_interruption', 0, async (): Promise<void> => {
      const mode = abilityDelegatorRegistry.getArguments().parameters['-s e2eThemeRestoreMode'];
      if (!['light', 'dark', 'system'].includes(mode)) { throw new Error('Supply the original theme observed before the interrupted test'); }
      const ui = new LocalOnlyUi(); await ui.launch();
      const context = (await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility()).context;
      const before = SnapshotCodec.decode(await widgetRaw(context)); const session = await SessionVault.read();
      if (before.settings.autoSyncEnabled || before.settings.reminderEnabled) { throw new Error('Recovery requires automatic cloud and reminders disabled'); }
      const expected = cloneData(before); expected.settings.themeMode = mode;
      await widgetTheme(ui, mode);
      if (JSON.stringify(SnapshotCodec.decode(await widgetRaw(context))) !== JSON.stringify(expected) ||
        JSON.stringify(await SessionVault.read()) !== JSON.stringify(session)) {
        throw new Error('Normal theme recovery changed unrelated actual Preferences or Vault');
      }
      await abilityDelegatorRegistry.getAbilityDelegator().print(`E2E_WIDGET_RECOVERY_VERIFIED ${ui.run}`);
    });
  });
}
