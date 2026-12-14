'use strict';

// PLANYRA_WORKER_SESSION_BINDING

const bindingCache = 'planyra-push-binding-v1';

const bindingUrl = new URL(
    '__planyra_push_binding__',
    self.registration.scope
).href;

let bindingQueue = Promise.resolve();

// PLANYRA_BADGE_TIMESTAMP

const badgeTimestampUrl = new URL(
    '__planyra_badge_timestamp__',
    self.registration.scope
).href;

async function isCurrentBadgeTimestamp(value) {
    const cache = await caches.open(bindingCache);
    const stored = await cache.match(badgeTimestampUrl);

    const previous = stored
        ? Number(await stored.text())
        : 0;

    // Alte Clients ohne Zeitkennzeichnung werden nur
    // vor der ersten zeitlich markierten Aktualisierung erlaubt.
    if (value === undefined) {
        return previous === 0;
    }

    return Number.isSafeInteger(value) &&
        value > previous;
}

async function rememberBadgeTimestamp(value) {
    if (!Number.isSafeInteger(value)) return;

    const cache = await caches.open(bindingCache);

    await cache.put(
        badgeTimestampUrl,
        new Response(String(value))
    );
}

function serializePushOperation(operation) {
    const next = bindingQueue.then(operation);

    bindingQueue = next.catch(() => {});

    return next;
}

function validBinding(value) {
    return typeof value === 'string' &&
        /^[a-f0-9]{64}$/.test(value);
}

async function currentBinding() {
    const cache = await caches.open(bindingCache);

    const stored = await cache.match(bindingUrl);

    return stored ? await stored.text() : null;
}

self.addEventListener('message', (event) => {
    const data = event.data;

    if (!data ||
        !['PLANYRA_BIND', 'PLANYRA_UNBIND', 'PLANYRA_SYNC_BADGE'].includes(data.type)) {
        return;
    }

    const port = event.ports[0];

    if (!port) {
        return;
    }

    event.waitUntil(serializePushOperation(async () => {
        try {
            if (!event.source ||
                !event.source.url ||
                !event.source.url.startsWith(
                    self.registration.scope
                )) {
                throw new Error('Unbekannter App-Client.');
            }

            const cache = await caches.open(bindingCache);

            // PLANYRA_ATOMIC_BADGE_SYNC

            if (data.type === 'PLANYRA_SYNC_BADGE') {
                const active = await currentBinding();

                if (
                    !validBinding(data.binding_id) ||
                    active !== data.binding_id ||
                    !Number.isSafeInteger(data.count) ||
                    data.count < 0
                ) {
                    throw new Error('Badge-Sitzung ungueltig.');
                }

                if (!(await isCurrentBadgeTimestamp(
                    data.badge_timestamp
                ))) {
                    port.postMessage({success: true});
                    return;
                }

                if (data.count === 0) {
                    const notifications =
                        await self.registration.getNotifications({
                            tag: 'planyra-employee-message'
                        });

                    for (const notification of notifications) {
                        notification.close();
                    }

                    if ('clearAppBadge' in self.navigator) {
                        await self.navigator.clearAppBadge();
                    }
                } else if ('setAppBadge' in self.navigator) {
                    await self.navigator.setAppBadge(data.count);
                }

                await rememberBadgeTimestamp(
                    data.badge_timestamp
                );

                port.postMessage({success: true});
                return;
            }

            if (data.type === 'PLANYRA_BIND') {
                if (!validBinding(data.binding_id)) {
                    throw new Error('Ungueltige Push-Sitzung.');
                }

                if (await currentBinding() !== data.binding_id) {
                    await cache.delete(badgeTimestampUrl);
                }

                await cache.put(
                    bindingUrl,
                    new Response(data.binding_id)
                );
            } else {
                await cache.delete(bindingUrl);
                await cache.delete(badgeTimestampUrl);

                const notifications =
                    await self.registration.getNotifications();

                for (const notification of notifications) {
                    notification.close();
                }
            }

            if ('clearAppBadge' in self.navigator) {
                try {
                    await self.navigator.clearAppBadge();
                } catch (_) {}
            }

            port.postMessage({success: true});

        } catch (_) {
            port.postMessage({success: false});
        }
    }));
});


self.addEventListener('install', (event) => {
    event.waitUntil(self.skipWaiting());
});

self.addEventListener('activate', (event) => {
    event.waitUntil(self.clients.claim());
});

self.addEventListener('push', (event) => {
    event.waitUntil(serializePushOperation(async () => {
        let data;

        try {
            data = event.data?.json();
        } catch (_) {
            return;
        }

        if (!data || data.type !== 'employee_message') {
            return;
        }

        if (!validBinding(data.binding_id)) {
            return;
        }

        const activeBinding = await currentBinding();

        if (!activeBinding ||
            activeBinding !== data.binding_id) {
            return;
        }

        if (!(await isCurrentBadgeTimestamp(
            data.badge_timestamp
        ))) {
            return;
        }

        const count = Number(data.badge);

        if (!Number.isSafeInteger(count) || count < 1) {
            return;
        }

        if (
            Number.isSafeInteger(count) &&
            count > 0 &&
            'setAppBadge' in self.navigator
        ) {
            try {
                await self.navigator.setAppBadge(count);
            } catch (_) {}
        }

        await rememberBadgeTimestamp(
            data.badge_timestamp
        );

        await self.registration.showNotification(
            'PLANYRA',
            {
                body: 'Neue Nachricht in PLANYRA',
                icon: new URL(
                    'icons/Icon-192.png',
                    self.registration.scope
                ).href,
                tag: 'planyra-employee-message',
                renotify: true,
                data: {
                    event_id: data.event_id
                }
            }
        );
    }));
});

self.addEventListener('notificationclick', (event) => {
    event.notification.close();

    event.waitUntil((async () => {
        const windows = await self.clients.matchAll({
            type: 'window',
            includeUncontrolled: true
        });

        for (const client of windows) {
            if (
                client.url.startsWith(
                    self.registration.scope
                )
            ) {
                await client.focus();
                return;
            }
        }

        await self.clients.openWindow(
            self.registration.scope
        );
    })());
});
