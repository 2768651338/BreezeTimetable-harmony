import { ColorMetrics } from '@kit.ArkUI';
import { COURSE_COLORS } from '../model/Models';

// Keep the palette aligned with Android's GlassColors. Material is applied to
// the native controls so their focus, keyboard, accessibility and hit areas stay native.
export class GlassTheme {
  static background(dark: boolean): string { return dark ? '#14171D' : '#F4F8FE'; }
  static backgroundEnd(dark: boolean): string { return dark ? '#1A1F2A' : '#E7F0FA'; }
  static ink(dark: boolean): string { return dark ? '#E6EAF2' : '#17233B'; }
  static muted(dark: boolean): string { return dark ? '#AAB5C8' : '#586B88'; }
  static accent(dark: boolean): string { return dark ? '#A9CAFF' : '#3C77BA'; }
  // Android's selection tint darkens primary by 30% before applying a 96% film.
  // This keeps white action labels readable over the light aurora as well.
  static primary(dark: boolean): string { return dark ? '#F5355897' : '#F52A5382'; }
  static surface(dark: boolean): string { return dark ? '#8A212D40' : '#80FFFFFF'; }
  static field(dark: boolean): string { return dark ? '#66202C3F' : '#66FFFFFF'; }
  static selected(dark: boolean): string { return dark ? '#704C7DD8' : '#59B7D5FA'; }
  static grid(dark: boolean): string { return dark ? '#122D4264' : '#24FFFFFF'; }
  static quietSurface(dark: boolean): string { return dark ? '#06E6EAF2' : '#0617233B'; }
  static today(dark: boolean): string { return dark ? '#2857A8' : '#222222'; }
  static courseBase(index: number): string {
    return COURSE_COLORS[((index % COURSE_COLORS.length) + COURSE_COLORS.length) % COURSE_COLORS.length];
  }
  static courseText(index: number, dark: boolean): string {
    const colors = dark ? ['#DCC8F0', '#C4DDF6', '#BFE9E3', '#EDDCA8', '#F2C3CE',
      '#F0CFA8', '#CBE8C6', '#C2E8E4', '#E8D2E8', '#CBD4F0'] :
      ['#5A3D7A', '#2D5A8A', '#2A6B63', '#7A6320', '#8A3050',
        '#8A5020', '#3A6A35', '#2A5A57', '#6A4A6A', '#3A4A7A'];
    return colors[((index % colors.length) + colors.length) % colors.length];
  }
  static danger(dark: boolean): string { return dark ? '#F0B8CB' : '#9D4465'; }
  static dangerSurface(dark: boolean): string { return dark ? '#704E2C3D' : '#99F7E8EE'; }
  static course(color: ResourceColor, dark: boolean): string {
    const rgb = ColorMetrics.resourceColor(color);
    // Like Android's glassContent, course content is a tinted surface rather
    // than a backdrop source. Overlapping records must not repeatedly sample
    // and amplify the text and highlights of the cards underneath them.
    return ColorMetrics.resourceColor(dark ? '#202C40' : '#EEF5FD')
      .blendColor(ColorMetrics.rgba(rgb.red, rgb.green, rgb.blue, dark ? 0.30 : 0.45)).color;
  }
  static focus(dark: boolean): ShadowOptions {
    return { radius: 8, color: dark ? '#804C7DD8' : '#663C77BA', offsetY: 1 };
  }
}

export class GlassMaterial implements AttributeModifier<CommonAttribute> {
  private dark: boolean;
  private strong: boolean;
  private tint: ResourceColor;
  constructor(dark: boolean, strong: boolean = false, tint: ResourceColor = Color.Transparent) {
    this.dark = dark;
    this.strong = strong;
    this.tint = tint;
  }

  applyNormalAttribute(instance: CommonAttribute): void {
    instance.backgroundColor(Color.Transparent)
      .backgroundEffect({ radius: this.strong ? 26 : 16, saturation: 1.15, brightness: 1,
        color: this.tint === Color.Transparent ? GlassTheme.surface(this.dark) : this.tint })
      .linearGradient({ angle: 145, colors: [
        [this.dark ? '#0AFFFFFF' : '#40FFFFFF', 0], [this.dark ? '#002A3342' : '#05DCE9F7', 1]
      ] })
      .shadow({ radius: this.strong ? 16 : 9, color: this.dark ? '#2510192A' : '#123C77BA', offsetY: 3 });
  }
}

