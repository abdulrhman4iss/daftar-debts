import 'dart:convert';
import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

/// نتيجة عملية Google Drive بتفاصيل كافية حتى لا يمر أي فشل بصمت:
/// هل نجحت؟ ولماذا فشلت؟ وما الخطوة المطلوبة من صاحب المحل؟
class DriveOperationResult {
  const DriveOperationResult({
    required this.ok,
    this.email,
    this.folderId,
    this.folderUrl,
    this.fileId,
    this.reason,
    this.action,
  });

  final bool ok;
  final String? email;
  final String? folderId;
  final String? folderUrl;
  final String? fileId;

  /// سبب الفشل بلغة واضحة لصاحب المحل.
  final String? reason;

  /// الإرشاد العملي: اربط الحساب، تحقق من الإنترنت، أعد المحاولة...
  final String? action;
}


/// ملف نسخة احتياطية واحد داخل Drive/ديون، لعرضه في قائمة
/// مرتبة بالتاريخ واليوم والضغط عليه لاسترجاعه بالضبط.
class DriveBackupInfo {
  const DriveBackupInfo({
    required this.id,
    required this.name,
    required this.dayFolder,
    this.modified,
    this.sizeBytes,
  });
  final String id;
  final String name;

  /// مجلد اليوم الذي فيه الملف، مثال: 2026-12-10_الخميس
  final String dayFolder;
  final DateTime? modified;
  final int? sizeBytes;
}

/// رفع النسخة الاحتياطية إلى Google Drive صاحب المحل داخل مجلد «ديون»
/// مقسم بمجلدات «التاريخ_اليوم»، واسترجاع أحدث نسخة وفتح المجلد مباشرة.
/// ملاحظة: تسجيل الدخول يحتاج OAuth Client لأندرويد مسجلًا ببصمة
/// SHA-1 لمفتاح توقيع التطبيق الثابت؛ بدونه يفشل الربط ويظهر سبب
/// الفشل في إشعار واضح، ويبقى النسخ المحلي المؤرخ يعمل كاملًا.
class DriveService {
  static const rootFolderName = 'ديون';
  static const _folderIdKey = 'drive_backup_folder_id';
  static const _folderUrlKey = 'drive_backup_folder_url';
  static const _folderEmailKey = 'drive_backup_folder_email';

  static final GoogleSignIn _signIn = GoogleSignIn(
    scopes: [drive.DriveApi.driveFileScope],
  );

  static Future<GoogleSignInAccount?> currentUser() async {
    if (kIsWeb) return null;
    try {
      return await _signIn.signInSilently();
    } catch (_) {
      return null;
    }
  }

  static Future<GoogleSignInAccount?> connect() async {
    final result = await _account(interactive: true);
    return result.account;
  }

  static Future<void> disconnect() async {
    try {
      await _signIn.signOut();
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_folderIdKey);
    await prefs.remove(_folderUrlKey);
    await prefs.remove(_folderEmailKey);
  }

  static Future<({GoogleSignInAccount? account, DriveOperationResult? error})>
      _account({required bool interactive}) async {
    if (kIsWeb) {
      return (
        account: null,
        error: const DriveOperationResult(
          ok: false,
          reason: 'ربط Google Drive غير متاح في نسخة الويب.',
          action: 'استخدم تطبيق أندرويد لربط حساب صاحب المحل.',
        ),
      );
    }
    try {
      var account = await _signIn.signInSilently();
      if (account == null && interactive) {
        account = await _signIn.signIn();
      }
      if (account == null) {
        return (
          account: null,
          error: DriveOperationResult(
            ok: false,
            reason: interactive
                ? 'لم يكتمل ربط حساب Google Drive؛ ربما أُلغي تسجيل الدخول.'
                : 'حساب Google Drive غير مربوط بعد.',
            action: 'افتح صفحة جوجل درايف في التطبيق واضغط «ربط حساب Google Drive» '
                'واختر إيميل صاحب المحل، ثم أعد المحاولة.',
          ),
        );
      }
      return (account: account, error: null);
    } catch (e) {
      return (account: null, error: _errorResult(e, signingIn: true));
    }
  }

