import 'dart:convert';
import 'dart:io';

import '../config.dart';
import 'an_toan.dart';
import 'cham_tu_web.dart';

/// Embedded workspace routes are explicit. Preserve other WebView modules,
/// repeated filter parameters, signed document links and lesson anchors.
class WorkspaceWeb {
  static const cabinetPages = {
    '/ban-do-cham-tu.php': 'Bản đồ chấm tủ',
    '/chon-vi-tri-cham-tu.php': 'Chấm tủ mới',
  };
  static const titles = {
    ...cabinetPages,
    '/huong-dan/index.php': 'Trung tâm Hướng dẫn',
    '/huong-dan/': 'Trung tâm Hướng dẫn',
    '/phan-mem/index.php': 'Trung tâm phần mềm',
    '/phan-mem/': 'Trung tâm phần mềm',
    '/phan-mem/nhan-dien/index.html': 'Trung tâm nhận diện',
    '/phan-mem/thachkey/': 'Thachlio Type',
    '/phan-mem/thachzip/': 'Thachlio Zip',
    '/phan-mem/thachsochu/': 'Thachlio NumWords',
    '/phan-mem/thachnenpdf/': 'Thachlio PDF Compress',
    '/phan-mem/thachpdfstudio/': 'Thachlio PDF Edit',
    '/phan-mem/thachscan/': 'Thachlio Scan',
    '/phan-mem/thachslide/': 'Thachlio Slides',
    '/phan-mem/thachchuyendoi/': 'Thachlio Convert',
    '/phan-mem/thachchinhanh/': 'Thachlio Photo',
    '/phan-mem/thachxoalogo/': 'Thachlio Erase',
    '/phan-mem/thachlink/': 'Thachlio Remote',
    '/phan-mem/thachmedia/': 'Thachlio Media',
    '/phan-mem/thachvoice/': 'Thachlio Voice',
    '/phan-mem/thachvoice/index.html': 'Thachlio Voice',
    '/phan-mem/thachvoice/dubbing/': 'Thachlio Dub',
    '/phan-mem/thachvoice/dubbing/index.html': 'Thachlio Dub',
    '/phan-mem/androidthach/': 'Thachlio VM',
    '/viec-cua-toi.php': 'Việc của tôi',
    '/bang-tin.php': 'Bảng tin điều hành',
    '/bang-tin-cau-hinh.php': 'Quản trị Bảng tin',
    '/e-tai-lieu.php': 'Thư viện tài liệu',
    '/tai-lieu-xem.php': 'Xem tài liệu',
    '/kho-du-lieu-excel.php': 'Kho dữ liệu bán hàng',
    '/tien-ich-noi-bo.php': 'Tiện ích nội bộ',
    '/khoa-hoc.php': 'E-Learning',
    '/khoa-hoc-chi-tiet.php': 'Chi tiết khóa học',
    '/lich-su-hoc-tap.php': 'Lịch sử học tập',
    '/chung-chi-cua-toi.php': 'Chứng chỉ của tôi',
    '/xac-thuc-chung-chi.php': 'Xác thực chứng chỉ',
    '/e-hoc.php': 'Phòng thi',
    '/e-hoc-lam-bai.php': 'Làm bài',
    '/e-hoc-ket-qua.php': 'Kết quả',
  };

  static final _site = Uri.parse(AppConfig.baseUrl);
  static final _login = Uri.parse(AppConfig.urlSessionLogin);
  static const filePattern =
      r'([/-](tai-xuong|download)\.php|\.(pdf|xlsx?|docx?|pptx?|zip|csv|rar|txt|mp4|mp3|wav|m4a|mov|avi|mkv|webm|png|jpe?g|webp))$';
  static final _file = RegExp(filePattern, caseSensitive: false);

  static bool own(Uri? u) =>
      u != null && u.scheme == 'https' && u.host == _site.host &&
      u.port == _site.port && u.userInfo.isEmpty &&
      !u.path.startsWith('//') && !RegExp(r'%2f|%5c', caseSensitive: false).hasMatch(u.path);

  static String? title(Uri? url) => own(url) ? titles[url!.path] : null;
  static bool cabinet(Uri? url) => own(url) && cabinetPages.containsKey(url!.path);
  static bool quiz(Uri? url) => own(url) && url!.path == '/e-hoc-lam-bai.php';
  static bool download(Uri url) => own(url) && _file.hasMatch(url.path);

