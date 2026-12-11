import { http } from '@kit.NetworkKit';
import { url, util } from '@kit.ArkTS';
import { AppData, AuthSession, Course, Exam, PartnerRelation, currentWeek, localDate } from '../model/Models';
import { SnapshotCodec, SnapshotJson } from './SnapshotCodec';
import { AppStore } from './AppStore';
import { AiCourseCodec } from './AiCourseCodec';
import { ShareCode } from './ShareCode';
import { EduCourseCodec } from './EduCourseCodec';
import { AppEnvironment } from './AppEnvironment';

/** 第三方集成能力位：后台关掉某个通道时客户端要同步隐藏入口，只暴露开关与限额。 */
export class AppIntegrations {
  /** 服务端下发过 integrations 段；为 false 时客户端按编译期常量回退。 */
  managed: boolean = false;
  sms: boolean = false;
  smsResendSeconds: number = 60;
  smsCodeLength: number = 6;
  uniVerify: boolean = false;
  campus: boolean = false;
  mail: boolean = false;
  mailResendSeconds: number = 60;
  mailCodeLength: number = 6;

  /** 未接入后台能力位时的编译期默认值；接入后以服务端下发为准。 */
  static compileTimeFallback(): AppIntegrations {
    const result = new AppIntegrations();
    result.sms = AppEnvironment.SMS_CONFIGURED;
    result.uniVerify = AppEnvironment.UNI_VERIFY_CONFIGURED;
    result.campus = AppEnvironment.CAMPUS_AUTH_SUPPORTED;
    result.mail = AppEnvironment.MAIL_CONFIGURED;
    return result;
  }
}

export class AppLink {
  name: string = '';
  url: string = '';
}

export class AppConfig {
  name: string = '晚风课表';
  description: string = '晚风课表帮助你管理课程与考试，支持教务导入、课表分享、云端备份与恢复。';
  website: string = 'https://www.yuncampus.cn/';
  logo: string = '';
  mail: string = '';
  links: AppLink[] = [];
  partners: AppLink[] = [];
  notices: string[] = [];
  integrations: AppIntegrations = new AppIntegrations();

  static canonicalBrand(value: string): string {
    return value.split('云枢课表').join('晚风课表');
  }

  static httpUrl(value: string): string {
    if (!value.trim() || value.length > 4096 || /[\x00-\x1f\x7f]/.test(value)) { return ''; }
    try {
      const address = new url.URL(value.trim());
      return ['http:', 'https:'].includes(address.protocol) && address.hostname && !address.username && !address.password ? address.toString() : '';
    } catch (_) { return ''; }
  }

  static mailAddress(value: string): string {
    const address = value.trim();
    return address.length <= 320 && /^[^\s@<>?]+@[^\s@<>?]+\.[^\s@<>?]+$/.test(address) ? address : '';
  }

  static fromCache(value: Object): AppConfig {
    const source = SnapshotJson.object(value, '公开应用配置');
    const result = new AppConfig();
    result.name = AppConfig.canonicalBrand(SnapshotJson.text(source, 'name').trim());
    result.description = AppConfig.canonicalBrand(SnapshotJson.text(source, 'description').trim());
    result.website = AppConfig.httpUrl(SnapshotJson.text(source, 'website'));
    if (!result.name || result.name.length > 200 || /[\x00-\x1f\x7f]/.test(result.name) ||
      !result.description || result.description.length > 20000 || !result.website) { throw new Error('公开应用配置无效'); }
    result.logo = AppConfig.httpUrl(SnapshotJson.text(source, 'logo'));
    result.mail = AppConfig.mailAddress(SnapshotJson.text(source, 'mail'));
    result.links = AppConfig.linkArray(source['links'], 20);
    result.partners = AppConfig.linkArray(source['partners'], 30);
    result.integrations = AppConfig.integrationsFrom(source['integrations']);
    result.notices = SnapshotJson.array(source['notices'], '应用声明').slice(0, 4).map((item: Object): string => {
      if (typeof item !== 'string' || (item as string).length > 2000) { throw new Error('应用声明无效'); }
      return (item as string).trim();
    }).filter((item: string): boolean => !!item);
    return result;
  }

  static linkArray(value: Object | undefined, limit: number): AppLink[] {
    return SnapshotJson.array(value, '应用链接').slice(0, limit).map((item: Object): AppLink => {
      const source = SnapshotJson.object(item, '应用链接');
      const result = new AppLink(); result.name = SnapshotJson.text(source, 'name').trim();
      if (!result.name || result.name.length > 200 || /[\x00-\x1f\x7f]/.test(result.name)) { throw new Error('应用链接名称无效'); }
      result.url = AppConfig.httpUrl(SnapshotJson.text(source, 'url'));
      return result;
    });
  }

