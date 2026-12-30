export type LiveSection = 'companions' | 'wallet' | 'service' | 'tickets';
export type Section =
    | 'overview'
    | 'users'
    | 'rooms'
    | 'posts'
    | 'reports'
    | 'gifts'
    | 'orders'
    | 'logs'
    | 'settings'
    | LiveSection;
export type ListSection = Exclude<Section, 'overview' | 'settings' | LiveSection>;

export const titles: Record<Section, string> = {
    overview: '数据概览',
    companions: '陪伴师审核',
    wallet: '钱包与提现',
    service: '服务订单',
    tickets: '客服与申诉',
    users: '用户管理',
    rooms: '语音房管理',
    posts: '动态管理',
    reports: '举报处理',
    gifts: '礼物管理',
    orders: '订单管理',
    logs: '操作日志',
    settings: '系统设置',
};

export function href(section: Section) {
    return section === 'overview' ? '/admin' : '/admin/' + section;
}

export const num = (value: number) => value.toLocaleString('en-US');
export const money = (value: number) => '¥' + num(value);
const two = (n: number) => String(n).padStart(2, '0');
export function dateLabel(d: Date) {
    return two(d.getMonth() + 1) + '/' + two(d.getDate());
}
export function dateTime(date = new Date()) {
    return (
        date.getFullYear() +
        '-' +
        dateLabel(date).replace('/', '-') +
        ' ' +
        two(date.getHours()) +
        ':' +
        two(date.getMinutes())
    );
}
export const salesTypes = ['语音房礼物', '私聊礼物', '陪伴服务', '动态打赏'];

interface Item {
    id: string;
    name: string;
    status: string;
    time: string;
}
export interface User extends Item {
    kind: 'users';
    avatar: number;
    city: string;
    role: string;
    bio: string;
}
export interface Room extends Item {
    kind: 'rooms';
    cover: number;
    category: string;
    host: string;
    audience: number;
    income: number;
}
export interface Gift extends Item {
    kind: 'gifts';
    art: number;
    price: number;
    category: string;
}
export interface Post extends Item {
    kind: 'posts';
    author: string;
    likes: number;
}
export interface Report extends Item {
    kind: 'reports';
    reporter: string;
    target: string;
    reason: string;
    description: string;
    note?: string;
}
export interface Order extends Item {
    kind: 'orders';
    buyer: string;
    category: string;
    amount: number;
}
export interface Log extends Item {
    kind: 'logs';
    operator: string;
    target: string;
}
export type Entry = User | Room | Post | Report | Gift | Order | Log;
export type Data = { [S in ListSection]: Extract<Entry, { kind: S }>[] } & { operator: string };

const people = [
    ['小满', '成都', '你好呀，今晚想聊点什么？'],
    ['南音', '长沙', '来听歌吧，分享一下你的歌单。'],
    ['晚星', '重庆', '还没睡吗？一起聊聊天吧。'],
    ['可可', '杭州', '今天有什么开心的事吗？'],
    ['青禾', '南京', '戴上耳机，陪你听听雨声。'],
    ['阿梨', '苏州', '一起聊聊最近喜欢的电影吧。'],
    ['听风的人', '上海', '想听听你的故事。'],
    ['小棠', '青岛', '记录可爱日常。'],
    ['晴天', '武汉', '周末去公园散步。'],
    ['初雪', '西安', '热爱音乐与生活。'],
    ['月亮邮局', '北京', '星星很亮。'],
    ['星野', '深圳', '忙里偷闲。'],
    ['陈橙', '厦门', '想去海边吹风。'],
    ['木子', '成都', '想与你分享我的歌单。'],
    ['夏至', '广州', '说点有趣的事。'],
    ['小柚', '福州', '喜欢今天的天气。'],
];

const channels = [
    ['云朵电台', '情感电台', 0, 1286, 1620],
    ['晚风点歌台', '音乐歌厅', 1, 962, 1158],
    ['今夜开黑', '游戏开黑', 2, 856, 942],
    ['树洞茶话会', '交友聊天', 3, 723, 710],
    ['听海', '情感电台', 4, 618, 582],
    ['水果派对', '交友聊天', 5, 482, 462],
    ['落日放映厅', '情感电台', 7, 340, 376],
    ['周末一起玩', '游戏开黑', 8, 256, 245],
    ['星光游乐场', '交友聊天', 15, 132, 146],
    ['深夜音乐盒', '音乐歌厅', 10, 86, 85],
    ['沿海公路', '情感电台', 11, 65, 50],
    ['一起打球吧', '游戏开黑', 12, 0, 35],
] as const;

