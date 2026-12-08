import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:lw_player_platform_interface/lw_player_platform_interface.dart';


@immutable
class LwPlayerDataSource {
  const LwPlayerDataSource({
    required this.uri,
    required this.sourceType,
    this.title,
    this.httpHeaders = const <String, String>{},
    this.options = const [],
    this.viewType = VideoViewType.textureView,
    this.extra,
  });

  /// 网络流数据源（HTTP/HTTPS、HLS、RTMP、RTSP、SMB 等）
  const LwPlayerDataSource.network(
    String url, {
    this.title,
    this.httpHeaders = const <String, String>{},
    this.options = const [],
    this.viewType = VideoViewType.textureView,
    this.extra,
  })  : uri = url,
        sourceType = DataSourceType.network;

  /// 本地文件数据源
  LwPlayerDataSource.file(
    File file, {
    this.title,
    this.httpHeaders = const <String, String>{},
    this.options = const [],
    this.viewType = VideoViewType.textureView,
    this.extra,
  })  : uri = Uri.file(file.absolute.path).toString(),
        sourceType = DataSourceType.file;

  /// Android ContentUri 数据源（如相册/文件选择器返回的 `content://`）
  LwPlayerDataSource.contentUri(
    Uri contentUri, {
    this.title,
    this.options = const [],
    this.viewType = VideoViewType.textureView,
    this.extra,
  })  : assert(
          defaultTargetPlatform == TargetPlatform.android,
          'LwPlayerDataSource.contentUri 仅支持 Android 平台。',
        ),
        uri = contentUri.toString(),
        httpHeaders = const <String, String>{},
        sourceType = DataSourceType.contentUri;

  /// 媒体资源地址
  final String uri;

  /// 媒体资源类型（网络 / 本地文件 / ContentUri）
  final DataSourceType sourceType;

  /// 视频标题（用于控制栏顶部及选集列表展示）
  final String? title;

  /// 自定义 HTTP 请求头
  final Map<String, String> httpHeaders;

  /// 底层内核配置项（如缓冲区大小、硬解开关、探测时长等）
  final List<Option> options;

  /// 视图渲染模式（默认 [VideoViewType.textureView]）
  final VideoViewType viewType;

  /// 业务自定义扩展字段（如封面图、集数标识、VIP 标记等）
  final Object? extra;

  LwPlayerDataSource copyWith({
    String? uri,
    DataSourceType? sourceType,
    String? title,
    Map<String, String>? httpHeaders,
    List<Option>? options,
    VideoViewType? viewType,
    Object? extra,
  }) {
    return LwPlayerDataSource(
      uri: uri ?? this.uri,
      sourceType: sourceType ?? this.sourceType,
      title: title ?? this.title,
      httpHeaders: httpHeaders ?? this.httpHeaders,
      options: options ?? this.options,
      viewType: viewType ?? this.viewType,
      extra: extra ?? this.extra,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LwPlayerDataSource &&
        other.uri == uri &&
        other.sourceType == sourceType &&
        other.title == title &&
        mapEquals(other.httpHeaders, httpHeaders) &&
        listEquals(other.options, options) &&
        other.viewType == viewType &&
        other.extra == extra;
  }

  @override
  int get hashCode => Object.hash(
        uri,
        sourceType,
        title,
        Object.hashAll(httpHeaders.entries),
        Object.hashAll(options),
        viewType,
        extra,
      );
}
