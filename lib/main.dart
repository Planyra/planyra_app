import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

const String apiBaseUrl = kDebugMode
    ? 'http://127.0.0.1:8000/api/employee'
    : 'https://staging.planyra.de/api/employee';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  static const Color black = Color(0xFF000000);
  static const Color blue = Color(0xFF2563EB);
  static const Color green = Color(0xFF15943A);
  static const Color red = Color(0xFFF2333A);
  static const Color background = Color(0xFFF7F8FA);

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
      home: const LoginScreen(),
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
        final data = jsonDecode(response.body);
        final token = data['token'];

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => TimeScreen(token: token),
          ),
        );
      } else {
        setState(() {
          error = 'Login fehlgeschlagen: ${response.statusCode} ${response.body}';
        });
      }
    } catch (e) {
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
      body: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'PLANYRA',
              style: TextStyle(
                fontSize: 36,
                fontWeight: FontWeight.w900,
                color: MyApp.black,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              apiBaseUrl,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11, color: Colors.grey),
            ),
            const SizedBox(height: 28),
            TextField(
              controller: loginController,
              decoration: const InputDecoration(
                labelText: 'E-Mail',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Passwort',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: isLoading ? null : login,
                style: ElevatedButton.styleFrom(
                  backgroundColor: MyApp.blue,
                  foregroundColor: Colors.white,
                ),
                child: Text(isLoading ? 'Lädt...' : 'Einloggen'),
              ),
            ),
            if (error.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text(
                error,
                style: const TextStyle(color: Colors.red),
                textAlign: TextAlign.center,
              ),
            ],
          ],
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

class _TimeScreenState extends State<TimeScreen> {
  bool isRunning = false;
  bool isLoading = true;
  DateTime? startedAt;
  Timer? timer;

  Map<String, dynamic>? runningEntry;
  List<dynamic> orders = [];
  Map<String, dynamic>? selectedOrder;

