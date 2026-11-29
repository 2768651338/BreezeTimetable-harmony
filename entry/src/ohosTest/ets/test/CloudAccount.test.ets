import { abilityDelegatorRegistry, Component, MatchPattern, ON, On } from '@kit.TestKit';
import { beforeAll, describe, it } from '@ohos/hypium';
import { AppData, Course } from '../../../main/ets/model/Models';
import { preferences } from '@kit.ArkData';
import { SessionVault } from '../../../main/ets/services/SessionVault';
import { CloudService } from '../../../main/ets/services/CloudService';
import { SnapshotCodec } from '../../../main/ets/services/SnapshotCodec';
import { LocalOnlyUi } from './LocalOnlyUi';

const CLOUD_APP: string = 'com.yunshu.timetable';

export class CloudAccountUi {
  private ui: LocalOnlyUi;

  constructor(ui: LocalOnlyUi) { this.ui = ui; }

  private action(label: string): On {
    return ON.text(label, MatchPattern.STARTS_WITH).inWindow(CLOUD_APP);
  }

  private async step(label: string): Promise<void> {
    const message = `[E2E_CLOUD] ${label}`;
    console.info(message);
    await abilityDelegatorRegistry.getAbilityDelegator().print(message);
  }

  // The production transport permits up to 15 s to connect and 30 s to read.
  // Only observe UI while waiting; never retry a cloud write after an error.
  private async settled(on: On, label: string, ready: On): Promise<Component> {
    const deadline = Date.now() + 60000;
    let terminalSince = 0;
    let terminalText = '';
    while (Date.now() < deadline) {
      const busy = await this.ui.driver.findComponent(ON.type('Progress').inWindow(CLOUD_APP));
      const target = await this.ui.driver.findComponent(on.inWindow(CLOUD_APP));
      if (!busy && target) {
        const control = await this.ui.seek(ready.inWindow(CLOUD_APP), `${label} ready control`);
        if (await control.isEnabled()) { return target; }
      }
      const status = await this.ui.driver.findComponent(ON.id('status-message').inWindow(CLOUD_APP));
      const text = status ? await status.getText() : '';
      if (!busy && text) {
        if (text !== terminalText) { terminalText = text; terminalSince = Date.now(); }
        else if (Date.now() - terminalSince >= 600) {
          // A failed assertion must not echo server text containing credentials.
          // In particular, a 409 is a failure here, never permission to overwrite.
          throw new Error(`Cloud UI did not reach ${label}; unexpected production status (${text.length} characters)`);
        }
      } else { terminalText = ''; terminalSince = 0; }
      await this.ui.driver.delayMs(150);
    }
    throw new Error(`Cloud UI timeout: ${label}`);
  }

  private async status(text: string, label: string, ready: On): Promise<void> {
    await this.settled(ON.id('status-message').text(text), label, ready);
  }

  private async snapshot(): Promise<AppData> {
    // entry_test has its own module instances. Read the actual flushed native
    // storage, rather than mistaking its AppStore singleton for the UI's store.
    // This observer never puts, flushes, deletes, or replaces business data.
    const ability = await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility();
    const store = await preferences.getPreferences(ability.context, { name: 'yunshu_time_native' });
    const raw = await store.get('data', '') as string;
    if (!raw) { throw new Error('UI has no persisted timetable snapshot'); }
    return SnapshotCodec.decode(raw);
  }

  private async unchanged(before: AppData, label: string): Promise<void> {
    if (JSON.stringify(await this.snapshot()) !== JSON.stringify(before)) {
      throw new Error(`Local data changed without confirmation: ${label}`);
    }
  }

  private backupContent(data: AppData): string {
    // Use the real codec, including its documented course-id normalization.
    // Cloud version metadata is not part of its exported business content.
    return SnapshotCodec.encode(SnapshotCodec.decode(SnapshotCodec.encode(data)));
  }

  private sameBackup(expected: AppData, actual: AppData, label: string): void {
    if (this.backupContent(expected) !== this.backupContent(actual)) {
      throw new Error(`Backup business data differs: ${label}`);
    }
  }

