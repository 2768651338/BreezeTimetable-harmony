import { bundleManager } from '@kit.AbilityKit';
import { AppConfig, AppLink } from '../services/CloudService';
import { GlassTheme, GlassMaterial, GlassButton } from './GlassTheme';

@Component
export struct AboutPanel {
  @Prop dark: boolean = false;
  @Prop @Watch('configChanged') config: AppConfig = new AppConfig();
  @State version: string = '正在读取版本信息…';
  @State versionCopy: string = '';
  @State logoFailed: boolean = false;
  @State logoReady: boolean = false;
  private logoAddress: string = '';
  onCopy: (text: string, notice: string) => void = (): void => {};
  onOpen: (address: string) => void = (): void => {};
  onRefresh: () => void = (): void => {};
  @Prop updateChecking: boolean = false;
  @Prop updateMessage: string = '通过华为应用市场检查鸿蒙版更新';
  @Prop updateAvailable: boolean = false;
  onCheckUpdate: () => void = (): void => {};
  onShowUpdate: () => void = (): void => {};

  private ink(): string { return GlassTheme.ink(this.dark); }
  private muted(): string { return GlassTheme.muted(this.dark); }
  private surface(): string { return GlassTheme.surface(this.dark); }
  private weight(value: number = 400): number { return this.dark ? value - 40 : value; }
  private configChanged(): void {
    if (this.logoAddress !== this.config.logo) {
      this.logoAddress = this.config.logo; this.logoFailed = false; this.logoReady = false;
    }
  }
  aboutToAppear(): void {
    this.logoAddress = this.config.logo;
    bundleManager.getBundleInfoForSelf(bundleManager.BundleFlag.GET_BUNDLE_INFO_DEFAULT).then((info): void => {
      if (!info.versionName || !Number.isSafeInteger(info.versionCode) || info.versionCode <= 0 || info.name !== 'com.yunshu.timetable') {
        throw new Error('当前安装包的版本信息无效');
      }
      this.version = `${info.versionName} (${info.versionCode})`;
      this.versionCopy = this.version;
    }).catch((): void => { this.version = '版本信息暂不可用，请重新进入'; this.versionCopy = ''; });
  }

  @Builder
  private link(name: string, address: string, id: string, display: string = '') {
    if (address) {
      Button({ type: ButtonType.Normal }) {
        Column({ space: 6 }) {
          Text(name).fontSize(16).fontColor(this.ink()).fontWeight(this.weight(500), { enableVariableFontWeight: true })
          Text(display || address).fontSize(12).fontColor(this.muted()).fontWeight(this.weight(), { enableVariableFontWeight: true })
            .width('100%').wordBreak(WordBreak.BREAK_ALL)
        }.width('100%').alignItems(HorizontalAlign.Start)
      }.id(id).width('100%').padding(18).borderRadius(18).attributeModifier(new GlassMaterial(this.dark))
        .onClick((): void => { this.onOpen(address); }).accessibilityText(`${name}，${display || address}`)
    } else {
      Column() {
        Text(name).fontSize(16).fontColor(this.ink()).fontWeight(this.weight(500), { enableVariableFontWeight: true })
      }.id(id).width('100%').padding(18).borderRadius(18).attributeModifier(new GlassMaterial(this.dark)).alignItems(HorizontalAlign.Start)
    }
  }

