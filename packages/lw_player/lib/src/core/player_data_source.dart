import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:lw_player/lw_player.dart';

/// 媒体数据源模型
///
/// 仅描述媒体资源本身的属性（地址、协议类型、请求头、标题及业务扩展数据）；
/// 渲染视图模式（[VideoViewType]）与内核解码参数（[Option]）请通过 [PlayerController] 或 [PlaylistController] 配置。
@immutable
class PlayerDataSource {
  const PlayerDataSource({
    required this.uri,
    required this.sourceType,
    this.title,
    this.httpHeaders = const <String, String>{},
    this.extra,
  });

  /// 网络流数据源（支持 HTTP/HTTPS、HLS、RTMP、RTSP 等）
  const PlayerDataSource.network(
    String url, {
    this.title,
    this.httpHeaders = const <String, String>{},
    this.extra,
  })  : uri = url,
        sourceType = DataSourceType.network;

  /// 本地文件数据源
  PlayerDataSource.file(File file, {this.title, this.extra})
      : uri = Uri.file(file.absolute.path).toString(),
        httpHeaders = const <String, String>{},
        sourceType = DataSourceType.file;

  /// Android ContentUri 数据源（如系统相册或文件选择器返回的 `content://`）
  PlayerDataSource.contentUri(Uri contentUri, {this.title, this.extra})
      : assert(
          defaultTargetPlatform == TargetPlatform.android,
          'PlayerDataSource.contentUri 仅支持 Android 平台。',
        ),
        uri = contentUri.toString(),
        httpHeaders = const <String, String>{},
        sourceType = DataSourceType.contentUri;

  /// 媒体资源地址
  final String uri;

  /// 媒体资源类型（网络流 / 本地文件 / Android ContentUri）
  final DataSourceType sourceType;

  /// 媒体标题（可选，供外部自定义 UI 或剧集列表展示）
  final String? title;

  /// 自定义 HTTP 请求头（仅网络流数据源有效）
  final Map<String, String> httpHeaders;

  /// 业务自定义扩展字段（可选，用于挂载封面图、剧集详情模型、VIP 标识等业务数据）
  final Object? extra;

  PlayerDataSource copyWith({
    String? uri,
    DataSourceType? sourceType,
    String? title,
    bool clearTitle = false,
    Map<String, String>? httpHeaders,
    Object? extra,
    bool clearExtra = false,
  }) {
    return PlayerDataSource(
      uri: uri ?? this.uri,
      sourceType: sourceType ?? this.sourceType,
      title: clearTitle ? null : (title ?? this.title),
      httpHeaders: httpHeaders ?? this.httpHeaders,
      extra: clearExtra ? null : (extra ?? this.extra),
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PlayerDataSource &&
        other.uri == uri &&
        other.sourceType == sourceType &&
        other.title == title &&
        mapEquals(other.httpHeaders, httpHeaders) &&
        other.extra == extra;
  }

  @override
  int get hashCode => Object.hash(
        uri,
        sourceType,
        title,
        Object.hashAllUnordered(
          httpHeaders.entries.map((e) => Object.hash(e.key, e.value)),
        ),
        extra,
      );
}
