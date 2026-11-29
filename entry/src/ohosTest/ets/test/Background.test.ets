import { common } from '@kit.AbilityKit';
import { abilityDelegatorRegistry, Component, MatchPattern, ON, On, Rect } from '@kit.TestKit';
import { dataSharePredicates, preferences, relationalStore } from '@kit.ArkData';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { fileIo, fileUri, picker } from '@kit.CoreFileKit';
import { image } from '@kit.ImageKit';
import { util, url } from '@kit.ArkTS';
import { BusinessError } from '@kit.BasicServicesKit';
import { describe, it } from '@ohos/hypium';
import { AppData, AuthSession, cloneData } from '../../../main/ets/model/Models';
import { SessionVault } from '../../../main/ets/services/SessionVault';
import { SnapshotCodec } from '../../../main/ets/services/SnapshotCodec';
import { compatibleBusiness } from './JsonRoundTrip.test';
import { LocalOnlyUi } from './LocalOnlyUi';
import { NativeSaveUi } from './NativeSaveUi';
import { BackgroundHistory, BackgroundRecord } from '../../../main/ets/services/BackgroundHistory';

const BG_APP: string = 'com.yunshu.timetable';
const JPEG_PREFIX: string = 'data:image/jpeg;base64,';
const PHOTO_TOPICS: string[] = ['所有图片', '所有相册', '图片和视频', '照片和视频', '选择图片', '选择照片', '所有照片', '照片', '相册'];
const SAFE_LABELS: string[] = ['浏览', '我的手机', 'Documents', '取消', '允许', '不允许', '保存', '保存图片',
  '删除', '移至回收站', '完成', '确定', '返回', '已选(0)', '已选(1)', '已选（0）', '已选（1）'];

class BackgroundOperation {
  done: boolean = false; uris: string[] = []; error: Error | null = null;
}
class BackgroundReport {
  phase: string = ''; run: string = ''; at: string = ''; title: string = '';
  assetUris: string[] = []; bytes: number = 0; width: number = 0; height: number = 0; mimeType: string = '';
  screenshot: string = ''; captured: boolean = false; bundle: string = ''; bounds: Rect | null = null;
  preferencesUnchanged: boolean = false; compatibleBusinessEqual: boolean = false; vaultUnchanged: boolean = false;
  assetMovedToTrash: boolean = false; error: string = '';
  activeAssetCountBefore: number = -1; activeAssetCountAfter: number = -1;
  pixelMeanError: number = 0; pixelSamples: number = 0;
}
class BackgroundNode {
  type: string = ''; id: string = ''; label: string = ''; textLength: number = 0;
  descriptionLength: number = 0; enabled: boolean = false; clickable: boolean = false; bounds: Rect | null = null;
}
class BackgroundImage {
  bytes: number = 0; width: number = 0; height: number = 0; mimeType: string = '';
}

class BackgroundCapacityState {
  run: string = ''; raw: string = ''; session: string = ''; step: number = 0;
  expected: BackgroundRecord[] = []; owned: BackgroundRecord[] = []; finished: boolean = false;
}

class BackgroundUi {
  private ui: LocalOnlyUi; private context: common.UIAbilityContext; private before: AppData;
  private originalRaw: string; private session: AuthSession; private library: photoAccessHelper.PhotoAccessHelper;
  private title: string; private sourceUri: string = ''; private createdUris: string[] = [];
  private stagingPath: string = '';
  private documentPng: string = '';
  private albumExportTitle: string = '';
  private pending: BackgroundOperation | null = null; private photoPickerOpen: boolean = false;
  private photoSelected: boolean = false; private ownBackground: string = ''; private movedToTrash: boolean = false;
  private dumped: boolean = false;
  private originalHistory: BackgroundRecord[] = [];
  private historyCaptured: boolean = false;
  private ownHistoryId: number = 0;
  private ownedHistoryValues: string[] = [];
  private historyObserver: relationalStore.RdbStore | undefined = undefined;
  private capacityState: BackgroundCapacityState | undefined = undefined;
  preserveCapacityHistory: boolean = false;

