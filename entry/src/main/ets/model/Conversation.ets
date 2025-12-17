export class Conversation {
  id: string;
  title: string;
  createTime: number;
  lastUpdateTime: number;

  constructor(id: string, title: string = '新对话') {
    this.id = id;
    this.title = title;
    this.createTime = new Date().getTime();
    this.lastUpdateTime = this.createTime;
  }
}