import { useState } from 'react';
import { RotateCcw } from 'lucide-react';
import { useAdmin } from '../store';
import { Tile } from './Art';
import { Dialog } from './Dialog';

export default function Settings() {
    const { data, rename, reset } = useAdmin();
    const [name, change] = useState(data.operator);
    const [open, toggle] = useState(false);
    return (
        <>
            <div className="page-heading">
                <h1>系统设置</h1>
            </div>
            <section className="card setup">
                <h2>管理员资料</h2>
                <div className="operator-edit">
                    <Tile index={6} size={52} />
                    <label className="input-stack">
                        显示名称
                        <input maxLength={12} value={name} onChange={(e) => change(e.target.value)} />
                    </label>
                    <button
                        className="btn primary"
                        disabled={!name.trim() || name.trim() === data.operator}
                        onClick={() => rename(name.trim())}
                    >
                        保存修改
                    </button>
                </div>
                <h2>本地演示数据</h2>
                <p>
                    概览图表展示模拟的全平台统计，各管理列表提供可操作的样本记录。修改仅保存到当前浏览器，操作日志保留最近
                    200 条。
                </p>
                <button className="btn" onClick={() => toggle(true)}>
                    <RotateCcw size={16} />
                    恢复初始数据
                </button>
            </section>
            {open && (
                <Dialog title="恢复初始数据" close={() => toggle(false)}>
                    <div className="dialog-content">这会清空本机操作日志，并恢复演示账号、列表和设置。是否继续？</div>
                    <footer>
                        <button className="btn" onClick={() => toggle(false)}>
                            取消
                        </button>
                        <button
                            className="btn danger"
                            onClick={() => {
                                reset();
                                change('管理员');
                                toggle(false);
                            }}
                        >
                            确认恢复
                        </button>
                    </footer>
                </Dialog>
            )}
        </>
    );
}