  /**
   * 解析服务端 integrations 能力位。缺省时 managed 保持 false，
   * 客户端据此回退到编译期常量，老服务端不会把入口全部关掉。
   */
  static integrationsFrom(value: Object | undefined): AppIntegrations {
    const result = new AppIntegrations();
    if (!value || typeof value !== 'object' || Array.isArray(value)) { return result; }
    const source = value as Record<string, Object>;
    result.managed = true;
    const limit = (raw: Object, fallback: number, min: number, max: number): number => {
      const parsed = typeof raw === 'string' ? Number(raw) : (typeof raw === 'number' ? raw as number : NaN);
      return Number.isFinite(parsed) && parsed >= min && parsed <= max ? Math.floor(parsed) : fallback;
    };
    const block = (key: string): Record<string, Object> => {
      const item = source[key];
      return item && typeof item === 'object' && !Array.isArray(item) ? item as Record<string, Object> : {} as Record<string, Object>;
    };
    const on = (item: Record<string, Object>, key: string = 'enabled'): boolean => ['1', 'true'].includes(String(item[key]));
    const sms = block('sms');
    result.sms = on(sms);
    result.smsResendSeconds = limit(sms['resendSeconds'], 60, 10, 600);
    result.smsCodeLength = limit(sms['codeLength'], 6, 4, 8);
    result.uniVerify = on(block('uniVerify'));
    result.campus = on(block('campus'));
    const mail = block('mail');
    result.mail = on(mail);
    result.mailResendSeconds = limit(mail['resendSeconds'], 60, 10, 600);
    result.mailCodeLength = limit(mail['codeLength'], 6, 4, 8);
    return result;
  }
}

export class CloudError extends Error {
  code: number;
  cloudUpdatedAt: number;
  constructor(message: string, code: number = 0, cloudUpdatedAt: number = 0) {
    super(message);
    this.code = code;
    this.cloudUpdatedAt = cloudUpdatedAt;
  }
}

export class EduAiPendingError extends CloudError {
  readonly jobId: string;
  constructor(message: string, jobId: string) {
    super(message);
    this.jobId = jobId;
  }
}

class CloudTransportError extends CloudError {}

/** 邮箱绑定状态；enabled 反映后台是否开启了邮件发信通道。 */
export class EmailBinding {
  enabled: boolean = false;
  bound: boolean = false;
  verified: boolean = false;
  email: string = '';
}

export class EduAiInfo {
  enabled: boolean = false;
  maxInputBytes: number = 256 * 1024;
  maxParts: number = 7;
  disabledSchoolIds: string[] = [];
}

/** AI 解析结果：课程 + 服务端提示（未注明星期节次的安排等）。 */
export class EduAiParsed {
  data: AppData;
  notices: string[];

  constructor(data: AppData, notices: string[]) {
    this.data = data;
    this.notices = notices;
  }
}

/** Stateless transport. The caller checks the captured account again before applying results. */
export interface OwnedShare {
  code: string;
  expiresAt: number;
}

export class CloudService {
  private readonly base: string = AppEnvironment.API_BASE;

  async login(name: string, password: string): Promise<AuthSession> {
    const submittedName = name.trim();
    if (!submittedName || !password) { throw new Error('请输入用户名和密码'); }
    const params: Record<string, Object> = { 'name': submittedName, 'password': password, 'app': 'timetable' };
    const fields: Record<string, string> = { 'params': JSON.stringify(params) };
    return this.loginSession(await this.request('typechoUsers/userLogin', fields), submittedName);
  }

  async sendSmsCode(phone: string): Promise<void> {
    const fields: Record<string, string> = { 'phone': this.phone(phone) };
    await this.request('sms/sendCode', fields);
  }

  async loginWithSms(phone: string, code: string): Promise<AuthSession> {
    if (!/^[0-9]{6}$/.test(code)) { throw new Error('请输入六位短信验证码'); }
    const fields: Record<string, string> = { 'phone': this.phone(phone), 'code': code, 'app': 'timetable' };
    return this.loginSession(await this.request('typechoUsers/phoneLogin', fields), '晚风账号');
  }

  /**
   * 邮箱验证码登录 / 注册（兜底入口）。
   *
   * 与 sendEmailCode/bindEmail（登录后绑定邮箱）是两条链路：这两个方法不带会话，
   * 邮箱没注册过时服务端会在同一个事务里建号并直接下发 token。
   */
  async sendLoginEmailCode(email: string): Promise<number> {
    const fields: Record<string, string> = { 'email': this.emailAddress(email) };
    const body = await this.request('typechoUsers/email/code', fields);
    const data = SnapshotJson.object(body['data'], '邮箱验证码响应');
    const seconds = SnapshotJson.has(data, 'resendSeconds') ?
      this.apiInteger(data['resendSeconds'], '重发间隔', 10) : 60;
    return Math.min(seconds, 600);
  }

  async loginWithEmailCode(email: string, code: string): Promise<AuthSession> {
    const trimmed = code.trim();
    if (!/^[0-9]{4,8}$/.test(trimmed)) { throw new Error('请输入邮箱验证码'); }
    const fields: Record<string, string> = { 'email': this.emailAddress(email), 'code': trimmed };
    return this.loginSession(await this.request('typechoUsers/emailLogin', fields), '晚风账号');
  }

  async backup(data: AppData, session: AuthSession, expectedVersion?: number): Promise<number> {
    const token = this.sessionToken(session);
    const params = SnapshotCodec.encode(data);
    const version = SnapshotJson.integer(expectedVersion === undefined ? data.settings.cloudUpdatedAt : expectedVersion,
      '云端版本', expectedVersion === undefined ? 0 : 1, Number.MAX_SAFE_INTEGER);
    const fields: Record<string, string> = { 'params': params, 'baseUpdatedAt': version.toString() };
    const body = await this.request('timetable/sync', fields, token);
    const updated = this.updatedAt(body);
    if (updated <= 0) { throw new CloudError('备份响应缺少有效云端版本，请先恢复云端课表确认状态'); }
    return updated;
  }

