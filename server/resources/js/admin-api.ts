import type { LiveSection } from './data';

const records = (section: LiveSection | 'preview') => `/api/admin/v1/${section}/records`;

async function request(url: string, options: RequestInit) {
    const headers = new Headers(options.headers);
    headers.set('Accept', 'application/json');
    const response = await fetch(url, {
        credentials: 'same-origin',
        cache: 'no-store',
        ...options,
        headers,
    });
    if (response.status === 401 || response.status === 419) {
        window.location.replace('/admin/login');
        throw new Error('管理会话已过期');
    }
    return response;
}

export async function operationsReport(signal: AbortSignal, overview: boolean, recordId: string, before?: number) {
    const params = new URLSearchParams();
    if (recordId) params.set('recordId', recordId);
    if (before) params.set('before', String(before));
    const [events, summary] = await Promise.all([
        request('/api/admin/v1/events?' + params, { signal }),
        overview ? request('/api/admin/v1/overview', { signal }) : undefined,
    ]);
    if (!events.ok || (summary && !summary.ok)) throw new Error('读取失败');
    return { events: await events.json(), summary: await summary?.json() };
}

export function listRecords(section: LiveSection | 'preview', signal: AbortSignal) {
    return request(records(section), { signal });
}

export function reviewRecord(section: LiveSection | 'preview', id: string, status: string, note: string) {
    // Login rotates the token. Read the current cookie on every write.
    const csrf = document.cookie.split('; ').find((pair) => pair.startsWith('XSRF-TOKEN='));
    return request(`${records(section)}/${encodeURIComponent(id)}/reviews`, {
        method: 'POST',
        headers: {
            'Content-Type': 'application/json',
            'X-XSRF-TOKEN': decodeURIComponent(csrf?.slice('XSRF-TOKEN='.length) ?? ''),
        },
        body: JSON.stringify({ status, note }),
    });
}
