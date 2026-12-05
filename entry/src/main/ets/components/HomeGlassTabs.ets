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

/** 收起后切换栏滑出视野的距离：52vp 条高 + 12vp 底距 + 8vp 余量。 */
const BAR_TRAVEL: number = 72;
/** 拖过整段行程的这个比例就判定为「用户主动收起」。 */
const HIDE_RATIO: number = 0.4;

/** 手动收起后提示停留时长；到点自动淡出，避免长期遮挡课表。 */
const HINT_VISIBLE_MS: number = 6000;

/** The business state remains owned by Index, including persistence and week. */
@Component
export struct HomeGlassTabs {
  @Prop mode: string = 'class';
  @Prop dark: boolean = false;
  @Prop interactive: boolean = true;
  /** 首页打开收起交互；关闭时保持原有 HDS 浮动条外观。 */
  @Prop hideable: boolean = false;
  /** 收起态（自动收起或手动收起），由 Index 决定。 */
  @Prop @Watch('onHiddenChanged') hidden: boolean = false;
  /** 手动收起：保留提示条，直到设置里重新打开。 */
  @Prop @Watch('onManualHiddenChanged') manualHidden: boolean = false;

  /**
   * 只处理「重新显示」这一侧：把还没退场的提示立刻收掉。
   * 收起那一侧不在这里点亮提示（父组件首次赋值也会触发 @Watch，
   * 冷启动继承来的「已收起」不该再弹一条说明），改由 [dragEnd] 调 [showHintOnce]。
   */
  private onManualHiddenChanged(): void {
    if (this.manualHidden) { return; }
    this.clearHintTimer();
    this.hintVisible = false;
  }
  @Prop reduceMotion: boolean = false;
  @BuilderParam content: () => void = this.emptyContent;
  onSelect: (mode: string) => void = (): void => {};
  onManualHide: () => void = (): void => {};
  onOpenSettings: () => void = (): void => {};
  @State private hdsAvailable: boolean = false;
  @State private immersive: boolean = false;
  @State private barShift: number = 0;
  @State private barAlpha: number = 1;
  /** 提示条只出现一次，倒计时结束后退场。 */
  @State private hintVisible: boolean = false;
  @State private hintAlpha: number = 1;
  @State private hintShift: number = 0;
  private hintTimer: number = -1;
  private dragStart: number = 0;

  @Builder private emptyContent() { Column() {} }

