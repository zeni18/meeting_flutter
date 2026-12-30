package admin

import (
	"app/services"
	"go.laravel.com/inertia"
	"go.laravel.com/validation"
	"go.laravel.com/validation/rule"
	"go.laravel.com/web"
	"net/http"
)

const operatorSession = "preview_admin_role"
const reviewer = "reviewer"

type RequireOperator struct{ JSON bool }

func (guard RequireOperator) Handle(r *web.Request, next web.Next) *web.Response {
	if r.Header.Get("Sec-Fetch-Site") == "cross-site" && (guard.JSON || r.Method != http.MethodGet) {
		return web.Abort(http.StatusForbidden)
	}
	if r.Header.Get("Authorization") != "" {
		return web.Abort(http.StatusForbidden)
	}
	role := r.Session().ValueOr(operatorSession, "")
	if role == "" {
		if guard.JSON {
			return web.Abort(http.StatusUnauthorized)
		}
		return web.Redirect("/admin/login")
	}
	if role != reviewer {
		return web.Abort(http.StatusForbidden)
	}
	return next(r).WithHeader("Cache-Control", "private, no-store")
}

func Login(r *web.Request) *web.Response {
	if r.Session().ValueOr(operatorSession, "") == reviewer {
		return web.Redirect("/admin")
	}
	return inertia.Render("AdminLogin", inertia.Props{}).WithHeader("Cache-Control", "no-store")
}

type Credentials struct {
	Password string `json:"password"`
}

func (f *Credentials) Rules() validation.Rules {
	return validation.For(f, rule.Field(&f.Password, rule.Required, rule.Max(256)))
}
func SignIn(r *web.Request) *web.Response {
	if r.Header.Get("Authorization") != "" || r.Header.Get("Sec-Fetch-Site") == "cross-site" {
		return web.Abort(http.StatusForbidden)
	}
	form, err := r.Validate[Credentials]()
	if err != nil {
		return web.Fail(err)
	}
	if !services.From(r).CheckAdmin(form.Password) {
		return web.Invalid("password", "管理口令不正确或未配置")
	}
	r.Session().Regenerate()
	r.Session().Put(operatorSession, reviewer)
	if r.ExpectsJSON() {
		return web.JSON(map[string]bool{"ok": true}).WithHeader("Cache-Control", "no-store")
	}
	return web.Redirect("/admin")
}

func SignOut(r *web.Request) *web.Response {
	r.Session().Invalidate()
	return web.Redirect("/admin/login")
}
