String? slotIdFromDeepLink(Uri uri) {
  if (uri.scheme != 'buytogether' || uri.host != 'slots') return null;
  if (uri.pathSegments.length != 1) return null;
  final slotId = uri.pathSegments.single;
  if (!RegExp(r'^[a-fA-F0-9]{24}$').hasMatch(slotId)) return null;
  return slotId;
}
