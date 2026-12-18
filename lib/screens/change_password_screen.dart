import '../widgets/fashion_backdrop.dart';
import '../services/app_language.dart';
import '../constants/app_colors.dart';
import '../services/password_policy.dart';
import 'package:flutter/material.dart';
import '../widgets/prototype_ui.dart';
import '../services/auth_service.dart';
import '../widgets/custom_back_button.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  static const bg = Color(0xFFFAF0F3);
  static const brown = Color(0xFF85465F);

  final currentController = TextEditingController();
  bool hideCurrent = true;
  final passwordController = TextEditingController();
  final confirmController = TextEditingController();

  bool hidePassword = true;
  bool hideConfirm = true;
  bool loading = false;

  // FV | Validate the new password
  Future<void> changePassword() async {
    final password = passwordController.text;
    final confirm = confirmController.text;

    if (password.isEmpty || confirm.isEmpty || currentController.text.isEmpty) {
      showMessage('Please fill all fields');
      return;
    }

    if (!PasswordPolicy.isValid(password)) {
      showMessage(
        PasswordPolicy.description,
      );
      return;
    }

    if (password != confirm) {
      showMessage('Passwords do not match');
      return;
    }

    try {
      setState(() => loading = true);

      final emailSent = await AuthService.changePassword(password,
          currentPassword: currentController.text);

      if (!mounted) return;

      showMessage(emailSent
          ? 'Password changed successfully. A confirmation email has been sent.'
          : 'Password changed successfully, but the confirmation email could not be sent.');
      Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
    } catch (e) {
      showMessage(AuthService.errorMessage(e));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: AppText(message), backgroundColor: brown),
    );
  }

  @override
  void dispose() {
    currentController.dispose();
    passwordController.dispose();
    confirmController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    return Scaffold(
      backgroundColor: AppColors.page(context, bg),
      body: FashionBackdrop(
          child: SafeArea(
              child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 24),
        child: Center(
          child: SizedBox(
            width: 320,
            child: Column(
              children: [
                const CustomBackButton(),
                Image.asset('images/fv.png', width: 180),
                const SizedBox(height: 25),
                Container(
                  width: 295,
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
                  decoration: BoxDecoration(
                    color: AppColors.panel(context),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    children: [
                      const AppText(
                        'CHANGE PASSWORD',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: AppText('Current Password'),
                      ),
                      const SizedBox(height: 5),
                      passwordField(
                          controller: currentController,
                          hide: hideCurrent,
                          onTap: () =>
                              setState(() => hideCurrent = !hideCurrent)),
                      const SizedBox(height: 16),
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: AppText('New Password'),
                      ),
                      const SizedBox(height: 5),
                      passwordField(
                        controller: passwordController,
                        hide: hidePassword,
                        onTap: () {
                          setState(() => hidePassword = !hidePassword);
                        },
                      ),
                      const SizedBox(height: 16),
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: AppText('Confirm Password'),
                      ),
                      const SizedBox(height: 5),
                      passwordField(
                        controller: confirmController,
                        hide: hideConfirm,
                        onTap: () {
                          setState(() => hideConfirm = !hideConfirm);
                        },
                      ),
                      const SizedBox(height: 10),
                      AppText(
                        PasswordPolicy.description,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 10, color: AppColors.muted(context)),
                      ),
                      const SizedBox(height: 22),
                      SizedBox(
                        width: 135,
                        child: ElevatedButton(
                          onPressed: loading ? null : changePassword,
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size(0, 44),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 8),
                            backgroundColor: brown,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(18),
                            ),
                          ),
                          child: loading
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const AppText(
                                  'Change password',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Colors.white),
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
      ))),
    );
  }

  // FV | Toggle password visibility
  Widget passwordField({
    required TextEditingController controller,
    required bool hide,
    required VoidCallback onTap,
  }) {
    return TextField(
      controller: controller,
      obscureText: hide,
      decoration: InputDecoration(
        hintText: trError('Aa@12345'),
        filled: true,
        fillColor: AppColors.field(context),
        contentPadding: prototypeFieldPadding,
        border: prototypeFieldBorder,
        suffixIcon: IconButton(
          tooltip: tr(hide ? 'Show password' : 'Hide password'),
          icon: Icon(
            hide ? Icons.visibility_off : Icons.visibility,
            size: 18,
          ),
          onPressed: onTap,
        ),
      ),
    );
  }
}