  async logout(session: AuthSession, allDevices: boolean = false): Promise<void> {
    if (!session.token) {
      if (allDevices) { throw new Error('请重新登录后再退出全部设备'); }
      return;
    }
    const path = allDevices ? 'typechoUsers/signOutAll' : 'typechoUsers/signOut';
    try { await this.request(path, { 'token': session.token }, session.token); }
    catch (error) {
      if (allDevices || !(error instanceof CloudError) || (error as CloudError).code !== 401) { throw error as Error; }
    }
  }

  async exportAccount(session: AuthSession): Promise<string> {
    this.checkCapturedSession(session);
    const body = await this.request('account/export', undefined, this.sessionToken(session));
    this.checkCapturedSession(session);
    return JSON.stringify(SnapshotJson.object(body['data'], '账号数据'));
  }

  async backupHistory(session: AuthSession): Promise<number[]> {
    const body = await this.request('timetable/history', undefined, this.sessionToken(session));
    this.checkCapturedSession(session);
    return SnapshotJson.array(body['data'], '历史备份').map((item: Object): number => {
      const row = SnapshotJson.object(item, '历史备份');
      return SnapshotJson.number(row, 'updated', 0, 1, 9999999999);
    });
  }

  async restore(session: AuthSession, version?: number): Promise<AppData> {
    const path = version === undefined ? 'timetable/get' : `timetable/get?version=${version}`;
    const body = await this.request(path, undefined, this.sessionToken(session));
    this.checkCapturedSession(session);
    const result = SnapshotCodec.decode(this.snapshotText(body, '云端暂无课表备份'));
    const updated = this.updatedAt(body);
    if (updated <= 0) { throw new CloudError('云端备份缺少有效版本，不能安全恢复并继续同步'); }
    if (version !== undefined && version !== updated) { throw new CloudError('云端返回的备份版本已变化，请重新选择'); }
    result.settings.cloudUpdatedAt = updated;
    return result;
  }

  async classmatesCount(courseName: string, sectionLabel: string, teacher: string, session: AuthSession): Promise<string> {
    const token = this.sessionToken(session);
    this.checkCapturedSession(session);
    const name = courseName.trim();
    if (!name || name.length > 200) { throw new CloudError('课程名称须为 1–200 字'); }
    // Match Android CourseInfoSheet: 第1节 or 第1-2节, with an ASCII hyphen.
    if (!/^第[1-9]\d*(?:-[1-9]\d*)?节$/.test(sectionLabel)) { throw new CloudError('课程节次标签无效'); }
    const path = `timetable/classmates?courseName=${encodeURIComponent(name)}&sectionLabel=${encodeURIComponent(sectionLabel)}&teacher=${encodeURIComponent(teacher.trim())}`;
    const body = await this.request(path, undefined, token);
    this.checkCapturedSession(session);
    const data = SnapshotJson.object(body['data'], '共同上课人数响应');
    const countText = SnapshotJson.text(data, 'countText').trim();
    const count = this.apiInteger(data['count'], '共同上课人数');
    if (!SnapshotJson.has(data, 'fuzzy')) {
      if (count < 0 || countText.length > 100 || /[\x00-\x1f\x7f]/.test(countText) || (count > 0 && !countText)) {
        throw new CloudError('共同上课人数响应无效，请稍后重试');
      }
      return countText;
    }
    const fuzzy = SnapshotJson.flag(data, 'fuzzy', false);
    // Require the actual server's privacy contract. Never turn a missing label
    // or the masked count=0 into a fabricated exact count on the client.
    if (!SnapshotJson.has(data, 'fuzzy') || (fuzzy ? count !== 0 || countText !== '少于3人' : count < 3 || countText !== `${count}位同学`)) {
      throw new CloudError('共同上课人数响应未包含有效的隐私保护结果，请稍后重试');
    }
    return countText;
  }

  /** 邮箱绑定状态：服务端 mail 通道未开启时 enabled 为 false。 */
  async fetchEmailBinding(session: AuthSession): Promise<EmailBinding> {
    const token = this.sessionToken(session);
    const body = await this.request('account/email', undefined, token);
    this.checkCapturedSession(session);
    const data = SnapshotJson.object(body['data'], '邮箱绑定状态');
    const result = new EmailBinding();
    result.enabled = SnapshotJson.has(data, 'mailEnabled') ? this.apiBoolean(data['mailEnabled'], '邮箱通道状态') : false;
    result.bound = SnapshotJson.has(data, 'bound') ? this.apiBoolean(data['bound'], '邮箱绑定状态') : false;
    result.verified = SnapshotJson.has(data, 'verified') ? this.apiBoolean(data['verified'], '邮箱验证状态') : false;
    result.email = SnapshotJson.text(data, 'email').trim();
    return result;
  }

  /** 发送邮箱验证码；返回服务端要求的下次可重发秒数。 */
  async sendEmailCode(session: AuthSession, email: string): Promise<number> {
    const token = this.sessionToken(session);
    const address = this.emailAddress(email);
    const fields: Record<string, string> = { 'email': address };
    const body = await this.request('account/email/code', fields, token);
    this.checkCapturedSession(session);
    const data = SnapshotJson.object(body['data'], '邮箱验证码响应');
    const seconds = SnapshotJson.has(data, 'resendSeconds') ?
      this.apiInteger(data['resendSeconds'], '重发间隔', 10) : 60;
    return Math.min(seconds, 600);
  }

  async bindEmail(session: AuthSession, email: string, code: string): Promise<void> {
    const token = this.sessionToken(session);
    const address = this.emailAddress(email);
    const trimmed = code.trim();
    if (!/^[0-9]{4,8}$/.test(trimmed)) { throw new Error('请输入邮箱验证码'); }
    const fields: Record<string, string> = { 'email': address, 'code': trimmed };
    await this.request('account/email/bind', fields, token);
    this.checkCapturedSession(session);
  }

