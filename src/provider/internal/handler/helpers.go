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
