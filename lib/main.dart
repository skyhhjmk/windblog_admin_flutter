import 'components/local_ai_writing_dialog.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:ui';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:mime/mime.dart';
import 'package:archive/archive.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:asciicast_editor/asciicast_editor.dart';
import 'package:diff_match_patch/diff_match_patch.dart' as diff_match_patch;
import 'package:shared_preferences/shared_preferences.dart';

import 'data/admin_api_client.dart';
import 'data/models.dart';
import 'components/visibility_regions_selector.dart';
import 'components/native_clipboard.dart';
import 'components/geekcore_logo.dart';
import 'l10n/app_localizations.dart';
import 'components/web_stub.dart'
    if (dart.library.js_interop) 'components/web_impl.dart'
    as web_helper;
import 'utils/storage_service.dart';
import 'utils/admin_local_pin_store.dart';
import 'utils/app_theme_controller.dart';
import 'utils/instance_vault.dart';
import 'utils/editor_draft_store.dart';
import 'utils/date_time_formatter.dart';
import 'utils/passkey_authentication.dart' show PasskeyException;
import 'services/seeray_analytics_service.dart';
import 'services/link_meta_fetcher.dart';
import 'services/link_clipboard_codec.dart';
import 'services/mcp/mcp_server.dart';

part 'components/admin_ui.dart';
part 'components/admin_step_up.dart';
part 'components/admin_shortcuts.dart';
part 'components/notification_center.dart';
part 'pages/login_page.dart';
part 'pages/local_app_settings_page.dart';
part 'pages/instance_vault_page.dart';
part 'pages/installation_page.dart';
part 'pages/home_page.dart';
part 'pages/overview_page.dart';
part 'pages/posts_page.dart';
part 'pages/post_editor_page.dart';
part 'pages/ai_providers_page.dart';
part 'pages/media_library_page.dart';
part 'components/progressive_image.dart';
part 'components/media_library_picker.dart';

part 'components/media_detail_dialog.dart';
part 'components/markdown_protocol.dart';
part 'components/article_preview_style.dart';
part 'components/article_reference_picker.dart';
part 'components/taxonomy_multi_picker.dart';
part 'components/text_template_components.dart';
part 'components/markdown_plus_editor.dart';
part 'pages/user_management_page.dart';
part 'pages/user_profile_reviews_page.dart';
part 'pages/permission_management_page.dart';
part 'pages/user_wallet_page.dart';
part 'pages/categories_page.dart';
part 'pages/tags_page.dart';

part 'pages/store_items_page.dart';
part 'pages/repost_management_page.dart';
part 'pages/database_management_page.dart';

part 'pages/import_data_page.dart';

part 'pages/audit_logs_page.dart';

part 'pages/comments_page.dart';

part 'pages/queues_page.dart';

part 'pages/system_monitor_page.dart';

part 'pages/system_settings_page.dart';
part 'components/google_adsense_settings_editor.dart';
part 'components/sidebar_layout_settings_editor.dart';

part 'pages/email_center_page.dart';
part 'pages/elasticsearch_settings_page.dart';
part 'pages/elasticsearch_synonyms_page.dart';

part 'pages/add_link_page.dart';

part 'pages/links_page.dart';
part 'components/diff_viewer.dart';

part 'components/config_dynamic_form.dart';

part 'components/html_syntax_editor.dart';
part 'components/grafana_embed.dart';

part 'components/pagination_bar.dart';

part 'pages/storage_classes_page.dart';

part 'pages/storage_sync_panel.dart';

part 'pages/dead_letter_page.dart';

part 'pages/outbox_page.dart';

part 'pages/image_processing_config_page.dart';

part 'pages/edge_monitor_page.dart';

part 'pages/edge_nodes_page.dart';

part 'pages/region_management_page.dart';

