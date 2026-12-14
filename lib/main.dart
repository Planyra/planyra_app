import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'task_photos.dart';
import 'services/app_language.dart';
import 'services/planyra_push.dart';

/// ------------------------------------------------------------
/// Umgebung auswählen
///
/// production = https://planyra.de
/// staging   = https://staging.planyra.de
/// ------------------------------------------------------------

const String appEnvironment = String.fromEnvironment(
  'ENV',
  defaultValue: 'production',
);

const bool isProduction = appEnvironment == 'production';

const String localApiBaseUrl = String.fromEnvironment(
  'LOCAL_API_URL',
  defaultValue: 'http://127.0.0.1:8000/api/employee',
);

const String apiBaseUrl = appEnvironment == 'local'
    ? localApiBaseUrl
    : isProduction
    ? 'https://planyra.de/api/employee'
    : 'https://staging.planyra.de/api/employee';

const FlutterSecureStorage secureStorage = FlutterSecureStorage();

const String employeeTokenKey = appEnvironment == 'local'
    ? 'employee_token_local'
    : isProduction
    ? 'employee_token'
    : 'employee_token_staging';

const planyraBlue = Color(0xFF2563EB);
const planyraGreen = Color(0xFF16A34A);
const softBlue = Color(0xFFEFF6FF);
const softGreen = Color(0xFFECFDF5);

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  static const Color black = Color(0xFF07142D);
  static const Color blue = Color(0xFF2563EB);
  static const Color green = Color(0xFF15943A);
  static const Color red = Color(0xFFF2333A);
  static const Color background = Color(0xFFF5F7FA);
  static const Color muted = Color(0xFF667085);
  static const Color line = Color(0xFFE5EAF2);

  Future<String?> loadSavedToken() async {
    return secureStorage.read(key: employeeTokenKey);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PLANYRA',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        scaffoldBackgroundColor: background,
        colorSchemeSeed: blue,
        fontFamily: 'Arial',
      ),
      home: FutureBuilder<String?>(
        future: loadSavedToken(),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
          }

          final token = snapshot.data;

          if (token != null && token.isNotEmpty) {
            return TimeScreen(token: token);
          }

          return const LoginScreen();
        },
      ),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final loginController = TextEditingController();
  final passwordController = TextEditingController();

  bool isLoading = false;
  String error = '';

  Future<void> login() async {
    setState(() {
      isLoading = true;
      error = '';
    });

    try {
      final response = await http.post(
        Uri.parse('$apiBaseUrl/login'),
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
        body: jsonEncode({
          'login': loginController.text.trim(),
          'password': passwordController.text,
        }),
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        final String? token = data['token']?.toString();

        if (token == null || token.isEmpty) {
          setState(() {
            error = 'Das Backend hat keinen gültigen Token zurückgegeben.';
          });
          return;
        }

        await secureStorage.write(key: employeeTokenKey, value: token);

        if (!mounted) return;

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => TimeScreen(token: token)),
        );
      } else {
        setState(() {
          error =
              'Login fehlgeschlagen: ${response.statusCode} ${response.body}';
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = 'Keine Verbindung zum Backend: $e';
      });
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    loginController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Image.asset('assets/logo_login.png', width: 118),

                const SizedBox(height: 28),

                const Text(
                  'Willkommen zurück!',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: MyApp.black,
                  ),
                ),

                const SizedBox(height: 8),

                const Text(
                  'Melde dich an, um fortzufahren.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15, color: MyApp.muted),
                ),

                const SizedBox(height: 30),

                TextField(
                  controller: loginController,
                  decoration: InputDecoration(
                    labelText: 'E-Mail',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),

                const SizedBox(height: 16),

                TextField(
                  controller: passwordController,
                  obscureText: true,
                  decoration: InputDecoration(
                    labelText: 'Passwort',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                SizedBox(
                  width: double.infinity,
                  height: 58,
                  child: ElevatedButton(
                    onPressed: isLoading ? null : login,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: MyApp.blue,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                    ),
                    child: Text(
                      isLoading ? 'Lädt...' : 'Einloggen',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),

                if (error.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                    error,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.red),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class TimeScreen extends StatefulWidget {
  final String token;

  const TimeScreen({super.key, required this.token});

  @override
  State<TimeScreen> createState() => _TimeScreenState();
}

class _TimeScreenState extends State<TimeScreen> with WidgetsBindingObserver {
  final AppLanguage appLanguage = AppLanguage();

  DateTime? _lastLanguageRefresh;
  bool _languageRefreshRunning = false;

  Future<void> refreshLanguageSettings({bool force = false}) async {
    if (!mounted || _languageRefreshRunning || widget.token.trim().isEmpty) {
      return;
    }

    final now = DateTime.now();
    final lastRefresh = _lastLanguageRefresh;

    if (!force &&
        lastRefresh != null &&
        now.difference(lastRefresh).inSeconds < 60) {
      return;
    }

    _languageRefreshRunning = true;
    _lastLanguageRefresh = now;

    try {
      await appLanguage.load(baseUrl: apiBaseUrl, token: widget.token);
    } finally {
      _languageRefreshRunning = false;
    }
  }

  String uiText(String key, String original) {
    return appLanguage.translate(key, original);
  }

  Widget originalContentButton(dynamic order) {
    if (!appLanguage.enabled || appLanguage.language == 'de' || order is! Map) {
      return const SizedBox.shrink();
    }

    final originals = <String>[];

    void addOriginal(dynamic item, String field, {dynamic parentOrder}) {
      if (item is! Map) return;

      final original = item[field]?.toString();

      final translated = translatedContent(
        item,
        field,
        parentOrder: parentOrder,
      );

      if (original != null &&
          original.trim().isNotEmpty &&
          translated != null &&
          translated != original) {
        originals.add(original);
      }
    }

    addOriginal(order, 'object_name');
    addOriginal(order, 'special_object_name');
    addOriginal(order, 'title');
    addOriginal(order, 'description');

    final tasks = order['tasks'];

    if (tasks is List) {
      for (final task in tasks) {
        addOriginal(task, 'name', parentOrder: order);

        addOriginal(task, 'description', parentOrder: order);
      }
    }

    if (originals.isEmpty) {
      return const SizedBox.shrink();
    }

    return TextButton.icon(
      icon: const Icon(Icons.translate_rounded, size: 18),
      label: Text(
        uiText('show_original', 'Original anzeigen'),
        textDirection: appLanguage.textDirection,
      ),
      onPressed: () {
        showDialog<void>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(
              uiText('show_original', 'Original anzeigen'),
              textDirection: appLanguage.textDirection,
            ),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (int i = 0; i < originals.length; i++) ...[
                      if (i > 0) const Divider(),
                      SelectableText(
                        originals[i],
                        textDirection: TextDirection.ltr,
                        style: const TextStyle(
                          fontSize: 16,
                          color: MyApp.black,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      },
    );
  }

  String? translatedContent(
    dynamic item,
    String field, {
    dynamic parentOrder,
    bool showOriginal = false,
  }) {
    if (item is! Map) return null;

    final original = item[field]?.toString();

    if (!appLanguage.enabled || showOriginal) {
      return original;
    }

    final languageContext = parentOrder ?? item;

    if (languageContext is! Map ||
        languageContext['translation_language'] != appLanguage.language) {
      return original;
    }

    final translations = item['translations'];

    if (translations is Map) {
      final translated = translations[field];

      if (translated is String && translated.trim().isNotEmpty) {
        return translated;
      }
    }

    return original;
  }

  void onLanguageChanged() {
    if (mounted) setState(() {});
  }

  final ValueNotifier<bool> photoDocumentationEnabled = ValueNotifier(false);
  int _photoModuleRequest = 0;

  // PLANYRA_PUSH_FLUTTER_START

  bool _pushModuleEnabled = false;
  bool _pushAvailable = false;
  bool _pushBusy = false;
  bool _pushLoggingOut = false;

  int _pushModuleRequest = 0;

  String? _pushPublicKey;

  // Registrierung bleibt bis zum Abschluss
  // der sicheren Kontozuordnung gesperrt.
  static const bool _pushRegistrationReady = true;

  Future<void> loadPushModule() async {
    if (!mounted || _pushLoggingOut) return;

    final request = ++_pushModuleRequest;
    final token = widget.token;

    bool valid() =>
        mounted &&
        !_pushLoggingOut &&
        request == _pushModuleRequest &&
        token == widget.token;

    try {
      bool supported = false;

      try {
        supported = PlanyraPush.supported();
      } catch (_) {
        debugPrint('Push-Unterstuetzung nicht ermittelbar.');
      }

      final response = await http.get(
        Uri.parse('$apiBaseUrl/me'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (!valid()) return;

      bool enabled = false;

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        enabled = data is Map &&
            data['push_notifications_enabled'] == true;
      }

      if (!enabled) {
        setState(() {
          _pushAvailable = supported;
          _pushModuleEnabled = false;
          _pushPublicKey = null;
        });

        return;
      }

      final configuration = await http.get(
        Uri.parse('$apiBaseUrl/push/config'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 10));

      if (!valid()) return;

      String? publicKey;

      if (configuration.statusCode == 200) {
        final data = jsonDecode(configuration.body);

        if (data is Map && data['public_key'] is String) {
          publicKey = data['public_key'] as String;
        }
      }

      setState(() {
        _pushAvailable = supported;
        _pushModuleEnabled = true;
        _pushPublicKey = publicKey;
      });

    } catch (_) {
      if (!valid()) return;

      setState(() {
        _pushModuleEnabled = false;
        _pushPublicKey = null;
      });
    }
  }

  // PLANYRA_DEVICE_ACTIVATION

  Future<void> activatePushNotifications() async {
    if (!mounted ||
        _pushBusy ||
        _pushLoggingOut ||
        !_pushModuleEnabled) {
      return;
    }

    if (!_pushAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Push wird auf diesem Geraet momentan nicht erkannt. '
            'Bitte PLANYRA als installierte App oeffnen.',
          ),
        ),
      );
      return;
    }

    if (!_pushRegistrationReady) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Benachrichtigungen werden derzeit eingerichtet.',
          ),
        ),
      );
      return;
    }

    final publicKey = _pushPublicKey;

    if (publicKey == null || publicKey.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Push-Konfiguration konnte nicht geladen werden.',
          ),
        ),
      );
      return;
    }

    final token = widget.token;

    bool valid() =>
        mounted &&
        !_pushLoggingOut &&
        _pushModuleEnabled &&
        widget.token == token;

    setState(() {
      _pushBusy = true;
    });

    String? registeredEndpoint;
    bool subscribed = false;

    try {
      // Berechtigung direkt aus der Benutzeraktion anfordern.
      final permission =
          await PlanyraPush.requestPermission();

      if (!valid()) return;

      if (permission != 'granted') {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Benachrichtigungen wurden nicht erlaubt.',
            ),
          ),
        );
        return;
      }

      final prepared = await PlanyraPush.prepare()
          .timeout(const Duration(seconds: 15));

      if (!valid()) return;

      if (!prepared) {
        throw StateError('Service Worker nicht bereit.');
      }

      final subscription = await PlanyraPush.subscribe(publicKey)
          .timeout(const Duration(seconds: 15));

      subscribed = true;

      if (!valid()) {
        throw StateError('Sitzung nicht mehr aktiv.');
      }

      final subscriptionData = jsonDecode(subscription);

      if (subscriptionData is! Map ||
          subscriptionData['endpoint'] is! String) {
        throw StateError('Ungueltige Geräteregistrierung.');
      }

      registeredEndpoint =
          subscriptionData['endpoint'] as String;

      final response = await http.put(
        Uri.parse('$apiBaseUrl/push/subscription'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: subscription,
      ).timeout(const Duration(seconds: 15));

      if (!valid()) {
        throw StateError('Sitzung nicht mehr aktiv.');
      }

      if (response.statusCode != 200) {
        throw StateError(
          'Geräteregistrierung nicht bestaetigt.',
        );
      }

      final data = jsonDecode(response.body);

      if (data is! Map ||
          data['success'] != true ||
          data['registered'] != true ||
          data['binding_id'] is! String) {
        throw StateError('Ungueltige Registrierungsantwort.');
      }

      final bindingId = data['binding_id'] as String;

      final bound = await PlanyraPush.bindSession(bindingId)
          .timeout(const Duration(seconds: 15));

      if (!bound || !valid()) {
        throw StateError('Sitzungszuordnung fehlgeschlagen.');
      }

      await syncPushBadge(force: true);

      if (!mounted || !valid()) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Benachrichtigungen wurden aktiviert.',
          ),
        ),
      );

    } catch (_) {

      if (registeredEndpoint != null) {
        try {
          await http.delete(
            Uri.parse('$apiBaseUrl/push/subscription'),
            headers: {
              'Authorization': 'Bearer $token',
              'Accept': 'application/json',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({
              'endpoint': registeredEndpoint,
            }),
          ).timeout(const Duration(seconds: 5));
        } catch (_) {}
      }

      if (subscribed && valid()) {
        try {
          await PlanyraPush.unsubscribe()
              .timeout(const Duration(seconds: 8));
        } catch (_) {}
      }

      if (valid()) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Benachrichtigungen konnten nicht aktiviert werden.',
            ),
          ),
        );
      }

    } finally {
      if (mounted &&
          !_pushLoggingOut &&
          widget.token == token) {
        setState(() {
          _pushBusy = false;
        });
      }
    }
  }


  // PLANYRA_BADGE_SYNC

  bool _pushBadgeSyncRunning = false;

  DateTime? _lastPushBadgeSync;

  // PLANYRA_VERIFIED_BADGE_SYNC

  bool _pushBadgeSyncPending = false;

  Future<void> syncPushBadge({
    bool force = false,
  }) async {
    if (!mounted ||
        _pushLoggingOut ||
        !_pushRegistrationReady) {
      return;
    }

    if (_pushBadgeSyncRunning) {
      if (force) _pushBadgeSyncPending = true;
      return;
    }

    final lastSync = _lastPushBadgeSync;

    if (!force &&
        lastSync != null &&
        DateTime.now().difference(lastSync).inSeconds < 30) {
      return;
    }

    final token = widget.token;

    bool valid() =>
        mounted &&
        !_pushLoggingOut &&
        widget.token == token;

    _pushBadgeSyncRunning = true;
    _lastPushBadgeSync = DateTime.now();

    try {
      if (!PlanyraPush.supported()) return;

      final permission = await PlanyraPush.permission();

      if (!valid() || permission != 'granted') return;

      final subscription =
          await PlanyraPush.currentSubscription()
              .timeout(const Duration(seconds: 10));

      if (!valid() || subscription.isEmpty) return;

      final subscriptionData = jsonDecode(subscription);

      if (subscriptionData is! Map ||
          subscriptionData['endpoint'] is! String) {
        return;
      }

      final response = await http.post(
        Uri.parse('$apiBaseUrl/push/status'),
        headers: {
          'Authorization': 'Bearer $token',
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'endpoint': subscriptionData['endpoint'],
        }),
      ).timeout(const Duration(seconds: 10));

      if (!valid()) return;

      if (response.statusCode != 200) return;

      final data = jsonDecode(response.body);

      if (data is! Map) return;

      if (data['enabled'] != true) {
        // PLANYRA_DISABLED_MODULE_CLEANUP

        await PlanyraPush.clearSession()
            .timeout(const Duration(seconds: 15));

        if (!valid()) return;

        await PlanyraPush.setBadge(0)
            .timeout(const Duration(seconds: 5));

        if (!valid()) return;

        setState(() {
          _pushModuleEnabled = false;
          _pushPublicKey = null;
        });
        return;
      }

      if (data['registered'] != true) return;

      final bindingId = data['binding_id'];
      final count = data['push_unread_count'];
      final timestamp = data['badge_timestamp'];

      if (timestamp is! int || timestamp <= 0) return;

      if (bindingId is! String ||
          !RegExp(r'^[a-f0-9]{64}$').hasMatch(bindingId) ||
          count is! int ||
          count < 0) {
        return;
      }

      if (!valid()) return;

      await PlanyraPush.syncBadge(bindingId, count, timestamp)
          .timeout(const Duration(seconds: 15));

    } catch (_) {
      debugPrint(
        'Push-Badge konnte nicht synchronisiert werden.',
      );
    } finally {
      _pushBadgeSyncRunning = false;

      final pending = _pushBadgeSyncPending;
      _pushBadgeSyncPending = false;

      if (pending && mounted && !_pushLoggingOut) {
        await syncPushBadge(force: true);
      }
    }
  }

  // PLANYRA_PUSH_FLUTTER_END


  int _selectedNavigationIndex = 0;
  Timer? _refreshTimer;
  Timer? _clockTimer;
  bool _isAutoRefreshing = false;
  static const int calendarStartHour = 5;
  static const int calendarEndHour = 18;

  static const double calendarHourHeight = 72;
  static const double timeColumnWidth = 34;

  bool isRunning = false;
  bool isPaused = false;
  bool isLoading = true;

  DateTime? startedAt;
  int workedSecondsToday = 0;
  int serverWorkedSecondsToday = 0;

  Map<String, dynamic>? runningEntry;
  Map<String, dynamic>? runningOrderTime;
  int serverOrderSeconds = 0;
  DateTime? serverOrderSecondsSyncedAt;

  List<dynamic> orders = [];
  Map<String, dynamic>? selectedOrder;

  List<dynamic> weekOrders = [];
  List<dynamic> weekDayStatuses = [];
  List<dynamic> historyOrders = [];

  bool isWeekLoading = false;
  bool isHistoryLoading = false;

  int selectedOrdersTab = 0;

  late DateTime selectedWeekStart;

  final TextEditingController customerSearchController =
      TextEditingController();

  String customerSearch = '';

  final TextEditingController historySearchController = TextEditingController();

  String historySearch = '';

  final Set<dynamic> expandedOrders = {};

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    selectedWeekStart = startOfWeek(DateTime.now());

    appLanguage.addListener(onLanguageChanged);

    appLanguage.load(baseUrl: apiBaseUrl, token: widget.token);

    loadAll();
    loadPushModule();
    syncPushBadge(force: true);

    _clockTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;

      int seconds = serverWorkedSecondsToday;

      if (isRunning && startedAt != null) {
        seconds += DateTime.now().difference(startedAt!).inSeconds;
      }

      setState(() {
        workedSecondsToday = seconds;
      });
    });

    _refreshTimer = Timer.periodic(const Duration(seconds: 5), (_) {
      refreshAppDataSilently();
      refreshLanguageSettings();
      syncPushBadge();
    });
  }

  @override
  void didUpdateWidget(covariant TimeScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.token != widget.token) {
      _pushModuleRequest++;
      _pushModuleEnabled = false;
      _pushPublicKey = null;
      loadPushModule();
      _lastLanguageRefresh = null;
      appLanguage.reset();

      appLanguage.load(baseUrl: apiBaseUrl, token: widget.token);
      _photoModuleRequest++;
      photoDocumentationEnabled.value = false;
    }
  }

  Future<void> loadPhotoModule() async {
    final request = ++_photoModuleRequest;
    photoDocumentationEnabled.value = false;

    void setEnabled(bool enabled) {
      if (mounted && request == _photoModuleRequest) {
        photoDocumentationEnabled.value = enabled;
      }
    }

    void log(String message) {
      if (kDebugMode) debugPrint('Fotomodul: $message');
    }

    if (widget.token.trim().isEmpty) {
      log('Kein Mitarbeiter-Token vorhanden.');
      setEnabled(false);
      return;
    }
    log('Mitarbeiter-Token vorhanden; Gültigkeit wird durch /me geprüft.');
    try {
      final response = await http.get(
        Uri.parse('$apiBaseUrl/me'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
          'Accept': 'application/json',
        },
      );
      log('/me HTTP ${response.statusCode}');
      if (response.statusCode != 200) {
        log(
          response.statusCode == 401 || response.statusCode == 403
              ? 'Authentifizierung oder Berechtigung fehlgeschlagen.'
              : 'API-Anfrage fehlgeschlagen.',
        );
        setEnabled(false);
        return;
      }
      final data = jsonDecode(response.body);
      if (data is! Map || data['photo_documentation_enabled'] is! bool) {
        log('Ungültiges Antwortformat für den Modulstatus.');
        setEnabled(false);
        return;
      }
      final enabled = data['photo_documentation_enabled'] as bool;
      log(
        'Authentifizierung erfolgreich; Modul ${enabled ? 'aktiv' : 'inaktiv'}.',
      );
      setEnabled(enabled);
    } on FormatException {
      log('Ungültiges JSON in der API-Antwort.');
      setEnabled(false);
    } on http.ClientException {
      log('Netzwerk- oder Transportfehler.');
      setEnabled(false);
    } catch (_) {
      log('Unerwarteter Fehler bei der Modulabfrage.');
      setEnabled(false);
    }
  }

  Future<void> refreshAppDataSilently() async {
    if (!mounted || _isAutoRefreshing) return;

    _isAutoRefreshing = true;

    try {
      await Future.wait([
        loadCurrent(),
        loadCurrentOrderTime(),
        loadOrders(),
        loadWeekOrders(silent: true),
      ]);
    } catch (e) {
      debugPrint('Fehler bei automatischer Aktualisierung: $e');
    } finally {
      _isAutoRefreshing = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);

    if (state == AppLifecycleState.resumed) {
      loadPushModule();
      syncPushBadge(force: true);
      refreshAppDataSilently();
      refreshLanguageSettings(force: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);

    _clockTimer?.cancel();
    _refreshTimer?.cancel();
    _photoModuleRequest++;
    photoDocumentationEnabled.dispose();

    appLanguage.removeListener(onLanguageChanged);
    appLanguage.dispose();
    customerSearchController.dispose();
    historySearchController.dispose();

    super.dispose();
  }

  Future<void> logout() async {
    // PLANYRA_SECURE_PUSH_LOGOUT

    if (_pushLoggingOut) return;

    _pushLoggingOut = true;
    _pushModuleRequest++;
    _pushModuleEnabled = false;
    _pushPublicKey = null;

    _refreshTimer?.cancel();
    _clockTimer?.cancel();

    final logoutToken = widget.token;

    try {
      if (PlanyraPush.supported()) {
        final removed = await PlanyraPush.unsubscribe()
            .timeout(const Duration(seconds: 8));

        if (!removed) {
          debugPrint('Push-Registrierung nicht vollstaendig entfernt.');
        }
      }
    } catch (_) {
      debugPrint('Lokale Push-Abmeldung fehlgeschlagen.');
    }

    try {
      final response = await http.post(
        Uri.parse('$apiBaseUrl/logout'),
        headers: {
          'Authorization': 'Bearer $logoutToken',
          'Accept': 'application/json',
        },
      ).timeout(const Duration(seconds: 8));

      if (response.statusCode != 200 &&
          response.statusCode != 204 &&
          response.statusCode != 401) {
        debugPrint('Serverseitige Abmeldung nicht bestaetigt.');
      }
    } catch (_) {
      debugPrint('Serverseitige Abmeldung nicht erreichbar.');
    }

    try {
      if (PlanyraPush.supported()) {
        await PlanyraPush.setBadge(0)
            .timeout(const Duration(seconds: 3));
      }
    } catch (_) {
      debugPrint('Badge konnte nicht entfernt werden.');
    }

    appLanguage.reset();
    await secureStorage.delete(key: employeeTokenKey);

    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  Future<void> loadAll() async {
    setState(() {
      isLoading = true;
    });

    await loadCurrent();
    await loadCurrentOrderTime();
    await loadOrders();

    if (mounted) {
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> loadCurrent() async {
    try {
      final response = await http.get(
        Uri.parse('$apiBaseUrl/time/current'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
          'Accept': 'application/json',
        },
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);
        final dynamic entry = data['time_entry'];

        final dynamic workedSecondsRaw = data['worked_seconds_today'] ?? 0;

        final int workedSeconds = workedSecondsRaw is int
            ? workedSecondsRaw
            : int.tryParse(workedSecondsRaw.toString()) ?? 0;

        DateTime? parsedStartedAt;

        if (entry != null && entry['started_at'] != null) {
          parsedStartedAt = DateTime.tryParse(
            entry['started_at'].toString(),
          )?.toLocal();
        }

        setState(() {
          isRunning = data['running'] == true;
          isPaused = data['is_break'] == true;
          runningEntry = entry;

          serverWorkedSecondsToday = workedSeconds;
          startedAt = parsedStartedAt;
        });
      } else if (response.statusCode == 401) {
        await logout();
      }
    } catch (e) {
      if (!mounted) return;

      debugPrint('Fehler bei loadCurrent: $e');
    }
  }

  Future<void> loadCurrentOrderTime() async {
    try {
      final response = await http.get(
        Uri.parse('$apiBaseUrl/orders/time/current'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
          'Accept': 'application/json',
        },
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);

        final int seconds = parseInteger(
          data['seconds'] ?? data['duration_seconds'],
          fallback: 0,
        );

        setState(() {
          runningOrderTime = data['order_time_segment'];
          serverOrderSeconds = seconds;
          serverOrderSecondsSyncedAt = DateTime.now();
        });
      } else if (response.statusCode == 401) {
        await logout();
      }
    } catch (e) {
      if (!mounted) return;

      debugPrint('Fehler bei loadCurrentOrderTime: $e');
    }
  }

  Future<void> loadOrders() async {
    try {
      final response = await http.get(
        Uri.parse('$apiBaseUrl/orders/today'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
          'Accept': 'application/json',
        },
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);

        setState(() {
          orders = data['orders'] ?? [];
        });
      } else if (response.statusCode == 401) {
        await logout();
      }
    } catch (e) {
      if (!mounted) return;

      debugPrint('Fehler bei loadOrders: $e');
    }
  }

  Future<void> loadWeekOrders({bool silent = false}) async {
    if (!mounted) return;

    if (!silent) {
      setState(() {
        isWeekLoading = true;
      });
    }

    final String weekStart = selectedWeekStart.toIso8601String().substring(
      0,
      10,
    );

    try {
      final response = await http.get(
        Uri.parse('$apiBaseUrl/orders/week?week_start=$weekStart'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
          'Accept': 'application/json',
        },
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);

        final List<dynamic> newWeekOrders = data['orders'] ?? [];

        final List<dynamic> newWeekDayStatuses = data['day_statuses'] ?? [];

        setState(() {
          weekOrders = newWeekOrders;
          weekDayStatuses = newWeekDayStatuses;
        });
      } else if (response.statusCode == 401) {
        await logout();
      } else if (!silent) {
        setState(() {
          weekOrders = [];
          weekDayStatuses = [];
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              uiText(
                    'week_orders_load_failed',
                    'Wochenaufträge konnten nicht geladen werden',
                  ) +
                  ': ${response.statusCode}',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;

      debugPrint('Fehler bei loadWeekOrders: $e');

      if (!silent) {
        setState(() {
          weekOrders = [];
          weekDayStatuses = [];
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              uiText(
                    'week_orders_error',
                    'Fehler beim Laden der Wochenaufträge',
                  ) +
                  ': $e',
            ),
          ),
        );
      }
    } finally {
      if (mounted && !silent) {
        setState(() {
          isWeekLoading = false;
        });
      }
    }
  }

  Future<void> loadOrderHistory() async {
    if (!mounted) return;

    setState(() {
      isHistoryLoading = true;
    });

    try {
      final response = await http.get(
        Uri.parse('$apiBaseUrl/orders/history'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
          'Accept': 'application/json',
        },
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);

        setState(() {
          historyOrders = data['orders'] ?? [];
        });
      } else if (response.statusCode == 401) {
        await logout();
      } else {
        setState(() {
          historyOrders = [];
        });

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              uiText(
                    'history_load_failed',
                    'Historie konnte nicht geladen werden',
                  ) +
                  ': ${response.statusCode}',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        historyOrders = [];
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            uiText('history_error', 'Fehler beim Laden der Historie') + ': $e',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          isHistoryLoading = false;
        });
      }
    }
  }

  Future<Position?> getCurrentPositionSafe() async {
    try {
      final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();

      if (!serviceEnabled) {
        debugPrint('Standortdienste sind deaktiviert.');
        return null;
      }

      LocationPermission permission = await Geolocator.checkPermission();

      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        debugPrint('Standortberechtigung wurde abgelehnt.');
        return null;
      }

      if (permission == LocationPermission.deniedForever) {
        debugPrint('Standortberechtigung wurde dauerhaft abgelehnt.');
        return null;
      }

      final Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );

      return position;
    } catch (e) {
      debugPrint('GPS konnte nicht ermittelt werden: $e');
      return null;
    }
  }

  Future<void> startTime() async {
    final Map<String, dynamic> body = {};

    final dynamic orderId = selectedOrder?['order_id'] ?? selectedOrder?['id'];

    if (orderId != null) {
      body['order_id'] = orderId;
    }

    final Position? position = await getCurrentPositionSafe();

    if (position != null) {
      body['latitude'] = position.latitude;
      body['longitude'] = position.longitude;
      body['accuracy'] = position.accuracy;

      debugPrint(
        'GPS START: ${position.latitude}, '
        '${position.longitude}, '
        'Genauigkeit: ${position.accuracy} m',
      );
    } else {
      debugPrint('Arbeitszeit wird ohne GPS gestartet.');
    }

    try {
      final response = await http.post(
        Uri.parse('$apiBaseUrl/time/start'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(body),
      );

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 409) {
        await loadCurrent();
      } else if (response.statusCode == 401) {
        await logout();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              uiText(
                    'work_start_failed',
                    'Arbeitszeit konnte nicht gestartet werden',
                  ) +
                  ': ${response.statusCode}',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            uiText(
                  'work_start_connection_failed',
                  'Verbindungsfehler beim Starten',
                ) +
                ': $e',
          ),
        ),
      );
    }
  }

  Future<void> stopTime({required bool finishDay}) async {
    final Map<String, dynamic> body = {'finish_day': finishDay};

    final Position? position = await getCurrentPositionSafe();

    if (position != null) {
      body['latitude'] = position.latitude;
      body['longitude'] = position.longitude;
      body['accuracy'] = position.accuracy;

      debugPrint(
        'GPS STOP: ${position.latitude}, '
        '${position.longitude}, '
        'Genauigkeit: ${position.accuracy} m',
      );
    } else {
      debugPrint('Arbeitszeit wird ohne GPS gestoppt.');
    }

    try {
      final response = await http.post(
        Uri.parse('$apiBaseUrl/time/stop'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: jsonEncode(body),
      );

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 404) {
        await loadCurrent();
      } else if (response.statusCode == 401) {
        await logout();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              uiText(
                    'work_stop_failed',
                    'Arbeitszeit konnte nicht gestoppt werden',
                  ) +
                  ': ${response.statusCode}',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            uiText(
                  'work_stop_connection_failed',
                  'Verbindungsfehler beim Stoppen',
                ) +
                ': $e',
          ),
        ),
      );
    }
  }

  Future<void> toggleTask(
    int orderId,
    int taskId,
    bool completed, {
    required bool isSpecial,
  }) async {
    try {
      final String path = isSpecial
          ? '/orders/$orderId/special-tasks/$taskId/toggle'
          : '/orders/$orderId/tasks/$taskId/toggle';

      final response = await http.post(
        Uri.parse('$apiBaseUrl$path'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({'completed': completed}),
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        await Future.wait([loadOrders(), loadWeekOrders(silent: true)]);
      } else if (response.statusCode == 401) {
        await logout();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              uiText(
                    'task_update_failed',
                    'Aufgabe konnte nicht aktualisiert werden',
                  ) +
                  ': ${response.statusCode}',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            uiText(
                  'task_update_connection_failed',
                  'Verbindungsfehler beim Aktualisieren der Aufgabe',
                ) +
                ': $e',
          ),
        ),
      );
    }
  }


  // PLANYRA_INDIVIDUAL_READ_FLUTTER

  Future<void> markDisplayedPushNoteRead(
    Map<String, dynamic> order,
    String expectedToken,
  ) async {
    if (!mounted ||
        _pushLoggingOut ||
        widget.token != expectedToken ||
        order['push_individual_read_status'] != true ||
        order['internal_notes_employee_unread'] != true) {
      return;
    }

    final orderId = int.tryParse(
      (order['order_id'] ?? order['id'])?.toString() ?? '',
    );

    final notificationId = int.tryParse(
      order['push_notification_id']?.toString() ?? '',
    );

    final revision = order['note_revision']?.toString();

    if (orderId == null ||
        notificationId == null ||
        notificationId < 1 ||
        revision == null ||
        revision.length != 64) {
      return;
    }

    try {
      final response = await http.post(
        Uri.parse(
          '$apiBaseUrl/orders/$orderId/internal-notes/read',
        ),
        headers: {
          'Authorization': 'Bearer $expectedToken',
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'push_notification_id': notificationId,
          'note_revision': revision,
        }),
      ).timeout(const Duration(seconds: 10));

      if (!mounted ||
          _pushLoggingOut ||
          widget.token != expectedToken) {
        return;
      }

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data is! Map ||
            data['success'] != true ||
            data['internal_notes_employee_unread'] is! bool) {
          return;
        }

        await syncPushBadge(force: true);

        if (!mounted ||
            _pushLoggingOut ||
            widget.token != expectedToken) {
          return;
        }

        await Future.wait([
          loadOrders(),
          loadWeekOrders(silent: true),
        ]);
      }

    } catch (_) {
      debugPrint(
        'Individueller Lesestatus konnte nicht aktualisiert werden.',
      );
    }
  }

  Future<bool> markInternalNotesRead(int orderId) async {
    try {
      final response = await http.post(
        Uri.parse('$apiBaseUrl/orders/$orderId/internal-notes/read'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
          'Accept': 'application/json',
        },
      );

      if (!mounted) return false;

      if (response.statusCode == 200) {
        return true;
      }

      if (response.statusCode == 401) {
        await logout();
        return false;
      }

      debugPrint(
        'Hinweis konnte nicht als gelesen markiert werden: '
        '${response.statusCode} ${response.body}',
      );

      return false;
    } catch (e) {
      debugPrint('Fehler beim Lesen-Markieren der Notiz: $e');
      return false;
    }
  }

  Future<bool> saveInternalNotes(int orderId, String notes) async {
    try {
      debugPrint('NOTE_SAVE_V3: sending PATCH');

      final response = await http
          .patch(
            Uri.parse('$apiBaseUrl/orders/$orderId/internal-notes'),
            headers: {
              'Authorization': 'Bearer ${widget.token}',
              'Accept': 'application/json',
              'Content-Type': 'application/json; charset=utf-8',
            },
            body: jsonEncode({'internal_notes': notes}),
          )
          .timeout(const Duration(seconds: 20));

      debugPrint('NOTE_SAVE_V3: HTTP ${response.statusCode}');

      if (!mounted) return false;

      if (response.statusCode >= 200 && response.statusCode < 300) {
        try {
          await Future.wait([
            loadCurrentOrderTime(),
            loadOrders(),
            loadWeekOrders(silent: true),
          ]);
        } catch (_) {
          debugPrint('NOTE_SAVE_V3: saved, refresh failed');
        }

        return true;
      }

      if (response.statusCode == 401) {
        await logout();
      }

      return false;
    } catch (e) {
      debugPrint('NOTE_SAVE_V3: request failed (${e.runtimeType})');
      return false;
    }
  }

  Future<void> startOrderTime(int orderId) async {
    try {
      final response = await http.post(
        Uri.parse('$apiBaseUrl/orders/$orderId/time/start'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
          'Accept': 'application/json',
        },
      );

      if (!mounted) return;

      if (response.statusCode == 200) {
        await loadCurrentOrderTime();

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              uiText('order_time_started', 'Auftragszeit gestartet'),
            ),
          ),
        );
      } else if (response.statusCode == 401) {
        await logout();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              uiText(
                    'order_start_failed',
                    'Auftragszeit konnte nicht gestartet werden',
                  ) +
                  ': ${response.statusCode}',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            uiText(
                  'order_start_connection_failed',
                  'Verbindungsfehler beim Starten der Auftragszeit',
                ) +
                ': $e',
          ),
        ),
      );
    }
  }

  Future<void> stopOrderTime() async {
    try {
      final response = await http.post(
        Uri.parse('$apiBaseUrl/orders/time/stop'),
        headers: {
          'Authorization': 'Bearer ${widget.token}',
          'Accept': 'application/json',
        },
      );

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 404) {
        await loadCurrentOrderTime();

        if (!mounted) return;

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              uiText('order_time_stopped', 'Auftragszeit gestoppt'),
            ),
          ),
        );
      } else if (response.statusCode == 401) {
        await logout();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              uiText(
                    'order_stop_failed',
                    'Auftragszeit konnte nicht gestoppt werden',
                  ) +
                  ': ${response.statusCode}',
            ),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            uiText(
                  'order_stop_connection_failed',
                  'Verbindungsfehler beim Stoppen der Auftragszeit',
                ) +
                ': $e',
          ),
        ),
      );
    }
  }

  void showTaskSheet(Map<String, dynamic> order) {
    loadPhotoModule();
    final int? orderId = int.tryParse(
      (order['order_id'] ?? order['id'])?.toString() ?? '',
    );

    final List<dynamic> tasks = List<dynamic>.from(order['tasks'] ?? []);

    final bool isSpecialOrder =
        order['is_special'] == true || order['order_type'] == 'special';

    String noteOriginal = order['internal_notes']?.toString() ?? '';

    String noteTranslated =
        translatedContent(order, 'internal_notes') ?? noteOriginal;

    String noteBaseline = noteTranslated;
    bool noteShowOriginal = false;

    final notesController = TextEditingController(text: noteBaseline);

    bool noteSaved = false;
    bool noteSaveFailed = false;
    bool isSavingNote = false;

    Timer? liveNoteTimer;
    bool noteSheetClosed = false;

    final pushSheetToken = widget.token;

    final pushNoteSnapshot =
        Map<String, dynamic>.from(order);

    bool pushReadScheduled = false;

    bool phoneCopied = false;
    bool emailCopied = false;

    final noteSheetFuture = showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(34)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setSheetState) {

            if (!pushReadScheduled &&
                pushNoteSnapshot['push_individual_read_status'] == true &&
                pushNoteSnapshot['internal_notes_employee_unread'] == true) {
              pushReadScheduled = true;

              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (noteSheetClosed ||
                    !mounted ||
                    !sheetContext.mounted ||
                    ModalRoute.of(sheetContext)?.isCurrent != true ||
                    widget.token != pushSheetToken) {
                  return;
                }

                markDisplayedPushNoteRead(
                  pushNoteSnapshot,
                  pushSheetToken,
                );
              });
            }

            liveNoteTimer ??= Timer.periodic(const Duration(seconds: 2), (_) {
              if (noteSheetClosed || !mounted || !sheetContext.mounted) {
                liveNoteTimer?.cancel();
                return;
              }

              if (!appLanguage.enabled ||
                  isSavingNote ||
                  _isAutoRefreshing ||
                  orderId == null) {
                return;
              }

              Map<String, dynamic>? latestOrder;

              for (final item in [...orders, ...weekOrders]) {
                if (item is! Map) continue;

                final itemId = int.tryParse(
                  (item['order_id'] ?? item['id'])?.toString() ?? '',
                );

                if (itemId == orderId) {
                  latestOrder = Map<String, dynamic>.from(item);
                  break;
                }
              }

              if (latestOrder == null) return;

              final latest = latestOrder;

              final newOriginal = latest['internal_notes']?.toString() ?? '';

              if (notesController.text != noteBaseline ||
                  MediaQuery.of(sheetContext).viewInsets.bottom > 0) {
                return;
              }

              String newTranslation =
                  translatedContent(latest, 'internal_notes') ?? newOriginal;

              if (newOriginal == noteOriginal &&
                  newTranslation == newOriginal &&
                  noteTranslated != noteOriginal &&
                  latest['translation_language'] ==
                      order['translation_language']) {
                newTranslation = noteTranslated;
              }

              final newSender = latest['internal_notes_last_sender'];

              if (newOriginal == noteOriginal &&
                  newTranslation == noteTranslated &&
                  newSender == order['internal_notes_last_sender']) {
                return;
              }

              setSheetState(() {
                noteOriginal = newOriginal;
                noteTranslated = newTranslation;

                noteBaseline = noteShowOriginal ? noteOriginal : noteTranslated;

                notesController.text = noteBaseline;

                order['internal_notes'] = newOriginal;

                order['internal_notes_last_sender'] = newSender;

                order['translation_language'] = latest['translation_language'];

                final translations = order['translations'];

                final updatedTranslations = translations is Map
                    ? Map<String, dynamic>.from(translations)
                    : <String, dynamic>{};

                updatedTranslations.remove('internal_notes');

                final latestTranslations = latest['translations'];

                if (latestTranslations is Map &&
                    latestTranslations.containsKey('internal_notes')) {
                  updatedTranslations['internal_notes'] =
                      latestTranslations['internal_notes'];
                }

                order['translations'] = updatedTranslations;
              });
            });

            final bool keyboardOpen =
                MediaQuery.of(sheetContext).viewInsets.bottom > 0;

            final String customerName =
                order['customer']?['name']?.toString() ??
                order['customer_name']?.toString() ??
                uiText('customer', 'Kunde');

            final Map<String, dynamic> objectSite = order['object_site'] is Map
                ? Map<String, dynamic>.from(order['object_site'])
                : <String, dynamic>{};

            final String objectName = displayObjectName(order);

            final List<dynamic> teamMembers = order['team_members'] is List
                ? List<dynamic>.from(order['team_members'] as List)
                : <dynamic>[];

            final String teamText = teamMembers
                .map((member) {
                  if (member is! Map) {
                    return '';
                  }

                  return (member['name'] ?? '').toString().trim();
                })
                .where((name) => name.isNotEmpty)
                .join(', ');

            final bool showTeam =
                order['is_special'] == true && teamText.isNotEmpty;

            final String objectStreet =
                objectSite['street']?.toString().trim() ?? '';

            final String objectPostalCode =
                (objectSite['postal_code'] ?? objectSite['postcode'] ?? '')
                    .toString()
                    .trim();

            final String objectCity =
                objectSite['city']?.toString().trim() ?? '';

            final String objectAddress = [
              objectStreet,
              '$objectPostalCode $objectCity'.trim(),
            ].where((value) => value.isNotEmpty).join(', ');

            final String objectContactPerson =
                (objectSite['contact_person'] ??
                        objectSite['contact_name'] ??
                        objectSite['contact'] ??
                        '')
                    .toString()
                    .trim();

            final String objectPhone =
                (objectSite['phone'] ??
                        objectSite['contact_phone'] ??
                        objectSite['telephone'] ??
                        '')
                    .toString()
                    .trim();

            final String objectEmail =
                (objectSite['contact_email'] ??
                        objectSite['email'] ??
                        objectSite['contact_mail'] ??
                        '')
                    .toString()
                    .trim();

            return SafeArea(
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
                ),
                child: SizedBox(
                  height: MediaQuery.of(sheetContext).size.height * 0.88,
                  child: Column(
                    children: [
                      if (!keyboardOpen)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(22, 14, 22, 0),
                          child: Column(
                            children: [
                              Container(
                                width: 44,
                                height: 5,
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade300,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                              ),

                              const SizedBox(height: 22),

                              Text(
                                customerName,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w900,
                                  color: MyApp.black,
                                ),
                              ),

                              const SizedBox(height: 6),

                              Text(
                                objectName,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: MyApp.muted,
                                ),
                              ),

                              if (showTeam) ...[
                                const SizedBox(height: 10),

                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFEFF6FF),
                                    borderRadius: BorderRadius.circular(999),
                                    border: Border.all(
                                      color: const Color(0xFFBFDBFE),
                                    ),
                                  ),
                                  child: Text(
                                    uiText('team', 'Team') + ': $teamText',
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: MyApp.blue,
                                    ),
                                  ),
                                ),
                              ],

                              const SizedBox(height: 24),
                            ],
                          ),
                        ),

                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.fromLTRB(22, 0, 22, 18),
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (objectAddress.isNotEmpty) ...[
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      Icons.location_on_outlined,
                                      size: 19,
                                      color: MyApp.blue,
                                    ),
                                    const SizedBox(width: 7),
                                    Flexible(
                                      child: Text(
                                        objectAddress,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          height: 1.35,
                                          fontWeight: FontWeight.w600,
                                          color: MyApp.black,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),

                                const SizedBox(height: 18),
                              ],

                              Text(
                                uiText('message', 'Nachricht'),
                                textDirection: appLanguage.textDirection,
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  color: MyApp.black,
                                ),
                              ),

                              const SizedBox(height: 12),

                              TextField(
                                controller: notesController,
                                readOnly: isSavingNote,
                                textDirection: appLanguage.textDirection,
                                minLines: 4,
                                maxLines: 8,
                                keyboardType: TextInputType.multiline,
                                textInputAction: TextInputAction.newline,
                                scrollPadding: const EdgeInsets.only(
                                  bottom: 160,
                                ),
                                style: const TextStyle(
                                  fontSize: 17,
                                  color: MyApp.black,
                                ),
                                decoration: InputDecoration(
                                  hintText: uiText(
                                    'enter_message',
                                    'Nachricht eingeben...',
                                  ),
                                  hintStyle: const TextStyle(
                                    color: MyApp.muted,
                                  ),
                                  filled: true,
                                  fillColor: Colors.white,
                                  contentPadding: const EdgeInsets.all(18),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  enabledBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(18),
                                    borderSide: const BorderSide(
                                      color: MyApp.line,
                                    ),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(18),
                                    borderSide: const BorderSide(
                                      color: MyApp.blue,
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                              ),

                              if (appLanguage.enabled &&
                                  noteOriginal != noteTranslated)
                                TextButton(
                                  onPressed: isSavingNote
                                      ? null
                                      : () {
                                          if (notesController.text !=
                                              noteBaseline) {
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(
                                                  uiText(
                                                    'save_message',
                                                    'Nachricht speichern',
                                                  ),
                                                ),
                                              ),
                                            );
                                            return;
                                          }

                                          setSheetState(() {
                                            noteShowOriginal =
                                                !noteShowOriginal;

                                            noteBaseline = noteShowOriginal
                                                ? noteOriginal
                                                : noteTranslated;

                                            notesController.text = noteBaseline;
                                          });
                                        },
                                  child: Text(
                                    noteShowOriginal
                                        ? uiText(
                                            'show_translation',
                                            'Übersetzung anzeigen',
                                          )
                                        : uiText(
                                            'show_original',
                                            'Original anzeigen',
                                          ),
                                    textDirection: appLanguage.textDirection,
                                  ),
                                ),

                              if (objectContactPerson.isNotEmpty ||
                                  objectPhone.isNotEmpty ||
                                  objectEmail.isNotEmpty) ...[
                                const SizedBox(height: 18),

                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF8FAFF),
                                    borderRadius: BorderRadius.circular(16),
                                    border: Border.all(
                                      color: const Color(0xFFE1E9F8),
                                    ),
                                  ),
                                  child: Column(
                                    children: [
                                      if (objectContactPerson.isNotEmpty)
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            const Icon(
                                              Icons.person_outline_rounded,
                                              size: 19,
                                              color: MyApp.muted,
                                            ),
                                            const SizedBox(width: 8),
                                            Flexible(
                                              child: Text(
                                                objectContactPerson,
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w700,
                                                  color: MyApp.black,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),

                                      if (objectPhone.isNotEmpty) ...[
                                        if (objectContactPerson.isNotEmpty)
                                          const SizedBox(height: 8),

                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            const Icon(
                                              Icons.phone_outlined,
                                              size: 19,
                                              color: MyApp.blue,
                                            ),
                                            const SizedBox(width: 8),

                                            Flexible(
                                              child: SelectableText(
                                                objectPhone,
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w800,
                                                  color: MyApp.blue,
                                                ),
                                              ),
                                            ),

                                            const SizedBox(width: 6),

                                            IconButton(
                                              tooltip: phoneCopied
                                                  ? uiText(
                                                      'phone_copied',
                                                      'Telefonnummer kopiert',
                                                    )
                                                  : uiText(
                                                      'copy_phone',
                                                      'Telefonnummer kopieren',
                                                    ),
                                              padding: EdgeInsets.zero,
                                              constraints: const BoxConstraints(
                                                minWidth: 34,
                                                minHeight: 34,
                                              ),
                                              icon: Icon(
                                                phoneCopied
                                                    ? Icons.check_rounded
                                                    : Icons
                                                          .content_copy_rounded,
                                                size: 19,
                                                color: phoneCopied
                                                    ? MyApp.green
                                                    : MyApp.blue,
                                              ),
                                              onPressed: () async {
                                                await Clipboard.setData(
                                                  ClipboardData(
                                                    text: objectPhone,
                                                  ),
                                                );

                                                if (!sheetContext.mounted) {
                                                  return;
                                                }

                                                setSheetState(() {
                                                  phoneCopied = true;
                                                });

                                                Future.delayed(
                                                  const Duration(
                                                    milliseconds: 1500,
                                                  ),
                                                  () {
                                                    if (!sheetContext.mounted) {
                                                      return;
                                                    }

                                                    setSheetState(() {
                                                      phoneCopied = false;
                                                    });
                                                  },
                                                );
                                              },
                                            ),
                                          ],
                                        ),
                                      ],

                                      if (objectEmail.isNotEmpty) ...[
                                        if (objectContactPerson.isNotEmpty ||
                                            objectPhone.isNotEmpty)
                                          const SizedBox(height: 8),

                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            const Icon(
                                              Icons.email_outlined,
                                              size: 19,
                                              color: MyApp.blue,
                                            ),
                                            const SizedBox(width: 8),

                                            Flexible(
                                              child: SelectableText(
                                                objectEmail,
                                                textAlign: TextAlign.center,
                                                style: const TextStyle(
                                                  fontSize: 15,
                                                  fontWeight: FontWeight.w800,
                                                  color: MyApp.blue,
                                                ),
                                              ),
                                            ),

                                            const SizedBox(width: 6),

                                            IconButton(
                                              tooltip: emailCopied
                                                  ? uiText(
                                                      'email_copied',
                                                      'E-Mail-Adresse kopiert',
                                                    )
                                                  : uiText(
                                                      'copy_email',
                                                      'E-Mail-Adresse kopieren',
                                                    ),
                                              padding: EdgeInsets.zero,
                                              constraints: const BoxConstraints(
                                                minWidth: 34,
                                                minHeight: 34,
                                              ),
                                              icon: Icon(
                                                emailCopied
                                                    ? Icons.check_rounded
                                                    : Icons
                                                          .content_copy_rounded,
                                                size: 19,
                                                color: emailCopied
                                                    ? MyApp.green
                                                    : MyApp.blue,
                                              ),
                                              onPressed: () async {
                                                await Clipboard.setData(
                                                  ClipboardData(
                                                    text: objectEmail,
                                                  ),
                                                );

                                                if (!sheetContext.mounted) {
                                                  return;
                                                }

                                                setSheetState(() {
                                                  emailCopied = true;
                                                });

                                                Future.delayed(
                                                  const Duration(
                                                    milliseconds: 1500,
                                                  ),
                                                  () {
                                                    if (!sheetContext.mounted) {
                                                      return;
                                                    }

                                                    setSheetState(() {
                                                      emailCopied = false;
                                                    });
                                                  },
                                                );
                                              },
                                            ),
                                          ],
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ],

                              const SizedBox(height: 26),

                              if ((order['description'] ?? '')
                                  .toString()
                                  .isNotEmpty) ...[
                                Text(
                                  uiText('description', 'Beschreibung'),
                                  textDirection: appLanguage.textDirection,
                                  style: TextStyle(
                                    fontSize: 22,
                                    fontWeight: FontWeight.w900,
                                    color: MyApp.black,
                                  ),
                                ),

                                const SizedBox(height: 12),

                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(18),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(color: MyApp.line),
                                  ),
                                  child: Text(
                                    translatedContent(order, 'description') ??
                                        '',
                                    textDirection: appLanguage.textDirection,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      height: 1.45,
                                      fontWeight: FontWeight.w500,
                                      color: MyApp.black,
                                    ),
                                  ),
                                ),

                                const SizedBox(height: 26),
                              ],

                              Text(
                                uiText('tasks', 'Aufgaben'),
                                textDirection: appLanguage.textDirection,
                                style: TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  color: MyApp.black,
                                ),
                              ),

                              const SizedBox(height: 12),

                              if (tasks.isEmpty)
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(18),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(color: MyApp.line),
                                  ),
                                  child: Text(
                                    uiText(
                                      'no_tasks',
                                      'Keine Aufgaben für diesen Auftrag hinterlegt.',
                                    ),
                                    textDirection: appLanguage.textDirection,
                                    style: TextStyle(
                                      fontSize: 17,
                                      color: MyApp.muted,
                                    ),
                                  ),
                                )
                              else
                                Column(
                                  children: tasks.map<Widget>((task) {
                                    final bool completed =
                                        task['completed'] == true;

                                    return Container(
                                      margin: const EdgeInsets.only(bottom: 10),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(18),
                                        border: Border.all(color: MyApp.line),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          CheckboxListTile(
                                            contentPadding: EdgeInsets.zero,
                                            controlAffinity:
                                                ListTileControlAffinity.leading,
                                            value: completed,
                                            activeColor: MyApp.blue,
                                            title: Text(
                                              translatedContent(
                                                    task,
                                                    'name',
                                                    parentOrder: order,
                                                  ) ??
                                                  uiText('task', 'Aufgabe'),
                                              textDirection:
                                                  appLanguage.textDirection,
                                              style: const TextStyle(
                                                fontSize: 18,
                                                fontWeight: FontWeight.w700,
                                                color: MyApp.black,
                                              ),
                                            ),
                                            subtitle:
                                                task['description'] != null &&
                                                    task['description']
                                                        .toString()
                                                        .isNotEmpty
                                                ? Text(
                                                    translatedContent(
                                                          task,
                                                          'description',
                                                          parentOrder: order,
                                                        ) ??
                                                        '',
                                                    textDirection: appLanguage
                                                        .textDirection,
                                                    style: const TextStyle(
                                                      fontSize: 15,
                                                      color: MyApp.muted,
                                                    ),
                                                  )
                                                : null,
                                            onChanged: (value) async {
                                              task['completed'] = value == true;

                                              setSheetState(() {});

                                              final int? taskId = int.tryParse(
                                                task['id']?.toString() ?? '',
                                              );

                                              if (orderId != null &&
                                                  taskId != null) {
                                                await toggleTask(
                                                  orderId,
                                                  taskId,
                                                  value == true,
                                                  isSpecial: isSpecialOrder,
                                                );
                                              }
                                            },
                                          ),
                                          ValueListenableBuilder<bool>(
                                            valueListenable:
                                                photoDocumentationEnabled,
                                            builder: (context, enabled, child) {
                                              final taskId = int.tryParse(
                                                task['id']?.toString() ?? '',
                                              );
                                              if (!enabled ||
                                                  orderId == null ||
                                                  taskId == null) {
                                                return const SizedBox.shrink();
                                              }
                                              return TaskPhotos(
                                                translate:
                                                    appLanguage.translate,
                                                textDirection:
                                                    appLanguage.textDirection,
                                                key: ValueKey(
                                                  '${orderId}_${isSpecialOrder}_${taskId}',
                                                ),
                                                baseUrl: apiBaseUrl,
                                                token: widget.token,
                                                orderId: orderId,
                                                taskId: taskId,
                                                isSpecial: isSpecialOrder,
                                              );
                                            },
                                          ),
                                        ],
                                      ),
                                    );
                                  }).toList(),
                                ),
                            ],
                          ),
                        ),
                      ),

                      Container(
                        padding: const EdgeInsets.fromLTRB(22, 12, 22, 22),
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          border: Border(top: BorderSide(color: MyApp.line)),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AnimatedSwitcher(
                              duration: const Duration(milliseconds: 220),
                              child: noteSaved
                                  ? Container(
                                      key: const ValueKey('note-saved'),
                                      width: double.infinity,
                                      margin: const EdgeInsets.only(bottom: 10),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 11,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFECFDF5),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: const Color(0xFF86EFAC),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.check_circle_rounded,
                                            color: MyApp.green,
                                            size: 20,
                                          ),
                                          SizedBox(width: 8),
                                          Text(
                                            uiText(
                                              'message_saved',
                                              'Nachricht gespeichert',
                                            ),
                                            textDirection:
                                                appLanguage.textDirection,
                                            style: TextStyle(
                                              color: MyApp.green,
                                              fontSize: 15,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  : noteSaveFailed
                                  ? Container(
                                      key: const ValueKey('note-error'),
                                      width: double.infinity,
                                      margin: const EdgeInsets.only(bottom: 10),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 11,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFEF2F2),
                                        borderRadius: BorderRadius.circular(14),
                                        border: Border.all(
                                          color: const Color(0xFFFCA5A5),
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.error_outline_rounded,
                                            color: MyApp.red,
                                            size: 20,
                                          ),
                                          SizedBox(width: 8),
                                          Text(
                                            uiText(
                                              'message_save_failed',
                                              'Nachricht konnte nicht gespeichert werden',
                                            ),
                                            textDirection:
                                                appLanguage.textDirection,
                                            style: TextStyle(
                                              color: MyApp.red,
                                              fontSize: 14,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ],
                                      ),
                                    )
                                  : const SizedBox.shrink(
                                      key: ValueKey('note-message-empty'),
                                    ),
                            ),

                            SizedBox(
                              width: double.infinity,
                              height: 56,
                              child: ElevatedButton.icon(
                                onPressed: isSavingNote
                                    ? null
                                    : () async {
                                        if (orderId == null) {
                                          setSheetState(() {
                                            noteSaved = false;
                                            noteSaveFailed = true;
                                          });

                                          return;
                                        }

                                        FocusScope.of(sheetContext).unfocus();

                                        setSheetState(() {
                                          isSavingNote = true;
                                          noteSaved = false;
                                          noteSaveFailed = false;
                                        });

                                        final edited = notesController.text;

                                        String normalizeNote(String value) {
                                          return value
                                              .replaceAll('\r\n', '\n')
                                              .replaceAll('\r', '\n');
                                        }

                                        final comparableEdited = normalizeNote(
                                          edited,
                                        );
                                        final comparableBaseline =
                                            normalizeNote(noteBaseline);

                                        String noteToSave = edited;

                                        if (edited == noteBaseline) {
                                          noteToSave = noteOriginal;
                                        } else if (noteBaseline ==
                                            noteOriginal) {
                                          noteToSave = edited;
                                        } else if (comparableEdited.startsWith(
                                          comparableBaseline,
                                        )) {
                                          noteToSave =
                                              noteOriginal +
                                              comparableEdited.substring(
                                                comparableBaseline.length,
                                              );
                                        }

                                        debugPrint(
                                          'NOTE_SAVE_V3: save button executed',
                                        );

                                        final bool success =
                                            edited == noteBaseline
                                            ? true
                                            : await saveInternalNotes(
                                                orderId,
                                                noteToSave,
                                              );

                                        if (!sheetContext.mounted) {
                                          return;
                                        }

                                        if (success && edited != noteBaseline) {
                                          noteOriginal = noteToSave;
                                          noteTranslated = noteToSave;
                                          noteBaseline = noteToSave;

                                          notesController.text = noteToSave;

                                          order['internal_notes'] = noteToSave;

                                          final noteTranslations =
                                              order['translations'];

                                          if (noteTranslations is Map) {
                                            final updated =
                                                Map<String, dynamic>.from(
                                                  noteTranslations,
                                                );
                                            updated.remove('internal_notes');
                                            order['translations'] = updated;
                                          }

                                          noteShowOriginal = false;
                                        }

                                        setSheetState(() {
                                          isSavingNote = false;
                                          noteSaved = success;
                                          noteSaveFailed = !success;
                                        });

                                        Future.delayed(
                                          const Duration(seconds: 2),
                                          () {
                                            if (!sheetContext.mounted) return;

                                            try {
                                              setSheetState(() {
                                                noteSaved = false;
                                                noteSaveFailed = false;
                                              });
                                            } catch (_) {
                                              // BottomSheet wurde bereits geschlossen.
                                            }
                                          },
                                        );
                                      },
                                icon: isSavingNote
                                    ? const SizedBox(
                                        width: 20,
                                        height: 20,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : const Icon(Icons.save_rounded),
                                label: Text(
                                  isSavingNote
                                      ? uiText('saving', 'Wird gespeichert...')
                                      : uiText(
                                          'save_message',
                                          'Nachricht speichern',
                                        ),
                                ),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: MyApp.blue,
                                  foregroundColor: Colors.white,
                                  disabledBackgroundColor: MyApp.blue
                                      .withOpacity(0.65),
                                  disabledForegroundColor: Colors.white,
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    noteSheetFuture.whenComplete(() {
      noteSheetClosed = true;
      liveNoteTimer?.cancel();
    });
  }

  DateTime startOfWeek(DateTime date) {
    final normalized = DateTime(date.year, date.month, date.day);

    return normalized.subtract(
      Duration(days: normalized.weekday - DateTime.monday),
    );
  }

  DateTime get selectedWeekEnd {
    return selectedWeekStart.add(const Duration(days: 6));
  }

  String twoDigits(int value) {
    return value.toString().padLeft(2, '0');
  }

  String shortDate(DateTime date) {
    return '${twoDigits(date.day)}.'
        '${twoDigits(date.month)}.';
  }

  int calendarWeek(DateTime date) {
    final target = DateTime(date.year, date.month, date.day);

    final daysToThursday = DateTime.thursday - target.weekday;

    final thursday = target.add(Duration(days: daysToThursday));

    final firstThursday = DateTime(thursday.year, 1, 4);

    final firstWeekStart = firstThursday.subtract(
      Duration(days: firstThursday.weekday - DateTime.monday),
    );

    return 1 + thursday.difference(firstWeekStart).inDays ~/ 7;
  }

  String weekLabel() {
    return '${shortDate(selectedWeekStart)} – '
        '${shortDate(selectedWeekEnd)} '
        '(${uiText('calendar_week', 'KW')} ${calendarWeek(selectedWeekStart)})';
  }

  void previousWeek() {
    setState(() {
      selectedWeekStart = selectedWeekStart.subtract(const Duration(days: 7));
    });

    loadWeekOrders();
  }

  void nextWeek() {
    setState(() {
      selectedWeekStart = selectedWeekStart.add(const Duration(days: 7));
    });

    loadWeekOrders();
  }

  Future<void> selectWeekDate() async {
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: selectedWeekStart,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 730)),
      helpText: uiText('select_calendar_week', 'Kalenderwoche auswählen'),
      cancelText: uiText('cancel', 'Abbrechen'),
      confirmText: uiText('apply', 'Übernehmen'),
    );

    if (selectedDate == null) return;

    setState(() {
      selectedWeekStart = startOfWeek(selectedDate);
    });

    await loadWeekOrders();
  }

  int? parseTimeMinutes(dynamic value) {
    if (value == null) return null;

    final parts = value.toString().split(':');

    if (parts.length < 2) return null;

    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);

    if (hour == null || minute == null) {
      return null;
    }

    return hour * 60 + minute;
  }

  int parseInteger(dynamic value, {required int fallback}) {
    if (value is int) {
      return value;
    }

    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }

  String orderTimeText(dynamic order) {
    if (runningOrderTime != null &&
        runningOrderTime!['order_id'] == order['order_id']) {
      int seconds = serverOrderSeconds;

      if (serverOrderSecondsSyncedAt != null) {
        seconds += DateTime.now()
            .difference(serverOrderSecondsSyncedAt!)
            .inSeconds;
      }

      final h = (seconds ~/ 3600).toString().padLeft(2, '0');
      final m = ((seconds % 3600) ~/ 60).toString().padLeft(2, '0');
      final s = (seconds % 60).toString().padLeft(2, '0');

      return '$h:$m:$s';
    }

    final seconds = parseInteger(order['order_time_seconds'], fallback: 0);

    final h = (seconds ~/ 3600).toString().padLeft(2, '0');
    final m = ((seconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');

    return '$h:$m:$s';
  }

  String durationText() {
    final seconds = workedSecondsToday;

    final h = (seconds ~/ 3600).toString().padLeft(2, '0');
    final m = ((seconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');

    return '$h:$m:$s';
  }

  String displayObjectName(dynamic order) {
    if (order is Map && appLanguage.enabled) {
      final bool special =
          order['is_special'] == true || order['order_type'] == 'special';

      final translatedName = translatedContent(
        order,
        special ? 'special_object_name' : 'object_name',
      );

      if (translatedName != null && translatedName.trim().isNotEmpty) {
        return translatedName.trim();
      }
    }

    if (order == null) return uiText('no_object', 'Kein Objekt');

    final bool isSpecial =
        order['is_special'] == true || order['order_type'] == 'special';

    if (isSpecial) {
      final String specialName = (order['special_object_name'] ?? '')
          .toString()
          .trim();

      return specialName.isNotEmpty
          ? specialName
          : uiText('special_order', 'Sonderauftrag');
    }

    final String normalName = (order['object_site']?['name'] ?? '')
        .toString()
        .trim();

    return normalName.isNotEmpty
        ? normalName
        : uiText('no_object', 'Kein Objekt');
  }

  String currentOrderTitle() {
    final source = isRunning ? runningEntry : selectedOrder;

    if (source == null)
      return uiText('no_order_selected', 'Kein Auftrag ausgewählt');

    final order = source['order'];
    if (order != null && order['title'] != null) {
      return translatedContent(order, 'title') ?? order['title'].toString();
    }

    if (source['title'] != null) {
      return translatedContent(source, 'title') ?? source['title'].toString();
    }

    return uiText('order', 'Auftrag');
  }

  String currentOrderAddress() {
    final source = isRunning ? runningEntry : selectedOrder;

    if (source == null)
      return uiText('select_order', 'Bitte Auftrag auswählen');

    final objectSite = source['object_site'] ?? source['order']?['object_site'];

    if (objectSite == null)
      return uiText('no_object_address', 'Keine Objektadresse');

    final name = (objectSite['name'] ?? '').toString();
    final street = objectSite['street'] ?? '';
    final postcode = objectSite['postal_code'] ?? objectSite['postcode'] ?? '';
    final city = objectSite['city'] ?? '';

    final parts = [
      name,
      street,
      '$postcode $city'.trim(),
    ].where((value) => value.toString().trim().isNotEmpty).join(', ');

    return parts.isEmpty
        ? uiText('no_object_address', 'Keine Objektadresse')
        : parts;
  }

  String timeRange(dynamic order) {
    final start = order['start_time'] ?? '';
    final end = order['end_time'] ?? '';

    if (start.toString().isEmpty && end.toString().isEmpty) {
      return uiText('no_time', 'Keine Uhrzeit');
    }

    return '$start - $end';
  }

  Future<void> showLanguageDialog() async {
    await appLanguage.load(baseUrl: apiBaseUrl, token: widget.token);

    if (!mounted || !appLanguage.enabled) return;

    final selected = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Sprache / Language'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: appLanguage.availableLanguages.map((item) {
              final code = item['code'].toString();

              return ListTile(
                title: Text(
                  item['name'].toString(),
                  textDirection: item['is_rtl'] == true
                      ? TextDirection.rtl
                      : TextDirection.ltr,
                ),
                trailing: appLanguage.language == code
                    ? const Icon(Icons.check_circle_rounded, color: MyApp.blue)
                    : null,
                onTap: () => Navigator.pop(dialogContext, code),
              );
            }).toList(),
          ),
        ),
      ),
    );

    if (!mounted || selected == null) return;

    final success = await appLanguage.changeLanguage(
      baseUrl: apiBaseUrl,
      token: widget.token,
      code: selected,
    );

    if (!mounted) return;

    if (!success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            uiText(
              'language_save_failed',
              'Sprache konnte nicht gespeichert werden.',
            ),
          ),
        ),
      );
      return;
    }

    await Future.wait([
      loadOrders(),
      loadWeekOrders(silent: true),
      loadOrderHistory(),
    ]);
  }

  Widget buildPremiumHeader() {
    return Container(
      height: 300,
      width: double.infinity,
      decoration: const BoxDecoration(
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(44),
          bottomRight: Radius.circular(44),
        ),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2F80FF), Color(0xFF0B5BEA), Color(0xFF062E9F)],
          stops: [0.0, 0.52, 1.0],
        ),
      ),
      child: Stack(
        children: [
          Positioned(
            top: -130,
            right: -80,
            child: Container(
              width: 310,
              height: 310,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.07),
              ),
            ),
          ),

          Positioned(
            top: 125,
            left: -110,
            child: Container(
              width: 270,
              height: 270,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0xFF60A5FA).withOpacity(0.12),
              ),
            ),
          ),

          Positioned(
            right: -70,
            bottom: 4,
            child: Transform.rotate(
              angle: -0.25,
              child: Container(
                width: 350,
                height: 130,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(80),
                  color: const Color(0xFF60A5FA).withOpacity(0.17),
                ),
              ),
            ),
          ),

          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    height: 150,
                    width: double.infinity,
                    child: Stack(
                      children: [
                        Align(
                          alignment: Alignment.topCenter,
                          child: Transform.translate(
                            offset: const Offset(0, -12),
                            child: Image.asset(
                              'assets/logo_white.png',
                              width: 145,
                              height: 145,
                              fit: BoxFit.contain,
                            ),
                          ),
                        ),

                        Align(
                          alignment: Alignment.topRight,
                          child: PopupMenuButton<String>(
                            offset: const Offset(0, 54),
                            elevation: 10,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                            icon: Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.12),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: Colors.white.withOpacity(0.15),
                                ),
                              ),
                              child: const Icon(
                                Icons.person_outline_rounded,
                                color: Colors.white,
                                size: 27,
                              ),
                            ),
                            onSelected: (value) async {
                              if (value == 'language') {
                                await showLanguageDialog();
                              } else if (value == 'push_notifications') {
                                await activatePushNotifications();
                              } else if (value == 'logout') {
                                await logout();
                              }
                            },
                            itemBuilder: (context) => [

                              if (_pushModuleEnabled)
                                PopupMenuItem<String>(
                                  value: 'push_notifications',
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.notifications_active_outlined,
                                        color: MyApp.blue,
                                      ),
                                      const SizedBox(width: 12),
                                      Flexible(
                                        child: Text(
                                          uiText(
                                            'push_notifications_activate',
                                            'Benachrichtigungen aktivieren',
                                          ),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),

                              if (appLanguage.enabled)
                                PopupMenuItem<String>(
                                  value: 'language',
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.language_rounded,
                                        color: MyApp.blue,
                                      ),
                                      SizedBox(width: 12),
                                      Text(
                                        'Sprache / Language',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              PopupMenuItem<String>(
                                value: 'logout',
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.logout_rounded,
                                      color: Colors.red,
                                    ),
                                    SizedBox(width: 12),
                                    Text(
                                      uiText('logout', 'Abmelden'),
                                      textDirection: appLanguage.textDirection,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget buildTimerCard() {
    final bool active = isRunning;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 20, 22, 18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(32),
        border: Border.all(color: Colors.white, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0B3A8F).withOpacity(0.15),
            blurRadius: 34,
            spreadRadius: 1,
            offset: const Offset(0, 16),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFF1F6FF), Color(0xFFDCEAFF)],
              ),
              boxShadow: [
                BoxShadow(
                  color: MyApp.blue.withOpacity(0.11),
                  blurRadius: 16,
                  offset: const Offset(0, 7),
                ),
              ],
            ),
            child: Icon(
              active ? Icons.timer_outlined : Icons.access_time_rounded,
              color: MyApp.blue,
              size: 28,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            uiText('working_time', 'Arbeitszeit'),
            textDirection: appLanguage.textDirection,
            style: TextStyle(
              fontSize: 21,
              color: MyApp.black,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 15),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              durationText(),
              maxLines: 1,
              style: const TextStyle(
                fontSize: 48,
                height: 1,
                fontWeight: FontWeight.w900,
                color: MyApp.black,
                letterSpacing: 1.2,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            active
                ? uiText('working_time_running', 'Arbeitszeit läuft')
                : isPaused
                ? uiText('stopped', 'Gestoppt')
                : uiText('ready_to_start', 'Bereit zum Start'),
            style: const TextStyle(
              fontSize: 16,
              color: MyApp.muted,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(19),
                gradient: active
                    ? const LinearGradient(
                        colors: [Color(0xFFFF525A), Color(0xFFE31825)],
                      )
                    : const LinearGradient(
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                        colors: [
                          Color(0xFF2B7DFF),
                          Color(0xFF0B5BEA),
                          Color(0xFF073FC9),
                        ],
                      ),
                boxShadow: [
                  BoxShadow(
                    color: active
                        ? MyApp.red.withOpacity(0.28)
                        : MyApp.blue.withOpacity(0.32),
                    blurRadius: 18,
                    offset: const Offset(0, 9),
                  ),
                ],
              ),
              child: ElevatedButton.icon(
                onPressed: () async {
                  if (isRunning) {
                    await stopTime(finishDay: false);
                  } else {
                    await startTime();
                  }
                },
                icon: Icon(
                  active ? Icons.stop_rounded : Icons.play_arrow_rounded,
                  size: 32,
                ),
                label: Text(
                  active ? uiText('stop', 'Stopp') : uiText('start', 'Start'),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(19),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget buildEmptyOrdersCard({bool includeTitle = true}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(22, 28, 22, 28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF10234A).withOpacity(0.08),
            blurRadius: 28,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (includeTitle) ...[
            Text(
              uiText('orders_today', 'Aufträge heute'),
              textDirection: appLanguage.textDirection,
              style: TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.w900,
                color: MyApp.black,
              ),
            ),
            const SizedBox(height: 22),
          ],
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(22, 29, 22, 29),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(22),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFFF8FAFF), Color(0xFFEDF4FF)],
              ),
              border: Border.all(color: const Color(0xFFE4EDFC)),
            ),
            child: Column(
              children: [
                Container(
                  width: 78,
                  height: 78,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE5EFFF),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: const Icon(
                    Icons.assignment_turned_in_outlined,
                    color: MyApp.blue,
                    size: 44,
                  ),
                ),
                const SizedBox(height: 21),
                Text(
                  uiText('no_orders_planned', 'Keine Aufträge geplant'),
                  textDirection: appLanguage.textDirection,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w900,
                    color: MyApp.black,
                  ),
                ),
                const SizedBox(height: 9),
                Text(
                  uiText(
                    'no_orders_today',
                    'Für heute sind keine Aufträge geplant.\n'
                        'Viel Erfolg bei deinen Aufgaben!',
                  ),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.5,
                    color: MyApp.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> buildOrderCards() {
    return orders.map<Widget>((order) {
      final String objectName = displayObjectName(order);

      final bool isSpecialOrder =
          order['is_special'] == true || order['order_type'] == 'special';

      final String customerName = (order['customer_name'] ?? '')
          .toString()
          .trim();

      final String title =
          (translatedContent(order, 'title') ?? uiText('order', 'Auftrag'))
              .toString();

      final String internalNotes = (order['internal_notes'] ?? '')
          .toString()
          .trim();

      final bool showInternalNoteIndicator = internalNotes.isNotEmpty;

      final bool internalNoteUnread =
          order['internal_notes_employee_unread'] == true;

      final bool internalNoteAdminUnread =
          order['internal_notes_admin_unread'] == true;

      final String internalNoteLastSender =
          (order['internal_notes_last_sender'] ?? '').toString();

      final Color internalNoteColor;

      if (internalNoteUnread) {
        internalNoteColor = MyApp.red;
      } else if (internalNoteLastSender == 'employee' &&
          !internalNoteAdminUnread) {
        internalNoteColor = MyApp.green;
      } else {
        internalNoteColor = MyApp.blue;
      }

      final String startTime = order['start_time']?.toString() ?? '';

      final String endTime = order['end_time']?.toString() ?? '';

      final String timeText = startTime.isNotEmpty && endTime.isNotEmpty
          ? '$startTime–$endTime'
          : startTime.isNotEmpty
          ? startTime
          : uiText('no_time', 'Keine Uhrzeit');

      final String orderKey = (order['assignment_id'] ?? order['order_id'])
          .toString();

      final bool expanded = expandedOrders.contains(orderKey);

      final bool orderTimeIsRunning =
          runningOrderTime != null &&
          runningOrderTime!['order_id'] == order['order_id'];

      return Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: const Color(0xFFE4EAF3)),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF10234A).withOpacity(0.08),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      width: 6,
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFF3182FF), Color(0xFF0746D7)],
                        ),
                      ),
                    ),

                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(18),
                              onTap: () {
                                setState(() {
                                  selectedOrder = order;

                                  if (expanded) {
                                    expandedOrders.remove(orderKey);
                                  } else {
                                    expandedOrders.add(orderKey);
                                  }
                                });
                              },
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          timeText,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 15,
                                            height: 1,
                                            fontWeight: FontWeight.w900,
                                            color: MyApp.blue,
                                          ),
                                        ),
                                      ),

                                      Icon(
                                        expanded
                                            ? Icons.keyboard_arrow_up_rounded
                                            : Icons.keyboard_arrow_down_rounded,
                                        size: 30,
                                        color: MyApp.black,
                                      ),
                                    ],
                                  ),

                                  const SizedBox(height: 10),

                                  if (isSpecialOrder &&
                                      customerName.isNotEmpty) ...[
                                    Text(
                                      customerName,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w700,
                                        color: MyApp.muted,
                                      ),
                                    ),

                                    const SizedBox(height: 5),
                                  ],

                                  Text(
                                    objectName,
                                    maxLines: 2,
                                    softWrap: true,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 20,
                                      height: 1.08,
                                      fontWeight: FontWeight.w900,
                                      color: MyApp.black,
                                    ),
                                  ),

                                  if (title.trim().isNotEmpty) ...[
                                    const SizedBox(height: 6),

                                    Text(
                                      title,
                                      textDirection: appLanguage.textDirection,
                                      maxLines: 2,
                                      softWrap: true,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        height: 1.15,
                                        fontWeight: FontWeight.w600,
                                        color: MyApp.muted,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),

                            if (expanded) ...[
                              const SizedBox(height: 16),
                              const Divider(),
                              const SizedBox(height: 12),

                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 9,
                                ),
                                decoration: BoxDecoration(
                                  color: softGreen,
                                  borderRadius: BorderRadius.circular(999),
                                  border: Border.all(
                                    color: const Color(0xFFBBF7D0),
                                  ),
                                ),
                                child: Text(
                                  orderTimeIsRunning
                                      ? uiText(
                                              'order_time_running',
                                              'Auftragszeit läuft',
                                            ) +
                                            ': ${orderTimeText(order)}'
                                      : uiText('order_time', 'Auftragszeit') +
                                            ': ${orderTimeText(order)}',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: planyraGreen,
                                  ),
                                ),
                              ),

                              const SizedBox(height: 14),

                              SizedBox(
                                width: double.infinity,
                                height: 50,
                                child: ElevatedButton.icon(
                                  onPressed: () async {
                                    setState(() {
                                      selectedOrder = order;
                                    });

                                    if (orderTimeIsRunning) {
                                      await stopOrderTime();
                                    } else {
                                      await startOrderTime(order['order_id']);
                                    }

                                    await loadCurrentOrderTime();
                                    await loadOrders();
                                  },
                                  icon: Icon(
                                    orderTimeIsRunning
                                        ? Icons.stop_rounded
                                        : Icons.play_arrow_rounded,
                                  ),
                                  label: Text(
                                    orderTimeIsRunning
                                        ? uiText(
                                            'stop_order',
                                            'Auftrag stoppen',
                                          )
                                        : uiText(
                                            'start_order',
                                            'Auftrag starten',
                                          ),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 15,
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: orderTimeIsRunning
                                        ? MyApp.red
                                        : MyApp.blue,
                                    foregroundColor: Colors.white,
                                    elevation: 0,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                ),
                              ),

                              const SizedBox(height: 10),

                              SizedBox(
                                width: double.infinity,
                                height: 50,
                                child: OutlinedButton.icon(
                                  onPressed: () async {
                                    final int? orderId = int.tryParse(
                                      (order['order_id'] ?? order['id'])
                                              ?.toString() ??
                                          '',
                                    );

                                    if (orderId != null &&
              order['push_individual_read_status'] != true &&
              order['internal_notes_employee_unread'] == true) {
                                      final bool marked =
                                          await markInternalNotesRead(orderId);

                                      if (marked) {
                                        order['internal_notes_employee_unread'] =
                                            false;

                                        if (mounted) {
                                          setState(() {});
                                        }

                                        await loadWeekOrders(silent: true);
                                      }
                                    }

                                    if (!mounted) return;

                                    showTaskSheet(
                                      Map<String, dynamic>.from(order),
                                    );
                                  },
                                  icon: const Icon(Icons.checklist_rounded),
                                  label: Text(
                                    uiText('open_tasks', 'Aufgaben öffnen'),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: MyApp.blue,
                                    side: const BorderSide(
                                      color: MyApp.blue,
                                      width: 1.5,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    textStyle: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          if (showInternalNoteIndicator)
            Positioned(
              top: -7,
              right: -7,
              child: IgnorePointer(
                child: Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: internalNoteColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: const [
                      BoxShadow(
                        blurRadius: 6,
                        offset: Offset(0, 2),
                        color: Color(0x40000000),
                      ),
                    ],
                  ),
                  child: const Text(
                    'i',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      height: 1,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    }).toList();
  }

  Widget buildStartPage() {
    return RefreshIndicator(
      onRefresh: loadAll,
      color: MyApp.blue,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.zero,
        children: [
          SizedBox(
            height: 500,
            child: Stack(
              clipBehavior: Clip.antiAlias,
              children: [
                buildPremiumHeader(),

                Positioned(
                  left: 20,
                  right: 20,
                  top: 185,
                  child: buildTimerCard(),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 34),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (orders.isEmpty)
                  buildEmptyOrdersCard()
                else ...[
                  Text(
                    uiText('orders_today', 'Aufträge heute'),
                    textDirection: appLanguage.textDirection,
                    style: TextStyle(
                      fontSize: 27,
                      fontWeight: FontWeight.w900,
                      color: MyApp.black,
                    ),
                  ),

                  const SizedBox(height: 18),

                  ...buildOrderCards(),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget buildOrdersTabs() {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: const Color(0xFFE9EDF5),
        borderRadius: BorderRadius.circular(17),
      ),
      child: Row(
        children: [
          Expanded(
            child: buildOrdersTabButton(
              index: 0,
              label: uiText('week_overview', 'Wochenübersicht'),
            ),
          ),
          Expanded(
            child: buildOrdersTabButton(
              index: 1,
              label: uiText('history', 'Historie'),
            ),
          ),
        ],
      ),
    );
  }

  Widget buildOrdersTabButton({required int index, required String label}) {
    final selected = selectedOrdersTab == index;

    return InkWell(
      onTap: () async {
        setState(() {
          selectedOrdersTab = index;
        });

        if (index == 0) {
          await loadWeekOrders();
        } else {
          await loadOrderHistory();
        }
      },
      borderRadius: BorderRadius.circular(13),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? MyApp.blue : Colors.transparent,
          borderRadius: BorderRadius.circular(13),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            color: selected ? Colors.white : MyApp.black,
          ),
        ),
      ),
    );
  }

  Widget buildWeekSelector() {
    return Row(
      children: [
        buildWeekArrowButton(
          icon: Icons.chevron_left_rounded,
          onTap: previousWeek,
        ),

        const SizedBox(width: 10),

        Expanded(
          child: InkWell(
            onTap: selectWeekDate,
            borderRadius: BorderRadius.circular(18),
            child: Container(
              height: 58,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: MyApp.line),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.calendar_month_outlined, color: MyApp.blue),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      weekLabel(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                        color: MyApp.black,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        const SizedBox(width: 10),

        buildWeekArrowButton(
          icon: Icons.chevron_right_rounded,
          onTap: nextWeek,
        ),
      ],
    );
  }

  Widget buildWeekArrowButton({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(18),
      child: Container(
        width: 52,
        height: 58,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: MyApp.line),
        ),
        child: Icon(icon, size: 30, color: MyApp.black),
      ),
    );
  }

  Widget buildCustomerSearch() {
    return TextField(
      controller: customerSearchController,
      onChanged: (value) {
        setState(() {
          customerSearch = value;
        });
      },
      decoration: InputDecoration(
        hintText: uiText('search_orders', 'Kunde, Objekt oder Auftrag suchen'),
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: customerSearch.isNotEmpty
            ? IconButton(
                onPressed: () {
                  customerSearchController.clear();

                  setState(() {
                    customerSearch = '';
                  });
                },
                icon: const Icon(Icons.close_rounded),
              )
            : null,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: MyApp.line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: MyApp.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: MyApp.blue, width: 1.5),
        ),
      ),
    );
  }

  Widget buildHistorySearch() {
    return TextField(
      controller: historySearchController,
      onChanged: (value) {
        setState(() {
          historySearch = value;
        });
      },
      decoration: InputDecoration(
        hintText: uiText('search_history', 'Historie durchsuchen...'),
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: historySearch.isNotEmpty
            ? IconButton(
                icon: const Icon(Icons.close),
                onPressed: () {
                  historySearchController.clear();

                  setState(() {
                    historySearch = '';
                  });
                },
              )
            : null,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(18)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: MyApp.line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(18),
          borderSide: const BorderSide(color: MyApp.blue, width: 1.5),
        ),
      ),
    );
  }

  Widget buildWeekDayHeader(double dayWidth) {
    final labels = [
      uiText('monday_short', 'Mo'),
      uiText('tuesday_short', 'Di'),
      uiText('wednesday_short', 'Mi'),
      uiText('thursday_short', 'Do'),
      uiText('friday_short', 'Fr'),
    ];

    return Container(
      height: 62,
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: MyApp.line)),
      ),
      child: Row(
        children: [
          const SizedBox(width: timeColumnWidth),

          for (int index = 0; index < 5; index++)
            SizedBox(
              width: dayWidth,
              child: Container(
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  border: Border(left: BorderSide(color: MyApp.line)),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      labels[index],
                      textDirection: appLanguage.textDirection,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: MyApp.black,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      shortDate(selectedWeekStart.add(Duration(days: index))),
                      style: const TextStyle(fontSize: 8, color: MyApp.muted),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget buildCalendarGrid(double dayWidth) {
    return Column(
      children: [
        for (int hour = calendarStartHour; hour < calendarEndHour; hour++)
          SizedBox(
            height: calendarHourHeight,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: timeColumnWidth,
                  child: Transform.translate(
                    offset: const Offset(0, -6),
                    child: Text(
                      '${twoDigits(hour)}:00',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w600,
                        color: MyApp.muted,
                      ),
                    ),
                  ),
                ),

                for (int day = 0; day < 5; day++)
                  SizedBox(
                    width: dayWidth,
                    child: Container(
                      decoration: const BoxDecoration(
                        border: Border(
                          left: BorderSide(color: MyApp.line),
                          top: BorderSide(color: MyApp.line),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget buildCalendarOrderCard(dynamic order) {
    final String objectName = displayObjectName(order);

    final String title =
        (translatedContent(order, 'title') ?? uiText('order', 'Auftrag'))
            .toString();

    final String internalNotes = (order['internal_notes'] ?? '')
        .toString()
        .trim();

    final bool showInternalNoteIndicator = internalNotes.isNotEmpty;

    final bool internalNoteUnread =
        order['internal_notes_employee_unread'] == true;

    final bool internalNoteAdminUnread =
        order['internal_notes_admin_unread'] == true;

    final String internalNoteLastSender =
        (order['internal_notes_last_sender'] ?? '').toString();

    final Color internalNoteColor;

    if (internalNoteUnread) {
      internalNoteColor = MyApp.red;
    } else if (internalNoteLastSender == 'employee' &&
        !internalNoteAdminUnread) {
      internalNoteColor = MyApp.green;
    } else {
      internalNoteColor = MyApp.blue;
    }

    final String startTime = order['start_time']?.toString() ?? '';

    final String endTime = order['end_time']?.toString() ?? '';

    final String timeText = startTime.isNotEmpty && endTime.isNotEmpty
        ? '$startTime–$endTime'
        : startTime;

    return Material(
      color: const Color(0xFFEAF2FF),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: () async {
          final int? orderId = int.tryParse(
            (order['order_id'] ?? order['id'])?.toString() ?? '',
          );

          if (orderId != null &&
              order['push_individual_read_status'] != true &&
              order['internal_notes_employee_unread'] == true) {
            final bool marked = await markInternalNotesRead(orderId);

            if (marked) {
              order['internal_notes_employee_unread'] = false;

              if (mounted) {
                setState(() {});
              }

              await loadOrders();
              await loadWeekOrders(silent: true);
            }
          }

          if (!mounted) return;

          showTaskSheet(Map<String, dynamic>.from(order));
        },
        borderRadius: BorderRadius.circular(10),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: double.infinity,
              height: double.infinity,
              padding: const EdgeInsets.fromLTRB(3, 3, 3, 3),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF9EC3FF)),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final double height = constraints.maxHeight;

                  final bool verySmall = height < 42;
                  final bool small = height < 62;
                  final bool medium = height < 90;

                  final double timeFont = verySmall
                      ? 6.0
                      : small
                      ? 7.0
                      : 8.0;

                  final double objectFont = verySmall
                      ? 6.5
                      : small
                      ? 7.5
                      : medium
                      ? 8.5
                      : 9.0;

                  final double titleFont = small ? 6.5 : 7.5;

                  return ClipRect(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          timeText,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: timeFont,
                            height: 1,
                            fontWeight: FontWeight.w900,
                            color: MyApp.blue,
                          ),
                        ),

                        const SizedBox(height: 1),

                        Text(
                          objectName,
                          maxLines: 2,
                          softWrap: true,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: objectFont,
                            height: 1,
                            fontWeight: FontWeight.w900,
                            color: MyApp.black,
                          ),
                        ),

                        if (!verySmall && title.trim().isNotEmpty) ...[
                          const SizedBox(height: 1),

                          Text(
                            title,
                            textDirection: appLanguage.textDirection,
                            maxLines: small ? 1 : 2,
                            softWrap: true,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: titleFont,
                              height: 1,
                              fontWeight: FontWeight.w600,
                              color: MyApp.muted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ),

            if (showInternalNoteIndicator)
              Positioned(
                top: -7,
                right: -7,
                child: IgnorePointer(
                  child: Container(
                    width: 22,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: internalNoteColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                      boxShadow: const [
                        BoxShadow(
                          blurRadius: 6,
                          offset: Offset(0, 2),
                          color: Color(0x40000000),
                        ),
                      ],
                    ),
                    child: const Text(
                      'i',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        height: 1,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  String weekStatusDateKey(DateTime date) {
    final String year = date.year.toString().padLeft(4, '0');

    final String month = date.month.toString().padLeft(2, '0');

    final String day = date.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  Map<String, dynamic>? weekStatusForDate(DateTime date) {
    final String dateKey = weekStatusDateKey(date);

    for (final dynamic rawStatus in weekDayStatuses) {
      if (rawStatus is! Map) {
        continue;
      }

      final Map<String, dynamic> status = Map<String, dynamic>.from(rawStatus);

      if (status['date']?.toString() == dateKey) {
        return status;
      }
    }

    return null;
  }

  List<Widget> buildCalendarDayStatuses(double dayWidth) {
    final List<Widget> widgets = [];

    /*
   * Die bestehende App-Wochenübersicht zeigt
   * Montag bis Freitag.
   */
    for (int dayIndex = 0; dayIndex < 5; dayIndex++) {
      final DateTime date = selectedWeekStart.add(Duration(days: dayIndex));

      final Map<String, dynamic>? status = weekStatusForDate(date);

      if (status == null) {
        continue;
      }

      final String type = status['type']?.toString() ?? '';

      final String label = status['label']?.toString().trim().isNotEmpty == true
          ? status['label'].toString()
          : uiText('absent', 'Abwesend');

      Color backgroundColor;
      Color labelBackgroundColor;
      Color borderColor;
      Color textColor;

      switch (type) {
        case 'feiertag':
          backgroundColor = const Color(0x1F3B82F6);
          labelBackgroundColor = const Color(0xFFEFF6FF);
          borderColor = const Color(0xFF93C5FD);
          textColor = const Color(0xFF1D4ED8);
          break;

        case 'urlaub':
          backgroundColor = const Color(0x1F22C55E);
          labelBackgroundColor = const Color(0xFFF0FDF4);
          borderColor = const Color(0xFF86EFAC);
          textColor = const Color(0xFF15803D);
          break;

        case 'krank':
          backgroundColor = const Color(0x1FEF4444);
          labelBackgroundColor = const Color(0xFFFEF2F2);
          borderColor = const Color(0xFFFCA5A5);
          textColor = const Color(0xFFB91C1C);
          break;

        case 'frei':
          backgroundColor = const Color(0x1F10B981);
          labelBackgroundColor = const Color(0xFFECFDF5);
          borderColor = const Color(0xFF6EE7B7);
          textColor = const Color(0xFF047857);
          break;

        default:
          continue;
      }

      widgets.add(
        Positioned(
          left: timeColumnWidth + dayWidth * dayIndex,
          top: 0,
          width: dayWidth,
          height: (calendarEndHour - calendarStartHour) * calendarHourHeight,
          child: IgnorePointer(
            child: Container(
              color: backgroundColor,
              alignment: Alignment.topCenter,
              padding: const EdgeInsets.only(top: 8, left: 2, right: 2),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                decoration: BoxDecoration(
                  color: labelBackgroundColor,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: borderColor),
                ),
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 9,
                    height: 1.1,
                    fontWeight: FontWeight.w900,
                    color: textColor,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return widgets;
  }

  List<Widget> buildCalendarAssignments(
    List<dynamic> sourceOrders,
    double dayWidth,
  ) {
    final widgets = <Widget>[];

    for (final order in sourceOrders) {
      final date = DateTime.tryParse(order['date']?.toString() ?? '');

      if (date == null) continue;

      final dayIndex = date.weekday - 1;

      // Nur Montag bis Freitag
      if (dayIndex < 0 || dayIndex > 4) {
        continue;
      }

      final startMinutes = parseTimeMinutes(order['start_time']);

      if (startMinutes == null) continue;

      final endMinutes =
          parseTimeMinutes(order['end_time']) ??
          startMinutes + parseInteger(order['duration_minutes'], fallback: 60);

      final calendarStartMinutes = calendarStartHour * 60;

      final calendarEndMinutes = calendarEndHour * 60;

      if (endMinutes <= calendarStartMinutes) {
        continue;
      }

      if (startMinutes >= calendarEndMinutes) {
        continue;
      }

      final visibleStart = startMinutes < calendarStartMinutes
          ? calendarStartMinutes
          : startMinutes;

      final visibleEnd = endMinutes > calendarEndMinutes
          ? calendarEndMinutes
          : endMinutes;

      final top =
          ((visibleStart - calendarStartMinutes) / 60) * calendarHourHeight;

      final calculatedHeight =
          ((visibleEnd - visibleStart) / 60) * calendarHourHeight;

      final cardHeight = calculatedHeight < 36 ? 36.0 : calculatedHeight;

      widgets.add(
        Positioned(
          left: timeColumnWidth + dayWidth * dayIndex + 0.5,
          top: top + 2,
          width: dayWidth - 1,
          height: cardHeight - 4,
          child: buildCalendarOrderCard(order),
        ),
      );
    }

    return widgets;
  }

  Widget buildWeeklyCalendar() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth;

        final dayWidth = (availableWidth - timeColumnWidth - 2) / 5;

        return Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: MyApp.line),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              buildWeekDayHeader(dayWidth),

              SizedBox(
                height:
                    (calendarEndHour - calendarStartHour) * calendarHourHeight,
                child: Stack(
                  clipBehavior: Clip.hardEdge,
                  children: [
                    buildCalendarGrid(dayWidth),

                    ...buildCalendarDayStatuses(dayWidth),

                    ...buildCalendarAssignments(filteredWeekOrders, dayWidth),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget buildEmptyWeekCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: MyApp.line),
      ),
      child: Column(
        children: [
          Icon(Icons.calendar_today_outlined, size: 46, color: MyApp.blue),
          SizedBox(height: 14),
          Text(
            uiText('no_orders_week', 'Keine Aufträge in dieser Woche'),
            textDirection: appLanguage.textDirection,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w900,
              color: MyApp.black,
            ),
          ),
          SizedBox(height: 7),
          Text(
            uiText(
              'no_orders_week_description',
              'Für diese Kalenderwoche sind '
                  'keine Aufträge eingeplant.',
            ),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 15, color: MyApp.muted),
          ),
        ],
      ),
    );
  }

  Widget buildWeekOverview() {
    return Column(
      children: [
        buildWeekSelector(),

        const SizedBox(height: 14),

        buildCustomerSearch(),

        const SizedBox(height: 18),

        if (isWeekLoading)
          const Padding(
            padding: EdgeInsets.all(40),
            child: CircularProgressIndicator(),
          )
        else if (filteredWeekOrders.isEmpty && weekDayStatuses.isEmpty)
          buildEmptyWeekCard()
        else
          buildWeeklyCalendar(),
      ],
    );
  }

  Widget buildHistoryOverview() {
    if (isHistoryLoading) {
      return const Padding(
        padding: EdgeInsets.all(40),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (historyOrders.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(28),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: MyApp.line),
        ),
        child: Column(
          children: [
            Icon(Icons.history_rounded, size: 48, color: MyApp.blue),
            SizedBox(height: 14),
            Text(
              uiText('no_order_history', 'Noch keine Auftragshistorie'),
              textDirection: appLanguage.textDirection,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                color: MyApp.black,
              ),
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        buildHistorySearch(),

        const SizedBox(height: 18),

        ...filteredHistoryOrders.map<Widget>((order) {
          final customer =
              order['customer']?['name'] ??
              order['customer_name'] ??
              uiText('no_customer', 'Kein Kunde');

          final String objectName = displayObjectName(order);

          final title =
              translatedContent(order, 'title') ?? uiText('order', 'Auftrag');

          return Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: MyApp.line),
            ),
            child: InkWell(
              onTap: () {
                showTaskSheet(Map<String, dynamic>.from(order));
              },
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: const BoxDecoration(
                        color: softGreen,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check_rounded,
                        color: planyraGreen,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            customer.toString(),
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: MyApp.black,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            title.toString(),
                            textDirection: appLanguage.textDirection,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: MyApp.black,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            objectName.toString(),
                            style: const TextStyle(
                              fontSize: 14,
                              color: MyApp.muted,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            '${order['date'] ?? ''} · '
                            '${order['start_time'] ?? ''} – '
                            '${order['end_time'] ?? ''}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: MyApp.blue,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right_rounded, color: MyApp.muted),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ],
    );
  }

  Widget buildOrdersPage() {
    return RefreshIndicator(
      onRefresh: () async {
        if (selectedOrdersTab == 0) {
          await loadWeekOrders();
        } else {
          await loadOrderHistory();
        }
      },
      color: MyApp.blue,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          MediaQuery.of(context).size.width < 390 ? 8 : 20,
          14,
          MediaQuery.of(context).size.width < 390 ? 8 : 20,
          34,
        ),
        children: [
          SafeArea(
            bottom: false,
            child: Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF2A79FF), Color(0xFF0647D5)],
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                        color: MyApp.blue.withOpacity(0.25),
                        blurRadius: 18,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.assignment_outlined,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 15),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        uiText('orders', 'Aufträge'),
                        textDirection: appLanguage.textDirection,
                        style: TextStyle(
                          fontSize: 30,
                          fontWeight: FontWeight.w900,
                          color: MyApp.black,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        uiText(
                          'weekly_planning_history',
                          'Wochenplanung und Historie',
                        ),
                        textDirection: appLanguage.textDirection,
                        style: TextStyle(fontSize: 15, color: MyApp.muted),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          buildOrdersTabs(),

          const SizedBox(height: 22),

          if (selectedOrdersTab == 0)
            buildWeekOverview()
          else
            buildHistoryOverview(),
        ],
      ),
    );
  }

  List<dynamic> get filteredWeekOrders {
    final query = customerSearch.trim().toLowerCase();

    if (query.isEmpty) {
      return weekOrders;
    }

    return weekOrders.where((order) {
      final customer =
          (order['customer']?['name'] ?? order['customer_name'] ?? '')
              .toString()
              .toLowerCase();

      final objectName = displayObjectName(order).toLowerCase();

      final title =
          ((order['title'] ?? '').toString() +
                  ' ' +
                  (translatedContent(order, 'title') ?? ''))
              .toLowerCase();

      final orderNumber = (order['order_number'] ?? '')
          .toString()
          .toLowerCase();

      return customer.contains(query) ||
          objectName.contains(query) ||
          title.contains(query) ||
          orderNumber.contains(query);
    }).toList();
  }

  Widget buildNavigationItem({
    required int index,
    required IconData icon,
    required String label,
  }) {
    final bool selected = _selectedNavigationIndex == index;

    return InkWell(
      onTap: () async {
        setState(() {
          _selectedNavigationIndex = index;
        });

        if (index == 1) {
          if (selectedOrdersTab == 0) {
            await loadWeekOrders();
          } else {
            await loadOrderHistory();
          }
        }
      },
      borderRadius: BorderRadius.circular(22),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 28,
              color: selected ? MyApp.blue : const Color(0xFF68738A),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
                color: selected ? MyApp.blue : const Color(0xFF68738A),
              ),
            ),
            const SizedBox(height: 4),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: selected ? 32 : 0,
              height: 4,
              decoration: BoxDecoration(
                color: MyApp.blue,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<dynamic> get filteredHistoryOrders {
    final query = historySearch.trim().toLowerCase();

    if (query.isEmpty) {
      return historyOrders;
    }

    return historyOrders.where((order) {
      final customer =
          (order['customer']?['name'] ?? order['customer_name'] ?? '')
              .toString()
              .toLowerCase();

      final objectName = (order['object_site']?['name'] ?? '')
          .toString()
          .toLowerCase();

      final title =
          ((order['title'] ?? '').toString() +
                  ' ' +
                  (translatedContent(order, 'title') ?? ''))
              .toLowerCase();

      final orderNumber = (order['order_number'] ?? '')
          .toString()
          .toLowerCase();

      final date = (order['date'] ?? '').toString().toLowerCase();

      return customer.contains(query) ||
          objectName.contains(query) ||
          title.contains(query) ||
          orderNumber.contains(query) ||
          date.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: _selectedNavigationIndex == 0
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: MyApp.background,
        body: IndexedStack(
          index: _selectedNavigationIndex,
          children: [buildStartPage(), buildOrdersPage()],
        ),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(30),
              topRight: Radius.circular(30),
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF10234A).withOpacity(0.10),
                blurRadius: 30,
                offset: const Offset(0, -8),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 78,
              child: Row(
                children: [
                  Expanded(
                    child: buildNavigationItem(
                      index: 0,
                      icon: Icons.home_rounded,
                      label: uiText('start', 'Start'),
                    ),
                  ),
                  Expanded(
                    child: buildNavigationItem(
                      index: 1,
                      icon: Icons.assignment_outlined,
                      label: uiText('orders', 'Aufträge'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
