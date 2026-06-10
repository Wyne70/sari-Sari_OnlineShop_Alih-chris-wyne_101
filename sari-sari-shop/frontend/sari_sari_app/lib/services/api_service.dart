import 'dart:convert';
import 'package:cross_file/src/types/interface.dart';
import 'package:http/http.dart' as http;


class ApiService {
  // Use port 3000 for Node.js backend, NOT 5432 (PostgreSQL)
  static const String baseUrl = 'http://127.0.0.1:3000';
  
  static get SharedPreferences => null;
  
  static Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('auth_token');
  }
  
  static Future<Map<String, dynamic>> register({
    required String fullName,
    required String email,
    required String phoneNumber,
    required String password,
    required String role,
  }) async {
    try {
      print('Registering to: $baseUrl/api/auth/register');
      final response = await http.post(
        Uri.parse('$baseUrl/api/auth/register'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'fullName': fullName,
          'email': email,
          'phoneNumber': phoneNumber,
          'password': password,
          'role': role,
        }),
      ).timeout(const Duration(seconds: 30));
      
      print('Response status: ${response.statusCode}');
      print('Response body: ${response.body}');
      return jsonDecode(response.body);
    } catch (e) {
      print('Registration error: $e');
      return {'success': false, 'error': 'Cannot connect to server. Make sure backend is running on port 3000'};
    }
  }
  
  static Future<Map<String, dynamic>> login(String email, String password) async {
    try {
      print('Logging in to: $baseUrl/api/auth/login');
      final response = await http.post(
        Uri.parse('$baseUrl/api/auth/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'email': email, 'password': password}),
      ).timeout(const Duration(seconds: 30));
      
      print('Response status: ${response.statusCode}');
      return jsonDecode(response.body);
    } catch (e) {
      print('Login error: $e');
      return {'success': false, 'error': 'Cannot connect to server'};
    }
  }

  static Future createProduct(Map<String, Object> productData, List list) async {}

  static Future<void> updateOrderStatus(order, String s) async {}

  static Future getProducts() async {}

  static Future getOrders() async {}

  static Future getCart() async {}

  static Future<void> updateCartItem(String itemId, int quantity) async {}

  static Future<void> removeCartItem(String itemId) async {}

  static Future createOrder(Map<String, Object?> orderData) async {}

  static Future getCustomers() async {}

  static Future<void> addToCart(product, int i) async {}

  static Future<void> createBanner(Map<String, String> bannerData, XFile? selectedImage) async {}

  static Future getBanners() async {}

  static Future<void> deleteBanner(String id) async {}

  static Future getNotifications() async {}

  static Future<void> markNotificationRead(String id) async {}

  static Future getUserOrders() async {}

  static Future getOwnerOrders() async {}
}
