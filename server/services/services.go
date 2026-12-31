package services

import (
	"app/preview"
	"app/rtc"
	"context"
	"crypto/rand"
	"crypto/subtle"
	"errors"
	laravel "go.laravel.com"
	"go.laravel.com/config"
	"os"
	"strings"
)

type Services struct {
	Desk          *preview.Desk
	RTC           *rtc.Hub
	CoreEnabled   bool
	adminPassword string
}

func New(env *config.Env, app *laravel.App) Services {
	s := Services{}
	mode := app.Config().App.Env
	if mode == config.Local || mode == config.Testing {
		s.Desk = preview.New()
		s.CoreEnabled = env.Bool("CORE_API_ENABLED", false)
		s.RTC = rtc.New(rtc.NewProvider(rtc.Config{
			Name:             env.String("RTC_PROVIDER"),
			TRTCAppID:        env.Int("TRTC_SDK_APP_ID"),
			TRTCSecret:       env.String("TRTC_SECRET_KEY"),
			AgoraAppID:       env.String("AGORA_APP_ID"),
			AgoraCertificate: env.String("AGORA_APP_CERTIFICATE"),
		}))
		s.adminPassword = env.String("PREVIEW_ADMIN_PASSWORD")
		if mode == config.Local && s.adminPassword == "" {
			s.adminPassword = localAdminKey()
		}
	}
	return s
}

func (s *Services) CheckAdmin(password string) bool {
	return s.adminPassword != "" && subtle.ConstantTimeCompare([]byte(password), []byte(s.adminPassword)) == 1
}

// Keep the random local-only credential outside public/, source control and the JS bundle.
func localAdminKey() string {
	const path = "storage/framework/preview-admin.key"
	data, err := os.ReadFile(path)
	if err == nil {
		return strings.TrimSpace(string(data))
	}
	if !errors.Is(err, os.ErrNotExist) {
		return ""
	}
	if err := os.MkdirAll("storage/framework", 0700); err != nil {
		return ""
	}
	file, err := os.OpenFile(path, os.O_CREATE|os.O_EXCL|os.O_WRONLY, 0600)
	if err != nil {
		return ""
	}
	key := rand.Text()
	_, writeErr := file.WriteString(key + "\n")
	if err := file.Close(); err != nil || writeErr != nil {
		return ""
	}
	return key
}

func From(ctx context.Context) *Services { return laravel.ServicesOf[*Services](ctx) }