  constructor(ui: LocalOnlyUi, context: common.UIAbilityContext, before: AppData, raw: string, session: AuthSession) {
    this.ui = ui; this.context = context; this.before = before; this.originalRaw = raw; this.session = session;
    this.title = ui.name(`Background-${Date.now()}`);
    this.library = photoAccessHelper.getPhotoAccessHelper(context);
  }
  private async print(report: BackgroundReport): Promise<void> {
    report.run = this.ui.run; report.at = new Date().toISOString();
    await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_BACKGROUND] ${JSON.stringify(report)}`);
  }
  private async raw(): Promise<string> {
    const store = await preferences.getPreferences(this.context, { name: 'yunshu_time_native' });
    const value = await store.get('data', '') as string;
    if (!value) { throw new Error('Background E2E requires actual saved Preferences'); }
    return value;
  }
  private async sameVault(): Promise<void> {
    if (JSON.stringify(await SessionVault.read()) !== JSON.stringify(this.session)) {
      throw new Error('Background operation changed the complete actual SessionVault');
    }
  }
  private async sameBusiness(actual: AppData, allowOwnBackground: boolean): Promise<void> {
    const compared = cloneData(actual);
    if (allowOwnBackground) { compared.settings.customBgImage = this.before.settings.customBgImage; }
    if (JSON.stringify(compared) !== JSON.stringify(this.before) ||
      compatibleBusiness(compared) !== compatibleBusiness(this.before)) {
      throw new Error('Background operation changed other native or compatible-protocol business fields');
    }
    await this.sameVault();
  }
  private async unchanged(phase: string): Promise<void> {
    if (await this.raw() !== this.originalRaw) { throw new Error(`Complete actual Preferences changed during ${phase}`); }
    await this.sameVault();
    const report = new BackgroundReport(); report.phase = phase; report.preferencesUnchanged = true;
    report.compatibleBusinessEqual = true; report.vaultUnchanged = true; await this.print(report);
  }
  private valid(bounds: Rect): boolean { return bounds.right > bounds.left && bounds.bottom > bounds.top; }
  private async focusedBundle(): Promise<string> {
    const focused = await this.ui.driver.findWindow({ focused: true });
    if (!focused) { throw new Error('Background native flow has no actual focused window'); }
    return await focused.getBundleName();
  }
  async evidence(phase: string, nodes: boolean = false): Promise<void> {
    const report = new BackgroundReport(); report.phase = phase;
    report.title = this.title; report.assetUris = this.createdUris.slice();
    const focused = await this.ui.driver.findWindow({ focused: true });
    if (focused) { report.bundle = await focused.getBundleName(); report.bounds = await focused.getBounds(); }
    for (let attempt = 1; attempt <= 3; attempt++) {
      report.screenshot = `${this.context.filesDir}/e2e-${this.ui.run}-background-${phase}-${Date.now()}-${attempt}.png`;
      report.captured = await this.ui.driver.screenCap(report.screenshot);
      if (report.captured) { break; }
      await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_BACKGROUND_CAPTURE_PENDING] phase=${phase} attempt=${attempt} actualResult=false`);
      await this.ui.driver.delayMs(300);
    }
    await this.print(report);
    if (!report.captured) { throw new Error(`Real background screenshot failed: ${phase}`); }
    if (!nodes || this.dumped || !report.bundle) { return; }
    this.dumped = true;
    // System UIExtension can retain the caller's bundle. Read sequentially and
    // redact all unrecognized text, including unrelated gallery asset names.
    const pictures = await this.ui.driver.findComponents(ON.type('Image'));
    const cells = await this.ui.driver.findComponents(ON.type('GridItem'));
    const ordinary = await this.ui.driver.findComponents(ON.inWindow(report.bundle));
    const components: Component[] = [];
    if (pictures) { components.push(...pictures); }
    if (cells) { components.push(...cells); }
    if (ordinary) { components.push(...ordinary); }
    if (!components) { throw new Error('Native background surface returned no actual nodes'); }
    for (let index = 0; index < Math.min(components.length, 100); index++) {
      const component = components[index]; const node = new BackgroundNode();
      node.type = await component.getType(); node.id = await component.getId();
      const text = await component.getText(); const description = await component.getDescription();
      node.textLength = text.length; node.descriptionLength = description.length;
      if (SAFE_LABELS.includes(text) || PHOTO_TOPICS.includes(text) || text === this.documentPng ||
        text === this.title || text === `${this.title}.png`) { node.label = text; }
      else if (description.includes(this.title)) { node.label = this.title; }
      node.bounds = await component.getBounds(); node.enabled = await component.isEnabled();
      node.clickable = await component.isClickable();
      await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_BACKGROUND_NODE] ${JSON.stringify(node)}`);
    }
  }
  private start(promise: Promise<string[]>): BackgroundOperation {
    const operation = new BackgroundOperation(); this.pending = operation;
    // Only ordinary native dialog completion is pending while UiTest drives its
    // real UI. Completion callbacks assign state; they invoke no UiTest APIs.
    promise.then((uris: string[]): void => { operation.uris = uris; operation.done = true; },
      (error: Error): void => { operation.error = error; operation.done = true; });
    return operation;
  }
  private async finish(operation: BackgroundOperation, label: string, timeout: number = 15000): Promise<string[]> {
    const deadline = Date.now() + timeout;
    while (!operation.done) {
      if (Date.now() >= deadline) { throw new Error(`Actual native request did not finish: ${label}`); }
      await this.ui.driver.delayMs(100);
    }
    if (operation.error) { throw operation.error; }
    return operation.uris;
  }
  private async unique(on: On, label: string): Promise<Component> {
    const matches = await this.ui.driver.findComponents(on);
    if (!matches) { throw new Error(`No unique real background control: ${label}`); }
    const focused = await this.ui.driver.findWindow({ focused: true });
    if (!focused) { throw new Error('Actual control has no focused window'); }
    const area = await focused.getBounds(); const eligible: Component[] = []; const seen: string[] = [];
    for (const component of matches) {
      const bounds = await component.getBounds(); const key = JSON.stringify(bounds);
      const centerX = (bounds.left + bounds.right) / 2; const centerY = (bounds.top + bounds.bottom) / 2;
      if (!await component.isEnabled() || !this.valid(bounds) || seen.includes(key) ||
        centerX <= area.left || centerX >= area.right || centerY <= area.top || centerY >= area.bottom ||
        (bounds.right - bounds.left) * (bounds.bottom - bounds.top) >
        (area.right - area.left) * (area.bottom - area.top) * 0.85) { continue; }
      seen.push(key); eligible.push(component);
    }
    if (eligible.length !== 1) { throw new Error(`No unique actionable native control within the actual window: ${label}`); }
    return eligible[0];
  }
  private async click(on: On, label: string): Promise<void> {
    if (!await this.ui.driver.waitForIdle(300, 5000)) { throw new Error(`Native surface did not settle: ${label}`); }
    await (await this.unique(on, label)).click();
  }
  private async photoSurface(): Promise<boolean> {
    for (let attempt = 0; attempt < 3; attempt++) {
      let changed = false;
      for (const label of PHOTO_TOPICS) {
        const node = await this.ui.driver.findComponent(ON.text(label));
        if (!node) { continue; }
        try { if (this.valid(await node.getBounds())) { return true; } }
        catch (error) {
          if ((error as BusinessError).code !== 17000004) { throw error as Error; }
          changed = true; break;
        }
      }
      if (!changed) { return false; }
      await abilityDelegatorRegistry.getAbilityDelegator().print('[E2E_BACKGROUND_SURFACE_CHANGED] stale native observation discarded; reacquiring the actual photo surface');
      await this.ui.driver.delayMs(100);
    }
    throw new Error('Actual photo picker kept changing during native surface observation');
  }
  private async nativeConfirmation(operation: BackgroundOperation | null, deleting: boolean, allow: boolean = true): Promise<void> {
    const deadline = Date.now() + 20000;
    while (Date.now() < deadline) {
      if (operation && operation.done) {
        if (operation.error) { throw operation.error; }
        if (deleting) { return; }
        throw new Error('Native asset request completed without an observed system confirmation; no confirmation was fabricated');
      }
      let topic = false; let negative = false;
      const topics: string[] = deleting ? ['文件', '图片', '照片', this.title] : ['图片', '照片', this.title];
      for (const word of topics) {
        const nodes = await this.ui.driver.findComponents(ON.text(word, MatchPattern.CONTAINS));
        if (!nodes) { continue; }
        for (const node of nodes) {
          const text = await node.getText();
          if (text.length <= 200 && (deleting ? /删除|回收站/.test(text) : /保存/.test(text)) &&
            this.valid(await node.getBounds())) { topic = true; break; }
        }
        if (topic) { break; }
      }
      for (const text of ['取消', '不允许', '拒绝', '禁止']) {
        const node = await this.ui.driver.findComponent(ON.text(text));
        if (node && this.valid(await node.getBounds())) { negative = true; break; }
      }
      if (topic && negative) {
        const labels = !allow ? ['取消', '不允许', '拒绝', '禁止'] : deleting ? ['删除', '移至回收站'] : ['允许', '保存', '保存图片'];
        const available: string[] = [];
        for (const text of labels) {
          const nodes = await this.ui.driver.findComponents(ON.text(text));
          if (nodes && nodes.length) { available.push(text); }
        }
        if (available.length === 1) {
          await this.evidence(deleting ? 'delete-confirmation' : 'creation-confirmation');
          await this.click(ON.text(available[0]), 'unique actual system asset confirmation'); return;
        }
      }
      await this.ui.driver.delayMs(150);
    }
    await this.evidence(deleting ? 'unknown-delete-dialog' : 'unknown-creation-dialog', true);
    throw new Error('Unknown native asset dialog: require actual image topic, negative action and one unique allow/delete action');
  }
  private async recoverOwnedPhoto(): Promise<void> {
    const uri = abilityDelegatorRegistry.getArguments().parameters['-s e2eOwnedPhotoCleanupUri'];
    if (!uri) { return; }
    const parsed = new url.URL(uri);
    if (parsed.protocol !== 'file:' || parsed.hostname !== 'media' ||
      !/^\/Photo\/\d+\/[A-Za-z0-9_-]+\/E2E-bg[A-Za-z0-9-]+-Background-\d+\.png$/.test(parsed.pathname)) {
      throw new Error('Recovery requires the exact own E2E photo URI returned in the prior native test log');
    }
    const active = await this.ownedAssetCount(uri);
    if (active === 0) {
      // A prior interrupted run can have been cleaned through the normal
      // Gallery UI. Record the actual scoped query; do not delete another
      // image or infer a trash state merely from absence in the active query.
      const absent = new BackgroundReport(); absent.phase = 'prior-owned-photo-not-active';
      absent.assetUris = [uri]; absent.activeAssetCountBefore = active;
      await this.print(absent); return;
    }
    await this.deleteInGallery(uri);
    const report = new BackgroundReport(); report.phase = 'prior-owned-photo-cleaned';
    report.assetUris = [uri]; report.assetMovedToTrash = true; await this.print(report);
  }
  private async ownedAssetCount(uri: string): Promise<number> {
    // Picker authorization is scoped to this genuine URI. Never query the
    // complete library or request global READ/WRITE_IMAGEVIDEO permissions.
    const predicates = new dataSharePredicates.DataSharePredicates();
    predicates.equalTo(photoAccessHelper.PhotoKeys.URI, uri);
    const result = await this.library.getAssets({ fetchColumns: [photoAccessHelper.PhotoKeys.TITLE], predicates });
    try { return result.getCount(); } finally { result.close(); }
  }
  private async deleteInGallery(uri: string): Promise<void> {
    const filename = decodeURIComponent(new url.URL(uri).pathname).split('/').pop() as string;
    const actualProductExport = !!this.albumExportTitle && this.createdUris.includes(uri) && filename === `${this.albumExportTitle}.png`;
    if (!/^E2E-[A-Za-z0-9-]+-Background-\d+\.png$/.test(filename) && !actualProductExport) {
      throw new Error('Gallery cleanup requires the exact unique filename returned by actual asset creation');
    }
    const activeBefore = await this.ownedAssetCount(uri);
    if (activeBefore !== 1) {
      throw new Error('Exact authorized asset query did not identify one real owned image before Gallery cleanup');
    }
    const gallery = 'com.huawei.hmos.photos';
    await this.context.startAbility({ bundleName: gallery, abilityName: `${gallery}.MainAbility` });
    const title = filename.slice(0, -4);
    const named = ON.text(title, MatchPattern.CONTAINS).inWindow(gallery);
    const described = ON.description(title, MatchPattern.CONTAINS).inWindow(gallery);
    // The real Gallery tree embeds the complete authorized URI in each
    // thumbnail's ID. Match through the query delimiter, not an unrelated
    // filename prefix or a guessed thumbnail position.
    const ownedThumbnails: On[] = [
      ON.id(`TimelinePage_GridItem${uri}?`, MatchPattern.STARTS_WITH).inWindow(gallery),
      ON.id(`TimelinePageGroup_GridItem${uri}?`, MatchPattern.STARTS_WITH).inWindow(gallery)
    ];
    const deadline = Date.now() + 15000;
    let selected = false;
    while (Date.now() < deadline) {
      const existingPreview = await this.ui.driver.findComponent(ON.id(`browserFocusColumn${uri}`).inWindow(gallery));
      if (existingPreview && this.valid(await existingPreview.getBounds())) { selected = true; break; }
      for (const selector of [...ownedThumbnails, named, described]) {
        const matches = await this.ui.driver.findComponents(selector);
        if (matches && matches.length === 1 && this.valid(await matches[0].getBounds())) {
          await matches[0].click(); selected = true; break;
        }
      }
      if (selected) { break; }
      await this.ui.driver.delayMs(150);
    }
    if (!selected) {
      await this.evidence('gallery-owned-filename-unobservable', true);
      throw new Error('System Gallery does not expose the exact owned URI or filename; cleanup retained the asset instead of selecting an unrelated image');
    }
    await this.ui.required(ON.id(`browserFocusColumn${uri}`).inWindow(gallery), 'actual preview names the exact owned Gallery URI');
    // These IDs were observed on the real Gallery photo toolbar and its
    // confirmation dialog. Wait for the actual preview instead of racing its
    // transition or matching an unrelated nested accessibility label.
    const deleteAction = ON.id('ToolBarButtonDelete').type('Button').inWindow(gallery);
    await this.ui.required(deleteAction, 'actual Gallery photo toolbar delete button');
    if (!await this.ui.driver.waitForIdle(500, 5000)) { throw new Error('Actual Gallery photo preview did not settle'); }
    await this.evidence('gallery-owned-photo-before-delete');
    await this.click(deleteAction, 'normal Gallery delete action for the exact owned filename');
    await this.ui.required(ON.id('advanced_dialog_button_0').text('取消').inWindow(gallery),
      'real Gallery delete cancellation action');
    await this.evidence('gallery-owned-delete-confirmation');
    await this.click(ON.id('advanced_dialog_button_1').text('删除').inWindow(gallery),
      'real Gallery deletion confirmation');
    await this.ui.dismissed(named, 'owned photo filename after real Gallery deletion');
    await this.ui.dismissed(described, 'owned photo description after real Gallery deletion');
    await this.ui.dismissed(ON.id(`browserFocusColumn${uri}`).inWindow(gallery), 'exact owned photo preview after real Gallery deletion');
    const activeAfter = await this.ownedAssetCount(uri);
    const report = new BackgroundReport(); report.phase = 'gallery-owned-asset-query';
    report.assetUris = [uri]; report.activeAssetCountBefore = activeBefore; report.activeAssetCountAfter = activeAfter;
    await this.print(report);
    if (activeAfter !== 0) {
      throw new Error('Normal Gallery deletion did not remove the exact owned URI from the actual active asset query');
    }
    await this.ui.launch();
  }
  private async decodedUri(uri: string): Promise<BackgroundImage> {
    const file = await fileIo.open(uri, fileIo.OpenMode.READ_ONLY);
    let source: image.ImageSource | undefined = undefined;
    try {
      const result = new BackgroundImage(); result.bytes = (await fileIo.stat(file.fd)).size;
      if (result.bytes <= 0 || result.bytes > 25000000) { throw new Error('Real source/gallery image is empty or exceeds 25 MB'); }
      source = image.createImageSource(file.fd); const info = await source.getImageInfo();
      result.width = info.size.width; result.height = info.size.height; result.mimeType = info.mimeType;
      if (result.width <= 0 || result.height <= 0 || result.width * result.height > 100000000) {
        throw new Error('Real source/gallery image has invalid dimensions');
      }
      return result;
    } finally { try { if (source) { await source.release(); } } finally { await fileIo.close(file); } }
  }
  private async createAsset(album: boolean = false): Promise<void> {
    await this.ui.tab(3);
    await this.ui.tap(ON.text('导入、备份与分享', MatchPattern.STARTS_WITH), 'actual transfer page for the source PNG');
    await this.ui.tap(ON.text('导出完整课表图片', MatchPattern.STARTS_WITH), 'export the actual current timetable');
    this.documentPng = await NativeSaveUi.save(this.ui, '课表-第', '.png', '课表图片已导出');
    await this.ui.driver.pressBack();
    await this.ui.required(ON.id('background-select').inWindow(BG_APP), 'settings after genuine PNG export');
    await this.unchanged('source-PNG-export');
    const options = new picker.DocumentSelectOptions(); options.maxSelectNumber = 1;
    options.fileSuffixFilters = ['PNG|.png']; options.selectMode = picker.DocumentSelectMode.FILE;
    const selected = this.start(new picker.DocumentViewPicker(this.context).select(options));
    for (const text of ['浏览', '我的手机', 'Documents']) {
      await this.ui.required(ON.type('Text').text(text), `real document browser ${text}`);
      await this.click(ON.type('Text').text(text), `real document browser ${text}`);
    }
    await this.ui.required(ON.type('Text').text(this.documentPng), 'exact document PNG exported by this run');
    await this.evidence('document-before-select');
    await this.click(ON.type('Text').text(this.documentPng), 'select the genuinely exported PNG');
    // QA24's known document picker returns after a single file selection. If a
    // different completion UI appears, retain evidence and fail instead of guessing.
    const uris = await this.finish(selected, 'official DocumentViewPicker PNG selection');
    if (uris.length !== 1) { throw new Error('Document picker did not return exactly the selected real PNG'); }
    const address = new url.URL(uris[0]);
    if (address.protocol !== 'file:' || !decodeURIComponent(address.pathname).endsWith(`/${this.documentPng}`)) {
      throw new Error('Actual DocumentViewPicker URI does not name the exact exported PNG');
    }
    const original = await this.decodedUri(uris[0]);
    if (original.mimeType !== 'image/png') { throw new Error('ImageKit did not decode the selected document as PNG'); }
    await this.unchanged('document-selection');
    // The save dialog accepts a Media Library URI or a genuine application
    // sandbox file URI. DocumentViewPicker returns a document-provider URI.
    // Copy the exact selected bytes through its real authorization; do not
    // construct a media URI or substitute a generated picture.
    this.stagingPath = `${this.context.cacheDir}/${this.title}.png`;
    const document = await fileIo.open(uris[0], fileIo.OpenMode.READ_ONLY);
    try {
      const staged = await fileIo.open(this.stagingPath, fileIo.OpenMode.CREATE | fileIo.OpenMode.WRITE_ONLY);
      try { await fileIo.copyFile(document.fd, staged.fd); await fileIo.fsync(staged.fd); }
      finally { await fileIo.close(staged); }
    } finally { await fileIo.close(document); }
    this.sourceUri = fileUri.getUriFromPath(this.stagingPath);
    const stagedImage = await this.decodedUri(this.sourceUri);
    if (stagedImage.bytes !== original.bytes || stagedImage.width !== original.width ||
      stagedImage.height !== original.height || stagedImage.mimeType !== original.mimeType) {
      throw new Error('Genuine sandbox copy did not retain the selected PNG');
    }
    if (album) { await this.createProductAlbumAsset(); return; }
    const config: photoAccessHelper.PhotoCreationConfig = {
      title: this.title, fileNameExtension: 'png', photoType: photoAccessHelper.PhotoType.IMAGE,
      subtype: photoAccessHelper.PhotoSubtype.DEFAULT
    };
    const creation = this.start(this.library.showAssetsCreationDialog([this.sourceUri], [config]));
    // Capture all URIs from this one request even if a later validation fails,
    // so finally can delete only assets genuinely created by this request.
    await this.nativeConfirmation(creation, false);
    this.createdUris = (await this.finish(creation, 'actual system photo creation')).slice();
    if (this.createdUris.length !== 1) { throw new Error('System creation did not authorize exactly one real gallery asset'); }
    this.assertOwnedUris();
    const source = await fileIo.open(this.sourceUri, fileIo.OpenMode.READ_ONLY);
    try {
      const destination = await fileIo.open(this.createdUris[0], fileIo.OpenMode.WRITE_ONLY);
      try { await fileIo.copyFile(source.fd, destination.fd); await fileIo.fsync(destination.fd); }
      finally { await fileIo.close(destination); }
    } finally { await fileIo.close(source); }
    // The creation dialog grants writing. Reading is deliberately left to the
    // product's actual PhotoViewPicker authorization, rather than assuming it.
    const report = new BackgroundReport(); report.phase = 'gallery-created'; report.title = this.title;
    report.assetUris = this.createdUris.slice(); report.bytes = original.bytes;
    report.width = original.width; report.height = original.height; report.mimeType = original.mimeType; await this.print(report);
    await this.unchanged('gallery-creation');
  }
  private async createProductAlbumAsset(): Promise<void> {
    // The source above came from the real document export. The product now
    // independently renders and saves its own image through the actual UI.
    this.pending = null;
    await this.ui.tab(3);
    await this.ui.tap(ON.text('导入、备份与分享', MatchPattern.STARTS_WITH), 'actual product album export page');
    await this.ui.tap(ON.text('保存课表图片到相册', MatchPattern.STARTS_WITH), 'actual product album save cancellation');
    await this.nativeConfirmation(null, false, false);
    await this.ui.required(ON.id('status-message').text('已取消保存到相册'), 'product confirms actual system save cancellation');
    await this.unchanged('product-album-cancel');
    const started = Date.now();
    await this.ui.tap(ON.text('保存课表图片到相册', MatchPattern.STARTS_WITH), 'actual product album save');
    await this.nativeConfirmation(null, false);
    const saved = await this.ui.required(ON.id('status-message').text('已保存到相册：', MatchPattern.STARTS_WITH), 'product confirms completed native album writing');
    const filename = (await saved.getText()).substring('已保存到相册：'.length);
    const match = /^课表-第([1-9]\d?)周-(\d{13})\.png$/.exec(filename);
    if (!match || Number(match[1]) > 52 || Number(match[2]) < started || Number(match[2]) > Date.now() ||
      !this.documentPng.startsWith(`课表-第${match[1]}周-`)) { throw new Error('Actual saved album filename does not identify this operation and the same exported week'); }
    this.albumExportTitle = filename.slice(0, -4); this.title = this.albumExportTitle;
    await this.ui.tap(ON.text('查看刚保存的课表图片', MatchPattern.STARTS_WITH), 'product opens its own actual saved album photo');
    await this.ui.required(ON.text(filename).inWindow('com.huawei.hmos.hipreview'), 'actual system image viewer names this exact saved PNG');
    await this.evidence('product-album-system-viewer');
    await this.ui.driver.pressBack();
    await this.openOwnAlbumInGallery(filename);
    await this.returnToProductNavigation(); await this.unchanged('product-album-save-open-return');
  }

  private async openOwnAlbumInGallery(filename: string): Promise<void> {
    const gallery = 'com.huawei.hmos.photos'; const prefix = 'browserFocusColumn';
    // A system viewer may return to Gallery instead of the calling app. A
    // normal app foreground return is required before its context may launch
    // another ability; background start permission is never assumed.
    await this.returnToProductNavigation();
    await this.context.startAbility({ bundleName: gallery, abilityName: `${gallery}.MainAbility` });
    // The implicit viewer above is a separate system application. Open Gallery
    // normally, and locate only the exact freshly saved filename in its real
    // URI-bearing thumbnail ID before reading that photo's actual preview URI.
    const deadline = Date.now() + 15000; let thumbnailId = '';
    while (!thumbnailId && Date.now() < deadline) {
      const found: string[] = []; const observedUris: string[] = [];
      for (const itemPrefix of ['TimelinePage_GridItem', 'TimelinePageGroup_GridItem']) {
        const items = await this.ui.driver.findComponents(ON.id(`${itemPrefix}file://media/Photo/`, MatchPattern.STARTS_WITH).inWindow(gallery));
        if (!items) { continue; }
        for (const item of items) {
          const id = await item.getId(); const address = new url.URL(id.substring(itemPrefix.length));
          address.search = ''; address.hash = ''; const normalized = address.toString();
          if (decodeURIComponent(address.pathname).split('/').pop() === filename && this.valid(await item.getBounds()) && !observedUris.includes(normalized)) {
            observedUris.push(normalized); found.push(id);
          }
        }
      }
      if (found.length > 1) { throw new Error('Actual Gallery has ambiguous thumbnails for the exact new product filename'); }
      if (found.length === 1) { thumbnailId = found[0]; }
      else { await this.ui.driver.delayMs(150); }
    }
    if (!thumbnailId) { throw new Error('Actual Gallery does not expose a URI-bearing thumbnail for this exact saved product filename'); }
    await this.click(ON.id(thumbnailId).inWindow(gallery), 'open only the actual newly saved product image in Gallery');
    const preview = await this.ui.required(ON.id(`${prefix}file://media/Photo/`, MatchPattern.STARTS_WITH).inWindow(gallery), 'actual Gallery preview of product-saved photo');
    const uri = (await preview.getId()).substring(prefix.length); const parsed = new url.URL(uri);
    if (parsed.protocol !== 'file:' || parsed.hostname !== 'media' ||
      decodeURIComponent(parsed.pathname).split('/').pop() !== filename) { throw new Error('Actual Gallery preview does not identify the exact newly saved product filename'); }
    this.createdUris = [uri]; this.assertOwnedUris();
    await this.evidence('product-album-saved-and-opened');
  }

  async runAlbumRecovery(): Promise<void> {
    const title = abilityDelegatorRegistry.getArguments().parameters['-s e2eAlbumTitle'];
    const match = title ? /^课表-第([1-9]\d?)周-\d{13}$/.exec(title) : null;
    if (!match || Number(match[1]) > 52) { throw new Error('Album recovery requires the exact title logged by the explicit prior real product save'); }
    this.albumExportTitle = title; this.title = title;
    await this.openOwnAlbumInGallery(`${title}.png`);
    await this.returnToProductNavigation(); await this.unchanged('explicit-owned-album-recovery-ready');
  }

  private async returnToProductNavigation(): Promise<void> {
    await abilityDelegatorRegistry.getAbilityDelegator().startAbility({ bundleName: BG_APP, moduleName: 'entry', abilityName: 'EntryAbility' });
    const title = await this.ui.required(ON.id('page-title').inWindow(BG_APP), 'normal product foreground after external image or Gallery');
    if (await title.getText() === '导入与分享') { await this.ui.driver.pressBack(); }
    await this.ui.required(ON.id('tab-0'), 'normal product navigation after external image return');
  }

  private assertOwnedUris(): void {
    for (const uri of this.createdUris) {
      const address = new url.URL(uri);
      if (!uri || uri === this.sourceUri || address.protocol !== 'file:' || address.hostname !== 'media') {
        throw new Error('Refuse to write/delete a URI outside the actual gallery creation result');
      }
    }
  }
  private async appSettled(): Promise<void> {
    const deadline = Date.now() + 30000;
    while (Date.now() < deadline) {
      const busy = await this.ui.driver.findComponent(ON.type('Progress').inWindow(BG_APP));
      if (!busy && !await this.photoSurface()) {
        // Clearing a background removes its controls and can leave the settings
        // scroll below the picker entry once several history rows exist.
        // Return through the actual native scroll before asserting readiness.
        await this.ui.seek(ON.id('background-select').enabled(true).inWindow(BG_APP), 'interactive background selection after normal settings scroll');
        if (!await this.ui.driver.waitForIdle(500, 5000)) { throw new Error('Background persistence UI did not settle'); }
        this.photoPickerOpen = false; return;
      }
      await this.ui.driver.delayMs(150);
    }
    throw new Error('Actual photo selection/conversion/persistence did not return to interactive settings');
  }
  private async openPhotos(): Promise<void> {
    await this.ui.tab(3);
    this.photoPickerOpen = true;
    await this.ui.tap(ON.id('background-select').enabled(true).inWindow(BG_APP), 'real background-select immediate-persistence entry');
    const deadline = Date.now() + 15000;
    while (!await this.photoSurface()) {
      if (Date.now() >= deadline) {
        await this.evidence('unknown-photo-picker', true); throw new Error('No observed actual PhotoViewPicker surface');
      }
      await this.ui.driver.delayMs(150);
    }
  }
  private async chooseOwnPhoto(): Promise<void> {
    const selectors: On[] = [ON.text(this.title, MatchPattern.CONTAINS),
      ON.description(this.title, MatchPattern.CONTAINS)];
    const found: On[] = []; const boundsKeys: string[] = [];
    for (const selector of selectors) {
      const nodes = await this.ui.driver.findComponents(selector);
      if (!nodes) { continue; }
      for (const node of nodes) {
        const bounds = await node.getBounds(); const key = JSON.stringify(bounds);
        if (!this.valid(bounds) || !await node.isEnabled() || boundsKeys.includes(key)) { continue; }
        boundsKeys.push(key); found.push(selector);
      }
    }
    let singlePhoto: Component | null = null;
    if (found.length === 0 && this.createdUris.length === 1) {
      // QA24 exposes no filename on the thumbnail. Its real native picker has
      // one camera tile and one photo tile in this controlled fixture. Exclude
      // the camera by its actual label and require one unique square photo.
      // The selected content is independently compared to the source PNG below.
      const camera = await this.ui.driver.findComponent(ON.type('Text').text('拍照'));
      const root = await this.ui.driver.findComponent(ON.id('photo_grid_base'));
      const cells = await this.ui.driver.findComponents(ON.type('GridItem'));
      if (camera && root && cells) {
        const cameraBounds = await camera.getBounds(); const area = await root.getBounds(); const candidates: Component[] = [];
        for (const cell of cells) {
          const bounds = await cell.getBounds(); const width = bounds.right - bounds.left; const height = bounds.bottom - bounds.top;
          if (width < (area.right - area.left) * 0.2 || width > (area.right - area.left) * 0.3 ||
            height <= 0 || Math.abs(width / height - 1) > 0.05 || !await cell.isEnabled()) { continue; }
          if (cameraBounds.left >= bounds.left && cameraBounds.right <= bounds.right &&
            cameraBounds.top >= bounds.top && cameraBounds.bottom <= bounds.bottom) { continue; }
          candidates.push(cell);
        }
        if (candidates.length === 1) { singlePhoto = candidates[0]; }
      }
    }
    if (found.length !== 1 && !singlePhoto) {
      await this.evidence('own-photo-not-unique', true);
      throw new Error('PhotoViewPicker does not expose one actionable asset with the actual unique E2E filename; no unrelated thumbnail was clicked');
    }
    await this.evidence('photo-before-select'); this.photoSelected = true;
    if (singlePhoto) { await singlePhoto.click(); }
    else { await this.click(found[0], 'actual uniquely named E2E gallery image'); }
    const deadline = Date.now() + 15000; let completed = false;
    while (Date.now() < deadline) {
      if (!await this.photoSurface()) { await this.appSettled(); return; }
      const preview = await this.ui.driver.findComponent(ON.id('image_pixmap'));
      const previewTitle = await this.ui.driver.findComponent(ON.text('所有照片'));
      if (!completed && preview && previewTitle) {
        const complete = await this.ui.driver.findComponents(ON.text('完成'));
        if (complete && complete.length === 1) {
          await this.click(ON.text('完成'), 'observed single-photo preview completion'); completed = true;
        }
      }
      const selected = await this.ui.driver.findComponent(ON.text('已选', MatchPattern.STARTS_WITH));
      const text = selected ? (await selected.getText()).replace(/\s+/g, '') : '';
      if (!completed && /^已选[（(]1[)）]$/.test(text)) {
        const complete = await this.ui.driver.findComponents(ON.text('完成', MatchPattern.STARTS_WITH));
        if (complete && complete.length === 1) {
          const label = await complete[0].getText();
          if (label === '完成' || /^完成\s*[（(]1[)）]$/.test(label)) {
            await this.click(ON.text(label), 'actual one-photo picker completion'); completed = true;
          }
        }
      }
      await this.ui.driver.delayMs(150);
    }
    await this.evidence('unknown-photo-completion', true);
    throw new Error('The unique asset was clicked but native picker completion was not proved; no app Settings Save button was used');
  }
  private async verifyStoredImage(): Promise<void> {
    const actual = SnapshotCodec.decode(await this.raw()); const value = actual.settings.customBgImage;
    if (!value.startsWith(JPEG_PREFIX)) { throw new Error('UI selection did not persist a portable JPEG data URI'); }
    this.ownBackground = value;
    if (!this.ownedHistoryValues.includes(value)) { this.ownedHistoryValues.push(value); }
    await this.sameBusiness(actual, true);
    const bytes = new util.Base64Helper().decodeSync(value.substring(JPEG_PREFIX.length));
    if (bytes.byteLength <= 0 || bytes.byteLength > 450000 || value.length > 700000) {
      throw new Error('Actual persisted background exceeds production byte limits');
    }
    const source = image.createImageSource(bytes.buffer as ArrayBuffer);
    try {
      const info = await source.getImageInfo();
      if (info.mimeType !== 'image/jpeg' || info.size.width <= 0 || info.size.height <= 0 ||
        Math.max(info.size.width, info.size.height) > 1400) { throw new Error('Persisted JPEG format/dimensions exceed production limits'); }
      const pixels = await source.createPixelMap();
      try { if (pixels.getPixelBytesNumber() <= 0) { throw new Error('ImageKit did not decode real background pixels'); } }
      finally { await pixels.release(); }
      const rgba = await source.createPixelMap({ desiredPixelFormat: image.PixelMapFormat.RGBA_8888 });
      const originalFile = await fileIo.open(this.sourceUri, fileIo.OpenMode.READ_ONLY);
      const originalSource = image.createImageSource(originalFile.fd);
      try {
        const reference = await originalSource.createPixelMap({ desiredSize: info.size, desiredPixelFormat: image.PixelMapFormat.RGBA_8888 });
        try {
          const actualBytes = new ArrayBuffer(info.size.width * info.size.height * 4);
          const expectedBytes = new ArrayBuffer(info.size.width * info.size.height * 4);
          await rgba.readPixelsToBuffer(actualBytes); await reference.readPixelsToBuffer(expectedBytes);
          const actualRgba = new Uint8Array(actualBytes); const expectedRgba = new Uint8Array(expectedBytes);
          let difference = 0; let samples = 0;
          for (let offset = 0; offset < actualRgba.length; offset += 4 * 137) {
            for (let channel = 0; channel < 3; channel++) {
              difference += Math.abs(actualRgba[offset + channel] - expectedRgba[offset + channel]); samples++;
            }
          }
          const report = new BackgroundReport(); report.phase = 'actual-selected-image-content';
          report.pixelMeanError = difference / samples; report.pixelSamples = samples; await this.print(report);
          if (samples < 1000 || report.pixelMeanError > 8) {
            throw new Error('Persisted selected image pixels do not match the actual source PNG within JPEG tolerance');
          }
        } finally { await reference.release(); }
      } finally {
        try { await rgba.release(); } finally {
          try { await originalSource.release(); } finally { await fileIo.close(originalFile); }
        }
      }
      const report = new BackgroundReport(); report.phase = 'background-persisted'; report.bytes = bytes.byteLength;
      report.width = info.size.width; report.height = info.size.height; report.mimeType = info.mimeType;
      report.compatibleBusinessEqual = true; report.vaultUnchanged = true; await this.print(report);
    } finally { await source.release(); }
    await this.ui.required(ON.id('status-message').text('课表背景已保存', MatchPattern.STARTS_WITH).inWindow(BG_APP),
      'actual immediate background persistence acknowledgement');
  }
  private async homeImage(): Promise<void> {
    await this.ui.tab(0); const focused = await this.ui.driver.findWindow({ focused: true });
    if (!focused) { throw new Error('Home has no real window'); }
    const area = await focused.getBounds(); const deadline = Date.now() + 10000; let validSince = 0;
    while (Date.now() < deadline) {
      const status = await this.ui.driver.findComponent(ON.id('system-status').inWindow(BG_APP));
      if (status && (await status.getText()).includes('背景图片读取失败')) { throw new Error('Actual Home Image reported background read failure'); }
      const images = await this.ui.driver.findComponents(ON.type('Image').inWindow(BG_APP));
      const large: Rect[] = [];
      if (images) {
        for (const component of images) {
          const bounds = await component.getBounds();
          if (this.valid(bounds) && bounds.right - bounds.left >= (area.right - area.left) * 0.8 &&
            bounds.bottom - bounds.top >= (area.bottom - area.top) * 0.8) { large.push(bounds); }
        }
      }
      if (large.length === 1) {
        if (!validSince) { validSince = Date.now(); }
        if (Date.now() - validSince >= 700) {
          const report = new BackgroundReport(); report.phase = 'home-large-image'; report.bounds = large[0]; await this.print(report);
          await this.evidence('home-with-background'); await this.sameBusiness(SnapshotCodec.decode(await this.raw()), true); return;
        }
      } else { validSince = 0; }
      await this.ui.driver.delayMs(150);
    }
    await this.evidence('home-image-unobservable', true);
    throw new Error('No unique actual Home Image with large positive bounds; accessibility-hidden Image was not assumed rendered');
  }
  private async clearOwnBackground(): Promise<void> {
    const actual = SnapshotCodec.decode(await this.raw()); await this.sameBusiness(actual, true);
    if (actual.settings.customBgImage) {
      if (!this.photoSelected || (this.ownBackground && actual.settings.customBgImage !== this.ownBackground)) {
        throw new Error('Refuse to clear a background not attributable to this run');
      }
      await this.ui.tab(3);
      await this.ui.tap(ON.id('background-clear').enabled(true).inWindow(BG_APP), 'normal background-clear immediate persistence');
      await this.appSettled();
    }
    const restored = SnapshotCodec.decode(await this.raw());
    if (restored.settings.customBgImage !== '') { throw new Error('Normal UI clear did not restore the empty background'); }
    await this.sameBusiness(restored, false);
  }
  private async verifyOwnHistory(expectedId: number = 0): Promise<void> {
    const records = await BackgroundHistory.list(this.context);
    if (records.length !== 1 || records[0].value !== this.ownBackground || (expectedId && records[0].id !== expectedId)) {
      throw new Error('Actual native history did not retain exactly the selected JPEG, or selecting it again created a duplicate');
    }
    this.ownHistoryId = records[0].id;
    await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_BACKGROUND_HISTORY] records=1 actualId=${this.ownHistoryId} selectedJpegEqual=true duplicateSelection=${expectedId > 0}`);
  }
  private async historyReuseAndRemoval(): Promise<void> {
    await this.clearOwnBackground(); await this.ui.tab(3);
    await this.verifyOwnHistory(this.ownHistoryId);
    await this.ui.tap(ON.id(`background-history-use-${this.ownHistoryId}`), 'normal native history reuse'); await this.appSettled();
    if (SnapshotCodec.decode(await this.raw()).settings.customBgImage !== this.ownBackground) { throw new Error('History reuse did not restore the exact selected portable JPEG'); }
    await this.sameBusiness(SnapshotCodec.decode(await this.raw()), true); await this.homeImage(); await this.ui.tab(3);
    const withBackground = await this.raw();
    await this.ui.tap(ON.id(`background-history-remove-${this.ownHistoryId}`), 'request own history removal');
    await this.ui.required(ON.text('移除这条背景历史？'), 'actual history removal confirmation');
    await this.ui.tap(ON.text('保留'), 'cancel native history removal');
    await this.ui.dismissed(ON.text('移除这条背景历史？'), 'canceled history removal'); await this.verifyOwnHistory(this.ownHistoryId);
    if (await this.raw() !== withBackground) { throw new Error('Canceled history removal changed current or other business data'); }
    await this.ui.tap(ON.id(`background-history-remove-${this.ownHistoryId}`), 'request own history removal again');
    await this.ui.tap(ON.text('确认移除'), 'confirm only this real history record removal'); await this.appSettled();
    if ((await BackgroundHistory.list(this.context)).length || await this.raw() !== withBackground) {
      throw new Error('Removing history deleted the current background or failed to remove its own local record');
    }
    await this.homeImage();
    await abilityDelegatorRegistry.getAbilityDelegator().print('[E2E_BACKGROUND_HISTORY_REUSED] exactJpeg=true canceledRemovalRetained=true confirmedRemovalRetainsCurrentBackground=true');
  }
  private async restoreOwnHistory(): Promise<void> {
    if (!this.historyCaptured) { return; }
    const current = await BackgroundHistory.list(this.context);
    const added = current.filter((record: BackgroundRecord): boolean =>
      !this.originalHistory.some((before: BackgroundRecord): boolean => before.id === record.id));
    if (added.some((record: BackgroundRecord): boolean => !this.ownedHistoryValues.includes(record.value))) {
      throw new Error('History cleanup found an unattributable record and will not remove it');
    }
    for (const record of added) {
      await this.ui.tab(3); await this.ui.tap(ON.id(`background-history-remove-${record.id}`), 'remove only the actual owned history record during cleanup');
      await this.ui.tap(ON.text('确认移除'), 'confirm owned history cleanup'); await this.appSettled();
    }
    if (JSON.stringify(await BackgroundHistory.list(this.context)) !== JSON.stringify(this.originalHistory)) {
      throw new Error('Background test did not restore complete actual history records');
    }
  }
  async run(album: boolean = false): Promise<void> {
    this.originalHistory = await BackgroundHistory.list(this.context); this.historyCaptured = true;
    if (this.originalHistory.length) { throw new Error('This gallery/history acceptance requires an actual empty history; existing user history is never cleared'); }
    await this.recoverOwnedPhoto();
    await this.createAsset(album);
    await this.openPhotos(); await this.evidence('photo-before-cancel');
    await this.ui.driver.pressBack(); await this.appSettled(); await this.unchanged('PhotoViewPicker-cancel');
    await this.openPhotos(); await this.chooseOwnPhoto(); await this.verifyStoredImage(); await this.homeImage();
    await this.verifyOwnHistory(); const firstHistoryId = this.ownHistoryId;
    await this.openPhotos(); await this.chooseOwnPhoto(); await this.verifyStoredImage(); await this.verifyOwnHistory(firstHistoryId);
    await this.historyReuseAndRemoval();
    await this.clearOwnBackground(); await this.ui.tab(0);
    const focused = await this.ui.driver.findWindow({ focused: true });
    if (!focused) { throw new Error('Restored Home has no actual window'); }
    const area = await focused.getBounds();
    const remaining = await this.ui.driver.findComponents(ON.type('Image').inWindow(BG_APP));
    if (remaining) {
      for (const component of remaining) {
        const bounds = await component.getBounds();
        if (this.valid(bounds) && bounds.right - bounds.left >= (area.right - area.left) * 0.8 &&
          bounds.bottom - bounds.top >= (area.bottom - area.top) * 0.8) {
          throw new Error('Large Home background Image remained after normal UI clear');
        }
      }
    }
    await this.evidence('home-after-clear');
  }
  async runLimit(): Promise<void> {
    this.originalHistory = await BackgroundHistory.list(this.context); this.historyCaptured = true;
    if (this.originalHistory.length || this.before.settings.maxWeek < 11) {
      throw new Error('History capacity acceptance requires an actually empty history and eleven available weeks; no user records are cleared');
    }
    const expected: BackgroundRecord[] = [];
    for (let week = 1; week <= 11; week++) {
      await this.capacitySelection(week, expected);
    }
    await this.reuseRetainedCapacity(expected);
  }

  private async capacitySelection(week: number, expected: BackgroundRecord[]): Promise<void> {
      await this.ui.tab(0); await this.ui.tap(ON.id('week-picker'), 'choose the actual export week');
      await this.ui.tap(ON.type('Button').text(week.toString()).inWindow(BG_APP), `actual week ${week}`);
      await this.ui.required(ON.id('week-picker').text(`第 ${week} 周  ﹀`), 'selected real timetable week');
      this.title = this.ui.name(`Background-${Date.now()}`); this.movedToTrash = false;
      await this.createAsset(); await this.openPhotos(); await this.chooseOwnPhoto(); await this.verifyStoredImage();
      const records = await BackgroundHistory.list(this.context);
      const newest = records.find((record: BackgroundRecord): boolean => record.value === this.ownBackground);
      if (!newest || expected.some((record: BackgroundRecord): boolean => record.id === newest.id || record.value === newest.value)) {
        throw new Error('Distinct actual week exports did not produce distinct selected native history records');
      }
      expected.unshift(newest);
      if (expected.length > 10) { expected.pop(); }
      if (JSON.stringify(records) !== JSON.stringify(expected)) {
        throw new Error('Native history did not keep exactly the ten newest genuine selections in order');
      }
      if (!this.historyObserver) {
        this.historyObserver = await relationalStore.getRdbStore(this.context, {
          name: 'background-history.db', securityLevel: relationalStore.SecurityLevel.S2
        });
      }
      // Read the actual complete native table independently. The product list
      // has LIMIT 10, so that list alone cannot prove physical eviction.
      const rows = await this.historyObserver.querySql('SELECT id FROM background_history ORDER BY recency DESC, id DESC');
      const physicalIds: number[] = [];
      try { while (rows.goToNextRow()) { physicalIds.push(rows.getLong(rows.getColumnIndex('id'))); } }
      finally { rows.close(); }
      if (JSON.stringify(physicalIds) !== JSON.stringify(expected.map((record: BackgroundRecord): number => record.id))) {
        throw new Error('The complete native SQLite table retained extra rows or physically evicted the wrong genuine image');
      }
      await this.evidence(`history-capacity-${week}`);
      await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_BACKGROUND_CAPACITY] actualWeek=${week} selectedCount=${week} storedCount=${records.length} physicalRows=${physicalIds.length} newestFirst=true oldestEvicted=${week === 11}`);
      await this.clearOwnBackground();
      for (const uri of this.createdUris) { await this.deleteInGallery(uri); }
      this.createdUris = []; this.movedToTrash = true;
      // The real creation/selection result has now been consumed and every
      // returned own asset was independently confirmed absent. Do not let
      // final cleanup rediscover that completed result as a pending asset.
      this.pending = null;
      if (this.stagingPath) { await fileIo.unlink(this.stagingPath); this.stagingPath = ''; }
      if (JSON.stringify(await BackgroundHistory.list(this.context)) !== JSON.stringify(expected)) {
        throw new Error('Deleting the original owned Gallery asset changed portable background history');
      }
      await this.unchanged(`history-capacity-${week}-current-background-cleared`);
  }

  private async reuseRetainedCapacity(expected: BackgroundRecord[]): Promise<void> {
    await this.ui.tab(3);
    const chosen = expected[expected.length - 1];
    await this.ui.tap(ON.id(`background-history-use-${chosen.id}`), 'reuse retained history after deleting its original Gallery asset');
    await this.appSettled(); this.ownBackground = chosen.value;
    if (SnapshotCodec.decode(await this.raw()).settings.customBgImage !== chosen.value) {
      throw new Error('A retained history image was not reusable after deletion of its original Gallery asset');
    }
    await this.homeImage();
    await abilityDelegatorRegistry.getAbilityDelegator().print('[E2E_BACKGROUND_CAPACITY_REUSED] originalGalleryAssetsDeleted=true retainedImageExact=true elevenSelectionsKeepTen=true');
  }

  private capacityPath(): string { return `${this.context.filesDir}/e2e-${this.ui.run}-background-capacity-state.json`; }

  private async writeCapacityState(): Promise<void> {
    if (!this.capacityState) { throw new Error('Actual capacity evidence is missing'); }
    const bytes = new util.TextEncoder().encodeInto(JSON.stringify(this.capacityState));
    const file = await fileIo.open(this.capacityPath(), fileIo.OpenMode.CREATE | fileIo.OpenMode.TRUNC | fileIo.OpenMode.WRITE_ONLY);
    try {
      let offset = 0;
      while (offset < bytes.length) {
        const count = await fileIo.write(file.fd, bytes.buffer.slice(offset));
        if (count <= 0) { throw new Error('Actual capacity evidence was not completely written'); } offset += count;
      }
      await fileIo.fsync(file.fd);
    } finally { await fileIo.close(file); }
  }

  async runLimitStep(): Promise<void> {
    const stepText = abilityDelegatorRegistry.getArguments().parameters['-s e2eBgStep'];
    if (!stepText || !/^(?:[1-9]|10|11)$/.test(stepText)) { throw new Error('Capacity step must identify one actual selection from 1 through 11'); }
    const step = Number(stepText);
    if (this.session.token || this.session.uid || this.before.settings.maxWeek < 11) {
      throw new Error('Restart capacity acceptance requires the actual logged-out baseline with eleven selectable weeks');
    }
    const exists = await fileIo.access(this.capacityPath());
    if (step === 1) {
      if (exists || (await BackgroundHistory.list(this.context)).length) { throw new Error('First capacity step requires a fresh run ID and the actual empty history; no existing history is cleared'); }
      this.capacityState = new BackgroundCapacityState(); this.capacityState.run = this.ui.run;
      this.capacityState.raw = this.originalRaw; this.capacityState.session = JSON.stringify(this.session);
    } else {
      if (!exists || (await fileIo.stat(this.capacityPath())).size > 9000000) { throw new Error('Actual prior capacity evidence is missing or oversized'); }
      const state = JSON.parse(await fileIo.readText(this.capacityPath())) as BackgroundCapacityState;
      if (state.run !== this.ui.run || state.finished || state.step !== step - 1 || state.raw !== this.originalRaw ||
        state.session !== JSON.stringify(this.session) || !Array.isArray(state.expected) || !Array.isArray(state.owned) ||
        state.expected.length !== Math.min(10, step - 1) || state.owned.length !== step - 1 ||
        state.owned.some((record: BackgroundRecord): boolean => !Number.isSafeInteger(record.id) || record.id <= 0 ||
          !record.value.startsWith(JPEG_PREFIX) || record.value.length > 700000)) {
        throw new Error('The actual prior capacity evidence does not match this run, step or complete baseline');
      }
      if (JSON.stringify(await BackgroundHistory.list(this.context)) !== JSON.stringify(state.expected)) {
        throw new Error('Actual native history changed across the normal process restart; no selection was attempted');
      }
      this.capacityState = state;
      await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_BACKGROUND_CAPACITY_RESTART] step=${step} actualPriorRecords=${state.expected.length} exactJpegsAndIdsRetained=true`);
    }
    this.originalHistory = []; this.historyCaptured = true;
    this.ownedHistoryValues = this.capacityState.owned.map((record: BackgroundRecord): string => record.value);
    await this.capacitySelection(step, this.capacityState.expected);
    this.capacityState.owned.push(this.capacityState.expected[0]); this.capacityState.step = step;
    await this.writeCapacityState();
    if (step === 11) { await this.reuseRetainedCapacity(this.capacityState.expected); }
    else { this.preserveCapacityHistory = true; }
  }

  async releaseCapacityStep(): Promise<void> {
    if (!this.preserveCapacityHistory || this.createdUris.length || this.photoPickerOpen || await this.raw() !== this.originalRaw) {
      throw new Error('Capacity step was not complete enough to retain its explicitly owned history for restart');
    }
    if (this.historyObserver) { await this.historyObserver.close(); this.historyObserver = undefined; }
    await this.library.release();
  }

  async finishCapacitySeries(): Promise<void> {
    if (this.capacityState && this.capacityState.step === 11) {
      this.capacityState.finished = true; await this.writeCapacityState();
      await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_BACKGROUND_CAPACITY_SERIES_COMPLETE] actualSelections=11 exactNativeRows=10 oldestEvicted=true normalRestartBetweenSteps=true exactBaselineAndEmptyHistoryRestored=true`);
    }
  }
  async runRecovery(): Promise<void> {
    const args = abilityDelegatorRegistry.getArguments().parameters;
    const idsText = args['-s e2eOwnedHistoryIds'];
    if (!idsText || !/^[1-9]\d*(?:-[1-9]\d*)*$/.test(idsText)) { throw new Error('Recovery requires explicitly identified own positive history IDs'); }
    const ids = idsText.split('-').map((value: string): number => Number(value));
    if (new Set(ids).size !== ids.length || ids.some((id: number): boolean => !Number.isSafeInteger(id))) { throw new Error('Recovery history IDs are invalid'); }
    const records = await BackgroundHistory.list(this.context);
    if (records.some((record: BackgroundRecord): boolean => !ids.includes(record.id))) {
      throw new Error('Recovery found an unrelated history record; no record will be removed');
    }
    for (const record of records) {
      await this.ui.tab(3); await this.ui.tap(ON.id(`background-history-remove-${record.id}`), 'request removal of only the explicitly identified own test record');
      await this.ui.required(ON.text('移除这条背景历史？'), 'real owned history recovery confirmation');
      await this.ui.tap(ON.text('确认移除'), 'normal owned history recovery'); await this.appSettled();
    }
    if ((await BackgroundHistory.list(this.context)).length) { throw new Error('Explicit own history recovery did not leave the original empty history'); }
    await this.recoverOwnedPhoto(); await this.ui.tab(0); await this.unchanged('explicit-owned-history-and-photo-recovery');
  }
  async cleanup(): Promise<void> {
    const errors: Error[] = [];
    try {
      if (this.pending && !this.pending.done) {
        await this.ui.driver.pressBack(); await this.finish(this.pending, 'cancel unfinished own native dialog');
      }
      if (this.photoPickerOpen) {
        for (let level = 0; level < 3; level++) {
          if (!await this.photoSurface()) { break; }
          await this.ui.driver.pressBack(); await this.ui.driver.delayMs(400);
        }
        await this.appSettled();
      }
      // A creation response can arrive just as a UI assertion fails. Retain its
      // real returned URIs before cleanup; never reconstruct or query others.
      if (!this.createdUris.length && this.pending && this.pending.done && !this.pending.error && this.sourceUri) {
        for (const uri of this.pending.uris) {
          if (uri !== this.sourceUri && new url.URL(uri).hostname === 'media') { this.createdUris.push(uri); }
        }
      }
    } catch (error) { errors.push(error as Error); }
    try {
      if (this.albumExportTitle && !this.createdUris.length) { await this.openOwnAlbumInGallery(`${this.albumExportTitle}.png`); }
      if (await this.focusedBundle() !== BG_APP) {
        if (await this.focusedBundle() === 'com.huawei.hmos.hipreview') {
          await this.ui.driver.pressBack();
        }
        const cancel = ON.id('advanced_dialog_button_0').text('取消').inWindow('com.huawei.hmos.photos');
        if (await this.ui.driver.findComponent(cancel)) { await this.click(cancel, 'cancel the observed own Gallery deletion dialog before returning'); }
        await this.returnToProductNavigation();
      }
    } catch (error) { errors.push(error as Error); }
    try { await this.clearOwnBackground(); } catch (error) { errors.push(error as Error); }
    try { await this.restoreOwnHistory(); } catch (error) { errors.push(error as Error); }
    try { if (this.historyObserver) { await this.historyObserver.close(); this.historyObserver = undefined; } }
    catch (error) { errors.push(error as Error); }
    try {
      if (this.createdUris.length) {
        this.assertOwnedUris();
        for (const uri of this.createdUris) {
          await this.deleteInGallery(uri);
        }
        this.movedToTrash = true;
      }
    } catch (error) { errors.push(error as Error); }
    try { await this.library.release(); } catch (error) { errors.push(error as Error); }
    try { if (this.stagingPath) { await fileIo.unlink(this.stagingPath); } }
    catch (error) { errors.push(error as Error); }
    let baselineRestored = false; let rawUnchanged = false;
    try {
      const raw = await this.raw(); await this.sameBusiness(SnapshotCodec.decode(raw), false);
      baselineRestored = true; rawUnchanged = raw === this.originalRaw;
    }
    catch (error) { errors.push(error as Error); }
    const report = new BackgroundReport(); report.phase = 'cleanup'; report.assetUris = this.createdUris.slice();
    report.assetMovedToTrash = this.movedToTrash; report.compatibleBusinessEqual = baselineRestored;
    report.vaultUnchanged = baselineRestored; report.preferencesUnchanged = rawUnchanged;
    report.error = errors.map((error: Error): string => {
      const code = (error as BusinessError).code;
      return `${typeof code === 'number' ? code.toString() : 'Error'}: ${error.message}`;
    }).join('\n'); await this.print(report);
    if (errors.length) { throw new Error(errors.map((error: Error): string => error.stack || error.message).join('\n')); }
    if (this.createdUris.length && !this.movedToTrash) { throw new Error('Own gallery asset cleanup was not proved'); }
  }
}

