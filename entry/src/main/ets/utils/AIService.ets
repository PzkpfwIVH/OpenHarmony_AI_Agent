import http from '@ohos.net.http';
import { MessageRole } from '../model/Message';

// 定义消息接口
export interface ChatMessage {
  role: MessageRole;
  content: string;
}

// 定义流式响应接口
export interface StreamResponse {
  content: string;
  done: boolean;
  error?: string;
}

// 定义HTTP请求选项接口
interface HttpRequestOptions {
  method: http.RequestMethod;
  header: Record<string, string>;
  extraData: string;
  readTimeout?: number;
  connectTimeout?: number;
}

interface RequestBody{
  model: string,
  messages: ChatMessage[],
  temperature: number,
  top_p: number,
  stream: boolean // 启用流式输出
}

export class AIService {
  private static instance: AIService;
  private apiKey: string = '8c30d6757cf34529a83a9356212e4cd3.ImeqelXp8K1ou4Re'; // 请替换为你的实际API密钥
  private apiUrl: string = 'https://open.bigmodel.cn/api/paas/v4/chat/completions';

  static getInstance(): AIService {
    if (!AIService.instance) {
      AIService.instance = new AIService();
    }
    return AIService.instance;
  }

  // 流式发送消息到AI
  async sendMessageStream(
    messages: ChatMessage[],
    onChunk: (chunk: string, done: boolean) => void
  ): Promise<void> {
    try {
      const httpRequest = http.createHttp();
      const requestBody: RequestBody = {
        model: 'glm-4.5-flash',
        messages: messages,
        temperature: 0.7,
        top_p: 0.7,
        stream: true // 启用流式输出
      };
      /*const requestBody = {
        model: 'glm-4.5-flash',
        messages: messages,
        temperature: 0.7,
        top_p: 0.7,
        stream: true // 启用流式输出
      };*/

      const options: HttpRequestOptions = {
        method: http.RequestMethod.POST,
        header: {
          'Content-Type': 'application/json',
          'Authorization': `Bearer ${this.apiKey}`
        },
        extraData: JSON.stringify(requestBody),
        readTimeout: 60000 // 60秒超时
      };

      return new Promise((resolve, reject) => {
        httpRequest.request(this.apiUrl, options, (err: Error, data: http.HttpResponse) => {
          if (err) {
            console.error('AI请求失败:', JSON.stringify(err));
            onChunk('网络请求失败，请检查网络连接', true);
            reject(new Error('网络请求失败，请检查网络连接'));
            return;
          }

          if (data.responseCode === 200) {
            try {
              const result = data.result as string;
              this.processStreamResponse(result, onChunk);
              resolve();
            } catch (parseError) {
              console.error('解析流式响应失败:', parseError);
              onChunk('解析AI响应失败', true);
              reject(new Error('解析AI响应失败'));
            }
          } else {
            console.error('AI服务错误:', data.responseCode, data.result);
            onChunk(`AI服务错误: ${data.responseCode}`, true);
            reject(new Error(`AI服务错误: ${data.responseCode}`));
          }

          httpRequest.destroy();
        });
      });
    } catch (error) {
      console.error('发送消息异常:', error);
      onChunk('发送消息异常', true);
      throw new Error('发送消息异常');
    }
  }

  // 处理流式响应
  private processStreamResponse(
    response: string,
    onChunk: (chunk: string, done: boolean) => void
  ): void {
    try {
      // 按行分割响应
      const lines = response.split('\n');
      let fullContent = '';

      for (const line of lines) {
        const trimmedLine = line.trim();

        // 跳过空行和注释
        if (trimmedLine === '' || trimmedLine.startsWith(':')) {
          continue;
        }

        // 检查是否为数据行
        if (trimmedLine.startsWith('data: ')) {
          const data = trimmedLine.substring(6);

          // 检查是否为结束标记
          if (data === '[DONE]') {
            onChunk('', true); // 发送完成信号
            break;
          }

          try {
            let parsedData:Record<string, Record<string, Record<string, string>>[]> = JSON.parse(data);
            if (parsedData.choices){
              //let choice:Record<string, Record<string, string>>[] = parsedData.choices;
              if (parsedData.choices[0] && parsedData.choices[0].delta) {
                //let delta_res:Record<string, string> = choice[0].delta;
                const content:string = parsedData.choices[0].delta.content || '';

                if (content) {
                  fullContent += content;
                  // 发送当前片段
                  onChunk(content, false);
                }
              }
            }
            // 提取内容

          } catch (parseError) {
            console.error('解析流式数据失败:', parseError);
          }
        }
      }

    } catch (error) {
      console.error('处理流式响应异常:', error);
      onChunk('处理响应异常', true);
    }
  }

  // 设置API密钥
  setApiKey(key: string): void {
    this.apiKey = key;
  }
}