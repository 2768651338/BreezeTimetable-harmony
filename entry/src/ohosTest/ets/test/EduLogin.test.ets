import { abilityDelegatorRegistry, Component, MatchPattern, ON, On, Rect } from '@kit.TestKit';
import { window } from '@kit.ArkUI';
import { url } from '@kit.ArkTS';
import { preferences } from '@kit.ArkData';
import { common } from '@kit.AbilityKit';
import { describe, it } from '@ohos/hypium';
import { SessionVault } from '../../../main/ets/services/SessionVault';
import { LocalOnlyUi } from './LocalOnlyUi';

const EDU_APP: string = 'com.yunshu.timetable';
const PORTAL_WORDS: string[] = ['培养', '课表', '学期'];
const PORTAL_TYPES: string[] = ['link', 'genericContainer', 'staticText'];
const ERROR_LABELS: string[] = ['验证码', '登录错误', '登录失败', '用户名或密码错误',
  '用户名或密码不正确', '用户名或密码有误', '账号或密码错误', '密码错误', '密码不正确',
  '账号不存在', '用户不存在', '账号被锁定', '账户被锁定', '系统繁忙',
  '用户名不能为空', '密码不能为空', '请输入账号', '请输入密码'];

function accountField(): On {
  return ON.type('textField').inWindow(EDU_APP).isBefore(ON.type('textField').inWindow(EDU_APP));
}

function passwordField(): On {
  return ON.type('textField').inWindow(EDU_APP).isAfter(ON.type('textField').inWindow(EDU_APP));
}

class EduFields {
  account: On = accountField();
  password: On = passwordField();
}

class EduPortalMenu {
  label: string = '';
  type: string = '';
  bounds: Rect | null = null;
}

export async function eduRequired(ui: LocalOnlyUi, on: On, label: string, timeout: number = 15000): Promise<Component> {
  const component = await ui.driver.waitForComponent(on, timeout);
  if (!component) { throw new Error(`Education UI missing: ${label}`); }
  return component;
}

async function officialWeb(ui: LocalOnlyUi): Promise<string> {
  // Web.getText reports the initial src, not location.href after navigation.
  const web = await ui.driver.findComponents(ON.type('Web').inWindow(EDU_APP));
  if (!web || web.length !== 1) { throw new Error('Education login requires exactly one actual Web component'); }
  const address = await web[0].getText();
  try {
    const parsed = new url.URL(address);
    if (parsed.protocol !== 'https:' || parsed.hostname !== 'jw.gxstnu.edu.cn' || parsed.username || parsed.password) {
      throw new Error('Untrusted school origin');
    }
    return parsed.pathname;
  } catch (_) { throw new Error('Initial Web src did not validate as the authorized official school HTTPS origin'); }
}

export function positiveBounds(bounds: Rect): boolean {
  return bounds.right > bounds.left && bounds.bottom > bounds.top;
}

async function hideSchoolKeyboard(ui: LocalOnlyUi, nativeWindow: window.Window): Promise<void> {
  if (nativeWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_KEYBOARD).bottomRect.height > 0) {
    await ui.driver.pressBack(); const deadline = Date.now() + 5000;
    while (nativeWindow.getWindowAvoidArea(window.AvoidAreaType.TYPE_KEYBOARD).bottomRect.height > 0) {
      if (Date.now() >= deadline) { throw new Error('Real school keyboard did not dismiss'); }
      await ui.driver.delayMs(100);
    }
  }
  if (!await ui.driver.waitForIdle(500, 8000)) { throw new Error('School form did not settle after keyboard dismissal'); }
}

