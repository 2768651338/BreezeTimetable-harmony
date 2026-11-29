import { abilityDelegatorRegistry, Component, ON, Rect } from '@kit.TestKit';
import { preferences } from '@kit.ArkData';
import { process } from '@kit.ArkTS';
import { describe, it } from '@ohos/hypium';
import { SessionVault } from '../../../main/ets/services/SessionVault';
import { LocalOnlyUi } from './LocalOnlyUi';

const EDU_APP: string = 'com.yunshu.timetable';
const EDU_LABELS: string[] = ['立即登录', '账号', '密码', '验证码', '登录', '用户名'];
const EDU_MESSAGES: string[] = ['登录教务系统后，进入课表查询页面，再点击解析课表。',
  '登录教务后，打开「培养服务 → 我的课表 → 学期理论课表」，再解析课表。',
  '完成学校登录后，进入当前学期课表查询页面。', '页面加载失败，请检查网络或返回重试',
  '教务网站证书校验失败，连接已中止', '请先返回「设置 → 云枢账号」登录后再解析'];

async function observeGuatGuard(ui: LocalOnlyUi): Promise<void> {
  const select = await ui.required(ON.id('edu-school-select').inWindow(EDU_APP), 'actual school Select');
  await select.click();
  // Use the actual actionable Option, not the same-caption nested Text.
  const option = await ui.required(ON.type('Option').text('桂林航天工业学院'), 'actual GUAT school option');
  await option.click();
  const guide = '通过学校扫码或手机号登录，校外按提示使用 WebVPN；进入「教学安排 → 个人课表」，选择学期并切换「二维表」后解析。';
  if (!await ui.driver.waitForComponent(ON.id('edu-status').text(guide).inWindow(EDU_APP), 15000)) {
    throw new Error('GUAT selection did not update the native school guide');
  }
  const parse = ON.id('edu-parse').enabled(true).inWindow(EDU_APP);
  if (!await ui.driver.waitForComponent(parse, 90000)) { throw new Error('GUAT official page did not finish loading'); }
  const status = await ui.required(ON.id('edu-status').inWindow(EDU_APP), 'GUAT native status');
  if (!(await status.getText()).includes('教学安排')) { throw new Error('GUAT selection did not update the native school guide'); }
  await ui.tap(parse, 'parse the actual unauthenticated GUAT page');
  const expected = '请登录后进入「教学安排 → 个人课表」，选择学期并切换「二维表」后重试';
  if (!await ui.driver.waitForComponent(ON.id('edu-status').text(expected).inWindow(EDU_APP), 20000)) {
    const actual = await ui.required(ON.id('edu-status').inWindow(EDU_APP), 'GUAT parsing result');
    throw new Error(`GUAT real ArkWeb parser guard returned: ${await actual.getText()}`);
  }
  if (await ui.driver.findComponent(ON.id('edu-apply').inWindow(EDU_APP))) {
    throw new Error('Unauthenticated GUAT page incorrectly produced an import preview');
  }
  await abilityDelegatorRegistry.getAbilityDelegator().print(`E2E_EDU_GUAT_GUARDED ${ui.run}`);
}

class EduNode {
  index: number = 0; type: string = ''; textLength: number = 0; label: string = '';
  id: string = ''; bounds: Rect | null = null; enabled: boolean = false; focused: boolean = false;
  detailed: boolean = false;
}

class EduTypeCount { type: string = ''; count: number = 0; }

async function observeEduNode(component: Component, index: number): Promise<EduNode> {
  const node = new EduNode(); node.index = index;
  // UiTest serializes its RPC channel and rejects concurrent API calls.
  node.type = await component.getType();
  const text = await component.getText();
  node.textLength = text.length;
  if (EDU_LABELS.includes(text)) { node.label = text; }
  const type = node.type.toLowerCase();
  node.detailed = !!node.label || type.includes('input') || type.includes('edit') ||
    type.includes('button') || type.includes('web') || type.includes('field');
  if (node.detailed) {
    const id = await component.getId();
    node.id = /^[A-Za-z0-9_.:/-]{0,160}$/.test(id) ? id : '<non-identifier redacted>';
    node.bounds = await component.getBounds();
    node.enabled = await component.isEnabled();
    node.focused = await component.isFocused();
  }
  return node;
}

