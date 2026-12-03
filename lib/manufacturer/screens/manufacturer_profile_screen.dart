import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/firestore_service.dart';
import '../../services/auth_service.dart';
import '../../core/constants.dart';

class ManufacturerProfileScreen extends StatefulWidget {
  final String manufacturerId;
  final String userEmail;

  const ManufacturerProfileScreen({
    Key? key,
    required this.manufacturerId,
    required this.userEmail,
  }) : super(key: key);

  @override
  State<ManufacturerProfileScreen> createState() =>
      _ManufacturerProfileScreenState();
}

class _ManufacturerProfileScreenState
    extends State<ManufacturerProfileScreen> {
  final FirestoreService _firestoreService = FirestoreService();
  final AuthService _authService = AuthService();
  final _formKey = GlobalKey<FormState>();

  late TextEditingController _companyNameController;
  late TextEditingController _contactPersonController;
  late TextEditingController _phoneController;
  late TextEditingController _addressController;
  late TextEditingController _cityController;
  late TextEditingController _stateController;
  late TextEditingController _pincodeController;
  late TextEditingController _certificationController;
  late TextEditingController _descriptionController;

  bool _isEditing = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _initializeControllers();
  }

  Future<void> _logout() async {
    try {
      await _authService.logout();
      if (mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil(
          '/login',
          (Route<dynamic> route) => false,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Logout failed: ${e.toString()}')),
        );
      }
    }
  }

  void _initializeControllers() {
    _companyNameController = TextEditingController();
    _contactPersonController = TextEditingController();
    _phoneController = TextEditingController();
    _addressController = TextEditingController();
    _cityController = TextEditingController();
    _stateController = TextEditingController();
    _pincodeController = TextEditingController();
    _certificationController = TextEditingController();
    _descriptionController = TextEditingController();
  }

  @override
  void dispose() {
    _companyNameController.dispose();
    _contactPersonController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _pincodeController.dispose();
    _certificationController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  void _loadProfileData(Map<String, dynamic> profileData) {
    _companyNameController.text = profileData['companyName'] ?? '';
    _contactPersonController.text = profileData['contactPerson'] ?? '';
    _phoneController.text = profileData['phone'] ?? '';
    _addressController.text = profileData['address'] ?? '';
    _cityController.text = profileData['city'] ?? '';
    _stateController.text = profileData['state'] ?? '';
    _pincodeController.text = profileData['pincode'] ?? '';
    _certificationController.text = profileData['certification'] ?? '';
    _descriptionController.text = profileData['description'] ?? '';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profile'),
        elevation: 0,
        actions: [
          if (!_isEditing)
            TextButton.icon(
              onPressed: () {
                setState(() {
                  _isEditing = true;
                });
              },
              icon: const Icon(Icons.edit),
              label: const Text('Edit'),
            ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'logout') {
                _logout();
              }
            },
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
              const PopupMenuItem<String>(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, size: 20),
                    SizedBox(width: 12),
                    Text('Logout'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: FutureBuilder<Map<String, dynamic>?>(
        future: _firestoreService.getManufacturerProfile(widget.manufacturerId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.store_outlined,
                      size: 64, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text('No profile information',
                      style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 24),
                  if (!_isEditing)
                    ElevatedButton.icon(
                      onPressed: () {
                        setState(() {
                          _isEditing = true;
                        });
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Create Profile'),
                    ),
                ],
              ),
            );
          }

          final profileData = snapshot.data ?? {};
          if (_companyNameController.text.isEmpty && profileData.isNotEmpty) {
            _loadProfileData(profileData);
          }

          if (_isEditing) {
            return _buildEditForm();
          }

          return _buildProfileView(context, profileData);
        },
      ),
    );
  }

  Widget _buildProfileView(
      BuildContext context, Map<String, dynamic> profileData) {
    final companyName = profileData['companyName'] ?? 'Not Set';
    final contactPerson = profileData['contactPerson'] ?? 'Not Set';
    final phone = profileData['phone'] ?? 'Not Set';
    final address = profileData['address'] ?? 'Not Set';
    final city = profileData['city'] ?? 'Not Set';
    final state = profileData['state'] ?? 'Not Set';
    final pincode = profileData['pincode'] ?? 'Not Set';
    final certification = profileData['certification'] ?? 'Not Certified';
    final description = profileData['description'] ?? 'No description';
    final memberSince = (profileData['createdAt'] as Timestamp?)?.toDate();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header Card
          Card(
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: LinearGradient(
                  colors: [Colors.blue[400]!, Colors.blue[600]!],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.factory, color: Colors.white, size: 48),
                  const SizedBox(height: 12),
                  Text(
                    companyName,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (memberSince != null)
                    Text(
                      'Member since ${memberSince.year}',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 12,
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Contact Information
          _buildSectionHeader(context, 'Contact Information'),
          _buildInfoTile('Contact Person', contactPerson, Icons.person),
          _buildInfoTile('Phone', phone, Icons.phone),
          _buildInfoTile('Email', widget.userEmail, Icons.email),
          const SizedBox(height: 24),

          // Location Information
          _buildSectionHeader(context, 'Location'),
          _buildInfoTile('Address', address, Icons.location_on),
          Row(
            children: [
              Expanded(
                child: _buildInfoTile('City', city, null),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _buildInfoTile('State', state, null),
              ),
            ],
          ),
          _buildInfoTile('Pincode', pincode, null),
          const SizedBox(height: 24),

          // Certification
          _buildSectionHeader(context, 'Certification'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Icon(
                    certification == 'Not Certified'
                        ? Icons.info_outline
                        : Icons.verified,
                    color: certification == 'Not Certified'
                        ? Colors.orange
                        : Colors.green,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Certification Status',
                            style: Theme.of(context).textTheme.bodySmall),
                        Text(certification,
                            style: Theme.of(context).textTheme.bodyMedium),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 24),

          // Description
          _buildSectionHeader(context, 'About Us'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(description,
                  style: Theme.of(context).textTheme.bodyMedium),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEditForm() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            _buildTextField(
              controller: _companyNameController,
              label: 'Company Name',
              icon: Icons.factory,
              validator: (value) => value?.isEmpty ?? true
                  ? 'Company name is required'
                  : null,
            ),
            _buildTextField(
              controller: _contactPersonController,
              label: 'Contact Person',
              icon: Icons.person,
            ),
            _buildTextField(
              controller: _phoneController,
              label: 'Phone',
              icon: Icons.phone,
              keyboardType: TextInputType.phone,
            ),
            _buildTextField(
              controller: _addressController,
              label: 'Address',
              icon: Icons.location_on,
              maxLines: 2,
            ),
            Row(
              children: [
                Expanded(
                  child: _buildTextField(
                    controller: _cityController,
                    label: 'City',
                    icon: null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildTextField(
                    controller: _stateController,
                    label: 'State',
                    icon: null,
                  ),
                ),
              ],
            ),
            _buildTextField(
              controller: _pincodeController,
              label: 'Pincode',
              icon: Icons.mail,
              keyboardType: TextInputType.number,
            ),
            _buildTextField(
              controller: _certificationController,
              label: 'Certification',
              icon: Icons.verified,
              hint: 'e.g., ISO 9001, FDA Approved',
            ),
            _buildTextField(
              controller: _descriptionController,
              label: 'Description',
              icon: Icons.description,
              maxLines: 4,
              hint: 'Describe your company',
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      setState(() {
                        _isEditing = false;
                      });
                    },
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _saveProfile,
                    child: _isSaving
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                            ),
                          )
                        : const Text('Save'),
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
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
      ),
    );
  }

  Widget _buildInfoTile(String label, String value, IconData? icon) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, color: Colors.blue[600], size: 20),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: Colors.grey[600])),
                  Text(value,
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(fontWeight: FontWeight.w500)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    IconData? icon,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    String? hint,
    String? Function(String?)? validator,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: icon != null ? Icon(icon) : null,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
          ),
        ),
        keyboardType: keyboardType,
        maxLines: maxLines,
        validator: validator,
      ),
    );
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
    });

    try {
      final profileData = {
        'companyName': _companyNameController.text,
        'contactPerson': _contactPersonController.text,
        'phone': _phoneController.text,
        'address': _addressController.text,
        'city': _cityController.text,
        'state': _stateController.text,
        'pincode': _pincodeController.text,
        'certification': _certificationController.text,
        'description': _descriptionController.text,
        'updatedAt': DateTime.now(),
      };

      await _firestoreService.updateManufacturerProfile(
        widget.manufacturerId,
        profileData,
      );

      if (!mounted) return;
      setState(() {
        _isEditing = false;
        _isSaving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated successfully')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }
}
