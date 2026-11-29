import { abilityDelegatorRegistry, MatchPattern, ON, Rect } from '@kit.TestKit';
import { preferences } from '@kit.ArkData';
import { formInfo, formProvider } from '@kit.FormKit';
import { describe, it } from '@ohos/hypium';
import { AppData, Course, dateText } from '../../../main/ets/model/Models';
import { SnapshotCodec } from '../../../main/ets/services/SnapshotCodec';
import { SessionVault } from '../../../main/ets/services/SessionVault';
import { WidgetDisplayPreference } from '../../../main/ets/services/WidgetDisplayPreference';
import { courseOccurrences, CourseOccurrence } from '../../../main/ets/services/ReminderService';
import { LocalOnlyUi } from './LocalOnlyUi';
import { widgetHome, widgetDesktopNode, widgetTheme } from './Widget.test';

interface WidgetNativeText { text: string; bounds: Rect; }
interface WidgetNativeRow { top: number; values: string[]; }

export default function widgetDisplayTest(): void {
  describe('YunshuWidgetDisplayProbe', (): void => {
    it('capture_real_small_list_native_text_and_row_nodes_then_restore_without_creating_any_course', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi(); await ui.launch(); const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const context = (await delegator.getCurrentTopAbility()).context; const original = WidgetDisplayPreference.read(context);
      const prefs = await preferences.getPreferences(context, { name: 'yunshu_time_native' }); const raw = await prefs.get('data', '') as string;
      const vault = JSON.stringify(await SessionVault.read());
      const open = async (): Promise<void> => {
        await delegator.startAbility({ bundleName: 'com.yunshu.timetable', moduleName: 'entry', abilityName: 'EntryAbility' });
        await ui.required(ON.id('page-title'), 'foreground app header after normal activation');
        if (await ui.driver.findComponent(ON.id('page-title').text('桌面课表卡片'))) { await ui.tap(ON.type('Button').text('‹ 返回'), 'normal observed widget return'); }
        await ui.required(ON.id('tab-0'), 'normal app for widget observation'); await ui.tab(3);
        await ui.tap(ON.text('桌面课表卡片'), 'normal observed widget settings');
      };
      try {
        await open(); await ui.tap(ON.id('widget-mode-list'), 'observe actual saved-course list');
        await ui.required(ON.id('status-message').text('桌面卡片设置已保存'), 'real list preference and provider update');
        const desktop = await widgetHome(ui); const card = await widgetDesktopNode(ui, desktop, ON.id('timetable-small-card'), 'actual small list observation');
        if (!card) { throw new Error('No actual small card to observe'); }
        const bounds = await card.getBounds();
        const path = `${context.filesDir}/e2e-${ui.run}-widget-list-probe.png`;
        if (!await ui.driver.screenCap(path)) { throw new Error('Actual small list observation capture failed'); }
        await delegator.print(`[E2E_WIDGET_LIST_PROBE_FRAME] ${JSON.stringify({ path: path, bounds: bounds })}`);
        for (const type of ['Text', 'Row']) {
          const nodes = await ui.driver.findComponents(ON.type(type).inWindow(desktop));
          for (const node of nodes || []) {
            const rect = await node.getBounds();
            if (rect.left >= bounds.left && rect.right <= bounds.right && rect.top >= bounds.top && rect.bottom <= bounds.bottom) {
              await delegator.print(`[E2E_WIDGET_LIST_PROBE_NODE] ${JSON.stringify({ type: type, id: await node.getId(), text: await node.getText(), description: await node.getDescription(), bounds: rect })}`);
            }
          }
        }
      } finally {
        await open(); await ui.tap(ON.id(`widget-mode-${original.smallMode}`), 'restore actual original small-card mode');
        await ui.required(ON.id('status-message').text('桌面卡片设置已保存'), 'original effective mode restored');
        await ui.tap(ON.type('Button').text('‹ 返回'), 'normal observed settings return'); await ui.tab(0);
        const restored = WidgetDisplayPreference.read(context);
        if (restored.smallMode !== original.smallMode || restored.maxCourses !== original.maxCourses || await prefs.get('data', '') !== raw || JSON.stringify(await SessionVault.read()) !== vault) { throw new Error('Observation changed actual saved business, Vault or original effective display preferences'); }
      }
      await delegator.print(`E2E_WIDGET_LIST_PROBE_CAPTURED ${ui.run}`);
    });
  });
  describe('YunshuWidgetDisplay', (): void => {
    it('real_2x2_desktop_next_list_3_4_5_actual_rows_settings_bounds_router_and_full_owned_course_cleanup', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi(); await ui.launch(); const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const context = (await delegator.getCurrentTopAbility()).context;
      const read = async (): Promise<string> => {
        const prefs = await preferences.getPreferences(context, { name: 'yunshu_time_native' }); return await prefs.get('data', '') as string;
      };
      const raw = await read(); const baseline = SnapshotCodec.decode(raw); const vault = JSON.stringify(await SessionVault.read());
      const original = WidgetDisplayPreference.read(context); const names = [1, 2, 3, 4, 5].map((index: number): string => ui.name(`W${index}`));
      const forms = (await formProvider.getPublishedRunningFormInfos()).filter((form: formInfo.RunningFormInfo): boolean => form.bundleName === 'com.yunshu.timetable' && form.formLocation === formInfo.FormLocation.DESKTOP);
      await delegator.print(`[E2E_WIDGET_DISPLAY_PUBLICATION] ${JSON.stringify(forms)}`);
      if (!forms.some((form: formInfo.RunningFormInfo): boolean => form.formName === 'TimetableSmallCard' && form.dimension === formInfo.FormDimension.Dimension_2_2) ||
        !forms.some((form: formInfo.RunningFormInfo): boolean => form.formName === 'TimetableCard')) { throw new Error('Actual desktop must contain the genuine 2x2 and original wide forms before mutation acceptance'); }
      if (baseline.settings.autoSyncEnabled || baseline.settings.reminderEnabled || baseline.courses.some((course: Course): boolean => names.includes(course.name))) {
        throw new Error('Widget display acceptance requires automatic operations off and fresh owned course names');
      }
      const home = async (): Promise<void> => {
        await delegator.startAbility({ bundleName: 'com.yunshu.timetable', moduleName: 'entry', abilityName: 'EntryAbility' });
        // A failed owned course draft has its own editor rather than the main header.
        await ui.driver.waitForComponent(ON.id('page-title'), 1200);
        for (let attempt = 0; attempt < 3 && await ui.driver.findComponent(ON.id('course-save')); attempt++) {
          await ui.driver.pressBack();
          if (await ui.driver.waitForComponent(ON.text('放弃本次编辑？'), 1000)) { await ui.tap(ON.text('放弃'), 'discard only this unfinished acceptance course draft'); }
        }
        await ui.required(ON.id('page-title'), 'foreground app header after unfinished owned draft handling');
        if (await ui.driver.findComponent(ON.id('page-title').text('桌面课表卡片'))) { await ui.tap(ON.type('Button').text('‹ 返回'), 'normal widget settings return'); }
        await ui.required(ON.id('tab-0'), 'normal app navigation'); await ui.tab(0);
      };
      const settings = async (): Promise<void> => {
        await home(); await ui.tab(3); await ui.tap(ON.text('桌面课表卡片'), 'normal widget settings entry');
        await ui.required(ON.id('widget-count-value'), 'actual widget settings controls');
      };
      const saved = async (): Promise<void> => {
        await ui.required(ON.id('status-message').text('桌面卡片设置已保存'), 'real preference write and actual form refresh acknowledged');
        await ui.required(ON.id('widget-mode-list').enabled(true), 'widget preference action complete');
      };
      const count = async (value: number): Promise<void> => {
        const current = WidgetDisplayPreference.read(context).maxCourses;
        for (let step = current; step !== value; step += value > current ? 1 : -1) {
          await ui.tap(ON.id(value > current ? 'widget-count-increase' : 'widget-count-decrease'), 'normal bounded widget count step'); await saved();
        }
        await ui.required(ON.id('widget-count-value').text(`${value} 门`), 'visible exact widget count');
        if (WidgetDisplayPreference.read(context).maxCourses !== value) { throw new Error('Actual flushed widget preference differs from the native count control'); }
      };
      const inside = (inner: Rect, outer: Rect): boolean => inner.left >= outer.left && inner.top >= outer.top && inner.right <= outer.right && inner.bottom <= outer.bottom;
      const verifyRows = async (desktop: string, bounds: Rect, expected: CourseOccurrence[], small: boolean): Promise<number> => {
        const body = await ui.required(ON.id(small ? 'timetable-small-list' : 'timetable-wide-list').inWindow(desktop), 'actual native list clipping container');
        const listBounds = await body.getBounds();
        if (!inside(listBounds, bounds) || listBounds.bottom <= listBounds.top) { throw new Error('Actual native list container does not fit its card'); }
        const texts: WidgetNativeText[] = [];
        for (const node of await ui.driver.findComponents(ON.type('Text').inWindow(desktop)) || []) {
          const rect = await node.getBounds();
          if (inside(rect, listBounds) && rect.right > rect.left && rect.bottom > rect.top) { texts.push({ text: await node.getText(), bounds: rect }); }
        }
        const actual: WidgetNativeRow[] = [];
        for (const node of await ui.driver.findComponents(ON.type('Row').inWindow(desktop)) || []) {
          const rect = await node.getBounds();
          if (!inside(rect, listBounds) || rect.right <= rect.left || rect.bottom <= rect.top) { continue; }
          const cells = texts.filter((item: WidgetNativeText): boolean => inside(item.bounds, rect));
          const times = cells.filter((item: WidgetNativeText): boolean => /^\d{2}:\d{2}(–\d{2}:\d{2})?$/.test(item.text));
          if (!times.length) { continue; }
          if (times.length !== 1 || cells.length !== 2) { throw new Error('Actual native course row has missing, duplicate or unexpected visible text cells'); }
          const names = cells.filter((item: WidgetNativeText): boolean => item !== times[0]);
          actual.push({ top: rect.top, values: [names[0].text, times[0].text] });
        }
        actual.sort((left: WidgetNativeRow, right: WidgetNativeRow): number => left.top - right.top);
        const values = actual.map((row: WidgetNativeRow): string[] => row.values);
        const wanted = expected.map((item: CourseOccurrence): string[] => [item.course.name, small ? item.startText : `${item.startText}–${item.endText}`]);
        await delegator.print(`[E2E_WIDGET_NATIVE_ROWS] ${JSON.stringify({ small: small, actual: values, expected: wanted, cardBounds: bounds, listBounds: listBounds })}`);
        if (JSON.stringify(values) !== JSON.stringify(wanted)) { throw new Error(`Actual ${small ? '2x2' : 'wide'} native name/time rows lost, clipped, reordered, duplicated or exceeded the selected capacity`); }
        return actual.length;
      };
      const capture = async (stage: string): Promise<void> => {
        const path = `${context.filesDir}/e2e-${ui.run}-widget-display-${stage}.png`;
        if (!await ui.driver.screenCap(path)) { throw new Error('Actual widget display frame capture failed'); }
        await delegator.print(`[E2E_WIDGET_DISPLAY_FRAME] ${JSON.stringify({ stage: stage, path: path })}`);
      };
      const errors: Error[] = []; let mutated = false;
      try {
        // Establish real publication and usable native card selectors before
        // creating any course or changing presentation preferences.
        const initialDesktop = await widgetHome(ui);
        if (!await widgetDesktopNode(ui, initialDesktop, ON.id('timetable-small-card'), 'published small-card preflight') ||
          !await widgetDesktopNode(ui, initialDesktop, ON.id('timetable-wide-card'), 'original wide-card preflight')) {
          throw new Error('Actual desktop card roots unavailable; mutation acceptance stopped before creating courses');
        }
        // Exercise a real warm route from a subpage before creating any course.
        await settings();
        const routeDesktop = await widgetHome(ui);
        const routeCard = await widgetDesktopNode(ui, routeDesktop, ON.id('timetable-small-card'), 'small-card warm router preflight');
        if (!routeCard) { throw new Error('Actual small card unavailable for navigation preflight'); }
        await routeCard.click(); await ui.required(ON.id('tab-0'), 'actual card returns from settings to timetable before mutations');
        await home();
        const day = ['周日', '周一', '周二', '周三', '周四', '周五', '周六'][new Date().getDay()];
        const template = baseline.templates.find((item): boolean => item.id === baseline.settings.activeScheduleId);
        if (!template) { throw new Error('Actual template unavailable'); }
        mutated = true;
        for (const name of names) {
          await ui.tap(ON.id('add-course'), 'create actual owned desktop acceptance course through native form');
          await ui.fill(ON.id('course-input-name'), name, 'owned widget course name');
          await ui.tap(ON.type('Button').text(day, MatchPattern.STARTS_WITH), 'actual current weekday');
          await ui.tap(ON.id('course-sections-clear'), 'select the actual full-day course range');
          for (const time of template.times) { await ui.tap(ON.id(`course-section-${time.index}`), 'actual native section selection'); }
          await ui.tap(ON.type('Button').text('全选'), 'all real teaching weeks'); await ui.saveCourse();
        }
        const current = SnapshotCodec.decode(await read());
        if (current.courses.filter((course: Course): boolean => names.includes(course.name)).length !== 5) { throw new Error('Five actual native form courses were not saved'); }
        const today = courseOccurrences(current).filter((item: CourseOccurrence): boolean => dateText(new Date(item.startTime)) === dateText(new Date()));
        const rows = today;
        if (rows.length < 5) { throw new Error('Actual today timetable cannot exercise the five-row native display'); }
        await widgetTheme(ui, 'light');
        for (const limit of [3, 4, 5]) {
          if (limit === 5) { await home(); await widgetTheme(ui, 'dark'); }
          await settings(); await ui.tap(ON.id('widget-mode-list'), 'actual small card today-list mode'); await saved(); await count(limit);
          if ((await (await ui.required(ON.id('widget-count-decrease'), 'lower count boundary')).isEnabled()) !== (limit > 3) ||
            (await (await ui.required(ON.id('widget-count-increase'), 'upper count boundary')).isEnabled()) !== (limit < 5)) { throw new Error('Native 3-5 preference boundary permits an invalid step'); }
          const desktop = await widgetHome(ui);
          const small = await widgetDesktopNode(ui, desktop, ON.id('timetable-small-card'), 'actual published 2x2 card');
          if (!small) { throw new Error('Genuine published 2x2 card is not visible on the actual desktop'); }
          const bounds = await small.getBounds();
          const actualCount = await verifyRows(desktop, bounds, rows.slice(0, limit), true);
          await capture(`list-${limit}`);
          await delegator.print(`[E2E_WIDGET_DISPLAY_ROWS] actualNativeRows=${actualCount} configured=${limit} everyTextWithinActualSmallCard=true`);
          const wide = await widgetDesktopNode(ui, desktop, ON.id('timetable-wide-card'), 'original real wide desktop card');
          if (!wide) { throw new Error('Original actual wide desktop card disappeared'); }
          await verifyRows(desktop, await wide.getBounds(), rows.slice(0, 6), false);
          await capture(`wide-${limit}`);
        }
        await settings(); await ui.tap(ON.id('widget-mode-next'), 'actual small card next-class mode'); await saved();
        const next = today.find((item: CourseOccurrence): boolean => item.endTime > Date.now());
        const desktop = await widgetHome(ui); const small = await widgetDesktopNode(ui, desktop, ON.id('timetable-small-card'), 'actual next-class 2x2 card');
        if (!small) { throw new Error('Actual 2x2 next-class card unavailable'); }
        if (next) {
          const bounds = await small.getBounds(); const candidates = await ui.driver.findComponents(ON.text(next.course.name).inWindow(desktop)); let found = false;
          for (const node of candidates || []) { if (inside(await node.getBounds(), bounds)) { found = true; } }
          if (!found) { throw new Error('Actual next-class title is absent from the native small card'); }
        }
        await capture('next'); await small.click(); await ui.required(ON.id('tab-0'), 'actual small-card router opens the product');
      } catch (error) {
        errors.push(error as Error);
        await delegator.print(`[E2E_WIDGET_DISPLAY_FAILURE] ${(error as Error).message}`);
        try { await capture('failure-before-cleanup'); } catch (captureError) { errors.push(captureError as Error); }
      }
      finally {
        try {
          if (mutated) {
          await settings(); await ui.tap(ON.id(`widget-mode-${original.smallMode}`), 'restore original effective small-card mode'); await saved(); await count(original.maxCourses);
          await home(); await widgetTheme(ui, baseline.settings.themeMode); await ui.tab(0); const current = SnapshotCodec.decode(await read());
          for (const course of current.courses.filter((item: Course): boolean => names.includes(item.name))) {
            await ui.tap(ON.id(`course-card-${course.id}`), 'open an attributable current-day native course');
            if (await ui.driver.waitForComponent(ON.text('此时段的课程'), 1000)) { await ui.tap(ON.text(`${course.name} · 第`, MatchPattern.STARTS_WITH), 'choose only the exact owned course'); }
            await ui.tap(ON.id('course-detail-edit'), 'edit from actual owned course details');
            await ui.required(ON.id('course-save'), 'actual owned course editor'); await ui.value(ON.id('course-input-name'), course.name, 'owned course identity before deletion');
            await ui.tap(ON.id('course-delete'), 'normal owned course delete'); await ui.required(ON.text('删除课程？'), 'real deletion confirmation');
            await ui.tap(ON.text('删除'), 'delete only this genuinely created course'); await ui.required(ON.id('add-course'), 'normal course cleanup completed');
          }
          const restored = WidgetDisplayPreference.read(context);
          if (restored.smallMode !== original.smallMode || restored.maxCourses !== original.maxCourses || await read() !== raw || JSON.stringify(await SessionVault.read()) !== vault) {
            throw new Error('Native widget acceptance did not restore original effective widget preferences and exact business raw/Vault');
          }
          } else { await home(); }
        } catch (error) { errors.push(error as Error); }
      }
      if (errors.length) { throw new Error(errors.map((error: Error): string => error.message).join('; ')); }
      await delegator.print(`E2E_WIDGET_DISPLAY_VERIFIED ${ui.run}`);
    });
  });
}
