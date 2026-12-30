import { createContext, useContext, useEffect, useState, type ReactNode } from 'react';
import { dateTime, seed, type Data, type Entry, type Log } from './data';

const storageKey = 'meeting.admin.preview.v1';
const initialData = seed();

function load(): Data {
    try {
        const raw = localStorage.getItem(storageKey);
        if (raw) {
            const data = JSON.parse(raw) as Data;
            if (
                typeof data.operator === 'string' &&
                Object.keys(initialData).every((key) => key === 'operator' || Array.isArray(data[key as keyof Data]))
            )
                return data;
        }
    } catch {
        /* Storage may be disabled in private browsing. */
    }
    return initialData;
}

interface Operations {
    data: Data;
    selected: Entry | null;
    show: (entry: Entry | null) => void;
    notify: (message: string) => void;
    update: (entry: Entry, action: string) => void;
    rename: (name: string) => void;
    audit: (action: string, target: string) => void;
    reset: () => void;
}
const Store = createContext<Operations | null>(null);
export function useAdmin() {
    const context = useContext(Store);
    if (!context) throw Error('Missing admin provider');
    return context;
}
export function AdminStore({ children }: { children: ReactNode }) {
    const [data, setData] = useState(load);
    const [selected, show] = useState<Entry | null>(null);
    const [toast, notify] = useState('');
    useEffect(() => {
        function sync(event: StorageEvent) {
            if (event.key === storageKey || event.key === null) {
                setData(load());
                show(null);
            }
        }
        window.addEventListener('storage', sync);
        return () => window.removeEventListener('storage', sync);
    }, []);
    useEffect(() => {
        if (!toast) return;
        const timer = setTimeout(() => notify(''), 2700);
        return () => clearTimeout(timer);
    }, [toast]);

    function persist(next: Data, message: string) {
        setData(next);
        show(null);
        try {
            localStorage.setItem(storageKey, JSON.stringify(next));
            notify(message);
        } catch {
            notify('浏览器未允许本地存储，修改将在离开页面后丢失');
        }
    }

    function save(next: Data, action: string, target: string) {
        const log: Log = {
            kind: 'logs',
            id: String(Date.now()),
            name: action,
            target,
            operator: data.operator,
            status: '成功',
            time: dateTime(),
        };
        persist({ ...next, logs: [log, ...data.logs].slice(0, 200) }, action + '成功');
    }

    function update(entry: Entry, action: string) {
        const list: Entry[] = data[entry.kind];
        const rows = list.some((row) => row.id === entry.id)
            ? list.map((row) => (row.id === entry.id ? entry : row))
            : [entry, ...list];
        save({ ...data, [entry.kind]: rows }, action, entry.name + ' · ' + entry.id);
    }

    return (
        <Store.Provider
            value={{
                data,
                selected,
                show,
                update,
                audit: (action, target) => save(data, action, target),
                notify,
                rename: (name) => save({ ...data, operator: name }, '修改显示名称', name),
                reset: () => persist(seed(), '演示数据已恢复'),
            }}
        >
            {children}
            {toast && (
                <div role="status" className="toast">
                    {toast}
                </div>
            )}
        </Store.Provider>
    );
}
