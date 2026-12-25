import 'package:PiliPlus/http/video.dart';
import 'package:PiliPlus/pages/rcmd/controller.dart';
import 'package:PiliPlus/pages/setting/models/model.dart';
import 'package:PiliPlus/utils/recommend_filter.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

void _syncRcmdFilter({bool reapply = true}) {
  try {
    if (Get.isRegistered<RcmdController>()) {
      final ctr = Get.find<RcmdController>()..syncFilterFlags();
      if (reapply) {
        ctr.reapplyFilter();
      }
    }
  } catch (e) {
    if (kDebugMode) debugPrint('$e');
  }
}

List<SettingsModel> get recommendSettings => [
  const SwitchModel(
    title: '首页使用app端推荐',
    subtitle: '若web端推荐不太符合预期，可尝试切换至app端推荐',
    leading: Icon(Icons.model_training_outlined),
    setKey: SettingBoxKey.appRcmd,
    defaultVal: true,
    needReboot: true,
  ),
  SwitchModel(
    title: '屏蔽投流/推广视频',
    subtitle: '屏蔽起飞、创作推广、商业广告、带货推广等投流内容（作用于推荐、热门、排行榜、相关视频）',
    leading: const Icon(Icons.shield_outlined),
    setKey: SettingBoxKey.blockPromotedVideo,
    defaultVal: true,
    onChanged: (value) {
      RecommendFilter.blockPromotedVideo = value;
      _syncRcmdFilter(reapply: value);
    },
  ),
  SwitchModel(
    title: '屏蔽竖屏视频',
    subtitle: '屏蔽竖屏/Story短视频（作用于推荐、相关视频、热门、排行榜）',
    leading: const Icon(Icons.crop_landscape),
    setKey: SettingBoxKey.blockVerticalVideo,
    defaultVal: true,
    onChanged: (value) {
      RecommendFilter.blockVerticalVideo = value;
      _syncRcmdFilter(reapply: value);
    },
  ),
  SwitchModel(
    title: '仅显示普通视频（屏蔽非视频卡片）',
    subtitle: '屏蔽App首页推荐中的直播、番剧、动态图文、课堂等非普通视频卡片',
    leading: const Icon(Icons.smart_display_outlined),
    setKey: SettingBoxKey.blockNonAvInRcmd,
    defaultVal: false,
    onChanged: (value) {
      RecommendFilter.blockNonAvInRcmd = value;
      _syncRcmdFilter(reapply: value);
    },
  ),
  SwitchModel(
    title: '屏蔽充电专属视频',
    subtitle: '过滤掉需要充电解锁的专属视频',
    leading: const Icon(Icons.bolt_outlined),
    setKey: SettingBoxKey.blockChargingVideo,
    defaultVal: false,
    onChanged: (value) {
      RecommendFilter.blockChargingVideo = value;
      _syncRcmdFilter(reapply: value);
    },
  ),
  SwitchModel(
    title: '推荐流自动去重',
    subtitle: '过滤本次会话中已出现过的重复视频，并在强过滤时自动补齐推荐列表',
    leading: const Icon(Icons.filter_none),
    setKey: SettingBoxKey.dedupRcmd,
    defaultVal: true,
    onChanged: (value) {
      try {
        if (Get.isRegistered<RcmdController>()) {
          Get.find<RcmdController>().dedupRcmd = value;
        }
      } catch (e) {
        if (kDebugMode) debugPrint('$e');
      }
    },
  ),
  SwitchModel(
    title: '推荐页显示快捷过滤栏',
    subtitle: '在首页推荐顶部显示去投流、去竖屏、仅视频、换一批与拦截统计快捷栏',
    leading: const Icon(Icons.tune),
    setKey: SettingBoxKey.showRcmdQuickBar,
    defaultVal: true,
    onChanged: (value) {
      try {
        if (Get.isRegistered<RcmdController>()) {
          Get.find<RcmdController>().showQuickBar.value = value;
        }
      } catch (e) {
        if (kDebugMode) debugPrint('$e');
      }
    },
  ),
  SwitchModel(
    title: '保留首页推荐刷新',
    subtitle: '下拉刷新时保留上次内容',
    leading: const Icon(Icons.refresh),
    setKey: SettingBoxKey.enableSaveLastData,
    defaultVal: true,
    onChanged: (value) {
      try {
        Get.find<RcmdController>()
          ..enableSaveLastData = value
          ..lastRefreshAt = null;
      } catch (e) {
        if (kDebugMode) debugPrint('$e');
      }
    },
  ),
  SwitchModel(
    title: '显示上次看到位置提示',
    subtitle: '保留上次推荐时，在上次刷新位置显示提示',
    leading: const Icon(Icons.tips_and_updates_outlined),
    setKey: SettingBoxKey.savedRcmdTip,
    defaultVal: true,
    onChanged: (value) {
      try {
        Get.find<RcmdController>()
          ..savedRcmdTip = value
          ..lastRefreshAt = null;
      } catch (e) {
        if (kDebugMode) debugPrint('$e');
      }
    },
  ),
  getVideoFilterSelectModel(
    title: '点赞率',
    suffix: '%',
    key: SettingBoxKey.minLikeRatioForRecommend,
    values: [0, 1, 2, 3, 4],
    onChanged: (value) {
      RecommendFilter.minLikeRatioForRecommend = value;
      _syncRcmdFilter();
    },
  ),
  getBanWordModel(
    title: '标题关键词过滤',
    key: SettingBoxKey.banWordForRecommend,
    onChanged: (value) {
      RecommendFilter.rcmdRegExp = value;
      RecommendFilter.enableFilter = value.pattern.isNotEmpty;
      _syncRcmdFilter();
    },
  ),
  getBanWordModel(
    title: 'UP主名称关键词过滤',
    key: SettingBoxKey.banWordForUp,
    onChanged: (value) {
      RecommendFilter.upRegExp = value;
      RecommendFilter.enableUpFilter = value.pattern.isNotEmpty;
      _syncRcmdFilter();
    },
  ),
  getBanWordModel(
    title: 'App推荐/热门/排行榜: 视频分区关键词过滤',
    key: SettingBoxKey.banWordForZone,
    onChanged: (value) {
      VideoHttp.zoneRegExp = value;
      VideoHttp.enableFilter = value.pattern.isNotEmpty;
      _syncRcmdFilter();
    },
  ),
  getVideoFilterSelectModel(
    title: '最短视频时长',
    suffix: 's',
    key: SettingBoxKey.minDurationForRcmd,
    values: [0, 30, 60, 90, 120],
    onChanged: (value) {
      RecommendFilter.minDurationForRcmd = value;
      _syncRcmdFilter();
    },
  ),
  getVideoFilterSelectModel(
    title: '最长视频时长',
    suffix: 's',
    filterComparison: '大于',
    key: SettingBoxKey.maxDurationForRcmd,
    values: [0, 300, 600, 1800, 3600],
    onChanged: (value) {
      RecommendFilter.maxDurationForRcmd = value;
      _syncRcmdFilter();
    },
  ),
  getVideoFilterSelectModel(
    title: '发布时间',
    suffix: '天',
    filterComparison: '超过',
    key: SettingBoxKey.maxPubDateDaysForRcmd,
    values: [0, 7, 30, 90, 180, 365],
    onChanged: (value) {
      RecommendFilter.maxPubDateDaysForRcmd = value;
      _syncRcmdFilter();
    },
  ),
  getVideoFilterSelectModel(
    title: '播放量',
    key: SettingBoxKey.minPlayForRcmd,
    values: [0, 50, 100, 500, 1000],
    onChanged: (value) {
      RecommendFilter.minPlayForRcmd = value;
      _syncRcmdFilter();
    },
  ),
  SwitchModel(
    title: '已关注UP豁免推荐过滤',
    subtitle: '推荐中已关注用户发布的普通内容不会被关键词/时长/播放量过滤（投流与竖屏屏蔽不受豁免）',
    leading: const Icon(Icons.favorite_border_outlined),
    setKey: SettingBoxKey.exemptFilterForFollowed,
    defaultVal: true,
    onChanged: (value) {
      RecommendFilter.exemptFilterForFollowed = value;
      _syncRcmdFilter(reapply: !value);
    },
  ),
  SwitchModel(
    title: '过滤器也应用于详情页相关视频',
    subtitle: '开启后所有推荐过滤规则均作用于详情页相关视频（投流与竖屏屏蔽始终生效）',
    leading: const Icon(Icons.explore_outlined),
    setKey: SettingBoxKey.applyFilterToRelatedVideos,
    defaultVal: true,
    onChanged: (value) => RecommendFilter.applyFilterToRelatedVideos = value,
  ),
];
