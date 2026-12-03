import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/state.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

// ECONNREFUSED on Linux, Android and macOS; WSAECONNREFUSED on Windows.
const _connectionRefusedErrnos = {61, 111, 10061};

class Request {
  // Metadata and release traffic: always verifies the certificate.
  late final Dio dio;
  late final Dio _clashDio;
  late final Dio _directDio;
  late final Dio _updateDirectDio;
  String? userAgent;

  ProviderReader? _read;

  void attach(ProviderReader read) {
    _read = read;
  }

  Request() {
    dio = _createDio(
      verifyCertificate: true,
      options: _metadataOptions(),
    );
    _clashDio = _createDio();
    _directDio = _createDio(direct: true);
    _updateDirectDio = _createDio(
      direct: true,
      verifyCertificate: true,
      options: _metadataOptions(),
    );
  }

  static BaseOptions _metadataOptions() {
    return BaseOptions(
      headers: {'User-Agent': browserUa},
      connectTimeout: connectTimeoutDuration,
      receiveTimeout: requestReceiveTimeoutDuration,
    );
  }

  Dio _createDio({
    BaseOptions? options,
    bool direct = false,
    bool verifyCertificate = false,
  }) {
    final dio = options == null ? Dio() : Dio(options);
    dio.httpClientAdapter = IOHttpClientAdapter(
      createHttpClient: () {
        final client = HttpClient();
        client.findProxy = (Uri uri) {
          client.userAgent = globalState.ua;
          if (direct) {
            return 'DIRECT';
          }
          final read = _read;
          if (read == null) {
            return 'DIRECT';
          }
          return FlClashHttpOverrides.findProxyForReader(read, uri);
        };
        if (verifyCertificate) {
          // The global overrides accept any certificate when the check is off.
          client.badCertificateCallback = (_, _, _) => false;
        }
        return client;
      },
    );
    return dio;
  }

  bool _shouldRetryDirect(Uri uri, DioException error) {
    if (error.type != DioExceptionType.connectionError) {
      return false;
    }
    final cause = error.error;
    final refused = switch (cause) {
      final SocketException socket => _connectionRefusedErrnos.contains(
        socket.osError?.errorCode,
      ),
      _ => error.message?.contains('Connection refused') ?? false,
    };
    if (!refused) {
      return false;
    }
    final read = _read;
    if (read == null) {
      return false;
    }
    return FlClashHttpOverrides.findProxyForReader(read, uri) != 'DIRECT';
  }

  bool _retryDirect(Uri uri, DioException error, {bool direct = false}) {
    if (direct || !_shouldRetryDirect(uri, error)) {
      return false;
    }
    commonPrint.log(
      'local proxy refused ${uri.host}, retrying direct',
      logLevel: LogLevel.debug,
    );
    return true;
  }

  Future<Response<T>> _updateRequest<T>(
    Uri uri,
    Future<Response<T>> Function(Dio client) send,
  ) async {
    try {
      return await send(dio);
    } on DioException catch (error) {
      if (!_retryDirect(uri, error)) {
        rethrow;
      }
      return send(_updateDirectDio);
    }
  }

  Future<Response<T>> _download<T>(
    String url,
    ResponseType responseType, {
    bool direct = false,
  }) async {
    final target = downloadTarget(url);
    final dio = direct ? _directDio : _clashDio;
    final cancelToken = CancelToken();
    final stalled = Completer<Response<T>>();
    // dio starts receiveTimeout only once the connection is open, so a socket
    // that never answers needs a deadline of its own. It is dropped with the
    // first chunk: past that receiveTimeout bounds idle gaps, not the whole
    // transfer.
    final watchdog = Timer(downloadTimeoutDuration, () {
      cancelToken.cancel();
      if (!stalled.isCompleted) {
        stalled.completeError(
          DioException.receiveTimeout(
            timeout: downloadTimeoutDuration,
            requestOptions: RequestOptions(path: target.uri.toString()),
          ),
        );
      }
    });
    try {
      return await Future.any([
        dio.getUri<T>(
          target.uri,
          options: Options(
            responseType: responseType,
            headers: target.headers,
            receiveTimeout: downloadTimeoutDuration,
          ),
          cancelToken: cancelToken,
          onReceiveProgress: (_, _) => watchdog.cancel(),
        ),
        stalled.future,
      ]);
    } on DioException catch (error) {
      if (!_retryDirect(target.uri, error, direct: direct)) {
        rethrow;
      }
      return _download<T>(url, responseType, direct: true);
    } finally {
      watchdog.cancel();
    }
  }

