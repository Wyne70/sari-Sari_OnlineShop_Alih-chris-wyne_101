// lib/main.dart
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:provider/provider.dart';
import 'providers/auth_provider.dart';
import 'providers/cart_provider.dart';
import 'providers/order_provider.dart';
import 'providers/product_provider.dart';
import 'providers/wishlist_provider.dart';
import 'providers/notification_provider.dart';
import 'providers/chat_provider.dart';
import 'screens/splash_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/register_screen.dart';
import 'screens/auth/owner_register_screen.dart';
import 'screens/customer/customer_dashboard.dart';
import 'screens/owner/owner_dashboard.dart';
import 'screens/customer/cart_screen.dart';
import 'screens/customer/orders_screen.dart';
import 'screens/customer/profile_screen.dart';
import 'screens/customer/wishlist_screen.dart';
import 'screens/customer/notifications_screen.dart';
import 'screens/customer/checkout_screen.dart';
import 'screens/customer/messages_screen.dart';
import 'screens/customer/settings_screen.dart';
import 'screens/owner/shop_setup_screen.dart';
import 'screens/owner/add_product_screen.dart';
import 'screens/owner/edit_product_screen.dart';
import 'screens/owner/products_screen.dart';
import 'screens/owner/customers/customers_screen.dart';
import 'screens/owner/orders_screen.dart' as owner_orders;
import 'screens/owner/analytics_screen.dart';
import 'screens/owner/chat_screen.dart' as owner_chat;
import 'theme/dark_theme.dart';
import 'database/database_helper.dart';
import 'services/mongodb_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  print('🚀 Starting SariSari Store App...');

  // Load environment variables
  await dotenv.load();
  print('✅ Environment variables loaded');

  // Initialize local SQLite database
  await DatabaseHelper.instance.database;
  await DatabaseHelper.instance.ensureCartTables();
  print('✅ Local SQLite database initialized');

  // Initialize MongoDB connection (async, don't await)
  try {
    final mongoService = MongoDBService();
    await mongoService.init();
    mongoService.connect().then((isConnected) {
      if (isConnected) {
        mongoService.seedSampleData();
        print('✅ MongoDB Atlas connected');
      }
    }).catchError((e) {
      print('⚠️ MongoDB connection: $e');
    });
  } catch (e) {
    print('⚠️ MongoDB error: $e');
  }

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  late AuthProvider _authProvider;
  late CartProvider _cartProvider;
  late OrderProvider _orderProvider;
  late ProductProvider _productProvider;
  late WishlistProvider _wishlistProvider;
  late NotificationProvider _notificationProvider;
  late ChatProvider _chatProvider;

  bool _isInitialized = false;

  @override
  void initState() {
    super.initState();
    _initializeProviders();
    _initializeApp();
  }

  void _initializeProviders() {
    _authProvider = AuthProvider();
    _cartProvider = CartProvider();
    _orderProvider = OrderProvider();
    _productProvider = ProductProvider();
    _wishlistProvider = WishlistProvider();
    _notificationProvider = NotificationProvider();
    _chatProvider = ChatProvider();
  }

  Future<void> _initializeApp() async {
    try {
      await _authProvider.loadStoredUser();
      print('✅ Auth loaded');

      if (_authProvider.isLoggedIn) {
        _notificationProvider.setUserId(_authProvider.userId);
        _wishlistProvider.setUserId(_authProvider.userId);
        _cartProvider.setUserId(_authProvider.userId);
        _orderProvider.setUserId(_authProvider.userId);
        _chatProvider.setUserId(_authProvider.userId);

        // Load data in background
        _productProvider.loadProducts();
        _notificationProvider.loadNotifications();
        _wishlistProvider.loadWishlist();
        _cartProvider.loadCart();
        _orderProvider.loadOrders(_authProvider.userId);
        _chatProvider.loadConversations();
      } else {
        await _productProvider.loadProducts();
      }

      if (mounted) {
        setState(() => _isInitialized = true);
      }
    } catch (e) {
      print('❌ Init error: $e');
      if (mounted) {
        setState(() => _isInitialized = true);
      }
    }
  }

  @override
  void dispose() {
    _authProvider.dispose();
    _cartProvider.dispose();
    _orderProvider.dispose();
    _productProvider.dispose();
    _wishlistProvider.dispose();
    _notificationProvider.dispose();
    _chatProvider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInitialized) {
      return const MaterialApp(
        home: Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }

    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: _authProvider),
        ChangeNotifierProvider.value(value: _cartProvider),
        ChangeNotifierProvider.value(value: _orderProvider),
        ChangeNotifierProvider.value(value: _productProvider),
        ChangeNotifierProvider.value(value: _wishlistProvider),
        ChangeNotifierProvider.value(value: _notificationProvider),
        ChangeNotifierProvider.value(value: _chatProvider),
      ],
      child: MaterialApp(
        title: 'SariSari Store',
        theme: DarkTheme.theme,
        debugShowCheckedModeBanner: false,
        initialRoute: '/',
        routes: {
          '/': (context) => const SplashScreen(),
          '/login': (context) => const LoginScreen(),
          '/register': (context) => const RegisterScreen(),
          '/owner-register': (context) => const OwnerRegisterScreen(),
          '/customer-dashboard': (context) => const CustomerDashboard(),
          '/owner-dashboard': (context) => const OwnerDashboard(),
          '/cart': (context) => const CartScreen(),
          '/checkout': (context) => const CheckoutScreen(),
          '/orders': (context) => const OrdersScreen(),
          '/owner-orders': (context) => const owner_orders.OrdersScreen(),
          '/profile': (context) => const ProfileScreen(),
          '/wishlist': (context) => const WishlistScreen(),
          '/notifications': (context) => const NotificationsScreen(),
          '/messages': (context) => const MessagesScreen(),
          '/shop-setup': (context) => const ShopSetupScreen(),
          '/add-product': (context) => const AddProductScreen(),
          '/products': (context) => const ProductsScreen(),
          '/customers': (context) => const CustomersScreen(),
          '/analytics': (context) => const AnalyticsScreen(),
          '/owner-chat': (context) =>
              const owner_chat.ChatScreen(isOwner: true),
        },
        onGenerateRoute: (settings) {
          if (settings.name?.startsWith('/edit-product/') ?? false) {
            final productId = settings.name!.split('/').last;
            return MaterialPageRoute(
              builder: (_) => EditProductScreen(productId: productId),
            );
          }
          return null;
        },
      ),
    );
  }
}