export default function backgroundTest(): void {
  describe('YunshuAlbumRecovery', (): void => {
    it('normal_UI_cleanup_of_only_the_exact_prior_product_album_title', 0, async (): Promise<void> => {
      await backgroundAcceptance('album-recovery');
    });
  });
  describe('YunshuAlbumExport', (): void => {
    it('real_product_album_cancel_save_open_picker_content_comparison_and_owned_photo_cleanup', 0, async (): Promise<void> => {
      await backgroundAcceptance('album');
    });
  });
  describe('YunshuBackground', (): void => {
    it('real_exported_PNG_to_gallery_picker_cancel_background_render_clear_and_own_asset_cleanup', 0, async (): Promise<void> => {
      await backgroundAcceptance('normal');
    });
  });
  describe('YunshuBackgroundHistoryLimit', (): void => {
    it('eleven_real_week_exports_native_picker_ten_newest_history_and_reuse_after_gallery_deletion', 0, async (): Promise<void> => {
      await backgroundAcceptance('limit');
    });
  });
  describe('YunshuBackgroundRecovery', (): void => {
    it('normal_UI_recovery_of_explicit_own_history_ids_and_exact_prior_photo_only', 0, async (): Promise<void> => {
      await backgroundAcceptance('recovery');
    });
  });
  describe('YunshuBackgroundCapacityStep', (): void => {
    it('one_real_selection_with_exact_cross_process_history_and_physical_table_verification', 0, async (): Promise<void> => {
      await backgroundAcceptance('step');
    });
  });
}

