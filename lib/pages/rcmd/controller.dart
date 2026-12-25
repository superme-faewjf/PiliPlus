import 'dart:collection';

import 'package:PiliPlus/http/loading_state.dart';
import 'package:PiliPlus/http/video.dart';
import 'package:PiliPlus/models/model_rec_video_item.dart';
import 'package:PiliPlus/pages/common/common_list_controller.dart';
import 'package:PiliPlus/utils/recommend_filter.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';
import 'package:flutter_smart_dialog/flutter_smart_dialog.dart';
import 'package:get/get.dart';

class RcmdController
    extends
        CommonListController<
          List<BaseRcmdVideoItemModel>,
          BaseRcmdVideoItemModel
        > {
  static const int _minBatchSize = 10;
  static const int _maxSupplementAttempts = 4;
  static const int _maxSeenKeys = 600;

  late bool enableSaveLastData = Pref.enableSaveLastData;
  final bool appRcmd = Pref.appRcmd;
  late bool dedupRcmd = Pref.dedupRcmd;

  int? lastRefreshAt;
  late bool savedRcmdTip = Pref.savedRcmdTip;

  int _freshIdx = 0;
  final LinkedHashSet<String> _seenKeys = LinkedHashSet<String>();

  /// 本次会话累计已拦截/过滤条数（投流、竖屏、规则、去重）
  final RxInt filteredCount = 0.obs;

  /// 推荐页快捷栏显隐及快捷开关状态
  final RxBool showQuickBar = Pref.showRcmdQuickBar.obs;
  final RxBool blockPromoted = RecommendFilter.blockPromotedVideo.obs;
  final RxBool blockVertical = RecommendFilter.blockVerticalVideo.obs;
  final RxBool onlyAv = RecommendFilter.blockNonAvInRcmd.obs;

  @override
  bool get isEnd => false;

  @override
  void onInit() {
    super.onInit();
    page = 0;
    _freshIdx = 0;
    queryData();
  }

  String _itemKey(BaseRcmdVideoItemModel item) {
    if (item.bvid != null && item.bvid!.isNotEmpty) {
      return 'bv_${item.bvid}';
    }
    if (item.aid != null && item.aid! > 0) {
      return 'av_${item.aid}';
    }
    return '${item.goto}_${item.param ?? item.uri ?? item.title}';
  }

  void _recordSeenKey(String key) {
    _seenKeys.add(key);
    while (_seenKeys.length > _maxSeenKeys) {
      _seenKeys.remove(_seenKeys.first);
    }
  }

  @override
  Future<LoadingState<List<BaseRcmdVideoItemModel>>> customGetData() async {
    final List<BaseRcmdVideoItemModel> combined = <BaseRcmdVideoItemModel>[];
    final Set<String> batchKeys = <String>{};
    int batchFiltered = 0;
    Error? lastError;

    for (int attempt = 0; attempt < _maxSupplementAttempts; attempt++) {
      final currentIdx = _freshIdx++;
      int singleFiltered = 0;
      final LoadingState<List<BaseRcmdVideoItemModel>> res = appRcmd
          ? await VideoHttp.rcmdVideoListApp(
              freshIdx: currentIdx,
              onFiltered: (count) => singleFiltered = count,
            )
          : await VideoHttp.rcmdVideoList(
              freshIdx: currentIdx,
              ps: 20,
              onFiltered: (count) => singleFiltered = count,
            );

      if (res case Success(:final response)) {
        batchFiltered += singleFiltered;
        for (final item in response) {
          final key = _itemKey(item);
          if (batchKeys.contains(key)) {
            batchFiltered++;
            continue;
          }
          if (dedupRcmd && _seenKeys.contains(key)) {
            batchFiltered++;
            continue;
          }
          batchKeys.add(key);
          if (dedupRcmd) {
            _recordSeenKey(key);
          }
          combined.add(item);
        }
        if (combined.length >= _minBatchSize) {
          break;
        }
      } else if (res case Error()) {
        lastError = res;
        break;
      }
    }

    if (batchFiltered > 0) {
      filteredCount.value += batchFiltered;
    }

    if (combined.isEmpty) {
      if (lastError != null) {
        return lastError;
      }
      if (enableSaveLastData &&
          page == 0 &&
          loadingState.value.dataOrNull?.isNotEmpty == true) {
        SmartDialog.showToast('本批新推荐均已被过滤或去重，可稍后再试');
        return const Error('本批新推荐均已被过滤或去重');
      }
    }

    return Success(combined);
  }

  @override
  bool handleError(String? errMsg) {
    return enableSaveLastData &&
        loadingState.value.dataOrNull?.isNotEmpty == true;
  }

  @override
  void handleListResponse(List<BaseRcmdVideoItemModel> dataList) {
    if (enableSaveLastData && page == 0) {
      if (loadingState.value case Success(:final response)) {
        if (response != null && response.isNotEmpty) {
          if (savedRcmdTip) {
            lastRefreshAt = dataList.length;
          }
          final existingKeys = dataList.map(_itemKey).toSet();
          final Iterable<BaseRcmdVideoItemModel> previous =
              response.length > 200 ? response.take(50) : response;
          for (final item in previous) {
            if (existingKeys.add(_itemKey(item))) {
              dataList.add(item);
            }
          }
        }
      }
    }
  }

  /// 同步推荐过滤设置状态（从设置页修改后调用）
  void syncFilterFlags() {
    blockPromoted.value = RecommendFilter.blockPromotedVideo;
    blockVertical.value = RecommendFilter.blockVerticalVideo;
    onlyAv.value = RecommendFilter.blockNonAvInRcmd;
    showQuickBar.value = Pref.showRcmdQuickBar;
    dedupRcmd = Pref.dedupRcmd;
  }

  Future<void> toggleBlockPromoted() async {
    final next = !blockPromoted.value;
    blockPromoted.value = next;
    RecommendFilter.blockPromotedVideo = next;
    await GStorage.setting.put(SettingBoxKey.blockPromotedVideo, next);
    if (next) {
      reapplyFilter();
    }
    SmartDialog.showToast(next ? '已开启屏蔽投流视频' : '已关闭屏蔽投流视频');
  }

  Future<void> toggleBlockVertical() async {
    final next = !blockVertical.value;
    blockVertical.value = next;
    RecommendFilter.blockVerticalVideo = next;
    await GStorage.setting.put(SettingBoxKey.blockVerticalVideo, next);
    if (next) {
      reapplyFilter();
    }
    SmartDialog.showToast(next ? '已开启屏蔽竖屏视频' : '已关闭屏蔽竖屏视频');
  }

  Future<void> toggleOnlyAv() async {
    final next = !onlyAv.value;
    onlyAv.value = next;
    RecommendFilter.blockNonAvInRcmd = next;
    await GStorage.setting.put(SettingBoxKey.blockNonAvInRcmd, next);
    if (next) {
      reapplyFilter();
    }
    SmartDialog.showToast(next ? '已开启仅显示普通视频' : '已关闭仅显示普通视频');
  }

  /// 规则变更后即时过滤当前列表，并同步维护 lastRefreshAt 索引
  void reapplyFilter() {
    if (loadingState.value case Success(:final response)) {
      if (response == null || response.isEmpty) return;
      final removedBeforeTip = _removeWhereWithTipUpdate(response, (item) {
        if (RecommendFilter.blockNonAvInRcmd && item.goto != 'av') {
          return true;
        }
        if (VideoHttp.enableFilter &&
            item.tname != null &&
            VideoHttp.zoneRegExp.hasMatch(item.tname!)) {
          return true;
        }
        return RecommendFilter.filter(item);
      });
      if (removedBeforeTip > 0) {
        filteredCount.value += removedBeforeTip;
        loadingState.refresh();
        if (response.length < 6) {
          onLoadMore();
        }
      }
    }
  }

  /// 一键移除当前推荐列表中指定 UP 主的所有视频
  void removeByUpName(String upName) {
    if (upName.isEmpty) return;
    if (loadingState.value case Success(:final response)) {
      if (response == null || response.isEmpty) return;
      final removed = _removeWhereWithTipUpdate(
        response,
        (item) => item.owner.name == upName,
      );
      if (removed > 0) {
        filteredCount.value += removed;
        loadingState.refresh();
      }
    }
  }

  /// 一键移除当前推荐列表中指定分区的所有视频
  void removeByZone(String zone) {
    if (zone.isEmpty) return;
    if (loadingState.value case Success(:final response)) {
      if (response == null || response.isEmpty) return;
      final removed = _removeWhereWithTipUpdate(
        response,
        (item) => item.tname == zone,
      );
      if (removed > 0) {
        filteredCount.value += removed;
        loadingState.refresh();
      }
    }
  }

  int _removeWhereWithTipUpdate(
    List<BaseRcmdVideoItemModel> list,
    bool Function(BaseRcmdVideoItemModel item) test,
  ) {
    int removed = 0;
    int tip = lastRefreshAt ?? -1;
    for (int i = list.length - 1; i >= 0; i--) {
      if (test(list[i])) {
        list.removeAt(i);
        removed++;
        if (tip > i) {
          tip--;
        }
      }
    }
    if (lastRefreshAt != null) {
      lastRefreshAt = tip > 0 && tip < list.length ? tip : null;
    }
    return removed;
  }

  Future<void> clearSeenAndRefresh() {
    _seenKeys.clear();
    return onRefresh();
  }

  @override
  Future<void> onRefresh() {
    page = 0;
    _freshIdx = 0;
    isEnd = false;
    return queryData();
  }
}