  private async cloudSnapshot(): Promise<AppData> {
    const session = await SessionVault.read();
    if (!session.token || session.uid <= 0) { throw new Error('No UI-authenticated session for read-only cloud observation'); }
    return new CloudService().restore(session);
  }

  private courseCount(data: AppData, name: string): number {
    return data.courses.filter((course: Course): boolean => course.name === name).length;
  }

  async home(): Promise<void> {
    if (await this.ui.driver.findComponent(ON.text('替换本机课表？').inWindow(CLOUD_APP))) {
      await this.ui.tap(ON.type('Button').text('取消').inWindow(CLOUD_APP), 'cancel unfinished replacement dialog');
    }
    if (await this.ui.driver.findComponent(ON.id('course-save').inWindow(CLOUD_APP))) {
      await this.ui.tap(ON.type('Button').text('取消').inWindow(CLOUD_APP), 'leave unfinished cloud test course form');
      await this.ui.required(ON.text('放弃本次编辑？').inWindow(CLOUD_APP), 'normal course discard dialog');
      await this.ui.tap(ON.text('放弃').inWindow(CLOUD_APP), 'confirm unfinished course discard');
    }
    if (!await this.ui.driver.findComponent(ON.id('tab-3').inWindow(CLOUD_APP))) {
      await this.ui.tap(ON.type('Button').text('‹ 返回').inWindow(CLOUD_APP), 'normal page return');
    }
    await this.ui.required(ON.id('tab-3').inWindow(CLOUD_APP), 'main navigation restored');
  }

  private async accountPage(): Promise<void> {
    await this.home();
    await this.ui.tab(3);
    const entries = await this.ui.driver.findComponents(ON.text('云枢账号', MatchPattern.STARTS_WITH));
    for (const entry of entries || []) {
      await this.step(`account entry type=${await entry.getType()} id=${await entry.getId()} textLength=${(await entry.getText()).length}`);
    }
    await this.ui.tap(this.action('云枢账号'), 'settings cloud account entry');
    const deadline = Date.now() + 15000;
    while (Date.now() < deadline) {
      if (await this.ui.driver.findComponent(ON.id('login-account').inWindow(CLOUD_APP)) ||
        await this.ui.driver.findComponent(this.action('退出登录'))) { return; }
      await this.ui.driver.delayMs(150);
    }
    await this.ui.required(ON.id('login-account').inWindow(CLOUD_APP), 'account navigation completed');
  }

  private async transferPage(): Promise<void> {
    await this.home();
    await this.ui.tab(3);
    await this.ui.tap(this.action('导入、备份与分享'), 'settings transfer entry');
    await this.ui.seek(ON.id('share-code').inWindow(CLOUD_APP), 'native share-code form');
  }

