import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

import '../config.dart';
import '../models/chat_models.dart';
import 'auth_service.dart';

/// Máy chủ báo phiên hết hạn (401) thì đăng nhập lại ngầm, lượt hỏi tin kế tiếp dùng phiên mới.
class _GiuPhienClient extends http.BaseClient {
  _GiuPhienClient(this._trong);
  final http.Client _trong;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final res = await _trong.send(request);
    if (res.statusCode == 401 && request.headers.containsKey('Authorization')) {
      unawaited(AuthService.lamMoiPhien());
    }
    return res;
  }

  @override
  void close() => _trong.close();
}

class ChatService {
  // FCM chỉ đánh thức luồng đọc đã xác thực, không đưa payload vào lịch sử.
  static final _updates = StreamController<int>.broadcast();
  static Stream<int> get updates => _updates.stream;

  static void notifyMessage(int conversationId) {
    if (conversationId > 0 && _updates.hasListener)
      _updates.add(conversationId);
  }

  static Future<Map<String, String>> _authHeader() async {
    final token = await AuthService.getToken();
    return {'Authorization': 'Bearer $token'};
  }

  // Tái sử dụng kết nối HTTP. Token luôn đọc tại thời điểm gửi, không gắn
  // trực tiếp lên client hoặc ghi vào cache hội thoại.
  static final http.Client _client = _GiuPhienClient(http.Client());
  static Map<String, dynamic> thongTinDs = {};
  static bool danhSachOffline = false;
  static String? _owner;
  static Future<List<ChatConversation>>? _inFlight;
  static String? _inFlightToken;
  static String? _lastSaved;

