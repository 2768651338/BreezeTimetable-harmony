import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { pasteboard } from '@kit.BasicServicesKit';
import { window } from '@kit.ArkUI';
import { AppData, AuthSession, Course, Exam, PartnerRelation, SectionTime, ScheduleTemplate, COURSE_COLORS, defaultData, cloneData, currentWeek, weekDates, dateText, termStatus, conflicts, mergeExams } from '../model/Models';
import { AppStore } from '../services/AppStore';
import { AppConfig, AppIntegrations, CloudService, CloudError, EmailBinding, OwnedShare } from '../services/CloudService';
import { url } from '@kit.ArkTS';
import { SnapshotCodec } from '../services/SnapshotCodec';
import { FileService } from '../services/FileService';
import { AppConfigService } from '../services/AppConfigService';
import { AppUpdateService } from '../services/AppUpdateService';
import { ReminderService } from '../services/ReminderService';
import { CalendarService } from '../services/CalendarService';
import { CalendarPlan } from '../services/CalendarPlan';
import { AppEnvironment } from '../services/AppEnvironment';
import { IcsFileService } from '../services/IcsFileService';
import { ImageExporter } from '../services/ImageExporter';
import { AlbumPhoto } from '../services/AlbumService';
import { BackgroundService } from '../services/BackgroundService';
import { BackgroundHistory, BackgroundRecord } from '../services/BackgroundHistory';
import { AutoSyncService } from '../services/AutoSyncService';
import TimetableFormAbility from '../formability/TimetableFormAbility';
import { CourseEditor } from '../components/CourseEditor';
import { ExamPanel } from '../components/ExamPanel';
import { SettingsPanel } from '../components/SettingsPanel';
import { ClockPanel } from '../components/ClockPanel';
import { AboutPanel } from '../components/AboutPanel';
import { ShareCode } from '../services/ShareCode';
import { ShareService } from '../services/ShareService';
import { HomeViewPreference } from '../services/HomeViewPreference';
import { HomeTabBarPreference } from '../services/HomeTabBarPreference';
import { ExamGrid, ExamSummary } from '../components/ExamGrid';
import { WeekPager } from '../components/WeekPager';
import { HomeGlassTabs } from '../components/HomeGlassTabs';
import { WidgetDisplayConfig, WidgetDisplayPreference } from '../services/WidgetDisplayPreference';
import { TimetableCourseCard } from '../components/TimetableCourseCard';
import { GlassTheme, GlassBackground, GlassMaterial, GlassButton, GlassOutlinedButton, GlassInput, GlassToggle, GlassSlider } from '../components/GlassTheme';
import { LoginBrandTile } from '../components/LoginVisuals';
import { FlowLightBand, GlassNoise, AxisRail } from '../components/FlowGlassViews';
import { FlowGlass } from '../components/FlowGlass';
import { TimetableHeader } from '../components/TimetableHeader';
import { TimetableBreakpoint, TimetableMetrics, breakpointOf, overlapLanes, CourseLane } from '../utils/TimetableLayout';
import { MotionPrefs } from '../utils/MotionPrefs';

/** 登录方式：账号密码 / 短信验证码 / 邮箱验证码。与安卓端 LoginMode 一一对应。 */
enum LoginMode { ACCOUNT = 0, SMS = 1, EMAIL = 2 }

@Entry
@Component
struct Index {
  @State data: AppData = defaultData();
  @State session: AuthSession = new AuthSession();
  @State ready: boolean = false;
  @State fatal: string = '';
  @State busy: boolean = false;
  @State logoutConfirm: boolean = false;
  @State logoutAllDevices: boolean = false;
  private logoutSession: AuthSession = new AuthSession();
  @State updateChecking: boolean = false;
  @State updateMessage: string = '通过华为应用市场检查鸿蒙版更新';
  @State updateAvailable: boolean = false;
  private automaticUpdatePending: boolean = false;
  private updateVisible: boolean = false;
  private updateRequest: number = 0;
  @State dark: boolean = false;
  @StorageLink('systemDark') @Watch('systemThemeChanged') systemDark: boolean = false;
  @StorageLink('widgetOpenRequested') @Watch('openWidgetTimetable') widgetOpenRequested: boolean = false;
  @State @Watch('screenModeChanged') tab: number = 0;
  @State @Watch('screenModeChanged') page: string = '';
  @State @Watch('shareWeekChanged') week: number = 1;
  @State homeView: string = 'class';
  @State homeViewError: string = '';
  private homeViewPersisted: boolean = false;
  /** 底部「上课 / 考试」切换栏：手动收起是持久偏好，自动收起只是临时隐藏。 */
  @State homeTabBarVisible: boolean = true;
  @State homeTabBarAutoHidden: boolean = false;
  private homeTabBarAccum: number = 0;
  /** 由「切换栏已隐藏」提示直接跳进显示设置时置位：返回键一步回课表。 */
  private settingsShortcut: boolean = false;
  @State showWeeks: boolean = false;
  @State settingsSection: string = 'menu';
  @State gridHeight: number = 600;
  @State gridWidth: number = 360;
  @State reduceMotion: boolean = false;
  private stopMotionWatch: () => void = (): void => {};
  private laneCache: Map<string, Map<number, CourseLane>> = new Map<string, Map<number, CourseLane>>();
  @State editing: Course = new Course();
  @State message: string = '';
  @State systemMessage: string = '';
  @State reminderMinutes: string = '15';
  @State reminderCoverage: string = '';
  @State account: string = '';
  @State password: string = '';
  @State focusedInput: string = '';
  // 默认使用短信验证码登录：未注册的手机号验证通过后由服务端自动注册。
  // 短信通道被后台关掉时在 aboutToAppear/切换逻辑里回退到邮箱或密码。
  @State loginMode: LoginMode = LoginMode.SMS;
  @State loginAgreed: boolean = false;
  // 登录页「更多登录方式」的展开态：与安卓端底部抽屉同构，这里用页内展开。
  @State loginMoreOpen: boolean = false;
  // 教务导入被登录拦住后，登录成功要自动续上。
  @State pendingEduImport: boolean = false;
  @State clockLocked: boolean = false;
  @State clockImmersive: boolean = false;
  @State clockWide: boolean = false;
  @State clockUnlockRequest: number = 0;
  @State cooldown: number = 0;
  @State shareCode: string = '';
  @State ownedShares: OwnedShare[] = [];
  @State ownedSharesToken: string = '';
  @State backupVersions: number[] = [];
  @State backupHistoryToken: string = '';
  private previewSession?: AuthSession;
  @State shareOnlyCurrentWeek: boolean = false;
  @State shareHideRemarks: boolean = true;
  @State shareGenerated: boolean = false;
  @State appName: string = '晚风课表';
  @State description: string = '课程与考试，安排得刚刚好。';
  @State appConfig: AppConfig = new AppConfig();
  // 邮箱绑定：后台未开启邮件通道时入口整块隐藏，绑定点开走页内表单。
  @State emailBound: boolean = false;
  @State emailVerified: boolean = false;
  @State emailAddress: string = '';
  @State emailBindingDirty: boolean = false;
  @State emailBindingMessage: string = '';
  @State emailBindingOpen: boolean = false;
  @State emailDraft: string = '';
  @State emailCode: string = '';
  @State emailCooldown: number = 0;
  // 登录页邮箱验证码：与登录后的「绑定邮箱」是两条链路，输入态必须分开，
  // 否则在登录页填的地址会串进账号设置里的绑定草稿。
  @State loginEmail: string = '';
  @State loginEmailCode: string = '';
  @State loginEmailCooldown: number = 0;
  @State loginEmailNotice: string = '';
  @State pending: AppData | undefined = undefined;
  @State partnerPreview: boolean = false;
  @State partnerRelation: PartnerRelation | undefined = undefined;
  @State partnerView: boolean = false;
  @State partnerCourses: Course[] = [];
  @State partnerLoading: boolean = false;
  @State previewWeek: number = 1;
  @State examDirty: boolean = false;
  @State settingsDirty: boolean = false;
  @State backgroundStrength: number = 20;
  @State gridSpacing: number = 4;
  @State backgroundFailed: boolean = false;
  @State backgroundHistory: BackgroundRecord[] = [];
  @State backgroundHistoryError: string = '';
  @State savedPhoto: AlbumPhoto | undefined = undefined;
  @State calendarFallbackWeek: number = -1;
  @State detailVisible: boolean = false;
  @State detailCourse: Course = new Course();
  @State detailCourses: Course[] = [];
  @State detailPartner: boolean = false;
  @State detailClassmatesBusy: boolean = false;
  @State detailClassmatesText: string = '';
  @State detailClassmatesMessage: string = '';
  private detailClassmatesGeneration: number = 0;
  private detailEditorCourse: Course = new Course();
  private backgroundHistoryGeneration: number = 0;
  @State autoSyncMessage: string = '';
  @State cloudConflict: boolean = false;
  @State widgetDisplay: WidgetDisplayConfig = new WidgetDisplayConfig();
  @State widgetDisplayError: string = '';
  private cloudConflictSession: AuthSession | undefined = undefined;
  private store: AppStore = AppStore.shared();
  private cloud: CloudService = new CloudService();
  private autoSync: AutoSyncService = new AutoSyncService((message: string): void => { this.autoSyncMessage = message; }, (): void => { if (this.ready) { this.data = this.store.snapshot(); } },
    (session: AuthSession): void => { this.markCloudConflict(session); });
  private timer: number = -1;
  private partnerGeneration: number = 0;
  private partnerRelationSession: string = '';
  private partnerDataSession: string = '';
  private shareInput: TextInputController = new TextInputController();
  private context(): common.UIAbilityContext { return this.getUIContext().getHostContext() as common.UIAbilityContext; }
  private bg(): string { return GlassTheme.background(this.dark); }
  private surface(): string { return GlassTheme.surface(this.dark); }
  private ink(): string { return GlassTheme.ink(this.dark); }
  private muted(): string { return GlassTheme.muted(this.dark); }
  private accent(): string { return GlassTheme.accent(this.dark); }

  /** 第三方集成能力位：服务端没下发时按编译期常量回退，避免老服务端把入口全关掉。 */
  private integrations(): AppIntegrations {
    const config = this.appConfig.integrations;
    if (config.managed) { return config; }
    return AppIntegrations.compileTimeFallback();
  }

  private smsConfigured(): boolean { return this.integrations().sms; }

  private mailConfigured(): boolean { return this.integrations().mail; }

  /**
   * 登录页可用的方式。短信通道被后台关掉时「短信登录」不该继续出现；
   * 邮箱通道关闭时同理。密码登录永远可用，服务端账号密码不依赖第三方通道。
   */
  private loginModes(): LoginMode[] {
    const modes: LoginMode[] = [LoginMode.ACCOUNT];
    if (this.smsConfigured()) { modes.push(LoginMode.SMS); }
    if (this.mailConfigured()) { modes.push(LoginMode.EMAIL); }
    return modes;
  }

  /** 把当前模式收敛到仍然可用的方式上，避免留在已被关闭的通道里。 */
  private normalizeLoginMode(): void {
    const modes = this.loginModes();
    if (!modes.includes(this.loginMode)) {
      this.loginMode = modes.includes(LoginMode.SMS) ? LoginMode.SMS : LoginMode.ACCOUNT;
      this.password = '';
      this.loginEmailCode = '';
    }
  }

  private loginModeLabel(mode: LoginMode): string {
    if (mode === LoginMode.SMS) { return '短信登录'; }
    if (mode === LoginMode.EMAIL) { return '邮箱登录'; }
    return '密码登录';
  }

  /** 切到指定登录方式；验证码与密码不跨通道复用，切一次清一次。 */
  private switchLoginMode(mode: LoginMode): void {
    this.loginMode = mode;
    this.password = '';
    this.loginEmailCode = '';
    this.loginEmailNotice = '';
  }

  /** 拉取邮箱绑定状态；未登录或后台关闭邮件通道时静默跳过。 */
  private async refreshEmailBinding(): Promise<void> {
    const session = this.store.auth();
    if (!session.token || !this.mailConfigured()) { this.emailBindingDirty = false; return; }
    try {
      const status = await this.cloud.fetchEmailBinding(session);
      this.checkSession(session);
      this.emailBound = status.bound;
      this.emailVerified = status.verified;
      this.emailAddress = status.email;
      this.emailBindingDirty = true;
      this.emailBindingMessage = status.bound ? '已绑定' : '尚未绑定';
    } catch (_) {
      // 读取失败不打断设置页，保留上一次已知状态。
      this.emailBindingDirty = true;
    }
  }

  /** 打开云同步页：顺带刷新邮箱绑定状态，失败不阻塞页面。 */
  private openAccountPage(): void {
    this.page = 'account';
    this.run(async (): Promise<void> => { await this.refreshEmailBinding(); });
  }

  private openEmailBinding(): void {
    if (this.emailBound) {
      this.message = `当前已绑定 ${this.emailAddress}，重新绑定会替换原邮箱`;
    }
    this.emailDraft = this.emailBound ? this.emailAddress : '';
    this.emailCode = '';
    this.emailBindingOpen = true;
  }

  /** 发送邮箱验证码：倒计时按服务端下发的重发间隔走，不写死 60 秒。 */
  private sendEmailCode(): void {
    this.run(async (): Promise<void> => {
      const session = this.store.auth();
      const seconds = await this.cloud.sendEmailCode(session, this.emailDraft);
      this.checkSession(session);
      this.emailCooldown = Math.max(10, Math.min(seconds, 600));
      this.message = '验证码已发送至该邮箱';
    });
  }

  private bindEmail(): void {
    this.run(async (): Promise<void> => {
      const session = this.store.auth();
      await this.cloud.bindEmail(session, this.emailDraft, this.emailCode);
      this.checkSession(session);
      this.emailBindingOpen = false;
      this.emailCode = '';
      this.message = '邮箱绑定成功';
      await this.refreshEmailBinding();
    });
  }

  private unbindEmail(): void {
    this.run(async (): Promise<void> => {
      const session = this.store.auth();
      await this.cloud.unbindEmail(session);
      this.checkSession(session);
      this.message = '邮箱已解绑';
      await this.refreshEmailBinding();
    });
  }

  private fieldFocus(id: string, editing: boolean): void {
    if (editing) { this.focusedInput = id; }
    else if (this.focusedInput === id) { this.focusedInput = ''; }
  }

  aboutToAppear(): void {
    this.autoSync.reset();
    this.reduceMotion = MotionPrefs.reduceMotion();
    this.stopMotionWatch = MotionPrefs.observe((reduce: boolean): void => { this.reduceMotion = reduce; });
    this.load();
    this.timer = setInterval((): void => { if (this.cooldown > 0) { this.cooldown -= 1; } if (this.emailCooldown > 0) { this.emailCooldown -= 1; } if (this.loginEmailCooldown > 0) { this.loginEmailCooldown -= 1; } }, 1000);
  }

  aboutToDisappear(): void {
    this.updateVisible = false; this.updateRequest += 1;
    if (this.timer >= 0) { clearInterval(this.timer); } this.autoSync.stop(); this.keepScreen(false);
    this.stopMotionWatch(); this.stopMotionWatch = (): void => {};
  }

  onPageShow(): void {
    this.updateVisible = true;
    if (this.ready) {
      const previous = this.data.settings.reminderEnabled || this.data.settings.nextDaySummaryEnabled;
      this.data = this.store.snapshot();
      this.backgroundStrength = this.data.settings.backgroundOpacity;
      this.gridSpacing = this.data.settings.gridSpacing;
      this.week = currentWeek(this.data.settings);
      this.refreshSystems(previous, false).catch((err: Error): void => { this.systemMessage = err.message; });
      this.autoSync.schedule();
    }
    this.screenModeChanged();
    this.offerUpdate();
  }

  onPageHide(): void {
    this.updateVisible = false;
    if (this.page === 'transfer' && !this.pending) { this.shareInput.stopEditing(); }
    this.keepScreen(false);
  }

  private screenModeChanged(): void {
    if (this.page !== 'account') { this.loginAgreed = false; }
    if (this.page || this.tab !== 2) { this.clockLocked = false; this.clockImmersive = false; this.clockWide = false; }
    if (this.ready) { this.keepScreen(this.tab === 2 && !this.page); }
  }

  private keepScreen(enabled: boolean): void {
    window.getLastWindow(this.context()).then(async (main: window.Window): Promise<void> => { await main.setWindowKeepScreenOn(enabled); }).catch((err: Error): void => { if (enabled) { this.systemMessage = `屏幕常亮未开启：${err.message}`; } });
  }

  onBackPress(): boolean {
    if (this.busy) { return true; }
    if (this.detailVisible) { this.closeCourseDetails(); return true; }
    if (this.page === 'transfer' && !this.pending) { this.shareInput.stopEditing(); }
    if (!this.page && !this.pending && this.tab === 2) {
      if (this.clockLocked) { this.clockUnlockRequest += 1; }
      else if (this.clockImmersive && !this.clockWide) { this.clockImmersive = false; }
      else { this.tab = 3; this.settingsSection = 'tools'; }
      return true;
    }
    if (this.page === 'course') {
      AlertDialog.show({ title: '放弃本次编辑？', message: '尚未保存的课程修改将丢失。', primaryButton: { value: '继续编辑', action: (): void => {} }, secondaryButton: { value: '放弃', action: (): void => { this.page = ''; } } });
      return true;
    }
    if (this.pending) { this.pending = undefined; return true; }
    if (this.page) { this.page = ''; this.password = ''; return true; }
    if (this.showWeeks) { this.showWeeks = false; return true; }
    if (this.tab !== 0) {
      this.navigate((): void => {
        // 从「切换栏已隐藏」提示跳进来的设置页，返回键直接回课表，
        // 不再逐级退出显示设置 → 课表设置 → 设置首页。
        if (this.tab === 3 && this.settingsShortcut) { this.settingsShortcut = false; this.tab = 0; }
        else if (this.tab === 3 && this.settingsSection !== 'menu') { this.settingsSection = this.settingsParent(); }
        else { this.tab = 0; }
      });
      return true;
    }
    if (this.examDirty || this.settingsDirty) {
      this.navigate((): void => { this.context().terminateSelf().catch((err: Error): void => { this.message = err.message; }); });
      return true;
    }
    return false;
  }

