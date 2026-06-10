// lib/screens/customer/profile_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sari_sari_app/database/database_helper.dart';
import '../../providers/auth_provider.dart';
import '../../theme/dark_theme.dart';
import '../auth/login_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  Map<String, dynamic>? _user;
  bool _isEditing = false;
  
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _loadUser();
    });
  }
  
  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }
  
  void _loadUser() {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    setState(() {
      _user = authProvider.currentUser;
      _nameController.text = _user?['full_name'] ?? '';
      _phoneController.text = _user?['phone_number']?.toString() ?? '';
    });
  }
  
  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;
    
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final success = await authProvider.updateProfile({
      'full_name': _nameController.text,
      'phone_number': _phoneController.text,
    });
    
    if (success && mounted) {
      setState(() {
        _isEditing = false;
        _user = authProvider.currentUser;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile updated successfully'),
          backgroundColor: DarkTheme.successColor,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Failed to update profile'),
          backgroundColor: DarkTheme.errorColor,
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }
  
  Future<void> _changePassword() async {
    final currentPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Change Password'),
        backgroundColor: DarkTheme.surfaceColor,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: currentPasswordController,
              obscureText: true,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Current Password',
                labelStyle: TextStyle(color: DarkTheme.textSecondary),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: newPasswordController,
              obscureText: true,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'New Password',
                labelStyle: TextStyle(color: DarkTheme.textSecondary),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: confirmPasswordController,
              obscureText: true,
              style: const TextStyle(color: Colors.white),
              decoration: const InputDecoration(
                labelText: 'Confirm New Password',
                labelStyle: TextStyle(color: DarkTheme.textSecondary),
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (newPasswordController.text != confirmPasswordController.text) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Passwords do not match'), backgroundColor: DarkTheme.errorColor),
                );
                return;
              }
              
              if (newPasswordController.text.length < 6) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Password must be at least 6 characters'), backgroundColor: DarkTheme.errorColor),
                );
                return;
              }
              
              Navigator.pop(context, true);
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
    
    if (result == true) {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final success = await authProvider.changePassword(
        currentPasswordController.text,
        newPasswordController.text,
      );
      
      if (success && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Password changed successfully'),
            backgroundColor: DarkTheme.successColor,
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Current password is incorrect'),
            backgroundColor: DarkTheme.errorColor,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }
  
  Future<void> _manageAddresses() async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final userId = authProvider.userId;
    final addresses = await DatabaseHelper.instance.getDeliveryAddresses(userId);
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        height: MediaQuery.of(context).size.height * 0.7,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Saved Addresses',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: addresses.isEmpty
                  ? const Center(
                      child: Text('No saved addresses', style: TextStyle(color: DarkTheme.textSecondary)),
                    )
                  : ListView.builder(
                      itemCount: addresses.length,
                      itemBuilder: (context, index) {
                        final address = addresses[index];
                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: ListTile(
                            leading: Icon(Icons.location_on, color: DarkTheme.primaryColor),
                            title: Text(address['recipient_name'], style: const TextStyle(color: Colors.white)),
                            subtitle: Text(
                              '${address['address_line1']}, ${address['address_line2'] ?? ''}, ${address['city']}',
                              style: TextStyle(color: DarkTheme.textSecondary),
                            ),
                            trailing: address['is_default'] == 1
                                ? Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: DarkTheme.successColor,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Text('Default', style: TextStyle(fontSize: 10, color: Colors.white)),
                                  )
                                : null,
                          ),
                        );
                      },
                    ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _addNewAddress();
                },
                icon: const Icon(Icons.add),
                label: const Text('Add New Address'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: DarkTheme.primaryColor,
                  foregroundColor: Colors.black,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  void _addNewAddress() {
    final formKey = GlobalKey<FormState>();
    final nameController = TextEditingController();
    final phoneController = TextEditingController();
    final streetController = TextEditingController();
    final barangayController = TextEditingController();
    final cityController = TextEditingController();
    final provinceController = TextEditingController();
    final zipController = TextEditingController();
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
          left: 20,
          right: 20,
          top: 20,
        ),
        child: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Add New Address', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white)),
                const SizedBox(height: 16),
                TextFormField(
                  controller: nameController,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(labelText: 'Full Name', prefixIcon: Icon(Icons.person)),
                  validator: (v) => v!.isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: phoneController,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(labelText: 'Mobile Number', prefixIcon: Icon(Icons.phone)),
                  keyboardType: TextInputType.phone,
                  validator: (v) => v!.isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: streetController,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(labelText: 'House Number/Street', prefixIcon: Icon(Icons.home)),
                  validator: (v) => v!.isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: barangayController,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(labelText: 'Barangay', prefixIcon: Icon(Icons.location_city)),
                  validator: (v) => v!.isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: cityController,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(labelText: 'Municipality/City', prefixIcon: Icon(Icons.location_on)),
                  validator: (v) => v!.isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: provinceController,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(labelText: 'Province', prefixIcon: Icon(Icons.map)),
                  validator: (v) => v!.isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: zipController,
                  style: const TextStyle(color: Colors.white),
                  decoration: const InputDecoration(labelText: 'ZIP Code', prefixIcon: Icon(Icons.code)),
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    onPressed: () async {
                      if (formKey.currentState!.validate()) {
                        final authProvider = Provider.of<AuthProvider>(context, listen: false);
                        final userId = authProvider.userId;
                        
                        final address = {
                          'id': DateTime.now().millisecondsSinceEpoch.toString(),
                          'user_id': userId,
                          'recipient_name': nameController.text,
                          'phone_number': phoneController.text,
                          'address_line1': streetController.text,
                          'address_line2': barangayController.text,
                          'city': cityController.text,
                          'province': provinceController.text,
                          'postal_code': zipController.text,
                          'is_default': 0,
                          'created_at': DateTime.now().toIso8601String(),
                        };
                        
                        await DatabaseHelper.instance.addDeliveryAddress(address);
                        Navigator.pop(context);
                        _manageAddresses();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Address added successfully'),
                            backgroundColor: DarkTheme.successColor,
                            behavior: SnackBarBehavior.floating,
                          ),
                        );
                      }
                    },
                    child: const Text('Save Address'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
  
  void _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Logout', style: TextStyle(color: DarkTheme.errorColor)),
          ),
        ],
      ),
    );
    
    if (confirm == true) {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      await authProvider.logout();
      if (mounted) {
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const LoginScreen()),
          (route) => false,
        );
      }
    }
  }
  
  @override
  Widget build(BuildContext context) {
    if (_user == null) {
      return Scaffold(
        backgroundColor: DarkTheme.backgroundColor,
        appBar: AppBar(
          title: const Text('My Profile'),
          backgroundColor: DarkTheme.surfaceColor,
          foregroundColor: Colors.white,
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    
    return Scaffold(
      backgroundColor: DarkTheme.backgroundColor,
      appBar: AppBar(
        title: const Text('My Profile'),
        backgroundColor: DarkTheme.surfaceColor,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            icon: Icon(_isEditing ? Icons.save : Icons.edit),
            onPressed: () {
              if (_isEditing) {
                _saveProfile();
              } else {
                setState(() => _isEditing = true);
              }
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: DarkTheme.surfaceColor,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                children: [
                  CircleAvatar(
                    radius: 50,
                    backgroundColor: DarkTheme.primaryColor.withOpacity(0.2),
                    child: Icon(
                      Icons.person,
                      size: 50,
                      color: DarkTheme.primaryColor,
                    ),
                  ),
                  const SizedBox(height: 16),
                  if (_isEditing)
                    Form(
                      key: _formKey,
                      child: Column(
                        children: [
                          TextFormField(
                            controller: _nameController,
                            style: const TextStyle(color: Colors.white),
                            decoration: const InputDecoration(
                              labelText: 'Full Name',
                              border: OutlineInputBorder(),
                            ),
                            validator: (v) => v!.isEmpty ? 'Required' : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _phoneController,
                            style: const TextStyle(color: Colors.white),
                            decoration: const InputDecoration(
                              labelText: 'Phone Number',
                              border: OutlineInputBorder(),
                            ),
                            keyboardType: TextInputType.phone,
                          ),
                        ],
                      ),
                    )
                  else
                    Column(
                      children: [
                        Text(
                          _user!['full_name'] ?? 'User',
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          _user!['email'] ?? '',
                          style: TextStyle(color: DarkTheme.textSecondary),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            
            Card(
              color: DarkTheme.surfaceColor,
              child: ListTile(
                leading: Icon(Icons.person_outline, color: DarkTheme.primaryColor),
                title: const Text('Full Name', style: TextStyle(color: Colors.white)),
                subtitle: Text(_user!['full_name'] ?? 'Not set', style: TextStyle(color: DarkTheme.textSecondary)),
              ),
            ),
            Card(
              color: DarkTheme.surfaceColor,
              child: ListTile(
                leading: Icon(Icons.phone_outlined, color: DarkTheme.primaryColor),
                title: const Text('Phone Number', style: TextStyle(color: Colors.white)),
                subtitle: Text(_user!['phone_number']?.toString() ?? 'Not set', style: TextStyle(color: DarkTheme.textSecondary)),
              ),
            ),
            Card(
              color: DarkTheme.surfaceColor,
              child: ListTile(
                leading: Icon(Icons.email_outlined, color: DarkTheme.primaryColor),
                title: const Text('Email', style: TextStyle(color: Colors.white)),
                subtitle: Text(_user!['email'] ?? 'Not set', style: TextStyle(color: DarkTheme.textSecondary)),
              ),
            ),
            Card(
              color: DarkTheme.surfaceColor,
              child: ListTile(
                leading: Icon(Icons.verified_user, color: DarkTheme.primaryColor),
                title: const Text('Role', style: TextStyle(color: Colors.white)),
                subtitle: Text(_user!['role'] ?? 'Customer', style: TextStyle(color: DarkTheme.textSecondary)),
              ),
            ),
            
            const SizedBox(height: 16),
            
            Card(
              color: DarkTheme.surfaceColor,
              child: ListTile(
                leading: Icon(Icons.location_on, color: DarkTheme.primaryColor),
                title: const Text('Manage Addresses', style: TextStyle(color: Colors.white)),
                subtitle: const Text('Add or edit delivery addresses', style: TextStyle(color: DarkTheme.textSecondary)),
                trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                onTap: _manageAddresses,
              ),
            ),
            Card(
              color: DarkTheme.surfaceColor,
              child: ListTile(
                leading: Icon(Icons.lock, color: DarkTheme.primaryColor),
                title: const Text('Change Password', style: TextStyle(color: Colors.white)),
                subtitle: const Text('Update your password', style: TextStyle(color: DarkTheme.textSecondary)),
                trailing: const Icon(Icons.chevron_right, color: Colors.grey),
                onTap: _changePassword,
              ),
            ),
            
            const SizedBox(height: 24),
            
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton.icon(
                onPressed: _logout,
                icon: const Icon(Icons.logout),
                label: const Text('Logout'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: DarkTheme.errorColor,
                  side: BorderSide(color: DarkTheme.errorColor),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}