  static String? stageMode(Uri? page) {
    if (page == null || !own(page)) return null;
    if (page.path == '/bang-tin.php') return 'landscape';
    if (page.path == '/khoa-hoc-chi-tiet.php') return 'full';
    if (page.path == '/admin/thu-cuoc-dashboard.php') {
      final values = page.queryParametersAll['bangtin'];
      if (values != null && values.length == 1 && values.single == '1') {
        return 'landscape';
      }
    }
    return null;
  }

  // Kênh JavaScript cũng có thể nhận lời gọi từ iframe. Chỉ nhận trạng
  // thái đã được chính tài liệu trên cùng xác nhận, đúng trang và chế độ.
  static String? stageCheck(Uri? page, String command) {
    final mode = stageMode(page);
    if (page == null || mode == null || (command != mode && command != 'exit')) {
      return null;
    }
    return '''
      (() => {
        if (window.top !== window ||
            location.origin !== ${jsonEncode(_site.origin)} ||
            location.pathname !== ${jsonEncode(page.path)}) return false;
        if (location.pathname === '/admin/thu-cuoc-dashboard.php') {
          const flags = new URLSearchParams(location.search).getAll('bangtin');
          if (flags.length !== 1 || flags[0] !== '1') return false;
        }
        const mode = ${jsonEncode(mode)};
        const selector = mode === 'landscape' ? 'body.focus #venue #deck' : '.cr-reader.cr-wide';
        const locked = document.body?.classList.contains('news-locked');
        const active = !locked && (document.documentElement.dataset.vkvStage === mode ||
                                  !!document.querySelector(selector));
        return ${command == 'exit' ? '!active' : 'active'};
      })()
    ''';
  }

  static String? leaveStage(Uri page) {
    final check = stageCheck(page, stageMode(page) ?? '');
    if (check == null) return null;
    return '''
      (() => {
        if (!($check)) return;
        if (typeof window.VkvExitStage === 'function') window.VkvExitStage();
        else if (document.fullscreenElement) document.exitFullscreen?.();
        else if (document.webkitFullscreenElement) document.webkitExitFullscreen?.();
      })()
    ''';
  }

  // Giữ thanh điều hướng gốc và tên danh mục do Trang chủ truyền vào.
  // Khác với trang nghiệp vụ, các URL này không bật xử lý tệp hay vé riêng.
  static const homePages = <String>{
    '/', '/index.php', '/san-pham.php', '/san-pham-chi-tiet.php',
    '/tin-tuc.php', '/tin-tuc-chi-tiet.php', '/chinh-sach.php',
    '/chinh-sach-chi-tiet.php', '/gio-hang.php', '/lien-he.php',
    '/tai-khoan.php', '/tim-kiem.php', '/dien-dan.php', '/so-dep.php',
    '/quay-so.php', '/boc-tham.php', '/game.php',
  };

  static const _skipKeys = <String>{
    'hoi_dap', 'ticket', 'token', 'access_token', 'signature', 'sig',
    'action', 'api', 'download', 'redirect', 'chuyen_trang',
  };

  static bool _home(Uri u) =>
      own(u) && homePages.contains(u.path) &&
      !u.queryParametersAll.keys.any((k) => _skipKeys.contains(k.toLowerCase()));

