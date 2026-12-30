import { dateLabel } from './data';

export type Period = 7 | 14 | 30;
const recentActive = [4420, 6800, 5720, 8470, 7090, 9150, 10120];
const recentNew = [1230, 2920, 2070, 4340, 2640, 3970, 5080];

export function analytics(days: Period, now: Date) {
    const points = Array.from({ length: days }, (_, index) => {
        const date = new Date(now);
        const lag = days - index - 1;
        date.setDate(date.getDate() - lag);
        const active =
            recentActive[6 - lag] ?? Math.round(5600 + Math.cos(lag * 0.83) * 1260 + Math.sin(lag * 1.6) * 1150);
        const added = recentNew[6 - lag] ?? Math.round(active * (0.34 + 0.13 * Math.cos(lag)));
        return { day: dateLabel(date), active, added };
    });
    const revenue = { 7: 86520, 14: 167850, 30: 346280 }[days];
    const proportions = { 7: [46, 26, 18, 10], 14: [43, 29, 16, 12], 30: [45, 28, 18, 9] }[days];
    const values = proportions.map((r) => Math.round((revenue * r) / 100));
    values[3] = revenue - values[0] - values[1] - values[2];
    const totalUsers = 128642;
    const added = points.reduce((sum, point) => sum + point.added, 0);
    const metrics = [
        {
            label: '累计用户',
            value: totalUsers,
            rise: Math.round((1000 * added) / (totalUsers - added)) / 10,
            spark: [3, 5, 4, 8, 6, 7, 13, 10, 15, 18],
        },
        {
            label: '活跃用户',
            value: { 7: 24856, 14: 38455, 30: 68752 }[days],
            rise: { 7: 8.6, 14: 7.8, 30: 14.2 }[days],
            spark: [2, 4, 11, 8, 13, 9, 10, 16, 12, 19],
        },
        {
            label: '开播房间',
            value: { 7: 1358, 14: 1857, 30: 2762 }[days],
            rise: { 7: -3.2, 14: 4.6, 30: -1.2 }[days],
            spark: [12, 17, 10, 13, 6, 9, 11, 5, 8, 4],
        },
        {
            label: '平台流水（元）',
            value: revenue,
            rise: { 7: 16.5, 14: 22.4, 30: 21.5 }[days],
            spark: [5, 8, 4, 6, 12, 8, 12, 15, 12, 20],
        },
    ];
    return { points, metrics, values, revenue, proportions };
}
export type Summary = ReturnType<typeof analytics>;