// Editable panels keep native input nodes outside backdrop sampling layers.
export class GlassEditorMaterial implements AttributeModifier<CommonAttribute> {
  private dark: boolean;
  constructor(dark: boolean) { this.dark = dark; }
  applyNormalAttribute(instance: CommonAttribute): void {
    instance.backgroundColor(GlassTheme.surface(this.dark))
      .linearGradient({ angle: 145, colors: [[this.dark ? '#0AFFFFFF' : '#40FFFFFF', 0], ['#00FFFFFF', 1]] })
      .shadow({ radius: 9, color: this.dark ? '#2510192A' : '#123C77BA', offsetY: 3 });
  }
}

export class GlassButton implements AttributeModifier<ButtonAttribute> {
  private dark: boolean;
  private selected: boolean;
  private danger: boolean;
  constructor(dark: boolean, selected: boolean = false, danger: boolean = false) {
    this.dark = dark;
    this.selected = selected;
    this.danger = danger;
  }

  applyNormalAttribute(instance: ButtonAttribute): void {
    new GlassMaterial(this.dark, false, this.danger ? GlassTheme.dangerSurface(this.dark) :
      this.selected ? GlassTheme.primary(this.dark) : GlassTheme.field(this.dark)).applyNormalAttribute(instance);
    instance.opacity(1).outlineWidth(0)
      .fontColor(this.danger ? GlassTheme.danger(this.dark) : this.selected ? '#FFFFFF' : GlassTheme.ink(this.dark));
  }

  applyFocusedAttribute(instance: ButtonAttribute): void {
    instance.shadow(GlassTheme.focus(this.dark)).outlineWidth(1).outlineColor(GlassTheme.accent(this.dark)).outlineRadius(18);
  }
  applyPressedAttribute(instance: ButtonAttribute): void {
    instance.backgroundColor(this.dark ? '#193C77BA' : '#22FFFFFF');
  }
  applyDisabledAttribute(instance: ButtonAttribute): void { instance.opacity(0.45); }
}

// Android's GlassOutlinedButton: the same glass shell as GlassButton but kept as
// the lower-emphasis slot — field tint instead of the primary film, and the
// accent colour for the label so one screen never shows two competing CTAs.
export class GlassOutlinedButton implements AttributeModifier<ButtonAttribute> {
  private dark: boolean;
  constructor(dark: boolean) {
    this.dark = dark;
  }

  applyNormalAttribute(instance: ButtonAttribute): void {
    new GlassMaterial(this.dark, false, GlassTheme.field(this.dark)).applyNormalAttribute(instance);
    // Android's outlined slot paints its label with colorScheme.primary
    // (#3C77BA light / #4C7DD8 dark). Match it so both clients read the same.
    instance.opacity(1).outlineWidth(0).fontColor(this.dark ? '#4C7DD8' : '#3C77BA');
  }

  applyFocusedAttribute(instance: ButtonAttribute): void {
    instance.shadow(GlassTheme.focus(this.dark)).outlineWidth(1).outlineColor(GlassTheme.accent(this.dark)).outlineRadius(18);
  }
  applyPressedAttribute(instance: ButtonAttribute): void {
    instance.backgroundColor(this.dark ? '#193C77BA' : '#22FFFFFF');
  }
  applyDisabledAttribute(instance: ButtonAttribute): void { instance.opacity(0.45); }
}

// Dense course content uses the same tint + sheen approach as Android's
// glassContent. Reserve backdrop sampling for the surrounding glass panels;
// overlapping cards must occlude each other without recursive text sampling.
export class GlassCourseMaterial implements AttributeModifier<ButtonAttribute> {
  private dark: boolean;
  private tint: string;
  constructor(dark: boolean, color: ResourceColor) {
    this.dark = dark;
    this.tint = GlassTheme.course(color, dark);
  }
  applyNormalAttribute(instance: ButtonAttribute): void {
    instance.stateEffect(false).hoverEffect(HoverEffect.None).outlineWidth(0)
      .backgroundColor(this.tint)
      .linearGradient({ angle: 145, colors: [[this.dark ? '#06FFFFFF' : '#26FFFFFF', 0], ['#00FFFFFF', 1]] })
      .shadow({ radius: 7, color: this.dark ? '#2510192A' : '#123C77BA', offsetY: 2 });
  }
  applyFocusedAttribute(instance: ButtonAttribute): void {
    this.applyNormalAttribute(instance);
    instance.outlineWidth(1).outlineColor(GlassTheme.accent(this.dark)).outlineRadius(10)
      .shadow(GlassTheme.focus(this.dark));
  }
  applyPressedAttribute(instance: ButtonAttribute): void {
    this.applyNormalAttribute(instance);
    instance.outlineWidth(1).outlineColor(GlassTheme.accent(this.dark)).outlineRadius(10);
  }
}

