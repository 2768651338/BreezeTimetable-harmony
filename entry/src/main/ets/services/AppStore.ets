import { common } from '@kit.AbilityKit';
import { preferences } from '@kit.ArkData';
import { AppData, AuthSession, defaultData, cloneData } from '../model/Models';
import { SnapshotCodec } from './SnapshotCodec';
import { SessionVault } from './SessionVault';

export class AppStore {
  private static instance: AppStore = new AppStore();
  private prefs: preferences.Preferences | undefined = undefined;
  private data: AppData = defaultData();
  private session: AuthSession = new AuthSession();
  private sessionWarning: string = '';
  private queue: Promise<void> = Promise.resolve();

  static shared(): AppStore { return AppStore.instance; }

  async open(context: common.UIAbilityContext): Promise<void> {
    if (this.prefs) { return; }
    const prefs = await preferences.getPreferences(context, { name: 'yunshu_time_native' });
    const raw = await prefs.get('data', '') as string;
    if (raw) {
      this.data = SnapshotCodec.decode(raw);
      const stored = JSON.parse(raw) as AppData;
      if (stored.settings.reminderUntilStart === undefined || stored.settings.nextDaySummaryEnabled === undefined) {
        // Add disabled opt-in defaults once. Never activate a new native side effect on upgrade.
        await prefs.put('data', JSON.stringify(this.data)); await prefs.flush();
      }
    }
    try { this.session = await SessionVault.read(); }
    catch (err) { this.sessionWarning = (err as Error).message; }
    this.prefs = prefs;
  }

  snapshot(): AppData { return cloneData(this.data); }
  auth(): AuthSession { return JSON.parse(JSON.stringify(this.session)) as AuthSession; }
  authWarning(): string { return this.sessionWarning; }

  save(next: AppData, resetCloudVersion: boolean = false, keepRecovery: boolean = false): Promise<void> {
    const submitted = SnapshotCodec.decode(JSON.stringify(next));
    const captured = this.auth();
    const task = this.queue.then(async (): Promise<void> => {
      if (!this.prefs) { throw new Error('本地存储尚未就绪'); }
      if (keepRecovery) {
        await this.prefs.put('before_replace', JSON.stringify(this.data));
        await this.prefs.flush();
      }
      if (!resetCloudVersion && captured.uid === this.session.uid && captured.token === this.session.token) {
        // An HTTP acknowledgement may have been queued after the UI copied its
        // draft. Keep that newer version when this local save reaches the queue.
        submitted.settings.cloudUpdatedAt = Math.max(submitted.settings.cloudUpdatedAt, this.data.settings.cloudUpdatedAt);
      }
      await this.prefs.put('data', JSON.stringify(submitted));
      await this.prefs.flush();
      this.data = submitted;
    });
    this.queue = task.catch((): void => {});
    return task;
  }

  async recoverySnapshot(): Promise<AppData | undefined> {
    await this.queue;
    if (!this.prefs) { throw new Error('本地存储尚未就绪'); }
    const raw = await this.prefs.get('before_replace', '') as string;
    return raw ? SnapshotCodec.decode(raw) : undefined;
  }

  async saveAuth(session: AuthSession): Promise<void> {
    if (!this.prefs) { throw new Error('本地存储尚未就绪'); }
    await SessionVault.write(session);
    this.session = session;
    this.sessionWarning = '';
  }

  updateCloudVersion(version: number, expected: AuthSession): Promise<void> {
    if (!Number.isSafeInteger(version) || version <= 0) { return Promise.reject(new Error('云端版本无效')); }
    const task = this.queue.then(async (): Promise<void> => {
      if (!this.prefs) { throw new Error('本地存储尚未就绪'); }
      if (!expected.token || this.session.token !== expected.token || this.session.uid !== expected.uid) { throw new Error('登录状态已变化，未写入云端版本'); }
      // 在队列中读取最新内容，仅更新版本，保留网络等待期间保存的课程。
      const next = cloneData(this.data);
      next.settings.cloudUpdatedAt = Math.max(version, next.settings.cloudUpdatedAt);
      await this.prefs.put('data', JSON.stringify(next));
      await this.prefs.flush();
      this.data = next;
    });
    this.queue = task.catch((): void => {});
    return task;
  }
}
