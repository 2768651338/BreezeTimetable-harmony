import { TimetableBreakpoint } from '../utils/TimetableLayout';
import { FlowGlass, seededPoints } from './FlowGlass';

/**
 * 细噪点覆盖层：固定种子点阵按组件尺寸一次性生成，200~600 个亚像素点。
 *
 * 使用 Canvas 而非位图资源，因此不增加包体、不产生额外图片解码，
 * 也不会拦截触摸（Canvas 默认不消费手势，且外层以 hitTestBehavior 保证）。
 */
@Component
export struct GlassNoise {
  @Prop seed: number = 7;
  @Prop dark: boolean = false;
  @Prop count: number = 160;
  @Prop noiseScale: number = 1;
  @State private widthPx: number = 0;
  @State private heightPx: number = 0;
  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  // 尺寸变化时重建绘图上下文，保证点阵按新尺寸重排。
  private context: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);

  private paint(widthPx: number, heightPx: number): void {
    if (widthPx <= 0 || heightPx <= 0) { return; }
    const total = Math.max(1, Math.floor(this.count));
    const points = seededPoints(this.seed, total);
    this.context.clearRect(0, 0, widthPx, heightPx);
    this.context.fillStyle = FlowGlass.noiseColor(this.dark);
    this.context.globalAlpha = FlowGlass.noiseAlpha(this.dark, this.noiseScale);
    const radius = Math.min(0.6, Math.max(0.35, Math.min(widthPx, heightPx) * 0.004));
    for (let i = 0; i < total; i += 1) {
      const x = points[i * 2] * widthPx;
      const y = points[i * 2 + 1] * heightPx;
      this.context.beginPath();
      this.context.arc(x, y, radius, 0, Math.PI * 2);
      this.context.fill();
    }
    this.context.globalAlpha = 1;
  }

  build() {
    Canvas(this.context)
      .width('100%')
      .height('100%')
      .onAreaChange((_oldValue: Area, newValue: Area): void => {
        const w = Number(newValue.width);
        const h = Number(newValue.height);
        if (!Number.isFinite(w) || !Number.isFinite(h) || w <= 0 || h <= 0) { return; }
        if (Math.abs(w - this.widthPx) < 0.5 && Math.abs(h - this.heightPx) < 0.5) { return; }
        this.widthPx = w;
        this.heightPx = h;
        this.paint(w, h);
      })
      .hitTestBehavior(HitTestMode.None)
      .accessibilityLevel('no')
  }
}

/**
 * 时间轴刻度轨：右侧一条竖轨 + 每节底部的短线刻度。
 *
 * 步长与网格行高完全同源（rowHeight + rowSpacing），刻度落在每节顶边，
 * 与课程卡的行定位共用同一基准，不会随行数累积漂移。
 */
@Component
export struct AxisRail {
  @Prop dark: boolean = false;
  @Prop sectionCount: number = 8;
  @Prop rowHeight: number = 54;
  @Prop rowSpacing: number = 3.2;
  /** 断点仅用于刻度线粗细；布局由 rowHeight/rowSpacing 决定，保证与网格同源。 */
  @Prop breakpoint: TimetableBreakpoint = TimetableBreakpoint.REGULAR;
  @State private areaWidth: number = 0;
  @State private areaHeight: number = 0;
  private settings: RenderingContextSettings = new RenderingContextSettings(true);
  private context: CanvasRenderingContext2D = new CanvasRenderingContext2D(this.settings);

  private paint(widthPx: number, heightPx: number): void {
    if (widthPx <= 0 || heightPx <= 0) { return; }
    this.context.clearRect(0, 0, widthPx, heightPx);
    const stride = this.rowHeight + this.rowSpacing;
    if (!Number.isFinite(stride) || stride <= 0) { return; }
    // 竖轨
    this.context.fillStyle = FlowGlass.axisRail(this.dark);
    this.context.fillRect(widthPx - 1, 0, 1, heightPx);
    // 每节刻度短线
    this.context.fillStyle = FlowGlass.tickLine(this.dark);
    const total = Math.max(0, Math.floor(this.sectionCount));
    for (let i = 0; i < total; i += 1) {
      // 刻度画在每节的顶边，与课程卡 (startSection - 1) * stride 的落位同源；
      // 画在底边会整体下移一格间距，和卡片错开。
      const y = i * stride;
      if (y >= heightPx) { break; }
      this.context.fillRect(widthPx * 0.45, y, widthPx * 0.55,
        this.breakpoint === TimetableBreakpoint.COMPACT ? 0.8 : 1);
    }
  }

