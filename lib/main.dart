import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  runApp(const StudentPortalApp());
}

const navy = Color(0xFF142B4A);
const teal = Color(0xFF087E8B);
const subjects = <String>[
  'Programming',
  'Database Systems',
  'Mobile App Development',
  'Discrete Mathematics',
  'Computer Networks',
];

class StudentPortalApp extends StatelessWidget {
  const StudentPortalApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Student Academic Portal',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: teal),
        scaffoldBackgroundColor: const Color(0xFFF4F7FB),
        appBarTheme: const AppBarTheme(
          backgroundColor: navy,
          foregroundColor: Colors.white,
          centerTitle: false,
        ),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 1,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        inputDecorationTheme: InputDecorationTheme(
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      home: const DashboardScreen(),
    );
  }
}

class PortalData {
  static final db = FirebaseFirestore.instance;
  static DocumentReference<Map<String, dynamic>> student(String id) =>
      db.collection('students').doc(id);
  static CollectionReference<Map<String, dynamic>> results(String id) =>
      student(id).collection('results');
  static DocumentReference<Map<String, dynamic>> fee(String id) =>
      student(id).collection('fees').doc('current');

  static Future<void> seedSample() async {
    final ref = student('101');
    final snap = await ref.get();
    if (!snap.exists) {
      await ref.set({
        'name': 'Ali',
        'registrationNumber': '101',
        'department': 'Computer Science',
        'semester': 5,
        'email': 'ali@example.com',
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    for (var i = 0; i < subjects.length; i++) {
      final id = subjectId(subjects[i]);
      final resultRef = results('101').doc(id);
      if (!(await resultRef.get()).exists) {
        final marks = [85, 78, 92, 70, 80][i];
        await resultRef.set({
          'subject': subjects[i],
          'obtainedMarks': marks,
          'totalMarks': 100,
          'percentage': marks.toDouble(),
          'grade': gradeFor(marks.toDouble()),
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
    }
    final feeRef = fee('101');
    if (!(await feeRef.get()).exists) {
      await feeRef.set({
        'totalFee': 85000,
        'paidFee': 55000,
        'remainingFee': 30000,
        'paidPercentage': 55000 / 85000 * 100,
        'remainingPercentage': 30000 / 85000 * 100,
        'paymentStatus': 'Partially Paid',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
  }
}

String subjectId(String value) =>
    value.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');

String gradeFor(double percentage) {
  if (percentage >= 90) return 'A+';
  if (percentage >= 80) return 'A';
  if (percentage >= 70) return 'B';
  if (percentage >= 60) return 'C';
  if (percentage >= 50) return 'D';
  return 'F';
}

void showMessage(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
      backgroundColor: error ? Colors.red.shade700 : navy,
    ),
  );
}

Future<bool> confirmDelete(BuildContext context, String title) async {
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Delete $title?'),
          content: const Text('This action cannot be undone.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete'),
            ),
          ],
        ),
      ) ??
      false;
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController tabs;
  int selected = 0;
  bool seeding = false;

  @override
  void initState() {
    super.initState();
    tabs = TabController(length: 3, vsync: this);
    _prepare();
  }

  Future<void> _prepare() async {
    setState(() => seeding = true);
    try {
      await PortalData.seedSample();
    } catch (e) {
      if (mounted)
        showMessage(context, 'Firestore setup error: $e', error: true);
    } finally {
      if (mounted) setState(() => seeding = false);
    }
  }

  @override
  void dispose() {
    tabs.dispose();
    super.dispose();
  }

  void selectDrawer(int index) {
    Navigator.pop(context);
    setState(() => selected = index);
    if (index == 1) tabs.animateTo(0);
    if (index == 2) tabs.animateTo(1);
    if (index == 3) tabs.animateTo(2);
    if (index == 4) {
      setState(() => selected = 0);
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const SettingsScreen()),
      );
    }
  }

  Future<void> openUriStudent() async {
    const raw = 'studentapp://student/101?name=Ali&semester=5';
    final uri = Uri.parse(raw);
    if (uri.scheme != 'studentapp' ||
        uri.host != 'student' ||
        uri.pathSegments.length != 1 ||
        uri.pathSegments.first.isEmpty) {
      showMessage(context, 'Invalid student URI.', error: true);
      return;
    }
    final regNo = uri.pathSegments.first;
    try {
      final doc = await PortalData.student(regNo).get();
      if (!mounted) return;
      if (doc.exists) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => StudentDetailsScreen(
              student: doc.data()!,
              source: 'Firestore record',
            ),
          ),
        );
      } else {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => StudentDetailsScreen(
              student: {
                'name': uri.queryParameters['name'] ?? 'Unknown',
                'registrationNumber': regNo,
                'department': 'Not provided in URI',
                'semester':
                    int.tryParse(uri.queryParameters['semester'] ?? '') ?? 0,
                'email': 'Not provided in URI',
              },
              source: 'URI demonstration fallback (not a Firestore record)',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted)
        showMessage(context, 'Could not retrieve student: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardTabs(
        tabs: tabs,
        onOpenProfile: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const StudentDetailsFromFirestore(),
          ),
        ),
      ),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Student Academic Portal'),
        actions: [
          IconButton(
            tooltip: 'Refresh sample data',
            onPressed: _prepare,
            icon: const Icon(Icons.refresh),
          ),
        ],
        bottom: selected != 4
            ? TabBar(
                controller: tabs,
                indicatorColor: Colors.white,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white70,
                tabs: const [
                  Tab(icon: Icon(Icons.person_outline), text: 'Profile'),
                  Tab(icon: Icon(Icons.school_outlined), text: 'Results'),
                  Tab(
                    icon: Icon(Icons.account_balance_wallet_outlined),
                    text: 'Fee Summary',
                  ),
                ],
              )
            : null,
      ),
      drawer: NavigationDrawer(
        selectedIndex: selected,
        onDestinationSelected: selectDrawer,
        children: const [
          Padding(
            padding: EdgeInsets.fromLTRB(24, 22, 16, 18),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 25,
                  backgroundColor: teal,
                  child: Icon(Icons.school, color: Colors.white),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'CAMPUS PORTAL\nStudent Services',
                    style: TextStyle(fontWeight: FontWeight.bold, height: 1.5),
                  ),
                ),
              ],
            ),
          ),
          NavigationDrawerDestination(
            icon: Icon(Icons.dashboard_outlined),
            label: Text('Dashboard'),
          ),
          NavigationDrawerDestination(
            icon: Icon(Icons.person_outline),
            label: Text('Student Profile'),
          ),
          NavigationDrawerDestination(
            icon: Icon(Icons.menu_book_outlined),
            label: Text('Academic Results'),
          ),
          NavigationDrawerDestination(
            icon: Icon(Icons.payments_outlined),
            label: Text('Fee Details'),
          ),
          NavigationDrawerDestination(
            icon: Icon(Icons.settings_outlined),
            label: Text('Settings'),
          ),
        ],
      ),
      body: Stack(
        children: [
          pages.first,
          if (seeding)
            const Align(
              alignment: Alignment.topCenter,
              child: LinearProgressIndicator(),
            ),
        ],
      ),
      floatingActionButton: selected != 4
          ? FloatingActionButton.extended(
              onPressed: openUriStudent,
              icon: const Icon(Icons.link),
              label: const Text('Open Student by URI'),
            )
          : null,
    );
  }
}