  private navigate(action: () => void): void {
    if (this.busy) { return; }
    if (this.examDirty || this.settingsDirty) {
      AlertDialog.show({ title: '放弃未保存的修改？', message: '离开后，尚未保存的设置或考试编辑将丢失。', primaryButton: { value: '继续编辑', action: (): void => {} }, secondaryButton: { value: '放弃并离开', action: (): void => { this.examDirty = false; this.settingsDirty = false; action(); } } });
    } else { action(); }
  }

  /** 教务导入需要登录：未登录时在点击处提示，并提供直达登录的入口。 */
  private openEduImport(): void {
    if (this.session.token) {
      this.pendingEduImport = false;
      this.goEduImport();
      return;
    }
    this.pendingEduImport = true;
    AlertDialog.show({
      title: '需要登录',
      message: '教务导入需要登录晚风账号，登录后才能解析并保存课表。登录成功后会自动继续进入教务导入。',
      primaryButton: { value: '去登录', action: (): void => { this.page = 'account'; } },
      secondaryButton: { value: '取消', action: (): void => { this.pendingEduImport = false; } }
    });
  }

  private goEduImport(): void {
    this.getUIContext().getRouter().pushUrl({ url: 'pages/EduImport' }).catch((error: Error): void => { this.message = error.message; });
  }

  private async checkUpdate(automatic: boolean = false): Promise<void> {
    if (this.updateChecking) { return; }
    const request = ++this.updateRequest; this.updateChecking = true;
    this.updateMessage = '正在向华为应用市场检查鸿蒙版更新…';
    try {
      const result = await AppUpdateService.check(this.context());
      if (request !== this.updateRequest) { return; }
      this.updateAvailable = result.state === 'available'; this.updateMessage = result.message;
      if (!this.updateAvailable) { this.automaticUpdatePending = false; }
      if (this.updateAvailable) {
        if (automatic) { this.automaticUpdatePending = true; this.offerUpdate(); }
        else if (this.updateVisible && this.page === 'about') { this.offerUpdate(true); }
      }
    } finally { if (request === this.updateRequest) { this.updateChecking = false; } }
  }

  private offerUpdate(manual: boolean = false): void {
    if (!this.updateAvailable || !this.updateVisible || !this.ready || this.busy || this.pending || this.page === 'course' || this.examDirty || this.settingsDirty) { return; }
    if (!manual && (!this.automaticUpdatePending || this.page || this.tab !== 0 || !AppUpdateService.claimAutomaticPrompt())) { return; }
    this.automaticUpdatePending = false;
    AlertDialog.show({ title: '发现鸿蒙新版本', message: '华为应用市场有可更新版本，可查看版本说明并选择是否更新。',
      primaryButton: { value: '稍后再说', action: (): void => {} },
      secondaryButton: { value: '查看更新', action: (): void => { this.showUpdate(); } } });
  }

  private showUpdate(): void {
    if (!this.updateAvailable || this.updateChecking || !this.updateVisible) { return; }
    this.run(async (): Promise<void> => {
      await AppUpdateService.show(this.context()); this.updateMessage = '已请求打开应用市场更新窗口，安装结果以系统提示为准';
    });
  }

  private openWidgetTimetable(): void {
    if (!this.widgetOpenRequested || !this.ready || this.busy) { return; }
    this.widgetOpenRequested = false;
    const open = (): void => {
      if (this.page === 'transfer') { this.shareInput.stopEditing(); }
      this.closeCourseDetails();
      this.pending = undefined; this.page = ''; this.tab = 0; this.showWeeks = false; this.password = '';
    };
    if (this.page === 'course' || this.pending) {
      AlertDialog.show({ title: '返回课表？', message: '尚未保存的课程编辑或导入预览将丢失。',
        primaryButton: { value: '继续编辑', action: (): void => {} },
        secondaryButton: { value: '放弃并返回', action: open } });
    } else { this.navigate(open); }
  }

  private async load(): Promise<void> {
    try {
      await this.store.open(this.context());
      this.data = this.store.snapshot();
      this.session = this.store.auth();
      this.systemMessage = this.store.authWarning();
      this.week = currentWeek(this.data.settings);
      this.reminderMinutes = this.data.settings.reminderMinutes.toString();
      this.backgroundStrength = this.data.settings.backgroundOpacity;
      this.gridSpacing = this.data.settings.gridSpacing;
      this.applyTheme(this.data.settings.themeMode);
      try { this.homeView = await HomeViewPreference.read(this.context()); this.homeViewPersisted = true; }
      catch (error) { this.homeViewError = (error as Error).message; }
      try { this.homeTabBarVisible = await HomeTabBarPreference.read(this.context()); }
      catch (_) { this.homeTabBarVisible = true; }
      try { this.widgetDisplay = WidgetDisplayPreference.read(this.context()); }
      catch (error) { this.widgetDisplayError = (error as Error).message; }
      this.ready = true;
      if (this.session.token) { this.refreshPartnerRelation(false, true); }
      this.openWidgetTimetable();
      if (AppUpdateService.claimAutomaticCheck()) { this.checkUpdate(true).catch((): void => {}); }
      this.loadBackgroundHistory();
      this.autoSync.schedule();
      AppConfigService.load(this.context()).then((config): void => { this.appConfig = config; this.appName = config.name; this.description = config.description; this.normalizeLoginMode(); }).catch((): void => {});
      TimetableFormAbility.refreshAll(this.context(), this.data).catch((err: Error): void => { this.systemMessage = err.message; });
      if (this.data.settings.reminderEnabled || this.data.settings.nextDaySummaryEnabled) {
        ReminderService.reschedule(this.context(), this.data, false).then(async (): Promise<void> => { this.reminderCoverage = (await ReminderService.getCoverage(this.context())).message; }).catch((err: Error): void => { this.systemMessage = err.message; });
      }
    } catch (err) { this.fatal = (err as Error).message; }
  }

  private applyTheme(mode: string): void {
    this.context().getApplicationContext().setColorMode(mode === 'dark' ? ConfigurationConstant.ColorMode.COLOR_MODE_DARK : mode === 'light' ? ConfigurationConstant.ColorMode.COLOR_MODE_LIGHT : ConfigurationConstant.ColorMode.COLOR_MODE_NOT_SET);
    this.dark = mode === 'dark' || (mode === 'system' && this.context().config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK);
  }

  private systemThemeChanged(): void {
    if (this.ready && this.data.settings.themeMode === 'system') { this.dark = this.systemDark; }
  }

  private async run(action: () => Promise<void>): Promise<void> {
    if (this.busy) { return; }
    const requestedToken: string = this.store.auth().token;
    // End the real editor session before disabling or unmounting its field.
    // Returning from a preview must attach a new client on the next focus.
    if (this.page === 'transfer' && !this.pending) { this.shareInput.stopEditing(); }
    this.busy = true;
    this.message = '';
    try { await action(); } catch (err) {
      this.message = (err as Error).message || '操作未完成，请重试';
        if (err instanceof CloudError && err.code === 401 && this.session.token && this.store.auth().token === requestedToken) {
        this.clearPartner();
        this.clearCloudConflict();
        try { await this.store.saveAuth(new AuthSession()); this.session = new AuthSession(); }
        catch (_) { this.message += '；系统凭据清除失败，请重新登录'; }
      }
    }
    finally { this.busy = false; this.openWidgetTimetable(); this.offerUpdate(); }
  }

  private clearCloudConflict(): void { this.cloudConflict = false; this.cloudConflictSession = undefined; }

  private markCloudConflict(session: AuthSession): void {
    const current = this.store.auth();
    if (!session.token || current.uid !== session.uid || current.token !== session.token) { return; }
    this.cloudConflictSession = session; this.cloudConflict = true;
  }

  private async backupCloud(snapshot: AppData, session: AuthSession, expectedVersion?: number): Promise<void> {
    this.checkSession(session);
    try {
      const updated = await this.cloud.backup(snapshot, session, expectedVersion);
      this.checkSession(session);
      await this.store.updateCloudVersion(updated, session);
      this.data = this.store.snapshot(); this.clearCloudConflict();
      this.message = expectedVersion === undefined ? '云备份成功' : '已按确认的版本用本地课表覆盖云端';
    } catch (error) {
      if (error instanceof CloudError && error.code === 409) { this.markCloudConflict(session); }
      throw error as Error;
    }
  }

  private reviewCloudOverwrite(): void {
    this.run(async (): Promise<void> => {
      const session = this.store.auth(); const owner = this.cloudConflictSession;
      if (!this.cloudConflict || !owner || session.uid !== owner.uid || session.token !== owner.token) {
        this.clearCloudConflict(); throw new Error('账号或冲突状态已变化，请重新备份确认');
      }
      const local = this.store.snapshot(); const original = JSON.stringify(local);
      const remote = await this.cloud.restore(session);
      this.checkSession(session);
      if (this.page !== 'account' || JSON.stringify(this.store.snapshot()) !== original) { throw new Error('本地课表或页面已变化，请重新查看云端摘要'); }
      const version = remote.settings.cloudUpdatedAt;
      AlertDialog.show({ title: '使用本地覆盖云端？',
        message: `云端：${remote.courses.length} 门课程、${remote.exams.length} 场考试、${remote.templates.length} 套作息。\n本地：${local.courses.length} 门课程、${local.exams.length} 场考试、${local.templates.length} 套作息。\n将用当前本地内容替换刚读取的云端备份。云端再次变化时会重新提示冲突。`,
        primaryButton: { value: '取消', action: (): void => { this.message = '已取消覆盖云端，本地和云端均未修改'; } },
        secondaryButton: { value: '确认覆盖', action: (): void => {
          this.run(async (): Promise<void> => {
            this.checkSession(session);
            if (this.page !== 'account' || JSON.stringify(this.store.snapshot()) !== original) { throw new Error('本地课表或页面已变化，未覆盖云端，请重新查看摘要'); }
            await this.backupCloud(local, session, version);
          });
        } }
      });
    });
  }

  private async persist(next: AppData, authorizeReminders: boolean = false, resetCloudVersion: boolean = false, keepRecovery: boolean = false): Promise<void> {
    const hadReminder = this.data.settings.reminderEnabled || this.data.settings.nextDaySummaryEnabled;
    await this.store.save(next, resetCloudVersion, keepRecovery);
    this.data = this.store.snapshot();
    this.backgroundStrength = this.data.settings.backgroundOpacity;
    this.gridSpacing = this.data.settings.gridSpacing;
    this.backgroundFailed = false;
    this.applyTheme(this.data.settings.themeMode);
    this.week = Math.min(this.week, this.data.settings.maxWeek);
    await this.refreshSystems(hadReminder, authorizeReminders);
    this.autoSync.schedule();
  }

  private saveWidgetDisplay(mode: string, count: number): void {
    this.run(async (): Promise<void> => {
      const config = new WidgetDisplayConfig(); config.smallMode = mode; config.maxCourses = count;
      await WidgetDisplayPreference.write(this.context(), config);
      this.widgetDisplay = WidgetDisplayPreference.read(this.context()); this.widgetDisplayError = '';
      try { await TimetableFormAbility.refreshAll(this.context(), this.store.snapshot()); }
      catch (error) { throw new Error(`卡片设置已保存，桌面刷新未完成：${(error as Error).message}`); }
      this.message = '桌面卡片设置已保存';
    });
  }

  private async refreshSystems(hadReminder: boolean, authorizeReminders: boolean): Promise<void> {
    this.systemMessage = '';
    try { await TimetableFormAbility.refreshAll(this.context(), this.data); }
    catch (err) { this.systemMessage = (err as Error).message; }
    if (hadReminder || this.data.settings.reminderEnabled || this.data.settings.nextDaySummaryEnabled) {
      try {
        await ReminderService.reschedule(this.context(), this.data, authorizeReminders);
        this.reminderCoverage = (await ReminderService.getCoverage(this.context())).message;
      } catch (err) { this.systemMessage += `${this.systemMessage ? '；' : ''}${(err as Error).message}`; }
    }
  }

  private openCourse(course: Course): void {
    if (this.partnerView) { this.showPartnerCourse(course); return; }
    this.editing = JSON.parse(JSON.stringify(course)) as Course;
    this.message = '';
    this.page = 'course';
    this.closeCourseDetails();
  }

  private changeBackground(): void {
    this.run(async (): Promise<void> => {
      const selected = await BackgroundService.select(this.context());
      if (selected === undefined) { return; }
      const next = cloneData(this.data);
      next.settings.customBgImage = selected.value;
      await this.persist(next);
      const generation = ++this.backgroundHistoryGeneration;
      try {
        const records = await BackgroundHistory.remember(this.context(), selected.bytes);
        if (generation === this.backgroundHistoryGeneration) { this.backgroundHistory = records; this.backgroundHistoryError = ''; }
      } catch (_) { this.backgroundHistoryError = '背景已保存，但未加入历史记录。需要时可重新从相册选择。'; }
      this.message = '课表背景已保存，文件备份会保留此图片；口令分享会隐藏背景';
    });
  }

  private loadBackgroundHistory(): void {
    const generation = ++this.backgroundHistoryGeneration;
    BackgroundHistory.list(this.context()).then((records: BackgroundRecord[]): void => {
      if (generation === this.backgroundHistoryGeneration) { this.backgroundHistory = records; this.backgroundHistoryError = ''; }
    }).catch((): void => { if (generation === this.backgroundHistoryGeneration) { this.backgroundHistoryError = '背景历史暂不可用，可重试加载'; } });
  }

  private useBackgroundHistory(id: number): void {
    this.run(async (): Promise<void> => {
      if (this.settingsDirty) { throw new Error('请先保存或放弃下方设置修改'); }
      const selected = await BackgroundHistory.get(this.context(), id);
      const next = cloneData(this.data); next.settings.customBgImage = selected.value;
      await this.persist(next); this.message = '历史背景已应用';
    });
  }

  private removeBackgroundHistory(id: number): void {
    this.run(async (): Promise<void> => {
      const generation = ++this.backgroundHistoryGeneration;
      const records = await BackgroundHistory.remove(this.context(), id);
      if (generation === this.backgroundHistoryGeneration) { this.backgroundHistory = records; this.backgroundHistoryError = ''; }
      this.message = '背景历史记录已移除';
    });
  }

  private saveAppearance(): void {
    this.run(async (): Promise<void> => {
      const next = cloneData(this.data);
      next.settings.backgroundOpacity = Math.round(this.backgroundStrength);
      next.settings.gridSpacing = Math.round(this.gridSpacing);
      try { await this.persist(next); }
      finally { this.backgroundStrength = this.data.settings.backgroundOpacity; this.gridSpacing = this.data.settings.gridSpacing; }
    });
  }

  private addCourse(day: number = 0, section: number = 1): void {
    if (this.partnerView) { return; }
    const course = new Course();
    course.dayIndex = day;
    course.startSection = section;
    course.endSection = Math.min(section + 1, this.template().times.length);
    course.colorIndex = this.data.courses.length % COURSE_COLORS.length;
    this.openCourse(course);
  }

  private saveCourse(courses: Course[]): void {
    this.run(async (): Promise<void> => {
      if (!courses.length) { throw new Error('至少选择一个上课节次'); }
      const next = cloneData(this.data);
      const copies = JSON.parse(JSON.stringify(courses)) as Course[];
      const editedId = this.editing.id;
      if (editedId && !next.courses.some((course: Course): boolean => course.id === editedId)) { throw new Error('原课程已变化，请重新打开后编辑'); }
      if (copies.some((course: Course, index: number): boolean => course.id !== (index === 0 ? editedId : 0))) {
        throw new Error('课程记录已变化，请重新打开后编辑');
      }
      let nextId = Math.max(Date.now(), ...next.courses.map((course: Course): number => course.id), 0) + 1;
      const updatedAt = Date.now();
      copies.forEach((course: Course): void => { course.id = course.id || nextId++; course.updatedAt = updatedAt; });
      next.courses = next.courses.filter((course: Course): boolean => course.id !== editedId).concat(copies);
      await this.persist(next);
      this.page = '';
      this.message = copies.length === 1 ? '课程已保存' : `已保存 ${copies.length} 个课程块`;
    });
  }

  private template(): ScheduleTemplate {
    return this.data.templates.find((t: ScheduleTemplate): boolean => t.id === this.data.settings.activeScheduleId) || this.data.templates[0];
  }

  private visible(day: number, week: number = this.week): Course[] {
    const courses = this.partnerView ? this.partnerCourses : this.data.courses;
    return courses.filter((c: Course): boolean => c.dayIndex === day && (c.weeks.includes(week) || this.data.settings.showOtherWeek));
  }

  private choose(course: Course): void {
    // Every rendered record in this time span remains reachable, including
    // courses from another week when that display option is enabled.
    if (this.partnerView) { this.showPartnerCourse(course); return; }
    this.showCourseDetails(course);
  }

  private chooseById(id: number, day: number, week: number): void {
    const source = this.partnerView ? this.partnerCourses : this.data.courses;
    const course = source.find((item: Course): boolean => item.id === id && item.dayIndex === day &&
      (item.weeks.includes(week) || this.data.settings.showOtherWeek));
    if (!course) { this.message = '课程已变化，请重新查看课表'; return; }
    this.choose(course);
  }