  async unbindEmail(session: AuthSession): Promise<void> {
    const token = this.sessionToken(session);
    await this.request('account/email/unbind', undefined, token);
    this.checkCapturedSession(session);
  }

  /** 邮箱地址在客户端先归一，服务端仍会二次校验。 */
  private emailAddress(value: string): string {
    const address = value.trim().toLowerCase();
    if (address.length < 6 || address.length > 320 || !/^[^\s@<>]+@[^\s@<>]+\.[^\s@<>]+$/.test(address)) {
      throw new Error('请输入有效邮箱地址');
    }
    return address;
  }

  async fetchPartnerRelation(session: AuthSession): Promise<PartnerRelation | undefined> {
    const token = this.sessionToken(session);
    const body = await this.request('userRelation/myRelation', undefined, token);
    this.checkCapturedSession(session);
    if (!SnapshotJson.has(body, 'data') || body['data'] === null || body['data'] === undefined) { return undefined; }
    const data = SnapshotJson.object(body['data'], '伙伴关系响应');
    const hasRelation = SnapshotJson.has(data, 'hasRelation') ?
      this.apiBoolean(data['hasRelation'], '伙伴关系状态') : false;
    if (!hasRelation) { return undefined; }
    const rawRelation = SnapshotJson.object(data['relation'], '伙伴关系');
    const result = new PartnerRelation();
    result.hasRelation = true;
    result.partnerUid = SnapshotJson.has(rawRelation, 'partnerUid') ?
      this.apiInteger(rawRelation['partnerUid'], '伙伴用户编号') : 0;
    result.relationType = SnapshotJson.text(rawRelation, 'relationType').trim();
    result.customLabel = SnapshotJson.text(rawRelation, 'customLabel').trim();
    if (result.relationType.length > 40 || result.customLabel.length > 60 ||
      /[\x00-\x1f\x7f]/.test(result.relationType + result.customLabel)) {
      throw new CloudError('伙伴关系资料格式无效');
    }
    if (SnapshotJson.has(rawRelation, 'shareConfig')) {
      const share = SnapshotJson.object(rawRelation['shareConfig'], '伙伴共享设置');
      if (SnapshotJson.has(share, 'timetable')) {
        result.shareTimetable = this.apiBoolean(share['timetable'], '伙伴课表共享状态');
      }
    }
    return result;
  }

  async createShare(data: AppData, hideRemarks: boolean, week: number = currentWeek(data.settings), onlyCurrentWeek: boolean = false): Promise<string> {
    const session = AppStore.shared().auth();
    const token = this.sessionToken(session);
    const fields: Record<string, string> = { 'params': SnapshotCodec.share(data, week, onlyCurrentWeek, hideRemarks) };
    if (token) { fields['format'] = 'long'; }
    const body = await this.request('timetable/shareCode', fields, token);
    this.checkCapturedSession(session);
    const value = SnapshotJson.object(body['data'], '分享响应');
    const code = SnapshotJson.text(value, 'shareCode').trim().toUpperCase();
    if (!/^(?:[A-Z0-9]{6}|[A-F0-9]{32})$/.test(code)) { throw new CloudError('服务器返回的分享口令无效'); }
    return code;
  }

  async listShares(session: AuthSession): Promise<OwnedShare[]> {
    const body = await this.request('timetable/shares', undefined, this.sessionToken(session));
    this.checkCapturedSession(session);
    const data = SnapshotJson.object(body['data'], '分享列表');
    return SnapshotJson.array(data['rows'], '分享列表').map((entry: Object): OwnedShare => {
      const row = SnapshotJson.object(entry, '分享记录');
      return { code: ShareCode.validate(SnapshotJson.text(row, 'code')), expiresAt: Number(row['expires_at']) };
    });
  }

  async revokeShare(code: string, session: AuthSession): Promise<void> {
    this.checkCapturedSession(session);
    const fields: Record<string, string> = { 'shareCode': ShareCode.validate(code) };
    await this.request('timetable/shares/revoke', fields, this.sessionToken(session));
    this.checkCapturedSession(session);
  }

  async importShare(code: string): Promise<AppData> {
    const normalized = ShareCode.validate(code);
    const session = AppStore.shared().auth();
    const token = this.sessionToken(session);
    const body = await this.request(`timetable/importCode?shareCode=${encodeURIComponent(normalized)}`, undefined, token);
    this.checkCapturedSession(session);
    const result = SnapshotCodec.decode(this.snapshotText(body, '口令无效或已过期'));
    result.settings.cloudUpdatedAt = 0;
    return result;
  }

  async parseEdu(html: string, schoolId: string, session: AuthSession): Promise<AppData> {
    const token = this.sessionToken(session);
    if (!html.trim()) { throw new Error('教务页面为空，请打开当前学期课表后重试'); }
    if (html.length > 2 * 1024 * 1024) { throw new Error('教务页面超过服务端 2 MB 字符上限，请仅提交当前学期课表页面'); }
    SnapshotJson.checkSize(html);
    if (!/^[A-Za-z0-9_-]{1,100}$/.test(schoolId)) { throw new Error('教务学校标识无效'); }
    const result = AppStore.shared().snapshot();
    const fields: Record<string, string> = { 'token': token, 'schoolId': schoolId, 'html': html };
    const body = await this.request('timetable/parseEdu', fields, token);
    const payload = SnapshotJson.object(body['data'], '教务解析结果');
    const entries = SnapshotJson.array(payload['courses'], '教务课程');
    return EduCourseCodec.courses(entries, result);
  }

