import 'package:flutter/material.dart';
import 'distributor_dashboard.dart';

/// Main entry point for Distributor Portal
class DistributorMain extends StatelessWidget {
  const DistributorMain({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Distributor Portal',
      theme: ThemeData(
        primarySwatch: Colors.blue,
        useMaterial3: true,
      ),
      home: const DistributorDashboard(),
    );
  }
}