async function backgroundAcceptance(mode: string): Promise<void> {
      const ui = new LocalOnlyUi(); await ui.launch();
      const ability = await abilityDelegatorRegistry.getAbilityDelegator().getCurrentTopAbility();
      if (ability.context.applicationInfo.name !== BG_APP || ability.context.abilityInfo.name !== 'EntryAbility') {
        throw new Error('Background E2E requires the actual product EntryAbility context');
      }
      const store = await preferences.getPreferences(ability.context, { name: 'yunshu_time_native' });
      const raw = await store.get('data', '') as string;
      if (!raw) { throw new Error('Background E2E has no actual saved baseline'); }
      const before = SnapshotCodec.decode(raw); const session = await SessionVault.read();
      if (before.settings.customBgImage || before.settings.autoSyncEnabled || before.settings.reminderEnabled) {
        throw new Error('Background prerequisite: saved actual baseline, empty background, automatic cloud backup and reminders disabled');
      }
      const test = new BackgroundUi(ui, ability.context, before, raw, session); const errors: Error[] = [];
      try { if (mode === 'limit') { await test.runLimit(); } else if (mode === 'step') { await test.runLimitStep(); } else if (mode === 'recovery') { await test.runRecovery(); } else if (mode === 'album-recovery') { await test.runAlbumRecovery(); } else { await test.run(mode === 'album'); } }
      catch (error) {
        errors.push(error as Error);
        const nativeError = error as BusinessError;
        await abilityDelegatorRegistry.getAbilityDelegator().print(`[E2E_BACKGROUND_FAILURE] nativeCode=${typeof nativeError.code === 'number' ? nativeError.code : 'unreported'} message=${(error as Error).message}`);
        try { await test.evidence('failure', true); } catch (captureError) { errors.push(captureError as Error); }
      } finally {
        try {
          if (mode === 'step' && !errors.length && test.preserveCapacityHistory) { await test.releaseCapacityStep(); }
          else { await test.cleanup(); }
        } catch (cleanupError) { errors.push(cleanupError as Error); }
      }
      if (errors.length === 1) { throw errors[0]; }
      if (errors.length) { throw new Error(errors.map((error: Error): string => error.stack || error.message).join('\n')); }
      if (mode === 'step') { await test.finishCapacitySeries(); }
      await abilityDelegatorRegistry.getAbilityDelegator().print(`${mode === 'album-recovery' ? 'E2E_ALBUM_RECOVERED' : mode === 'album' ? 'E2E_ALBUM_EXPORT_VERIFIED' : mode === 'limit' ? 'E2E_BACKGROUND_CAPACITY_VERIFIED' : mode === 'step' ? 'E2E_BACKGROUND_CAPACITY_STEP_VERIFIED' : mode === 'recovery' ? 'E2E_BACKGROUND_RECOVERY_VERIFIED' : 'E2E_BACKGROUND_VERIFIED'} ${ui.run}`);
}
