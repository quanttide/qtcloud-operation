/**
 * 反馈数据源。反馈模型直接复用产品运营标准库 `quanttide-operation`。
 *
 * 数据源：GET /qtcloud-operation/feedbacks，返回 `id`、`content`；
 * 写入 POST /qtcloud-operation/feedbacks，需带 qtcloud-auth 令牌。
 */
import type { Feedback } from 'quanttide-operation'

export type { Feedback }

/** 运营云 API 基址：默认走线上网关，可用 VITE_QTCLOUD_OPERATION_API_BASE_URL 覆盖 */
export function operationApiBase(): string {
  const fromEnv = import.meta.env.VITE_QTCLOUD_OPERATION_API_BASE_URL as string | undefined
  const base = fromEnv && fromEnv.trim() ? fromEnv.trim() : 'https://api.quanttide.com/qtcloud-operation'
  return base.replace(/\/+$/, '')
}

/** 写入失败：带状态码与 provider 的错误码，令牌失效另标 unauthenticated */
export class FeedbackApiError extends Error {
  constructor(
    readonly status: number,
    readonly code: string,
    message: string,
  ) {
    super(message)
    this.name = 'FeedbackApiError'
  }
}

/** 把失败响应翻成带原因的异常；422 的质检违规取 provider 的 message */
async function failed(resp: Response, action: string): Promise<FeedbackApiError> {
  if (resp.status === 401 || resp.status === 403) {
    return new FeedbackApiError(resp.status, 'unauthenticated', '登录已失效，请重新粘贴登录码')
  }
  let code = ''
  let detail = ''
  try {
    const body = (await resp.json()) as { error?: string; message?: string }
    code = body.error ?? ''
    detail = body.message ?? ''
  } catch {
    // 响应不是 JSON，退回状态码
  }
  const reason = detail ? `${action}失败：${detail}` : `${action}失败（HTTP ${resp.status}）`
  return new FeedbackApiError(resp.status, code, reason)
}

/** 加载全部反馈 */
export async function fetchFeedbacks(signal?: AbortSignal): Promise<Feedback[]> {
  const resp = await fetch(`${operationApiBase()}/feedbacks`, { signal })
  if (!resp.ok) {
    throw await failed(resp, '加载反馈')
  }
  return (await resp.json()) as Feedback[]
}

/** 提交一条反馈；`content` 是原话，不做整理 */
export async function createFeedback(content: string, token: string): Promise<Feedback> {
  const resp = await fetch(`${operationApiBase()}/feedbacks`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', Authorization: `Bearer ${token}` },
    body: JSON.stringify({ content }),
  })
  if (!resp.ok) {
    throw await failed(resp, '提交反馈')
  }
  return (await resp.json()) as Feedback
}