  build() {
    Canvas(this.context)
      .width('100%')
      .height('100%')
      .onAreaChange((_oldValue: Area, newValue: Area): void => {
        const w = Number(newValue.width);
        const h = Number(newValue.height);
        if (!Number.isFinite(w) || !Number.isFinite(h) || w <= 0 || h <= 0) { return; }
        if (Math.abs(w - this.areaWidth) < 0.5 && Math.abs(h - this.areaHeight) < 0.5) { return; }
        this.areaWidth = w;
        this.areaHeight = h;
        this.paint(w, h);
      })
      .hitTestBehavior(HitTestMode.None)
      .accessibilityLevel('no')
  }
}

/**
 * 页面级流光：两条极淡的斜向光带缓慢横扫。
 *
 * - 只在 [reduceMotion] 为 false 时启动循环动画；为 true 时固定在中段，形成静止高光。
 * - 透明度上限很低（peak 0.10 / 0.06），且组件本身 hitTestBehavior(None)，
 *   既不影响文字对比度，也不拦截点击。
 */
@Component
export struct FlowLightBand {
  @Prop dark: boolean = false;
  @Prop reduceMotion: boolean = false;
  @Prop intensity: number = 1;
  @State private phase: number = 0.35;
  @State private bandWidth: number = 0;
  @State private bandHeight: number = 0;
  private timer: number = -1;

  aboutToAppear(): void {
    if (this.reduceMotion) {
      this.phase = 0.42;
      return;
    }
    this.start();
  }

  aboutToDisappear(): void {
    this.stop();
  }

  private start(): void {
    this.stop();
    // 16.5s 走完一轮；步进 80ms 足够顺滑且几乎不耗电（只在可见页面运行）。
    this.timer = setInterval((): void => {
      this.phase = (this.phase + 80 / 16500) % 1;
    }, 80);
  }

  private stop(): void {
    if (this.timer >= 0) {
      clearInterval(this.timer);
      this.timer = -1;
    }
  }

  build() {
    Stack()
      .width('100%')
      .height('100%')
      .linearGradient({
        angle: 118,
        colors: this.bandGradient()
      })
      .opacity(this.reduceMotion ? 0.85 : 1)
      .hitTestBehavior(HitTestMode.None)
      .accessibilityLevel('no')
  }

  private bandGradient(): [ResourceColor, number][] {
    // 以相位驱动的窄带：中心始终留空，避免在深/浅背景上形成可读的色块。
    const warm = FlowGlass.flowWarm(this.dark);
    const cool = FlowGlass.flowCool(this.dark);
    const top = 0.10 * this.intensity;
    const low = 0.06 * this.intensity;
    // 主带位置在 0..1 之间移动，用两段渐变斜接模拟横扫。
    const center = this.phase;
    const lead = Math.max(0, center - 0.14);
    const tail = Math.min(1, center + 0.14);
    const entries: [ResourceColor, number][] = [];
    if (lead > 0.001) { entries.push([this.alpha(warm, 0), 0]); }
    entries.push([this.alpha(warm, top * 0.6), Math.max(0, lead)]);
    entries.push([this.alpha(warm, top), center]);
    entries.push([this.alpha(cool, low), tail]);
    entries.push([this.alpha(warm, 0), 1]);
    return entries;
  }

  private alpha(color: string, value: number): ResourceColor {
    const clamped = Math.max(0, Math.min(1, value));
    const hex = Math.round(clamped * 255).toString(16).padStart(2, '0').toUpperCase();
    return `#${hex}${color.replace('#', '')}`;
  }
}

/** 玻璃边缘高光：上亮下暗的一圈细线，模拟玻璃切边。 */
@Component
export struct GlassEdge {
  @Prop dark: boolean = false;
  @Prop radius: number = 14;
  @Prop intensity: number = 1;

  build() {
    Column()
      .width('100%')
      .height('100%')
      .borderRadius(this.radius)
      .border({
        width: 1,
        color: {
          top: FlowGlass.edgeTop(this.dark),
          bottom: FlowGlass.edgeBottom(this.dark),
          left: FlowGlass.edgeTop(this.dark),
          right: FlowGlass.edgeBottom(this.dark)
        }
      })
      .opacity(this.intensity)
      .hitTestBehavior(HitTestMode.None)
      .accessibilityLevel('no')
  }
}