  private courseWeekText(course: Course): string {
    const weeks = Array.from(new Set(course.weeks)).sort((a: number, b: number): number => a - b);
    const ranges: string[] = [];
    let start = 0;
    let end = 0;
    weeks.forEach((week: number): void => {
      if (!start) { start = week; end = week; return; }
      if (week === end + 1) { end = week; return; }
      ranges.push(start === end ? start.toString() : `${start}–${end}`);
      start = week;
      end = week;
    });
    if (start) { ranges.push(start === end ? start.toString() : `${start}–${end}`); }
    return ranges.length ? `${ranges.join('、')} 周` : '未设置教学周';
  }

  private showCourseDetails(course: Course): void {
    if (this.partnerView) { this.showPartnerCourse(course); return; }
    const courses = this.visible(course.dayIndex).filter((other: Course): boolean =>
      other.startSection <= course.endSection && other.endSection >= course.startSection)
      .sort((left: Course, right: Course): number => left.startSection - right.startSection || left.endSection - right.endSection);
    this.openCourseDetails(course, courses, false);
    this.page = 'course-detail';
  }

  private openCourseDetails(course: Course, courses: Course[], partner: boolean): void {
    this.detailCourse = course;
    this.detailEditorCourse = JSON.parse(JSON.stringify(course)) as Course;
    this.detailCourses = courses;
    this.detailPartner = partner;
    this.detailVisible = true;
    this.detailClassmatesBusy = false;
    this.detailClassmatesText = '';
    this.detailClassmatesMessage = '';
    this.message = '';
    this.loadCourseDetailClassmates();
  }

  private closeCourseDetails(): void {
    this.detailVisible = false;
    this.detailCourse = new Course();
    this.detailEditorCourse = new Course();
    this.detailCourses = [];
    this.detailPartner = false;
    this.detailClassmatesGeneration += 1;
    this.detailClassmatesBusy = false;
    this.detailClassmatesText = '';
    this.detailClassmatesMessage = '';
    if (this.page === 'course-detail') { this.page = ''; }
  }

  private selectDetailCourse(course: Course): void {
    if (course.id === this.detailCourse.id && course.name === this.detailCourse.name &&
      course.startSection === this.detailCourse.startSection && course.endSection === this.detailCourse.endSection) { return; }
    this.detailCourse = course;
    this.detailEditorCourse = JSON.parse(JSON.stringify(course)) as Course;
    this.detailClassmatesBusy = false;
    this.detailClassmatesText = '';
    this.detailClassmatesMessage = '';
    this.loadCourseDetailClassmates();
  }

  private detailCourseKey(course: Course): string {
    return JSON.stringify([course.id, course.name, course.teacher, course.startSection, course.endSection]);
  }

  private async loadCourseDetailClassmates(): Promise<void> {
    const generation = ++this.detailClassmatesGeneration;
    this.detailClassmatesBusy = false;
    this.detailClassmatesText = '';
    this.detailClassmatesMessage = '';
    if (!this.detailVisible || this.detailPartner) { return; }
    const course = this.detailCourse;
    const key = this.detailCourseKey(course);
    const session = this.store.auth();
    if (!session.token || session.uid <= 0) { return; }
    const sectionLabel = course.startSection === course.endSection ?
      `第${course.startSection}节` : `第${course.startSection}-${course.endSection}节`;
    this.detailClassmatesBusy = true;
    try {
      const result = await this.cloud.classmatesCount(course.name, sectionLabel, course.teacher, session);
      const current = this.store.auth();
      if (!this.detailVisible || this.detailPartner || generation !== this.detailClassmatesGeneration ||
        key !== this.detailCourseKey(this.detailCourse) || current.uid !== session.uid || current.token !== session.token) { return; }
      this.detailClassmatesText = result;
    } catch (error) {
      const current = this.store.auth();
      if (this.detailVisible && !this.detailPartner && generation === this.detailClassmatesGeneration &&
        key === this.detailCourseKey(this.detailCourse) && current.uid === session.uid && current.token === session.token) {
        this.detailClassmatesMessage = (error as Error).message || '共同上课人数查询失败';
      }
    } finally {
      if (this.detailVisible && generation === this.detailClassmatesGeneration) { this.detailClassmatesBusy = false; }
    }
  }

  private async copy(text: string): Promise<void> {
    await pasteboard.getSystemPasteboard().setData(pasteboard.createData(pasteboard.MIMETYPE_TEXT_PLAIN, text));
    this.message = '已复制到剪贴板';
  }

  /** 打开协议类外链；协议校验与 AboutPanel 的 onOpen 保持一致，失败时提示而不是静默。 */
  private openLegalDoc(address: string): void {
    this.run(async (): Promise<void> => {
      const target = new url.URL(address);
      if (!['http:', 'https:'].includes(target.protocol) || target.username || target.password) { throw new Error('链接地址无效'); }
      try {
        await this.context().startAbility({ action: 'ohos.want.action.viewData', uri: address, entities: ['entity.system.browsable'] });
      } catch (_) {
        throw new Error('无法打开链接，请检查是否已安装浏览器，或复制 www.yuncampus.cn 后在浏览器打开');
      }
    });
  }

  /** 登录页的“登录即表示同意《用户协议》与《隐私政策》。”——两个书名号标题单独可点。 */
  @Builder
  legalConsentHint(fontSize: number) {
    Text() {
      Span('登录即表示同意').fontSize(fontSize).fontColor(this.muted())
      Span('《用户协议》').fontSize(fontSize).fontColor(this.accent()).decoration({ type: TextDecorationType.Underline, color: this.accent() })
        .onClick((): void => this.openLegalDoc(AppEnvironment.USER_AGREEMENT_URL))
      Span('与').fontSize(fontSize).fontColor(this.muted())
      Span('《隐私政策》').fontSize(fontSize).fontColor(this.accent()).decoration({ type: TextDecorationType.Underline, color: this.accent() })
        .onClick((): void => this.openLegalDoc(AppEnvironment.PRIVACY_POLICY_URL))
      Span('。').fontSize(fontSize).fontColor(this.muted())
    }
    .fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
    .accessibilityText('登录即表示同意用户协议与隐私政策，可点开查看')
  }

  /** 勾选框右侧的“我已阅读并同意用户协议与隐私政策”，两个标题单独可点。 */
  @Builder
  legalConsentLabel(fontSize: number) {
    Text() {
      Span('我已阅读并同意').fontSize(fontSize).fontColor(this.muted())
      Span('用户协议').fontSize(fontSize).fontColor(this.accent()).decoration({ type: TextDecorationType.Underline, color: this.accent() })
        .onClick((): void => this.openLegalDoc(AppEnvironment.USER_AGREEMENT_URL))
      Span('与').fontSize(fontSize).fontColor(this.muted())
      Span('隐私政策').fontSize(fontSize).fontColor(this.accent()).decoration({ type: TextDecorationType.Underline, color: this.accent() })
        .onClick((): void => this.openLegalDoc(AppEnvironment.PRIVACY_POLICY_URL))
    }
    .layoutWeight(1)
    .fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
    .accessibilityText('我已阅读并同意用户协议与隐私政策，可点开查看')
  }

  private preview(next: AppData, partner: boolean = false, session?: AuthSession): void { this.pending = next; this.partnerPreview = partner; this.previewSession = session; this.previewWeek = currentWeek(next.settings); this.message = ''; }

  private importData(replace: boolean): void {
    this.run(async (): Promise<void> => {
      if (!this.pending) { return; }
      if (this.previewSession) { this.checkSession(this.previewSession); }
      const imported = cloneData(this.pending);
      if (!replace) {
        const next = cloneData(this.data);
        const shift = imported.settings.weekStartsOnSunday === next.settings.weekStartsOnSunday ? 0 : next.settings.weekStartsOnSunday ? 1 : 6;
        const count = Math.max(...imported.courses.map((c: Course): number => c.endSection), 0);
        if (count > this.template().times.length) { throw new Error('导入课程超出当前作息节数，请选择替换，或先扩充作息'); }
        const firstId = Math.max(Date.now(), ...next.courses.map((c: Course): number => c.id), 0) + 1;
        imported.courses.forEach((course: Course, index: number): void => {
          course.id = firstId + index;
          course.dayIndex = (course.dayIndex + shift) % 7;
          next.courses.push(course);
        });
        next.settings.maxWeek = Math.max(next.settings.maxWeek, imported.settings.maxWeek);
        next.exams = mergeExams(this.data.exams, imported.exams);
        await this.persist(next);
      } else {
        imported.settings.themeMode = this.data.settings.themeMode;
        imported.exams = mergeExams(this.data.exams, imported.exams);
        await this.persist(imported, false, this.previewSession !== undefined, true);
        this.week = currentWeek(this.data.settings);
      }
      this.pending = undefined;
      this.page = '';
      this.tab = 0;
      this.message = '课表导入成功';
    });
  }

  private checkSession(session: AuthSession): void {
    if (session.token !== this.store.auth().token || session.uid !== this.store.auth().uid) { throw new Error('登录状态已变化，请重新操作'); }
  }

  private shareOption(currentWeekOnly: boolean, value: boolean): void {
    if (this.busy) { return; }
    if (currentWeekOnly) {
      if (this.shareOnlyCurrentWeek === value) { return; }
      this.shareOnlyCurrentWeek = value;
    } else {
      if (this.shareHideRemarks === value) { return; }
      this.shareHideRemarks = value;
    }
    if (this.shareGenerated) { this.shareCode = ''; this.shareGenerated = false; }
  }

  private shareWeekChanged(): void {
    if (this.shareGenerated && this.shareOnlyCurrentWeek) {
      this.shareCode = ''; this.shareGenerated = false;
      this.message = '查看周次已变化，请重新创建分享口令';
    }
  }

  private async loadOwnedShares(): Promise<void> {
    const session = this.store.auth();
    const rows = await this.cloud.listShares(session);
    this.ownedShares = rows;
    this.ownedSharesToken = session.token;
  }

  private confirmShareRevocation(code: string): void {
    const session = this.store.auth();
    if (!session.token || session.token !== this.ownedSharesToken) { return; }
    AlertDialog.show({ title: '撤销分享口令？', message: '撤销后无法继续导入，已经另存的课表仍在对方设备上。',
      primaryButton: { value: '取消', action: (): void => {} },
      secondaryButton: { value: '确认撤销', action: (): void => {
        this.run(async (): Promise<void> => {
          await this.cloud.revokeShare(code, session);
          this.ownedShares = this.ownedShares.filter((row: OwnedShare): boolean => row.code !== code);
        });
      } } });
  }

  private async createShareCode(): Promise<void> {
    const week = this.week; const onlyCurrentWeek = this.shareOnlyCurrentWeek; const hideRemarks = this.shareHideRemarks;
    this.shareCode = ''; this.shareGenerated = false;
    const code = await this.cloud.createShare(this.data, hideRemarks, week, onlyCurrentWeek);
    if ((onlyCurrentWeek && week !== this.week) || onlyCurrentWeek !== this.shareOnlyCurrentWeek || hideRemarks !== this.shareHideRemarks) {
      throw new Error('分享范围已变化，请重新创建口令');
    }
    this.shareCode = code; this.shareGenerated = true; this.message = '分享口令已生成，可点击下方复制';
  }

  private setHomeView(mode: string): void {
    if (this.homeView === mode && this.homeViewPersisted) { return; }
    this.run(async (): Promise<void> => {
      await HomeViewPreference.write(this.context(), mode); this.homeView = mode; this.homeViewPersisted = true; this.homeViewError = '';
    });
  }

  /** 切换栏当前是否收起：手动收起是持久态，自动收起只在滚动时临时生效。 */
  private homeTabBarHidden(): boolean {
    return !this.homeTabBarVisible || this.homeTabBarAutoHidden;
  }

  /** 手动收起：立刻收起并写偏好；自动收起的状态一并清掉，避免恢复时打架。 */
  private hideHomeTabBar(): void {
    if (!this.homeTabBarVisible) { return; }
    this.homeTabBarVisible = false;
    this.homeTabBarAutoHidden = false;
    this.homeTabBarAccum = 0;
    HomeTabBarPreference.write(this.context(), false).catch((err: Error): void => {
      this.message = err.message;
    });
  }

  /** 设置面板里的开关：重新显示时回到首页可见状态。 */
  private setHomeTabBarVisible(visible: boolean): void {
    if (this.homeTabBarVisible === visible) { return; }
    this.homeTabBarVisible = visible;
    this.homeTabBarAutoHidden = false;
    this.homeTabBarAccum = 0;
    HomeTabBarPreference.write(this.context(), visible).catch((err: Error): void => {
      this.message = err.message;
    });
  }

  /**
   * 首页滚动信号：向下滚（yOffset 为负）累计 40vp 收起，向上滚恢复。
   * 与 Android 端同一套阈值和方向语义，两端手感保持一致。
   */
  private onHomeScroll(offsetY: number): void {
    const threshold: number = 40;
    if (!this.homeTabBarVisible) { return; }
    if (this.homeTabBarAutoHidden) {
      if (offsetY <= 0) { this.homeTabBarAccum = 0; return; }
      this.homeTabBarAccum += offsetY;
      if (this.homeTabBarAccum >= threshold) { this.homeTabBarAccum = 0; this.homeTabBarAutoHidden = false; }
      return;
    }
    if (offsetY >= 0) { this.homeTabBarAccum = 0; return; }
    this.homeTabBarAccum += -offsetY;
    if (this.homeTabBarAccum >= threshold) { this.homeTabBarAccum = 0; this.homeTabBarAutoHidden = true; }
  }

  private partnerSessionKey(session: AuthSession = this.store.auth()): string {
    return session.token && session.uid > 0 ? `${session.uid}:${session.token}` : '';
  }

  private clearPartner(): void {
    this.partnerGeneration += 1;
    this.partnerRelation = undefined;
    this.partnerView = false;
    this.partnerCourses = [];
    this.partnerLoading = false;
    this.partnerRelationSession = '';
    this.partnerDataSession = '';
  }

  private partnerLabel(): string {
    const relation = this.partnerRelation;
    if (!relation) { return '伙伴'; }
    if (relation.customLabel) { return relation.customLabel; }
    if (relation.relationType === 'couple') { return '恋人'; }
    if (relation.relationType === 'brother') { return '兄弟'; }
    if (relation.relationType === 'bestie') { return '闺蜜'; }
    return '伙伴';
  }

  private async refreshPartnerRelation(reportError: boolean, force: boolean = false): Promise<void> {
    const session = this.store.auth();
    const key = this.partnerSessionKey(session);
    if (!key) { this.clearPartner(); return; }
    if (!force && this.partnerRelationSession === key) { return; }
    const generation = ++this.partnerGeneration;
    if (force) {
      this.partnerView = false;
      this.partnerCourses = [];
      this.partnerDataSession = '';
    }
    try {
      const relation = await this.cloud.fetchPartnerRelation(session);
      this.checkSession(session);
      if (generation !== this.partnerGeneration) { return; }
      this.partnerRelation = relation;
      this.partnerRelationSession = key;
      if (!relation) {
        this.partnerView = false;
        this.partnerCourses = [];
        this.partnerDataSession = '';
      }
    } catch (error) {
      if (generation === this.partnerGeneration && reportError) {
        this.message = (error as Error).message || '伙伴关系读取失败';
      }
    }
  }

  private async checkedPartnerRelation(): Promise<PartnerRelation> {
    const session = this.store.auth();
    const key = this.partnerSessionKey(session);
    if (!key) { throw new Error('请先登录晚风账号'); }
    if (this.partnerRelationSession !== key) { await this.refreshPartnerRelation(true, true); }
    this.checkSession(session);
    const relation = this.partnerRelation;
    if (!relation) { throw new Error('暂未绑定伙伴关系'); }
    if (!relation.shareTimetable) { throw new Error('对方未开启课表共享'); }
    return relation;
  }

  private async loadPartnerTimetable(): Promise<void> {
    const session = this.store.auth();
    const key = this.partnerSessionKey(session);
    await this.checkedPartnerRelation();
    if (this.partnerDataSession === key) { return; }
    this.partnerLoading = true;
    try {
      const result = await this.cloud.partnerTimetable(session);
      this.checkSession(session);
      if (this.partnerSessionKey() !== key || !this.partnerRelation?.shareTimetable) {
        throw new Error('账号或伙伴共享状态已变化，请重新操作');
      }
      this.partnerCourses = result.courses;
      this.partnerDataSession = key;
    } finally {
      this.partnerLoading = false;
    }
  }

  private togglePartnerView(show: boolean): void {
    this.run(async (): Promise<void> => {
      if (!show) { this.partnerView = false; return; }
      await this.loadPartnerTimetable();
      this.homeView = 'class';
      this.showWeeks = false;
      this.partnerView = true;
    });
  }

  private async openPartnerPreview(): Promise<void> {
    await this.checkedPartnerRelation();
    const session = this.store.auth();
    const result = await this.cloud.partnerTimetable(session);
    this.checkSession(session);
    this.preview(result, true);
  }

  private showPartnerCourse(course: Course): void {
    const courses = this.partnerCourses.filter((other: Course): boolean =>
      other.dayIndex === course.dayIndex && other.startSection <= course.endSection && other.endSection >= course.startSection)
      .sort((left: Course, right: Course): number => left.startSection - right.startSection || left.endSection - right.endSection);
    this.openCourseDetails(course, courses, true);
    this.page = 'course-detail';
  }

  private detailDayText(course: Course): string {
    const days = this.data.settings.weekStartsOnSunday ? ['周日','周一','周二','周三','周四','周五','周六'] : ['周一','周二','周三','周四','周五','周六','周日'];
    return days[course.dayIndex] || '';
  }

