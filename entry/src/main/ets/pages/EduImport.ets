import { webview } from '@kit.ArkWeb';
import { common, ConfigurationConstant } from '@kit.AbilityKit';
import { url, util } from '@kit.ArkTS';
import { hilog } from '@kit.PerformanceAnalysisKit';
import { AppData, Course, cloneData } from '../model/Models';
import { AppStore } from '../services/AppStore';
import { CloudService, EduAiPendingError } from '../services/CloudService';
import { EDU_SCHOOLS, EduSchool } from '../services/EduSchools';
import { EduCourseCodec } from '../services/EduCourseCodec';
import { AiCourseCodec } from '../services/AiCourseCodec';
import { GlassTheme, GlassBackground, GlassMaterial, GlassButton, GlassInput } from '../components/GlassTheme';

const EDU_DESKTOP_UA: string = 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36';
const EDU_BLANK_PAGE: string = 'about:blank';

// 使用浏览器 DOM 选择可见课表；不采集输入框、密码、脚本或登录表单。
const COLLECT_TABLES: string = `(function(){
  function visible(node){
    if(!node||!node.getClientRects().length)return false;
    for(var current=node;current;current=current.parentElement){
      var style=node.ownerDocument.defaultView.getComputedStyle(current);
      if(current.hidden||style.display==='none'||style.visibility==='hidden'||style.visibility==='collapse'||Number(style.opacity)===0)return false;
    }
    return true;
  }
  var docs=[];
  var visited=new Set();
  function visibleDocument(doc){
    for(var current=doc;current!==document;){
      var frame=current.defaultView&&current.defaultView.frameElement;
      if(!frame||!visible(frame))return false;
      current=frame.ownerDocument;
    }
    return true;
  }
  function visitDocument(doc,depth){
    if(!doc||depth>8||visited.has(doc)||!visibleDocument(doc))return;
    visited.add(doc);
    docs.push(doc);
    if(depth===8)return;
    var frames=doc.querySelectorAll('iframe,frame');
    for(var i=0;i<frames.length;i++){
      if(!visible(frames[i]))continue;
      try{var child=frames[i].contentDocument;if(child)visitDocument(child,depth+1);}catch(e){}
    }
  }
  visitDocument(document,0);
  var selected=null;
  for(var d=0;d<docs.length;d++){
    var passwords=docs[d].querySelectorAll('input[type=password]');
    for(var p=0;p<passwords.length;p++){if(visible(passwords[p]))throw new Error('请先完成教务登录，再进入课表查询页面');}
    var known=docs[d].querySelectorAll('table.qz-weeklyTable,table#kbtable');
    for(var k=0;k<known.length;k++){if(visible(known[k])){selected=known[k];break;}}
    if(selected)break;
  }
  if(!selected){
    for(var d=0;d<docs.length;d++){
      var tables=docs[d].querySelectorAll('table');
      for(var t=0;t<tables.length;t++){
        var table=tables[t];
        if(!visible(table)||table.rows.length<2)continue;
        var weekdays=new Set();
        for(var r=0;r<Math.min(4,table.rows.length);r++){
          var cells=table.rows[r].cells;
          for(var c=0;c<cells.length;c++){
            var label=(cells[c].innerText||'').trim();
            var day=/^(?:星期|周)?([一二三四五六日天])(?:\\s|$|[0-9])/.exec(label);
            if(day)weekdays.add(day[1]==='天'?'日':day[1]);
          }
        }
        if(weekdays.size>=5&&(!selected||table.rows.length>selected.rows.length))selected=table;
      }
    }
  }
  if(!selected)throw new Error('未找到可读取的课表，请先完成登录并进入课表查询页面');
  var copy=selected.cloneNode(true);
  var originals=selected.querySelectorAll('*');
  var clones=copy.querySelectorAll('*');
  for(var e=0;e<originals.length;e++){
    var style=originals[e].ownerDocument.defaultView.getComputedStyle(originals[e]);
    if(originals[e].hidden||style.display==='none'||style.visibility==='hidden'||style.visibility==='collapse'||Number(style.opacity)===0){if(clones[e].parentNode)clones[e].remove();}
  }
  var privateNodes=copy.querySelectorAll('script,style,input,textarea,select,button,form,iframe,frame,object,embed,img');
  for(var p=0;p<privateNodes.length;p++)privateNodes[p].remove();
  var nodes=[copy].concat(Array.from(copy.querySelectorAll('*')));
  for(var n=0;n<nodes.length;n++){
    var attrs=Array.from(nodes[n].attributes);
    for(var a=0;a<attrs.length;a++){
      if(!['rowspan','colspan','class','id','title'].includes(attrs[a].name))nodes[n].removeAttribute(attrs[a].name);
    }
  }
  var html=copy.outerHTML;
  if(html.length>1000000)throw new Error('页面内容过大，请进入单独的课表查询页面');
  // ArkWeb runJavaScript serializes returned strings as JSON for native.
  return html;
})()`;

