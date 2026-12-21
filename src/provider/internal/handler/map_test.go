package handler_test

import (
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"regexp"
	"strings"
	"testing"

	identity "github.com/quanttide/quanttide-auth-toolkit/packages/go/pkg/identity"
	corestorage "github.com/quanttide/quanttide-core-toolkit/packages/go/pkg/storage"
	quanttide_operation "github.com/quanttide/quanttide-operation-toolkit/packages/go/pkg"

	"github.com/quanttide/qtcloud-operation-provider/internal/handler"
	"github.com/quanttide/qtcloud-operation-provider/internal/storage"
)

const (
	mapJourney1 = "b3c1d2e4-5f6a-4b7c-8d9e-0f1a2b3c4d5e"
	mapJourney2 = "c4d2e3f5-6a7b-4c8d-9e0f-1a2b3c4d5e6f"
	mapJourney3 = "d5e3f4a6-7b8c-4d9e-8f0a-2b3c4d5e6f70"

	mapBusiness = "qtcloud"
	mapProduct  = "qtcloud-operation"
)

var mapUUIDPattern = regexp.MustCompile(`^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$`)

// newMapServer 起一个故事与用户故事地图两套路由都在的服务（关闭账号系统，写入放行）。
func newMapServer(t *testing.T) (*http.ServeMux, *storage.StoryStore) {
	t.Helper()
	st, err := corestorage.New(corestorage.Config{Driver: "file", Path: t.TempDir()})
	if err != nil {
		t.Fatalf("storage init: %v", err)
	}
	t.Cleanup(func() { _ = st.Close() })

	sty := storage.NewStoryStore(st)
	mux := http.NewServeMux()
	handler.NewStoryHandler(sty, nil, nil, nil, true).Register(mux)
	handler.NewMapHandler(storage.NewMapStore(st), sty, nil, nil, nil, true).Register(mux)
	return mux, sty
}

func createMapStory(t *testing.T, mux *http.ServeMux, bearer string) string {
	t.Helper()
	w := doAuth(mux, http.MethodPost, "/stories", bearer, validStoryJSON)
	if w.Code != http.StatusCreated {
		t.Fatalf("建故事 status = %d, body=%s", w.Code, w.Body.String())
	}
	id, _ := decodeObject(t, w)["id"].(string)
	if id == "" {
		t.Fatalf("故事 id 为空：%s", w.Body.String())
	}
	return id
}

func mapJourneys() []quanttide_operation.Journey {
	parent := mapJourney2
	return []quanttide_operation.Journey{
		{ID: mapJourney1, Label: "收录反馈", Parent: nil},
		{ID: mapJourney2, Label: "整理故事", Parent: nil},
		{ID: mapJourney3, Label: "配对反馈", Parent: &parent},
	}
}

// mapPayload 拼一张合法地图：默认带业务与产品，一范围一图。
func mapPayload(journeys []quanttide_operation.Journey, placements []quanttide_operation.Placement) map[string]any {
	return map[string]any{
		"journeys":   journeys,
		"placements": placements,
		"business":   mapBusiness,
		"product":    mapProduct,
	}
}

func doMapRequest(t *testing.T, mux *http.ServeMux, method, path, bearer string, payload any) *httptest.ResponseRecorder {
	t.Helper()
	raw, err := json.Marshal(payload)
	if err != nil {
		t.Fatalf("marshal map payload: %v", err)
	}
	return doAuth(mux, method, path, bearer, string(raw))
}

