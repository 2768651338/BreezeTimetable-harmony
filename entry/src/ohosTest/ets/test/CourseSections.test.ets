import { abilityDelegatorRegistry, MatchPattern, ON } from '@kit.TestKit';
import { preferences } from '@kit.ArkData';
import { describe, it } from '@ohos/hypium';
import { AppData, Course, ScheduleTemplate } from '../../../main/ets/model/Models';
import { SnapshotCodec } from '../../../main/ets/services/SnapshotCodec';
import { SessionVault } from '../../../main/ets/services/SessionVault';
import { HomeViewPreference } from '../../../main/ets/services/HomeViewPreference';
import { LocalOnlyUi } from './LocalOnlyUi';

class SectionBlockEvidence {
  id: number = 0;
  start: number = 0;
  end: number = 0;
}

function blockEvidence(course: Course): SectionBlockEvidence {
  const result = new SectionBlockEvidence(); result.id = course.id; result.start = course.startSection; result.end = course.endSection;
  return result;
}

async function openBlock(ui: LocalOnlyUi, course: Course): Promise<void> {
  await ui.tap(ON.id(`course-card-${course.id}`), `open actual course block ${course.startSection}-${course.endSection}`);
  if (await ui.driver.waitForComponent(ON.text('该时段共 ', MatchPattern.STARTS_WITH), 1000)) {
    await ui.tap(ON.text(`${course.name} · 第${course.startSection}–${course.endSection}节`, MatchPattern.STARTS_WITH),
      'choose exact course block');
  }
  await ui.required(ON.id('course-detail-panel'), 'actual course block details panel');
  await ui.value(ON.id('course-detail-title'), course.name, 'actual block details title');
  const sectionText = course.startSection === course.endSection ?
    `第${course.startSection}节` : `第${course.startSection}-${course.endSection}节`;
  await ui.valueContaining(ON.id('course-detail-time'), sectionText, 'actual block details exact section');
  await ui.tap(ON.id('course-detail-edit'), 'edit from actual course block details');
  await ui.required(ON.id('course-save'), 'actual block editor');
  await ui.value(ON.id('course-input-name'), course.name, 'actual block identity');
}

async function closeDraft(ui: LocalOnlyUi): Promise<void> {
  if (await ui.driver.findComponent(ON.text('课程时间重叠'))) {
    await ui.tap(ON.text('继续编辑'), 'close overlap confirmation without saving');
    await ui.dismissed(ON.text('课程时间重叠'), 'overlap confirmation closed');
  }
  if (await ui.driver.findComponent(ON.id('course-save'))) {
    await ui.tap(ON.type('Button').text('取消'), 'cancel through the actual course editor');
    await ui.required(ON.text('放弃本次编辑？'), 'actual course draft discard confirmation');
    await ui.tap(ON.text('放弃'), 'discard only this unfinished course draft');
    await ui.dismissed(ON.id('course-save'), 'actual editor closed after discard');
    await ui.driver.waitForIdle(500, 5000);
  }
  if (await ui.driver.findComponent(ON.id('course-detail-close'))) {
    await ui.tap(ON.id('course-detail-close'), 'close actual course details');
    await ui.dismissed(ON.id('course-detail-panel'), 'actual course details closed');
  }
  await ui.required(ON.id('add-course'), 'normal timetable after course draft');
}

function assertBlocks(data: AppData, baseline: AppData, name: string, ranges: number[][]): Course[] {
  const owned = data.courses.filter((course: Course): boolean => course.name === name)
    .sort((a: Course, b: Course): number => a.startSection - b.startSection || a.id - b.id);
  if (owned.length !== ranges.length || new Set(owned.map((course: Course): number => course.id)).size !== owned.length) {
    throw new Error('Actual saved course blocks are missing, duplicated, or have duplicate IDs');
  }
  owned.forEach((course: Course, index: number): void => {
    if (course.startSection !== ranges[index][0] || course.endSection !== ranges[index][1] ||
      course.location !== 'E2E-Section-Room' || course.teacher !== 'E2E-Section-Teacher' || course.remark !== '保留每个不连续课程块的信息' ||
      course.weeks.length !== baseline.settings.maxWeek || course.updatedAt <= 0) {
      throw new Error(`Actual saved block differs from the selected sections or shared fields: ${course.startSection}-${course.endSection}`);
    }
  });
  const unowned = SnapshotCodec.decode(JSON.stringify(data));
  unowned.courses = unowned.courses.filter((course: Course): boolean => course.name !== name);
  if (JSON.stringify(unowned) !== JSON.stringify(baseline)) { throw new Error('Saving section blocks changed unrelated business data'); }
  return owned;
}

