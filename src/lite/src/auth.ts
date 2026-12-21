/**
 * 登录态：账号密码登录 qtcloud-auth，用官方的 `quanttide-auth` / `react-quanttide-auth`。
 *
 * 端点、失败语义、token 存储都在库里：`POST /oauth/token`（`grant_type=password`），
 * token 存 localStorage 的 `quanttide-auth-jwt`。这里只把身份云地址接到本仓的构建变量。
 */
import { AuthClient, DEFAULT_BASE_URL } from 'quanttide-auth'

/** 身份云地址：与 provider 同网关，可用 VITE_QTCLOUD_AUTH_API_BASE_URL 覆盖 */
export function authApiBase(): string {
  const fromEnv = import.meta.env.VITE_QTCLOUD_AUTH_API_BASE_URL as string | undefined
  const base = fromEnv && fromEnv.trim() ? fromEnv.trim() : DEFAULT_BASE_URL
  return base.replace(/\/+$/, '')
}

/** 单例：AuthProvider 与页面共用同一份登录态 */
export const authClient = new AuthClient({ baseUrl: authApiBase() })
