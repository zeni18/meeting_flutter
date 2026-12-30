// Package api handles the stateless app side of the local preview.
package api

import (
	"context"
	"crypto/rand"
	"errors"
	"net/http"
	"strings"

	"app/preview"
	"app/services"
	"go.laravel.com/crypt"
	"go.laravel.com/validation"
	"go.laravel.com/validation/rule"
	"go.laravel.com/web"
)

const deviceScope = "meeting-preview-device:"

type deviceKey struct{}

// One anonymous capability per local installation. Never accept a client-supplied owner.
func CreateSession(r *web.Request) *web.Response {
	token, err := crypt.EncryptString(r, deviceScope+rand.Text())
	if err != nil {
		return web.Fail(err)
	}
	return web.JSON(map[string]string{"accessToken": token}).WithHeader("Cache-Control", "no-store")
}

type RequireDevice struct{}

func (RequireDevice) Handle(r *web.Request, next web.Next) *web.Response {
	token := r.BearerToken()
	if token == "" || len(token) > 2048 {
		return web.Abort(http.StatusUnauthorized)
	}
	value, err := crypt.DecryptString(r, token)
	owner, ok := strings.CutPrefix(value, deviceScope)
	if err != nil || !ok || owner == "" {
		return web.Abort(http.StatusUnauthorized)
	}
	return next(r.WithContext(context.WithValue(r.Context(), deviceKey{}, owner)))
}

type Batch struct {
	Rows []preview.Row `json:"rows"`
}

func (f *Batch) Rules() validation.Rules {
	return validation.For(f, rule.Field(&f.Rows, rule.Required, rule.Max(500)))
}

func Index(r *web.Request) *web.Response {
	owner := r.Context().Value(deviceKey{}).(string)
	return web.JSON(Batch{Rows: services.From(r).Desk.ForDevice(owner)}).WithHeader("Cache-Control", "no-store")
}

func Store(r *web.Request) *web.Response {
	batch, err := r.Validate[Batch]()
	if err != nil {
		return web.Fail(err)
	}
	owner := r.Context().Value(deviceKey{}).(string)
	err = services.From(r).Desk.Submit(owner, batch.Rows)
	switch {
	case errors.Is(err, preview.ErrInvalid):
		return web.Abort(http.StatusUnprocessableEntity)
	case errors.Is(err, preview.ErrConflict):
		return web.Abort(http.StatusConflict)
	case errors.Is(err, preview.ErrFull):
		return web.Abort(http.StatusTooManyRequests)
	case err != nil:
		return web.Fail(err)
	}
	return web.JSON(map[string]bool{"ok": true})
}