  private detailSectionText(course: Course): string {
    return course.startSection === course.endSection ?
      `第${course.startSection}节` : `第${course.startSection}-${course.endSection}节`;
  }

  private detailClockText(course: Course): string {
    const times = this.template().times;
    const first = times[course.startSection - 1];
    const last = times[course.endSection - 1];
    return first && last ? `${first.start}-${last.end}` : '未配置';
  }

  private isDetailCourse(course: Course): boolean {
    return course.id === this.detailCourse.id && course.name === this.detailCourse.name &&
      course.startSection === this.detailCourse.startSection && course.endSection === this.detailCourse.endSection;
  }

  private calendarOptions(): void {
    const week = this.week;
    ActionSheet.show({ title: '导出课程日历', message: '包含今天及以后的课程。同步仅管理晚风课表专属日历中的对应范围；ICS 文件可保存后导入其它日历。',
      sheets: [
        { title: '同步整个学期到系统日历', action: (): void => { this.confirmCalendar(0, false); } },
        { title: `同步查看的第 ${week} 周到系统日历`, action: (): void => { this.confirmCalendar(week, false); } },
        { title: '保存整个学期的 ICS 文件', action: (): void => { this.confirmCalendar(0, true); } },
        { title: `保存查看的第 ${week} 周的 ICS 文件`, action: (): void => { this.confirmCalendar(week, true); } },
        { title: '分享整个学期的 ICS 文件', action: (): void => { this.confirmCalendar(0, true, true); } },
        { title: `分享查看的第 ${week} 周的 ICS 文件`, action: (): void => { this.confirmCalendar(week, true, true); } }
      ] });
  }

  private confirmCalendar(week: number, file: boolean, share: boolean = false): void {
    try {
      const snapshot = cloneData(this.data); const plan = CalendarPlan.create(snapshot, week);
      if (!plan.occurrences.length) { this.message = `${plan.label}没有今天及以后的课程，未创建日历或文件`; return; }
      AlertDialog.show({ title: share ? '分享 ICS 日历文件？' : file ? '保存 ICS 日历文件？' : '同步到系统日历？',
        message: `${plan.label}，共 ${plan.occurrences.length} 条课程。包含今天已经结束的课程。${share ? '打开系统分享面板，由你选择接收方；不会自动发送。' : file ? '仅保存文件，不自动写入系统日历。' : '更新本应用专属日历中的对应课程，不影响范围外日程及其它日历。'}`,
        primaryButton: { value: '取消', action: (): void => {} },
        secondaryButton: { value: share ? '打开分享' : file ? '保存 ICS' : '同步', action: (): void => {
          this.run(async (): Promise<void> => {
            if (JSON.stringify(this.data) !== JSON.stringify(snapshot) || plan.date !== dateText(new Date())) { throw new Error('课表或日期已变化，请重新选择导出范围'); }
            if (share) {
              await IcsFileService.share(this.context(), plan); this.message = '日历分享面板已打开，是否发出以系统结果为准';
            } else if (file) {
              if (await IcsFileService.export(this.context(), plan)) { this.message = `ICS 日历文件已保存（${plan.label}，${plan.occurrences.length} 条课程）`; }
              else { this.message = '已取消保存 ICS 日历文件'; }
            } else {
              this.calendarFallbackWeek = -1;
              try {
                const added = await CalendarService.export(this.context(), snapshot, week);
                this.message = `系统日历同步完成（${plan.label}，${plan.occurrences.length} 条课程，本次新增 ${added} 条）`;
              } catch (error) { this.calendarFallbackWeek = week; throw error as Error; }
            }
          });
        } } });
    } catch (error) { this.message = (error as Error).message; }
  }

  /**
   * 动作条目的图标。标题是动态文案（备份摘要、登录名都会拼进标签），按语义关键字
   * 归类；命中不了时回落到右箭头，不给一个会误导人的图标。
   * 注意 label 是 actionLabel() 解析后的文案：auto-backup 会变成「自动云备份：已开启/已关闭」，
   * 所以这里匹配的是中文成品文案而不是原始 key。
   */
  private actionIcon(label: string): Resource {
    if (label.includes('自动云备份') || label.includes('备份到云端') || label.includes('使用本地覆盖云端')
      || label.includes('从云端恢复') || label.includes('晚风账号') || label.includes('云同步与备份')) {
      return $r('app.media.layout_cloud');
    }
    if (label.includes('口令') || label.includes('分享链接') || label.includes('伙伴课表')) {
      return $r('app.media.layout_share');
    }
    if (label.includes('图片') || label.includes('相册')) {
      return $r('app.media.layout_image');
    }
    if (label.includes('导入') || label.includes('教务') || label.includes('ICS')) {
      return $r('app.media.layout_calendar');
    }
    if (label.includes('导出')) {
      return $r('app.media.layout_download');
    }
    if (label.includes('退出')) {
      return $r('app.media.layout_logout');
    }
    if (label.includes('桌面课表卡片')) { return $r('app.media.layout_menu'); }
    if (label.includes('课程时钟')) { return $r('app.media.layout_clock'); }
    if (label.includes('取消')) { return $r('app.media.layout_info'); }
    return $r('app.media.layout_info');
  }

