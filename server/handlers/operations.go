package handlers

import (
	"app/operations"
	"app/services"
	"errors"
	"mime"
	"net/http"

	"go.laravel.com/web"
)

type LocalRequest struct{}

func (LocalRequest) Handle(r *web.Request, next web.Next) *web.Response {
	if r.Header.Get("Sec-Fetch-Site") == "cross-site" {
		return web.Abort(http.StatusForbidden)
	}
	if r.Method == http.MethodPost {
		media, _, err := mime.ParseMediaType(r.Header.Get("Content-Type"))
		if err != nil || media != "application/json" {
			return web.Abort(http.StatusUnsupportedMediaType)
		}
	}
	return next(r)
}

type RequireCore struct{}

func (RequireCore) Handle(r *web.Request, next web.Next) *web.Response {
	if !services.From(r).CoreEnabled {
		return web.Abort(http.StatusNotFound)
	}
	return next(r).WithHeader("Cache-Control", "private, no-store")
}

func Result(data any, err error) *web.Response {
	status := 0
	switch {
	case err == nil:
		return web.JSON(data)
	case errors.Is(err, operations.ErrConflict), errors.Is(err, operations.ErrDuplicate):
		status = http.StatusConflict
	case errors.Is(err, operations.ErrInvalid), errors.Is(err, operations.ErrFunds):
		status = http.StatusUnprocessableEntity
	case errors.Is(err, operations.ErrMissing):
		status = http.StatusNotFound
	default:
		return web.Fail(err)
	}
	return web.JSON(map[string]string{"message": err.Error()}).WithStatus(status)
}
