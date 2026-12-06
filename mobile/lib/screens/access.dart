import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../state/session.dart';
import '../theme/metro.dart';
import '../widgets/common.dart';

class SplashView extends StatelessWidget {
  const SplashView({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              color: lime,
              borderRadius: BorderRadius.circular(24),
            ),
            padding: const EdgeInsets.all(24),
            child: svgIcon('transport', size: 48),
          ),
          const SizedBox(height: 10),
          Text(
            'MetroMate',
            style: Theme.of(context).textTheme.headlineSmall
                ?.copyWith(color: olive),
          ),
          const SizedBox(height: 30),
          const CircularProgressIndicator(
            semanticsLabel: 'Restoring MetroMate',
          ),
        ],
      ),
    ),
  );
}

class OnboardingView extends StatelessWidget {
  const OnboardingView(this.session, {super.key});
  final TransitSession session;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight - 32),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 64),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset(
                      'assets/images/onboarding.png',
                      height: 200,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      semanticLabel: 'MetroMate schematic city map',
                    ),
                  ),
                  const SizedBox(height: 32),
                  Text(
                    'Just ask where you want to go',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const Spacer(),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: session.finishOnboarding,
                          child: const Text('Skip'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: session.finishOnboarding,
                          child: const Text('Next'),
                        ),
                      ),
                    ],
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

class AccessForm extends StatefulWidget {
  const AccessForm(this.session, {this.register = false, super.key});
  final TransitSession session;
  final bool register;
  @override
  State<AccessForm> createState() => _AccessFormState();
}

class _AccessFormState extends State<AccessForm> {
  final form = GlobalKey<FormState>();
  final identifier = TextEditingController();
  final password = TextEditingController();
  final name = TextEditingController();
  final email = TextEditingController();
  final phone = TextEditingController();
  bool visible = false;
  bool busy = false;
  Object? error;

  @override
  void dispose() {
    for (final field in [identifier, password, name, email, phone]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || !form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.session.authenticate(
        widget.register ? 'register' : 'login',
        {
          if (widget.register) ...{
            'name': name.text.trim(),
            'email': email.text.trim(),
            'phone': phone.text.trim(),
          } else
            'identifier': identifier.text.trim(),
          'password': password.text,
        },
      );
    } catch (failure) {
      if (mounted) setState(() => error = failure);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final registering = widget.register;
    final heading = Theme.of(context).textTheme.headlineSmall;
    return Scaffold(
      appBar: registering ? AppBar(title: const Text('Sign Up')) : null,
      body: SafeArea(
        child: AutofillGroup(
          child: Form(
            key: form,
            child: pageList([
              if (!registering) const SizedBox(height: 46),
              if (!registering)
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Chip(label: Text('EN'), backgroundColor: lime),
                ),
              if (registering)
                const Text(
                  'WELCOME TO METROMATE',
                  style: TextStyle(color: brand, fontWeight: FontWeight.w700),
                ),
              Text(
                registering ? 'Create your account' : 'Log in',
                style: heading,
              ),
              Text(
                registering
                    ? 'Save routes and plan your daily travel.'
                    : 'Use your registered email or phone number.',
              ),
              if (widget.session.expired && !registering)
                const Panel(
                  color: warning,
                  child: Text('Your session has expired. Sign in again.'),
                ),
              if (registering) ...[
                const Panel(
                  color: lime,
                  child: Text(
                    'STUDENT / STAFF\nRegistration creates a passenger account.',
                  ),
                ),
                TextFormField(
                  controller: name,
                  enabled: !busy,
                  textCapitalization: TextCapitalization.words,
                  autofillHints: const [AutofillHints.name],
                  decoration: const InputDecoration(
                    labelText: 'Your full name',
                  ),
                  validator: (value) => (value?.trim().length ?? 0) < 2
                      ? 'Enter your full name.'
                      : null,
                ),
                TextFormField(
                  controller: email,
                  enabled: !busy,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(labelText: 'Email'),
                  validator: (value) =>
                      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                          .hasMatch(value?.trim() ?? '')
                      ? null
                      : 'Enter a valid email.',
                ),
                TextFormField(
                  controller: phone,
                  enabled: !busy,
                  keyboardType: TextInputType.phone,
                  autofillHints: const [AutofillHints.telephoneNumber],
                  decoration: const InputDecoration(labelText: 'Mobile number'),
                  validator: (value) =>
                      RegExp(r'^03\d{9}$').hasMatch(value?.trim() ?? '')
                      ? null
                      : 'Enter an 11-digit phone beginning with 03.',
                ),
              ] else
                TextFormField(
                  controller: identifier,
                  enabled: !busy,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.username],
                  decoration: const InputDecoration(
                    labelText: 'Email or phone',
                  ),
                  validator: (value) => (value?.trim().isEmpty ?? true)
                      ? 'Enter your email or phone.'
                      : null,
                ),
              TextFormField(
                controller: password,
                enabled: !busy,
                obscureText: !visible,
                autofillHints: [
                  registering
                      ? AutofillHints.newPassword
                      : AutofillHints.password,
                ],
                onFieldSubmitted: (_) => submit(),
                decoration: InputDecoration(
                  labelText: 'Password',
                  suffixIcon: IconButton(
                    onPressed: () => setState(() => visible = !visible),
                    tooltip: visible ? 'Hide password' : 'Show password',
                    icon: Icon(
                      visible
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                    ),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Enter your password.';
                  }
                  if (registering && value.length < 12) {
                    return 'Use at least 12 characters.';
                  }
                  if (utf8.encode(value).length > 72) {
                    return 'Use at most 72 UTF-8 bytes.';
                  }
                  return null;
                },
              ),
              if (error != null) ErrorPanel(error: error!),
              SubmitButton(
                registering ? 'Create account' : 'Continue',
                submit,
                busy: busy,
              ),
              if (!registering)
                OutlinedButton(
                  style: OutlinedButton.styleFrom(backgroundColor: pale),
                  onPressed: busy
                      ? null
                      : () => openScreen(
                          context,
                          AccessForm(widget.session, register: true),
                        ),
                  child: const Text('New user? Create an account →'),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}
