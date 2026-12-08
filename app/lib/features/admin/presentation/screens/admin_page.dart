import 'package:flutter/material.dart';

import 'package:ticklo/features/admin/presentation/screens/admin_approvals_screen.dart';
import 'package:ticklo/features/admin/presentation/screens/admin_directory_screen.dart';
import 'package:ticklo/features/admin/presentation/screens/admin_fraud_screen.dart';
import 'package:ticklo/features/admin/presentation/screens/admin_home_screen.dart';
import 'package:ticklo/features/admin/presentation/screens/admin_more_screen.dart';
import 'package:ticklo/features/admin/presentation/screens/admin_order_screen.dart';
import 'package:ticklo/features/admin/presentation/screens/admin_orders_screen.dart';
import 'package:ticklo/features/admin/presentation/screens/admin_society_screen.dart';
import 'package:ticklo/features/admin/presentation/screens/admin_user_screen.dart';

final _id = RegExp(r'^[0-9a-fA-F-]{36}$');

/// /admin/:page(/:id) to its screen (D-141). The pages are the website's
/// (/admin/users, /admin/orders/ORDER_ID, /admin/logs?tab=emails...) plus the
/// app's own groupings (directory, more), so a website link opens the same
/// thing in the app. Unknown pages show the admin home.
class AdminPage extends StatelessWidget {
  const AdminPage({super.key, required this.page, this.id, this.query = const {}});
  final String page;
  final String? id;
  final Map<String, String> query;

  @override
  Widget build(BuildContext context) {
    final i = id != null && _id.hasMatch(id!) ? id : null;
    final q = query['q'] ?? '';
    return switch (page) {
      'approvals' => const AdminApprovalsScreen(),
      'orders' when i != null => AdminOrderScreen(orderId: i),
      'orders' => AdminOrdersScreen(initialQuery: q),
      'fraud' => const AdminFraudScreen(),
      'users' when i != null => AdminUserScreen(userId: i),
      'societies' when i != null => AdminSocietyScreen(societyId: i),
      'users' => AdminDirectoryScreen(tab: 'users', filter: query['filter'], initialQuery: q),
      'societies' => AdminDirectoryScreen(tab: 'societies', filter: query['status'], initialQuery: q),
      'events' => AdminDirectoryScreen(tab: 'events', filter: query['show'], initialQuery: q),
      'directory' => AdminDirectoryScreen(tab: query['tab'], filter: query['filter'], initialQuery: q),
      'universities' || 'ambassadors' || 'decisions' || 'settings' => AdminMoreScreen(section: page),
      'logs' => const AdminMoreScreen(section: 'emails'),
      'more' => AdminMoreScreen(section: query['section']),
      _ => const AdminHomeScreen(),
    };
  }
}
