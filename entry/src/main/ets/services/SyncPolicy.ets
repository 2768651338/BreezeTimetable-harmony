import { AppData, cloneData } from '../model/Models';

/** Pure business-change policy; never serializes credentials or mutates the caller. */
export class SyncPolicy {
  static fingerprint(data: AppData): string {
    const business = cloneData(data);
    business.settings.cloudUpdatedAt = 0;
    business.settings.themeMode = 'system';
    business.settings.clockStyle = 'digital';
    business.settings.clockShowSeconds = true;
    business.settings.reminderEnabled = false;
    business.settings.reminderMinutes = 0;
    business.settings.autoSyncEnabled = false;
    return JSON.stringify(business);
  }
}
