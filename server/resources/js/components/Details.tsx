import { useState } from 'react';
import { Check, TriangleAlert } from 'lucide-react';
import { useAdmin } from '../store';
import { type Entry, type Gift, dateTime, giftCategories, money } from '../data';
import { Dialog } from './Dialog';
import { Status, fields, labelsFor } from './Records';
import { Tile, EntryIcon } from './Art';

const names = {
    users: '用户详情',
    rooms: '房间详情',
    reports: '举报详情',
    posts: '动态详情',
    orders: '订单详情',
    gifts: '编辑礼物',
    logs: '操作详情',
};

function EditGift({ gift }: { gift: Gift }) {
    const { data, show, update } = useAdmin();
    const [draft, edit] = useState(gift);
    const [price, setPrice] = useState(String(gift.price));
    const name = draft.name.trim();
    const duplicate = data.gifts.some((g) => g.name === name && g.id !== gift.id);
    const error = !name
        ? '请填写礼物名称'
        : duplicate
          ? '礼物名称已存在'
          : !/^\d{1,6}$/.test(price) || Number(price) < 1
            ? '单价应为 1 到 999999 之间的整数'
            : '';
    function save() {
        if (error) return;
        update(
            { ...draft, id: gift.id || 'G' + (1001 + data.gifts.length), name, price: Number(price), time: dateTime() },
            gift.id ? '编辑礼物' : '新增礼物',
        );
    }
    return (
        <>
            <div className="dialog-content">
                <div className="input-stack">
                    <span>选择礼物图标</span>
                    <div className="art-options">
                        {Array.from({ length: 16 }, (_, index) => (
                            <button
                                key={index}
                                aria-label={'图标 ' + (index + 1)}
                                aria-pressed={draft.art === index}
                                onClick={() => edit({ ...draft, art: index })}
                            >
                                <Tile gift size={35} index={index} />
                            </button>
                        ))}
                    </div>
                </div>
                <div className="pair">
                    <label className="input-stack">
                        礼物名称
                        <input
                            placeholder="输入名称"
                            maxLength={18}
                            value={draft.name}
                            onChange={(e) => edit({ ...draft, name: e.target.value })}
                        />
                    </label>
                    <label className="input-stack">
                        单价（金币）
                        <input
                            value={price}
                            inputMode="numeric"
                            maxLength={6}
                            onChange={(e) => setPrice(e.target.value)}
                        />
                    </label>
                    <label className="input-stack">
                        分类
                        <select value={draft.category} onChange={(e) => edit({ ...draft, category: e.target.value })}>
                            {giftCategories.map((c) => (
                                <option key={c}>{c}</option>
                            ))}
                        </select>
                    </label>
                    <label className="input-stack">
                        状态
                        <select value={draft.status} onChange={(e) => edit({ ...draft, status: e.target.value })}>
                            <option>已上架</option>
                            <option>已下架</option>
                        </select>
                    </label>
                </div>
                {error && <span className="validation">{error}</span>}
            </div>
            <footer>
                <button className="btn" onClick={() => show(null)}>
                    取消
                </button>
                <button className="btn primary" disabled={!!error} onClick={save}>
                    <Check size={16} />
                    保存
                </button>
            </footer>
        </>
    );
}

type Action = { status: string; label: string; danger?: boolean };
function options(row: Entry): Action[] {
    switch (row.kind) {
        case 'users':
            return row.status === '正常'
                ? [{ status: '已停用', label: '停用账号', danger: true }]
                : [{ status: '正常', label: '恢复账号' }];
        case 'rooms':
            return row.status === '直播中'
                ? [{ status: '已关闭', label: '关闭房间', danger: true }]
                : [{ status: '直播中', label: '重新开播' }];
        case 'posts':
            return row.status === '待审核'
                ? [
                      { status: '已下架', label: '驳回动态', danger: true },
                      { status: '已发布', label: '通过审核' },
                  ]
                : row.status === '已发布'
                  ? [{ status: '已下架', label: '下架动态', danger: true }]
                  : [{ status: '已发布', label: '重新发布' }];
        case 'reports':
            return row.status === '待处理'
                ? [
                      { status: '已忽略', label: '忽略举报' },
                      { status: '已处理', label: '标记已处理' },
                  ]
                : [];
        default:
            return [];
    }
}