  @override
  void initState() {
    super.initState();
    loadAll();

    timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && isRunning) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> loadAll() async {
    setState(() {
      isLoading = true;
    });

    await loadCurrent();
    await loadOrders();

    if (mounted) {
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> loadCurrent() async {
    final response = await http.get(
      Uri.parse('$apiBaseUrl/time/current'),
      headers: {
        'Authorization': 'Bearer ${widget.token}',
        'Accept': 'application/json',
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      final entry = data['time_entry'];

      setState(() {
        isRunning = data['running'] == true;
        runningEntry = entry;
        startedAt = entry != null && entry['started_at'] != null
            ? DateTime.parse(entry['started_at']).toLocal()
            : null;
      });
    }
  }

  Future<void> loadOrders() async {
    final response = await http.get(
      Uri.parse('$apiBaseUrl/orders/today'),
      headers: {
        'Authorization': 'Bearer ${widget.token}',
        'Accept': 'application/json',
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);

      setState(() {
        orders = data['orders'] ?? [];
        if (orders.isNotEmpty && selectedOrder == null) {
          selectedOrder = orders.first;
        }
      });
    }
  }

  Future<void> startTime() async {
    final Map<String, dynamic> body = {};

    if (selectedOrder != null && selectedOrder!['order_id'] != null) {
      body['order_id'] = selectedOrder!['order_id'];
    }

    final response = await http.post(
      Uri.parse('$apiBaseUrl/time/start'),
      headers: {
        'Authorization': 'Bearer ${widget.token}',
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(body),
    );

    if (response.statusCode == 200 || response.statusCode == 409) {
      await loadCurrent();
    }
  }

  Future<void> stopTime() async {
    final response = await http.post(
      Uri.parse('$apiBaseUrl/time/stop'),
      headers: {
        'Authorization': 'Bearer ${widget.token}',
        'Accept': 'application/json',
      },
    );

    if (response.statusCode == 200 || response.statusCode == 404) {
      await loadCurrent();
    }
  }

  Future<void> toggleTask(int orderId, int taskId, bool completed) async {
    final response = await http.post(
      Uri.parse('$apiBaseUrl/orders/$orderId/tasks/$taskId/toggle'),
      headers: {
        'Authorization': 'Bearer ${widget.token}',
        'Accept': 'application/json',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({
        'completed': completed,
      }),
    );

    if (response.statusCode == 200) {
      await loadOrders();
    }
  }

    void showTaskSheet(Map<String, dynamic> order) {
    final List<dynamic> tasks = order['tasks'] ?? [];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 22, 22, 34),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 44,
                      height: 5,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      order['customer']?['name'] ?? 'Kunde',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w900,
                        color: MyApp.black,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      order['object_site']?['name'] ?? 'Objekt',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 18,
                        color: Colors.grey,
                      ),
                    ),
                    const SizedBox(height: 22),
                    if (tasks.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(20),
                        child: Text(
                          'Keine Aufgaben für diesen Auftrag hinterlegt.',
                          style: TextStyle(fontSize: 18),
                          textAlign: TextAlign.center,
                        ),
                      )
                    else
                      Flexible(
                        child: ListView(
                          shrinkWrap: true,
                          children: tasks.map((task) {
                            final bool completed = task['completed'] == true;

                            return CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              value: completed,
                              activeColor: MyApp.green,
                              title: Text(
                                task['name'] ?? 'Aufgabe',
                                style: const TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: task['description'] != null &&
                                      task['description'].toString().isNotEmpty
                                  ? Text(task['description'])
                                  : null,
                              onChanged: (value) async {
                                task['completed'] = value == true;
                                setSheetState(() {});

                                await toggleTask(
                                  order['order_id'],
                                  task['id'],
                                  value == true,
                                );
                              },
                            );
                          }).toList(),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  String durationText() {
    if (!isRunning || startedAt == null) return '00:00:00';

    final diff = DateTime.now().difference(startedAt!);
    final h = diff.inHours.toString().padLeft(2, '0');
    final m = diff.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = diff.inSeconds.remainder(60).toString().padLeft(2, '0');

    return '$h:$m:$s';
  }

  String currentOrderTitle() {
    final source = isRunning ? runningEntry : selectedOrder;

    if (source == null) return 'Kein Auftrag ausgewählt';

    final order = source['order'];
    if (order != null && order['title'] != null) {
      return order['title'];
    }

    if (source['title'] != null) {
      return source['title'];
    }

    return 'Auftrag';
  }

  String currentOrderAddress() {
    final source = isRunning ? runningEntry : selectedOrder;

    if (source == null) return 'Bitte Auftrag auswählen';

    final objectSite = source['object_site'] ?? source['order']?['object_site'];

    if (objectSite == null) return 'Keine Objektadresse';

    final name = objectSite['name'] ?? '';
    final street = objectSite['street'] ?? '';
    final postcode = objectSite['postcode'] ?? '';
    final city = objectSite['city'] ?? '';

    final parts = [
      name,
      street,
      '$postcode $city'.trim(),
    ].where((value) => value.toString().trim().isNotEmpty).join(', ');

    return parts.isEmpty ? 'Keine Objektadresse' : parts;
  }

  String timeRange(dynamic order) {
    final start = order['start_time'] ?? '';
    final end = order['end_time'] ?? '';

    if (start.toString().isEmpty && end.toString().isEmpty) {
      return 'Keine Uhrzeit';
    }

    return '$start - $end';
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: loadAll,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 22, 20, 32),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: const [
                  Icon(Icons.menu, size: 34, color: MyApp.blue),
                  Text(
                    'PLANYRA',
                    style: TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      color: MyApp.black,
                      letterSpacing: 1.2,
                    ),
                  ),
                  Icon(Icons.person_outline, size: 36, color: MyApp.blue),
                ],
              ),
              const SizedBox(height: 28),
              Container(
                padding: const EdgeInsets.fromLTRB(22, 28, 22, 24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(26),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 16,
                      offset: const Offset(0, 8),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Text(
                      isRunning ? 'Gestartet' : 'Nicht gestartet',
                      style: const TextStyle(
                        fontSize: 22,
                        color: MyApp.black,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 24),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        durationText(),
                        maxLines: 1,
                        style: const TextStyle(
                          fontSize: 64,
                          height: 1,
                          fontWeight: FontWeight.w900,
                          color: MyApp.black,
                          letterSpacing: 1.5,
                        ),
                      ),
                    ),
                    const SizedBox(height: 32),
                    SizedBox(
                      width: double.infinity,
                      height: 70,
                      child: ElevatedButton.icon(
                        onPressed: isRunning ? stopTime : startTime,
                        icon: Icon(
                          isRunning ? Icons.stop : Icons.play_arrow,
                          color: Colors.white,
                          size: 34,
                        ),
                        label: Text(
                          isRunning ? 'Stopp' : 'Start',
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            color: Colors.white,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isRunning ? MyApp.red : MyApp.green,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          elevation: 0,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 34),
              const Text(
                'Aktueller Auftrag',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: MyApp.black,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.04),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 76,
                      height: 76,
                      decoration: const BoxDecoration(
                        color: MyApp.blue,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.apartment,
                        color: Colors.white,
                        size: 42,
                      ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            currentOrderTitle(),
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.w900,
                              color: MyApp.black,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            currentOrderAddress(),
                            style: const TextStyle(
                              fontSize: 20,
                              color: MyApp.black,
                              fontWeight: FontWeight.w400,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 34),
              const Text(
                'Aufträge heute',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: MyApp.black,
                ),
              ),
              const SizedBox(height: 16),
              if (orders.isEmpty)
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: const Text(
                    'Keine Aufträge für heute vorhanden.',
                    style: TextStyle(fontSize: 18, color: MyApp.black),
                  ),
                )
           else
  ...orders.map((order) {
    final bool selected =
        selectedOrder?['assignment_id'] == order['assignment_id'];

    final customerName = order['customer']?['name'] ?? 'Kein Kunde';
    final objectName = order['object_site']?['name'] ?? 'Kein Objekt';
    final orderNumber = order['order_number'] ?? '-';

    final street = order['object_site']?['street'] ?? '';
    final postcode = order['object_site']?['postcode'] ?? '';
    final city = order['object_site']?['city'] ?? '';

    final address = [
      street,
      '$postcode $city'.trim(),
    ].where((value) => value.toString().trim().isNotEmpty).join(', ');

    return GestureDetector(
      onTap: () {
        setState(() {
          selectedOrder = order;
        });

        showTaskSheet(Map<String, dynamic>.from(order));
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected ? MyApp.blue : Colors.transparent,
            width: 2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: selected ? MyApp.blue : const Color(0xFFEFF4FF),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.assignment_outlined,
                color: selected ? Colors.white : MyApp.blue,
                size: 30,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    customerName,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: MyApp.black,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    timeRange(order),
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: MyApp.blue,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Auftrag: $orderNumber',
                    style: const TextStyle(
                      fontSize: 16,
                      color: MyApp.black,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Objekt: $objectName',
                    style: const TextStyle(
                      fontSize: 16,
                      color: MyApp.black,
                    ),
                  ),
                  if (address.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      address,
                      style: const TextStyle(
                        fontSize: 15,
                        color: Colors.grey,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  Row(
                    children: const [
                      Icon(Icons.checklist, size: 18, color: MyApp.green),
                      SizedBox(width: 6),
                      Text(
                        'Aufgaben öffnen',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: MyApp.green,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }),
            ],
          ),
        ),
      ),
    );
  }
}