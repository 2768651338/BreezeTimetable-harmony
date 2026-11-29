import { Exam, SectionTime, dateText, localDate, validTime } from '../model/Models';

export function examSection(exam: Exam, times: SectionTime[]): number {
  if (!validTime(exam.startTime)) { return 1; }
  const time = times.find((section: SectionTime): boolean =>
    validTime(section.start) && validTime(section.end) && section.start <= exam.startTime && exam.startTime < section.end);
  return time ? time.index : 1;
}

export function upcomingExamCount(exams: Exam[], now: number): number {
  const today = new Date(now); const through = new Date(now); through.setDate(through.getDate() + 30);
  const first = dateText(today); const last = dateText(through);
  return exams.filter((exam: Exam): boolean => {
    try { localDate(exam.examDate); } catch (_) { return false; }
    return exam.examDate >= first && exam.examDate <= last;
  }).length;
}
