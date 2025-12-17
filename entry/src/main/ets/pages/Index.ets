import { ConversationManager } from '../utils/ConversationManager';
import { AIService } from '../utils/AIService';
import { Conversation } from '../model/Conversation';
import { Message, MessageRole } from '../model/Message';

// 定义消息映射接口
interface MessageMapItem {
  role: MessageRole;
  content: string;
}

@Entry
@Component
struct Index {
  private convManager: ConversationManager = new ConversationManager();
  private aiService: AIService = AIService.getInstance();

  @State conversations: Conversation[] = [];
  @State currentConversation: Conversation | null = null;
  @State messages: Message[] = [];
  @State inputText: string = '';
  @State isLoading: boolean = false;
  @State showNewConvDialog: boolean = false;
  @State newConvTitle: string = '';
  @State showConfirmDelete: boolean = false;
  @State deleteConvId: string = '';

  // 用于流式输出的状态
  @State streamingMessageId: string = '';
  @State streamingContent: string = '';

  // List控制器，用于滚动到底部
  private listScroller: Scroller = new Scroller();

  aboutToAppear(): void {
    this.loadConversations();
  }

  loadConversations(): void {
    this.conversations = this.convManager.getConversations();
    if (this.conversations.length > 0 && !this.currentConversation) {
      this.currentConversation = this.conversations[0];
      this.loadMessages();
    }
  }

  loadMessages(): void {
    if (this.currentConversation) {
      this.messages = this.convManager.getMessages(this.currentConversation.id);
      // 滚动到底部
      setTimeout(() => {
        if (this.messages.length > 0) {
          // 使用scrollToIndex滚动到最后一条消息
          this.listScroller.scrollToIndex(this.messages.length - 1);
        }
      }, 100);
    }
  }

  // 选择对话
  selectConversation(conversation: Conversation): void {
    this.currentConversation = conversation;
    this.loadMessages();
  }

  // 创建新对话
  createNewConversation(): void {
    if (this.newConvTitle.trim()) {
      const conv = this.convManager.createConversation(this.newConvTitle);
      this.conversations = this.convManager.getConversations();
      this.selectConversation(conv);
      this.showNewConvDialog = false;
      this.newConvTitle = '';
    }
  }

  // 流式发送消息
  async sendMessage(): Promise<void> {
    if (!this.inputText.trim() || !this.currentConversation || this.isLoading) {
      return;
    }

    const userMessage = this.inputText.trim();
    this.inputText = '';

    // 添加用户消息
    this.convManager.addMessage(this.currentConversation.id, MessageRole.USER, userMessage);
    this.loadMessages();

    // 准备发送到AI
    this.isLoading = true;

    try {
      // 获取当前对话的所有消息用于上下文
      const allMessages = this.convManager.getMessages(this.currentConversation.id);

      // 创建消息映射数组
      const aiMessages: MessageMapItem[] = [];
      allMessages.forEach((msg: Message) => {
        aiMessages.push({
          role: msg.role,
          content: msg.content
        });
      });

      // 创建AI消息占位符
      const aiPlaceholderMessage = new Message(
        this.currentConversation.id,
        MessageRole.ASSISTANT,
        '正在思考...'
      );

      // 添加到对话管理器
      const aiMessagesList = this.convManager.getMessages(this.currentConversation.id);
      aiMessagesList.push(aiPlaceholderMessage);
      this.convManager.messages.set(this.currentConversation.id, aiMessagesList);

      // 更新状态用于流式输出
      this.streamingMessageId = aiPlaceholderMessage.id;
      this.streamingContent = '';

      // 重新加载消息
      this.loadMessages();

      // 调用AI流式服务
      await this.aiService.sendMessageStream(
        aiMessages,
        (chunk: string, done: boolean) => {
          if (chunk && !done) {
            // 更新流式内容
            this.streamingContent += chunk;

            // 更新消息内容
            const updatedMessages = this.convManager.getMessages(this.currentConversation!.id);
            const messageIndex = updatedMessages.findIndex(msg => msg.id === this.streamingMessageId);

            if (messageIndex !== -1) {
              updatedMessages[messageIndex].content = this.streamingContent;
              this.convManager.messages.set(this.currentConversation!.id, updatedMessages);

              // 触发UI更新
              this.loadMessages();
            }
          }

          if (done) {
            // 流式输出完成
            if (this.streamingContent.trim() === '') {
              // 如果内容为空，设置为默认回复
              this.streamingContent = '抱歉，AI暂时无法回复，请稍后再试。';
            }

            // 更新最终消息内容
            const finalMessages = this.convManager.getMessages(this.currentConversation!.id);
            const finalMessageIndex = finalMessages.findIndex(msg => msg.id === this.streamingMessageId);

            if (finalMessageIndex !== -1) {
              finalMessages[finalMessageIndex].content = this.streamingContent;
              this.convManager.messages.set(this.currentConversation!.id, finalMessages);
            }

            // 重置流式状态
            this.streamingMessageId = '';
            this.streamingContent = '';
            this.isLoading = false;
          }
        }
      );

    } catch (error) {
      // 添加错误消息
      const errorMsg = error instanceof Error ? error.message : String(error);
      this.convManager.addMessage(
        this.currentConversation.id,
        MessageRole.ASSISTANT,
        `抱歉，发生了错误：${errorMsg}`
      );
      this.loadMessages();

      // 重置状态
      this.streamingMessageId = '';
      this.streamingContent = '';
      this.isLoading = false;
    }
  }

