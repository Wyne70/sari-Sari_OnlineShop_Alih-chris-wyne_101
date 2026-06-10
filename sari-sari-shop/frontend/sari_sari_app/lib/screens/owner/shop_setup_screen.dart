// lib/screens/owner/shop_setup_screen.dart (FIXED)
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../../database/database_helper.dart';
import '../../providers/auth_provider.dart';
import '../../theme/dark_theme.dart';

class ShopSetupScreen extends StatefulWidget {
  const ShopSetupScreen({super.key});

  @override
  State<ShopSetupScreen> createState() => _ShopSetupScreenState();
}

class _ShopSetupScreenState extends State<ShopSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _shopNameController = TextEditingController();
  final _shopDescriptionController = TextEditingController();
  final _shopAddressController = TextEditingController();
  final _shopPhoneController = TextEditingController();
  
  File? _shopLogo;
  File? _shopBanner;
  bool _isLoading = false;
  bool _isOpen = true;
  
  final ImagePicker _picker = ImagePicker();
  
  @override
  void dispose() {
    _shopNameController.dispose();
    _shopDescriptionController.dispose();
    _shopAddressController.dispose();
    _shopPhoneController.dispose();
    super.dispose();
  }
  
  Future<void> _pickImage(bool isLogo) async {
    final picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked != null) {
      setState(() {
        if (isLogo) {
          _shopLogo = File(picked.path);
        } else {
          _shopBanner = File(picked.path);
        }
      });
    }
  }
  
  Future<void> _saveShop() async {
    if (!_formKey.currentState!.validate()) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all required fields'), backgroundColor: Colors.red),
      );
      return;
    }
    
    setState(() => _isLoading = true);
    
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final userId = authProvider.userId;
    final userEmail = authProvider.currentUser?['email'] ?? '';
    
    final shopProfile = {
      'id': userId,
      'shop_name': _shopNameController.text,
      'description': _shopDescriptionController.text,
      'address': _shopAddressController.text,
      'phone': _shopPhoneController.text,
      'email': userEmail,
      'is_open': _isOpen ? 1 : 0,
      'rating': 0,
      'total_reviews': 0,
      'total_followers': 0,
      'updated_at': DateTime.now().toIso8601String(),
    };
    
    await DatabaseHelper.instance.insertOrUpdateShopProfile(shopProfile);
    
    setState(() => _isLoading = false);
    
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Shop created successfully!'), backgroundColor: Colors.green),
      );
      Navigator.pushReplacementNamed(context, '/owner-dashboard');
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: DarkTheme.backgroundColor,
      appBar: AppBar(
        title: const Text('Create Your Shop'),
        backgroundColor: DarkTheme.surfaceColor,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Shop Logo
              const Text('Shop Logo', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => _pickImage(true),
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    color: DarkTheme.surfaceColor,
                    borderRadius: BorderRadius.circular(60),
                    border: Border.all(color: DarkTheme.primaryColor, width: 2),
                    image: _shopLogo != null
                        ? DecorationImage(image: FileImage(_shopLogo!), fit: BoxFit.cover)
                        : null,
                  ),
                  child: _shopLogo == null
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_a_photo, size: 40, color: DarkTheme.primaryColor),
                            const SizedBox(height: 8),
                            Text('Add Logo', style: TextStyle(color: DarkTheme.primaryColor)),
                          ],
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 24),
              
              // Shop Banner
              const Text('Shop Banner', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(height: 8),
              GestureDetector(
                onTap: () => _pickImage(false),
                child: Container(
                  height: 150,
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: DarkTheme.surfaceColor,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: DarkTheme.cardBorder),
                    image: _shopBanner != null
                        ? DecorationImage(image: FileImage(_shopBanner!), fit: BoxFit.cover)
                        : null,
                  ),
                  child: _shopBanner == null
                      ? Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.add_photo_alternate, size: 50, color: DarkTheme.textSecondary),
                            const SizedBox(height: 8),
                            Text('Tap to add banner', style: TextStyle(color: DarkTheme.textSecondary)),
                          ],
                        )
                      : null,
                ),
              ),
              const SizedBox(height: 24),
              
              // Shop Information
              const Text('Shop Information', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
              const SizedBox(height: 16),
              
              TextFormField(
                controller: _shopNameController,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Shop Name *',
                  prefixIcon: Icon(Icons.store),
                  border: OutlineInputBorder(),
                ),
                validator: (v) => v?.isEmpty == true ? 'Shop name required' : null,
              ),
              const SizedBox(height: 16),
              
              TextFormField(
                controller: _shopDescriptionController,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Shop Description',
                  prefixIcon: Icon(Icons.description),
                  border: OutlineInputBorder(),
                ),
                maxLines: 3,
              ),
              const SizedBox(height: 16),
              
              TextFormField(
                controller: _shopAddressController,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Shop Address',
                  prefixIcon: Icon(Icons.location_on),
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 16),
              
              TextFormField(
                controller: _shopPhoneController,
                style: const TextStyle(color: Colors.white),
                decoration: const InputDecoration(
                  labelText: 'Contact Number',
                  prefixIcon: Icon(Icons.phone),
                  border: OutlineInputBorder(),
                ),
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: 24),
              
              // Shop Status
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Shop Status', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white)),
                  Switch(
                    value: _isOpen,
                    onChanged: (value) => setState(() => _isOpen = value),
                    activeColor: DarkTheme.primaryColor,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                _isOpen ? 'Your shop is OPEN for business' : 'Your shop is CLOSED',
                style: TextStyle(color: _isOpen ? DarkTheme.successColor : DarkTheme.errorColor),
              ),
              const SizedBox(height: 32),
              
              // Submit Button
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _saveShop,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: DarkTheme.primaryColor,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _isLoading
                      ? const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Create Shop', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}