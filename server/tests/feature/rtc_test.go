package feature_test

import (
	"app/tests"
	"crypto/rand"
	"testing"

	"go.laravel.com/laraveltest"
)

func TestRoomAccess(t *testing.T) {
	const path = "/api/v1/rtc/rooms/room1"
	body := map[string]any{"action": "join"}
	c := tests.NewWeb(t, laraveltest.Env(map[string]string{"CORE_API_ENABLED": "true", "RTC_PROVIDER": "trtc", "TRTC_SDK_APP_ID": "1200", "TRTC_SECRET_KEY": rand.Text()}))
	c.PostJSON(path, body).AssertUnauthorized()
	client := newDevice(c)
	client.PostJSON(path, body).AssertOK().AssertJSONPath("grant.role", "listener").AssertJSONPath("grant.provider", "trtc").AssertHeader("Cache-Control", "private, no-store")
	client.PostJSON("/api/v1/rtc/rooms/arbitrary", body).AssertNotFound()
	client.GetJSON("/api/v1/rtc/incoming").AssertOK().AssertJSONPath("status", "idle")
	client.PostJSON("/api/admin/v1/rtc/rooms/room1", body).AssertNotFound()
}

func TestRoomDisabled(t *testing.T) {
	c := tests.NewWeb(t, laraveltest.Env(map[string]string{"CORE_API_ENABLED": "true", "RTC_PROVIDER": "trtc", "TRTC_SECRET_KEY": ""}))
	newDevice(c).PostJSON("/api/v1/rtc/rooms/room1", map[string]any{"action": "join"}).AssertStatus(503)
}