  /** 服务端 AI 解析可能自纠重试并分片并发，超时必须高于普通接口。 */
  private static isAiParse(path: string, fields?: Record<string, string>): boolean {
    if (path === 'timetable/parseEduAi') { return true; }
    return path === 'gpt/aiSuggest' && !!fields && fields['scene'] === 'timetable';
  }

  /** 服务端 AI 能力探测：未配置时 enabled=false，客户端据此提前给出明确提示。 */
  async eduAiInfo(session: AuthSession): Promise<EduAiInfo> {
    const body = await this.request('timetable/eduAiInfo', undefined, this.sessionToken(session));
    const data = SnapshotJson.object(body['data'], 'AI 能力信息');
    return {
      enabled: SnapshotJson.flag(data, 'enabled', false),
      maxInputBytes: SnapshotJson.number(data, 'maxInputBytes', 256 * 1024, 32 * 1024, 1024 * 1024),
      maxParts: SnapshotJson.number(data, 'maxParts', 7, 1, 64),
      disabledSchoolIds: this.readDisabledSchoolIds(data)
    };
  }

  private readDisabledSchoolIds(data: Record<string, Object>): string[] {
    const ids = data['disabledSchoolIds'];
    return Array.isArray(ids) ? (ids as string[]).filter((id: string): boolean => typeof id === 'string') : [];
  }

  /**
   * AI 解析：本地学期周数与节数随请求下发，服务端据此整批校验，
   * 避免「解析成功但保存失败」。返回课程与需要用户注意的提示。
   */
  async parseEduAi(text: string, maxWeek: number, sectionCount: number, session: AuthSession,
    isCurrent: () => boolean, schoolId: string = '', requestId: string = ''): Promise<EduAiParsed> {
    const token = this.sessionToken(session);
    const capabilities = await this.request('timetable/eduAiInfo', undefined, token);
    this.checkCapturedSession(session);
    if (!isCurrent()) {
      throw new Error('导入已取消');
    }
    const capabilityData = SnapshotJson.object(capabilities['data'], 'AI 能力信息');
    if (this.readDisabledSchoolIds(capabilityData).includes(schoolId)) {
      throw new Error('该教务导入方式已停用，请返回选择其他导入方式');
    }
    const version = capabilityData['courseProtocolVersion'];
    if (version !== undefined && version !== 1) {
      throw new Error('当前应用不支持服务端的课表解析版本，请更新应用后重试');
    }
    AiCourseCodec.validateInput(text, SnapshotJson.number(capabilityData, 'maxInputBytes',
      AiCourseCodec.MAX_INPUT_BYTES, 32 * 1024, AiCourseCodec.MAX_INPUT_BYTES));
    const base = AppStore.shared().snapshot();
    const fields: Record<string, string> = {
      'token': token, 'content': text,
      'maxWeek': String(maxWeek), 'sectionCount': String(sectionCount), 'async': '1', 'courseProtocolVersion': '1',
      'requestId': requestId || util.generateRandomUUID()
    };
    const body = await this.request('timetable/parseEduAi', fields, token);
    this.checkCapturedSession(session);
    let payload = SnapshotJson.object(body['data'], 'AI 解析结果');
    const jobId = SnapshotJson.text(payload, 'jobId');
    if (jobId || SnapshotJson.text(payload, 'status') === 'processing') {
      if (!/^[0-9a-f-]{36}$/.test(jobId)) { throw new CloudError('AI 解析任务编号无效，请稍后重试'); }
      try {
        payload = await this.awaitEduAiResult(jobId, session, isCurrent);
      } catch (error) {
        if (error instanceof CloudError && (error as CloudError).message.indexOf('超时') >= 0) {
          throw new EduAiPendingError((error as Error).message, jobId);
        }
        throw error as Error;
      }
    }
    return this.decodeEduAiResult(payload, base);
  }

  async resumeEduAi(session: AuthSession, isCurrent: () => boolean): Promise<EduAiParsed> {
    const body = await this.request('timetable/eduAiCurrent', undefined, this.sessionToken(session));
    this.checkCapturedSession(session);
    if (!body['data']) { throw new CloudError('没有可找回的 AI 解析任务，或任务已过期'); }
    const current = SnapshotJson.object(body['data'], 'AI 解析任务');
    const jobId = SnapshotJson.text(current, 'jobId');
    if (!/^[0-9a-f-]{36}$/.test(jobId)) { throw new CloudError('AI 解析任务编号无效，请稍后重试'); }
    const status = SnapshotJson.text(current, 'status');
    const payload = await this.awaitEduAiResult(jobId, session, isCurrent, status === 'completed' || status === 'failed');
    return this.decodeEduAiResult(payload, AppStore.shared().snapshot());
  }

  async resumeEduAiJob(jobId: string, session: AuthSession, isCurrent: () => boolean): Promise<EduAiParsed> {
    if (!/^[0-9a-f-]{36}$/.test(jobId)) { throw new CloudError('AI 解析任务编号无效，请稍后重试'); }
    const payload = await this.awaitEduAiResult(jobId, session, isCurrent, true);
    return this.decodeEduAiResult(payload, AppStore.shared().snapshot());
  }

  private decodeEduAiResult(payload: Record<string, Object>, base: AppData): EduAiParsed {
    return new EduAiParsed(AiCourseCodec.courses(SnapshotJson.array(payload['courses'], 'AI 课程'), base),
      AiCourseCodec.notices(payload));
  }

