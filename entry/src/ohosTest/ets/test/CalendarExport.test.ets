import { common } from '@kit.AbilityKit';
import { abilityDelegatorRegistry, MatchPattern, ON } from '@kit.TestKit';
import { preferences } from '@kit.ArkData';
import { fileIo, picker } from '@kit.CoreFileKit';
import { util, url } from '@kit.ArkTS';
import { describe, it } from '@ohos/hypium';
import { AppData, currentWeek, dateText, weekDates } from '../../../main/ets/model/Models';
import { SnapshotCodec } from '../../../main/ets/services/SnapshotCodec';
import { SessionVault } from '../../../main/ets/services/SessionVault';
import { courseOccurrences, CourseOccurrence } from '../../../main/ets/services/ReminderService';
import { readCalendar, IcsRecord } from '../../../main/ets/services/IcsBridge';
import { LocalOnlyUi } from './LocalOnlyUi';
import { NativeSaveUi } from './NativeSaveUi';
import { calendarManager } from '@kit.CalendarKit';

class CalendarFileSelection {
  uris: string[] = [];
  failure: Error | null = null;
}

export class CalendarUi {
  readonly ui: LocalOnlyUi;
  readonly context: common.UIAbilityContext;
  readonly raw: string;
  readonly data: AppData;
  readonly session: string;
  constructor(ui: LocalOnlyUi, context: common.UIAbilityContext, raw: string, session: string) {
    this.ui = ui; this.context = context; this.raw = raw; this.data = SnapshotCodec.decode(raw); this.session = session;
  }

  static async open(): Promise<CalendarUi> {
    const ui = new LocalOnlyUi(); await ui.launch(); const context = (await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility()).context;
    const prefs = await preferences.getPreferences(context, { name: 'yunshu_time_native' }); const raw = await prefs.get('data', '') as string;
    const flow = new CalendarUi(ui, context, raw, JSON.stringify(await SessionVault.read()));
    if (flow.data.settings.autoSyncEnabled || !flow.data.settings.startDate) { throw new Error('Real calendar acceptance requires the saved dated baseline and automatic backup disabled'); }
    return flow;
  }

  expected(week: number): CourseOccurrence[] {
    const today = dateText(new Date()); const dates = week ? weekDates(this.data.settings, week).map((date: Date): string => dateText(date)) : [];
    return courseOccurrences(this.data).filter((item: CourseOccurrence): boolean => {
      const date = dateText(new Date(item.startTime)); return date >= today && (!week || dates.includes(date));
    });
  }

  async unchanged(): Promise<void> {
    const prefs = await preferences.getPreferences(this.context, { name: 'yunshu_time_native' });
    if (await prefs.get('data', '') !== this.raw || JSON.stringify(await SessionVault.read()) !== this.session) { throw new Error('Calendar browsing/export changed complete Preferences or Vault'); }
  }

  async home(): Promise<void> {
    if (await this.ui.driver.findComponent(ON.id('page-title').text('导入与分享'))) {
      await this.ui.tap(ON.type('Button').text('‹ 返回'), 'normal transfer header return');
      await this.ui.required(ON.id('tab-0'), 'main navigation after normal transfer return');
    }
    await this.ui.tab(0);
  }

  async week(week: number): Promise<void> {
    await this.home(); await this.ui.tap(ON.id('week-picker'), 'normal calendar export viewed-week selection');
    await this.ui.seek(ON.id(`week-choice-${week}`), 'exact semester week'); await this.ui.tap(ON.id(`week-choice-${week}`), 'select actual viewed week');
    await this.ui.required(ON.id('week-picker').text(`第 ${week} 周  ﹀`), 'actual viewed week selected before calendar export');
  }

  async menu(): Promise<void> {
    await this.home(); await this.ui.tab(3); await this.ui.tap(ON.text('导入、备份与分享'), 'actual calendar transfer entry');
    await this.ui.tap(ON.text('导出到系统日历'), 'actual product calendar range menu');
    await this.ui.required(ON.text('导出课程日历'), 'native calendar range sheet');
  }

