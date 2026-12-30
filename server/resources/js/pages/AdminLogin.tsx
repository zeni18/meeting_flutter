import { Form, Head } from '@inertiajs/react';
import { ArrowRight, KeyRound } from 'lucide-react';

export default function AdminLogin() {
    return (
        <main className="grid min-h-dvh place-items-center p-6">
            <Head title="管理后台登录 · Meeting" />
            <section className="w-full max-w-[424px] rounded-3xl border border-line bg-white p-8 shadow-[0_16px_60px_#2621510d] sm:p-10">
                <div className="mb-8 flex items-center gap-3">
                    <img src="/mark.svg" width={36} height={36} alt="" />
                    <strong className="text-2xl tracking-tight">Meeting</strong>
                    <span className="ml-auto rounded-full bg-violet-50 px-3 py-1 text-xs text-accent">本机演示</span>
                </div>
                <h1 className="mb-2 text-2xl font-semibold">登录管理后台</h1>
                <p className="mb-7 text-muted">使用本机管理口令进入运营工作台。</p>
                <Form action="/admin/login" method="post" resetOnError={['password']}>
                    {({ errors, processing }) => (
                        <>
                            <label htmlFor="admin-key" className="mb-2 block font-medium">
                                管理口令
                            </label>
                            <label className="field w-full" htmlFor="admin-key">
                                <KeyRound size={17} />
                                <input
                                    type="password"
                                    id="admin-key"
                                    name="password"
                                    className="min-w-0 flex-1"
                                    placeholder="请输入管理口令"
                                    autoComplete="current-password"
                                    required
                                    maxLength={256}
                                />
                            </label>
                            {errors.password && (
                                <p role="alert" className="mt-2 text-sm text-red-600">
                                    {errors.password}
                                </p>
                            )}
                            <button
                                className="btn primary mt-5 w-full justify-center"
                                type="submit"
                                disabled={processing}
                            >
                                {processing ? '正在登录…' : '登录'} <ArrowRight size={16} />
                            </button>
                        </>
                    )}
                </Form>
                <p className="mt-6 text-sm leading-relaxed text-muted">
                    默认口令保存在服务端项目目录下的{' '}
                    <code className="break-all">storage/framework/preview-admin.key</code> 文件中。
                </p>
            </section>
        </main>
    );
}
