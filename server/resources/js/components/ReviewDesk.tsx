import { useEffect, useState } from 'react';
import { ChevronDown, ChevronLeft, ChevronRight, Download, Inbox, RefreshCw, Search, Smartphone } from 'lucide-react';
import { dateTime, exportCSV, num, titles, type LiveSection } from '../data';
import { useAdmin } from '../store';
import { listRecords, reviewRecord } from '../admin-api';
import { Dialog } from './Dialog';
import { Status } from './Records';

const labels: Record<string, string> = {
    apply: '陪伴师入驻',
    skill: '技能认证',
    service: '接单开关',
    withdraw: '钻石提现',
    recharge: '金币充值',
    exchange: '钻石兑换',
    purchase: '权益购买',
    gift: '礼物打赏',
    reward: '任务奖励',
    order: '用户下单',
    income: '陪伴师接单',
    appeal: '账号申诉',
    support: '客服咨询',
    security: '注销申请',
    report: '举报',
    post: '动态',
};
const sections: Record<LiveSection, string[]> = {
    companions: ['apply', 'skill', 'service'],
    wallet: ['recharge', 'withdraw', 'exchange', 'gift', 'purchase', 'reward', 'income'],
    service: ['order', 'income'],
    tickets: ['support', 'appeal', 'report', 'security', 'post'],
};
interface Ticket {
    owner?: string;
    sellerId?: string;
    id: string;
    kind: string;
    title: string;
    detail: string;
    amount: number;
    unit: string;
    status: string;
    created: number;
    note: string;
    operator: string;
    updated: number;
}
function actions(row: Ticket) {
    if (row.kind === 'order' && row.sellerId) {
        if (row.status === '申诉中') return ['申诉驳回', '已退款'];
        if (!/^u[2-5]$/.test(row.sellerId)) return [];
        if (row.status === '待接单') return ['已拒绝', '待服务'];
        if (row.status === '待服务') return ['已拒绝', '服务中'];
        if (row.status === '服务中') return ['已完成'];
        return [];
    }
    if (row.operator) return [];
    if (row.status === '待审核' && ['apply', 'skill', 'withdraw'].includes(row.kind))
        return ['已驳回', row.kind === 'withdraw' ? '已打款' : '已通过'];
    if (row.kind === 'order' && row.status === '申诉中') return ['申诉驳回', '已退款'];
    if (row.status === '待处理') return ['已驳回', '已处理'];
    return [];
}
const verbs: Record<string, string> = {
    已拒绝: '模拟拒单',
    待服务: '模拟接单',
    服务中: '开始服务',
    已完成: '完成服务',
    已驳回: '驳回',
    申诉驳回: '驳回申诉',
    已打款: '模拟打款',
    已退款: '同意退款',
    已通过: '审核通过',
    已处理: '标为已处理',
};
const money = (row: Ticket) => (row.unit ? num(row.amount) + ' ' + row.unit : '—');
const rowsOf = (row: Ticket) => [
    row.id,
    labels[row.kind],
    row.title,
    row.detail,
    money(row),
    dateTime(new Date(row.created)),
    row.status,
    row.operator,
    row.note,
    row.owner ?? '',
    row.sellerId ?? '',
];
export default function ReviewDesk({ section, core }: { section: LiveSection; core: boolean }) {
    const resource = core ? section : 'preview';
    const { audit, notify } = useAdmin();
    const [all, load] = useState<Ticket[]>([]);
    const [failed, fail] = useState(false);
    const [ready, loaded] = useState(false);
    const [refresh, reload] = useState(0);
    const [q, query] = useState('');
    const [kind, filter] = useState('');
    const [pending, onlyPending] = useState(false);
    const [selected, open] = useState<Ticket | null>(null);
    const [note, write] = useState('');
    const [saving, busy] = useState(false);
    const [error, warn] = useState('');
    const [page, go] = useState(1);
    useEffect(() => {
        const controller = new AbortController();
        let polling = false;
        async function read() {
            if (polling) return;
            polling = true;
            try {
                const res = await listRecords(resource, controller.signal);
                if (!res.ok) throw Error();
                const batch = (await res.json()) as { rows: Ticket[] };
                if (!controller.signal.aborted) {
                    load(batch.rows);
                    fail(false);
                }
            } catch {
                if (!controller.signal.aborted) fail(true);
            } finally {
                polling = false;
                if (!controller.signal.aborted) loaded(true);
            }
        }
        void read();
        const timer = setInterval(() => {
            if (!document.hidden) void read();
        }, 4000);
        return () => {
            controller.abort();
            clearInterval(timer);
        };
    }, [refresh, resource]);
    const kinds = sections[section];
    const rows = all.filter((r) => kinds.includes(r.kind));
    const count = rows.filter((r) => actions(r).length).length;
    const results = rows.filter(
        (r) =>
            (!pending || actions(r).length > 0) &&
            (!kind || r.kind === kind) &&
            rowsOf(r).join(' ').toLowerCase().includes(q.toLowerCase().trim()),
    );
    const pages = Math.max(1, Math.ceil(results.length / 8));
    const current = Math.min(page, pages);
    const selectedNow = all.find((r) => r.id === selected?.id) ?? selected;
    function choose(r: Ticket | null) {
        if (!saving) {
            open(r);
            write('');
            warn('');
        }
    }
    async function decide(row: Ticket, status: string) {
        if (saving || !note.trim()) return;
        busy(true);
        warn('');
        try {
            const res = await reviewRecord(resource, row.id, status, note.trim());
            if (!res.ok) {
                warn(res.status === 409 ? '此记录已处理，请核对最新状态。' : '保存失败，请稍后重试。');
                return;
            }
            const changed = (await res.json()) as Ticket;
            load((old) => old.map((v) => (v.id === changed.id ? changed : v)));
            audit(verbs[status], labels[row.kind] + ' · ' + row.id);
            open(null);
            notify('已保存处理结果，App 将自动接收回执');
        } catch {
            warn('服务未连接，未能确认结果，请刷新重试。');
        } finally {
            busy(false);
            reload((v) => v + 1);
        }
    }
    return (
        <>
            <div className="page-heading">
                <h1>{titles[section]}</h1>
                <div className="actions">
                    <button className="btn" title="刷新列表" onClick={() => reload((v) => v + 1)}>
                        <RefreshCw size={15} />
                        刷新
                    </button>
                    <button
                        className="btn primary"
                        disabled={!results.length}
                        onClick={() =>
                            exportCSV(titles[section] + '-联调', [
                                [
                                    '编号',
                                    '类型',
                                    '项目',
                                    '说明',
                                    '数量',
                                    '时间',
                                    '状态',
                                    '处理人',
                                    '意见',
                                    '用户编号',
                                    '服务方编号',
                                ],
                                ...results.map(rowsOf),
                            ])
                        }
                    >
                        <Download size={16} />
                        导出
                    </button>
                </div>
            </div>
            <div className="card live-summary">
                <div>
                    <span>App 提交记录</span>
                    <strong>{rows.length}</strong>
                </div>
                <div>
                    <span>待处理</span>
                    <strong>{count}</strong>
                </div>
                <div>
                    <span>已处理</span>
                    <strong>{rows.filter((r) => r.operator).length}</strong>
                </div>
                <a
                    className="btn"
                    href={core ? '/preview/core/index.html' : '/preview/index.html'}
                    target="_blank"
                    rel="noreferrer"
                >
                    <Smartphone size={16} />
                    打开 App
                </a>
            </div>
            <section className="card records">
                <div className="toolbar live-tools">
                    <label className="field">
                        <Search size={16} />
                        <input
                            placeholder="查找编号、项目或处理意见"
                            value={q}
                            onChange={(e) => {
                                query(e.target.value);
                                go(1);
                            }}
                        />
                    </label>
                    <label className="picker">
                        <select
                            aria-label="业务类型"
                            value={kind}
                            onChange={(e) => {
                                filter(e.target.value);
                                go(1);
                            }}
                        >
                            <option value="">全部类型</option>
                            {kinds.map((k) => (
                                <option key={k} value={k}>
                                    {labels[k]}
                                </option>
                            ))}
                        </select>
                        <ChevronDown size={15} />
                    </label>
                    <label>
                        <input
                            type="checkbox"
                            checked={pending}
                            onChange={(e) => {
                                onlyPending(e.target.checked);
                                go(1);
                            }}
                        />{' '}
                        仅待处理
                    </label>
                </div>
                {failed && (
                    <p role="alert" className="live-error">
                        本地演示服务暂不可用，列表可能不是最新状态。
                    </p>
                )}
                <div className="scroll-table">
                    <table>
                        <thead>
                            <tr>
                                {['项目', '业务类型', '金额 / 单价', '提交时间', '状态', '操作'].map((h) => (
                                    <th key={h}>{h}</th>
                                ))}
                            </tr>
                        </thead>
                        <tbody>
                            {results.slice((current - 1) * 8, current * 8).map((r) => (
                                <tr key={r.id}>
                                    <td>
                                        <button className="row-main" onClick={() => choose(r)}>
                                            <span>
                                                <strong>{r.title}</strong>
                                                <small>
                                                    {r.owner ? r.owner.slice(0, 8) + ' · ' : ''}
                                                    {r.id}
                                                </small>
                                            </span>
                                        </button>
                                    </td>
                                    <td>{labels[r.kind]}</td>
                                    <td>{money(r)}</td>
                                    <td>{dateTime(new Date(r.created))}</td>
                                    <td>
                                        <Status value={r.status} />
                                    </td>
                                    <td>
                                        <button className="text-button" onClick={() => choose(r)}>
                                            {actions(r).length ? '处理' : '详情'}
                                        </button>
                                    </td>
                                </tr>
                            ))}
                        </tbody>
                    </table>
                </div>
                {!results.length && (
                    <div className="empty">
                        <Inbox size={30} />
                        {!ready
                            ? '正在同步…'
                            : rows.length
                              ? '没有符合筛选条件的记录'
                              : '等待 App 操作。打开 App 后，从「我的」提交演示记录。'}
                    </div>
                )}
                <div className="pagination">
                    <span>共 {results.length} 条</span>
                    <button aria-label="上一页" disabled={current === 1} onClick={() => go(current - 1)}>
                        <ChevronLeft size={16} />
                    </button>
                    {current} / {pages}
                    <button aria-label="下一页" disabled={current === pages} onClick={() => go(current + 1)}>
                        <ChevronRight size={16} />
                    </button>
                </div>
            </section>
            <p className="live-help">
                {core ? '已连接 PostgreSQL 联调库，审核结果会持久保存。' : '本地内存预览。'}每 4
                秒刷新。充值、退款和打款均为模拟操作。
            </p>
            {selectedNow && (
                <Dialog title={labels[selectedNow.kind]} close={() => choose(null)}>
                    <div className="dialog-content live-detail">
                        <h3>{selectedNow.title}</h3>
                        <dl>
                            {[
                                '编号',
                                '类型',
                                '项目',
                                '说明',
                                '金额 / 单价',
                                '时间',
                                '状态',
                                '处理人',
                                '处理意见',
                                '用户编号',
                                '服务方编号',
                            ].map(
                                (s, i) =>
                                    i !== 1 &&
                                    i !== 2 &&
                                    rowsOf(selectedNow)[i] && (
                                        <div key={s}>
                                            <dt>{s}</dt>
                                            <dd>{rowsOf(selectedNow)[i]}</dd>
                                        </div>
                                    ),
                            )}
                        </dl>
                        {!!actions(selectedNow).length && (
                            <label className="input-stack">
                                处理意见
                                <textarea
                                    rows={3}
                                    maxLength={160}
                                    value={note}
                                    placeholder="输入原因，App 将显示这条回复"
                                    onChange={(e) => write(e.target.value)}
                                />
                            </label>
                        )}
                        {error && (
                            <p role="alert" className="live-error">
                                {error}
                            </p>
                        )}
                    </div>
                    <footer>
                        <button className="btn" disabled={saving} onClick={() => choose(null)}>
                            关闭
                        </button>
                        {actions(selectedNow).map((s, i) => (
                            <button
                                key={s}
                                disabled={failed || !note.trim() || saving}
                                className={i || actions(selectedNow).length === 1 ? 'btn primary' : 'btn danger'}
                                onClick={() => void decide(selectedNow, s)}
                            >
                                {verbs[s]}
                            </button>
                        ))}
                    </footer>
                </Dialog>
            )}
        </>
    );
}
