package feature_test

import (
	"app/tests"
	"go.laravel.com/laraveltest"
	"testing"
)

func TestCoreIsExplicitlyEnabledAndLocalOnly(t *testing.T) {
	for _, env := range []map[string]string{
		{"CORE_API_ENABLED": "false", "PREVIEW_ADMIN_PASSWORD": password},
		{"APP_ENV": "production", "APP_URL": "https://example.com", "CORE_API_ENABLED": "true"},
	} {
		c := tests.NewWeb(t, laraveltest.Env(env))
		if env["APP_ENV"] != "production" {
			signIn(c)
		}
		c.GetJSON("/api/v1/wallet").AssertNotFound()
		c.PostJSON("/api/v1/orders", map[string]any{}).AssertNotFound()
		c.GetJSON("/api/admin/v1/overview").AssertNotFound()
		c.GetJSON("/api/admin/v1/wallet/records").AssertNotFound()
	}
}

func TestCoreGroupGuards(t *testing.T) {
	c := tests.NewWeb(t, laraveltest.Env(map[string]string{"CORE_API_ENABLED": "true", "PREVIEW_ADMIN_PASSWORD": password}))
	c.GetJSON("/api/admin/v1/overview").AssertUnauthorized()
	c.GetJSON("/api/admin/v1/events").AssertUnauthorized()
	c.GetJSON("/api/admin/v1/service/records").AssertUnauthorized()
	c.PostJSON("/api/admin/v1/wallet/records/id/reviews", decide("已打款")).AssertUnauthorized()
	app := newDevice(c)
	app.GetJSON("/api/v1/wallet/packages").AssertOK().AssertJSONCount("items", 8)
	app.GetJSON("/api/admin/v1/companions/records").AssertForbidden()
	app.PostJSON("/api/admin/v1/tickets/records/id/reviews", decide("已处理")).AssertForbidden()
	app.WithHeader("Sec-Fetch-Site", "cross-site").GetJSON("/api/v1/wallet").AssertForbidden()
	app.PostJSON("/api/v1/orders", map[string]any{}).AssertUnprocessable()
	signIn(c)
	c.GetJSON("/api/v1/wallet").AssertUnauthorized()
	c.PostJSON("/api/v1/companion/applications", map[string]any{}).AssertUnauthorized()
	c.PostJSON("/api/admin/v1/wallet/records/id/reviews", map[string]any{"status": "已打款"}).AssertUnprocessable()
	c.GetJSON("/api/admin/v1/unknown/records").AssertNotFound()
	c.GetJSON("/api/admin/v1/orders").AssertNotFound()
	c.GetJSON("/api/v1/messages").AssertNotFound()
}
