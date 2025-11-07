import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:roomsplit/screens/debt_details_screen.dart';
import 'screens/login_screen.dart';
import 'firebase_options.dart';
import 'screens/create_household_screen.dart';
import 'screens/dashboard_screen.dart';
import 'screens/add_expense_screen.dart';
import 'screens/chat_screen.dart';
import 'screens/statistics_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/todo_list_screen.dart';
import 'screens/manage_household_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/date_symbol_data_local.dart';

Future<void> fixAllExpensesHouseholdId() async {
  final user = FirebaseAuth.instance.currentUser;
  if (user == null) {
    print("❌ Kein Nutzer eingeloggt – Fixer-Skript abgebrochen!");
    return;
  }

  final userEmail = user.email;

  final householdQuery =
      await FirebaseFirestore.instance
          .collection('households')
          .where('members', arrayContains: userEmail)
          .limit(1)
          .get();

  if (householdQuery.docs.isEmpty) {
    print("❌ Kein Haushalt gefunden für den aktuellen Nutzer.");
    return;
  }

  final householdId = householdQuery.docs.first.id;
  print("✅ Verwende householdId: $householdId");

  final expensesQuery =
      await FirebaseFirestore.instance.collection('expenses').get();

  for (var doc in expensesQuery.docs) {
    await FirebaseFirestore.instance.collection('expenses').doc(doc.id).update({
      'householdId': householdId,
    });
    print("🔧 Geändert: ${doc.id}");
  }

  print("🎉 Fertig! Alle Ausgaben aktualisiert.");
}

Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  print("Hintergrundnachricht empfangen: ${message.messageId}");
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await initializeDateFormatting(
    'de_DE',
    null,
  ); // <- required for German month names

  //await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  try {
    final apps = Firebase.apps;
    if (apps.isEmpty) {
      print("📦 Firebase not initialized, initializing now...");
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    } else {
      print("✅ Firebase already initialized (${apps.length} apps)");
    }
  } catch (e) {
    print("⚠️ Firebase initialization failed: $e");
  }

  // Firebase Messaging Initialisierung
  final messaging = FirebaseMessaging.instance;
  try {
    await messaging.requestPermission();
    final token = await messaging.getToken();
    print("FCM Token: $token");
  } catch (e) {
    print("⚠️ Benachrichtigungen blockiert oder nicht erlaubt: $e");
  }

  FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
  FirebaseMessaging.onMessage.listen((RemoteMessage message) {
    if (message.notification != null) {
      final title = message.notification!.title ?? '';
      final body = message.notification!.body ?? '';
      // Use a global context to show SnackBar
      print("Nachricht empfangen: $title: $body");
    }
  });

  await fixAllExpensesHouseholdId();

  runApp(const RoomSplitApp());
}

class RoomSplitApp extends StatelessWidget {
  const RoomSplitApp({super.key});

  @override
  Widget build(BuildContext context) {
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      if (message.notification != null) {
        final title = message.notification!.title ?? '';
        final body = message.notification!.body ?? '';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("$title: $body")));
      }
    });
    return MaterialApp(
      title: 'RoomSplit',
      theme: ThemeData(primarySwatch: Colors.indigo),
      initialRoute: '/',
      routes: {
        '/': (context) => const LoginScreen(),
        '/create-household': (context) => const CreateHouseholdScreen(),
        '/dashboard': (context) => const DashboardScreen(),
        '/add-expense': (context) => const AddExpenseScreen(),
        '/statistics': (context) => const StatisticsScreen(),
        '/profile': (context) => const ProfileScreen(),
        '/debt-details': (context) {
          final householdId =
              ModalRoute.of(context)!.settings.arguments as String;
          return DebtDetailsScreen(householdId: householdId);
        },

        '/chat': (context) {
          final householdId =
              ModalRoute.of(context)!.settings.arguments as String;
          return ChatScreen(householdId: householdId);
        },
        '/todo': (context) {
          final householdId =
              ModalRoute.of(context)!.settings.arguments as String;
          return TodoListScreen(householdId: householdId);
        },
        '/manage-household': (context) {
          final householdId =
              ModalRoute.of(context)!.settings.arguments as String;
          return ManageHouseholdScreen(householdId: householdId);
        },
      },
    );
  }
}