// 新建地图：id 由服务端生成 UUID，journeys 与 placements 的顺序原样保留，可带业务/产品标记。
func TestMapCreateGetListPreservesOrder(t *testing.T) {
	mux, _ := newMapServer(t)

	if w := request(t, mux, http.MethodGet, "/maps", ""); w.Code != http.StatusOK || strings.TrimSpace(w.Body.String()) != "[]" {
		t.Fatalf("空集合: status=%d body=%s", w.Code, w.Body.String())
	}

	sid1 := createMapStory(t, mux, "")
	sid2 := createMapStory(t, mux, "")
	payload := map[string]any{
		"id":       "not-a-uuid",
		"journeys": mapJourneys(),
		"placements": []quanttide_operation.Placement{
			{StoryID: sid1, JourneyID: mapJourney1},
			{StoryID: sid2, JourneyID: mapJourney3},
		},
		"business": "qtcloud",
		"product":  "qtcloud-course",
	}

	w := doMapRequest(t, mux, http.MethodPost, "/maps", "", payload)
	if w.Code != http.StatusCreated {
		t.Fatalf("建地图 status = %d, body=%s", w.Code, w.Body.String())
	}
	created := decodeObject(t, w)
	id, _ := created["id"].(string)
	if !mapUUIDPattern.MatchString(id) {
		t.Fatalf("地图 id 不是 UUID：%q", id)
	}
	if created["business"] != "qtcloud" || created["product"] != "qtcloud-course" {
		t.Errorf("范围标记不对：%v", created)
	}
	for _, key := range []string{"created_by", "updated_by", "created_at", "updated_at"} {
		if _, ok := created[key]; !ok {
			t.Errorf("响应缺字段 %q：%s", key, w.Body.String())
		}
	}

	var shape quanttide_operation.StoryMap
	if err := json.Unmarshal(w.Body.Bytes(), &shape); err != nil {
		t.Fatalf("响应不是地图形状：%v", err)
	}
	if len(shape.Journeys) != 3 || shape.Journeys[0].ID != mapJourney1 || shape.Journeys[1].ID != mapJourney2 {
		t.Errorf("journeys 顺序或内容不对：%+v", shape.Journeys)
	}
	if shape.Journeys[2].Parent == nil || *shape.Journeys[2].Parent != mapJourney2 {
		t.Errorf("父子关系不对：%+v", shape.Journeys[2])
	}
	if len(shape.Placements) != 2 || shape.Placements[0].StoryID != sid1 || shape.Placements[1].StoryID != sid2 {
		t.Errorf("placements 顺序或内容不对：%+v", shape.Placements)
	}

	detail := request(t, mux, http.MethodGet, "/maps/"+id, "")
	if detail.Code != http.StatusOK {
		t.Fatalf("详情 status = %d, body=%s", detail.Code, detail.Body.String())
	}
	got := decodeObject(t, detail)
	if got["id"] != id || got["business"] != "qtcloud" {
		t.Errorf("详情不对：%v", got)
	}

	listing := request(t, mux, http.MethodGet, "/maps", "")
	var arr []map[string]any
	if err := json.Unmarshal(listing.Body.Bytes(), &arr); err != nil || len(arr) != 1 || arr[0]["id"] != id {
		t.Fatalf("列表不对：status=%d body=%s err=%v", listing.Code, listing.Body.String(), err)
	}
}

// 地图形状与落点故事都校验：旅程重复、父子不存在/成环、落点引用不存在、故事重复或不存在都拒绝。
func TestMapRejectsInvalidShapeAndMissingStory(t *testing.T) {
	mux, _ := newMapServer(t)
	sid := createMapStory(t, mux, "")

	duplicateJourney := mapJourneys()
	duplicateJourney[1].ID = duplicateJourney[0].ID

	missingParent := mapJourneys()
	absent := "f6a427c9-3590-4908-a7ae-16070646634a"
	missingParent[2].Parent = &absent

	p1, p2 := mapJourney2, mapJourney1
	cycle := []quanttide_operation.Journey{
		{ID: mapJourney1, Label: "甲", Parent: &p1},
		{ID: mapJourney2, Label: "乙", Parent: &p2},
	}

	invalidJourneyID := mapJourneys()
	invalidJourneyID[0].ID = "not-a-uuid"

	validPlacements := []quanttide_operation.Placement{{StoryID: sid, JourneyID: mapJourney1}}
	duplicateStory := []quanttide_operation.Placement{
		{StoryID: sid, JourneyID: mapJourney1},
		{StoryID: sid, JourneyID: mapJourney2},
	}
	missingStory := []quanttide_operation.Placement{{StoryID: "00000000000000000000000000000000", JourneyID: mapJourney1}}
	emptyStory := []quanttide_operation.Placement{{StoryID: "", JourneyID: mapJourney1}}
	missingJourney := []quanttide_operation.Placement{{StoryID: sid, JourneyID: "missing"}}

	cases := []struct {
		name    string
		payload map[string]any
	}{
		{"旅程位置 id 重复", mapPayload(duplicateJourney, validPlacements)},
		{"parent 指向不存在的位置", mapPayload(missingParent, validPlacements)},
		{"旅程层级成环", mapPayload(cycle, validPlacements)},
		{"旅程位置 id 非法", mapPayload(invalidJourneyID, validPlacements)},
		{"落点引用不存在的旅程", mapPayload(mapJourneys(), missingJourney)},
		{"同一故事出现多次", mapPayload(mapJourneys(), duplicateStory)},
		{"落点故事不存在", mapPayload(mapJourneys(), missingStory)},
		{"落点故事为空", mapPayload(mapJourneys(), emptyStory)},
	}
	for _, tc := range cases {
		t.Run(tc.name, func(t *testing.T) {
			w := doMapRequest(t, mux, http.MethodPost, "/maps", "", tc.payload)
			if w.Code != http.StatusBadRequest || !strings.Contains(w.Body.String(), "invalid_request") {
				t.Fatalf("status = %d, body=%s", w.Code, w.Body.String())
			}
		})
	}

	if w := request(t, mux, http.MethodGet, "/maps", ""); strings.TrimSpace(w.Body.String()) != "[]" {
		t.Fatalf("非法地图不应落库：body=%s", w.Body.String())
	}
}

