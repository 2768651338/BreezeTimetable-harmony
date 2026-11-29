import { abilityDelegatorRegistry, MatchPattern, ON } from '@kit.TestKit';
import { preferences } from '@kit.ArkData';
import { describe, it } from '@ohos/hypium';
import { AppData, AuthSession, Course, cloneData } from '../../../main/ets/model/Models';
import { CloudService } from '../../../main/ets/services/CloudService';
import { SnapshotCodec } from '../../../main/ets/services/SnapshotCodec';
import { SessionVault } from '../../../main/ets/services/SessionVault';
import { LocalOnlyUi } from './LocalOnlyUi';
import { CloudAccountUi } from './CloudAccount.test';

function content(data: AppData): string {
  return SnapshotCodec.encode(SnapshotCodec.decode(SnapshotCodec.encode(data)));
}

export default function cloudConflictTest(): void {
  describe('YunshuCloudConflict', (): void => {
    it('real_remote_update_review_cancel_stale_confirmation_rejection_explicit_overwrite_and_original_restore', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi(); await ui.launch(); const actions = new CloudAccountUi(ui);
      const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const context = (await delegator.getCurrentTopAbility()).context;
      const args = abilityDelegatorRegistry.getArguments().parameters;
      const account = args['-s e2eAccount']; const password = args['-s e2ePassword'];
      if (!account || !password) { throw new Error('Conflict E2E requires the authorized private cloud test account'); }
      const read = async (): Promise<string> => {
        const prefs = await preferences.getPreferences(context, { name: 'yunshu_time_native' }); return await prefs.get('data', '') as string;
      };
      const raw = await read(); const vault = await SessionVault.read(); const baseline = SnapshotCodec.decode(raw);
      if (!raw || vault.token || vault.uid || baseline.settings.cloudUpdatedAt || baseline.settings.autoSyncEnabled || baseline.settings.reminderEnabled) {
        throw new Error('Conflict acceptance requires the original persisted logged-out baseline with automatic operations disabled');
      }
      const cloud = new CloudService(); let session: AuthSession | undefined = undefined;
      let original: AppData | undefined = undefined; let known: AppData | undefined = undefined;
      const errors: Error[] = []; const marker = ui.name('OtherDeviceCourse');
      const waitStatus = async (prefix: string): Promise<void> => {
        const deadline = Date.now() + 60000;
        while (Date.now() < deadline) {
          const status = await ui.driver.findComponent(ON.id('status-message'));
          if (!await ui.driver.findComponent(ON.type('Progress')) && status && (await status.getText()).startsWith(prefix)) { return; }
          await ui.driver.delayMs(150);
        }
        throw new Error('Real cloud UI did not reach the expected terminal state');
      };
      const writeOtherDevice = async (data: AppData): Promise<AppData> => {
        if (!session || !known) { throw new Error('No actual authenticated remote baseline for the other client'); }
        const observed = await cloud.restore(session);
        if (observed.settings.cloudUpdatedAt !== known.settings.cloudUpdatedAt || content(observed) !== content(known)) {
          throw new Error('An unknown client changed the real test backup; do not overwrite it');
        }
        const version = await cloud.backup(data, session, observed.settings.cloudUpdatedAt);
        const actual = await cloud.restore(session);
        if (actual.settings.cloudUpdatedAt !== version || content(actual) !== content(data)) { throw new Error('Real other-client backup was not independently confirmed'); }
        known = actual; return actual;
      };
      const review = async (): Promise<void> => {
        await ui.tap(ON.text('使用本地覆盖云端'), 'read latest actual cloud conflict summary');
        await ui.required(ON.text('使用本地覆盖云端？'), 'actual overwrite review confirmation');
        if (!known) { throw new Error('Missing actual cloud summary'); }
        await ui.required(ON.text(`云端：${known.courses.length} 门课程、${known.exams.length} 场考试、${known.templates.length} 套作息。`, MatchPattern.STARTS_WITH), 'actual remote and local summary before any overwrite');
      };
      try {
        await actions.login(account, password); session = await SessionVault.read();
        original = await cloud.restore(session); known = original;
        if (!original.courses.length || original.courses.some((course: Course): boolean => course.name === marker)) { throw new Error('Real remote setup requires existing courses and no prior owned marker'); }
        const other = cloneData(original); const course = JSON.parse(JSON.stringify(other.courses[0])) as Course;
        course.id = Math.max(...other.courses.map((item: Course): number => item.id)) + 1;
        course.name = marker; course.remark = 'Genuine authorized other-client backup for native conflict acceptance'; course.updatedAt = Date.now();
        other.courses.push(course); await writeOtherDevice(other);
        await ui.tap(ON.text('自动云备份：已关闭'), 'enable the real automatic backup against a newer remote version');
        const autoDeadline = Date.now() + 60000; let automaticConflict = false;
        while (Date.now() < autoDeadline) {
          const status = await ui.driver.findComponent(ON.id('auto-sync-status'));
          if (status && (await status.getText()).startsWith('自动备份遇到云端冲突（409）')) { automaticConflict = true; break; }
          await ui.driver.delayMs(150);
        }
        if (!automaticConflict) { throw new Error('Actual automatic backup did not report its genuine version conflict'); }
        await ui.required(ON.text('使用本地覆盖云端'), 'automatic conflict exposes the same explicit review entry');
        await ui.tap(ON.text('自动云备份：已开启'), 'normally disable automatic writes before manual conflict acceptance');
        await waitStatus('自动云备份已关闭');
        if (await read() !== raw) { throw new Error('Automatic conflict and normal disabling changed the original local data'); }
        await ui.tap(ON.text('备份到云端'), 'normal local backup encounters a genuine newer server version');
        await waitStatus('云端课表已被其他设备更新（409）');
        if (await read() !== raw) { throw new Error('Rejected stale backup changed local business or version'); }
        await review(); await ui.tap(ON.text('取消'), 'normal review cancellation');
        await waitStatus('已取消覆盖云端');
        const cancelled = await cloud.restore(session);
        if (await read() !== raw || cancelled.settings.cloudUpdatedAt !== known.settings.cloudUpdatedAt || content(cancelled) !== content(known)) {
          throw new Error('Cancelling cloud overwrite changed real local or remote data');
        }
        await review();
        const changedAgain = cloneData(known);
        const ownCourse = changedAgain.courses.find((item: Course): boolean => item.name === marker);
        if (!ownCourse) { throw new Error('Real remote setup lost its owned course'); }
        ownCourse.remark += ' · changed after the user opened the summary'; ownCourse.updatedAt = Date.now();
        const previousVersion = known.settings.cloudUpdatedAt;
        await ui.driver.delayMs(1100);
        await writeOtherDevice(changedAgain);
        if (known.settings.cloudUpdatedAt === previousVersion) { throw new Error('Actual server did not advance its version for the genuine second update'); }
        await ui.tap(ON.text('确认覆盖'), 'confirm a summary made stale by the actual second client');
        await waitStatus('云端课表已被其他设备更新（409）');
        const protectedRemote = await cloud.restore(session);
        if (await read() !== raw || protectedRemote.settings.cloudUpdatedAt !== known.settings.cloudUpdatedAt || content(protectedRemote) !== content(known)) {
          throw new Error('A stale confirmation overwrote real newer remote data or changed the local version');
        }
        await review();
        await ui.tap(ON.text('确认覆盖'), 'explicitly confirm the newly reviewed actual server version');
        await waitStatus('已按确认的版本用本地课表覆盖云端');
        const uploaded = await cloud.restore(session); known = uploaded;
        const local = SnapshotCodec.decode(await read());
        if (content(uploaded) !== content(baseline) || local.settings.cloudUpdatedAt !== uploaded.settings.cloudUpdatedAt ||
          uploaded.courses.some((item: Course): boolean => item.name === marker)) { throw new Error('Confirmed overwrite did not preserve the full local backup and matching actual server version'); }
        local.settings.cloudUpdatedAt = baseline.settings.cloudUpdatedAt;
        if (JSON.stringify(local) !== JSON.stringify(baseline)) { throw new Error('Confirmed cloud overwrite changed local course/settings content'); }
        if (await ui.driver.findComponent(ON.text('使用本地覆盖云端'))) { throw new Error('Successful overwrite retained a stale conflict action'); }
        await delegator.print('[E2E_CLOUD_CONFLICT] genuineOtherClientWrites=2 automaticAndManual409=true reviewCancelUnchanged=true realNewerVersionRejected=true explicitReviewedVersionSucceeded=true completeActualCloudReadback=true');
      } catch (error) { errors.push(error as Error); }
      finally {
        try {
          if (await ui.driver.findComponent(ON.text('使用本地覆盖云端？'))) { await ui.driver.pressBack(); }
          if (session && original && known) {
            await writeOtherDevice(original);
            const restored = await cloud.restore(session);
            if (content(restored) !== content(original) || restored.courses.some((item: Course): boolean => item.name === marker)) { throw new Error('Actual original remote backup content was not fully restored'); }
          }
        } catch (error) { errors.push(error as Error); }
        try {
          if ((await SessionVault.read()).token) { await actions.logout(); }
          await actions.home();
          if (await read() !== raw || JSON.stringify(await SessionVault.read()) !== JSON.stringify(vault)) { throw new Error('Conflict E2E did not restore the exact original local raw/Vault'); }
          await delegator.print('[E2E_CLOUD_CONFLICT_RESTORED] exactLocalRawAndVault=true actualOriginalRemoteBusinessRestored=true onlyOwnedRemoteMarkerRemoved=true');
        } catch (error) { errors.push(error as Error); }
      }
      if (errors.length) { throw new Error(errors.map((error: Error): string => error.message).join('; ')); }
      await delegator.print(`E2E_CLOUD_CONFLICT_VERIFIED ${ui.run}`);
    });
  });
}
