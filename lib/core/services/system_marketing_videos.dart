import 'orientation_service.dart';

/// Remote COS locations and orientation mapping for system marketing fallback videos.
class SystemMarketingVideos {
  static const String landscapeUrl =
      'https://itouch-csms-1257816844.cos.ap-hongkong.myqcloud.com/Test/Asset/SS_Landscape.mp4';
  static const String portraitUrl =
      'https://itouch-csms-1257816844.cos.ap-hongkong.myqcloud.com/Test/Asset/SS_Portrait.mp4';

  static const List<String> allUrls = [landscapeUrl, portraitUrl];

  /// Returns the portrait fallback URL when [rawOrientation] normalizes to
  /// `portrait`, otherwise returns the landscape fallback URL.
  static String urlForOrientation(String? rawOrientation) {
    final normalized = OrientationService.normalize(rawOrientation);
    return normalized == OrientationService.portrait
        ? portraitUrl
        : landscapeUrl;
  }

  /// Extracts the cached filename for a given COS asset URL.
  static String fileNameForUrl(String url) {
    final parsed = Uri.tryParse(url);
    if (parsed != null && parsed.pathSegments.isNotEmpty) {
      final last = parsed.pathSegments.last;
      if (last.isNotEmpty) return last;
    }
    return url.split('/').last;
  }

  /// Returns the cached filename expected for [rawOrientation].
  static String fileNameForOrientation(String? rawOrientation) =>
      fileNameForUrl(urlForOrientation(rawOrientation));

  static Set<String> get allFileNames =>
      allUrls.map(fileNameForUrl).toSet();
}
