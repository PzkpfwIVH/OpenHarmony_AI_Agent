@Component
export struct CustomDialog {
  @Prop title: string = '';
  @Prop content: string = '';
  @Prop cancelText: string = '取消';
  @Prop confirmText: string = '确定';
  @Link isShow: boolean;
  @Consume dialogResult: boolean;

  build() {
    if (this.isShow) {
      Column({ space: 0 }) {
        // 遮罩层
        Blank()
          .width('100%')
          .height('100%')
          .backgroundColor('rgba(0,0,0,0.5)')
          .onClick(() => {
            this.isShow = false;
          })

        // 对话框内容
        Column({ space: 16 }) {
          Text(this.title)
            .fontSize(18)
            .fontWeight(FontWeight.Bold)
            .fontColor('#333333')

          Text(this.content)
            .fontSize(16)
            .fontColor('#666666')

          Row({ space: 12 }) {
            Button(this.cancelText, { type: ButtonType.Normal })
              .layoutWeight(1)
              .fontSize(16)
              .backgroundColor('#f0f0f0')
              .fontColor('#666666')
              .onClick(() => {
                this.dialogResult = false;
                this.isShow = false;
              })

            Button(this.confirmText, { type: ButtonType.Normal })
              .layoutWeight(1)
              .fontSize(16)
              .backgroundColor('#4a90e2')
              .fontColor('#ffffff')
              .onClick(() => {
                this.dialogResult = true;
                this.isShow = false;
              })
          }
          .width('100%')
          .height(44)
        }
        .width('80%')
        .padding(24)
        .backgroundColor('#ffffff')
        .borderRadius(16)
        .alignItems(HorizontalAlign.Center)
        .position({ x: '10%', y: '30%' })
      }
      .width('100%')
      .height('100%')
      .position({ x: 0, y: 0 })
    }
  }
}