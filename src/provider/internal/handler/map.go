package handler

import (
	"crypto/rand"
	"errors"
	"fmt"
	"net/http"
	"strings"

	"github.com/quanttide/quanttide-auth-toolkit/packages/go/pkg/identity"
	"github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/httpx"
	corestorage "github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/storage"
	quanttide_operation "github.com/quanttide/quanttide-operation-toolkit/packages/go/pkg"

	"github.com/quanttide/qtcloud-operation-provider/internal/storage"
)

// MapHandler 提供用户故事地图 CRUD：读公开；写需登录用户；改、删限建档人本人。
//
// 地图复用标准库 quanttide_operation.StoryMap，只排已建档的用户故事；落点故事必须
// 在故事库中存在，位置与落点的数组顺序原样落库。
type MapHandler struct {
	store   *storage.MapStore
	stories *storage.StoryStore
	auth    *identity.Client
	authOff bool
}

// NewMapHandler 构造用户故事地图处理器。
func NewMapHandler(s *storage.MapStore, stories *storage.StoryStore, auth *identity.Client, authOff bool) *MapHandler {
	return &MapHandler{store: s, stories: stories, auth: auth, authOff: authOff}
}

// Register 挂上用户故事地图路由。
func (h *MapHandler) Register(mux *http.ServeMux) {
	mux.HandleFunc("GET /maps", h.List)
	mux.HandleFunc("GET /maps/{id}", h.Get)
	mux.HandleFunc("POST /maps", h.Create)
	mux.HandleFunc("PUT /maps/{id}", h.Update)
	mux.HandleFunc("DELETE /maps/{id}", h.Delete)
}

// List GET /maps：公开只读。
func (h *MapHandler) List(w http.ResponseWriter, _ *http.Request) {
	items, err := h.store.List()
	if err != nil {
		writeMapStoreError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, items)
}

// Get GET /maps/{id}：公开只读。
func (h *MapHandler) Get(w http.ResponseWriter, r *http.Request) {
	item, err := h.store.Get(r.PathValue("id"))
	if err != nil {
		writeMapStoreError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, item)
}

// Create POST /maps：登录用户新建。
//
// 请求体是 journeys 与 placements（可带 business／product）；id 与审计属性由服务端生成。
func (h *MapHandler) Create(w http.ResponseWriter, r *http.Request) {
	user, ok := requireUser(h.auth, h.authOff, w, r)
	if !ok {
		return
	}
	var in storage.MapRecord
	if err := decodeJSON(r, &in); err != nil {
		httpx.WriteError(w, httpx.Flat, http.StatusBadRequest, "invalid_request", "请求体不是合法 JSON")
		return
	}
	id, err := newMapID()
	if err != nil {
		httpx.WriteError(w, httpx.Flat, http.StatusInternalServerError, "internal_error", err.Error())
		return
	}
	in.ID = id
	if !normalizeScope(w, &in) {
		return
	}
	if !h.checkScopeFree(w, in.Business, in.Product, "") {
		return
	}
	if !validateMap(w, h.stories, &in.StoryMap) {
		return
	}
	now := auditStamp()
	in.CreatedBy = user.Sub
	in.UpdatedBy = user.Sub
	in.CreatedAt = now
	in.UpdatedAt = now
	created, err := h.store.Create(&in)
	if err != nil {
		writeMapStoreError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusCreated, created)
}

// Update PUT /maps/{id}：登录用户替换 journeys、placements 与范围标记，仅限建档人本人。
func (h *MapHandler) Update(w http.ResponseWriter, r *http.Request) {
	user, ok := requireUser(h.auth, h.authOff, w, r)
	if !ok {
		return
	}
	id := r.PathValue("id")
	item, err := h.store.Get(id)
	if err != nil {
		writeMapStoreError(w, err)
		return
	}
	var in storage.MapRecord
	if err := decodeJSON(r, &in); err != nil {
		httpx.WriteError(w, httpx.Flat, http.StatusBadRequest, "invalid_request", "请求体不是合法 JSON")
		return
	}
	if item.CreatedBy != user.Sub {
		writeNotAuthor(w, "用户故事地图")
		return
	}
	item.Journeys = in.Journeys
	item.Placements = in.Placements
	item.Business = in.Business
	item.Product = in.Product
	if !normalizeScope(w, item) {
		return
	}
	if !h.checkScopeFree(w, item.Business, item.Product, id) {
		return
	}
	if !validateMap(w, h.stories, &item.StoryMap) {
		return
	}
	// created_* 保留原值，只刷更新面。
	item.UpdatedBy = user.Sub
	item.UpdatedAt = auditStamp()
	updated, err := h.store.Update(id, item)
	if err != nil {
		writeMapStoreError(w, err)
		return
	}
	httpx.WriteJSON(w, http.StatusOK, updated)
}

