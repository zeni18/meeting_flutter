package routes

import (
	"go.laravel.com/config"
	"go.laravel.com/routing"
	"go.laravel.com/web"
	"net/http"
)

func Web(route *routing.Router, cfg *config.Config) {
	if previewEnabled(cfg) {
		route.Redirect("/", "/admin")
		adminRoutes(route)
	}
	route.Fallback(func(*web.Request) *web.Response { return web.Abort(http.StatusNotFound) })
}

func previewEnabled(cfg *config.Config) bool {
	return cfg.App.Env == config.Local || cfg.App.Env == config.Testing
}