  private async awaitEduAiResult(jobId: string, session: AuthSession,
    isCurrent: () => boolean, immediate: boolean = false): Promise<Record<string, Object>> {
    const deadline = Date.now() + 135000;
    const path = `timetable/eduAiResult?jobId=${encodeURIComponent(jobId)}`;
    let pollDelayMs = 2000;
    let skipDelay = immediate;
    while (Date.now() < deadline) {
      if (!skipDelay) {
        const delayMs = Math.min(pollDelayMs, deadline - Date.now());
        await new Promise<void>((resolve: () => void): void => { setTimeout(resolve, delayMs); });
      }
      skipDelay = false;
      if (!isCurrent()) { throw new CloudError('页面已切换，请在当前学期课表页重新解析'); }
      this.checkCapturedSession(session);
      if (Date.now() >= deadline) { break; }
      let body: Record<string, Object>;
      try {
        body = await this.request(path, undefined, session.token);
      } catch (error) {
        if (!(error instanceof CloudTransportError) || pollDelayMs === 8000) { throw error as Error; }
        pollDelayMs *= 2;
        continue;
      }
      pollDelayMs = 2000;
      this.checkCapturedSession(session);
      if (!isCurrent()) { throw new CloudError('页面已切换，请在当前学期课表页重新解析'); }
      const data = SnapshotJson.object(body['data'], 'AI 解析结果');
      const status = SnapshotJson.text(data, 'status');
      if (status === 'completed') { return data; }
      if (status !== 'processing') { throw new CloudError('AI 解析任务状态异常，请稍后重试'); }
    }
    throw new CloudError('等待 AI 解析结果超时，尚未导入课程。请稍后点「查看上次 AI 解析」继续查看。');
  }

  async partnerTimetable(session: AuthSession): Promise<AppData> {
    const token = this.sessionToken(session);
    const body = await this.request('userRelation/partnerTimetable', undefined, token);
    this.checkCapturedSession(session);
    const result = SnapshotCodec.decode(this.snapshotText(body, '对方暂无共享课表'));
    result.settings.cloudUpdatedAt = 0;
    return result;
  }

  async fetchExams(session: AuthSession): Promise<Exam[]> {
    const body = await this.request('exam/myExams', undefined, this.sessionToken(session));
    const data = SnapshotJson.object(body['data'], '教务考试响应');
    // Missing/malformed list must not become an empty success that clears saved exams.
    return SnapshotJson.array(data['list'], '教务考试列表').map((item: Object, index: number): Exam => {
      const entry = SnapshotJson.object(item, `第${index + 1}条考试`);
      const exam = new Exam();
      exam.id = index + 1;
      exam.source = 'edu';
      exam.courseName = SnapshotJson.text(entry, 'courseName');
      if (!exam.courseName.trim()) { throw new Error(`第${index + 1}条考试缺少课程名称，原有考试未更新`); }
      exam.examType = SnapshotJson.text(entry, 'examType');
      exam.examDate = SnapshotJson.text(entry, 'examDate');
      if (exam.examDate) { localDate(exam.examDate); }
      exam.startTime = SnapshotJson.text(entry, 'startTime');
      exam.endTime = SnapshotJson.text(entry, 'endTime');
      if (exam.startTime) { exam.startTime = SnapshotJson.time(exam.startTime); }
      if (exam.endTime) { exam.endTime = SnapshotJson.time(exam.endTime); }
      if (exam.startTime && exam.endTime && exam.endTime <= exam.startTime) { throw new Error('教务考试时间顺序无效，原有考试未更新'); }
      exam.room = SnapshotJson.text(entry, 'roomCampus') + SnapshotJson.text(entry, 'roomBuilding') + SnapshotJson.text(entry, 'roomName');
      exam.remark = SnapshotJson.text(entry, 'remark');
      return exam;
    });
  }