// 改删只限建档人；更新保留 id 与建档面，只刷更新面。
func TestMapUpdateDeleteRequiresAuthor(t *testing.T) {
	authSrv := authServer(t, map[string]string{
		"Bearer token-u1": "u1",
		"Bearer token-u2": "u2",
	})
	st, err := corestorage.New(corestorage.Config{Driver: "file", Path: t.TempDir()})
	if err != nil {
		t.Fatalf("storage init: %v", err)
	}
	t.Cleanup(func() { _ = st.Close() })

	sty := storage.NewStoryStore(st)
	client := identity.New(authSrv.URL)
	mux := http.NewServeMux()
	handler.NewStoryHandler(sty, nil, nil, client, false).Register(mux)
	handler.NewMapHandler(storage.NewMapStore(st), sty, nil, nil, client, false).Register(mux)

	sid := createMapStory(t, mux, "Bearer token-u1")
	payload := mapPayload(
		mapJourneys(),
		[]quanttide_operation.Placement{{StoryID: sid, JourneyID: mapJourney1}},
	)
	created := doMapRequest(t, mux, http.MethodPost, "/maps", "Bearer token-u1", payload)
	if created.Code != http.StatusCreated {
		t.Fatalf("建地图 status = %d, body=%s", created.Code, created.Body.String())
	}
	createdObj := decodeObject(t, created)
	id, _ := createdObj["id"].(string)
	if createdObj["created_by"] != "u1" {
		t.Errorf("created_by = %v，期望 u1", createdObj["created_by"])
	}

	// 别人改、删都不行。
	updatedPayload := mapPayload(
		mapJourneys(),
		[]quanttide_operation.Placement{{StoryID: sid, JourneyID: mapJourney2}},
	)
	w := doMapRequest(t, mux, http.MethodPut, "/maps/"+id, "Bearer token-u2", updatedPayload)
	if w.Code != http.StatusForbidden || !strings.Contains(w.Body.String(), "not_author") {
		t.Fatalf("非建档人改 status = %d, body=%s", w.Code, w.Body.String())
	}
	if w = doAuth(mux, http.MethodDelete, "/maps/"+id, "Bearer token-u2", ""); w.Code != http.StatusForbidden {
		t.Fatalf("非建档人删 status = %d, body=%s", w.Code, w.Body.String())
	}

	// 建档人整条替换内容面；id、created_by、created_at 保留。
	put := doMapRequest(t, mux, http.MethodPut, "/maps/"+id, "Bearer token-u1", updatedPayload)
	if put.Code != http.StatusOK {
		t.Fatalf("建档人改 status = %d, body=%s", put.Code, put.Body.String())
	}
	updated := decodeObject(t, put)
	if updated["id"] != id || updated["created_by"] != "u1" || updated["created_at"] != createdObj["created_at"] {
		t.Errorf("改后动了 id 或建档面：%v（原 created_at=%v）", updated, createdObj["created_at"])
	}
	if updated["updated_by"] != "u1" {
		t.Errorf("updated_by = %v，期望 u1", updated["updated_by"])
	}

	if w = doAuth(mux, http.MethodDelete, "/maps/"+id, "Bearer token-u1", ""); w.Code != http.StatusNoContent {
		t.Fatalf("建档人删 status = %d, body=%s", w.Code, w.Body.String())
	}
	if w = doAuth(mux, http.MethodGet, "/maps/"+id, "", ""); w.Code != http.StatusNotFound {
		t.Fatalf("删后仍能取到：status = %d", w.Code)
	}
}

