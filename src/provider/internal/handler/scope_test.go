package handler_test

import (
	"net/http"
	"strings"
	"testing"
)

// 平台层业务/产品标记：带值时随记录落盘并回读；不带值时不出现在 JSON。
func TestFeedbackScopeRoundTrip(t *testing.T) {
	mux, _ := newTestServer(t)

	w := request(t, mux, http.MethodPost, "/feedbacks", `{"content":"原话","business":"qtcloud","product":"qtcloud-course"}`)
	if w.Code != http.StatusCreated {
		t.Fatalf("status = %d, body=%s", w.Code, w.Body.String())
	}
	got := decodeObject(t, w)
	if got["business"] != "qtcloud" || got["product"] != "qtcloud-course" {
		t.Errorf("标记未落盘：%v", got)
	}
	id, _ := got["id"].(string)
	detail := decodeObject(t, request(t, mux, http.MethodGet, "/feedbacks/"+id, ""))
	if detail["business"] != "qtcloud" || detail["product"] != "qtcloud-course" {
		t.Errorf("回读标记不对：%v", detail)
	}

	// 不带标记时不出现这两个键。
	bare := decodeObject(t, request(t, mux, http.MethodPost, "/feedbacks", `{"content":"原话2"}`))
	for _, k := range []string{"business", "product"} {
		if _, ok := bare[k]; ok {
			t.Errorf("空标记不该出现 %q", k)
		}
	}
}

func TestStoryScopeRoundTrip(t *testing.T) {
	mux, _ := newStoryServer(t)

	body := strings.Replace(
		validStoryJSON,
		`"name": "new-course-diagnosis",`,
		`"name": "new-course-diagnosis", "business": "qtcloud", "product": "qtcloud-course",`,
		1,
	)
	w := request(t, mux, http.MethodPost, "/stories", body)
	if w.Code != http.StatusCreated {
		t.Fatalf("status = %d, body=%s", w.Code, w.Body.String())
	}
	got := decodeObject(t, w)
	if got["business"] != "qtcloud" || got["product"] != "qtcloud-course" {
		t.Errorf("标记未落盘：%v", got)
	}
}
