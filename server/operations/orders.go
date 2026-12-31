package operations

import (
	"context"
	"fmt"
	"slices"
	"strings"

	"go.laravel.com/db"
)

type Offer struct {
	SellerID string `json:"sellerId"`
	Name     string `json:"name"`
	Service  string `json:"service"`
	Rate     int    `json:"rate"`
	Game     bool   `json:"game"`
}

var fixtures = []Offer{
	{"u2", "南音", "私密树洞", 59, false}, {"u2", "南音", "睡前晚安", 59, false},
	{"u3", "晚星", "王者荣耀", 320, true}, {"u3", "晚星", "情感疗愈", 30, false},
	{"u4", "可可", "和平精英", 320, true}, {"u4", "可可", "金铲铲之战", 320, true},
	{"u5", "青禾", "全能点唱", 52, false},
}

func fixture(id string) bool {
	return slices.ContainsFunc(fixtures, func(f Offer) bool { return f.SellerID == id })
}

func (r Record) CanCall() bool {
	return r.Kind == "order" && r.Owner != "" && r.SellerID != "" && r.SellerID != r.Owner &&
		!fixture(r.SellerID) && r.MaxMinutes > 0 && (r.Status == "待服务" || r.Status == "服务中")
}

func accounts(r Record) []string {
	if r.Kind == "order" && !fixture(r.SellerID) {
		return []string{r.Owner, r.SellerID}
	}
	return []string{r.Owner}
}

const activeOffers = `select a.id as seller_id, '陪伴师 ' || left(a.id,8) as name, s.title as service,s.amount as rate, false as game
    from ops_accounts a join lateral (select title,amount from ops_records
        where owner=a.id and kind='skill' and status='已通过' order by seq desc limit 1) s on true
    where a.accepting`

func Offers(ctx context.Context, owner string) ([]Offer, error) {
	return db.Select[Offer](ctx, activeOffers+" and a.id<>? order by a.id", owner)
}

func quote(ctx context.Context, r *Record, in Input) error {
	var offer Offer
	if fixture(in.SellerID) {
		for _, o := range fixtures {
			if o.SellerID == in.SellerID && o.Service == in.Service {
				offer = o
				break
			}
		}
		if offer.Service == "" {
			return ErrInvalid
		}
	} else {
		o, err := db.SelectOne[Offer](ctx, activeOffers+" and a.id=?", in.SellerID)
		if db.IsNotFound(err) {
			return ErrConflict
		}
		if err != nil {
			return err
		}
		if o.Service != in.Service {
			return ErrConflict
		}
		offer = o
	}
	// A client can guard against a stale advertised price but cannot set it.
	if in.Rate != 0 && in.Rate != offer.Rate {
		return ErrConflict
	}
	count, unit := in.MaxMinutes, "分钟"
	if offer.Game {
		if !slices.Contains([]int{15, 30, 45}, count) {
			return ErrInvalid
		}
		count, unit = count/15, "局（15分钟）"
	} else if !slices.Contains([]int{5, 10, 15, 30}, count) {
		return ErrInvalid
	}
	r.Detail = fmt.Sprintf("%s · %d币/%s × %d", offer.Name, offer.Rate, unit, count)
	r.Title, r.Amount, r.Unit, r.Status = offer.Service, count*offer.Rate, "金币", "待接单"
	r.SellerID, r.Rate, r.MaxMinutes = offer.SellerID, offer.Rate, in.MaxMinutes
	return nil
}

func decision(ctx context.Context, r *Record, actor, action, note string) error {
	buyer := actor == r.Owner
	seller := actor == r.SellerID || (actor == "reviewer" && fixture(r.SellerID))
	next := ""
	switch {
	case buyer && action == "cancel" && (r.Status == "待接单" || r.Status == "待服务"):
		next = "已取消"
	case seller && action == "accept" && r.Status == "待接单":
		next = "待服务"
	case seller && action == "reject" && (r.Status == "待接单" || r.Status == "待服务"):
		next = "已拒绝"
	case seller && action == "start" && r.Status == "待服务":
		next = "服务中"
	case seller && action == "finish" && r.Status == "服务中":
		next = "已完成"
	case buyer && action == "appeal" && r.Status == "已完成":
		if !valid(note, 90) {
			return ErrInvalid
		}
		r.Detail += " · 申诉 " + note
		next = "申诉中"
	case buyer && action == "confirm" && r.Status == "已完成":
		next = "已结算"
	case actor == "reviewer" && action == "refund" && r.Status == "申诉中":
		next = "已退款"
	case actor == "reviewer" && action == "deny" && r.Status == "申诉中":
		next = "申诉驳回"
	default:
		return ErrConflict
	}
	if err := update(ctx, r, next, actor, note); err != nil {
		return err
	}
	switch next {
	case "已取消", "已拒绝":
		return post(ctx, *r, r.Owner, "release", change{coins: r.Amount, reserved: -r.Amount})
	case "已完成":
		// Charge the buyer now. Seller payout waits for confirmation or dispute resolution.
		return post(ctx, *r, r.Owner, "charge", change{reserved: -r.Amount})
	case "已退款":
		return post(ctx, *r, r.Owner, "refund", change{coins: r.Amount})
	case "已结算", "申诉驳回":
		if !fixture(r.SellerID) {
			return post(ctx, *r, r.SellerID, "income", change{diamonds: r.Amount * 7 / 10})
		}
	}
	return nil
}

func Review(ctx context.Context, section, id, status, note, actor string) (Record, error) {
	note = strings.TrimSpace(note)
	if !valid(note, 160) || actor != "reviewer" {
		return Record{}, ErrInvalid
	}
	var r Record
	err := db.Transaction(ctx, func(ctx context.Context) error {
		row, err := db.SelectOne[Record](ctx, "select * from ops_records where id=?", id)
		if err != nil {
			return err
		}
		if !slices.Contains(sections[section], row.Kind) {
			return ErrMissing
		}
		if err := lock(ctx, accounts(row)...); err != nil {
			return err
		}
		r, err = db.SelectOne[Record](ctx, "select * from ops_records where id=? for update", id)
		if err != nil {
			return err
		}
		var d change
		switch r.Kind {
		case "order":
			action := map[string]string{"待服务": "accept", "已拒绝": "reject", "服务中": "start", "已完成": "finish", "已退款": "refund", "申诉驳回": "deny"}[status]
			return decision(ctx, &r, actor, action, note)
		case "withdraw":
			if r.Status != "待审核" || (status != "已打款" && status != "已驳回") {
				return ErrConflict
			}
			d.frozen = -r.Amount
			if status == "已驳回" {
				d.diamonds = r.Amount
			}
		case "apply", "skill":
			if r.Status != "待审核" || (status != "已通过" && status != "已驳回") {
				return ErrConflict
			}
		default:
			if r.Status != "待处理" || (status != "已处理" && status != "已驳回") {
				return ErrConflict
			}
		}
		if err := update(ctx, &r, status, actor, note); err != nil {
			return err
		}
		return post(ctx, r, r.Owner, "withdraw_review", d)
	})
	return r, err
}