function collectAiScript(linkCollector: string): string {
  return `(function(){
  ${linkCollector}
  function visible(node){
    if(!node||!node.isConnected||!node.getClientRects().length)return false;
    var box=node.getBoundingClientRect();
    if(box.width<=0||box.height<=0)return false;
    for(var current=node;current;current=current.parentElement){
      var style=node.ownerDocument.defaultView.getComputedStyle(current);
      if(current.hidden||style.display==='none'||style.visibility==='hidden'||style.visibility==='collapse'||Number(style.opacity)===0)return false;
    }
    return true;
  }
  var docs=[];
  var visited=new Set();
  function visibleDocument(doc){
    for(var current=doc;current!==document;){
      var frame=current.defaultView&&current.defaultView.frameElement;
      if(!frame||!visible(frame))return false;
      current=frame.ownerDocument;
    }
    return true;
  }
  function visitDocument(doc,depth){
    if(!doc||depth>8||docs.length>=64||visited.has(doc)||!visibleDocument(doc))return;
    visited.add(doc);
    docs.push(doc);
    if(depth===8)return;
    var frames=doc.querySelectorAll('iframe,frame');
    for(var i=0;i<frames.length;i++){
      if(!visible(frames[i]))continue;
      try{var child=frames[i].contentDocument;if(child)visitDocument(child,depth+1);}catch(e){}
    }
  }
  visitDocument(document,0);
  for(var d=0;d<docs.length;d++){
    var password=docs[d].querySelectorAll('input[type=password]');
    for(var p=0;p<password.length;p++){if(visible(password[p]))throw new Error('请先完成教务登录，再进入课表查询页面');}
  }
  // 与 Android 一致：优先已知学期课表，否则按「星期表头 + 节次行」识别真正的二维课表。
  var selected=null;
  for(var d2=0;d2<docs.length;d2++){
    var known=docs[d2].querySelectorAll('table.qz-weeklyTable,table#kbtable');
    for(var k=0;k<known.length;k++){if(visible(known[k])){selected=known[k];break;}}
    if(selected)break;
  }
  if(!selected){
    for(var d3=0;d3<docs.length;d3++){
      var tables=docs[d3].querySelectorAll('table');
      for(var t=0;t<tables.length;t++){
        var table=tables[t];
        if(!visible(table)||table.rows.length<2)continue;
        var weekdays=new Set();
        var sectionRows=0;
        var sectionHeading=false;
        for(var r=0;r<table.rows.length;r++){
          var cells=table.rows[r].cells;
          var isSection=false;
          for(var c=0;c<cells.length;c++){
            var cellText=(cells[c].textContent||'').replace(/\\s+/g,'');
            if(r<4){
              var day=/^(?:星期|周)([一二三四五六日天])/.exec(cellText);
              if(day)weekdays.add(day[1]==='天'?'日':day[1]);
              if(/^(?:节次|节数|时间段)$/.test(cellText))sectionHeading=true;
            }
            if(c<2&&cells.length>=6){
              if(/^(?:第)?[0-9一二三四五六七八九十]+(?:[-~～—、][0-9一二三四五六七八九十]+)?(?:[大小]?节|节次)$/.test(cellText))isSection=true;
              if(sectionHeading&&/^[0-9]+(?:[-~～—、][0-9]+)?$/.test(cellText))isSection=true;
            }
          }
          if(isSection)sectionRows++;
        }
        var courseCells=table.querySelectorAll('.kbcontent');
        var hasCourseCells=false;
        for(var k2=0;k2<courseCells.length;k2++){if(courseCells[k2].closest('table')===table)hasCourseCells=true;}
        if(weekdays.size>=5&&(sectionRows>=2||hasCourseCells)&&(!selected||table.rows.length>selected.rows.length))selected=table;
      }
    }
  }
  if(!selected){
    var links=findTimetableLinks(docs,visible);
    if(links.length)return 'LINKS:'+JSON.stringify(links);
    return 'NONE';
  }
  var copy=selected.cloneNode(true);
  var originals=selected.querySelectorAll('*');
  var clones=copy.querySelectorAll('*');
  for(var e=0;e<originals.length;e++){
    var style=originals[e].ownerDocument.defaultView.getComputedStyle(originals[e]);
    if(originals[e].hidden||style.display==='none'||style.visibility==='hidden'||style.visibility==='collapse'||Number(style.opacity)===0){if(clones[e].parentNode)clones[e].parentNode.removeChild(clones[e]);}
  }
  var privateNodes=copy.querySelectorAll('script,style,input,textarea,select,button,form,iframe,frame,object,embed,img');
  for(var p2=0;p2<privateNodes.length;p2++)privateNodes[p2].remove();
  var nodes=[copy].concat(Array.from(copy.querySelectorAll('*')));
  for(var n=0;n<nodes.length;n++){
    var attrs=Array.from(nodes[n].attributes);
    for(var a=0;a<attrs.length;a++){
      if(['rowspan','colspan','class'].indexOf(attrs[a].name)<0)nodes[n].removeAttribute(attrs[a].name);
    }
  }
  var html=copy.outerHTML;
  if(html.length>1048576||new TextEncoder().encode(html).byteLength>1048576)throw new Error('课表页面过大，请进入单独的当前学期课表页');
  return html;
})()`;
}

interface EduPageLink {
  url: string;
  label: string;
  host: string;
}

