import { Link } from '@inertiajs/react';
import { useEffect, useState } from 'react';
import { RefreshCw } from 'lucide-react';
import { dateTime, num, titles } from '../data';
import { operationsReport } from '../admin-api';
import { Status } from './Records';

type Summary = Record<string, number>;
type Event = {
    id: number;
    recordId: string;
    actor: string;
    title: string;
    status: string;
    previous: string;
    note: string;
    createdAt: string;
};

const metrics = [
    ['accounts', '联调账户', 'users'],
    ['accepting', '接单中', 'companions'],
    ['orders', '服务中及待结算订单', 'service'],
    ['recharged', '累计充值金币', 'wallet'],
    ['applications', '待审入驻与技能', 'companions'],
    ['withdrawals', '待审提现', 'wallet'],
    ['disputes', '订单申诉', 'service'],
    ['tickets', '待处理工单与动态', 'tickets'],
];

export default function OperationsReport({ section }: { section: 'overview' | 'logs' }) {
    const overview = section === 'overview';
    const [summary, setSummary] = useState<Summary>();
    const [items, setItems] = useState<Event[]>([]);
    const [recordId, showRecord] = useState('');
    const [before, cursors] = useState<number[]>([]);
    const [next, more] = useState<number>();
    const [refresh, reload] = useState(0);
    const [failed, fail] = useState(false);
    const [loading, busy] = useState(true);
    useEffect(() => {
        const controller = new AbortController();
        let active = false;
        async function update() {
            if (active) return;
            active = true;
            try {
                const { summary, events } = await operationsReport(
                    controller.signal,
                    overview,
                    recordId,
                    before.at(-1),
                );
                if (!controller.signal.aborted) {
                    setSummary(summary);
                    setItems(events.items);
                    more(events.next);
                    fail(false);
                }
            } catch {
                if (!controller.signal.aborted) fail(true);
            } finally {
                active = false;
                if (!controller.signal.aborted) busy(false);
            }
        }
        void update();
        const timer = setInterval(() => {
            if (!document.hidden && !before.length) void update();
        }, 5000);
        return () => {
            controller.abort();
            clearInterval(timer);
        };
    }, [overview, recordId, before, refresh]);
    function select(id: string) {
        showRecord(id);
        cursors([]);
        busy(true);
    }
    return (
        <>
            <div className="page-heading">
                <h1>{titles[section]}</h1>
                <div className="actions">
                    <button className="btn" onClick={() => reload((n) => n + 1)}>
                        <RefreshCw size={15} />
                        刷新
                    </button>
                    {overview && (
                        <Link className="btn primary" href="/admin/companions">
                            进入审核
                        </Link>
                    )}
                </div>
            </div>
            {failed && (
                <p className="live-error" role="alert">
                    读取联调库失败，请检查服务和数据库连接。
                </p>
            )}
            {summary &&
                [metrics.slice(0, 4), metrics.slice(4)].map((group) => (
                    <div className="card live-summary" key={group[0][0]}>
                        {group.map(([key, label, path]) => (
                            <div key={key}>
                                <span>{label}</span>
                                <strong>
                                    {key === 'accounts' ? (
                                        num(summary[key])
                                    ) : (
                                        <Link href={'/admin/' + path}>{num(summary[key])}</Link>
                                    )}
                                </strong>
                            </div>
                        ))}
                    </div>
                ))}
            <section className="card records">
                <div className="toolbar live-tools">
                    <strong>{recordId ? '业务单 ' + recordId : '最近业务变更'}</strong>
                    {recordId ? (
                        <button className="text-button" onClick={() => select('')}>
                            全部记录
                        </button>
                    ) : (
                        overview && (
                            <Link className="text-button" href="/admin/logs">
                                查看全部
                            </Link>
                        )
                    )}
                </div>
                <div className="scroll-table">
                    <table>
                        <thead>
                            <tr>
                                {['项目 / 单号', '操作方', '操作前', '处理结果', '意见', '时间'].map((s) => (
                                    <th key={s}>{s}</th>
                                ))}
                            </tr>
                        </thead>
                        <tbody>
                            {!loading &&
                                items.slice(0, overview ? 8 : 50).map((item) => (
                                    <tr key={item.id}>
                                        <td>
                                            <button className="row-main" onClick={() => select(item.recordId)}>
                                                <span>
                                                    <strong>{item.title}</strong>
                                                    <small>{item.recordId}</small>
                                                </span>
                                            </button>
                                        </td>
                                        <td title={item.actor}>
                                            {item.actor === 'reviewer' ? '后台审核' : item.actor.slice(0, 8)}
                                        </td>
                                        <td>{item.previous || '新建'}</td>
                                        <td>
                                            <Status value={item.status} />
                                        </td>
                                        <td>{item.note || '—'}</td>
                                        <td>{dateTime(new Date(item.createdAt))}</td>
                                    </tr>
                                ))}
                        </tbody>
                    </table>
                </div>
                {(loading || !items.length) && <div className="empty">{loading ? '正在同步…' : '暂无业务变更'}</div>}
                {!overview && (
                    <div className="pagination">
                        <button
                            disabled={loading || !before.length}
                            onClick={() => {
                                busy(true);
                                cursors(before.slice(0, -1));
                            }}
                        >
                            上一页
                        </button>
                        {before.length + 1}
                        <button
                            disabled={loading || !next}
                            onClick={() => {
                                if (next) {
                                    busy(true);
                                    cursors([...before, next]);
                                }
                            }}
                        >
                            下一页
                        </button>
                    </div>
                )}
            </section>
            <p className="live-help">数据来自本机联调库。点击单号查看变更过程。充值、提现和分成均为模拟记账。</p>
        </>
    );
}
