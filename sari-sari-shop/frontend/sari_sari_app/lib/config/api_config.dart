class ApiConfig {
  // For Android emulator
  static const String baseUrl = 'http://10.0.2.2:3000';
  
  // For physical device (replace with your actual IP)
  // static const String baseUrl = 'http://192.168.1.100:3000'\;
  
  // For web testing
  // static const String baseUrl = 'http://localhost:3000'\;
  
  static const String registerEndpoint = '$baseUrl/api/register';
  static const String loginEndpoint = '$baseUrl/api/auth/login';
}
