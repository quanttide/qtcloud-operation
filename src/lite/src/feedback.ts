/**
 * 反馈数据源。反馈模型直接复用产品运营标准库 `quanttide-operation`。
 *
 * 数据源：GET /qtcloud-operation/feedbacks，返回 `id`、`content`。
 */
import type { Feedback } from 'quanttide-operation'

export type { Feedback }

/** 运营云 API 基址：默认走线上网关，可用 VITE_QTCLOUD_OPERATION_API_BASE_URL 覆盖 */
export function operationApiBase(): string {
  const fromEnv = import.meta.env.VITE_QTCLOUD_OPERATION_API_BASE_URL as string | undefined
  const base = fromEnv && fromEnv.trim() ? fromEnv.trim() : 'https://api.quanttide.com/qtcloud-operation'
  return base.replace(/\/+$/, '')
}

/** 加载全部反馈 */
export async function fetchFeedbacks(signal?: AbortSignal): Promise<Feedback[]> {
  const resp = await fetch(`${operationApiBase()}/feedbacks`, { signal })
  if (!resp.ok) {
    throw new Error(`加载反馈失败（HTTP ${resp.status}）`)
  }
  return (await resp.json()) as Feedback[]
}
