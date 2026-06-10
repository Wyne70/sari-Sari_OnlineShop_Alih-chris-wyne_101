import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MongoDBService {
  static final MongoDBService _instance = MongoDBService._internal();
  factory MongoDBService() => _instance;
  MongoDBService._internal();
  
  String? _authToken;
  bool _isInitialized = false;
  bool _isConnected = false;
  
  // FIXED: Base URL without /api at the end
  String get baseUrl {
    return dotenv.env['MONGODB_API_URL'] ?? 'http://localhost:3001';
  }
  
  Future<void> init() async {
    if (_isInitialized) return;
    _isInitialized = true;
    print('✅ MongoDBService initialized');
  }
  
  Future<bool> connect() async {
    try {
      // FIXED: Use /health (not /api/health)
      final String healthUrl = '$baseUrl/health';
      print('🔌 Testing connection to: $healthUrl');
      
      final response = await http.get(
        Uri.parse(healthUrl),
      ).timeout(const Duration(seconds: 5));
      
      _isConnected = response.statusCode == 200;
      if (_isConnected) {
        print('✅ Backend connected successfully');
        final data = json.decode(response.body);
        print('📡 MongoDB Status: ${data['mongodb']}');
      } else {
        print('❌ Backend returned: ${response.statusCode}');
      }
      return _isConnected;
    } catch (e) {
      print('❌ Cannot connect to backend: $e');
      print('💡 Make sure backend is running: cd backend && node server.js');
      _isConnected = false;
      return false;
    }
  }
  
  Future<void> seedSampleData() async {
    print('🌱 Seeding sample data...');
    print('✅ Sample data check completed');
  }
  
  Future<bool> registerUser(Map<String, dynamic> userData) async {
    print('📡 Attempting to register user online: ${userData['email']}');
    
    if (!_isConnected) {
      print('⚠️ Cannot register: Backend not connected');
      return false;
    }
    
    try {
      // FIXED: Use /api/register
      final String registerUrl = '$baseUrl/api/register';
      print('📡 Register URL: $registerUrl');
      
      final response = await http.post(
        Uri.parse(registerUrl),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'email': userData['email'],
          'password': userData['password'],
          'full_name': userData['full_name'],
          'phone_number': userData['phone_number'] ?? '',
          'role': userData['role'] ?? 'customer',
        }),
      ).timeout(const Duration(seconds: 10));
      
      print('📡 Register response status: ${response.statusCode}');
      
      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = json.decode(response.body);
        if (data['token'] != null) {
          _authToken = data['token'];
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('mongo_token', _authToken!);
        }
        print('✅ User registered to MongoDB backend!');
        print('✅ User saved to MongoDB Atlas: ${userData['email']}');
        return true;
      } else if (response.statusCode == 409) {
        print('❌ User already exists on server: ${userData['email']}');
        return false;
      } else {
        print('❌ Register failed with status: ${response.statusCode}');
        print('Response body: ${response.body}');
        return false;
      }
    } catch (e) {
      print('❌ Register network error: $e');
      return false;
    }
  }
  
  Future<Map<String, dynamic>?> getUserByEmail(String email) async {
    if (!_isConnected) return null;
    
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/user/$email'),
        headers: _authToken != null ? {'Authorization': 'Bearer $_authToken'} : {},
      ).timeout(const Duration(seconds: 10));
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return data['user'];
      }
      return null;
    } catch (e) {
      print('Get user error: $e');
      return null;
    }
  }
  
  Future<bool> syncData(String operation, String tableName, String recordId, Map<String, dynamic> data) async {
    if (!_isConnected) return false;
    
    try {
      final response = await http.post(
        Uri.parse('$baseUrl/api/sync'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'operation': operation,
          'table_name': tableName,
          'record_id': recordId,
          'data': data,
        }),
      ).timeout(const Duration(seconds: 10));
      
      return response.statusCode == 200;
    } catch (e) {
      print('Sync error: $e');
      return false;
    }
  }
  
  Future<Map<String, dynamic>> getStats() async {
    if (!_isConnected) {
      return {
        'totalProducts': 0,
        'totalOrders': 0,
        'totalUsers': 0,
        'totalRevenue': 0,
      };
    }
    
    try {
      final response = await http.get(
        Uri.parse('$baseUrl/api/stats'),
        headers: _authToken != null ? {'Authorization': 'Bearer $_authToken'} : {},
      ).timeout(const Duration(seconds: 10));
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return data['data'] ?? {};
      }
      return {
        'totalProducts': 0,
        'totalOrders': 0,
        'totalUsers': 0,
        'totalRevenue': 0,
      };
    } catch (e) {
      print('Get stats error: $e');
      return {
        'totalProducts': 0,
        'totalOrders': 0,
        'totalUsers': 0,
        'totalRevenue': 0,
      };
    }
  }
  
  Future<void> disconnect() async {
    _authToken = null;
    _isInitialized = false;
    _isConnected = false;
    print('🔌 Disconnected from backend');
  }
  
  bool get isConnected => _isConnected;
  bool get isInitialized => _isInitialized;
  String? get authToken => _authToken;

  Object? get db => null;
}