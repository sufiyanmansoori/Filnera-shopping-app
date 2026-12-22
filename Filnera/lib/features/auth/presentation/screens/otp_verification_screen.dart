import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/profile_store.dart';
import '../../../cart/presentation/providers/cart_provider.dart';
import '../auth_return_handler.dart';
import '../providers/auth_provider.dart';
import '../widgets/otp_input.dart';

class OtpVerificationScreen extends StatefulWidget {
  const OtpVerificationScreen({
    super.key,
    required this.identity,
    required this.purpose,
    this.returnTo,
  });

  final String identity;
  final String purpose;
  final String? returnTo;

  @override
  State<OtpVerificationScreen> createState() => _OtpVerificationScreenState();
}

class _OtpVerificationScreenState extends State<OtpVerificationScreen> {
  final _otpController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _isResending = false;

  @override
  void dispose() {
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    if (!_formKey.currentState!.validate()) return;

    final provider = context.read<AuthProvider>();
    if (widget.purpose == 'phone-login') {
      await provider.verifyPhoneOtp(
        phone: widget.identity,
        otp: _otpController.text.trim(),
      );
    } else {
      await provider.verifyOtp(
        identity: widget.identity,
        otp: _otpController.text.trim(),
      );
    }

    if (!mounted) return;
    if (provider.errorMessage != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(provider.errorMessage!)));
      return;
    }

    if (widget.purpose == 'phone-login') {
      final session = provider.currentUser;
      if (!provider.isAuthenticated || session == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Phone sign-in did not complete.')),
        );
        return;
      }
      final cart = context.read<CartProvider>();
      await ProfileStore.save(name: session.fullName, email: session.email);
      await cart.fetchCart(session.userId);
      if (!mounted) return;
      await AuthReturnHandler.complete(context, returnTo: widget.returnTo);
      return;
    }

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('OTP verified successfully.')));
    context.go('/login');
  }

  Future<void> _resend() async {
    if (_isResending || widget.purpose != 'phone-login') return;
    setState(() => _isResending = true);
    final provider = context.read<AuthProvider>();
    await provider.sendPhoneOtp(phone: widget.identity);
    if (!mounted) return;
    if (provider.errorMessage != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(provider.errorMessage!)));
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('A new verification code was sent.')),
      );
    }
    setState(() => _isResending = false);
  }

  @override
  Widget build(BuildContext context) {
    final isVerifying = context.watch<AuthProvider>().isLoading;
    return Scaffold(
      appBar: AppBar(title: const Text('Verify OTP')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'OTP verification',
                      style: TextStyle(
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'We sent a 6-digit code to ${widget.identity}',
                      style: const TextStyle(color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 24),
                    OtpInput(controller: _otpController, onChanged: (_) {}),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: isVerifying ? null : _verify,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(52),
                          backgroundColor: AppColors.primary,
                        ),
                        child: isVerifying
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('Verify code'),
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (widget.purpose == 'phone-login')
                      TextButton(
                        onPressed: _isResending ? null : _resend,
                        child: Text(
                          _isResending ? 'Sending code...' : 'Resend code',
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