  Future<Response<T>> _responseForUrl<T>(
    String url,
    ResponseType responseType,
    String label,
  ) async {
    try {
      return await _download<T>(url, responseType);
    } catch (error) {
      commonPrint.log(
        '$label error ${compactError(error)}',
        logLevel: LogLevel.warning,
      );
      rethrow;
    }
  }

  Future<Response<Uint8List>> getFileResponseForUrl(String url) {
    return _responseForUrl<Uint8List>(
      url,
      ResponseType.bytes,
      'getFileResponseForUrl',
    );
  }

  Future<Response<String>> getTextResponseForUrl(String url) {
    return _responseForUrl<String>(
      url,
      ResponseType.plain,
      'getTextResponseForUrl',
    );
  }

  /// Streams a release archive to [path]; the download deadline bounds idle
  /// gaps here rather than the whole transfer.
  /// The archive always verifies the certificate.
  Future<Response<dynamic>> downloadToFile(
    String url,
    String path, {
    int startAt = 0,
    void Function(int received, int total)? onReceiveProgress,
    CancelToken? cancelToken,
  }) {
    return _downloadToFile(
      url,
      path,
      startAt: startAt,
      onReceiveProgress: onReceiveProgress,
      cancelToken: cancelToken,
    );
  }

  Future<Response<dynamic>> _downloadToFile(
    String url,
    String path, {
    required int startAt,
    void Function(int received, int total)? onReceiveProgress,
    CancelToken? cancelToken,
    bool direct = false,
  }) async {
    final target = downloadTarget(url);
    final resuming = startAt > 0;
    try {
      return await (direct ? _updateDirectDio : dio).downloadUri(
        target.uri,
        path,
        options: Options(
          headers: {
            ...target.headers,
            if (resuming) HttpHeaders.rangeHeader: 'bytes=$startAt-',
          },
          connectTimeout: connectTimeoutDuration,
          receiveTimeout: downloadTimeoutDuration,
        ),
        // A stopped attempt keeps its bytes, and the next one resumes them.
        deleteOnError: false,
        fileAccessMode: resuming ? FileAccessMode.append : FileAccessMode.write,
        cancelToken: cancelToken,
        onReceiveProgress: onReceiveProgress == null
            ? null
            : (count, total) => onReceiveProgress(
                startAt + count,
                total < 0 ? -1 : startAt + total,
              ),
      );
    } on DioException catch (error) {
      // A resumed part may already hold bytes; its caller recomputes the range.
      if (resuming || !_retryDirect(target.uri, error, direct: direct)) {
        rethrow;
      }
      return _downloadToFile(
        url,
        path,
        startAt: startAt,
        onReceiveProgress: onReceiveProgress,
        cancelToken: cancelToken,
        direct: true,
      );
    }
  }

  /// Null when this build is current; throws when GitHub cannot be asked.
  Future<Map<String, dynamic>?> checkForUpdate() async {
    final release = await latestRelease();
    final remoteVersion = release['tag_name'] as String;
    final version = globalState.packageInfo.version;
    final hasUpdate =
        compareVersions(remoteVersion.replaceAll('v', ''), version) > 0;
    return hasUpdate ? release : null;
  }