  static Future<File> _fileCacheHoiThoai(String id) async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/cache_chat_conversations_$id.json');
  }

  static Future<List<ChatConversation>> getConversations() async {
    final token = await AuthService.getToken();
    if (token == null || token.isEmpty) {
      _owner = null;
      _inFlightToken = null;
      _lastSaved = null;
      thongTinDs = {};
      return [];
    }
    // Home, thông báo và tab Chat có thể yêu cầu đồng thời.
    if (_inFlight != null && _inFlightToken == token) return _inFlight!;
    _inFlightToken = token;
    final request = _taiHoiThoai(token);
    _inFlight = request;
    try {
      return await request;
    } finally {
      if (identical(request, _inFlight)) {
        _inFlight = null;
        _inFlightToken = null;
      }
    }
  }

  static Future<List<ChatConversation>> _taiHoiThoai(
    String token, [
    bool daThuLai = false,
  ]) async {
    final id =
        int.tryParse((await AuthService.getCurrentUser())['id'] ?? '') ?? 0;
    if (_inFlightToken != token) return [];
    if (_owner != '$id') {
      _owner = '$id';
      _lastSaved = null;
      thongTinDs = {};
      danhSachOffline = false;
    }
    try {
      final res = await _client
          .get(
            Uri.parse('${AppConfig.apiChatConversations}?ban=2'),
            headers: {'Authorization': 'Bearer $token'},
          )
          .timeout(const Duration(seconds: 12));
      if (_inFlightToken != token || await AuthService.getToken() != token)
        return [];
      if (res.statusCode == 401 && !daThuLai && await AuthService.lamMoiPhien()) {
        final moi = await AuthService.getToken();
        if (moi != null) {
          _inFlightToken = moi;
          return _taiHoiThoai(moi, true);
        }
      }
      if (res.statusCode == 401 || res.statusCode == 403) {
        thongTinDs = {};
        danhSachOffline = false;
        return [];
      }
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      if (data['success'] != true) {
        thongTinDs = {};
        return [];
      }
      final raw = data['data'] as List;
      final ds = raw.map((e) => ChatConversation.fromJson(e)).toList();
      thongTinDs = Map<String, dynamic>.from(data)..remove('data');
      danhSachOffline = false;
      if (id > 0) {
        final snapshot = jsonEncode(raw);
        if (_lastSaved != snapshot) {
          try {
            await (await _fileCacheHoiThoai('$id')).writeAsString(snapshot);
            if (_inFlightToken == token) _lastSaved = snapshot;
          } on Exception {
            // Trả danh sách trực tuyến kể cả khi ổ đĩa đầy.
          }
        }
      }
      return _inFlightToken == token ? ds : [];
    } catch (_) {
      if (_inFlightToken != token ||
          id <= 0 ||
          await AuthService.getToken() != token)
        return [];
      danhSachOffline = true;
      try {
        final file = await _fileCacheHoiThoai('$id');
        final raw = jsonDecode(await file.readAsString()) as List;
        if (_inFlightToken != token) return [];
        return raw.map((e) => ChatConversation.fromJson(e)).toList();
      } catch (_) {
        return [];
      }
    }
  }

  /// [afterId]: lấy tin MỚI HƠN id này (dùng để polling liên tục).
  /// [beforeId]: lấy tin CŨ HƠN id này (dùng để cuộn lên xem lịch sử).
  static Future<List<ChatMessage>> getMessages(
    int conversationId, {
    int afterId = 0,
    int beforeId = 0,
    int? limit,
    void Function(List<String>)? onTyping,
  }) async {
    final params = {'conversation_id': '$conversationId'};
    if (limit != null) params['limit'] = limit.clamp(1, 100).toString();
    if (onTyping != null) params['with_typing'] = '1';
    if (afterId > 0) params['after_id'] = '$afterId';
    if (beforeId > 0) params['before_id'] = '$beforeId';
    final uri = Uri.parse(
      AppConfig.apiChatMessages,
    ).replace(queryParameters: params);
    final res = await _client
        .get(uri, headers: await _authHeader())
        .timeout(const Duration(seconds: 12));
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (data['success'] != true) throw Exception('Chưa tải được tin nhắn.');
    if (data['dang_nhap'] is List) {
      onTyping?.call((data['dang_nhap'] as List).whereType<String>().toList());
    }
    return (data['data'] as List).map((e) => ChatMessage.fromJson(e)).toList();
  }

  /// Gửi tin nhắn text. [filePath] khác null thì gửi kèm ảnh/file (dùng
  /// multipart) - 1 API DUY NHẤT xử lý cả 3 loại (đúng thiết kế backend).
  /// [replyToMessageId] khác null -> gửi kèm trả lời trích dẫn 1 tin cụ thể.
  static Future<ChatMessage?> sendMessage({
    required int conversationId,
    String? noiDung,
    String? filePath,
    int? replyToMessageId,
    int? coChu,
    int? durationGiay,
    String? clientMessageId,
  }) async {
    Future<http.Response> gui() async {
      final token = await AuthService.getToken();
      final request = http.MultipartRequest(
        'POST',
        Uri.parse(AppConfig.apiChatSend),
      );
      request.headers['Authorization'] = 'Bearer $token';
      request.fields['conversation_id'] = '$conversationId';
      if (clientMessageId != null)
        request.fields['client_message_id'] = clientMessageId;
      if (noiDung != null && noiDung.isNotEmpty)
        request.fields['noi_dung'] = noiDung;
      if (replyToMessageId != null)
        request.fields['reply_to_message_id'] = '$replyToMessageId';
      if (coChu != null) request.fields['co_chu'] = '$coChu';
      if (durationGiay != null)
        request.fields['duration_giay'] = '$durationGiay';
      if (filePath != null)
        request.files.add(await http.MultipartFile.fromPath('file', filePath));
      return _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(Duration(seconds: filePath == null ? 18 : 60));
    }

    var res = await gui();
    // 401 nghĩa là máy chủ chưa nhận tin, nên gửi lại một lần không bị trùng.
    if (res.statusCode == 401 && await AuthService.lamMoiPhien()) {
      res = await gui();
    }
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (data['success'] == false && res.statusCode < 500) return null;
    if (data['success'] != true) throw const FormatException('Thiếu xác nhận');
    return ChatMessage.fromJson(data['message']);
  }

  static Future<void> markRead(int conversationId, int messageId) async {
    await _client
        .post(
          Uri.parse(AppConfig.apiChatMarkRead),
          headers: {...await _authHeader(), 'Content-Type': 'application/json'},
          body: jsonEncode({
            'conversation_id': conversationId,
            'message_id': messageId,
          }),
        )
        .timeout(const Duration(seconds: 15));
  }

  static Future<void> sendTyping(int conversationId) async {
    await _client
        .post(
          Uri.parse(AppConfig.apiChatTyping),
          headers: {...await _authHeader(), 'Content-Type': 'application/json'},
          body: jsonEncode({'conversation_id': conversationId}),
        )
        .timeout(const Duration(seconds: 15));
  }

  static Future<List<String>> getTypingUsers(int conversationId) async {
    final uri = Uri.parse(
      AppConfig.apiChatTyping,
    ).replace(queryParameters: {'conversation_id': '$conversationId'});
    final res = await _client
        .get(uri, headers: await _authHeader())
        .timeout(const Duration(seconds: 15));
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (data['success'] != true) return [];
    return List<String>.from(data['dang_nhap'] ?? []);
  }

  /// Bấm 1 trong 5 loại Reaction (thich/yeu/haha/wow/buon) - bấm lại đúng loại
  /// đang có sẽ TỰ BỎ (toggle), bấm loại khác sẽ ĐỔI sang loại đó.
  static Future<Map<String, dynamic>?> toggleReaction(
    int messageId,
    String loaiReaction,
  ) async {
    final res = await _client
        .post(
          Uri.parse(AppConfig.apiChatLike),
          headers: {...await _authHeader(), 'Content-Type': 'application/json'},
          body: jsonEncode({
            'message_id': messageId,
            'loai_reaction': loaiReaction,
          }),
        )
        .timeout(const Duration(seconds: 15));
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (data['success'] != true) return null;
    return {
      'reaction_cua_toi': data['reaction_cua_toi'],
      'reactions': data['reactions'] is Map
          ? (data['reactions'] as Map).map<String, int>(
              (k, v) => MapEntry('$k', int.tryParse('$v') ?? 0),
            )
          : <String, int>{},
    };
  }

  /// Thu hồi/xóa tin nhắn - chủ tin nhắn thu hồi của mình, hoặc Quản trị Chat
  /// xóa đơn phương tin của bất kỳ ai.
  static Future<bool> recallMessage(int messageId) async {
    final res = await _client
        .post(
          Uri.parse(AppConfig.apiChatRecall),
          headers: {...await _authHeader(), 'Content-Type': 'application/json'},
          body: jsonEncode({'message_id': messageId}),
        )
        .timeout(const Duration(seconds: 15));
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    return data['success'] == true;
  }

  /// Ghim/Bỏ ghim tin nhắn quan trọng (toggle) - trả về trạng thái ghim mới nhất
  static Future<bool?> togglePin(int messageId) async {
    final res = await _client
        .post(
          Uri.parse(AppConfig.apiChatPin),
          headers: {...await _authHeader(), 'Content-Type': 'application/json'},
          body: jsonEncode({'message_id': messageId}),
        )
        .timeout(const Duration(seconds: 15));
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (data['success'] != true) return null;
    return data['is_pinned'] as bool;
  }

  /// Lấy danh sách tin nhắn đã ghim trong 1 cuộc trò chuyện
  static Future<List<Map<String, dynamic>>> getPinnedMessages(
    int conversationId,
  ) async {
    try {
      final uri = Uri.parse(
        AppConfig.apiChatPinnedList,
      ).replace(queryParameters: {'conversation_id': '$conversationId'});
      final res = await _client
          .get(uri, headers: await _authHeader())
          .timeout(const Duration(seconds: 15));
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      if (data['success'] != true) return [];
      return List<Map<String, dynamic>>.from(data['data'] ?? []);
    } catch (e) {
      return [];
    }
  }

  /// Tìm kiếm trong lịch sử chat của 1 cuộc trò chuyện (chỉ tin nhắn văn bản)
  static Future<List<Map<String, dynamic>>> searchMessages(
    int conversationId,
    String tuKhoa,
  ) async {
    final uri = Uri.parse(AppConfig.apiChatSearch).replace(
      queryParameters: {'conversation_id': '$conversationId', 'q': tuKhoa},
    );
    final res = await _client
        .get(uri, headers: await _authHeader())
        .timeout(const Duration(seconds: 15));
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (data['success'] != true) throw StateError('search');
    return List<Map<String, dynamic>>.from(data['data'] ?? []);
  }

  // Không cho phép URL động, chuyển hướng HTTP hay gửi token đến trình duyệt.
  static Future<Map<String, dynamic>> callRequest(
    int conversationId,
    String action,
  ) async {
    if (conversationId <= 0 || !const {'status', 'ticket'}.contains(action)) {
      throw ArgumentError('Yêu cầu cuộc gọi không hợp lệ.');
    }
    final token = await AuthService.getToken();
    if (token == null || token.isEmpty) throw StateError('Cần đăng nhập.');
    final request =
        http.Request(
            'POST',
            Uri.https('viettelkhuvuc.com', '/api/chat/calls.php'),
          )
          ..followRedirects = false
          ..headers.addAll({
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          })
          ..body = jsonEncode({
            'action': action,
            'conversation_id': conversationId,
          });
    final res = await _client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 8));
    if (res.statusCode != 200 || (await AuthService.getToken()) != token) {
      throw StateError('Chưa kết nối được cuộc gọi.');
    }
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (data is! Map<String, dynamic> || data['success'] != true) {
      throw const FormatException('Không có thông tin cuộc gọi.');
    }
    return data;
  }

  /// Tạo 1 cuộc Bình chọn mới trong cuộc trò chuyện
  static Future<ChatMessage?> createPoll({
    required int conversationId,
    required String cauHoi,
    required List<String> options,
    bool choPhepChonNhieu = false,
  }) async {
    final res = await _client
        .post(
          Uri.parse(AppConfig.apiChatPollCreate),
          headers: {...await _authHeader(), 'Content-Type': 'application/json'},
          body: jsonEncode({
            'conversation_id': conversationId,
            'cau_hoi': cauHoi,
            'options': options,
            'cho_phep_chon_nhieu': choPhepChonNhieu,
          }),
        )
        .timeout(const Duration(seconds: 15));
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (data['success'] == false && res.statusCode < 500) return null;
    final raw = data['message'];
    if (data['success'] != true || raw is! Map<String, dynamic>)
      throw const FormatException();
    final message = ChatMessage.fromJson(raw);
    if (message.id <= 0 ||
        message.conversationId != conversationId ||
        message.loai != 'poll')
      throw const FormatException();
    return message;
  }

  static Future<PollData?> refreshPoll(ChatMessage message) async {
    if (message.id <= 0 || message.loai != 'poll' || message.daThuHoi)
      return null;
    final page = await getMessages(
      message.conversationId,
      beforeId: message.id + 1,
      limit: 1,
    );
    if (page.isEmpty) return null;
    final target = page.first;
    if (target.id != message.id ||
        target.conversationId != message.conversationId ||
        target.loai != 'poll' ||
        target.daThuHoi ||
        target.poll?.ready != true)
      return null;
    return target.poll;
  }

  /// Bấm chọn/bỏ chọn 1 lựa chọn trong Bình chọn - trả về danh sách lựa chọn mới nhất
  static Future<List<PollOption>?> votePoll(int optionId) async {
    final res = await _client
        .post(
          Uri.parse(AppConfig.apiChatPollVote),
          headers: {...await _authHeader(), 'Content-Type': 'application/json'},
          body: jsonEncode({'option_id': optionId}),
        )
        .timeout(const Duration(seconds: 15));
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (data['success'] != true) return null;
    final list = PollOption.readList(data['options']);
    return list.length < 2 ? null : list;
  }

  /// Gửi vị trí hiện tại
  static Future<ChatMessage?> sendLocation({
    required int conversationId,
    required double lat,
    required double lng,
  }) async {
    final token = await AuthService.getToken();
    final res = await _client
        .post(
          Uri.parse(AppConfig.apiChatSend),
          headers: {
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/x-www-form-urlencoded',
          },
          body: {
            'conversation_id': '$conversationId',
            'lat': '$lat',
            'lng': '$lng',
          },
        )
        .timeout(const Duration(seconds: 15));
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (data['success'] != true) return null;
    return ChatMessage.fromJson(data['message']);
  }

  /// Chuyển tiếp 1 tin nhắn sang cuộc trò chuyện khác
  static Future<bool> forwardMessage({
    required int messageId,
    required int targetConversationId,
  }) async {
    final res = await _client
        .post(
          Uri.parse(AppConfig.apiChatForward),
          headers: {...await _authHeader(), 'Content-Type': 'application/json'},
          body: jsonEncode({
            'message_id': messageId,
            'target_conversation_id': targetConversationId,
          }),
        )
        .timeout(const Duration(seconds: 15));
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    return data['success'] == true;
  }

  /// Tạo 1 nhắc hẹn mới trong cuộc trò chuyện
  static Future<ChatMessage?> createReminder({
    required int conversationId,
    required String tieuDe,
    String? moTa,
    required DateTime thoiGianNhac,
  }) async {
    final gioChuoi =
        '${thoiGianNhac.year.toString().padLeft(4, '0')}-${thoiGianNhac.month.toString().padLeft(2, '0')}-${thoiGianNhac.day.toString().padLeft(2, '0')} '
        '${thoiGianNhac.hour.toString().padLeft(2, '0')}:${thoiGianNhac.minute.toString().padLeft(2, '0')}:00';
    final res = await _client
        .post(
          Uri.parse(AppConfig.apiChatReminderCreate),
          headers: {...await _authHeader(), 'Content-Type': 'application/json'},
          body: jsonEncode({
            'conversation_id': conversationId,
            'tieu_de': tieuDe,
            'mo_ta': moTa,
            'thoi_gian_nhac': gioChuoi,
          }),
        )
        .timeout(const Duration(seconds: 15));
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (data['success'] != true) return null;
    return ChatMessage.fromJson(data['message']);
  }

  // ============================================================================
  // QUẢN LÝ NHÓM CHAT - tạo nhóm, thêm/xóa thành viên, bầu Trưởng/Phó nhóm,
  // đổi thông tin nhóm, giải tán nhóm - trước đây CHỈ làm được qua web Admin.
  // ============================================================================

  /// Tạo nhóm chat mới - trả về conversation_id nếu thành công, null nếu lỗi
  /// (kèm lý do trong [loi] nếu truyền vào).
  static Future<int?> taoNhom({
    required String tenNhom,
    required List<int> thanhVien,
  }) async {
    final res = await _client
        .post(
          Uri.parse(AppConfig.apiChatTaoNhom),
          headers: {...await _authHeader(), 'Content-Type': 'application/json'},
          body: jsonEncode({'ten_nhom': tenNhom, 'thanh_vien': thanhVien}),
        )
        .timeout(const Duration(seconds: 20));
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (data['success'] != true) return null;
    return int.tryParse('${data['conversation_id']}');
  }

  static Future<String?> themThanhVien({
    required int conversationId,
    required List<int> thanhVien,
  }) async {
    final res = await _client
        .post(
          Uri.parse(AppConfig.apiChatThemThanhVien),
          headers: {...await _authHeader(), 'Content-Type': 'application/json'},
          body: jsonEncode({
            'conversation_id': conversationId,
            'thanh_vien': thanhVien,
          }),
        )
        .timeout(const Duration(seconds: 15));
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (data['success'] == true) return null;
    return data['message']?.toString() ?? 'Thêm thành viên thất bại.';
  }

  static Future<String?> xoaThanhVien({
    required int conversationId,
    required int customerId,
  }) async {
    final res = await _client
        .post(
          Uri.parse(AppConfig.apiChatXoaThanhVien),
          headers: {...await _authHeader(), 'Content-Type': 'application/json'},
          body: jsonEncode({
            'conversation_id': conversationId,
            'customer_id': customerId,
          }),
        )
        .timeout(const Duration(seconds: 15));
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (data['success'] == true) return null;
    return data['message']?.toString() ?? 'Xóa thành viên thất bại.';
  }

  /// Tự rời khỏi nhóm - nếu là Trưởng nhóm, hệ thống TỰ ĐỘNG chuyển quyền
  /// cho người khác (không cần app xử lý gì thêm).
  static Future<String?> roiNhom(int conversationId) async {
    final res = await _client
        .post(
          Uri.parse(AppConfig.apiChatRoiNhom),
          headers: {...await _authHeader(), 'Content-Type': 'application/json'},
          body: jsonEncode({'conversation_id': conversationId}),
        )
        .timeout(const Duration(seconds: 15));
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (data['success'] == true) return null;
    return data['message']?.toString() ?? 'Rời nhóm thất bại.';
  }

  /// Đổi vai trò 1 thành viên - [vaiTroMoi]: 'thanh_vien' | 'pho_nhom' | 'truong_nhom'
  static Future<String?> doiVaiTro({
    required int conversationId,
    required int customerId,
    required String vaiTroMoi,
  }) async {
    final res = await _client
        .post(
          Uri.parse(AppConfig.apiChatDoiVaiTro),
          headers: {...await _authHeader(), 'Content-Type': 'application/json'},
          body: jsonEncode({
            'conversation_id': conversationId,
            'customer_id': customerId,
            'vai_tro_moi': vaiTroMoi,
          }),
        )
        .timeout(const Duration(seconds: 15));
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (data['success'] == true) return null;
    return data['message']?.toString() ?? 'Đổi vai trò thất bại.';
  }

  /// Đổi tên và/hoặc ảnh đại diện nhóm - [anhMoi] không bắt buộc.
  static Future<String?> doiThongTinNhom({
    required int conversationId,
    String? tenNhomMoi,
    String? duongDanAnhMoi,
  }) async {
    final token = await AuthService.getToken();
    final request = http.MultipartRequest(
      'POST',
      Uri.parse(AppConfig.apiChatDoiThongTinNhom),
    );
    request.headers['Authorization'] = 'Bearer $token';
    request.fields['conversation_id'] = '$conversationId';
    if (tenNhomMoi != null && tenNhomMoi.isNotEmpty)
      request.fields['ten_nhom'] = tenNhomMoi;
    if (duongDanAnhMoi != null)
      request.files.add(
        await http.MultipartFile.fromPath('anh_dai_dien', duongDanAnhMoi),
      );

    final streamed = await request.send().timeout(const Duration(seconds: 30));
    final res = await http.Response.fromStream(streamed);
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (data['success'] == true) return null;
    return data['message']?.toString() ?? 'Cập nhật thông tin nhóm thất bại.';
  }

  static Future<String?> giaiTanNhom(int conversationId) async {
    final res = await _client
        .post(
          Uri.parse(AppConfig.apiChatGiaiTanNhom),
          headers: {...await _authHeader(), 'Content-Type': 'application/json'},
          body: jsonEncode({'conversation_id': conversationId}),
        )
        .timeout(const Duration(seconds: 15));
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (data['success'] == true) return null;
    return data['message']?.toString() ?? 'Giải tán nhóm thất bại.';
  }

  static Future<List<ChatGroupMember>> layThanhVienNhom(
    int conversationId,
  ) async {
    try {
      final uri = Uri.parse(
        AppConfig.apiChatThanhVien,
      ).replace(queryParameters: {'conversation_id': '$conversationId'});
      final res = await _client
          .get(uri, headers: await _authHeader())
          .timeout(const Duration(seconds: 15));
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      if (data['success'] != true) return [];
      return (data['data'] as List)
          .map((e) => ChatGroupMember.fromJson(e))
          .toList();
    } catch (e) {
      return [];
    }
  }

  /// Danh sách toàn bộ nhân viên - dùng cho màn chọn thành viên khi tạo/thêm vào nhóm.
  static Future<List<ChatLienHe>> layDanhSachLienHe() async {
    try {
      final res = await _client
          .get(
            Uri.parse(AppConfig.apiChatDanhSachLienHe),
            headers: await _authHeader(),
          )
          .timeout(const Duration(seconds: 15));
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      if (data['success'] != true) return [];
      return (data['data'] as List).map((e) => ChatLienHe.fromJson(e)).toList();
    } catch (e) {
      return [];
    }
  }

  /// Ai đã xem 1 tin nhắn (kiểu Zalo) - trả về danh sách {customer_id, name}
  static Future<List<Map<String, dynamic>>> layAiDaXem(int messageId) async {
    try {
      final uri = Uri.parse(
        AppConfig.apiChatAiDaXem,
      ).replace(queryParameters: {'message_id': '$messageId'});
      final res = await _client
          .get(uri, headers: await _authHeader())
          .timeout(const Duration(seconds: 15));
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      if (data['success'] != true) return [];
      return List<Map<String, dynamic>>.from(data['data'] ?? []);
    } catch (e) {
      return [];
    }
  }

  /// Ai đã thả reaction cho 1 tin nhắn, kèm đúng loại reaction từng người
  static Future<List<Map<String, dynamic>>> layAiDaThich(int messageId) async {
    try {
      final uri = Uri.parse(
        AppConfig.apiChatAiDaThich,
      ).replace(queryParameters: {'message_id': '$messageId'});
      final res = await _client
          .get(uri, headers: await _authHeader())
          .timeout(const Duration(seconds: 15));
      final data = jsonDecode(utf8.decode(res.bodyBytes));
      if (data['success'] != true) return [];
      return List<Map<String, dynamic>>.from(data['data'] ?? []);
    } catch (e) {
      return [];
    }
  }

  /// Toàn bộ Ảnh/File đã gửi trong 1 cuộc trò chuyện - phục vụ màn "Xem Ảnh,
  /// File, Link" kiểu Zalo.
  /// Xoá nhiều đoạn chat ở phía mình; trả về mã các đoạn đã xoá.
  static Future<List<int>> xoaCuoc(List<int> ids) async {
    final data = await _postJson(AppConfig.apiChatTuyChon, {
      'hanh_dong': 'xoa_cuoc',
      'conversation_ids': ids,
    });
    return [
      for (final id in (data['da_xoa'] as List? ?? const []))
        int.tryParse('$id') ?? 0,
    ];
  }

  /// Ảnh, tệp và các tin có đường link của cuộc trò chuyện. Lỗi thì ném ra
  /// để màn hình cho thử lại, không báo nhầm là "chưa có".
  static Future<({List<ChatMessage> tep, List<ChatMessage> link})>
  layMediaFiles(int conversationId) async {
    final uri = Uri.parse(
      AppConfig.apiChatMediaFiles,
    ).replace(queryParameters: {'conversation_id': '$conversationId'});
    final res = await _client
        .get(uri, headers: await _authHeader())
        .timeout(const Duration(seconds: 15));
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (data['success'] != true) {
      throw Exception('${data['message'] ?? 'Lỗi máy chủ'}');
    }
    List<ChatMessage> doc(dynamic ds) => [
      for (final e in (ds as List? ?? const []))
        ChatMessage.fromJson(Map<String, dynamic>.from(e as Map)),
    ];
    return (tep: doc(data['data']), link: doc(data['links']));
  }

  /// Báo cho server biết mình ĐANG HOẠT ĐỘNG - gọi định kỳ trong lúc mở màn
  /// Chat để các thành viên khác thấy mình đang online. Lỗi thì bỏ qua lặng
  /// lẽ (tính năng phụ, không ảnh hưởng luồng chính).
  static Future<void> ping() async {
    try {
      await _client
          .post(Uri.parse(AppConfig.apiChatPing), headers: await _authHeader())
          .timeout(const Duration(seconds: 10));
    } catch (e) {}
  }

  // ============================================================ v3: OA, Trợ lý @Chat, Việc, Hộp thư OA

  static Future<Map<String, dynamic>> _getJson(
    String url, [
    Map<String, String>? params,
  ]) async {
    final uri = Uri.parse(url).replace(
      queryParameters: (params == null || params.isEmpty) ? null : params,
    );
    final res = await _client
        .get(uri, headers: await _authHeader())
        .timeout(const Duration(seconds: 20));
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (data is! Map || data['success'] != true) {
      throw Exception(
        data is Map
            ? '${data['message'] ?? 'Lỗi máy chủ (mã ${res.statusCode})'}'
            : 'Lỗi máy chủ (mã ${res.statusCode})',
      );
    }
    return Map<String, dynamic>.from(data);
  }

  static Future<Map<String, dynamic>> _postJson(
    String url,
    Map<String, dynamic> body,
  ) async {
    final res = await _client
        .post(
          Uri.parse(url),
          headers: {...await _authHeader(), 'Content-Type': 'application/json'},
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 30));
    final data = jsonDecode(utf8.decode(res.bodyBytes));
    if (data is! Map || data['success'] != true) {
      throw Exception(
        data is Map
            ? '${data['message'] ?? 'Lỗi máy chủ (mã ${res.statusCode})'}'
            : 'Lỗi máy chủ (mã ${res.statusCode})',
      );
    }
    return Map<String, dynamic>.from(data);
  }

  // ---------------------------------------------- Bạn bè, tuỳ chọn cuộc trò chuyện

  static const mayChuCu = 'Tính năng này cần máy chủ bản mới.';

  /// API mới: máy chủ chưa cập nhật trả trang 404 (không phải JSON).
  static Future<Map<String, dynamic>> _moi(
    Future<Map<String, dynamic>> Function() goi,
  ) async {
    try {
      return await goi();
    } on FormatException {
      throw Exception(mayChuCu);
    }
  }

  /// Câu báo lỗi để hiện cho người dùng.
  static String loiChu(Object e) => e is Exception
      ? e.toString().replaceFirst('Exception: ', '')
      : 'Không kết nối được máy chủ.';

  static List<NguoiBan> _dsNguoi(dynamic raw, String quanHe) => raw is List
      ? raw
            .whereType<Map>()
            .map(
              (e) => NguoiBan.fromJson(Map<String, dynamic>.from(e), quanHe),
            )
            .toList()
      : <NguoiBan>[];

  static Future<DanhBa> layDanhBa() async {
    final d = await _moi(() => _getJson(AppConfig.apiChatBanBe));
    return DanhBa(
      ban: _dsNguoi(d['ban'], 'ban'),
      den: _dsNguoi(d['den'], 'cho_toi_duyet'),
      di: _dsNguoi(d['di'], 'da_gui'),
    );
  }

  static Future<List<NguoiBan>> timBan(String q) async {
    final d = await _moi(
      () => _getJson(AppConfig.apiChatBanBe, {'hanh_dong': 'tim', 'q': q}),
    );
    return _dsNguoi(d['data'], 'la');
  }

  static Future<String> maKetBan({bool doi = false}) async {
    final d = await _moi(
      () => doi
          ? _postJson(AppConfig.apiChatBanBe, {'hanh_dong': 'ma_moi'})
          : _getJson(AppConfig.apiChatBanBe, {'hanh_dong': 'ma'}),
    );
    return '${d['ma'] ?? ''}';
  }

  static Future<NguoiBan> xemMaBan(String ma) async {
    final d = await _moi(
      () => _getJson(AppConfig.apiChatBanBe, {
        'hanh_dong': 'xem_ma',
        'ma': ma,
      }),
    );
    final ds = _dsNguoi(d['data'], 'la');
    if (ds.isEmpty) throw Exception('Mã không còn hiệu lực.');
    return ds.first;
  }

  /// Gửi lời mời; trả quan hệ sau đó ('da_gui' hoặc 'ban').
  static Future<String> moiKetBan({int? id, String? q, String? ma}) async {
    final d = await _moi(
      () => _postJson(AppConfig.apiChatBanBe, {
        'hanh_dong': 'gui',
        if (id != null) 'customer_id': id,
        if (q != null) 'q': q,
        if (ma != null) 'ma': ma,
      }),
    );
    return '${d['quan_he'] ?? 'da_gui'}';
  }

  static Future<void> chapNhanBan(int id) => _moi(
    () => _postJson(AppConfig.apiChatBanBe, {
      'hanh_dong': 'chap_nhan',
      'customer_id': id,
    }),
  );

  /// Từ chối, thu hồi lời mời hoặc huỷ kết bạn.
  static Future<void> goBan(int id) => _moi(
    () => _postJson(AppConfig.apiChatBanBe, {
      'hanh_dong': 'go',
      'customer_id': id,
    }),
  );

  static Future<int> moChatRieng(int customerId) async {
    final d = await _moi(
      () => _postJson(AppConfig.apiChatBanBe, {
        'hanh_dong': 'mo_chat',
        'customer_id': customerId,
      }),
    );
    return int.tryParse('${d['conversation_id']}') ?? 0;
  }

  static Future<TuyChonCuoc> layTuyChon(int conversationId) async =>
      TuyChonCuoc.fromJson(
        await _moi(
          () => _getJson(AppConfig.apiChatTuyChon, {
            'conversation_id': '$conversationId',
          }),
        ),
      );

  static Future<void> datTatBao(int conversationId, bool tat) => _moi(
    () => _postJson(AppConfig.apiChatTuyChon, {
      'hanh_dong': 'tat_bao',
      'conversation_id': conversationId,
      'tat': tat,
    }),
  );

  static Future<void> datMoTaNhom(int conversationId, String moTa) => _moi(
    () => _postJson(AppConfig.apiChatTuyChon, {
      'hanh_dong': 'mo_ta',
      'conversation_id': conversationId,
      'mo_ta': moTa,
    }),
  );

  /// Bật/tắt/đổi mã mời nhóm; trả mã đang dùng (null nếu tắt).
  static Future<String?> datMaNhom(
    int conversationId, {
    required bool bat,
    bool doi = false,
  }) async {
    final d = await _moi(
      () => _postJson(AppConfig.apiChatTuyChon, {
        'hanh_dong': 'link',
        'conversation_id': conversationId,
        'bat': bat,
        'doi': doi,
      }),
    );
    return d['ma'] == null ? null : '${d['ma']}';
  }

  static Future<Map<String, dynamic>> xemMaNhom(String ma) => _moi(
    () => _getJson(AppConfig.apiChatTuyChon, {
      'hanh_dong': 'xem_ma_nhom',
      'ma': ma,
    }),
  );

  static Future<int> thamGiaNhom(String ma) async {
    final d = await _moi(
      () => _postJson(AppConfig.apiChatTuyChon, {
        'hanh_dong': 'tham_gia',
        'ma': ma,
      }),
    );
    return int.tryParse('${d['conversation_id']}') ?? 0;
  }

  static Future<int> cloudCuaToi() async {
    final d = await _moi(
      () => _postJson(AppConfig.apiChatTuyChon, {'hanh_dong': 'cloud'}),
    );
    return int.tryParse('${d['conversation_id']}') ?? 0;
  }

  /// Bảng tin OA Vĩnh Hưng: [beforeId] để tải trang sau; [danhDau] = đánh dấu đã xem bảng tin
  static Future<OaKetQua> layOa({
    int beforeId = 0,
    String chuyenMuc = '',
    String tuKhoa = '',
    bool danhDau = false,
    int soLuong = 12,
  }) async {
    final p = <String, String>{'limit': '$soLuong'};
    if (beforeId > 0) p['before_id'] = '$beforeId';
    if (chuyenMuc.isNotEmpty) p['chuyen_muc'] = chuyenMuc;
    if (tuKhoa.isNotEmpty) p['q'] = tuKhoa;
    if (danhDau) p['danh_dau'] = '1';
    final d = await _getJson(AppConfig.apiChatOa, p);
    final bai = (d['bai'] is List)
        ? (d['bai'] as List)
              .whereType<Map>()
              .map((e) => OaBai.fromJson(Map<String, dynamic>.from(e)))
              .toList()
        : <OaBai>[];
    return OaKetQua(
      oa: OaThongTin.fromJson(Map<String, dynamic>.from(d['oa'] as Map)),
      bai: bai,
      conNua: d['con_nua'] == true,
      laNhanVienOa: d['la_nv_oa'] == true,
    );
  }

  /// Bài viết đầy đủ (dạng khối) theo id tin tức
  static Future<OaBaiChiTiet> layOaBai(int newsId) async {
    final d = await _getJson(AppConfig.apiChatOaBai, {'id': '$newsId'});
    return OaBaiChiTiet.fromJson(Map<String, dynamic>.from(d['bai'] as Map));
  }

  /// Mở (tạo nếu chưa có) hộp thư "Nhắn tin" với OA – trả conversation_id
  static Future<int> moOaHotro() async {
    final d = await _getJson(AppConfig.apiChatOaHotro);
    final v = d['conversation_id'];
    return v is int ? v : int.tryParse('$v') ?? 0;
  }

  /// Mở hộp Trợ lý @Chat riêng – trả {conversation_id, ten, goi_y: [..]}
  static Future<Map<String, dynamic>> moTroLy() =>
      _getJson(AppConfig.apiChatTroLy);

  /// Việc được giao qua @Chat: [loai] = 'cua_toi' (mình nhận) | 'toi_giao'
  static Future<List<ChatViec>> layViec({String loai = 'cua_toi'}) async {
    final d = await _getJson(AppConfig.apiChatViec, {'loai': loai});
    return (d['data'] is List)
        ? (d['data'] as List)
              .whereType<Map>()
              .map((e) => ChatViec.fromJson(Map<String, dynamic>.from(e)))
              .toList()
        : <ChatViec>[];
  }

  /// Đổi trạng thái việc: moi | dang_lam | xong (chỉ người nhận hoặc người giao)
  static Future<void> capNhatViec(int viecId, String trangThai) async {
    await _postJson(AppConfig.apiChatViec, {
      'viec_id': viecId,
      'trang_thai': trangThai,
    });
  }

  /// Hộp thư OA (nhân viên được cấp quyền): [trangThai] = cho | da_tra_loi | xong | tat_ca
  static Future<Map<String, dynamic>> layHopThuOa({
    String trangThai = 'cho',
    String tuKhoa = '',
  }) async {
    final d = await _getJson(AppConfig.apiChatOaHopThu, {
      'trang_thai': trangThai,
      if (tuKhoa.isNotEmpty) 'q': tuKhoa,
    });
    final ds = (d['data'] is List)
        ? (d['data'] as List)
              .whereType<Map>()
              .map((e) => HopThuOa.fromJson(Map<String, dynamic>.from(e)))
              .toList()
        : <HopThuOa>[];
    return {
      'ds': ds,
      'dem': (d['dem'] is Map)
          ? Map<String, dynamic>.from(d['dem'] as Map)
          : <String, dynamic>{},
    };
  }

  /// Thao tác hộp thư OA: nhan | xong | mo_lai | bat_ai | tat_ai
  static Future<void> hanhDongHopThu(
    int conversationId,
    String hanhDong,
  ) async {
    await _postJson(AppConfig.apiChatOaHopThu, {
      'conversation_id': conversationId,
      'hanh_dong': hanhDong,
    });
  }

  /// AI soạn sẵn câu trả lời cho nhân viên (KHÔNG tự gửi)
  static Future<String> goiYTraLoi(int conversationId) async {
    final d = await _postJson(AppConfig.apiChatAiGoiY, {
      'conversation_id': conversationId,
    });
    return '${d['goi_y'] ?? ''}';
  }
}
