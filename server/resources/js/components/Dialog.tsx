import { useEffect, useRef, type ReactNode } from 'react';
import { X } from 'lucide-react';

export function Dialog({
    title,
    children,
    close,
    kind = '',
}: {
    title: string;
    children: ReactNode;
    close: () => void;
    kind?: string;
}) {
    const ref = useRef<HTMLDialogElement>(null);
    useEffect(() => {
        const el = ref.current!;
        el.showModal();
        return () => el.close();
    }, []);
    return (
        <dialog
            aria-label={title}
            className={'dialog ' + kind}
            ref={ref}
            onCancel={close}
            onClick={(e) => {
                if (e.target === e.currentTarget) close();
            }}
        >
            <div className="dialog-body">
                <div className="dialog-title">
                    <h2>{title}</h2>
                    <button className="icon" aria-label="关闭" onClick={close}>
                        <X size={19} />
                    </button>
                </div>
                {children}
            </div>
        </dialog>
    );
}
