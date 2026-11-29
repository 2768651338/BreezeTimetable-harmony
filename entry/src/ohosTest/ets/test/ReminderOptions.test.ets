import { abilityDelegatorRegistry, ON } from '@kit.TestKit';
import { preferences } from '@kit.ArkData';
import { reminderAgentManager } from '@kit.BackgroundTasksKit';
import { describe, it } from '@ohos/hypium';
import { SnapshotCodec } from '../../../main/ets/services/SnapshotCodec';
import { SessionVault } from '../../../main/ets/services/SessionVault';
import { buildReminderPlan, PlannedReminder } from '../../../main/ets/services/ReminderPlan';
import { courseOccurrences } from '../../../main/ets/services/ReminderService';
import { LocalOnlyUi } from './LocalOnlyUi';

export default function reminderOptionsTest(): void {
  describe('YunshuReminderOptions', (): void => {
    it('normal_native_option_persistence_independent_summary_real_publish_result_and_complete_cleanup', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi(); await ui.launch(); const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const context = (await delegator.getCurrentTopAbility()).context;
      const read = async (): Promise<string> => {
        const store = await preferences.getPreferences(context, { name: 'yunshu_time_native' }); return await store.get('data', '') as string;
      };
      const raw = await read(); const baseline = SnapshotCodec.decode(raw); const vault = JSON.stringify(await SessionVault.read());
      if (baseline.settings.reminderEnabled || baseline.settings.nextDaySummaryEnabled || baseline.settings.autoSyncEnabled) { throw new Error('Reminder option acceptance requires automatic operations initially disabled'); }
      const original = await reminderAgentManager.getAllValidReminders(); const errors: Error[] = [];
      if (original.some((item: reminderAgentManager.ReminderInfo): boolean => item.reminderReq.groupId?.startsWith('yunshu-time-course-v1:') === true)) {
        throw new Error('Existing managed native reminders require separate recovery; stop before changing any option');
      }
      const saved = async (summary: boolean, untilStart: boolean): Promise<void> => {
        const deadline = Date.now() + 30000;
        while (true) {
          const current = SnapshotCodec.decode(await read());
          if (current.settings.nextDaySummaryEnabled === summary && current.settings.reminderUntilStart === untilStart) { break; }
          if (Date.now() >= deadline) { throw new Error('Native reminder preference did not flush'); }
          await ui.driver.delayMs(150);
        }
        await ui.required(ON.id('reminder-summary-toggle').enabled(true), 'native scheduling finished and preference actions re-enabled');
      };
      const toggle = async (id: string, summary: boolean, untilStart: boolean): Promise<void> => {
        await ui.tap(ON.id(id), 'normal native reminder option'); await saved(summary, untilStart);
      };
      try {
        await ui.tab(3);
        await toggle('reminder-until-start', false, !baseline.settings.reminderUntilStart);
        await toggle('reminder-until-start', false, baseline.settings.reminderUntilStart);
        await toggle('reminder-summary-toggle', true, baseline.settings.reminderUntilStart);
        const current = SnapshotCodec.decode(await read());
        if (current.settings.reminderEnabled) { throw new Error('Independent summary enabled course reminders'); }
        const plan = buildReminderPlan(current, courseOccurrences(current), Date.now());
        if (!plan.length || plan.some((item: PlannedReminder): boolean => item.kind !== 'summary')) { throw new Error('Actual baseline cannot exercise independent future 21:00 summaries'); }
        const native = await reminderAgentManager.getAllValidReminders();
        const managed = native.filter((item: reminderAgentManager.ReminderInfo): boolean => item.reminderReq.groupId?.startsWith('yunshu-time-course-v1:') === true);
        const expected = plan.slice(0, Math.max(0, 30 - original.filter((item: reminderAgentManager.ReminderInfo): boolean => !item.reminderReq.groupId?.startsWith('yunshu-time-course-v1:')).length));
        if (managed.length === expected.length) {
          for (const item of expected) {
            const when = new Date(item.trigger);
            if (!managed.some((entry: reminderAgentManager.ReminderInfo): boolean => {
              const request = entry.reminderReq as reminderAgentManager.ReminderRequestCalendar;
              return request.title === item.title && request.content === item.content && request.dateTime.hour === 21 && request.dateTime.minute === 0 &&
                request.dateTime.year === when.getFullYear() && request.dateTime.month === when.getMonth() + 1 && request.dateTime.day === when.getDate();
            })) { throw new Error('Actual native summary does not match the genuine stored timetable plan'); }
          }
          await delegator.print(`[E2E_REMINDER_OPTIONS_NATIVE] actualPublished=${managed.length}; deliveryNotObserved=true`);
        } else {
          const error = await ui.required(ON.id('system-status'), 'actual native publishing failure is visible');
          if (!(await error.getText()).includes('1700002')) { throw new Error('Native summary incomplete without the exact visible platform quota failure'); }
          await delegator.print(`[E2E_REMINDER_OPTIONS_QUOTA] actualPublished=${managed.length} expected=${expected.length} realError=1700002; deliveryNotVerified=true`);
        }
        const path = `${context.filesDir}/e2e-${ui.run}-reminder-options.png`;
        if (!await ui.driver.screenCap(path)) { throw new Error('Native reminder options frame unavailable'); }
        await delegator.print(`[E2E_REMINDER_OPTIONS_FRAME] ${path}`);
      } catch (error) { errors.push(error as Error); }
      finally {
        try {
          const current = SnapshotCodec.decode(await read());
          if (current.settings.nextDaySummaryEnabled) { await toggle('reminder-summary-toggle', false, current.settings.reminderUntilStart); }
          if (SnapshotCodec.decode(await read()).settings.reminderUntilStart !== baseline.settings.reminderUntilStart) {
            await toggle('reminder-until-start', false, baseline.settings.reminderUntilStart);
          }
          await ui.tab(0);
          const after = await reminderAgentManager.getAllValidReminders();
          if (JSON.stringify(after.map((item: reminderAgentManager.ReminderInfo): number => item.reminderId).sort()) !== JSON.stringify(original.map((item: reminderAgentManager.ReminderInfo): number => item.reminderId).sort()) ||
            await read() !== raw || JSON.stringify(await SessionVault.read()) !== vault) { throw new Error('Reminder options did not restore exact original native reminder IDs, business raw and Vault'); }
        } catch (error) { errors.push(error as Error); }
      }
      if (errors.length) { throw new Error(errors.map((error: Error): string => error.message).join('; ')); }
      await delegator.print(`E2E_REMINDER_OPTIONS_VERIFIED ${ui.run}`);
    });
  });
}
