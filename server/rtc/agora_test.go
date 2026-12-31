package rtc

import (
	"crypto/rand"
	"encoding/hex"
	"maps"
	"testing"
	"time"

	"github.com/AgoraIO/Tools/DynamicKey/AgoraDynamicKey/go/src/accesstoken2"
)

func testKey() string {
	var b [16]byte
	rand.Read(b[:])
	return hex.EncodeToString(b[:])
}

func TestAgoraRoomGrants(t *testing.T) {
	appID, cert := testKey(), testKey()
	h := New(NewProvider(Config{Name: "agora", AgoraAppID: appID, AgoraCertificate: cert}))
	now := time.Now().UTC().Truncate(time.Second)
	var session string
	for _, step := range []struct {
		action string
		seat   int
		role   string
	}{
		{"join", 0, "listener"},
		{"seat", 3, "speaker"},
		{"heartbeat", 0, "speaker"},
		{"seat", 0, "listener"},
	} {
		now = now.Add(4 * time.Second)
		state, err := h.Room("alice", "room2", Command{
			Action: step.action, Seat: step.seat, Grant: true, SessionID: session,
		}, now)
		if err != nil || state.Grant == nil {
			t.Fatal(step.action, err)
		}
		session = state.SessionID
		g := state.Grant
		if g.Provider != "agora" || g.Role != step.role || len(g.Credentials) != 2 ||
			g.Credentials["appId"] != appID || !g.ExpiresAt.Equal(now.Add(ttl*time.Second)) {
			t.Fatal("unexpected Agora grant")
		}
		token := accesstoken2.CreateAccessToken()
		if ok, err := token.Parse(g.Credentials["token"].(string)); err != nil || !ok {
			t.Fatal("invalid AccessToken2", err)
		}
		if ok, err := token.VerifySignature(cert); err != nil || !ok {
			t.Fatal("unexpected issuer", err)
		}
		if token.AppId != appID || token.Expire != ttl || int64(token.IssueTs) != now.Unix() || len(token.Services) != 1 {
			t.Fatal("incorrect token scope or lifetime")
		}
		rights := map[uint16]uint32{accesstoken2.PrivilegeJoinChannel: ttl}
		if step.role == "speaker" {
			rights[accesstoken2.PrivilegePublishAudioStream] = ttl
		}
		service, ok := token.Services[0].(*accesstoken2.ServiceRtc)
		if !ok || service.Uid != "alice" || service.ChannelName != "live_room2" || !maps.Equal(service.Privileges, rights) {
			t.Fatal("incorrect caller, channel or audio privileges", step.role)
		}
	}
}

func TestProviderIsolation(t *testing.T) {
	c := Config{Name: "agora", TRTCAppID: 123, TRTCSecret: rand.Text(), AgoraAppID: testKey()}
	if NewProvider(c) != nil {
		t.Fatal("missing Agora certificate must not fall back to TRTC")
	}
	c.AgoraCertificate = "invalid"
	if NewProvider(c) != nil {
		t.Fatal("invalid certificate accepted")
	}
	c.AgoraCertificate = testKey()
	for _, name := range []string{"trtc", "agora", "trtc"} {
		c.Name = name
		g, err := NewProvider(c).Issue(Access{"buyer", "call_test", "call", "speaker"}, time.Now())
		if err != nil || g.Provider != name {
			t.Fatal("wrong configured provider", name, err)
		}
	}
}
