export enum MessageRole {
  USER = 'user',
  ASSISTANT = 'assistant'
}

export class Message {
  id: string;
  conversationId: string;
  role: MessageRole;
  content: string;
  timestamp: number;

  constructor(conversationId: string, role: MessageRole, content: string) {
    this.id = `${conversationId}_${Date.now()}`;
    this.conversationId = conversationId;
    this.role = role;
    this.content = content;
    this.timestamp = new Date().getTime();
  }
}