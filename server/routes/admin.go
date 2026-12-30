package routes

import (
	"app/handlers"
	"app/handlers/admin"
	"go.laravel.com/routing"
)

// Mount both groups on Web so the JSON endpoints use the same session and
// CSRF validation as Inertia. App bearer tokens do not grant admin access.
func adminRoutes(web *routing.Router) {
	pages := web.Prefix("/admin").Name("admin.")
	pages.Get("/login", admin.Login).Name("login")
	pages.Post("/login", admin.SignIn).Name("sessions.store")
	private := pages.Middleware(admin.RequireOperator{})
	private.Post("/logout", admin.SignOut).Name("sessions.destroy")
	private.Get("/", admin.Index).Name("overview")
	private.Get("/{section}", admin.Index).Where("section",
		routing.In("users", "rooms", "posts", "reports", "gifts", "orders", "logs", "settings", "companions", "wallet", "service", "tickets")).Name("section")

	management := web.Prefix("/api/admin/v1").Name("admin.api.").Middleware(admin.RequireOperator{JSON: true})
	core := management.Middleware(handlers.RequireCore{}, handlers.LocalRequest{})
	core.Get("/overview", admin.Overview).Name("overview")
	core.Get("/events", admin.Events).Name("events.index")
	sections := routing.In("companions", "wallet", "service", "tickets")
	core.Get("/{section}/records", admin.Inbox).Where("section", sections).Name("inbox.index")
	core.Post("/{section}/records/{id}/reviews", admin.StoreReview).Where("section", sections).Name("inbox.reviews.store")
	demo := management.Prefix("/preview").Name("preview.")
	demo.Get("/records", admin.Records).Name("records.index")
	demo.Post("/records/{id}/reviews", admin.Review).Name("reviews.store")
}