// 一范围一图：缺业务或产品拒收，同一业务同一产品只允许一张图，改地图撞别人范围也拒收。
func TestMapScopeRequiredAndUnique(t *testing.T) {
	mux, _ := newMapServer(t)
	sid := createMapStory(t, mux, "")
	journeys := mapJourneys()
	placements := []quanttide_operation.Placement{{StoryID: sid, JourneyID: mapJourney1}}

	bare := func(business, product string) map[string]any {
		payload := map[string]any{"journeys": journeys, "placements": placements}
		if business != "" {
			payload["business"] = business
		}
		if product != "" {
			payload["product"] = product
		}
		return payload
	}

	// 缺范围不落库。
	for _, tc := range []struct {
		name              string
		business, product string
	}{
		{"缺业务与产品", "", ""},
		{"缺业务", "", mapProduct},
		{"缺产品", mapBusiness, ""},
		{"业务只有空白", "   ", mapProduct},
	} {
		t.Run(tc.name, func(t *testing.T) {
			w := doMapRequest(t, mux, http.MethodPost, "/maps", "", bare(tc.business, tc.product))
			if w.Code != http.StatusBadRequest || !strings.Contains(w.Body.String(), "invalid_request") {
				t.Fatalf("status = %d, body=%s", w.Code, w.Body.String())
			}
		})
	}
	if w := request(t, mux, http.MethodGet, "/maps", ""); strings.TrimSpace(w.Body.String()) != "[]" {
		t.Fatalf("缺范围的地图不应落库：body=%s", w.Body.String())
	}

	// 同范围第二张拒收；换产品或换业务可以。
	first := doMapRequest(t, mux, http.MethodPost, "/maps", "", bare(mapBusiness, mapProduct))
	if first.Code != http.StatusCreated {
		t.Fatalf("建第一张 status = %d, body=%s", first.Code, first.Body.String())
	}
	firstID, _ := decodeObject(t, first)["id"].(string)

	again := doMapRequest(t, mux, http.MethodPost, "/maps", "", bare(mapBusiness, mapProduct))
	if again.Code != http.StatusConflict || !strings.Contains(again.Body.String(), "duplicate_map") {
		t.Fatalf("同范围应 409 duplicate_map：status=%d body=%s", again.Code, again.Body.String())
	}
	otherProduct := doMapRequest(t, mux, http.MethodPost, "/maps", "", bare(mapBusiness, "qtcloud-course"))
	if otherProduct.Code != http.StatusCreated {
		t.Fatalf("换产品 status = %d, body=%s", otherProduct.Code, otherProduct.Body.String())
	}
	otherID, _ := decodeObject(t, otherProduct)["id"].(string)
	if w := doMapRequest(t, mux, http.MethodPost, "/maps", "", bare("qtclass", mapProduct)); w.Code != http.StatusCreated {
		t.Fatalf("换业务 status = %d, body=%s", w.Code, w.Body.String())
	}

	// 原范围再改照常成功；改成别人占着的范围拒收；更新清空产品拒收。
	if w := doMapRequest(t, mux, http.MethodPut, "/maps/"+firstID, "", bare(mapBusiness, mapProduct)); w.Code != http.StatusOK {
		t.Fatalf("原范围更新 status = %d, body=%s", w.Code, w.Body.String())
	}
	clash := doMapRequest(t, mux, http.MethodPut, "/maps/"+otherID, "", bare(mapBusiness, mapProduct))
	if clash.Code != http.StatusConflict || !strings.Contains(clash.Body.String(), "duplicate_map") {
		t.Fatalf("更新撞范围应 409：status=%d body=%s", clash.Code, clash.Body.String())
	}
	if w := doMapRequest(t, mux, http.MethodPut, "/maps/"+otherID, "", bare(mapBusiness, "")); w.Code != http.StatusBadRequest {
		t.Fatalf("更新清空产品应 400：status=%d body=%s", w.Code, w.Body.String())
	}
}
