class PlanyraPush {
  static Future<bool> syncBadge(
    String bindingId,
    int count,
    int timestamp,
  ) async => false;

  static bool supported() => false;

  static Future<bool> prepare() async => false;

  static Future<String> permission() async => 'unsupported';

  static Future<String> requestPermission() async => 'unsupported';

  static Future<String> subscribe(String publicKey) async => '';

  static Future<String> currentSubscription() async => '';

  static Future<bool> setBadge(int count) async => false;

  static Future<bool> bindSession(String bindingId) async => false;

  static Future<bool> clearSession() async => true;

  static Future<bool> unsubscribe() async => true;
}
