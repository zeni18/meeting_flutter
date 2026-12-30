package operations

import (
	"context"
	"fmt"
	"slices"
	"time"

	"go.laravel.com/date"
	"go.laravel.com/db"
)

func purchase(ctx context.Context, r *Record, in Input) (change, error) {
	if in.Category == "开通会员" {
		price, ok := map[int]int{1: 1200, 3: 2560, 12: 8360}[in.Months]
		if !ok || !slices.Contains([]string{"钻石", "支付宝", "微信"}, in.Provider) {
			return change{}, ErrInvalid
		}
		now := date.Now(ctx).UnixMilli()
		expiry := now + int64(in.Months*30)*dayMS
		if _, err := db.SelectOne[string](ctx, "update ops_accounts set vip_until=? where id=? and vip_until<=? returning id", expiry, r.Owner, now); err != nil {
			if db.IsNotFound(err) {
				return change{}, ErrConflict
			}
			return change{}, err
		}
		r.Title, r.Detail = "开通会员", fmt.Sprintf("%d个月 · %s模拟支付", in.Months, in.Provider)
		if in.Provider == "钻石" {
			r.Amount, r.Unit = price, "钻石"
			return change{diamonds: -price}, nil
		}
		return change{}, nil
	}
	price, ok := map[string]int{"星光头像框": 60, "玫瑰气泡": 120, "云朵座驾": 240}[in.Category]
	if !ok {
		return change{}, ErrInvalid
	}
	owned, err := db.SelectOne[bool](ctx, "select exists(select 1 from ops_records where kind='purchase' and title=? and owner=?)", in.Category, r.Owner)
	if err != nil {
		return change{}, err
	}
	if owned {
		return change{}, ErrConflict
	}
	r.Title, r.Detail, r.Amount, r.Unit = in.Category, "装扮商城", price, "金币"
	return change{coins: -price}, nil
}

const dayMS = int64(24 * time.Hour / time.Millisecond)
const utc8 = int64(8 * time.Hour / time.Millisecond)

func reward(ctx context.Context, r *Record, in Input) (change, error) {
	r.Title, r.Detail, r.Status = in.Category, "任务中心", "已领取"
	now := date.Now(ctx).UnixMilli()
	today := (now+utc8)/dayMS*dayMS - utc8
	switch in.Category {
	case "模拟好友加入":
		r.Detail = "仅模拟邀请 · 增加 10 积分"
		_, err := db.Exec(ctx, "update ops_accounts set invites=invites+1,invite_points=invite_points+10 where id=?", r.Owner)
		return change{}, err
	case "邀请积分兑换":
		_, err := db.SelectOne[string](ctx, "update ops_accounts set invite_points=invite_points-10 where id=? and invite_points>=10 returning id", r.Owner)
		if db.IsNotFound(err) {
			return change{}, ErrFunds
		}
		r.Amount, r.Unit, r.Detail = 5, "金币", "邀请好友"
		return change{coins: r.Amount}, err
	}
	claimed, err := db.SelectOne[bool](ctx, `select exists(select 1 from ops_records where kind='reward' and owner=? and title=? and created>=?)`, r.Owner, r.Title, today)
	if err != nil {
		return change{}, err
	}
	if claimed {
		return change{}, ErrConflict
	}
	switch in.Category {
	case "每日签到":
		days, err := db.Select[int64](ctx, "select created from ops_records where owner=? and kind='reward' and title='每日签到' order by seq desc", r.Owner)
		if err != nil {
			return change{}, err
		}
		streak := 0
		for _, t := range days {
			if t < today-int64(streak+1)*dayMS {
				break
			}
			streak++
		}
		n := streak%30 + 1
		switch {
		case n == 18 || n == 30:
			days := 3
			if n == 30 {
				days = 7
			}
			r.Detail = fmt.Sprintf("会员 %d 天", days)
			_, err = db.Exec(ctx, "update ops_accounts set vip_until=greatest(vip_until,?)+? where id=?", now, int64(days)*dayMS, r.Owner)
			if err != nil {
				return change{}, err
			}
		case n == 21:
			r.Detail = "签到礼包"
		case n == 25:
			r.Detail = "限定座驾"
		case n >= 26:
			r.Amount = 8
		case n >= 23:
			r.Amount = 7
		case n >= 19:
			r.Amount = 6
		case n >= 16:
			r.Amount = 5
		default:
			r.Amount = 2
		}
	case "发布1条动态", "匹配1次语音通话(满1分钟)":
		kind := "post"
		if in.Category != "发布1条动态" {
			kind = "order"
		}
		ok, err := db.SelectOne[bool](ctx, `select exists(select 1 from ops_records where owner=? and created>=? and kind=? and
            ((kind='order' and status in ('已完成','已结算','申诉驳回') and detail like '%/分钟%') or (kind='post' and status<>'已驳回')))`, r.Owner, today, kind)
		if err != nil {
			return change{}, err
		}
		if !ok {
			return change{}, ErrConflict
		}
		r.Amount = 2
	case "心动6个女生":
		// Discovery still uses the local six-profile fixture. No message content is synced.
		ids := slices.Clone(in.ProfileIDs)
		slices.Sort(ids)
		if !slices.Equal(ids, []string{"u1", "u2", "u3", "u4", "u5", "u6"}) {
			return change{}, ErrInvalid
		}
		r.Amount = 6
	default:
		return change{}, ErrInvalid
	}
	if r.Amount > 0 {
		r.Unit = "金币"
	}
	return change{coins: r.Amount}, nil
}
