class ApiConfig {
  static const String baseUrl = 'https://developergroup.strangled.net/krj/sabzimandi/';
  static const String ajaxUrl = '${baseUrl}ajax.php';
  static const String invoiceBaseUrl = '${baseUrl}invoice.php?code=';

  static String resolveMediaUrl(String? raw) {
    final s = (raw ?? '').trim();
    if (s.isEmpty) return '';
    if (s.startsWith('http://') || s.startsWith('https://')) return s;
    if (s.startsWith('/')) return 'https://developergroup.strangled.net$s';
    return '$baseUrl$s';
  }
}
