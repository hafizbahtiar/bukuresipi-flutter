/// Reads a post's caption on the phone, for sites whose caption the API cannot get. Returns null when it cannot; the
/// link is sent anyway.
abstract interface class CaptionReader {
  Future<String?> read(String url);
}

/// The site whose captions the phone reads, by [host]; null = the API reads it itself. TikTok: its oEmbed gives no
/// caption. Facebook, Threads and Instagram: they answer the API's datacenter address with an error or a sign-in page
/// (a share came back "unreadable" while the same link read fine from a home connection), and the phone is a real
/// browser on the user's own connection. The API uses the phone's caption only when its own read fails or is empty.
/// Keep in step with readers.ts PHONE_HOSTS / LOGIN_PATHS and both phone-read.json fixtures.
const phoneReadHosts = {
  'tiktok.com': 'tiktok',
  'facebook.com': 'facebook',
  'fb.watch': 'facebook',
  'fb.com': 'facebook',
  'threads.net': 'threads',
  'threads.com': 'threads',
  'instagram.com': 'instagram',
};

String? phoneReadSite(String host) {
  for (final entry in phoneReadHosts.entries) {
    if (host == entry.key || host.endsWith('.${entry.key}')) return entry.value;
  }
  return null;
}
