/** 晚风课表独立服务；凭据、公开配置和分享链接均按此地址隔离。 */
export class AppEnvironment {
  static readonly API_BASE: string = 'https://apitimetable.yuncampus.cn/';
  /** 登录页协议入口；两页由官网构建发布在 timetable.yuncampus.cn 的同源静态目录下。 */
  static readonly USER_AGREEMENT_URL: string = 'https://timetable.yuncampus.cn/link/yhxy.html';
  static readonly PRIVACY_POLICY_URL: string = 'https://timetable.yuncampus.cn/link/yszc.html';
  /**
   * 第三方通道的编译期开关，只在服务端没有下发 integrations 能力位时兜底。
   * 后台配置能力位后以服务端为准，改这里不再影响已发布版本。
   */
  static readonly SMS_CONFIGURED: boolean = true;
  static readonly UNI_VERIFY_CONFIGURED: boolean = false;
  static readonly CAMPUS_AUTH_SUPPORTED: boolean = true;
  static readonly MAIL_CONFIGURED: boolean = false;
}
