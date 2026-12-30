package feature_test

import (
	"app/tests"
	"go.laravel.com/laraveltest"
	"testing"
)

const (
	sessions     = "/api/v1/preview/sessions"
	appRecords   = "/api/v1/preview/records"
	adminRecords = "/api/admin/v1/preview/records"
	password     = "only-for-feature-tests"
)

func demoClient(t *testing.T) *laraveltest.Client {
	t.Helper()
	return tests.NewWeb(t, laraveltest.Env(map[string]string{"PREVIEW_ADMIN_PASSWORD": password}))
}

func newDevice(c *laraveltest.Client) *laraveltest.Client {
	session := c.PostJSON(sessions, map[string]any{}).AssertOK().JSON[struct {
		Token string `json:"accessToken"`
	}]()
	return c.WithToken(session.Token)
}

func signIn(c *laraveltest.Client) {
	c.PostJSON("/admin/login", map[string]string{"password": password}).AssertOK().AssertSessionHas("preview_admin_role", "reviewer")
}
func record(id, kind, status string) map[string]any {
	return map[string]any{"id": id, "kind": kind, "title": "演示", "detail": "服务", "amount": 30, "unit": "金币", "created": 42, "updated": 42, "status": status}
}
func batch(rows ...map[string]any) map[string]any { return map[string]any{"rows": rows} }
func review(id string) string                     { return adminRecords + "/" + id + "/reviews" }
func decide(status string) map[string]string {
	return map[string]string{"status": status, "note": "演示意见"}
}

func TestSeparateAppAndAdminCredentials(t *testing.T) {
	c := demoClient(t)
	c.GetJSON(appRecords).AssertUnauthorized()
	c.PostJSON(appRecords, batch(record("a", "apply", "待审核"))).AssertUnauthorized()
	c.WithToken("invalid").GetJSON(appRecords).AssertUnauthorized()
	c.GetJSON(adminRecords).AssertUnauthorized()
	c.PostJSON(review("a"), decide("已通过")).AssertUnauthorized()
	app := newDevice(c)
	app.GetJSON(adminRecords).AssertForbidden()
	app.PostJSON(review("a"), decide("已通过")).AssertForbidden()
	app.PostJSON("/admin/login", map[string]string{"password": password}).AssertForbidden()
	c.PostJSON("/admin/login", map[string]string{"password": "incorrect"}).AssertUnprocessable()
	c.GetJSON(adminRecords).AssertUnauthorized()
	signIn(c)
	c.GetJSON(adminRecords).AssertOK()
	c.GetJSON(appRecords).AssertUnauthorized()
	c.PostJSON(appRecords, batch(record("b", "skill", "待审核"))).AssertUnauthorized()
	c.WithToken("not-an-admin").GetJSON(adminRecords).AssertForbidden()
	c.Post("/admin/logout", nil).AssertRedirect("/admin/login").AssertSessionMissing("preview_admin_role")
	c.GetJSON(adminRecords).AssertUnauthorized()
	c.WithSession(map[string]any{"preview_admin_role": "user"}).GetJSON(adminRecords).AssertForbidden()
}

func TestDeviceRowsArePrivateAndClientCannotApprove(t *testing.T) {
	c := demoClient(t)
	a, b := newDevice(c), newDevice(c)
	row := record("a1", "apply", "待审核")
	a.PostJSON(appRecords, batch(row)).AssertOK()
	b.GetJSON(appRecords).AssertOK().AssertJSONCount("rows", 0)
	b.PostJSON(appRecords, batch(record("b2", "apply", "待审核"), row)).AssertConflict()
	b.GetJSON(appRecords).AssertJSONCount("rows", 0)
	b.PostJSON(appRecords, batch(record("b1", "skill", "待审核"))).AssertOK()
	for _, tc := range []struct{ kind, status string }{
		{"apply", "已通过"}, {"withdraw", "已打款"}, {"skill", "已驳回"}, {"support", "已处理"}, {"order", "已退款"}, {"order", "申诉驳回"},
	} {
		a.PostJSON(appRecords, batch(record("f", tc.kind, tc.status))).AssertUnprocessable()
	}
	row["operator"] = "模拟审核"
	a.PostJSON(appRecords, batch(row)).AssertUnprocessable()
	delete(row, "operator")
	row["note"] = "伪造意见"
	a.PostJSON(appRecords, batch(row)).AssertUnprocessable()
	signIn(c)
	c.GetJSON(adminRecords).AssertOK().AssertJSONCount("rows", 2)
	a.GetJSON(appRecords).AssertOK().AssertJSONCount("rows", 1).AssertJSONPath("rows.0.id", "a1")
	b.GetJSON(appRecords).AssertOK().AssertJSONCount("rows", 1).AssertJSONPath("rows.0.id", "b1")
}

