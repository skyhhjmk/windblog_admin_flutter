part of 'package:windblog_admin_flutter/main.dart';

class AdPosterUploader extends StatefulWidget {
  const AdPosterUploader({
    super.key,
    required this.api,
    required this.imageUrl,
    this.mediaId,
    required this.onChanged,
  });

  final AdminApiClient api;
  final String? imageUrl;
  final int? mediaId;
  final void Function(String? imageUrl, int? mediaId) onChanged;

  @override
  State<AdPosterUploader> createState() => _AdPosterUploaderState();
}

class _AdPosterUploaderState extends State<AdPosterUploader> {
  final _dataUrlController = TextEditingController();
  bool _dragging = false;
  bool _uploading = false;
  double _progress = 0;
  String? _statusText;
  String? _errorText;
  bool _showAdvanced = false;
  String _lastAutoConvertedDataUrl = '';

  @override
  void dispose() {
    _dataUrlController.dispose();
    super.dispose();
  }

  Future<void> _uploadBytes({
    required Uint8List bytes,
    required String fileName,
    required String mimeType,
    String stageLabel = '正在分片上传海报图至媒体库...',
  }) async {
    if (_uploading) return;
    setState(() {
      _uploading = true;
      _progress = 0;
      _statusText = stageLabel;
      _errorText = null;
    });
    try {
      final media = await widget.api.uploadMediaResumable(
        fileName: fileName,
        bytes: bytes,
        mimeType: mimeType,
        onProgress: (p) {
          if (!mounted) return;
          setState(() {
            _progress = p;
            _statusText = '分片上传中 ${(p * 100).round()}%';
          });
        },
      );
      if (!mounted) return;
      widget.onChanged(media.url, media.id);
      setState(() {
        _uploading = false;
        _progress = 1;
        _statusText = '已上传至媒体库 (${media.fileName})';
        _errorText = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _statusText = null;
        _errorText = '上传失败: $e';
      });
    }
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.pickFiles(
      type: FileType.image,
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.first;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) {
      setState(() => _errorText = '无法读取所选图片内容');
      return;
    }
    final mime = _resolveMimeType(file);
    await _uploadBytes(bytes: bytes, fileName: file.name, mimeType: mime);
  }

  Future<void> _pickFromMediaLibrary() async {
    final selected = await showDialog<List<MediaItem>>(
      context: context,
      builder: (context) => Dialog(
        child: SizedBox(
          width: 820,
          height: 580,
          child: MediaLibraryPicker(api: widget.api, imageOnly: true),
        ),
      ),
    );
    if (selected == null || selected.isEmpty || !mounted) return;
    final item = selected.first;
    widget.onChanged(item.url, item.id);
    setState(() {
      _statusText = '已选择媒体库图片 (${item.fileName})';
      _errorText = null;
    });
  }

