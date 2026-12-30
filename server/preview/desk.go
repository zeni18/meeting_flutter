// Package preview keeps the local demo ledger in memory, scoped to one app instance.
package preview

import (
	"errors"
	"regexp"
	"slices"
	"sync"
	"unicode/utf8"
)

type Row struct {
	owner    string
	ID       string `json:"id"`
	Kind     string `json:"kind"`
	Title    string `json:"title"`
	Detail   string `json:"detail"`
	Amount   int    `json:"amount"`
	Unit     string `json:"unit"`
	Status   string `json:"status"`
	Created  int64  `json:"created"`
	Note     string `json:"note"`
	Operator string `json:"operator"`
	Updated  int64  `json:"updated"`
}

var (
	ErrInvalid  = errors.New("invalid preview record")
	ErrConflict = errors.New("record conflicts with an existing entry")
	ErrMissing  = errors.New("unknown preview record")
	ErrFull     = errors.New("preview is full")
)

type Desk struct {
	mu   sync.Mutex
	rows map[string]Row
}

func New() *Desk { return &Desk{rows: make(map[string]Row)} }

var keyPattern = regexp.MustCompile(`^[A-Za-z0-9_-]{1,64}$`)

// Only operator decisions may set a final review status or a review note.
func clientStatus(r Row) bool {
	if r.Operator != "" || r.Note != "" {
		return false
	}
	switch r.Kind {
	case "apply", "skill", "withdraw":
		return r.Status == "待审核"
	case "appeal", "support", "security", "report", "post":
		return r.Status == "待处理"
	case "order", "income":
		return r.Kind == "order" && r.Status == "申诉中" || slices.Contains([]string{"待接单", "待服务", "服务中", "已完成", "已取消", "已拒绝"}, r.Status)
	case "recharge":
		return r.Status == "已到账"
	case "reward":
		return r.Status == "已领取" || r.Status == "已完成"
	case "gift", "exchange", "purchase", "service":
		return r.Status == "已完成"
	}
	return false
}

func valid(r Row) bool {
	return keyPattern.MatchString(r.ID) && clientStatus(r) &&
		len(r.Title) > 0 && utf8.RuneCountInString(r.Title) <= 90 && utf8.RuneCountInString(r.Detail) <= 360 &&
		r.Amount >= 0 && r.Amount <= 100000000 && slices.Contains([]string{"金币", "钻石", ""}, r.Unit) &&
		r.Created > 0 && r.Created < 10000000000000 && r.Updated >= r.Created && r.Updated < 10000000000000
}

func (d *Desk) Submit(owner string, rows []Row) error {
	if owner == "" || len(rows) == 0 || len(rows) > 500 {
		return ErrInvalid
	}
	d.mu.Lock()
	defer d.mu.Unlock()
	// Validate the whole batch before publishing any of its records.
	additions := 0
	seen := make(map[string]bool, len(rows))
	for _, item := range rows {
		if !valid(item) || seen[item.ID] {
			return ErrInvalid
		}
		seen[item.ID] = true
		old, exists := d.rows[item.ID]
		if !exists {
			additions++
			continue
		}
		if old.owner != owner || old.Kind != item.Kind || old.Amount != item.Amount || old.Unit != item.Unit || old.Created != item.Created {
			return ErrConflict
		}
	}
	if len(d.rows)+additions > 5000 {
		return ErrFull
	}
	for _, item := range rows {
		old, exists := d.rows[item.ID]
		if exists && (old.Operator != "" || old.Updated >= item.Updated) {
			continue
		}
		item.owner = owner
		d.rows[item.ID] = item
	}
	return nil
}

func (d *Desk) ForDevice(owner string) []Row {
	return d.list(func(item Row) bool { return owner != "" && item.owner == owner })
}

func (d *Desk) ForReview() []Row {
	return d.list(func(Row) bool { return true })
}

func (d *Desk) list(include func(Row) bool) []Row {
	d.mu.Lock()
	rows := make([]Row, 0)
	for _, item := range d.rows {
		if include(item) {
			rows = append(rows, item)
		}
	}
	d.mu.Unlock()
	slices.SortFunc(rows, func(a, b Row) int {
		if a.Created > b.Created {
			return -1
		}
		if a.Created < b.Created {
			return 1
		}
		return 0
	})
	return rows
}

func allowed(row Row, status string) bool {
	if row.Operator != "" {
		return false
	}
	switch row.Kind {
	case "apply", "skill":
		return row.Status == "待审核" && (status == "已通过" || status == "已驳回")
	case "withdraw":
		return row.Status == "待审核" && (status == "已打款" || status == "已驳回")
	case "order":
		return row.Status == "申诉中" && (status == "已退款" || status == "申诉驳回")
	case "appeal", "support", "security", "report", "post":
		return row.Status == "待处理" && (status == "已处理" || status == "已驳回")
	}
	return false
}

func (d *Desk) Decide(id, status, note, operator string, now int64) (Row, error) {
	d.mu.Lock()
	defer d.mu.Unlock()
	row, ok := d.rows[id]
	if !ok {
		return Row{}, ErrMissing
	}
	if operator == "" || !allowed(row, status) {
		return Row{}, ErrConflict
	}
	row.Status = status
	row.Note = note
	row.Operator = operator
	row.Updated = max(now, row.Updated+1)
	d.rows[id] = row
	return row, nil
}
