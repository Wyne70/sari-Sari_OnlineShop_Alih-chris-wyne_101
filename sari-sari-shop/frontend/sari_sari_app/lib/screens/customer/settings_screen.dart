// lib/screens/customer/settings_screen.dart
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../theme/dark_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _isDarkMode = true;
  bool _notificationsEnabled = true;
  bool _orderUpdatesEnabled = true;
  bool _promoNotificationsEnabled = true;
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DarkTheme.backgroundColor,
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: DarkTheme.surfaceColor,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Appearance', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
            const SizedBox(height: 16),
            Card(
              child: SwitchListTile(
                title: const Text('Dark Mode'),
                subtitle: const Text('Switch between dark and light theme'),
                value: _isDarkMode,
                onChanged: (value) => setState(() => _isDarkMode = value),
                activeColor: DarkTheme.primaryColor,
              ),
            ),
            const SizedBox(height: 24),
            
            const Text('Notifications', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
            const SizedBox(height: 16),
            Card(
              child: SwitchListTile(
                title: const Text('Push Notifications'),
                subtitle: const Text('Receive push notifications'),
                value: _notificationsEnabled,
                onChanged: (value) => setState(() => _notificationsEnabled = value),
                activeColor: DarkTheme.primaryColor,
              ),
            ),
            Card(
              child: SwitchListTile(
                title: const Text('Order Updates'),
                subtitle: const Text('Receive order status notifications'),
                value: _orderUpdatesEnabled,
                onChanged: (value) => setState(() => _orderUpdatesEnabled = value),
                activeColor: DarkTheme.primaryColor,
              ),
            ),
            Card(
              child: SwitchListTile(
                title: const Text('Promotional Messages'),
                subtitle: const Text('Receive promo and discount notifications'),
                value: _promoNotificationsEnabled,
                onChanged: (value) => setState(() => _promoNotificationsEnabled = value),
                activeColor: DarkTheme.primaryColor,
              ),
            ),
            const SizedBox(height: 24),
            
            const Text('Security', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
            const SizedBox(height: 16),
            Card(
              child: ListTile(
                leading: const Icon(Icons.lock),
                title: const Text('Change Password'),
                subtitle: const Text('Update your password'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showChangePasswordDialog(),
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.security),
                title: const Text('Two-Factor Authentication'),
                subtitle: const Text('Add extra security to your account'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {},
              ),
            ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.devices),
                title: const Text('Logout All Devices'),
                subtitle: const Text('Sign out from all active sessions'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => _showLogoutAllDevicesDialog(),
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  void _showChangePasswordDialog() {
    final currentPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Change Password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: currentPasswordController,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Current Password'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: newPasswordController,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'New Password'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: confirmPasswordController,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Confirm New Password'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              if (newPasswordController.text == confirmPasswordController.text) {
                // Update password logic
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Password updated successfully'), backgroundColor: DarkTheme.successColor),
                );
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Passwords do not match'), backgroundColor: DarkTheme.errorColor),
                );
              }
            },
            child: const Text('Update'),
          ),
        ],
      ),
    );
  }
  
  void _showLogoutAllDevicesDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout All Devices'),
        content: const Text('Are you sure you want to logout from all devices?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          TextButton(
            onPressed: () {
              // Logout all devices logic
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Logged out from all devices'), backgroundColor: DarkTheme.successColor),
              );
            },
            child: const Text('Confirm', style: TextStyle(color: DarkTheme.errorColor)),
          ),
        ],
      ),
    );
  }
}