export class GlassInput implements AttributeModifier<TextInputAttribute> {
  private dark: boolean;
  private editing: boolean;
  constructor(dark: boolean, editing: boolean = false) { this.dark = dark; this.editing = editing; }
  applyNormalAttribute(instance: TextInputAttribute): void {
    // Keep the editable node on its native rendering path. Backdrop sampling
    // belongs to the containing panels, not to a live IME client.
    instance.backgroundColor(this.editing ? (this.dark ? '#B3202C3F' : '#B3DCE9F7') : GlassTheme.field(this.dark))
      .linearGradient({ angle: 145, colors: [[this.dark ? '#0AFFFFFF' : '#2EFFFFFF', 0], ['#00FFFFFF', 1]] })
      .shadow({ radius: 4, color: this.dark ? '#2510192A' : '#123C77BA', offsetY: 1 })
      .outlineWidth(0).fontColor(GlassTheme.ink(this.dark)).placeholderColor(GlassTheme.muted(this.dark))
      .caretColor(GlassTheme.accent(this.dark));
    if (this.editing) { this.applyFocusedAttribute(instance); }
  }
  applyFocusedAttribute(instance: TextInputAttribute): void {
    instance.shadow(GlassTheme.focus(this.dark)).outlineWidth(1.5).outlineColor(GlassTheme.accent(this.dark)).outlineRadius(14);
  }
}

export class GlassTextArea implements AttributeModifier<TextAreaAttribute> {
  private dark: boolean;
  private editing: boolean;
  constructor(dark: boolean, editing: boolean = false) { this.dark = dark; this.editing = editing; }
  applyNormalAttribute(instance: TextAreaAttribute): void {
    instance.backgroundColor(this.editing ? (this.dark ? '#B3202C3F' : '#B3DCE9F7') : GlassTheme.field(this.dark))
      .linearGradient({ angle: 145, colors: [[this.dark ? '#0AFFFFFF' : '#2EFFFFFF', 0], ['#00FFFFFF', 1]] })
      .shadow({ radius: 4, color: this.dark ? '#2510192A' : '#123C77BA', offsetY: 1 })
      .outlineWidth(0).fontColor(GlassTheme.ink(this.dark)).placeholderColor(GlassTheme.muted(this.dark))
      .caretColor(GlassTheme.accent(this.dark));
    if (this.editing) { this.applyFocusedAttribute(instance); }
  }
  applyFocusedAttribute(instance: TextAreaAttribute): void {
    instance.shadow(GlassTheme.focus(this.dark)).outlineWidth(1.5).outlineColor(GlassTheme.accent(this.dark)).outlineRadius(14);
  }
}

export class GlassToggle implements AttributeModifier<ToggleAttribute> {
  private dark: boolean;
  constructor(dark: boolean) { this.dark = dark; }
  applyNormalAttribute(instance: ToggleAttribute): void {
    instance.selectedColor(GlassTheme.primary(this.dark)).switchPointColor('#F4F8FE')
      .switchStyle({ unselectedColor: this.dark ? '#664B5A72' : '#66758DAD' });
  }
}

export class GlassSlider implements AttributeModifier<SliderAttribute> {
  private dark: boolean;
  constructor(dark: boolean) { this.dark = dark; }
  applyNormalAttribute(instance: SliderAttribute): void {
    instance.selectedColor(GlassTheme.accent(this.dark)).trackColor(this.dark ? '#334C7DD8' : '#303C77BA')
      .blockColor(this.dark ? '#DDE7F4' : '#FFFFFF').trackThickness(4);
  }
}

@Component
export struct GlassBackground {
  @Prop dark: boolean = false;

  build() {
    Stack() {
      Column().width('100%').height('100%').linearGradient({ angle: 180, colors: [
        [GlassTheme.background(this.dark), 0], [GlassTheme.backgroundEnd(this.dark), 1]
      ] }).expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
      Column().width('100%').height('100%').radialGradient({ center: ['16%', '10%'], radius: '65%',
        colors: [[this.dark ? '#8C2E4C8F' : '#99A8C8FF', 0], ['#00A8C8FF', 1]] })
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
      Column().width('100%').height('100%').radialGradient({ center: ['86%', '26%'], radius: '58%',
        colors: [[this.dark ? '#807A3E6F' : '#8CFFC7E0', 0], ['#00FFC7E0', 1]] })
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
      Column().width('100%').height('100%').radialGradient({ center: ['50%', '94%'], radius: '78%',
        colors: [[this.dark ? '#801E5E52' : '#8CB5F0D8', 0], ['#00B5F0D8', 1]] })
        .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
    }.id('glass-background').width('100%').height('100%')
      .expandSafeArea([SafeAreaType.SYSTEM], [SafeAreaEdge.BOTTOM])
      .hitTestBehavior(HitTestMode.None).accessibilityLevel('no')
  }
}
