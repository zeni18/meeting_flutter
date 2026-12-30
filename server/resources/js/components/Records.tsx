import { useState } from 'react';
import { usePage } from '@inertiajs/react';
import { ChevronDown, ChevronLeft, ChevronRight, Download, Plus, Search, SearchX, X } from 'lucide-react';
import { type Entry, type ListSection, type Data, num, money, exportCSV, titles } from '../data';
import { useAdmin } from '../store';
import { EntryIcon } from './Art';

const settings: Record<ListSection, { headers: string[]; states: string[]; placeholder: string }> = {
    users: {
        headers: ['用户', '角色', '城市', '注册时间', '账号状态'],
        states: ['正常', '已停用'],
        placeholder: '搜索昵称、用户 ID 或城市',
    },
    rooms: {
        headers: ['语音房', '房主', '房间类型', '在线人数', '今日流水', '状态'],
        states: ['直播中', '已关闭'],
        placeholder: '搜索房间名称、房主或 ID',
    },
    posts: {
        headers: ['动态内容', '发布者', '点赞数', '发布时间', '状态'],
        states: ['待审核', '已发布', '已下架'],
        placeholder: '搜索内容、发布者或 ID',
    },
    reports: {
        headers: ['被举报用户', '举报人', '原因', '举报时间', '处理状态'],
        states: ['待处理', '已处理', '已忽略'],
        placeholder: '搜索用户、原因或举报编号',
    },
    gifts: {
        headers: ['礼物', '分类', '单价（金币）', '更新时间', '状态'],
        states: ['已上架', '已下架'],
        placeholder: '搜索礼物、分类或 ID',
    },
    orders: {
        headers: ['订单', '付款用户', '订单类型', '实付金额', '下单时间', '订单状态'],
        states: ['已完成', '待支付', '已退款'],
        placeholder: '搜索订单号、商品或用户',
    },
    logs: {
        headers: ['操作', '操作对象', '操作人', '操作时间', '结果'],
        states: [],
        placeholder: '搜索操作、对象或操作人',
    },
};
export function fields(row: Entry, data: Data): string[] {
    const user = (id: string) => data.users.find((u) => u.id === id)?.name ?? '—';
    switch (row.kind) {
        case 'users':
            return [row.role, row.city, row.time];
        case 'rooms':
            return [user(row.host), row.category, num(row.status === '已关闭' ? 0 : row.audience), money(row.income)];
        case 'posts':
            return [user(row.author), num(row.likes), row.time];
        case 'reports':
            return [user(row.reporter), row.reason, row.time];
        case 'gifts':
            return [row.category, num(row.price), row.time];
        case 'orders':
            return [user(row.buyer), row.category, money(row.status === '待支付' ? 0 : row.amount), row.time];
        case 'logs':
            return [row.target, row.operator, row.time];
    }
}
export function Status({ value }: { value: string }) {
    const variant = ['待审核', '待处理', '待支付', '待接单', '待服务', '申诉中'].includes(value)
        ? 'waiting'
        : ['已下架', '已关闭', '已忽略', '已退款', '已停用', '已驳回', '申诉驳回', '已取消', '已拒绝'].includes(value)
          ? 'off'
          : 'good';
    return <span className={'status ' + variant}>{value}</span>;
}
const pageSize = 8;

