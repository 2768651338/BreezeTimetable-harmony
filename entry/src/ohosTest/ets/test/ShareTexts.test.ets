import { abilityDelegatorRegistry, MatchPattern, ON, On } from '@kit.TestKit';
import { preferences } from '@kit.ArkData';
import { describe, it } from '@ohos/hypium';
import { SnapshotCodec, SnapshotJson } from '../../../main/ets/services/SnapshotCodec';
import { AppData, Course, AuthSession, cloneData, currentWeek } from '../../../main/ets/model/Models';
import { http } from '@kit.NetworkKit';
import { SessionVault } from '../../../main/ets/services/SessionVault';
import { LocalOnlyUi } from './LocalOnlyUi';
import { CloudAccountUi } from './CloudAccount.test';

function teachingOccurrences(data: AppData, includeRemarks: boolean = false): string[] {
  const result: string[] = [];
  data.courses.forEach((course: Course): void => {
    course.weeks.forEach((week: number): void => {
      for (let section = course.startSection; section <= course.endSection; section++) {
        result.push(JSON.stringify([course.name, course.teacher, course.location, course.dayIndex.toString(), week.toString(),
          section.toString(), course.startSection.toString(), course.endSection.toString(), includeRemarks ? course.remark : '']));
      }
    });
  });
  return result.sort();
}

async function observeActualShare(code: string, session: AuthSession): Promise<AppData> {
  const request = http.createHttp();
  try {
    const response = await request.request(`https://api.yuncampus.cn/timetable/importCode?shareCode=${encodeURIComponent(code)}`, {
      method: http.RequestMethod.GET, header: { 'token': session.token, 'Authorization': `Bearer ${session.token}`, 'Accept': 'application/json' },
      expectDataType: http.HttpDataType.STRING, usingCache: false, connectTimeout: 15000, readTimeout: 30000,
      maxLimit: SnapshotJson.MAX_BYTES * 2
    });
    if (response.responseCode !== 200 || typeof response.result !== 'string') { throw new Error('Actual read-only share observation did not return HTTP 200 JSON'); }
    const body = SnapshotJson.object(JSON.parse(response.result as string) as Object, 'actual share response');
    if (body['code'] !== 1 && body['code'] !== '1') { throw new Error('Actual read-only share observation was rejected'); }
    const value = body['data'];
    if (typeof value === 'string') { return SnapshotCodec.decode(value as string); }
    const data = SnapshotJson.object(value, 'actual share data');
    return SnapshotCodec.decode(typeof data['data'] === 'string' ? data['data'] as string : JSON.stringify(data));
  } finally { request.destroy(); }
}

async function shareWait(ui: LocalOnlyUi, on: On, label: string): Promise<void> {
  const deadline = Date.now() + 60000;
  while (Date.now() < deadline) {
    if (!await ui.driver.findComponent(ON.type('Progress').inWindow('com.yunshu.timetable')) && await ui.driver.findComponent(on)) { return; }
    await ui.driver.delayMs(150);
  }
  throw new Error(`Actual share flow did not reach ${label}`);
}

