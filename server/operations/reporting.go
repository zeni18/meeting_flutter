package operations

import (
	"context"
	"go.laravel.com/db"
	"time"
)

type Summary struct {
	Accounts     int `json:"accounts"`
	Accepting    int `json:"accepting"`
	Applications int `json:"applications"`
	Withdrawals  int `json:"withdrawals"`
	Orders       int `json:"orders"`
	Disputes     int `json:"disputes"`
	Tickets      int `json:"tickets"`
	Recharged    int `json:"recharged"`
}

func Overview(ctx context.Context) (Summary, error) {
	return db.SelectOne[Summary](ctx, `select
        (select count(*) from ops_accounts) as accounts,
        (select count(*) from ops_accounts where accepting) as accepting,
        count(*) filter(where kind in ('apply','skill') and status='待审核') as applications,
        count(*) filter(where kind='withdraw' and status='待审核') as withdrawals,
        count(*) filter(where kind='order' and status in ('待接单','待服务','服务中','已完成')) as orders,
        count(*) filter(where kind='order' and status='申诉中') as disputes,
        count(*) filter(where status='待处理') as tickets,
        coalesce(sum(amount) filter(where kind='recharge' and status='已到账'),0) as recharged
        from ops_records`)
}

type Event struct {
	ID        int64     `json:"id"`
	RecordID  string    `json:"recordId"`
	Title     string    `json:"title"`
	Actor     string    `json:"actor"`
	Previous  string    `json:"previous"`
	Status    string    `json:"status"`
	Note      string    `json:"note"`
	CreatedAt time.Time `json:"createdAt"`
}

func History(ctx context.Context, recordID string, before int64) ([]Event, error) {
	return db.Select[Event](ctx, `select e.*,r.title from ops_events e join ops_records r on r.id=e.record_id
        where (?='' or e.record_id=?) and e.id<? order by e.id desc limit 51`, recordID, recordID, before)
}