part 'pages/amp_settings_page.dart';
part 'pages/seo_tools_page.dart';
part 'pages/internal_link_graph_page.dart';
part 'pages/security_services_page.dart';
part 'pages/honeypot_page.dart';
part 'pages/topics_page.dart';
part 'pages/translations_page.dart';
part 'pages/article_map_page.dart';
part 'pages/cdn_cache_page.dart';
part 'pages/static_html_cache_page.dart';
part 'pages/developer_test_mode_page.dart';
part 'utils/ad_promo_parser.dart';
part 'components/ad_poster_uploader.dart';
part 'components/ad_placement_visualizer.dart';
part 'pages/ads_management_page.dart';
part 'pages/text_templates_page.dart';

String _resolveMimeType(PlatformFile file) {
  final candidate = file.path ?? file.name;
  if (candidate.isEmpty) return 'application/octet-stream';
  return lookupMimeType(candidate) ?? 'application/octet-stream';
}

class SmoothScrollBehavior extends MaterialScrollBehavior {
  const SmoothScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.trackpad,
  };

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    return Scrollbar(
      controller: details.controller,
      thickness: 8.0,
      radius: const Radius.circular(4.0),
      interactive: true,
      child: child,
    );
  }
}

/// Scroll controller that animates mouse-wheel movement instead of applying
/// each wheel tick as an immediate one-line jump.
class SmoothScrollController extends ScrollController {
  SmoothScrollController({
    super.initialScrollOffset,
    super.keepScrollOffset,
    super.debugLabel,
    super.onAttach,
    super.onDetach,
  });

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) {
    return _SmoothScrollPosition(
      physics: physics,
      context: context,
      initialPixels: initialScrollOffset,
      keepScrollOffset: keepScrollOffset,
      oldPosition: oldPosition,
      debugLabel: debugLabel,
    );
  }
}

class _SmoothScrollPosition extends ScrollPositionWithSingleContext {
  _SmoothScrollPosition({
    required super.physics,
    required super.context,
    super.initialPixels,
    super.keepScrollOffset,
    super.oldPosition,
    super.debugLabel,
  });

  static const _wheelAnimationDuration = Duration(milliseconds: 180);
  double? _pendingWheelTarget;
  int _wheelAnimationGeneration = 0;

  void _clearPendingWheelTarget() {
    _pendingWheelTarget = null;
    _wheelAnimationGeneration++;
  }

  @override
  void pointerScroll(double delta) {
    if (delta == 0.0) {
      _clearPendingWheelTarget();
      super.pointerScroll(delta);
      return;
    }

    final baseOffset = _pendingWheelTarget ?? pixels;
    final targetOffset = (baseOffset + delta)
        .clamp(minScrollExtent, maxScrollExtent)
        .toDouble();
    if (targetOffset == pixels) {
      _clearPendingWheelTarget();
      return;
    }

    _pendingWheelTarget = targetOffset;
    final generation = ++_wheelAnimationGeneration;
    super
        .animateTo(
          targetOffset,
          duration: _wheelAnimationDuration,
          curve: Curves.easeOutCubic,
        )
        .whenComplete(() {
          if (generation == _wheelAnimationGeneration) {
            _pendingWheelTarget = null;
          }
        });
  }

  @override
  void applyUserOffset(double delta) {
    _clearPendingWheelTarget();
    super.applyUserOffset(delta);
  }

  @override
  void jumpTo(double value) {
    _clearPendingWheelTarget();
    super.jumpTo(value);
  }

  @override
  Future<void> animateTo(
    double to, {
    required Duration duration,
    required Curve curve,
  }) {
    _clearPendingWheelTarget();
    return super.animateTo(to, duration: duration, curve: curve);
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppThemeController.instance.load();
  await AdminLocalPinStore.instance.load();
  await WindBlogSeeRayAnalytics.initialize();
  runApp(const WindblogAdminApp());
}

class WindblogAdminApp extends StatelessWidget {
  const WindblogAdminApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AppThemeController.instance,
      builder: (context, _) {
        return MaterialApp(
          title: 'WindBlog Admin',
          debugShowCheckedModeBanner: false,
          theme: AdminTheme.light(),
          darkTheme: AdminTheme.dark(),
          themeMode: AppThemeController.instance.themeMode,
          scrollBehavior: const SmoothScrollBehavior(),
          localizationsDelegates: [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en', ''), Locale('zh', '')],
          home: const AdminRootPage(),
        );
      },
    );
  }
}

