package api

import (
	"app/handlers"
	"app/operations"
	"app/rtc"
	"app/services"
	"errors"
	"net/http"

	"go.laravel.com/date"
	"go.laravel.com/db"
	"go.laravel.com/web"
)

func mediaResult(state rtc.State, err error) *web.Response {
	if errors.Is(err, rtc.ErrUnavailable) {
		return web.JSON(map[string]string{"message": rtc.ErrUnavailable.Error()}).WithStatus(http.StatusServiceUnavailable)
	}
	if db.IsNotFound(err) {
		err = operations.ErrMissing
	}
	return handlers.Result(state, err)
}

func RoomSession(r *web.Request) *web.Response {
	cmd, err := r.Bind[rtc.Command]()
	if err != nil {
		return web.Fail(err)
	}
	return mediaResult(services.From(r).RTC.Room(owner(r), r.PathValue("id"), cmd, date.Now(r)))
}

func OrderCall(r *web.Request) *web.Response {
	cmd, err := r.Bind[rtc.Command]()
	if err != nil {
		return web.Fail(err)
	}
	row, err := operations.Own(r, owner(r), "order", r.PathValue("id"))
	if err != nil {
		return mediaResult(rtc.State{}, err)
	}
	return mediaResult(services.From(r).RTC.Call(owner(r), row, cmd, date.Now(r)))
}

func IncomingCall(r *web.Request) *web.Response {
	state, err := services.From(r).RTC.Incoming(owner(r), date.Now(r))
	if err == nil && state.Status == "ringing" {
		row, e := operations.Own(r, owner(r), "order", state.OrderID)
		if e != nil {
			return mediaResult(rtc.State{}, e)
		}
		if !row.CanCall() {
			return web.JSON(rtc.State{Status: "idle"})
		}
	}
	return mediaResult(state, err)
}
