import 'package:bukuresipi_flutter/features/shares/data/webview_caption_reader.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the hidden page loads only https pages of the sites read here', () {
    for (final u in [
      'https://vm.tiktok.com/abc/',
      'https://www.tiktok.com/@a/video/1',
      'https://fb.watch/x/',
      'https://m.facebook.com/share/r/abc/',
      'https://www.threads.com/@a/post/1',
      'https://www.instagram.com/reel/ABC/',
    ]) {
      expect(WebViewCaptionReader.mayLoad(Uri.parse(u)), isTrue, reason: u);
    }
    for (final u in [
      'http://www.tiktok.com/@a/video/1',
      'snssdk1180://aweme/detail/1',
      'https://evil.example/',
      'https://tiktok.com.evil.example/',
      'https://notfacebook.com/',
      'https://instagram.com.evil.example/',
    ]) {
      expect(WebViewCaptionReader.mayLoad(Uri.parse(u)), isFalse, reason: u);
    }
    expect(WebViewCaptionReader.mayLoad(null), isFalse);
  });

  test('login, checkpoint and consent pages are not the post', () {
    for (final p in [
      '/login/',
      '/login.php',
      '/checkpoint/123',
      '/privacy/consent/x',
      '/cookie/consent',
      '/accounts/login/?next=%2Freel%2FABC%2F',
      '/challenge/',
    ]) {
      expect(
        WebViewCaptionReader.notThePost(Uri.parse('https://m.facebook.com$p')),
        isTrue,
        reason: p,
      );
    }
    for (final p in ['/reel/1/', '/share/r/abc/', '/@a/post/1']) {
      expect(
        WebViewCaptionReader.notThePost(
          Uri.parse('https://www.facebook.com$p'),
        ),
        isFalse,
        reason: p,
      );
    }
  });
}
