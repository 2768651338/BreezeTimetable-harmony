import ICAL from 'ical.js';

// Keep the JavaScript library behind a typed ArkTS boundary. ICAL.js owns all
// iCalendar parsing, escaping, line folding and serialization.
export function writeCalendar(records, stamp) {
  const calendar = new ICAL.Component('vcalendar');
  calendar.updatePropertyWithValue('version', '2.0');
  calendar.updatePropertyWithValue('prodid', '-//YunfengTimetable//HarmonyOS//CN');
  calendar.updatePropertyWithValue('calscale', 'GREGORIAN');
  for (const record of records) {
    const event = new ICAL.Event(new ICAL.Component('vevent'));
    event.uid = record.uid;
    event.summary = record.title;
    event.location = record.location;
    event.description = record.description;
    event.startDate = ICAL.Time.fromJSDate(new Date(record.start), true);
    event.endDate = ICAL.Time.fromJSDate(new Date(record.end), true);
    event.component.updatePropertyWithValue('dtstamp', ICAL.Time.fromJSDate(new Date(stamp), true));
    calendar.addSubcomponent(event.component);
  }
  return calendar.toString() + '\r\n';
}

export function readCalendar(text) {
  const calendar = new ICAL.Component(ICAL.parse(text));
  return calendar.getAllSubcomponents('vevent').map((component) => {
    const event = new ICAL.Event(component);
    return {
      uid: event.uid, title: event.summary, location: event.location || '',
      description: event.description || '', start: event.startDate.toJSDate().getTime(),
      end: event.endDate.toJSDate().getTime()
    };
  });
}
