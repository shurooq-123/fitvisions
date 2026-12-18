import '../services/app_language.dart';
import '../constants/app_colors.dart';
import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/login_notification_service.dart';
import '../widgets/prototype_ui.dart';

class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  bool hidePassword = true;

  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  bool loading = false;

  // FV | Check admin access
  Future<void> login() async {
    if (loading) return;
    if (!AuthService.isValidEmail(emailController.text) ||
        passwordController.text.trim().isEmpty) {
      showMessage('Please enter a valid email and password');
      return;
    }
    setState(() => loading = true);
    try {
      final role = await AuthService.loginAndGetRole(
        email: emailController.text,
        password: passwordController.text,
      );
      if (role != 'admin') {
        await AuthService.logout();
        if (mounted) showMessage('This account does not have admin access');
        return;
      }
      final emailSent = await LoginNotificationService.send();
      if (!mounted) return;
      if (!emailSent)
        showMessage('Signed in, but the login email could not be sent.');
      Navigator.pushNamedAndRemoveUntil(
          context, '/adminDashboard', (_) => false);
    } catch (e) {
      if (mounted) {
        showMessage(AuthService.errorMessage(e));
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: AppText(message)));
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppLanguage.observe(
      context,
      () => PrototypePage(
          nav: false,
          child: Column(children: [
            const PrototypeLogo(width: 235),
            const SizedBox(height: 25),
            PrototypePanel(
                radius: 58,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Center(
                          child: AppText('Admin Login',
                              style: TextStyle(fontSize: 22))),
                      const SizedBox(height: 20),
                      const AppText('Email'),
                      const SizedBox(height: 6),
                      TextField(
                          controller: emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                              hintText: trError('admin@example.com'),
                              filled: true,
                              fillColor: AppColors.field(context),
                              contentPadding: prototypeFieldPadding,
                              border: prototypeFieldBorder)),
                      const SizedBox(height: 16),
                      const AppText('Password'),
                      const SizedBox(height: 6),
                      TextField(
                          controller: passwordController,
                          obscureText: hidePassword,
                          decoration: InputDecoration(
                              filled: true,
                              fillColor: AppColors.field(context),
                              contentPadding: prototypeFieldPadding,
                              border: prototypeFieldBorder,
                              // FV | Label the password visibility button
                              suffixIcon: IconButton(
                                  tooltip: tr(hidePassword
                                      ? 'Show password'
                                      : 'Hide password'),
                                  padding: EdgeInsets.zero,
                                  icon: Icon(
                                      hidePassword
                                          ? Icons.visibility_off
                                          : Icons.visibility,
                                      size: 18),
                                  onPressed: () => setState(
                                      () => hidePassword = !hidePassword)))),
                      Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                              onPressed: () =>
                                  Navigator.pushNamed(context, '/adminForgot'),
                              // FV | Show the password reset link
                              child: AppText('Forgot Password?',
                                  style: TextStyle(
                                      color: AppColors.ink(
                                          context, Colors.black87),
                                      fontSize: 15)))),
                      Center(
                          child: PrototypeButton(
                              loading ? 'Signing in...' : 'LOGIN',
                              onPressed: loading ? null : login)),
                      const SizedBox(height: 12),
                    ])),
          ])));
}