  // Chỉ giữ chế độ nhúng trong các trang công khai mở từ Trang chủ.
  // Không chuyển tham số của trang trước sang trang mới.
  static String? homeNavigation(Uri? page, bool dark) {
    if (page == null || !_home(page) || page.queryParameters['app'] != '1') {
      return null;
    }
    return '''
    (() => {
      if (window.top !== window || location.origin !== ${jsonEncode(_site.origin)}
          || window.__vkvHomeNavigation) return;
      const pages = ${jsonEncode(homePages.toList())};
      const excluded = ${jsonEncode(_skipKeys.toList())};
      const theme = '${dark ? 'toi' : 'sang'}';
      const allowed = params => !Array.from(params.keys()).some(k =>
        excluded.includes(k.toLowerCase())) && !params.getAll('app').includes('0');
      function pageURL(raw) {
        let u;
        try { u = new URL(raw, document.baseURI); } catch (_) { return null; }
        if (u.origin !== location.origin || u.username || u.password ||
            !pages.includes(u.pathname) || !allowed(u.searchParams)) return null;
        return u;
      }
      const here = pageURL(location.href);
      if (!here || here.searchParams.get('app') !== '1') return;
      window.__vkvHomeNavigation = true;
      function embed(params) {
        params.set('app', '1');
        params.set('giao_dien', theme);
      }
      document.addEventListener('click', event => {
        if (!event.isTrusted || event.defaultPrevented || event.button !== 0 ||
            event.metaKey || event.altKey || event.ctrlKey || event.shiftKey) return;
        const a = event.target.closest?.('a[href]');
        if (!a || a.hasAttribute('download') || (a.target && a.target !== '_self')) return;
        const raw = a.getAttribute('href').trim();
        if (!raw || raw.startsWith('#')) return;
        const u = pageURL(a.href);
        if (!u) return;
        embed(u.searchParams);
        a.href = u.href;
      }, true);
      // Trình duyệt thay toàn bộ query khi tìm kiếm bằng GET.
      // Chỉ bổ sung vào dữ liệu của đúng lần gửi, không sửa biểu mẫu.
      document.addEventListener('submit', event => {
        const form = event.target;
        const sender = event.submitter;
        if (!event.isTrusted || event.defaultPrevented ||
            !(form instanceof HTMLFormElement) || form.method !== 'get' ||
            (form.target && form.target !== '_self') ||
            sender?.matches('[formmethod],[formtarget],[formaction]') ||
            !pageURL(form.action)) return;
        const onData = e => {
          if (allowed(e.formData) && form.method === 'get' && pageURL(form.action)) {
            embed(e.formData);
          }
        };
        form.addEventListener('formdata', onData, {once:true});
        setTimeout(() => form.removeEventListener('formdata', onData), 0);
      });
    })();
    ''';
  }

  // Chỉ giao đường dẫn tải công khai của Trung tâm cho trình duyệt.
  // Không chuyển cookie, vé đăng nhập hay tham số không thuộc danh mục.
  static bool installer(Uri u) {
    if (!own(u) || u.path != '/phan-mem/tai.php' || u.hasFragment) return false;
    final params = u.queryParametersAll;
    if (params.length != 3) return false;
    for (final k in const ['pm', 'v', 'tep']) {
      final values = params[k];
      if (values == null || values.length != 1 ||
          !RegExp(r'^[a-zA-Z0-9][a-zA-Z0-9._+~-]{0,219}$').hasMatch(values.single)) {
        return false;
      }
    }
    return RegExp(r'\.(apk|exe|msi|pkg|dmg|deb|rpm|appimage|zip|tar\.(xz|gz))$',
        caseSensitive: false).hasMatch(params['tep']!.single);
  }

  static String embedded(String raw, bool dark) {
    final url = Uri.tryParse(raw);
    if (url == null || (title(url) == null && !_home(url))) return raw;
    final params = {...url.queryParametersAll};
    if (cabinet(url)) {
      params.removeWhere((k, _) => const {'token', 'ticket', 'access_token'}.contains(k.toLowerCase()));
    }
    return url.replace(queryParameters: {
      ...params,
      'app': '1',
      'giao_dien': dark ? 'toi' : 'sang',
    }).toString();
  }

  static Uri login(Uri target, String ticket) {
    if (!own(target) || target.path == _login.path || ticket.trim().isEmpty) {
      throw const FormatException();
    }
    return _login.replace(queryParameters: {
      'ticket': ticket,
      'redirect': target.toString().substring(target.origin.length),
    });
  }

  /// Do not copy query strings from the current page into the next URL.
  static String links(bool dark) => '''
    (() => {
      if (window.top !== window || location.origin !== ${jsonEncode(_site.origin)}) return;
      const pages = ${jsonEncode(titles.keys.toList())};
      if (!pages.includes(location.pathname) || window.__vkvLinks) return;
      window.__vkvLinks = true;
      const cabinets = ${jsonEncode(cabinetPages.keys.toList())};
      const file = new RegExp(${jsonEncode(filePattern)}, 'i');
      document.addEventListener('click', event => {
        const a = event.target.closest?.('a[href]');
        if (!a || event.defaultPrevented || !event.isTrusted) return;
        const u = new URL(a.href, location.href);
        if (u.username || u.password) return;
        if (u.origin !== location.origin) {
          if (u.protocol === 'https:' && a.target === '_blank') a.target = '_self';
          return;
        }
        if (file.test(u.pathname)) {
          a.removeAttribute('download');
          a.target = '_self';
        } else if (pages.includes(u.pathname) && !a.getAttribute('href').startsWith('#')) {
          if (cabinets.includes(u.pathname)) {
            for (const k of [...u.searchParams.keys()]) {
              if (['token','ticket','access_token'].includes(k.toLowerCase())) u.searchParams.delete(k);
            }
          }
          u.searchParams.set('app','1');
          u.searchParams.set('giao_dien','${dark ? 'toi' : 'sang'}');
          a.href = u.href;
          a.target = '_self';
        }
      }, true);
      if (cabinets.includes(location.pathname)) {
        ${ChamTuWeb.enhance}
      }
    })();
  ''';

