import 'package:PiliPlus/models/model_video.dart';
import 'package:PiliPlus/utils/extension/dimension_ext.dart';
import 'package:PiliPlus/utils/storage.dart';
import 'package:PiliPlus/utils/storage_key.dart';
import 'package:PiliPlus/utils/storage_pref.dart';

abstract final class RecommendFilter {
  static int minDurationForRcmd = Pref.minDurationForRcmd;
  static int maxDurationForRcmd = Pref.maxDurationForRcmd;
  static int minPlayForRcmd = Pref.minPlayForRcmd;
  static int minLikeRatioForRecommend = Pref.minLikeRatioForRecommend;
  static int maxPubDateDaysForRcmd = Pref.maxPubDateDaysForRcmd;
  static bool blockPromotedVideo = Pref.blockPromotedVideo;
  static bool blockVerticalVideo = Pref.blockVerticalVideo;
  static bool blockNonAvInRcmd = Pref.blockNonAvInRcmd;
  static bool blockChargingVideo = Pref.blockChargingVideo;
  static bool exemptFilterForFollowed = Pref.exemptFilterForFollowed;
  static bool applyFilterToRelatedVideos = Pref.applyFilterToRelatedVideos;

  static RegExp rcmdRegExp = compileRegExp(Pref.banWordForRecommend);
  static bool enableFilter = rcmdRegExp.pattern.isNotEmpty;

  static RegExp upRegExp = compileRegExp(Pref.banWordForUp);
  static bool enableUpFilter = upRegExp.pattern.isNotEmpty;

  static final RegExp _promotedReasonRegExp = RegExp(
    r'创作推广|商业推广|品牌推广|品牌广告|广告|推广|起飞|必火|赞助|带货|精选好物',
  );

  static final RegExp _chargingTextRegExp = RegExp(r'充电专属');

  /// 安全编译用户输入的正则表达式，语法异常时回退为按 `|` 分隔的字面量匹配，防止崩溃
  static RegExp compileRegExp(String pattern) {
    final trimmed = pattern.trim();
    if (trimmed.isEmpty) {
      return RegExp('', caseSensitive: false);
    }
    try {
      return RegExp(trimmed, caseSensitive: false);
    } catch (_) {
      final escaped = trimmed
          .split('|')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .map(RegExp.escape)
          .join('|');
      return RegExp(escaped, caseSensitive: false);
    }
  }

  static bool _isTruthyFlag(Object? value) =>
      value == true || value == 1 || value == '1';

  static bool _hasNonZeroId(Object? value) {
    if (value == null) return false;
    if (value is num) return value > 0;
    if (value is String) return value.isNotEmpty && value != '0';
    return false;
  }

  static bool _isNonEmptyObject(Object? value) {
    if (value == null) return false;
    if (value is Map) return value.isNotEmpty;
    if (value is List) return value.isNotEmpty;
    if (value is String) return value.isNotEmpty;
    return value != false && value != 0;
  }

  static int? _toInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  static bool _isPromotedText(Object? value) {
    if (value is String && value.isNotEmpty) {
      return _promotedReasonRegExp.hasMatch(value);
    }
    return false;
  }

  static bool _isAdCardToken(Object? value) {
    if (value is! String || value.isEmpty) return false;
    final lower = value.toLowerCase();
    return lower == 'ad' ||
        lower.startsWith('ad_') ||
        lower == 'cm' ||
        lower.startsWith('cm_') ||
        lower == 'banner' ||
        lower == 'live_ad' ||
        lower == 'web_ad' ||
        lower == 'game_ad';
  }

