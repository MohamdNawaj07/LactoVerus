import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/firestore_service.dart';
import '../services/database_service.dart';
import '../services/auth_service.dart';
import '../core/theme.dart';

class SalesAnalyticsScreen extends StatefulWidget {
  const SalesAnalyticsScreen({Key? key}) : super(key: key);

  @override
  State<SalesAnalyticsScreen> createState() => _SalesAnalyticsScreenState();
}

class _SalesAnalyticsScreenState extends State<SalesAnalyticsScreen> {
  late FirestoreService _firestoreService;
  late DatabaseService _databaseService;
  late AuthService _authService;
  List<Map<String, dynamic>> _salesHistory = [];
  bool _isLoading = true;
  double _totalRevenue = 0.0;
  double _totalProfit = 0.0;
  int _totalSales = 0;

  @override
  void initState() {
    super.initState();
    _firestoreService = FirestoreService();
    _databaseService = DatabaseService();
    _authService = AuthService();
    _loadSalesData();
  }

  Future<void> _loadSalesData() async {
    try {
      final vendorId = _authService.currentUser?.uid ?? 'demo';
      final salesHistory = await _firestoreService.getSalesHistory(vendorId);
      
      double totalRev = 0.0;
      double totalProfit = 0.0;
      
      for (var sale in salesHistory) {
        totalRev += ((sale['totalRevenue'] ?? 0) as num).toDouble();
        totalProfit += ((sale['profit'] ?? 0) as num).toDouble();
      }

      if (mounted) {
        setState(() {
          _salesHistory = salesHistory;
          _totalRevenue = totalRev;
          _totalProfit = totalProfit;
          _totalSales = salesHistory.length;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading sales data: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sales Analytics'),
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              child: Column(
                children: [
                  // KPI Cards
                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _kpiCard(
                                title: 'Total Sales',
                                value: _totalSales.toString(),
                                icon: Icons.shopping_bag,
                                color: Colors.blue,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _kpiCard(
                                title: 'Total Revenue',
                                value: '₹${_totalRevenue.toStringAsFixed(0)}',
                                icon: Icons.trending_up,
                                color: Colors.green,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _kpiCard(
                                title: 'Total Profit',
                                value: '₹${_totalProfit.toStringAsFixed(0)}',
                                icon: Icons.monetization_on,
                                color: Colors.orange,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _kpiCard(
                                title: 'Avg Sale Value',
                                value: _totalSales > 0
                                    ? '₹${(_totalRevenue / _totalSales).toStringAsFixed(0)}'
                                    : '₹0',
                                icon: Icons.calculate,
                                color: Colors.purple,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Sales History
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Recent Sales',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                  if (_salesHistory.isEmpty)
                    Center(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 32.0),
                        child: Column(
                          children: [
                            const Icon(
                              Icons.trending_up,
                              size: 64,
                              color: Colors.grey,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'No sales yet',
                              style: GoogleFonts.poppins(color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                    )
                  else
                    ListView.builder(
                      physics: const NeverScrollableScrollPhysics(),
                      shrinkWrap: true,
                      padding: const EdgeInsets.all(12),
                      itemCount: _salesHistory.length,
                      itemBuilder: (context, index) {
                        final sale = _salesHistory[index];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: Padding(
                            padding: const EdgeInsets.all(12.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          sale['productName'] ?? 'Unknown',
                                          style: GoogleFonts.poppins(fontWeight: FontWeight.bold),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Qty: ${sale['quantitySold'] ?? 0}',
                                          style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey),
                                        ),
                                      ],
                                    ),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          '₹${(sale['totalRevenue'] ?? 0).toStringAsFixed(0)}',
                                          style: GoogleFonts.poppins(
                                            fontWeight: FontWeight.bold,
                                            color: Colors.green,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          'Profit: ₹${(sale['profit'] ?? 0).toStringAsFixed(0)}',
                                          style: GoogleFonts.poppins(
                                            fontSize: 12,
                                            color: Colors.blue,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  'Date: ${sale['saleDate']?.toString().split(' ')[0] ?? ''}',
                                  style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ),
    );
  }

  Widget _kpiCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: GoogleFonts.poppins(
                    color: Colors.grey,
                    fontSize: 12,
                  ),
                ),
                Icon(icon, color: color),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              value,
              style: GoogleFonts.poppins(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