class AdminRootPage extends StatefulWidget {
  const AdminRootPage({super.key});

  @override
  State<AdminRootPage> createState() => _AdminRootPageState();
}

class _AdminRootPageState extends State<AdminRootPage> {
  final api = AdminApiClient();
  final AdminNotificationController notificationController =
      AdminNotificationController();
  AdminUser? user;
  bool _loading = true;
  bool _showSessionExpiredLogin = false;
  bool _showSessionExpiredNotice = false;
  bool _showInstallationPage = false;
  bool _vaultLocked = false;
  bool _rememberVaultUnlock = false;
  String? _instanceLoginError;
  String? _activeInstanceId;
  bool _connectingInstance = false;
  bool _allowInstanceAutoLogin = false;
  int _authContextGeneration = 0;

  @override
  void initState() {
    super.initState();
    api.onSessionExpired = _handleSessionExpired;
    api.onSessionRecovery = _recoverExpiredInstanceSession;
    api.onStepUpExpired = AdminStepUpAuthorization.clear;
    FlutterMcpServer.instance.init(api);
    FlutterMcpServer.instance.start();
    _loadSession();
  }

  @override
  void dispose() {
    FlutterMcpServer.instance.stop();
    notificationController.dispose();
    super.dispose();
  }

  Future<void> _loadSession() async {
    if (await InstanceVault.exists) {
      await StorageService.clearSession();
      if (await InstanceVault.unlockWithPersistentKey()) {
        if (mounted) {
          setState(() {
            _vaultLocked = false;
            _loading = false;
          });
        }
        await _connectSelectedInstance();
        return;
      }
      if (mounted) {
        setState(() {
          _vaultLocked = true;
          _loading = false;
        });
      }
      return;
    }
    final session = await StorageService.getSession();
    final baseUrl = session['baseUrl'];
    final token = session['token'];

    if (baseUrl != null && baseUrl.isNotEmpty) {
      api.baseUrl = baseUrl;
    }

    if (token != null && token.isNotEmpty) {
      api.token = token;
      VoidCallback? savedSessionExpiredHandler = api.onSessionExpired;
      api.onSessionExpired = null;
      try {
        user = await api.me();
        FlutterMcpServer.instance.updateSession(api: api, user: user);
      } on UnauthorizedException {
        api.token = null;
        FlutterMcpServer.instance.updateSession(api: api, user: null);
        await StorageService.clearSession();
        if (mounted) {
          setState(() {
            _showSessionExpiredNotice = true;
          });
        }
      } catch (e) {
        api.token = null;
        FlutterMcpServer.instance.updateSession(api: api, user: null);
        await StorageService.clearSession();
      } finally {
        api.onSessionExpired = savedSessionExpiredHandler;
      }
    }

    if (mounted) {
      setState(() {
        _loading = false;
      });
    }
  }

  Future<void> _unlockVault(String? masterPassword) async {
    final unlocked = masterPassword == null
        ? (kIsWeb
              ? await InstanceVault.unlockWithPasskey()
              : await InstanceVault.unlockWithSystemAuthentication())
        : await InstanceVault.unlock(masterPassword);
    if (!unlocked) {
      throw StateError(
        masterPassword == null ? '系统认证未完成，请重试或使用主密码' : '主密码错误，或实例凭据已损坏',
      );
    }
    if (_rememberVaultUnlock) {
      await InstanceVault.enablePersistentUnlock();
      _rememberVaultUnlock = false;
    }
    if (mounted) setState(() => _vaultLocked = false);
    await _connectSelectedInstance();
  }

