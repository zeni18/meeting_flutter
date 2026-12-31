// Package operations implements the persistent, local-only business workflows.
package operations

import (
	"context"
	"crypto/rand"
	"encoding/json"
	"errors"
	"slices"
	"strings"
	"time"
	"unicode/utf8"

	"go.laravel.com/date"
	"go.laravel.com/db"
)

var (
	ErrInvalid   = errors.New("请检查提交内容")
	ErrConflict  = errors.New("记录状态已变化，请刷新后重试")
	ErrFunds     = errors.New("可用余额不足")
	ErrMissing   = errors.New("记录不存在")
	ErrDuplicate = errors.New("请求编号已用于其他操作")
)

type Record struct {
	ID                 string `json:"id"`
	Owner              string `json:"owner"`
	Kind               string `json:"kind"`
	Title              string `json:"title"`
	Detail             string `json:"detail"`
	Amount             int    `json:"amount"`
	Unit               string `json:"unit"`
	Status             string `json:"status"`
	AwaitingSettlement bool   `json:"awaitingSettlement,omitempty" db:"-"`
	CanVoiceCall       bool   `json:"canVoiceCall,omitempty" db:"-"`
	SellerID           string `json:"sellerId,omitempty"`
	Rate               int    `json:"rate,omitempty"`
	MaxMinutes         int    `json:"maxMinutes,omitempty"`
	PriceFen           int    `json:"priceFen,omitempty"`
	Created            int64  `json:"created"`
	Updated            int64  `json:"updated"`
	Operator           string `json:"operator"`
	Note               string `json:"note"`
}

type Wallet struct {
	ID           string `json:"id"`
	Balance      int    `json:"balance"`
	Coins        int    `json:"available"`
	Reserved     int    `json:"reserved"`
	Diamonds     int    `json:"diamonds"`
	Frozen       int    `json:"frozen"`
	Accepting    bool   `json:"accepting"`
	VipUntil     int64  `json:"vipUntil"`
	Invites      int    `json:"invites"`
	InvitePoints int    `json:"invitePoints"`
}

type Entry struct {
	ID            string    `json:"id" db:"entry_id"`
	ResourceID    string    `json:"resourceId"`
	Kind          string    `json:"kind"`
	Delta         int       `json:"delta"`
	ReservedDelta int       `json:"reservedDelta"`
	DiamondsDelta int       `json:"diamondsDelta"`
	FrozenDelta   int       `json:"frozenDelta"`
	BalanceAfter  int       `json:"balanceAfter"`
	ReservedAfter int       `json:"reservedAfter"`
	DiamondsAfter int       `json:"diamondsAfter"`
	FrozenAfter   int       `json:"frozenAfter"`
	CreatedAt     time.Time `json:"createdAt"`
}

type State struct {
	Wallet Wallet   `json:"wallet"`
	Rows   []Record `json:"rows"`
}

func provision(ctx context.Context, id string) error {
	_, err := db.Exec(ctx, "insert into ops_accounts(id) values (?) on conflict do nothing", id)
	return err
}

// All writers lock the affected accounts in the same order before locking records.
func lock(ctx context.Context, ids ...string) error {
	slices.Sort(ids)
	for _, id := range slices.Compact(ids) {
		if _, err := db.SelectOne[string](ctx, "select id from ops_accounts where id=? for update", id); err != nil {
			return err
		}
	}
	return nil
}

func Snapshot(ctx context.Context, owner string) (State, error) {
	var s State
	err := db.Transaction(ctx, func(ctx context.Context) error {
		if err := provision(ctx, owner); err != nil {
			return err
		}
		w, err := db.SelectOne[Wallet](ctx, "select *,coins+reserved as balance from ops_accounts where id=? for share", owner)
		if err != nil {
			return err
		}
		s.Wallet = w
		s.Rows, err = db.Select[Record](ctx, `select * from ops_records where owner=? or (kind='order' and seller_id=?) order by seq desc`, owner, owner)
		for i, r := range s.Rows {
			r.CanVoiceCall = r.CanCall()
			if r.Kind == "order" && r.SellerID == owner {
				r.Kind = "income"
				r.AwaitingSettlement = r.Status == "已完成"
				r.Amount = r.Amount * 7 / 10
				r.Unit = "钻石"
				r.Detail = "顾客 " + r.Owner[:8] + " · " + r.Detail + " · 预计分成 70%"
			}
			s.Rows[i] = r
		}
		return err
	})
	return s, err
}

func Entries(ctx context.Context, owner string, before int64, limit int) ([]Entry, error) {
	return db.Select[Entry](ctx, `select *,id::text as entry_id from ops_wallet_entries where owner=? and id < ? order by id desc limit ?`, owner, before, limit)
}

var sections = map[string][]string{
	"companions": {"apply", "skill", "service"},
	"wallet":     {"recharge", "exchange", "withdraw", "gift", "purchase", "reward"},
	"service":    {"order"},
	"tickets":    {"support", "appeal", "security", "report", "post"},
}

