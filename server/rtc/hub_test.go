package rtc

import (
	"app/operations"
	"crypto/rand"
	"sync"
	"testing"
	"time"

	"github.com/tencentyun/tls-sig-api-v2-golang/tencentyun"
)

func TestRoomMembership(t *testing.T) {
	key, now := rand.Text(), time.Now()
	h := New(NewProvider(Config{Name: "trtc", TRTCAppID: 1234, TRTCSecret: key}))
	join := Command{Action: "join", Seat: 1}
	a, err := h.Room("alex", "room1", join, now)
	if err != nil || a.Grant == nil || a.Grant.UserID != "alex" || a.Grant.Role != "listener" ||
		a.Grant.Channel != "live_room1" || a.Grant.Credentials["privateMapKey"] == "" || len(a.Seats) != 0 {
		t.Fatal("invalid listener grant", err)
	}
	if err = tencentyun.VerifyUserSig(1234, key, "alex", a.Grant.Credentials["userSig"].(string), now); err != nil {
		t.Fatal(err)
	}
	b, err := h.Room("bob", "room1", join, now)
	if err != nil {
		t.Fatal(err)
	}
	if _, err = h.Room("bob", "room1", Command{Action: "leave", SessionID: a.SessionID}, now); err != operations.ErrMissing {
		t.Fatal("session not bound to user")
	}
	if _, err = h.Room("alex", "room1", Command{Action: "seat", SessionID: a.SessionID, Seat: 6}, now); err != operations.ErrInvalid {
		t.Fatal("locked seat")
	}
	var wg sync.WaitGroup
	winners := make(chan string, 2)
	for uid, id := range map[string]string{"alex": a.SessionID, "bob": b.SessionID} {
		wg.Go(func() {
			s, e := h.Room(uid, "room1", Command{Action: "seat", SessionID: id, Seat: 3}, now)
			if e == nil && s.Grant.Role == "speaker" && len(s.Seats) == 1 && s.Seats[0].Muted {
				winners <- uid
			} else if e != operations.ErrConflict {
				t.Error("unexpected seat response", e)
			}
		})
	}
	wg.Wait()
	if len(winners) != 1 {
		t.Fatal("seat must have exactly one winner")
	}
	if _, err = h.Room("bob", "room1", Command{Action: "heartbeat", SessionID: b.SessionID}, now.Add(lease)); err != operations.ErrMissing {
		t.Fatal("expired session allowed")
	}
	if _, err = New(NewProvider(Config{Name: "unknown", TRTCAppID: 1234, TRTCSecret: key})).Room("bob", "room1", join, now); err != ErrUnavailable {
		t.Fatal("unsupported provider allowed")
	}
}

func TestOrderSignaling(t *testing.T) {
	now := time.Now()
	h := New(NewProvider(Config{Name: "trtc", TRTCAppID: 1234, TRTCSecret: rand.Text()}))
	row := operations.Record{Kind: "order", ID: "o1", Owner: "buyer", SellerID: "seller", Status: "待服务", MaxMinutes: 5}
	dial := Command{Action: "dial"}
	if _, err := h.Call("stranger", row, dial, now); err != operations.ErrMissing {
		t.Fatal("stranger allowed")
	}
	fixture := row
	fixture.SellerID = "u2"
	if _, err := h.Call("buyer", fixture, dial, now); err != operations.ErrConflict {
		t.Fatal("fixture allowed")
	}
	start, err := h.Call("buyer", row, dial, now)
	if err != nil || start.Grant != nil || start.Status != "ringing" {
		t.Fatal("caller got credentials before acceptance", err)
	}
	incoming, _ := h.Incoming("seller", now)
	if incoming.SessionID != start.SessionID || incoming.Grant != nil {
		t.Fatal("bad incoming call")
	}
	if _, err = h.Room("buyer", "room3", Command{Action: "join"}, now); err != operations.ErrConflict {
		t.Fatal("busy user joined room")
	}
	accept := Command{Action: "accept", SessionID: start.SessionID}
	if _, err = h.Call("buyer", row, accept, now); err != operations.ErrConflict {
		t.Fatal("caller answered")
	}
	a, err := h.Call("seller", row, accept, now)
	if err != nil || a.Grant == nil || a.Grant.Scene != "call" {
		t.Fatal("answer failed", err)
	}
	poll := Command{Action: "heartbeat", SessionID: start.SessionID, Grant: true}
	b, err := h.Call("buyer", row, poll, now)
	if err != nil || b.Grant == nil || b.Grant.UserID == a.Grant.UserID || b.Grant.Channel != a.Grant.Channel {
		t.Fatal("bad pairing", err)
	}
	row.Status = "已完成"
	if _, err = h.Call("seller", row, poll, now); err != operations.ErrConflict {
		t.Fatal("closed order allowed")
	}
	row.Status = "服务中"
	retry, err := h.Call("seller", row, dial, now)
	if err != nil || retry.SessionID == start.SessionID {
		t.Fatal("call channel reused")
	}
	if _, err = h.Call("buyer", row, accept, now); err != operations.ErrMissing {
		t.Fatal("stale answer")
	}
	expired, _ := h.Incoming("buyer", now.Add(31*time.Second))
	if expired.Status != "idle" {
		t.Fatal("ring timeout")
	}
}