function Inspect({ row }: { row: Entry }) {
    const { data, show, update } = useAdmin();
    const [action, confirm] = useState<Action | null>(null);
    const [note, setNote] = useState('');
    const choices = options(row);
    const values = fields(row, data);
    function apply() {
        if (!action) return;
        const changed =
            row.kind === 'reports'
                ? { ...row, status: action.status, note: note.trim() }
                : { ...row, status: action.status };
        update(changed, action.label);
    }
    return (
        <>
            <div className="dialog-content">
                <div className="detail-heading">
                    {row.kind !== 'logs' && <EntryIcon entry={row} data={data} size={50} />}
                    <div>
                        <h3>{row.name}</h3>
                        <small>{row.id}</small>
                    </div>
                    <Status value={row.status} />
                </div>
                <dl>
                    {labelsFor(row).map((label, i) => (
                        <div key={label}>
                            <dt>{label}</dt>
                            <dd>{values[i]}</dd>
                        </div>
                    ))}
                    {row.kind === 'users' && (
                        <div>
                            <dt>个人简介</dt>
                            <dd>{row.bio}</dd>
                        </div>
                    )}
                    {row.kind === 'rooms' && (
                        <div>
                            <dt>开播时间</dt>
                            <dd>{row.time}</dd>
                        </div>
                    )}
                    {row.kind === 'orders' && (
                        <div>
                            <dt>订单金额</dt>
                            <dd>{money(row.amount)}</dd>
                        </div>
                    )}
                    {row.kind === 'reports' && (
                        <>
                            <div>
                                <dt>举报说明</dt>
                                <dd>{row.description}</dd>
                            </div>
                            {row.note && (
                                <div>
                                    <dt>处理备注</dt>
                                    <dd>{row.note}</dd>
                                </div>
                            )}
                        </>
                    )}
                </dl>
                {row.kind === 'reports' && choices.length > 0 && (
                    <label className="input-stack">
                        处理备注（选填）
                        <textarea
                            value={note}
                            placeholder="记录核实结果…"
                            maxLength={160}
                            onChange={(e) => setNote(e.target.value)}
                        />
                    </label>
                )}
                {action && (
                    <div className="confirm-message">
                        <TriangleAlert size={17} />
                        确认{action.label}？此操作仅更新本机演示记录。
                    </div>
                )}
            </div>
            <footer>
                {action ? (
                    <>
                        <button className="btn" onClick={() => confirm(null)}>
                            取消
                        </button>
                        <button className={'btn ' + (action.danger ? 'danger' : 'primary')} onClick={apply}>
                            确认{action.label}
                        </button>
                    </>
                ) : (
                    <>
                        {choices.length < 2 && (
                            <button className="btn" onClick={() => show(null)}>
                                关闭
                            </button>
                        )}
                        {choices.map((item, i) => (
                            <button
                                className={
                                    'btn ' + (item.danger ? 'danger' : i === choices.length - 1 ? 'primary' : '')
                                }
                                key={item.label}
                                onClick={() => confirm(item)}
                            >
                                {item.label}
                            </button>
                        ))}
                    </>
                )}
            </footer>
        </>
    );
}

export default function Details() {
    const { selected: row, show } = useAdmin();
    if (!row) return null;
    return (
        <Dialog key={row.kind + row.id} title={row.id ? names[row.kind] : '新增礼物'} close={() => show(null)}>
            {row.kind === 'gifts' ? <EditGift gift={row} /> : <Inspect row={row} />}
        </Dialog>
    );
}
