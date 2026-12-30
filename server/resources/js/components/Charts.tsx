import { useId, useState, type CSSProperties } from 'react';
import { Users, UserRoundCheck, AudioLines, Wallet, TrendingUp, TrendingDown } from 'lucide-react';
import { num, salesTypes, money } from '../data';
import type { Summary } from '../analytics';

const colors = ['#7054f5', '#389dff', '#1cc79a', '#ffab43'];
const icons = [Users, UserRoundCheck, AudioLines, Wallet];

function curve(values: number[], max: number, width: number, height: number) {
    const stride = width / (values.length - 1);
    const points = values.map((n, i) => ({ x: i * stride, y: height - (n / max) * height }));
    let path = 'M0 ' + points[0].y;
    points.slice(1).forEach(({ x, y }, i) => {
        const prev = points[i];
        const bend = stride * 0.45;
        path += ' C' + (prev.x + bend) + ' ' + prev.y + ' ' + (x - bend) + ' ' + y + ' ' + x + ' ' + y;
    });
    return { points, path, area: path + ' L' + width + ' ' + height + ' L0 ' + height + ' Z' };
}
function Fill({ id, color, opacity }: { id: string; color: string; opacity: number }) {
    return (
        <defs>
            <linearGradient id={id} x1="0" y1="0" x2="0" y2="1">
                <stop stopColor={color} stopOpacity={opacity} />
                <stop offset="1" stopColor={color} stopOpacity=".008" />
            </linearGradient>
        </defs>
    );
}
function Spark({ color, values }: { color: string; values: number[] }) {
    const id = useId().replace(/:/g, '');
    const line = curve(values, 21, 105, 45);
    return (
        <svg viewBox="0 0 105 45" preserveAspectRatio="none" className="spark" aria-hidden="true">
            <Fill id={id} color={color} opacity={0.26} />
            <path d={line.area} fill={'url(#' + id + ')'} />
            <path
                d={line.path}
                stroke={color}
                strokeWidth="2.1"
                vectorEffect="non-scaling-stroke"
                fill="none"
                strokeLinecap="round"
            />
        </svg>
    );
}

export function Metrics({ metrics }: { metrics: Summary['metrics'] }) {
    return (
        <div className="metrics">
            {metrics.map(({ label, value, rise, spark }, i) => {
                const Icon = icons[i];
                const Change = rise < 0 ? TrendingDown : TrendingUp;
                return (
                    <article className="card metric" key={label} style={{ '--tone': colors[i] } as CSSProperties}>
                        <div className="metric-label">
                            <span>
                                <Icon size={19} />
                            </span>
                            {label}
                        </div>
                        <strong>{num(value)}</strong>
                        <div className="metric-foot">
                            <span className={rise < 0 ? 'negative' : 'positive'}>
                                <Change size={15} />
                                {Math.abs(rise)}%
                            </span>
                            较上期
                        </div>
                        <Spark color={colors[i]} values={spark} />
                    </article>
                );
            })}
        </div>
    );
}

