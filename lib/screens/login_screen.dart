import '../widgets/fashion_backdrop.dart';
import '../services/app_language.dart';
import '../constants/app_colors.dart';
import 'package:flutter/material.dart';
import '../widgets/prototype_ui.dart';

import '../services/auth_service.dart';
import '../services/login_notification_service.dart';
import '../widgets/custom_back_button.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const bg = Color(0xFFFAF0F3);
  static const brown = Color(0xFF85465F);

  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  bool hidePassword = true;
  bool loading = false;

  // FV | Sign in and check the account role
  Future<void> login() async {
    if (loading) return;
    final email = emailController.text.trim();
    final password = passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      showMessage('Please fill all fields');
      return;
    }

    if (!AuthService.isValidEmail(email)) {
      showMessage('Invalid email format');
      return;
    }

    try {
      setState(() => loading = true);

      final role = await AuthService.loginAndGetRole(
        email: email,
        password: password,
      );

      final emailSent = await LoginNotificationService.send();
      if (!mounted) return;
      if (!emailSent)
        showMessage('Signed in, but the login email could not be sent.');

      if (role == 'admin') {
        Navigator.pushNamedAndRemoveUntil(
            context, '/adminDashboard', (_) => false);
      } else {
        Navigator.pushNamedAndRemoveUntil(context, '/home', (_) => false);
      }
    } catch (e) {
      if (mounted) showMessage(AuthService.errorMessage(e));
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: AppText(message),
        backgroundColor: brown,
      ),
    );
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return Scaffold(
      backgroundColor: AppColors.page(context, bg),
      body: FashionBackdrop(
          child: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: 320,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
              child: Column(
                children: [
                  Row(children: [
                    const CustomBackButton(),
                    const Spacer(),
                    Flexible(
                        child: TextButton(
                            onPressed: () => AppLanguage.set(
                                AppLanguage.locale.value.languageCode == 'ar'
                                    ? 'en'
                                    : 'ar'),
                            child: Text(
                                AppLanguage.locale.value.languageCode == 'ar'
                                    ? 'English'
                                    : 'العربية',
                                style: TextStyle(
                                    color: AppColors.ink(context, brown))))),
                  ]),
                  Image.asset(
                    'images/fv.png',
                    width: 190,
                  ),
                  const SizedBox(height: 26),
                  Container(
                    width: 295,
                    padding: const EdgeInsets.fromLTRB(
                      26,
                      18,
                      26,
                      26,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.panel(context),
                      borderRadius: BorderRadius.circular(24),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Center(
                          child: AppText(
                            'LOGIN',
                            style: TextStyle(fontSize: 21),
                          ),
                        ),
                        const SizedBox(height: 24),
                        label('Email'),
                        const SizedBox(height: 5),
                        field(
                          emailController,
                          'name@gmail.com',
                          keyboard: TextInputType.emailAddress,
                        ),
                        const SizedBox(height: 14),
                        label('Password'),
                        const SizedBox(height: 5),
                        passwordField(),
                        const SizedBox(height: 8),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          // FV | Open password recovery
                          child: TextButton(
                            onPressed: () {
                              Navigator.pushNamed(
                                context,
                                '/forgot',
                              );
                            },
                            child: AppText(
                              'Forgot Password?',
                              style: TextStyle(
                                color: AppColors.ink(context, Colors.black87),
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Center(
                          child: SizedBox(
                            width: 135,
                            child: ElevatedButton(
                              onPressed: loading ? null : login,
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(0, 44),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 10, vertical: 8),
                                backgroundColor: brown,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(18),
                                ),
                              ),
                              child: loading
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const AppText(
                                      'LOGIN',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 18),
                        Center(
                          child: TextButton(
                            onPressed: () {
                              Navigator.pushNamed(
                                context,
                                '/register',
                              );
                            },
                            child: AppText(
                              'Don’t have an account? Sign Up',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: AppColors.ink(context),
                                fontSize: 15,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      )),
    );
  }

  Widget label(String text) {
    return AppText(
      text,
      style: const TextStyle(fontSize: 14),
    );
  }

  Widget field(
    TextEditingController controller,
    String hint, {
    TextInputType keyboard = TextInputType.text,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboard,
      decoration: InputDecoration(
        hintText: trError(hint),
        filled: true,
        fillColor: AppColors.field(context),
        contentPadding: prototypeFieldPadding,
        border: prototypeFieldBorder,
      ),
    );
  }

  Widget passwordField() {
    return TextField(
      controller: passwordController,
      obscureText: hidePassword,
      decoration: InputDecoration(
        filled: true,
        fillColor: AppColors.field(context),
        contentPadding: prototypeFieldPadding,
        border: prototypeFieldBorder,
        suffixIcon: IconButton(
          // FV | Describe the password visibility action
          tooltip: tr(hidePassword ? 'Show password' : 'Hide password'),
          padding: EdgeInsets.zero,
          icon: Icon(
            hidePassword ? Icons.visibility_off : Icons.visibility,
            size: 18,
          ),
          onPressed: () {
            setState(() {
              hidePassword = !hidePassword;
            });
          },
        ),
      ),
    );
  }
}