  /// 检测原始接口 JSON 是否为投流/推广/广告视频（起飞、创作推广、商业广告、带货等）
  static bool isPromotedRaw(Map<dynamic, dynamic> json) {
    // 1. 显式广告 / 商业化对象
    if (json['ad_info'] != null ||
        _isNonEmptyObject(json['cm_info']) ||
        _isNonEmptyObject(json['cm']) ||
        _isNonEmptyObject(json['business_info']) ||
        _isNonEmptyObject(json['cm_reason'])) {
      return true;
    }

    if (json['ad_cb'] is String && (json['ad_cb'] as String).isNotEmpty) {
      return true;
    }

    if (_hasNonZeroId(json['cm_mark']) ||
        _hasNonZeroId(json['creative_id']) ||
        _hasNonZeroId(json['ad_id'])) {
      return true;
    }

    // 2. 显式广告布尔/整型标记
    if (_isTruthyFlag(json['is_ad']) ||
        _isTruthyFlag(json['is_ads']) ||
        _isTruthyFlag(json['is_ad_loc'])) {
      return true;
    }

    // 3. 卡片类型与跳转标识
    if (_isAdCardToken(json['card_goto']) ||
        _isAdCardToken(json['goto']) ||
        _isAdCardToken(json['card_type'])) {
      return true;
    }

    // 4. args / extra 嵌套广告字段（部分起飞投流视频挂载于 args/extra）
    if (json['args'] case final Map args) {
      if (_isTruthyFlag(args['is_ad']) ||
          _hasNonZeroId(args['creative_id']) ||
          _hasNonZeroId(args['ad_id']) ||
          _isNonEmptyObject(args['ad_extra'])) {
        return true;
      }
    }
    if (json['extra'] case final Map extra) {
      if (_isTruthyFlag(extra['is_ad']) ||
          _hasNonZeroId(extra['creative_id']) ||
          _hasNonZeroId(extra['ad_id']) ||
          _isNonEmptyObject(extra['ad_extra'])) {
        return true;
      }
    }

    // 5. 推荐理由与角标文案（识别伪装为普通 av 卡片的“创作推广/起飞/商业推广”）
    final rcmdReason = json['rcmd_reason'];
    if (_isPromotedText(rcmdReason) ||
        (rcmdReason is Map && _isPromotedText(rcmdReason['content']))) {
      return true;
    }

    if (_isPromotedText(json['top_rcmd_reason']) ||
        _isPromotedText(json['bottom_rcmd_reason']) ||
        _isPromotedText(json['badge']) ||
        _isPromotedText(json['cover_badge']) ||
        _isPromotedText(json['right_desc'])) {
      return true;
    }

    if (json['rcmd_reason_style'] case final Map style
        when _isPromotedText(style['text'])) {
      return true;
    }
    if (json['top_rcmd_reason_style'] case final Map style
        when _isPromotedText(style['text'])) {
      return true;
    }
    if (json['bottom_rcmd_reason_style'] case final Map style
        when _isPromotedText(style['text'])) {
      return true;
    }
    if (json['badge_style'] case final Map style
        when _isPromotedText(style['text'])) {
      return true;
    }

    // 6. URI 投流追踪参数
    if (json['uri'] case final String uri when uri.isNotEmpty) {
      if (uri.contains('ad_extra=') ||
          uri.contains('is_ad=1') ||
          uri.contains('cm_mark=')) {
        return true;
      }
    }

    return false;
  }

  /// 检测原始接口 JSON 是否为竖屏视频（Story/竖屏卡片/竖屏分辨率）
  static bool isVerticalRaw(Map<dynamic, dynamic> json) {
    final cardGoto = json['card_goto']?.toString().toLowerCase();
    final goto = json['goto']?.toString().toLowerCase();
    if (cardGoto == 'vertical_av' || goto == 'vertical_av') {
      return true;
    }

    if (json['card_type'] case final String cardType when cardType.isNotEmpty) {
      final lower = cardType.toLowerCase();
      if (lower.contains('vertical') || lower.contains('story')) {
        return true;
      }
    }

    if (_isTruthyFlag(json['is_vertical'])) {
      return true;
    }

    if (json['uri'] case final String uri when uri.isNotEmpty) {
      if (uri.startsWith('bilibili://story/') ||
          uri.contains('/story/') ||
          uri.isVerticalFromUri) {
        return true;
      }
    }

    if (json['player_args'] case final Map playerArgs) {
      if (_isTruthyFlag(playerArgs['is_vertical'])) {
        return true;
      }
      final w = _toInt(playerArgs['player_width'] ?? playerArgs['width']);
      final h = _toInt(playerArgs['player_height'] ?? playerArgs['height']);
      final rotate = _toInt(
        playerArgs['player_rotate'] ?? playerArgs['rotate'],
      );
      if (w != null && h != null && w > 0 && h > 0) {
        return rotate == 1 ? w > h : h > w;
      }
    }

    if (json['dimension'] case final Map dim) {
      final w = _toInt(dim['width']);
      final h = _toInt(dim['height']);
      final rotate = _toInt(dim['rotate']);
      if (w != null && h != null && w > 0 && h > 0) {
        return rotate == 1 ? w > h : h > w;
      }
    }

    if (json['badge'] == '竖屏' ||
        json['cover_badge'] == '竖屏' ||
        (json['badge_style'] is Map && json['badge_style']['text'] == '竖屏')) {
      return true;
    }

    return false;
  }

