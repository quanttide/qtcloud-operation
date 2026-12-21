package handler

import (
	"errors"
	"fmt"
	"net/http"
	"strings"

	"github.com/quanttide/quanttide-auth-toolkit/packages/go/pkg/identity"
	"github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/httpx"
	corestorage "github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/storage"
	quanttide_operation "github.com/quanttide/quanttide-operation-toolkit/packages/go/pkg"

	"github.com/quanttide/qtcloud-operation-provider/internal/quality"
	"github.com/quanttide/qtcloud-operation-provider/internal/storage"
)

// MapHandler 提供用户故事地图 CRUD：读公开；写需登录用户；改、删限建档人本人。
//
// 地图复用标准库 quanttide_operation.StoryMap，只排已建档的用户故事；落点故事必须
// 在故事库中存在，位置与落点的数组顺序原样落库。
type MapHandler struct {
	store   *storage.MapStore
	stories *storage.StoryStore
	rules   *storage.RuleStorage
	judge   quality.Judge
	auth    *identity.Client
	authOff bool
}

// NewMapHandler 构造用户故事地图处理器。
func NewMapHandler(s *storage.MapStore, stories *storage.StoryStore, rules *storage.RuleStorage, judge quality.Judge, auth *identity.Client, authOff bool) *MapHandler {
	return &MapHandler{store: s, stories: stories, rules: rules, judge: judge, auth: auth, authOff: authOff}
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
	in.ID = corestorage.NewID()
	if !normalizeScope(w, &in) {
		return
	}
	if !h.checkScopeFree(w, in.Business, in.Product, "") {
		return
	}
	labels, ok := validateMap(w, h.stories, &in.StoryMap)
	if !ok {
		return
	}
	if !judgeMap(w, h.judge, h.rules, r, &in.StoryMap, labels) {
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
	labels, ok := validateMap(w, h.stories, &item.StoryMap)
	if !ok {
		return
	}
	if !judgeMap(w, h.judge, h.rules, r, &item.StoryMap, labels) {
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
// 形状复用标准库 StoryMap.Validate；存量故事 ID 是 core 早期生成的 32 位 hex，
// 不是 UUID，所以先把落点 story_id 换成占位 UUID 再交给标准库校验，故事是否存在
// 另查故事库。同一故事重复出现先按原始 ID 判，避免错误信息落到占位 UUID 上。
func validateMap(w http.ResponseWriter, stories *storage.StoryStore, m *quanttide_operation.StoryMap) ([]string, bool) {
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
			return nil, false
		}
		if seen[p.StoryID] {
			writeMapInvalid(w, "同一故事在地图上出现多次："+p.StoryID)
			return nil, false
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
		return nil, false
	}

	labels := make([]string, len(m.Placements))
	for i, p := range m.Placements {
		story, err := stories.Get(p.StoryID)
		if err != nil {
			if errors.Is(err, corestorage.ErrNotFound) {
				writeMapInvalid(w, fmt.Sprintf("第 %d 个落点的 story_id 指向不存在的用户故事：%s", i+1, p.StoryID))
				return nil, false
			}
			httpx.WriteError(w, httpx.Flat, http.StatusInternalServerError, "internal_error", err.Error())
			return nil, false
		}
		labels[i] = story.Label
	}
	return labels, true
}

// judgeMap 在写入地图前跑质检。
//
// 只送旅程位置路径与落点故事名：地图不抄正文，质检也就不该看正文。
func judgeMap(w http.ResponseWriter, judge quality.Judge, rs *storage.RuleStorage, r *http.Request, m *quanttide_operation.StoryMap, storyLabels []string) bool {
	if judge == nil {
		return true
	}
	rules, err := loadMapRules(rs)
	if err != nil {
		writeQualityUnavailable(w, err)
		return false
	}
	paths, order := journeyPaths(m)
	placements := make([]quality.MapPlacement, 0, len(m.Placements))
	for i, p := range m.Placements {
		label := ""
		if i < len(storyLabels) {
			label = storyLabels[i]
		}
		placements = append(placements, quality.MapPlacement{Journey: paths[p.JourneyID], Story: label})
	}
	violations, err := judge.ReviewMap(r.Context(), order, placements, rules)
	return acceptQuality(w, violations, err)
}

// journeyPaths 把旅程位置拼成「父 > 子」路径，兄弟先后按数组顺序。
//
// 返回 id 到路径的映射，以及按数组顺序排好的路径列表；validateMap 已保证 parent
// 存在且不成环，这里只做拼接。
func journeyPaths(m *quanttide_operation.StoryMap) (map[string]string, []string) {
	labels := make(map[string]string, len(m.Journeys))
	parents := make(map[string]string, len(m.Journeys))
	for _, j := range m.Journeys {
		labels[j.ID] = j.Label
		if j.Parent != nil {
			parents[j.ID] = *j.Parent
		}
	}
	paths := make(map[string]string, len(m.Journeys))
	pathOf := func(id string) string {
		if p, ok := paths[id]; ok {
			return p
		}
		segments := []string{labels[id]}
		cur := id
		for depth := 0; depth < len(m.Journeys); depth++ {
			parent, ok := parents[cur]
			if !ok {
				break
			}
			segments = append([]string{labels[parent]}, segments...)
			cur = parent
		}
		paths[id] = strings.Join(segments, " > ")
		return paths[id]
	}
	order := make([]string, 0, len(m.Journeys))
	for _, j := range m.Journeys {
		order = append(order, pathOf(j.ID))
	}
	return paths, order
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
