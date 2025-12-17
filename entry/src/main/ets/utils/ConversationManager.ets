import { Conversation } from '../model/Conversation';
import { Message, MessageRole } from '../model/Message';

export class ConversationManager {
  conversations: Conversation[] = [];
  messages: Map<string, Message[]> = new Map();

  constructor() {
    this.loadFromStorage();
  }

  // 创建新对话
  createConversation(title?: string): Conversation {
    const id = `conv_${Date.now()}_${Math.random().toString(36).substr(2, 9)}`;
    const conversation = new Conversation(id, title || `对话 ${this.conversations.length + 1}`);
    this.conversations.unshift(conversation);
    this.messages.set(id, []);
    this.saveToStorage();
    return conversation;
  }

  // 获取所有对话
  getConversations(): Conversation[] {
    return this.conversations;
  }

  // 获取对话消息
  getMessages(conversationId: string): Message[] {
    return this.messages.get(conversationId) || [];
  }

  // 添加消息
  addMessage(conversationId: string, role: MessageRole, content: string): Message {
    const message = new Message(conversationId, role, content);
    const messages = this.messages.get(conversationId) || [];
    messages.push(message);
    this.messages.set(conversationId, messages);

    // 更新对话的最后更新时间
    const conversation = this.conversations.find(c => c.id === conversationId);
    if (conversation) {
      conversation.lastUpdateTime = new Date().getTime();
      conversation.title = this.generateTitle(messages);
    }

    this.saveToStorage();
    return message;
  }

  // 从消息中生成标题
  private generateTitle(messages: Message[]): string {
    const userMessages = messages.filter(m => m.role === MessageRole.USER);
    if (userMessages.length > 0) {
      const firstUserMessage = userMessages[0].content;
      return firstUserMessage.length > 20
        ? firstUserMessage.substring(0, 20) + '...'
        : firstUserMessage;
    }
    return '新对话';
  }

  // 删除对话
  deleteConversation(conversationId: string): boolean {
    const index = this.conversations.findIndex(c => c.id === conversationId);
    if (index !== -1) {
      this.conversations.splice(index, 1);
      this.messages.delete(conversationId);
      this.saveToStorage();
      return true;
    }
    return false;
  }

  // 保存到本地存储
  private saveToStorage(): void {
    // 这里可以使用Preferences进行持久化存储
    // 为简化示例，暂时使用内存存储
  }

  // 从本地存储加载
  private loadFromStorage(): void {
    // 这里可以从Preferences加载持久化的数据
    // 为简化示例，暂时创建一个默认对话
    const defaultConv = this.createConversation('欢迎使用AI助手');
    this.addMessage(defaultConv.id, MessageRole.ASSISTANT, '您好！我是您的AI助手，有什么可以帮您的吗？');
  }
}