import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../store.dart';
import '../theme.dart';
import '../utils.dart';
import '../widgets.dart';
import 'link_page.dart';

/// log in / sign up, plus the server address and "open a private link" shortcuts
class AuthPage extends StatefulWidget {
  const AuthPage({super.key});

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  bool _signup = false;

  void _openServerSettings() {
    showSheet(
      context,
      title: 'Server address',
      builder: (_) => const _ServerSettings(),
    );
  }

  void _openLink() {
    showSheet(
      context,
      title: 'Open a private link',
      builder: (_) => const _LinkEntry(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(
              padding: EdgeInsets.fromLTRB(
                24,
                MediaQuery.of(context).padding.top + 20,
                24,
                32,
              ),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF0A6463), Color(0xFF2B9C98)],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Logo(light: true),
                      const Spacer(),
                      if (!Api.serverLocked)
                        IconButton(
                          tooltip: 'Server address',
                          icon: const Icon(
                            Icons.settings_outlined,
                            color: Colors.white,
                          ),
                          onPressed: _openServerSettings,
                        ),
                    ],
                  ),
                  const SizedBox(height: 28),
                  const Text(
                    'Go on the trip.\nWe’ll handle the math.',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                      letterSpacing: -0.8,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Track every shared cost, split it fairly, and see exactly who owes what.',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.88),
                      fontSize: 15,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Panel(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      _signup ? 'Create your account' : 'Welcome back',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    MutedText(
                      _signup
                          ? 'Start splitting trip costs in a minute.'
                          : 'Log in to manage your groups.',
                    ),
                    const SizedBox(height: 16),
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: false, label: Text('Log in')),
                        ButtonSegment(value: true, label: Text('Sign up')),
                      ],
                      selected: {_signup},
                      onSelectionChanged: (s) =>
                          setState(() => _signup = s.first),
                    ),
                    const SizedBox(height: 18),
                    if (_signup)
                      _SignupForm(
                        onLogin: () => setState(() => _signup = false),
                      )
                    else
                      _LoginForm(
                        onSignup: () => setState(() => _signup = true),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 24),
              child: Center(
                child: TextButton.icon(
                  onPressed: _openLink,
                  icon: const Icon(Icons.lock_outline, size: 18),
                  label: const Text('Got a private link from a friend?'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LoginForm extends StatefulWidget {
  const _LoginForm({required this.onSignup});
  final VoidCallback onSignup;

  @override
  State<_LoginForm> createState() => _LoginFormState();
}

class _LoginFormState extends State<_LoginForm> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  String _error = '';
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _error = '';
      _busy = true;
    });
    final store = context.read<Store>();
    final nav = Navigator.of(context);
    final res = await Api.instance.login(_email.text.trim(), _password.text);
    if (!mounted) return;

    // 403 = account exists but email isn't verified yet, send them to the inbox screen
    if (res.status == 403) {
      setState(() => _busy = false);
      nav.push(
        MaterialPageRoute(
          builder: (_) => CheckEmailPage(email: _email.text.trim()),
        ),
      );
      return;
    }

    final token = res.data['token'];
    if (!res.ok || token is! String) {
      setState(() {
        _busy = false;
        _error = res.message ?? 'Wrong email or password.';
      });
      return;
    }

    await store.beginSession(token);
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final ready = _email.text.isNotEmpty && _password.text.isNotEmpty && !_busy;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Field(
          label: 'Email',
          controller: _email,
          keyboard: TextInputType.emailAddress,
          autofillHints: const [AutofillHints.email],
          textInputAction: TextInputAction.next,
          onChanged: (_) => setState(() {}),
        ),
        Field(
          label: 'Password',
          controller: _password,
          obscure: true,
          autofillHints: const [AutofillHints.password],
          textInputAction: TextInputAction.done,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => ready ? _submit() : null,
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ResetPasswordPage(email: _email.text.trim()),
              ),
            ),
            child: const Text('Forgot password?'),
          ),
        ),
        FormError(_error),
        FilledButton(
          onPressed: ready ? _submit : null,
          child: Text(_busy ? 'Logging in...' : 'Log in'),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const MutedText('New here?'),
            TextButton(
              onPressed: widget.onSignup,
              child: const Text('Create an account'),
            ),
          ],
        ),
      ],
    );
  }
}

class _SignupForm extends StatefulWidget {
  const _SignupForm({required this.onLogin});
  final VoidCallback onLogin;

  @override
  State<_SignupForm> createState() => _SignupFormState();
}

class _SignupFormState extends State<_SignupForm> {
  final _first = TextEditingController();
  final _last = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String _error = '';
  bool _busy = false;

