import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'screens/auth_screens.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'cubit/electricity_cubit.dart';
import 'screens/appliances_screen.dart';
import 'screens/charts_and_budget_screen.dart';
import 'screens/home_screen.dart';
import 'screens/meter_calculator_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/profile_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  runApp(const ElectricityCalculatorApp());
}

class ElectricityCalculatorApp extends StatelessWidget {
  const ElectricityCalculatorApp({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ElectricityCubit(),
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        title: 'حاسبة الكهرباء',
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
          useMaterial3: true,
        ),
        builder: (context, child) {
          return Directionality(
            textDirection: TextDirection.rtl,
            child: child!,
          );
        },
        home: const AuthGate(),
      ),
    );
  }
}

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final screens = <Widget>[
      // مؤقتاً زر "إضافة قراءة" بيفتح تاب القراءات (هيتبدل بـ bottom sheet في الخطوة 6)
      HomeScreen(onAddReading: () => setState(() => _selectedIndex = 1)),
      const MeterCalculatorScreen(),
      const ChartsAndBudgetScreen(),
      const AppliancesScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      body: screens[_selectedIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'الرئيسية',
          ),
          NavigationDestination(
            icon: Icon(Icons.speed_outlined),
            selectedIcon: Icon(Icons.speed),
            label: 'القراءات',
          ),
          NavigationDestination(
            icon: Icon(Icons.pie_chart_outline),
            selectedIcon: Icon(Icons.pie_chart),
            label: 'التحليلات',
          ),
          NavigationDestination(
            icon: Icon(Icons.kitchen_outlined),
            selectedIcon: Icon(Icons.kitchen),
            label: 'الأجهزة',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'حسابي',
          ),
        ],
      ),
    );
  }
}

/// بيشوف المستخدم مسجّل دخول ولا لأ، ويفتح الشاشة المناسبة:
/// مش مسجّل -> الدخول | مسجّل ولسه ماخلّصش الإعدادات الأولية -> Onboarding | غير كده -> الرئيسية
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasData) {
          return BlocBuilder<ElectricityCubit, ElectricityState>(
            buildWhen: (prev, curr) =>
                prev.settingsLoaded != curr.settingsLoaded ||
                prev.settings.onboardingDone != curr.settings.onboardingDone,
            builder: (context, state) {
              // لسه الإعدادات بتتحمّل من Firestore
              if (!state.settingsLoaded) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }
              if (!state.settings.onboardingDone) {
                return const OnboardingScreen();
              }
              return const MainNavigationScreen();
            },
          );
        }
        return const LoginScreen();
      },
    );
  }
}