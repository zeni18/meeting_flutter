package routes

import (
	"app/handlers"
	"app/handlers/api"
	laravel "go.laravel.com"
	"go.laravel.com/config"
	"go.laravel.com/routing"
	"go.laravel.com/web"
)

// Laravel supplies the /api prefix and the stateless API middleware.
func API(route *routing.Router, cfg *config.Config) {
	route.Get("/version", version)
	if !previewEnabled(cfg) {
		return
	}
	app := route.Prefix("/v1").Name("app.")
	business := app.Middleware(handlers.RequireCore{}, handlers.LocalRequest{}, api.RequireDevice{})
	business.Get("/me/operations", api.Activity).Name("operations.index")
	media := business.Prefix("/rtc").Name("rtc.")
	media.Post("/rooms/{id}", api.RoomSession).Name("rooms")
	media.Post("/orders/{id}", api.OrderCall).Name("orders")
	media.Get("/incoming", api.IncomingCall).Name("incoming")
	business.Get("/companions", api.Offers).Name("companions.index")
	business.Post("/companion/applications", api.StoreCommand("apply")).Name("applications.store")
	business.Post("/companion/skills", api.StoreCommand("skill")).Name("skills.store")
	business.Post("/companion/availability", api.StoreCommand("service")).Name("availability.store")
	business.Get("/orders", api.Orders).Name("orders.index")
	business.Get("/orders/{id}", api.Order).Name("orders.show")
	business.Post("/orders", api.StoreCommand("order")).Name("orders.store")
	business.Post("/orders/{id}/decision", api.StoreCommand("decision")).Name("decisions.store")
	business.Get("/wallet", api.Wallet).Name("wallet.show")
	business.Get("/wallet/entries", api.Entries).Name("wallet.entries")
	business.Get("/wallet/packages", api.Packages).Name("wallet.packages")
	business.Get("/wallet/recharges/{id}", api.Recharge).Name("recharges.show")
	business.Post("/wallet/recharges", api.StoreCommand("recharge")).Name("recharges.store")
	business.Post("/wallet/withdrawals", api.StoreCommand("withdraw")).Name("withdrawals.store")
	business.Post("/wallet/exchanges", api.StoreCommand("exchange")).Name("exchanges.store")
	business.Post("/wallet/purchases", api.StoreCommand("purchase")).Name("purchases.store")
	business.Post("/wallet/rewards", api.StoreCommand("reward")).Name("rewards.store")
	business.Post("/gifts", api.StoreCommand("gift")).Name("gifts.store")
	business.Post("/tickets", api.StoreCommand("ticket")).Name("tickets.store")
	demo := app.Prefix("/preview").Name("preview.").Middleware(handlers.LocalRequest{})
	demo.Post("/sessions", api.CreateSession).Name("sessions.store")
	records := demo.Middleware(api.RequireDevice{})
	records.Get("/records", api.Index).Name("records.index")
	records.Post("/records", api.Store).Name("records.store")
}
func version(*web.Request) *web.Response {
	return web.JSON(map[string]string{"laravel": laravel.Version})
}
