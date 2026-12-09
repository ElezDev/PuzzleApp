import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/app_theme.dart';
import '../l10n/app_strings.dart';
import '../providers/app_provider.dart';
import '../services/cloud_sync.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _username = TextEditingController();
  bool _creating = false;
  bool _busy = false;
  String? _error;
  String? _notice;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_username.text.isEmpty) {
      _username.text = context.read<AppProvider>().username;
    }
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _username.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final strings = AppStrings.of(context);
    final provider = context.read<AppProvider>();
    final email = _email.text.trim();
    final password = _password.text;
    final username = _username.text.trim();

    if (!email.contains('@') || !email.contains('.')) {
      setState(() {
        _error = strings.invalidEmail;
        _notice = null;
      });
      return;
    }
    if (password.length < 6) {
      setState(() {
        _error = strings.weakPassword;
        _notice = null;
      });
      return;
    }
    if (_creating && username.isEmpty) {
      setState(() {
        _error = strings.yourName;
        _notice = null;
      });
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });

    try {
      if (_creating) {
        final outcome = await provider.signUp(
          email: email,
          password: password,
          username: username,
        );
        if (!mounted) return;
        if (outcome == AuthOutcome.confirmEmail) {
          setState(() {
            _creating = false;
            _notice = strings.confirmEmail;
          });
          return;
        }
      } else {
        await provider.signIn(email: email, password: password);
      }
      if (mounted) Navigator.of(context).pop();
    } on AuthException catch (error) {
      if (!mounted) return;
      setState(() => _error = strings.authErrorMessage(authErrorCode(error)));
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = strings.authErrorMessage(authErrorCode(error)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text(_creating ? strings.signUp : strings.signIn),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(strings.saveProgressBody, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 20),
              if (_creating) ...[
                TextField(
                  controller: _username,
                  maxLength: 20,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                    labelText: strings.yourName,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: strings.email,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _password,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: strings.password,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onSubmitted: (_) => _busy ? null : _submit(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: AppTheme.error)),
              ],
              if (_notice != null) ...[
                const SizedBox(height: 12),
                Text(_notice!, style: const TextStyle(color: AppTheme.success)),
              ],
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _busy ? null : _submit,
                child: _busy
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(_creating ? strings.signUp : strings.signIn),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _busy
                    ? null
                    : () => setState(() {
                        _creating = !_creating;
                        _error = null;
                        _notice = null;
                      }),
                child: Text(
                  _creating ? strings.alreadyHaveAccount : strings.needAccount,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
