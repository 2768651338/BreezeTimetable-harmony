import { common } from '@kit.AbilityKit';
import { abilityDelegatorRegistry, Component, MatchPattern, ON, On, Rect } from '@kit.TestKit';
import { preferences } from '@kit.ArkData';
import { fileIo } from '@kit.CoreFileKit';
import { util } from '@kit.ArkTS';
import { describe, it } from '@ohos/hypium';
import { AppData, AuthSession } from '../../../main/ets/model/Models';
import { SessionVault } from '../../../main/ets/services/SessionVault';
import { SnapshotCodec } from '../../../main/ets/services/SnapshotCodec';
import { LocalOnlyUi } from './LocalOnlyUi';
import { eduRequired, labelsPresent, loginOfficialSchool, positiveBounds, privateError, startEduEntry } from './EduLogin.test';
import { compatibleBusiness, selectRoundTripJson } from './JsonRoundTrip.test';
import { CloudAccountUi } from './CloudAccount.test';
import { NativeSaveUi } from './NativeSaveUi';

const EDU_FLOW_APP: string = 'com.yunshu.timetable';
const SCHOOL_BLOCKS: string[] = ['验证码', '请重新登录', '登录已过期', '请先修改密码', '请完善个人信息',
  '暂无课表', '暂无数据', '未查询到课程', '没有课程'];
const WEEKDAYS: string[] = ['星期一', '星期二', '星期三', '星期四', '星期五', '星期六', '星期日', '星期天',
  '周一', '周二', '周三', '周四', '周五', '周六', '周日'];

function schoolText(text: string, pattern: MatchPattern = MatchPattern.EQUALS): On {
  return ON.text(text, pattern).within(ON.type('rootWebArea').inWindow(EDU_FLOW_APP)).inWindow(EDU_FLOW_APP);
}

class TimetableSurface {
  titleType: string = ''; titleLength: number = 0; weekday: string = ''; term: string = '';
}

class EduSurfaceNode {
  type: string = '';
  textLength: number = 0;
  label: string = '';
  boundsValid: boolean = false;
  bounds: Rect | null = null;
}

class EduParseStatusArtifact {
  run: string = '';
  at: string = '';
  status: string = '';
}

interface EduFlowReport {
  stage?: string;
  preferences?: boolean;
  vault?: boolean;
  actualTerm?: string;
  titleType?: string;
  titleLength?: number;
  observedWeekday?: string;
  menuClicked?: boolean;
  queryClicked?: boolean;
  retainedPage?: boolean;
  courses?: number;
  intervalAfterPreviousResultMs?: number | null;
  textLength?: number;
  knownErrors?: string[];
  compatibleBusinessEqual?: boolean;
  exams?: number;
  templates?: number;
  firstParseN?: number;
  secondParseN?: number;
  thirdParseN?: number;
  persistedCourses?: number;
  semesterYear?: string;
  semesterTerm?: number;
  startDate?: string;
  maxWeek?: number;
  modelValid?: boolean;
  examsRetained?: boolean;
  themeRetained?: boolean;
  vaultUnchanged?: boolean;
  applyAttempted?: boolean;
  rawUnchanged?: boolean;
  restoreAttempted?: boolean;
  exactBaselineFile?: string;
  restored?: boolean;
  baselinePreservedWithoutRestore?: boolean;
  vaultEmpty?: boolean;
}

class EduFlowUi {
  private ui: LocalOnlyUi;
  private context: common.UIAbilityContext;
  private before: AppData;
  private raw: string;
  private session: AuthSession;
  private semester: string = '';
  private lastParseFinished: number = 0;
  private applyAttempted: boolean = false;
  private restoreAttempted: boolean = false;
  private restored: boolean = false;
  private baselinePreservedWithoutRestore: boolean = false;
  private baselineFile: string = '';
  private aiMode: boolean;

  constructor(ui: LocalOnlyUi, context: common.UIAbilityContext, before: AppData, raw: string, session: AuthSession, aiMode: boolean) {
    this.ui = ui; this.context = context; this.before = before; this.raw = raw; this.session = session;
    this.aiMode = aiMode;
  }