const catalog = [
    ['圣诞福袋', 52],
    ['麋鹿花环', 66],
    ['温暖小熊', 520],
    ['星愿圣诞树', 99],
    ['糖彩同欢', 199],
    ['平安喵', 520],
    ['圣诞玫瑰塔', 999],
    ['鹿铃圣诞', 1999],
    ['玫瑰', 9],
    ['水晶之心', 88],
    ['皇冠', 188],
    ['紫色花束', 66],
    ['小黄鸭', 6],
    ['钻石', 520],
    ['生日蛋糕', 188],
    ['流星', 66],
] as const;
export const giftCategories = ['经典', '活动', '亲密', '守护', '圣诞节'];
const incidents = [
    ['违规广告', '在房间公屏重复发布推广信息，影响正常交流。'],
    ['不当言论', '私聊中出现攻击性言论，请核实。'],
    ['虚假资料', '用户头像与资料描述不符。'],
    ['骚扰行为', '多次拒绝后依然持续发送私聊邀请。'],
    ['诱导消费', '在房间内引导通过其他渠道购买礼物。'],
    ['冒充身份', '用户自称平台客服，要求提供个人资料。'],
];

export function seed(now = Date.now()): Data {
    const ago = (minutes: number) => dateTime(new Date(now - minutes * 60000));
    const users: User[] = people.map(([name, city, bio], i) => ({
        kind: 'users',
        id: String(108652 - i * 37),
        avatar: i,
        name,
        city,
        bio,
        role: i < 5 || i % 3 === 0 ? '陪伴师' : '普通用户',
        time: ago(225 + i * 4370),
        status: i === 9 ? '已停用' : '正常',
    }));
    const rooms: Room[] = channels.map(([name, category, host, audience, income], i) => ({
        kind: 'rooms',
        id: String(86201 - i * 291),
        cover: i,
        name,
        category,
        host: users[host].id,
        audience,
        income,
        time: ago(156 + i * 706),
        status: audience ? '直播中' : '已关闭',
    }));
    const posts: Post[] = users.map((user, i) => ({
        kind: 'posts',
        id: 'P' + (38162 - i),
        name: user.bio,
        author: user.id,
        likes: (i * 41 + 3) % 260,
        time: ago(18 + i * 173),
        status: i < 3 ? '待审核' : i === 7 ? '已下架' : '已发布',
    }));
    const reports: Report[] = Array.from({ length: 12 }, (_, i) => {
        const [reason, description] = incidents[i % incidents.length];
        const target = users[[1, 3, 5, 0, 4, 2, 10, 9, 8, 7, 6, 15][i]];
        return {
            kind: 'reports',
            id: 'R' + (2836 - i),
            name: target.name,
            target: target.id,
            reporter: users[(i + 7) % users.length].id,
            reason,
            description,
            time: ago([3, 12, 28, 46, 64, 97][i] ?? i * 94),
            status: i < 6 ? '待处理' : i % 2 ? '已处理' : '已忽略',
        };
    });
    const gifts: Gift[] = catalog.map(([name, price], i) => ({
        kind: 'gifts',
        id: 'G' + (1001 + i),
        name,
        art: i,
        price,
        category: i < 8 ? '圣诞节' : giftCategories[(i - 8) % 4],
        status: i === 6 ? '已下架' : '已上架',
        time: ago(300 + i * 1599),
    }));
    const orders: Order[] = Array.from({ length: 32 }, (_, i) => {
        const category = salesTypes[i % 4];
        return {
            kind: 'orders',
            id: 'MO' + (2612140876 - i * 13),
            name: category === '陪伴服务' ? '语音陪伴 30 分钟' : catalog[(i * 7 + 8) % 16][0],
            buyer: users[(i * 7) % users.length].id,
            category,
            amount: [9, 52, 60, 88, 188, 66, 30, 520, 6][i % 9],
            time: ago(2 + i * 57),
            status: i % 9 === 3 ? '已退款' : i % 11 === 1 ? '待支付' : '已完成',
        };
    });
    return { users, rooms, posts, reports, gifts, orders, logs: [], operator: '管理员' };
}

export function exportCSV(filename: string, rows: (string | number)[][]) {
    const csv = rows
        .map((row) =>
            row
                .map((value) => {
                    let text = String(value);
                    if (typeof value === 'string' && /^[\s]*[=+@-]/.test(text)) text = "'" + text;
                    return '"' + text.replaceAll('"', '""') + '"';
                })
                .join(','),
        )
        .join('\r\n');
    const url = URL.createObjectURL(new Blob(['\uFEFF', csv], { type: 'text/csv;charset=utf-8' }));
    const a = document.createElement('a');
    a.href = url;
    a.download = filename + '.csv';
    a.click();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
}
