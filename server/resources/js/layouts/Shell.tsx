import { Link } from '@inertiajs/react';
import { useEffect, useState, type ReactNode } from 'react';
import {
    LogOut,
    LayoutDashboard,
    Users,
    AudioLines,
    Images,
    Gift,
    ReceiptText,
    ShieldAlert,
    Settings2,
    ScrollText,
    PanelLeft,
    ChevronDown,
    ChevronRight,
    Search,
    Bell,
    Menu,
    X,
    Database,
    Wallet,
    BadgeCheck,
    Headset,
    ClipboardList,
    type LucideIcon,
    Inbox,
    ArrowUpRight,
} from 'lucide-react';
import { type Section, titles, href, type Entry } from '../data';
import { useAdmin } from '../store';
import { EntryIcon, Tile } from '../components/Art';
import { Dialog } from '../components/Dialog';

const links: [string, [Section, LucideIcon][]][] = [
    ['工作台', [['overview', LayoutDashboard]]],
    [
        'App 联调',
        [
            ['companions', BadgeCheck],
            ['wallet', Wallet],
            ['service', ClipboardList],
            ['tickets', Headset],
        ],
    ],
    [
        '社区管理',
        [
            ['users', Users],
            ['rooms', AudioLines],
            ['posts', Images],
            ['reports', ShieldAlert],
        ],
    ],
    [
        '运营管理',
        [
            ['gifts', Gift],
            ['orders', ReceiptText],
        ],
    ],
    [
        '系统管理',
        [
            ['logs', ScrollText],
            ['settings', Settings2],
        ],
    ],
];

function SearchBox({ close }: { close: () => void }) {
    const { data, show } = useAdmin();
    const [query, setQuery] = useState('');
    const q = query.trim().toLowerCase();
    const entries: Entry[] = q
        ? [...data.users, ...data.rooms, ...data.gifts, ...data.orders]
              .filter((item) => [item.id, item.name].some((v) => v.toLowerCase().includes(q)))
              .slice(0, 15)
        : [];
    function open(entry: Entry) {
        close();
        show(entry);
    }
    return (
        <Dialog title="全局搜索" kind="search-dialog" close={close}>
            <label className="field">
                <Search size={18} />
                <input
                    autoFocus
                    placeholder="搜索用户、语音房、礼物或订单 ID"
                    value={query}
                    onChange={(event) => setQuery(event.target.value)}
                    onKeyDown={(e) => {
                        if (e.key === 'Enter' && entries.length) open(entries[0]);
                    }}
                />
            </label>
            <div className="search-results">
                {!q && (
                    <>
                        <p>快捷访问</p>
                        {(['users', 'rooms', 'reports', 'gifts'] as const).map((k) => (
                            <Link href={href(k)} key={k} onClick={close}>
                                {titles[k]}
                                <ArrowUpRight size={16} />
                            </Link>
                        ))}
                    </>
                )}
                {entries.map((e) => (
                    <button key={e.kind + e.id} onClick={() => open(e)}>
                        <EntryIcon entry={e} data={data} />
                        <span>
                            {e.name}
                            <small>
                                {titles[e.kind]} · {e.id}
                            </small>
                        </span>
                        <ChevronRight size={16} />
                    </button>
                ))}
                {q && !entries.length && <p className="empty">未找到匹配的记录</p>}
            </div>
        </Dialog>
    );
}

function collapsedSidebar() {
    try {
        return sessionStorage.getItem('admin.collapsed') === 'yes';
    } catch {
        return false;
    }
}

