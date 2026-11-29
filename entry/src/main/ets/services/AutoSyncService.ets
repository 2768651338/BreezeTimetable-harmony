import { AppData, AuthSession } from '../model/Models';
import { AppStore } from './AppStore';
import { CloudService, CloudError } from './CloudService';
import { SyncPolicy } from './SyncPolicy';

class SyncAttempt {
  generation: number = 0;
  session: AuthSession = new AuthSession();
  data: AppData = new AppData();
}

/** Explicitly enabled, serialized auto-backup. Call schedule after successful local saves. */
export class AutoSyncService {
  private readonly store: AppStore = AppStore.shared();
  private readonly cloud: CloudService = new CloudService();
  private readonly onStatus: (message: string) => void;
  private readonly onChanged: () => void;
  private readonly onConflict: ((session: AuthSession) => void) | undefined;
  private timer: number | undefined = undefined;
  private inFlight: SyncAttempt | undefined = undefined;
  private generation: number = 0;
  private stopped: boolean = false;
  private account: AuthSession | undefined = undefined;
  private observed: string | undefined = undefined;
  private pending: boolean = false;
  private dueAt: number = 0;

  constructor(onStatus: (message: string) => void, onChanged: () => void, onConflict?: (session: AuthSession) => void) {
    this.onStatus = onStatus;
    this.onChanged = onChanged;
    this.onConflict = onConflict;
  }

  schedule(): void {
    if (this.stopped) { return; }
    try {
      const data = this.store.snapshot();
      const session = this.store.auth();
      if (!data.settings.autoSyncEnabled || !this.authenticated(session)) {
        this.invalidate();
        return;
      }
      if (!this.sameAccount(this.account, session)) {
        this.invalidate();
        this.account = session;
      }
      const fingerprint = SyncPolicy.fingerprint(data);
      if (fingerprint !== this.observed) {
        this.observed = fingerprint;
        this.pending = true;
        this.dueAt = Date.now() + 3000;
        this.cancelTimer();
      }
      this.arm();
    } catch (error) {
      this.invalidate();
      this.status(`自动备份未启动：${this.errorMessage(error as Error)}`);
    }
  }

  /** Stop is sticky until reset; pending and late network results are invalidated. */
  stop(): void {
    this.stopped = true;
    this.invalidate();
    this.status('自动云备份已停止');
  }

  /** Restart the lifecycle or explicitly request another attempt with current state. */
  reset(): void {
    this.invalidate();
    this.stopped = false;
    this.schedule();
  }

  private cancelTimer(): void {
    if (this.timer !== undefined) { clearTimeout(this.timer); this.timer = undefined; }
  }

  private invalidate(): void {
    this.generation++;
    this.cancelTimer();
    this.account = undefined;
    this.observed = undefined;
    this.pending = false;
    this.dueAt = 0;
    // An outstanding real HTTP request still occupies the slot until it settles.
    // reset/account changes may queue work, but never start two automatic backups.
  }

  private arm(): void {
    if (this.stopped || !this.pending || this.timer !== undefined || this.inFlight !== undefined) { return; }
    const generation = this.generation;
    const timer = setTimeout((): void => {
      if (this.timer !== timer) { return; }
      this.timer = undefined;
      if (!this.stopped && generation === this.generation) { this.launch(); }
    }, Math.max(0, this.dueAt - Date.now()));
    this.timer = timer;
  }

  private launch(): void {
    if (this.stopped || !this.pending || this.inFlight !== undefined) { return; }
    if (Date.now() < this.dueAt) { this.arm(); return; }
    try {
      const data = this.store.snapshot();
      const session = this.store.auth();
      if (!data.settings.autoSyncEnabled || !this.authenticated(session)) { this.invalidate(); return; }
      if (!this.sameAccount(this.account, session) || SyncPolicy.fingerprint(data) !== this.observed) {
        // A save may have completed just before the timer; give its new contents
        // their own debounce window rather than sending an obsolete snapshot.
        this.schedule();
        return;
      }
      const attempt = new SyncAttempt();
      attempt.generation = this.generation;
      attempt.session = session;
      attempt.data = data;
      this.pending = false;
      this.inFlight = attempt;
      this.status('正在自动备份课表…');
      this.perform(attempt).catch((error: Error): void => {
        // perform normally handles failures itself; do not turn a callback or
        // cleanup exception into an automatic request retry.
        if (this.current(attempt)) { this.status(`自动备份失败：${this.errorMessage(error)}`); }
      });
    } catch (error) {
      this.invalidate();
      this.status(`自动备份未启动：${this.errorMessage(error as Error)}`);
    }
  }

  private async perform(attempt: SyncAttempt): Promise<void> {
    try {
      if (!this.current(attempt)) { return; }
      const version = await this.cloud.backup(attempt.data, attempt.session);
      if (!this.current(attempt)) { return; }
      // The store queue checks the captured session and updates only the version
      // on its latest data. Never save attempt.data over newer local edits.
      await this.store.updateCloudVersion(version, attempt.session);
      if (!this.current(attempt)) { return; }
      this.status(this.pending ? '当前备份已完成，新的本地变更已排队' : '自动备份已完成');
      this.changed();
    } catch (error) {
      if (!this.current(attempt)) { return; }
      const failure = error as Error;
      if (failure instanceof CloudError && failure.code === 409) {
        this.status('自动备份遇到云端冲突（409），本次未覆盖云端，请查看云端摘要后选择恢复或确认本地覆盖');
        if (this.onConflict) { this.onConflict(attempt.session); }
      } else if (failure instanceof CloudError && failure.code === 401) {
        this.status('自动备份失败：登录已失效，请重新登录；当前凭据未被自动清除');
      } else {
        this.status(`自动备份失败：${this.errorMessage(failure)}；等待新的本地变更或用户重新操作`);
      }
    } finally {
      if (this.inFlight === attempt) { this.inFlight = undefined; }
      // Same-business version/UI changes do nothing. A real edit made during
      // HTTP remains pending and gets exactly one next attempt with fresh data.
      // A failed unchanged snapshot is never armed again by this schedule call.
      if (!this.stopped) { this.schedule(); }
    }
  }

  private authenticated(session: AuthSession): boolean {
    return session.token.trim().length > 0 && Number.isSafeInteger(session.uid) && session.uid > 0;
  }

  private sameAccount(left: AuthSession | undefined, right: AuthSession): boolean {
    return left !== undefined && left.uid === right.uid && left.token === right.token;
  }

  private current(attempt: SyncAttempt): boolean {
    return !this.stopped && attempt.generation === this.generation &&
      this.sameAccount(attempt.session, this.store.auth()) && this.store.snapshot().settings.autoSyncEnabled;
  }

  private errorMessage(error: Error): string {
    return error.message || '请求失败，请检查网络后重试';
  }

  private status(message: string): void {
    try { this.onStatus(message); }
    catch (_) { console.warn('AutoSyncService status callback failed'); }
  }

  private changed(): void {
    try { this.onChanged(); }
    catch (_) { console.warn('AutoSyncService change callback failed'); }
  }
}
