package migrations

import (
	"context"
	"go.laravel.com/db"
)

func addBenefits(ctx context.Context) error {
	_, err := db.Exec(ctx, `alter table ops_accounts
        add column vip_until bigint not null default 0,
        add column invites integer not null default 0,
        add column invite_points integer not null default 0 check(invite_points>=0)`)
	return err
}