  static Future<({drive.DriveApi? api, GoogleSignInAccount? account, DriveOperationResult? error})>
      _api({bool interactive = false}) async {
    final accountResult = await _account(interactive: interactive);
    if (accountResult.error != null) {
      return (api: null, account: null, error: accountResult.error);
    }
    final account = accountResult.account!;
    try {
      final client = await _signIn.authenticatedClient();
      if (client == null) {
        return (
          api: null,
          account: account,
          error: DriveOperationResult(
            ok: false,
            email: account.email,
            reason: 'انتهت صلاحية ربط Google Drive أو لم تُمنح صلاحية الملفات.',
            action: 'افصل الحساب من صفحة جوجل درايف ثم اربطه من جديد ووافق على الصلاحية.',
          ),
        );
      }
      return (api: drive.DriveApi(client), account: account, error: null);
    } catch (e) {
      return (
        api: null,
        account: account,
        error: _errorResult(e, email: account.email),
      );
    }
  }

  static DriveOperationResult _errorResult(Object e,
      {String? email, bool signingIn = false}) {
    final raw = e.toString();
    final lower = raw.toLowerCase();

    if (e is PlatformException) {
      final code = e.code.toLowerCase();
      if (code.contains('network') || lower.contains('network')) {
        return DriveOperationResult(
          ok: false,
          email: email,
          reason: 'لا يوجد اتصال بالإنترنت أو انقطع أثناء الاتصال بـGoogle Drive.',
          action: 'تحقق من الإنترنت ثم اضغط «اعمل نسخة احتياطية الآن» لإعادة الرفع.',
        );
      }
      if (code.contains('sign_in_canceled') ||
          code.contains('sign_in_cancelled')) {
        return DriveOperationResult(
          ok: false,
          email: email,
          reason: 'أُلغي تسجيل الدخول إلى Google Drive قبل اكتماله.',
          action: 'اربط حساب صاحب المحل من صفحة جوجل درايف ثم أعد المحاولة.',
        );
      }
      if (signingIn) {
        return DriveOperationResult(
          ok: false,
          email: email,
          reason: 'تعذر تسجيل الدخول إلى Google Drive (${e.code}).',
          action: 'تأكد من اختيار إيميل صاحب المحل ومن الإنترنت، ثم أعد الربط. '
              'إن تكرر الخطأ فقد يحتاج التطبيق تسجيل OAuth ببصمة مفتاح التوقيع.',
        );
      }
    }

    if (e is drive.DetailedApiRequestError) {
      final status = e.status;
      final details = '${e.message ?? ''} ${e.errors}'.toLowerCase();
      if (details.contains('storagequotaexceeded') ||
          details.contains('quota')) {
        return DriveOperationResult(
          ok: false,
          email: email,
          reason: 'مساحة Google Drive في حساب صاحب المحل ممتلئة.',
          action: 'حرّر مساحة في Drive أو احذف ملفات قديمة، ثم أعد النسخ الاحتياطي.',
        );
      }
      if (status == 401 || status == 403) {
        return DriveOperationResult(
          ok: false,
          email: email,
          reason: 'رفض Google Drive الصلاحية الحالية للحساب المربوط.',
          action: 'افصل الحساب واربط إيميل صاحب المحل من جديد ووافق على صلاحية Drive.',
        );
      }
      if (status == 429 || (status != null && status >= 500)) {
        return DriveOperationResult(
          ok: false,
          email: email,
          reason: 'خدمة Google Drive مشغولة أو غير متاحة مؤقتًا.',
          action: 'انتظر قليلًا ثم اضغط «اعمل نسخة احتياطية الآن» لإعادة المحاولة.',
        );
      }
    }

    if (lower.contains('socketexception') ||
        lower.contains('failed host lookup') ||
        lower.contains('connection') ||
        lower.contains('timed out') ||
        lower.contains('timeout')) {
      return DriveOperationResult(
        ok: false,
        email: email,
        reason: 'انقطع الاتصال بالإنترنت أثناء الرفع إلى Google Drive.',
        action: 'تحقق من الإنترنت ثم أعد النسخ الاحتياطي من التطبيق.',
      );
    }

    return DriveOperationResult(
      ok: false,
      email: email,
      reason: 'حدث خطأ غير متوقع أثناء التعامل مع Google Drive.',
      action: 'تحقق من الإنترنت وربط حساب صاحب المحل، ثم أعد المحاولة من صفحة جوجل درايف.',
    );
  }

