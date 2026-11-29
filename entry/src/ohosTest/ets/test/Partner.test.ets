import { abilityDelegatorRegistry, Component, MatchPattern, ON } from '@kit.TestKit';
import { preferences } from '@kit.ArkData';
import { describe, it } from '@ohos/hypium';
import { SessionVault } from '../../../main/ets/services/SessionVault';
import { SnapshotCodec } from '../../../main/ets/services/SnapshotCodec';
import { CloudAccountUi } from './CloudAccount.test';
import { LocalOnlyUi } from './LocalOnlyUi';

export default function partnerTest(): void {
  describe('YunshuPartner', (): void => {
    it('real_relation_home_toggle_read_only_course_and_exact_restore', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi();
      await ui.launch();
      const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const context = (await delegator.getCurrentTopAbility()).context;
      const read = async (): Promise<string> => {
        const prefs = await preferences.getPreferences(context, { name: 'yunshu_time_native' });
        return await prefs.get('data', '') as string;
      };
      const raw = await read();
      const baseline = SnapshotCodec.decode(raw);
      const vault = JSON.stringify(await SessionVault.read());
      if (baseline.settings.cloudUpdatedAt !== 0 || baseline.settings.autoSyncEnabled ||
        baseline.settings.reminderEnabled || baseline.settings.nextDaySummaryEnabled ||
        (await SessionVault.read()).token) {
        throw new Error('Partner E2E requires an exact logged-out baseline with automatic operations off');
      }
      const args = abilityDelegatorRegistry.getArguments();
      const account = args.parameters['-s e2eAccount'];
      const password = args.parameters['-s e2ePassword'];
      if (!account || !password) { throw new Error('Partner E2E requires the authorized test credentials'); }
      const accountUi = new CloudAccountUi(ui);
      const errors: Error[] = [];
      const logout = async (): Promise<void> => {
        if (!(await SessionVault.read()).token) { return; }
        await accountUi.home();
        await ui.tab(3);
        await ui.tap(ON.text('云枢账号', MatchPattern.STARTS_WITH), 'account entry for partner logout');
        if (await ui.search(ON.id('login-account'), 'partner logout login form')) { return; }
        await ui.tap(ON.text('退出登录', MatchPattern.STARTS_WITH), 'normal partner account logout');
        await ui.tap(ON.text('退出'), 'confirm partner account logout');
        await ui.required(ON.id('login-account'), 'logged-out account form after partner test');
        if (await ui.search(ON.type('Button').text('‹ 返回'), 'return from partner account page')) {
          await ui.tap(ON.type('Button').text('‹ 返回'), 'normal return after partner test');
        }
      };
      try {
        await accountUi.login(account, password);
        await accountUi.home();
        await ui.tab(0);
        const toggle = await ui.driver.waitForComponent(ON.id('partner-toggle'), 1500);
        if (!toggle) {
          await ui.absent(ON.id('partner-toggle'), 'no partner relation has no home toggle');
          await ui.tab(3);
          await ui.tap(ON.text('云枢账号', MatchPattern.STARTS_WITH), 'account entry for unbound partner');
          await ui.tap(ON.text('查看伙伴课表', MatchPattern.STARTS_WITH), 'request partner timetable without a relation');
          await ui.required(ON.id('status-message').text('暂未绑定伙伴关系'), 'unbound partner result');
        } else {
          await ui.tap(ON.id('partner-toggle'), 'load actual partner timetable');
          const deadline = Date.now() + 35000;
          let banner: Component | undefined = undefined;
          let disabled = false;
          while (Date.now() < deadline) {
            banner = await ui.driver.findComponent(ON.id('partner-banner'));
            disabled = !!(await ui.driver.findComponent(ON.id('status-message').text('对方未开启课表共享')));
            if (banner || disabled) { break; }
            if (!await ui.driver.findComponent(ON.type('Progress')) &&
              await ui.driver.findComponent(ON.id('partner-toggle').enabled(true))) {
              const status = await ui.driver.findComponent(ON.id('status-message'));
              if (status && (await status.getText())) { break; }
            }
            await ui.driver.delayMs(150);
          }
          if (disabled) {
            await ui.required(ON.id('status-message').text('对方未开启课表共享'), 'disabled partner sharing result');
          } else if (banner) {
            await ui.absent(ON.id('add-course'), 'partner timetable hides local course creation');
            const frame = `${context.filesDir}/e2e-${ui.run}-partner-home.png`;
            if (!await ui.driver.screenCap(frame)) { throw new Error('Partner home screenshot unavailable'); }
            await delegator.print(`[E2E_PARTNER_FRAME] path=${frame}`);
            let opened = false;
            for (let week = 1; week <= baseline.settings.maxWeek && !opened; week++) {
              const choiceVisible = await ui.driver.findComponent(ON.id(`week-choice-${week}`));
              if (!choiceVisible) { await ui.tap(ON.id('week-picker'), 'partner week picker'); }
              await ui.tap(ON.id(`week-choice-${week}`), `partner week ${week}`);
              const buttons = await ui.driver.findComponents(ON.type('Button'));
              for (const button of buttons || []) {
                const id = await button.getId();
                if (id.startsWith('partner-course-card-')) {
                  await ui.tap(ON.id(id), 'open real read-only partner course');
                  await ui.required(ON.text('关闭'), 'read-only partner course dialog');
                  await ui.tap(ON.text('关闭'), 'close read-only partner course');
                  opened = true;
                  break;
                }
              }
            }
            if (await read() !== raw) { throw new Error('Browsing a partner timetable changed local Preferences'); }
            await ui.tap(ON.id('partner-banner-close'), 'return to own timetable');
            await ui.required(ON.id('add-course'), 'own timetable restored after partner view');
          } else {
            const status = await ui.driver.findComponent(ON.id('status-message'));
            const text = status ? await status.getText() : '';
            throw new Error(`Partner home action reached no terminal result (${text.length} characters)`);
          }
        }
      } catch (error) {
        errors.push(error as Error);
      } finally {
        try {
          await logout();
          await ui.tab(0);
          if (await read() !== raw || JSON.stringify(await SessionVault.read()) !== vault) {
            throw new Error('Partner E2E did not restore exact logged-out Preferences and Vault');
          }
        } catch (error) {
          errors.push(error as Error);
        }
      }
      if (errors.length) { throw new Error(errors.map((error: Error): string => error.message).join('; ')); }
      await delegator.print(`E2E_PARTNER_VERIFIED ${ui.run}`);
    });
  });
}