  Future<void> _connectSelectedInstance() async {
    final prefs = await SharedPreferences.getInstance();
    final selectedId = prefs.getString('admin_active_instance_id');
    final instances = InstanceVault.instances;
    AdminInstance? selected;
    for (final instance in instances) {
      if (instance.id == selectedId) selected = instance;
    }
    selected ??= instances.isEmpty ? null : instances.first;
    if (selected != null) {
      _activeInstanceId = selected.id;
      await _connectInstance(selected);
    }
  }

  Future<void> _connectInstance(AdminInstance instance) async {
    final generation = ++_authContextGeneration;
    api.invalidateSessionContext();
    _activeInstanceId = instance.id;
    _allowInstanceAutoLogin = InstanceVault.isUnlocked;
    if (mounted) {
      setState(() {
        _connectingInstance = true;
        _instanceLoginError = null;
      });
    }
    final candidates = <AdminInstance>[
      instance,
      ...InstanceVault.instances.where((saved) => saved.id != instance.id),
    ];
    final failures = <String>[];
    try {
      for (final candidate in candidates) {
        if (generation != _authContextGeneration) return;
        try {
          api.baseUrl = api.normalizeBaseUrl(candidate.baseUrl);
          api.token = null;
          final token = await api.login(
            account: candidate.account,
            password: candidate.password,
          );
          if (generation != _authContextGeneration) return;
          final prefs = await SharedPreferences.getInstance();
          if (generation != _authContextGeneration) return;
          await prefs.setString('admin_active_instance_id', candidate.id);
          await onLogin(
            api.baseUrl,
            token,
            fromSavedInstance: true,
            authGeneration: generation,
          );
          if (generation != _authContextGeneration) return;
          _activeInstanceId = candidate.id;
          _allowInstanceAutoLogin = true;
          _instanceLoginError = null;
          return;
        } catch (error) {
          if (generation != _authContextGeneration) return;
          api.token = null;
          failures.add('${candidate.name}: $error');
        }
      }

      if (generation == _authContextGeneration) {
        _allowInstanceAutoLogin = false;
        api.token = null;
        if (mounted) {
          setState(() {
            _instanceLoginError = failures.length == 1
                ? failures.single
                : '所有已配置实例均登录失败：\n${failures.join('\n')}';
          });
        }
      }
    } finally {
      if (mounted && generation == _authContextGeneration) {
        setState(() => _connectingInstance = false);
      }
    }
  }

  Future<void> _manageInstances() async {
    final selected = await showDialog<AdminInstance>(
      context: context,
      builder: (_) => const InstanceManagerDialog(),
    );
    if (await InstanceVault.exists && InstanceVault.isUnlocked) {
      if (mounted) setState(() => _vaultLocked = false);
    }
    if (selected != null) await _connectInstance(selected);
  }

  Future<void> onLogin(
    String baseUrl,
    String token, {
    bool fromSavedInstance = false,
    int? authGeneration,
  }) async {
    if (authGeneration == null) api.invalidateSessionContext();
    api.baseUrl = baseUrl;
    api.token = token;
    _allowInstanceAutoLogin = fromSavedInstance && InstanceVault.isUnlocked;
    if (!_allowInstanceAutoLogin) _activeInstanceId = null;
    AdminUser authenticatedUser = await api.me();
    if (authGeneration != null && authGeneration != _authContextGeneration) {
      return;
    }
    if (InstanceVault.isUnlocked) {
      await StorageService.clearSession();
    } else {
      await StorageService.saveSession(baseUrl, token);
    }
    FlutterMcpServer.instance.updateSession(api: api, user: authenticatedUser);
    if (mounted) {
      setState(() {
        user = authenticatedUser;
        _showSessionExpiredLogin = false;
        _showSessionExpiredNotice = false;
      });
    }
  }

  void onInstallationRequired(String baseUrl) {
    api.baseUrl = baseUrl;
    if (mounted) {
      setState(() {
        _showInstallationPage = true;
      });
    }
  }

