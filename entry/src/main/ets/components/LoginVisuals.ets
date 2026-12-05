/**
 * 登录页品牌件的单件：品牌方块（蓝色渐变圆角底 + 晚风课表 Logo）。
 *
 * 用系统原生 linearGradient 绘制，不引入位图，因此自动适配深色模式、
 * 分辨率与任意屏宽，也不会增加包体。它只负责视觉，不承载任何登录状态，
 * 交互全部留在 Index.ets 的登录卡里。
 */

/**
 * 品牌方块：蓝色渐变圆角底 + 晚风课表 Logo。
 *
 * Logo 自带透明通道，铺在饱和蓝底上比原来的玻璃壳更接近参考图，
 * 也不会被身后的极光背景二次洗色。
 */
@Component
export struct LoginBrandTile {
  @Prop tileSize: number = 92;

  build() {
    Stack() {
      Image($r('app.media.nightbreeze_logo'))
        .width('100%')
        .height('100%')
        .objectFit(ImageFit.Contain)
        .padding(this.tileSize * 0.14)
        .accessibilityLevel('no')
    }
    .width(this.tileSize)
    .height(this.tileSize)
    .borderRadius(this.tileSize * 0.22)
    .linearGradient({ angle: 135, colors: [['#0A72F0', 0], ['#0559C8', 1]] })
    .shadow({ radius: 18, color: '#330A62E8', offsetY: 6 })
    .accessibilityText('晚风课表')
  }
}
