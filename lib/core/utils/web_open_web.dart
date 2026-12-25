import 'package:web/web.dart' as web;

void openUrlInNewTab(String url) {
  web.window.open(url, '_blank');
}

void triggerBrowserDownload(String url, String fileName) {
  final anchor = web.document.createElement('a') as web.HTMLAnchorElement;
  anchor.href = url;
  anchor.target = '_blank';
  anchor.download = fileName;
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
}
