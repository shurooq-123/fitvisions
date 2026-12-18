import '../services/app_language.dart';
import '../widgets/prototype_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/app_data_service.dart';

// FV | Accept today or a future date
bool validExpiry(DateTime value, DateTime now) =>
    !DateUtils.dateOnly(value).isBefore(DateUtils.dateOnly(now));

String expiryLabel(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

class PaymentScreen extends StatefulWidget {
  const PaymentScreen({super.key, this.saveRequest});
  final Future<void> Function(String)? saveRequest;
  @override
  State<PaymentScreen> createState() => _PaymentScreenState();
}

class _PaymentScreenState extends State<PaymentScreen> {
  static final nameCharacters = RegExp(r'^[\p{L}\p{M} ]*$', unicode: true);
  static final hasLetter = RegExp(r'\p{L}', unicode: true);
  static final positiveDigits = RegExp(r'^[0-9]*$');

  bool loading = false;
  final form = GlobalKey<FormState>();
  final holder = TextEditingController();
  final number = TextEditingController();
  final expiry = TextEditingController();
  final cvv = TextEditingController();
  DateTime? selectedExpiry;

  // FV | Pick the expiry date
  Future<void> pickExpiry() async {
    if (loading) return;
    final now = DateTime.now();
    final first = DateUtils.dateOnly(now);
    final previous = selectedExpiry;
    final date = await showDatePicker(
      context: context,
      firstDate: first,
      lastDate: DateTime(2099, 12, 31),
      initialEntryMode: DatePickerEntryMode.calendarOnly,
      initialDate:
          previous != null && !previous.isBefore(first) ? previous : first,
      helpText: tr('Choose expiry date'),
    );
    if (!mounted || date == null) return;
    selectedExpiry = date;
    expiry.text = expiryLabel(date);
  }

  @override
  void dispose() {
    holder.dispose();
    number.dispose();
    expiry.dispose();
    cvv.dispose();
    super.dispose();
  }

  // FV | Submit the demo payment
  Future<void> submit(String? subscriptionId) async {
    if (loading || subscriptionId == null) return;
    if (!(form.currentState?.validate() ?? false)) return;
    setState(() => loading = true);
    try {
      if (widget.saveRequest != null) {
        await widget.saveRequest!(subscriptionId);
      } else {
        final digits = number.text;
        final bin = int.parse(digits.substring(0, 4));
        final brand = digits.startsWith('4')
            ? 'Visa'
            : ((bin >= 5100 && bin <= 5599) || (bin >= 2221 && bin <= 2720))
                ? 'Mastercard'
                : 'Other';
        await AppDataService.savePayment(
            subscriptionId: subscriptionId,
            brand: brand,
            last4: digits.substring(12));
        number.clear();
        cvv.clear();
        holder.clear();
        expiry.clear();
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: AppText(
              'Demo subscription activated. No money has been charged.')));
      final args =
          ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
      if (args?['returnToSubscription'] == true ||
          args?['returnToDesign'] == true) {
        Navigator.pop(context, true);
      } else {
        Navigator.pushReplacementNamed(context, '/feedback',
            arguments: 'afterPayment');
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: AppText('Could not save the request. Please try again.')));
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    AppLanguage.watch(context);
    final args =
        ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
    final subscriptionId = args?['subscriptionId'] as String?;
    final plan = args?['plan'] as String?;
    final price = args?['price'] as num?;
    final expiryField = demoField('Expiry Date', 'DD/MM/YYYY', expiry);
    final securityField = demoField('CVV', '123', cvv, digits: 3);
    return PrototypePage(
        title: 'Payment',
        child: Column(children: [
          if (plan != null && price != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: AppText('$plan • ${price.toStringAsFixed(0)} OMR',
                  style: const TextStyle(fontWeight: FontWeight.bold)),
            ),
          PrototypePanel(
              child: Form(
                  key: form,
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Center(child: Icon(Icons.credit_card, size: 40)),
                        const SizedBox(height: 12),
                        const Center(
                            child: AppText('Demo payment • No real charge',
                                textAlign: TextAlign.center,
                                style: TextStyle(fontSize: 12))),
                        const SizedBox(height: 16),
                        demoField('Card Holder Name', 'Test User', holder),
                        demoField('Card Number', '4242 4242 4242 4242', number,
                            digits: 16),
                        LayoutBuilder(builder: (context, constraints) {
                          if (constraints.maxWidth < 220 ||
                              MediaQuery.textScalerOf(context).scale(14) > 18) {
                            return Column(
                                children: [expiryField, securityField]);
                          }
                          return Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: expiryField),
                              const SizedBox(width: 12),
                              Expanded(child: securityField),
                            ],
                          );
                        }),
                      ]))),
          const SizedBox(height: 24),
          const AppText(
              'No money will be charged. Use test details only. We save only the card brand and last four digits.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12)),
          const SizedBox(height: 20),
          PrototypeButton(
              loading
                  ? 'Saving...'
                  : subscriptionId == null
                      ? 'Choose subscription'
                      : 'Pay',
              onPressed: loading
                  ? null
                  : subscriptionId == null
                      ? () => Navigator.pushReplacementNamed(
                          context, '/subscription')
                      : () => submit(subscriptionId)),
        ]));
  }

  // FV | Validate card fields
  Widget demoField(String label, String hint, TextEditingController controller,
      {int? digits}) {
    final isName = label == 'Card Holder Name';
    final isExpiry = label == 'Expiry Date';
    final allowed = isName ? nameCharacters : positiveDigits;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextFormField(
        controller: controller,
        readOnly: isExpiry,
        onTap: isExpiry ? pickExpiry : null,
        obscureText: label == 'CVV',
        keyboardType:
            digits != null ? TextInputType.number : TextInputType.name,
        inputFormatters: isExpiry
            ? null
            : [
                TextInputFormatter.withFunction((previous, next) =>
                    allowed.hasMatch(next.text) ? next : previous),
                if (digits != null) LengthLimitingTextInputFormatter(digits),
              ],
        decoration: InputDecoration(
            labelText: tr(label),
            hintText: trError(hint),
            suffixIconConstraints:
                isExpiry ? const BoxConstraints(minWidth: 32) : null,
            suffixIcon: isExpiry
                ? const Icon(Icons.calendar_today_outlined, size: 18)
                : null),
        validator: (value) {
          final text = (value ?? '').trim();
          if (text.isEmpty) return tr('Enter $label');
          if (isName &&
              (!nameCharacters.hasMatch(text) || !hasLetter.hasMatch(text))) {
            return tr('Use letters and spaces only');
          }
          if (digits != null &&
              (text.length != digits || !positiveDigits.hasMatch(text))) {
            return tr('Enter $digits digits');
          }
          if (digits == 16 && RegExp(r'^0+$').hasMatch(text)) {
            return tr('Enter a valid card number');
          }
          if (label == 'CVV' && text == '000') return tr('Enter a valid CVV');
          if (isExpiry) {
            final date = selectedExpiry;
            // FV | Recheck expiry on submission
            if (date == null ||
                text != expiryLabel(date) ||
                !validExpiry(date, DateTime.now())) {
              return tr(
                  'This card has expired. Choose today or a future date.');
            }
          }
          return null;
        },
      ),
    );
  }
}