export default function eduObserveTest(): void {
  describe('YunshuEduObserve', (): void => {
    it('observe_official_edu_native_surface_without_input_or_submission', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi(false); const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const schoolId = abilityDelegatorRegistry.getArguments().parameters['-s e2eSchool'] || 'gxstnu';
      if (schoolId !== 'gxstnu' && schoolId !== 'guat') { throw new Error('Unsupported actual school observation'); }
      // Installing the test HAP may stop EntryAbility. Start the genuine entry
      // in this runner process before asking the delegator for its context.
      await delegator.startAbility({ bundleName: EDU_APP, moduleName: 'entry', abilityName: 'EntryAbility' });
      // startAbility resolves before the native page has necessarily mounted.
      // Observe an actual entry surface, preserving an already-open Web page.
      if (!await ui.driver.waitForComponent(ON.id('edu-parse').inWindow(EDU_APP), 2000) &&
        !await ui.driver.waitForComponent(ON.id('tab-0').inWindow(EDU_APP), 15000)) {
        throw new Error('EntryAbility did not render a native timetable or education surface');
      }
      const ability = await delegator.getCurrentTopAbility();
      if (ability.context.applicationInfo.name !== EDU_APP || ability.context.abilityInfo.name !== 'EntryAbility') {
        throw new Error('EduObserve requires the actual running EntryAbility before education navigation');
      }
      const readPrefs = async (): Promise<string> => {
        const prefs = await preferences.getPreferences(ability.context, { name: 'yunshu_time_native' });
        return await prefs.get('data', '') as string;
      };
      const baseline = await readPrefs(); if (!baseline) { throw new Error('EduObserve requires saved actual Preferences'); }
      const session = await SessionVault.read(); const errors: Error[] = [];
      try {
        // LocalOnlyUi.launch waits for tab-0, which would reject an already-open EduImport page.
        const parse = ON.id('edu-parse').inWindow(EDU_APP);
        if (!await ui.driver.waitForComponent(parse, 2000)) {
          await ui.tab(3);
          await ui.tap(ON.type('Text').text('导入、备份与分享').inWindow(EDU_APP), 'normal transfer entry');
          await ui.tap(ON.type('Text').text('教务导入').inWindow(EDU_APP), 'official education import entry');
        }
        // Use SDK waits directly: failed observation must not capture potentially private login screenshots.
        if (schoolId === 'guat') {
          await observeGuatGuard(ui);
        } else {
        if (!await ui.driver.waitForComponent(parse, 15000) || !await ui.driver.waitForComponent(
          ON.text('广西科技师范学院 · jw.gxstnu.edu.cn').inWindow(EDU_APP), 15000)) {
          throw new Error('Official school label and edu-parse were not both observed');
        }
        // The native shell appears before ArkWeb finishes the real HTTPS load.
        // Wait for the product's actual page-end state before inspecting Web controls.
        if (!await ui.driver.waitForComponent(ON.id('edu-parse').enabled(true).inWindow(EDU_APP), 90000)) {
          throw new Error('Official education Web page did not finish loading within 90 seconds');
        }
        if (!await ui.driver.waitForIdle(300, 8000)) { throw new Error('Official education surface did not become idle'); }
        const components = await ui.driver.findComponents(ON.inWindow(EDU_APP));
        if (!components || !components.length) { throw new Error('Native education observation returned no app nodes'); }
        const counts: EduTypeCount[] = []; const limit = Math.min(120, components.length);
        for (let index = 0; index < limit; index++) {
            const node = await observeEduNode(components[index], index);
            let count = counts.find((item: EduTypeCount): boolean => item.type === node.type);
            if (!count) { count = new EduTypeCount(); count.type = node.type; counts.push(count); }
            count.count++;
            const output = node.detailed ? JSON.stringify(node) : JSON.stringify({ index: node.index, type: node.type, textLength: node.textLength });
            await delegator.print(`[E2E_EDU_NODE] ${output}`);
        }
        await delegator.print(`[E2E_EDU_TYPES] ${JSON.stringify({ total: components.length, sampled: limit, truncated: components.length > limit, types: counts })}`);
        const status = await ui.driver.findComponent(ON.id('edu-status').inWindow(EDU_APP));
        if (status) {
          const text = await status.getText();
          await delegator.print(`[E2E_EDU_STATUS] ${JSON.stringify({ text: EDU_MESSAGES.includes(text) ? text : '<unlisted product message redacted>', textLength: text.length })}`);
        }
        const holdText = abilityDelegatorRegistry.getArguments().parameters['-s e2eObserveHoldMs'];
        if (holdText) {
          const hold = Number(holdText);
          if (!Number.isInteger(hold) || hold < 1000 || hold > 60000) { throw new Error('Observation hold must be 1000 to 60000 milliseconds'); }
          await delegator.print(`[E2E_EDU_LIVE_HOLD] ${JSON.stringify({ milliseconds: hold, runnerPid: process.pid,
            hostDebug: ability.context.applicationInfo.debug, abilityName: ability.context.abilityInfo.name })}`);
          await ui.driver.delayMs(hold);
        }
        }
      } catch (err) { errors.push(err as Error); }
      finally {
        try { if (await readPrefs() !== baseline) { throw new Error('EduObserve changed complete actual Preferences'); } }
        catch (err) { errors.push(err as Error); }
        try { if (JSON.stringify(await SessionVault.read()) !== JSON.stringify(session)) { throw new Error('EduObserve changed the actual session'); } }
        catch (err) { errors.push(err as Error); }
      }
      if (errors.length === 1) { throw errors[0]; }
      if (errors.length) { throw new Error(errors.map((err: Error): string => err.message).join('\n')); }
      await delegator.print(`E2E_EDU_SURFACE_OBSERVED ${ui.run}`);
    });
  });
}