  Future<void> _handleDrop(DropDoneDetails details) async {
    setState(() => _dragging = false);
    if (details.files.isEmpty) return;
    final first = details.files.first;
    try {
      final bytes = await first.readAsBytes();
      if (bytes.isEmpty) {
        setState(() => _errorText = '拖入的文件为空');
        return;
      }
      final name = first.name.isNotEmpty
          ? first.name
          : 'ad_poster_${DateTime.now().millisecondsSinceEpoch}.png';
      final lower = name.toLowerCase();
      final mime = lower.endsWith('.jpg') || lower.endsWith('.jpeg')
          ? 'image/jpeg'
          : lower.endsWith('.webp')
          ? 'image/webp'
          : lower.endsWith('.gif')
          ? 'image/gif'
          : lower.endsWith('.svg')
          ? 'image/svg+xml'
          : 'image/png';
      await _uploadBytes(bytes: bytes, fileName: name, mimeType: mime);
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorText = '读取拖入文件失败: $e');
    }
  }

  Future<void> _convertAndUploadDataUrl(String raw) async {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      setState(() => _errorText = '请先粘贴 base64 编码的 Data URL');
      return;
    }
    final decoded = AdPromoParser.decodeBase64ImageDataUrl(trimmed);
    if (decoded == null) {
      setState(
        () => _errorText =
            'Data URL 格式无效，请粘贴以 data:image/...;base64, 开头的完整字符串',
      );
      return;
    }
    _lastAutoConvertedDataUrl = trimmed;
    await _uploadBytes(
      bytes: decoded.bytes,
      fileName: decoded.fileName,
      mimeType: decoded.mimeType,
      stageLabel: '正在将 Data URL 转换并分片上传至媒体库...',
    );
    if (mounted && _errorText == null) {
      _dataUrlController.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasImage = widget.imageUrl != null && widget.imageUrl!.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropTarget(
          enable: !_uploading,
          onDragEntered: (_) => setState(() => _dragging = true),
          onDragExited: (_) => setState(() => _dragging = false),
          onDragDone: _handleDrop,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _dragging
                    ? theme.colorScheme.primary
                    : theme.colorScheme.outlineVariant,
                width: _dragging ? 2 : 1,
              ),
              color: _dragging
                  ? theme.colorScheme.primaryContainer.withValues(alpha: 0.28)
                  : theme.colorScheme.surfaceContainerLowest,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (hasImage) ...[
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          height: 150,
                          width: double.infinity,
                          color: theme.colorScheme.surfaceContainerHighest,
                          child: Image.network(
                            widget.api.normalizeUrl(widget.imageUrl!),
                            fit: BoxFit.contain,
                            errorBuilder: (_, _, _) => const Center(
                              child: Icon(Icons.broken_image_outlined, size: 36),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 6,
                        right: 6,
                        child: IconButton.filledTonal(
                          tooltip: '移除海报图',
                          onPressed: _uploading
                              ? null
                              : () => widget.onChanged(null, null),
                          icon: const Icon(Icons.close, size: 18),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                ] else ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(
                      children: [
                        Icon(
                          _dragging
                              ? Icons.file_download_outlined
                              : Icons.cloud_upload_outlined,
                          size: 32,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _dragging
                              ? '松开鼠标立即上传海报图'
                              : '拖拽海报图到此处，或点击下方按钮一键上传（分片直传媒体库）',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.tonalIcon(
                      onPressed: _uploading ? null : _pickFile,
                      icon: const Icon(Icons.upload_file_outlined, size: 18),
                      label: const Text('一键上传海报图'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _uploading ? null : _pickFromMediaLibrary,
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: const Text('从媒体库选择'),
                    ),
                    TextButton.icon(
                      onPressed: () =>
                          setState(() => _showAdvanced = !_showAdvanced),
                      icon: Icon(
                        _showAdvanced
                            ? Icons.expand_less
                            : Icons.tune_outlined,
                        size: 18,
                      ),
                      label: Text(_showAdvanced ? '收起高级' : '高级 (Data URL)'),
                    ),
                  ],
                ),
                if (_uploading) ...[
                  const SizedBox(height: 10),
                  LinearProgressIndicator(value: _progress > 0 ? _progress : null),
                ],
                if (_statusText != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _statusText!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
                if (_errorText != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _errorText!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                ],
                if (_showAdvanced) ...[
                  const Divider(height: 22),
                  Text(
                    '手动填写 Base64 Data URL（粘贴后自动解码并分片上传到媒体库）',
                    style: theme.textTheme.labelMedium,
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _dataUrlController,
                    maxLines: 3,
                    minLines: 2,
                    enabled: !_uploading,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      isDense: true,
                      hintText: 'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAA...',
                    ),
                    onChanged: (value) {
                      final trimmed = value.trim();
                      if (trimmed.length > 40 &&
                          trimmed != _lastAutoConvertedDataUrl &&
                          AdPromoParser.isBase64ImageDataUrl(trimmed)) {
                        _convertAndUploadDataUrl(trimmed);
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.icon(
                      onPressed: _uploading
                          ? null
                          : () => _convertAndUploadDataUrl(
                              _dataUrlController.text,
                            ),
                      icon: const Icon(Icons.auto_fix_high, size: 16),
                      label: const Text('转换并上传至媒体库'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
