package handler

import (
	"encoding/json"
	"io"
	"net/http"

	"github.com/quanttide/quanttide-auth-toolkit/packages/go/pkg/identity"
	"github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/httpx"
)

// decodeJSON 解码请求体，限制体积并拒绝未知字段。
func decodeJSON(r *http.Request, out any) error {
	dec := json.NewDecoder(io.LimitReader(r.Body, 1<<20))
	dec.DisallowUnknownFields()
	return dec.Decode(out)
}

// writeAuthError 对外错误口径：状态码与挑战头归 toolkit，响应体保持一层 {"error":"<code>"}。
func writeAuthError(w http.ResponseWriter, err error) {
	status, code, _ := identity.HTTPError(err)
	if challenge := identity.WWWAuthenticate(err); challenge != "" {
		w.Header().Set("WWW-Authenticate", challenge)
	}
	httpx.WriteError(w, httpx.Flat, status, code, "")
}

// requireUser 校验凭据并返回当前用户，供审计字段使用。
//
// 写入只对登录用户开放：任何持有有效凭据的账号都能写，不区分角色。
// 账号系统关闭（本地联调）时直接放行，返回零值用户（审计用户键为空）。
func requireUser(auth *identity.Client, authOff bool, w http.ResponseWriter, r *http.Request) (identity.User, bool) {
	if authOff {
		return identity.User{}, true
	}
	if auth == nil {
		httpx.WriteError(w, httpx.Flat, http.StatusServiceUnavailable, "auth_unavailable", "身份服务未配置")
		return identity.User{}, false
	}
	user, err := auth.UserInfo(r.Context(), r.Header.Get("Authorization"))
	if err != nil {
		writeAuthError(w, err)
		return identity.User{}, false
	}
	return user, true
}
