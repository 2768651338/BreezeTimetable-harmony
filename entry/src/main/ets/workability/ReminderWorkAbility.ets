import { WorkSchedulerExtensionAbility, workScheduler } from '@kit.BackgroundTasksKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { ReminderService } from '../services/ReminderService';

// WorkScheduler runs in its own extension process. It supplies opportunistic refills, never an exact alarm.
export default class ReminderWorkAbility extends WorkSchedulerExtensionAbility {
  private stopped: boolean = true;
  private running: boolean = false;

  onWorkStart(work: workScheduler.WorkInfo): void {
    if (work.workId !== ReminderService.WORK_ID || work.abilityName !== 'ReminderWorkAbility' ||
      work.bundleName !== this.context.applicationInfo.name || this.running) { return; }
    this.stopped = false;
    this.running = true;
    this.refill(work).catch((error: Error): void => {
      hilog.error(0x0000, 'YunshuReminderWork', 'background refill failed: %{public}s', error.message);
    });
  }

  onWorkStop(work: workScheduler.WorkInfo): void {
    if (work.workId === ReminderService.WORK_ID) {
      this.stopped = true;
      hilog.info(0x0000, 'YunshuReminderWork', 'system stopped background reminder work');
    }
  }

  private async refill(work: workScheduler.WorkInfo): Promise<void> {
    try {
      // This reads and validates shared data inside the scheduler lock, and always selects the no-dialog path.
      await ReminderService.refillFromStore(this.context, (): boolean => this.stopped);
      hilog.info(0x0000, 'YunshuReminderWork', 'background native reminder refill completed');
    } catch (error) {
      const failure = error as Error;
      await ReminderService.recordBackgroundFailure(this.context, failure.message);
      throw new Error(failure.message);
    } finally {
      this.running = false;
      // Keep the periodic registration; release this execution instead of running until the two-minute limit.
      try { workScheduler.stopWork(work, false); }
      catch (error) {
        hilog.error(0x0000, 'YunshuReminderWork', 'stop current execution failed code=%{public}s', String((error as BusinessError).code));
      }
    }
  }
}