  build() {
    Scroll() {
      Column({ space: 16 }) {
        Stack() {
          if (this.config.logo && !this.logoFailed) {
            Image(this.config.logo).id('about-logo-remote').width(88).height(88).objectFit(ImageFit.Contain)
              .accessibilityText(`${this.config.name}应用图标`)
              .onComplete((): void => { this.logoReady = true; })
              .onError((): void => { this.logoFailed = true; this.logoReady = false; })
          }
          if (!this.logoReady) {
            Image($r('app.media.nightbreeze_logo')).id('about-logo-placeholder').width(88).height(88).objectFit(ImageFit.Contain)
              .accessibilityText(`${this.config.name}应用图标`)
          }
        }.id('about-logo').width(88).height(88).backgroundColor('#090B11').borderRadius(22).clip(true)
        Text(this.config.name).id('about-name').fontSize(26).fontColor(this.ink())
          .fontWeight(this.weight(700), { enableVariableFontWeight: true }).textAlign(TextAlign.Center).width('100%')
        Text('课程与考试安排助手').fontSize(13).fontColor(this.muted()).fontWeight(this.weight(), { enableVariableFontWeight: true })
        Button({ type: ButtonType.Normal }) {
          Column({ space: 6 }) {
            Text('版本信息').fontSize(16).fontColor(this.ink()).fontWeight(this.weight(500), { enableVariableFontWeight: true })
            Text(`${this.version} · HarmonyOS`).id('about-version').fontSize(13).fontColor(this.muted())
              .fontWeight(this.weight(), { enableVariableFontWeight: true }).fontFeature('"tnum" 1')
            Text('点按复制').fontSize(12).fontColor(this.muted()).fontWeight(this.weight(), { enableVariableFontWeight: true })
          }.width('100%').alignItems(HorizontalAlign.Start)
        }.id('about-copy-version').width('100%').padding(18).borderRadius(18).attributeModifier(new GlassMaterial(this.dark))
          .enabled(!!this.versionCopy).onClick((): void => { this.onCopy(`${this.config.name} ${this.versionCopy} · HarmonyOS`, '版本信息已复制'); })
        Column({ space: 10 }) {
          Button(this.updateChecking ? '正在检查更新…' : '检查更新').id('about-check-update').width('100%')
            .backgroundColor(this.surface()).fontColor(this.ink()).fontWeight(this.weight(500))
            .enabled(!this.updateChecking).onClick((): void => { this.onCheckUpdate(); })
          Text(this.updateMessage).id('about-update-status').fontSize(13).lineHeight(22).fontColor(this.muted())
            .fontWeight(this.weight(), { enableVariableFontWeight: true }).width('100%')
          if (this.updateAvailable) {
            Button('查看更新').id('about-show-update').width('100%').backgroundColor(this.surface()).fontColor(this.ink())
              .fontWeight(this.weight(500)).enabled(!this.updateChecking).onClick((): void => { this.onShowUpdate(); })
          }
        }.width('100%').padding(18).borderRadius(18).attributeModifier(new GlassMaterial(this.dark))
        Column({ space: 10 }) {
          Text('应用简介').fontSize(16).fontColor(this.ink()).fontWeight(this.weight(500), { enableVariableFontWeight: true })
          Text(this.config.description).id('about-description').fontSize(14).lineHeight(24).fontColor(this.muted())
            .fontWeight(this.weight(), { enableVariableFontWeight: true }).copyOption(CopyOptions.LocalDevice).width('100%')
        }.padding(18).width('100%').alignItems(HorizontalAlign.Start).borderRadius(18).attributeModifier(new GlassMaterial(this.dark))
        this.link('官方网站', this.config.website, 'about-website')
        ForEach(this.config.links, (item: AppLink, index: number) => {
          this.link(item.name, item.url, `about-link-${index}`)
        }, (item: AppLink): string => item.url)
        if (this.config.mail) {
          this.link('联系邮箱', `mailto:${encodeURIComponent(this.config.mail)}`, 'about-mail', this.config.mail)
          Button('复制邮箱').id('about-copy-mail').width('100%').backgroundColor(this.surface()).fontColor(this.ink())
            .fontWeight(this.weight())
            .onClick((): void => { this.onCopy(this.config.mail, '邮箱已复制'); })
        }
        if (this.config.partners.length) {
          Text('合作伙伴').fontSize(17).fontColor(this.ink()).fontWeight(this.weight(600), { enableVariableFontWeight: true }).width('100%')
          ForEach(this.config.partners, (item: AppLink, index: number) => {
            this.link(item.name, item.url, `about-partner-${index}`)
          }, (item: AppLink, index: number): string => `${index}-${item.name}`)
        }
        ForEach(this.config.notices, (notice: string, index: number) => {
          Text(notice).id(`about-notice-${index}`).fontSize(12).lineHeight(21).fontColor(this.muted())
            .fontWeight(this.weight(), { enableVariableFontWeight: true }).width('100%').copyOption(CopyOptions.LocalDevice)
        }, (notice: string): string => notice)
        Button('刷新应用信息').id('about-refresh').width('100%').backgroundColor(this.surface()).fontColor(this.ink())
          .fontWeight(this.weight()).onClick((): void => { this.onRefresh(); })
      }.padding({ left: 20, right: 20, top: 20, bottom: 32 }).width('100%').alignItems(HorizontalAlign.Center)
    }.id('about-panel').layoutWeight(1).width('100%')
  }
}