  // 删除对话
  deleteConversation(conversationId: string): void {
    if (this.convManager.deleteConversation(conversationId)) {
      this.conversations = this.convManager.getConversations();

      if (this.currentConversation?.id === conversationId) {
        this.currentConversation = this.conversations.length > 0 ? this.conversations[0] : null;
        if (this.currentConversation) {
          this.loadMessages();
        } else {
          this.messages = [];
        }
      }
    }
    this.showConfirmDelete = false;
  }

  build() {
    Column({ space: 0 }) {
      // 顶部：对话选择区域
      this.buildConversationHeader()

      // 中部：对话历史记录区域
      this.buildMessageList()

      // 底部：输入区域
      this.buildInputArea()
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#f5f5f5')
  }

  @Builder
  buildConversationHeader() {
    Column() {
      // 标题和新建按钮
      Row({ space: 8 }) {
        Text('AI助手')
          .fontSize(20)
          .fontWeight(FontWeight.Bold)
          .layoutWeight(1)

        Button('+ 新建对话', { type: ButtonType.Normal })
          .fontSize(14)
          .backgroundColor('#4a90e2')
          .onClick(() => {
            this.showNewConvDialog = true;
          })
      }
      .width('100%')
      .padding(12)
      .backgroundColor('#ffffff')

      // 对话列表
      Scroll() {
        Column() {
          ForEach(this.conversations, (conversation: Conversation) => {
            Row({ space: 8 }) {
              // 对话项
              Row() {
                Text(conversation.title)
                  .fontSize(16)
                  .fontColor(this.currentConversation?.id === conversation.id ? '#4a90e2' : '#333333')
                  .maxLines(1)
                  .textOverflow({ overflow: TextOverflow.Ellipsis })

                Text(this.formatTime(conversation.lastUpdateTime))
                  .fontSize(12)
                  .fontColor('#999999')
              }
              .layoutWeight(1)
              .padding({ left: 16, right: 8, top: 12, bottom: 12 })
              .backgroundColor(this.currentConversation?.id === conversation.id ? '#f0f8ff' : '#ffffff')
              .borderRadius(8)
              .onClick(() => {
                this.selectConversation(conversation);
              })

              // 删除按钮
              Button('删除')
                .fontSize(12)
                .type(ButtonType.Normal)
                .backgroundColor('#ff6b6b')
                .onClick(() => {
                  this.deleteConvId = conversation.id;
                  this.showConfirmDelete = true;
                })
            }
            .width('100%')
            .padding({ right: 12 })
          }, (conversation: Conversation) => conversation.id)
        }
        .width('100%')
      }
      .height(200)
      .backgroundColor('#ffffff')
      .padding({ top: 4 })
    }
    .border({ width: { bottom: 1 }, color: '#e0e0e0' })

    // 新建对话对话框
    if (this.showNewConvDialog) {
      this.buildNewConversationDialog()
    }

    // 确认删除对话框
    if (this.showConfirmDelete) {
      this.buildConfirmDeleteDialog()
    }
  }

  @Builder
  buildNewConversationDialog() {
    Column() {
      // 遮罩层
      Blank()
        .width('100%')
        .height('100%')
        .backgroundColor('rgba(0,0,0,0.5)')
        .onClick(() => {
          this.showNewConvDialog = false;
        })

      // 对话框内容
      Column({ space: 20 }) {
        Text('新建对话')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333333')

        TextInput({ placeholder: '请输入对话标题（可选）', text: this.newConvTitle })
          .width('100%')
          .height(44)
          .fontSize(16)
          .padding(8)
          .backgroundColor('#ffffff')
          .borderRadius(8)
          .border({ width: 1, color: '#e0e0e0' })
          .onChange((value: string) => {
            this.newConvTitle = value;
          })

        Row({ space: 12 }) {
          Button('取消', { type: ButtonType.Normal })
            .layoutWeight(1)
            .fontSize(16)
            .backgroundColor('#f0f0f0')
            .fontColor('#666666')
            .onClick(() => {
              this.showNewConvDialog = false;
              this.newConvTitle = '';
            })

          Button('确定', { type: ButtonType.Normal })
            .layoutWeight(1)
            .fontSize(16)
            .backgroundColor('#4a90e2')
            .fontColor('#ffffff')
            .onClick(() => {
              this.createNewConversation();
            })
        }
        .width('100%')
        .height(44)
      }
      .width('80%')
      .padding(24)
      .backgroundColor('#ffffff')
      .borderRadius(16)
      .position({ x: '10%', y: '30%' })
    }
    .width('100%')
    .height('100%')
    .position({ x: 0, y: 0 })
  }

  @Builder
  buildConfirmDeleteDialog() {
    Column() {
      // 遮罩层
      Blank()
        .width('100%')
        .height('100%')
        .backgroundColor('rgba(0,0,0,0.5)')
        .onClick(() => {
          this.showConfirmDelete = false;
        })

      // 对话框内容
      Column({ space: 20 }) {
        Text('确认删除')
          .fontSize(18)
          .fontWeight(FontWeight.Bold)
          .fontColor('#333333')

        Text('确定要删除这个对话吗？删除后不可恢复。')
          .fontSize(16)
          .fontColor('#666666')
          .textAlign(TextAlign.Center)

        Row({ space: 12 }) {
          Button('取消', { type: ButtonType.Normal })
            .layoutWeight(1)
            .fontSize(16)
            .backgroundColor('#f0f0f0')
            .fontColor('#666666')
            .onClick(() => {
              this.showConfirmDelete = false;
            })

          Button('删除', { type: ButtonType.Normal })
            .layoutWeight(1)
            .fontSize(16)
            .backgroundColor('#ff6b6b')
            .fontColor('#ffffff')
            .onClick(() => {
              this.deleteConversation(this.deleteConvId);
            })
        }
        .width('100%')
        .height(44)
      }
      .width('80%')
      .padding(24)
      .backgroundColor('#ffffff')
      .borderRadius(16)
      .position({ x: '10%', y: '30%' })
    }
    .width('100%')
    .height('100%')
    .position({ x: 0, y: 0 })
  }

  @Builder
  buildMessageList() {
    Column() {
      if (this.messages.length === 0) {
        // 空状态
        Column({ space: 12 }) {
          // 使用简单文本代替图片
          Text('🤖')
            .fontSize(80)

          Text('开始新的对话')
            .fontSize(18)
            .fontColor('#999999')
        }
        .width('100%')
        .height('100%')
        .justifyContent(FlexAlign.Center)
      } else {
        // 消息列表
        Scroll(this.listScroller) {
          Column({ space: 16 }) {
            ForEach(this.messages, (message: Message) => {
              this.buildMessageBubble(message)
            }, (message: Message) => message.id)

            // 流式输出时的加载指示器
            if (this.isLoading && this.streamingContent === '') {
              this.buildLoadingIndicator()
            }
          }
          .width('100%')
          .padding(16)
        }
        .scrollable(ScrollDirection.Vertical)
        .scrollBar(BarState.Auto)
        .scrollBarColor('#cccccc')
        .scrollBarWidth(4)
        .onScroll(() => {
          // 滚动时自动滚动到底部
          this.listScroller.scrollToIndex(this.messages.length - 1);
        })
      }
    }
    .layoutWeight(1)
    .backgroundColor('#f5f5f5')
  }

  @Builder
  buildMessageBubble(message: Message) {
    // 在UI组件外计算是否为用户消息
    // const isUser = (message.role!=undefined)&&(message.role === MessageRole.USER);

    Row() {
      if ((message.role!=undefined)&&!(message.role === MessageRole.USER)) {
        // AI头像 - 使用文本代替图片
        Text('🤖')
          .width(32)
          .height(32)
          .fontSize(20)
          .textAlign(TextAlign.Center)
          .backgroundColor('#e0e0e0')
          .borderRadius(16)
          .margin({ right: 8 })
      }

      Column({ space: 4 }) {
        // 消息内容
        Text(message.content)
          .fontSize(16)
          .fontColor((message.role!=undefined)&&(message.role === MessageRole.USER) ? '#ffffff' : '#333333')
          .textAlign((message.role!=undefined)&&(message.role === MessageRole.USER) ? TextAlign.End : TextAlign.Start)
          .padding(12)
          .backgroundColor((message.role!=undefined)&&(message.role === MessageRole.USER) ? '#4a90e2' : '#ffffff')
          .borderRadius(12)
          .border({
            radius: 12,
            width: (message.role!=undefined)&&(message.role === MessageRole.USER) ? 0 : 1,
            color: '#e0e0e0'
          })
          .constraintSize({ maxWidth: '80%' })

        // 时间戳
        Text(this.formatTime(message.timestamp))
          .fontSize(12)
          .fontColor('#999999')
          .textAlign((message.role!=undefined)&&(message.role === MessageRole.USER) ? TextAlign.End : TextAlign.Start)
      }
      .alignItems((message.role!=undefined)&&(message.role === MessageRole.USER) ? HorizontalAlign.End : HorizontalAlign.Start)

      if ((message.role!=undefined)&&(message.role === MessageRole.USER)) {
        // 用户头像 - 使用文本代替图片
        Text('👤')
          .width(32)
          .height(32)
          .fontSize(20)
          .textAlign(TextAlign.Center)
          .backgroundColor('#e0e0e0')
          .borderRadius(16)
          .margin({ left: 8 })
      }
    }
    .justifyContent((message.role!=undefined)&&(message.role === MessageRole.USER) ? FlexAlign.End : FlexAlign.Start)
    .width('100%')
  }

  @Builder
  buildLoadingIndicator() {
    Row({ space: 8 }) {
      // 打字动画效果
      Column({ space: 4 }) {
        Row({ space: 4 }) {
          ForEach([0, 1, 2], (index: number) => {
            Text('•')
              .fontSize(24)
              .fontColor('#4a90e2')
              .opacity(this.getDotOpacity(index))
          }, (index: number) => index.toString())
        }

        Text('AI正在思考...')
          .fontSize(14)
          .fontColor('#999999')
      }
    }
    .justifyContent(FlexAlign.Start)
    .padding({ left: 16, top: 12, bottom: 12 })
    .backgroundColor('#f0f8ff')
    .borderRadius(12)
    .margin({ left: 60, right: 16 })
  }

  // 获取圆点的不透明度以创建动画效果
  private getDotOpacity(index: number): number {
    const baseTime = Date.now() % 1200;
    if (index === 0) return (baseTime < 400) ? 1 : 0.3;
    if (index === 1) return (baseTime >= 400 && baseTime < 800) ? 1 : 0.3;
    return (baseTime >= 800) ? 1 : 0.3;
  }

  @Builder
  buildInputArea() {
    Column({ space: 8 }) {
      Row({ space: 8 }) {
        TextInput({ text: this.inputText, placeholder: '输入消息...' })
          .layoutWeight(1)
          .height(44)
          .fontSize(16)
          .padding(8)
          .backgroundColor('#ffffff')
          .borderRadius(8)
          .border({ width: 1, color: '#e0e0e0' })
          .onChange((value: string) => {
            this.inputText = value;
          })
          .onSubmit(() => {
            this.sendMessage();
          })

        Button('发送', { type: ButtonType.Normal })
          .width(80)
          .height(44)
          .fontSize(16)
          .backgroundColor(this.inputText.trim() && !this.isLoading ? '#4a90e2' : '#cccccc')
          .enabled(!!this.inputText.trim() && !this.isLoading)
          .onClick(() => {
            this.sendMessage();
          })
      }
      .width('100%')
      .padding(12)
      .backgroundColor('#ffffff')
      .border({ width: { top: 1 }, color: '#e0e0e0' })
    }
  }

  // 格式化时间显示
  private formatTime(timestamp: number): string {
    const date = new Date(timestamp);
    const now = new Date();
    const today = new Date(now.getFullYear(), now.getMonth(), now.getDate());
    const yesterday = new Date(today.getTime() - 24 * 60 * 60 * 1000);

    if (timestamp >= today.getTime()) {
      return date.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
    } else if (timestamp >= yesterday.getTime()) {
      return '昨天 ' + date.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
    } else {
      return date.toLocaleDateString([], { month: 'short', day: 'numeric' });
    }
  }
}