@Entry
@Component
struct EduImport {
  @State dark: boolean = false;
  @StorageLink('systemDark') @Watch('systemThemeChanged') systemDark: boolean = false;
  @State loaded: boolean = false;
  @State busy: boolean = false;
  @State waitingForAi: boolean = false;
  @State message: string = EDU_SCHOOLS[0].guide;
  @State preview: AppData | undefined = undefined;
  @State previewNotices: string[] = [];
  @State aiMode: boolean = false;
  @State schoolIndex: number = 0;
  @State address: string = EDU_SCHOOLS[0].entryUrl;
  @State addressEditing: boolean = false;
  @State pageHost: string = EDU_SCHOOLS[0].domain;
  @State timetableLinks: EduPageLink[] = [];
  private controller: webview.WebviewController = new webview.WebviewController();
  private controllerAttached: boolean = false;
  private requestedAddress: string = EDU_SCHOOLS[0].entryUrl;
  private cloud: CloudService = new CloudService();
  private generation: number = 0;
  private linkSourceUrl: string = '';
  private linkEntryUrl: string = '';
  private pageLoadFailed: boolean = false;
  private aiCollectedContent: string = '';
  private aiCollectedUrl: string = '';
  private aiRequestId: string = '';
  private aiJobId: string = '';

  aboutToAppear(): void {
    const host = this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
    // Official ArkWeb inspection is available only for an actual Debug HAP.
    // Release keeps the debugger closed; no credentials are collected here.
    webview.WebviewController.setWebDebuggingAccess(host?.applicationInfo.debug === true);
    this.shellTheme();
  }

  onPageShow(): void { this.shellTheme(); }

  private shellTheme(): void {
    const mode = AppStore.shared().snapshot().settings.themeMode;
    const host = this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
    const systemIsDark = host ? host.config.colorMode === ConfigurationConstant.ColorMode.COLOR_MODE_DARK : this.systemDark;
    this.dark = mode === 'dark' || (mode === 'system' && systemIsDark);
  }

  private systemThemeChanged(): void {
    const mode = AppStore.shared().snapshot().settings.themeMode;
    this.dark = mode === 'dark' || (mode === 'system' && this.systemDark);
  }

  private bg(): string { return GlassTheme.background(this.dark); }
  private surface(): string { return GlassTheme.surface(this.dark); }
  private ink(): string { return GlassTheme.ink(this.dark); }
  private muted(): string { return GlassTheme.muted(this.dark); }
  private accent(): string { return GlassTheme.accent(this.dark); }
  private buttonInk(): string { return this.dark ? '#282335' : '#FFFFFF'; }

  aboutToDisappear(): void { this.generation += 1; }

  onBackPress(): boolean {
    if (this.waitingForAi) { return false; }
    if (this.busy) { this.message = '正在处理课表，请等待当前操作完成后返回'; return true; }
    if (this.preview) { this.dismissPreview(); return true; }
    if (this.timetableLinks.length) { this.dismissTimetableLinks(); return true; }
    if (this.linkEntryUrl && this.controller.accessBackward()) { this.controller.backward(); return true; }
    return false;
  }

  private dismissPreview(): void {
    if (this.busy) { return; }
    this.preview = undefined;
    this.previewNotices = [];
    this.message = '已取消预览，可继续浏览或重新解析当前学校课表。';
  }

  private selectSchool(index: number): void {
    if (this.busy || !Number.isInteger(index) || index < 0 || index >= EDU_SCHOOLS.length) { return; }
    this.schoolIndex = index;
    this.aiMode = false;
    this.address = EDU_SCHOOLS[index].entryUrl;
    this.loadAddress();
  }

  private async readPageScript(name: string): Promise<string> {
    const context = this.getUIContext().getHostContext() as common.UIAbilityContext | undefined;
    if (!context) { throw new Error('无法读取学校解析器，请返回后重试'); }
    const source = await context.resourceManager.getRawFileContent(`edu/${name}`);
    return util.TextDecoder.create('utf-8', { fatal: true }).decodeToString(source);
  }

  private async guatScript(): Promise<string> {
    const source = await this.readPageScript('guat.js');
    const runner = await this.readPageScript('guat-page.js');
    return `(function(){\n${source}\n${runner}\nreturn collectGuatPage();\n})()`;
  }

  private clearTimetableLinks(): void {
    this.timetableLinks = [];
    this.linkSourceUrl = '';
  }

  private clearAiRetryState(): void {
    this.aiCollectedContent = '';
    this.aiCollectedUrl = '';
    this.aiRequestId = '';
    this.aiJobId = '';
  }

  private dismissTimetableLinks(): void {
    this.clearTimetableLinks();
    this.message = '进入当前学期课表后，再点击「解析课表」';
  }

  private readTimetableLinks(payload: string, source: string): EduPageLink[] {
    const entries = JSON.parse(payload) as EduPageLink[];
    if (!Array.isArray(entries)) { return []; }
    const links: EduPageLink[] = [];
    const seen = new Set<string>();
    for (const entry of entries.slice(0, 8)) {
      if (!entry || typeof entry.url !== 'string' || entry.url.length > 2048) { continue; }
      try {
        const target = new url.URL(entry.url);
        const href = target.toString();
        if (target.protocol !== 'https:' || !target.hostname || target.username || target.password ||
          href === source || seen.has(href)) { continue; }
        seen.add(href);
        const label = typeof entry.label === 'string' ? entry.label.trim().slice(0, 80) : '';
        links.push({ url: href, label: label || '课表页面', host: target.hostname });
      } catch (_) { continue; }
    }
    return links;
  }