  async choice(week: number, kind: string, confirm: boolean): Promise<void> {
    await this.menu(); const label = week ? `查看的第 ${week} 周` : '整个学期';
    const action = kind === 'native' ? `同步${label}到系统日历` : `${kind === 'share' ? '分享' : '保存'}${label}的 ICS 文件`;
    await this.ui.tap(ON.text(action), 'choose exact native calendar scope and destination');
    const expected = this.expected(week);
    if (!expected.length) {
      await this.ui.required(ON.id('status-message').text(`${label}没有今天及以后的课程，未创建日历或文件`), 'empty calendar scope rejected before native file/calendar creation'); return;
    }
    const title = kind === 'native' ? '同步到系统日历？' : kind === 'share' ? '分享 ICS 日历文件？' : '保存 ICS 日历文件？';
    await this.ui.required(ON.text(title), 'real count confirmation before calendar side effects');
    await this.ui.required(ON.text(`${label}，共 ${expected.length} 条课程。`, MatchPattern.STARTS_WITH), 'confirmation count matches actual saved course occurrences');
    await this.ui.tap(ON.text(confirm ? kind === 'native' ? '同步' : kind === 'share' ? '打开分享' : '保存 ICS' : '取消'), 'normal calendar confirmation choice');
    if (!confirm) { await this.unchanged(); }
  }

  async readFile(filename: string): Promise<string> {
    const options = new picker.DocumentSelectOptions(); options.maxSelectNumber = 1;
    options.fileSuffixFilters = ['ICS 日历|.ics']; options.selectMode = picker.DocumentSelectMode.FILE;
    const selection = new CalendarFileSelection();
    const pending = new picker.DocumentViewPicker(this.context).select(options).then((uris: string[]): void => { selection.uris = uris; }, (error: Error): void => { selection.failure = error; });
    for (const label of ['浏览', '我的手机', 'Documents']) { await this.ui.tap(ON.type('Text').text(label), 'real document browser ' + label); }
    await this.ui.tap(ON.type('Text').text(filename), 'select only the exact genuinely saved ICS filename');
    await pending;
    if (selection.failure) { throw selection.failure; }
    if (selection.uris.length !== 1 || decodeURIComponent(new url.URL(selection.uris[0]).pathname).split('/').pop() !== filename) { throw new Error('Native document picker did not authorize the exact saved calendar file'); }
    const file = await fileIo.open(selection.uris[0], fileIo.OpenMode.READ_ONLY);
    try {
      const size = (await fileIo.stat(file.fd)).size;
      if (size <= 0 || size > 4000000) { throw new Error('The actual saved ICS is empty or oversized'); }
      const bytes = new Uint8Array(size); let offset = 0;
      while (offset < size) {
        const part = new ArrayBuffer(size - offset); const count = await fileIo.read(file.fd, part);
        if (count <= 0) { throw new Error('Actual selected ICS file was not read completely'); }
        bytes.set(new Uint8Array(part, 0, count), offset); offset += count;
      }
      return util.TextDecoder.create('utf-8', { fatal: true }).decodeToString(bytes);
    } finally { await fileIo.close(file); }
  }

  verifyFile(text: string, week: number): IcsRecord[] {
    const actual = readCalendar(text); const expected = this.expected(week); const ids: string[] = [];
    if (actual.length !== expected.length) { throw new Error('Real calendar file does not retain every selected saved occurrence'); }
    for (const item of expected) {
      const uid = `yunshu-time-course-v1:${item.course.id}:${item.startTime}`;
      const matching = actual.filter((record: IcsRecord): boolean => record.uid === uid);
      if (matching.length !== 1) { throw new Error('Real ICS lost or duplicated a stable course/time UID'); }
      const record = matching[0]; ids.push(record.uid);
      if (record.start !== item.startTime || record.end !== item.endTime || record.title !== item.course.name || record.location !== item.course.location ||
        !record.description.includes(item.course.remark) || (item.course.teacher && !record.description.includes(item.course.teacher))) {
        throw new Error('Actual mature-library calendar roundtrip changed time, Unicode text, location, teacher or complete remarks');
      }
    }
    if (new Set(ids).size !== actual.length) { throw new Error('Actual ICS contains duplicate events'); }
    return actual;
  }
}