const series = [
    { field: 'active', label: '活跃用户' },
    { field: 'added', label: '新增用户' },
] as const;
const levels = [12000, 9000, 6000, 3000, 0];
export function Trend({ points }: { points: Summary['points'] }) {
    const [hidden, hide] = useState<number | null>(null);
    const [hover, setHover] = useState<number | null>(null);
    const id = useId().replace(/:/g, '');
    const isLong = points.length > 7;
    const stride = (i: number) => (100 * i) / (points.length - 1) + '%';
    const dates = Array.from({ length: 7 }, (_, i) => Math.round((i * (points.length - 1)) / 6));
    const lines = series.map(({ field }) =>
        curve(
            points.map((p) => p[field]),
            levels[0],
            650,
            215,
        ),
    );
    return (
        <section className="card trend">
            <div className="panel-title">
                <h2>用户趋势</h2>
                <div className="legend">
                    {series.map(({ label }, i) => (
                        <button key={label} aria-pressed={hidden !== i} onClick={() => hide(hidden === i ? null : i)}>
                            <i style={{ background: colors[i] }} />
                            {label}
                        </button>
                    ))}
                </div>
            </div>
            <div
                className="plot"
                onPointerLeave={() => setHover(null)}
                onPointerMove={(e) => {
                    const rect = e.currentTarget.getBoundingClientRect();
                    setHover(
                        Math.round(
                            Math.max(0, Math.min(1, (e.clientX - rect.left) / rect.width)) * (points.length - 1),
                        ),
                    );
                }}
            >
                {levels.map((n, i) => (
                    <div className="grid-line" key={n} style={{ top: i * 25 + '%' }}>
                        <span>{num(n)}</span>
                    </div>
                ))}
                {lines.map(({ points: coordinates, path, area }, i) =>
                    hidden === i ? null : (
                        <div className="plot-layer" key={i}>
                            <svg
                                viewBox="0 0 650 215"
                                width="100%"
                                height="100%"
                                preserveAspectRatio="none"
                                aria-hidden="true"
                            >
                                <Fill id={id + i} color={colors[i]} opacity={i === 0 ? 0.2 : 0.14} />
                                <path d={area} fill={'url(#' + id + i + ')'} />
                                <path
                                    d={path}
                                    fill="none"
                                    stroke={colors[i]}
                                    strokeWidth={2.7}
                                    vectorEffect="non-scaling-stroke"
                                />
                            </svg>
                            {coordinates.map(
                                ({ y }, j) =>
                                    (!isLong || j === hover) && (
                                        <i
                                            className={'node' + (j === hover ? ' on' : '')}
                                            key={j}
                                            style={{ left: stride(j), top: (y / 215) * 100 + '%', color: colors[i] }}
                                        />
                                    ),
                            )}
                        </div>
                    ),
                )}
                {dates.map((i) => (
                    <span key={i} className="x-label" style={{ left: stride(i) }}>
                        {points[i].day}
                    </span>
                ))}
                {hover !== null && (
                    <div className="cursor" style={{ left: stride(hover) }}>
                        <div className={'chart-tip' + (hover >= points.length / 2 ? ' left' : '')}>
                            <b>{points[hover].day}</b>
                            {series.map(
                                ({ label, field }, i) =>
                                    hidden !== i && (
                                        <div key={field}>
                                            <i style={{ background: colors[i] }} />
                                            {label}
                                            <strong>{num(points[hover][field])}</strong>
                                        </div>
                                    ),
                            )}
                        </div>
                    </div>
                )}
            </div>
            <div className="sr-only">
                <table>
                    <caption>每日用户数据</caption>
                    <tbody>
                        {points.map((p) => (
                            <tr key={p.day}>
                                <th>{p.day}</th>
                                <td>活跃 {p.active}</td>
                                <td>新增 {p.added}</td>
                            </tr>
                        ))}
                    </tbody>
                </table>
            </div>
        </section>
    );
}

export function Revenue({ summary }: { summary: Summary }) {
    const { proportions, values, revenue } = summary;
    const [focus, setFocus] = useState<number | null>(null);
    return (
        <section className="card revenue">
            <div className="panel-title">
                <h2>流水构成</h2>
                <span className="unit">单位：元</span>
            </div>
            <div className="revenue-body">
                <div className="donut" onPointerLeave={() => setFocus(null)}>
                    <svg viewBox="0 0 160 160" aria-hidden="true">
                        {proportions.map((share, i) => {
                            const start = proportions.slice(0, i).reduce((sum, r) => sum + r, 0);
                            return (
                                <circle
                                    key={i}
                                    transform="rotate(-90 80 80)"
                                    cx="80"
                                    cy="80"
                                    r="65"
                                    stroke={colors[i]}
                                    strokeWidth={focus === i ? 24 : 20}
                                    fill="none"
                                    pathLength="100"
                                    opacity={focus === null || focus === i ? 1 : 0.4}
                                    strokeDasharray={share - 0.75 + ' ' + (100 - share + 0.75)}
                                    strokeDashoffset={-start - 0.375}
                                    onPointerEnter={() => setFocus(i)}
                                />
                            );
                        })}
                    </svg>
                    <div>
                        <span>{focus === null ? '总流水' : salesTypes[focus]}</span>
                        <strong>{money(focus === null ? revenue : values[focus])}</strong>
                    </div>
                </div>
                <div className="revenue-key">
                    {salesTypes.map((name, i) => (
                        <button
                            key={name}
                            aria-label={name + ' ' + money(values[i]) + ' ' + proportions[i] + '%'}
                            onFocus={() => setFocus(i)}
                            onBlur={() => setFocus(null)}
                            onPointerEnter={() => setFocus(i)}
                            onPointerLeave={() => setFocus(null)}
                            onClick={() => setFocus(i)}
                        >
                            <i style={{ background: colors[i] }} />
                            {name}
                            <b>{proportions[i]}%</b>
                        </button>
                    ))}
                </div>
            </div>
        </section>
    );
}