export default function Shell({ section, children }: { section: Section; children: ReactNode }) {
    const { data, show } = useAdmin();
    const [small, collapse] = useState(collapsedSidebar);
    const [mobile, menu] = useState(false);
    const [popup, setPopup] = useState<'search' | 'alerts' | 'profile' | null>(null);
    const reports = data.reports.filter((r) => r.status === '待处理');
    const posts = data.posts.filter((p) => p.status === '待审核');
    const inbox = [...reports, ...posts];
    useEffect(() => {
        const key = (e: KeyboardEvent) => {
            if (e.key === 'Escape') {
                setPopup(null);
                menu(false);
            }
            if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'k' && !document.querySelector('dialog[open]')) {
                e.preventDefault();
                setPopup('search');
            }
        };
        document.addEventListener('keydown', key);
        return () => document.removeEventListener('keydown', key);
    }, []);
    return (
        <div className={'shell' + (small ? ' slim' : '') + (mobile ? ' menu-open' : '')}>
            {mobile && <button className="shade nav-shade" onClick={() => menu(false)} aria-label="关闭侧栏" />}
            <aside className="sidebar">
                <div className="brand">
                    <Link href="/admin" aria-label="Meeting 首页">
                        <img src="/mark.svg" width="36" height="36" alt="" />
                        <strong>Meeting</strong>
                    </Link>
                    <button className="icon mobile-toggle" aria-label="收起菜单" onClick={() => menu(false)}>
                        <X size={20} />
                    </button>
                </div>
                <nav aria-label="后台导航">
                    {links.map(([group, items]) => (
                        <div key={group} className="nav-group">
                            <p>{group}</p>
                            {items.map(([k, Icon]) => (
                                <Link
                                    key={k}
                                    href={href(k)}
                                    aria-label={titles[k]}
                                    title={titles[k]}
                                    aria-current={k === section ? 'page' : undefined}
                                    className={'nav-link' + (k === section ? ' active' : '')}
                                    onClick={() => menu(false)}
                                >
                                    <Icon size={19} />
                                    <span>{titles[k]}</span>
                                    {k === 'reports' && reports.length > 0 && <b>{reports.length}</b>}
                                </Link>
                            ))}
                        </div>
                    ))}
                </nav>
                <Link className="sandbox" href="/admin/settings" title="本地演示模式">
                    <Database size={17} />
                    <span>演示模式</span>
                    <i />
                </Link>
            </aside>
            <div className="workspace">
                {(popup === 'alerts' || popup === 'profile') && (
                    <button aria-label="收起弹出菜单" className="shade pop-shade" onClick={() => setPopup(null)} />
                )}
                <header className="topbar">
                    <button
                        aria-label={small ? '展开侧栏' : '收起侧栏'}
                        className="icon desktop-toggle"
                        onClick={() => {
                            try {
                                sessionStorage.setItem('admin.collapsed', small ? 'no' : 'yes');
                            } catch {
                                // The sidebar still works when browser storage is disabled.
                            }
                            collapse(!small);
                        }}
                    >
                        <PanelLeft size={19} />
                    </button>
                    <button aria-label="打开侧栏" className="icon mobile-toggle" onClick={() => menu(true)}>
                        <Menu size={21} />
                    </button>
                    <div className="crumbs">
                        <span>管理后台</span>
                        <ChevronRight size={14} />
                        {titles[section]}
                    </div>
                    <button className="top-search" aria-label="全局搜索" onClick={() => setPopup('search')}>
                        <Search size={17} />
                        <span>搜索用户、房间…</span>
                        <kbd>Ctrl K</kbd>
                    </button>
                    <div className="popup-anchor">
                        <button
                            className="icon bell"
                            aria-label="待办通知"
                            onClick={() => setPopup(popup === 'alerts' ? null : 'alerts')}
                        >
                            <Bell size={20} />
                            {inbox.length > 0 && <i />}
                        </button>
                        {popup === 'alerts' && (
                            <section className="popover notifications">
                                <h3>
                                    待办通知<span>{inbox.length}</span>
                                </h3>
                                {!inbox.length && (
                                    <div className="empty">
                                        <Inbox size={26} />
                                        暂无待办
                                    </div>
                                )}
                                {inbox.map((item) => (
                                    <button
                                        key={item.id}
                                        onClick={() => {
                                            setPopup(null);
                                            show(item);
                                        }}
                                    >
                                        <EntryIcon entry={item} data={data} size={30} />
                                        <span>
                                            {item.kind === 'reports' ? '举报 · ' + item.reason : '动态待审核'}
                                            <small>{item.name}</small>
                                        </span>
                                        <ChevronRight size={15} />
                                    </button>
                                ))}
                            </section>
                        )}
                    </div>
                    <div className="popup-anchor profile">
                        <button
                            className="person"
                            onClick={() => setPopup(popup === 'profile' ? null : 'profile')}
                            aria-label="管理员菜单"
                        >
                            <Tile index={6} size={34} />
                            <span>{data.operator}</span>
                            <ChevronDown size={14} />
                        </button>
                        {popup === 'profile' && (
                            <div className="popover profile-pop">
                                <Link href="/admin/settings" onClick={() => setPopup(null)}>
                                    <Settings2 size={17} />
                                    系统设置
                                </Link>
                                <Link href="/admin/logs" onClick={() => setPopup(null)}>
                                    <ScrollText size={17} />
                                    操作日志
                                </Link>
                                <Link as="button" method="post" href="/admin/logout">
                                    <LogOut size={17} />
                                    退出登录
                                </Link>
                            </div>
                        )}
                    </div>
                </header>
                <main>{children}</main>
            </div>
            {popup === 'search' && <SearchBox close={() => setPopup(null)} />}
        </div>
    );
}
