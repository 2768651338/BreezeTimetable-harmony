import { deviceInfo } from '@kit.BasicServicesKit';
import { hilog } from '@kit.PerformanceAnalysisKit';
import lazy { HdsTabs, hdsMaterial, DividerMode } from '@kit.UIDesignKit';
import { GlassMaterial, GlassTheme } from './GlassTheme';

// The tab labels are separate from the material: a second blurred or opaque
// button surface would hide the system's light response behind the labels.
class HomeTabLabel implements AttributeModifier<ButtonAttribute> {
  private dark: boolean;
  private selected: boolean;

  constructor(dark: boolean, selected: boolean) {
    this.dark = dark;
    this.selected = selected;
  }

  applyNormalAttribute(instance: ButtonAttribute): void {
    instance.backgroundColor(this.selected ? GlassTheme.selected(this.dark) : Color.Transparent)
      .fontColor(GlassTheme.ink(this.dark)).outlineWidth(0).opacity(1)
      .stateEffect(false).hoverEffect(HoverEffect.None);
  }

  applyPressedAttribute(instance: ButtonAttribute): void {
    instance.backgroundColor(GlassTheme.selected(this.dark));
  }

  applyFocusedAttribute(instance: ButtonAttribute): void {
    instance.outlineWidth(2).outlineColor(GlassTheme.accent(this.dark)).outlineRadius(22)
      .shadow(GlassTheme.focus(this.dark));
  }

  applyDisabledAttribute(instance: ButtonAttribute): void { instance.opacity(0.45); }
}

/** The business state remains owned by Index, including persistence and week. */
@Component
export struct HomeGlassTabs {
  @Prop mode: string = 'class';
  @Prop dark: boolean = false;
  @Prop interactive: boolean = true;
  @BuilderParam content: () => void = this.emptyContent;
  onSelect: (mode: string) => void = (): void => {};
  @State private hdsAvailable: boolean = false;
  @State private immersive: boolean = false;

  @Builder private emptyContent() { Column() {} }

  aboutToAppear(): void {
    // Keep the API 12 minimum. Floating tabs and material discovery start at 23.
    this.hdsAvailable = deviceInfo.sdkApiVersion >= 23 && canIUse('SystemCapability.UIDesign.HDSComponent.Core');
    if (!this.hdsAvailable) {
      hilog.info(0x0000, 'HomeGlassTabs', 'Legacy glass navigation; API %{public}d', deviceInfo.sdkApiVersion);
      return;
    }
    try {
      this.immersive = hdsMaterial.getSystemMaterialTypes().includes(hdsMaterial.MaterialType.IMMERSIVE);
      hilog.info(0x0000, 'HomeGlassTabs', 'Immersive supported=%{public}s; navigation=%{public}s',
        `${this.immersive}`, this.immersive ? 'HDS adaptive' : 'ArkUI custom blur');
    } catch (_) {
      this.immersive = false;
      hilog.warn(0x0000, 'HomeGlassTabs', 'Material discovery unavailable; using custom background blur');
    }
  }

  private select(mode: string): void {
    // Index also allows reselecting the current mode to repair an unreadable
    // preference. Keep that recovery path instead of filtering it here.
    if (this.interactive && (mode === 'class' || mode === 'exam')) {
      this.onSelect(mode);
    }
  }

  @Builder
  private tabLabel(mode: string, label: string) {
    Row() {
      Button() {
        // 图标与文字同色：选中态由下面的底色负责区分，图标单独换个颜色会
        // 让「上课/考试」看起来是两个不同性质的按钮。
        Row({ space: 6 }) {
          Image(mode === 'exam' ? $r('app.media.layout_tab_exam') : $r('app.media.layout_tab_course'))
            .width(16).height(16).fillColor(GlassTheme.ink(this.dark)).accessibilityLevel('no')
          Text(label).fontSize(13).fontColor(GlassTheme.ink(this.dark))
            .fontWeight(this.dark ? 560 : 600, { enableVariableFontWeight: true })
        }
      }.id(`home-view-${mode}`).type(ButtonType.Normal).width('100%').height(44)
        .padding(0).borderRadius(22)
        .attributeModifier(new HomeTabLabel(this.dark, this.mode === mode))
        .accessibilityText(this.mode === mode ? `${label}视图，已选择` : `切换到${label}视图`)
        .enabled(this.interactive).onClick((): void => { this.select(mode); })
    }.width('100%').height(52).padding({ left: 4, right: 4 })
  }

  build() {
    if (this.hdsAvailable && this.immersive) {
      HdsTabs({ index: this.mode === 'exam' ? 1 : 0 }) {
        TabContent() {
          if (this.mode === 'class') { this.content() }
        }.tabBar(this.tabLabel('class', '上课'))
        TabContent() {
          if (this.mode === 'exam') { this.content() }
        }.tabBar(this.tabLabel('exam', '考试'))
      }.id('home-glass-hds').width('100%').height('100%')
        // WeekPager owns horizontal swipes. Changing home mode is explicit.
        .scrollable(false).animationDuration(0).vertical(false)
        .barPosition(BarPosition.End).barOverlap(true).barHeight(52)
        .divider({ mode: DividerMode.NONE }).barBackgroundColor(Color.Transparent)
        .barFloatingStyle({
          // 加了 16vp 图标 + 6vp 间距后，每格内容从 38vp 变成 60vp 宽，
          // 药丸底宽同步放大，否则「考试」两个字会被挤到换行。
          barWidth: { smallWidth: 216, mediumWidth: 216, largeWidth: 216 },
          barSideMargin: 16, barBottomMargin: 12,
          gradientMask: { maskColor: Color.Transparent, maskHeight: 1 },
          lightColor: this.dark ? '#33E6EAF2' : '#33FFFFFF',
          thermoCtrl: true,
          systemMaterialEffect: {
            materialType: hdsMaterial.MaterialType.ADAPTIVE,
            materialLevel: hdsMaterial.MaterialLevel.ADAPTIVE
          }
        })
        .onContentWillChange((_current: number, next: number): boolean => {
          // Index commits mode only after its existing preference write succeeds.
          // Veto native eager switching so a failed save cannot leave an empty tab.
          if (next === (this.mode === 'exam' ? 1 : 0)) { return true; }
          if (next === 0 || next === 1) { this.select(next === 0 ? 'class' : 'exam'); }
          return false;
        })
    } else {
      Stack({ alignContent: Alignment.Bottom }) {
        this.content()
        Row() {
          Row() { this.tabLabel('class', '上课') }.layoutWeight(1)
          Row() { this.tabLabel('exam', '考试') }.layoutWeight(1)
        }.width(216).constraintSize({ maxWidth: 'calc(100% - 32vp)' }).height(52)
          .borderRadius(26).margin({ bottom: 12 }).attributeModifier(new GlassMaterial(this.dark, true))
      }.id('home-glass-fallback').width('100%').height('100%')
    }
  }
}