  async fetchAppConfig(): Promise<AppConfig> {
    // Public request intentionally has no session or authorization headers.
    const body = await this.request('system/app?key=ebBPeQnm');
    const data = SnapshotJson.object(body['data'], '应用配置');
    if (SnapshotJson.text(data, 'keyKey') !== 'ebBPeQnm') { throw new CloudError('应用配置身份不匹配'); }
    const result = new AppConfig();
    const name = AppConfig.canonicalBrand(SnapshotJson.text(data, 'name').trim());
    if (!name || name.length > 200 || /[\x00-\x1f\x7f]/.test(name)) { throw new CloudError('应用配置名称无效'); }
    result.name = name;
    result.description = AppConfig.canonicalBrand(SnapshotJson.text(data, 'description').trim() || `${name}帮助你管理课程与考试，支持教务导入、课表分享、云端备份与恢复。`);
    if (result.description.length > 20000) { throw new CloudError('应用配置描述过长'); }
    let website = SnapshotJson.text(data, 'website').trim();
    if (!website && ['1', 'true'].includes(String(data['aboutYunshuWebsiteShow']))) {
      website = SnapshotJson.text(data, 'aboutYunshuWebsite').trim();
    }
    if (website) {
      const parsed = new url.URL(website);
      if (!['http:', 'https:'].includes(parsed.protocol) || parsed.username || parsed.password || !parsed.hostname) {
        throw new CloudError('应用配置网站地址无效');
      }
      result.website = parsed.toString();
    }
    result.logo = AppConfig.httpUrl(SnapshotJson.text(data, 'logo'));
    result.mail = AppConfig.mailAddress(SnapshotJson.text(data, 'mail'));
    const shown = (key: string): boolean => ['1', 'true'].includes(String(data[key]));
    const nested = (key: string): Object | undefined => {
      const value = data[key];
      if (typeof value !== 'string') { return value; }
      if (!(value as string).trim() || (value as string).length > 100000) { return undefined; }
      try { return JSON.parse(value as string) as Object; } catch (_) { return undefined; }
    };
    const addLink = (name: string, address: string): void => {
      const target = AppConfig.httpUrl(address);
      if (!target || target === result.website || result.links.some((link: AppLink): boolean => link.url === target)) { return; }
      const link = new AppLink(); link.name = name; link.url = target; result.links.push(link);
    };
    if (shown('aboutYunshuWebsiteShow')) { addLink('云枢官网', SnapshotJson.text(data, 'aboutYunshuWebsite')); }
    if (shown('aboutSchoolWebsiteShow')) { addLink('学校官网', SnapshotJson.text(data, 'aboutSchoolWebsite')); }
    const social = nested('aboutSocialLinks');
    if (social && typeof social === 'object' && !Array.isArray(social)) {
      const entries = social as Record<string, Object>;
      const labels: Record<string, string> = { 'bilibili': '哔哩哔哩', 'douyin': '抖音', 'weibo': '微博', 'qq': 'QQ群' };
      Object.keys(entries).slice(0, 20).forEach((key: string): void => {
        const value = entries[key];
        if (!value || typeof value !== 'object' || Array.isArray(value)) { return; }
        const item = value as Record<string, Object>;
        if (['1', 'true'].includes(String(item['show'])) && key.length <= 80 && !/[\x00-\x1f\x7f]/.test(key)) {
          addLink(labels[key] || key, SnapshotJson.text(item, 'url'));
        }
      });
    }
    const partners = nested('aboutPartners');
    if (Array.isArray(partners)) {
      for (const value of (partners as Object[]).slice(0, 30)) {
        if (!value || typeof value !== 'object' || Array.isArray(value)) { continue; }
        const item = value as Record<string, Object>;
        const name = typeof item['name'] === 'string' ? (item['name'] as string).trim() : '';
        if (!name || name.length > 200 || /[\x00-\x1f\x7f]/.test(name)) { continue; }
        const link = new AppLink(); link.name = name;
        link.url = typeof item['url'] === 'string' ? AppConfig.httpUrl(item['url'] as string) : '';
        result.partners.push(link);
      }
    }
    for (const key of ['aboutRecordNumber', 'aboutPoliceRecordNumber', 'aboutAlgorithmRecordNumber', 'aboutCopyright']) {
      if (!shown(`${key}Show`)) { continue; }
      const notice = SnapshotJson.text(data, key).trim();
      if (notice && notice.length <= 2000) { result.notices.push(notice); }
    }
    result.integrations = AppConfig.integrationsFrom(data['integrations']);
    return result;
  }


  private phone(value: string): string {
    const digits = value.replace(/\s/g, '').replace(/^\+86/, '');
    if (!/^1[3-9][0-9]{9}$/.test(digits)) { throw new Error('请输入正确的中国大陆手机号'); }
    return `+86${digits}`;
  }

  private sessionToken(session: AuthSession): string {
    if (!session.token.trim() || !Number.isSafeInteger(session.uid) || session.uid <= 0) { throw new CloudError('请先登录', 401); }
    if (/[\r\n]/.test(session.token)) { throw new CloudError('登录凭据格式异常，请重新登录', 401); }
    return session.token;
  }

  private checkCapturedSession(session: AuthSession): void {
    const current = AppStore.shared().auth();
    if (session.uid !== current.uid || session.token !== current.token) {
      throw new CloudError('登录状态已变化，请重新操作');
    }
  }

  private loginSession(body: Record<string, Object>, fallbackName: string): AuthSession {
    const data = SnapshotJson.object(body['data'], '登录响应');
    const user = SnapshotJson.has(data, 'userInfo') ? SnapshotJson.object(data['userInfo'], '用户信息') : {} as Record<string, Object>;
    const result = new AuthSession();
    result.token = SnapshotJson.text(data, 'token') || SnapshotJson.text(user, 'token');
    const uid = SnapshotJson.has(data, 'uid') ? data['uid'] : user['uid'];
    result.uid = this.apiInteger(uid, '用户编号', 1);
    result.name = SnapshotJson.text(data, 'name') || SnapshotJson.text(user, 'name') || fallbackName;
    this.sessionToken(result);
    return result;
  }

  private apiInteger(value: Object | undefined, field: string, min: number = 0): number {
    if (typeof value === 'string' && /^\d+$/.test(value as string)) {
      return SnapshotJson.integer(Number(value), field, min, Number.MAX_SAFE_INTEGER);
    }
    return SnapshotJson.integer(value, field, min, Number.MAX_SAFE_INTEGER);
  }

  private apiBoolean(value: Object | undefined, field: string): boolean {
    if (typeof value === 'boolean') { return value as boolean; }
    if (value === 'true' || value === '1') { return true; }
    if (value === 'false' || value === '0') { return false; }
    throw new CloudError(`${field}无效`);
  }

  private updatedAt(body: Record<string, Object>): number {
    if (SnapshotJson.has(body, 'updatedAt')) {
      const updated = this.apiInteger(body['updatedAt'], '云端版本');
      if (updated > 0) { return updated; }
    }
    if (typeof body['data'] === 'object' && body['data'] !== null && !Array.isArray(body['data'])) {
      const data = SnapshotJson.object(body['data'], '云端响应');
      if (SnapshotJson.has(data, 'updated')) { return this.apiInteger(data['updated'], '云端版本'); }
    }
    return 0;
  }