  @Builder
  action(label: string, detail: string, click: () => void) {
    Button() {
      Row({ space: 12 }) {
        // 动作条目原先没有图标，和上下相邻的设置条目混排时图标时有时无。
        Stack() {
          Image(this.actionIcon(this.actionLabel(label))).width(19).height(19).fillColor(this.accent()).accessibilityLevel('no')
        }.width(34).height(34).borderRadius(10).backgroundColor(this.dark ? '#244C7DD8' : '#243C77BA')
        Column({ space: 4 }) {
          Text(this.actionLabel(label)).fontSize(14).fontWeight(this.dark ? 460 : 500, { enableVariableFontWeight: true }).fontColor(this.ink()).fontFeature('"tnum" 1')
          if (this.actionDetail(label, detail)) { Text(this.actionDetail(label, detail)).fontSize(11).fontColor(this.muted()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).fontFeature('"tnum" 1').maxLines(3) }
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        Text('›').fontSize(24).fontColor(this.muted()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
      }.width('100%')
    }.type(ButtonType.Normal).width('100%').padding({ left: 14, right: 14, top: 12, bottom: 12 })
      .margin({ top: 3, bottom: 3 }).borderRadius(14).backgroundColor(GlassTheme.quietSurface(this.dark))
      .onClick((): void => { click(); }).enabled(!this.busy)
  }

  @Builder
  detailRow(label: string, value: string, id: string) {
    Row({ space: 14 }) {
      Text(label).width(72).fontSize(13).fontColor(this.muted()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
      Text(value).id(id).layoutWeight(1).fontSize(14).fontColor(this.ink()).fontWeight(this.dark ? 460 : 500, { enableVariableFontWeight: true })
        .lineHeight(22).copyOption(CopyOptions.InApp).textAlign(TextAlign.Start)
    }.width('100%').alignItems(VerticalAlign.Top)
  }

  @Builder
  courseDetails() {
    Column({ space: 14 }) {
      Row({ space: 12 }) {
        Button() { Image($r('app.media.layout_back')).width(22).height(22).fillColor(this.accent()) }
          .id('course-detail-back').width(44).height(44).backgroundColor(Color.Transparent)
          .accessibilityText('返回课表').onClick((): void => this.closeCourseDetails())
        Column({ space: 4 }) {
          Text(this.detailPartner ? `${this.partnerLabel()}的课程 · 只读` : '课程详情').fontSize(12).fontColor(this.accent()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
          Text(this.detailCourse.name).id('course-detail-title').fontSize(24).fontColor(this.ink())
            .fontWeight(this.dark ? 560 : 600, { enableVariableFontWeight: true }).maxLines(2)
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
      }.width('100%').alignItems(VerticalAlign.Top)
      if (!this.detailPartner && this.detailCourses.length > 1) {
        Text(`该时段共 ${this.detailCourses.length} 门课程`).fontSize(13).fontColor(this.accent())
          .fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).width('100%')
        Scroll() {
          Column({ space: 8 }) {
            ForEach(this.detailCourses, (course: Course, index: number) => {
              Button(`${course.name} · 第${course.startSection}–${course.endSection}节${this.isDetailCourse(course) ? ' ✓' : ''}`)
                .id(`course-detail-choice-${index}`).width('100%')
                .height(38).fontSize(13).fontWeight(this.dark ? 360 : 400).attributeModifier(new GlassButton(this.dark, this.isDetailCourse(course)))
                .onClick((): void => this.selectDetailCourse(course))
            }, (course: Course, index: number): string => `${course.id}-${index}`)
          }
        }.id('course-detail-choices').width('100%').height(this.detailCourses.length > 3 ? 138 : this.detailCourses.length * 46)
          .scrollBar(BarState.Auto)
      }
      ForEach([this.detailCourseKey(this.detailCourse)], (detailKey: string) => {
        Scroll() {
          Column({ space: 12 }) {
            this.detailRow('时间', `${this.detailDayText(this.detailCourse)} · ${this.detailSectionText(this.detailCourse)}`, 'course-detail-time')
            this.detailRow('节次时间', this.detailClockText(this.detailCourse), 'course-detail-clock')
            this.detailRow('地点', this.detailCourse.location || '未填写', 'course-detail-location')
            this.detailRow('教师', this.detailCourse.teacher || '未填写', 'course-detail-teacher')
            this.detailRow('备注', this.detailCourse.remark || '未填写', 'course-detail-remark')
            this.detailRow('教学周', this.courseWeekText(this.detailCourse), 'course-detail-weeks')
            if (!this.detailPartner && this.detailClassmatesBusy) {
              this.detailRow('共同上课', '正在查询…', 'course-detail-classmates')
            } else if (!this.detailPartner && this.detailClassmatesText) {
              this.detailRow('共同上课', this.detailClassmatesText, 'course-detail-classmates')
            } else if (!this.detailPartner && this.detailClassmatesMessage) {
              this.detailRow('共同上课', this.detailClassmatesMessage, 'course-detail-classmates-error')
            }
          }.width('100%').alignItems(HorizontalAlign.Start).padding(18).borderRadius(20).attributeModifier(new GlassMaterial(this.dark))
        }.id('course-detail-scroll').layoutWeight(1).width('100%').scrollBar(BarState.Auto)
      }, (detailKey: string): string => detailKey)
      Row({ space: 12 }) {
        if (!this.detailPartner) {
          Button('编辑课程').id('course-detail-edit').layoutWeight(1).height(48).attributeModifier(new GlassButton(this.dark, true))
            .fontColor('#FFFFFF').fontWeight(this.dark ? 460 : 500).enabled(!this.busy)
            .onClick((): void => this.openCourse(this.detailEditorCourse))
        }
        Button('关闭').id('course-detail-close').layoutWeight(1).height(48).attributeModifier(new GlassButton(this.dark))
          .fontColor(this.ink()).fontWeight(this.dark ? 360 : 400).onClick((): void => this.closeCourseDetails())
      }.width('100%')
    }.id('course-detail-panel').width('100%').height('100%').padding(20)
  }

  private actionLabel(key: string): string {
    if (key === 'auto-backup') { return this.data.settings.autoSyncEnabled ? '自动云备份：已开启' : '自动云备份：已关闭'; }
    return key;
  }

  private actionDetail(key: string, fallback: string): string {
    if (key === '备份到云端') { return this.data.settings.cloudUpdatedAt ? '使用版本校验保护已有云端数据' : '将本地课程与作息保存到云端'; }
    if (key === '晚风账号') { return this.session.token ? this.session.name : '登录晚风账号'; }
    if (key === '晚风账号与云备份') { return this.session.token ? this.session.name : '登录、备份与恢复'; }
    if (key === '导出完整课表图片') { return `第 ${this.week} 周 · 包含全部节次与课程明细`; }
    return fallback;
  }

  private headerTitle(): string {
    if (this.pending) { return '课表预览'; }
    if (this.page === 'account') { return '晚风账号'; }
    if (this.page === 'transfer') { return '导入与分享'; }
    if (this.page === 'widget') { return '桌面课表卡片'; }
    if (this.page === 'about') { return '关于应用'; }
    if (this.tab === 3) { return this.settingsTitle(); }
    return this.tab === 0 ? `第${this.week}周` : ['课表', '考试安排', '课程时钟'][this.tab];
  }

  private settingsTitle(): string {
    if (this.settingsSection === 'timetable') { return '课表设置'; }
    if (this.settingsSection === 'appearance') { return '外观与体验'; }
    if (this.settingsSection === 'tools') { return '提醒与工具'; }
    if (this.settingsSection === 'data') { return '数据与备份'; }
    if (this.settingsSection === 'semester') { return '学期设置'; }
    if (this.settingsSection === 'schedule') { return '上课时间'; }
    if (this.settingsSection === 'display') { return '显示设置'; }
    if (this.settingsSection === 'theme') { return '主题换肤'; }
    if (this.settingsSection === 'background') { return '背景图片'; }
    if (this.settingsSection === 'reminder') { return '课前提醒'; }
    if (this.settingsSection === 'clock') { return '时钟设置'; }
    return '设置';
  }

  private settingsParent(): string {
    if (['semester', 'schedule', 'display'].includes(this.settingsSection)) { return 'timetable'; }
    if (['theme', 'background'].includes(this.settingsSection)) { return 'appearance'; }
    if (['reminder', 'clock'].includes(this.settingsSection)) { return 'tools'; }
    return 'menu';
  }

  private openSettings(section: string = 'menu'): void {
    // 除「切换栏已隐藏」提示外，任何入口都按多级返回走。
    this.settingsShortcut = false;
    this.navigate((): void => { this.tab = 3; this.settingsSection = section; this.showWeeks = false; this.message = ''; });
  }

  /** 当天可见课程，按起始节次排序（供分栏计算与渲染复用同一顺序）。 */
  private dayCourses(day: number, week: number): Course[] {
    return this.visible(day, week).sort((left: Course, right: Course): number =>
      left.startSection - right.startSection || left.endSection - right.endSection || left.id - right.id);
  }

  /** 当前天列的车道分配结果（按周缓存，避免每帧重算）。 */
  private dayLanes(day: number, week: number): Map<number, CourseLane> {
    const key = `${this.partnerView ? 'p' : 'o'}-${week}-${day}-${this.laneRevision()}`;
    const cached = this.laneCache.get(key);
    if (cached !== undefined) { return cached; }
    const courses = this.dayCourses(day, week);
    const lanes = overlapLanes(
      courses.map((course: Course): number => course.startSection),
      courses.map((course: Course): number => course.endSection),
      courses.map((course: Course): number => course.id)
    );
    this.laneCache.set(key, lanes);
    return lanes;
  }

  /** 课程数据版本号：任一课程 id/节次变化都会让车道缓存失效。 */
  private laneRevision(): string {
    const courses = this.partnerView ? this.partnerCourses : this.data.courses;
    return `${courses.length}-${courses.length ? courses[courses.length - 1].updatedAt : 0}`;
  }

  private laneInfo(courseId: number, day: number, week: number): CourseLane {
    return this.dayLanes(day, week).get(courseId) ?? { lane: 0, lanes: 1 };
  }

  private breakpoint(): TimetableBreakpoint {
    return breakpointOf(this.gridWidth);
  }

  private rowHeight(): number {
    const floor = TimetableMetrics.minRowHeight(this.breakpoint());
    return Math.max(floor, (this.gridHeight - 12) / Math.max(8, this.template().times.length));
  }

  private rowSpacing(): number { return this.gridSpacing * 0.8; }

  private settingsIcon(section: string): Resource {
    if (['appearance', 'theme', 'background'].includes(section)) { return $r('app.media.layout_palette'); }
    if (section === 'transfer') { return $r('app.media.layout_share'); }
    if (['tools', 'reminder'].includes(section)) { return $r('app.media.layout_bell'); }
    if (['clock', 'schedule'].includes(section)) { return $r('app.media.layout_clock'); }
    // 数据与备份用云，显示设置仍用齿轮：两者原本共用齿轮，混排时读不出差别。
    if (section === 'data') { return $r('app.media.layout_cloud'); }
    if (section === 'display') { return $r('app.media.layout_settings'); }
    if (section === 'about') { return $r('app.media.layout_info'); }
    return $r('app.media.layout_calendar');
  }

  @Builder
  settingsEntry(label: string, description: string, section: string, category: boolean = false) {
    Button() {
      Row({ space: category ? 14 : 12 }) {
        // 一级分类与二级条目共用同一个 34dp 圆角图标块：原先分类只有 22dp 裸图标，
        // 层级重量反而比它下面的条目更轻。
        Stack() {
          Image(this.settingsIcon(section)).width(19).height(19).fillColor(this.accent()).accessibilityLevel('no')
        }.width(34).height(34).borderRadius(10).backgroundColor(this.dark ? '#244C7DD8' : '#243C77BA')
        Column({ space: category ? 4 : 0 }) {
          Text(label).fontSize(category ? 15 : 14).fontWeight(this.dark ? 460 : 500, { enableVariableFontWeight: true }).fontColor(this.ink())
          Text(description).fontSize(11).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).fontColor(this.muted()).maxLines(2)
        }.layoutWeight(1).alignItems(HorizontalAlign.Start)
        if (category) { Text('›').fontSize(18).fontColor(this.muted()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }) }
      }.width('100%')
    }.id(`settings-${category ? 'category' : 'entry'}-${section}`).type(ButtonType.Normal).width('100%')
      .padding({ left: category ? 16 : 14, right: category ? 16 : 14, top: category ? 18 : 12, bottom: category ? 18 : 12 })
      .margin({ top: category ? 4 : 3, bottom: category ? 4 : 3 }).borderRadius(14)
      .backgroundColor(GlassTheme.quietSurface(this.dark)).enabled(!this.busy)
      .onClick((): void => {
        if (section === 'transfer' || section === 'about') { this.page = section; }
        else { this.openSettings(section); }
      })
  }

  @Builder
  plusMenu() {
    Menu() {
      MenuItem({ content: '教务导入' }).contentFont({ size: 14, weight: this.dark ? 360 : 400 }).onClick((): void => {
        this.openEduImport();
      })
      MenuItem({ content: '口令导入' }).contentFont({ size: 14, weight: this.dark ? 360 : 400 }).onClick((): void => { this.page = 'transfer'; })
      MenuItem({ content: '云端恢复' }).contentFont({ size: 14, weight: this.dark ? 360 : 400 }).onClick((): void => { this.page = 'account'; })
      MenuItem({ content: '手动添加' }).id('manual-add-course').contentFont({ size: 14, weight: this.dark ? 360 : 400 }).enabled(!this.partnerView)
        .onClick((): void => { this.addCourse(); })
    }
  }

  @Builder
  weekSelector() {
    Column({ space: 14 }) {
      Row({ space: 12 }) {
        Button('‹').id('previous-week').width(44).height(44).attributeModifier(new GlassButton(this.dark)).fontWeight(this.dark ? 360 : 400)
          .accessibilityText('上一周').enabled(this.week > 1).onClick((): void => { this.week -= 1; })
        Text(`第 ${this.week} 周`).fontSize(18).fontColor(this.ink()).fontFeature('"tnum" 1').layoutWeight(1).textAlign(TextAlign.Center)
          .fontWeight(this.dark ? 460 : 500, { enableVariableFontWeight: true })
        Button('›').id('next-week').width(44).height(44).attributeModifier(new GlassButton(this.dark)).fontWeight(this.dark ? 360 : 400)
          .accessibilityText('下一周').enabled(this.week < this.data.settings.maxWeek).onClick((): void => { this.week += 1; })
        Button('本周').id('week-picker-current').height(44).attributeModifier(new GlassButton(this.dark)).fontWeight(this.dark ? 360 : 400)
          .onClick((): void => { this.week = currentWeek(this.data.settings); this.showWeeks = false; })
      }.width('100%')
      Scroll() {
        Flex({ wrap: FlexWrap.Wrap, justifyContent: FlexAlign.Center }) {
          ForEach(Array.from({ length: this.data.settings.maxWeek }, (_: Object, i: number): number => i + 1), (w: number) => {
            Button() {
              Text(w.toString()).fontFeature('"tnum" 1').fontSize(14)
                .fontColor(w === this.week ? '#FFFFFF' : this.ink()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
            }.id(`week-choice-${w}`).width(44).height(40).margin(4)
              .attributeModifier(new GlassButton(this.dark, w === this.week))
              .accessibilityText(`第 ${w} 周${w === this.week ? '，已选择' : ''}`)
              .onClick((): void => { this.week = w; this.showWeeks = false; })
          })
        }
      }.layoutWeight(1).width('100%')
    }.padding(16).width('100%').height('100%')
  }

  private headerSubtitle(): string {
    if (this.tab !== 0 || this.page || this.pending) { return ''; }
    return this.partnerView ? `正在查看${this.partnerLabel()}的课表 · 只读` : termStatus(this.data.settings);
  }

  private courseCardDetails(course: Course, day: number, week: number = this.week): string[] {
    const lines: string[] = [];
    if (!course.weeks.includes(week)) { lines.push('非本周'); }
    if (conflicts(course, this.visible(day, week)).length) { lines.push('重叠'); }
    if (this.data.settings.showLocation && course.location) { lines.push(`@${course.location}`); }
    if (this.data.settings.showTeacher && course.teacher) { lines.push(course.teacher); }
    if (this.data.settings.showRemark && course.remark) { lines.push(course.remark); }
    return lines.slice(0, course.endSection > course.startSection ? 5 : 2);
  }

  private courseAccessibility(course: Course): string {
    const details: string[] = [course.name, `第${course.startSection}至${course.endSection}节`];
    if (this.data.settings.showLocation && course.location) { details.push(course.location); }
    if (this.data.settings.showTeacher && course.teacher) { details.push(course.teacher); }
    if (this.data.settings.showRemark && course.remark) { details.push(course.remark); }
    details.push(this.partnerView ? `${this.partnerLabel()}的只读课程，点击查看详情` : '点击查看完整详情或编辑');
    return details.join('，');
  }

  @Builder
  header() {
    if (this.page || this.tab !== 0) {
      Row() {
        Button() { Image($r('app.media.layout_back')).width(22).height(22).fillColor(this.accent()) }
          .id('header-back').width(44).height(44).backgroundColor(Color.Transparent).accessibilityText('返回')
          .enabled(!this.busy).onClick((): void => { this.onBackPress(); })
        Text(this.headerTitle()).id('page-title').fontSize(17).layoutWeight(1).maxLines(1)
          .fontWeight(this.dark ? 660 : 700, { enableVariableFontWeight: true }).fontColor(this.ink())
      }.width('calc(100% - 32vp)').height(44).margin({ left: 16, right: 16, top: 16, bottom: 10 })
    } else {
      this.homeHeader()
    }
  }

  @Builder
  homeHeader() {
    Row({ space: 2 }) {
        Button() { Image($r('app.media.layout_menu')).width(22).height(22).fillColor(this.ink()) }
          .id('settings-open').width(44).height(44).backgroundColor(Color.Transparent).accessibilityText('设置')
          .enabled(!this.busy).onClick((): void => { this.openSettings(); })
        Button() {
          Row({ space: 4 }) {
            Text(this.headerTitle()).id('page-title').fontSize(17).fontWeight(this.dark ? 560 : 600, { enableVariableFontWeight: true })
              .fontColor(this.ink()).fontFeature('"tnum" 1').maxLines(1)
            if (['尚未开学', '本学期已结束'].includes(termStatus(this.data.settings))) {
              Text(termStatus(this.data.settings) === '尚未开学' ? '未开学' : '已结课').fontSize(10).fontColor(this.accent()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
            }
            Image($r('app.media.layout_calendar')).width(15).height(15).fillColor(this.muted())
          }.justifyContent(FlexAlign.Center)
        }.id('week-picker').layoutWeight(1).height(44).backgroundColor(Color.Transparent)
          .accessibilityText(`第 ${this.week} 周，选择周次`).enabled(!this.busy)
          .onClick((): void => { this.showWeeks = !this.showWeeks; })
          .bindSheet($$this.showWeeks, this.weekSelector, { height: 380, title: { title: '选择周次' },
            backgroundColor: this.bg(), showClose: true, preferType: SheetType.BOTTOM })
      if (!this.page && this.tab === 0 && this.homeView === 'class') {
        if (this.partnerRelation) {
          Button(this.partnerLoading ? '读取中' : this.partnerView ? '我的' : '伙伴').id('partner-toggle').height(44)
            .fontWeight(this.dark ? 360 : 400).attributeModifier(new GlassButton(this.dark, this.partnerView))
            .fontColor(this.partnerView ? '#FFFFFF' : this.ink()).enabled(!this.busy)
            .accessibilityText(this.partnerView ? '返回我的课表' : '查看伙伴课表')
            .onClick((): void => this.togglePartnerView(!this.partnerView))
        }
        if (!this.partnerView) {
          if (this.week !== currentWeek(this.data.settings)) {
            Button('↶').id('current-week').width(44).height(44).fontSize(22).fontColor(this.accent()).fontWeight(this.dark ? 360 : 400)
              .backgroundColor(Color.Transparent).accessibilityText('回到本周').enabled(!this.busy)
              .onClick((): void => { this.week = currentWeek(this.data.settings); })
          }
          Button('+').id('add-course').fontSize(28).fontWeight(this.dark ? 360 : 400).width(44).height(44)
            .backgroundColor(Color.Transparent).fontColor(this.ink()).enabled(!this.busy).accessibilityText('更多，添加或导入课程')
            .bindMenu(this.plusMenu)
        }
      } else if (!this.page && this.tab === 0 && this.homeView === 'exam') {
        Button('管理').id('home-manage-exams').height(44).fontWeight(this.dark ? 460 : 500).attributeModifier(new GlassButton(this.dark))
          .enabled(!this.busy).accessibilityText('管理全部考试').onClick((): void => { this.navigate((): void => { this.tab = 1; }); })
      }
    }.padding({ left: 6, right: 6 }).height(52).width('calc(100% - 16vp)')
      .margin({ left: 8, right: 8, bottom: 6 }).borderRadius(20).attributeModifier(new GlassMaterial(this.dark, true))
  }

  @Builder
  timetable() {
    HomeGlassTabs({ mode: this.homeView, dark: this.dark, interactive: !this.busy,
      hideable: true, hidden: this.homeTabBarHidden(), manualHidden: !this.homeTabBarVisible,
      reduceMotion: this.reduceMotion,
      content: (): void => { this.timetableContent(); },
      onSelect: (mode: string): void => { this.setHomeView(mode); },
      onManualHide: (): void => { this.hideHomeTabBar(); },
      onOpenSettings: (): void => { this.openSettings('display'); this.settingsShortcut = true; }
    }).layoutWeight(1).width('100%')
  }

  @Builder
  timetableContent() {
    Column() {
      if (this.homeViewError) {
        Text(this.homeViewError).id('home-view-error').fontSize(12).fontColor(this.dark ? '#EAB3C2' : '#AA4563')
          .fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).padding({ left: 16, right: 16, bottom: 10 })
      }
      if (this.partnerView && this.partnerRelation) {
        Row({ space: 10 }) {
          Text(`${this.partnerLabel()}的课表`).id('partner-banner').fontSize(14).fontColor(this.ink()).fontWeight(this.dark ? 460 : 500, { enableVariableFontWeight: true }).layoutWeight(1)
          Text('只读').fontSize(12).fontColor(this.accent()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
          Button('返回我的').id('partner-banner-close').height(36).fontColor(this.accent()).backgroundColor(this.surface()).fontWeight(this.dark ? 360 : 400).enabled(!this.busy)
            .onClick((): void => { this.partnerView = false; })
        }.width('100%').padding({ left: 16, right: 16, bottom: 10 })
      }
      if (this.homeView === 'exam') {
        ExamSummary({ exams: this.data.exams, dark: this.dark,
          onManage: (): void => { this.navigate((): void => { this.tab = 1; }); } }).enabled(!this.busy)
      }
      TimetableHeader({
        weekDates: weekDates(this.data.settings, this.week),
        todayIndex: -1,
        weekStartsOnSunday: this.data.settings.weekStartsOnSunday,
        dark: this.dark,
        breakpoint: this.breakpoint(),
        accentColor: this.accent(),
        inkColor: this.ink(),
        mutedColor: this.muted(),
        backgroundEnabled: this.backgroundStrength > 0
      })
      WeekPager({ week: $week, maxWeek: this.data.settings.maxWeek, interactive: !this.busy,
        content: (week: number): void => { this.timetableWeek(week); } }).layoutWeight(1)
          .onSizeChange((_old: SizeOptions, size: SizeOptions): void => {
            const height = Number(size.height);
            if (Number.isFinite(height) && height > 0) { this.gridHeight = height; }
          })
    }.height('100%').width('100%')
  }

  @Builder
  timetableWeek(week: number) {
    if (this.homeView === 'exam') {
      ExamGrid({ data: this.data, week: week, dark: this.dark, spacing: this.rowSpacing(), rowHeight: this.rowHeight(),
        onScroll: (offsetY: number): void => { this.onHomeScroll(offsetY); },
        onManage: (): void => { this.navigate((): void => { this.tab = 1; }); } }).layoutWeight(1).enabled(!this.busy)
    } else {
      Stack({ alignContent: Alignment.TopStart }) {
        // 页面级流光：位于所有内容之下，不拦截点击。
        FlowLightBand({ dark: this.dark, reduceMotion: this.reduceMotion,
          intensity: this.reduceMotion ? 0.7 : 1 })
        Scroll() {
          Row() {
            // 时间轴：刻度轨 + 节次号，与网格行高同源对齐。
            Stack({ alignContent: Alignment.TopStart }) {
              AxisRail({ dark: this.dark, sectionCount: this.template().times.length,
                rowHeight: this.rowHeight(), rowSpacing: this.rowSpacing(), breakpoint: this.breakpoint() })
              Column({ space: this.rowSpacing() }) {
                ForEach(this.template().times, (time: SectionTime) => {
                  Column() {
                    Text(time.index.toString()).id(`course-section-${time.index}`)
                      .fontSize(TimetableMetrics.axisIndexSize(this.breakpoint()))
                      .fontFeature('"tnum" 1')
                      .fontWeight(this.dark ? 560 : 600, { enableVariableFontWeight: true })
                      .fontColor(this.muted())
                    if (this.data.settings.showTimeInfo && TimetableMetrics.showStartTime(this.breakpoint())) {
                      Text(time.start).fontSize(8).fontFeature('"tnum" 1').fontColor(this.muted())
                        .fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
                    }
                  }.height(this.rowHeight()).width('100%').justifyContent(FlexAlign.Center)
                })
              }.width('100%')
            }
            .width(TimetableMetrics.axisWidth(this.breakpoint()))
            .height(this.template().times.length * (this.rowHeight() + this.rowSpacing()) - this.rowSpacing())

            ForEach([0,1,2,3,4,5,6], (day: number) => {
              this.timetableDayColumn(day, week)
            })
          }
          .padding({
            left: TimetableMetrics.horizontalPadding(this.breakpoint()),
            right: TimetableMetrics.horizontalPadding(this.breakpoint()),
            top: 2, bottom: 86
          })
          .width('100%')
          .alignItems(VerticalAlign.Top)
          .onAreaChange((_old: Area, now: Area): void => {
            const w = Number(now.width);
            if (Number.isFinite(w) && w > 0 && Math.abs(w - this.gridWidth) > 0.5) { this.gridWidth = w; }
          })
        }.id('course-week-grid').layoutWeight(1).width('100%')
          .onDidScroll((_x: number, y: number, _state: ScrollState): void => { this.onHomeScroll(y); })
      }.layoutWeight(1).width('100%')
      if (!(this.partnerView ? this.partnerCourses : this.data.courses).length) {
        Text(this.partnerView ? `${this.partnerLabel()}当前没有共享课程` : '点击空白节次添加课程，也可以导入已有课表').fontSize(12).fontColor(this.muted()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).padding(12)
      }
    }
  }

  /**
   * 单天列：背景格 + 按车道分栏的课程卡。
   * 重叠课程通过 overlapLanes 计算车道，卡宽 = 1/lanes，因此不会互相压盖。
   */
  @Builder
  timetableDayColumn(day: number, week: number) {
    Stack({ alignContent: Alignment.TopStart }) {
      Column({ space: this.rowSpacing() }) {
        ForEach(this.template().times, (time: SectionTime) => {
          Button('').type(ButtonType.Normal).height(this.rowHeight()).width('100%')
            .borderRadius(this.breakpoint() === TimetableBreakpoint.COMPACT ? 10 : 14)
            .backgroundColor(FlowGlass.cellSurface(this.dark))
            .enabled(!this.busy && !this.partnerView)
            .accessibilityText(this.partnerView ? `星期列${day + 1}第${time.index}节，伙伴课程只读` : `星期列${day + 1}第${time.index}节，添加课程`)
            .onClick((): void => { if (!this.partnerView) { this.addCourse(day, time.index); } })
        })
      }
      ForEach(this.dayCourses(day, week), (course: Course) => {
        TimetableCourseCard({
          courseId: course.id,
          name: course.name,
          details: this.courseCardDetails(course, day, week),
          dark: this.dark,
          partner: this.partnerView,
          currentWeek: course.weeks.includes(week),
          cardBackground: GlassTheme.courseBase(course.colorIndex),
          colorIndex: course.colorIndex,
          heightPx: (course.endSection - course.startSection + 1) * (this.rowHeight() + this.rowSpacing()) - this.rowSpacing(),
          rowStride: this.rowHeight() + this.rowSpacing(),
          startSection: course.startSection,
          lane: this.laneInfo(course.id, day, week).lane,
          lanes: this.laneInfo(course.id, day, week).lanes,
          breakpoint: this.breakpoint(),
          description: this.courseAccessibility(course),
          onOpen: (id: number): void => this.chooseById(id, day, week)
        })
      }, (course: Course): string =>
        `${this.partnerView ? this.partnerCourses.length : this.data.courses.length}-${course.id}-${week}-${course.updatedAt}`)
    }
    .padding({ left: 1.5, right: 1.5 })
    .layoutWeight(1)
    .height(this.template().times.length * (this.rowHeight() + this.rowSpacing()) - this.rowSpacing())
  }

  @Builder
  widgetPage() {
    Scroll() {
      Column({ space: 18 }) {
        Text('在系统桌面长按晚风课表图标，选择“卡片”：课表小卡片为 2×2，今日课表支持 2×4 与 4×4。').fontSize(14).fontColor(this.muted()).fontWeight(this.dark ? 360 : 400).lineHeight(24).width('100%')
        Text('2×2 显示模式').fontSize(18).fontColor(this.ink()).fontWeight(this.dark ? 560 : 600)
        Row({ space: 12 }) {
          ForEach(['next', 'list'], (mode: string) => {
            Button(mode === 'next' ? '下一节课' : '今日列表').id(`widget-mode-${mode}`).layoutWeight(1).height(48)
              .attributeModifier(new GlassButton(this.dark, this.widgetDisplay.smallMode === mode)).fontWeight(this.dark ? 360 : 400)
              .accessibilityText(`${mode === 'next' ? '下一节课' : '今日列表'}${this.widgetDisplay.smallMode === mode ? '，已选择' : ''}`).enabled(!this.busy)
              .onClick((): void => { this.saveWidgetDisplay(mode, this.widgetDisplay.maxCourses); })
          })
        }.width('100%')
        Text(`当前显示：${this.widgetDisplay.smallMode === 'next' ? '下一节课' : '今日列表'}`).id('widget-mode-value').fontSize(13).fontColor(this.muted()).fontWeight(this.dark ? 360 : 400)
        Text('2×2 列表最多课程数').fontSize(18).fontColor(this.ink()).fontWeight(this.dark ? 560 : 600)
        Row({ space: 20 }) {
          Button('减少').id('widget-count-decrease').height(48).fontWeight(this.dark ? 360 : 400).enabled(!this.busy && this.widgetDisplay.maxCourses > 3)
            .onClick((): void => { this.saveWidgetDisplay(this.widgetDisplay.smallMode, this.widgetDisplay.maxCourses - 1); })
          Text(`${this.widgetDisplay.maxCourses} 门`).id('widget-count-value').fontSize(20).fontColor(this.ink()).fontWeight(this.dark ? 460 : 500).fontFeature('"tnum" 1').layoutWeight(1).textAlign(TextAlign.Center)
          Button('增加').id('widget-count-increase').height(48).fontWeight(this.dark ? 360 : 400).enabled(!this.busy && this.widgetDisplay.maxCourses < 5)
            .onClick((): void => { this.saveWidgetDisplay(this.widgetDisplay.smallMode, this.widgetDisplay.maxCourses + 1); })
        }.width('100%')
        Text('2×2 今日列表可显示 3–5 门课程；宽卡片最多显示 6 门。下一节课模式优先显示正在进行的课程；今天课程结束后显示结束状态。卡片显示最近一次系统刷新的内容。').fontSize(13).fontColor(this.muted()).fontWeight(this.dark ? 360 : 400).lineHeight(22)
        if (this.widgetDisplayError) { Text(this.widgetDisplayError).fontSize(13).fontColor(this.accent()).fontWeight(this.dark ? 360 : 400) }
      }.padding(22).width('100%').alignItems(HorizontalAlign.Start)
    }.layoutWeight(1)
  }

  /**
   * 登录页底部圆形入口：与安卓端 RoundEntry 同构。
   *
   * 三个入口都按「整圆成品图」呈现（真 App 图标或自绘徽章），统一走位图整圆铺满
   * （Cover + 圆形裁切），不再有「纯色圆底 + 白色线框图标」的拼贴画法。
   */
  @Builder
  loginEntry(icon: Resource, label: string, click: () => void, enabled: boolean = true) {
    Column({ space: 8 }) {
      Button() {
        Image(icon).width('100%').height('100%').objectFit(ImageFit.Cover).accessibilityLevel('no')
      }
      .width(54)
      .height(54)
      .type(ButtonType.Normal)
      .borderRadius(27)
      .clip(true)
      .padding(0)
      .backgroundColor(Color.Transparent)
      .opacity(enabled ? 1 : 0.4)
      .enabled(enabled)
      .accessibilityText(label)
      .onClick((): void => { click(); })
      Text(label).fontSize(11).fontColor(this.muted()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
    }
    .width(76)
    .alignItems(HorizontalAlign.Center)
  }

  /** 邮箱绑定入口：后台未开启邮件通道时整块隐藏，避免给出无法完成的入口。 */
  @Builder
  emailBindingEntry() {
    this.action(this.emailBound ? `邮箱 ${this.emailAddress}` : '绑定邮箱',
      this.emailBound ? (this.emailVerified ? '已验证 · 用于找回账号与安全通知' : '待验证') : '用于找回账号与安全通知，可随时解绑',
      (): void => { this.openEmailBinding(); })
    if (this.emailBindingDirty) {
      Row({ space: 10 }) {
        Text(this.emailBindingMessage).fontSize(12).fontColor(this.muted()).layoutWeight(1)
          .fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
        if (this.emailBound) {
          Button('解绑').height(32).type(ButtonType.Normal).borderRadius(16).fontSize(13)
            .attributeModifier(new GlassOutlinedButton(this.dark)).enabled(!this.busy)
            .onClick((): void => { this.unbindEmail(); })
        }
      }.width('100%')
    }
    if (this.emailBindingOpen) {
      TextInput({ text: this.emailDraft, placeholder: '请输入邮箱地址' })
        .id('settings-email-address').height(48).type(InputType.Email)
        .attributeModifier(new GlassInput(this.dark, false))
        .onChange((value: string): void => { this.emailDraft = value; })
      Row({ space: 10 }) {
        TextInput({ text: this.emailCode, placeholder: '邮箱验证码' })
          .id('settings-email-code').height(48).layoutWeight(1).type(InputType.Number)
          .attributeModifier(new GlassInput(this.dark, false))
          .onChange((value: string): void => { this.emailCode = value; })
        Button(this.emailCooldown > 0 ? `${this.emailCooldown} 秒后重发` : '发送验证码')
          .id('settings-email-send').height(48).type(ButtonType.Normal).borderRadius(16).fontSize(13)
          .attributeModifier(new GlassOutlinedButton(this.dark))
          .enabled(!this.busy && this.emailCooldown === 0 && !!this.emailDraft.trim())
          .onClick((): void => { this.sendEmailCode(); })
      }.width('100%')
      Row({ space: 10 }) {
        Button('确认绑定').height(44).type(ButtonType.Normal).borderRadius(16).fontSize(14)
          .attributeModifier(new GlassButton(this.dark, true))
          .enabled(!this.busy && !!this.emailDraft.trim() && !!this.emailCode.trim())
          .onClick((): void => { this.bindEmail(); })
        Button('取消').height(44).type(ButtonType.Normal).borderRadius(16).fontSize(14)
          .attributeModifier(new GlassOutlinedButton(this.dark)).enabled(!this.busy)
          .onClick((): void => { this.emailBindingOpen = false; this.emailCode = ''; })
      }.width('100%')
    }
  }

  @Builder
  accountPage() {
    Scroll() {
      Column({ space: 16 }) {
        if (!this.session.token) {
          Column({ space: 0 }) {
            LoginBrandTile({ tileSize: 92 })
          }.width('100%').alignItems(HorizontalAlign.Center)
          Column({ space: 12 }) {
            // 入口按「当前可用通道」渲染：短信/邮箱被后台关掉时不出现对应按钮，
            // 只剩密码登录时整排也不出现。
            if (this.loginModes().length > 1) {
              Row({ space: 12 }) {
                ForEach(this.loginModes(), (mode: LoginMode): void => {
                  Button(this.loginModeLabel(mode)).layoutWeight(1).id(`login-mode-${mode}`)
                    .attributeModifier(new GlassButton(this.dark, this.loginMode === mode))
                    .fontWeight(this.dark ? 360 : 400)
                    .onClick((): void => this.switchLoginMode(mode))
                }, (mode: LoginMode): string => `login-mode-${mode}`)
              }
            }
            if (this.loginMode === LoginMode.EMAIL) {
              TextInput({ text: this.loginEmail, placeholder: '邮箱地址' }).id('login-email').height(52)
                .attributeModifier(new GlassInput(this.dark, this.focusedInput === 'login-email'))
                .fontWeight(this.dark ? 360 : 400).type(InputType.Email)
                .onChange((v: string): void => { this.loginEmail = v; })
                .onEditChange((editing: boolean): void => this.fieldFocus('login-email', editing))
                .onFocus((): void => this.fieldFocus('login-email', true)).onBlur((): void => this.fieldFocus('login-email', false))
              TextInput({ text: this.loginEmailCode, placeholder: `${this.integrations().mailCodeLength}位邮箱验证码` }).id('login-email-code').height(52)
                .attributeModifier(new GlassInput(this.dark, this.focusedInput === 'login-email-code'))
                .fontWeight(this.dark ? 360 : 400).fontFeature('"tnum" 1').type(InputType.Number)
                .onChange((v: string): void => { this.loginEmailCode = v; })
                .onEditChange((editing: boolean): void => this.fieldFocus('login-email-code', editing))
                .onFocus((): void => this.fieldFocus('login-email-code', true)).onBlur((): void => this.fieldFocus('login-email-code', false))
            } else {
              TextInput({ text: this.account, placeholder: this.loginMode === LoginMode.SMS ? '中国大陆手机号' : '用户名' }).id('login-account').height(52).attributeModifier(new GlassInput(this.dark, this.focusedInput === 'login-account')).fontWeight(this.dark ? 360 : 400).fontFeature('"tnum" 1').onChange((v: string): void => { this.account = v; })
                .onEditChange((editing: boolean): void => this.fieldFocus('login-account', editing))
                .onFocus((): void => this.fieldFocus('login-account', true)).onBlur((): void => this.fieldFocus('login-account', false))
              TextInput({ text: this.password, placeholder: this.loginMode === LoginMode.SMS ? `${this.integrations().smsCodeLength}位短信验证码` : '密码' }).id('login-password').height(52).attributeModifier(new GlassInput(this.dark, this.focusedInput === 'login-password')).fontWeight(this.dark ? 360 : 400).fontFeature('"tnum" 1').type(this.loginMode === LoginMode.SMS ? InputType.Number : InputType.Password).onChange((v: string): void => { this.password = v; })
                .onEditChange((editing: boolean): void => this.fieldFocus('login-password', editing))
                .onFocus((): void => this.fieldFocus('login-password', true)).onBlur((): void => this.fieldFocus('login-password', false))
            }
            Row({ space: 10 }) {
              Checkbox({ name: 'login-agreement' }).id('login-agreement').select(this.loginAgreed)
                .enabled(!this.busy).selectedColor(this.accent())
                .accessibilityText('我已阅读并同意用户协议与隐私政策')
                .onChange((selected: boolean): void => { this.loginAgreed = selected; })
              this.legalConsentLabel(13)
            }.width('100%').alignItems(VerticalAlign.Center)
            if (this.loginMode === LoginMode.SMS) {
              Button(this.cooldown > 0 ? `${this.cooldown} 秒后重新获取` : '获取验证码').id('login-sms-send').fontWeight(this.dark ? 360 : 400).enabled(!this.busy && this.cooldown === 0).onClick((): void => { this.run(async (): Promise<void> => { if (!this.loginAgreed) { throw new Error('请先阅读并同意用户协议和隐私政策'); } await this.cloud.sendSmsCode(this.account); this.cooldown = this.integrations().smsResendSeconds; this.message = '验证码已发送'; }); })
            }
            if (this.loginMode === LoginMode.EMAIL) {
              Button(this.loginEmailCooldown > 0 ? `${this.loginEmailCooldown} 秒后重新获取` : '获取邮箱验证码').id('login-email-send')
                .fontWeight(this.dark ? 360 : 400)
                .enabled(!this.busy && this.loginEmailCooldown === 0 && !!this.loginEmail.trim())
                .onClick((): void => {
                  this.run(async (): Promise<void> => {
                    if (!this.loginAgreed) { throw new Error('请先阅读并同意用户协议和隐私政策'); }
                    const seconds = await this.cloud.sendLoginEmailCode(this.loginEmail);
                    this.loginEmailCooldown = seconds;
                    this.loginEmailNotice = '验证码已发送；未注册的邮箱验证后会自动创建账号。';
                    this.message = '验证码已发送';
                  });
                })
              if (this.loginEmailNotice) {
                Text(this.loginEmailNotice).id('login-email-notice').fontSize(12).fontColor(this.muted())
                  .fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).width('100%')
              }
            }
            Button('登录').id('login-submit').width('100%').height(48).attributeModifier(new GlassButton(this.dark, true)).fontWeight(this.dark ? 360 : 400).enabled(!this.busy).onClick((): void => {
              this.run(async (): Promise<void> => {
                if (!this.loginAgreed) { throw new Error('请先阅读并同意用户协议和隐私政策'); }
                const auth = this.loginMode === LoginMode.EMAIL ?
                  await this.cloud.loginWithEmailCode(this.loginEmail, this.loginEmailCode) :
                  (this.loginMode === LoginMode.SMS ? await this.cloud.loginWithSms(this.account, this.password)
                    : await this.cloud.login(this.account, this.password));
              const next = cloneData(this.data);
              next.settings.cloudUpdatedAt = 0;
              next.settings.autoSyncEnabled = false;
              this.autoSync.reset();
              await this.persist(next, false, true);
              await this.store.saveAuth(auth);
              this.session = auth;
              await this.refreshPartnerRelation(true, true);
              this.clearCloudConflict();
              this.autoSync.schedule();
              this.password = '';
              this.loginEmailCode = '';
              this.loginEmailNotice = '';
              this.loginAgreed = false;
              this.normalizeLoginMode();
              this.message = '登录成功';
              if (this.pendingEduImport) {
                this.pendingEduImport = false;
                this.page = '';
                this.goEduImport();
              }
            });
          })
          }.width('100%').padding({ left: 16, right: 16, top: 16, bottom: 16 }).borderRadius(20)
            .attributeModifier(new GlassMaterial(this.dark))
          // 次入口：本机号码一键登录，位于登录按钮下方，做描边次按钮，让登录保持唯一主按钮。
          // 鸿蒙端暂未接入吉验 SDK，按下时如实提示，绝不伪造登录成功。
          Button('本机号码一键登录').id('login-one-tap').width('100%').height(48)
            .type(ButtonType.Normal).borderRadius(24).fontSize(15)
            .attributeModifier(new GlassOutlinedButton(this.dark))
            .fontWeight(this.dark ? 460 : 500)
            .enabled(!this.busy)
            .accessibilityText('本机号码一键登录')
            .onClick((): void => { this.message = '本机号码一键登录仅在安卓端提供，请使用账号、短信或邮箱登录'; })
          Text('其他登录方式').fontSize(12).fontColor(this.muted())
            .fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).margin({ top: 10 })
          Row({ space: 20 }) {
            this.loginEntry($r('app.media.login_entry_sms'), '短信', (): void => {
              this.switchLoginMode(LoginMode.SMS);
            }, !this.busy)
            this.loginEntry($r('app.media.yunshu_campus_logo'), '云枢校园', (): void => {
              this.message = '云枢校园 App 授权登录仅在安卓端提供，请使用账号、短信或邮箱登录';
            }, !this.busy)
            this.loginEntry($r('app.media.login_entry_more'), '更多', (): void => {
              this.loginMoreOpen = !this.loginMoreOpen;
            }, !this.busy)
          }.justifyContent(FlexAlign.Center).margin({ top: 4 })
          if (this.loginMoreOpen) {
            Column({ space: 10 }) {
              Button('账号密码登录').width('100%').height(44).type(ButtonType.Normal).borderRadius(14)
                .attributeModifier(new GlassButton(this.dark, this.loginMode === LoginMode.ACCOUNT)).fontWeight(this.dark ? 360 : 400)
                .onClick((): void => { this.switchLoginMode(LoginMode.ACCOUNT); this.loginMoreOpen = false; })
              if (this.smsConfigured()) {
                Button('短信验证码登录').width('100%').height(44).type(ButtonType.Normal).borderRadius(14)
                  .attributeModifier(new GlassButton(this.dark, this.loginMode === LoginMode.SMS)).fontWeight(this.dark ? 360 : 400)
                  .onClick((): void => { this.switchLoginMode(LoginMode.SMS); this.loginMoreOpen = false; })
              }
              if (this.mailConfigured()) {
                Button('邮箱验证码登录').width('100%').height(44).type(ButtonType.Normal).borderRadius(14)
                  .attributeModifier(new GlassButton(this.dark, this.loginMode === LoginMode.EMAIL)).fontWeight(this.dark ? 360 : 400)
                  .onClick((): void => { this.switchLoginMode(LoginMode.EMAIL); this.loginMoreOpen = false; })
              }
              this.legalConsentHint(11)
            }.width('100%').padding(16).borderRadius(18).attributeModifier(new GlassMaterial(this.dark))
          }
        } else {
          Text(this.session.name || '晚风账号').fontSize(24).fontWeight(this.dark ? 560 : 600, { enableVariableFontWeight: true }).fontColor(this.ink())
          Text(`UID ${this.session.uid}`).fontSize(13).fontColor(this.muted()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).fontFeature('"tnum" 1')
          if (this.mailConfigured()) {
            this.emailBindingEntry()
          }
          this.action('备份到云端', this.data.settings.cloudUpdatedAt ? '使用版本校验保护已有云端数据' : '将本地课程与作息保存到云端', (): void => {
            this.run(async (): Promise<void> => {
              const session = this.store.auth();
              await this.backupCloud(this.store.snapshot(), session);
            });
          })
          if (this.cloudConflict) {
            this.action('使用本地覆盖云端', '先读取最新云端摘要，确认后按该版本覆盖；云端再次变化时会重新拦截', (): void => { this.reviewCloudOverwrite(); })
          }
          this.action('auto-backup', '开启后，课程、考试、作息和背景等变更会在 3 秒后上传至当前账号；云端冲突会停止本次上传', (): void => {
            this.run(async (): Promise<void> => {
              const next = cloneData(this.data);
              next.settings.autoSyncEnabled = !next.settings.autoSyncEnabled;
              if (!next.settings.autoSyncEnabled) { this.autoSync.stop(); }
              else { this.autoSync.reset(); }
              await this.persist(next);
              this.message = next.settings.autoSyncEnabled ? '自动云备份已开启' : '自动云备份已关闭';
            });
          })
          if (this.autoSyncMessage) { Text(this.autoSyncMessage).id('auto-sync-status').fontSize(13).fontColor(this.muted()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).fontFeature('"tnum" 1').width('100%') }
          this.action('从云端恢复', '先查看备份摘要，确认后才修改本地课表', (): void => {
            this.run(async (): Promise<void> => { const session = this.store.auth(); const result = await this.cloud.restore(session); this.checkSession(session); this.preview(result, false, session); });
          })
          this.action('历史备份', '查看之前的云端版本', (): void => {
            this.run(async (): Promise<void> => {
              this.backupHistoryToken = '';
              const session = this.store.auth();
              const versions = await this.cloud.backupHistory(session);
              this.checkSession(session);
              this.backupVersions = versions;
              this.backupHistoryToken = session.token;
            });
          })
          if (this.backupHistoryToken === this.session.token && this.backupHistoryToken) {
            if (this.backupVersions.length === 0) { Text('暂无历史备份').fontColor(this.muted()) }
            ForEach(this.backupVersions, (version: number) => {
              this.action(new Date(version * 1000).toLocaleString(), '查看此版本的课表预览', (): void => {
                this.run(async (): Promise<void> => {
                  const session = this.store.auth();
                  if (session.token !== this.backupHistoryToken) { throw new Error('登录状态已变化，请重新读取历史备份'); }
                  const result = await this.cloud.restore(session, version);
                  this.checkSession(session);
                  this.preview(result, false, session);
                });
              })
            }, (version: number): string => String(version))
          }
          this.action('查看伙伴课表', '读取已建立关系并授权分享的伙伴课表', (): void => {
            this.run(async (): Promise<void> => this.openPartnerPreview());
          })
          this.action('同步教务考试', '保留手动考试，更新教务排考', (): void => {
            this.run(async (): Promise<void> => { const session = this.store.auth(); const exams = await this.cloud.fetchExams(session); this.checkSession(session); const next = cloneData(this.data); next.exams = mergeExams(next.exams, exams, true); await this.persist(next); this.message = `已同步 ${exams.length} 场考试`; });
          })
          this.action('导出账号数据', '保存个人资料、绑定邮箱和当前云备份', (): void => {
            const session = this.store.auth();
            this.run(async (): Promise<void> => {
              const saved = await FileService.exportJson(this.context(), (): Promise<string> => this.cloud.exportAccount(session),
                '晚风课表-账号数据', '账号数据');
              if (saved) { this.message = '账号数据已保存'; }
            });
          })
          this.action('退出登录', '保留本机课表与考试', (): void => {
            this.logoutAllDevices = false;
            this.logoutSession = this.store.auth();
            this.logoutConfirm = true;
          })
          this.action('退出全部设备', '其他设备也需要重新登录', (): void => {
            this.logoutAllDevices = true;
            this.logoutSession = this.store.auth();
            this.logoutConfirm = true;
          })
          if (this.logoutConfirm) {
            Text(this.logoutAllDevices ? '确认退出全部设备？所有设备都需要重新登录，本机课程和考试将保留。' :
              '确认退出当前设备？其他设备不受影响，本机课程和考试将保留。').fontSize(14).fontColor(this.muted()).margin({ top: 12, bottom: 8 })
            this.action('确认退出', '需要连接网络完成退出', (): void => {
              const captured = this.logoutSession;
              const allDevices = this.logoutAllDevices;
              this.run(async (): Promise<void> => {
                this.logoutConfirm = false;
                this.checkSession(captured);
                await this.cloud.logout(captured, allDevices); this.checkSession(captured);
                this.autoSync.stop(); await this.store.saveAuth(new AuthSession()); this.session = new AuthSession();
                this.clearPartner(); this.clearCloudConflict(); const next = cloneData(this.data);
                next.settings.cloudUpdatedAt = 0; next.settings.autoSyncEnabled = false;
                await this.persist(next, false, true); this.autoSyncMessage = '';
              });
            })
            this.action('取消', '保持当前登录', (): void => { this.logoutConfirm = false; })
          }
        }
      }.padding(22).width('100%').alignItems(HorizontalAlign.Start)
    }.layoutWeight(1)
  }

  @Builder
  transferPage() {
    Scroll() {
      Column({ space: 14 }) {
        this.action('晚风账号与云备份', this.session.token ? this.session.name : '登录、备份与恢复', (): void => { this.openAccountPage(); })
        this.action('教务导入', '登录学校教务系统并解析课表', (): void => { this.openEduImport(); })
        this.action('替换前的本机课表', '查看上次替换前保存的本机版本', (): void => {
          this.run(async (): Promise<void> => {
            const previous = await this.store.recoverySnapshot();
            if (!previous) { this.message = '暂无替换前的本机备份'; return; }
            previous.settings.cloudUpdatedAt = 0;
            previous.settings.autoSyncEnabled = false;
            this.preview(previous);
          });
        })
        this.action('导出课表备份', '与 Android 版兼容的 JSON 文件', (): void => { this.run(async (): Promise<void> => { if (await FileService.exportJson(this.context(), SnapshotCodec.encode(this.data))) { this.message = '备份文件已导出'; } }); })
        this.action('导出完整课表图片', `第 ${this.week} 周 · 包含全部节次与课程明细`, (): void => { this.run(async (): Promise<void> => { if (await ImageExporter.export(this.context(), this.data, this.week, this.appName)) { this.message = '课表图片已导出'; } }); })
        this.action('保存课表图片到相册', `第 ${this.week} 周 · 包含全部节次与课程明细`, (): void => {
          this.run(async (): Promise<void> => {
            this.savedPhoto = undefined;
            const result = await ImageExporter.saveToAlbum(this.context(), this.data, this.week, this.appName);
            if (result) { this.savedPhoto = result; this.message = `已保存到相册：${result.title}.png`; }
            else { this.message = '已取消保存到相册'; }
          });
        })
        if (this.savedPhoto) {
          this.action('查看刚保存的课表图片', this.savedPhoto.title, (): void => {
            this.run(async (): Promise<void> => {
              if (this.savedPhoto) { await this.context().startAbility({ action: 'ohos.want.action.viewData', uri: this.savedPhoto.uri, type: 'image/png', flags: 1 }); }
            });
          })
        }
        this.action('从文件导入', '验证文件后预览，不会立即覆盖', (): void => { this.run(async (): Promise<void> => { const text = await FileService.importJson(this.context()); if (text !== undefined) { this.preview(SnapshotCodec.decode(text)); } }); })
        this.action('导出到系统日历', '选择整个学期或查看周，确认数量后同步；也可保存 ICS 文件', (): void => { this.calendarOptions(); })
        if (this.calendarFallbackWeek >= 0) {
          this.action('改为保存 ICS 文件', '系统日历可能已写入部分课程；此操作仅保存文件，不会再次自动写入日历', (): void => { this.confirmCalendar(this.calendarFallbackWeek, true); })
        }
        Column({ space: 12 }) {
          Row({ space: 12 }) {
            Text(`仅分享当前查看的第 ${this.week} 周`).layoutWeight(1).fontColor(this.ink()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).fontFeature('"tnum" 1')
            Toggle({ type: ToggleType.Switch, isOn: this.shareOnlyCurrentWeek }).id('share-current-week').enabled(!this.busy)
              .attributeModifier(new GlassToggle(this.dark))
              .accessibilityText('仅分享当前查看周').onChange((checked: boolean): void => this.shareOption(true, checked))
          }.width('100%')
          Row({ space: 12 }) {
            Text('隐藏课程备注').layoutWeight(1).fontColor(this.ink()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
            Toggle({ type: ToggleType.Switch, isOn: this.shareHideRemarks }).id('share-hide-remarks').enabled(!this.busy)
              .attributeModifier(new GlassToggle(this.dark))
              .accessibilityText('隐藏课程备注').onChange((checked: boolean): void => this.shareOption(false, checked))
          }.width('100%')
          Text('口令分享课程与作息，不包含考试和个人背景图片。修改分享选项或当前周范围后需重新创建口令。')
            .fontSize(12).fontColor(this.muted()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).lineHeight(20)
        }.width('100%').padding(18).borderRadius(18).attributeModifier(new GlassMaterial(this.dark))
        this.action('创建分享口令', '按上方选项生成课程与作息口令', (): void => { this.run(async (): Promise<void> => { await this.createShareCode(); }); })
        if (this.session.token) {
          this.action('查看我的分享', '查看有效期或撤销已创建的口令', (): void => {
            this.run(async (): Promise<void> => { await this.loadOwnedShares(); });
          })
          if (this.ownedSharesToken === this.session.token) {
            if (this.ownedShares.length === 0) {
              Text('暂无有效分享').fontColor(this.muted())
            }
            ForEach(this.ownedShares, (share: OwnedShare) => {
              this.action(share.code, `有效期至 ${new Date(share.expiresAt).toLocaleString()} · 点按可撤销`, (): void => {
                this.confirmShareRevocation(share.code);
              })
            }, (share: OwnedShare): string => share.code)
          }
        }
        Text('分享口令有效期以服务端设置为准，过期后请重新创建。').id('share-validity').fontSize(13)
          .fontColor(this.muted()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
        TextInput({ text: this.shareCode, placeholder: '输入口令，或粘贴分享文案、链接', controller: this.shareInput }).id('share-code').maxLength(2000).height(50).attributeModifier(new GlassInput(this.dark, this.focusedInput === 'share-code')).fontWeight(this.dark ? 360 : 400).fontFeature('"tnum" 1').enabled(!this.busy)
          .onEditChange((editing: boolean): void => this.fieldFocus('share-code', editing))
          .onFocus((): void => this.fieldFocus('share-code', true)).onBlur((): void => this.fieldFocus('share-code', false))
          .accessibilityText('6 位或 32 位分享口令，也可粘贴完整分享文案或链接')
          .onChange((v: string): void => { if (v !== this.shareCode) { this.shareCode = v; this.shareGenerated = false; } })
        Row({ space: 10 }) {
          Button('复制口令').layoutWeight(1).attributeModifier(new GlassButton(this.dark)).fontWeight(this.dark ? 360 : 400).enabled(!!this.shareCode && !this.busy).onClick((): void => { this.run(async (): Promise<void> => this.copy(ShareCode.validate(this.shareCode))); })
          Button('导入口令').id('import-share').layoutWeight(1).attributeModifier(new GlassButton(this.dark, true)).fontWeight(this.dark ? 360 : 400).enabled(!this.busy).onClick((): void => { this.run(async (): Promise<void> => this.preview(await this.cloud.importShare(this.shareCode))); })
        }
        this.action('复制分享链接', '在晚风课表的口令导入中粘贴链接', (): void => { this.run(async (): Promise<void> => { await this.copy(ShareCode.link(this.shareCode)); }); })
        Button('复制分享文案').id('share-copy-text').height(48).width('100%').fontWeight(this.dark ? 360 : 400)
          .backgroundColor(this.surface()).fontColor(this.ink()).enabled(!!this.shareCode && !this.busy)
          .onClick((): void => { this.run(async (): Promise<void> => { await this.copy(ShareCode.text(this.shareCode, this.appName)); this.message = '分享文案已复制'; }); })
        Button('系统分享').id('share-system').height(48).width('100%').fontWeight(this.dark ? 360 : 400)
          .attributeModifier(new GlassButton(this.dark, true)).enabled(!!this.shareCode && !this.busy)
          .onClick((): void => { this.run(async (): Promise<void> => { await ShareService.show(this.context(), this.shareCode, this.appName); }); })
      }.padding(20).width('100%')
    }.layoutWeight(1)
  }

  @Builder
  previewPage() {
    Column({ space: 14 }) {
      Text(this.partnerPreview ? '伙伴的课表' : '导入前确认').fontSize(24).fontWeight(this.dark ? 560 : 600, { enableVariableFontWeight: true }).fontColor(this.ink())
      Text(`${this.pending?.courses.length || 0} 门课程 · ${this.pending?.settings.maxWeek || 0} 周\n${this.pending?.templates.length || 0} 套作息时间`).fontSize(17).fontColor(this.muted()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).fontFeature('"tnum" 1').lineHeight(28)
      Row({ space: 10 }) {
        Button('‹').fontWeight(this.dark ? 360 : 400).enabled(this.previewWeek > 1).onClick((): void => { this.previewWeek--; })
        Text(`第 ${this.previewWeek} 周`).fontFeature('"tnum" 1').fontColor(this.ink()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).layoutWeight(1).textAlign(TextAlign.Center)
        Button('›').fontWeight(this.dark ? 360 : 400).enabled(this.previewWeek < (this.pending?.settings.maxWeek || 1)).onClick((): void => { this.previewWeek++; })
      }.width('100%')
      Scroll() {
        Column({ space: 12 }) {
          ForEach([0,1,2,3,4,5,6], (day: number) => {
            Column({ space: 8 }) {
              Text((this.pending?.settings.weekStartsOnSunday ? ['周日','周一','周二','周三','周四','周五','周六'] : ['周一','周二','周三','周四','周五','周六','周日'])[day]).fontSize(14).fontColor(this.accent()).fontWeight(this.dark ? 510 : 550, { enableVariableFontWeight: true })
              ForEach((this.pending?.courses || []).filter((course: Course): boolean => course.dayIndex === day && course.weeks.includes(this.previewWeek)).sort((a: Course, b: Course): number => a.startSection - b.startSection), (course: Course) => {
                Column({ space: 4 }) {
                  Text(course.name).fontSize(16).fontColor(this.ink()).fontWeight(this.dark ? 510 : 550, { enableVariableFontWeight: true }).fontFeature('"tnum" 1')
                  Text(`第 ${course.startSection}–${course.endSection} 节${course.location ? ' · ' + course.location : ''}`).fontSize(12).fontColor(this.muted()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).fontFeature('"tnum" 1')
                  if (course.teacher || course.remark) { Text([course.teacher,course.remark].filter((v: string): boolean => !!v).join(' · ')).fontSize(12).fontColor(this.muted()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).fontFeature('"tnum" 1') }
                }.width('100%').alignItems(HorizontalAlign.Start).padding(12).backgroundColor(this.surface()).borderRadius(12)
              }, (course: Course): string => course.id.toString())
            }.width('100%').alignItems(HorizontalAlign.Start)
          })
        }.width('100%')
      }.layoutWeight(1).width('100%')
      if (!this.partnerPreview) {
      Text('替换会覆盖本机课程、学期与作息；合并保留本机课程与设置。手动考试保留，备份中的考试去重并入。').fontSize(12).fontColor(this.muted()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
      Button('合并课程').id('import-merge').width('100%').height(48).attributeModifier(new GlassButton(this.dark)).fontWeight(this.dark ? 360 : 400).enabled(!this.busy).onClick((): void => this.importData(false))
      Button('替换本机课表').id('import-replace').width('100%').height(48).attributeModifier(new GlassButton(this.dark, true)).fontWeight(this.dark ? 360 : 400).enabled(!this.busy).onClick((): void => {
        AlertDialog.show({ title: '替换本机课表？', message: '当前课程与作息将被替换，建议先导出备份。', primaryButton: { value: '取消', action: (): void => {} }, secondaryButton: { value: '确认替换', action: (): void => this.importData(true) } });
      })
      }
      Button(this.partnerPreview ? '返回' : '取消导入').width('100%').height(44).enabled(!this.busy).backgroundColor(this.surface()).fontColor(this.ink()).fontWeight(this.dark ? 360 : 400).onClick((): void => { this.pending = undefined; })
    }.padding({ left: 24, right: 24, bottom: 16 }).width('100%').layoutWeight(1)
  }

  build() {
    Stack({ alignContent: Alignment.TopStart }) {
    GlassBackground({ dark: this.dark })
    if (this.ready && this.tab === 0 && !this.page && !this.pending && !this.backgroundFailed && BackgroundService.source(this.data.settings.customBgImage)) {
      Image(BackgroundService.source(this.data.settings.customBgImage)).width('100%').height('100%').objectFit(ImageFit.Cover)
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
        .opacity(this.backgroundStrength / 100).hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
        .onError((): void => { this.backgroundFailed = true; this.systemMessage = '背景图片读取失败，可在设置中重新选择'; })
    }
    Column() {
      if (!this.ready) {
        Column({ space: 20 }) {
          Text('晚风课表').fontSize(30).fontWeight(this.dark ? 560 : 600, { enableVariableFontWeight: true })
          if (this.fatal) {
            Text(this.fatal).fontSize(15).fontColor('#C94657').fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).fontFeature('"tnum" 1').padding(20)
            Button('重新加载').fontWeight(this.dark ? 360 : 400).onClick((): void => { this.fatal = ''; this.load(); })
          } else { LoadingProgress().width(40).height(40) }
        }.width('100%').height('100%').justifyContent(FlexAlign.Center)
      } else if (this.page === 'course') {
        CourseEditor({ data: this.data, initial: this.editing, dark: this.dark, status: this.message,
          onSave: (courses: Course[]): void => this.saveCourse(courses), onCancel: (): void => { this.onBackPress(); },
          onDelete: (id: number): void => { this.run(async (): Promise<void> => { const next = cloneData(this.data); next.courses = next.courses.filter((c: Course): boolean => c.id !== id); await this.persist(next); this.page = ''; this.message = '课程已删除'; }); }
        }).enabled(!this.busy)
      } else if (this.page === 'course-detail') {
        this.courseDetails()
      } else {
        if (this.page || this.tab !== 2 || (!this.clockLocked && !this.clockImmersive && !this.clockWide)) { this.header() }
        if (this.busy) { Progress({ value: 30, total: 100, type: ProgressType.Linear }).width('100%').color('#8E80E7') }
        if (this.message && !(this.tab === 2 && !this.page && this.clockWide && this.message === '时钟设置已保存')) {
          Text(this.message).id('status-message').fontSize(13).fontColor(this.accent()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).fontFeature('"tnum" 1').padding({ left: 20, right: 20, top: 10, bottom: 10 }).width('100%')
        }
        if (this.systemMessage) { Text(this.systemMessage).id('system-status').fontSize(12).fontColor(this.dark ? '#EAB3C2' : '#AA4563').fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).fontFeature('"tnum" 1').padding({ left: 20, right: 20, bottom: 10 }).width('100%') }
        if (this.pending) { this.previewPage() }
        else if (this.page === 'account') { this.accountPage() }
        else if (this.page === 'transfer') { this.transferPage() }
        else if (this.page === 'widget') { this.widgetPage() }
        else if (this.page === 'about') {
          AboutPanel({ dark: this.dark, config: this.appConfig, updateChecking: this.updateChecking,
            updateMessage: this.updateMessage, updateAvailable: this.updateAvailable,
            onCheckUpdate: (): void => { this.checkUpdate().catch((error: Error): void => { this.updateMessage = error.message; }); },
            onShowUpdate: (): void => { this.showUpdate(); },
            onCopy: (text: string, notice: string): void => { this.run(async (): Promise<void> => { await this.copy(text); this.message = notice; }); },
            onOpen: (address: string): void => { this.run(async (): Promise<void> => {
              const target = new url.URL(address);
              if (!['http:', 'https:', 'mailto:'].includes(target.protocol) || target.username || target.password) { throw new Error('链接地址无效'); }
              try {
                if (target.protocol === 'mailto:') { await this.context().startAbility({ action: 'ohos.want.action.sendToData', uri: address }); }
                else { await this.context().startAbility({ action: 'ohos.want.action.viewData', uri: address, entities: ['entity.system.browsable'] }); }
              } catch (_) { throw new Error(target.protocol === 'mailto:' ? '未能打开邮件应用，可复制下方邮箱后联系支持' : '无法打开链接，请检查是否已安装浏览器'); }
            }); },
            onRefresh: (): void => { this.run(async (): Promise<void> => {
              const config = await AppConfigService.refresh(this.context()); this.appConfig = config;
              this.appName = config.name; this.description = config.description; this.normalizeLoginMode(); this.message = '应用信息已刷新';
            }); }
          }).enabled(!this.busy).layoutWeight(1)
        }
        else if (this.tab === 0) { this.timetable() }
        else if (this.tab === 1) { ExamPanel({ data: this.data, dark: this.dark, onDirty: (dirty: boolean): void => { this.examDirty = dirty; }, onSave: (next: AppData): void => { this.run(async (): Promise<void> => this.persist(next)); }, onError: (msg: string): void => { this.message = msg; } }).layoutWeight(1) }
        else if (this.tab === 2) {
          ClockPanel({ data: this.data, dark: this.dark, saving: this.busy, locked: this.clockLocked, immersive: this.clockImmersive,
            unlockRequest: this.clockUnlockRequest, onLock: (locked: boolean): void => { this.clockLocked = locked; },
            onImmersive: (immersive: boolean): void => { this.clockImmersive = immersive; },
            onWide: (wide: boolean): void => { this.clockWide = wide; },
            onExit: (): void => { this.tab = 3; this.settingsSection = 'tools'; this.message = ''; },
            onSave: (next: AppData): void => { this.run(async (): Promise<void> => { await this.persist(next); this.message = '时钟设置已保存'; }); },
            onError: (message: string): void => { this.systemMessage = message; }
          }).layoutWeight(1)
        }
        else {
          Scroll() {
            Column() {
              if (this.settingsSection === 'menu') {
                Button() {
                  Row({ space: 12 }) {
                    Stack() {
                      Image($r('app.media.layout_person')).width(19).height(19).fillColor(this.accent()).accessibilityLevel('no')
                    }.width(34).height(34).borderRadius(10).backgroundColor(this.dark ? '#244C7DD8' : '#243C77BA')
                    Column() {
                    Text(this.session.token ? this.session.name || '已登录晚风账号' : '登录晚风账号').fontSize(14).fontColor(this.ink())
                      .fontWeight(this.dark ? 460 : 500, { enableVariableFontWeight: true })
                    Text(this.session.token ? '已登录 · 管理云同步与备份' : '登录后可同步与备份课表').fontSize(11).fontColor(this.muted())
                      .fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
                    }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                  }.width('100%')
                }.id('settings-account').type(ButtonType.Normal).padding({ left: 14, right: 14, top: 12, bottom: 12 })
                  .margin({ top: 3, bottom: 3 }).width('100%').borderRadius(14)
                  .backgroundColor(GlassTheme.quietSurface(this.dark)).enabled(!this.busy).onClick((): void => { this.page = 'account'; })
                this.settingsEntry('课表设置', '学期设置 · 上课时间 · 课程卡显示', 'timetable', true)
                this.settingsEntry('外观与体验', '主题换肤 · 背景图片', 'appearance', true)
                this.settingsEntry('导入与分享', '教务导入 · 口令导入 · 分享课表', 'transfer', true)
                this.settingsEntry('提醒与工具', '课前提醒 · 桌面卡片 · 课程时钟', 'tools', true)
                this.settingsEntry('数据与备份', '图片与日历导出 · 云同步与备份', 'data', true)
                this.settingsEntry('关于', '应用介绍 · 版本信息', 'about', true)
              }
              if (this.settingsSection === 'timetable') {
                this.settingsEntry('学期设置', '开学日期 · 总周数 · 学年学期', 'semester')
                this.settingsEntry('上课时间', '多套节次时间模板管理', 'schedule')
                this.settingsEntry('显示设置', '课程卡内容 · 时间轴 · 格子间距', 'display')
                // 切换栏手动收起后，这里是进入 / 离开考试视图的唯一入口。
                this.action(this.homeView === 'exam' ? '上课视图' : '考试安排',
                  this.homeView === 'exam' ? '返回上课视图（切换栏隐藏时也从这里返回）' : '切换到考试视图（切换栏隐藏时也从这里进入）',
                  (): void => { this.setHomeView(this.homeView === 'exam' ? 'class' : 'exam'); this.navigate((): void => { this.tab = 0; }); })
              }
              if (this.settingsSection === 'appearance') {
                this.settingsEntry('主题换肤', '跟随系统 · 浅色 · 深色', 'theme')
                this.settingsEntry('背景图片', '自选图片 · 背景强度 · 历史记录', 'background')
              }
              if (this.settingsSection === 'tools') {
                this.settingsEntry('课前提醒', '提前分钟 · 次日汇总', 'reminder')
                this.action('桌面课表卡片', '2×2 下一节课或今日列表，列表显示 3–5 门课程', (): void => { this.page = 'widget'; })
                this.action('课程时钟', '全屏时钟 · 当前和下节课程', (): void => { this.tab = 2; })
                this.settingsEntry('时钟设置', '数字 · 翻页卡片 · 指针', 'clock')
              }
              if (this.settingsSection === 'data') {
                this.action('导出', '图片、JSON 备份与系统日历', (): void => { this.page = 'transfer'; })
                this.action('云同步与备份', '自动同步 · 备份与恢复', (): void => { this.openAccountPage(); })
              }
              if (this.settingsSection === 'background' || this.settingsSection === 'display') {
              Column({ space: 12 }) {
                if (this.settingsSection === 'background') {
                Text('课表外观').fontSize(18).fontWeight(this.dark ? 560 : 600, { enableVariableFontWeight: true }).fontColor(this.ink())
                if (this.settingsDirty) { Text('先保存下方学期与作息设置，再修改课表外观。').fontSize(12).fontColor(this.muted()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }) }
                Button(this.data.settings.customBgImage ? '更换背景图片' : '选择背景图片').id('background-select').width('100%').attributeModifier(new GlassButton(this.dark, true)).fontWeight(this.dark ? 360 : 400).enabled(!this.busy && !this.settingsDirty).onClick((): void => this.changeBackground())
                if (this.backgroundHistory.length) {
                  Text('背景历史 · 最多 10 张').id('background-history-title').fontSize(14).fontColor(this.ink())
                    .fontWeight(this.dark ? 460 : 500, { enableVariableFontWeight: true })
                  ForEach(this.backgroundHistory, (record: BackgroundRecord, index: number) => {
                    Row({ space: 10 }) {
                      Button() {
                        Row({ space: 10 }) {
                          Image(record.value).width(56).height(56).objectFit(ImageFit.Cover).borderRadius(12).accessibilityLevel('no')
                          Text(`背景 ${index + 1}${record.value === this.data.settings.customBgImage ? ' · 正在使用' : ''}`).fontSize(13).fontColor(this.ink())
                            .fontFeature('"tnum" 1').fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
                        }.width('100%')
                      }.id(`background-history-use-${record.id}`).type(ButtonType.Normal).layoutWeight(1).padding(6)
                        .attributeModifier(new GlassButton(this.dark)).enabled(!this.busy && !this.settingsDirty)
                        .accessibilityText(`使用历史背景 ${index + 1}${record.value === this.data.settings.customBgImage ? '，正在使用' : ''}`)
                        .onClick((): void => { this.useBackgroundHistory(record.id); })
                      Button('移除').id(`background-history-remove-${record.id}`).height(44).fontWeight(this.dark ? 360 : 400)
                        .attributeModifier(new GlassButton(this.dark)).enabled(!this.busy)
                        .onClick((): void => { AlertDialog.show({ title: '移除这条背景历史？', message: '当前已应用的课表背景会保留。',
                          primaryButton: { value: '保留', action: (): void => {} },
                          secondaryButton: { value: '确认移除', action: (): void => { this.removeBackgroundHistory(record.id); } } }); })
                    }.width('100%')
                  }, (record: BackgroundRecord): string => record.id.toString())
                }
                if (this.backgroundHistoryError) {
                  Text(this.backgroundHistoryError).id('background-history-error').fontSize(13).fontColor(this.dark ? '#EAB3C2' : '#AA4563')
                    .fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
                  Button('重试加载背景历史').height(44).attributeModifier(new GlassButton(this.dark)).fontWeight(this.dark ? 360 : 400).enabled(!this.busy)
                    .onClick((): void => { this.loadBackgroundHistory(); })
                }
                if (this.data.settings.customBgImage) {
                  Button('移除背景图片').id('background-clear').width('100%').attributeModifier(new GlassButton(this.dark)).fontWeight(this.dark ? 360 : 400).enabled(!this.busy && !this.settingsDirty).onClick((): void => { this.run(async (): Promise<void> => { const next = cloneData(this.data); next.settings.customBgImage = ''; await this.persist(next); }); })
                  Text(`背景强度 ${Math.round(this.backgroundStrength)}%`).fontSize(13).fontFeature('"tnum" 1').fontColor(this.muted()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
                  Slider({ value: this.backgroundStrength, min: 5, max: 45, step: 1 }).width('100%').attributeModifier(new GlassSlider(this.dark)).enabled(!this.busy && !this.settingsDirty)
                    .onChange((value: number, mode: SliderChangeMode): void => { this.backgroundStrength = value; if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) { this.saveAppearance(); } })
                }
                }
                if (this.settingsSection === 'display') {
                Text(`课程间距 ${Math.round(this.gridSpacing)}`).fontSize(13).fontFeature('"tnum" 1').fontColor(this.muted()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true })
                Slider({ value: this.gridSpacing, min: 0, max: 20, step: 1 }).width('100%').attributeModifier(new GlassSlider(this.dark)).enabled(!this.busy && !this.settingsDirty)
                  .onChange((value: number, mode: SliderChangeMode): void => { this.gridSpacing = value; if (mode === SliderChangeMode.End || mode === SliderChangeMode.Click) { this.saveAppearance(); } })
                Row({ space: 12 }) {
                  Column({ space: 4 }) {
                    Text('显示底部「上课 / 考试」切换栏').fontSize(13).fontColor(this.ink()).fontWeight(this.dark ? 380 : 420, { enableVariableFontWeight: true })
                    Text('手动收起切换栏后，可在这里重新显示').fontSize(11).fontColor(this.muted()).fontWeight(this.dark ? 340 : 380, { enableVariableFontWeight: true })
                  }.layoutWeight(1).alignItems(HorizontalAlign.Start)
                  Toggle({ type: ToggleType.Switch, isOn: this.homeTabBarVisible }).id('settings-home-tab-bar-visible')
                    .attributeModifier(new GlassToggle(this.dark))
                    .onChange((isOn: boolean): void => { this.setHomeTabBarVisible(isOn); })
                }.width('100%').padding({ top: 8 }).alignItems(VerticalAlign.Center)
                }
              }.padding(18).width('100%').alignItems(HorizontalAlign.Start).borderRadius(20).attributeModifier(new GlassMaterial(this.dark))
              }
              if (this.settingsSection === 'reminder') {
              Column({ space: 12 }) {
                Text('系统课前提醒').fontSize(18).fontWeight(this.dark ? 560 : 600, { enableVariableFontWeight: true }).fontColor(this.ink())
                Text('系统最多同时安排 30 条提醒。打开应用会补充后续课程；下方会显示当前覆盖范围。').fontSize(12).fontColor(this.muted()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).fontFeature('"tnum" 1').lineHeight(20)
                TextInput({ text: this.reminderMinutes, placeholder: '提前分钟数（0–1440）' }).id('reminder-minutes').type(InputType.Number).height(48).attributeModifier(new GlassInput(this.dark, this.focusedInput === 'reminder-minutes')).fontWeight(this.dark ? 360 : 400).fontFeature('"tnum" 1').onChange((v: string): void => { this.reminderMinutes = v; })
                  .onEditChange((editing: boolean): void => this.fieldFocus('reminder-minutes', editing))
                  .onFocus((): void => this.fieldFocus('reminder-minutes', true)).onBlur((): void => this.fieldFocus('reminder-minutes', false))
                Button(this.data.settings.reminderEnabled ? '关闭课程提醒' : '开启课程提醒').id('reminder-toggle').width('100%').attributeModifier(new GlassButton(this.dark, true)).fontWeight(this.dark ? 360 : 400).enabled(!this.busy)
                  .onClick((): void => { this.run(async (): Promise<void> => { if (!/^\d+$/.test(this.reminderMinutes) || Number(this.reminderMinutes) > 1440) { throw new Error('提前分钟数须为 0–1440 的整数'); } const next = cloneData(this.data); next.settings.reminderEnabled = !next.settings.reminderEnabled; next.settings.reminderMinutes = Number(this.reminderMinutes); await this.persist(next, true); this.message = '提醒设置已保存'; }); })
                if (this.data.settings.reminderEnabled) {
                  Button('更新提前时间并重新安排').width('100%').attributeModifier(new GlassButton(this.dark)).fontWeight(this.dark ? 360 : 400).enabled(!this.busy).onClick((): void => { this.run(async (): Promise<void> => { if (!/^\d+$/.test(this.reminderMinutes) || Number(this.reminderMinutes) > 1440) { throw new Error('提前分钟数须为 0–1440 的整数'); } const next = cloneData(this.data); next.settings.reminderMinutes = Number(this.reminderMinutes); await this.persist(next); }); })
                }
                Button(this.data.settings.reminderUntilStart ? '提醒至下一次上课：开启' : '提醒至下一次上课：关闭').id('reminder-until-start').width('100%').attributeModifier(new GlassButton(this.dark)).fontWeight(this.dark ? 360 : 400).enabled(!this.busy)
                  .onClick((): void => { this.run(async (): Promise<void> => { const next = cloneData(this.data); next.settings.reminderUntilStart = !next.settings.reminderUntilStart; await this.persist(next); this.message = '通知保留方式已保存'; }); })
                Text('开启后，课前通知在所提醒课程开始时清除；提前 0 分钟时保留 1 分钟。关闭时由你手动清除。').fontSize(12).fontColor(this.muted()).fontWeight(this.dark ? 360 : 400).lineHeight(20)
                Button(this.data.settings.nextDaySummaryEnabled ? '次日课程汇总：开启' : '次日课程汇总：关闭').id('reminder-summary-toggle').width('100%').attributeModifier(new GlassButton(this.dark)).fontWeight(this.dark ? 360 : 400).enabled(!this.busy)
                  .onClick((): void => { this.run(async (): Promise<void> => { const next = cloneData(this.data); next.settings.nextDaySummaryEnabled = !next.settings.nextDaySummaryEnabled; await this.persist(next, next.settings.nextDaySummaryEnabled); this.message = '次日汇总设置已保存'; }); })
                Text('每晚 21:00 提醒明天的课程；明天没课时不发送。汇总可独立开启，与课前通知共用系统提醒名额。通知展示前 5 门，其余课程在课表查看。').fontSize(12).fontColor(this.muted()).fontWeight(this.dark ? 360 : 400).lineHeight(20)
                if (this.reminderCoverage) { Text(this.reminderCoverage).id('reminder-coverage').fontSize(12).fontColor(this.muted()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).fontFeature('"tnum" 1').lineHeight(20) }
              }.padding(18).width('100%').alignItems(HorizontalAlign.Start).borderRadius(20).attributeModifier(new GlassMaterial(this.dark))
              }
              if (['semester', 'schedule', 'display', 'theme', 'clock'].includes(this.settingsSection)) {
                SettingsPanel({ data: this.data, dark: this.dark, section: this.settingsSection, onDirty: (dirty: boolean): void => { this.settingsDirty = dirty; }, onSave: (next: AppData): void => { this.run(async (): Promise<void> => { await this.persist(next); this.message = '设置已保存'; }); }, onError: (msg: string): void => { this.message = msg; }, onTheme: (mode: string): void => this.applyTheme(mode) })
              }
            }.padding({ left: 16, right: 16, bottom: 16 }).width('100%')
          }.layoutWeight(1).width('100%').align(Alignment.TopStart)
        }
      }
    }.height('100%').width('100%')
    }.height('100%').width('100%').backgroundColor(this.bg())
  }
}
