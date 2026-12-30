package operations

import (
	"context"
	"fmt"
	"slices"
	"strings"
	"time"

	"go.laravel.com/date"
	"go.laravel.com/db"
)

// No client-supplied owner, order price, balance, review status or reviewer.
type Input struct {
	Months           int      `json:"months"`
	ProfileIDs       []string `json:"profileIds"`
	Agreed           bool     `json:"agreed"`
	PhoneVerified    bool     `json:"phoneVerified"`
	IdentityVerified bool     `json:"identityVerified"`
	VoiceVerified    bool     `json:"voiceVerified"`
	Service          string   `json:"service"`
	Intro            string   `json:"intro"`
	Rate             int      `json:"rate"`
	Enabled          *bool    `json:"enabled"`
	SellerID         string   `json:"sellerId"`
	MaxMinutes       int      `json:"maxMinutes"`
	Action           string   `json:"action"`
	Reason           string   `json:"reason"`
	Diamonds         int      `json:"diamonds"`
	Provider         string   `json:"provider"`
	PackageID        string   `json:"packageId"`
	Category         string   `json:"category"`
	Content          string   `json:"content"`
	Gift             string   `json:"gift"`
	Count            int      `json:"count"`
	People           int      `json:"people"`
	Target           string   `json:"target"`
}

type Package struct {
	ID       string `json:"id"`
	PriceFen int    `json:"priceFen"`
	Coins    int    `json:"coins"`
	Bonus    int    `json:"bonus"`
}

var Packages = []Package{
	{"c12", 1200, 216, 18}, {"c68", 6800, 1230, 98}, {"c128", 12800, 2318, 168},
	{"c288", 28800, 5218, 356}, {"c518", 51800, 9398, 666}, {"c998", 99800, 18126, 1088},
	{"c2888", 288800, 52518, 2890}, {"c4998", 499800, 90968, 5288},
}

var giftPrices = map[string]int{
	"圣诞福袋": 52, "麋鹿花环": 66, "温暖小熊": 520, "星愿圣诞树": 99, "糖彩同欢": 199, "平安喵": 520, "圣诞玫瑰塔": 999, "鹿铃圣诞": 1999,
	"玫瑰": 9, "水晶之心": 88, "皇冠": 188, "紫色花束": 66, "小黄鸭": 6, "钻石": 520, "生日蛋糕": 188, "流星": 66,
}

type change struct{ coins, reserved, diamonds, frozen int }

func post(ctx context.Context, r Record, account, kind string, d change) error {
	if d == (change{}) {
		return nil
	}
	w, err := db.SelectOne[Wallet](ctx, `update ops_accounts set coins=coins+?,reserved=reserved+?,diamonds=diamonds+?,frozen=frozen+?
        where id=? and coins>=? and reserved>=? and diamonds>=? and frozen>=? returning *,coins+reserved as balance`,
		d.coins, d.reserved, d.diamonds, d.frozen, account, -d.coins, -d.reserved, -d.diamonds, -d.frozen)
	if db.IsNotFound(err) {
		return ErrFunds
	}
	if err != nil {
		return err
	}
	_, err = db.Exec(ctx, `insert into ops_wallet_entries(owner,resource_id,kind,delta,reserved_delta,diamonds_delta,frozen_delta,
        balance_after,reserved_after,diamonds_after,frozen_after) values(?,?,?,?,?,?,?,?,?,?,?)`,
		account, r.ID, kind, d.coins, d.reserved, d.diamonds, d.frozen, w.Coins, w.Reserved, w.Diamonds, w.Frozen)
	return err
}

func latest(ctx context.Context, owner, kind string) (Record, error) {
	r, err := db.SelectOne[Record](ctx, "select * from ops_records where owner=? and kind=? order by seq desc limit 1", owner, kind)
	if db.IsNotFound(err) {
		return Record{}, nil
	}
	return r, err
}