  private openTimetableLink(link: EduPageLink): void {
    if (!this.aiMode || this.busy || !this.loaded || this.linkSourceUrl !== this.controller.getUrl()) { return; }
    const initialPage = this.linkEntryUrl || this.linkSourceUrl;
    try {
      this.controller.loadUrl(link.url);
      this.linkEntryUrl = initialPage;
      this.clearTimetableLinks();
      this.loaded = false;
      this.message = '正在打开课表页面…';
      hilog.info(0x0000, 'EduImportWeb', 'Opened selected timetable link');
    } catch (_) {
      hilog.warn(0x0000, 'EduImportWeb', 'Unable to open selected timetable link');
      this.message = '无法打开课表页面，请尝试其他候选链接';
    }
  }

  private openSchoolTimetable(): void {
    const school = EDU_SCHOOLS[this.schoolIndex];
    if (this.aiMode || !school.timetableUrl || !this.controllerAttached || !this.loaded ||
      this.pageLoadFailed || this.busy || this.preview) { return; }
    try {
      const currentPage = this.controller.getUrl();
      this.controller.loadUrl(school.timetableUrl);
      if (currentPage !== school.timetableUrl && !this.linkEntryUrl) { this.linkEntryUrl = currentPage; }
      this.loaded = false;
      this.message = '正在打开课表页面…';
      hilog.info(0x0000, 'EduImportWeb', 'Requested direct timetable page for %{public}s', school.id);
    } catch (_) {
      this.message = '无法打开课表页面，请重试';
      hilog.warn(0x0000, 'EduImportWeb', 'Unable to open direct timetable page for %{public}s', school.id);
    }
  }

  private failPageLoad(message: string): void {
    this.pageLoadFailed = true;
    this.loaded = false;
    this.generation++;
    this.clearTimetableLinks();
    this.message = message;
  }

  // 当前活动作息模板的节次数。服务端据此整批校验节次范围，避免
  // 「解析成功但保存时 validateCourse 报节次超出作息范围」。
  private sectionCount(): number {
    const snapshot = AppStore.shared().snapshot();
    const active = snapshot.templates.find((item): boolean => item.id === snapshot.settings.activeScheduleId);
    const count = active ? active.times.length : 0;
    return Math.max(count, 6);
  }

  private loadRequestedAddress(): void {
    if (!this.controllerAttached) { return; }
    try {
      // The first remote request must use desktop UA, including redirects to school SSO.
      this.controller.setCustomUserAgent(EDU_DESKTOP_UA);
      this.controller.loadUrl(this.requestedAddress);
      hilog.info(0x0000, 'EduImportWeb', 'Requested navigation with desktop UA');
    } catch (_) {
      this.loaded = false;
      this.message = '教务网页加载失败。若学校限制校外访问，请按学校指引连接校园网或 WebVPN，然后重试。';
      hilog.warn(0x0000, 'EduImportWeb', 'Unable to start desktop navigation');
    }
  }

  private loadAddress(): void {
    if (this.busy) { return; }
    try {
      const target = new url.URL(this.address.trim());
      if (target.protocol !== 'https:' || !target.hostname || target.username || target.password) { throw new Error('请输入不含账号密码的学校官方 HTTPS 教务网址'); }
      this.requestedAddress = target.toString();
      this.pageHost = target.hostname;
      this.loaded = false;
      this.preview = undefined;
      this.previewNotices = [];
      this.clearTimetableLinks();
      this.linkEntryUrl = '';
      this.generation++;
      this.message = this.aiMode ? '用学校账号登录教务系统，打开当前学期课表后再点击「解析课表」。' :
        EDU_SCHOOLS[this.schoolIndex].guide;
      // Web's constructor src is not a navigation command for an attached controller.
      // Keep the existing browser/session and explicitly navigate the real Web component.
      this.loadRequestedAddress();
    } catch (err) { this.message = (err as Error).message; }
  }