export default function calendarExportTest(): void {
  describe('YunshuCalendarShare', (): void => {
    it('real_calendar_file_share_panel_and_normal_cancel_keep_exact_source_available_without_delivery_claim', 0, async (): Promise<void> => {
      const flow = await CalendarUi.open(); const ui = flow.ui; const originalWeek = currentWeek(flow.data.settings);
      const selected = Math.min(originalWeek + 1, flow.data.settings.maxWeek); const before = await fileIo.listFile(flow.context.cacheDir);
      const started = Date.now(); const errors: Error[] = []; let owned: string[] = []; let panelPending = false;
      try {
        if (!flow.expected(selected).length) { throw new Error('Calendar sharing acceptance needs actual future courses in the selected week'); }
        await flow.week(selected); await flow.choice(selected, 'share', false); await flow.unchanged();
        panelPending = true;
        await flow.choice(selected, 'share', true);
        await ui.dismissed(ON.text('分享 ICS 日历文件？'), 'normal application confirmation closes before actual system share');
        const sourceDeadline = Date.now() + 15000;
        while (!owned.length && Date.now() < sourceDeadline) {
          const names = await fileIo.listFile(flow.context.cacheDir);
          owned = names.filter((name: string): boolean => {
            const match = /^yunshu-calendar-(\d{13})-[A-Za-z0-9-]+\.ics$/.exec(name);
            return !before.includes(name) && !!match && Number(match[1]) >= started;
          });
          if (!owned.length) { await ui.driver.delayMs(100); }
        }
        if (owned.length !== 1) { throw new Error('Actual calendar sharing did not create exactly one attributable source file'); }
        // UiTest exposes the extension's actual controls, rather than the
        // UIExtensionSurface wrapper reported by the app's own inspector.
        const preview = `课程日历 · 查看的第 ${selected} 周 · ${flow.expected(selected).length} 条`;
        await ui.required(ON.text('分享'), 'actual system share sheet title');
        await ui.required(ON.text(preview), 'actual system calendar file preview with exact scope and count');
        await ui.required(ON.text('另存为'), 'actual system file share action, observed without invoking it');
        const path = `${flow.context.cacheDir}/${owned[0]}`;
        const size = (await fileIo.stat(path)).size;
        if (size <= 0 || size > 4000000) { throw new Error('Actual calendar share source is empty or oversized'); }
        const records = flow.verifyFile(await fileIo.readText(path), selected);
        const frame = `${flow.context.filesDir}/e2e-${ui.run}-calendar-share.png`;
        if (!await ui.driver.screenCap(frame)) { throw new Error('Actual calendar-file share panel frame capture failed'); }
        await ui.driver.pressBack();
        panelPending = false;
        await ui.dismissed(ON.text(preview), 'normal Back closes the actual system share preview');
        if (!await ui.driver.waitForIdle(500, 5000)) { throw new Error('Actual system share closing animation did not settle'); }
        await ui.required(ON.id('status-message').text('日历分享面板已打开，是否发出以系统结果为准'), 'share opening acknowledged without claiming a send');
        if (!await fileIo.access(path) || (await fileIo.stat(path)).size !== size) { throw new Error('Closing the share panel prematurely removed its actual source file'); }
        await flow.unchanged();
        await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_CALENDAR_SHARE] actualSystemTitlePreviewAndSaveAs=true actualCalendarRecords=${records.length} sourceRetainedAfterNormalBack=true noReceiverChosen=true noDeliveryClaim=true visualReviewRequired=true frame=${frame}`);
      } catch (error) { errors.push(error as Error); }
      finally {
        try {
          if (panelPending) { await ui.driver.pressBack(); panelPending = false; }
          await flow.week(originalWeek); await flow.unchanged();
          for (const name of owned) { await fileIo.unlink(`${flow.context.cacheDir}/${name}`); }
        } catch (error) { errors.push(error as Error); }
      }
      if (errors.length) { throw new Error(errors.map((error: Error): string => error.message).join('; ')); }
      await abilityDelegatorRegistry.getAbilityDelegator().print(`E2E_CALENDAR_SHARE_VERIFIED ${ui.run}`);
    });
  });
  describe('YunshuCalendarNative', (): void => {
    it('real_product_week_term_native_readback_dedup_scope_protection_and_original_calendar_restoration', 0, async (): Promise<void> => {
      const flow = await CalendarUi.open(); const ui = flow.ui; const manager = calendarManager.getCalendarManager(flow.context);
      const originalWeek = currentWeek(flow.data.settings); const selected = Math.min(originalWeek + 1, flow.data.settings.maxWeek);
      const locate = async (): Promise<calendarManager.Calendar | undefined> => (await manager.getAllCalendars()).find((calendar: calendarManager.Calendar): boolean => {
        const account = calendar.getAccount(); return account.name === 'com.yunshu.timetable.courses.v1' && account.type === calendarManager.CalendarType.LOCAL;
      });
      const originalCalendar = await locate(); const original = originalCalendar ? await originalCalendar.getEvents() : [];
      let calendar: calendarManager.Calendar | undefined = originalCalendar; let sentinel = -1;
      const expected = flow.expected(0); const expectedIds = expected.map((item: CourseOccurrence): string => `yunshu-time-course-v1:${item.course.id}:${item.startTime}`);
      const matches = (event: calendarManager.Event, uid: string): boolean => event.identifier === uid || !!event.description?.endsWith('\n' + uid);
      const owned = (event: calendarManager.Event): boolean => !!event.identifier?.startsWith('yunshu-time-course-v1:') && !!event.description?.endsWith('\n' + event.identifier);
      const termDates = [...weekDates(flow.data.settings, 1), ...weekDates(flow.data.settings, flow.data.settings.maxWeek)].map((date: Date): string => dateText(date));
      const stale = original.filter((event: calendarManager.Event): boolean => owned(event) && event.startTime > Date.now() &&
        dateText(new Date(event.startTime)) >= termDates[0] && dateText(new Date(event.startTime)) <= termDates[termDates.length - 1] &&
        !expectedIds.some((uid: string): boolean => matches(event, uid)));
      const cannotRetain = stale.filter((event: calendarManager.Event): boolean => {
        const candidates = expected.filter((item: CourseOccurrence): boolean => {
          const uid = event.identifier || ''; const desc = event.description || '';
          const expectedDescription = `晚风课表课程\n${item.course.teacher ? '教师：' + item.course.teacher + '\n' : ''}${item.course.remark}\n`;
          return event.type === calendarManager.EventType.NORMAL && !event.isAllDay && event.title === item.course.name &&
            event.startTime === item.startTime && event.endTime === item.endTime && (event.location?.location || '') === item.course.location &&
            !!uid && desc.substring(0, desc.length - uid.length) === expectedDescription;
        });
        const peers = original.filter((row: calendarManager.Event): boolean => !!row.identifier && owned(row) &&
          row.type === event.type && !!row.isAllDay === !!event.isAllDay && row.title === event.title && row.startTime === event.startTime &&
          row.endTime === event.endTime && (row.location?.location || '') === (event.location?.location || '') &&
          (row.description || '').substring(0, (row.description || '').length - (row.identifier || '').length) ===
          (event.description || '').substring(0, (event.description || '').length - (event.identifier || '').length));
        return candidates.length !== 1 || peers.length !== 1;
      });
      if (cannotRetain.length) {
        for (const event of stale) {
          const peers = flow.data.courses.filter((course): boolean => course.name === event.title);
          await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_CALENDAR_EXISTING] ${JSON.stringify({ id: event.id, identifier: event.identifier,
            safeTitle: event.title?.startsWith('E2E-') ? event.title : '<existing course title redacted>', start: event.startTime, end: event.endTime,
            currentCourseNameMatches: peers.length, exactCurrentOccurrenceMatches: expected.filter((item: CourseOccurrence): boolean => item.course.name === event.title && item.startTime === event.startTime && item.endTime === event.endTime).length })}`);
        }
        throw new Error('Existing dedicated calendar contains stale owned events; mutation acceptance stopped before deleting original native rows');
      }
      await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_CALENDAR_EXISTING_RENUMBERED] actualSameContentDifferentLocalIds=${stale.length} uniqueExactContentCanRetainNativeIds=true`);
      const verify = async (week: number): Promise<void> => {
        calendar = await locate(); if (!calendar) { throw new Error('Product did not create/reuse its real dedicated native calendar'); }
        const rows = await calendar.getEvents();
        for (const item of flow.expected(week)) {
          const uid = `yunshu-time-course-v1:${item.course.id}:${item.startTime}`; const found = rows.filter((row: calendarManager.Event): boolean => matches(row, uid));
          if (found.length !== 1 || found[0].identifier !== uid || found[0].title !== item.course.name || found[0].startTime !== item.startTime || found[0].endTime !== item.endTime ||
            found[0].location?.location !== item.course.location || !found[0].description?.includes(item.course.remark)) { throw new Error('Actual native calendar lost, duplicated or changed a real selected course event'); }
        }
        if (sentinel >= 0 && !rows.some((row: calendarManager.Event): boolean => row.id === sentinel && row.title === ui.name('UnownedCalendarControl') && row.identifier === ui.name('not-app-managed'))) {
          throw new Error('Calendar synchronization changed an unrelated real native event in the same dedicated account');
        }
        await flow.unchanged();
      };
      const errors: Error[] = [];
      try {
        if (!expected.length || !flow.expected(selected).length) { throw new Error('Native calendar acceptance requires actual courses in the chosen future week'); }
        await flow.week(selected); await flow.choice(selected, 'native', false); await flow.unchanged();
        await flow.choice(selected, 'native', true);
        await ui.required(ON.id('status-message').text('系统日历同步完成', MatchPattern.STARTS_WITH), 'real native provider write and readback acknowledged');
        await verify(selected);
        if (!calendar) { throw new Error('Native calendar unavailable after actual UI synchronization'); }
        const date = weekDates(flow.data.settings, selected)[0]; date.setHours(12, 0, 0, 0);
        sentinel = await calendar.addEvent({ type: calendarManager.EventType.NORMAL, title: ui.name('UnownedCalendarControl'),
          identifier: ui.name('not-app-managed'), startTime: date.getTime(), endTime: date.getTime() + 60000, description: 'Real SDK-created E2E control; no app ownership marker' });
        if (!Number.isInteger(sentinel) || sentinel < 0) { throw new Error('Native calendar did not create the real unrelated control event'); }
        await flow.choice(selected, 'native', true);
        await ui.required(ON.id('status-message').text(`系统日历同步完成（查看的第 ${selected} 周，${flow.expected(selected).length} 条课程，本次新增 0 条）`), 'actual repeated native week export adds no duplicates');
        await verify(selected);
        const weekRows = await calendar.getEvents();
        for (const before of original) {
          const dates = weekDates(flow.data.settings, selected).map((day: Date): string => dateText(day));
          if (!dates.includes(dateText(new Date(before.startTime))) && !weekRows.some((row: calendarManager.Event): boolean => row.id === before.id && JSON.stringify(row) === JSON.stringify(before))) {
            throw new Error('Single-week synchronization changed a real original event outside its range');
          }
        }
        await flow.choice(0, 'native', true);
        await ui.required(ON.id('status-message').text('系统日历同步完成（整个学期', MatchPattern.STARTS_WITH), 'actual whole-term native synchronization acknowledged');
        await verify(0);
        await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_CALENDAR_NATIVE] realWeekEvents=${flow.expected(selected).length} realTermEvents=${expected.length} repeatedWeekAddsZero=true unrelatedRealControlPreserved=true originalOutsideWeekPreserved=true`);
      } catch (error) { errors.push(error as Error); }
      finally {
        try {
          calendar = await locate();
          if (calendar) {
            const after = await calendar.getEvents();
            for (const row of after) {
              if (original.some((before: calendarManager.Event): boolean => before.id === row.id)) { continue; }
              if (row.id === undefined || (row.id !== sentinel && (!owned(row) || !expectedIds.some((uid: string): boolean => matches(row, uid))))) {
                throw new Error('Native cleanup found an unattributable new event; no unrelated row will be deleted');
              }
              await calendar.deleteEvent(row.id);
            }
            const remaining = await calendar.getEvents();
            for (const before of original) {
              const actual = remaining.find((row: calendarManager.Event): boolean => row.id === before.id);
              if (!actual) { throw new Error('An original native calendar row disappeared'); }
              if (JSON.stringify(actual) !== JSON.stringify(before)) { await calendar.updateEvent(before); }
            }
            const restored = await calendar.getEvents();
            if (restored.length !== original.length || original.some((before: calendarManager.Event): boolean => !restored.some((row: calendarManager.Event): boolean => row.id === before.id && JSON.stringify(row) === JSON.stringify(before)))) {
              throw new Error('Native calendar cleanup did not restore every original event and ID');
            }
            if (!originalCalendar) { await manager.deleteCalendar(calendar); }
          }
          await flow.week(originalWeek); await flow.unchanged();
          await abilityDelegatorRegistry.getAbilityDelegator().print('[E2E_CALENDAR_NATIVE_RESTORED] exactOriginalCalendarEventsAndIds=true onlyKnownNewNativeRowsRemoved=true exactPreferencesAndVault=true');
        } catch (error) { errors.push(error as Error); }
      }
      if (errors.length) { throw new Error(errors.map((error: Error): string => error.message).join('; ')); }
      await abilityDelegatorRegistry.getAbilityDelegator().print(`E2E_CALENDAR_NATIVE_VERIFIED ${ui.run}`);
    });
  });
  describe('YunshuCalendarFiles', (): void => {
    it('real_scope_count_cancel_native_ICS_save_and_independent_saved_file_readback', 0, async (): Promise<void> => {
      const flow = await CalendarUi.open(); const ui = flow.ui; const originalWeek = currentWeek(flow.data.settings);
      const selected = Math.min(flow.data.settings.maxWeek, originalWeek + 1); const errors: Error[] = [];
      try {
        if (!flow.expected(selected).length || flow.expected(0).length <= flow.expected(selected).length) { throw new Error('Calendar acceptance needs actual future courses in one selectable week and elsewhere'); }
        await flow.week(1);
        if (!flow.expected(1).length) { await flow.choice(1, 'file', true); await flow.unchanged(); }
        await flow.week(selected); await flow.choice(selected, 'file', false);
        await flow.choice(selected, 'file', true);
        await ui.required(ON.text('将文件保存至', MatchPattern.STARTS_WITH), 'actual native ICS save cancellation surface');
        await ui.driver.pressBack();
        await ui.required(ON.id('status-message').text('已取消保存 ICS 日历文件'), 'actual native file-picker cancellation acknowledged');
        await flow.unchanged();
        for (const week of [selected, 0]) {
          await flow.choice(week, 'file', true); const label = week ? `查看的第 ${week} 周` : '整个学期';
          const success = `ICS 日历文件已保存（${label}，${flow.expected(week).length} 条课程）`;
          const filename = await NativeSaveUi.save(ui, '晚风课表-', '.ics', success);
          const actual = flow.verifyFile(await flow.readFile(filename), week); await flow.unchanged();
          await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_CALENDAR_ICS] scopeWeek=${week} actualDecodedEvents=${actual.length} allStableUids=true exactEpochsAndCompleteUnicodeFields=true filename=${filename}`);
        }
      } catch (error) { errors.push(error as Error); }
      finally {
        try { await flow.week(originalWeek); await flow.unchanged(); }
        catch (error) { errors.push(error as Error); }
      }
      if (errors.length) { throw new Error(errors.map((error: Error): string => error.message).join('; ')); }
      await abilityDelegatorRegistry.getAbilityDelegator().print(`E2E_CALENDAR_FILES_VERIFIED ${ui.run}`);
    });
  });
}
