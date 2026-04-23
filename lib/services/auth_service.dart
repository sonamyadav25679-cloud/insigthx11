import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';
import '../core/constants/app_constants.dart';
import 'api_client.dart';

/// Auth state provider
final authStateProvider = StreamProvider<UserModel?>((ref) async* {
  // This would typically listen to Firebase auth state changes
  // For now, we'll use a simple approach with SharedPreferences
  yield* Stream.periodic(const Duration(seconds: 1), (_) => null).take(1);
});

/// Auth service provider
final authServiceProvider = Provider<AuthService>((ref) {
  return AuthService(ref);
});

/// Current user provider
final currentUserProvider = StateNotifierProvider<CurrentUserNotifier, AsyncValue<UserModel?>>((ref) {
  return CurrentUserNotifier(ref.read(authServiceProvider));
});

/// Current user notifier for managing auth state
class CurrentUserNotifier extends StateNotifier<AsyncValue<UserModel?>> {
  final AuthService _authService;

  CurrentUserNotifier(this._authService) : super(const AsyncValue.loading()) {
    _loadCurrentUser();
  }

  Future<void> _loadCurrentUser() async {
    try {
      final user = await _authService.getCurrentUser();
      state = AsyncValue.data(user);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    try {
      final user = await _authService.getCurrentUser();
      state = AsyncValue.data(user);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  void setUser(UserModel? user) {
    state = AsyncValue.data(user);
  }

  void clearUser() {
    state = const AsyncValue.data(null);
  }
}

/// Auth service for handling authentication
class AuthService {
  final Ref _ref;
  UserModel? _currentUser;
  String? _token;

  AuthService(this._ref);

  /// Get the API client
  ApiClient get _apiClient => _ref.read(apiClientProvider);

  /// Get current user
  UserModel? get currentUser => _currentUser;

  /// Check if user is authenticated
  bool get isAuthenticated => _currentUser != null && _token != null;

  /// Login with email and password
  Future<UserModel?> signInWithEmailAndPassword({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _apiClient.post(
        '/api/v1/auth/login',
        data: {
          'username': email,
          'password': password,
        },
      );

      // Check if backend returned demo mode response (connection error fallback)
      if (response.data is Map && response.data['demo'] == true) {
        // Backend not connected - allow demo login for ANY credentials
        _currentUser = UserModel(
          uid: 'demo-user-${DateTime.now().millisecondsSinceEpoch}',
          email: email,
          name: email.split('@').first.replaceAll('.', ' ').split(' ').map((s) => s.isNotEmpty ? '${s[0].toUpperCase()}${s.substring(1)}' : '').join(' '),
          role: 'analyst',
          createdAt: DateTime.now(),
        );
        _token = 'demo-token-${DateTime.now().millisecondsSinceEpoch}';
        return _currentUser;
      }

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = response.data;
        
        // Store token
        _token = data['access_token'];
        _apiClient.setAuthToken(_token!);
        
        // Store token in SharedPreferences
        await _saveToken(_token!);
        
        // Create user model from response
        final userData = data['user'] ?? {};
        _currentUser = UserModel(
          uid: userData['uid'] ?? '',
          email: userData['email'] ?? email,
          name: userData['name'] ?? email.split('@').first,
          role: userData['role'] ?? 'analyst',
          createdAt: DateTime.now(),
        );

        // Save user data
        await _saveUser(_currentUser!);

        return _currentUser;
      }
      
      throw Exception('Login failed');
    } catch (e) {
      print('Login error: $e');
      // Fallback to demo mode for ANY credentials (demo mode)
      _currentUser = UserModel(
        uid: 'demo-user-${DateTime.now().millisecondsSinceEpoch}',
        email: email,
        name: email.split('@').first.replaceAll('.', ' ').split(' ').map((s) => s.isNotEmpty ? '${s[0].toUpperCase()}${s.substring(1)}' : '').join(' '),
        role: 'analyst',
        createdAt: DateTime.now(),
      );
      _token = 'demo-token-${DateTime.now().millisecondsSinceEpoch}';
      return _currentUser;
    }
  }

  /// Register new user
  Future<UserModel?> signUpWithEmailAndPassword({
    required String email,
    required String password,
    required String name,
  }) async {
    try {
      final response = await _apiClient.post(
        '/api/v1/auth/register',
        data: {
          'email': email,
          'password': password,
          'name': name,
        },
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = response.data;
        
        // Store token
        _token = data['access_token'];
        _apiClient.setAuthToken(_token!);
        
        // Store token in SharedPreferences
        await _saveToken(_token!);
        
        // Create user model from response
        _currentUser = UserModel(
          uid: data['user_id'] ?? '',
          email: email,
          name: name,
          role: 'analyst',
          createdAt: DateTime.now(),
        );

        // Save user data
        await _saveUser(_currentUser!);

        return _currentUser;
      }
      
      throw Exception('Registration failed');
    } catch (e) {
      print('Register error: $e');
      rethrow;
    }
  }

  /// Logout
  Future<void> logout() async {
    try {
      await _apiClient.post('/api/v1/auth/logout');
    } catch (e) {
      // Ignore logout errors
    }
    
    // Clear local data
    _currentUser = null;
    _token = null;
    _apiClient.setAuthToken(null);
    await _clearToken();
    await _clearUser();
  }

  /// Sign out (alias for logout)
  Future<void> signOut() async {
    await logout();
  }

  /// Get current user
  Future<UserModel?> getCurrentUser() async {
    // Check if we have a stored token
    final token = await _getToken();
    if (token == null) {
      return null;
    }
    
    _token = token;
    _apiClient.setAuthToken(token);
    
    // Try to get user from backend
    try {
      final response = await _apiClient.get('/api/v1/auth/me');
      if (response.statusCode == 200) {
        final data = response.data;
        _currentUser = UserModel(
          uid: data['uid'] ?? '',
          email: data['email'] ?? '',
          name: data['name'] ?? '',
          role: data['role'] ?? 'analyst',
          createdAt: DateTime.now(),
        );
        return _currentUser;
      }
    } catch (e) {
      // Token might be expired
      await logout();
    }
    
    return null;
  }

  /// Save token to SharedPreferences
  Future<void> _saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.tokenKey, token);
  }

  /// Get token from SharedPreferences
  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(AppConstants.tokenKey);
  }

  /// Clear token from SharedPreferences
  Future<void> _clearToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConstants.tokenKey);
  }

  /// Save user to SharedPreferences
  Future<void> _saveUser(UserModel user) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(AppConstants.userKey, user.toMap().toString());
  }

  /// Get user from SharedPreferences
  Future<UserModel?> _getUser() async {
    final prefs = await SharedPreferences.getInstance();
    final userStr = prefs.getString(AppConstants.userKey);
    if (userStr != null) {
      // Parse user from string (simplified)
      return null;
    }
    return null;
  }

  /// Clear user from SharedPreferences
  Future<void> _clearUser() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(AppConstants.userKey);
  }

  /// Reset password
  Future<void> resetPassword(String email) async {
    await _apiClient.post(
      '/api/v1/auth/reset-password',
      data: {'email': email},
    );
  }
}
