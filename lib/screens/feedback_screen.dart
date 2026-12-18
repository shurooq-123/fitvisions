import '../services/app_language.dart';
import '../constants/app_colors.dart';
import '../widgets/prototype_ui.dart';
import 'package:flutter/material.dart';
import '../services/app_data_service.dart';

class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key});

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  static const brown = Color(0xFF85465F);

  final feedbackController = TextEditingController();
  int rating = 5;
  bool loading = false;

  // FV | Validate and submit the rating and message
  Future<void> submitFeedback() async {
    final message = feedbackController.text.trim();

    if (message.isEmpty) {
      showMessage('Please write your feedback');
      return;
    }

    try {
      setState(() => loading = true);

      await AppDataService.sendFeedback(message, rating: rating);

      if (!mounted) return;

      feedbackController.clear();

      showDialog(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: const AppText('Feedback Sent'),
            content: const AppText('Thank you, your feedback has been sent.'),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.pushReplacementNamed(context, '/history');
                },
                child: const AppText('OK'),
              ),
            ],
          );
        },
      );
    } catch (e) {
      showMessage(e.toString());
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: AppText(text), backgroundColor: brown),
    );
  }

  @override
  void dispose() {
    feedbackController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppLanguage.observe(
      context,
      () => PrototypePage(
          title: 'Feedback',
          child: Column(children: [
            PrototypePanel(
                child: Column(children: [
              const AppText('Rate Your Experience',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Row(
                  children: List.generate(
                      5,
                      (i) => Expanded(
                          child: IconButton(
                              tooltip: '${tr("Ratings")} ${i + 1}/5',
                              padding: EdgeInsets.zero,
                              onPressed: () => setState(() => rating = i + 1),
                              icon: Icon(
                                  i < rating ? Icons.star : Icons.star_border,
                                  color: AppColors.adaptive(context,
                                      const Color(0xFF925500), Colors.amber),
                                  size: 32))))),
              const SizedBox(height: 16),
              const Align(
                  alignment: Alignment.centerLeft,
                  child: AppText('Write the feedback:',
                      style: TextStyle(fontWeight: FontWeight.bold))),
              const SizedBox(height: 6),
              TextField(
                  controller: feedbackController,
                  maxLines: 7,
                  maxLength: 4000,
                  decoration: InputDecoration(
                      filled: true,
                      fillColor:
                          AppColors.field(context, const Color(0xFFE8EBF3)),
                      border: prototypeFieldBorder)),
            ])),
            const SizedBox(height: 14),
            PrototypeButton(loading ? 'Sending...' : 'Submit',
                onPressed: loading ? null : submitFeedback),
            TextButton(
                onPressed: loading
                    ? null
                    : () {
                        if (ModalRoute.of(context)?.settings.arguments ==
                            'afterPayment') {
                          Navigator.pushReplacementNamed(context, '/history');
                        } else {
                          Navigator.maybePop(context);
                        }
                      },
                child: const AppText('Skip feedback')),
            const SizedBox(height: 10),
            const AppText('Your feedback helps us improve\nthe app !!',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.bold)),
          ])));
}