  /// 检测原始接口 JSON 是否为充电专属视频
  static bool isChargingRaw(Map<dynamic, dynamic> json) {
    if (json['charging_pay'] is Map && json['charging_pay']['level'] != null) {
      return true;
    }
    if (_isTruthyFlag(json['is_upower_exclusive'])) {
      return true;
    }
    final rcmdReason = json['rcmd_reason'];
    if (rcmdReason is String && _chargingTextRegExp.hasMatch(rcmdReason)) {
      return true;
    }
    if (rcmdReason is Map &&
        rcmdReason['content'] is String &&
        _chargingTextRegExp.hasMatch(rcmdReason['content'] as String)) {
      return true;
    }
    if (json['badge'] is String &&
        _chargingTextRegExp.hasMatch(json['badge'] as String)) {
      return true;
    }
    if (json['cover_badge'] is String &&
        _chargingTextRegExp.hasMatch(json['cover_badge'] as String)) {
      return true;
    }
    if (json['badge_style'] is Map &&
        json['badge_style']['text'] is String &&
        _chargingTextRegExp.hasMatch(json['badge_style']['text'] as String)) {
      return true;
    }
    return false;
  }

  static bool filter(BaseVideoItemModel videoItem) {
    // 投流/商业推广不受“已关注UP豁免”影响，开启屏蔽即强制过滤
    if (blockPromotedVideo && videoItem.isPromoted) {
      return true;
    }
    // 竖屏视频屏蔽（同样优先生效，避免已关注UP的竖屏短视频混入）
    if (blockVerticalVideo && videoItem.isVertical) {
      return true;
    }
    // 由于相关视频中没有已关注标签，只能视为非关注视频
    if (videoItem.isFollowed && exemptFilterForFollowed) {
      return false;
    }
    return filterAll(videoItem);
  }

  static bool filterLikeRatio(int? like, int? view) {
    if (view != null) {
      return (view > -1 && view < minPlayForRcmd) ||
          (like != null &&
              like > -1 &&
              like * 100 < minLikeRatioForRecommend * view);
    }
    return false;
  }

  static bool filterTitle(String title) {
    return enableFilter && rcmdRegExp.hasMatch(title);
  }

  static bool filterUp(String? upName) {
    return enableUpFilter &&
        upName != null &&
        upName.isNotEmpty &&
        upRegExp.hasMatch(upName);
  }

  static bool filterDuration(int duration) {
    if (duration <= 0) return false;
    if (minDurationForRcmd > 0 && duration < minDurationForRcmd) {
      return true;
    }
    if (maxDurationForRcmd > 0 && duration > maxDurationForRcmd) {
      return true;
    }
    return false;
  }

  static bool filterPubDate(int? pubdate) {
    if (maxPubDateDaysForRcmd <= 0 || pubdate == null || pubdate <= 0) {
      return false;
    }
    final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return nowSec - pubdate > maxPubDateDaysForRcmd * 86400;
  }

  static bool filterAll(BaseVideoItemModel videoItem) {
    return (blockPromotedVideo && videoItem.isPromoted) ||
        (blockVerticalVideo && videoItem.isVertical) ||
        (blockChargingVideo && videoItem.isCharging) ||
        filterDuration(videoItem.duration) ||
        filterLikeRatio(videoItem.stat.like, videoItem.stat.view) ||
        filterPubDate(videoItem.pubdate) ||
        filterTitle(videoItem.title) ||
        filterUp(videoItem.owner.name);
  }

  /// 一键将指定 UP 主名称加入本地推荐屏蔽词（无需占用 B 站官方黑名单名额）
  static Future<bool> addBanUpName(String upName) async {
    final trimmed = upName.trim();
    if (trimmed.isEmpty) return false;
    final token = RegExp.escape(trimmed);
    final current = Pref.banWordForUp.trim();
    final parts = current.isEmpty
        ? <String>[]
        : current
              .split('|')
              .map((e) => e.trim())
              .where((e) => e.isNotEmpty)
              .toList();
    if (parts.contains(token) || parts.contains(trimmed)) {
      return false;
    }
    parts.add(token);
    final next = parts.join('|');
    await GStorage.setting.put(SettingBoxKey.banWordForUp, next);
    upRegExp = compileRegExp(next);
    enableUpFilter = upRegExp.pattern.isNotEmpty;
    return true;
  }
}