export default function Records({ section }: { section: ListSection }) {
    const { data, show, notify } = useAdmin();
    const { headers, placeholder, states } = settings[section];
    const { url } = usePage();
    const [query, search] = useState('');
    const [status, choose] = useState(() => {
        const value = new URLSearchParams(url.split('?')[1]).get('status') ?? '';
        return states.includes(value) ? value : '';
    });
    const [current, go] = useState(1);
    const entries: Entry[] = data[section];
    const results = entries.filter(
        (row) =>
            (!status || row.status === status) &&
            [row.id, row.name, ...fields(row, data)].some((field) =>
                field.toLowerCase().includes(query.trim().toLowerCase()),
            ),
    );
    const pages = Math.max(1, Math.ceil(results.length / pageSize));
    const page = Math.min(pages, current);
    const start = (page - 1) * pageSize;
    function download() {
        exportCSV(titles[section] + '-演示数据', [
            ['编号', ...headers],
            ...results.map((row) => [row.id, row.name, ...fields(row, data), row.status]),
        ]);
        notify('已导出 ' + results.length + ' 条记录');
    }
    return (
        <>
            <div className="page-heading">
                <h1>{titles[section]}</h1>
                <div className="actions">
                    <button className="btn" disabled={!results.length} onClick={download}>
                        <Download size={16} />
                        导出
                    </button>
                    {section === 'gifts' && (
                        <button
                            className="btn primary"
                            onClick={() =>
                                show({
                                    kind: 'gifts',
                                    id: '',
                                    name: '',
                                    art: 8,
                                    price: 9,
                                    status: '已上架',
                                    time: '',
                                    category: '经典',
                                })
                            }
                        >
                            <Plus size={17} />
                            新增礼物
                        </button>
                    )}
                </div>
            </div>
            <section className="card records">
                <div className="toolbar">
                    <label className="field">
                        <Search size={17} />
                        <input
                            type="text"
                            placeholder={placeholder}
                            value={query}
                            onChange={(e) => {
                                search(e.target.value);
                                go(1);
                            }}
                        />
                        {query && (
                            <button
                                aria-label="清空搜索"
                                onClick={() => {
                                    search('');
                                    go(1);
                                }}
                            >
                                <X size={15} />
                            </button>
                        )}
                    </label>
                    {states.length > 0 && (
                        <label className="picker">
                            <select
                                aria-label="状态筛选"
                                value={status}
                                onChange={(e) => {
                                    choose(e.target.value);
                                    go(1);
                                }}
                            >
                                <option value="">全部状态</option>
                                {states.map((v) => (
                                    <option value={v} key={v}>
                                        {v}
                                    </option>
                                ))}
                            </select>
                            <ChevronDown size={15} />
                        </label>
                    )}
                </div>
                <div className="scroll-table">
                    <table>
                        <thead>
                            <tr>
                                {headers.map((h) => (
                                    <th key={h}>{h}</th>
                                ))}
                                <th>操作</th>
                            </tr>
                        </thead>
                        <tbody>
                            {results.slice(start, start + pageSize).map((row) => (
                                <tr key={row.id}>
                                    <td>
                                        <button className="row-main" onClick={() => show(row)}>
                                            {row.kind !== 'logs' && <EntryIcon entry={row} data={data} size={38} />}
                                            <span>
                                                <strong>{row.name}</strong>
                                                {row.kind !== 'logs' && <small>{row.id}</small>}
                                            </span>
                                        </button>
                                    </td>
                                    {fields(row, data).map((v, i) => (
                                        <td key={headers[i + 1]}>{v}</td>
                                    ))}
                                    <td>
                                        <Status value={row.status} />
                                    </td>
                                    <td>
                                        <button className="text-button" onClick={() => show(row)}>
                                            {row.kind === 'gifts'
                                                ? '编辑'
                                                : row.status === '待处理'
                                                  ? '处理'
                                                  : row.status === '待审核'
                                                    ? '审核'
                                                    : '详情'}
                                        </button>
                                    </td>
                                </tr>
                            ))}
                        </tbody>
                    </table>
                </div>
                {!results.length && (
                    <div className="empty">
                        <SearchX size={30} />
                        {!entries.length ? (
                            '暂无操作日志'
                        ) : (
                            <>
                                没有符合条件的记录
                                <button
                                    className="text-button"
                                    onClick={() => {
                                        search('');
                                        choose('');
                                        go(1);
                                    }}
                                >
                                    清除筛选
                                </button>
                            </>
                        )}
                    </div>
                )}
                <div className="pagination">
                    <span>共 {results.length} 条</span>
                    <button aria-label="上一页" onClick={() => go(page - 1)} disabled={page === 1}>
                        <ChevronLeft size={16} />
                    </button>
                    {Array.from({ length: pages }, (_, i) => i + 1)
                        .filter((n) => pages <= 6 || n === 1 || n === pages || Math.abs(n - page) <= 1)
                        .map((n) => (
                            <button key={n} aria-current={page === n ? 'page' : undefined} onClick={() => go(n)}>
                                {n}
                            </button>
                        ))}
                    <button aria-label="下一页" onClick={() => go(page + 1)} disabled={page === pages}>
                        <ChevronRight size={16} />
                    </button>
                </div>
            </section>
        </>
    );
}

export function labelsFor(row: Entry) {
    return settings[row.kind].headers.slice(1, -1);
}