  Future<void> onInstallationCompleted() async {
    if (!mounted) return;
    setState(() {
      _showInstallationPage = false;
      _showSessionExpiredNotice = false;
    });
  }

  void onLogout() async {
    _authContextGeneration++;
    api.invalidateSessionContext();
    _allowInstanceAutoLogin = false;
    _activeInstanceId = null;
    notificationController.clear();
    AdminStepUpAuthorization.clear();
    api.token = null;
    user = null;
    FlutterMcpServer.instance.updateSession(api: api, user: null);
    _showSessionExpiredLogin = false;
    _showSessionExpiredNotice = false;
    await StorageService.clearSession();
    await StorageService.clearWorkspaceTab();
    await EditorDraftStore.clearAll();
    if (mounted) setState(() {});
  }

  Future<bool> _recoverExpiredInstanceSession(String requestBaseUrl) async {
    if (!mounted || !_allowInstanceAutoLogin || !InstanceVault.isUnlocked) {
      return false;
    }

    final generation = _authContextGeneration;
    final activeId = _activeInstanceId;
    AdminInstance? instance;
    for (final saved in InstanceVault.instances) {
      if (saved.id == activeId) {
        instance = saved;
        break;
      }
    }
    if (instance == null) return false;

    final instanceBaseUrl = api.normalizeBaseUrl(instance.baseUrl);
    if (instanceBaseUrl != api.normalizeBaseUrl(requestBaseUrl) ||
        instanceBaseUrl != api.normalizeBaseUrl(api.baseUrl)) {
      return false;
    }

    try {
      final token = await api.login(
        account: instance.account,
        password: instance.password,
        applyToken: false,
      );
      if (!mounted ||
          generation != _authContextGeneration ||
          !_allowInstanceAutoLogin ||
          activeId != _activeInstanceId ||
          instanceBaseUrl != api.normalizeBaseUrl(api.baseUrl)) {
        return false;
      }
      api.token = token;
      return true;
    } catch (_) {
      return false;
    }
  }

  void _handleSessionExpired() {
    if (!mounted || _showSessionExpiredLogin) {
      return;
    }

    api.token = null;
    AdminStepUpAuthorization.clear();
    setState(() {
      _showSessionExpiredLogin = true;
      _showSessionExpiredNotice = true;
    });
    unawaited(StorageService.clearSession());

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return SessionExpiredLoginDialog(
          api: api,
          onLogin: (String baseUrl, String token) async {
            await onLogin(baseUrl, token);
          },
        );
      },
    ).then((_) {
      if (mounted) {
        setState(() {
          _showSessionExpiredLogin = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    Widget content;
    if (_loading || _connectingInstance) {
      content = const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    } else if (_vaultLocked) {
      content = VaultUnlockPage(
        onUnlock: _unlockVault,
        onRememberChanged: (value) => _rememberVaultUnlock = value,
      );
    } else if (_showInstallationPage) {
      content = InstallationPage(
        api: api,
        onCompleted: onInstallationCompleted,
      );
    } else if (api.token == null && !_showSessionExpiredLogin) {
      content = LoginPage(
        api: api,
        onLogin: onLogin,
        onInstallationRequired: onInstallationRequired,
        showSessionExpiredNotice: _showSessionExpiredNotice,
        onManageInstances: _manageInstances,
        instanceLoginError: _instanceLoginError,
      );
    } else {
      content = AdminAuthenticatedWorkspace(
        api: api,
        notificationController: notificationController,
        workspace: HomePage(
          api: api,
          user: user,
          onLogout: onLogout,
          onAuthError: _handleSessionExpired,
          instances: InstanceVault.isUnlocked
              ? InstanceVault.instances
              : const <AdminInstance>[],
          activeInstanceId: _activeInstanceId,
          onSwitchInstance: _connectInstance,
        ),
      );
    }
    return AdminNotificationHost(
      api: api,
      controller: notificationController,
      child: AdminShortcutHost(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.985, end: 1).animate(animation),
              child: child,
            ),
          ),
          child: KeyedSubtree(
            key: ValueKey<String>(
              _loading
                  ? 'bootstrap'
                  : _showInstallationPage
                  ? 'installation'
                  : _vaultLocked
                  ? 'vault-lock'
                  : api.token == null
                  ? 'login'
                  : 'workspace',
            ),
            child: content,
          ),
        ),
      ),
    );
  }
}

