import { abilityDelegatorRegistry, MatchPattern, ON } from '@kit.TestKit';
import { beforeAll, describe, it } from '@ohos/hypium';
import { preferences } from '@kit.ArkData';
import { Course, Exam, ScheduleTemplate } from '../../../main/ets/model/Models';
import { SnapshotCodec } from '../../../main/ets/services/SnapshotCodec';
import { LocalOnlyUi } from './LocalOnlyUi';

export default function localOnlyTest(): void {
  describe('YunshuLocalOnlyRecovery', (): void => {
    it('remove_only_retained_restart_records_from_the_explicit_failed_run', 0, async (): Promise<void> => {
      const ui = new LocalOnlyUi();
      await ui.launch();
      const ability = await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility();
      const store = await preferences.getPreferences(ability.context, { name: 'yunshu_time_native' });
      const before = SnapshotCodec.decode(await store.get('data', '') as string);
      if (before.settings.autoSyncEnabled || before.settings.reminderEnabled) { throw new Error('Local recovery requires cloud auto backup and reminders disabled'); }
      const course = ui.name('RestartCourse');
      const exam = ui.name('RestartExam');
      const anchorExam = ui.name('RestartAnchorExam');
      const schedule = ui.name('RestartSchedule');
      const courses = before.courses.filter((item: Course): boolean => item.name === course);
      const exams = before.exams.filter((item: Exam): boolean => item.courseName === exam || item.courseName === anchorExam);
      const templates = before.templates.filter((item: ScheduleTemplate): boolean => item.name === schedule);
      if (courses.length > 1 || exams.length > 2 || templates.length > 1 ||
        exams.filter((item: Exam): boolean => item.courseName === exam).length > 1 ||
        exams.filter((item: Exam): boolean => item.courseName === anchorExam).length > 1 ||
        courses.length + exams.length + templates.length === 0) {
        throw new Error('Recovery requires unambiguous retained records for this explicit failed RunId');
      }
      if (templates.some((item: ScheduleTemplate): boolean => item.id === before.settings.activeScheduleId) ||
        exams.some((item: Exam): boolean => item.source !== 'local')) { throw new Error('Recovery will not delete an active template or an imported exam'); }
      if (templates.length) { await ui.tab(3); await ui.deleteTemplate(schedule); }
      for (const retained of exams) { await ui.tab(1); await ui.deleteExam(retained.courseName); }
      if (courses.length) { await ui.tab(0); await ui.deleteCourse(course); }
      const expected = SnapshotCodec.decode(JSON.stringify(before));
      expected.courses = expected.courses.filter((item: Course): boolean => !courses.some((owned: Course): boolean => owned.id === item.id));
      expected.exams = expected.exams.filter((item: Exam): boolean => !exams.some((owned: Exam): boolean => owned.id === item.id));
      expected.templates = expected.templates.filter((item: ScheduleTemplate): boolean => !templates.some((owned: ScheduleTemplate): boolean => owned.id === item.id));
      const after = SnapshotCodec.decode(await store.get('data', '') as string);
      if (JSON.stringify(after) !== JSON.stringify(expected)) { throw new Error('Local recovery changed other business data'); }
      await abilityDelegatorRegistry.getAbilityDelegator().print(`E2E_LOCAL_RECOVERY_VERIFIED ${ui.run}`);
    });
  });

  describe('YunshuLocalOnlyCore', (): void => {
    let ui: LocalOnlyUi;
    beforeAll(async (): Promise<void> => {
      ui = new LocalOnlyUi();
      await ui.launch();
    });

    it('course_CRUD_empty_name_zero_weeks_and_delete_confirmation', 0, async (): Promise<void> => {
      const name = ui.name('Course');
      const edited = ui.name('EditedCourse');
      const longRemark = 'E2E 长备注用于验证课程详情滚动与完整文本展示。'.repeat(8);
      await ui.tab(0);
      await ui.tap(ON.id('add-course'), 'new course');
      await ui.fill(ui.courseName(), '', 'empty course name');
      await ui.tap(ON.id('course-save'), 'reject empty course name');
      await ui.value(ON.id('course-error'), '课程名称须为 1–200 字', 'name validation');
      await ui.fill(ui.courseName(), name, 'valid E2E course name');
      await ui.tap(ON.id('course-weeks-clear'), 'clear all weeks');
      await ui.tap(ON.id('course-save'), 'reject zero teaching weeks');
      await ui.value(ON.id('course-error'), '至少选择一个有效教学周', 'zero-week validation');
      await ui.tap(ON.id('course-week-1'), 'select exactly week one');
      await ui.tap(ON.type('Button').text('全选'), 'all weeks for current timetable visibility');
      await ui.tap(ON.type('Button').text('周日', MatchPattern.STARTS_WITH), 'Sunday');
      await ui.saveCourse();
      await ui.tap(ui.courseCard(name), 'open saved course read-only details');
      await ui.value(ON.id('course-detail-title'), name, 'course details exact title');
      await ui.required(ON.id('course-detail-edit'), 'course details explicit edit action');
      await ui.tap(ON.id('course-detail-close'), 'close course details without editing');
      await ui.dismissed(ON.id('course-detail-panel'), 'course details fully dismissed');
      await ui.required(ON.id('add-course'), 'timetable after read-only course details');
      await ui.openCourse(name);
      await ui.fill(ui.courseName(), edited, 'edit course name');
      await ui.fill(ui.courseLocation(), 'E2E-Room', 'edit course location');
      await ui.fill(ui.courseRemark(), longRemark, 'edit long course remark');
      await ui.saveCourse();
      await ui.absent(ui.courseCard(name), 'old course name');
      await ui.tap(ui.courseCard(edited), 'open long-remark course details');
      await ui.value(ON.id('course-detail-title'), edited, 'long-remark details exact title');
      const detailScroll = await ui.required(ON.type('Scroll').scrollable(true).inWindow('com.yunshu.timetable'), 'course details vertical scroll');
      await detailScroll.scrollToBottom(4000);
      await ui.required(ON.id('course-detail-remark'), 'long course remark after scrolling to bottom');
      await ui.value(ON.id('course-detail-remark'), longRemark, 'complete long course remark remains visible after scrolling');
      await ui.tap(ON.id('course-detail-close'), 'close long-remark details without editing');
      await ui.dismissed(ON.id('course-detail-panel'), 'long-remark details fully dismissed');
      await ui.required(ON.id('add-course'), 'timetable after long-remark details');
      await ui.openCourse(edited);
      await ui.value(ui.courseLocation(), 'E2E-Room', 'saved course location');
      await ui.tap(ON.id('course-delete'), 'request course deletion');
      await ui.required(ON.text('删除课程？'), 'real delete dialog');
      await ui.tap(ON.type('Text').text('取消'), 'cancel deletion using the actual AlertDialog action');
      await ui.dismissed(ON.text('删除课程？'), 'canceled course delete dialog');
      await ui.value(ui.courseName(), edited, 'course retained after cancel');
      await ui.tap(ON.id('course-delete'), 'request deletion again');
      await ui.required(ON.text('删除课程？'), 'second real delete dialog');
      await ui.required(ON.text('删除'), 'second delete action is visible');
      await ui.tap(ON.text('删除'), 'confirm deletion');
      await ui.required(ON.id('add-course'), 'course deletion completed');
      await ui.absent(ui.courseCard(edited), 'deleted course');
    });

    it('exam_CRUD_invalid_date_time_and_delete_confirmation', 0, async (): Promise<void> => {
      const name = ui.name('Exam');
      const edited = ui.name('EditedExam');
      await ui.tab(1);
      await ui.tap(ON.id('exam-add'), 'new local exam');
      await ui.examField('name', name);
      await ui.examField('date', '2027-02-30');
      await ui.examField('start', '09:00');
      await ui.examField('end', '10:00');
      await ui.tap(ON.id('exam-save'), 'reject nonexistent date');
      await ui.value(ON.id('exam-error'), '日期不存在', 'invalid date validation');
      await ui.value(ON.id('exam-input-name'), name, 'invalid form preserves name');
      await ui.examField('date', ui.examDate());
      await ui.examField('end', '08:00');
      await ui.tap(ON.id('exam-save'), 'reject end before start');
      await ui.value(ON.id('exam-error'), '考试结束时间必须晚于开始时间', 'exam time validation');
      await ui.examField('end', '10:00');
      await ui.saveExam(name);
      await ui.examAction(name, 'edit');
      await ui.value(ON.id('exam-input-name'), name, 'opened exact saved exam');
      await ui.examField('name', edited);
      await ui.examField('room', 'E2E-ExamRoom');
      await ui.saveExam(edited);
      await ui.absent(ON.text(name), 'old exam name');
      await ui.examAction(edited, 'edit');
      await ui.value(ON.id('exam-input-room'), 'E2E-ExamRoom', 'saved exam room');
      await ui.tap(ON.id('exam-editor-cancel'), 'close unchanged exam form');
      await ui.examAction(edited, 'delete');
      await ui.tap(ON.id('exam-delete-cancel'), 'retain exam');
      await ui.seek(ON.text(edited), 'exam retained after cancel');
      await ui.deleteExam(edited);
    });

    it('settings_discard_cancel_discard_confirm_save_and_remount', 0, async (): Promise<void> => {
      const canceled = ui.name('CanceledSchedule');
      const saved = ui.name('SavedSchedule');
      await ui.tab(3);
      await ui.addTemplate(canceled);
      await ui.tap(ON.id('settings-discard'), 'request settings discard');
      await ui.tap(ON.id('settings-discard-cancel'), 'continue editing settings');
      await ui.value(ON.id('settings-template-name'), canceled, 'draft retained after discard cancel');
      await ui.tap(ON.id('settings-discard'), 'request settings discard again');
      await ui.tap(ON.id('settings-discard-confirm'), 'confirm discard');
      await ui.absent(ON.type('Button').text(canceled), 'discarded template');
      await ui.tab(0);
      await ui.tab(3);
      await ui.absent(ON.type('Button').text(canceled), 'discard survives panel remount');
      await ui.addTemplate(saved);
      await ui.saveSettings();
      await ui.seek(ON.type('Button').text(saved), 'saved template after remount');
      await ui.deleteTemplate(saved);
    });

    it('prepare_real_UI_records_for_process_restart', 0, async (): Promise<void> => {
      await ui.createCourse(ui.name('RestartCourse'));
      await ui.createExam(ui.name('RestartAnchorExam'));
      await ui.createExam(ui.name('RestartExam'));
      await ui.tab(3);
      await ui.addTemplate(ui.name('RestartSchedule'));
      await ui.saveSettings();
      await ui.seek(ON.type('Button').text(ui.name('RestartSchedule')), 'persisted inactive template');
      await ui.tab(0);
      await abilityDelegatorRegistry.getAbilityDelegator().print(`E2E_CORE_READY ${ui.run}`);
    });
  });

  // A separate aa test invocation after host-side aa force-stop and aa start.
  // Killing this bundle inside a test would also kill Hypium and lose results.
  describe('YunshuLocalOnlyRestart', (): void => {
    let ui: LocalOnlyUi;
    beforeAll(async (): Promise<void> => {
      ui = new LocalOnlyUi();
      await ui.launch();
    });

    it('verify_restart_persistence_and_remove_only_this_run_records', 0, async (): Promise<void> => {
      const course = ui.name('RestartCourse');
      const exam = ui.name('RestartExam');
      const anchorExam = ui.name('RestartAnchorExam');
      const schedule = ui.name('RestartSchedule');
      await ui.tab(0);
      await ui.seek(ui.courseCard(course), 'course survived process restart');
      await ui.tab(1);
      await ui.seek(ON.text(exam), 'exam survived process restart');
      await ui.seek(ON.text(anchorExam), 'second exam survived process restart');
      await ui.tab(3);
      await ui.seek(ON.type('Button').text(schedule), 'settings survived process restart');
      // Do all persistence assertions before starting cleanup.
      await ui.deleteTemplate(schedule);
      await ui.tab(1);
      await ui.deleteExam(exam);
      await ui.seek(ON.text(anchorExam), 'deleting one exam preserves the other native card');
      await ui.deleteExam(anchorExam);
      await ui.tab(0);
      await ui.deleteCourse(course);
      await abilityDelegatorRegistry.getAbilityDelegator().print(`E2E_RESTART_VERIFIED ${ui.run}`);
    });
  });
}