  private async parse(): Promise<void> {
    if (this.busy) { return; }
    const session = AppStore.shared().auth();
    const school: EduSchool = EDU_SCHOOLS[this.schoolIndex];
    const local = !this.aiMode && school.id === 'guat';
    if (!local && !session.token) { this.message = '请先返回「设置 → 晚风账号」登录后再解析'; return; }
    this.busy = true;
    this.clearTimetableLinks();
    this.message = this.aiMode ? '正在读取课表文字并等待云端 AI 识别…' : '正在读取并解析当前页面的课表…';
    const generation = this.generation;
    try {
      const sourceUrl = this.controller.getUrl();
      const location = new url.URL(sourceUrl);
      if (location.protocol !== 'https:' || location.username || location.password || (!this.aiMode && !school.allowsHost(location.hostname))) { throw new Error('请回到所选学校的官方 HTTPS 教务课表页面后再解析'); }
      let content: string;
      if (this.aiMode && this.aiCollectedContent && this.aiCollectedUrl === sourceUrl) {
        content = this.aiCollectedContent;
        hilog.info(0x0000, 'EduImportAi', 'Reusing collected timetable content for retry');
      } else {
        const script = local ? await this.guatScript() : (this.aiMode ?
          collectAiScript(await this.readPageScript('timetable-links.js')) : COLLECT_TABLES);
        if (generation !== this.generation || sourceUrl !== this.controller.getUrl()) { throw new Error('页面已跳转，请在课表查询页重新解析'); }
        const raw = await this.controller.runJavaScript(script);
        // Decode the single JSON envelope supplied by ArkWeb, without repairing
        // or repeatedly decoding a quoted HTML/string payload.
        content = JSON.parse(raw) as string;
        if (generation !== this.generation || sourceUrl !== this.controller.getUrl()) { throw new Error('页面已跳转，请在课表查询页重新解析'); }
      }
      if (this.aiMode && typeof content === 'string' && content.startsWith('LINKS:')) {
        const links = this.readTimetableLinks(content.slice(6), sourceUrl);
        if (links.length) {
          this.linkSourceUrl = sourceUrl;
          this.timetableLinks = links;
          this.message = '选择当前学期的课表页面，打开后再点击「解析课表」';
          hilog.info(0x0000, 'EduImportWeb', 'Found %{public}d timetable links', links.length);
          return;
        }
      }
      if (this.aiMode && content === 'NONE') { throw new Error('未找到可读取的课表，请先完成登录并进入课表查询页面'); }
      if (this.aiMode && this.aiCollectedUrl !== sourceUrl) {
        this.aiCollectedContent = content;
        this.aiCollectedUrl = sourceUrl;
        this.aiRequestId = util.generateRandomUUID();
        this.aiJobId = '';
        hilog.info(0x0000, 'EduImportAi', 'Collected timetable content for request retry');
      }
      if (typeof content !== 'string' || !content.trim() || content.startsWith('LINKS:') || content.length > (this.aiMode ? AiCourseCodec.MAX_INPUT_BYTES : 1000000)) { throw new Error('页面未返回有效课表'); }
      let result: AppData;
      let notices: string[] = [];
      if (local) {
        if (session.token) {
          const info = await this.cloud.eduAiInfo(session).catch(() => undefined);
          if (generation !== this.generation || sourceUrl !== this.controller.getUrl()) { throw new Error('页面已跳转，请在课表查询页重新解析'); }
          if (session.token !== AppStore.shared().auth().token) { throw new Error('登录状态已变化，请重新操作'); }
          if (info?.disabledSchoolIds.includes(school.id)) { throw new Error('该教务导入方式已停用，请返回选择其他导入方式'); }
        }
        const collected = EduCourseCodec.collectedPage(content, AppStore.shared().snapshot());
        result = collected.data;
        notices = collected.notices;
      } else if (this.aiMode) {
        this.waitingForAi = true;
        // 本地学期周数与节数随请求下发，服务端据此整批校验，避免「解析成功但保存失败」。
        const settings = AppStore.shared().snapshot().settings;
        const parsed = this.aiJobId ? await this.cloud.resumeEduAiJob(this.aiJobId, session,
          (): boolean => generation === this.generation && sourceUrl === this.controller.getUrl()) :
          await this.cloud.parseEduAi(content, settings.maxWeek, this.sectionCount(), session,
            (): boolean => generation === this.generation && sourceUrl === this.controller.getUrl(), school.id, this.aiRequestId);
        result = parsed.data;
        notices = parsed.notices;
      } else {
        result = await this.cloud.parseEdu(content, school.id, session);
      }
      if (generation !== this.generation || sourceUrl !== this.controller.getUrl()) { throw new Error('页面已跳转，请在课表查询页重新解析'); }
      if (!local && session.token !== AppStore.shared().auth().token) { throw new Error('登录状态已变化，请重新操作'); }
      if (!result.courses.length) { throw new Error('未解析到课程，未修改本机课表'); }
      this.preparePreview(result, local ? undefined : session.token);
      this.previewNotices = notices;
      this.message = `解析到 ${result.courses.length} ${local ? '条上课安排' : '门课程'}${this.aiMode ? '，AI 可能识别有误，请逐项核对' : ''}，确认后替换本机课表。`;
    } catch (err) {
      if (err instanceof EduAiPendingError) {
        this.aiJobId = err.jobId;
        hilog.warn(0x0000, 'EduImportAi', 'AI polling timed out, preserving job %{public}s for resume', err.jobId);
      }
      if (!this.pageLoadFailed) { this.message = (err as Error).message || '解析失败，请检查页面和网络后重试'; }
    }
    finally { this.waitingForAi = false; this.busy = false; }
  }