async function loginForm(ui: LocalOnlyUi): Promise<EduFields> {
  const fields = await ui.driver.findComponents(ON.type('textField').inWindow(EDU_APP));
  if (!fields || fields.length !== 2) { throw new Error('Official login requires exactly two observed textField controls'); }
  for (const field of fields) {
    if (!await field.isEnabled() || (await field.getText()).length !== 0) {
      throw new Error('Official login requires two enabled empty fields; existing input was not overwritten');
    }
  }
  const account = await eduRequired(ui, accountField(), 'upper account field');
  const upper = await account.getBounds();
  const password = await eduRequired(ui, passwordField(), 'lower password field');
  const lower = await password.getBounds();
  if (!positiveBounds(upper) || !positiveBounds(lower) || upper.bottom > lower.top ||
    upper.right <= lower.left || lower.right <= upper.left) {
    throw new Error('The two relative field selectors do not match the actual upper/lower login layout');
  }
  // A focused Web editor zooms and can hide its sibling. Retain its own
  // actual hint/description, rather than a selector requiring that sibling.
  const accountHint = await account.getHint();
  const passwordHint = await password.getHint();
  const selectors = new EduFields();
  let kind = '';
  if (accountHint && passwordHint && accountHint !== passwordHint) {
    selectors.account = ON.type('textField').hint(accountHint).inWindow(EDU_APP);
    selectors.password = ON.type('textField').hint(passwordHint).inWindow(EDU_APP);
    kind = 'actual hint';
  } else {
    const accountDescription = await account.getDescription();
    const passwordDescription = await password.getDescription();
    if (!accountDescription || !passwordDescription || accountDescription === passwordDescription) {
      throw new Error('The actual Web fields have no distinct stable hint or description; no input was attempted');
    }
    selectors.account = ON.type('textField').description(accountDescription).inWindow(EDU_APP);
    selectors.password = ON.type('textField').description(passwordDescription).inWindow(EDU_APP);
    kind = 'actual description';
  }
  for (const selector of [selectors.account, selectors.password]) {
    const matches = await ui.driver.findComponents(selector);
    if (!matches || matches.length !== 1) { throw new Error('The observed field attribute did not identify exactly one Web input'); }
  }
  await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_EDU_FIELD_LOCATORS] ${kind}`);
  return selectors;
}

export async function labelsPresent(ui: LocalOnlyUi, labels: string[], exact: boolean): Promise<string[]> {
  const found: string[] = [];
  for (const label of labels) {
    const component = await ui.driver.findComponent(ON.text(label, exact ? MatchPattern.EQUALS : MatchPattern.CONTAINS).inWindow(EDU_APP));
    if (component && positiveBounds(await component.getBounds())) { found.push(label); }
  }
  return found;
}

async function portalMenus(ui: LocalOnlyUi, account: string, password: string): Promise<EduPortalMenu[]> {
  const menus: EduPortalMenu[] = [];
    for (const word of PORTAL_WORDS) {
      const nodes = await ui.driver.findComponents(ON.text(word, MatchPattern.CONTAINS)
        .within(ON.type('rootWebArea').inWindow(EDU_APP)).inWindow(EDU_APP));
      if (!nodes) { continue; }
      for (const node of nodes) {
        const label = (await node.getText()).trim();
        if (!label || label.length > 40 || label.includes(account) || label.includes(password)) { continue; }
        // The school uses different Web ARIA roles for menu headings and links.
        // Inspect actual Web descendants; native app labels cannot match here.
        if (/欢迎|你好|同学|学号|姓名/.test(label)) { continue; }
        if (menus.some((menu: EduPortalMenu): boolean => menu.label === label)) { continue; }
        const bounds = await node.getBounds();
        if (!positiveBounds(bounds) || menus.some((menu: EduPortalMenu): boolean =>
          menu.bounds !== null && JSON.stringify(menu.bounds) === JSON.stringify(bounds))) { continue; }
        const actualType = await node.getType();
        const menu = new EduPortalMenu(); menu.label = label; menu.type = actualType; menu.bounds = bounds;
        menus.push(menu);
        if (menus.length >= 12) { return menus; }
      }
    }
  return menus;
}

async function loggedInPortal(ui: LocalOnlyUi, fields: EduFields): Promise<void> {
  const delegator = abilityDelegatorRegistry.getAbilityDelegator();
  const args = abilityDelegatorRegistry.getArguments();
  const accountValue = args.parameters['-s e2eAccount']; const passwordValue = args.parameters['-s e2ePassword'];
  const initialSrcPath = await officialWeb(ui);
  const started = Date.now(); const deadline = started + 30000; let previous = '';
  while (Date.now() < deadline) {
    const errors = await labelsPresent(ui, ERROR_LABELS, false);
    const menus = await portalMenus(ui, accountValue, passwordValue);
    const originalAccount = await ui.driver.findComponent(fields.account);
    const originalPassword = await ui.driver.findComponent(fields.password);
    const login = await ui.driver.findComponent(ON.type('genericContainer').text('立即登录').inWindow(EDU_APP));
    const state = JSON.stringify({ initialSrcPath: initialSrcPath, menus: menus, errors: errors,
      originalAccountVisible: !!originalAccount, originalPasswordVisible: !!originalPassword, loginVisible: !!login });
    if (state !== previous) {
      await delegator.print(`[E2E_EDU_LOGIN_STATE] ${state}`); previous = state;
    }
    if (errors.length) { throw new Error(`Official education login requires intervention: ${errors.join('、')}`); }
    if (Date.now() <= deadline && !originalAccount && !originalPassword && !login && menus.length >= 2) {
      await eduRequired(ui, ON.type('rootWebArea').inWindow(EDU_APP), 'real post-login Web accessibility tree', 1000);
      await delegator.print(`[E2E_EDU_PORTAL] ${JSON.stringify({ initialSrcPath: initialSrcPath,
        menus: menus, elapsedMs: Date.now() - started })}`);
      return;
    }
    if (Date.now() < deadline) { await ui.driver.delayMs(200); }
  }
  throw new Error('No verified official post-login portal within thirty seconds; no second submission was attempted');
}

export function privateError(error: Error, account: string, password: string): Error {
  let message = error.message;
  if (account) { message = message.split(account).join('<private account>'); }
  if (password) { message = message.split(password).join('<private password>'); }
  const sanitized = new Error(message);
  if (error.stack) {
    let stack = error.stack;
    if (account) { stack = stack.split(account).join('<private account>'); }
    if (password) { stack = stack.split(password).join('<private password>'); }
    sanitized.stack = stack;
  }
  return sanitized;
}

export async function startEduEntry(ui: LocalOnlyUi): Promise<common.UIAbilityContext> {
  const delegator = abilityDelegatorRegistry.getAbilityDelegator();
  await delegator.startAbility({ bundleName: EDU_APP, moduleName: 'entry', abilityName: 'EntryAbility' });
  if (!await ui.driver.waitForComponent(ON.id('edu-parse').inWindow(EDU_APP), 2000) &&
    !await ui.driver.waitForComponent(ON.id('tab-0').inWindow(EDU_APP), 15000)) {
    throw new Error('EntryAbility did not mount a real timetable or education surface');
  }
  const ability = await delegator.getCurrentTopAbility();
  if (ability.context.applicationInfo.name !== EDU_APP || ability.context.abilityInfo.name !== 'EntryAbility') {
    throw new Error('EduLogin requires the actual same-process EntryAbility');
  }
  return ability.context;
}

export async function loginOfficialSchool(ui: LocalOnlyUi, context: common.UIAbilityContext,
  account: string, password: string, inspectInput: boolean = false): Promise<void> {
  const delegator = abilityDelegatorRegistry.getAbilityDelegator();
  if (!await ui.driver.findComponent(ON.id('edu-parse').inWindow(EDU_APP))) {
    await ui.tab(3);
    await ui.tap(ON.type('Text').text('导入、备份与分享').inWindow(EDU_APP), 'normal education transfer entry');
    await ui.tap(ON.type('Text').text('教务导入').inWindow(EDU_APP), 'official school login entry');
  }
  await eduRequired(ui, ON.id('edu-parse').enabled(true).inWindow(EDU_APP), 'real school page-end state', 90000);
  await eduRequired(ui, ON.text('广西科技师范学院 · jw.gxstnu.edu.cn').inWindow(EDU_APP), 'authorized school shell');
  await eduRequired(ui, ON.type('rootWebArea').inWindow(EDU_APP), 'real school Web accessibility tree');
  await officialWeb(ui); const fields = await loginForm(ui);
  const initialErrors = await labelsPresent(ui, ERROR_LABELS, false);
  if (initialErrors.length) { throw new Error(`Official login precondition requires intervention: ${initialErrors.join('、')}`); }
  if (inspectInput) {
    if (!context.applicationInfo.debug) { throw new Error('Web inspection requires the actual Debug application'); }
    await delegator.print('[E2E_EDU_INSPECTION_READY] loaded real school form; read-only debugger may attach');
    await ui.driver.delayMs(45000);
  }
  const nativeWindow = await window.getLastWindow(context);
  await ui.fillSecret(fields.account, account, 'private education account');
  const actualAccount = await eduRequired(ui, fields.account, 'account after the single native injection');
  const matches = await actualAccount.getText() === account;
  await delegator.print(`[E2E_EDU_ACCOUNT_CHECK] ${JSON.stringify({ complete: matches })}`);
  if (!matches) { throw new Error('The single native account injection did not retain the complete private value'); }
  await hideSchoolKeyboard(ui, nativeWindow);
  await ui.fillSecret(fields.password, password, 'private education password');
  await delegator.print(`[E2E_EDU_KEYBOARD_MODE] ${nativeWindow.getUIContext().getKeyboardAvoidMode()}`);
  await hideSchoolKeyboard(ui, nativeWindow);
  await officialWeb(ui);
  const retainedAccount = await eduRequired(ui, fields.account, 'account before the only submission');
  const accountComplete = await retainedAccount.getText() === account;
  const retainedPassword = await eduRequired(ui, fields.password, 'password before the only submission');
  const passwordText = await retainedPassword.getText();
  await delegator.print(`[E2E_EDU_PRE_SUBMIT] ${JSON.stringify({ accountComplete: accountComplete,
    passwordTextLength: passwordText.length, passwordNonempty: passwordText.length > 0 })}`);
  if (!accountComplete || passwordText.length === 0) {
    if (inspectInput) {
      await delegator.print('[E2E_EDU_INSPECTION_READY] native input finished; inspect lengths only, no login submitted');
      await ui.driver.delayMs(45000);
    }
    throw new Error('Complete account and nonempty native password display were not confirmed; login was not submitted');
  }
  const buttons = await ui.driver.findComponents(ON.type('genericContainer').text('立即登录').inWindow(EDU_APP));
  if (!buttons || buttons.length !== 1) { throw new Error('No unique actual Web login control; submission was not attempted'); }
  const button = buttons[0];
  if (!await button.isEnabled() || !positiveBounds(await button.getBounds())) { throw new Error('Actual Web login control is not actionable'); }
  await button.click();
  await loggedInPortal(ui, fields);
}

export default function eduLoginTest(): void {
  describe('YunshuEduLogin', (): void => {
    it('login_once_through_real_school_fields_and_observe_verified_portal_without_import', 0, async (): Promise<void> => {
      const args = abilityDelegatorRegistry.getArguments();
      const account = args.parameters['-s e2eAccount']; const password = args.parameters['-s e2ePassword'];
      const inspectInput = args.parameters['-s e2eInspectInput'] === 'true';
      if (!account || !account.trim() || !password) { throw new Error('EduLogin requires explicit private account/password arguments'); }
      const ui = new LocalOnlyUi(false, true); const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const context = await startEduEntry(ui);
      const readPrefs = async (): Promise<string> => {
        const prefs = await preferences.getPreferences(context, { name: 'yunshu_time_native' });
        return await prefs.get('data', '') as string;
      };
      const baseline = await readPrefs(); if (!baseline) { throw new Error('EduLogin requires saved actual Preferences'); }
      const session = await SessionVault.read(); const failures: Error[] = [];
      try {
        await loginOfficialSchool(ui, context, account, password, inspectInput);
        if (inspectInput) {
          await delegator.print('[E2E_EDU_PORTAL_INSPECTION_READY] real login completed; bounded read-only portal navigation window');
          await ui.driver.delayMs(120000);
        }
      } catch (error) { failures.push(privateError(error as Error, account, password)); }
      finally {
        try { if (await readPrefs() !== baseline) { throw new Error('Education login changed complete native business Preferences'); } }
        catch (error) { failures.push(privateError(error as Error, account, password)); }
        try { if (JSON.stringify(await SessionVault.read()) !== JSON.stringify(session)) { throw new Error('Education login changed the cloud SessionVault baseline'); } }
        catch (error) { failures.push(privateError(error as Error, account, password)); }
      }
      if (failures.length === 1) { throw failures[0]; }
      if (failures.length) { throw new Error(failures.map((error: Error): string => error.message).join('\n')); }
      await delegator.print(`E2E_EDU_LOGIN_VERIFIED ${ui.run}`);
    });
  });
}
