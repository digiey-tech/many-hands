import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../config.dart';
import '../data/api.dart' as api;
import '../data/store.dart';
import '../logic/text.dart';
import '../ui/theme.dart';
import '../ui/widgets.dart';

/// Formats a phone number as you type and stops at 10 digits: (555) 123-4567.
class PhoneFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final text = formatPhone(newValue.text);
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}

class PhoneField extends StatelessWidget {
  const PhoneField({super.key, required this.controller});
  final TextEditingController controller;
  @override
  Widget build(BuildContext context) => TextFormField(
        controller: controller,
        keyboardType: TextInputType.phone,
        autofillHints: const [AutofillHints.telephoneNumber],
        inputFormatters: [PhoneFormatter()],
        decoration: const InputDecoration(labelText: 'Phone', hintText: phonePlaceholder, helperText: '10-digit US number.'),
        validator: (v) => isValidPhone(v ?? '') ? null : 'Enter a 10-digit phone number, like $phonePlaceholder.',
      );
}

class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 64});
  final double size;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: scheme.primary, borderRadius: BorderRadius.circular(size / 3.2)),
      child: Icon(Icons.back_hand_outlined, color: scheme.onPrimary, size: size * 0.55),
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> with ActionState {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  bool _login = true;
  bool _showPassword = false;
  String? _notice;

  void _switch(bool login) => setState(() {
        _login = login;
        error = null;
        _notice = null;
      });

  void _submit() {
    setState(() => _notice = null);
    if (!_form.currentState!.validate()) return;
    final email = _email.text.trim();
    if (_login) {
      run(() => FirebaseAuth.instance.signInWithEmailAndPassword(email: email, password: _password.text));
    } else {
      run(() => Store.read(context).signUp(name: _name.text.trim(), phone: _phone.text.trim(), email: email, password: _password.text));
    }
  }

  void _forgot() {
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(() => error = 'Enter your email above first, and we can send you a reset link.');
      return;
    }
    run(() async {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      setState(() => _notice = 'If $email has an account, a reset link is on its way.');
    });
  }

  @override
  Widget build(BuildContext context) {
    final muted = Tones.of(context).muted;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 460),
              child: Form(
                key: _form,
                child: AutofillGroup(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    const Center(child: Logo()),
                    const SizedBox(height: 16),
                    Text(_login ? 'Welcome back.' : 'Join Many Hands.',
                        textAlign: TextAlign.center, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w700, letterSpacing: -0.8)),
                    Text(communityName, textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 16)),
                    const SizedBox(height: 24),
                    SegmentedButton<bool>(
                      segments: const [ButtonSegment(value: true, label: Text('Log in')), ButtonSegment(value: false, label: Text('Sign up'))],
                      selected: {_login},
                      showSelectedIcon: false,
                      onSelectionChanged: (s) => _switch(s.first),
                    ),
                    const SizedBox(height: 20),
                    if (!_login) ...[
                      TextFormField(
                        controller: _name,
                        maxLength: 80,
                        textCapitalization: TextCapitalization.words,
                        autofillHints: const [AutofillHints.name],
                        decoration: const InputDecoration(labelText: 'Your name', counterText: ''),
                        validator: (v) => (v ?? '').trim().isEmpty ? 'Enter your name.' : null,
                      ),
                      const SizedBox(height: 14),
                    ],
                    TextFormField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(labelText: 'Email'),
                      validator: (v) => (v ?? '').trim().contains('@') ? null : "That doesn't look like an email address.",
                    ),
                    const SizedBox(height: 14),
                    if (!_login) ...[PhoneField(controller: _phone), const SizedBox(height: 14)],
                    TextFormField(
                      controller: _password,
                      obscureText: !_showPassword,
                      autofillHints: [_login ? AutofillHints.password : AutofillHints.newPassword],
                      decoration: InputDecoration(
                        labelText: 'Password',
                        helperText: _login ? null : 'At least 8 characters.',
                        suffixIcon: TextButton(
                          onPressed: () => setState(() => _showPassword = !_showPassword),
                          child: Text(_showPassword ? 'Hide' : 'Show'),
                        ),
                      ),
                      onFieldSubmitted: (_) => _submit(),
                      validator: (v) {
                        if ((v ?? '').isEmpty) return 'Enter your password.';
                        if (!_login && v!.length < 8) return 'That password is too short. Use at least 8 characters.';
                        return null;
                      },
                    ),
                    ErrorNote(error),
                    if (error?.startsWith('That email already') ?? false)
                      TextButton(onPressed: () => _switch(true), child: const Text('Log in instead')),
                    if (_notice != null)
                      Container(
                        margin: const EdgeInsets.only(top: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(color: Tones.of(context).covered.bg, borderRadius: BorderRadius.circular(14)),
                        child: Text(_notice!, style: TextStyle(color: Tones.of(context).covered.fg, fontWeight: FontWeight.w600)),
                      ),
                    const SizedBox(height: 20),
                    FilledButton(
                      onPressed: busy ? null : _submit,
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                      child: Text(busy ? 'One moment…' : _login ? 'Log in' : 'Create account'),
                    ),
                    const SizedBox(height: 8),
                    if (_login)
                      TextButton(onPressed: busy ? null : _forgot, child: const Text('Forgot your password?'))
                    else
                      Text('Other members will see your name, email and phone. Only you can change them.',
                          textAlign: TextAlign.center, style: TextStyle(color: muted, fontSize: 14)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Safety net: the login worked, but the profile wasn't saved at sign-up.
class FinishProfileScreen extends StatefulWidget {
  const FinishProfileScreen({super.key});
  @override
  State<FinishProfileScreen> createState() => _FinishProfileScreenState();
}

class _FinishProfileScreenState extends State<FinishProfileScreen> with ActionState {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();

  @override
  Widget build(BuildContext context) {
    final store = Store.of(context);
    return Scaffold(
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(padding: const EdgeInsets.all(24), children: [
            const PageHeader(title: 'Almost there.', lede: 'Add your name and phone to finish setting up your profile.'),
            TextFormField(
              controller: _name,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'Your name', counterText: ''),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Enter your name.' : null,
            ),
            const SizedBox(height: 14),
            PhoneField(controller: _phone),
            ErrorNote(error),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: busy
                  ? null
                  : () {
                      if (!_form.currentState!.validate()) return;
                      run(() => api.saveNewMember(store.uid, name: _name.text.trim(), phone: _phone.text.trim(), email: store.user!.email ?? ''));
                    },
              child: Text(busy ? 'Saving…' : 'Save'),
            ),
            TextButton(onPressed: store.logOut, child: const Text('Log out')),
          ]),
        ),
      ),
    );
  }
}

class RemovedScreen extends StatelessWidget {
  const RemovedScreen({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Logo(),
                const SizedBox(height: 16),
                const Text("You've been removed.", style: TextStyle(fontSize: 30, fontWeight: FontWeight.w700)),
                const SizedBox(height: 8),
                Text('An admin removed this account from the community. If you think this is a mistake, contact one of the organizers.',
                    textAlign: TextAlign.center, style: TextStyle(color: Tones.of(context).muted, fontSize: 16)),
                const SizedBox(height: 20),
                FilledButton(onPressed: Store.read(context).logOut, child: const Text('Log out')),
              ]),
            ),
          ),
        ),
      );
}