func Inbox(ctx context.Context, section string) ([]Record, error) {
	kinds, ok := sections[section]
	if !ok {
		return nil, ErrMissing
	}
	return db.Select[Record](ctx, "select * from ops_records where kind in (?) order by seq desc", db.In(kinds))
}

func Orders(ctx context.Context, owner, cursor string, limit int) ([]Record, error) {
	return db.Select[Record](ctx, `select * from ops_records where kind='order' and (owner=? or seller_id=?)
        and (?='' or seq < (select seq from ops_records where id=? and kind='order' and (owner=? or seller_id=?))) order by seq desc limit ?`, owner, owner, cursor, cursor, owner, owner, limit)
}

func Own(ctx context.Context, owner, kind, id string) (Record, error) {
	return db.SelectOne[Record](ctx, `select * from ops_records where id=? and kind=? and (owner=? or (kind='order' and seller_id=?))`, id, kind, owner, owner)
}

func event(ctx context.Context, r Record, previous, actor string) error {
	_, err := db.Exec(ctx, `insert into ops_events(record_id,actor,previous,status,note) values(?,?,?,?,?)`, r.ID, actor, previous, r.Status, r.Note)
	return err
}

func insert(ctx context.Context, r *Record) error {
	r.ID = rand.Text()
	r.Created = date.Now(ctx).UnixMilli()
	r.Updated = r.Created
	_, err := db.Exec(ctx, `insert into ops_records(id,owner,kind,title,detail,amount,unit,status,created,updated,seller_id,rate,max_minutes,price_fen)
        values(?,?,?,?,?,?,?,?,?,?,?,?,?,?)`, r.ID, r.Owner, r.Kind, r.Title, r.Detail, r.Amount, r.Unit, r.Status, r.Created, r.Updated, r.SellerID, r.Rate, r.MaxMinutes, r.PriceFen)
	if err != nil {
		return err
	}
	return event(ctx, *r, "", r.Owner)
}

func update(ctx context.Context, r *Record, next, actor, note string) error {
	prev := r.Status
	r.Status, r.Note, r.Updated = next, note, max(r.Updated+1, date.Now(ctx).UnixMilli())
	if actor == "reviewer" {
		r.Operator = actor
	} else {
		r.Operator = ""
	}
	_, err := db.Exec(ctx, "update ops_records set status=?,note=?,operator=?,updated=?,detail=? where id=?", r.Status, r.Note, r.Operator, r.Updated, r.Detail, r.ID)
	if err != nil {
		return err
	}
	return event(ctx, *r, prev, actor)
}

func valid(s string, n int) bool {
	return strings.TrimSpace(s) != "" && !strings.ContainsRune(s, 0) && utf8.RuneCountInString(s) <= n
}

// Run a command once. Replaying the same key returns the original response,
// even when its record has subsequently moved to another status.
func Execute(ctx context.Context, owner, key, action, id string, in Input) (Record, error) {
	if !valid(key, 128) {
		return Record{}, ErrInvalid
	}
	payload, err := json.Marshal([]any{action, id, in})
	if err != nil {
		return Record{}, err
	}
	var r Record
	err = db.Transaction(ctx, func(ctx context.Context) error {
		if err := provision(ctx, owner); err != nil {
			return err
		}
		ids := []string{owner}
		if action == "decision" {
			row, err := Own(ctx, owner, "order", id)
			if err != nil {
				return err
			}
			ids = accounts(row)
		} else if action == "order" && !fixture(in.SellerID) {
			if !valid(in.SellerID, 64) || owner == in.SellerID {
				return ErrInvalid
			}
			ids = append(ids, in.SellerID)
		}
		if err := lock(ctx, ids...); err != nil {
			return err
		}
		old, err := db.SelectOne[struct{ Fingerprint, Result string }](ctx, "select fingerprint,result from ops_request_keys where owner=? and request_key=?", owner, key)
		if err == nil {
			if old.Fingerprint != string(payload) {
				return ErrDuplicate
			}
			return json.Unmarshal([]byte(old.Result), &r)
		}
		if !db.IsNotFound(err) {
			return err
		}
		if action == "decision" {
			r, err = db.SelectOne[Record](ctx, "select * from ops_records where id=? for update", id)
			if err == nil {
				err = decision(ctx, &r, owner, in.Action, strings.TrimSpace(in.Reason))
			}
		} else {
			r = Record{Owner: owner, Kind: action}
			err = create(ctx, &r, in)
		}
		if err != nil {
			return err
		}
		result, err := json.Marshal(r)
		if err != nil {
			return err
		}
		_, err = db.Exec(ctx, "insert into ops_request_keys(owner,request_key,fingerprint,result) values(?,?,?,?)", owner, key, string(payload), string(result))
		return err
	})
	return r, err
}
