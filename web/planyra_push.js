'use strict';

window.planyraPush = (() => {
    let registration = null;

    function supported() {
        return window.isSecureContext &&
            'serviceWorker' in navigator &&
            'PushManager' in window &&
            'Notification' in window;
    }

    async function prepare() {
        if (!supported()) {
            return false;
        }

        const url = new URL(
            'planyra_service_worker.js',
            document.baseURI
        );

        registration = await navigator.serviceWorker.register(
            url.href,
            {
                scope: new URL('.', url).href,
                updateViaCache: 'none'
            }
        );

        await activeWorker();

        return true;
    }


    // PLANYRA_SESSION_BRIDGE

    async function activeWorker() {
        const url = new URL(
            'planyra_service_worker.js',
            document.baseURI
        );

        const scope = new URL('.', url).href;

        const deadline = Date.now() + 10000;

        while (Date.now() < deadline) {
            const current =
                await navigator.serviceWorker.getRegistration(scope);

            if (
                current &&
                current.scope === scope &&
                current.active &&
                current.active.scriptURL === url.href &&
                current.active.state === 'activated'
            ) {
                registration = current;
                return current.active;
            }

            await new Promise(
                resolve => setTimeout(resolve, 100)
            );
        }

        throw new Error('PLANYRA Service Worker nicht bereit.');
    }

    async function sendBindingCommand(type, bindingId, count, timestamp) {
        const worker = await activeWorker();

        return new Promise((resolve, reject) => {
            const channel = new MessageChannel();

            const timer = setTimeout(() => {
                channel.port1.close();
                reject(new Error('Push-Sitzung nicht bestaetigt.'));
            }, 5000);

            channel.port1.onmessage = (event) => {
                clearTimeout(timer);
                channel.port1.close();

                resolve(event.data?.success === true);
            };

            try {
                worker.postMessage(
                    {
                        type,
                        binding_id: bindingId,
                        count,
                        badge_timestamp: timestamp
                    },
                    [channel.port2]
                );
            } catch (error) {
                clearTimeout(timer);
                channel.port1.close();
                reject(error);
            }
        });
    }

    async function bindSession(bindingId) {
        if (
            typeof bindingId !== 'string' ||
            !/^[a-f0-9]{64}$/.test(bindingId)
        ) {
            return false;
        }

        return sendBindingCommand(
            'PLANYRA_BIND',
            bindingId
        );
    }

    async function syncBadge(bindingId, count, timestamp) {
        if (
            typeof bindingId !== 'string' ||
            !/^[a-f0-9]{64}$/.test(bindingId) ||
            !Number.isSafeInteger(count) ||
            count < 0
        ) {
            return false;
        }

        return sendBindingCommand(
            'PLANYRA_SYNC_BADGE',
            bindingId,
            count,
            timestamp
        );
    }

    async function clearSession() {
        try {
            const url = new URL(
                'planyra_service_worker.js',
                document.baseURI
            );

            const scope = new URL('.', url).href;

            const current =
                await navigator.serviceWorker.getRegistration(scope);

            if (
                current &&
                current.scope === scope &&
                current.active &&
                current.active.scriptURL === url.href
            ) {
                const cleared = await sendBindingCommand(
                    'PLANYRA_UNBIND',
                    null
                );

                if (cleared) {
                    return true;
                }
            }

        } catch (_) {}

        // Lokaler Fallback fuer die Sitzungskennung.
        try {
            const cache = await caches.open(
                'planyra-push-binding-v1'
            );

            const bindingUrl = new URL(
                '__planyra_push_binding__',
                document.baseURI
            ).href;

            await cache.delete(bindingUrl);

            return !(await cache.match(bindingUrl));

        } catch (_) {
            return false;
        }
    }

    function decodeKey(value) {
        const padding = '='.repeat(
            (4 - value.length % 4) % 4
        );

        const base64 = (value + padding)
            .replace(/-/g, '+')
            .replace(/_/g, '/');

        return Uint8Array.from(
            atob(base64),
            character => character.charCodeAt(0)
        );
    }

    async function permission() {
        if (!supported()) {
            return 'unsupported';
        }

        return Notification.permission;
    }

    async function requestPermission() {
        if (!supported()) {
            return 'unsupported';
        }

        return Notification.requestPermission();
    }

    async function subscribe(publicKey) {
        if (!registration || !registration.active) {
            throw new Error('Service Worker nicht bereit.');
        }

        if (Notification.permission !== 'granted') {
            throw new Error('Keine Benachrichtigungsfreigabe.');
        }

        const key = decodeKey(publicKey);

        let subscription =
            await registration.pushManager.getSubscription();

        if (subscription) {
            const previousKey =
                subscription.options.applicationServerKey;

            const matches = previousKey &&
                new Uint8Array(previousKey).length === key.length &&
                new Uint8Array(previousKey).every(
                    (value, index) => value === key[index]
                );

            if (!matches) {
                await subscription.unsubscribe();
                subscription = null;
            }
        }

        if (!subscription) {
            subscription = await registration.pushManager.subscribe({
                userVisibleOnly: true,
                applicationServerKey: key
            });
        }

        return JSON.stringify(subscription.toJSON());
    }

    // PLANYRA_RESTORE_SUBSCRIPTION

    async function currentSubscription() {
        if (!supported()) {
            return '';
        }

        const url = new URL(
            'planyra_service_worker.js',
            document.baseURI
        );

        const scope = new URL('.', url).href;

        const existing =
            await navigator.serviceWorker.getRegistration(
                scope
            );

        if (
            !existing ||
            existing.scope !== scope ||
            !existing.active ||
            existing.active.scriptURL !== url.href
        ) {
            registration = null;
            return '';
        }

        registration = existing;

        const subscription =
            await registration.pushManager.getSubscription();

        return subscription
            ? JSON.stringify(subscription.toJSON())
            : '';
    }

    async function setBadge(value) {
        const count = Number(value);

        if (!Number.isSafeInteger(count) || count < 0) {
            return false;
        }

        // PLANYRA_CLEAR_READ_NOTIFICATIONS

        if (count === 0) {
            try {
                const url = new URL(
                    'planyra_service_worker.js',
                    document.baseURI
                );

                const scope = new URL('.', url).href;

                const existing =
                    await navigator.serviceWorker.getRegistration(scope);

                if (
                    existing &&
                    existing.scope === scope &&
                    existing.active &&
                    existing.active.scriptURL === url.href
                ) {
                    const notifications =
                        await existing.getNotifications({
                            tag: 'planyra-employee-message'
                        });

                    for (const notification of notifications) {
                        notification.close();
                    }
                }
            } catch (_) {}
        }

        try {
            if (
                count === 0 &&
                'clearAppBadge' in navigator
            ) {
                await navigator.clearAppBadge();
                return true;
            }

            if (
                count > 0 &&
                'setAppBadge' in navigator
            ) {
                await navigator.setAppBadge(count);
                return true;
            }
        } catch (_) {
            return false;
        }

        return false;
    }

    // PLANYRA_PUSH_LOGOUT_V2

    async function unsubscribe() {
        let removed = await clearSession();

        try {
            if ('serviceWorker' in navigator) {
                const url = new URL(
                    'planyra_service_worker.js',
                    document.baseURI
                );

                const existing =
                    await navigator.serviceWorker.getRegistration(
                        new URL('.', url).href
                    );

                if (
                    existing &&
                    existing.active &&
                    existing.active.scriptURL === url.href
                ) {
                    const subscription =
                        await existing.pushManager.getSubscription();

                    if (subscription) {
                        try {
                            await subscription.unsubscribe();

                            const remaining =
                                await existing.pushManager
                                    .getSubscription();

                            removed = removed && !remaining;

                        } catch (_) {
                            removed = false;
                        }
                    }

                    const notifications =
                        await existing.getNotifications();

                    for (const notification of notifications) {
                        notification.close();
                    }
                }
            }

        } finally {
            registration = null;
            await setBadge(0);
        }

        return removed;
    }

    return {
        supported,
        prepare,
        permission,
        requestPermission,
        subscribe,
        currentSubscription,
        setBadge,
        bindSession,
        syncBadge,
        clearSession,
        unsubscribe
    };
})();