  aboutToAppear(): void {
    // 首帧直接落到目标位置：继承「已收起」状态时不要先展开再滑出去。
    this.barShift = this.hidden ? BAR_TRAVEL : 0;
    this.barAlpha = this.hidden ? 0 : 1;
    // 冷启动继承下来的「已收起」不是收起动作，这里刻意不调 onManualHiddenChanged：
    // 提示只属于用户亲手收起的那一刻，否则每次打开 App 都要再弹一遍已经看过的说明。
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

  private curveFor(): Curve {
    return this.reduceMotion ? Curve.Sharp : Curve.FastOutSlowIn;
  }

  private durationFor(): number {
    return this.reduceMotion ? 120 : 280;
  }

  /** 切换栏收起/展开的唯一动画入口，自动与手动共用同一条曲线。 */
  private onHiddenChanged(): void {
    if (!this.hideable) { return; }
    const target: number = this.hidden ? BAR_TRAVEL : 0;
    this.getUIContext().animateTo({ duration: this.durationFor(), curve: this.curveFor() }, (): void => {
      this.barShift = target;
      this.barAlpha = this.hidden ? 0 : 1;
    });
  }

  private settleBack(): void {
    this.getUIContext().animateTo({ duration: this.durationFor(), curve: this.curveFor() }, (): void => {
      this.barShift = 0;
      this.barAlpha = 1;
    });
  }

  /**
   * 提示只在「用户收起的那一刻」出现一次，[HINT_VISIBLE_MS] 之后自己淡出。
   * 常驻的提示会长期压住课表底部，用户想看说明可以再收起一次。
   *
   * 刻意不做成 @Watch(manualHidden)：ArkUI 的 @Watch 在父组件首次赋值时也会触发，
   * 冷启动继承来的「已收起」就会误判成一次收起动作。只由 dragEnd 调用即可。
   */
  private showHintOnce(): void {
    this.clearHintTimer();
    this.hintVisible = true;
    this.hintAlpha = 1;
    this.hintShift = 0;
    this.hintTimer = setTimeout((): void => {
      this.hintTimer = -1;
      this.getUIContext().animateTo({ duration: this.reduceMotion ? 120 : 200, curve: this.curveFor() }, (): void => {
        this.hintAlpha = 0;
        this.hintShift = 12;
      });
      this.hintTimer = setTimeout((): void => {
        this.hintTimer = -1;
        this.hintVisible = false;
      }, this.reduceMotion ? 120 : 200);
    }, HINT_VISIBLE_MS);
  }

  private clearHintTimer(): void {
    if (this.hintTimer !== -1) { clearTimeout(this.hintTimer); this.hintTimer = -1; }
  }

  aboutToDisappear(): void {
    this.clearHintTimer();
  }

  /** 在切换栏上向下拖：跟手位移，松手按行程判定收起或回弹。 */
  private dragUpdate(offsetY: number): void {
    if (!this.hideable || this.hidden) { return; }
    const next: number = Math.max(0, Math.min(BAR_TRAVEL, this.dragStart + offsetY));
    this.barShift = next;
    this.barAlpha = 1 - next / BAR_TRAVEL;
  }

  private dragEnd(): void {
    if (!this.hideable || this.hidden) { return; }
    if (this.barShift > BAR_TRAVEL * HIDE_RATIO) {
      hilog.info(0x0000, 'HomeGlassTabs', 'Manual hide from the tab bar');
      // 提示只在这里点亮：冷启动继承来的「已收起」不是收起动作，
      // 若改用 @Watch(manualHidden) 驱动，父组件首次赋值也会走一遍，
      // 每次打开 App 都要再弹一条已经看过的说明。
      this.showHintOnce();
      this.onManualHide();
      return;
    }
    this.settleBack();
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

  /** 自绘玻璃切换栏：可整体平移，收起交互只依赖这一条。 */
  @Builder
  private floatingBar() {
    Row() {
      Row() { this.tabLabel('class', '上课') }.layoutWeight(1)
      Row() { this.tabLabel('exam', '考试') }.layoutWeight(1)
    }.width(216).constraintSize({ maxWidth: 'calc(100% - 32vp)' }).height(52)
      .borderRadius(26).margin({ bottom: 12 }).attributeModifier(new GlassMaterial(this.dark, true))
      .translate({ y: this.barShift })
      .opacity(this.barAlpha)
      // 收起后不再吃点击，避免「看不见却能点到」。
      .hitTestBehavior(this.barAlpha > 0.05 ? HitTestMode.Default : HitTestMode.None)
      .gesture(PanGesture({ direction: PanDirection.Down, distance: 6 })
        .onActionStart((): void => { this.dragStart = this.barShift; })
        .onActionUpdate((event: GestureEvent): void => { this.dragUpdate(event.offsetY); })
        .onActionEnd((): void => { this.dragEnd(); })
        .onActionCancel((): void => { this.dragEnd(); }))
  }

  /** 手动收起后停在原位置的提示，一键回到设置的显示分组。 */
  @Builder
  private restoreHint() {
    Row({ space: 8 }) {
      Text('上课 / 考试切换栏已隐藏').fontSize(12).fontColor(GlassTheme.ink(this.dark))
        .fontWeight(this.dark ? 380 : 420, { enableVariableFontWeight: true })
        .maxLines(2).layoutWeight(1)
      Button('前往设置')
        .id('home-tab-bar-restore').type(ButtonType.Normal).height(34).padding({ left: 12, right: 12 })
        .borderRadius(17).fontSize(12).fontColor(GlassTheme.accent(this.dark))
        .backgroundColor(this.dark ? '#24FFFFFF' : '#14000000')
        .hoverEffect(HoverEffect.None)
        .onClick((): void => { this.onOpenSettings(); })
    }.width('calc(100% - 32vp)').constraintSize({ maxWidth: 360 }).height(52)
      .padding({ left: 14, right: 8 }).margin({ bottom: 12 })
      .borderRadius(26).attributeModifier(new GlassMaterial(this.dark, true))
      .opacity(this.hintAlpha).translate({ y: this.hintShift })
      .accessibilityText('上课和考试切换栏已隐藏，点按前往设置重新显示')
      .onClick((): void => { this.onOpenSettings(); })
  }

  build() {
    // HDS 浮动条由系统托管，无法整体平移；需要收起交互时统一走自绘玻璃条，
    // 保证自动遗留与手动隐藏的表现完全一致。
    if (this.hdsAvailable && this.immersive && !this.hideable) {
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
        // 提示条先于切换栏绘制：收起动画进行时，滑走的那一条始终压在提示之上。
        if (this.manualHidden && this.hintVisible) {
          this.restoreHint()
        }
        this.floatingBar()
      }.id('home-glass-fallback').width('100%').height('100%')
    }
  }
}