export default function courseSectionsTest(): void {
  describe('YunshuCourseSectionsRecovery', (): void => {
    it('delete_explicitly_identified_owned_run_through_product_ui_and_preserve_unrelated_data', 0, async (): Promise<void> => {
      const owner = abilityDelegatorRegistry.getArguments().parameters['-s cleanupRun'];
      if (!owner || !/^[A-Za-z0-9-]{1,24}$/.test(owner)) {
        throw new Error('Recovery requires an explicitly authorized cleanupRun');
      }
      const ui = new LocalOnlyUi();
      if (await ui.driver.findComponent(ON.id('course-save'))) { await closeDraft(ui); }
      if (await ui.driver.findComponent(ON.id('course-detail-close'))) {
        await ui.tap(ON.id('course-detail-close'), 'close existing course details before owned recovery');
        await ui.dismissed(ON.id('course-detail-panel'), 'existing course details closed');
      }
      await ui.launch();
      const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const context = (await delegator.getCurrentTopAbility()).context;
      const read = async (): Promise<string> => {
        const prefs = await preferences.getPreferences(context, { name: 'yunshu_time_native' });
        return await prefs.get('data', '') as string;
      };
      const baseline = SnapshotCodec.decode(await read());
      if (baseline.settings.autoSyncEnabled) { throw new Error('Owned recovery requires automatic backup disabled'); }
      const name = `E2E-${owner}-Sections`;
      const owned = baseline.courses.filter((course: Course): boolean => course.name === name)
        .sort((left: Course, right: Course): number => right.startSection - left.startSection || right.id - left.id);
      if (owned.some((course: Course): boolean => course.location !== 'E2E-Section-Room' ||
        course.teacher !== 'E2E-Section-Teacher' || course.remark !== '保留每个不连续课程块的信息')) {
        throw new Error('Owned course identity does not match the actual section-test records');
      }
      const expected = SnapshotCodec.decode(await read());
      expected.courses = expected.courses.filter((course: Course): boolean => course.name !== name);
      const vault = JSON.stringify(await SessionVault.read());
      const mode = await HomeViewPreference.read(context);
      await ui.tab(0); await ui.tap(ON.id('home-view-class'), 'actual class view for explicitly owned recovery');
      for (const course of owned) {
        await openBlock(ui, course);
        await ui.tap(ON.id('course-delete'), 'delete explicitly identified owned recovery block');
        await ui.required(ON.text('删除课程？'), 'actual recovery delete confirmation');
        await ui.tap(ON.text('删除'), 'confirm only this owned course deletion');
        await ui.dismissed(ON.id('course-save'), 'owned recovery editor closed');
        await ui.required(ON.id('add-course'), 'owned recovery returned to actual home');
        await ui.driver.waitForIdle(500, 5000);
      }
      const actual = SnapshotCodec.decode(await read());
      if (JSON.stringify(actual) !== JSON.stringify(expected)) { throw new Error('Recovery changed unrelated saved business data'); }
      if (JSON.stringify(await SessionVault.read()) !== vault) { throw new Error('Recovery changed the account vault'); }
      await ui.tap(ON.id(`home-view-${mode}`), 'restore the home mode observed before owned recovery');
      if (await HomeViewPreference.read(context) !== mode) { throw new Error('Recovery did not restore its original home mode'); }
      await delegator.print(`[E2E_SECTION_RECOVERY] owner=${owner} removed=${owned.length} remaining=0 courses=${actual.courses.length} unrelatedDataUnchanged=true vaultUnchanged=true`);
      await delegator.print(`E2E_SECTION_RECOVERY_VERIFIED ${ui.run}`);
    });
  });
  describe('YunshuCourseSections', (): void => {
    it('native_discontinuous_selection_empty_guard_atomic_split_overlap_cancel_edit_and_full_restore', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi(); await ui.launch();
      const delegator = abilityDelegatorRegistry.getAbilityDelegator();
      const context = (await delegator.getCurrentTopAbility()).context;
      const read = async (): Promise<string> => {
        const prefs = await preferences.getPreferences(context, { name: 'yunshu_time_native' });
        return await prefs.get('data', '') as string;
      };
      const retained = SnapshotCodec.decode(await read()).courses
        .filter((course: Course): boolean => /^E2E-[A-Za-z0-9-]+-Sections$/.test(course.name))
        .sort((left: Course, right: Course): number => left.id - right.id);
      if (retained.length) { throw new Error('Existing section test records require explicit owner-reviewed recovery'); }
      const raw = await read(); if (!raw) { throw new Error('Section E2E requires actual persisted baseline'); }
      const baseline = SnapshotCodec.decode(raw); const session = await SessionVault.read(); const name = ui.name('Sections');
      const originalMode = await HomeViewPreference.read(context);
      const active = baseline.templates.find((template: ScheduleTemplate): boolean => template.id === baseline.settings.activeScheduleId);
      if (!active || active.times.length < 6 || baseline.settings.autoSyncEnabled || baseline.settings.reminderEnabled ||
        baseline.courses.some((course: Course): boolean => course.name === name)) {
        throw new Error('Section E2E requires six actual sections, disabled automatic side effects, and a fresh RunId');
      }
      const errors: Error[] = [];
      try {
        await ui.tab(0); await ui.tap(ON.id('home-view-class'), 'open class view'); await ui.manualAddCourse();
        await ui.fill(ui.courseName(), name, 'actual multi-section course name');
        await ui.fill(ui.courseLocation(), 'E2E-Section-Room', 'shared room');
        await ui.fill(ON.id('course-input-teacher'), 'E2E-Section-Teacher', 'shared teacher');
        await ui.fill(ON.id('course-input-remark'), '保留每个不连续课程块的信息', 'shared remark');
        await ui.tap(ON.type('Button').text('周日', MatchPattern.STARTS_WITH), 'Sunday course column');
        await ui.tap(ON.id('course-sections-clear'), 'empty actual native section selection');
        await ui.tap(ON.id('course-save'), 'reject zero selected sections');
        await ui.value(ON.id('course-error'), '至少选择一个上课节次', 'visible empty-section validation');
        if (await read() !== raw) { throw new Error('Empty section validation wrote business data'); }
        for (const section of [1, 3, 4, 6]) { await ui.tap(ON.id(`course-section-${section}`), `select native section ${section}`); }
        await ui.value(ON.id('course-section-count'), '逐节选择 · 已选 4 节', 'actual selected-section count');
        await ui.saveCourse();
        const created = assertBlocks(SnapshotCodec.decode(await read()), baseline, name, [[1, 1], [3, 4], [6, 6]]);
        if (new Set(created.map((course: Course): number => course.updatedAt)).size !== 1) { throw new Error('One section submission did not share its save timestamp'); }
        await delegator.print(`[E2E_SECTION_CREATED] ${JSON.stringify(created.map(blockEvidence))}`);
        await openBlock(ui, created[1]);
        await ui.value(ON.id('course-section-count'), '逐节选择 · 已选 2 节', 'editing opens only the chosen block');
        await ui.tap(ON.id('course-sections-clear'), 'replace this block selection');
        for (const section of [3, 5, 6]) { await ui.tap(ON.id(`course-section-${section}`), `edit native section ${section}`); }
        const beforeConfirmation = await read();
        await ui.tap(ON.id('course-save'), 'actual overlap with the separately saved sixth-section block');
        await ui.required(ON.text('课程时间重叠'), 'real conflict confirmation');
        await ui.tap(ON.text('继续编辑'), 'cancel complete batch save');
        await ui.dismissed(ON.text('课程时间重叠'), 'canceled batch conflict dialog');
        await ui.value(ON.id('course-section-count'), '逐节选择 · 已选 3 节', 'canceled batch retains all selected sections');
        if (await read() !== beforeConfirmation) { throw new Error('Canceling the batch conflict changed persisted data'); }
        await ui.saveCourse();
        const edited = assertBlocks(SnapshotCodec.decode(await read()), baseline, name, [[1, 1], [3, 3], [5, 6], [6, 6]]);
        if (edited[1].id !== created[1].id || edited[0].id !== created[0].id || edited[3].id !== created[2].id) {
          throw new Error('Batch editing replaced a sibling block or lost the original record ID');
        }
        await delegator.print(`[E2E_SECTION_EDITED] ${JSON.stringify(edited.map(blockEvidence))}`);
        await ui.tab(3); await ui.tab(0); await openBlock(ui, edited[2]);
        await ui.value(ON.id('course-section-count'), '逐节选择 · 已选 2 节', 'actual saved split survives page remount');
        await closeDraft(ui);
      } catch (error) { errors.push(error as Error); }
      finally {
        try {
          if (!await ui.driver.findComponent(ON.id('course-save')) && !await ui.driver.findComponent(ON.id('course-detail-panel'))) {
            await ui.launch();
            await ui.tab(0); await ui.tap(ON.id('home-view-class'), 'open class view for owned cleanup');
          }
          await closeDraft(ui); await ui.tab(0);
          const owned = SnapshotCodec.decode(await read()).courses.filter((course: Course): boolean => course.name === name)
            .sort((left: Course, right: Course): number => right.startSection - left.startSection || right.id - left.id);
          for (const course of owned) {
            await openBlock(ui, course); await ui.tap(ON.id('course-delete'), 'delete only the actual owned block');
            await ui.required(ON.text('删除课程？'), 'real owned-block delete dialog'); await ui.tap(ON.text('删除'), 'confirm this owned-block deletion');
            await ui.required(ON.id('add-course'), 'owned-block deletion acknowledged');
            await ui.driver.waitForIdle(500, 5000); await ui.tab(3); await ui.tab(0);
          }
          await ui.tab(0);
          await ui.tap(ON.id(`home-view-${originalMode}`), 'restore original home view');
          if (await HomeViewPreference.read(context) !== originalMode) { throw new Error('Original home mode was not restored'); }
          if (await read() !== raw || JSON.stringify(await SessionVault.read()) !== JSON.stringify(session)) {
            throw new Error('Section E2E did not restore exact full Preferences and Vault');
          }
          await delegator.print('[E2E_SECTION_RESTORED] exactPreferences=true exactVault=true');
        } catch (error) { errors.push(error as Error); }
      }
      if (errors.length) { throw new Error(errors.map((error: Error): string => error.message).join('; ')); }
      await delegator.print(`E2E_COURSE_SECTIONS_VERIFIED ${ui.run}`);
    });
  });
}