// Delete DELETE /maps/{id}：登录用户删除，仅限建档人本人。
func (h *MapHandler) Delete(w http.ResponseWriter, r *http.Request) {
	user, ok := requireUser(h.auth, h.authOff, w, r)
	if !ok {
		return
	}
	id := r.PathValue("id")
	item, err := h.store.Get(id)
	if err != nil {
		writeMapStoreError(w, err)
		return
	}
	if item.CreatedBy != user.Sub {
		writeNotAuthor(w, "用户故事地图")
		return
	}
	if err := h.store.Delete(id); err != nil {
		writeMapStoreError(w, err)
		return
	}
	httpx.WriteNoContent(w)
}

// normalizeScope 规整并校验地图范围：一范围一图，图名取范围名，业务与产品都不能缺。
func normalizeScope(w http.ResponseWriter, m *storage.MapRecord) bool {
	m.Business = strings.TrimSpace(m.Business)
	m.Product = strings.TrimSpace(m.Product)
	if m.Business == "" || m.Product == "" {
		writeMapInvalid(w, "地图必须带 business 与 product：一范围一图，图名取范围名")
		return false
	}
	return true
}

// checkScopeFree 确认该范围还没有别的地图：同一业务、同一产品只能有一张图。
//
// excludeID 是正在改的地图，判重时跳过自己。
func (h *MapHandler) checkScopeFree(w http.ResponseWriter, business, product, excludeID string) bool {
	items, err := h.store.List()
	if err != nil {
		writeMapStoreError(w, err)
		return false
	}
	for _, it := range items {
		if it.ID == excludeID {
			continue
		}
		if it.Business == business && it.Product == product {
			httpx.WriteError(w, httpx.Flat, http.StatusConflict, "duplicate_map",
				fmt.Sprintf("该范围已有用户故事地图：%s（%s / %s）", it.ID, business, product))
			return false
		}
	}
	return true
}

// validateMap 校验地图形状与落点引用，并补齐空数组。
//
// 形状复用标准库 StoryMap.Validate；平台已建档故事 ID 是 32 位 hex，不是 UUID，
// 所以先把落点 story_id 换成占位 UUID 再交给标准库校验，故事是否存在另查故事库。
// 同一故事重复出现先按原始 ID 判，避免错误信息落到占位 UUID 上。
func validateMap(w http.ResponseWriter, stories *storage.StoryStore, m *quanttide_operation.StoryMap) bool {
	if m.Journeys == nil {
		m.Journeys = []quanttide_operation.Journey{}
	}
	if m.Placements == nil {
		m.Placements = []quanttide_operation.Placement{}
	}

	seen := make(map[string]bool, len(m.Placements))
	for i, p := range m.Placements {
		if p.StoryID == "" {
			writeMapInvalid(w, fmt.Sprintf("第 %d 个落点的 story_id 不能为空", i+1))
			return false
		}
		if seen[p.StoryID] {
			writeMapInvalid(w, "同一故事在地图上出现多次："+p.StoryID)
			return false
		}
		seen[p.StoryID] = true
	}

	normalized := *m
	normalized.Placements = make([]quanttide_operation.Placement, len(m.Placements))
	for i, p := range m.Placements {
		normalized.Placements[i] = p
		normalized.Placements[i].StoryID = fmt.Sprintf("00000000-0000-4000-8000-%012x", i+1)
	}
	if err := normalized.Validate(); err != nil {
		writeMapInvalid(w, err.Error())
		return false
	}

	for i, p := range m.Placements {
		if _, err := stories.Get(p.StoryID); err != nil {
			if errors.Is(err, corestorage.ErrNotFound) {
				writeMapInvalid(w, fmt.Sprintf("第 %d 个落点的 story_id 指向不存在的用户故事：%s", i+1, p.StoryID))
				return false
			}
			httpx.WriteError(w, httpx.Flat, http.StatusInternalServerError, "internal_error", err.Error())
			return false
		}
	}
	return true
}

// writeMapInvalid 返回地图校验失败。
func writeMapInvalid(w http.ResponseWriter, message string) {
	httpx.WriteError(w, httpx.Flat, http.StatusBadRequest, "invalid_request", message)
}

// writeMapStoreError 把仓储错误映射成用户故事地图相关的对外响应。
func writeMapStoreError(w http.ResponseWriter, err error) {
	if errors.Is(err, corestorage.ErrNotFound) {
		httpx.WriteError(w, httpx.Flat, http.StatusNotFound, "not_found", "用户故事地图不存在")
		return
	}
	httpx.WriteError(w, httpx.Flat, http.StatusInternalServerError, "internal_error", err.Error())
}

// newMapID 生成地图 id：规格要求 UUID，按 v4 生成。
func newMapID() (string, error) {
	b := make([]byte, 16)
	if _, err := rand.Read(b); err != nil {
		return "", fmt.Errorf("生成地图 id 失败：%w", err)
	}
	b[6] = (b[6] & 0x0f) | 0x40
	b[8] = (b[8] & 0x3f) | 0x80
	return fmt.Sprintf("%x-%x-%x-%x-%x", b[0:4], b[4:6], b[6:8], b[8:10], b[10:16]), nil
}
