import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';

// Set to false once you add your google-services.json and Firebase config.
// Leaving this true avoids startup crashes before Firebase is configured.
const bool useDemoMode = true;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (!useDemoMode) {
    await Firebase.initializeApp();
  }
  runApp(const SolarFishFeederApp());
}

class SolarFishFeederApp extends StatelessWidget {
  const SolarFishFeederApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Solar Fish Feeder',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primarySwatch: Colors.blue,
        scaffoldBackgroundColor: const Color(0xFFF4F7FA),
        fontFamily: 'Roboto',
      ),
      home: const DashboardScreen(),
    );
  }
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  // Control States (Synced to Microcontroller)
  bool isSystemOn = true;
  int dispenseGrams = 100; // Calibrated in 50g steps (e.g., 50g = 1 sec motor run)

  // Sensor States (Updated every 30 mins by Microcontroller)
  double dissolvedOxygen = 7.8; // mg/L (Critical: 2.0 - 3.5 mg/L)
  double temperature = 30.0;    // °C   (Safe: 28°C - 32°C)
  double phLevel = 7.4;         // pH   (Safe: 6.5 - 8.5)
  String lastReadingTime = "8:00 PM";

  // 24-Hour History Logs
  final List<Map<String, dynamic>> historyLogs = [
    {"time": "8:00 PM", "do": 7.8, "temp": 30.0, "ph": 7.4},
    {"time": "7:30 PM", "do": 7.6, "temp": 30.2, "ph": 7.3},
    {"time": "7:00 PM", "do": 7.5, "temp": 30.5, "ph": 7.5},
    {"time": "6:30 PM", "do": 7.9, "temp": 31.0, "ph": 7.4},
  ];

  late DatabaseReference _dbRef;

  @override
  void initState() {
    super.initState();
    if (!useDemoMode) {
      _dbRef = FirebaseDatabase.instance.ref('fish_feeder');
      _listenToFirebase();
    }
  }

  // Listen for real-time updates from the GSM/IoT Microcontroller
  void _listenToFirebase() {
    _dbRef.onValue.listen((DatabaseEvent event) {
      final data = event.snapshot.value as Map<dynamic, dynamic>?;
      if (data != null) {
        setState(() {
          isSystemOn = data['controls']?['system_on'] ?? true;
          dispenseGrams = data['controls']?['dispense_grams'] ?? 100;
          dissolvedOxygen = (data['sensors']?['do'] ?? 7.8).toDouble();
          temperature = (data['sensors']?['temp'] ?? 30.0).toDouble();
          phLevel = (data['sensors']?['ph'] ?? 7.4).toDouble();
          lastReadingTime = data['sensors']?['last_reading'] ?? "--:--";
        });
      }
    });
  }

  // Send System ON/OFF command to Microcontroller
  void _toggleSystem(bool turnOn) {
    setState(() => isSystemOn = turnOn);
    if (!useDemoMode) {
      _dbRef.child('controls/system_on').set(turnOn);
    }
  }

  // Adjust Feed Amount in 50g increments (1 sec calibration = 50g)
  void _updateFeedAmount(int change) {
    int newAmount = (dispenseGrams + change).clamp(50, 1000);
    // Calculate motor runtime based on your calibration (50g = 1 second)
    int motorDurationSeconds = (newAmount / 50).round();

    setState(() => dispenseGrams = newAmount);

    if (!useDemoMode) {
      _dbRef.child('controls').update({
        'dispense_grams': newAmount,
        'motor_duration_sec': motorDurationSeconds,
      });
    }
  }

  // Check if any parameter breaches thesis safety thresholds
  bool get hasCriticalAlert {
    return dissolvedOxygen <= 3.5 ||
        temperature < 28.0 ||
        temperature > 32.0 ||
        phLevel < 6.5 ||
        phLevel > 8.5;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Solar Fish Feeder IoT',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: const Color(0xFF0D47A1),
        centerTitle: true,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Critical Alert Banner (Triggers when water quality is unsafe)
            if (hasCriticalAlert)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.shade700,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: Colors.white),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'CRITICAL ALERT: Water parameter outside safe range!',
                        style: TextStyle(
                            color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),

            // 1. SYSTEM ON / OFF TOGGLE
            _buildSectionCard(
              child: Column(
                children: [
                  const Text(
                    'SYSTEM',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                      color: Color(0xFF0D47A1),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.blue.shade200),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => _toggleSystem(false),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              decoration: BoxDecoration(
                                color: !isSystemOn
                                    ? Colors.red.shade600
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Text(
                                'OFF',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: !isSystemOn
                                      ? Colors.white
                                      : Colors.grey.shade600,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => _toggleSystem(true),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              decoration: BoxDecoration(
                                color: isSystemOn
                                    ? const Color(0xFF1565C0)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Text(
                                'ON',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: isSystemOn
                                      ? Colors.white
                                      : Colors.grey.shade600,
                                ),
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

            const SizedBox(height: 16),

            // 2. DISPENSE FEED / 8 HRS STEPPER
            _buildSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Dispense Feed / 8 hrs',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0D47A1),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Calibrated: ${(dispenseGrams / 50).round()} sec motor spin (50g/sec)',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 18),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF0F4F8),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.blue.shade300),
                          ),
                          child: Text(
                            '${dispenseGrams}g',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 32,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0D47A1),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        children: [
                          _buildStepperButton(
                            icon: Icons.keyboard_arrow_up,
                            onTap: () => _updateFeedAmount(50),
                          ),
                          const SizedBox(height: 6),
                          _buildStepperButton(
                            icon: Icons.keyboard_arrow_down,
                            onTap: () => _updateFeedAmount(-50),
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 3. WATER QUALITY (30-MIN INTERVAL READINGS)
            _buildSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Water Quality',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0D47A1),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: _buildSensorBox(
                          label: 'D.O.',
                          value: dissolvedOxygen.toStringAsFixed(1),
                          unit: 'mg/L',
                          isAlert: dissolvedOxygen <= 3.5,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildSensorBox(
                          label: 'TEMP',
                          value: temperature.toStringAsFixed(1),
                          unit: '°C',
                          isAlert: temperature < 28.0 || temperature > 32.0,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: _buildSensorBox(
                          label: 'pH',
                          value: phLevel.toStringAsFixed(1),
                          unit: 'Level',
                          isAlert: phLevel < 6.5 || phLevel > 8.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Last time reading:',
                        style: TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w500),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.blue.shade50,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(color: Colors.blue.shade300),
                        ),
                        child: Text(
                          lastReadingTime,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0D47A1),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: 16),

            // 4. HISTORY LOG (24 HRS / 2 DAYS)
            _buildSectionCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'History (24 hrs)',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0D47A1),
                        ),
                      ),
                      Text(
                        'Every 30 mins',
                        style: TextStyle(
                            fontSize: 12, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: DataTable(
                      columnSpacing: 24,
                      headingRowHeight: 36,
                      columns: const [
                        DataColumn(
                            label: Text('Time',
                                style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(
                            label: Text('D.O.',
                                style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(
                            label: Text('Temp',
                                style: TextStyle(fontWeight: FontWeight.bold))),
                        DataColumn(
                            label: Text('pH',
                                style: TextStyle(fontWeight: FontWeight.bold))),
                      ],
                      rows: historyLogs.map((log) {
                        return DataRow(cells: [
                          DataCell(Text(log['time'].toString())),
                          DataCell(Text('${log['do']} mg/L')),
                          DataCell(Text('${log['temp']} °C')),
                          DataCell(Text('${log['ph']}')),
                        ]);
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionCard({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _buildStepperButton(
      {required IconData icon, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        width: 48,
        height: 36,
        decoration: BoxDecoration(
          color: const Color(0xFF1565C0),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon, color: Colors.white, size: 26),
      ),
    );
  }

  Widget _buildSensorBox({
    required String label,
    required String value,
    required String unit,
    required bool isAlert,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: isAlert ? Colors.red.shade50 : const Color(0xFFF0F4F8),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isAlert ? Colors.red : Colors.blue.shade300,
          width: 1.5,
        ),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: isAlert ? Colors.red.shade800 : const Color(0xFF0D47A1),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          Text(
            unit,
            style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
          ),
        ],
      ),
    );
  }
}