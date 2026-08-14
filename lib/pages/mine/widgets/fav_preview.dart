import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/image/network_img_layer.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models_new/fav/fav_detail/data.dart';
import 'package:PiliPlus/models_new/fav/fav_detail/media.dart';
import 'package:PiliPlus/models_new/fav/fav_folder/list.dart';
import 'package:PiliPlus/utils/duration_utils.dart';
import 'package:flutter/material.dart';

class FavPreviewRow extends StatelessWidget {
  const FavPreviewRow({
    super.key,
    required this.folder,
    required this.state,
    required this.isTablet,
    required this.onOpenFolder,
    required this.onOpenItem,
    required this.onRetry,
  });

  final FavFolderInfo folder;
  final LoadingState<FavDetailData>? state;
  final bool isTablet;
  final VoidCallback onOpenFolder;
  final void Function(FavDetailItemModel item, int index) onOpenItem;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (isTablet) {
      return SizedBox(
        height: 132,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(width: 148, child: _FolderEntry(folder, onOpenFolder)),
            const VerticalDivider(width: 20, indent: 8, endIndent: 8),
            Expanded(child: _buildContent(context)),
          ],
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FolderHeader(folder: folder, onTap: onOpenFolder),
        const SizedBox(height: 8),
        _buildContent(context),
      ],
    );
  }

  Widget _buildContent(BuildContext context) {
    return switch (state) {
      null || Loading() => _FavPreviewSkeleton(isTablet: isTablet),
      Error(:final errMsg) => _FavPreviewMessage(
        message: errMsg ?? '加载失败',
        actionLabel: '重试',
        onAction: onRetry,
      ),
      Success(:final response) => _buildSuccess(context, response),
    };
  }

  Widget _buildSuccess(BuildContext context, FavDetailData response) {
    final items = response.medias;
    if (items == null || items.isEmpty) {
      return _FavPreviewMessage(
        message: '收藏夹暂无内容',
        actionLabel: '打开收藏夹',
        onAction: onOpenFolder,
      );
    }
    if (!isTablet) {
      return Column(
        children: [
          for (final (index, item) in items.take(6).indexed)
            _FavVideoPreviewListItem(
              item: item,
              onTap: () => onOpenItem(item, index),
            ),
          TextButton.icon(
            onPressed: onOpenFolder,
            icon: const Icon(Icons.arrow_forward, size: 18),
            label: const Text('查看全部'),
          ),
        ],
      );
    }
    final visibleItems = items.take(8).toList();
    return ListView.separated(
      padding: const EdgeInsets.only(right: 20),
      scrollDirection: Axis.horizontal,
      itemCount: visibleItems.length + 1,
      separatorBuilder: (_, _) => const SizedBox(width: 12),
      itemBuilder: (context, index) {
        if (index == visibleItems.length) {
          return _MoreEntry(onTap: onOpenFolder);
        }
        final item = visibleItems[index];
        return _FavVideoPreviewCard(
          item: item,
          onTap: () => onOpenItem(item, index),
        );
      },
    );
  }
}

class _FavVideoPreviewListItem extends StatelessWidget {
  const _FavVideoPreviewListItem({required this.item, required this.onTap});

  final FavDetailItemModel item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
          child: SizedBox(
            height: 82,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AspectRatio(
                  aspectRatio: Style.aspectRatio16x9,
                  child: _PreviewImage(item: item),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const Spacer(),
                      Text(
                        item.upper?.name ?? '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: colors.outline,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FolderEntry extends StatelessWidget {
  const _FolderEntry(this.folder, this.onTap);

  final FavFolderInfo folder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    return Material(
      color: colors.secondaryContainer.withValues(alpha: 0.45),
      borderRadius: Style.mdRadius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.folder_outlined, color: colors.secondary),
              const Spacer(),
              Text(
                folder.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                '${folder.mediaCount}个内容',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.outline,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FolderHeader extends StatelessWidget {
  const _FolderHeader({required this.folder, required this.onTap});

  final FavFolderInfo folder;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: Style.mdRadius,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
      child: Row(
        children: [
          const Icon(Icons.folder_outlined, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              folder.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          Text(
            '${folder.mediaCount}',
            style: TextStyle(color: ColorScheme.of(context).outline),
          ),
          const SizedBox(width: 4),
          const Icon(Icons.arrow_forward_ios, size: 14),
        ],
      ),
    ),
  );
}

class _FavVideoPreviewCard extends StatelessWidget {
  const _FavVideoPreviewCard({required this.item, required this.onTap});

  final FavDetailItemModel item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    return SizedBox(
      width: 156,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: Style.mdRadius,
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: Style.aspectRatio16x9,
                child: _PreviewImage(item: item),
              ),
              const SizedBox(height: 6),
              Text(
                item.title ?? '',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.bodySmall,
              ),
              const SizedBox(height: 2),
              Text(
                item.upper?.name ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: colors.outline,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PreviewImage extends StatelessWidget {
  const _PreviewImage({required this.item});

  final FavDetailItemModel item;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Stack(
      fit: StackFit.expand,
      children: [
        NetworkImgLayer(
          src: item.cover,
          width: constraints.maxWidth,
          height: constraints.maxHeight,
        ),
        Positioned(
          right: 5,
          bottom: 4,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.68),
              borderRadius: const BorderRadius.all(Radius.circular(4)),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
              child: Text(
                DurationUtils.formatDuration(item.duration),
                style: const TextStyle(color: Colors.white, fontSize: 10),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _MoreEntry extends StatelessWidget {
  const _MoreEntry({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 72,
    child: Center(
      child: IconButton.filledTonal(
        tooltip: '查看全部',
        onPressed: onTap,
        icon: const Icon(Icons.arrow_forward_ios, size: 18),
      ),
    ),
  );
}

class _FavPreviewSkeleton extends StatelessWidget {
  const _FavPreviewSkeleton({required this.isTablet});

  final bool isTablet;

  @override
  Widget build(BuildContext context) {
    final color = ColorScheme.of(context).surfaceContainerHighest;
    if (!isTablet) {
      return Column(
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: 8),
                Text('正在加载收藏内容...'),
              ],
            ),
          ),
          for (var i = 0; i < 3; i++)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
              child: SizedBox(
                height: 82,
                child: Row(
                  children: [
                    AspectRatio(
                      aspectRatio: Style.aspectRatio16x9,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: Style.mdRadius,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(height: 14, color: color),
                          const SizedBox(height: 8),
                          FractionallySizedBox(
                            widthFactor: 0.72,
                            child: Container(height: 14, color: color),
                          ),
                          const Spacer(),
                          FractionallySizedBox(
                            widthFactor: 0.45,
                            child: Container(height: 10, color: color),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    }
    return SizedBox(
      height: 132,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: 3,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (_, _) => SizedBox(
          width: 156,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AspectRatio(
                aspectRatio: Style.aspectRatio16x9,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: Style.mdRadius,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Container(height: 12, width: 130, color: color),
              const SizedBox(height: 6),
              Container(height: 10, width: 82, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

class _FavPreviewMessage extends StatelessWidget {
  const _FavPreviewMessage({
    required this.message,
    required this.actionLabel,
    required this.onAction,
  });

  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          message,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(color: ColorScheme.of(context).outline),
        ),
        TextButton(onPressed: onAction, child: Text(actionLabel)),
      ],
    ),
  );
}
