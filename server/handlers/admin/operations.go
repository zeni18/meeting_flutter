package admin

import (
	"app/handlers"
	"app/operations"
	"math"

	"go.laravel.com/web"
)

func Overview(r *web.Request) *web.Response {
	return handlers.Result(operations.Overview(r))
}

type HistoryQuery struct {
	RecordID string `json:"recordId"`
	Before   int64  `json:"before"`
}

func Events(r *web.Request) *web.Response {
	q, err := r.Query[HistoryQuery]()
	if err != nil {
		return web.Fail(err)
	}
	if q.Before == 0 {
		q.Before = math.MaxInt64
	}
	if q.Before < 1 || len(q.RecordID) > 64 {
		return handlers.Result(nil, operations.ErrInvalid)
	}
	rows, err := operations.History(r, q.RecordID, q.Before)
	result := map[string]any{}
	if len(rows) > 50 {
		rows = rows[:50]
		result["next"] = rows[49].ID
	}
	result["items"] = rows
	return handlers.Result(result, err)
}

func Inbox(r *web.Request) *web.Response {
	rows, err := operations.Inbox(r, r.PathValue("section"))
	return handlers.Result(map[string]any{"rows": rows}, err)
}

func StoreReview(r *web.Request) *web.Response {
	input, err := r.Validate[Decision]()
	if err != nil {
		return web.Fail(err)
	}
	actor := r.Session().ValueOr(operatorSession, "")
	return handlers.Result(operations.Review(r, r.PathValue("section"), r.PathValue("id"), input.Status, input.Note, actor))
}
