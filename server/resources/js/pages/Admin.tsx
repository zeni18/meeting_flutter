import { Head } from '@inertiajs/react';
import Shell from '../layouts/Shell';
import { AdminStore } from '../store';
import { type Section, titles } from '../data';
import OperationsReport from '../components/OperationsReport';
import Overview from '../components/Overview';
import Records from '../components/Records';
import Settings from '../components/Settings';
import Details from '../components/Details';
import ReviewDesk from '../components/ReviewDesk';

export default function Admin({ section, core = false }: { section: Section; core?: boolean }) {
    return (
        <AdminStore>
            <Head title={titles[section] + ' · Meeting 管理后台'} />
            <Shell section={section}>
                {core && (section === 'overview' || section === 'logs') ? (
                    <OperationsReport section={section} key={section} />
                ) : section === 'overview' ? (
                    <Overview />
                ) : section === 'settings' ? (
                    <Settings />
                ) : section === 'companions' ||
                  section === 'wallet' ||
                  section === 'service' ||
                  section === 'tickets' ? (
                    <ReviewDesk core={core} section={section} key={section} />
                ) : (
                    <>
                        {core && (
                            <p className="live-help">此页使用本机示例数据。请在「App 联调」分组中处理已接入的业务。</p>
                        )}
                        <Records key={section} section={section} />
                    </>
                )}
            </Shell>
            <Details />
        </AdminStore>
    );
}
