import { useId } from 'react';
import photos from '../../../../assets/ui/demo_photos.png';
import gifts from '../../../../assets/ui/room_gifts.png';
import type { Data, Entry } from '../data';

export function Tile({ index, gift = false, size = 36 }: { index: number; gift?: boolean; size?: number }) {
    const pos = (n: number) => ((n - 1.5) * 100) / 3 + 50 + '%';
    return (
        <span
            aria-hidden="true"
            className={gift ? 'art gift-tile' : 'art avatar'}
            style={{
                width: size,
                height: size,
                backgroundImage: 'url(' + (gift ? gifts : photos) + ')',
                backgroundPosition: pos(index % 4) + ' ' + pos(Math.floor(index / 4)),
            }}
        />
    );
}

const skies = [
    ['#5352d8', '#bb8fff', '#ffd0f7', '#675bd2'],
    ['#ee708d', '#ffaf88', '#ffe3b3', '#a35180'],
    ['#15459a', '#2081f4', '#5cfff1', '#093478'],
    ['#367994', '#6ac9ae', '#fff6bb', '#12696c'],
    ['#346df3', '#7ccfff', '#fff9ea', '#267ac1'],
    ['#c849af', '#fb82a9', '#ffe097', '#943583'],
];
export function Cover({ n, size = 38 }: { n: number; size?: number }) {
    const key = useId().replace(/:/g, '');
    const [a, b, c, d] = skies[n % skies.length];
    const city = n % 3 === 2;
    return (
        <svg className="art cover" width={size} height={size} viewBox="0 0 64 64" aria-hidden="true">
            <defs>
                <linearGradient id={key} x2="0" y2="1">
                    <stop stopColor={a} />
                    <stop offset=".49" stopColor={b} />
                    <stop offset=".74" stopColor={c} />
                    <stop offset="1" stopColor={a} />
                </linearGradient>
            </defs>
            <rect width="64" height="64" fill={'url(#' + key + ')'} />
            <circle cx={n % 2 ? 24 : 40} cy={n % 2 ? 30 : 21} r="16" fill="#fff" opacity=".16" />
            <circle cx={n % 2 ? 24 : 40} cy={n % 2 ? 30 : 21} r={city ? 12 : 9} fill="#fff9dc" />
            <path
                d="M6 14h5m-2.5-2.5v5m15 6h3m-1.5-1.5v3M51 8h3m-1.5-1.5v3M55 26h4m-2-2v4"
                stroke="white"
                strokeWidth="1.1"
            />
            {city ? (
                <g fill={d}>
                    <path d="M0 32h7v-8h5v19h4V30h7v5h3v10h8V38h5v-6h3v12h4V27h7v11h4V22h7v42H0Z" />
                    <path
                        d="M0 60h64M2 53h19M38 49h24M47 31h5M18 38h3M9 29h2M28 56h6"
                        strokeWidth="2"
                        stroke="#53e7ff"
                    />
                </g>
            ) : (
                <>
                    <path d="M0 40l14-9 19 13 10-7 8 2 13-9v15H0" fill={d} opacity=".55" />
                    <path d="M0 46h64v18H0" fill={b} opacity=".55" />
                    <path d="M6 49h25m4-1h21M20 52h23M28 56h10" stroke={c} strokeWidth="2" />
                    <path d="M0 36l9 3 6 8 13 4-24 2 27 8 8-5 12-3 5-8 8-2v21H0" fill={d} />
                    <path d="M0 50l18 10 24-2 22-9v15H0" fill={a} />
                </>
            )}
        </svg>
    );
}

export function EntryIcon({ entry, data, size = 36 }: { entry: Entry; data: Data; size?: number }) {
    if (entry.kind === 'rooms') return <Cover n={entry.cover} size={size} />;
    if (entry.kind === 'gifts') return <Tile gift index={entry.art} size={size} />;
    const id =
        entry.kind === 'reports'
            ? entry.target
            : entry.kind === 'orders'
              ? entry.buyer
              : entry.kind === 'posts'
                ? entry.author
                : entry.id;
    return <Tile index={data.users.find((u) => u.id === id)?.avatar ?? 6} size={size} />;
}