  private snapshotText(body: Record<string, Object>, emptyMessage: string): string {
    const value = body['data'];
    if (typeof value === 'string' && (value as string).trim()) { return value as string; }
    if (value !== null && typeof value === 'object' && !Array.isArray(value)) {
      const data = SnapshotJson.object(value, '云端课表');
      const nested = data['data'];
      if (typeof nested === 'string' && (nested as string).trim()) { return nested as string; }
      if (nested !== null && typeof nested === 'object' && !Array.isArray(nested)) { return JSON.stringify(nested); }
      const partner = data['timetableData'];
      if (typeof partner === 'string' && (partner as string).trim()) { return partner as string; }
      if (partner !== null && typeof partner === 'object' && !Array.isArray(partner)) { return JSON.stringify(partner); }
      if (SnapshotJson.has(data, 'allTimetables') || SnapshotJson.has(data, 'timetable') || SnapshotJson.has(data, 'schemaVersion')) {
        return JSON.stringify(data);
      }
    }
    throw new CloudError(emptyMessage);
  }

  private async request(path: string, fields?: Record<string, string>, token: string = ''): Promise<Record<string, Object>> {
    const request = http.createHttp();
    const headers: Record<string, string> = { 'Accept': 'application/json' };
    if (token) { headers['token'] = token; headers['Authorization'] = `Bearer ${token}`; }
    const options: http.HttpRequestOptions = {
      method: fields ? http.RequestMethod.POST : http.RequestMethod.GET,
      header: headers, expectDataType: http.HttpDataType.STRING, usingCache: false,
      connectTimeout: path.startsWith('system/app?') ? 10000 : 15000,
      readTimeout: CloudService.isAiParse(path, fields) ? 150000 :
        (path.startsWith('system/app?') ? 15000 : 30000),
      // The envelope escapes the inner JSON; permit envelope overhead, then check
      // the extracted snapshot against its own stricter 4 MB limit.
      maxLimit: SnapshotJson.MAX_BYTES * 2
    };
    if (fields) {
      headers['Content-Type'] = 'application/x-www-form-urlencoded';
      options.extraData = Object.keys(fields).map((key: string): string => `${encodeURIComponent(key)}=${encodeURIComponent(fields[key])}`).join('&');
    }
    try {
      let response: http.HttpResponse;
      try { response = await request.request(this.base + path, options); }
      catch (_) { throw new CloudTransportError('网络连接失败或超时，请检查网络后重试'); }
      if (response.responseCode === 409) { throw new CloudError('云端课表已被其他设备更新（409），本次备份未覆盖云端，请先恢复并确认云端内容', 409); }
      if (response.responseCode === 401) {
        if (path === 'typechoUsers/signOut' || path === 'typechoUsers/signOutAll') { throw new CloudError('退出未确认，请稍后重试'); }
        throw new CloudError('登录已失效，请重新登录', 401);
      }
      if (response.responseCode < 200 || response.responseCode >= 300) {
        let message = `网络服务请求失败（HTTP ${response.responseCode}），请稍后重试`;
        if (typeof response.result === 'string' && (response.result as string).length <= 65536) {
          try {
            const failure = SnapshotJson.object(JSON.parse(response.result as string) as Object, '服务器响应');
            message = SnapshotJson.text(failure, 'msg', message);
          } catch (_) { /* 网关非 JSON 错误保留 HTTP 提示。 */ }
        }
        const responseHeaders = response.header as Record<string, Object>;
        if (responseHeaders) {
          const key = Object.keys(responseHeaders).find((name: string): boolean => name.toLowerCase() === 'x-request-id');
          const requestId = key === undefined ? undefined : responseHeaders[key];
          if (typeof requestId === 'string' && /^[a-zA-Z0-9-]{16,64}$/.test(requestId)) {
            message = `${message}（请求编号 ${requestId}）`;
          }
        }
        throw new CloudError(message, response.responseCode);
      }
      if (typeof response.result !== 'string') { throw new CloudError('服务器未返回有效 JSON 文本'); }
      const text = response.result as string;
      if (text.length > SnapshotJson.MAX_BYTES * 2) { throw new CloudError('服务器响应过大'); }
      let parsed: Object;
      try { parsed = JSON.parse(text) as Object; } catch (_) { throw new CloudError('服务器返回的 JSON 无效'); }
      const body = SnapshotJson.object(parsed, '服务器响应');
      const code = this.apiInteger(body['code'], '响应代码');
      const message = SnapshotJson.text(body, 'msg', '请求失败，请稍后重试');
      if (code === 409) {
        const version = SnapshotJson.has(body, 'cloudUpdatedAt') ? this.apiInteger(body['cloudUpdatedAt'], '云端版本') : 0;
        throw new CloudError('云端课表已被其他设备更新（409），本次备份未覆盖云端，请先恢复并确认云端内容', 409, version);
      }
      const expired = ['用户未登录或Token验证失败', '登录状态已失效，请重新登录', '登录已过期，请重新登录', '登录已失效，请重新登录'];
      if (token && (code === 0 || code === 401) && expired.includes(message)) {
        throw new CloudError('登录已失效，请重新登录', 401);
      }
      if (code !== 1) { throw new CloudError(message || '请求失败，请稍后重试', code === 401 ? 403 : code); }
      return body;
    } finally {
      request.destroy();
    }
  }
}
