import 'dart:js_interop';

@JS('planyraPush.supported')
external JSBoolean _supported();

@JS('planyraPush.prepare')
external JSPromise<JSBoolean> _prepare();

@JS('planyraPush.permission')
external JSPromise<JSString> _permission();

@JS('planyraPush.requestPermission')
external JSPromise<JSString> _requestPermission();

@JS('planyraPush.subscribe')
external JSPromise<JSString> _subscribe(JSString publicKey);

@JS('planyraPush.currentSubscription')
external JSPromise<JSString> _currentSubscription();

@JS('planyraPush.setBadge')
external JSPromise<JSBoolean> _setBadge(JSNumber count);

@JS('planyraPush.unsubscribe')
external JSPromise<JSBoolean> _unsubscribe();


@JS('planyraPush.bindSession')
external JSPromise<JSBoolean> _bindSession(JSString bindingId);

@JS('planyraPush.clearSession')
external JSPromise<JSBoolean> _clearSession();

@JS('planyraPush.syncBadge')
external JSPromise<JSBoolean> _syncBadge(
  JSString bindingId,
  JSNumber count,
  JSNumber timestamp,
);

class PlanyraPush {
  static Future<bool> syncBadge(
    String bindingId,
    int count,
    int timestamp,
  ) async =>
      (await _syncBadge(
        bindingId.toJS,
        count.toJS,
        timestamp.toJS,
      ).toDart).toDart;

  static bool supported() => _supported().toDart;

  static Future<bool> prepare() async =>
      (await _prepare().toDart).toDart;

  static Future<String> permission() async =>
      (await _permission().toDart).toDart;

  static Future<String> requestPermission() async =>
      (await _requestPermission().toDart).toDart;

  static Future<String> subscribe(String publicKey) async =>
      (await _subscribe(publicKey.toJS).toDart).toDart;

  static Future<String> currentSubscription() async =>
      (await _currentSubscription().toDart).toDart;

  static Future<bool> setBadge(int count) async =>
      (await _setBadge(count.toJS).toDart).toDart;

  static Future<bool> bindSession(String bindingId) async =>
      (await _bindSession(bindingId.toJS).toDart).toDart;

  static Future<bool> clearSession() async =>
      (await _clearSession().toDart).toDart;

  static Future<bool> unsubscribe() async =>
      (await _unsubscribe().toDart).toDart;
}
