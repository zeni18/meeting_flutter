package feature_test

import (
	"testing"

	"go.laravel.com/laraveltest"

	"app/tests"
)

func TestAdminPages(t *testing.T) {
	client := demoClient(t)
	client.Get("/").AssertRedirect("/admin")
	client.Get("/admin").AssertRedirect("/admin/login")
	client.Get("/admin/login").AssertOK().AssertInertia("AdminLogin")
	signIn(client)
	client.Get("/admin").AssertOK().AssertInertia("Admin").AssertProp("section", "overview")
	for _, section := range []string{"users", "rooms", "posts", "reports", "gifts", "orders", "logs", "settings", "companions", "wallet", "service", "tickets"} {
		client.Get("/admin/"+section).AssertOK().AssertInertia("Admin").AssertProp("section", section)
	}
	client.Get("/admin/unknown").AssertNotFound()
}

func TestAdminPreviewIsLocalOnly(t *testing.T) {
	client := tests.NewWeb(t, laraveltest.Env(map[string]string{
		"APP_ENV": "production",
		"APP_URL": "https://example.com",
	}))
	client.Get("/admin").AssertNotFound()
	client.Get("/admin/users").AssertNotFound()
}