export default function shareTextsTest(): void {
  describe('YunshuShareTexts', (): void => {
    it('real_generated_code_android_text_fragment_link_query_link_preview_cancel_copy_and_full_restore', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi(); await ui.launch(); const actions = new CloudAccountUi(ui);
      const delegator = abilityDelegatorRegistry.getAbilityDelegator(); const context = (await delegator.getCurrentTopAbility()).context;
      const args = abilityDelegatorRegistry.getArguments().parameters; const account = args['-s e2eAccount']; const password = args['-s e2ePassword'];
      if (!account || !password) { throw new Error('Actual share E2E requires explicitly authorized cloud credentials'); }
      const read = async (): Promise<string> => {
        const prefs = await preferences.getPreferences(context, { name: 'yunshu_time_native' }); return await prefs.get('data', '') as string;
      };
      const raw = await read(); if (!raw) { throw new Error('Actual share E2E requires a persisted baseline'); }
      const baseline = SnapshotCodec.decode(raw); const originalSession = await SessionVault.read();
      if (originalSession.token || originalSession.uid || baseline.settings.autoSyncEnabled || baseline.settings.reminderEnabled) { throw new Error('Share E2E requires a logged-out baseline without automatic side effects'); }
      const expectedShare = SnapshotCodec.decode(SnapshotCodec.share(baseline, currentWeek(baseline.settings), false, true));
      const occurrences = teachingOccurrences(baseline);
      // Hiding different remarks can join otherwise identical records across
      // disjoint weeks. Preserve every teaching occurrence, including duplicate
      // multiplicity, rather than assuming native row count survives this format.
      if (JSON.stringify(teachingOccurrences(expectedShare)) !== JSON.stringify(occurrences) ||
        expectedShare.courses.some((course: Course): boolean => !!course.remark) || expectedShare.exams.length ||
        expectedShare.settings.customBgImage || JSON.stringify(expectedShare.templates) !== JSON.stringify(baseline.templates)) {
        throw new Error('The actual share wire format lost teaching occurrences or violated its disclosure options');
      }
      const errors: Error[] = [];
      try {
        await actions.login(account, password); const session = await SessionVault.read();
        await actions.home(); await ui.tab(3); await ui.tap(ON.text('导入、备份与分享', MatchPattern.STARTS_WITH), 'normal sharing entry');
        await ui.seek(ON.id('share-code'), 'actual sharing input');
        if (await (await ui.seek(ON.id('share-current-week'), 'actual current-week share option')).isChecked()) {
          await ui.tap(ON.id('share-current-week'), 'share all actual teaching weeks');
        }
        if (!await (await ui.seek(ON.id('share-hide-remarks'), 'actual remark privacy option')).isChecked()) {
          await ui.tap(ON.id('share-hide-remarks'), 'hide actual private remarks');
        }
        await delegator.print(`[E2E_SHARE_WIRE_EXPECTATION] sourceRecords=${baseline.courses.length} serializedRecords=${expectedShare.courses.length} teachingOccurrences=${occurrences.length} completeOccurrenceMultisetPreserved=true`);
        await ui.value(ON.id('share-validity'), '分享口令自生成起 1 小时内有效，过期后请重新创建。', 'actual share validity disclosure');
        await ui.fill(ON.id('share-code'), 'not-a-share-code', 'actual invalid share input');
        await ui.tap(ON.id('import-share'), 'reject invalid share text');
        await shareWait(ui, ON.id('status-message').text('请输入六位分享口令，也可粘贴完整分享文案或链接'), 'visible invalid-input error');
        if (await read() !== raw || JSON.stringify(await SessionVault.read()) !== JSON.stringify(session)) { throw new Error('Invalid share input changed local business or session'); }
        await ui.tap(ON.text('创建分享口令', MatchPattern.STARTS_WITH), 'create one real authorized share code');
        await shareWait(ui, ON.id('status-message').text('分享口令已生成，可点击下方复制'), 'actual backend-created code');
        const code = await (await ui.seek(ON.id('share-code'), 'actual generated code field')).getText();
        if (!/^[A-Z0-9]{6}$/.test(code)) { throw new Error('Native UI did not receive a real six-character share code'); }
        const payloads: string[] = [
          `我在晚风课表分享了课程表，口令: ${code}，1小时内有效。点击链接一键导入：https://h5.yuncampus.cn/#/pages/share/timetable-share?c=${code}`,
          `https://h5.yuncampus.cn/#/pages/share/timetable-share?c=${code.toLowerCase()}`,
          `https://h5.yuncampus.cn/pages/share/timetable-share?shareCode=${code.toLowerCase()}`
        ];
        for (let index = 0; index < payloads.length; index++) {
          await ui.fill(ON.id('share-code'), payloads[index], `actual complete share input ${index + 1}`);
          await ui.tap(ON.id('import-share'), `fetch actual share preview from input ${index + 1}`);
          await shareWait(ui, ON.id('import-replace'), 'actual remote share preview');
          await ui.seek(ON.text(`${expectedShare.courses.length} 门课程 · ${expectedShare.settings.maxWeek} 周`, MatchPattern.STARTS_WITH), 'actual preview count for the complete serialized share');
          if (await read() !== raw || JSON.stringify(await SessionVault.read()) !== JSON.stringify(session)) { throw new Error('Opening the actual remote share preview changed local data'); }
          await ui.tap(ON.type('Button').text('取消导入'), 'normal cancel without applying the share');
          await ui.seek(ON.id('import-share'), 'original share form after cancel');
          if (await read() !== raw) { throw new Error('Canceling an actual share preview wrote local business data'); }
          await delegator.print(`[E2E_SHARE_INPUT_VERIFIED] kind=${index === 0 ? 'androidText' : index === 1 ? 'fragmentUrl' : 'queryUrl'} actualPreviewCourses=${expectedShare.courses.length} sourceTeachingOccurrences=${occurrences.length} fullPreferencesUnchanged=true`);
        }
        await ui.tap(ON.id('share-copy-text'), 'copy complete actual share text through native pasteboard');
        await shareWait(ui, ON.id('status-message').text('分享文案已复制'), 'awaited complete-text clipboard write acknowledgement');
        await delegator.print('[E2E_SHARE_COPY] clipboardWriteAcknowledged=true independentClipboardReadExecuted=false systemSharePanelExecuted=false');
        const image = `${context.filesDir}/e2e-${ui.run}-share-texts.png`;
        if (!await ui.driver.screenCap(image)) { throw new Error('Actual share UI screenshot failed'); }
        await delegator.print(`[E2E_SHARE_FRAME] ${image}`);
      } catch (error) { errors.push(error as Error); }
      finally {
        try {
          if (await ui.driver.findComponent(ON.type('Button').text('取消导入'))) { await ui.tap(ON.type('Button').text('取消导入'), 'cancel this unfinished share preview'); }
          await actions.logout(); await actions.home(); await ui.tab(0);
          if (await read() !== raw || JSON.stringify(await SessionVault.read()) !== JSON.stringify(originalSession)) { throw new Error('Share E2E did not restore complete Preferences and original logged-out Vault'); }
          await delegator.print('[E2E_SHARE_RESTORED] exactPreferences=true exactVault=true normalLogout=true');
        } catch (error) { errors.push(error as Error); }
      }
      if (errors.length) { throw new Error(errors.map((error: Error): string => error.message).join('; ')); }
      await delegator.print(`E2E_SHARE_TEXTS_VERIFIED ${ui.run}`);
    });
  });

  describe('YunshuShareOptions', (): void => {
    it('four_real_share_options_native_previews_and_week_scope_invalidation_without_business_writes', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi(); await ui.launch(); const actions = new CloudAccountUi(ui);
      const delegator = abilityDelegatorRegistry.getAbilityDelegator(); const context = (await delegator.getCurrentTopAbility()).context;
      const args = abilityDelegatorRegistry.getArguments().parameters; const account = args['-s e2eAccount']; const password = args['-s e2ePassword'];
      if (!account || !password) { throw new Error('Share options acceptance requires explicitly authorized credentials'); }
      const prefs = await preferences.getPreferences(context, { name: 'yunshu_time_native' });
      const raw = await prefs.get('data', '') as string; const baseline = SnapshotCodec.decode(raw); const originalSession = await SessionVault.read();
      if (originalSession.token || originalSession.uid || baseline.settings.autoSyncEnabled || baseline.settings.reminderEnabled || baseline.settings.maxWeek < 2) {
        throw new Error('Share options requires a logged-out, saved actual baseline with two weeks and automatic side effects disabled');
      }
      const week = currentWeek(baseline.settings); const otherWeek = week < baseline.settings.maxWeek ? week + 1 : week - 1;
      const open = async (): Promise<void> => {
        await actions.home(); await ui.tab(3); await ui.tap(ON.text('导入、备份与分享', MatchPattern.STARTS_WITH), 'actual share options entry');
      };
      const pickWeek = async (selected: number): Promise<void> => {
        await actions.home(); await ui.tab(0); await ui.tap(ON.id('week-picker'), 'normal week picker for share scope');
        await ui.tap(ON.type('Button').text(selected.toString()).inWindow('com.yunshu.timetable'), `view actual week ${selected}`);
      };
      const setOption = async (id: string, checked: boolean): Promise<void> => {
        if (await (await ui.seek(ON.id(id), `actual option ${id}`)).isChecked() !== checked) { await ui.tap(ON.id(id), `set ${id}=${checked}`); }
      };
      const errors: Error[] = []; let lastCode = '';
      try {
        await actions.login(account, password); const session = await SessionVault.read(); await pickWeek(week);
        for (let option = 0; option < 4; option++) {
          const onlyWeek = option >= 2; const hideRemarks = option % 2 === 1;
          await open(); await setOption('share-current-week', onlyWeek); await setOption('share-hide-remarks', hideRemarks);
          await ui.tap(ON.text('创建分享口令', MatchPattern.STARTS_WITH), 'create one actual code for the selected disclosure options');
          await shareWait(ui, ON.id('status-message').text('分享口令已生成，可点击下方复制'), 'actual share options response');
          const code = await (await ui.seek(ON.id('share-code'), 'actual option-specific code')).getText();
          if (!/^[A-Z0-9]{6}$/.test(code)) { throw new Error('Options UI did not receive an actual code'); }
          lastCode = code;
          const actual = await observeActualShare(code, session); const expected = cloneData(baseline);
          if (onlyWeek) {
            expected.courses = expected.courses.filter((course: Course): boolean => course.weeks.includes(week));
            expected.courses.forEach((course: Course): void => { course.weeks = [week]; });
          }
          if (hideRemarks) { expected.courses.forEach((course: Course): void => { course.remark = ''; }); }
          if (JSON.stringify(teachingOccurrences(actual, true)) !== JSON.stringify(teachingOccurrences(expected, true)) ||
            actual.exams.length || actual.settings.customBgImage || JSON.stringify(actual.templates) !== JSON.stringify(baseline.templates)) {
            throw new Error('Actual backend share content does not match independently selected teaching occurrences, remarks or privacy scope');
          }
          await ui.tap(ON.id('import-share'), 'open the actual generated share through the native user entry');
          await shareWait(ui, ON.id('import-replace'), 'actual options share preview');
          await ui.seek(ON.text(`${actual.courses.length} 门课程 · ${actual.settings.maxWeek} 周`, MatchPattern.STARTS_WITH), 'actual remote preview count');
          await ui.tap(ON.type('Button').text('取消导入'), 'cancel this options preview');
          await pickWeek(otherWeek); await open();
          const afterWeek = await (await ui.seek(ON.id('share-code'), 'actual share after view-week change')).getText();
          if (afterWeek !== (onlyWeek ? '' : code)) { throw new Error('Changing the viewed week did not clear only the generated week-scoped code'); }
          if (onlyWeek && (await (await ui.seek(ON.id('share-copy-text'), 'copy disabled for cleared week code')).isEnabled() ||
            await (await ui.seek(ON.id('share-system'), 'system share disabled for cleared week code')).isEnabled())) {
            throw new Error('An invalidated week-scoped code remained shareable');
          }
          await setOption('share-hide-remarks', !hideRemarks);
          if (await (await ui.seek(ON.id('share-code'), 'actual input after privacy option change')).getText()) { throw new Error('Changing disclosure options retained an obsolete generated code'); }
          await pickWeek(week);
          if (await prefs.get('data', '') !== raw || JSON.stringify(await SessionVault.read()) !== JSON.stringify(session)) { throw new Error('Share options, previews or viewed weeks changed persisted business or session data'); }
          await delegator.print(`[E2E_SHARE_OPTIONS] onlyViewedWeek=${onlyWeek} hideRemarks=${hideRemarks} actualPreviewCourses=${actual.courses.length} actualOccurrences=${teachingOccurrences(actual, true).length} independentContentEqual=true weekInvalidationCorrect=true optionInvalidationCorrect=true fullPreferencesUnchanged=true`);
        }
        await open(); await ui.fill(ON.id('share-code'), lastCode, 'actual manually entered existing share code');
        await pickWeek(otherWeek); await open();
        if (await (await ui.seek(ON.id('share-code'), 'manual code after view change')).getText() !== lastCode) { throw new Error('Changing the viewed week erased a manually entered import code'); }
        await ui.fill(ON.id('share-code'), '', 'clear this transient test import input'); await pickWeek(week);
        await delegator.print('[E2E_SHARE_MANUAL_SCOPE] manualImportCodeRetainedAcrossViewedWeekChange=true');
      } catch (error) { errors.push(error as Error); }
      finally {
        try {
          if (await ui.driver.findComponent(ON.type('Button').text('取消导入'))) { await ui.tap(ON.type('Button').text('取消导入'), 'cancel unfinished options preview'); }
          await actions.logout(); await actions.home(); await ui.tab(0);
          if (await prefs.get('data', '') !== raw || JSON.stringify(await SessionVault.read()) !== JSON.stringify(originalSession)) { throw new Error('Share options did not restore complete Preferences and original Vault'); }
          await delegator.print('[E2E_SHARE_OPTIONS_RESTORED] exactPreferences=true exactVault=true normalLogout=true');
        } catch (error) { errors.push(error as Error); }
      }
      if (errors.length) { throw new Error(errors.map((error: Error): string => error.message).join('; ')); }
      await delegator.print(`E2E_SHARE_OPTIONS_VERIFIED ${ui.run}`);
    });
  });

  describe('YunshuMailFallback', (): void => {
    it('actual_public_contact_sendToData_failure_visible_copy_and_complete_baseline_restore', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi(); await ui.launch(); const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const context = (await delegator.getCurrentTopAbility()).context;
      const prefs = await preferences.getPreferences(context, { name: 'yunshu_time_native' }); const raw = await prefs.get('data', '') as string;
      const session = await SessionVault.read(); const errors: Error[] = [];
      try {
        await ui.tab(3);
        const settingsScroll = await ui.required(ON.type('Scroll').scrollable(true).inWindow('com.yunshu.timetable'), 'actual settings scroll before About');
        await settingsScroll.scrollToBottom(4000);
        await ui.tap(ON.text('关于应用'), 'actual native About entry');
        await ui.tap(ON.id('about-mail'), 'actual public contact mail action');
        await ui.required(ON.id('status-message').text('未能打开邮件应用，可复制下方邮箱后联系支持'), 'actual no-handler contact fallback');
        const frame = `${context.filesDir}/e2e-${ui.run}-mail-fallback.png`;
        if (!await ui.driver.screenCap(frame)) { throw new Error('Actual contact fallback screenshot failed'); }
        await ui.required(ON.text('暂无可用打开方式'), 'actual system no-handler dialog');
        await ui.tap(ON.text('知道了'), 'normal acknowledgement of the system no-handler dialog');
        await ui.dismissed(ON.text('暂无可用打开方式'), 'actual system no-handler dialog dismissed');
        await ui.tap(ON.id('about-copy-mail'), 'actual fallback mail copy');
        await ui.required(ON.id('status-message').text('邮箱已复制'), 'awaited fallback copy acknowledgement');
        await delegator.print(`[E2E_MAIL_FALLBACK_FRAME] ${frame}`);
      } catch (error) { errors.push(error as Error); }
      finally {
        try {
          if (await ui.driver.findComponent(ON.text('暂无可用打开方式'))) {
            await ui.tap(ON.text('知道了'), 'dismiss only this observed system no-handler dialog during cleanup');
            await ui.dismissed(ON.text('暂无可用打开方式'), 'system no-handler cleanup acknowledged');
          }
          if (!await ui.driver.findComponent(ON.id('about-panel')) && !await ui.driver.findComponent(ON.id('tab-0'))) {
            await delegator.startAbility({ bundleName: 'com.yunshu.timetable', moduleName: 'entry', abilityName: 'EntryAbility' });
            await ui.driver.waitForComponent(ON.id('about-panel'), 3000);
          }
          if (await ui.driver.findComponent(ON.id('about-panel'))) { await ui.tap(ON.type('Button').text('‹ 返回'), 'normal About return after mail'); }
          await ui.tab(0);
          if ((await prefs.get('data', '') as string) !== raw || JSON.stringify(await SessionVault.read()) !== JSON.stringify(session)) { throw new Error('Contact fallback changed complete Preferences or Vault'); }
        } catch (error) { errors.push(error as Error); }
      }
      if (errors.length) { throw new Error(errors.map((error: Error): string => error.message).join('; ')); }
      await delegator.print(`E2E_MAIL_FALLBACK_VERIFIED ${ui.run}`);
    });
  });
}