  private async resumeAi(): Promise<void> {
    if (this.busy || this.preview) { return; }
    const session = AppStore.shared().auth();
    if (!session.token) { this.message = '请登录后查看上次 AI 解析'; return; }
    const generation = this.generation;
    this.busy = true;
    this.waitingForAi = true;
    this.message = '正在查看上次 AI 解析…';
    try {
      const parsed = await this.cloud.resumeEduAi(session, (): boolean => generation === this.generation);
      if (generation !== this.generation || session.token !== AppStore.shared().auth().token) { return; }
      if (!parsed.data.courses.length) { throw new Error('上次解析没有有效课程'); }
      this.clearTimetableLinks();
      this.preparePreview(parsed.data, session.token);
      this.previewNotices = parsed.notices;
      this.message = `上次解析找到 ${parsed.data.courses.length} 门课程，请逐项核对后确认导入。`;
    } catch (err) {
      if (generation === this.generation) { this.message = (err as Error).message || '无法查看上次解析，请重试'; }
    } finally {
      this.waitingForAi = false;
      this.busy = false;
    }
  }

  @State private removedCourses: Course[] = [];
  @State private duplicateCount: number = 0;
  @State private overlapCount: number = 0;
  private previewBase: string = '';
  private previewSessionToken: string | undefined = undefined;

  private courseKey(course: Course): string {
    return JSON.stringify([course.name, course.teacher, course.location, course.dayIndex,
      course.startSection, course.endSection, course.weeks.slice().sort((a: number, b: number): number => a - b)]);
  }

  private preparePreview(incoming: AppData, sessionToken: string | undefined): void {
    const local = AppStore.shared().snapshot();
    this.previewBase = JSON.stringify(local);
    this.previewSessionToken = sessionToken;
    const localKeys = new Set(local.courses.map((course: Course): string => this.courseKey(course)));
    const incomingKeys = new Set(incoming.courses.map((course: Course): string => this.courseKey(course)));
    this.removedCourses = local.courses.filter((course: Course): boolean => !incomingKeys.has(this.courseKey(course)));
    this.duplicateCount = incoming.courses.filter((course: Course): boolean => localKeys.has(this.courseKey(course))).length;
    this.overlapCount = incoming.courses.filter((course: Course): boolean => !localKeys.has(this.courseKey(course)) &&
      local.courses.some((old: Course): boolean => old.dayIndex === course.dayIndex && old.startSection <= course.endSection &&
        course.startSection <= old.endSection && course.weeks.some((week: number): boolean => old.weeks.includes(week)))).length;
    this.preview = incoming;
  }

  private async apply(replace: boolean): Promise<void> {
    if (!this.preview || this.busy) { return; }
    this.busy = true;
    try {
      const store = AppStore.shared();
      if (this.previewSessionToken !== undefined && this.previewSessionToken !== store.auth().token) {
        this.dismissPreview();
        throw new Error('登录状态已变化，请重新解析后确认');
      }
      const local = store.snapshot();
      if (JSON.stringify(local) !== this.previewBase) { throw new Error('本机课表已变化，请重新解析后确认'); }
      const incoming = cloneData(this.preview);
      if (replace) {
        incoming.exams = local.exams;
        incoming.settings.themeMode = local.settings.themeMode;
        incoming.settings.cloudUpdatedAt = 0;
        await store.save(incoming, true, true);
      } else {
        const keys = new Set(local.courses.map((course: Course): string => this.courseKey(course)));
        let nextId = Math.max(Date.now(), ...local.courses.map((course: Course): number => course.id));
        for (const course of incoming.courses) {
          const key = this.courseKey(course);
          if (keys.has(key)) { continue; }
          keys.add(key);
          course.id = ++nextId;
          local.courses.push(course);
        }
        local.settings.maxWeek = Math.max(local.settings.maxWeek, incoming.settings.maxWeek);
        await store.save(local);
      }
      this.getUIContext().getRouter().back();
    } catch (err) { this.message = (err as Error).message; }
    finally { this.busy = false; }
  }