func TestLocalReviewIsFinal(t *testing.T) {
	c := demoClient(t)
	app := newDevice(c)
	row := record("a1", "skill", "待审核")
	app.PostJSON(appRecords, batch(row)).AssertOK()
	app.PostJSON(appRecords, batch(row)).AssertOK()
	signIn(c)
	c.PostJSON(review("missing"), decide("已通过")).AssertNotFound()
	c.PostJSON(review("a1"), decide("已打款")).AssertConflict()
	action := decide("已通过")
	action["operator"] = "伪造管理员"
	c.PostJSON(review("a1"), action).AssertOK().AssertJSONPath("operator", "reviewer").AssertJSONPath("status", "已通过")
	c.PostJSON(review("a1"), action).AssertConflict()
	row["updated"] = 9999999999999
	app.PostJSON(appRecords, batch(row)).AssertOK()
	app.GetJSON(appRecords).AssertJSONCount("rows", 1).AssertJSONPath("rows.0.status", "已通过")
	row["amount"] = -1
	app.PostJSON(appRecords, batch(row)).AssertUnprocessable()
	row["amount"] = 90
	app.PostJSON(appRecords, batch(row)).AssertConflict()
}

func TestPreviewRestrictsBrowserRequests(t *testing.T) {
	c := demoClient(t)
	app := newDevice(c)
	cross := app.WithHeader("Sec-Fetch-Site", "cross-site")
	cross.GetJSON(appRecords).AssertForbidden()
	cross.PostJSON(appRecords, map[string]any{}).AssertForbidden()
	app.Post(appRecords, nil).AssertUnsupportedMediaType()
	signIn(c)
	c.WithHeader("Sec-Fetch-Site", "cross-site").GetJSON(adminRecords).AssertForbidden()
	c.WithHeader("Sec-Fetch-Site", "cross-site").PostJSON(review("a"), decide("已通过")).AssertForbidden()
	c.Post(review("a"), nil).AssertUnsupportedMediaType()
}

func TestRetiredSharedRoutesAreNotAliases(t *testing.T) {
	c := demoClient(t)
	signIn(c)
	c.GetJSON("/api/preview/records").AssertNotFound()
	c.PostJSON("/api/preview/records", map[string]any{}).AssertNotFound()
	c.PostJSON("/api/preview/reviews", map[string]any{}).AssertNotFound()
	c.PostJSON(appRecords+"/a/reviews", decide("已通过")).AssertNotFound()
}

func TestWalletAndAppealDecisions(t *testing.T) {
	c := demoClient(t)
	app := newDevice(c)
	signIn(c)
	for _, tc := range []struct{ key, kind, status, result string }{
		{"w1", "withdraw", "待审核", "已打款"}, {"w2", "withdraw", "待审核", "已驳回"},
		{"o1", "order", "申诉中", "已退款"}, {"o2", "order", "申诉中", "申诉驳回"},
		{"a1", "apply", "待审核", "已通过"}, {"s1", "support", "待处理", "已处理"},
	} {
		app.PostJSON(appRecords, batch(record(tc.key, tc.kind, tc.status))).AssertOK()
		c.PostJSON(review(tc.key), decide(tc.result)).AssertOK().AssertJSONPath("status", tc.result).AssertJSONPath("note", "演示意见")
		c.PostJSON(review(tc.key), decide(tc.result)).AssertConflict()
	}
}
func TestProductionHasNoPreviewData(t *testing.T) {
	c := tests.NewWeb(t, laraveltest.Env(map[string]string{"APP_ENV": "production", "APP_URL": "https://example.com", "PREVIEW_ADMIN_PASSWORD": password}))
	for _, path := range []string{appRecords, adminRecords, "/admin/login"} {
		c.GetJSON(path).AssertNotFound()
	}
	for _, path := range []string{sessions, appRecords, review("a"), "/admin/login"} {
		c.PostJSON(path, map[string]any{}).AssertNotFound()
	}
}
