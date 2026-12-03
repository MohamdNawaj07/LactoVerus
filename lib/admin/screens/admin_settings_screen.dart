import 'package:flutter/material.dart';
import '../../models/admin_model.dart';
import '../../services/firestore_service.dart';

class AdminSettingsScreen extends StatefulWidget {
  final String adminId;

  const AdminSettingsScreen({
    Key? key,
    required this.adminId,
  }) : super(key: key);

  @override
  State<AdminSettingsScreen> createState() => _AdminSettingsScreenState();
}

class _AdminSettingsScreenState extends State<AdminSettingsScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  late TextEditingController _defaultQRLimitController;
  late TextEditingController _maxQRLimitController;
  late TextEditingController _maintenanceMessageController;

  bool _maintenanceMode = false;
  bool _isLoading = true;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _defaultQRLimitController = TextEditingController();
    _maxQRLimitController = TextEditingController();
    _maintenanceMessageController = TextEditingController();
    _loadSettings();
  }

  @override
  void dispose() {
    _defaultQRLimitController.dispose();
    _maxQRLimitController.dispose();
    _maintenanceMessageController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    try {
      final settings = await _firestoreService.getAdminSettings();
      if (settings != null) {
        setState(() {
          _defaultQRLimitController.text =
              settings['defaultQRLimit']?.toString() ?? '10';
          _maxQRLimitController.text =
              settings['maxQRLimit']?.toString() ?? '100';
          _maintenanceMode = settings['maintenanceMode'] ?? false;
          _maintenanceMessageController.text =
              settings['maintenanceMessage'] ?? '';
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error loading settings: $e')),
        );
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _saveSettings() async {
    setState(() => _isSaving = true);

    try {
      final settings = {
        'defaultQRLimit': int.parse(_defaultQRLimitController.text),
        'maxQRLimit': int.parse(_maxQRLimitController.text),
        'maintenanceMode': _maintenanceMode,
        'maintenanceMessage': _maintenanceMessageController.text,
        'lastUpdated': DateTime.now(),
        'updatedBy': widget.adminId,
      };

      await _firestoreService.updateAdminSettings(settings);

      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Settings updated successfully')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _isSaving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // QR Limit Settings
            _buildSectionHeader(context, 'QR Code Limits'),
            const SizedBox(height: 16),
            TextField(
              controller: _defaultQRLimitController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Default QR Limit per Manufacturer',
                hintText: '10',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                prefixIcon: const Icon(Icons.qr_code_2),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _maxQRLimitController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'Maximum QR Limit (with approval)',
                hintText: '100',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                prefixIcon: const Icon(Icons.qr_code_2),
              ),
            ),
            const SizedBox(height: 32),

            // Maintenance Mode
            _buildSectionHeader(context, 'Maintenance Mode'),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    SwitchListTile(
                      title: const Text('Enable Maintenance Mode'),
                      subtitle: const Text('Disable access for all users'),
                      value: _maintenanceMode,
                      onChanged: (value) {
                        setState(() => _maintenanceMode = value);
                      },
                    ),
                    const SizedBox(height: 12),
                    if (_maintenanceMode)
                      TextField(
                        controller: _maintenanceMessageController,
                        decoration: InputDecoration(
                          labelText: 'Maintenance Message',
                          hintText: 'Enter message for users',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                        maxLines: 3,
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),

            // System Info
            _buildSectionHeader(context, 'System Information'),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildInfoRow('Last Updated',
                        DateTime.now().toString().split('.')[0]),
                    _buildInfoRow('Updated By', widget.adminId),
                    _buildInfoRow('Platform', 'Dairy Auth v1.0'),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),

            // Action Buttons
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _loadSettings,
                    child: const Text('Reset'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _saveSettings,
                    child: _isSaving
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : const Text('Save Settings'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Text(
      title,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey)),
          Text(value,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 12,
              )),
        ],
      ),
    );
  }
}
