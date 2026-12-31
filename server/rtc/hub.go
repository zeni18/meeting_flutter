package rtc

import (
	"app/operations"
	"crypto/rand"
	"slices"
	"sync"
	"time"
)

// Hub holds short leases for the existing single-process local preview.
// No credentials, call audio, or order balances are persisted here.
type Hub struct {
	mu       sync.Mutex
	provider Provider
	rooms    map[string]membership // device -> membership
	calls    map[string]*call      // both participants point to the same call
}

func New(provider Provider) *Hub {
	return &Hub{provider: provider, rooms: make(map[string]membership), calls: make(map[string]*call)}
}

type Command struct {
	Action    string `json:"action"`
	SessionID string `json:"sessionId"`
	Seat      int    `json:"seat"`
	Muted     bool   `json:"muted"`
	Grant     bool   `json:"grant"`
}

type Seat struct {
	Position int    `json:"position"`
	UserID   string `json:"userId"`
	Muted    bool   `json:"muted"`
}

type State struct {
	SessionID string `json:"sessionId"`
	Status    string `json:"status"`
	OrderID   string `json:"orderId,omitempty"`
	Seats     []Seat `json:"seats,omitempty"`
	Count     int    `json:"count,omitempty"`
	Grant     *Grant `json:"grant,omitempty"`
}

type membership struct {
	id, room string
	seat     Seat
	until    time.Time
}

type call struct {
	id, order, caller, callee          string
	deadline, callerUntil, calleeUntil time.Time
	active                             bool
}

const lease = 35 * time.Second

func (h *Hub) end(c *call) {
	delete(h.calls, c.caller)
	delete(h.calls, c.callee)
}

func (h *Hub) sweep(now time.Time) {
	for u, m := range h.rooms {
		if !now.Before(m.until) {
			delete(h.rooms, u)
		}
	}
	for _, c := range h.calls {
		if !now.Before(c.deadline) || !now.Before(c.callerUntil) || !now.Before(c.calleeUntil) {
			h.end(c)
		}
	}
}

func (h *Hub) Room(user, room string, cmd Command, now time.Time) (State, error) {
	var out State
	if h.provider == nil {
		return out, ErrUnavailable
	}
	if len(room) != 5 || room[:4] != "room" || room[4] < '1' || room[4] > '8' {
		return out, operations.ErrMissing
	}
	h.mu.Lock()
	defer h.mu.Unlock()
	h.sweep(now)
	m, ok := h.rooms[user]
	if cmd.Action == "join" {
		if h.calls[user] != nil || (ok && m.room != room) || (!ok && len(h.rooms) >= 1000) {
			return out, operations.ErrConflict
		}
		if !ok {
			m = membership{id: rand.Text(), room: room, seat: Seat{UserID: user, Muted: true}}
		}
	} else if !ok || m.room != room || m.id != cmd.SessionID {
		return out, operations.ErrMissing
	}
	switch cmd.Action {
	case "leave":
		delete(h.rooms, user)
		return State{Status: "ended"}, nil
	case "seat":
		// Zero means listening. Positions 6 and 7 are locked in the room layout.
		if cmd.Seat < 0 || cmd.Seat > 8 || cmd.Seat == 6 || cmd.Seat == 7 {
			return out, operations.ErrInvalid
		}
		for uid, other := range h.rooms {
			if uid != user && other.room == room && cmd.Seat > 0 && other.seat.Position == cmd.Seat {
				return out, operations.ErrConflict
			}
		}
		m.seat.Position = cmd.Seat
		m.seat.Muted = true
	case "heartbeat":
		m.seat.Muted = m.seat.Position == 0 || cmd.Muted
	case "join":
	default:
		return out, operations.ErrInvalid
	}
	if cmd.Action != "heartbeat" || cmd.Grant {
		role := "listener"
		if m.seat.Position > 0 {
			role = "speaker"
		}
		grant, err := h.provider.Issue(Access{user, "live_" + room, "live", role}, now)
		if err != nil {
			return out, err
		}
		out.Grant = grant
	}
	m.until = now.Add(lease)
	h.rooms[user] = m
	out.SessionID, out.Status = m.id, "active"
	for _, other := range h.rooms {
		if other.room == room {
			out.Count++
			if other.seat.Position > 0 {
				out.Seats = append(out.Seats, other.seat)
			}
		}
	}
	slices.SortFunc(out.Seats, func(a, b Seat) int { return a.Position - b.Position })
	return out, nil
}

func (h *Hub) Incoming(user string, now time.Time) (State, error) {
	h.mu.Lock()
	defer h.mu.Unlock()
	if h.provider == nil {
		return State{}, ErrUnavailable
	}
	h.sweep(now)
	if c := h.calls[user]; c != nil && c.callee == user && !c.active {
		return State{SessionID: c.id, OrderID: c.order, Status: "ringing"}, nil
	}
	return State{Status: "idle"}, nil
}

// Call accepts only records read from the authenticated user's order scope.
func (h *Hub) Call(user string, row operations.Record, cmd Command, now time.Time) (State, error) {
	var out State
	if h.provider == nil {
		return out, ErrUnavailable
	}
	if row.Kind != "order" || (user != row.Owner && user != row.SellerID) {
		return out, operations.ErrMissing
	}
	h.mu.Lock()
	defer h.mu.Unlock()
	h.sweep(now)
	c := h.calls[user]
	if !row.CanCall() {
		if c != nil && c.order == row.ID {
			h.end(c)
		}
		return out, operations.ErrConflict
	}
	if cmd.Action == "dial" {
		if c == nil {
			other := row.SellerID
			if user == other {
				other = row.Owner
			}
			if h.calls[other] != nil || h.rooms[user].id != "" || h.rooms[other].id != "" || len(h.calls) >= 1000 {
				return out, operations.ErrConflict
			}
			until := now.Add(lease)
			c = &call{id: rand.Text(), order: row.ID, caller: user, callee: other, deadline: now.Add(30 * time.Second), callerUntil: until, calleeUntil: until}
			h.calls[user], h.calls[other] = c, c
		} else if c.order != row.ID || user != c.caller {
			return out, operations.ErrConflict
		}
	} else if c == nil || c.order != row.ID || cmd.SessionID != c.id {
		return out, operations.ErrMissing
	}
	switch cmd.Action {
	case "accept":
		if user != c.callee {
			return out, operations.ErrConflict
		}
		if !c.active {
			c.active = true
			c.deadline = now.Add(time.Duration(row.MaxMinutes) * time.Minute)
		}
	case "decline", "end":
		if cmd.Action == "decline" && (user != c.callee || c.active) {
			return out, operations.ErrConflict
		}
		h.end(c)
		return State{Status: "ended"}, nil
	case "dial", "heartbeat":
	default:
		return out, operations.ErrInvalid
	}
	if user == c.caller {
		c.callerUntil = now.Add(lease)
	} else {
		c.calleeUntil = now.Add(lease)
	}
	out = State{SessionID: c.id, OrderID: c.order, Status: "ringing"}
	if c.active {
		out.Status = "active"
		if cmd.Grant || cmd.Action != "heartbeat" {
			grant, err := h.provider.Issue(Access{user, "call_" + c.id, "call", "speaker"}, now)
			if err != nil {
				h.end(c)
				return State{}, err
			}
			out.Grant = grant
		}
	}
	return out, nil
}