func create(ctx context.Context, r *Record, in Input) error {
	r.Status = "已完成"
	var d change
	switch r.Kind {
	case "purchase", "reward":
		var err error
		if r.Kind == "purchase" {
			d, err = purchase(ctx, r, in)
		} else {
			d, err = reward(ctx, r, in)
		}
		if err != nil {
			return err
		}
	case "apply":
		// Verification providers are still simulated locally. Never collect identity documents.
		if !in.Agreed || !in.PhoneVerified || !in.IdentityVerified || !in.VoiceVerified {
			return ErrInvalid
		}
		prior, err := latest(ctx, r.Owner, "apply")
		if err != nil {
			return err
		}
		if prior.ID != "" && (prior.Status != "已驳回" || date.Now(ctx).UnixMilli()-prior.Updated < (15*24*time.Hour).Milliseconds()) {
			return ErrConflict
		}
		r.Title, r.Detail, r.Status = "陪伴师入驻", "手机、实名、声音鉴定均已完成（本地模拟）", "待审核"
	case "skill":
		if !in.Agreed || !in.VoiceVerified || !valid(in.Intro, 400) || in.Rate < 1 || in.Rate > 9999 ||
			!slices.Contains([]string{"语音聊天", "全能点唱", "私密树洞", "情感疗愈", "睡前晚安", "王者荣耀", "和平精英", "金铲铲之战", "LOL手游"}, in.Service) {
			return ErrInvalid
		}
		a, err := latest(ctx, r.Owner, "apply")
		if err != nil {
			return err
		}
		if a.Status != "已通过" {
			return ErrConflict
		}
		skill, err := latest(ctx, r.Owner, "skill")
		if err != nil {
			return err
		}
		if skill.Status == "待审核" {
			return ErrConflict
		}
		r.Title, r.Detail, r.Status, r.Amount, r.Unit = in.Service, strings.TrimSpace(in.Intro), "待审核", in.Rate, "金币"
	case "service":
		if in.Enabled == nil {
			return ErrInvalid
		}
		skill, err := db.SelectOne[Record](ctx, "select * from ops_records where owner=? and kind='skill' and status='已通过' order by seq desc limit 1", r.Owner)
		if db.IsNotFound(err) {
			return ErrConflict
		}
		if err != nil {
			return err
		}
		res, err := db.Exec(ctx, "update ops_accounts set accepting=? where id=? and accepting<>?", *in.Enabled, r.Owner, *in.Enabled)
		if err != nil {
			return err
		}
		affected, err := res.RowsAffected()
		if err != nil {
			return err
		}
		if affected == 0 {
			return ErrConflict
		}
		r.Title, r.Detail = "停止接单", skill.Title
		if *in.Enabled {
			r.Title = "开启接单"
		}
	case "ticket":
		title, ok := map[string]string{"support": "客服咨询", "appeal": "账号申诉", "security": "注销账号", "post": "发布动态", "report": "举报"}[in.Category]
		if !ok || !valid(in.Content, 500) {
			return ErrInvalid
		}
		r.Title, r.Kind, r.Detail, r.Status = title, in.Category, strings.TrimSpace(in.Content), "待处理"
	case "order":
		if err := quote(ctx, r, in); err != nil {
			return err
		}
		d = change{coins: -r.Amount, reserved: r.Amount}
	case "withdraw":
		if !in.IdentityVerified || in.Diamonds < 100 || in.Diamonds > 10000000 || !slices.Contains([]string{"支付宝", "银行卡"}, in.Provider) {
			return ErrInvalid
		}
		r.Title, r.Detail, r.Status, r.Amount, r.Unit = "提现至"+in.Provider, "本人演示账户 · 不涉及真实收款", "待审核", in.Diamonds, "钻石"
		d = change{diamonds: -r.Amount, frozen: r.Amount}
	case "exchange":
		if in.Diamonds < 10 || in.Diamonds > 10000000 || in.Diamonds%10 != 0 {
			return ErrInvalid
		}
		d = change{diamonds: -in.Diamonds, coins: in.Diamonds * 9 / 10}
		r.Title, r.Detail, r.Amount, r.Unit = "钻石兑换金币", fmt.Sprintf("到账 %d 金币", d.coins), in.Diamonds, "钻石"
	case "recharge":
		i := slices.IndexFunc(Packages, func(p Package) bool { return p.ID == in.PackageID })
		if i < 0 || !slices.Contains([]string{"支付宝", "微信", "抖音"}, in.Provider) {
			return ErrInvalid
		}
		p := Packages[i]
		r.Title = fmt.Sprintf("%s模拟充值 ¥%d", in.Provider, p.PriceFen/100)
		r.Detail = fmt.Sprintf("基础 %d 金币 · 赠送 %d 金币", p.Coins-p.Bonus, p.Bonus)
		r.Status, r.Amount, r.Unit, r.PriceFen = "已到账", p.Coins, "金币", p.PriceFen
		d = change{coins: r.Amount}
	case "gift":
		price, ok := giftPrices[in.Gift]
		if !ok || in.Count < 1 || in.Count > 9999 || in.People < 1 || in.People > 50 || !valid(in.Target, 100) {
			return ErrInvalid
		}
		r.Title, r.Detail, r.Amount, r.Unit = fmt.Sprintf("%s ×%d", in.Gift, in.Count), in.Target, price*in.Count*in.People, "金币"
		d = change{coins: -r.Amount}
	default:
		return ErrInvalid
	}
	if err := insert(ctx, r); err != nil {
		return err
	}
	return post(ctx, *r, r.Owner, r.Kind, d)
}