  static String _escapeQuery(String value) =>
      value.replaceAll(r'\', r'\\').replaceAll("'", r"\'");

  static Future<String?> _folderId(drive.DriveApi api, String name,
      {String? parentId}) async {
    final parentQuery =
        parentId == null ? "'root' in parents" : "'$parentId' in parents";
    final found = await api.files.list(
      q: "name = '${_escapeQuery(name)}' and "
          "mimeType = 'application/vnd.google-apps.folder' "
          "and $parentQuery and trashed = false",
      spaces: 'drive',
      orderBy: 'createdTime',
      pageSize: 1,
      $fields: 'files(id,name,webViewLink)',
    );
    if (found.files != null && found.files!.isNotEmpty) {
      return found.files!.first.id;
    }
    final created = await api.files.create(
      drive.File()
        ..name = name
        ..mimeType = 'application/vnd.google-apps.folder'
        ..parents = parentId == null ? null : [parentId],
      $fields: 'id,name,webViewLink',
    );
    return created.id;
  }

  /// اسم مجلد اليوم داخل «ديون»: التاريخ أولًا للفرز، ثم اسم اليوم.
  /// مثال: 2026-12-10_الخميس
  static String dayFolderName(String dateFolder) {
    final date = DateTime.tryParse(dateFolder);
    if (date == null) return dateFolder;
    return '${dateFolder}_${DateFormat('EEEE', 'ar').format(date)}';
  }

  static Future<void> _rememberFolder(
      String email, String folderId, String? folderUrl) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_folderIdKey, folderId);
    await prefs.setString(_folderEmailKey, email);
    if (folderUrl != null) {
      await prefs.setString(_folderUrlKey, folderUrl);
    }
  }

  static String _folderUrl(String folderId, String email, [String? webViewLink]) {
    final base = (webViewLink != null && webViewLink.isNotEmpty)
        ? webViewLink
        : 'https://drive.google.com/drive/folders/$folderId';
    final uri = Uri.parse(base);
    if (uri.queryParameters.containsKey('authuser')) return base;
    return uri.replace(queryParameters: {
      ...uri.queryParameters,
      'authuser': email,
    }).toString();
  }

  static Future<({String id, String url})> _ensureRootFolder(
      drive.DriveApi api, String email) async {
    final rootId = await _folderId(api, rootFolderName);
    if (rootId == null) {
      throw StateError('تعذر إنشاء مجلد ديون في Google Drive');
    }
    String? webViewLink;
    try {
      final folder = await api.files.get(rootId,
          $fields: 'id,name,webViewLink') as drive.File;
      webViewLink = folder.webViewLink;
    } catch (_) {
      // رابط المجلد القياسي يكفي حتى لو تعذر جلب webViewLink.
    }
    final url = _folderUrl(rootId, email, webViewLink);
    await _rememberFolder(email, rootId, url);
    return (id: rootId, url: url);
  }

  /// يرفع النسخة إلى: ديون/<التاريخ_اليوم>/<اسم الملف المؤرخ>
  /// ويعيد سببًا وإرشادًا واضحين عند أي فشل بدل false صامتة.
  static Future<DriveOperationResult> uploadBackup(
      String contents, String fileName, String dateFolder,
      {bool interactive = false}) async {
    final apiResult = await _api(interactive: interactive);
    if (apiResult.error != null) return apiResult.error!;
    final api = apiResult.api!;
    final account = apiResult.account!;
    try {
      final root = await _ensureRootFolder(api, account.email);
      final dayId = await _folderId(api, dayFolderName(dateFolder),
          parentId: root.id);
      if (dayId == null) {
        return DriveOperationResult(
          ok: false,
          email: account.email,
          folderId: root.id,
          folderUrl: root.url,
          reason: 'تعذر إنشاء مجلد تاريخ اليوم داخل مجلد «ديون» في Google Drive.',
          action: 'تحقق من الإنترنت وصلاحية الحساب ثم أعد النسخ الاحتياطي.',
        );
      }
      final bytes = utf8.encode(contents);
      final uploaded = await api.files.create(
        drive.File()
          ..name = fileName
          ..parents = [dayId],
        uploadMedia: drive.Media(
            Stream.value(bytes), bytes.length,
            contentType: 'application/json'),
        $fields: 'id,name,webViewLink',
      );
      return DriveOperationResult(
        ok: true,
        email: account.email,
        folderId: root.id,
        folderUrl: root.url,
        fileId: uploaded.id,
      );
    } catch (e) {
      return _errorResult(e, email: account.email);
    }
  }

  /// يفتح مجلد «ديون» نفسه في Google Drive حتى يرى صاحب المحل
  /// مجلدات التاريخ واليوم وملفات قاعدة البيانات مرتبة. إن لم يكن
  /// الحساب مربوطًا يبدأ الربط أولًا، وإن فشل يرجع السبب والإرشاد.
  static Future<DriveOperationResult> openBackupFolder() async {
    final apiResult = await _api(interactive: true);
    if (apiResult.error != null) return apiResult.error!;
    final api = apiResult.api!;
    final account = apiResult.account!;
    try {
      final root = await _ensureRootFolder(api, account.email);
      final opened = await launchUrl(
        Uri.parse(root.url),
        mode: LaunchMode.externalApplication,
      );
      if (!opened) {
        return DriveOperationResult(
          ok: false,
          email: account.email,
          folderId: root.id,
          folderUrl: root.url,
          reason: 'تعذر فتح Google Drive من هذا الجهاز.',
          action: 'افتح تطبيق Google Drive بحساب ${account.email} ثم ادخل مجلد «ديون».',
        );
      }
      return DriveOperationResult(
        ok: true,
        email: account.email,
        folderId: root.id,
        folderUrl: root.url,
      );
    } catch (e) {
      return _errorResult(e, email: account.email);
    }
  }

  /// كل ملفات النسخ داخل مجلدات التاريخ واليوم في «ديون»،
  /// مرتبة من الأحدث إلى الأقدم حتى يختار صاحب المحل ملفًا بعينه.
  static Future<({List<DriveBackupInfo> files, DriveOperationResult? error})>
      listBackups({bool interactive = true}) async {
    final apiResult = await _api(interactive: interactive);
    if (apiResult.error != null) {
      return (files: <DriveBackupInfo>[], error: apiResult.error);
    }
    final api = apiResult.api!;
    final account = apiResult.account!;
    try {
      final root = await _ensureRootFolder(api, account.email);
      final dayFolders = await api.files.list(
        q: "mimeType = 'application/vnd.google-apps.folder' "
            "and '${root.id}' in parents and trashed = false",
        spaces: 'drive',
        orderBy: 'name desc',
        pageSize: 100,
        $fields: 'files(id,name)',
      );
      final out = <DriveBackupInfo>[];
      for (final folder in dayFolders.files ?? const <drive.File>[]) {
        if (folder.id == null) continue;
        final list = await api.files.list(
          q: "name contains 'ديون_' and '${folder.id}' in parents "
              "and trashed = false",
          orderBy: 'modifiedTime desc',
          pageSize: 100,
          spaces: 'drive',
          $fields: 'files(id,name,modifiedTime,size)',
        );
        for (final f in list.files ?? const <drive.File>[]) {
          if (f.id == null || f.name == null) continue;
          out.add(DriveBackupInfo(
            id: f.id!,
            name: f.name!,
            dayFolder: folder.name ?? '',
            modified: f.modifiedTime,
            sizeBytes: int.tryParse(f.size ?? ''),
          ));
        }
      }
      out.sort((a, b) => (b.modified ?? DateTime(1970))
          .compareTo(a.modified ?? DateTime(1970)));
      return (files: out, error: null);
    } catch (e) {
      return (
        files: <DriveBackupInfo>[],
        error: _errorResult(e, email: account.email),
      );
    }
  }

  /// تنزيل محتوى ملف نسخة محدد بالضبط من Drive/ديون.
  static Future<({String? contents, DriveOperationResult? error})>
      downloadBackup(String fileId, {bool interactive = true}) async {
    final apiResult = await _api(interactive: interactive);
    if (apiResult.error != null) {
      return (contents: null, error: apiResult.error);
    }
    try {
      final media = await apiResult.api!.files.get(fileId,
          downloadOptions: drive.DownloadOptions.fullMedia) as drive.Media;
      final chunks = <int>[];
      await for (final chunk in media.stream) {
        chunks.addAll(chunk);
      }
      return (contents: utf8.decode(chunks), error: null);
    } catch (e) {
      return (
        contents: null,
        error: _errorResult(e, email: apiResult.account?.email),
      );
    }
  }

  /// أحدث نسخة احتياطية داخل مجلدات التاريخ واليوم في «ديون».
  static Future<String?> downloadLatestBackup(
      {bool interactive = false}) async {
    final listed = await listBackups(interactive: interactive);
    if (listed.files.isEmpty) return null;
    final got =
        await downloadBackup(listed.files.first.id, interactive: interactive);
    return got.contents;
  }
}
