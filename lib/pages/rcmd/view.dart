import 'package:PiliPlus/common/skeleton/video_card_v.dart';
import 'package:PiliPlus/common/style.dart';
import 'package:PiliPlus/common/widgets/flutter/refresh_indicator.dart';
import 'package:PiliPlus/common/widgets/loading_widget/http_error.dart';
import 'package:PiliPlus/common/widgets/native_top_spacer.dart';
import 'package:PiliPlus/common/widgets/video_card/video_card_v.dart';
import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/models/common/setting_type.dart';
import 'package:PiliPlus/models/model_rec_video_item.dart';
import 'package:PiliPlus/pages/rcmd/controller.dart';
import 'package:PiliPlus/pages/setting/common_setting.dart';
import 'package:PiliPlus/utils/grid.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';
import 'package:os_type/os_type.dart';

class RcmdPage extends StatefulWidget {
  const RcmdPage({super.key});

  @override
  State<RcmdPage> createState() => _RcmdPageState();
}

class _RcmdPageState extends State<RcmdPage>
    with AutomaticKeepAliveClientMixin {
  final RcmdController controller = Get.put(RcmdController());

  @override
  void initState() {
    super.initState();
    controller.scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (!controller.scrollController.hasClients || controller.isLoading) return;
    final position = controller.scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 1000) {
      SchedulerBinding.instance.addPostFrameCallback(
        (_) => controller.onLoadMore(),
      );
    }
  }

  @override
  void dispose() {
    controller.scrollController.removeListener(_onScroll);
    super.dispose();
  }

  @override
  bool get wantKeepAlive => true;

  void _openRecommendSetting() {
    Get.to(
      () => const CommonSetting(settingType: SettingType.recommendSetting),
    );
  }

  void _removeItem(BaseRcmdVideoItemModel item) {
    final list = controller.loadingState.value.dataOrNull;
    if (list == null) return;
    final idx = list.indexOf(item);
    if (idx == -1) return;
    list.removeAt(idx);
    if (controller.lastRefreshAt != null) {
      if (idx < controller.lastRefreshAt!) {
        controller.lastRefreshAt = controller.lastRefreshAt! - 1;
      }
      if (controller.lastRefreshAt! <= 0 ||
          controller.lastRefreshAt! >= list.length) {
        controller.lastRefreshAt = null;
      }
    }
    controller.loadingState.refresh();
  }

  Widget _buildQuickChip({
    required ColorScheme colorScheme,
    required IconData icon,
    required String label,
    bool active = false,
    required VoidCallback onTap,
    VoidCallback? onLongPress,
  }) {
    final bgColor = active
        ? colorScheme.secondaryContainer
        : colorScheme.surfaceContainerHighest.withValues(alpha: 0.6);
    final fgColor = active
        ? colorScheme.onSecondaryContainer
        : colorScheme.onSurfaceVariant;
    const borderRadius = BorderRadius.all(Radius.circular(16));
    return Material(
      color: bgColor,
      borderRadius: borderRadius,
      child: InkWell(
        borderRadius: borderRadius,
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 4,
            children: [
              Icon(icon, size: 14, color: fgColor),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: fgColor,
                  fontWeight: active ? FontWeight.w500 : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickBar(ColorScheme colorScheme) {
    return Obx(() {
      if (!controller.showQuickBar.value) {
        return const SliverToBoxAdapter();
      }
      final filtered = controller.filteredCount.value;
      return SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(top: Style.cardSpace),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: 8,
              children: [
                _buildQuickChip(
                  colorScheme: colorScheme,
                  icon: Icons.shield_outlined,
                  label: '去投流',
                  active: controller.blockPromoted.value,
                  onTap: controller.toggleBlockPromoted,
                ),
                _buildQuickChip(
                  colorScheme: colorScheme,
                  icon: Icons.crop_landscape,
                  label: '去竖屏',
                  active: controller.blockVertical.value,
                  onTap: controller.toggleBlockVertical,
                ),
                _buildQuickChip(
                  colorScheme: colorScheme,
                  icon: Icons.smart_display_outlined,
                  label: '仅视频',
                  active: controller.onlyAv.value,
                  onTap: controller.toggleOnlyAv,
                ),
                _buildQuickChip(
                  colorScheme: colorScheme,
                  icon: Icons.refresh,
                  label: '换一批',
                  onTap: () => controller
                    ..animateToTop()
                    ..onRefresh(),
                  onLongPress: () {
                    SmartDialog.showToast('已清空去重记录并刷新');
                    controller
                      ..animateToTop()
                      ..clearSeenAndRefresh();
                  },
                ),
                if (filtered > 0)
                  _buildQuickChip(
                    colorScheme: colorScheme,
                    icon: Icons.filter_alt_outlined,
                    label: '已拦截 $filtered',
                    onTap: _openRecommendSetting,
                  ),
                _buildQuickChip(
                  colorScheme: colorScheme,
                  icon: Icons.tune,
                  label: '过滤设置',
                  onTap: _openRecommendSetting,
                ),
              ],
            ),
          ),
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final colorScheme = ColorScheme.of(context);
    return Container(
      clipBehavior: OS.isHarmony ? Clip.none : Clip.hardEdge,
      margin: const EdgeInsets.symmetric(horizontal: Style.safeSpace),
      decoration: const BoxDecoration(borderRadius: Style.mdRadius),
      child: refreshIndicator(
        onRefresh: controller.onRefresh,
        child: CustomScrollView(
          controller: controller.scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          cacheExtent: 800,
          slivers: [
            // 原生顶栏启用时顶部的可滚动留白（内容可滑入顶栏下方重合）
            const NativeTopSpacer(),
            _buildQuickBar(colorScheme),
            SliverPadding(
              padding: const .only(top: Style.cardSpace, bottom: 100),
              sliver: Obx(
                () => _buildBody(colorScheme, controller.loadingState.value),
              ),
            ),
          ],
        ),
      ),
    );
  }

  late final gridDelegate = SliverGridDelegateWithExtentAndRatio(
    mainAxisSpacing: Style.cardSpace,
    crossAxisSpacing: Style.cardSpace,
    maxCrossAxisExtent: Pref.recommendCardWidth,
    childAspectRatio: Style.aspectRatio,
    mainAxisExtent: MediaQuery.textScalerOf(context).scale(90),
  );

  Widget _buildBody(
    ColorScheme colorScheme,
    LoadingState<List<BaseRcmdVideoItemModel>?> loadingState,
  ) {
    return switch (loadingState) {
      Loading() => _buildSkeleton,
      Success(:final response) =>
        response != null && response.isNotEmpty
            ? SliverGrid.builder(
                gridDelegate: gridDelegate,
                itemBuilder: (context, index) {
                  if (controller.lastRefreshAt != null) {
                    if (controller.lastRefreshAt == index) {
                      return GestureDetector(
                        onTap: () => controller
                          ..animateToTop()
                          ..onRefresh(),
                        child: Card(
                          child: Container(
                            alignment: Alignment.center,
                            padding: const .symmetric(horizontal: 10),
                            child: Text(
                              '上次看到这里\n点击刷新',
                              textAlign: .center,
                              style: TextStyle(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ),
                      );
                    }
                    final actualIndex = index > controller.lastRefreshAt!
                        ? index - 1
                        : index;
                    final item = response[actualIndex];
                    return VideoCardV(
                      key: ValueKey(
                        '${item.goto}_${item.bvid ?? item.param ?? item.uri}',
                      ),
                      videoItem: item,
                      onRemove: () => _removeItem(item),
                    );
                  } else {
                    final item = response[index];
                    return VideoCardV(
                      key: ValueKey(
                        '${item.goto}_${item.bvid ?? item.param ?? item.uri}',
                      ),
                      videoItem: item,
                      onRemove: () => _removeItem(item),
                    );
                  }
                },
                itemCount: controller.lastRefreshAt != null
                    ? response.length + 1
                    : response.length,
              )
            : HttpError(onReload: controller.onReload),
      Error(:final errMsg) => HttpError(
        errMsg: errMsg,
        onReload: controller.onReload,
      ),
    };
  }

  Widget get _buildSkeleton => SliverGrid.builder(
    gridDelegate: gridDelegate,
    itemBuilder: (context, index) => const VideoCardVSkeleton(),
    itemCount: 10,
  );
}