  build() {
    Stack() {
    GlassBackground({ dark: this.dark })
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        Button() { Image($r('app.media.layout_back')).width(22).height(22).fillColor(this.accent()) }
          .id('edu-back').width(44).height(44).backgroundColor(Color.Transparent).accessibilityText('返回')
          .enabled(!this.busy || this.waitingForAi).onClick((): void => { if (!this.onBackPress()) { this.getUIContext().getRouter().back(); } })
        Text('教务导入').fontSize(21).fontWeight(this.dark ? 560 : 600, { enableVariableFontWeight: true }).fontColor(this.ink()).layoutWeight(1)
        Button('解析课表').id('edu-parse').attributeModifier(new GlassButton(this.dark, true)).fontWeight(this.dark ? 360 : 400).enabled(this.loaded && !this.busy && !this.preview).onClick((): void => { this.parse(); })
      }.width('100%').padding(12)
      Row({ space: 10 }) {
        Button('已适配教务').layoutWeight(1).enabled(!this.busy).attributeModifier(new GlassButton(this.dark, !this.aiMode)).fontWeight(this.dark ? 360 : 400)
          .onClick((): void => { this.selectSchool(this.schoolIndex); })
        Button('通用 AI 识别').id('edu-ai-mode').layoutWeight(1).enabled(!this.busy).attributeModifier(new GlassButton(this.dark, this.aiMode)).fontWeight(this.dark ? 360 : 400)
          .onClick((): void => { this.aiMode = true; this.preview = undefined; this.previewNotices = []; this.clearTimetableLinks(); this.generation++; this.message = '用学校账号登录教务系统，打开当前学期课表后再点击「解析课表」。'; })
      }.padding({ left: 16, right: 16 }).width('100%')
      if (!this.aiMode && !this.preview) {
        Select(EDU_SCHOOLS.map((school: EduSchool): SelectOption => ({ value: school.name })))
          .id('edu-school-select').selected(this.schoolIndex).value(EDU_SCHOOLS[this.schoolIndex].name)
          .font({ size: 14, weight: this.dark ? 360 : 400 }).fontColor(this.ink())
          .backgroundColor(this.surface()).borderRadius(12).enabled(!this.busy)
          .width('90%').onSelect((index: number): void => { this.selectSchool(index); })
        if (EDU_SCHOOLS[this.schoolIndex].timetableUrl) {
          Button('直达课表页').id('edu-open-timetable').attributeModifier(new GlassButton(this.dark))
            .fontWeight(this.dark ? 360 : 400).enabled(this.loaded && !this.pageLoadFailed && !this.busy)
            .onClick((): void => { this.openSchoolTimetable(); })
        }
      }
      if (this.aiMode && !this.preview) {
        Button('查看上次 AI 解析').id('edu-ai-resume').attributeModifier(new GlassButton(this.dark))
          .enabled(!this.busy).onClick((): void => { this.resumeAi(); })
        Row({ space: 8 }) {
          TextInput({ text: this.address, placeholder: '学校官方 HTTPS 教务网址' }).id('edu-address').layoutWeight(1).fontWeight(this.dark ? 360 : 400).fontFeature('"tnum" 1').attributeModifier(new GlassInput(this.dark, this.addressEditing)).enabled(!this.busy).onChange((value: string): void => { this.address = value; })
            .onEditChange((editing: boolean): void => { this.addressEditing = editing; })
            .onFocus((): void => { this.addressEditing = true; }).onBlur((): void => { this.addressEditing = false; })
          Button('打开').id('edu-open-address').attributeModifier(new GlassButton(this.dark)).fontWeight(this.dark ? 360 : 400).enabled(!this.busy).onClick((): void => this.loadAddress())
        }.padding({ left: 16, right: 16 }).width('100%')
        Text('通用识别会将当前页可见课表文字交给云端 AI。请进入课表查询页，识别后核对课程和周次再导入。').fontSize(12).fontColor(this.muted()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).padding({ left: 20, right: 20 }).width('100%')
      }
      Text(this.aiMode ? `当前网站：${this.pageHost}` : `${EDU_SCHOOLS[this.schoolIndex].name} · ${this.pageHost}`).fontSize(13).fontColor(this.muted()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).fontFeature('"tnum" 1').width('100%').padding({ left: 20, right: 20 })
      Text(this.message).id('edu-status').fontSize(13).fontColor(this.accent()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).fontFeature('"tnum" 1').width('100%').padding({ left: 20, right: 20, bottom: 8 })
      if (this.busy) { LoadingProgress().height(30).width(30).color(this.accent()) }
      // Keep the real browser and its school session alive behind the preview.
      Stack() {
        Web({ src: EDU_BLANK_PAGE, controller: this.controller })
          .javaScriptAccess(true).domStorageAccess(true)
          .zoomAccess(true).overviewModeAccess(true).metaViewport(false)
          .onControllerAttached((): void => { this.controllerAttached = true; this.loadRequestedAddress(); })
          .keyboardAvoidMode(WebKeyboardAvoidMode.RESIZE_VISUAL)
          .onPageBegin((event): void => {
            if (event?.url === EDU_BLANK_PAGE) { return; }
            this.pageLoadFailed = false;
            this.loaded = false;
            this.generation += 1;
            this.clearTimetableLinks();
          })
          .onPageEnd((event): void => {
            if (!event || event.url === EDU_BLANK_PAGE || event.url !== this.controller.getUrl() || this.pageLoadFailed) { return; }
            try {
              this.pageHost = new url.URL(this.controller.getUrl()).hostname;
              this.loaded = this.aiMode || EDU_SCHOOLS[this.schoolIndex].allowsHost(this.pageHost);
              if (event.url === this.linkEntryUrl) { this.linkEntryUrl = ''; }
              if (this.loaded && this.message === '正在打开课表页面…') {
                this.message = this.aiMode ? '确认课表已显示后，点击「解析课表」' :
                  (event.url === EDU_SCHOOLS[this.schoolIndex].timetableUrl ? '课表显示后，点击「解析课表」' :
                    EDU_SCHOOLS[this.schoolIndex].guide);
              }
            } catch (_) { this.loaded = false; this.pageHost = '未知网站'; }
          })
          .onErrorReceive((event): void => {
            if (!event?.request.isMainFrame()) { return; }
            hilog.warn(0x0000, 'EduImportWeb', 'Main page load failed, code %{public}d', event.error.getErrorCode());
            this.failPageLoad('页面加载失败，请检查网络或返回重试');
          })
          .onHttpErrorReceive((event): void => {
            if (!event?.request.isMainFrame()) { return; }
            const code = event.response.getResponseCode();
            hilog.warn(0x0000, 'EduImportWeb', 'Main page HTTP error %{public}d', code);
            this.failPageLoad(`页面加载失败（HTTP ${code}），请返回重试`);
          })
          .onSslErrorEventReceive((event): void => { event?.handler.handleCancel(); this.message = '教务网站证书校验失败，连接已中止'; })
          .visibility(this.preview || this.timetableLinks.length ? Visibility.Hidden : Visibility.Visible)
          .accessibilityLevel(this.preview || this.timetableLinks.length ? 'no-hide-descendants' : 'auto')
          .enabled(!this.preview && !this.timetableLinks.length && !this.busy)
          .width('100%').height('100%')
      if (this.timetableLinks.length) {
        Column({ space: 12 }) {
          Text('打开课表页面').fontSize(20).fontWeight(this.dark ? 560 : 600, { enableVariableFontWeight: true }).fontColor(this.ink())
          Scroll() {
            Column({ space: 8 }) {
              ForEach(this.timetableLinks, (link: EduPageLink) => {
                Button(`${link.label}\n${link.host}`).width('100%').constraintSize({ minHeight: 48 })
                  .attributeModifier(new GlassButton(this.dark)).fontWeight(this.dark ? 360 : 400)
                  .onClick((): void => this.openTimetableLink(link))
              }, (link: EduPageLink): string => link.url)
            }.width('100%')
          }.constraintSize({ maxHeight: 240 })
          Button('取消').attributeModifier(new GlassButton(this.dark)).fontWeight(this.dark ? 360 : 400)
            .onClick((): void => this.dismissTimetableLinks())
        }.width('90%').padding(16).attributeModifier(new GlassMaterial(this.dark, true))
      }
      if (this.preview) {
        Column({ space: 12 }) {
          Text('已解析的课程').fontSize(20).fontWeight(this.dark ? 560 : 600, { enableVariableFontWeight: true }).fontColor(this.ink())
          Scroll() {
            Column({ space: 10 }) {
              Text(`${this.preview.settings.semesterYear} 学年 · 第 ${this.preview.settings.semesterTerm} 学期 · ${this.preview.settings.maxWeek} 周`).fontColor(this.ink())
              Text(`合并时保留本机课程，跳过 ${this.duplicateCount} 项相同安排；${this.overlapCount} 项新安排与本机课程时间重叠。`).fontColor(this.ink())
              if (this.removedCourses.length) {
                Text(`选择替换将移除以下 ${this.removedCourses.length} 项本机安排`).fontColor(this.accent())
                ForEach(this.removedCourses, (course: Course) => {
                  Text(`${course.name} · 周${'日一二三四五六'.charAt((course.dayIndex + (this.preview?.settings.weekStartsOnSunday ? 0 : 1)) % 7)} · 第${course.startSection}–${course.endSection}节`).fontColor(this.ink())
                }, (course: Course): string => String(course.id))
              }
              if (this.previewNotices.length) {
                Text('以下安排未注明具体星期和节次，未纳入本次导入，请按学校通知单独安排：').fontSize(14).fontColor(this.accent()).fontWeight(this.dark ? 460 : 500, { enableVariableFontWeight: true }).width('100%')
                ForEach(this.previewNotices, (notice: string) => { Text(notice).fontSize(14).fontColor(this.ink()).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).width('100%') })
              }
              ForEach(this.preview.courses, (course: Course) => { Text(`${course.name} · 周${'日一二三四五六'.charAt((course.dayIndex + (this.preview?.settings.weekStartsOnSunday ? 0 : 1)) % 7)} · 第${course.startSection}–${course.endSection}节\n第${course.weeks.join('、')}周 · ${course.teacher} · ${course.location}`).fontSize(14).fontWeight(this.dark ? 360 : 400, { enableVariableFontWeight: true }).fontFeature('"tnum" 1').fontColor(this.ink()).width('100%') })
            }.padding(20)
          }.layoutWeight(1)
          if (this.message) { Text(this.message).fontColor(this.accent()).width('90%') }
          Button('合并课程').id('edu-merge').enabled(!this.busy).width('90%').attributeModifier(new GlassButton(this.dark, true))
            .onClick((): void => { this.apply(false); })
          Button('替换本机课表').id('edu-apply').enabled(!this.busy).width('90%').attributeModifier(new GlassButton(this.dark)).fontWeight(this.dark ? 360 : 400)
            .onClick((): void => { AlertDialog.show({ title: '替换当前课表？', message: '将保存一份本机恢复点，再替换课程。', primaryButton: { value: '取消', action: (): void => {} }, secondaryButton: { value: '确认替换', action: (): void => { this.apply(true); } } }); })
          Button('继续浏览').width('90%').backgroundColor(this.surface()).fontColor(this.ink()).fontWeight(this.dark ? 360 : 400).enabled(!this.busy).onClick((): void => this.dismissPreview())
        }.height('100%').width('100%').padding({ bottom: 20 }).attributeModifier(new GlassMaterial(this.dark, true))
      }
      }.layoutWeight(1).width('100%')
    }.width('100%').height('100%')
    }.width('100%').height('100%').backgroundColor(this.bg())
  }
}
