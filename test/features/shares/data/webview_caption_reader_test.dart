import 'dart:convert';
import 'dart:io';

import 'package:bukuresipi_flutter/features/shares/domain/caption_reader.dart';
import 'package:bukuresipi_flutter/features/shares/data/webview_caption_reader.dart';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('phone hosts and login paths agree with the API fixture', () {
    const digest =
        '6fe38e554605a7b3ce84f7b8e3bce10daceaf299a17b6cfcf04f3e87545ab53b';
    final file = File('test/features/shares/phone-read.json');
    expect(sha256.convert(file.readAsBytesSync()).toString(), digest);
    final fixture = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
    expect(phoneReadHosts.keys.toList(), fixture['hosts']);
    expect(WebViewCaptionReader.loginPaths, fixture['loginPaths']);
    expect(
      WebViewCaptionReader.metaScript,
      contains(jsonEncode(fixture['loginPaths'])),
    );
    for (final path in WebViewCaptionReader.loginPaths) {
      expect(
        WebViewCaptionReader.notThePost(
          Uri.https('www.facebook.com', '$path/next'),
        ),
        isTrue,
      );
      expect(
        WebViewCaptionReader.notThePost(
          Uri.https('www.facebook.com', '${path}food'),
        ),
        isFalse,
      );
    }
  });

  test('a headless read disables persistent storage and local access', () {
    final settings = WebViewCaptionReader.settings;
    expect(settings.incognito, isTrue);
    expect(settings.cacheEnabled, isFalse);
    expect(settings.domStorageEnabled, isFalse);
    expect(settings.allowFileAccess, isFalse);
    expect(settings.allowContentAccess, isFalse);
    expect(settings.thirdPartyCookiesEnabled, isFalse);
    expect(settings.mediaPlaybackRequiresUserGesture, isTrue);
    expect(settings.blockNetworkImage, isTrue);
    expect(settings.useShouldOverrideUrlLoading, isTrue);
  });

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
    for (final p in [
      '/loginrecipes',
      '/challenger',
      '/reel/1/',
      '/share/r/abc/',
      '/@a/post/1',
    ]) {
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
