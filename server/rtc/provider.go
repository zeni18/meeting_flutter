// Package rtc keeps media credentials separate from room and call signaling.
package rtc

import (
	"errors"
	"strings"
	"time"

	"github.com/tencentyun/tls-sig-api-v2-golang/tencentyun"
)

type Access struct {
	UserID  string `json:"userId"`
	Channel string `json:"channel"`
	Scene   string `json:"scene"`
	Role    string `json:"role"`
}

type Grant struct {
	Access
	Provider    string         `json:"provider"`
	ExpiresAt   time.Time      `json:"expiresAt"`
	Credentials map[string]any `json:"credentials"`
}

// Provider signs one authorized user's access, never a client-selected identity.
type Provider interface {
	Issue(Access, time.Time) (*Grant, error)
}

var ErrUnavailable = errors.New("实时语音未配置")

type trtc struct {
	appID int
	key   string
}

func NewProvider(name string, appID int, secret string) Provider {
	switch name {
	case "trtc":
		if appID > 0 && strings.TrimSpace(secret) != "" {
			return &trtc{appID: appID, key: secret}
		}
	}
	return nil
}

func (t *trtc) Issue(a Access, now time.Time) (*Grant, error) {
	const ttl = 300
	// TRTC string room permission bits: create, enter, receive audio.
	const create, enter, publishAudio, receiveAudio = 1, 2, 4, 8
	rights := uint32(create | enter | receiveAudio)
	if a.Role == "speaker" {
		rights |= publishAudio
	}
	sig, err := tencentyun.GenUserSig(t.appID, t.key, a.UserID, ttl)
	if err != nil {
		return nil, ErrUnavailable
	}
	key, err := tencentyun.GenPrivateMapKeyWithStringRoomID(t.appID, t.key, a.UserID, ttl, a.Channel, rights)
	if err != nil {
		return nil, ErrUnavailable
	}
	return &Grant{Access: a, Provider: "trtc", ExpiresAt: now.UTC().Add(ttl * time.Second),
		Credentials: map[string]any{"sdkAppId": t.appID, "userSig": sig, "privateMapKey": key}}, nil
}
