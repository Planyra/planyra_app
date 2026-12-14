const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

const handlers = {};
const storage = new Map();

let badge = 0;
let notifications = [];

const scope = 'https://planyra.test/app/';

const bindingA = 'a'.repeat(64);
const bindingB = 'b'.repeat(64);

const self = {
    registration: {
        scope,

        async showNotification(title, options) {
            notifications.push({
                title,
                ...options
            });
        },

        async getNotifications() {
            return notifications.map(() => ({
                close() {
                    notifications = [];
                }
            }));
        }
    },

    navigator: {
        async setAppBadge(count) {
            badge = count;
        },

        async clearAppBadge() {
            badge = 0;
        }
    },

    addEventListener(type, handler) {
        handlers[type] = handler;
    }
};

const caches = {
    async open() {
        return {
            async match(key) {
                return storage.get(key)?.clone();
            },

            async put(key, value) {
                storage.set(key, value);
            },

            async delete(key) {
                return storage.delete(key);
            }
        };
    }
};

vm.runInNewContext(
    fs.readFileSync(
        'web/planyra_service_worker.js',
        'utf8'
    ),
    {
        self,
        caches,
        URL,
        Response,
        Promise,
        Number,
        console
    }
);

async function bind(type, bindingId, count, expected = true, timestamp) {
    let pending;
    let result;

    handlers.message({
        data: {
            type,
            binding_id: bindingId,
            count,
            badge_timestamp: timestamp
        },

        source: {
            url: scope
        },

        ports: [{
            postMessage(value) {
                result = value;
            }
        }],

        waitUntil(promise) {
            pending = promise;
        }
    });

    await pending;

    assert.equal(result.success, expected);
}

async function push(bindingId, count, timestamp) {
    let pending;

    handlers.push({
        data: {
            json() {
                return {
                    type: 'employee_message',
                    binding_id: bindingId,
                    badge: count,
                    badge_timestamp: timestamp,
                    event_id: 'test-event'
                };
            }
        },

        waitUntil(promise) {
            pending = promise;
        }
    });

    await pending;
}

(async () => {

    await push(bindingA, 1);

    assert.equal(badge, 0);
    assert.equal(notifications.length, 0);

    console.log('OK 1: Ohne Sitzung kein Badge');

    await bind('PLANYRA_BIND', bindingA);

    await push(bindingA, 1);

    assert.equal(badge, 1);
    assert.equal(notifications.length, 1);

    console.log('OK 2: Richtige Sitzung empfaengt Nachricht');

    await push(bindingB, 8);

    assert.equal(badge, 1);
    assert.equal(notifications.length, 1);

    console.log('OK 3: Fremde Sitzung wird ignoriert');

    await push(bindingA, 2);

    assert.equal(badge, 2);

    console.log('OK 4: Badge-Zaehler wird aktualisiert');

    await bind('PLANYRA_UNBIND', null);

    assert.equal(badge, 0);
    assert.equal(notifications.length, 0);

    console.log('OK 5: Abmeldung entfernt Badge');

    await push(bindingA, 4);

    assert.equal(badge, 0);
    assert.equal(notifications.length, 0);

    console.log('OK 6: Verspaetete Nachricht nach Abmeldung ignoriert');

    await bind('PLANYRA_BIND', bindingB);

    await push(bindingA, 9);

    assert.equal(badge, 0);

    await push(bindingB, 1);

    assert.equal(badge, 1);
    assert.equal(notifications.length, 1);

    console.log('OK 7: Kontowechsel funktioniert');

    console.log('');

    await bind('PLANYRA_SYNC_BADGE', bindingB, 3);

    assert.equal(badge, 3);

    console.log('OK 8: Badge-Synchronisierung funktioniert');

    await bind('PLANYRA_SYNC_BADGE', bindingB, 0);

    assert.equal(badge, 0);
    assert.equal(notifications.length, 0);

    console.log('OK 9: Gelesene Nachrichten entfernen Badge');

    await bind('PLANYRA_SYNC_BADGE', bindingA, 9, false);

    assert.equal(badge, 0);

    console.log('OK 10: Fremde Badge-Synchronisierung abgelehnt');

    await bind('PLANYRA_SYNC_BADGE', bindingB, -1, false);

    assert.equal(badge, 0);

    console.log('OK 11: Ungueltiger Zaehler abgelehnt');

    await bind('PLANYRA_UNBIND', null);

    await bind('PLANYRA_SYNC_BADGE', bindingB, 8, false);

    assert.equal(badge, 0);

    console.log('OK 12: Keine Synchronisierung nach Abmeldung');


    await bind('PLANYRA_BIND', bindingB);

    await push(bindingB, 2, 1000);
    assert.equal(badge, 2);

    await bind('PLANYRA_SYNC_BADGE', bindingB, 0, true, 2000);
    assert.equal(badge, 0);

    await push(bindingB, 2, 1500);
    assert.equal(badge, 0);
    assert.equal(notifications.length, 0);

    console.log('OK 13: Verspaetetes Badge ignoriert');

    await push(bindingB, 1, 3000);
    assert.equal(badge, 1);

    console.log('OK 14: Neuere Nachricht akzeptiert');

    await bind('PLANYRA_UNBIND', null);
    await bind('PLANYRA_BIND', bindingA);

    await push(bindingA, 1, 1000);
    assert.equal(badge, 1);

    console.log('OK 15: Zeitkennzeichnung nach Kontowechsel');

    console.log('ALLE 15 SERVICE-WORKER-TESTS BESTANDEN');



})().catch(error => {
    console.error(error);
    process.exitCode = 1;
});
