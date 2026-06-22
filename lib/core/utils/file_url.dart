int? fileIdFromUrl(String? url) {
  if (url == null) return null;
  final m = RegExp(r'/files/(\d+)').firstMatch(url);
  return m != null ? int.tryParse(m.group(1)!) : null;
}
