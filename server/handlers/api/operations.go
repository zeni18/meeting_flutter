package api

import (
	"app/handlers"
	"app/operations"
	"math"
	"strconv"
	"time"

	"go.laravel.com/web"
)

func owner(r *web.Request) string { return r.Context().Value(deviceKey{}).(string) }

func Activity(r *web.Request) *web.Response {
	return handlers.Result(operations.Snapshot(r, owner(r)))
}

func Wallet(r *web.Request) *web.Response {
	s, err := operations.Snapshot(r, owner(r))
	return handlers.Result(s.Wallet, err)
}

func Packages(r *web.Request) *web.Response {
	return web.JSON(map[string]any{"items": operations.Packages})
}

func Offers(r *web.Request) *web.Response {
	items, err := operations.Offers(r, owner(r))
	return handlers.Result(map[string]any{"items": items}, err)
}

type page struct {
	Limit  int    `json:"limit"`
	Cursor string `json:"cursor"`
}

func Entries(r *web.Request) *web.Response {
	p, err := r.Query[page]()
	if err != nil {
		return web.Fail(err)
	}
	if p.Limit == 0 {
		p.Limit = 30
	}
	cursor := int64(math.MaxInt64)
	if p.Cursor != "" {
		cursor, err = strconv.ParseInt(p.Cursor, 10, 64)
	}
	if err != nil || cursor < 1 || p.Limit < 1 || p.Limit > 100 {
		return handlers.Result(nil, operations.ErrInvalid)
	}
	items, err := operations.Entries(r, owner(r), cursor, p.Limit+1)
	result := map[string]any{}
	if len(items) > p.Limit {
		items = items[:p.Limit]
		result["nextCursor"] = items[p.Limit-1].ID
	}
	result["items"] = items
	return handlers.Result(result, err)
}

func order(r operations.Record) map[string]any {
	status := map[string]string{"待接单": "pending", "待服务": "accepted", "服务中": "active", "已完成": "completed", "已结算": "completed", "已取消": "cancelled", "已拒绝": "cancelled", "申诉中": "completed", "申诉驳回": "completed", "已退款": "refunded"}[r.Status]
	charged := 0
	if status == "completed" {
		charged = r.Amount
	}
	return map[string]any{"id": r.ID, "buyerId": r.Owner, "sellerId": r.SellerID, "service": r.Title, "rate": r.Rate, "maxMinutes": r.MaxMinutes, "status": status, "stage": r.Status, "charged": charged, "createdAt": time.UnixMilli(r.Created).UTC()}
}

func resource(row operations.Record, err error) *web.Response {
	if err != nil {
		return handlers.Result(nil, err)
	}
	switch row.Kind {
	case "order":
		return web.JSON(order(row))
	case "recharge":
		return web.JSON(map[string]any{"id": row.ID, "status": "paid", "priceFen": row.PriceFen, "coins": row.Amount, "simulated": true})
	default:
		return web.JSON(row)
	}
}

func Orders(r *web.Request) *web.Response {
	p, err := r.Query[page]()
	if err != nil {
		return web.Fail(err)
	}
	if p.Limit == 0 {
		p.Limit = 30
	}
	if p.Limit < 1 || p.Limit > 100 {
		return handlers.Result(nil, operations.ErrInvalid)
	}
	rows, err := operations.Orders(r, owner(r), p.Cursor, p.Limit+1)
	result := map[string]any{}
	if len(rows) > p.Limit {
		rows = rows[:p.Limit]
		result["nextCursor"] = rows[p.Limit-1].ID
	}
	items := make([]map[string]any, 0, len(rows))
	for _, row := range rows {
		items = append(items, order(row))
	}
	result["items"] = items
	return handlers.Result(result, err)
}

func Order(r *web.Request) *web.Response {
	return resource(operations.Own(r, owner(r), "order", r.PathValue("id")))
}
func Recharge(r *web.Request) *web.Response {
	return resource(operations.Own(r, owner(r), "recharge", r.PathValue("id")))
}

func StoreCommand(kind string) func(*web.Request) *web.Response {
	return func(r *web.Request) *web.Response {
		input, err := r.Bind[operations.Input]()
		if err != nil {
			return web.Fail(err)
		}
		return resource(operations.Execute(r, owner(r), r.Header.Get("Idempotency-Key"), kind, r.PathValue("id"), input))
	}
}
