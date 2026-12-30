package migrations

import (
	"context"

	"go.laravel.com/db"
)

// The local integration uses a separate namespace from the production schema design.
func createOperations(ctx context.Context) error {
	for _, sql := range []string{
		`create table ops_accounts (
            id text primary key,
            coins bigint not null default 2026 check (coins >= 0),
            reserved bigint not null default 0 check (reserved >= 0),
            diamonds bigint not null default 1500 check (diamonds >= 0),
            frozen bigint not null default 0 check (frozen >= 0),
            accepting boolean not null default false
        )`,
		`create table ops_records (
            seq bigserial unique, id text primary key,
            owner text not null references ops_accounts(id),
            kind text not null, title text not null, detail text not null,
            status text not null, amount bigint not null check(amount >= 0), unit text not null,
            seller_id text not null default '', rate int not null default 0, max_minutes int not null default 0,
            price_fen int not null default 0, created bigint not null, updated bigint not null,
            operator text not null default '', note text not null default ''
        )`,
		`create index ops_records_owner on ops_records(owner, kind, seq desc)`,
		`create index ops_records_seller on ops_records(seller_id, seq desc) where kind = 'order'`,
		`create index ops_records_inbox on ops_records(kind, seq desc)`,
		`create table ops_wallet_entries (
            id bigserial primary key, owner text not null references ops_accounts(id),
            resource_id text not null references ops_records(id), kind text not null,
            delta bigint not null, reserved_delta bigint not null, diamonds_delta bigint not null, frozen_delta bigint not null,
            balance_after bigint not null, reserved_after bigint not null,
            diamonds_after bigint not null, frozen_after bigint not null, created_at timestamptz not null default now()
        )`,
		`create index ops_wallet_entries_owner on ops_wallet_entries(owner, id desc)`,
		`create table ops_events (
            id bigserial primary key, record_id text not null references ops_records(id),
            actor text not null, previous text not null, status text not null, note text not null,
            created_at timestamptz not null default now()
        )`,
		`create index ops_events_record on ops_events(record_id, id)`,
		`create table ops_request_keys (
            owner text not null references ops_accounts(id), request_key text not null,
            fingerprint text not null, result text not null, primary key (owner,request_key)
        )`,
	} {
		if _, err := db.Exec(ctx, sql); err != nil {
			return err
		}
	}
	return nil
}
