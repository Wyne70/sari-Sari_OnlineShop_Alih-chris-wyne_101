// lib/widgets/sidebar_widget.dart
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../theme/dark_theme.dart';
import '../providers/auth_provider.dart';

class SidebarWidget extends StatefulWidget {
  final int selectedIndex;
  final ValueChanged<int> onItemSelected;
  final bool isCollapsed;
  final VoidCallback onToggle;

  const SidebarWidget({
    super.key,
    required this.selectedIndex,
    required this.onItemSelected,
    required this.isCollapsed,
    required this.onToggle,
  });

  @override
  State<SidebarWidget> createState() => _SidebarWidgetState();
}

class _SidebarWidgetState extends State<SidebarWidget> {
  final List<Map<String, dynamic>> _menuItems = [
    {'icon': Icons.dashboard, 'title': 'Dashboard', 'index': 0},
    {'icon': Icons.inventory, 'title': 'Products', 'index': 1},
    {'icon': Icons.shopping_bag, 'title': 'Orders', 'index': 2},
    {'icon': Icons.people, 'title': 'Customers', 'index': 3},
    {'icon': Icons.analytics, 'title': 'Analytics', 'index': 4},
    {'icon': Icons.notifications, 'title': 'Notifications', 'index': 5},
    {'icon': Icons.message, 'title': 'Messages', 'index': 6},
    {'icon': Icons.settings, 'title': 'Settings', 'index': 7},
  ];

  void _logout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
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
        Navigator.pushReplacementNamed(context, '/login');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      width: widget.isCollapsed ? 80 : 280,
      decoration: BoxDecoration(
        color: DarkTheme.surfaceColor,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 10,
            offset: const Offset(2, 0),
          ),
        ],
      ),
      child: Column(
        children: [
          const SizedBox(height: 30),
          _buildLogo(),
          const SizedBox(height: 40),
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.zero,
              itemCount: _menuItems.length,
              itemBuilder: (context, index) {
                final item = _menuItems[index];
                final isSelected = widget.selectedIndex == item['index'];
                return _buildMenuItem(
                  icon: item['icon'],
                  title: item['title'],
                  isSelected: isSelected,
                  onTap: () => widget.onItemSelected(item['index'] as int),
                );
              },
            ),
          ),
          _buildBottomSection(),
        ],
      ),
    );
  }

  Widget _buildLogo() {
    return Column(
      children: [
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: DarkTheme.primaryColor,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Center(
            child: Icon(Icons.store, size: 30, color: Colors.black),
          ),
        ),
        if (!widget.isCollapsed) ...[
          const SizedBox(height: 12),
          Text(
            'SariSari Shop',
            style: GoogleFonts.inter(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: DarkTheme.primaryColor.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Text(
              'Store Owner',
              style: TextStyle(color: DarkTheme.primaryColor, fontSize: 10),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          color: isSelected ? DarkTheme.primaryColor.withOpacity(0.1) : Colors.transparent,
          border: isSelected ? Border.all(color: DarkTheme.primaryColor.withOpacity(0.3)) : null,
        ),
        child: Row(
          children: [
            const SizedBox(width: 12),
            Icon(
              icon,
              color: isSelected ? DarkTheme.primaryColor : DarkTheme.textSecondary,
              size: 22,
            ),
            if (!widget.isCollapsed) ...[
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  title,
                  style: GoogleFonts.inter(
                    color: isSelected ? DarkTheme.primaryColor : DarkTheme.textSecondary,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                    fontSize: 14,
                  ),
                ),
              ),
              if (isSelected)
                Icon(
                  Icons.check_circle,
                  color: DarkTheme.primaryColor,
                  size: 16,
                ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildBottomSection() {
    return Column(
      children: [
        const Divider(color: DarkTheme.cardBorder, height: 32),
        _buildMenuItem(
          icon: Icons.logout,
          title: 'Logout',
          isSelected: false,
          onTap: _logout,
        ),
        const SizedBox(height: 20),
        if (!widget.isCollapsed)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              '© 2024 SariSari Shop',
              style: GoogleFonts.inter(
                color: DarkTheme.textSecondary,
                fontSize: 10,
              ),
            ),
          ),
        IconButton(
          icon: Icon(
            widget.isCollapsed ? Icons.menu_open : Icons.menu,
            color: DarkTheme.textSecondary,
          ),
          onPressed: widget.onToggle,
        ),
        const SizedBox(height: 20),
      ],
    );
  }
}