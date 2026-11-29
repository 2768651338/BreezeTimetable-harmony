import { abilityDelegatorRegistry, ON, Rect } from '@kit.TestKit';
import { preferences } from '@kit.ArkData';
import { describe, it } from '@ohos/hypium';
import { SnapshotCodec } from '../../../main/ets/services/SnapshotCodec';
import { SessionVault } from '../../../main/ets/services/SessionVault';
import { HomeViewPreference } from '../../../main/ets/services/HomeViewPreference';
import { currentWeek, weekDates } from '../../../main/ets/model/Models';
import { LocalOnlyUi } from './LocalOnlyUi';

export default function weekPagerTest(): void {
  describe('YunshuWeekPager', (): void => {
    it('real_horizontal_finger_swipes_both_modes_boundaries_buttons_picker_and_vertical_scroll', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi(); await ui.launch(); const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const context = (await delegator.getCurrentTopAbility()).context;
      const read = async (): Promise<string> => {
        const prefs = await preferences.getPreferences(context, { name: 'yunshu_time_native' });
        return await prefs.get('data', '') as string;
      };
      const raw = await read(); const baseline = SnapshotCodec.decode(raw); const session = JSON.stringify(await SessionVault.read());
      const originalMode = await HomeViewPreference.read(context); const maximum = baseline.settings.maxWeek;
      const originalTitle = await (await ui.required(ON.id('page-title'), 'initial home week')).getText();
      const originalMatch = /^第(\d+)周$/.exec(originalTitle);
      if (!originalMatch) { throw new Error(`Unexpected initial home week: ${originalTitle}`); }
      const originalWeek = Number(originalMatch[1]);
      if (baseline.settings.autoSyncEnabled || maximum < 3) { throw new Error('Week paging acceptance requires automatic backup disabled and at least three real semester weeks'); }
      const mode = async (value: string): Promise<void> => {
        await ui.tab(0); await ui.tap(ON.id(`home-view-${value}`), 'normal saved home mode selection');
        await ui.required(ON.id(value === 'class' ? 'course-week-grid' : 'exam-grid-panel'), 'actual selected home grid');
      };
      const assertWeek = async (week: number): Promise<void> => {
        await ui.required(ON.id('page-title').text(`第${week}周`), 'actual week label synchronized with page');
        const pager = await ui.required(ON.id('timetable-week-pager'), 'native horizontal pager');
        const page = await ui.required(ON.id(`timetable-week-${week}`), 'the actual target week page');
        const outer: Rect = await pager.getBounds(); const inner: Rect = await page.getBounds();
        if (Math.abs(outer.left - inner.left) > 3 || Math.abs(outer.right - inner.right) > 3) { throw new Error('The target week is cached or still offscreen instead of the actual visible page'); }
        const dates = weekDates(baseline.settings, week);
        for (let day = 0; day < 7; day++) {
          await ui.required(ON.id(`week-date-${day}`).text(`${dates[day].getDate()}`), 'all seven dates belong to the actual visible week');
        }
        if (await read() !== raw || JSON.stringify(await SessionVault.read()) !== session) { throw new Error('Browsing weeks changed complete business data or account state'); }
      };
      const select = async (week: number): Promise<void> => {
        await ui.tap(ON.id('week-picker'), 'normal semester week selector');
        await ui.seek(ON.id(`week-choice-${week}`), 'normal scroll to the exact semester week');
        await ui.tap(ON.id(`week-choice-${week}`), 'choose the exact visible semester week');
        await ui.driver.waitForIdle(500, 5000); await assertWeek(week);
      };
      const swipe = async (forward: boolean, expected: number): Promise<void> => {
        const bounds = await (await ui.required(ON.id('timetable-week-pager'), 'actual gesture target bounds')).getBounds();
        const left = Math.round(bounds.left + (bounds.right - bounds.left) * 0.17);
        const right = Math.round(bounds.left + (bounds.right - bounds.left) * 0.83);
        const y = Math.round(bounds.top + (bounds.bottom - bounds.top) * 0.4);
        await ui.driver.swipe(forward ? right : left, y, forward ? left : right, y, 700);
        await ui.driver.waitForIdle(500, 5000); await assertWeek(expected);
      };
      const errors: Error[] = [];
      try {
        for (const value of ['class', 'exam']) {
          await mode(value); await select(2); await swipe(true, 3); await swipe(false, 2); await swipe(false, 1); await swipe(false, 1);
          await ui.tap(ON.id('week-picker'), 'expand week controls');
          if (await (await ui.required(ON.id('previous-week'), 'first-week boundary control')).isEnabled()) { throw new Error('Previous-week remained enabled at week one'); }
          await ui.tap(ON.id('next-week'), 'existing next-week button');
          await ui.driver.pressBack(); await ui.dismissed(ON.id('week-picker-current'), 'close week selector');
          await ui.driver.waitForIdle(500, 5000); await assertWeek(2);
          await select(maximum); await swipe(true, maximum);
          await ui.tap(ON.id('week-picker'), 'expand last-week controls');
          if (await (await ui.required(ON.id('next-week'), 'last-week boundary control')).isEnabled()) { throw new Error('Next-week remained enabled at semester end'); }
          await ui.driver.pressBack(); await ui.dismissed(ON.id('week-picker-current'), 'close last-week selector');
          await ui.driver.waitForIdle(500, 5000);
          await swipe(false, maximum - 1); await ui.tap(ON.id('week-picker'), 'expand current-week shortcut');
          await ui.tap(ON.id('week-picker-current'), 'actual current-week shortcut');
          await ui.driver.waitForIdle(500, 5000); await assertWeek(currentWeek(baseline.settings));
          const path = `${context.filesDir}/e2e-${ui.run}-week-pager-${value}.png`;
          if (!await ui.driver.screenCap(path)) { throw new Error('Actual week-pager native frame capture failed'); }
          await delegator.print(`[E2E_WEEK_PAGER] mode=${value} genuineBidirectionalSwipes=true firstLastNoWrap=true buttonsAndPickerSynchronized=true allSevenDates=true path=${path}`);
        }
        await mode('class'); await select(2);
        const grid = await ui.required(ON.id('course-week-grid'), 'vertical course grid inside the horizontal pager');
        await grid.scrollToTop(4000);
        const firstBefore = await (await ui.required(ON.id('course-section-1'), 'first section before real vertical gesture')).getBounds();
        const bounds = await grid.getBounds(); const x = Math.round(bounds.left + 22);
        await ui.driver.swipe(x, Math.round(bounds.bottom - 40), x, Math.round(bounds.top + 40), 900);
        await ui.driver.waitForIdle(500, 5000); await assertWeek(2);
        const firstAfter = await ui.driver.findComponent(ON.id('course-section-1'));
        if (firstAfter && (await firstAfter.getBounds()).top >= firstBefore.top - 10) { throw new Error('The horizontal pager prevented the native vertical course scroll'); }
        await (await ui.required(ON.id('course-week-grid'), 'same real vertical scroll')).scrollToTop(4000);
        await ui.required(ON.id('course-section-1'), 'normal vertical scroll returns to first section');
        await swipe(true, 3);
        await delegator.print('[E2E_WEEK_PAGER_VERTICAL] actualCourseScrollMoved=true weekUnchangedByVerticalGesture=true horizontalSwipeStillWorks=true');
      } catch (error) { errors.push(error as Error); }
      finally {
        try {
          await mode(originalMode);
          if (!await ui.driver.findComponent(ON.id('week-picker-current'))) { await ui.tap(ON.id('week-picker'), 'expand current-week shortcut for restore'); }
          await ui.tap(ON.id(`week-choice-${originalWeek}`), 'restore original viewed week'); await ui.driver.waitForIdle(500, 5000);
          await assertWeek(originalWeek);
          if (await HomeViewPreference.read(context) !== originalMode) { throw new Error('Week paging did not restore the original effective home mode'); }
          await delegator.print('[E2E_WEEK_PAGER_RESTORED] exactPreferences=true exactVault=true originalEffectiveHomeMode=true originalViewedWeek=true');
        } catch (error) { errors.push(error as Error); }
      }
      if (errors.length) { throw new Error(errors.map((error: Error): string => error.message).join('; ')); }
      await delegator.print(`E2E_WEEK_PAGER_VERIFIED ${ui.run}`);
    });
  });
}