  @override
  void dispose() {
    for (final c in [_first, _last, _email, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _error = '');
    final pwError = passwordProblem(_password.text);
    if (pwError.isNotEmpty) {
      setState(() => _error = pwError);
      return;
    }
    if (_password.text != _confirm.text) {
      setState(() => _error = 'Passwords do not match.');
      return;
    }

    setState(() => _busy = true);
    // backend only has one name field so first + last get joined
    final name = '${_first.text.trim()} ${_last.text.trim()}'.trim();
    final res = await Api.instance.register(
      name,
      _email.text.trim(),
      _password.text,
      _confirm.text,
    );
    if (!mounted) return;
    setState(() => _busy = false);

    if (!res.ok) {
      setState(() => _error = res.message ?? 'Couldn’t create your account.');
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CheckEmailPage(email: _email.text.trim()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ready =
        [
          _first,
          _last,
          _email,
          _password,
          _confirm,
        ].every((c) => c.text.isNotEmpty) &&
        !_busy;
    void refresh(String _) => setState(() {});
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Field(
                label: 'First name',
                controller: _first,
                onChanged: refresh,
                autofillHints: const [AutofillHints.givenName],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Field(
                label: 'Last name',
                controller: _last,
                onChanged: refresh,
                autofillHints: const [AutofillHints.familyName],
              ),
            ),
          ],
        ),
        Field(
          label: 'Email',
          controller: _email,
          keyboard: TextInputType.emailAddress,
          onChanged: refresh,
          autofillHints: const [AutofillHints.email],
        ),
        Field(
          label: 'Password',
          controller: _password,
          obscure: true,
          onChanged: refresh,
          autofillHints: const [AutofillHints.newPassword],
        ),
        PasswordChecklist(_password.text),
        Field(
          label: 'Confirm password',
          controller: _confirm,
          obscure: true,
          onChanged: refresh,
          autofillHints: const [AutofillHints.newPassword],
        ),
        FormError(_error),
        FilledButton(
          onPressed: ready ? _submit : null,
          child: Text(_busy ? 'Creating account...' : 'Create account'),
        ),
        const SizedBox(height: 8),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const MutedText('Already have an account?'),
            TextButton(onPressed: widget.onLogin, child: const Text('Log in')),
          ],
        ),
      ],
    );
  }
}

class _ServerSettings extends StatefulWidget {
  const _ServerSettings();

  @override
  State<_ServerSettings> createState() => _ServerSettingsState();
}

class _ServerSettingsState extends State<_ServerSettings> {
  late final _controller = TextEditingController(text: Api.instance.server);
  late final _web = TextEditingController(text: Api.instance.webUrl);

  @override
  void dispose() {
    _controller.dispose();
    _web.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const MutedText(
          'Where the backend is running. Use your computer’s IP address on a real phone. The Android emulator reaches your computer at 10.0.2.2.',
        ),
        const SizedBox(height: 14),
        Field(
          label: 'Server',
          controller: _controller,
          hint: Api.defaultServer,
          keyboard: TextInputType.url,
        ),
        Field(
          label: 'Web app (used for the links you share)',
          controller: _web,
          hint: 'https://copproject.us',
          keyboard: TextInputType.url,
        ),
        FilledButton(
          onPressed: () async {
            await Api.instance.setServer(_controller.text);
            await Api.instance.setWebUrl(_web.text);
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text('Save'),
        ),
        TextButton(
          onPressed: () async {
            await Api.instance.setServer('');
            await Api.instance.setWebUrl('');
            if (context.mounted) Navigator.pop(context);
          },
          child: const Text('Reset to default'),
        ),
      ],
    );
  }
}

class _LinkEntry extends StatefulWidget {
  const _LinkEntry();

  @override
  State<_LinkEntry> createState() => _LinkEntryState();
}

class _LinkEntryState extends State<_LinkEntry> {
  final _controller = TextEditingController();
  String _error = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _open() {
    final token = tokenFromLink(_controller.text);
    if (token.isEmpty) {
      setState(() => _error = 'That doesn’t look like a private link.');
      return;
    }
    final nav = Navigator.of(context);
    nav.pop();
    nav.push(
      MaterialPageRoute(builder: (_) => ParticipantLinkPage(token: token)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const MutedText(
          'Paste the link someone sent you. No account needed. It only shows your share.',
        ),
        const SizedBox(height: 14),
        Field(
          label: 'Private link',
          controller: _controller,
          hint: 'https://…/p/…',
          keyboard: TextInputType.url,
        ),
        FormError(_error),
        FilledButton(onPressed: _open, child: const Text('Open my share')),
      ],
    );
  }
}

/// "check your inbox" after signing up (or trying to log in before verifying)
class CheckEmailPage extends StatefulWidget {
  const CheckEmailPage({super.key, required this.email});
  final String email;

  @override
  State<CheckEmailPage> createState() => _CheckEmailPageState();
}