  async login(account: string, password: string): Promise<void> {
    await this.step('login through password form');
    await this.accountPage();
    if (!await this.ui.search(ON.id('login-account').inWindow(CLOUD_APP), 'account login form')) {
      await this.logoutOnAccountPage();
    }
    await this.ui.tap(ON.type('Button').text('短信登录').inWindow(CLOUD_APP), 'real SMS consent guard entry');
    const smsAgreement = ON.id('login-agreement').type('Checkbox').inWindow(CLOUD_APP);
    if (await (await this.ui.required(smsAgreement, 'initial unchecked native agreement')).isChecked()) {
      throw new Error('A fresh SMS entry must not preselect the login agreement');
    }
    const beforeSms = await this.snapshot(); const beforeSmsSession = await SessionVault.read();
    await this.ui.tap(ON.id('login-sms-send').inWindow(CLOUD_APP), 'SMS send blocked before explicit consent');
    await this.status('请先阅读并同意用户协议和隐私政策', 'actual SMS send consent guard', ON.id('login-sms-send'));
    await this.ui.tap(ON.id('login-submit').inWindow(CLOUD_APP), 'SMS login blocked before explicit consent');
    await this.status('请先阅读并同意用户协议和隐私政策', 'actual SMS login consent guard', ON.id('login-submit'));
    await this.unchanged(beforeSms, 'SMS actions without consent');
    if (JSON.stringify(await SessionVault.read()) !== JSON.stringify(beforeSmsSession)) {
      throw new Error('SMS consent rejection changed the actual Vault');
    }
    await this.ui.tap(ON.type('Button').text('密码登录').inWindow(CLOUD_APP), 'password login mode');
    await this.ui.fillSecret(ON.id('login-account').inWindow(CLOUD_APP), account, 'cloud test account');
    // Exactly one native inputText; never assert or print the password value.
    await this.ui.fillSecret(ON.id('login-password').inWindow(CLOUD_APP), password, 'cloud test password');
    const agreement = ON.id('login-agreement').type('Checkbox').inWindow(CLOUD_APP);
    const consent = await this.ui.seek(agreement, 'native explicit login agreement control');
    if (await consent.isChecked()) { throw new Error('A fresh real login requires unchecked consent by default'); }
    const beforeConsent = await this.snapshot(); const beforeSession = await SessionVault.read();
    await this.ui.tap(ON.id('login-submit').inWindow(CLOUD_APP), 'real login rejected before agreement');
    await this.status('请先阅读并同意用户协议和隐私政策', 'actual missing-consent rejection', ON.id('login-submit'));
    await this.unchanged(beforeConsent, 'missing-consent rejection');
    if (JSON.stringify(await SessionVault.read()) !== JSON.stringify(beforeSession)) {
      throw new Error('Missing agreement login changed the real session');
    }
    await this.ui.tap(agreement, 'explicit user agreement through the native checkbox');
    if (!await (await this.ui.required(agreement, 'checked actual login agreement')).isChecked()) {
      throw new Error('The actual agreement checkbox did not become checked');
    }
    await abilityDelegatorRegistry.getAbilityDelegator().print('[E2E_CLOUD_AGREEMENT_VERIFIED] rejection preserved business/session, native checkbox explicitly checked');
    await this.ui.tap(ON.id('login-submit').inWindow(CLOUD_APP), 'submit real cloud login');
    await this.status('登录成功', 'successful account login', this.action('备份到云端'));
    const session = await SessionVault.read();
    if (!session.token || session.uid <= 0) { throw new Error('Login success UI has no authenticated session'); }
    await this.ui.seek(ON.text(`UID ${session.uid}`).inWindow(CLOUD_APP), 'authenticated UID displayed');
    await this.ui.seek(this.action('自动云备份：已关闭'), 'manual cloud test has auto backup disabled by login');
    if ((await this.snapshot()).settings.autoSyncEnabled) { throw new Error('Login did not disable automatic cloud writes'); }
  }

  private async restorePreview(name: string = ''): Promise<void> {
    const before = await this.snapshot();
    await this.ui.tap(this.action('从云端恢复'), 'read cloud backup into real preview');
    await this.settled(ON.text('导入前确认'), 'cloud restore preview', ON.id('import-replace'));
    if (name) { await this.ui.seek(ON.text(name).inWindow(CLOUD_APP), 'cloud preview includes this run course'); }
    await this.unchanged(before, 'opening cloud restore preview');
  }

  private async confirmReplacement(): Promise<void> {
    await this.ui.tap(ON.id('import-replace').inWindow(CLOUD_APP), 'request local timetable replacement');
    await this.ui.required(ON.text('替换本机课表？').inWindow(CLOUD_APP), 'real replacement AlertDialog');
    await this.ui.tap(ON.text('确认替换').inWindow(CLOUD_APP), 'confirm cloud timetable replacement');
    await this.status('课表导入成功', 'acknowledged local restore', ON.id('add-course'));
  }

  private async backup(expected: AppData): Promise<void> {
    await this.ui.tap(this.action('备份到云端'), 'backup through normal version-checked UI');
    await this.status('云备份成功', 'successful cloud backup', this.action('备份到云端'));
    const remote = await this.cloudSnapshot();
    this.sameBackup(expected, remote, 'UI backup read back through production restore');
    if ((await this.snapshot()).settings.cloudUpdatedAt !== remote.settings.cloudUpdatedAt || remote.settings.cloudUpdatedAt <= 0) {
      throw new Error('UI backup acknowledgement and remote version differ');
    }
  }