class AdminAuthenticatedWorkspace extends StatelessWidget {
  const AdminAuthenticatedWorkspace({
    super.key,
    this.api,
    this.notificationController,
    required this.workspace,
    this.sessionExpiredLogin,
    this.showSessionExpiredLogin = false,
  });

  final Widget workspace;
  final AdminApiClient? api;
  final AdminNotificationController? notificationController;
  final Widget? sessionExpiredLogin;
  final bool showSessionExpiredLogin;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        workspace,
        if (showSessionExpiredLogin && sessionExpiredLogin != null)
          sessionExpiredLogin!,
      ],
    );
  }
}

/// Loading indicator shown while an article is being opened in the post editor.
/// It can be dismissed programmatically or cancelled by the user.
class EditorLoadingDialog extends StatelessWidget {
  const EditorLoadingDialog({super.key, this.onCancel});

  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && onCancel != null) {
          onCancel!();
        }
      },
      child: Center(
        child: Card(
          elevation: 8,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.5),
                ),
                const SizedBox(width: 16),
                Text(t(context, 'opening_editor')),
                if (onCancel != null) ...[
                  const SizedBox(width: 16),
                  TextButton(
                    onPressed: onCancel,
                    child: Text(t(context, 'cancel')),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The single entry point every "open article editor" action goes through so
/// the loading feedback is consistent. Shows an indicator while the article
/// detail and local draft are fetched, with a cancel button, then pushes the editor.
Future<bool> openPostEditor({
  required BuildContext context,
  required AdminApiClient api,
  required int? postId,
  PostDetail? detail,
  EditorDraft? draft,
  void Function()? onAuthError,
  void Function(Object error)? onLoadError,
  bool Function()? shouldCancel,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  bool cancelled = false;
  bool dialogOpen = true;

  void closeDialog() {
    if (dialogOpen) {
      dialogOpen = false;
      navigator.pop();
    }
  }

  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      useRootNavigator: true,
      builder: (_) => EditorLoadingDialog(
        onCancel: () {
          cancelled = true;
          closeDialog();
        },
      ),
    ),
  );

  PostDetail? resolvedDetail = detail;
  EditorDraft? resolvedDraft = draft;
  try {
    if (postId != null && resolvedDetail == null) {
      resolvedDetail = await api.postDetail(postId);
    }
    if (cancelled) {
      closeDialog();
      return false;
    }
    resolvedDraft ??= await EditorDraftStore.load(
      baseUrl: api.normalizeBaseUrl(api.baseUrl),
      postId: postId,
    );
    if (cancelled) {
      closeDialog();
      return false;
    }
  } on UnauthorizedException {
    closeDialog();
    if (!cancelled) {
      onAuthError?.call();
    }
    return false;
  } catch (error) {
    closeDialog();
    if (!cancelled) {
      if (onLoadError != null) {
        onLoadError(error);
      } else if (context.mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(
            content: Text(
              '${t(context, 'open_editor_failed', fallback: '打开文章编辑器失败')}：$error',
            ),
          ),
        );
      }
    }
    return false;
  }

  closeDialog();
  if (cancelled || !context.mounted || (shouldCancel?.call() ?? false)) {
    return false;
  }
  final notifications = AdminNotificationScope.maybeOf(context);
  await navigator.push<void>(
    MaterialPageRoute(
      builder: (_) {
        final editor = PostEditorPage(
          detail: resolvedDetail,
          api: api,
          initialDraft: resolvedDraft,
        );
        if (notifications == null) return editor;
        return AdminNotificationHost(
          api: api,
          controller: notifications,
          child: editor,
        );
      },
    ),
  );
  return true;
}
