package admin

import (
	"app/preview"
	"app/services"
	"errors"
	"go.laravel.com/date"
	"go.laravel.com/validation"
	"go.laravel.com/validation/rule"
	"go.laravel.com/web"
	"mime"
	"net/http"
)

func Records(r *web.Request) *web.Response {
	return web.JSON(map[string][]preview.Row{"rows": services.From(r).Desk.ForReview()})
}

type Decision struct {
	Status string `json:"status"`
	Note   string `json:"note"`
}

func (f *Decision) Rules() validation.Rules {
	return validation.For(f,
		rule.Field(&f.Status, rule.Required, rule.Max(16)),
		rule.Field(&f.Note, rule.Required, rule.Max(160)))
}
func Review(r *web.Request) *web.Response {
	media, _, err := mime.ParseMediaType(r.Header.Get("Content-Type"))
	if err != nil || media != "application/json" {
		return web.Abort(http.StatusUnsupportedMediaType)
	}
	f, err := r.Validate[Decision]()
	if err != nil {
		return web.Fail(err)
	}
	operator := r.Session().ValueOr(operatorSession, "")
	row, err := services.From(r).Desk.Decide(r.PathValue("id"), f.Status, f.Note, operator, date.Now(r).UnixMilli())
	switch {
	case errors.Is(err, preview.ErrMissing):
		return web.Abort(http.StatusNotFound)
	case errors.Is(err, preview.ErrConflict):
		return web.Abort(http.StatusConflict)
	case err != nil:
		return web.Fail(err)
	}
	return web.JSON(row)
}