  private async classmates(): Promise<void> {
    const before = await this.snapshot();
    await this.step('query real classmates count through the course editor');
    await this.ui.tap(ON.id('course-classmates-query'), 'query real classmates count');
    const deadline = Date.now() + 60000;
    while (Date.now() < deadline) {
      const result = await this.ui.driver.findComponent(ON.id('course-classmates-result'));
      if (result) {
        const text = await result.getText();
        if (!/^(少于3人|[3-9]\d*位同学|[12]\d+位同学)$/.test(text)) {
          throw new Error('Classmates UI did not display the validated server count label');
        }
        await this.unchanged(before, 'read-only classmates query');
        return;
      }
      if (await this.ui.driver.findComponent(ON.id('course-classmates-message'))) {
        throw new Error('Real classmates request returned an error; no count was fabricated');
      }
      await this.ui.driver.delayMs(200);
    }
    throw new Error('Real classmates result did not arrive within the transport timeout');
  }

  async runLifecycle(): Promise<void> {
    const name = this.ui.name('CloudCourse');
    await this.step('restore and confirm existing cloud baseline before creating test data');
    // The dedicated account has an existing backup. Import its actual version
    // first; do not attempt version-zero uploads or loop on 409 conflicts.
    await this.restorePreview();
    await this.confirmReplacement();
    const baseline = await this.snapshot();
    if (this.courseCount(baseline, name) !== 0) { throw new Error('This e2eRun already has a cloud course; use a fresh run id'); }
    if (baseline.settings.cloudUpdatedAt <= 0) { throw new Error('Confirmed baseline restore did not retain the cloud version'); }

    await this.ui.createCourse(name);
    const withCourse = await this.snapshot();
    if (this.courseCount(withCourse, name) !== 1) { throw new Error('UI did not persist exactly one test course'); }
    await this.accountPage();
    await this.step('backup test course and verify remote business content');
    await this.backup(withCourse);
    await this.home();
    await this.ui.tab(0);
    await this.ui.deleteCourse(name);
    const deleted = await this.snapshot();
    if (this.courseCount(deleted, name) !== 0) { throw new Error('Test course remains after UI deletion'); }

    await this.accountPage();
    await this.step('restore preview and cancel without writing local data');
    await this.restorePreview(name);
    await this.ui.tap(ON.type('Button').text('取消导入').inWindow(CLOUD_APP), 'cancel first cloud restore preview');
    await this.settled(this.action('从云端恢复'), 'account page after preview cancel', this.action('从云端恢复'));
    await this.unchanged(deleted, 'canceling cloud restore preview');
    await this.home();
    await this.ui.tab(0);
    await this.ui.absent(this.ui.courseCard(name), 'canceled restore did not recreate test course');

    await this.accountPage();
    await this.step('restore again and confirm replacement through AlertDialog');
    await this.restorePreview(name);
    await this.confirmReplacement();
    await this.ui.seek(this.ui.courseCard(name), 'restored course visible in actual timetable');
    await this.ui.openCourse(name);
    await this.ui.value(this.ui.courseName(), name, 'restored course editor has full saved name');
    await this.classmates();
    await this.home();
    const restored = await this.snapshot();
    if (this.courseCount(restored, name) !== 1) { throw new Error('Confirmed restore did not recreate exactly one test course'); }
    this.sameBackup(withCourse, restored, 'confirmed restore preserves the backed-up business content');

    await this.transferPage();
    await this.step('create share code, import real preview, and cancel');
    await this.ui.tap(this.action('创建分享口令'), 'create real share code');
    await this.status('分享口令已生成，可点击下方复制', 'share code created', ON.id('import-share'));
    const codeField = await this.ui.seek(ON.id('share-code').inWindow(CLOUD_APP), 'generated share code');
    const code = await codeField.getText();
    if (!/^[A-Z0-9]{6}$/.test(code)) { throw new Error('UI did not display a valid six-character generated share code'); }
    const beforeSharePreview = await this.snapshot();
    // The generated code is already in the product's TextInput. Import it using
    // the normal button; no clipboard shortcut, direct request, or injected data.
    await this.ui.tap(ON.id('import-share').inWindow(CLOUD_APP), 'preview generated share code');
    await this.settled(ON.text('导入前确认'), 'share-code import preview', ON.id('import-replace'));
    await this.ui.seek(ON.text(name).inWindow(CLOUD_APP), 'share preview contains this run course');
    await this.unchanged(beforeSharePreview, 'opening share-code preview');
    await this.ui.tap(ON.type('Button').text('取消导入').inWindow(CLOUD_APP), 'cancel share-code import');
    await this.ui.seek(ON.id('import-share').inWindow(CLOUD_APP), 'scroll to returned share form');
    await this.settled(ON.id('import-share'), 'transfer page after share cancel', ON.id('import-share'));
    await this.unchanged(beforeSharePreview, 'canceling share-code preview');

    await this.home();
    await this.ui.tab(0);
    await this.ui.seek(this.ui.courseCard(name), 'share cancel retains existing course');
    await this.ui.deleteCourse(name);
    const cleaned = await this.snapshot();
    if (this.courseCount(cleaned, name) !== 0) { throw new Error('Cleanup left this run course on the device'); }
    this.sameBackup(baseline, cleaned, 'cleanup retained all other baseline courses, exams, settings and schedules');
    await this.accountPage();
    await this.step('backup cleanup and verify only this run course was removed');
    await this.backup(cleaned);
    this.sameBackup(baseline, await this.cloudSnapshot(), 'cloud cleanup retained the complete baseline backup');
    await this.home();
    await this.ui.tab(0);
    await this.ui.absent(this.ui.courseCard(name), 'cleaned course absent before logout');
  }