class DashboardTabs extends StatelessWidget {
  final TabController tabs;
  final VoidCallback onOpenProfile;
  const DashboardTabs({
    super.key,
    required this.tabs,
    required this.onOpenProfile,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: TabBarView(
            controller: tabs,
            children: [
              ProfileTab(onOpenProfile: onOpenProfile),
              const ResultsTab(),
              const FeeTab(),
            ],
          ),
        ),
      ],
    );
  }
}

class ProfileTab extends StatelessWidget {
  final VoidCallback onOpenProfile;
  const ProfileTab({super.key, required this.onOpenProfile});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: PortalData.student('101').snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError)
          return Center(child: Text('Error: ${snapshot.error}'));
        if (!snapshot.hasData)
          return const Center(child: CircularProgressIndicator());
        if (!snapshot.data!.exists)
          return const Center(child: Text('Student 101 not found.'));
        final s = snapshot.data!.data()!;
        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const HeaderBlock(
              eyebrow: 'STUDENT OVERVIEW',
              title: 'Welcome back',
              subtitle: 'Your academic information at a glance.',
            ),
            const SizedBox(height: 18),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const CircleAvatar(
                          radius: 30,
                          backgroundColor: Color(0xFFE2F3F3),
                          child: Icon(Icons.person, color: teal, size: 32),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s['name'] ?? '',
                                style: Theme.of(context).textTheme.titleLarge
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              Text(
                                'Registration No. ${s['registrationNumber'] ?? ''}',
                                style: const TextStyle(color: Colors.black54),
                              ),
                            ],
                          ),
                        ),
                        const Icon(Icons.verified, color: teal),
                      ],
                    ),
                    const Divider(height: 28),
                    InfoLine(
                      icon: Icons.account_tree_outlined,
                      label: 'Department',
                      value: '${s['department'] ?? ''}',
                    ),
                    InfoLine(
                      icon: Icons.calendar_month_outlined,
                      label: 'Semester',
                      value: '${s['semester'] ?? ''}',
                    ),
                    InfoLine(
                      icon: Icons.email_outlined,
                      label: 'Email',
                      value: '${s['email'] ?? ''}',
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: onOpenProfile,
                        icon: const Icon(Icons.open_in_new),
                        label: const Text('View Full Profile'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const StudentListScreen()),
              ),
              icon: const Icon(Icons.manage_accounts_outlined),
              label: const Text('Manage Student Records (Firestore CRUD)'),
            ),
            const SizedBox(height: 14),
            const Row(
              children: [
                Expanded(
                  child: StatCard(
                    icon: Icons.school,
                    title: 'Semester',
                    value: '05',
                    caption: 'Current semester',
                  ),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: StatCard(
                    icon: Icons.menu_book,
                    title: 'Subjects',
                    value: '05',
                    caption: 'Registered subjects',
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class ResultsTab extends StatefulWidget {
  const ResultsTab({super.key});
  @override
  State<ResultsTab> createState() => _ResultsTabState();
}

class _ResultsTabState extends State<ResultsTab> {
  final Map<String, TextEditingController> controllers = {
    for (var i = 0; i < subjects.length; i++)
      subjects[i]: TextEditingController(
        text: ['85', '78', '92', '70', '80'][i],
      ),
  };
  bool calculated = true;
  String? error;

  @override
  void dispose() {
    for (final c in controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> calculateAndSave() async {
    int total = 0;
    for (final subject in subjects) {
      final mark = int.tryParse(controllers[subject]!.text);
      if (mark == null || mark < 0 || mark > 100) {
        setState(() {
          error = 'Enter a valid mark from 0 to 100 for $subject.';
          calculated = false;
        });
        return;
      }
      total += mark;
    }
    final percentage = total / 500 * 100;
    final batch = FirebaseFirestore.instance.batch();
    for (final subject in subjects) {
      final mark = int.parse(controllers[subject]!.text);
      batch.set(PortalData.results('101').doc(subjectId(subject)), {
        'subject': subject,
        'obtainedMarks': mark,
        'totalMarks': 100,
        'percentage': mark.toDouble(),
        'grade': gradeFor(mark.toDouble()),
        'updatedAt': FieldValue.serverTimestamp(),
      });
    }
    try {
      await batch.commit();
      if (!mounted) return;
      setState(() {
        error = null;
        calculated = true;
      });
      showMessage(context, 'Results saved successfully.');
    } catch (e) {
      if (mounted) showMessage(context, 'Save failed: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = controllers.values.fold<int>(
      0,
      (sum, c) => sum + (int.tryParse(c.text) ?? 0),
    );
    final percent = total / 500 * 100;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const HeaderBlock(
          eyebrow: 'ACADEMICS',
          title: 'Academic results',
          subtitle: 'Enter marks and calculate your semester performance.',
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                for (final subject in subjects)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: Text(
                            subject,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        SizedBox(
                          width: 100,
                          child: TextField(
                            controller: controllers[subject],
                            keyboardType: TextInputType.number,
                            textAlign: TextAlign.center,
                            decoration: const InputDecoration(
                              labelText: 'Marks',
                              suffixText: '/100',
                            ),
                            onChanged: (_) => setState(() {}),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      error!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: calculateAndSave,
                    icon: const Icon(Icons.calculate_outlined),
                    label: const Text('Calculate & Save Result'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        if (calculated)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'CALCULATED RESULT',
                    style: TextStyle(
                      color: teal,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _metric('Obtained', '$total / 500'),
                      _metric('Percentage', '${percent.toStringAsFixed(2)}%'),
                      _metric('Grade', gradeFor(percent)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        const Text(
          'Saved subject records',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: PortalData.results('101').snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) return Text('Error: ${snapshot.error}');
            if (!snapshot.hasData) return const LinearProgressIndicator();
            return Column(
              children: snapshot.data!.docs.map((doc) {
                final d = doc.data();
                return Card(
                  child: ListTile(
                    title: Text(d['subject'] ?? ''),
                    subtitle: Text(
                      '${d['obtainedMarks']}/${d['totalMarks']}  •  Grade ${d['grade']}',
                    ),
                    trailing: IconButton(
                      tooltip: 'Delete result',
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () async {
                        if (await confirmDelete(context, 'result')) {
                          try {
                            await doc.reference.delete();
                            if (context.mounted)
                              showMessage(context, 'Result deleted.');
                          } catch (e) {
                            if (context.mounted)
                              showMessage(
                                context,
                                'Delete failed: $e',
                                error: true,
                              );
                          }
                        }
                      },
                    ),
                  ),
                );
              }).toList(),
            );
          },
        ),
      ],
    );
  }
}

Widget _metric(String label, String value) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Text(label, style: const TextStyle(color: Colors.black54, fontSize: 12)),
    const SizedBox(height: 5),
    Text(
      value,
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: navy,
      ),
    ),
  ],
);

class FeeTab extends StatefulWidget {
  const FeeTab({super.key});
  @override
  State<FeeTab> createState() => _FeeTabState();
}

class _FeeTabState extends State<FeeTab> {
  final totalController = TextEditingController(text: '85000');
  final paidController = TextEditingController(text: '55000');
  String? error;
  double total = 85000;
  double paid = 55000;

  @override
  void dispose() {
    totalController.dispose();
    paidController.dispose();
    super.dispose();
  }

  Future<void> calculateAndSave() async {
    final t = double.tryParse(totalController.text);
    final p = double.tryParse(paidController.text);
    if (t == null || p == null || t <= 0 || p < 0 || t < 0 || p > t) {
      setState(
        () => error = 'Enter valid fees. Total must be above zero and paid fee cannot exceed total.',
      );
      return;
    }
    try {
      await PortalData.fee('101').set({
        'totalFee': t,
        'paidFee': p,
        'remainingFee': t - p,
        'paidPercentage': p / t * 100,
        'remainingPercentage': (t - p) / t * 100,
        'paymentStatus': p == 0
            ? 'Unpaid'
            : (p == t ? 'Paid' : 'Partially Paid'),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      if (!mounted) return;
      setState(() {
        total = t;
        paid = p;
        error = null;
      });
      showMessage(context, 'Fee record saved successfully.');
    } catch (e) {
      if (mounted) showMessage(context, 'Save failed: $e', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final remaining = total - paid;
    final progress = (paid / total).clamp(0.0, 1.0);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const HeaderBlock(
          eyebrow: 'ACCOUNTS',
          title: 'Semester fee summary',
          subtitle: 'Track your fee payment and outstanding balance.',
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              children: [
                TextField(
                  controller: totalController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Total Semester Fee (Rs.)',
                    prefixText: 'Rs. ',
                  ),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: paidController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Fee Paid (Rs.)',
                    prefixText: 'Rs. ',
                  ),
                ),
                if (error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      error!,
                      style: const TextStyle(color: Colors.red),
                    ),
                  ),
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: calculateAndSave,
                    icon: const Icon(Icons.calculate_outlined),
                    label: const Text('Calculate & Save Fee'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'REMAINING FEE',
                  style: TextStyle(
                    color: Colors.black54,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Rs. ${remaining.toStringAsFixed(0)}',
                  style: const TextStyle(
                    fontSize: 30,
                    color: navy,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('Payment progress'),
                    Text(
                      '${(progress * 100).toStringAsFixed(2)}%',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: progress,
                  minHeight: 10,
                  borderRadius: BorderRadius.circular(8),
                ),
                const SizedBox(height: 12),
                Text('Paid: Rs. ${paid.toStringAsFixed(0)}'),
                Text(
                  'Remaining percentage: ${((1 - progress) * 100).toStringAsFixed(2)}%',
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: PortalData.fee('101').snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) return Text('Error: ${snapshot.error}');
            if (!snapshot.hasData || !snapshot.data!.exists)
              return const SizedBox.shrink();
            final d = snapshot.data!.data()!;
            return Card(
              child: ListTile(
                leading: const Icon(Icons.cloud_done, color: teal),
                title: const Text('Firestore fee record'),
                subtitle: Text(
                  '${d['paymentStatus']} • Rs. ${d['remainingFee']} remaining',
                ),
                trailing: IconButton(
                  tooltip: 'Delete fee record',
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () async {
                    if (await confirmDelete(context, 'fee record')) {
                      try {
                        await PortalData.fee('101').delete();
                        if (context.mounted)
                          showMessage(context, 'Fee record deleted.');
                      } catch (e) {
                        if (context.mounted)
                          showMessage(
                            context,
                            'Delete failed: $e',
                            error: true,
                          );
                      }
                    }
                  },
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

class StudentListScreen extends StatelessWidget {
  const StudentListScreen({super.key});

  Future<void> studentForm(
    BuildContext context, {
    String? id,
    Map<String, dynamic>? data,
  }) async {
    final name = TextEditingController(text: data?['name'] ?? '');
    final reg = TextEditingController(text: id ?? '');
    final department = TextEditingController(
      text: data?['department'] ?? 'Computer Science',
    );
    final semester = TextEditingController(text: '${data?['semester'] ?? 5}');
    final email = TextEditingController(text: data?['email'] ?? '');
    final formKey = GlobalKey<FormState>();
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(id == null ? 'Add Student' : 'Edit Student'),
        content: SizedBox(
          width: 420,
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _formField(name, 'Student name'),
                  _formField(reg, 'Registration number', enabled: id == null),
                  _formField(department, 'Department'),
                  _formField(semester, 'Semester', number: true),
                  _formField(email, 'Email address'),
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate())
                Navigator.pop(dialogContext, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (result == true) {
      try {
        final key = reg.text.trim();
        await PortalData.student(key).set({
          'name': name.text.trim(),
          'registrationNumber': key,
          'department': department.text.trim(),
          'semester': int.parse(semester.text.trim()),
          'email': email.text.trim(),
          if (id == null) 'createdAt': FieldValue.serverTimestamp(),
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
        if (context.mounted)
          showMessage(context, 'Student saved successfully.');
      } catch (e) {
        if (context.mounted)
          showMessage(context, 'Save failed: $e', error: true);
      }
    }
    name.dispose();
    reg.dispose();
    department.dispose();
    semester.dispose();
    email.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const HeaderBlock(
            eyebrow: 'DATABASE',
            title: 'Student records',
            subtitle:
                'Create, view, edit, and delete Firestore student documents.',
          ),
          const SizedBox(height: 14),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: () => studentForm(context),
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Add Student'),
            ),
          ),
          const SizedBox(height: 12),
          StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('students')
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.hasError)
                return Text('Firestore error: ${snapshot.error}');
              if (!snapshot.hasData)
                return const Center(child: CircularProgressIndicator());
              if (snapshot.data!.docs.isEmpty)
                return const Text('No student records found.');
              return Column(
                children: snapshot.data!.docs.map((doc) {
                  final s = doc.data();
                  return Card(
                    child: ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.person)),
                      title: Text('${s['name'] ?? 'Unnamed'}'),
                      subtitle: Text(
                        'Reg: ${doc.id} • ${s['department'] ?? ''} • Semester ${s['semester'] ?? ''}',
                      ),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => StudentDetailsScreen(
                            student: s,
                            source: 'Firestore record',
                          ),
                        ),
                      ),
                      trailing: Wrap(
                        spacing: 0,
                        children: [
                          IconButton(
                            tooltip: 'Edit student',
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () =>
                                studentForm(context, id: doc.id, data: s),
                          ),
                          IconButton(
                            tooltip: 'Delete student',
                            icon: const Icon(
                              Icons.delete_outline,
                              color: Colors.red,
                            ),
                            onPressed: () async {
                              if (await confirmDelete(
                                context,
                                'student and related records',
                              )) {
                                try {
                                  final resultDocs = await PortalData.results(
                                    doc.id,
                                  ).get();
                                  final batch = FirebaseFirestore.instance
                                      .batch();
                                  for (final r in resultDocs.docs) {
                                    batch.delete(r.reference);
                                  }
                                  batch.delete(PortalData.fee(doc.id));
                                  batch.delete(doc.reference);
                                  await batch.commit();
                                  if (context.mounted)
                                    showMessage(
                                      context,
                                      'Student and subcollection records deleted.',
                                    );
                                } catch (e) {
                                  if (context.mounted)
                                    showMessage(
                                      context,
                                      'Delete failed: $e',
                                      error: true,
                                    );
                                }
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ],
      ),
    );
  }
}

class StudentDetailsFromFirestore extends StatelessWidget {
  const StudentDetailsFromFirestore({super.key});
  @override
  Widget build(BuildContext context) {
    return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      future: PortalData.student('101').get(),
      builder: (context, snapshot) {
        if (snapshot.hasError)
          return Scaffold(
            body: Center(child: Text('Error: ${snapshot.error}')),
          );
        if (!snapshot.hasData)
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        if (!snapshot.data!.exists)
          return const Scaffold(
            body: Center(child: Text('Student not found.')),
          );
        return StudentDetailsScreen(
          student: snapshot.data!.data()!,
          source: 'Firestore record',
        );
      },
    );
  }
}

class StudentDetailsScreen extends StatelessWidget {
  final Map<String, dynamic> student;
  final String source;
  const StudentDetailsScreen({
    super.key,
    required this.student,
    required this.source,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Student Details')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const CircleAvatar(radius: 38, child: Icon(Icons.person, size: 42)),
          const SizedBox(height: 12),
          Center(
            child: Text(
              '${student['name'] ?? ''}',
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          Center(
            child: Text(source, style: const TextStyle(color: Colors.black54)),
          ),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  InfoLine(
                    icon: Icons.badge_outlined,
                    label: 'Registration No.',
                    value: '${student['registrationNumber'] ?? ''}',
                  ),
                  InfoLine(
                    icon: Icons.account_tree_outlined,
                    label: 'Department',
                    value: '${student['department'] ?? ''}',
                  ),
                  InfoLine(
                    icon: Icons.calendar_month_outlined,
                    label: 'Semester',
                    value: '${student['semester'] ?? ''}',
                  ),
                  InfoLine(
                    icon: Icons.email_outlined,
                    label: 'Email',
                    value: '${student['email'] ?? ''}',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back),
            label: const Text('Back'),
          ),
        ],
      ),
    );
  }
}

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: const [
          HeaderBlock(
            eyebrow: 'PREFERENCES',
            title: 'Settings',
            subtitle: 'Application and database information.',
          ),
          SizedBox(height: 14),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.school_outlined),
                  title: Text('Student Academic Portal'),
                  subtitle: Text(
                    'Mobile Application Development – Assignment 4',
                  ),
                ),
                Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.cloud_outlined),
                  title: Text('Database'),
                  subtitle: Text('Firebase Cloud Firestore'),
                ),
                Divider(height: 1),
                ListTile(
                  leading: Icon(Icons.info_outline),
                  title: Text('Version'),
                  subtitle: Text('1.0.0'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class HeaderBlock extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String subtitle;
  const HeaderBlock({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          eyebrow,
          style: const TextStyle(
            color: teal,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.3,
            fontSize: 11,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          title,
          style: Theme.of(context).textTheme.headlineSmall
              ?.copyWith(fontWeight: FontWeight.bold, color: navy),
        ),
        const SizedBox(height: 4),
        Text(subtitle, style: const TextStyle(color: Colors.black54)),
      ],
    );
  }
}

class InfoLine extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const InfoLine({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          Icon(icon, color: teal, size: 21),
          const SizedBox(width: 12),
          Expanded(
            child: Text(label, style: const TextStyle(color: Colors.black54)),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class StatCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final String caption;
  const StatCard({
    super.key,
    required this.icon,
    required this.title,
    required this.value,
    required this.caption,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: teal),
            const SizedBox(height: 10),
            Text(
              value,
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: navy,
              ),
            ),
            Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(
              caption,
              style: const TextStyle(color: Colors.black54, fontSize: 11),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _formField(
  TextEditingController controller,
  String label, {
  bool number = false,
  bool enabled = true,
}) {
  return Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      enabled: enabled,
      keyboardType: number ? TextInputType.number : TextInputType.text,
      decoration: InputDecoration(labelText: label),
      validator: (value) {
        if (value == null || value.trim().isEmpty)
          return 'This field is required.';
        if (number && int.tryParse(value.trim()) == null)
          return 'Enter a valid number.';
        if (label == 'Email address' &&
            !RegExp(r'^[^@]+@[^@]+\.[^@]+$').hasMatch(value.trim())) {
          return 'Enter a valid email.';
        }
        return null;
      },
    ),
  );
}
