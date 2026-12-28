// Modified by Bdaya-Dev from the original LeanCode Patrol source (Apache-2.0). See NOTICE.md.
import 'dart:collection';

import '../common.dart';

import 'web_example_app.dart';

void main() {
  patrol('open external page, fill form, and return to Flutter app', ($) async {
    await $.pumpWidgetAndSettle(const WebExampleApp());

    final formUrl = '${Uri.base.origin}/assets/assets/iframe_content.html';
    final newPageId = await $.platform.web.openNewPage(url: formUrl);
    await $.pumpAndSettle();
    await Future<void>.delayed(const Duration(seconds: 2));

    await $.platform.web.switchToPage(pageId: newPageId);
    await $.pumpAndSettle();
    await Future<void>.delayed(const Duration(seconds: 1));

    final currentTab = await $.platform.web.getCurrentPage();
    expect(currentTab, newPageId);

    final currentUrl = await $.platform.web.getCurrentPageUrl();
    expect(currentUrl, formUrl);

    await $.platform.web.enterText(
      WebSelector(cssOrXpath: '#test-input'),
      text: 'Hello from new tab',
    );
    await $.platform.web.tap(WebSelector(cssOrXpath: '#submit-button'));
    await Future<void>.delayed(const Duration(seconds: 1));

    await $.platform.web.switchToInitialPage();
    await $.pumpAndSettle();

    expect(await $.platform.web.getCurrentPage(), 'page_0');
    expect($('This is the home page'), findsOneWidget);

    await $.platform.web.closePage(pageId: newPageId);
  });

  // The page is one the test run serves itself: an outside site changes its
  // banner, or can't be reached, and the test then fails for no fault of ours.
  patrol('accept cookies in a new tab and close it', ($) async {
    await $.pumpWidgetAndSettle(const WebExampleApp());

    final bannerUrl = '${Uri.base.origin}/assets/assets/cookie_banner.html';
    final newPageId = await $.platform.web.openNewPage(url: bannerUrl);
    await $.pumpAndSettle();

    await $.platform.web.switchToPage(pageId: newPageId);
    await $.pumpAndSettle();

    await $.platform.web.tap(WebSelector(text: 'Accept All'));

    final cookies = await $.platform.web.getCookies();
    expect(cookies.map((c) => c['name']), contains('consent'));

    await $.platform.web.switchToInitialPage();
    await $.pumpAndSettle();

    expect($('This is the home page'), findsOneWidget);

    await $.platform.web.clearCookies();
    await $.platform.web.closePage(pageId: newPageId);
  });

  patrol('cross-tab cookies persist across browser context', ($) async {
    await $.pumpWidgetAndSettle(const WebExampleApp());

    await $.platform.web.addCookie(
      name: 'session',
      value: 'abc123',
      url: Uri.base.origin,
    );

    var cookies = await $.platform.web.getCookies();
    var sessionCookie = cookies.firstWhere(
      (c) => c['name'] == 'session',
      orElse: LinkedHashMap<Object?, Object?>.new,
    );
    expect(sessionCookie['value'], 'abc123');

    final formUrl = '${Uri.base.origin}/assets/assets/iframe_content.html';
    final newPageId = await $.platform.web.openNewPage(url: formUrl);
    await $.pumpAndSettle();
    await Future<void>.delayed(const Duration(seconds: 2));

    await $.platform.web.switchToPage(pageId: newPageId);
    await $.pumpAndSettle();
    await Future<void>.delayed(const Duration(seconds: 1));

    cookies = await $.platform.web.getCookies();
    sessionCookie = cookies.firstWhere(
      (c) => c['name'] == 'session',
      orElse: LinkedHashMap<Object?, Object?>.new,
    );
    expect(sessionCookie['value'], 'abc123');

    await $.platform.web.switchToInitialPage();
    await $.pumpAndSettle();

    await $.platform.web.clearCookies();
    await $.platform.web.closePage(pageId: newPageId);
  });
}