  async stopAutomatic(): Promise<void> {
    if (!(await this.snapshot()).settings.autoSyncEnabled) { return; }
    await this.accountPage();
    await this.ui.tap(this.action('自动云备份：已开启'), 'normally disable automatic cloud backup');
    await this.status('自动云备份已关闭', 'automatic backup disabled', this.action('自动云备份：已关闭'));
    if ((await this.snapshot()).settings.autoSyncEnabled) { throw new Error('UI did not persist automatic backup disabled'); }
  }

  private async automaticAcknowledged(expected: AppData, count: number, previous: number): Promise<number> {
    const deadline = Date.now() + 60000; const name = this.ui.name('CloudCourse');
    await this.ui.driver.delayMs(3000); // Wait for the real production debounce, never invoke its coordinator.
    while (Date.now() < deadline) {
      const status = await this.ui.driver.findComponent(ON.id('auto-sync-status').inWindow(CLOUD_APP));
      const text = status ? await status.getText() : '';
      if (text.includes('409') || text.startsWith('自动备份失败') || text.startsWith('自动备份未启动')) {
        throw new Error('Real automatic backup reported failure/conflict; no write was retried');
      }
      let timer: number = -1; let remote: AppData;
      try {
        remote = await Promise.race([this.cloudSnapshot(), new Promise<AppData>((_resolve, reject): void => {
          timer = setTimeout((): void => { reject(new Error('Automatic backup read-only observation exceeded sixty seconds')); }, Math.max(1, deadline - Date.now()));
        })]);
      } finally { if (timer !== -1) { clearTimeout(timer); } }
      const local = await this.snapshot();
      if (Date.now() > deadline) { throw new Error('Automatic acknowledgement observation exceeded sixty seconds'); }
      if (!local.settings.autoSyncEnabled) { throw new Error('Automatic backup was disabled before acknowledgement'); }
      if (this.courseCount(remote, name) === count) {
        this.sameBackup(expected, remote, 'real automatic backup remote contents');
        if (remote.settings.cloudUpdatedAt > previous && local.settings.cloudUpdatedAt === remote.settings.cloudUpdatedAt) {
          this.sameBackup(expected, local, 'automatic acknowledgement retained latest local business');
          await this.step(`automatic remote count=${count}, previousVersion=${previous}, acknowledgedVersion=${remote.settings.cloudUpdatedAt}`);
          return remote.settings.cloudUpdatedAt;
        }
      }
      if (Date.now() < deadline) { await this.ui.driver.delayMs(Math.min(2000, deadline - Date.now())); }
    }
    throw new Error('Automatic remote contents and persisted version acknowledgement did not converge in sixty seconds');
  }

