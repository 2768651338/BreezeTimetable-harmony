import { abilityDelegatorRegistry, MatchPattern, ON } from '@kit.TestKit';
import { preferences } from '@kit.ArkData';
import { ConfigurationConstant } from '@kit.AbilityKit';
import { describe, it } from '@ohos/hypium';
import { AppData, ScheduleTemplate, dateText, weekDates } from '../../../main/ets/model/Models';
import { SnapshotCodec } from '../../../main/ets/services/SnapshotCodec';
import { LocalOnlyUi } from './LocalOnlyUi';
import { SessionVault } from '../../../main/ets/services/SessionVault';
import { HomeViewPreference } from '../../../main/ets/services/HomeViewPreference';
import { examSection } from '../../../main/ets/services/ExamSchedule';

async function savedThemeState(): Promise<AppData> {
  const ability = await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility();
  const store = await preferences.getPreferences(ability.context, { name: 'yunshu_time_native' });
  const raw = await store.get('data', '') as string;
  if (!raw) { throw new Error('Theme E2E requires actual saved business data'); }
  return SnapshotCodec.decode(raw);
}

export default function themeTest(): void {
  describe('YunshuThemes', (): void => {
    it('save_light_dark_system_render_native_tabs_and_restore_every_business_field', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi();
      await ui.launch();
      const homeTitle = await (await ui.required(ON.id('page-title'), 'current native home title')).getText();
      if (!homeTitle.trim()) { throw new Error('The native home title is empty'); }
      const titles: string[] = [homeTitle, '考试安排', '课程时钟', '设置'];
      const original = await savedThemeState();
      const originalVault = JSON.stringify(await SessionVault.read());
      const context = (await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility()).context;
      const originalMode = await HomeViewPreference.read(context);
      if (original.settings.autoSyncEnabled) { throw new Error('Theme E2E requires automatic cloud backup disabled'); }
      let failure: Error | null = null;
      try {
        for (const mode of ['light', 'dark', 'system']) {
          await ui.settingsEntry('appearance', 'theme');
          const headingBounds = await (await ui.required(ON.id('page-title'), 'actual theme heading')).getBounds();
          const optionBounds = await (await ui.required(ON.id('settings-theme-system'), 'first actual theme option')).getBounds();
          if (optionBounds.top < headingBounds.bottom ||
            optionBounds.top - headingBounds.bottom > 2 * (optionBounds.bottom - optionBounds.top)) {
            throw new Error('Short settings content is centered or overlaps its heading instead of starting below it');
          }
          await ui.tap(ON.id(`settings-theme-${mode}`), `select actual ${mode} theme`);
          await ui.saveSettings();
          const actual = await savedThemeState();
          if (actual.settings.themeMode !== mode) { throw new Error(`Native theme did not persist: ${mode}`); }
          actual.settings.themeMode = original.settings.themeMode;
          if (JSON.stringify(actual) !== JSON.stringify(original)) { throw new Error(`Theme selection changed unrelated business fields: ${mode}`); }
          for (const tab of [0, 1, 2, 3]) {
            await ui.tab(tab);
            await ui.value(ON.id('page-title'), titles[tab], 'page title updates with the active native tab');
            if (tab !== 0 && await ui.driver.findComponent(ON.id('page-subtitle'))) {
              throw new Error('A non-timetable page retained the timetable subtitle');
            }
            const ability = await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility();
            const expected = mode === 'dark' ? ConfigurationConstant.ColorMode.COLOR_MODE_DARK :
              ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT;
            if (mode !== 'system' && ability.context.config.colorMode !== expected) {
              throw new Error(`Actual native ability color mode differs from saved ${mode} theme`);
            }
            const path = `${ability.context.filesDir}/e2e-${ui.run}-theme-${mode}-tab-${tab}.png`;
            if (!await ui.driver.screenCap(path)) { throw new Error(`Native theme screenshot failed: ${mode}/${tab}`); }
            await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_THEME_SCREENSHOT] ${JSON.stringify({ mode: mode, tab: tab, path: path, nativeColorMode: ability.context.config.colorMode })}`);
          }
        }
        await ui.tap(ON.id('settings-category-transfer'), 'verify transfer header through actual settings entry');
        await ui.value(ON.id('page-title'), '导入与分享', 'actual transfer page title');
        await ui.tap(ON.id('header-back'), 'return normally from transfer');
        await ui.value(ON.id('page-title'), '设置', 'settings title after transfer return');
        await ui.tap(ON.id('settings-account'), 'verify account header through actual settings entry');
        await ui.value(ON.id('page-title'), '云枢账号', 'actual account page title');
        await ui.tap(ON.id('header-back'), 'return normally from account');
        await ui.value(ON.id('page-title'), '设置', 'settings title after account return');
      } catch (err) { failure = err as Error; }
      try {
        if (await ui.driver.findComponent(ON.id('settings-dirty'))) {
          await ui.tap(ON.id('settings-discard'), 'discard unfinished theme draft');
          await ui.tap(ON.id('settings-discard-confirm'), 'confirm unfinished theme draft discard');
        }
        await ui.settingsEntry('appearance', 'theme');
        await ui.tap(ON.id(`settings-theme-${original.settings.themeMode}`), 'restore original native theme');
        await ui.saveSettings();
        await ui.tab(0); await ui.tap(ON.id(`home-view-${originalMode}`), 'restore original home view');
        if (await HomeViewPreference.read(context) !== originalMode) { throw new Error('Theme cleanup did not restore the original home view'); }
        if (JSON.stringify(await savedThemeState()) !== JSON.stringify(original)) { throw new Error('Theme cleanup did not restore complete original business data'); }
        if (JSON.stringify(await SessionVault.read()) !== originalVault) { throw new Error('Theme navigation changed the original account vault'); }
        await abilityDelegatorRegistry.getAbilityDelegator().print('[E2E_THEMES_RESTORED] allBusinessFields=true vaultUnchanged=true originalEffectiveHomeMode=true');
      } catch (err) { throw new Error(`${failure ? failure.message + '; ' : ''}Theme restoration failed: ${(err as Error).message}`); }
      if (failure) { throw failure; }
      await abilityDelegatorRegistry.getAbilityDelegator().print(`E2E_THEMES_VERIFIED ${ui.run}`);
    });
  });
  describe('YunshuLayoutReview', (): void => {
    it('real_release_navigation_uncovered_dark_frames_and_complete_state_restore', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi(); await ui.launch();
      const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const context = (await delegator.getCurrentTopAbility()).context;
      const read = async (): Promise<string> => {
        const prefs = await preferences.getPreferences(context, { name: 'yunshu_time_native' });
        return await prefs.get('data', '') as string;
      };
      const raw = await read(); const original = SnapshotCodec.decode(raw);
      if (original.settings.autoSyncEnabled) { throw new Error('Layout review requires automatic backup disabled'); }
      const vault = JSON.stringify(await SessionVault.read()); const mode = await HomeViewPreference.read(context);
      const title = await (await ui.required(ON.id('page-title'), 'original layout week')).getText();
      const match = /^第(\d+)周$/.exec(title);
      if (!match) { throw new Error('Layout review requires the actual home week title'); }
      const originalWeek = Number(match[1]);
      const capture = async (name: string): Promise<void> => {
        if (!await ui.driver.waitForIdle(1000, 8000)) { throw new Error('Layout did not settle before actual frame capture'); }
        if (await ui.driver.findComponent(ON.id('week-picker-current')) || await ui.driver.findComponent(ON.text('选择周次'))) {
          throw new Error('The real week sheet still obscures the layout');
        }
        const path = `${context.filesDir}/e2e-${ui.run}-review-${name}.png`;
        if (!await ui.driver.screenCap(path)) { throw new Error('Actual layout frame capture failed'); }
        await delegator.print(`[E2E_LAYOUT_FRAME] kind=${name} path=${path}`);
      };
      let failure: Error | null = null;
      try {
        await ui.tap(ON.id('home-view-class'), 'actual class view for release navigation');
        const card = await ui.driver.findComponent(ON.id('course-card-', MatchPattern.STARTS_WITH).type('Button'));
        if (!card) { throw new Error('Actual visible course is required for the detail navigation check'); }
        await ui.tap(ON.id(await card.getId()), 'open an actual existing course');
        await ui.required(ON.id('course-detail-panel'), 'actual existing course details');
        if (!(await (await ui.required(ON.id('course-detail-title'), 'actual existing course title')).getText()).trim()) {
          throw new Error('The existing course detail title is empty');
        }
        await ui.tap(ON.id('course-detail-close'), 'close existing course details without editing');
        await ui.dismissed(ON.id('course-detail-panel'), 'existing course details closed');
        await ui.tap(ON.id('add-course'), 'open the real course creation menu');
        await ui.tap(ON.id('manual-add-course'), 'open the real manual course editor');
        await ui.seek(ON.id(`course-week-${original.settings.maxWeek}`), 'show the last actual teaching week');
        await ui.value(ON.id('course-week-label-10'), '10', 'two-digit teaching week label');
        for (let index = 0; index < 10; index++) {
          await ui.seek(ON.id(`course-color-${index}`), `actual palette color ${index + 1}`);
        }
        await ui.tap(ON.id('course-color-9'), 'select the tenth real course color without saving');
        await ui.value(ON.id('course-color-9'), '✓', 'tenth course color selection');
        await capture('editor-weeks-palette');
        await ui.tap(ON.text('取消'), 'cancel the real unsaved course draft');
        await ui.tap(ON.text('放弃'), 'confirm discarding only the unsaved course draft');
        await ui.dismissed(ON.id('course-save'), 'actual course editor closed');
        if (await read() !== raw) { throw new Error('Discarded palette selection changed actual saved business data'); }
        await delegator.print('[E2E_LAYOUT_EDITOR] tenColors=true tenthSelected=true draftDiscarded=true exactPreferences=true');
        await ui.tab(3);
        for (const category of ['timetable', 'appearance', 'transfer', 'tools', 'data', 'about']) {
          await ui.seek(ON.id(`settings-category-${category}`), `actual release settings category ${category}`);
        }
        await ui.tab(0); await ui.required(ON.id('week-picker'), 'actual return from settings');
        await delegator.print('[E2E_LAYOUT_NAVIGATION] existingCourseOpenClose=true settingsCategories=true settingsReturn=true');
        await ui.settingsEntry('appearance', 'theme'); await ui.tap(ON.id('settings-theme-dark'), 'real dark mode for layout review');
        await ui.saveSettings(); await ui.tab(0); await ui.tap(ON.id('home-view-class'), 'actual dark course view');
        await ui.required(ON.id('course-week-grid'), 'actual dark course grid'); await capture('dark-class');
        await ui.tap(ON.id('home-view-exam'), 'actual dark exam view');
        if (original.exams.length) {
          const exam = original.exams[0];
          const template = original.templates.find((item: ScheduleTemplate): boolean => item.id === original.settings.activeScheduleId) || original.templates[0];
          let targetWeek = 0; let targetDay = -1;
          for (let week = 1; week <= original.settings.maxWeek; week++) {
            const day = weekDates(original.settings, week).findIndex((date: Date): boolean => dateText(date) === exam.examDate);
            if (day >= 0) { targetWeek = week; targetDay = day; break; }
          }
          if (!targetWeek || !template) { throw new Error('The existing exam is outside the actual configured semester'); }
          await ui.tap(ON.id('week-picker'), 'select the existing exam week'); await ui.tap(ON.id(`week-choice-${targetWeek}`), 'actual existing exam week');
          await ui.dismissed(ON.id('week-picker-current'), 'actual review week sheet closed');
          const section = examSection(exam, template.times);
          const label = await ui.seek(ON.id(`exam-grid-label-${targetDay}-${section}`), 'actual existing exam label');
          const cell = await ui.required(ON.id(`exam-grid-cell-${targetDay}-${section}`), 'actual existing exam cell');
          const labelBounds = await label.getBounds(); const cellBounds = await cell.getBounds();
          if (labelBounds.top < cellBounds.top - 1 || labelBounds.bottom > cellBounds.bottom + 1 ||
            labelBounds.left < cellBounds.left - 1 || labelBounds.right > cellBounds.right + 1) {
            throw new Error('The actual exam label extends beyond its cell');
          }
        }
        await capture('dark-exam');
      } catch (error) { failure = error as Error; }
      try {
        if (await ui.driver.findComponent(ON.id('course-save'))) {
          await ui.tap(ON.text('取消'), 'cancel unfinished review course draft');
          await ui.tap(ON.text('放弃'), 'confirm unfinished review course draft discard');
          await ui.dismissed(ON.id('course-save'), 'review course editor closed for restore');
        }
        if (await ui.driver.findComponent(ON.id('week-picker-current'))) {
          await ui.driver.pressBack(); await ui.dismissed(ON.id('week-picker-current'), 'review sheet closed for restore');
        }
        if (await ui.driver.findComponent(ON.id('course-detail-close'))) { await ui.tap(ON.id('course-detail-close'), 'close read-only review details'); }
        if (await ui.driver.findComponent(ON.id('settings-dirty'))) {
          await ui.tap(ON.id('settings-discard'), 'discard only the unfinished review theme draft');
          await ui.tap(ON.id('settings-discard-confirm'), 'confirm unfinished review draft discard');
        }
        if (SnapshotCodec.decode(await read()).settings.themeMode !== original.settings.themeMode) {
          await ui.settingsEntry('appearance', 'theme'); await ui.tap(ON.id(`settings-theme-${original.settings.themeMode}`), 'restore original review theme'); await ui.saveSettings();
        }
        await ui.tab(0); await ui.tap(ON.id(`home-view-${mode}`), 'restore original review home mode');
        await ui.tap(ON.id('week-picker'), 'restore original review week'); await ui.tap(ON.id(`week-choice-${originalWeek}`), 'select original review week');
        await ui.dismissed(ON.id('week-picker-current'), 'review restore week sheet closed');
        if (await read() !== raw || JSON.stringify(await SessionVault.read()) !== vault || await HomeViewPreference.read(context) !== mode) {
          throw new Error('Layout review did not restore complete original business data and account state');
        }
        await delegator.print('[E2E_LAYOUT_RESTORED] exactPreferences=true exactVault=true originalEffectiveHomeMode=true originalViewedWeek=true');
      } catch (error) { throw new Error(`${failure ? failure.message + '; ' : ''}Layout review restore failed: ${(error as Error).message}`); }
      if (failure) { throw failure; }
      await delegator.print(`E2E_LAYOUT_REVIEW_VERIFIED ${ui.run}`);
    });
  });
}