  /// The release page redirect still answers once the hourly API quota is
  /// spent, and the page itself still names the archives, so a spent quota
  /// costs the changelog of the dialog but not the download.
  @visibleForTesting
  Future<Map<String, dynamic>> latestRelease() async {
    final api = Uri.parse(
      'https://api.github.com/repos/$repository/releases/latest',
    );
    try {
      final response = await _updateRequest(
        api,
        (client) => client.get<Map<String, dynamic>>(
          api.toString(),
          options: Options(responseType: ResponseType.json),
        ),
      );
      return response.data!;
    } on DioException catch (error) {
      commonPrint.log(
        'latest release API failed: ${compactError(error)}',
        logLevel: LogLevel.warning,
      );
    }
    final page = Uri.parse('https://github.com/$repository/releases/latest');
    final response = await _updateRequest(
      page,
      (client) => client.get<void>(
        page.toString(),
        options: Options(
          followRedirects: false,
          validateStatus: (status) => status != null && status < 400,
        ),
      ),
    );
    final location = response.headers.value(HttpHeaders.locationHeader);
    final segments = Uri.tryParse(location ?? '')?.pathSegments ?? const [];
    final tagIndex = segments.indexOf('tag') + 1;
    if (tagIndex == 0 || tagIndex >= segments.length) {
      throw FormatException('No release tag in the redirect', location);
    }
    final tag = segments[tagIndex];
    final assets = await _releasePageAssets(tag);
    return {'tag_name': tag, 'assets': ?assets};
  }

  /// The release page lists every archive the release published, so the update
  /// still finds its download while the API cannot be asked.
  Future<List<Map<String, dynamic>>?> _releasePageAssets(String tag) async {
    final uri = Uri.parse(
      'https://github.com/$repository/releases/expanded_assets/'
      '${Uri.encodeComponent(tag)}',
    );
    try {
      final response = await _updateRequest(
        uri,
        (client) => client.get<String>(
          uri.toString(),
          options: Options(responseType: ResponseType.plain),
        ),
      );
      final assets = releaseAssetsFromPage(response.data ?? '', tag: tag);
      return assets.isEmpty ? null : assets;
    } catch (error) {
      commonPrint.log(
        'release page assets failed: ${compactError(error)}',
        logLevel: LogLevel.warning,
      );
      return null;
    }
  }
}

final request = Request();

/// Some subscription servers send a gzip or zlib body without saying so in
/// Content-Encoding, which is the only signal dart:io decompresses on.
Uint8List decompressUnlabeled(Uint8List bytes) {
  final codec = switch (bytes) {
    [0x1f, 0x8b, ...] => gzip,
    [0x78, final flags, ...] when (0x78 << 8 | flags) % 31 == 0 => zlib,
    _ => null,
  };
  if (codec == null) {
    return bytes;
  }
  try {
    return Uint8List.fromList(codec.decode(bytes));
  } on FormatException {
    return bytes;
  }
}

/// dart:io turns [Uri.userInfo] into Basic credentials still percent-encoded.
@visibleForTesting
({Uri uri, Map<String, Object> headers}) downloadTarget(String url) {
  final uri = url.webUri ?? Uri.parse(url);
  if (uri.userInfo.isEmpty) {
    return (uri: uri, headers: const {});
  }
  final credentials = uri.userInfo.split(':').map(_decodeUserInfo).join(':');
  return (
    uri: uri.replace(userInfo: ''),
    headers: {
      HttpHeaders.authorizationHeader:
          'Basic ${base64.encode(utf8.encode(credentials))}',
    },
  );
}

String _decodeUserInfo(String value) {
  try {
    return Uri.decodeComponent(value);
  } on ArgumentError {
    return value;
  }
}

String? getFileNameForDisposition(String? disposition) {
  if (disposition == null) return null;
  final parseValue = HeaderValue.parse(disposition);
  final parameters = parseValue.parameters;
  final fileNamePointKey = parameters.keys.firstWhere(
    (key) => key == 'filename*',
    orElse: () => '',
  );
  if (fileNamePointKey.isNotEmpty) {
    final res = parameters[fileNamePointKey]?.split("''") ?? [];
    if (res.length >= 2) {
      return Uri.decodeComponent(res[1]);
    }
  }
  final fileNameKey = parameters.keys.firstWhere(
    (key) => key == 'filename',
    orElse: () => '',
  );
  if (fileNameKey.isEmpty) return null;
  return parameters[fileNameKey];
}