class _CheckEmailPageState extends State<CheckEmailPage> {
  static const _waitSeconds = 60;
  int _secondsLeft = _waitSeconds;
  String _status = '';
  bool _busy = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_secondsLeft > 0) setState(() => _secondsLeft--);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _resend() async {
    setState(() {
      _status = '';
      _busy = true;
    });
    final res = await Api.instance.resendVerification(widget.email);
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (res.ok) {
        _status = 'Sent. Check your inbox again.';
        _secondsLeft = _waitSeconds;
      } else {
        _status = res.message ?? 'Couldn’t resend the email. Try again later.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final mins = _secondsLeft ~/ 60;
    final secs = (_secondsLeft % 60).toString().padLeft(2, '0');
    return Scaffold(
      appBar: AppBar(title: const Logo()),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          const SizedBox(height: 16),
          Center(
            child: Container(
              width: 84,
              height: 84,
              decoration: const BoxDecoration(
                color: tealSoft,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.mail_outline, size: 42, color: teal),
            ),
          ),
          const SizedBox(height: 20),
          const Text(
            'Check your inbox',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          MutedText(
            'We sent a verification link to ${widget.email.isEmpty ? 'your email' : widget.email}. Open it to activate your account, then come back and log in.',
            center: true,
            size: 15,
          ),
          const SizedBox(height: 20),
          Panel(
            color: tealSoft,
            child: Text(
              _secondsLeft > 0
                  ? 'Can’t find it? Check spam, or resend in $mins:$secs.'
                  : 'Can’t find it? Check spam, or resend it now.',
              textAlign: TextAlign.center,
            ),
          ),
          if (_status.isNotEmpty) FormStatus(_status),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: (_busy || _secondsLeft > 0 || widget.email.isEmpty)
                ? null
                : _resend,
            child: Text(_busy ? 'Sending...' : 'Resend email'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
            child: const Text('Back to log in'),
          ),
        ],
      ),
    );
  }
}

/// ask for a reset link, then (with the token from the email link) set a new password
class ResetPasswordPage extends StatefulWidget {
  const ResetPasswordPage({super.key, this.email = ''});
  final String email;

  @override
  State<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends State<ResetPasswordPage> {
  late final _email = TextEditingController(text: widget.email);
  final _token = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  String _sendStatus = '';
  String _saveError = '';
  bool _sending = false;
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_email, _token, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _sendStatus = '';
      _sending = true;
    });
    final res = await Api.instance.sendResetLink(_email.text.trim());
    if (!mounted) return;
    setState(() {
      _sending = false;
      // say the same thing either way so people can't fish for which emails have accounts
      _sendStatus = res.ok || res.status == 404
          ? 'If that email has an account, a reset link is on its way.'
          : (res.message ?? 'Couldn’t send the link. Try again later.');
    });
  }

  /// the email link looks like https://host/reset-password?email=...&token=...
  String _tokenFromInput(String input) {
    final text = input.trim();
    final uri = Uri.tryParse(text);
    return uri?.queryParameters['token'] ?? text;
  }

  Future<void> _save() async {
    setState(() => _saveError = '');
    final pwError = passwordProblem(_password.text);
    if (pwError.isNotEmpty) {
      setState(() => _saveError = pwError);
      return;
    }
    if (_password.text != _confirm.text) {
      setState(() => _saveError = 'Passwords don’t match.');
      return;
    }

    setState(() => _saving = true);
    final store = context.read<Store>();
    final nav = Navigator.of(context);
    final res = await Api.instance.setNewPassword(
      _tokenFromInput(_token.text),
      _password.text,
      _confirm.text,
    );
    if (!mounted) return;

    if (!res.ok) {
      setState(() {
        _saving = false;
        _saveError =
            res.message ?? 'That reset link expired. Send a new one above.';
      });
      return;
    }

    // "save and log in" so try logging in right away
    final email = _email.text.trim();
    final login = email.isEmpty
        ? null
        : await Api.instance.login(email, _password.text);
    if (!mounted) return;
    setState(() => _saving = false);
    final token = login?.data['token'];
    if (token is String) {
      await store.beginSession(token);
    }
    nav.popUntil((r) => r.isFirst);
  }

  @override
  Widget build(BuildContext context) {
    void refresh(String _) => setState(() {});
    final canSave =
        _token.text.isNotEmpty &&
        _password.text.isNotEmpty &&
        _confirm.text.isNotEmpty &&
        !_saving;
    return Scaffold(
      appBar: AppBar(title: const Text('Reset your password')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const MutedText(
            'Enter your email and we’ll send a reset link.',
            size: 15,
          ),
          const SizedBox(height: 14),
          Field(
            label: 'Email',
            controller: _email,
            keyboard: TextInputType.emailAddress,
            onChanged: refresh,
          ),
          FilledButton(
            onPressed: (_sending || _email.text.isEmpty) ? null : _send,
            child: Text(_sending ? 'Sending...' : 'Send reset link'),
          ),
          FormStatus(_sendStatus),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Divider(),
          ),
          const MutedText(
            'Got the email? Paste the link (or just its token) here, then pick a new password.',
            size: 15,
          ),
          const SizedBox(height: 14),
          Field(
            label: 'Reset link or token',
            controller: _token,
            onChanged: refresh,
            keyboard: TextInputType.url,
          ),
          Field(
            label: 'New password',
            controller: _password,
            obscure: true,
            onChanged: refresh,
          ),
          PasswordChecklist(_password.text),
          Field(
            label: 'Confirm new password',
            controller: _confirm,
            obscure: true,
            onChanged: refresh,
          ),
          FormError(_saveError),
          FilledButton(
            onPressed: canSave ? _save : null,
            child: Text(_saving ? 'Saving...' : 'Save and log in'),
          ),
        ],
      ),
    );
  }
}
