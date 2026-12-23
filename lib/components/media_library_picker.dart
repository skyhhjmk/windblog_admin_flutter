part of 'package:windblog_admin_flutter/main.dart';

class MediaLibraryPicker extends StatefulWidget {
  const MediaLibraryPicker({
    super.key,
    required this.api,
    this.onSelected,
    this.multiSelect = false,
    this.imageOnly = false,
    this.mediaTypeFilter,
  });

  final AdminApiClient api;
  final Function(List<MediaItem>)? onSelected;
  final bool multiSelect;
  final bool imageOnly;

  /// Optional backend media_type filter: 0 = image, 1 = video, 2 = file.
  final int? mediaTypeFilter;

  int? get effectiveMediaTypeFilter =>
      mediaTypeFilter ?? (imageOnly ? 0 : null);

  @override
  State<MediaLibraryPicker> createState() => _MediaLibraryPickerState();
}

class _MediaLibraryPickerState extends State<MediaLibraryPicker> {
  MediaListResult? mediaResult;
  bool loading = true;
  int page = 1;
  final Set<int> selectedIds = {};
  final List<MediaItem> selectedItems = [];

  @override
  void initState() {
    super.initState();
    _loadMedia();
  }

  Future<void> _loadMedia() async {
    setState(() => loading = true);
    try {
      mediaResult = await widget.api.listMedia(
        page: page,
        pageSize: 20,
        mediaType: widget.effectiveMediaTypeFilter,
      );
    } catch (e) {
      if (mounted) {
        AdminFeedback.showSnackBar(
          context,
          SnackBar(content: Text('加载媒体失败: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void _toggleSelection(MediaItem item) {
    setState(() {
      if (selectedIds.contains(item.id)) {
        selectedIds.remove(item.id);
        selectedItems.removeWhere((i) => i.id == item.id);
      } else {
        if (!widget.multiSelect) {
          selectedIds.clear();
          selectedItems.clear();
        }
        selectedIds.add(item.id);
        selectedItems.add(item);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: loading
              ? const Center(child: CircularProgressIndicator())
              : _buildGrid(),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.all(8.0),
          child: Row(
            children: [
              Text('第 $page 页 / 共 ${mediaResult?.total ?? 0} 条'),
              const Spacer(),
              IconButton(
                onPressed: page <= 1
                    ? null
                    : () {
                        setState(() => page--);
                        _loadMedia();
                      },
                icon: const Icon(Icons.chevron_left),
              ),
              IconButton(
                onPressed: (mediaResult?.total ?? 0) <= page * 20
                    ? null
                    : () {
                        setState(() => page++);
                        _loadMedia();
                      },
                icon: const Icon(Icons.chevron_right),
              ),
              const SizedBox(width: 8),
              FilledButton(
                onPressed: selectedItems.isEmpty
                    ? null
                    : () {
                        widget.onSelected?.call(selectedItems);
                        Navigator.of(context).pop(selectedItems);
                      },
                child: Text(
                  widget.multiSelect ? '选择 (${selectedItems.length})' : '确定选择',
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildGrid() {
    final filter = widget.effectiveMediaTypeFilter;
    final items = (mediaResult?.items ?? []).where((item) {
      if (filter == 0) return item.isImage;
      if (filter == 1) return item.isVideo;
      return true;
    }).toList();
    if (items.isEmpty) {
      return const Center(child: Text('未找到媒体文件'));
    }

    return GridView.builder(
      padding: const EdgeInsets.all(16),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1,
      ),
      itemCount: items.length,
      itemBuilder: (context, index) {
        final item = items[index];
        final isSelected = selectedIds.contains(item.id);
        return InkWell(
          onTap: item.needsAuthorizedPreview
              ? () =>
                    MediaDetailDialog.show(context, item: item, api: widget.api)
              : () => _toggleSelection(item),
          child: Container(
            decoration: BoxDecoration(
              border: Border.all(
                color: isSelected
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.outlineVariant,
                width: isSelected ? 3 : 1,
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (item.needsAuthorizedPreview)
                  _protectedImageBadge(context)
                else if (item.isImage)
                  _ProgressiveImage(
                    previewUrl: item.previewUrl,
                    thumbnailUrl: item.thumbnailUrl,
                    fallbackUrl: item.url,
                    width: double.infinity,
                    height: double.infinity,
                    fit: BoxFit.cover,
                    api: widget.api,
                  )
                else if (item.isVideo)
                  Stack(
                    fit: StackFit.expand,
                    children: [
                      if ((item.coverUrl ??
                              item.thumbnailUrl ??
                              item.previewUrl) !=
                          null)
                        _ProgressiveImage(
                          previewUrl: item.coverUrl ?? item.previewUrl,
                          thumbnailUrl: item.thumbnailUrl ?? item.coverUrl,
                          fallbackUrl:
                              item.coverUrl ??
                              item.thumbnailUrl ??
                              item.previewUrl ??
                              '',
                          width: double.infinity,
                          height: double.infinity,
                          fit: BoxFit.cover,
                          api: widget.api,
                        )
                      else
                        Container(
                          color: Colors.black87,
                          child: const Center(
                            child: Icon(
                              Icons.videocam_outlined,
                              size: 36,
                              color: Colors.white70,
                            ),
                          ),
                        ),
                      const Center(
                        child: CircleAvatar(
                          radius: 16,
                          backgroundColor: Colors.black54,
                          child: Icon(
                            Icons.play_arrow,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  const Center(child: Icon(Icons.insert_drive_file, size: 40)),
                if (isSelected)
                  Positioned(
                    top: 4,
                    right: 4,
                    child: CircleAvatar(
                      radius: 12,
                      backgroundColor: Theme.of(context).colorScheme.primary,
                      child: Icon(
                        Icons.check,
                        size: 16,
                        color: Theme.of(context).colorScheme.onPrimary,
                      ),
                    ),
                  ),
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 2,
                    ),
                    color: Colors.black54,
                    child: Text(
                      item.fileName,
                      style: const TextStyle(color: Colors.white, fontSize: 10),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
