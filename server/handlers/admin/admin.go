package admin

import (
	"app/services"
	"go.laravel.com/inertia"
	"go.laravel.com/web"
)

func Index(r *web.Request) *web.Response {
	section := r.PathValue("section")
	if section == "" {
		section = "overview"
	}
	return inertia.Render("Admin", inertia.Props{"section": section, "core": services.From(r).CoreEnabled})
}
