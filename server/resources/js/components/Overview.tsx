import { Link } from '@inertiajs/react';
import { useState } from 'react';
import { CalendarDays, ChevronDown, ChevronRight, Download, ShieldCheck } from 'lucide-react';
import { analytics, type Period } from '../analytics';
import { exportCSV, num, money, salesTypes, dateLabel } from '../data';
import { useAdmin } from '../store';
import { Metrics, Trend, Revenue } from './Charts';
import { Cover, EntryIcon } from './Art';

function TopRooms() {
    const { data, show } = useAdmin();
    const rooms = data.rooms
        .filter((room) => room.status === '直播中')
        .sort((a, b) => b.audience - a.audience)
        .slice(0, 5);
    return (
        <section className="card top-rooms">
            <div className="panel-title">
                <h2>热门语音房</h2>
                <Link href="/admin/rooms" className="more">
                    查看全部
                    <ChevronRight size={15} />
                </Link>
            </div>
            <table>
                <thead>
                    <tr>
                        <th>排名</th>
                        <th>房间名称</th>
                        <th>房主</th>
                        <th>在线人数</th>
                        <th>今日流水（元）</th>
                    </tr>
                </thead>
                <tbody>
                    {rooms.map((room, i) => (
                        <tr key={room.id} onClick={() => show(room)}>
                            <td>
                                <span className={'rank rank-' + i}>{i + 1}</span>
                            </td>
                            <td>
                                <button className="row-main">
                                    <Cover n={room.cover} size={34} />
                                    {room.name}
                                </button>
                            </td>
                            <td>{data.users.find((u) => u.id === room.host)?.name}</td>
                            <td>{num(room.audience)}</td>
                            <td>{money(room.income)}</td>
                        </tr>
                    ))}
                </tbody>
            </table>
            {!rooms.length && <div className="empty">暂无开播房间</div>}
        </section>
    );
}

function PendingReports() {
    const { data, show } = useAdmin();
    const pending = data.reports.filter((r) => r.status === '待处理');
    return (
        <section className="card pending">
            <div className="panel-title">
                <h2>待处理举报</h2>
                <Link href="/admin/reports?status=待处理" className="more">
                    查看全部
                    <ChevronRight size={15} />
                </Link>
            </div>
            {pending.slice(0, 5).map((report) => (
                <button className="report-line" key={report.id} onClick={() => show(report)}>
                    <EntryIcon entry={report} data={data} size={36} />
                    <span>
                        <strong>{report.name}</strong>
                        <small>
                            {report.reason} · {report.time.slice(5)}
                        </small>
                    </span>
                    <span className="resolve">
                        处理
                        <ChevronRight size={14} />
                    </span>
                </button>
            ))}
            {!pending.length && (
                <div className="empty">
                    <ShieldCheck />
                    所有举报已处理
                </div>
            )}
        </section>
    );
}

export default function Overview() {
    const [days, change] = useState<Period>(7);
    const { notify } = useAdmin();
    const now = new Date();
    const summary = analytics(days, now);
    function download() {
        const { metrics, points, values } = summary;
        exportCSV('Meeting-近' + days + '天-' + dateLabel(now).replace('/', '-'), [
            ['统计范围', points[0].day + ' ~ ' + points[points.length - 1].day, '演示数据'],
            ['指标', '汇总', '较上期'],
            ...metrics.map((m) => [m.label, m.value, m.rise + '%']),
            [],
            ['日期', '活跃用户', '新增用户'],
            ...points.map((p) => [p.day, p.active, p.added]),
            [],
            ['业务类型', '流水（元）'],
            ...salesTypes.map((s, i) => [s, values[i]]),
        ]);
        notify('已导出近' + days + '天的概览报表');
    }
    return (
        <>
            <div className="page-heading">
                <h1>数据概览</h1>
                <div className="actions">
                    <label className="picker">
                        <CalendarDays size={16} />
                        <select
                            aria-label="统计时间"
                            value={days}
                            onChange={(e) => change(Number(e.target.value) as Period)}
                        >
                            {[7, 14, 30].map((n) => (
                                <option key={n} value={n}>
                                    近 {n} 天
                                </option>
                            ))}
                        </select>
                        <ChevronDown size={14} />
                    </label>
                    <button className="btn primary" onClick={download}>
                        <Download size={16} />
                        导出报表
                    </button>
                </div>
            </div>
            <Metrics metrics={summary.metrics} />
            <div className="dashboard">
                <Trend points={summary.points} key={days} />
                <Revenue summary={summary} />
                <TopRooms />
                <PendingReports />
            </div>
        </>
    );
}
