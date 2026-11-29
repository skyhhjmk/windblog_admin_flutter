part of 'package:windblog_admin_flutter/main.dart';

/// Shares a short-lived step-up credential across protected admin actions.
/// It is tied to the current bearer token and intentionally remains in memory
/// only; logging out or changing accounts invalidates the cached credential.
class AdminStepUpAuthorization {
  static String? _bearerToken;
  static String? _stepUpToken;
  static DateTime? _expiresAt;

  static void clear() {
    _bearerToken = null;
    _stepUpToken = null;
    _expiresAt = null;
  }

  static Future<String?> obtain(
    BuildContext context,
    AdminApiClient api, {
    required String title,
    bool forcePrompt = false,
  }) async {
    final bearerToken = api.token;
    if (bearerToken == null || bearerToken.isEmpty) return null;
    if (forcePrompt) {
      clear();
    } else {
      final expiresAt = _expiresAt;
      if (_bearerToken == bearerToken &&
          _stepUpToken != null &&
          expiresAt != null &&
          DateTime.now().isBefore(expiresAt)) {
        return _stepUpToken;
      }
    }

    final rawPassword = await showDialog<String>(
      context: context,
      builder: (_) => _AdminStepUpDialog(title: title),
    );
    if (rawPassword == null || rawPassword.isEmpty) return null;

    try {
      final token = await api.issueAdminStepUp(rawPassword);
      _bearerToken = bearerToken;
      _stepUpToken = token;
      // The backend accepts it for five minutes; leave room for request delay.
      _expiresAt = DateTime.now().add(const Duration(minutes: 4, seconds: 30));
      return token;
    } catch (error) {
      if (error is UnauthorizedException) {
        clear();
      }
      if (context.mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(
            content: Text(
              '${t(context, 'step_up_auth_failed', fallback: '高风险操作授权失败')}：$error',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
      return null;
    }
  }

  /// Runs a potentially step-up protected action. If the server rejects an
  /// expired or missing step-up token with [StepUpRequiredException], clears the
  /// cached token, prompts the administrator for their password again, and
  /// retries the action once.
  static Future<({bool completed, T? value})> runWithStepUp<T>(
    BuildContext context,
    AdminApiClient api, {
    required String title,
    required bool proactivelyRequireStepUp,
    required Future<T> Function(String? stepUpToken) action,
  }) async {
    String? stepUpToken;
    if (proactivelyRequireStepUp) {
      stepUpToken = await obtain(context, api, title: title);
      if (stepUpToken == null) {
        return (completed: false, value: null);
      }
    }
    try {
      final result = await action(stepUpToken);
      return (completed: true, value: result);
    } on StepUpRequiredException {
      clear();
      if (!context.mounted) {
        return (completed: false, value: null);
      }
      final renewedToken = await obtain(
        context,
        api,
        title: '$title（授权已过期，请重新输入管理员密码）',
        forcePrompt: true,
      );
      if (renewedToken == null) {
        return (completed: false, value: null);
      }
      final retryResult = await action(renewedToken);
      return (completed: true, value: retryResult);
    }
  }
}

/// Owns the password controller for exactly as long as the dialog's route is
/// mounted. `showDialog` completes when the route starts popping, which is too
/// early to dispose a controller captured by the still-running exit animation.
class _AdminStepUpDialog extends StatefulWidget {
  const _AdminStepUpDialog({required this.title});

  final String title;

  @override
  State<_AdminStepUpDialog> createState() => _AdminStepUpDialogState();
}

class _AdminStepUpDialogState extends State<_AdminStepUpDialog> {
  final TextEditingController _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _submit(BuildContext dialogContext) {
    Navigator.pop(dialogContext, _password.text);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _password,
        obscureText: true,
        autofocus: true,
        decoration: InputDecoration(
          labelText: t(context, 'admin_password', fallback: '管理员密码'),
        ),
        onSubmitted: (_) => _submit(context),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: () => _submit(context),
          child: AdminShortcutText(
            '确认',
            AdminShortcutDefinitions.keyByAction['submit']!,
          ),
        ),
      ],
    );
  }
}