  static String filename(Uri source, String? disposition, String? mime) {
    final header = disposition ?? '';
    final extended = RegExp(r"filename\*=UTF-8''([^;]+)", caseSensitive: false).firstMatch(header);
    final simple = RegExp(r'filename="?([^";]+)', caseSensitive: false).firstMatch(header);
    String? name;
    if (extended != null) {
      try { name = Uri.decodeComponent(extended[1]!.trim()); } on FormatException {
        // Fall back to the ASCII filename.
      } on ArgumentError {
        // Invalid UTF-8 sequences also fall back.
      }
    }
    name ??= simple?[1] ?? source.pathSegments.last;
    name = AnToan.tenFile(name).replaceAll(RegExp(r'[\u202a-\u202e\u2066-\u2069]'), '');
    if (RegExp(r'^(com[1-9]|lpt[1-9]|con|aux|nul|prn)\.', caseSensitive: false).hasMatch(name)) {
      name = 'vkv-$name';
    }
    final ext = const {
      'application/pdf': 'pdf', 'text/csv': 'csv', 'text/plain': 'txt',
      'image/png': 'png', 'image/jpeg': 'jpg', 'image/webp': 'webp',
      'application/vnd.ms-excel': 'xls',
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet': 'xlsx',
      'application/vnd.openxmlformats-officedocument.wordprocessingml.document': 'docx',
      'application/vnd.openxmlformats-officedocument.presentationml.presentation': 'pptx',
    }[mime];
    if (!_file.hasMatch(name) || name.toLowerCase().endsWith('.php')) {
      if (ext == null) throw const FormatException();
      return 'tai-lieu.$ext';
    }
    return name;
  }

  static const maxBytes = 256 * 1024 * 1024;
  static const _timeout = Duration(seconds: 30);

  /// Stream to a private folder, following only redirects on the login origin.
  /// Never open a login or access-denied page as if it were a PDF or workbook.
  static Future<File> fetch(
    HttpClient client, Uri source, String? ticket, Directory folder,
  ) async {
    if (!download(source)) throw const FormatException();
    Uri next = ticket == null ? source : login(source, ticket);
    final cookies = <String, Cookie>{};
    for (var i = 0; i < 6; i++) {
      if (!own(next)) throw const FormatException();
      final request = await client.getUrl(next).timeout(_timeout);
      request.followRedirects = false;
      request.cookies.addAll(cookies.values);
      final response = await request.close().timeout(_timeout);
      if (response.isRedirect) {
        final location = response.headers.value(HttpHeaders.locationHeader);
        if (location == null) throw const FormatException();
        for (final cookie in response.cookies) {
          cookies[cookie.name] = cookie;
        }
        next = next.resolve(location);
        await response.drain<void>().timeout(_timeout);
        continue;
      }
      final mime = response.headers.contentType?.mimeType;
      if (response.statusCode != 200 || const ['text/html', 'application/json', 'application/xhtml+xml'].contains(mime)) {
        throw const FormatException();
      }
      if (response.contentLength > maxBytes) throw const FileTooLarge();
      final name = filename(source, response.headers.value(HttpHeaders.contentDisposition), mime);
      final file = File('${folder.path}/$name');
      final out = file.openWrite();
      var size = 0;
      final header = <int>[];
      try {
        await out.addStream(response.timeout(_timeout).map((data) {
          size += data.length;
          if (size > maxBytes) throw const FileTooLarge();
          if (header.length < 512) header.addAll(data.take(512 - header.length));
          return data;
        }));
      } finally {
        await out.close();
      }
      final prefix = utf8.decode(header, allowMalformed: true).trimLeft().toLowerCase();
      if (size == 0 || prefix.startsWith('<!doctype html') ||
          prefix.startsWith('<html') || prefix.startsWith('<form') ||
          (name.toLowerCase().endsWith('.pdf') && !prefix.startsWith('%pdf-'))) {
        throw const FormatException();
      }
      return file;
    }
    throw const FormatException();
  }
}

class FileTooLarge implements Exception {
  const FileTooLarge();
}
