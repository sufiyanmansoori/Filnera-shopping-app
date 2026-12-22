import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../../core/network/api_client.dart';
import '../models/auth_response_model.dart';
import '../models/login_request_model.dart';
import '../models/oauth_model.dart';
import '../models/register_request_model.dart';
import '../phone_number.dart';

class AuthRemoteDataSource {
  const AuthRemoteDataSource({this.apiClient, this.supabaseClient});

  final ApiClient? apiClient;
  final SupabaseClient? supabaseClient;

  ApiClient get _apiClient => apiClient ?? ApiClient();
  SupabaseClient get _supabaseClient =>
      supabaseClient ?? Supabase.instance.client;

  Future<AuthResponseModel> login(LoginRequestModel request) async {
    final response = await _supabaseClient.auth.signInWithPassword(
      email: request.email.trim(),
      password: request.password,
    );
    final session = response.session;
    if (session == null) {
      throw const FormatException(
        'Email verification is required before signing in.',
      );
    }
    return _exchangeSession(session.accessToken);
  }

  Future<AuthResponseModel?> register(RegisterRequestModel request) async {
    final response = await _supabaseClient.auth.signUp(
      email: request.email.trim(),
      password: request.password,
      data: {
        'full_name': request.fullName.trim(),
        'phone': request.phone.trim(),
      },
    );
    final session = response.session;
    if (session == null) return null;
    return _exchangeSession(session.accessToken);
  }

  Future<AuthResponseModel?> loadSession() async {
    final session = _supabaseClient.auth.currentSession;
    if (session == null) return null;
    return _exchangeSession(session.accessToken);
  }

  Future<void> logout() => _supabaseClient.auth.signOut();

  Future<void> verifyOtp({
    required String identity,
    required String otp,
  }) async {
    await _supabaseClient.auth.verifyOTP(
      email: identity.trim(),
      token: otp.trim(),
      type: OtpType.email,
    );
  }

  Future<void> sendPhoneOtp({required String phone}) async {
    await _supabaseClient.auth.signInWithOtp(
      phone: normalizePhoneNumber(phone),
      shouldCreateUser: true,
    );
  }

  Future<AuthResponseModel> verifyPhoneOtp({
    required String phone,
    required String otp,
  }) async {
    final response = await _supabaseClient.auth.verifyOTP(
      phone: normalizePhoneNumber(phone),
      token: otp.trim(),
      type: OtpType.sms,
    );
    final session = response.session;
    if (session == null) {
      throw const FormatException(
        'Phone verification did not return a sign-in session.',
      );
    }
    return _exchangeSession(session.accessToken);
  }

  Future<void> sendResetCode({required String email}) async {
    await _supabaseClient.auth.resetPasswordForEmail(email.trim());
  }

  Future<void> resetPassword({
    required String email,
    required String otp,
    required String password,
  }) async {
    await _supabaseClient.auth.verifyOTP(
      email: email.trim(),
      token: otp.trim(),
      type: OtpType.recovery,
    );
    await _supabaseClient.auth.updateUser(UserAttributes(password: password));
  }

  Future<AuthResponseModel> signInWithOAuth(OAuthModel oauth) async {
    throw UnsupportedError(
      '${oauth.provider.name} sign-in needs OAuth redirect configuration.',
    );
  }

  Future<AuthResponseModel> _exchangeSession(String accessToken) async {
    final response = await _apiClient.postWithBearer(
      '/auth/supabase',
      accessToken: accessToken,
      data: {'accessToken': accessToken},
    );
    return AuthResponseModel.fromJson(_responseData(response.data));
  }

  Map<String, dynamic> _responseData(dynamic body) {
    if (body is Map && body['data'] is Map) {
      return Map<String, dynamic>.from(body['data'] as Map);
    }
    if (body is Map<String, dynamic>) return body;
    throw const FormatException(
      'The server returned an invalid auth response.',
    );
  }
}
