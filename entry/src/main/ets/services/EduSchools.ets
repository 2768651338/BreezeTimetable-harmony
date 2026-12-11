export class EduSchool {
  id: string;
  name: string;
  entryUrl: string;
  domain: string;
  subdomains: boolean;
  guide: string;
  timetableUrl: string;

  constructor(id: string, name: string, entryUrl: string, domain: string, subdomains: boolean, guide: string,
    timetableUrl: string = '') {
    this.id = id;
    this.name = name;
    this.entryUrl = entryUrl;
    this.domain = domain;
    this.subdomains = subdomains;
    this.guide = guide;
    this.timetableUrl = timetableUrl;
  }

  allowsHost(host: string): boolean {
    return host === this.domain || (this.subdomains && host.endsWith(`.${this.domain}`));
  }
}

export const EDU_SCHOOLS: EduSchool[] = [
  new EduSchool('gxstnu', '广西科技师范学院', 'https://jw.gxstnu.edu.cn/jsxsd/', 'jw.gxstnu.edu.cn', false,
    '登录后打开「培养服务 → 我的课表 → 学期理论课表」，再点击「直达课表页」。',
    'https://jw.gxstnu.edu.cn/jsxsd/xskb/xskb_list.do'),
  new EduSchool('guat', '桂林航天工业学院', 'https://i.guat.edu.cn/service/sso?appId=378063446501220352', 'guat.edu.cn', true,
    '通过学校扫码或手机号登录，校外按提示使用 WebVPN；进入「教学安排 → 个人课表」，选择学期并切换「二维表」后解析。')
];