  private async report(stage: string, data: EduFlowReport): Promise<void> {
    await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_EDU_FLOW_${stage}] ${JSON.stringify(data)}`);
  }

  async readRaw(): Promise<string> {
    const prefs = await preferences.getPreferences(this.context, { name: 'yunshu_time_native' });
    const raw = await prefs.get('data', '') as string;
    if (!raw) { throw new Error('EduFlow actual Preferences unexpectedly became empty'); }
    return raw;
  }

  private async sameSession(): Promise<void> {
    if (JSON.stringify(await SessionVault.read()) !== JSON.stringify(this.session)) {
      throw new Error('EduFlow changed the actual cloud SessionVault before normal logout');
    }
  }

  private async unchanged(stage: string): Promise<void> {
    if (await this.readRaw() !== this.raw) { throw new Error(`EduFlow changed complete native Preferences during ${stage}`); }
    await this.sameSession();
    await this.report('UNCHANGED', { stage: stage, preferences: true, vault: true });
  }

  private async clickable(on: On, label: string): Promise<Component> {
    const matches = await this.ui.driver.findComponents(on);
    if (!matches || matches.length !== 1) { throw new Error(`No unique actual control for ${label}`); }
    if (!await matches[0].isEnabled() || !positiveBounds(await matches[0].getBounds())) {
      throw new Error(`Actual control is not actionable: ${label}`);
    }
    return matches[0];
  }

  private async actualTerm(): Promise<string> {
    const nodes = await this.ui.driver.findComponents(ON.inWindow(EDU_FLOW_APP).within(ON.type('rootWebArea').inWindow(EDU_FLOW_APP)));
    if (!nodes) { return ''; }
    const complete: string[] = []; const years: string[] = []; const semesters: string[] = [];
    for (let index = 0; index < Math.min(nodes.length, 180); index++) {
      const text = (await nodes[index].getText()).trim().replace(/\s+/g, '');
      if (!text || text.length > 50) { continue; }
      const term = /(?:19|20)\d{2}[-—/至](?:19|20)\d{2}(?:学年)?(?:第?[一二三123]学期|[-/][123](?:学期)?)/.exec(text);
      if (term) {
        if (!complete.includes(term[0])) { complete.push(term[0]); }
      } else if (/^(?:19|20)\d{2}[-—/至](?:19|20)\d{2}(?:学年)?$/.test(text)) {
        if (!years.includes(text)) { years.push(text); }
      } else if (/^第?[一二三123]学期$/.test(text)) {
        if (!semesters.includes(text)) { semesters.push(text); }
      }
    }
    if (complete.length === 1) { return complete[0]; }
    if (!complete.length && years.length === 1 && semesters.length === 1) { return `${years[0]} | ${semesters[0]}`; }
    return '';
  }

  private async tableSurface(): Promise<TimetableSurface> {
    const state = new TimetableSurface();
    const titles = await this.ui.driver.findComponents(schoolText('课表', MatchPattern.CONTAINS));
    if (titles) {
      for (const title of titles) {
        const type = await title.getType();
        // The verified portal already uses several Web roles for text. The
        // table still requires its own visible weekday and actual term below.
        if (!positiveBounds(await title.getBounds())) { continue; }
        state.titleType = type; state.titleLength = (await title.getText()).length; break;
      }
    }
    for (const day of WEEKDAYS) {
      const headers = await this.ui.driver.findComponents(schoolText(day, MatchPattern.STARTS_WITH));
      if (!headers) { continue; }
      for (const header of headers) {
        const text = (await header.getText()).trim();
        if (text.length <= 40 && positiveBounds(await header.getBounds())) { state.weekday = day; break; }
      }
      if (state.weekday) { break; }
    }
    if (state.titleType && state.weekday) { state.term = await this.actualTerm(); }
    return state;
  }

  private async diagnoseSurface(): Promise<void> {
    const nodes = await this.ui.driver.findComponents(ON.inWindow(EDU_FLOW_APP));
    const observed: EduSurfaceNode[] = [];
    for (let index = 0; nodes && index < Math.min(nodes.length, 240); index++) {
      const node = new EduSurfaceNode();
      node.type = await nodes[index].getType();
      const text = (await nodes[index].getText()).trim(); node.textLength = text.length;
      const term = /(?:19|20)\d{2}[-—/至](?:19|20)\d{2}(?:学年)?(?:第?[一二三123]学期|[-/][123](?:学期)?)/.exec(text);
      if (text.length <= 60 && term) { node.label = term[0]; }
      else {
        for (const day of WEEKDAYS) { if (text.startsWith(day) && text.length <= 40) { node.label = day; break; } }
      }
      if (node.label || node.type.toLowerCase().includes('web') || node.type.toLowerCase().includes('table') ||
        node.type.toLowerCase().includes('combo') || node.type.toLowerCase().includes('frame')) {
        node.boundsValid = positiveBounds(await nodes[index].getBounds()); observed.push(node);
      }
    }
    await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_EDU_FLOW_SURFACE_DIAGNOSTIC] ${JSON.stringify({ total: nodes ? nodes.length : 0, sampled: nodes ? Math.min(nodes.length, 240) : 0, observed: observed })}`);
  }

  private async openTimetable(): Promise<string> {
    await eduRequired(this.ui, ON.id('edu-parse').enabled(true).inWindow(EDU_FLOW_APP), 'school page-end before course query', 90000);
    let menuClicked = false; let queryClicked = false; let previous = '';
    const started = Date.now(); const deadline = started + 60000;
    while (Date.now() < deadline) {
      const blocks = await labelsPresent(this.ui, SCHOOL_BLOCKS, false);
      if (blocks.length) { throw new Error(`School course query requires intervention: ${blocks.join('、')}`); }
      const state = await this.tableSurface();
      const retainedPage = this.semester.length > 0 && state.weekday.startsWith('星期');
      if ((menuClicked || retainedPage) && state.titleType && state.weekday && state.term) {
        if (this.semester && state.term !== this.semester) { throw new Error('The two real timetable observations selected different school terms'); }
        this.semester = state.term;
        await this.report('TABLE', { actualTerm: state.term, titleType: state.titleType, titleLength: state.titleLength,
          observedWeekday: state.weekday, menuClicked: menuClicked, queryClicked: queryClicked, retainedPage: retainedPage });
        return state.term;
      }
      const safe = JSON.stringify({ titleType: state.titleType, titleLength: state.titleLength,
        weekday: state.weekday, termObserved: !!state.term, menuClicked: menuClicked, queryClicked: queryClicked });
      if (safe !== previous) { await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_EDU_FLOW_SURFACE] ${safe}`); previous = safe; }
      // The landing frame is a weekly table. Wait for it to settle, then expand
      // the actual parent menu before selecting the complete term timetable.
      if (!menuClicked && state.titleType && state.weekday && state.term) {
        await this.openSchoolTermMenu(); menuClicked = true;
        await this.ui.driver.waitForIdle(800, 5000); continue;
      }
      if (menuClicked && !queryClicked && Date.now() - started >= 8000 && !state.weekday) {
        const query = await this.ui.driver.findComponents(schoolText('查询'));
        if (query && query.length > 1) { throw new Error('School has multiple actual query nodes; no guessed query was clicked'); }
        if (query && query.length === 1 && state.titleType) {
          await (await this.clickable(schoolText('查询'), 'unique read-only school course query')).click(); queryClicked = true;
        }
      }
      await this.ui.driver.delayMs(200);
    }
    await this.diagnoseSurface();
    throw new Error('No unambiguous real timetable title, weekday column and selected term; no native parse/apply was attempted');
  }

  private async openSchoolTermMenu(): Promise<void> {
    const parent = schoolText('培养服务');
    const child = schoolText('学期理论课表');
    const original = await this.ui.driver.findComponents(child); const oldPositions: string[] = [];
    let childAlreadyVisible = false; let parentAlreadyOpen = false; let parentClicked = false;
    if (original) {
      for (const node of original) {
        const bounds = await node.getBounds();
        if (await node.getType() === 'listItem' && positiveBounds(bounds) && await node.isEnabled()) { childAlreadyVisible = true; }
        else { oldPositions.push(JSON.stringify(bounds)); }
      }
    }
    const middles = await this.ui.driver.findComponents(schoolText('我的课表', MatchPattern.CONTAINS));
    if (middles) {
      for (const node of middles) {
        if ((await node.getText()).trim().length <= 12 && positiveBounds(await node.getBounds()) && await node.isEnabled()) { parentAlreadyOpen = true; }
      }
    }
    if (!childAlreadyVisible && !parentAlreadyOpen) {
      await (await this.clickable(parent, 'actual school education menu parent')).click(); parentClicked = true;
    }
    await this.ui.driver.waitForIdle(500, 5000);
    const submenuClicked = await this.ensureTimetableSubmenu();
    await this.ui.driver.waitForIdle(500, 5000);
    const deadline = Date.now() + 10000; let priorBounds = ''; let stableSince = 0; let previous = '';
    while (Date.now() < deadline) {
      const children = await this.ui.driver.findComponents(child);
      const observed: EduSurfaceNode[] = []; const targets: Component[] = []; const positions: string[] = [];
      if (children) {
        for (const node of children) {
          const record = new EduSurfaceNode(); record.type = await node.getType(); record.label = '学期理论课表';
          record.bounds = await node.getBounds(); record.boundsValid = positiveBounds(record.bounds); observed.push(record);
          const current = JSON.stringify(record.bounds);
          if (record.boundsValid && !oldPositions.includes(current) && await node.isEnabled()) {
            targets.push(node); if (!positions.includes(current)) { positions.push(current); }
          }
        }
      }
      const diagnostic = JSON.stringify(observed);
      if (diagnostic !== previous) {
        await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_EDU_FLOW_CHILDREN] ${diagnostic}`); previous = diagnostic;
      }
      if (positions.length > 1) { throw new Error('School term-timetable label has multiple newly positioned targets; no ambiguous click was attempted'); }
      if (positions.length === 1) {
        if (positions[0] !== priorBounds) { priorBounds = positions[0]; stableSince = Date.now(); }
        else if (Date.now() - stableSince >= 500) {
          await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_EDU_FLOW_MENU] ${JSON.stringify({ parent: '培养服务', submenu: '我的课表', child: '学期理论课表', bounds: await targets[0].getBounds(), parentClicked: parentClicked, submenuClicked: submenuClicked, boundsChanged: true })}`);
          await targets[0].click(); return;
        }
      } else { priorBounds = ''; stableSince = 0; }
      await this.ui.driver.delayMs(150);
    }
    throw new Error('School parent menu did not expose a stable actionable term-timetable child; no child click was attempted');
  }

  private async ensureTimetableSubmenu(): Promise<boolean> {
    const deadline = Date.now() + 10000; let priorBounds = ''; let stableSince = 0;
    while (Date.now() < deadline) {
      const visibleChildren = await this.ui.driver.findComponents(ON.type('listItem').text('学期理论课表')
        .within(ON.type('rootWebArea').inWindow(EDU_FLOW_APP)).inWindow(EDU_FLOW_APP));
      if (visibleChildren) {
        for (const node of visibleChildren) {
          if (positiveBounds(await node.getBounds()) && await node.isEnabled()) { return false; }
        }
      }
      const nodes = await this.ui.driver.findComponents(schoolText('我的课表', MatchPattern.CONTAINS));
      let left = 0; let top = 0; let right = 100000; let bottom = 100000;
      const aliases: EduSurfaceNode[] = [];
      const targets: Component[] = [];
      if (nodes) {
        for (const node of nodes) {
          const text = (await node.getText()).trim();
          if (text.length > 12 || !await node.isEnabled()) { continue; }
          const bounds = await node.getBounds(); if (!positiveBounds(bounds)) { continue; }
          const diagnostic = new EduSurfaceNode(); diagnostic.type = await node.getType();
          diagnostic.textLength = text.length; diagnostic.label = '我的课表'; diagnostic.boundsValid = true; diagnostic.bounds = bounds;
          aliases.push(diagnostic); targets.push(node);
          left = Math.max(left, bounds.left); top = Math.max(top, bounds.top);
          right = Math.min(right, bounds.right); bottom = Math.min(bottom, bounds.bottom);
        }
      }
      if (aliases.length) {
        await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_EDU_FLOW_SUBMENU] ${JSON.stringify({ aliases: aliases, left: left, top: top, right: right, bottom: bottom })}`);
        if (right <= left || bottom <= top) { throw new Error('School timetable submenu has disjoint actual targets; no ambiguous target was clicked'); }
        const current = `${left},${top},${right},${bottom}`;
        if (current !== priorBounds) { priorBounds = current; stableSince = Date.now(); }
        else if (Date.now() - stableSince >= 700) {
          if (targets.length === 1) { await targets[0].click(); }
          else { await this.ui.driver.click(Math.round((left + right) / 2), Math.round((top + bottom) / 2)); }
          return true;
        }
      } else { priorBounds = ''; stableSince = 0; }
      await this.ui.driver.delayMs(200);
    }
    throw new Error('No observed actionable school timetable submenu within ten seconds');
  }

  private async parsePreview(): Promise<number> {
    if (this.lastParseFinished) {
      const remaining = this.lastParseFinished + 10000 - Date.now();
      if (remaining > 0) { await this.ui.driver.delayMs(remaining); }
      if (await this.actualTerm() !== this.semester) { throw new Error('Actual school term changed before the second parse'); }
    }
    const started = Date.now();
    await (await this.clickable(ON.id('edu-parse').enabled(true).inWindow(EDU_FLOW_APP), 'native backend parse')).click();
    const deadline = started + (this.aiMode ? 150000 : 90000);
    let terminalStatus = ''; let terminalSince = 0;
    while (Date.now() < deadline) {
      const status = await this.ui.driver.findComponent(ON.id('edu-status').inWindow(EDU_FLOW_APP));
      const text = status ? await status.getText() : '';
      const count = /^解析到\s+([1-9]\d*)\s+门课程/.exec(text);
      const apply = await this.ui.driver.findComponent(ON.id('edu-apply').enabled(true).inWindow(EDU_FLOW_APP));
      const busy = await this.ui.driver.findComponent(ON.type('Progress').inWindow(EDU_FLOW_APP));
      if (count && apply && !busy) {
        const parsed = Number(count[1]);
        if (!Number.isSafeInteger(parsed) || parsed <= 0) { throw new Error('Native preview did not report a valid positive course count'); }
        await eduRequired(this.ui, ON.id('edu-parse').enabled(false).inWindow(EDU_FLOW_APP), 'preview prevents another parse');
        await this.unchanged('backend parse preview');
        await this.report('PARSE', { actualTerm: this.semester, courses: parsed,
          intervalAfterPreviousResultMs: this.lastParseFinished ? started - this.lastParseFinished : null });
        this.lastParseFinished = Date.now(); return parsed;
      }
      if (!busy && status && !count && text && !text.startsWith('正在读取')) {
        if (terminalStatus !== text) { terminalStatus = text; terminalSince = Date.now(); }
        if (Date.now() - terminalSince >= 500) {
          await this.preserveParseStatus(text);
          await this.report('PARSE_STATUS', { textLength: text.length,
            knownErrors: await labelsPresent(this.ui, ['未解析到课程', '解析失败', '页面已跳转', '登录状态已变化', '请先返回', '验证码'], false) });
          throw new Error('Native education parse returned no positive preview; product status was retained without private text');
        }
      } else { terminalStatus = ''; terminalSince = 0; }
      await this.ui.driver.delayMs(150);
    }
    throw new Error('Actual education backend parse did not produce an enabled positive preview within its transport budget');
  }

  private async preserveParseStatus(text: string): Promise<void> {
    const args = abilityDelegatorRegistry.getArguments().parameters;
    const artifact = new EduParseStatusArtifact(); artifact.run = this.ui.run;
    artifact.at = new Date().toISOString(); artifact.status = text;
    for (const value of [args['-s e2eAccount'], args['-s e2ePassword'], this.session.token, this.session.name]) {
      if (value) { artifact.status = artifact.status.split(value).join('<private value>'); }
    }
    const path = `${this.context.filesDir}/e2e-${this.ui.run}-edu-status.json`;
    const bytes = new util.TextEncoder().encodeInto(JSON.stringify(artifact));
    const file = await fileIo.open(path, fileIo.OpenMode.READ_WRITE | fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC);
    try {
      let offset = 0;
      while (offset < bytes.length) {
        const written = await fileIo.write(file.fd, bytes.buffer.slice(offset));
        if (written <= 0) { throw new Error('Could not preserve the actual redacted product status'); }
        offset += written;
      }
      await fileIo.fsync(file.fd);
      if ((await fileIo.stat(file.fd)).size !== bytes.length) { throw new Error('Product status artifact is incomplete'); }
    } finally { await fileIo.close(file); }
    await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_EDU_FLOW_STATUS_ARTIFACT] ${path}`);
  }

  private async idleApp(): Promise<void> {
    const deadline = Date.now() + 90000;
    while (await this.ui.driver.findComponent(ON.type('Progress').inWindow(EDU_FLOW_APP))) {
      if (Date.now() >= deadline) { throw new Error('Real native operation remained busy; cleanup did not race its persistence'); }
      await this.ui.driver.delayMs(150);
    }
    if (!await this.ui.driver.waitForIdle(500, 8000)) { throw new Error('Native navigation did not settle'); }
  }

  private async home(): Promise<void> {
    await this.idleApp();
    for (let depth = 0; depth < 4; depth++) {
      let canceledDialog = false;
      for (const title of ['替换当前课表？', '替换本机课表？']) {
        if (await this.ui.driver.findComponent(ON.text(title).inWindow(EDU_FLOW_APP))) {
          await (await this.clickable(ON.type('Text').text('取消').inWindow(EDU_FLOW_APP), 'cancel this flow replacement dialog')).click();
          await this.idleApp(); canceledDialog = true; break;
        }
      }
      if (canceledDialog) { continue; }
      if (await this.ui.driver.findComponent(ON.id('tab-0').inWindow(EDU_FLOW_APP))) { await this.ui.tab(0); return; }
      const cancel = await this.ui.driver.findComponent(ON.type('Button').text('取消导入').inWindow(EDU_FLOW_APP));
      if (cancel) { await cancel.click(); await this.idleApp(); continue; }
      await (await this.clickable(ON.type('Button').text('‹ 返回').inWindow(EDU_FLOW_APP), 'normal native page return')).click();
      await this.idleApp();
    }
    throw new Error('Normal UI did not return to timetable navigation');
  }

  private async baselineBusiness(stage: string): Promise<void> {
    const actual = SnapshotCodec.decode(await this.readRaw());
    const equal = compatibleBusiness(actual) === compatibleBusiness(this.before);
    await this.report('BUSINESS', { stage: stage, compatibleBusinessEqual: equal,
      courses: actual.courses.length, exams: actual.exams.length, templates: actual.templates.length });
    if (!equal || actual.courses.length !== this.before.courses.length || actual.exams.length !== this.before.exams.length ||
      actual.templates.length !== this.before.templates.length || actual.settings.autoSyncEnabled || actual.settings.reminderEnabled) {
      throw new Error(`Complete baseline business was not restored: ${stage}`);
    }
  }

  private async restoreBaseline(): Promise<void> {
    if (!this.baselineFile) { throw new Error('This run has no actual exported baseline document; no unrelated backup was selected'); }
    this.restoreAttempted = true;
    await this.home(); await this.ui.tab(3);
    await this.ui.tap(ON.type('Text').text('导入、备份与分享').inWindow(EDU_FLOW_APP), 'baseline JSON transfer entry');
    const prior = await this.readRaw();
    await selectRoundTripJson(this.ui, this.baselineFile);
    if (await this.readRaw() !== prior) { throw new Error('Baseline JSON preview changed Preferences before confirmation'); }
    await this.sameSession();
    await this.ui.tap(ON.id('import-replace').enabled(true).inWindow(EDU_FLOW_APP), 'request exact baseline JSON replacement');
    await eduRequired(this.ui, ON.text('替换本机课表？').inWindow(EDU_FLOW_APP), 'real JSON replacement AlertDialog');
    await (await this.clickable(ON.type('Text').text('确认替换').inWindow(EDU_FLOW_APP), 'confirm exact baseline file')).click();
    await eduRequired(this.ui, ON.id('status-message').text('课表导入成功').inWindow(EDU_FLOW_APP), 'actual JSON restore persistence');
    await this.idleApp();
    await eduRequired(this.ui, ON.id('tab-0').enabled(true).inWindow(EDU_FLOW_APP), 'normal restored tab');
    await eduRequired(this.ui, ON.id('add-course').enabled(true).inWindow(EDU_FLOW_APP), 'restored timetable');
    await this.baselineBusiness('exact JSON restored'); await this.sameSession(); this.restored = true;
  }

  async run(account: string, password: string): Promise<void> {
    await this.home(); await this.ui.tab(3);
    await this.ui.tap(ON.type('Text').text('导入、备份与分享').inWindow(EDU_FLOW_APP), 'export this run baseline transfer entry');
    await this.ui.tap(ON.text('导出课表备份', MatchPattern.STARTS_WITH).inWindow(EDU_FLOW_APP), 'export this run actual baseline JSON');
    this.baselineFile = await NativeSaveUi.save(this.ui, '晚风课表-', '.json', '备份文件已导出');
    await this.unchanged('actual baseline JSON export'); await this.home();
    await loginOfficialSchool(this.ui, this.context, account, password);
    await this.unchanged('real school login');
    await this.openTimetable(); await this.unchanged('read-only school course query');
    if (this.aiMode) {
      await this.ui.tap(ON.id('edu-ai-mode').enabled(true).inWindow(EDU_FLOW_APP), 'real generic AI mode on the retained school timetable');
      await eduRequired(this.ui, ON.text('通用识别会将当前页可见课表文字交给云端 AI。', MatchPattern.STARTS_WITH).inWindow(EDU_FLOW_APP),
        'actual generic AI disclosure');
      await this.unchanged('generic AI mode selection');
    }
    const first = await this.parsePreview();
    await this.ui.tap(ON.type('Button').text('继续浏览').enabled(true).inWindow(EDU_FLOW_APP), 'cancel parsed education preview');
    await this.ui.dismissed(ON.id('edu-apply').inWindow(EDU_FLOW_APP), 'education preview canceled');
    await this.unchanged('continue browsing canceled preview');
    await this.openTimetable();
    const second = await this.parsePreview();
    if (second !== first) { throw new Error('The same actual term produced inconsistent positive parsed course counts'); }
    await this.ui.driver.pressBack();
    await this.ui.dismissed(ON.id('edu-apply').inWindow(EDU_FLOW_APP), 'system Back canceled education preview');
    await this.unchanged('system Back canceled preview');
    await this.openTimetable();
    const third = await this.parsePreview();
    if (third !== first) { throw new Error('The retained actual term produced a different third parsed course count'); }
    await this.ui.tap(ON.id('edu-apply').enabled(true).inWindow(EDU_FLOW_APP), 'request native education replacement');
    await eduRequired(this.ui, ON.text('替换当前课表？').inWindow(EDU_FLOW_APP), 'real education replacement AlertDialog');
    this.applyAttempted = true;
    await (await this.clickable(ON.type('Text').text('确认替换').inWindow(EDU_FLOW_APP), 'confirm actual education replacement')).click();
    const deadline = Date.now() + 30000;
    while (await this.ui.driver.findComponent(ON.id('edu-apply').inWindow(EDU_FLOW_APP)) ||
      await this.ui.driver.findComponent(ON.id('edu-parse').inWindow(EDU_FLOW_APP))) {
      if (Date.now() >= deadline) { throw new Error('Education save did not return through the real router; no success message was assumed'); }
      await this.ui.driver.delayMs(150);
    }
    await this.home();
    await eduRequired(this.ui, ON.id('add-course').enabled(true).inWindow(EDU_FLOW_APP), 'timetable after real education save');
    const actual = SnapshotCodec.decode(await this.readRaw());
    if (actual.courses.length !== third || JSON.stringify(actual.exams) !== JSON.stringify(this.before.exams) ||
      actual.settings.themeMode !== this.before.settings.themeMode || actual.settings.autoSyncEnabled || actual.settings.reminderEnabled) {
      throw new Error('Actual persisted education model/count/exams/theme/background flags did not match the native replacement contract');
    }
    await this.sameSession();
    await this.report('APPLIED', { actualTerm: this.semester, firstParseN: first, secondParseN: second, thirdParseN: third,
      persistedCourses: actual.courses.length, semesterYear: actual.settings.semesterYear,
      semesterTerm: actual.settings.semesterTerm, startDate: actual.settings.startDate, maxWeek: actual.settings.maxWeek,
      modelValid: true, examsRetained: true, themeRetained: true, vaultUnchanged: true });
    await this.restoreBaseline();
  }

  async recoverAfterFailure(): Promise<void> {
    await this.idleApp(); const actualRaw = await this.readRaw();
    const actual = SnapshotCodec.decode(actualRaw);
    const equal = compatibleBusiness(actual) === compatibleBusiness(this.before);
    await this.report('FAILURE_STATE', { applyAttempted: this.applyAttempted, rawUnchanged: actualRaw === this.raw,
      compatibleBusinessEqual: equal, courses: actual.courses.length, exams: actual.exams.length,
      restoreAttempted: this.restoreAttempted });
    await this.sameSession();
    if (actualRaw === this.raw || equal) {
      await this.baselineBusiness('failure readback'); this.baselinePreservedWithoutRestore = true; return;
    }
    if (this.restoreAttempted) { throw new Error('Exact baseline restoration already failed; no blind second replacement was attempted'); }
    await this.restoreBaseline();
  }

  async logout(): Promise<void> {
    await this.sameSession(); await this.home();
    await new CloudAccountUi(this.ui).logout();
    const actual = await SessionVault.read();
    if (actual.token || actual.uid !== 0 || actual.name) { throw new Error('Normal cloud account logout did not clear the actual Vault'); }
    await this.baselineBusiness('after normal logout');
    await this.report('CLEANUP', { exactBaselineFile: this.restored ? this.baselineFile : '', restored: this.restored,
      baselinePreservedWithoutRestore: this.baselinePreservedWithoutRestore, vaultEmpty: true });
  }
}

export default function eduFlowTest(): void {
  describe('YunshuEduFlow', (): void => {
    it('real_school_login_query_parse_cancel_apply_exact_JSON_restore_and_cloud_logout', 0, async (): Promise<void> => {
      await runEduFlow(false);
    });
  });
  describe('YunshuEduAiFlow', (): void => {
    it('real_school_visible_timetable_AI_preview_cancel_apply_exact_JSON_restore_and_cloud_logout', 0, async (): Promise<void> => {
      await runEduFlow(true);
    });
  });
}

async function runEduFlow(aiMode: boolean): Promise<void> {
      const args = abilityDelegatorRegistry.getArguments();
      const account = args.parameters['-s e2eAccount']; const password = args.parameters['-s e2ePassword'];
      if (!account || !account.trim() || !password) { throw new Error('EduFlow requires explicit private school credentials'); }
      if (args.parameters['-s e2eInspectInput'] === 'true') { throw new Error('EduFlow does not run inspection pauses'); }
      const ui = new LocalOnlyUi(false, true); const context = await startEduEntry(ui);
      const prefs = await preferences.getPreferences(context, { name: 'yunshu_time_native' });
      const raw = await prefs.get('data', '') as string;
      if (!raw) { throw new Error('EduFlow requires saved actual baseline Preferences'); }
      const before = SnapshotCodec.decode(raw); const session = await SessionVault.read();
      if (!session.token || session.uid <= 0 || before.settings.autoSyncEnabled || before.settings.reminderEnabled) {
        throw new Error('EduFlow prerequisite: real UI cloud login available, automatic backup=false and reminder=false');
      }
      const flow = new EduFlowUi(ui, context, before, raw, session, aiMode); const failures: Error[] = [];
      try { await flow.run(account, password); }
      catch (error) {
        failures.push(privateError(error as Error, account, password));
        try { await flow.recoverAfterFailure(); }
        catch (cleanupError) { failures.push(privateError(cleanupError as Error, account, password)); }
      } finally {
        try { await flow.logout(); }
        catch (logoutError) { failures.push(privateError(logoutError as Error, account, password)); }
      }
      if (failures.length === 1) { throw failures[0]; }
      if (failures.length) {
        throw new Error(failures.map((error: Error, index: number): string => `${index + 1}. ${error.message}\n${error.stack || ''}`).join('\n'));
      }
      await abilityDelegatorRegistry.getAbilityDelegator().print(`${aiMode ? 'E2E_EDU_AI_FLOW_VERIFIED' : 'E2E_EDU_FLOW_VERIFIED'} ${ui.run}`);
}