  public async runAutomaticLifecycle(): Promise<void> {
    await this.restorePreview(); await this.confirmReplacement();
    const baseline = await this.snapshot(); const name = this.ui.name('CloudCourse');
    if (baseline.settings.autoSyncEnabled || baseline.settings.cloudUpdatedAt <= 0 || this.courseCount(baseline, name) !== 0) {
      throw new Error('Automatic lifecycle requires restored cloud version, auto=false and a fresh run id');
    }
    await this.accountPage();
    await this.ui.tap(this.action('自动云备份：已关闭'), 'explicitly enable real automatic backup');
    await this.status('自动云备份已开启', 'automatic backup enabled', this.action('自动云备份：已开启'));
    if (!(await this.snapshot()).settings.autoSyncEnabled) { throw new Error('UI did not persist automatic backup enabled'); }
    await this.home(); await this.ui.createCourse(name);
    const withCourse = await this.snapshot();
    if (this.courseCount(withCourse, name) !== 1) { throw new Error('Automatic lifecycle did not create exactly one own course'); }
    await this.accountPage();
    const createdVersion = await this.automaticAcknowledged(withCourse, 1, baseline.settings.cloudUpdatedAt);
    await this.home(); await this.ui.tab(0); await this.ui.deleteCourse(name);
    const cleaned = await this.snapshot(); this.sameBackup(baseline, cleaned, 'automatic deletion retained baseline business');
    await this.accountPage(); await this.automaticAcknowledged(baseline, 0, createdVersion);
    await this.stopAutomatic();
    this.sameBackup(baseline, await this.snapshot(), 'disabled automatic lifecycle local baseline');
    this.sameBackup(baseline, await this.cloudSnapshot(), 'disabled automatic lifecycle remote baseline');
  }

  private async logoutOnAccountPage(): Promise<void> {
    const before = await this.snapshot();
    await this.ui.tap(this.action('退出登录'), 'request normal account logout');
    await this.ui.required(ON.text('退出当前账号？').inWindow(CLOUD_APP), 'real logout AlertDialog');
    await this.ui.tap(ON.text('退出').inWindow(CLOUD_APP), 'confirm normal logout');
    await this.settled(ON.id('login-account'), 'logged-out password form', ON.id('login-submit'));
    const session = await SessionVault.read();
    if (session.token || session.uid !== 0) { throw new Error('Logout form still has an authenticated session'); }
    this.sameBackup(before, await this.snapshot(), 'normal logout retained business data');
  }

  async recoverRetainedCourse(): Promise<void> {
    const name = this.ui.name('CloudCourse');
    await this.restorePreview();
    await this.confirmReplacement();
    const before = await this.snapshot();
    if (this.courseCount(before, name) !== 1) {
      throw new Error('Recovery requires exactly one retained course for the explicit failed run id');
    }
    await this.step('remove only the retained course belonging to this explicit failed run');
    await this.ui.deleteCourse(name);
    const expected = SnapshotCodec.decode(JSON.stringify(before));
    expected.courses = expected.courses.filter((course: Course): boolean => course.name !== name);
    const cleaned = await this.snapshot();
    this.sameBackup(expected, cleaned, 'recovery retained every other business record');
    await this.accountPage();
    await this.backup(cleaned);
    if (this.courseCount(await this.cloudSnapshot(), name) !== 0) {
      throw new Error('Retained course remains in the cloud after acknowledged recovery');
    }
  }

