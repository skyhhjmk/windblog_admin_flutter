part of 'package:windblog_admin_flutter/main.dart';

class PostEditorPage extends StatefulWidget {
  const PostEditorPage({
    super.key,
    PostDetail? detail,
    required this.api,
    this.initialDraft,
  }) : _detail = detail;

  final PostDetail? _detail;
  final AdminApiClient api;

  /// Working copy recovered after Android killed the process mid-edit.
  final EditorDraft? initialDraft;

  PostDetail? get detail => _detail;

  @override
  State<PostEditorPage> createState() => _PostEditorPageState();
}

class _PostEditorPageState extends State<PostEditorPage>
    with TickerProviderStateMixin, WidgetsBindingObserver
    implements PostEditorStateInterface {
  late final TextEditingController slugCtrl;
  late final TextEditingController titleCtrl;
  late final TextEditingController summaryCtrl;
  late final TextEditingController seoTitleCtrl;
  late final TextEditingController seoDescriptionCtrl;
  late final TextEditingController seoKeywordsCtrl;
  String _initialSeo = '';
  String get _seoValues =>
      '${seoTitleCtrl.text}\n${seoDescriptionCtrl.text}\n${seoKeywordsCtrl.text}';
  late TextEditingController contentCtrl;
  late final TextEditingController pointsPriceCtrl;
  late final TextEditingController freeLinesCtrl;
  late final TextEditingController passwordCtrl;
  late final TabController _sidebarTabController;
  final ScrollController _contentScrollController = SmoothScrollController();

  int status = 0;
  int visibility = 0;
  int renderType = 0;
  int editorType = 0;
  int articleMode = 0;
  int aiSummaryStatus = 0;
  Map<String, String> aiSummary = {};
  Map<String, String> _titles = {};
  Map<String, String> _summaries = {};
  Map<String, String> _contents = {};

  late final TextEditingController tutorialDifficultyCtrl;
  late final TextEditingController tutorialMinutesCtrl;
  late final TextEditingController tutorialPrereqsCtrl;
  late final TextEditingController tutorialAudienceCtrl;

  late final TextEditingController resourceVersionCtrl;
  late final TextEditingController resourceFileSizeCtrl;
  late final TextEditingController resourcePlatformsCtrl;
  late final TextEditingController resourceOfficialUrlCtrl;
  late final TextEditingController resourceLicenseCtrl;
  late final TextEditingController resourceChecksumSha256Ctrl;
  List<Map<String, dynamic>> resourceMirrors = [];

  String coverType = 'auto';
  late final TextEditingController coverImageUrlCtrl;
  late final TextEditingController coverVideoUrlCtrl;
  late final TextEditingController coverPosterUrlCtrl;
  int? coverMediaId;
  int? coverPosterMediaId;
  bool _uploadingCover = false;
  double _coverUploadProgress = 0;

  int? categoryId;
  List<int> categoryIds = [];
  List<int> tagIds = [];
  List<String> visibilityRegions = [];
  List<String> contentDeclarations = [];
  String repostPolicyCode = RepostPolicyItem.defaultCode;
  int? _selectedUserId;
  late final TextEditingController authorNameCtrl;
  List<UserListItem> _availableUsers = [];
  List<CategoryItem> _categories = [];
  List<TagItem> _tags = [];
  List<RepostPolicyItem> _repostPolicies = [];
  bool _isLoadingRepostPolicies = false;
  List<RegionRule> _regionRules = [];
  bool _loadingRegionRules = false;
  List<PostRevisionItem> _revisions = [];
  bool _isLoadingRevisions = false;

  bool _isDirty = false;
  bool _isSaving = false;
  bool _isGeneratingPreview = false;
  Timer? _slugDebounce;
  bool _slugFollowsTitle = false;
  bool _suppressSlugListener = false;
  bool _isGeneratingSlug = false;
  late final AnimationController _slugSpinController;
  bool _draftAbandoned = false;
  bool _draftPersistScheduled = false;
  DateTime? _lastDraftPersistAt;
  bool _restoredDraftApplied = false;

  String? _initialSlug;
  String? _initialTitle;
  String? _initialSummary;
  String? _initialContent;
  int? _initialStatus;
  int? _initialVisibility;
  int? _initialRenderType;
  int? _initialEditorType;
  int? _initialArticleMode;
  String? _initialCoverType;
  String? _initialCoverImageUrl;
  String? _initialCoverVideoUrl;
  String? _initialCoverPosterUrl;
  int? _initialAiSummaryStatus;
  int? _initialCategoryId;
  List<int>? _initialCategoryIds;
  List<int>? _initialTagIds;
  List<String>? _initialVisibilityRegions;
  List<String>? _initialContentDeclarations;
  String? _initialRepostPolicyCode;
  String? _initialPointsPrice;
  String? _initialFreeLines;
  int? _initialUserId;
  String? _initialAuthorName;
  Map<String, String> _initialTitles = {};
  Map<String, String> _initialSummaries = {};
  Map<String, String> _initialContents = {};

  PostDetail? _currentDetail;
  PostDetail? _conflictingServerDetail;
  StreamSubscription<Map<String, dynamic>>? _postEventsSubscription;
  bool _isShowingConflictDialog = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    FlutterMcpServer.instance.setActiveEditor(this);
    _contentScrollController.addListener(_onScroll);
    _currentDetail = widget.detail;
    final d = _currentDetail;
    final draft = _matchingDraft(widget.initialDraft);
    slugCtrl = TextEditingController(text: d?.slug ?? '');
    _slugFollowsTitle = d == null || d.slug.trim().isEmpty;
    titleCtrl = TextEditingController(text: d?.zhTitle ?? '');
    summaryCtrl = TextEditingController(text: d?.zhSummary ?? '');
    seoTitleCtrl = TextEditingController(text: d?.seoTitle ?? '');
    seoDescriptionCtrl = TextEditingController(text: d?.seoDescription ?? '');
    seoKeywordsCtrl = TextEditingController(text: d?.seoKeywords ?? '');
    _initialSeo = _seoValues;
    _titles = Map<String, String>.from(d?.title ?? {});
    _summaries = Map<String, String>.from(d?.summary ?? {});
    _contents = Map<String, String>.from(d?.contentMarkdown ?? {});
    _titles['zh-cn'] = d?.zhTitle ?? '';
    _summaries['zh-cn'] = d?.zhSummary ?? '';
    status = d?.status ?? 0;
    visibility = d?.visibility ?? 0;
    renderType = d?.renderType ?? 6;
    editorType = d?.editorType ?? 6;

    // 升级旧版 Markdown 为区块化 Markdown
    if (renderType == 0) {
      renderType = 6;
    }
    if (editorType == 0) {
      editorType = 6;
    }

    if (renderType == 1) {
      contentCtrl = HtmlSyntaxController(text: d?.zhContent ?? '');
    } else {
      contentCtrl = MarkdownSyntaxController(text: d?.zhContent ?? '');
    }
    _contents['zh-cn'] = d?.zhContent ?? '';
    aiSummaryStatus = d?.aiSummaryStatus ?? 0;
    pointsPriceCtrl = TextEditingController(
      text: d?.pointsPrice?.toString() ?? '',
    );
    freeLinesCtrl = TextEditingController(text: d?.freeLines?.toString() ?? '');
    passwordCtrl = TextEditingController();
    _selectedUserId = d?.userId;
    authorNameCtrl = TextEditingController(text: d?.authorName ?? '');
    categoryId = d?.categoryId;
    categoryIds = List<int>.from(
      d?.categoryIds.isNotEmpty == true
          ? d!.categoryIds
          : (d?.categoryId == null ? const <int>[] : <int>[d!.categoryId!]),
    );
    tagIds = d?.tagIds ?? [];
    visibilityRegions = d?.visibilityRegions ?? [];
    contentDeclarations = List<String>.from(d?.contentDeclarations ?? []);
    repostPolicyCode = d?.repostPolicyCode ?? RepostPolicyItem.defaultCode;
    articleMode = d?.articleMode ?? 0;

    final tMeta = d?.tutorialMeta;
    final rMeta = d?.resourceMeta;

    final diffMap = tMeta?['difficulty'];
    String diffVal = '';
    if (diffMap is Map) {
      diffVal =
          diffMap['zh-cn']?.toString() ??
          (diffMap.isNotEmpty ? diffMap.values.first.toString() : '');
    }
    tutorialDifficultyCtrl = TextEditingController(text: diffVal);
    tutorialMinutesCtrl = TextEditingController(
      text: tMeta?['estimatedMinutes']?.toString() ?? '',
    );
    final prereqsMap = tMeta?['prerequisites'];
    List<dynamic>? prereqsList;
    if (prereqsMap is Map) {
      prereqsList =
          (prereqsMap['zh-cn'] as List<dynamic>?) ??
          (prereqsMap.isNotEmpty
              ? prereqsMap.values.first as List<dynamic>?
              : null);
    }
    tutorialPrereqsCtrl = TextEditingController(
      text: prereqsList != null ? prereqsList.join('\n') : '',
    );
    final audMap = tMeta?['targetAudience'];
    String audVal = '';
    if (audMap is Map) {
      audVal =
          audMap['zh-cn']?.toString() ??
          (audMap.isNotEmpty ? audMap.values.first.toString() : '');
    }
    tutorialAudienceCtrl = TextEditingController(text: audVal);

    resourceVersionCtrl = TextEditingController(
      text: rMeta?['version']?.toString() ?? '',
    );
    resourceFileSizeCtrl = TextEditingController(
      text: rMeta?['fileSize']?.toString() ?? '',
    );
    final platList = rMeta?['platforms'] as List<dynamic>?;
    resourcePlatformsCtrl = TextEditingController(
      text: platList != null ? platList.join(', ') : '',
    );
    resourceOfficialUrlCtrl = TextEditingController(
      text: rMeta?['officialUrl']?.toString() ?? '',
    );
    resourceLicenseCtrl = TextEditingController(
      text: rMeta?['license']?.toString() ?? '',
    );
    resourceChecksumSha256Ctrl = TextEditingController(
      text: rMeta?['checksumSha256']?.toString() ?? '',
    );
    final mirrs = rMeta?['mirrors'] as List<dynamic>?;
    resourceMirrors = mirrs != null
        ? mirrs.map((e) => Map<String, dynamic>.from(e as Map)).toList()
        : [];

    final cMeta = d?.coverMeta;
    final rawCoverType = cMeta?['type']?.toString().toLowerCase() ?? 'auto';
    coverType = (rawCoverType == 'image' || rawCoverType == 'video')
        ? rawCoverType
        : 'auto';
    coverImageUrlCtrl = TextEditingController(
      text: cMeta?['imageUrl']?.toString() ?? '',
    )..addListener(_markDirty);
    coverVideoUrlCtrl = TextEditingController(
      text: cMeta?['videoUrl']?.toString() ?? '',
    )..addListener(_markDirty);
    coverPosterUrlCtrl = TextEditingController(
      text: cMeta?['posterUrl']?.toString() ?? '',
    )..addListener(_markDirty);
    coverMediaId = toInt(cMeta?['mediaId']);
    coverPosterMediaId = toInt(cMeta?['posterMediaId']);

    _captureBaseline();

    if (draft != null) {
      _applyDraft(draft);
      _restoredDraftApplied = true;
    }

    _sidebarTabController = TabController(length: 3, vsync: this);
    _slugSpinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );

    _loadCategoriesAndTags();
    _loadRepostPolicies();
    _loadUsers();
    _loadRegionRules();
    if (_currentDetail != null) {
      _loadRevisions();
      _subscribePostEvents(_currentDetail!.id);
    }

    titleCtrl.addListener(_onTitleChanged);
    slugCtrl.addListener(_onSlugChanged);
    summaryCtrl.addListener(_markDirty);
    seoTitleCtrl.addListener(_markDirty);
    seoDescriptionCtrl.addListener(_markDirty);
    seoKeywordsCtrl.addListener(_markDirty);
    contentCtrl.addListener(_markDirty);
    pointsPriceCtrl.addListener(_markDirty);
    freeLinesCtrl.addListener(_markDirty);
    passwordCtrl.addListener(_markDirty);
    authorNameCtrl.addListener(_markDirty);
    tutorialDifficultyCtrl.addListener(_markDirty);
    tutorialMinutesCtrl.addListener(_markDirty);
    tutorialPrereqsCtrl.addListener(_markDirty);
    tutorialAudienceCtrl.addListener(_markDirty);
    resourceVersionCtrl.addListener(_markDirty);
    resourceFileSizeCtrl.addListener(_markDirty);
    resourcePlatformsCtrl.addListener(_markDirty);
    resourceOfficialUrlCtrl.addListener(_markDirty);
    resourceLicenseCtrl.addListener(_markDirty);
    resourceChecksumSha256Ctrl.addListener(_markDirty);

    if (_restoredDraftApplied) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        AdminFeedback.showTransient(
          context,
          message: t(context, 'draft_restored'),
          actionLabel: t(context, 'discard_restore'),
          onAction: _discardRestoredDraft,
        );
      });
    }
  }

  Future<void> _openLocalAiWriting() async {
    final original = contentCtrl.text;
    final originalSummary = summaryCtrl.text;
    final result = await showDialog<LocalAiWritingResult>(
      context: context,
      barrierDismissible: false,
      builder: (_) => LocalAiWritingDialog(
        title: titleCtrl.text,
        content: original,
        html: renderType == 1,
        api: widget.api,
      ),
    );
    if (!mounted || result == null) return;
    if ((result.target == '摘要' && summaryCtrl.text != originalSummary) ||
        (result.target != '摘要' && contentCtrl.text != original)) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('文章内容已变化，请重新生成后采用。')));
      return;
    }
    if (result.target == '摘要') {
      summaryCtrl.text = result.text;
    } else {
      contentCtrl.text = result.target == '续写'
          ? '$original\n\n${result.text}'
          : result.text;
    }
    _markDirty();
  }

  void _onScroll() {
    // No longer hiding title on scroll
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      if (!_draftAbandoned) unawaited(_persistDraftNow());
    }
  }

  void _onTitleChanged() {
    if (_slugFollowsTitle) {
      _scheduleSlugGeneration();
    }
    _markDirty();
  }

  void _onSlugChanged() {
    if (_suppressSlugListener) return;
    // Once the slug is edited by hand it stops following the title.
    _slugFollowsTitle = false;
    _markDirty();
  }

  void _setSlugText(String value) {
    if (slugCtrl.text == value) return;
    _suppressSlugListener = true;
    slugCtrl.text = value;
    _suppressSlugListener = false;
  }

  void _scheduleSlugGeneration() {
    _slugDebounce?.cancel();
    _slugDebounce = Timer(const Duration(milliseconds: 350), () {
      unawaited(_generateSlugFromTitle());
    });
  }

  /// Generates a URL-safe slug from the current title. Pure ASCII titles are
  /// handled locally; non-Latin titles are transliterated by the server
  /// (CJK -> pinyin) through the same helper used when a post is saved.
  ///
  /// [manual] is true when the user pressed the regenerate button; only then
  /// do we surface validation and network errors as a notification.
  Future<void> _generateSlugFromTitle({bool manual = false}) async {
    final title = titleCtrl.text.trim();
    if (title.isEmpty) {
      if (_slugFollowsTitle) _setSlugText('');
      if (manual && mounted) {
        _showSlugFeedback('请先填写文章标题');
      }
      return;
    }
    if (_isAsciiOnly(title)) {
      final slug = _asciiSlug(title);
      if (_slugFollowsTitle && slugCtrl.text != slug) {
        _setSlugText(slug);
        _markDirty();
      }
      if (manual && mounted && slug.isEmpty) {
        _showSlugFeedback('标题中没有可用于 slug 的字符，请手动填写');
      }
      return;
    }
    try {
      final slug = await widget.api.previewPostSlug(title);
      if (!mounted) return;
      if (slug.isEmpty) {
        if (manual) {
          _showSlugFeedback('无法根据标题生成 slug，请手动填写');
        }
        return;
      }
      if (!_slugFollowsTitle || titleCtrl.text.trim() != title) {
        return;
      }
      _setSlugText(slug);
      _markDirty();
    } catch (error) {
      if (manual && mounted) {
        _showSlugFeedback('生成 slug 失败: $error');
      }
    }
  }

  void _showSlugFeedback(String message) {
    AdminFeedback.showSnackBar(context, SnackBar(content: Text(message)));
  }

  String _asciiSlug(String title) {
    var slug = title
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    if (slug.length > 160) {
      slug = slug.substring(0, 160).replaceAll(RegExp(r'-+$'), '');
    }
    return slug;
  }

  bool _isAsciiOnly(String value) =>
      value.codeUnits.every((unit) => unit < 128);

  void _regenerateSlugFromTitle() {
    if (_isGeneratingSlug) return;
    final wasFollowing = _slugFollowsTitle;
    setState(() => _isGeneratingSlug = true);
    _slugSpinController.repeat();
    _slugFollowsTitle = true;
    unawaited(
      _generateSlugFromTitle(manual: true).whenComplete(() {
        if (!mounted) return;
        _slugSpinController
          ..stop()
          ..value = 0;
        setState(() => _isGeneratingSlug = false);
        // The button is a one-shot action for saved posts; only brand-new
        // posts keep following the title automatically.
        if (_currentDetail != null && !wasFollowing) {
          _slugFollowsTitle = false;
        }
      }),
    );
  }

  void _markDirty() {
    final isDirty = _checkIfDirty();
    if (_isDirty != isDirty) {
      setState(() {
        _isDirty = isDirty;
      });
    }
    _scheduleDraftSave();
  }

  /// Matches [candidate] against the article currently being edited.
  EditorDraft? _matchingDraft(EditorDraft? candidate) {
    if (candidate == null || candidate.isExpired) return null;
    if (!candidate.matches(
      baseUrl: widget.api.normalizeBaseUrl(widget.api.baseUrl),
      postId: widget.detail?.id,
    )) {
      return null;
    }
    return candidate;
  }

  void _applyDraft(EditorDraft draft) {
    _setSlugText(draft.slug);
    _slugFollowsTitle = false;
    titleCtrl.text = draft.title;
    summaryCtrl.text = draft.summary;
    seoTitleCtrl.text = draft.seoTitle;
    seoDescriptionCtrl.text = draft.seoDescription;
    seoKeywordsCtrl.text = draft.seoKeywords;
    pointsPriceCtrl.text = draft.pointsPrice;
    freeLinesCtrl.text = draft.freeLines;
    status = draft.status;
    visibility = draft.visibility;
    aiSummaryStatus = draft.aiSummaryStatus;
    categoryId = draft.categoryId;
    categoryIds = List<int>.from(draft.categoryIds);
    tagIds = List<int>.from(draft.tagIds);
    visibilityRegions = List<String>.from(draft.visibilityRegions);
    contentDeclarations = List<String>.from(draft.contentDeclarations);
    repostPolicyCode = draft.repostPolicyCode.isEmpty
        ? RepostPolicyItem.defaultCode
        : draft.repostPolicyCode;
    _titles = Map<String, String>.from(draft.titles);
    _summaries = Map<String, String>.from(draft.summaries);
    _contents = Map<String, String>.from(draft.contents);
    _titles['zh-cn'] = draft.title;
    _summaries['zh-cn'] = draft.summary;
    _contents['zh-cn'] = draft.content;
    _replaceContentControllerIfNeeded(draft.renderType, draft.content);
    editorType = draft.editorType;
    if (draft.coverMeta != null) {
      _applyCoverMetaMap(draft.coverMeta);
    }
    _isDirty = _checkIfDirty();
  }

  void _applyCoverMetaMap(Map<String, dynamic>? cMeta) {
    final rawType = cMeta?['type']?.toString().toLowerCase() ?? 'auto';
    coverType = (rawType == 'image' || rawType == 'video') ? rawType : 'auto';
    coverImageUrlCtrl.text = cMeta?['imageUrl']?.toString() ?? '';
    coverVideoUrlCtrl.text = cMeta?['videoUrl']?.toString() ?? '';
    coverPosterUrlCtrl.text = cMeta?['posterUrl']?.toString() ?? '';
    coverMediaId = toInt(cMeta?['mediaId']);
    coverPosterMediaId = toInt(cMeta?['posterMediaId']);
  }

  Map<String, dynamic> _buildCoverMetaPayload() {
    if (coverType == 'image') {
      final url = coverImageUrlCtrl.text.trim();
      return <String, dynamic>{
        'type': 'image',
        'imageUrl': url,
        'mediaId': ?coverMediaId,
      };
    }
    if (coverType == 'video') {
      final videoUrl = coverVideoUrlCtrl.text.trim();
      final posterUrl = coverPosterUrlCtrl.text.trim();
      return <String, dynamic>{
        'type': 'video',
        'videoUrl': videoUrl,
        if (posterUrl.isNotEmpty) 'posterUrl': posterUrl,
        'mediaId': ?coverMediaId,
        'posterMediaId': ?coverPosterMediaId,
      };
    }
    return const <String, dynamic>{'type': 'auto'};
  }

  void _replaceContentControllerIfNeeded(int targetRenderType, String text) {
    if (targetRenderType == renderType) {
      contentCtrl.text = text;
      return;
    }
    renderType = targetRenderType;
    final previous = contentCtrl;
    contentCtrl = renderType == 1
        ? HtmlSyntaxController(text: text)
        : MarkdownSyntaxController(text: text);
    previous.dispose();
  }

  EditorDraft _buildDraft() {
    final title = titleCtrl.text;
    final summary = summaryCtrl.text;
    final content = contentCtrl is MarkdownSyntaxController
        ? (contentCtrl as MarkdownSyntaxController)
              .resolveTextWithPendingReplacements()
        : contentCtrl.text;
    return EditorDraft(
      baseUrl: widget.api.normalizeBaseUrl(widget.api.baseUrl),
      postId: _currentDetail?.id,
      savedAt: DateTime.now(),
      slug: slugCtrl.text,
      title: title,
      summary: summary,
      content: content,
      seoTitle: seoTitleCtrl.text,
      seoDescription: seoDescriptionCtrl.text,
      seoKeywords: seoKeywordsCtrl.text,
      status: status,
      visibility: visibility,
      renderType: renderType,
      editorType: editorType,
      aiSummaryStatus: aiSummaryStatus,
      categoryId: categoryId,
      categoryIds: List<int>.from(categoryIds),
      tagIds: List<int>.from(tagIds),
      visibilityRegions: List<String>.from(visibilityRegions),
      contentDeclarations: List<String>.from(contentDeclarations),
      repostPolicyCode: repostPolicyCode,
      pointsPrice: pointsPriceCtrl.text,
      freeLines: freeLinesCtrl.text,
      titles: Map<String, String>.from(_titles)..['zh-cn'] = title,
      summaries: Map<String, String>.from(_summaries)..['zh-cn'] = summary,
      contents: Map<String, String>.from(_contents)..['zh-cn'] = content,
      coverMeta: _buildCoverMetaPayload(),
    );
  }

  /// Persists a burst of edits at most once every two seconds. This is
  /// deliberately timer-free: a pending [Timer] would outlive the widget in
  /// widget tests, and lifecycle hooks cover the final trailing edit.
  void _scheduleDraftSave() {
    if (_draftAbandoned || _isSaving || _draftPersistScheduled) return;
    final last = _lastDraftPersistAt;
    if (last != null &&
        DateTime.now().difference(last) < const Duration(seconds: 2)) {
      return;
    }
    _draftPersistScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _draftPersistScheduled = false;
      if (!mounted || _draftAbandoned) return;
      unawaited(_persistDraftNow());
    });
  }

  Future<void> _persistDraftNow() async {
    if (_draftAbandoned) return;
    final baseUrl = widget.api.normalizeBaseUrl(widget.api.baseUrl);
    final postId = _currentDetail?.id;
    if (!_checkIfDirty()) {
      await EditorDraftStore.clear(baseUrl: baseUrl, postId: postId);
      return;
    }
    _lastDraftPersistAt = DateTime.now();
    await EditorDraftStore.save(_buildDraft());
  }

  void _clearStoredDraft() {
    _lastDraftPersistAt = DateTime.now();
    unawaited(
      EditorDraftStore.clear(
        baseUrl: widget.api.normalizeBaseUrl(widget.api.baseUrl),
        postId: _currentDetail?.id,
      ),
    );
  }

  void _abandonDraft() {
    _draftAbandoned = true;
    _clearStoredDraft();
  }

  void _discardRestoredDraft() {
    _clearStoredDraft();
    final baselineRenderType = _initialRenderType ?? renderType;
    final baselineContent = _initialContent ?? '';
    setState(() {
      _setSlugText(_initialSlug ?? '');
      _slugFollowsTitle =
          _currentDetail == null && (_initialSlug ?? '').isEmpty;
      titleCtrl.text = _initialTitle ?? '';
      summaryCtrl.text = _initialSummary ?? '';
      final seoLines = _initialSeo.split('\n');
      seoTitleCtrl.text = seoLines.isNotEmpty ? seoLines[0] : '';
      seoDescriptionCtrl.text = seoLines.length > 1 ? seoLines[1] : '';
      seoKeywordsCtrl.text = seoLines.length > 2 ? seoLines[2] : '';
      if (baselineRenderType != renderType) {
        _replaceContentControllerIfNeeded(baselineRenderType, baselineContent);
      } else {
        contentCtrl.text = baselineContent;
      }
      status = _initialStatus ?? status;
      visibility = _initialVisibility ?? visibility;
      editorType = _initialEditorType ?? editorType;
      aiSummaryStatus = _initialAiSummaryStatus ?? aiSummaryStatus;
      categoryId = _initialCategoryId;
      categoryIds = List<int>.from(_initialCategoryIds ?? const <int>[]);
      tagIds = List<int>.from(_initialTagIds ?? const <int>[]);
      visibilityRegions = List<String>.from(
        _initialVisibilityRegions ?? const <String>[],
      );
      contentDeclarations = List<String>.from(
        _initialContentDeclarations ?? const <String>[],
      );
      repostPolicyCode =
          _initialRepostPolicyCode ?? RepostPolicyItem.defaultCode;
      pointsPriceCtrl.text = _initialPointsPrice ?? '';
      freeLinesCtrl.text = _initialFreeLines ?? '';
      _titles = Map<String, String>.from(_initialTitles);
      _summaries = Map<String, String>.from(_initialSummaries);
      _contents = Map<String, String>.from(_initialContents);
      coverType = _initialCoverType ?? 'auto';
      coverImageUrlCtrl.text = _initialCoverImageUrl ?? '';
      coverVideoUrlCtrl.text = _initialCoverVideoUrl ?? '';
      coverPosterUrlCtrl.text = _initialCoverPosterUrl ?? '';
      _isDirty = _checkIfDirty();
    });
  }

  void _persistDraftBeforeDispose() {
    if (_draftAbandoned) return;
    final baseUrl = widget.api.normalizeBaseUrl(widget.api.baseUrl);
    final postId = _currentDetail?.id;
    if (_checkIfDirty()) {
      unawaited(EditorDraftStore.save(_buildDraft()));
    } else {
      unawaited(EditorDraftStore.clear(baseUrl: baseUrl, postId: postId));
    }
  }

  void _captureBaseline() {
    _initialSlug = slugCtrl.text.trim();
    _initialTitle = titleCtrl.text.trim();
    _initialSeo = _seoValues;
    _initialSummary = summaryCtrl.text.trim();
    _initialContent = contentCtrl.text.trim();
    _initialStatus = status;
    _initialVisibility = visibility;
    _initialRenderType = renderType;
    _initialEditorType = editorType;
    _initialArticleMode = articleMode;
    _initialCoverType = coverType;
    _initialCoverImageUrl = coverImageUrlCtrl.text.trim();
    _initialCoverVideoUrl = coverVideoUrlCtrl.text.trim();
    _initialCoverPosterUrl = coverPosterUrlCtrl.text.trim();
    _initialAiSummaryStatus = aiSummaryStatus;
    _initialCategoryId = categoryId;
    _initialCategoryIds = List<int>.from(categoryIds);
    _initialTagIds = List<int>.from(tagIds);
    _initialVisibilityRegions = List<String>.from(visibilityRegions);
    _initialContentDeclarations = List<String>.from(contentDeclarations);
    _initialRepostPolicyCode = repostPolicyCode;
    _initialPointsPrice = pointsPriceCtrl.text.trim();
    _initialFreeLines = freeLinesCtrl.text.trim();
    _initialUserId = _selectedUserId;
    _initialAuthorName = authorNameCtrl.text.trim();
    _initialTitles = Map<String, String>.from(_titles)
      ..['zh-cn'] = _initialTitle!;
    _initialSummaries = Map<String, String>.from(_summaries)
      ..['zh-cn'] = _initialSummary!;
    _initialContents = Map<String, String>.from(_contents)
      ..['zh-cn'] = _initialContent!;
  }

  bool _checkIfDirty() {
    final currentSlug = slugCtrl.text.trim();
    final currentTitle = titleCtrl.text.trim();
    final currentSummary = summaryCtrl.text.trim();
    final currentContent = contentCtrl.text.trim();
    final currentTitles = Map<String, String>.from(_titles)
      ..['zh-cn'] = currentTitle;
    final currentSummaries = Map<String, String>.from(_summaries)
      ..['zh-cn'] = currentSummary;
    final currentContents = Map<String, String>.from(_contents)
      ..['zh-cn'] = currentContent;

    return _seoValues != _initialSeo ||
        currentSlug != _initialSlug ||
        currentTitle != _initialTitle ||
        currentSummary != _initialSummary ||
        currentContent != _initialContent ||
        _selectedUserId != _initialUserId ||
        authorNameCtrl.text.trim() != _initialAuthorName ||
        status != _initialStatus ||
        visibility != _initialVisibility ||
        passwordCtrl.text.trim().isNotEmpty ||
        pointsPriceCtrl.text.trim() != _initialPointsPrice ||
        freeLinesCtrl.text.trim() != _initialFreeLines ||
        renderType != _initialRenderType ||
        editorType != _initialEditorType ||
        articleMode != _initialArticleMode ||
        coverType != _initialCoverType ||
        coverImageUrlCtrl.text.trim() != _initialCoverImageUrl ||
        coverVideoUrlCtrl.text.trim() != _initialCoverVideoUrl ||
        coverPosterUrlCtrl.text.trim() != _initialCoverPosterUrl ||
        aiSummaryStatus != _initialAiSummaryStatus ||
        categoryId != _initialCategoryId ||
        !_listEquals(categoryIds, _initialCategoryIds) ||
        !_listEquals(tagIds, _initialTagIds) ||
        !_listEqualsString(visibilityRegions, _initialVisibilityRegions) ||
        !_listEqualsString(contentDeclarations, _initialContentDeclarations) ||
        repostPolicyCode != _initialRepostPolicyCode ||
        !mapEquals(currentTitles, _initialTitles) ||
        !mapEquals(currentSummaries, _initialSummaries) ||
        !mapEquals(currentContents, _initialContents);
  }

  bool _listEqualsString(List<String>? a, List<String>? b) {
    if (a == null && b == null) return true;
    if (a == null || b == null) return false;
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  bool _listEquals(List<int>? a, List<int>? b) {
    if (a == null && b == null) return true;
    if (a == null || b == null) return false;
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  Future<void> _loadRevisions() async {
    if (_currentDetail == null) return;
    setState(() => _isLoadingRevisions = true);
    try {
      final revisions = await widget.api.listPostRevisions(_currentDetail!.id);
      if (mounted) {
        setState(() {
          _revisions = revisions;
          _isLoadingRevisions = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingRevisions = false);
        if (mounted) {
          AdminFeedback.showSnackBar(
            context,
            SnackBar(
              content: Text('${t(context, 'load_revisions_failed')}: $e'),
            ),
          );
        }
      }
    }
  }

  Future<void> _loadUsers() async {
    try {
      final res = await widget.api.listUsers(pageSize: 100);
      if (mounted) {
        setState(() {
          _availableUsers = res.items;
        });
      }
    } catch (_) {}
  }

  Future<void> _loadRegionRules() async {
    setState(() => _loadingRegionRules = true);
    try {
      final rules = await widget.api.listRegionRules();
      if (mounted) {
        setState(() {
          _regionRules = rules;
          _loadingRegionRules = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _loadingRegionRules = false);
      }
    }
  }

  Future<void> _loadCategoriesAndTags() async {
    try {
      final cats = await widget.api.listCategories();
      final tags = await widget.api.listTags();
      if (mounted) {
        setState(() {
          final uniqueCatsMap = <int, CategoryItem>{};
          for (final cat in cats) {
            uniqueCatsMap[cat.id] = cat;
          }
          _categories = uniqueCatsMap.values.toList();
          _tags = tags;
        });
      }
    } catch (e) {
      if (!mounted) return;
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('${t(context, 'load_failed')}: $e')),
        );
      }
    }
  }

  Future<void> _loadRepostPolicies() async {
    _isLoadingRepostPolicies = true;
    try {
      final policies = await widget.api.listRepostPolicies();
      if (!mounted) return;
      setState(() {
        _repostPolicies = policies;
        _isLoadingRepostPolicies = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _repostPolicies = [_fallbackRepostPolicy()];
        _isLoadingRepostPolicies = false;
      });
      AdminFeedback.showSnackBar(
        context,
        SnackBar(
          content: Text('${t(context, 'repost_policy_load_failed')}: $e'),
        ),
      );
    }
  }

  RepostPolicyItem _fallbackRepostPolicy() {
    return const RepostPolicyItem(
      code: RepostPolicyItem.defaultCode,
      name: '转载需申请授权',
      nameEn: 'Repost requires authorization',
      requiresApplication: true,
      summary: '转载需先申请授权，并保留授权码、原文地址和文中 go/affiliate 链接。',
      summaryEn:
          'Request authorization before reposting and retain the authorization code, original URL, and go/affiliate links.',
      conditions: ['转载前需要申请授权', '转载页需保留授权码、原文地址和文中 go/affiliate 链接'],
      conditionsEn: [
        'Authorization is required before reposting',
        'Keep the authorization code, original URL, and go/affiliate links on the reposted page',
      ],
    );
  }

  List<RepostPolicyItem> _policyOptions() {
    final options = List<RepostPolicyItem>.from(_repostPolicies);
    if (options.isEmpty) {
      options.add(_fallbackRepostPolicy());
    }
    if (!options.any((policy) => policy.code == repostPolicyCode)) {
      options.add(
        RepostPolicyItem(
          code: repostPolicyCode,
          name: repostPolicyCode,
          nameEn: repostPolicyCode,
          requiresApplication: true,
          summary: t(context, 'repost_policy_unknown'),
          summaryEn: t(context, 'repost_policy_unknown'),
          conditions: const [],
          conditionsEn: const [],
        ),
      );
    }
    return options;
  }

  String _policyName(RepostPolicyItem policy) {
    return Localizations.localeOf(context).languageCode == 'en'
        ? policy.nameEn
        : policy.name;
  }

  String _policySummary(RepostPolicyItem policy) {
    return Localizations.localeOf(context).languageCode == 'en'
        ? policy.summaryEn
        : policy.summary;
  }

  List<String> _policyConditions(RepostPolicyItem policy) {
    return Localizations.localeOf(context).languageCode == 'en'
        ? policy.conditionsEn
        : policy.conditions;
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _unsubscribePostEvents();
    _slugDebounce?.cancel();
    _persistDraftBeforeDispose();
    FlutterMcpServer.instance.clearActiveEditor(this);
    _contentScrollController.removeListener(_onScroll);
    _contentScrollController.dispose();
    slugCtrl.dispose();
    titleCtrl.dispose();
    authorNameCtrl.dispose();
    summaryCtrl.dispose();
    seoTitleCtrl.dispose();
    seoDescriptionCtrl.dispose();
    seoKeywordsCtrl.dispose();
    contentCtrl.dispose();
    passwordCtrl.dispose();
    pointsPriceCtrl.dispose();
    freeLinesCtrl.dispose();
    tutorialDifficultyCtrl.dispose();
    tutorialMinutesCtrl.dispose();
    tutorialPrereqsCtrl.dispose();
    tutorialAudienceCtrl.dispose();
    resourceVersionCtrl.dispose();
    resourceFileSizeCtrl.dispose();
    resourcePlatformsCtrl.dispose();
    resourceOfficialUrlCtrl.dispose();
    resourceLicenseCtrl.dispose();
    resourceChecksumSha256Ctrl.dispose();
    coverImageUrlCtrl.dispose();
    coverVideoUrlCtrl.dispose();
    coverPosterUrlCtrl.dispose();
    _sidebarTabController.dispose();
    _slugSpinController.dispose();
    super.dispose();
  }

  @override
  int? get currentPostId => _currentDetail?.id;

  @override
  Map<String, dynamic> getEditorData() {
    _titles['zh-cn'] = titleCtrl.text.trim();
    _summaries['zh-cn'] = summaryCtrl.text.trim();
    _contents['zh-cn'] = contentCtrl.text.trim();
    return {
      'postId': _currentDetail?.id,
      'slug': slugCtrl.text.trim(),
      'titles': Map<String, String>.from(_titles),
      'summaries': Map<String, String>.from(_summaries),
      'contents': Map<String, String>.from(_contents),
      'currentTitle': titleCtrl.text.trim(),
      'currentSummary': summaryCtrl.text.trim(),
      'currentContent': contentCtrl.text.trim(),
      'isDirty': _checkIfDirty(),
    };
  }

  @override
  void applyTranslation({
    required String targetLanguage,
    required String title,
    String? summary,
    required String contentMarkdown,
  }) {
    if (!mounted) return;
    final lang = targetLanguage.trim().toLowerCase();
    setState(() {
      _titles[lang] = title;
      if (summary != null) {
        _summaries[lang] = summary;
      }
      _contents[lang] = contentMarkdown;
      _isDirty = true;
    });
    AdminFeedback.showSnackBar(
      context,
      SnackBar(content: Text('AI 已通过 MCP 注入 [$targetLanguage] 译本')),
    );
  }

  Future<bool> _onWillPop() async {
    if (_isSaving) return false;
    final isDirty = _checkIfDirty();
    if (!isDirty) return true;

    final navigator = Navigator.of(context);
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t(context, 'unsaved_changes')),
        content: Text(t(context, 'unsaved_changes_desc')),
        actions: [
          TextButton(
            onPressed: () => navigator.pop(false),
            child: Text(t(context, 'cancel')),
          ),
          TextButton(
            onPressed: () {
              _abandonDraft();
              navigator.pop(true);
            },
            child: Text(t(context, 'dont_save')),
          ),
          FilledButton(
            onPressed: () async {
              final success = await _save();
              if (success) {
                navigator.pop(true);
              }
            },
            child: Text(t(context, 'save')),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  Future<void> _openArticleMap() async {
    final id = _currentDetail?.id;
    if (id == null || !mounted) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ArticleMapPage(api: widget.api, onAuthError: () {}, postId: id),
      ),
    );
  }

  Future<void> _openTranslationManager() async {
    final detail = _currentDetail;
    if (detail == null) return;

    _titles['zh-cn'] = titleCtrl.text.trim();
    _summaries['zh-cn'] = summaryCtrl.text.trim();
    _contents['zh-cn'] = contentCtrl.text.trim();

    final result = await showDialog<Map<String, String>>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => _PostTranslationDialog(
        api: widget.api,
        postId: detail.id,
        currentSlug: slugCtrl.text.trim(),
        titles: Map<String, String>.from(_titles),
        summaries: Map<String, String>.from(_summaries),
        contents: Map<String, String>.from(_contents),
      ),
    );
    if (result == null || !mounted) return;

    final language = result['targetLanguage'];
    if (language == null || language.isEmpty) return;
    setState(() {
      _titles[language] = result['title'] ?? '';
      _summaries[language] = result['summary'] ?? '';
      _contents[language] = result['contentMarkdown'] ?? '';
      final translatedSlug = result['slug'];
      if (translatedSlug != null && translatedSlug.isNotEmpty) {
        _setSlugText(translatedSlug);
        _slugFollowsTitle = false;
      }
      _isDirty = _checkIfDirty();
    });
    _scheduleDraftSave();
  }

  Future<PostPreviewLink> _requestPreviewLink({int ttlMinutes = 60}) async {
    final previewTitles = Map<String, String>.from(_titles);
    previewTitles['zh-cn'] = titleCtrl.text.trim();
    final previewSummaries = Map<String, String>.from(_summaries);
    previewSummaries['zh-cn'] = summaryCtrl.text.trim();
    final previewContents = Map<String, String>.from(_contents);
    previewContents['zh-cn'] = contentCtrl.text.trim();

    return widget.api.createPostPreviewLink(
      postId: _currentDetail?.id,
      slug: slugCtrl.text.trim(),
      title: previewTitles,
      summary: previewSummaries,
      aiSummary: Map<String, String>.from(_currentDetail?.aiSummary ?? {}),
      contentMarkdown: previewContents,
      visibility: visibility,
      seoTitle: seoTitleCtrl.text.trim(),
      seoDescription: seoDescriptionCtrl.text.trim(),
      seoKeywords: seoKeywordsCtrl.text.trim(),
      renderType: renderType,
      aiSummaryStatus: aiSummaryStatus,
      pointsPrice: int.tryParse(pointsPriceCtrl.text.trim()),
      categoryId: categoryId,
      categoryIds: categoryIds,
      tagIds: tagIds,
      contentDeclarations: contentDeclarations,
      repostPolicyCode: repostPolicyCode,
      articleMode: articleMode,
      tutorialMeta: articleMode == 1
          ? {
              if (tutorialDifficultyCtrl.text.trim().isNotEmpty)
                'difficulty': {'zh-cn': tutorialDifficultyCtrl.text.trim()},
              if (int.tryParse(tutorialMinutesCtrl.text.trim()) != null)
                'estimatedMinutes': int.parse(tutorialMinutesCtrl.text.trim()),
              if (tutorialPrereqsCtrl.text.trim().isNotEmpty)
                'prerequisites': {
                  'zh-cn': tutorialPrereqsCtrl.text
                      .split('\n')
                      .map((s) => s.trim())
                      .where((s) => s.isNotEmpty)
                      .toList(),
                },
              if (tutorialAudienceCtrl.text.trim().isNotEmpty)
                'targetAudience': {'zh-cn': tutorialAudienceCtrl.text.trim()},
            }
          : null,
      resourceMeta: articleMode == 2
          ? {
              if (resourceVersionCtrl.text.trim().isNotEmpty)
                'version': resourceVersionCtrl.text.trim(),
              if (resourceFileSizeCtrl.text.trim().isNotEmpty)
                'fileSize': resourceFileSizeCtrl.text.trim(),
              if (resourcePlatformsCtrl.text.trim().isNotEmpty)
                'platforms': resourcePlatformsCtrl.text
                    .split(RegExp(r'[,，]'))
                    .map((s) => s.trim())
                    .where((s) => s.isNotEmpty)
                    .toList(),
              if (resourceOfficialUrlCtrl.text.trim().isNotEmpty)
                'officialUrl': resourceOfficialUrlCtrl.text.trim(),
              if (resourceLicenseCtrl.text.trim().isNotEmpty)
                'license': resourceLicenseCtrl.text.trim(),
              if (resourceChecksumSha256Ctrl.text.trim().isNotEmpty)
                'checksumSha256': resourceChecksumSha256Ctrl.text.trim(),
              if (resourceMirrors.isNotEmpty) 'mirrors': resourceMirrors,
            }
          : null,
      coverMeta: _buildCoverMetaPayload(),
      authorName: authorNameCtrl.text.trim().isEmpty
          ? null
          : authorNameCtrl.text.trim(),
      userId: _selectedUserId,
      language: 'zh-cn',
      ttlMinutes: ttlMinutes,
    );
  }

  Future<void> _openPreviewLinkDialog() async {
    setState(() => _isGeneratingPreview = true);
    try {
      final initialLink = await _requestPreviewLink(ttlMinutes: 60);
      if (!mounted) return;
      setState(() => _isGeneratingPreview = false);

      PostPreviewLink currentLink = initialLink;
      int selectedTtl = 60;
      bool regenerating = false;

      await showDialog<void>(
        context: context,
        builder: (dialogContext) {
          return StatefulBuilder(
            builder: (context, setDialogState) {
              final expiresText = DateTimeFormatter.formatDateTime(
                context,
                currentLink.expiresAt,
              );
              return AlertDialog(
                title: Row(
                  children: [
                    const Icon(Icons.visibility_outlined, size: 22),
                    const SizedBox(width: 8),
                    Expanded(child: Text(t(context, 'preview_link_title'))),
                  ],
                ),
                content: SizedBox(
                  width: 520,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t(context, 'preview_link_hint'),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 14),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(
                            context,
                          ).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: Theme.of(context).dividerColor,
                          ),
                        ),
                        child: SelectableText(
                          currentLink.previewUrl,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Text(
                            '${t(context, 'preview_link_expires_at')}: $expiresText',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            '${t(context, 'preview_link_ttl')}:',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          for (final option in const [
                            (30, '30m'),
                            (60, '1h'),
                            (360, '6h'),
                            (1440, '24h'),
                          ])
                            ChoiceChip(
                              label: Text(option.$2),
                              selected: selectedTtl == option.$1,
                              onSelected: regenerating
                                  ? null
                                  : (selected) async {
                                      if (!selected ||
                                          selectedTtl == option.$1) {
                                        return;
                                      }
                                      setDialogState(() {
                                        selectedTtl = option.$1;
                                        regenerating = true;
                                      });
                                      try {
                                        final next = await _requestPreviewLink(
                                          ttlMinutes: selectedTtl,
                                        );
                                        if (dialogContext.mounted) {
                                          setDialogState(() {
                                            currentLink = next;
                                            regenerating = false;
                                          });
                                        }
                                      } catch (e) {
                                        if (dialogContext.mounted) {
                                          setDialogState(
                                            () => regenerating = false,
                                          );
                                          AdminFeedback.showSnackBar(
                                            dialogContext,
                                            SnackBar(
                                              content: Text(
                                                '${t(dialogContext, 'preview_link_generate_failed')}: $e',
                                              ),
                                            ),
                                          );
                                        }
                                      }
                                    },
                            ),
                          if (regenerating)
                            const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.of(dialogContext).pop(),
                    child: Text(t(context, 'close')),
                  ),
                  OutlinedButton.icon(
                    onPressed: regenerating
                        ? null
                        : () async {
                            await Clipboard.setData(
                              ClipboardData(text: currentLink.previewUrl),
                            );
                            if (dialogContext.mounted) {
                              AdminFeedback.showSnackBar(
                                dialogContext,
                                SnackBar(
                                  content: Text(
                                    t(dialogContext, 'preview_link_copied'),
                                  ),
                                ),
                              );
                            }
                          },
                    icon: const Icon(Icons.copy, size: 16),
                    label: Text(t(context, 'preview_link_copy')),
                  ),
                  FilledButton.icon(
                    onPressed: regenerating
                        ? null
                        : () => web_helper.openUrl(currentLink.previewUrl),
                    icon: const Icon(Icons.open_in_new, size: 16),
                    label: Text(t(context, 'preview_link_open_browser')),
                  ),
                ],
              );
            },
          );
        },
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isGeneratingPreview = false);
        AdminFeedback.showSnackBar(
          context,
          SnackBar(
            content: Text('${t(context, 'preview_link_generate_failed')}: $e'),
          ),
        );
      }
    }
  }

  Future<bool> _save({bool force = false}) async {
    final priorPostId = _currentDetail?.id;
    if (contentCtrl is MarkdownSyntaxController) {
      (contentCtrl as MarkdownSyntaxController).flushPendingReplacements();
    }
    final finalContent = contentCtrl.text.trim();
    _titles['zh-cn'] = titleCtrl.text.trim();
    _summaries['zh-cn'] = summaryCtrl.text.trim();
    _contents['zh-cn'] = finalContent;

    if (titleCtrl.text.trim().isEmpty) {
      AdminFeedback.showSnackBar(
        context,
        SnackBar(content: Text(t(context, 'fill_required_fields'))),
      );
      return false;
    }

    if (coverType == 'image' && coverImageUrlCtrl.text.trim().isEmpty) {
      AdminFeedback.showSnackBar(
        context,
        const SnackBar(content: Text('请设置封面图片地址')),
      );
      return false;
    }
    if (coverType == 'video' && coverVideoUrlCtrl.text.trim().isEmpty) {
      AdminFeedback.showSnackBar(
        context,
        const SnackBar(content: Text('请设置封面视频地址')),
      );
      return false;
    }

    setState(() => _isSaving = true);
    final draftSaveSuccessText = t(context, 'draft_save_success');
    final publishNowText = t(context, 'publish_now');
    try {
      final request = PostEditRequest(
        seoTitle: seoTitleCtrl.text.trim(),
        seoDescription: seoDescriptionCtrl.text.trim(),
        seoKeywords: seoKeywordsCtrl.text.trim(),
        slug: slugCtrl.text.trim(),
        title: Map<String, String>.from(_titles),
        summary: Map<String, String>.from(_summaries),
        aiSummary: Map<String, String>.from(_currentDetail?.aiSummary ?? {}),
        contentMarkdown: Map<String, String>.from(_contents),
        status: status,
        visibility: visibility,
        password: passwordCtrl.text.trim().isEmpty
            ? null
            : passwordCtrl.text.trim(),
        renderType: renderType,
        editorType: editorType,
        aiSummaryStatus: aiSummaryStatus,
        version: _currentDetail?.version ?? 0,
        force: force,
        pointsPrice: int.tryParse(pointsPriceCtrl.text.trim()),
        freeLines: int.tryParse(freeLinesCtrl.text.trim()),
        categoryId: categoryId,
        categoryIds: categoryIds,
        tagIds: tagIds,
        visibilityRegions: visibilityRegions,
        contentDeclarations: contentDeclarations,
        repostPolicyCode: repostPolicyCode,
        userId: _selectedUserId,
        authorName: authorNameCtrl.text.trim().isEmpty
            ? null
            : authorNameCtrl.text.trim(),
        articleMode: articleMode,
        tutorialMeta: articleMode == 1
            ? {
                if (tutorialDifficultyCtrl.text.trim().isNotEmpty)
                  'difficulty': {'zh-cn': tutorialDifficultyCtrl.text.trim()},
                if (int.tryParse(tutorialMinutesCtrl.text.trim()) != null)
                  'estimatedMinutes': int.parse(
                    tutorialMinutesCtrl.text.trim(),
                  ),
                if (tutorialPrereqsCtrl.text.trim().isNotEmpty)
                  'prerequisites': {
                    'zh-cn': tutorialPrereqsCtrl.text
                        .split('\n')
                        .map((s) => s.trim())
                        .where((s) => s.isNotEmpty)
                        .toList(),
                  },
                if (tutorialAudienceCtrl.text.trim().isNotEmpty)
                  'targetAudience': {'zh-cn': tutorialAudienceCtrl.text.trim()},
              }
            : null,
        resourceMeta: articleMode == 2
            ? {
                if (resourceVersionCtrl.text.trim().isNotEmpty)
                  'version': resourceVersionCtrl.text.trim(),
                if (resourceFileSizeCtrl.text.trim().isNotEmpty)
                  'fileSize': resourceFileSizeCtrl.text.trim(),
                if (resourcePlatformsCtrl.text.trim().isNotEmpty)
                  'platforms': resourcePlatformsCtrl.text
                      .split(RegExp(r'[,，]'))
                      .map((s) => s.trim())
                      .where((s) => s.isNotEmpty)
                      .toList(),
                if (resourceOfficialUrlCtrl.text.trim().isNotEmpty)
                  'officialUrl': resourceOfficialUrlCtrl.text.trim(),
                if (resourceLicenseCtrl.text.trim().isNotEmpty)
                  'license': resourceLicenseCtrl.text.trim(),
                if (resourceChecksumSha256Ctrl.text.trim().isNotEmpty)
                  'checksumSha256': resourceChecksumSha256Ctrl.text.trim(),
                if (resourceMirrors.isNotEmpty) 'mirrors': resourceMirrors,
              }
            : null,
        coverMeta: _buildCoverMetaPayload(),
      );

      PostDetail savedDetail;
      if (_currentDetail == null) {
        savedDetail = await widget.api.createPost(request);
      } else {
        savedDetail = await _updatePostWithConflictRetry(request);
      }

      if (mounted) {
        setState(() {
          _currentDetail = savedDetail;
          _conflictingServerDetail = null;
          _titles = Map<String, String>.from(savedDetail.title);
          _summaries = Map<String, String>.from(savedDetail.summary);
          _contents = Map<String, String>.from(savedDetail.contentMarkdown);
          repostPolicyCode = savedDetail.repostPolicyCode;
          articleMode = savedDetail.articleMode;
          _applyCoverMetaMap(savedDetail.coverMeta);
          _setSlugText(savedDetail.slug);
          _slugFollowsTitle = false;
          passwordCtrl.clear();
          _captureBaseline();
          _isSaving = false;
          _isDirty = false;
        });
        if (priorPostId != savedDetail.id) {
          _subscribePostEvents(savedDetail.id);
        }
        _lastDraftPersistAt = DateTime.now();
        final baseUrl = widget.api.normalizeBaseUrl(widget.api.baseUrl);
        unawaited(
          EditorDraftStore.clear(baseUrl: baseUrl, postId: priorPostId),
        );
        unawaited(
          EditorDraftStore.clear(baseUrl: baseUrl, postId: savedDetail.id),
        );
        await _loadRevisions();
        if (!mounted) return false;
        AdminFeedback.showTransient(
          context,
          message: draftSaveSuccessText,
          severity: AdminNotificationSeverity.success,
          actionLabel: publishNowText,
          onAction: () {
            _publishLatestDraft();
          },
        );
      }
      return true;
    } catch (e) {
      if (mounted) {
        setState(() => _isSaving = false);
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('${t(context, 'save_failed')}: $e')),
        );
      }
      return false;
    }
  }

  /// A second admin session (or a stale editor tab) can bump the version
  /// while this editor is open. When the content revision is unchanged this
  /// only means metadata changed, so refresh the version and retry once
  /// instead of failing the save. If another session changed the content,
  /// keep the edits but tell the operator to review before overwriting.
  Future<PostDetail> _updatePostWithConflictRetry(
    PostEditRequest request,
  ) async {
    final detail = _currentDetail!;
    if (request.force) {
      return await widget.api.updatePost(detail.id, request);
    }
    try {
      return await widget.api.updatePost(
        detail.id,
        request.copyWith(version: detail.version),
      );
    } catch (error) {
      if (!_isVersionConflict(error)) rethrow;
      final latest = await widget.api.postDetail(detail.id);
      if (mounted) {
        setState(() => _currentDetail = latest);
      }
      if (latest.currentRevisionNumber != detail.currentRevisionNumber) {
        if (mounted) {
          setState(() => _conflictingServerDetail = latest);
          AdminFeedback.showSnackBar(
            context,
            const SnackBar(
              content: Text('文章已在其他会话被修改，已加载最新版本；请确认内容后重新保存，避免覆盖他人修改'),
            ),
          );
          _showConflictResolutionDialog(latest);
        }
        rethrow;
      }
      return widget.api.updatePost(
        latest.id,
        request.copyWith(version: latest.version),
      );
    }
  }

  bool _isVersionConflict(Object error) {
    final str = error.toString();
    return str.contains('版本冲突') || str.contains('409');
  }

  void _subscribePostEvents(int postId) {
    _unsubscribePostEvents();
    _postEventsSubscription = widget.api
        .postEvents(postId)
        .listen(
          (event) {
            if (!mounted) return;
            _handleServerPostEvent(event);
          },
          onError: (_) {},
          cancelOnError: false,
        );
  }

  void _unsubscribePostEvents() {
    _postEventsSubscription?.cancel();
    _postEventsSubscription = null;
  }

  Future<void> _handleServerPostEvent(Map<String, dynamic> event) async {
    final type = event['type']?.toString();
    if (type != 'POST_UPDATED') return;

    final eventPostId = (event['postId'] as num?)?.toInt();
    final newVersion = (event['version'] as num?)?.toInt();

    if (_currentDetail == null || eventPostId != _currentDetail!.id) return;
    if (newVersion == null || newVersion <= _currentDetail!.version) return;

    try {
      final latest = await widget.api.postDetail(_currentDetail!.id);
      if (!mounted) return;

      final bool isDirty = _checkIfDirty();
      final bool serverRevisionChanged =
          latest.currentRevisionNumber != _currentDetail!.currentRevisionNumber;

      if (!isDirty) {
        // 本地无未保存修改：无感更新至最新服务端版本
        _discardLocalAndReload(latest, showNotice: false);
      } else if (!serverRevisionChanged) {
        // 服务端仅更新了元数据/AI摘要/翻译等，正文修订版本未改变：
        // 无感刷新更新本地持有的 version 凭据，不干扰用户正在进行的输入！
        setState(() {
          _currentDetail = latest;
          if (latest.aiSummary.isNotEmpty) {
            aiSummary = Map<String, String>.from(latest.aiSummary);
          }
        });
      } else {
        // 服务端正文修订版本已变更，且本地有脏修改：检测到真实冲突！
        setState(() {
          _conflictingServerDetail = latest;
        });
        AdminFeedback.showSnackBar(
          context,
          SnackBar(
            content: Text('检测到服务端文章已经被更新 (v${latest.version})'),
            action: SnackBarAction(
              label: '处理冲突',
              onPressed: () => _showConflictResolutionDialog(latest),
            ),
            duration: const Duration(seconds: 10),
          ),
        );
        _showConflictResolutionDialog(latest);
      }
    } catch (_) {
      // 容错忽略
    }
  }

  Widget _buildConflictBanner() {
    final conflict = _conflictingServerDetail!;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bannerBg = isDark
        ? const Color(0xFF78350F).withValues(alpha: 0.35)
        : Colors.amber.shade100;
    final bannerBorder = isDark
        ? const Color(0xFFF59E0B).withValues(alpha: 0.55)
        : Colors.amber.shade400;
    final bannerFg = isDark ? const Color(0xFFFDE68A) : Colors.amber.shade900;
    final buttonBg = isDark ? const Color(0xFF92400E) : Colors.amber.shade200;
    final buttonFg = isDark ? const Color(0xFFFEF3C7) : Colors.amber.shade900;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: bannerBg,
        border: Border(bottom: BorderSide(color: bannerBorder, width: 1)),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: bannerFg),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '检测到服务端文章已经被更新 (v${conflict.version})，本地有未保存的修改。',
              style: TextStyle(
                color: bannerFg,
                fontWeight: FontWeight.bold,
                fontSize: 13,
              ),
            ),
          ),
          FilledButton.tonal(
            style: FilledButton.styleFrom(
              backgroundColor: buttonBg,
              foregroundColor: buttonFg,
            ),
            onPressed: () => _showConflictResolutionDialog(conflict),
            child: const Text('处理冲突'),
          ),
        ],
      ),
    );
  }

  Future<void> _showConflictResolutionDialog(PostDetail latest) async {
    if (_isShowingConflictDialog || !mounted) return;
    _isShowingConflictDialog = true;
    try {
      await showDialog<void>(
        context: context,
        barrierDismissible: true,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.sync_problem, color: Colors.orange),
                SizedBox(width: 8),
                Text('检测到服务端文章已经被更新'),
              ],
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 500),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '服务端文章版本已更新至 v${latest.version}，且本地存在未保存的修改。\n请选择冲突处理方式：',
                    style: const TextStyle(fontSize: 14),
                  ),
                  const SizedBox(height: 16),
                  ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Colors.redAccent,
                      child: Icon(Icons.restore, color: Colors.white, size: 20),
                    ),
                    title: const Text(
                      '放弃当前内容重载',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: const Text('丢弃本地未保存修改，重新载入服务端最新内容'),
                    onTap: () {
                      Navigator.of(dialogContext).pop();
                      _discardLocalAndReload(latest);
                    },
                  ),
                  ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Colors.blueAccent,
                      child: Icon(
                        Icons.difference,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    title: const Text(
                      'diff 服务端',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: const Text('比对本地修改与服务端版本的逐行差异'),
                    onTap: () {
                      Navigator.of(dialogContext).pop();
                      _showDiffDialog(latest);
                    },
                  ),
                  ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Colors.green,
                      child: Icon(
                        Icons.merge_type,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    title: const Text(
                      '自动冲突合并',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: const Text('基于 3-Way Merge 算法自动合并双方修改'),
                    onTap: () {
                      Navigator.of(dialogContext).pop();
                      _autoMergeConflict(latest);
                    },
                  ),
                  ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Colors.purple,
                      child: Icon(
                        Icons.edit_note,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    title: const Text(
                      '手动合并',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: const Text('对照服务端内容，在编辑框中精细调整合并结果'),
                    onTap: () {
                      Navigator.of(dialogContext).pop();
                      _showManualMergeDialog(latest);
                    },
                  ),
                  ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Colors.deepOrange,
                      child: Icon(
                        Icons.cloud_upload,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                    title: const Text(
                      '覆盖服务端',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: const Text('强制用当前本地内容覆盖服务端最新版本'),
                    onTap: () {
                      Navigator.of(dialogContext).pop();
                      _forceOverwriteServer(latest);
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: const Text('稍后处理'),
              ),
            ],
          );
        },
      );
    } finally {
      _isShowingConflictDialog = false;
    }
  }

  void _discardLocalAndReload(PostDetail latest, {bool showNotice = true}) {
    setState(() {
      _currentDetail = latest;
      _conflictingServerDetail = null;
      titleCtrl.text = latest.zhTitle;
      summaryCtrl.text = latest.zhSummary;
      contentCtrl.text = latest.zhContent;
      slugCtrl.text = latest.slug;
      seoTitleCtrl.text = latest.seoTitle ?? '';
      seoDescriptionCtrl.text = latest.seoDescription ?? '';
      seoKeywordsCtrl.text = latest.seoKeywords ?? '';
      status = latest.status;
      visibility = latest.visibility;
      renderType = latest.renderType;
      editorType = latest.editorType;
      aiSummaryStatus = latest.aiSummaryStatus;
      aiSummary = Map<String, String>.from(latest.aiSummary);
      _titles = Map<String, String>.from(latest.title);
      _summaries = Map<String, String>.from(latest.summary);
      _contents = Map<String, String>.from(latest.contentMarkdown);
      pointsPriceCtrl.text = latest.pointsPrice?.toString() ?? '';
      freeLinesCtrl.text = latest.freeLines?.toString() ?? '';
      categoryId = latest.categoryId;
      categoryIds = List<int>.from(latest.categoryIds);
      tagIds = List<int>.from(latest.tagIds);
      visibilityRegions = List<String>.from(latest.visibilityRegions);
      contentDeclarations = List<String>.from(latest.contentDeclarations);
      repostPolicyCode = latest.repostPolicyCode;
      _captureBaseline();
      _isDirty = false;
    });
    if (showNotice) {
      AdminFeedback.showSnackBar(
        context,
        const SnackBar(content: Text('已放弃本地修改并重新载入服务端最新内容')),
      );
    }
  }

  Future<void> _showDiffDialog(PostDetail latest) async {
    final localContent = contentCtrl.text;
    final serverContent = latest.zhContent;
    final localTitle = titleCtrl.text;
    final serverTitle = latest.zhTitle;

    await showDialog<void>(
      context: context,
      builder: (diffContext) {
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 900, maxHeight: 750),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.difference, color: Colors.blue),
                      const SizedBox(width: 8),
                      Text(
                        '差异比对：服务端 (v${latest.version}) vs 本地修改',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(diffContext).pop(),
                      ),
                    ],
                  ),
                  const Divider(),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (localTitle != serverTitle) ...[
                            DiffViewer(
                              title: '标题比对 (红: 服务端, 绿: 本地)',
                              oldText: serverTitle,
                              newText: localTitle,
                            ),
                            const SizedBox(height: 16),
                          ],
                          DiffViewer(
                            title: '正文比对 (红: 服务端, 绿: 本地)',
                            oldText: serverContent,
                            newText: localContent,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: () {
                          Navigator.of(diffContext).pop();
                          _showConflictResolutionDialog(latest);
                        },
                        child: const Text('返回选项'),
                      ),
                      FilledButton.tonal(
                        onPressed: () {
                          Navigator.of(diffContext).pop();
                          _autoMergeConflict(latest);
                        },
                        child: const Text('自动冲突合并'),
                      ),
                      FilledButton.tonal(
                        onPressed: () {
                          Navigator.of(diffContext).pop();
                          _showManualMergeDialog(latest);
                        },
                        child: const Text('手动合并'),
                      ),
                      FilledButton(
                        onPressed: () {
                          Navigator.of(diffContext).pop();
                          _forceOverwriteServer(latest);
                        },
                        child: const Text('覆盖服务端'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _autoMergeConflict(PostDetail latest) {
    final baseText = _initialContent ?? '';
    final serverText = latest.zhContent;
    final localText = contentCtrl.text;

    final dmp = diff_match_patch.DiffMatchPatch();
    final patches = dmp.patch(baseText, localText);
    final results = dmp.patch_apply(patches, serverText);
    final mergedText = results[0] as String;
    final patchSuccess = (results[1] as List).cast<bool>();
    final bool allClean =
        patchSuccess.isEmpty || patchSuccess.every((ok) => ok);

    if (allClean) {
      setState(() {
        contentCtrl.text = mergedText;
        _contents['zh-cn'] = mergedText;
        _currentDetail = latest;
        _initialContent = latest.zhContent;
        _conflictingServerDetail = null;
        _isDirty = _checkIfDirty();
      });
      AdminFeedback.showSnackBar(
        context,
        const SnackBar(
          content: Text('自动合并成功！已融入服务端变更并保留本地修改，请检查后保存。'),
          backgroundColor: Colors.green,
        ),
      );
    } else {
      AdminFeedback.showSnackBar(
        context,
        const SnackBar(
          content: Text('部分修改存在重叠冲突，无法完全自动合并，已进入手动合并。'),
          backgroundColor: Colors.orange,
        ),
      );
      _showManualMergeDialog(latest, prefilledText: mergedText);
    }
  }

  Future<void> _showManualMergeDialog(
    PostDetail latest, {
    String? prefilledText,
  }) async {
    final serverText = latest.zhContent;
    final localText = contentCtrl.text;
    final mergeCtrl = TextEditingController(text: prefilledText ?? localText);

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final isPhone = AdminBreakpoints.isPhone(context);
            return Dialog(
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 16,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: 1100,
                  maxHeight: 850,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.edit_note, color: Colors.blue),
                          const SizedBox(width: 8),
                          Text(
                            '手动合并冲突 (服务端 v${latest.version})',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () => Navigator.of(dialogContext).pop(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          ActionChip(
                            avatar: const Icon(Icons.arrow_downward, size: 16),
                            label: const Text('采用服务端版本'),
                            onPressed: () {
                              setDialogState(() {
                                mergeCtrl.text = serverText;
                              });
                            },
                          ),
                          ActionChip(
                            avatar: const Icon(Icons.arrow_downward, size: 16),
                            label: const Text('采用本地未保存修改'),
                            onPressed: () {
                              setDialogState(() {
                                mergeCtrl.text = localText;
                              });
                            },
                          ),
                          if (prefilledText != null)
                            ActionChip(
                              avatar: const Icon(Icons.merge_type, size: 16),
                              label: const Text('重置为自动合并结果'),
                              onPressed: () {
                                setDialogState(() {
                                  mergeCtrl.text = prefilledText;
                                });
                              },
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Expanded(
                        child: isPhone
                            ? TextField(
                                controller: mergeCtrl,
                                maxLines: null,
                                expands: true,
                                style: const TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 13,
                                ),
                                decoration: const InputDecoration(
                                  labelText: '合并后内容 (可在此直接编辑)',
                                  border: OutlineInputBorder(),
                                ),
                              )
                            : Row(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Expanded(
                                    flex: 1,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          '服务端最新内容 (只读)',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Expanded(
                                          child: Container(
                                            padding: const EdgeInsets.all(8),
                                            decoration: BoxDecoration(
                                              border: Border.all(
                                                color: Theme.of(
                                                  context,
                                                ).colorScheme.outlineVariant,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(4),
                                              color:
                                                  Theme.of(
                                                        context,
                                                      ).brightness ==
                                                      Brightness.dark
                                                  ? Theme.of(context)
                                                        .colorScheme
                                                        .surfaceContainerHighest
                                                        .withValues(alpha: 0.45)
                                                  : Colors.grey.shade100,
                                            ),
                                            child: SingleChildScrollView(
                                              child: SelectableText(
                                                serverText,
                                                style: const TextStyle(
                                                  fontFamily: 'monospace',
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    flex: 1,
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '合并后内容 (可在此编辑)',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: Theme.of(
                                              dialogContext,
                                            ).colorScheme.primary,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Expanded(
                                          child: TextField(
                                            controller: mergeCtrl,
                                            maxLines: null,
                                            expands: true,
                                            style: const TextStyle(
                                              fontFamily: 'monospace',
                                              fontSize: 12,
                                            ),
                                            decoration: const InputDecoration(
                                              border: OutlineInputBorder(),
                                              contentPadding: EdgeInsets.all(8),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TextButton(
                            onPressed: () => Navigator.of(dialogContext).pop(),
                            child: const Text('取消'),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: () {
                              final finalMerged = mergeCtrl.text;
                              Navigator.of(dialogContext).pop();
                              setState(() {
                                contentCtrl.text = finalMerged;
                                _contents['zh-cn'] = finalMerged;
                                _currentDetail = latest;
                                _initialContent = latest.zhContent;
                                _conflictingServerDetail = null;
                                _isDirty = _checkIfDirty();
                              });
                              AdminFeedback.showSnackBar(
                                context,
                                const SnackBar(
                                  content: Text('已应用手动合并结果，请复核后保存。'),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            },
                            child: const Text('应用合并结果'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _forceOverwriteServer(PostDetail latest) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (confirmContext) {
        return AlertDialog(
          title: const Text('确认强制覆盖服务端？'),
          content: const Text(
            '这将忽略服务端的更新（包括其他管理员或后台任务所做的修改），直接用当前编辑器的内容覆盖服务端。\n\n此操作不可撤销，确定继续吗？',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(confirmContext).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(confirmContext).colorScheme.error,
                foregroundColor: Theme.of(confirmContext).colorScheme.onError,
              ),
              onPressed: () => Navigator.of(confirmContext).pop(true),
              child: const Text('确认覆盖'),
            ),
          ],
        );
      },
    );

    if (confirm != true || !mounted) return;

    setState(() {
      _conflictingServerDetail = null;
    });

    await _save(force: true);
  }

  Future<void> _publishLatestDraft() async {
    if (_currentDetail == null) return;

    final sendArticleUpdate = await _askWhetherToSendArticleUpdate();
    if (sendArticleUpdate == null) return;
    if (!mounted) return;
    final publishSuccessText = t(context, 'publish_success');
    final operationFailedText = t(context, 'operation_failed');
    try {
      await widget.api.publishLatestDraftPost(
        _currentDetail!.id,
        sendArticleUpdate: sendArticleUpdate,
      );
      final latestDetail = await widget.api.postDetail(_currentDetail!.id);
      if (mounted) {
        setState(() {
          _currentDetail = latestDetail;
          status = latestDetail.status;
        });
        await _loadRevisions();
        if (!mounted) return;
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text(publishSuccessText)),
        );
      }
    } catch (e) {
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('$operationFailedText: $e')),
        );
      }
    }
  }

  Future<void> _publishRevision(int revisionNumber) async {
    if (_currentDetail == null) return;
    final publishSuccessText = t(context, 'publish_success');
    final operationFailedText = t(context, 'operation_failed');
    bool sendArticleUpdate = true;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(t(context, 'publish_revision_title')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                t(
                  context,
                  'publish_revision_confirm',
                ).replaceAll('%d', revisionNumber.toString()),
              ),
              const SizedBox(height: 8),
              CheckboxListTile(
                value: sendArticleUpdate,
                onChanged: (value) =>
                    setDialogState(() => sendArticleUpdate = value ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text('向订阅者发送新文章更新邮件'),
                subtitle: const Text('取消勾选可阻止本次发布向外部订阅者发送邮件通知'),
                contentPadding: EdgeInsets.zero,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(t(context, 'cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(t(context, 'publish_this_revision')),
            ),
          ],
        ),
      ),
    );

    if (confirm != true) return;

    try {
      await widget.api.publishPostRevision(
        _currentDetail!.id,
        revisionNumber,
        sendArticleUpdate: sendArticleUpdate,
      );
      final latestDetail = await widget.api.postDetail(_currentDetail!.id);
      if (mounted) {
        setState(() {
          _currentDetail = latestDetail;
          status = latestDetail.status;
        });
        await _loadRevisions();
        if (!mounted) return;
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text(publishSuccessText)),
        );
      }
    } catch (e) {
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('$operationFailedText: $e')),
        );
      }
    }
  }

  Future<bool?> _askWhetherToSendArticleUpdate() {
    bool sendArticleUpdate = true;
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('发布文章'),
          content: CheckboxListTile(
            value: sendArticleUpdate,
            onChanged: (value) =>
                setDialogState(() => sendArticleUpdate = value ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text('向订阅者发送新文章更新邮件'),
            subtitle: const Text('取消勾选可阻止本次发布向外部订阅者发送邮件通知'),
            contentPadding: EdgeInsets.zero,
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: Text(t(context, 'cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, sendArticleUpdate),
              child: const Text('发布'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _switchToRevision(int revisionNumber) async {
    if (_currentDetail == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(t(context, 'set_current_draft_title')),
        content: Text(
          t(
            context,
            'set_current_draft_confirm',
          ).replaceAll('%d', revisionNumber.toString()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(t(context, 'cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(t(context, 'set_current_draft')),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final newDetail = await widget.api.activatePostRevision(
        _currentDetail!.id,
        revisionNumber,
      );

      if (mounted) {
        setState(() {
          _currentDetail = newDetail;
          _titles = Map<String, String>.from(newDetail.title);
          _summaries = Map<String, String>.from(newDetail.summary);
          _contents = Map<String, String>.from(newDetail.contentMarkdown);

          _setSlugText(newDetail.slug);
          _slugFollowsTitle = false;
          titleCtrl.text = newDetail.zhTitle;
          summaryCtrl.text = newDetail.zhSummary;
          seoTitleCtrl.text = newDetail.seoTitle ?? '';
          seoDescriptionCtrl.text = newDetail.seoDescription ?? '';
          seoKeywordsCtrl.text = newDetail.seoKeywords ?? '';
          contentCtrl.text = newDetail.zhContent;
          pointsPriceCtrl.text = newDetail.pointsPrice?.toString() ?? '';
          freeLinesCtrl.text = newDetail.freeLines?.toString() ?? '';
          passwordCtrl.clear();

          status = newDetail.status;
          visibility = newDetail.visibility;
          renderType = newDetail.renderType;
          editorType = newDetail.editorType;
          categoryId = newDetail.categoryId;
          categoryIds = List<int>.from(newDetail.categoryIds);
          tagIds = newDetail.tagIds;
          visibilityRegions = newDetail.visibilityRegions;
          contentDeclarations = List<String>.from(
            newDetail.contentDeclarations,
          );
          repostPolicyCode = newDetail.repostPolicyCode;

          _captureBaseline();

          _isDirty = false;
        });
        _clearStoredDraft();

        await _loadRevisions();

        if (mounted) {
          AdminFeedback.showSnackBar(
            context,
            SnackBar(content: Text(t(context, 'set_current_draft_success'))),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(
            content: Text('${t(context, 'set_current_draft_failed')}: $e'),
          ),
        );
      }
    }
  }

  Future<void> _showDiff(int revisionNumber) async {
    if (_currentDetail == null) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final revisionDetail = await widget.api.getPostRevision(
        _currentDetail!.id,
        revisionNumber,
      );

      if (mounted) {
        Navigator.pop(context); // Close loading dialog

        final currentTitle = titleCtrl.text;
        final currentSummary = summaryCtrl.text;
        final currentContent = contentCtrl.text;

        final revTitle = revisionDetail.zhTitle;
        final revSummary = revisionDetail.zhSummary;
        final revContent = revisionDetail.zhContent;

        showDialog(
          context: context,
          builder: (context) {
            final screenSize = MediaQuery.of(context).size;
            return AlertDialog(
              title: Text(
                t(
                  context,
                  'diff_with_version',
                ).replaceAll('%d', revisionNumber.toString()),
              ),
              content: SizedBox(
                width: screenSize.width * 0.8,
                height: screenSize.height * 0.8,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Theme.of(context).brightness == Brightness.dark
                            ? Colors.amber.shade900.withValues(alpha: 0.25)
                            : Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Colors.amber.shade700
                              : Colors.amber.shade200,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.info_outline,
                            size: 16,
                            color: Colors.amber,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              t(
                                context,
                                'diff_tip',
                              ).replaceAll('%d', revisionNumber.toString()),
                              style: TextStyle(
                                fontSize: 12,
                                color: Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            DiffViewer(
                              title: t(context, 'title_diff'),
                              oldText: revTitle,
                              newText: currentTitle,
                              key: UniqueKey(),
                            ),
                            const SizedBox(height: 24),
                            DiffViewer(
                              title: t(context, 'summary_diff'),
                              oldText: revSummary,
                              newText: currentSummary,
                              key: UniqueKey(),
                            ),
                            const SizedBox(height: 24),
                            DiffViewer(
                              title: t(context, 'content_diff'),
                              oldText: revContent,
                              newText: currentContent,
                              key: UniqueKey(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(t(context, 'close')),
                ),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(context);
                    _switchToRevision(revisionNumber);
                  },
                  icon: const Icon(Icons.history_edu, size: 18),
                  label: Text(t(context, 'switch_to_this_version')),
                ),
              ],
            );
          },
        );
      }
    } catch (e) {
      if (mounted) {
        Navigator.pop(context); // Close loading dialog
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('${t(context, 'load_revision_failed')}: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final navigator = Navigator.of(context);
    final bool isPhone = AdminBreakpoints.isPhone(context);
    final bool isDirty = _checkIfDirty();
    final bool canPopVal = !isDirty;

    return PopScope(
      canPop: canPopVal,
      onPopInvokedWithResult: (bool didPop, Object? result) async {
        if (didPop) return;
        final bool shouldPop = await _onWillPop();
        if (shouldPop) {
          if (mounted) {
            navigator.pop();
          }
        }
      },
      child: Scaffold(
        appBar: AppBar(
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
          title: Text(
            _currentDetail == null
                ? t(context, 'new_post')
                : t(context, 'edit_post'),
            overflow: TextOverflow.ellipsis,
          ),
          actions: [
            IconButton(
              tooltip: '本机 AI 写作',
              icon: const Icon(Icons.auto_awesome),
              onPressed: _openLocalAiWriting,
            ),
            if (isPhone)
              IconButton(
                tooltip: t(context, 'generate_preview_link'),
                icon: _isGeneratingPreview
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.visibility_outlined),
                onPressed: _isGeneratingPreview ? null : _openPreviewLinkDialog,
              )
            else
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: OutlinedButton.icon(
                  onPressed: _isGeneratingPreview
                      ? null
                      : _openPreviewLinkDialog,
                  icon: _isGeneratingPreview
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.visibility_outlined, size: 17),
                  label: Text(t(context, 'preview_link')),
                ),
              ),
            if (_isDirty)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Builder(
                  builder: (context) {
                    final isDark =
                        Theme.of(context).brightness == Brightness.dark;
                    return isPhone
                        ? Icon(
                            Icons.circle,
                            size: 10,
                            color: isDark
                                ? const Color(0xFFFBBF24)
                                : Colors.orange.shade600,
                          )
                        : Chip(
                            label: Text(
                              t(context, 'unsaved'),
                              style: const TextStyle(fontSize: 12),
                            ),
                            backgroundColor: isDark
                                ? const Color(
                                    0xFF78350F,
                                  ).withValues(alpha: 0.45)
                                : Colors.orange.shade100,
                            side: BorderSide(
                              color: isDark
                                  ? const Color(
                                      0xFFF59E0B,
                                    ).withValues(alpha: 0.5)
                                  : Colors.orange.shade300,
                            ),
                            labelStyle: TextStyle(
                              color: isDark
                                  ? const Color(0xFFFDE68A)
                                  : Colors.orange.shade900,
                            ),
                          );
                  },
                ),
              ),
            if (isPhone)
              IconButton(
                onPressed: _isSaving
                    ? null
                    : () async {
                        final shouldPop = await _onWillPop();
                        if (shouldPop && mounted) {
                          navigator.pop();
                        }
                      },
                icon: const Icon(Icons.close),
                tooltip: t(context, 'cancel'),
              )
            else
              TextButton(
                onPressed: _isSaving
                    ? null
                    : () async {
                        final shouldPop = await _onWillPop();
                        if (mounted) {
                          if (shouldPop) {
                            navigator.pop();
                          }
                        }
                      },
                child: Text(t(context, 'cancel')),
              ),
            if (isPhone)
              IconButton(
                onPressed: _isSaving
                    ? null
                    : () async {
                        await _save();
                      },
                icon: _isSaving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_outlined),
                tooltip: t(context, 'save'),
              )
            else
              FilledButton(
                onPressed: _isSaving
                    ? null
                    : () async {
                        await _save();
                      },
                child: _isSaving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(t(context, 'save')),
              ),
            if (isPhone)
              IconButton(
                onPressed: _openMobileSidebar,
                icon: const Icon(Icons.tune),
                tooltip: t(context, 'basic_info'),
              ),
            const SizedBox(width: 8),
          ],
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_conflictingServerDetail != null) _buildConflictBanner(),
            Expanded(
              child: isPhone ? _buildEditorPane() : _buildWideEditorLayout(),
            ),
          ],
        ),
        floatingActionButton: isPhone
            ? FloatingActionButton.extended(
                onPressed: _openMobileSidebar,
                icon: const Icon(Icons.tune),
                label: Text(t(context, 'basic_info')),
              )
            : null,
      ),
    );
  }

  Widget _buildWideEditorLayout() {
    return Row(
      children: [
        Expanded(child: _buildEditorPane()),
        Container(
          width: 320,
          decoration: BoxDecoration(
            border: Border(
              left: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
          ),
          child: _buildSidebar(),
        ),
      ],
    );
  }

  void _openMobileSidebar() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (bottomSheetContext) {
        return SizedBox(
          height: MediaQuery.sizeOf(bottomSheetContext).height * 0.9,
          child: _buildSidebar(),
        );
      },
    );
  }

  Widget _buildEditorPane() {
    final isPhone = AdminBreakpoints.isPhone(context);
    final horizontalPadding = isPhone ? 12.0 : 24.0;
    final bottomPadding = isPhone ? 92.0 : 24.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            8,
            horizontalPadding,
            0,
          ),
          child: Row(
            children: [
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1200),
                    child: TextField(
                      key: const Key('postTitleField'),
                      controller: titleCtrl,
                      decoration: InputDecoration(
                        hintText: t(context, 'title'),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(vertical: 8),
                      ),
                      style: TextStyle(
                        fontSize: isPhone ? 18 : 22,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
                  ),
                ),
              ),
              if (_currentDetail != null) ...[
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: isPhone
                      ? IconButton(
                          tooltip: '文章地图',
                          onPressed: _openArticleMap,
                          icon: const Icon(Icons.account_tree_outlined),
                        )
                      : OutlinedButton.icon(
                          onPressed: _openArticleMap,
                          icon: const Icon(Icons.account_tree_outlined),
                          label: const Text('文章地图'),
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: isPhone
                      ? IconButton(
                          tooltip: t(context, 'multilingual_management'),
                          onPressed: _openTranslationManager,
                          icon: const Icon(Icons.translate),
                        )
                      : OutlinedButton.icon(
                          onPressed: _openTranslationManager,
                          icon: const Icon(Icons.translate),
                          label: Text(t(context, 'multilingual_management')),
                        ),
                ),
              ],
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              horizontalPadding,
              8,
              horizontalPadding,
              bottomPadding,
            ),
            child: _buildEditor(),
          ),
        ),
      ],
    );
  }

  Widget _buildEditor() {
    final theme = Theme.of(context);
    final selectionTheme = theme.textSelectionTheme.copyWith(
      selectionColor: theme.colorScheme.primary.withValues(alpha: 0.28),
      selectionHandleColor: theme.colorScheme.primary,
      cursorColor: theme.colorScheme.primary,
    );
    final editor = renderType == 1
        ? HtmlSyntaxEditor(
            controller: contentCtrl,
            onChanged: _markDirty,
            api: widget.api,
          )
        : MarkdownPlusEditor(
            controller: contentCtrl,
            api: widget.api,
            isBlockMode: renderType == 6,
            onChanged: _markDirty,
            scrollController: _contentScrollController,
          );
    return TextSelectionTheme(data: selectionTheme, child: editor);
  }

  Widget _buildSidebar() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TabBar(
          controller: _sidebarTabController,
          tabs: [
            Tab(text: t(context, 'publish_settings')),
            Tab(text: t(context, 'ai_summary')),
            Tab(text: t(context, 'revisions')),
          ],
        ),
        Expanded(
          child: TabBarView(
            controller: _sidebarTabController,
            children: [
              _buildPublishSettingsContent(),
              SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: _buildAiSummaryCard(),
              ),
              _buildRevisionsContent(),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPublishSettingsContent() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildContentStatsCard(),
          const SizedBox(height: 16),
          _buildSlugCard(),
          const SizedBox(height: 16),
          _buildCoverCard(),
          const SizedBox(height: 16),
          _buildPublishSettingsCard(),
          const SizedBox(height: 16),
          _buildAuthorCard(),
          if (articleMode == 1) ...[
            const SizedBox(height: 16),
            _buildTutorialSettingsCard(),
          ] else if (articleMode == 2) ...[
            const SizedBox(height: 16),
            _buildResourceSettingsCard(),
          ],
          const SizedBox(height: 16),
          _buildRepostPolicyCard(),
          const SizedBox(height: 16),
          _buildCategoryCard(),
          const SizedBox(height: 16),
          _buildTagsCard(),
          const SizedBox(height: 16),
          _buildMetadataCard(),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('SEO', style: Theme.of(context).textTheme.titleMedium),
                  const SizedBox(height: 12),
                  TextField(
                    controller: seoTitleCtrl,
                    decoration: const InputDecoration(
                      labelText: '搜索标题',
                      helperText: '留空使用文章标题',
                    ),
                  ),
                  TextField(
                    controller: seoDescriptionCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: '搜索描述',
                      helperText: '留空使用摘要或正文',
                    ),
                  ),
                  TextField(
                    controller: seoKeywordsCtrl,
                    decoration: const InputDecoration(
                      labelText: '关键词',
                      helperText: '以逗号分隔',
                    ),
                  ),
                  if (_currentDetail != null)
                    TextButton(
                      onPressed: _openSeoTools,
                      child: const Text('收录控制与 SEO 检查'),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openSeoTools() async {
    if (_currentDetail == null) return;
    final result = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => SeoToolsPage(
          api: widget.api,
          onAuthError: () {
            if (mounted) Navigator.of(context).pop();
          },
          postId: _currentDetail!.id,
        ),
      ),
    );
    if (!mounted || result == null) return;
    setState(() {
      seoTitleCtrl.text = result['title']?.toString() ?? '';
      seoDescriptionCtrl.text = result['description']?.toString() ?? '';
      seoKeywordsCtrl.text = result['keywords']?.toString() ?? '';
      _isDirty = _checkIfDirty();
    });
  }

  Widget _buildRevisionsContent() {
    return _buildRevisionsCard();
  }

  Widget _buildSlugCard() {
    return SectionCard(
      icon: Icons.link,
      title: '链接地址',
      child: TextField(
        key: const Key('postSlugField'),
        controller: slugCtrl,
        style: const TextStyle(fontSize: 13),
        decoration: InputDecoration(
          labelText: 'slug',
          prefixText: '/post/',
          isDense: true,
          helperMaxLines: 3,
          helperText: '只保留小写字母、数字和连字符；留空保存时按标题自动生成（优先 AI，失败回退拼音）',
          suffixIcon: IconButton(
            tooltip: '根据标题自动生成',
            onPressed: _regenerateSlugFromTitle,
            icon: RotationTransition(
              turns: _slugSpinController,
              child: Icon(
                Icons.autorenew,
                color: _isGeneratingSlug
                    ? Theme.of(context).colorScheme.primary
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _resolveCoverMimeType(PlatformFile file, {required bool isVideo}) {
    final name = file.name.toLowerCase();
    if (isVideo) {
      if (name.endsWith('.webm')) return 'video/webm';
      if (name.endsWith('.mov')) return 'video/quicktime';
      if (name.endsWith('.m4v')) return 'video/x-m4v';
      if (name.endsWith('.ogg') || name.endsWith('.ogv')) return 'video/ogg';
      return 'video/mp4';
    }
    if (name.endsWith('.jpg') || name.endsWith('.jpeg')) return 'image/jpeg';
    if (name.endsWith('.webp')) return 'image/webp';
    if (name.endsWith('.gif')) return 'image/gif';
    if (name.endsWith('.svg')) return 'image/svg+xml';
    if (name.endsWith('.avif')) return 'image/avif';
    return 'image/png';
  }

  Future<void> _uploadCoverAsset({
    required bool isVideo,
    required bool isPoster,
  }) async {
    if (_uploadingCover) return;
    final result = await FilePicker.pickFiles(
      type: isVideo ? FileType.video : FileType.image,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.first;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) {
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          const SnackBar(content: Text('无法读取所选文件')),
        );
      }
      return;
    }
    setState(() {
      _uploadingCover = true;
      _coverUploadProgress = 0;
    });
    try {
      final media = await widget.api.uploadMediaResumable(
        fileName: file.name,
        bytes: bytes,
        mimeType: _resolveCoverMimeType(file, isVideo: isVideo),
        onProgress: (p) {
          if (!mounted) return;
          setState(() => _coverUploadProgress = p);
        },
      );
      if (!mounted) return;
      setState(() {
        if (isVideo) {
          coverVideoUrlCtrl.text = media.url;
          coverMediaId = media.id;
          if (coverPosterUrlCtrl.text.trim().isEmpty &&
              media.coverUrl != null) {
            coverPosterUrlCtrl.text = media.coverUrl!;
          }
        } else if (isPoster) {
          coverPosterUrlCtrl.text = media.url;
          coverPosterMediaId = media.id;
        } else {
          coverImageUrlCtrl.text = media.url;
          coverMediaId = media.id;
        }
        _markDirty();
      });
    } catch (e) {
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('上传失败: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _uploadingCover = false;
          _coverUploadProgress = 0;
        });
      }
    }
  }

  Future<void> _pickCoverFromMediaLibrary({
    required bool isVideo,
    required bool isPoster,
  }) async {
    final selected = await showDialog<List<MediaItem>>(
      context: context,
      builder: (context) => Dialog(
        child: SizedBox(
          width: 820,
          height: 580,
          child: MediaLibraryPicker(
            api: widget.api,
            mediaTypeFilter: isVideo ? 1 : 0,
          ),
        ),
      ),
    );
    if (selected == null || selected.isEmpty || !mounted) return;
    final item = selected.first;
    setState(() {
      if (isVideo) {
        coverVideoUrlCtrl.text = item.url;
        coverMediaId = item.id;
        if (coverPosterUrlCtrl.text.trim().isEmpty && item.coverUrl != null) {
          coverPosterUrlCtrl.text = item.coverUrl!;
        }
      } else if (isPoster) {
        coverPosterUrlCtrl.text = item.url;
        coverPosterMediaId = item.id;
      } else {
        coverImageUrlCtrl.text = item.url;
        coverMediaId = item.id;
      }
      _markDirty();
    });
  }

  Widget _buildCoverPreviewBox({
    required String url,
    required bool isVideo,
    required VoidCallback onClear,
    double aspectRatio = 16 / 10,
  }) {
    final trimmed = url.trim();
    final hasValue = trimmed.isNotEmpty;
    final theme = Theme.of(context);
    return AspectRatio(
      aspectRatio: aspectRatio,
      child: Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: isVideo
              ? const Color(0xFF0B0F17)
              : theme.colorScheme.surfaceContainerHighest.withValues(
                  alpha: 0.4,
                ),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: theme.colorScheme.outlineVariant),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasValue && !isVideo)
              _ProgressiveImage(
                previewUrl: trimmed,
                thumbnailUrl: trimmed,
                fallbackUrl: trimmed,
                width: double.infinity,
                height: double.infinity,
                fit: BoxFit.cover,
                api: widget.api,
              )
            else if (isVideo)
              Stack(
                fit: StackFit.expand,
                children: [
                  if (coverPosterUrlCtrl.text.trim().isNotEmpty)
                    _ProgressiveImage(
                      previewUrl: coverPosterUrlCtrl.text.trim(),
                      thumbnailUrl: coverPosterUrlCtrl.text.trim(),
                      fallbackUrl: coverPosterUrlCtrl.text.trim(),
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.cover,
                      api: widget.api,
                    ),
                  Center(
                    child: CircleAvatar(
                      radius: 20,
                      backgroundColor: Colors.black54,
                      child: Icon(
                        hasValue
                            ? Icons.play_arrow_rounded
                            : Icons.videocam_outlined,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
                  ),
                ],
              )
            else
              Center(
                child: Icon(
                  Icons.image_outlined,
                  size: 30,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            if (hasValue)
              Positioned(
                top: 6,
                right: 6,
                child: Material(
                  color: Colors.black54,
                  shape: const CircleBorder(),
                  child: IconButton(
                    icon: const Icon(
                      Icons.close,
                      size: 16,
                      color: Colors.white,
                    ),
                    constraints: const BoxConstraints.tightFor(
                      width: 28,
                      height: 28,
                    ),
                    padding: EdgeInsets.zero,
                    tooltip: '清除',
                    onPressed: onClear,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCoverCard() {
    final theme = Theme.of(context);
    return SectionCard(
      icon: Icons.photo_library_outlined,
      title: '文章封面',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SegmentedButton<String>(
            segments: const [
              ButtonSegment<String>(
                value: 'auto',
                label: Text('自动'),
                icon: Icon(Icons.auto_awesome, size: 16),
              ),
              ButtonSegment<String>(
                value: 'image',
                label: Text('图片'),
                icon: Icon(Icons.image_outlined, size: 16),
              ),
              ButtonSegment<String>(
                value: 'video',
                label: Text('视频'),
                icon: Icon(Icons.videocam_outlined, size: 16),
              ),
            ],
            selected: {coverType},
            onSelectionChanged: (selection) {
              if (selection.isEmpty) return;
              setState(() {
                coverType = selection.first;
                _markDirty();
              });
            },
          ),
          if (_uploadingCover) ...[
            const SizedBox(height: 10),
            LinearProgressIndicator(
              value: _coverUploadProgress > 0 ? _coverUploadProgress : null,
            ),
          ],
          if (coverType == 'image') ...[
            const SizedBox(height: 12),
            _buildCoverPreviewBox(
              url: coverImageUrlCtrl.text,
              isVideo: false,
              onClear: () => setState(() {
                coverImageUrlCtrl.clear();
                coverMediaId = null;
                _markDirty();
              }),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _uploadingCover
                      ? null
                      : () =>
                            _uploadCoverAsset(isVideo: false, isPoster: false),
                  icon: const Icon(Icons.upload_file, size: 16),
                  label: const Text('上传图片'),
                ),
                OutlinedButton.icon(
                  onPressed: _uploadingCover
                      ? null
                      : () => _pickCoverFromMediaLibrary(
                          isVideo: false,
                          isPoster: false,
                        ),
                  icon: const Icon(Icons.perm_media_outlined, size: 16),
                  label: const Text('媒体库'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: coverImageUrlCtrl,
              style: const TextStyle(fontSize: 13),
              decoration: const InputDecoration(
                labelText: '图片 URL',
                isDense: true,
                border: OutlineInputBorder(),
              ),
            ),
          ] else if (coverType == 'video') ...[
            const SizedBox(height: 12),
            _buildCoverPreviewBox(
              url: coverVideoUrlCtrl.text,
              isVideo: true,
              aspectRatio: 16 / 9,
              onClear: () => setState(() {
                coverVideoUrlCtrl.clear();
                coverMediaId = null;
                _markDirty();
              }),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _uploadingCover
                      ? null
                      : () => _uploadCoverAsset(isVideo: true, isPoster: false),
                  icon: const Icon(Icons.video_call_outlined, size: 16),
                  label: const Text('上传视频'),
                ),
                OutlinedButton.icon(
                  onPressed: _uploadingCover
                      ? null
                      : () => _pickCoverFromMediaLibrary(
                          isVideo: true,
                          isPoster: false,
                        ),
                  icon: const Icon(Icons.video_library_outlined, size: 16),
                  label: const Text('媒体库'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: coverVideoUrlCtrl,
              style: const TextStyle(fontSize: 13),
              decoration: const InputDecoration(
                labelText: '视频 URL',
                isDense: true,
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 14),
            const Divider(height: 1),
            const SizedBox(height: 12),
            Text(
              '视频封面图',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            _buildCoverPreviewBox(
              url: coverPosterUrlCtrl.text,
              isVideo: false,
              aspectRatio: 16 / 9,
              onClear: () => setState(() {
                coverPosterUrlCtrl.clear();
                coverPosterMediaId = null;
                _markDirty();
              }),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: _uploadingCover
                      ? null
                      : () => _uploadCoverAsset(isVideo: false, isPoster: true),
                  icon: const Icon(Icons.upload_file, size: 16),
                  label: const Text('上传封面图'),
                ),
                OutlinedButton.icon(
                  onPressed: _uploadingCover
                      ? null
                      : () => _pickCoverFromMediaLibrary(
                          isVideo: false,
                          isPoster: true,
                        ),
                  icon: const Icon(Icons.perm_media_outlined, size: 16),
                  label: const Text('媒体库'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              controller: coverPosterUrlCtrl,
              style: const TextStyle(fontSize: 13),
              decoration: const InputDecoration(
                labelText: '封面图 URL',
                isDense: true,
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildContentStatsCard() {
    return _ContentStatsCard(
      contentCtrl: contentCtrl,
      lastSavedText: _formatLastSaved(),
    );
  }

  String _formatLastSaved() {
    final d = _currentDetail;
    if (d == null || d.updatedAt == null) return '—';
    return _formatDate(d.updatedAt!);
  }

  Widget _buildMetadataCard() {
    final d = _currentDetail;
    if (d == null) {
      return SectionCard(
        icon: Icons.info_outline,
        title: t(context, 'system_info_after_save'),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              t(context, 'system_info_after_save'),
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      );
    }
    return SectionCard(
      icon: Icons.info_outline,
      title: t(context, 'article_metadata'),
      child: Column(
        children: [
          MetadataItem(t(context, 'post_id'), '${d.id}'),
          MetadataItem(
            t(context, 'author'),
            d.userName ?? t(context, 'unknown'),
          ),
          MetadataItem(
            t(context, 'current_revision'),
            '${d.currentRevisionNumber}',
          ),
          MetadataItem(
            t(context, 'published_revision'),
            d.hasPublishedRevision
                ? '${d.publishedRevisionNumber}'
                : t(context, 'not_published'),
          ),
          MetadataItem(t(context, 'data_version'), '${d.version}'),
          if (d.createdAt != null)
            MetadataItem(t(context, 'created_at'), _formatDate(d.createdAt!)),
          if (d.updatedAt != null)
            MetadataItem(t(context, 'updated_at'), _formatDate(d.updatedAt!)),
          if (d.publishedAt != null)
            MetadataItem(
              t(context, 'published_at'),
              _formatDate(d.publishedAt!),
            ),
          if ((d.publishIp != null && d.publishIp!.isNotEmpty) ||
              d.hasPublishedRevision)
            MetadataItem(
              t(context, 'publish_ip', fallback: '发布 IP'),
              (d.publishIp != null && d.publishIp!.isNotEmpty)
                  ? d.publishIp!
                  : '—',
            ),
          if (d.publishLocation != null && d.publishLocation!.isNotEmpty)
            MetadataItem(
              t(context, 'publish_location', fallback: '发布地点'),
              d.publishLocation!,
            ),
        ],
      ),
    );
  }

  Widget _buildRevisionsCard() {
    if (_currentDetail == null) {
      return SectionCard(
        icon: Icons.history,
        title: t(context, 'revisions'),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              t(context, 'history_after_save'),
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      );
    }

    if (_isLoadingRevisions) {
      return SectionCard(
        icon: Icons.history,
        title: t(context, 'revisions'),
        child: const Center(
          child: Padding(
            padding: EdgeInsets.all(16),
            child: CircularProgressIndicator(),
          ),
        ),
      );
    }

    if (_revisions.isEmpty) {
      return SectionCard(
        icon: Icons.history,
        title: t(context, 'revisions'),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              t(context, 'no_history'),
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      );
    }

    return SectionCard(
      icon: Icons.history,
      title: t(context, 'revisions'),
      child: SizedBox(
        height: 400,
        child: ListView.separated(
          padding: EdgeInsets.zero,
          itemCount: _revisions.length,
          separatorBuilder: (context, index) => const SizedBox(height: 12),
          itemBuilder: (context, i) {
            final revision = _revisions[i];
            final isCurrent =
                revision.revisionNumber ==
                _currentDetail!.currentRevisionNumber;
            final isPublished = revision.isPublishedRevision;
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final colorScheme = Theme.of(context).colorScheme;
            return Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isCurrent
                    ? (isDark
                          ? const Color(0xFF14532D).withValues(alpha: 0.28)
                          : Colors.green.shade50)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: isCurrent
                      ? (isDark
                            ? const Color(0xFF22C55E).withValues(alpha: 0.5)
                            : Colors.green.shade200)
                      : colorScheme.outlineVariant,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        t(
                          context,
                          'revision_text',
                        ).replaceAll('%d', revision.revisionNumber.toString()),
                        style: TextStyle(
                          fontWeight: isCurrent
                              ? FontWeight.bold
                              : FontWeight.w500,
                          fontSize: 13,
                        ),
                      ),
                      if (isCurrent) ...[
                        const SizedBox(width: 8),
                        Chip(
                          label: Text(
                            t(context, 'current_draft'),
                            style: const TextStyle(fontSize: 10),
                          ),
                          backgroundColor: isDark
                              ? const Color(0xFF14532D).withValues(alpha: 0.6)
                              : Colors.green.shade100,
                          side: BorderSide(
                            color: isDark
                                ? const Color(0xFF22C55E).withValues(alpha: 0.5)
                                : Colors.green.shade300,
                          ),
                          labelStyle: TextStyle(
                            color: isDark
                                ? const Color(0xFF86EFAC)
                                : Colors.green.shade900,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 0,
                          ),
                        ),
                      ],
                      if (isPublished) ...[
                        const SizedBox(width: 8),
                        Chip(
                          label: Text(
                            t(context, 'published_revision_badge'),
                            style: const TextStyle(fontSize: 10),
                          ),
                          backgroundColor: isDark
                              ? const Color(0xFF1E3A8A).withValues(alpha: 0.6)
                              : Colors.blue.shade100,
                          side: BorderSide(
                            color: isDark
                                ? const Color(0xFF60A5FA).withValues(alpha: 0.5)
                                : Colors.blue.shade300,
                          ),
                          labelStyle: TextStyle(
                            color: isDark
                                ? const Color(0xFF93C5FD)
                                : Colors.blue.shade900,
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 0,
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    revision.zhTitle.isEmpty
                        ? t(context, 'no_title')
                        : revision.zhTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 12),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${revision.createdByName} · ${_formatDate(revision.createdAt)}',
                    style: TextStyle(
                      fontSize: 11,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      TextButton(
                        onPressed: () => _showDiff(revision.revisionNumber),
                        child: Text(t(context, 'compare')),
                      ),
                      if (!isCurrent)
                        TextButton(
                          onPressed: () =>
                              _switchToRevision(revision.revisionNumber),
                          child: Text(t(context, 'set_current_draft')),
                        ),
                      if (!isPublished)
                        TextButton(
                          onPressed: () =>
                              _publishRevision(revision.revisionNumber),
                          child: Text(t(context, 'publish_this_revision')),
                        ),
                    ],
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildPublishSettingsCard() {
    return SectionCard(
      icon: Icons.settings,
      title: t(context, 'publish_settings'),
      child: Column(
        children: [
          _buildDropdownRow(
            label: t(context, 'status'),
            value: status,
            items: [
              DropdownMenuItem(value: 0, child: Text(t(context, 'draft'))),
              DropdownMenuItem(value: 1, child: Text(t(context, 'published'))),
              DropdownMenuItem(value: 2, child: Text(t(context, 'archived'))),
            ],
            onChanged: (v) {
              if (v != null) {
                setState(() {
                  status = v;
                  _markDirty();
                });
              }
            },
          ),
          const SizedBox(height: 12),
          _buildDropdownRow(
            label: t(context, 'article_mode', fallback: '文章模式'),
            value: articleMode,
            items: [
              DropdownMenuItem(
                value: 0,
                child: Text(t(context, 'article_mode_blog', fallback: '常规博客')),
              ),
              DropdownMenuItem(
                value: 1,
                child: Text(
                  t(context, 'article_mode_tutorial_mode', fallback: '教程模式'),
                ),
              ),
              DropdownMenuItem(
                value: 2,
                child: Text(
                  t(context, 'article_mode_resource_mode', fallback: '资源模式'),
                ),
              ),
            ],
            onChanged: (v) {
              if (v != null) {
                setState(() {
                  articleMode = v;
                  _markDirty();
                });
              }
            },
          ),
          const SizedBox(height: 12),
          _buildDropdownRow(
            label: t(context, 'visibility_label'),
            value: visibility,
            items: [
              DropdownMenuItem(
                value: 0,
                child: Row(
                  children: [
                    const Icon(Icons.public, size: 16),
                    const SizedBox(width: 8),
                    Text(t(context, 'public_visibility')),
                  ],
                ),
              ),
              DropdownMenuItem(
                value: 1,
                child: Text(t(context, 'private_visibility')),
              ),
              DropdownMenuItem(
                value: 2,
                child: Text(t(context, 'password_protected')),
              ),
            ],
            onChanged: (v) {
              if (v != null) {
                setState(() {
                  visibility = v;
                  _markDirty();
                });
              }
            },
          ),
          if (visibility == 2) ...[
            const SizedBox(height: 12),
            TextField(
              controller: passwordCtrl,
              obscureText: true,
              decoration: InputDecoration(
                labelText: '访问密码',
                hintText: (_currentDetail?.hasPassword == true)
                    ? '留空保留原密码'
                    : '设置访问密码',
                border: const OutlineInputBorder(),
                isDense: true,
              ),
            ),
          ],
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 8),
          VisibilityRegionsSelector(
            selectedRegions: visibilityRegions,
            regionRules: _regionRules,
            isLoading: _loadingRegionRules,
            onChanged: (newRegions) {
              setState(() {
                visibilityRegions = newRegions;
                _markDirty();
              });
            },
          ),
          const SizedBox(height: 12),
          const Divider(),
          const SizedBox(height: 12),
          Text(
            '内容声明',
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          _buildContentDeclarationDropdown(
            code: 'EXPLICIT_AND_EMBEDDED_ADVERTISING',
            label: '包含显式广告和植入式广告',
          ),
          const SizedBox(height: 12),
          _buildContentDeclarationDropdown(
            code: 'AI_GENERATED_CONTENT',
            label: '存在 AI 生成内容',
          ),
          const SizedBox(height: 12),
          _buildContentDeclarationDropdown(
            code: 'SUBJECTIVE_VIEWPOINTS',
            label: '存在主观观点',
          ),
          const SizedBox(height: 12),
          _buildContentDeclarationDropdown(
            code: 'AUTOMATION_USE_ALLOWED',
            label: '可用于自动化程序',
            helpText: '选择后表示允许自动化程序使用内容，不将爬虫排除在外。',
          ),
        ],
      ),
    );
  }

  Widget _buildAuthorCard() {
    final hasSelected =
        _selectedUserId == null ||
        _availableUsers.any((u) => u.id == _selectedUserId);
    return SectionCard(
      icon: Icons.person_outline,
      title: t(context, 'author'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_availableUsers.isNotEmpty) ...[
            _buildDropdownRow<int?>(
              label: t(context, 'author_account'),
              value: _selectedUserId,
              items: [
                DropdownMenuItem<int?>(
                  value: null,
                  child: Text(t(context, 'please_select')),
                ),
                if (_selectedUserId != null && !hasSelected)
                  DropdownMenuItem<int?>(
                    value: _selectedUserId,
                    child: Text(
                      _currentDetail?.userName?.isNotEmpty == true
                          ? _currentDetail!.userName!
                          : 'ID: $_selectedUserId',
                    ),
                  ),
                ..._availableUsers.map(
                  (u) => DropdownMenuItem<int?>(
                    value: u.id,
                    child: Text(u.username),
                  ),
                ),
              ],
              onChanged: (v) {
                setState(() {
                  _selectedUserId = v;
                  _markDirty();
                });
              },
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: authorNameCtrl,
            decoration: InputDecoration(
              labelText: t(context, 'custom_author_name'),
              helperText: t(context, 'custom_author_name_hint'),
              prefixIcon: const Icon(Icons.badge_outlined, size: 18),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTutorialSettingsCard() {
    return SectionCard(
      icon: Icons.school_outlined,
      title: t(context, 'tutorial_settings_title', fallback: '教程模式专属设置'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: tutorialDifficultyCtrl,
            decoration: InputDecoration(
              labelText: t(context, 'tutorial_difficulty', fallback: '教程难度'),
              hintText: t(
                context,
                'tutorial_difficulty_hint',
                fallback: '如：入门 / 进阶 / 专家',
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: tutorialMinutesCtrl,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: t(
                context,
                'tutorial_duration',
                fallback: '预计学习耗时 (分钟)',
              ),
              hintText: t(context, 'tutorial_duration_hint', fallback: '如：25'),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: tutorialAudienceCtrl,
            decoration: InputDecoration(
              labelText: t(context, 'tutorial_audience', fallback: '适用人群'),
              hintText: t(
                context,
                'tutorial_audience_hint',
                fallback: '如：后端开发工程师 / 初学者',
              ),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: tutorialPrereqsCtrl,
            maxLines: 3,
            decoration: InputDecoration(
              labelText: t(
                context,
                'tutorial_prerequisites',
                fallback: '前置依赖与环境要求 (每行一项)',
              ),
              hintText: t(
                context,
                'tutorial_prerequisites_hint',
                fallback: 'JDK 21+\nDocker 24+\n掌握基本 SQL',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildResourceSettingsCard() {
    return SectionCard(
      icon: Icons.inventory_2_outlined,
      title: t(context, 'resource_settings_title', fallback: '资源模式专属设置'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: resourceVersionCtrl,
                  decoration: InputDecoration(
                    labelText: t(
                      context,
                      'resource_version',
                      fallback: '资源/软件版本',
                    ),
                    hintText: t(
                      context,
                      'resource_version_hint',
                      fallback: '如：v2.5.0',
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: resourceFileSizeCtrl,
                  decoration: InputDecoration(
                    labelText: t(
                      context,
                      'resource_file_size',
                      fallback: '文件大小',
                    ),
                    hintText: t(
                      context,
                      'resource_file_size_hint',
                      fallback: '如：128 MB',
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: resourcePlatformsCtrl,
            decoration: InputDecoration(
              labelText: t(
                context,
                'resource_platforms',
                fallback: '适配平台 (逗号分隔)',
              ),
              hintText: t(
                context,
                'resource_platforms_hint',
                fallback: 'Windows, macOS, Linux, Docker',
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: resourceLicenseCtrl,
                  decoration: InputDecoration(
                    labelText: t(
                      context,
                      'resource_license',
                      fallback: '开源/授权协议',
                    ),
                    hintText: t(
                      context,
                      'resource_license_hint',
                      fallback: '如：MIT / Apache 2.0 / 免费版',
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  controller: resourceOfficialUrlCtrl,
                  decoration: InputDecoration(
                    labelText: t(
                      context,
                      'resource_official_url',
                      fallback: '官网 / 源码主页',
                    ),
                    hintText: t(
                      context,
                      'resource_official_url_hint',
                      fallback: 'https://...',
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: resourceChecksumSha256Ctrl,
            decoration: InputDecoration(
              labelText: t(
                context,
                'resource_checksum',
                fallback: 'SHA-256 完整性哈希',
              ),
              hintText: t(
                context,
                'resource_checksum_hint',
                fallback: '64 位十六进制散列值',
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                t(
                  context,
                  'resource_mirrors_title',
                  fallback: '下载镜像与渠道 (%d)',
                ).replaceAll('%d', resourceMirrors.length.toString()),
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              TextButton.icon(
                icon: const Icon(Icons.add, size: 16),
                label: Text(
                  t(context, 'resource_add_mirror', fallback: '添加镜像'),
                ),
                onPressed: () {
                  setState(() {
                    resourceMirrors.add({
                      'name': '下载通道 ${resourceMirrors.length + 1}',
                      'url': '',
                      'extractionCode': '',
                      'requiresUnlock': false,
                    });
                    _markDirty();
                  });
                },
              ),
            ],
          ),
          for (int i = 0; i < resourceMirrors.length; i++) ...[
            Container(
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          initialValue:
                              resourceMirrors[i]['name']?.toString() ?? '',
                          decoration: InputDecoration(
                            labelText: t(
                              context,
                              'resource_mirror_name',
                              fallback: '镜像名称',
                            ),
                            isDense: true,
                          ),
                          onChanged: (val) {
                            resourceMirrors[i]['name'] = val;
                            _markDirty();
                          },
                        ),
                      ),
                      IconButton(
                        icon: Icon(
                          Icons.delete_outline,
                          size: 18,
                          color: Theme.of(context).colorScheme.error,
                        ),
                        onPressed: () {
                          setState(() {
                            resourceMirrors.removeAt(i);
                            _markDirty();
                          });
                        },
                      ),
                    ],
                  ),
                  TextFormField(
                    initialValue: resourceMirrors[i]['url']?.toString() ?? '',
                    decoration: InputDecoration(
                      labelText: t(
                        context,
                        'resource_mirror_url',
                        fallback: '下载链接 URL',
                      ),
                      isDense: true,
                    ),
                    onChanged: (val) {
                      resourceMirrors[i]['url'] = val;
                      _markDirty();
                    },
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          initialValue:
                              resourceMirrors[i]['extractionCode']
                                  ?.toString() ??
                              '',
                          decoration: InputDecoration(
                            labelText: t(
                              context,
                              'resource_mirror_code',
                              fallback: '提取码 / 解压密码 (可选)',
                            ),
                            isDense: true,
                          ),
                          onChanged: (val) {
                            resourceMirrors[i]['extractionCode'] = val;
                            _markDirty();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Checkbox(
                        value: resourceMirrors[i]['requiresUnlock'] == true,
                        onChanged: (val) {
                          setState(() {
                            resourceMirrors[i]['requiresUnlock'] = val == true;
                            _markDirty();
                          });
                        },
                      ),
                      const Text('跟随文章锁', style: TextStyle(fontSize: 12)),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildRepostPolicyCard() {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final options = _policyOptions();
    final selectedPolicy = options.firstWhere(
      (policy) => policy.code == repostPolicyCode,
      orElse: () => options.first,
    );
    final conditions = _policyConditions(selectedPolicy);

    return SectionCard(
      icon: Icons.copyright_outlined,
      title: t(context, 'repost_policy_card_title'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_isLoadingRepostPolicies)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text(
                t(context, 'repost_policy_loading'),
                style: TextStyle(
                  fontSize: 12,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          KeyedSubtree(
            key: const Key('repostPolicyDropdown'),
            child: _buildDropdownRow<String>(
              label: t(context, 'repost_policy'),
              value: selectedPolicy.code,
              items: options
                  .map(
                    (policy) => DropdownMenuItem<String>(
                      value: policy.code,
                      child: Text(_policyName(policy)),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null || value == repostPolicyCode) return;
                setState(() {
                  repostPolicyCode = value;
                  _isDirty = _checkIfDirty();
                });
              },
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: selectedPolicy.requiresApplication
                  ? Colors.orange.withValues(alpha: isDark ? 0.14 : 0.08)
                  : Colors.green.withValues(alpha: isDark ? 0.14 : 0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selectedPolicy.requiresApplication
                    ? Colors.orange.withValues(alpha: isDark ? 0.42 : 0.3)
                    : Colors.green.withValues(alpha: isDark ? 0.42 : 0.3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  selectedPolicy.requiresApplication
                      ? t(context, 'repost_policy_requires_application')
                      : t(context, 'repost_policy_no_application'),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  _policySummary(selectedPolicy),
                  style: TextStyle(
                    fontSize: 12,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                if (conditions.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  ...conditions.map(
                    (condition) => Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(
                        '• $condition',
                        style: TextStyle(
                          fontSize: 12,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ],
                if (selectedPolicy.licenseUrl != null &&
                    selectedPolicy.licenseUrl!.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  SelectableText(
                    '${t(context, 'repost_policy_link')}: ${selectedPolicy.licenseUrl}',
                    style: TextStyle(
                      fontSize: 11,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildContentDeclarationDropdown({
    required String code,
    required String label,
    String? helpText,
  }) {
    final selected = contentDeclarations.contains(code);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildDropdownRow<bool>(
          label: label,
          value: selected,
          items: const [
            DropdownMenuItem(value: false, child: Text('不声明')),
            DropdownMenuItem(value: true, child: Text('声明')),
          ],
          onChanged: (value) {
            if (value == null || value == selected) {
              return;
            }
            setState(() {
              if (value) {
                contentDeclarations.add(code);
              } else {
                contentDeclarations.remove(code);
              }
              _markDirty();
            });
          },
        ),
        if (helpText != null) ...[
          const SizedBox(height: 4),
          Text(
            helpText,
            style: TextStyle(
              fontSize: 11,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildDropdownRow<T>({
    required String label,
    required T value,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12, color: colorScheme.onSurfaceVariant),
        ),
        const SizedBox(height: 6),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: colorScheme.outlineVariant),
            borderRadius: BorderRadius.circular(8),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              value: value,
              isExpanded: true,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              items: items,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildAiSummaryCard() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colorScheme = Theme.of(context).colorScheme;
    final statusBg = isDark
        ? const Color(0xFF14532D).withValues(alpha: 0.35)
        : Colors.green.shade50;
    final statusBorder = isDark
        ? const Color(0xFF22C55E).withValues(alpha: 0.45)
        : Colors.green.shade200;
    final statusFg = isDark ? const Color(0xFF86EFAC) : Colors.green.shade800;
    return SectionCard(
      icon: Icons.auto_awesome,
      title: t(context, 'ai_summary'),
      headerColor: isDark ? const Color(0xFFFBBF24) : const Color(0xFFC2410C),
      headerBgColor: isDark
          ? const Color(0xFF78350F).withValues(alpha: 0.32)
          : Colors.orange.shade50,
      trailing: Switch(
        value: aiSummaryStatus != 2,
        onChanged: (v) {
          setState(() {
            aiSummaryStatus = v ? 0 : 2;
            _markDirty();
          });
        },
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (aiSummaryStatus != 2) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: statusBg,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: statusBorder),
              ),
              child: Row(
                children: [
                  Icon(Icons.check_circle, size: 16, color: statusFg),
                  const SizedBox(width: 6),
                  Text(
                    aiSummaryStatus == 1
                        ? t(context, 'ai_locked')
                        : t(context, 'ai_auto'),
                    style: TextStyle(
                      fontSize: 12,
                      color: statusFg,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(
                  t(context, 'persistent_summary'),
                  style: TextStyle(
                    fontSize: 12,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                Switch(
                  value: aiSummaryStatus == 1,
                  onChanged: (v) {
                    setState(() {
                      aiSummaryStatus = v ? 1 : 0;
                      _markDirty();
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              t(context, 'ai_summary_content'),
              style: TextStyle(
                fontSize: 12,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              constraints: const BoxConstraints(maxHeight: 150),
              decoration: BoxDecoration(
                border: Border.all(color: colorScheme.outlineVariant),
                borderRadius: BorderRadius.circular(8),
              ),
              child: TextField(
                controller: _currentDetail?.zhAiSummary != null
                    ? TextEditingController(text: _currentDetail!.zhAiSummary)
                    : TextEditingController(),
                maxLines: null,
                minLines: 4,
                decoration: const InputDecoration(
                  filled: false,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  contentPadding: EdgeInsets.all(12),
                ),
                style: const TextStyle(fontSize: 13, height: 1.5),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _currentDetail == null
                        ? null
                        : () async {
                            if (_currentDetail == null) return;
                            try {
                              await widget.api.triggerAiSummary(
                                _currentDetail!.id,
                              );
                              if (mounted) {
                                AdminFeedback.showSnackBar(
                                  context,
                                  SnackBar(
                                    content: Text(
                                      t(context, 'trigger_ai_success'),
                                    ),
                                    backgroundColor: Colors.green,
                                  ),
                                );
                              }
                            } catch (e) {
                              if (mounted) {
                                AdminFeedback.showSnackBar(
                                  context,
                                  SnackBar(
                                    content: Text(
                                      '${t(context, 'trigger_ai_failed')}: $e',
                                    ),
                                    backgroundColor: Colors.red,
                                  ),
                                );
                              }
                            }
                          },
                    icon: const Icon(Icons.auto_awesome, size: 16),
                    label: Text(
                      t(context, 'generate_summary'),
                      style: const TextStyle(fontSize: 12),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFC2410C),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _currentDetail == null
                        ? null
                        : () async {
                            // 保存摘要逻辑
                          },
                    icon: const Icon(Icons.save, size: 16),
                    label: Text(
                      t(context, 'save_summary'),
                      style: const TextStyle(fontSize: 12),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF15803D),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
              ],
            ),
          ] else
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Column(
                  children: [
                    Icon(
                      Icons.visibility_off_outlined,
                      size: 36,
                      color: colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      t(context, 'ai_summary_disabled_status'),
                      style: TextStyle(color: colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  int _categoryDepth(CategoryItem cat, Map<int, CategoryItem> byId) {
    if (cat.path.isNotEmpty) {
      final dotCount = '.'.allMatches(cat.path).length;
      if (dotCount > 0) return dotCount;
    }
    var depth = 0;
    var parentId = cat.parentId;
    final visited = <int>{cat.id};
    while (parentId != null && depth < 6 && visited.add(parentId)) {
      final parent = byId[parentId];
      if (parent == null) break;
      depth++;
      parentId = parent.parentId;
    }
    return depth;
  }

  Future<TaxonomyOption?> _createCategoryInline(String rawName) async {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) return null;
    try {
      final created = await widget.api.createCategory(
        CategoryCreateRequest(
          slug: '',
          name: <String, String>{'zh-cn': trimmed},
        ),
      );
      if (!mounted) return null;
      setState(() {
        if (!_categories.any((cat) => cat.id == created.id)) {
          _categories = [..._categories, created];
        }
        if (!categoryIds.contains(created.id)) {
          categoryIds = [...categoryIds, created.id];
          categoryId = categoryIds.first;
        }
        _markDirty();
      });
      return TaxonomyOption(
        id: created.id,
        label: created.displayName,
        subtitle: created.slug != created.displayName ? created.slug : null,
        searchTerms: [
          ...created.name.values,
          created.displayName,
          created.slug,
        ],
        count: created.postCount,
      );
    } on UnauthorizedException {
      if (mounted) {
        AdminFeedback.error(
          context,
          t(context, 'token_expired', fallback: '登录已过期'),
        );
      }
      return null;
    } catch (e) {
      if (mounted) {
        AdminFeedback.error(context, '${t(context, 'save_failed')}$e');
      }
      return null;
    }
  }

  Future<TaxonomyOption?> _createTagInline(String rawName) async {
    final trimmed = rawName.trim();
    if (trimmed.isEmpty) return null;
    try {
      final created = await widget.api.createTag(
        TagCreateRequest(slug: '', name: <String, String>{'zh-cn': trimmed}),
      );
      if (!mounted) return null;
      setState(() {
        if (!_tags.any((tag) => tag.id == created.id)) {
          _tags = [..._tags, created];
        }
        if (!tagIds.contains(created.id)) {
          tagIds = [...tagIds, created.id];
        }
        _markDirty();
      });
      return TaxonomyOption(
        id: created.id,
        label: created.displayName,
        subtitle: created.slug != created.displayName ? created.slug : null,
        searchTerms: [
          ...created.name.values,
          created.displayName,
          created.slug,
        ],
        count: created.postCount,
      );
    } on UnauthorizedException {
      if (mounted) {
        AdminFeedback.error(
          context,
          t(context, 'token_expired', fallback: '登录已过期'),
        );
      }
      return null;
    } catch (e) {
      if (mounted) {
        AdminFeedback.error(context, '${t(context, 'save_failed')}$e');
      }
      return null;
    }
  }

  Widget _buildCategoryCard() {
    final byId = <int, CategoryItem>{for (final c in _categories) c.id: c};
    final options = _categories.map((cat) {
      final parent = cat.parentId == null ? null : byId[cat.parentId!];
      final subtitle = parent != null
          ? parent.displayName
          : (cat.slug != cat.displayName ? cat.slug : null);
      return TaxonomyOption(
        id: cat.id,
        label: cat.displayName,
        subtitle: subtitle,
        searchTerms: [...cat.name.values, cat.displayName, cat.slug],
        count: cat.postCount,
        depth: _categoryDepth(cat, byId),
      );
    }).toList();

    return SectionCard(
      icon: Icons.category,
      title: t(context, 'category'),
      trailing: categoryIds.isEmpty
          ? null
          : Text(
              '${categoryIds.length}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
      child: TaxonomyMultiPicker(
        options: options,
        selectedIds: categoryIds,
        searchHint: t(
          context,
          'search_or_create_category',
          fallback: '搜索或创建分类...',
        ),
        highlightFirstAsPrimary: true,
        sortByCountWhenIdle: false,
        itemIcon: Icons.folder_outlined,
        onChanged: (next) {
          setState(() {
            categoryIds = next;
            categoryId = categoryIds.isEmpty ? null : categoryIds.first;
            _markDirty();
          });
        },
        onCreate: _createCategoryInline,
      ),
    );
  }

  Widget _buildTagsCard() {
    final options = _tags.map((tag) {
      return TaxonomyOption(
        id: tag.id,
        label: tag.displayName,
        subtitle: tag.slug != tag.displayName ? tag.slug : null,
        searchTerms: [...tag.name.values, tag.displayName, tag.slug],
        count: tag.postCount,
      );
    }).toList();

    return SectionCard(
      icon: Icons.label,
      title: t(context, 'tags'),
      trailing: tagIds.isEmpty
          ? null
          : Text(
              '${tagIds.length}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
      child: TaxonomyMultiPicker(
        options: options,
        selectedIds: tagIds,
        searchHint: t(context, 'search_or_create_tag', fallback: '搜索或创建标签...'),
        highlightFirstAsPrimary: false,
        sortByCountWhenIdle: true,
        itemIcon: Icons.tag,
        onChanged: (next) {
          setState(() {
            tagIds = next;
            _markDirty();
          });
        },
        onCreate: _createTagInline,
      ),
    );
  }

  String _formatDate(DateTime date) {
    return DateTimeFormatter.formatDateTime(context, date);
  }
}

class SectionCard extends StatelessWidget {
  const SectionCard({
    super.key,
    required this.icon,
    required this.title,
    required this.child,
    this.trailing,
    this.headerColor,
    this.headerBgColor,
  });

  final IconData icon;
  final String title;
  final Widget child;
  final Widget? trailing;
  final Color? headerColor;
  final Color? headerBgColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final effectiveHeaderColor =
        headerColor ??
        (isDark ? theme.colorScheme.onSurface : Colors.grey.shade800);
    final effectiveHeaderBgColor =
        headerBgColor ??
        (isDark
            ? theme.colorScheme.surfaceContainerHigh
            : const Color(0xFFF8FAFC));

    return Container(
      decoration: BoxDecoration(
        color: theme.cardTheme.color ?? theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: theme.colorScheme.outlineVariant),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
            decoration: BoxDecoration(
              color: effectiveHeaderBgColor,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
            ),
            child: Row(
              children: [
                Icon(icon, size: 18, color: effectiveHeaderColor),
                const SizedBox(width: 8),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: effectiveHeaderColor,
                  ),
                ),
                if (trailing != null) ...[const Spacer(), trailing!],
              ],
            ),
          ),
          Padding(padding: const EdgeInsets.all(16), child: child),
        ],
      ),
    );
  }
}

class _ContentStatsCard extends StatefulWidget {
  const _ContentStatsCard({
    required this.contentCtrl,
    required this.lastSavedText,
  });

  final TextEditingController contentCtrl;
  final String lastSavedText;

  @override
  State<_ContentStatsCard> createState() => _ContentStatsCardState();
}

class _ContentStatsCardState extends State<_ContentStatsCard> {
  late BuildContext _localContext;

  @override
  void initState() {
    super.initState();
    widget.contentCtrl.addListener(_onContentChanged);
  }

  @override
  void dispose() {
    widget.contentCtrl.removeListener(_onContentChanged);
    super.dispose();
  }

  void _onContentChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    _localContext = context;
    final contentText = widget.contentCtrl.text;
    final characterCount = contentText.length;
    final wordCount = _countWords(contentText);
    final readingTimeMinutes = _estimateReadingTime(wordCount);

    return SectionCard(
      icon: Icons.bar_chart,
      title: t(_localContext, 'content_stats'),
      child: Column(
        children: [
          _buildStatRow(t(_localContext, 'word_count'), wordCount.toString()),
          _buildStatRow(
            t(_localContext, 'character_count'),
            characterCount.toString(),
          ),
          _buildStatRow(
            t(_localContext, 'estimated_reading_time'),
            '$readingTimeMinutes分钟',
          ),
          const Divider(height: 24),
          _buildStatRow(
            t(_localContext, 'last_saved'),
            widget.lastSavedText,
            showBorder: false,
          ),
        ],
      ),
    );
  }

  int _countWords(String text) {
    if (text.isEmpty) return 0;
    final words = text.trim().split(RegExp(r'\s+'));
    return words.where((word) => word.isNotEmpty).length;
  }

  int _estimateReadingTime(int wordCount) {
    if (wordCount == 0) return 0;
    const wordsPerMinute = 200;
    final minutes = wordCount ~/ wordsPerMinute;
    if (minutes < 1 && wordCount > 0) return 1;
    return minutes;
  }

  Widget _buildStatRow(String label, String value, {bool showBorder = true}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: Theme.of(_localContext).colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class MetadataItem extends StatelessWidget {
  const MetadataItem(this.label, this.value, {super.key});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }
}

class _PostTranslationDialog extends StatefulWidget {
  const _PostTranslationDialog({
    required this.api,
    required this.postId,
    required this.currentSlug,
    required this.titles,
    required this.summaries,
    required this.contents,
  });

  final AdminApiClient api;
  final int postId;
  final String currentSlug;
  final Map<String, String> titles;
  final Map<String, String> summaries;
  final Map<String, String> contents;

  @override
  State<_PostTranslationDialog> createState() => _PostTranslationDialogState();
}

class _PostTranslationDialogState extends State<_PostTranslationDialog> {
  static const _customLanguage = '__custom__';
  static const _languagePresets = <String>[
    'zh-cn',
    'en-us',
    'ja-jp',
    'ko-kr',
    'fr-fr',
    'de-de',
    _customLanguage,
  ];

  late final TextEditingController _customTargetController;
  late final TextEditingController _titleController;
  late final TextEditingController _summaryController;
  late final TextEditingController _contentController;
  late final TextEditingController _translatedTitleController;
  late final TextEditingController _translatedSummaryController;
  late final TextEditingController _translatedContentController;
  late final TextEditingController _translatedSlugController;
  late String _sourceLanguage;
  late String _targetLanguage;
  PostTranslationResult? _translation;
  bool _isTranslating = false;
  String _translationProgress = '';

  List<String> get _sourceLanguages {
    final languages = <String>{
      ...widget.titles.keys,
      ...widget.summaries.keys,
      ...widget.contents.keys,
    };
    languages.add('zh-cn');
    return languages.toList()..sort();
  }

  @override
  void initState() {
    super.initState();
    _sourceLanguage = _sourceLanguages.contains('zh-cn')
        ? 'zh-cn'
        : _sourceLanguages.first;
    final existingTargets = _sourceLanguages
        .where((language) => language != _sourceLanguage)
        .toList();
    _targetLanguage = existingTargets.isNotEmpty
        ? existingTargets.first
        : 'en-us';
    if (!_languagePresets.contains(_targetLanguage)) {
      _targetLanguage = _customLanguage;
    }
    _customTargetController = TextEditingController(
      text: _targetLanguage == _customLanguage && existingTargets.isNotEmpty
          ? existingTargets.first
          : '',
    );
    _titleController = TextEditingController();
    _summaryController = TextEditingController();
    _contentController = TextEditingController();
    _translatedTitleController = TextEditingController();
    _translatedSummaryController = TextEditingController();
    _translatedContentController = TextEditingController();
    _translatedSlugController = TextEditingController();
    _loadSourceFields();
  }

  @override
  void dispose() {
    _customTargetController.dispose();
    _titleController.dispose();
    _summaryController.dispose();
    _contentController.dispose();
    _translatedTitleController.dispose();
    _translatedSummaryController.dispose();
    _translatedContentController.dispose();
    _translatedSlugController.dispose();
    super.dispose();
  }

  void _loadSourceFields() {
    _titleController.text = widget.titles[_sourceLanguage] ?? '';
    _summaryController.text = widget.summaries[_sourceLanguage] ?? '';
    _contentController.text = widget.contents[_sourceLanguage] ?? '';
    _translation = null;
  }

  String get _effectiveTargetLanguage {
    if (_targetLanguage == _customLanguage) {
      return _customTargetController.text.trim().toLowerCase().replaceAll(
        '_',
        '-',
      );
    }
    return _targetLanguage;
  }

  Future<void> _translate() async {
    final targetLanguage = _effectiveTargetLanguage;
    if (targetLanguage.isEmpty || targetLanguage == _sourceLanguage) {
      AdminFeedback.showSnackBar(
        context,
        SnackBar(content: Text(t(context, 'translation_invalid_language'))),
      );
      return;
    }
    if (_titleController.text.trim().isEmpty ||
        _contentController.text.trim().isEmpty) {
      AdminFeedback.showSnackBar(
        context,
        SnackBar(content: Text(t(context, 'fill_required_fields'))),
      );
      return;
    }

    setState(() {
      _isTranslating = true;
      _translationProgress = '';
    });
    try {
      final result = await widget.api.translatePostStream(
        widget.postId,
        sourceLanguage: _sourceLanguage,
        targetLanguage: targetLanguage,
        title: _titleController.text,
        summary: _summaryController.text,
        contentMarkdown: _contentController.text,
        onProgress: (message, completedChunks, totalChunks) {
          if (!mounted) return;
          final label = message.isNotEmpty
              ? message
              : (totalChunks > 0 ? '$completedChunks/$totalChunks' : '');
          if (label.isNotEmpty && label != _translationProgress) {
            setState(() => _translationProgress = label);
          }
        },
      );
      if (!mounted) return;
      var slug = result.slug.trim();
      if (slug.isEmpty) {
        // AI providers that do not return a slug still get a URL-safe value
        // derived from the translated title on the server.
        try {
          slug = await widget.api.previewPostSlug(result.title);
        } catch (_) {
          slug = '';
        }
      }
      if (!mounted) return;
      setState(() {
        _translation = result;
        _translatedTitleController.text = result.title;
        _translatedSummaryController.text = result.summary;
        _translatedContentController.text = result.contentMarkdown;
        _translatedSlugController.text = slug;
        _isTranslating = false;
        _translationProgress = '';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isTranslating = false;
        _translationProgress = '';
      });
      AdminFeedback.showSnackBar(
        context,
        SnackBar(content: Text('${t(context, 'translation_failed')}: $error')),
      );
    }
  }

  Future<bool> _confirmOverwrite(PostTranslationResult result) async {
    final oldTitle = widget.titles[result.targetLanguage] ?? '';
    final oldSummary = widget.summaries[result.targetLanguage] ?? '';
    final oldContent = widget.contents[result.targetLanguage] ?? '';
    if (oldTitle.isEmpty && oldSummary.isEmpty && oldContent.isEmpty) {
      return true;
    }

    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(t(dialogContext, 'translation_overwrite_title')),
            content: SizedBox(
              width: 720,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(t(dialogContext, 'translation_overwrite_desc')),
                    const SizedBox(height: 16),
                    _buildDiff(
                      dialogContext,
                      t(dialogContext, 'title'),
                      oldTitle,
                      result.title,
                    ),
                    _buildDiff(
                      dialogContext,
                      t(dialogContext, 'summary'),
                      oldSummary,
                      result.summary,
                    ),
                    _buildDiff(
                      dialogContext,
                      t(dialogContext, 'content'),
                      oldContent,
                      result.contentMarkdown,
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: Text(t(dialogContext, 'cancel')),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: Text(t(dialogContext, 'translation_overwrite')),
              ),
            ],
          ),
        ) ??
        false;
  }

  Widget _buildDiff(
    BuildContext context,
    String label,
    String oldValue,
    String newValue,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _diffPanel(
                  context,
                  t(context, 'translation_existing'),
                  oldValue,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _diffPanel(
                  context,
                  t(context, 'translation_new'),
                  newValue,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _diffPanel(BuildContext context, String label, String value) {
    return Container(
      constraints: const BoxConstraints(maxHeight: 160),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
      child: SingleChildScrollView(
        child: Text('$label\n$value', style: const TextStyle(fontSize: 12)),
      ),
    );
  }

  Future<void> _apply() async {
    if (_translation == null) return;
    final result = PostTranslationResult(
      sourceLanguage: _translation!.sourceLanguage,
      targetLanguage: _translation!.targetLanguage,
      title: _translatedTitleController.text,
      summary: _translatedSummaryController.text,
      contentMarkdown: _translatedContentController.text,
      slug: _translatedSlugController.text.trim(),
    );
    if (!await _confirmOverwrite(result) || !mounted) return;
    String? nextSlug;
    final generatedSlug = result.slug.trim();
    final currentSlug = widget.currentSlug.trim();
    if (generatedSlug.isNotEmpty && generatedSlug != currentSlug) {
      if (currentSlug.isEmpty) {
        nextSlug = generatedSlug;
      } else {
        final replace = await _confirmSlugChange(currentSlug, generatedSlug);
        if (replace && mounted) {
          nextSlug = generatedSlug;
        }
      }
    }
    if (!mounted) return;
    Navigator.pop(context, {
      'targetLanguage': result.targetLanguage,
      'title': result.title,
      'summary': result.summary,
      'contentMarkdown': result.contentMarkdown,
      'slug': ?nextSlug,
    });
  }

  Future<bool> _confirmSlugChange(String currentSlug, String nextSlug) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('同时更新文章 slug？'),
            content: Text(
              currentSlug.isEmpty
                  ? '译文标题生成的 slug 为：\n/post/$nextSlug'
                  : '文章当前 slug 为 /post/$currentSlug，译文标题生成的新 slug 为 /post/$nextSlug。\n'
                        '替换后旧链接会自动 301 跳转到新地址。',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('保留原 slug'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('更新 slug'),
              ),
            ],
          ),
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) {
    final targetHasExisting =
        _effectiveTargetLanguage.isNotEmpty &&
        ((_titlesForTarget[_effectiveTargetLanguage] ?? '').isNotEmpty ||
            (_summariesForTarget[_effectiveTargetLanguage] ?? '').isNotEmpty ||
            (_contentsForTarget[_effectiveTargetLanguage] ?? '').isNotEmpty);
    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.translate),
          const SizedBox(width: 8),
          Expanded(child: Text(t(context, 'multilingual_management'))),
        ],
      ),
      content: SizedBox(
        width: 900,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      key: ValueKey<String>('source-$_sourceLanguage'),
                      initialValue: _sourceLanguage,
                      decoration: InputDecoration(
                        labelText: t(context, 'translation_source_language'),
                      ),
                      items: _sourceLanguages
                          .map(
                            (language) => DropdownMenuItem(
                              value: language,
                              child: Text(language),
                            ),
                          )
                          .toList(),
                      onChanged: _isTranslating
                          ? null
                          : (value) {
                              if (value == null) return;
                              setState(() {
                                _sourceLanguage = value;
                                _loadSourceFields();
                              });
                            },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      key: ValueKey<String>('target-$_targetLanguage'),
                      initialValue: _targetLanguage,
                      decoration: InputDecoration(
                        labelText: t(context, 'translation_target_language'),
                      ),
                      items: _languagePresets
                          .map(
                            (language) => DropdownMenuItem(
                              value: language,
                              child: Text(
                                language == _customLanguage
                                    ? t(context, 'translation_custom_language')
                                    : language,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: _isTranslating
                          ? null
                          : (value) => setState(() {
                              _targetLanguage = value ?? 'en-us';
                              _translation = null;
                            }),
                    ),
                  ),
                ],
              ),
              if (_targetLanguage == _customLanguage)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: TextField(
                    controller: _customTargetController,
                    decoration: InputDecoration(
                      labelText: t(context, 'translation_custom_language_code'),
                      hintText: 'es-ES',
                    ),
                    onChanged: (_) => setState(() => _translation = null),
                  ),
                ),
              if (targetHasExisting)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(
                    t(context, 'translation_existing_warning'),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 16),
              _buildTextField(
                t(context, 'title'),
                _titleController,
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              _buildTextField(
                t(context, 'summary'),
                _summaryController,
                maxLines: 4,
              ),
              const SizedBox(height: 12),
              _buildTextField(
                t(context, 'content'),
                _contentController,
                maxLines: 12,
              ),
              if (_translation != null) ...[
                const SizedBox(height: 16),
                Text(
                  t(context, 'translation_preview'),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TextField(
                    controller: _translatedSlugController,
                    decoration: const InputDecoration(
                      labelText: 'slug',
                      prefixText: '/post/',
                      helperText: '根据译文标题生成；应用时需确认才会替换文章 slug',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                _buildPreviewField(
                  t(context, 'title'),
                  _translatedTitleController,
                ),
                _buildPreviewField(
                  t(context, 'summary'),
                  _translatedSummaryController,
                ),
                _buildPreviewField(
                  t(context, 'content'),
                  _translatedContentController,
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isTranslating ? null : () => Navigator.pop(context),
          child: Text(t(context, 'cancel')),
        ),
        OutlinedButton.icon(
          onPressed: _isTranslating ? null : _translate,
          icon: _isTranslating
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.auto_awesome),
          label: Text(
            _isTranslating && _translationProgress.isNotEmpty
                ? _translationProgress
                : t(context, 'translate_with_ai'),
          ),
        ),
        FilledButton(
          onPressed: _translation == null || _isTranslating ? null : _apply,
          child: Text(t(context, 'translation_apply')),
        ),
      ],
    );
  }

  Map<String, String> get _titlesForTarget => widget.titles;
  Map<String, String> get _summariesForTarget => widget.summaries;
  Map<String, String> get _contentsForTarget => widget.contents;

  Widget _buildTextField(
    String label,
    TextEditingController controller, {
    required int maxLines,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
    );
  }

  Widget _buildPreviewField(String label, TextEditingController controller) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            TextField(
              controller: controller,
              maxLines: label == t(context, 'content') ? 12 : 4,
              decoration: const InputDecoration(border: OutlineInputBorder()),
              onChanged: (_) => setState(() {}),
            ),
          ],
        ),
      ),
    );
  }
}
