export interface IcsRecord {
  uid: string;
  title: string;
  location: string;
  description: string;
  start: number;
  end: number;
}
export declare function writeCalendar(records: IcsRecord[], stamp: number): string;
export declare function readCalendar(text: string): IcsRecord[];
