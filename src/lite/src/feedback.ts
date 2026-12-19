/**
 * 反馈模型与数据源：页面契约（卡片标题/摘要、详情正文）对齐运营云 provider。
 *
 * 数据源：GET /qtcloud-operation/feedbacks；
 * 「我的」经 qtcloud-auth /userinfo 取当前账号，再按 created_by 过滤。
 */

export interface Feedback {
  id: string
  title: string
  description: string
  content: string
  created_at: string
  updated_at: string
  created_by: string
  updated_by: string
}

export interface Me {
  sub: string
  username?: string
  nickname?: string
}

/** 运营云 API 基址：默认走线上网关，可用 VITE_QTCLOUD_OPERATION_API_BASE_URL 覆盖 */
export function operationApiBase(): string {
  const fromEnv = import.meta.env.VITE_QTCLOUD_OPERATION_API_BASE_URL as string | undefined
  const base = fromEnv && fromEnv.trim() ? fromEnv.trim() : 'https://api.quanttide.com/qtcloud-operation'
  return base.replace(/\/+$/, '')
}

/** 身份云基址：默认走线上网关，可用 VITE_QTCLOUD_AUTH_API_BASE_URL 覆盖 */
export function authApiBase(): string {
  const fromEnv = import.meta.env.VITE_QTCLOUD_AUTH_API_BASE_URL as string | undefined
  const base = fromEnv && fromEnv.trim() ? fromEnv.trim() : 'https://api.quanttide.com/qtcloud-auth'
  return base.replace(/\/+$/, '')
}

/** 加载全部反馈（最新在前由服务端排序） */
export async function fetchFeedbacks(signal?: AbortSignal): Promise<Feedback[]> {
  const resp = await fetch(`${operationApiBase()}/feedbacks`, { signal })
  if (!resp.ok) {
    throw new Error(`加载反馈失败（HTTP ${resp.status}）`)
  }
  return (await resp.json()) as Feedback[]
}

/** 用访问令牌向身份云取当前账号 */
export async function fetchMe(token: string): Promise<Me> {
  const resp = await fetch(`${authApiBase()}/userinfo`, {
    headers: { Authorization: `Bearer ${token}` },
  })
  if (!resp.ok) {
    throw new Error(`身份校验失败（HTTP ${resp.status}）`)
  }
  return (await resp.json()) as Me
}

/** 反馈归属当前账号：created_by 记的是账号 sub 或 username */
export function isMine(feedback: Feedback, me: Me): boolean {
  return feedback.created_by === me.sub || feedback.created_by === me.username
}
