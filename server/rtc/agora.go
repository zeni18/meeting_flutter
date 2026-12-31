package rtc

import (
	"time"

	"github.com/AgoraIO/Tools/DynamicKey/AgoraDynamicKey/go/src/accesstoken2"
)

type agora struct {
	appID, certificate string
}

func (p *agora) Issue(a Access, now time.Time) (*Grant, error) {
	// Empty accounts and channels have wildcard semantics in Agora.
	if a.UserID == "" || a.Channel == "" || (a.Role != "listener" && a.Role != "speaker") {
		return nil, ErrUnavailable
	}
	token := accesstoken2.NewAccessToken(p.appID, p.certificate, ttl)
	token.IssueTs = uint32(now.Unix())
	service := accesstoken2.NewServiceRtc(a.Channel, a.UserID)
	service.AddPrivilege(accesstoken2.PrivilegeJoinChannel, ttl)
	if a.Role == "speaker" {
		service.AddPrivilege(accesstoken2.PrivilegePublishAudioStream, ttl)
	}
	token.AddService(service)
	signed, err := token.Build()
	if err != nil || signed == "" {
		return nil, ErrUnavailable
	}
	return &Grant{
		Access: a, Provider: "agora", ExpiresAt: now.UTC().Add(ttl * time.Second),
		Credentials: map[string]any{"appId": p.appID, "token": signed},
	}, nil
}