  async recoverRetainedExam(): Promise<void> {
    const name = this.ui.name('EditedExam');
    await this.restorePreview();
    await this.confirmReplacement();
    const before = await this.snapshot();
    const owned = before.exams.filter((exam): boolean => exam.courseName === name);
    if (owned.length !== 1 || owned[0].source !== 'local') { throw new Error('Exam recovery requires exactly one retained local exam for the explicit failed RunId'); }
    await this.ui.tab(1);
    await this.ui.deleteExam(name);
    const expected = SnapshotCodec.decode(JSON.stringify(before));
    expected.exams = expected.exams.filter((exam): boolean => exam.id !== owned[0].id);
    const cleaned = await this.snapshot();
    this.sameBackup(expected, cleaned, 'exam recovery retained every other business record');
    await this.accountPage();
    await this.backup(cleaned);
    this.sameBackup(expected, await this.cloudSnapshot(), 'remote exam recovery retained the complete remaining backup');
  }

  async logout(): Promise<void> {
    if (!(await SessionVault.read()).token) { return; }
    await this.step('logout through normal AlertDialog and retain local data');
    await this.accountPage();
    await this.logoutOnAccountPage();
    await this.home();
  }
}

export default function cloudAccountTest(): void {
  describe('YunshuLoginAgreement', (): void => {
    it('native_SMS_and_password_consent_guards_real_login_logout_and_complete_baseline_restore', 0, async (): Promise<void> => {
      const args = abilityDelegatorRegistry.getArguments().parameters;
      const account = args['-s e2eAccount']; const password = args['-s e2ePassword'];
      if (!account || !password) { throw new Error('Agreement E2E requires authorized private cloud credentials'); }
      const ui = new LocalOnlyUi(); await ui.launch();
      const context = (await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility()).context;
      const read = async (): Promise<string> => {
        const prefs = await preferences.getPreferences(context, { name: 'yunshu_time_native' });
        return await prefs.get('data', '') as string;
      };
      const raw = await read(); const beforeSession = await SessionVault.read();
      if (!raw || beforeSession.token) { throw new Error('Agreement E2E requires a saved, normally logged-out baseline'); }
      const baseline = SnapshotCodec.decode(raw);
      if (baseline.settings.autoSyncEnabled || baseline.settings.reminderEnabled || baseline.settings.cloudUpdatedAt !== 0) {
        throw new Error('Agreement E2E requires automatic operations off and the logged-out cloud version cleared');
      }
      const actions = new CloudAccountUi(ui); const errors: Error[] = [];
      try { await actions.login(account, password); }
      catch (error) { errors.push(error as Error); }
      finally {
        try { await actions.logout(); await actions.home(); } catch (error) { errors.push(error as Error); }
        try {
          if (await read() !== raw || JSON.stringify(await SessionVault.read()) !== JSON.stringify(beforeSession)) {
            throw new Error('Normal login/logout did not restore complete actual Preferences and the logged-out Vault');
          }
        } catch (error) { errors.push(error as Error); }
      }
      if (errors.length) { throw new Error(errors.map((error: Error): string => error.message).join('; ')); }
      await abilityDelegatorRegistry.getAbilityDelegator().print(`E2E_LOGIN_AGREEMENT_VERIFIED ${ui.run}`);
    });
  });

  describe('YunshuCloudLoginReady', (): void => {
    it('normal_UI_login_and_vault_read_for_authorized_education_flow', 0, async (): Promise<void> => {
      const parameters = abilityDelegatorRegistry.getArguments().parameters;
      const account = parameters['-s e2eAccount'];
      let password = parameters['-s e2ePassword'];
      if (!account || !password) { throw new Error('Education preparation requires explicit private cloud login credentials'); }
      const ui = new LocalOnlyUi(); await ui.launch();
      await new CloudAccountUi(ui).login(account, password); password = '';
      // Intentionally leave the real authenticated session available to the
      // coordinated education UI flow. No backup or school credential is sent.
      await abilityDelegatorRegistry.getAbilityDelegator().print(`E2E_CLOUD_LOGIN_READY ${ui.run}`);
    });
  });

  describe('YunshuCloudAutomatic', (): void => {
    it('UI_enable_auto_backup_create_delete_acknowledge_versions_disable_and_logout', 0, async (): Promise<void> => {
      const parameters = abilityDelegatorRegistry.getArguments().parameters;
      const account = parameters['-s e2eAccount']; let password = parameters['-s e2ePassword'];
      if (!account || !account.trim() || !password) { throw new Error('YunshuCloudAutomatic requires explicit private e2eAccount/e2ePassword arguments'); }
      const ui = new LocalOnlyUi(); await ui.launch(); const actions = new CloudAccountUi(ui); const errors: Error[] = [];
      try { await actions.login(account, password); password = ''; await actions.runAutomaticLifecycle(); }
      catch (error) { errors.push(error as Error); }
      finally {
        password = '';
        // Stop via UI before normal logout. Retain a failed run's course for explicit CloudRecovery; never restore/backup here.
        try { await actions.stopAutomatic(); } catch (error) { errors.push(error as Error); }
        try { await actions.logout(); } catch (error) { errors.push(error as Error); }
      }
      if (errors.length === 1) { throw errors[0]; }
      if (errors.length) { throw new Error(errors.map((error: Error, index: number): string => `${index + 1}. ${error.message}`).join('\n')); }
      await abilityDelegatorRegistry.getAbilityDelegator().print(`E2E_CLOUD_AUTOMATIC_VERIFIED ${ui.run}`);
    });
  });

  describe('YunshuCloudExamRecovery', (): void => {
    it('remove_only_the_explicit_retained_test_exam_via_UI_and_version_checked_backup', 0, async (): Promise<void> => {
      const parameters = abilityDelegatorRegistry.getArguments().parameters;
      const account = parameters['-s e2eAccount'];
      const password = parameters['-s e2ePassword'];
      if (!account || !password) { throw new Error('Exam recovery requires explicit private test credentials'); }
      const ui = new LocalOnlyUi();
      await ui.launch();
      const actions = new CloudAccountUi(ui);
      try { await actions.login(account, password); await actions.recoverRetainedExam(); }
      finally { await actions.logout(); }
      await abilityDelegatorRegistry.getAbilityDelegator().print(`E2E_CLOUD_EXAM_RECOVERY_VERIFIED ${ui.run}`);
    });
  });

  describe('YunshuCloudAccount', (): void => {
    let ui: LocalOnlyUi;
    let account: string = '';
    let password: string = '';
    beforeAll(async (): Promise<void> => {
      const parameters = abilityDelegatorRegistry.getArguments().parameters;
      account = parameters['-s e2eAccount'];
      password = parameters['-s e2ePassword'];
      if (!account || !account.trim() || !password) {
        throw new Error('YunshuCloudAccount requires private -s e2eAccount and -s e2ePassword parameters; no test was skipped');
      }
      ui = new LocalOnlyUi();
      await ui.launch();
    });

    it('login_existing_cloud_restore_backup_preview_cancel_replace_share_cleanup_logout', 0, async (): Promise<void> => {
      const actions = new CloudAccountUi(ui);
      try {
        await actions.login(account, password);
        password = '';
        await actions.runLifecycle();
      } finally {
        password = '';
        await actions.logout();
      }
      await abilityDelegatorRegistry.getAbilityDelegator().print(`E2E_CLOUD_VERIFIED ${ui.run}`);
    });
  });

  describe('YunshuCloudRecovery', (): void => {
    it('remove_only_the_explicit_failed_run_course_via_UI_and_version_checked_backup', 0, async (): Promise<void> => {
      const parameters = abilityDelegatorRegistry.getArguments().parameters;
      const account = parameters['-s e2eAccount'];
      const password = parameters['-s e2ePassword'];
      if (!account || !password) { throw new Error('Cloud recovery requires explicit private test credentials'); }
      const ui = new LocalOnlyUi();
      await ui.launch();
      const actions = new CloudAccountUi(ui);
      try {
        await actions.login(account, password);
        await actions.recoverRetainedCourse();
      } finally { await actions.logout(); }
      await abilityDelegatorRegistry.getAbilityDelegator().print(`E2E_CLOUD_RECOVERY_VERIFIED ${ui.run}`);
    });
  });
}
