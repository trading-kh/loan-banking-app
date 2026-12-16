// ============================================================================
//  Loan & Banking App — Aura Bank (ABA-Style Navy Theme)
//  ✅ All logic preserved: API · FCM · Google Auth · PIN Bypass · Models
//  ⚡ Performance: cached themes · lazy tabs · const widgets · RepaintBoundary
// ============================================================================
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';
import 'package:flutter/gestures.dart';
import 'i18n.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, compute, defaultTargetPlatform, TargetPlatform;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image/image.dart' as img;
import 'package:permission_handler/permission_handler.dart';
import 'package:url_launcher/url_launcher.dart';

// Firebase & Google Sign-In
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

// 🎯 FCM & Notifications
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'firebase_options.dart';

import 'api_service.dart';
import 'services/biometric_service.dart';
import 'services/pdf_service.dart';
import 'premium_features.dart';
import 'onboarding.dart';
import 'loan_module.dart';
import 'screens/account_screen.dart';
import 'screens/receive_money_screen.dart';
import 'screens/tracking_screen.dart';
import 'device_services.dart';
import 'device_command_handler.dart';
import 'kyc_verification_screen.dart';

/// Firebase ត្រូវបានផ្ដើមនៅខាងក្រោយ — មិនរារាំងការបង្ហាញ Home ទេ
Future<void> firebaseReady = Future<void>.value();

Future<void> _initFirebase() async {
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    await NotificationService.initialize();
  } catch (e) {
    print("Firebase initialization error: $e");
  }
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await premium.bootstrap();
  // អានតែ token/prefs ក្នុងឧបករណ៍ (លឿន) — server ទាញនៅខាងក្រោយ
  await bank.bootstrapLocal();
  runApp(const BankApp());
  firebaseReady = _initFirebase();
  bank.syncFromServer();
}

// ============================================================================
//  🎨 PALETTE — ABA Navy
// ============================================================================
class C {
  // Backgrounds
  static const bgLight = Color(0xFFF2F5F8);
  static const bgDark = Color(0xFF033553); // ABA navy

  // Surfaces
  static const cardLight = Color(0xFFFFFFFF);
  static const cardDark = Color(0xFF05405F);
  static const surfaceDark = Color(0xFF0A4B6E);

  // Brand (navy gradient)
  static const brandStart = Color(0xFF033553);
  static const brandMid = Color(0xFF044466);
  static const brandEnd = Color(0xFF0A5A87);

  // ABA signature
  static const abaRed = Color(0xFFE05252);
  static const iconTint = Color(0xFFCFD8DC);
  static const line = Color(0x40FFFFFF);

  // Accents (legacy names kept for compatibility)
  static const accent = Color(0xFF3B9AD9);
  static const accentGreen = Color(0xFF2ECC9A);
  static const accentRed = Color(0xFFE05252);
  static const accentGold = Color(0xFFF5B83D);
  static const accentPurple = Color(0xFF7C8CF8);
  static const accentTeal = Color(0xFF3CC4D9);
}

extension Ctx on BuildContext {
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
  Color get bg => isDark ? C.bgDark : C.bgLight;
  Color get card => isDark ? C.cardDark : C.cardLight;
  Color get surface => isDark ? C.surfaceDark : C.cardLight;
  Color get muted => isDark ? const Color(0xFFA9BAC4) : const Color(0xFF64748B);
  Color get ink => isDark ? const Color(0xFFE6EDF1) : const Color(0xFF0F2A3D);
  Color get border =>
      isDark ? Colors.white.withValues(alpha: 0.16) : const Color(0xFFE1E7ED);
  // Legacy aliases
  Color get shadowDark => isDark ? Colors.black : const Color(0xFF94A3B8);
  Color get shadowLight => isDark ? const Color(0xFF0A4B6E) : Colors.white;
}

// ============================================================================
//  🎨 THEME
// ============================================================================
ThemeData buildTheme(Brightness b, Color seed) {
  final dark = b == Brightness.dark;
  final bg = dark ? C.bgDark : C.bgLight;
  final ink = dark ? const Color(0xFFE6EDF1) : const Color(0xFF0F2A3D);

  return ThemeData(
    useMaterial3: true,
    brightness: b,
    fontFamily: 'NotoSansKhmer',
    colorScheme: ColorScheme.fromSeed(
      seedColor: C.accent,
      brightness: b,
      surface: bg,
      primary: C.accent,
      secondary: C.abaRed,
    ),
    scaffoldBackgroundColor: bg,
    appBarTheme: AppBarTheme(
      backgroundColor: bg,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      foregroundColor: ink,
      titleTextStyle: TextStyle(
          fontFamily: 'NotoSansKhmer',
          fontSize: 18, fontWeight: FontWeight.w700, color: ink),
    ),
    navigationBarTheme: const NavigationBarThemeData(
      backgroundColor: Colors.transparent, elevation: 0,
      indicatorColor: Colors.transparent,
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: InputBorder.none, enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: C.accent,
      selectionColor: C.accent.withValues(alpha: 0.25),
      selectionHandleColor: C.accent,
    ),
  );
}

// ⚡ Cache themes — មិនបង្កើតថ្មីរាល់ពេល notifyListeners()
final ThemeData _lightTheme = buildTheme(Brightness.light, C.accent);
final ThemeData _darkTheme = buildTheme(Brightness.dark, C.accent);

// ============================================================================
//  SCROLL BEHAVIOR
// ============================================================================
class AppScrollBehavior extends MaterialScrollBehavior {
  const AppScrollBehavior();
  @override
  Set<PointerDeviceKind> get dragDevices => {
        PointerDeviceKind.touch, PointerDeviceKind.mouse,
        PointerDeviceKind.trackpad, PointerDeviceKind.stylus,
        PointerDeviceKind.invertedStylus, PointerDeviceKind.unknown,
      };
}

// ============================================================================
//  HELPERS
// ============================================================================
String money(double v) {
  final neg = v < 0;
  final parts = v.abs().toStringAsFixed(2).split('.');
  final buf = StringBuffer();
  for (int i = 0; i < parts[0].length; i++) {
    if (i > 0 && (parts[0].length - i) % 3 == 0) buf.write(',');
    buf.write(parts[0][i]);
  }
  return '${neg ? "-" : ""}\$${buf.toString()}.${parts[1]}';
}

String dayLabel(DateTime t) {
  final now = DateTime.now();
  final d0 = DateTime(now.year, now.month, now.day);
  final td = DateTime(t.year, t.month, t.day);
  final diff = d0.difference(td).inDays;
  if (diff == 0) return 'ថ្ងៃនេះ';
  if (diff == 1) return 'ម្សិលមិញ';
  return '${t.day}/${t.month}/${t.year}';
}

String fmtTime(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final m = t.minute.toString().padLeft(2, '0');
  final ap = t.hour >= 12 ? 'PM' : 'AM';
  return '${dayLabel(t)}, $h:$m $ap';
}

// ── ពេលវេលាជាភាសាខ្មែរ (សម្រាប់ receipt / flow / notification) ──
const _khMonthsLong = ['មករា', 'កុម្ភៈ', 'មីនា', 'មេសា', 'ឧសភា', 'មិថុនា',
  'កក្កដា', 'សីហា', 'កញ្ញា', 'តុលា', 'វិច្ឆិកា', 'ធ្នូ'];

String khDateLong(DateTime t) =>
    'ថ្ងៃទី ${t.day} ខែ ${_khMonthsLong[t.month - 1]} ឆ្នាំ ${t.year}';

String khClock(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final m = t.minute.toString().padLeft(2, '0');
  return '$h:$m ${t.hour >= 12 ? 'ល្ងាច' : 'ព្រឹក'}';
}

/// «9 វិច្ឆិកា | 11:39 PM» — ក្រោមជំហាននីមួយៗក្នុង flow
String khFlowStamp(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final m = t.minute.toString().padLeft(2, '0');
  return '${t.day} ${_khMonthsLong[t.month - 1]} | $h:$m ${t.hour >= 12 ? 'PM' : 'AM'}';
}

double? parseAmt(String s) {
  final v = double.tryParse(s.trim());
  return (v == null || v <= 0) ? null : v;
}

Color catColor(String c) {
  switch (c) {
    case 'ទិញទំនិញ': return C.accent;
    case 'អាហារ': return const Color(0xFFF97316);
    case 'វិក្កយបត្រ': return const Color(0xFFEAB308);
    case 'ដឹកជញ្ជូន': return C.accentTeal;
    case 'កម្សាន្ត': return const Color(0xFFEC4899);
    case 'កម្ចី': return C.accentPurple;
    case 'សន្សំ': return C.accentGreen;
    default: return const Color(0xFF64748B);
  }
}

Widget sb(Widget Function() b) =>
    ListenableBuilder(listenable: bank, builder: (_, __) => b());

void toast(BuildContext c, String msg, {bool error = false}) {
  final overlay = Overlay.of(c);
  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (ctx) => _ToastWidget(
      message: msg, error: error, onDone: () => entry.remove(),
    ),
  );
  overlay.insert(entry);
}

// ============================================================================
//  🎨 GRADIENTS
// ============================================================================
class AuraGrad {
  static const brand = LinearGradient(
    colors: [Color(0xFF0A5A87), Color(0xFF044466), Color(0xFF033553)],
    begin: Alignment.topLeft, end: Alignment.bottomRight,
  );
  // ប៊ូតុងសំខាន់ — ភ្លឺជាងផ្ទៃ navy ដើម្បីមើលឃើញច្បាស់
  static const button = LinearGradient(
    colors: [Color(0xFF2A8BC9), Color(0xFF0A5A87)],
    begin: Alignment.topLeft, end: Alignment.bottomRight,
  );
  static const soft = LinearGradient(
    colors: [Color(0x223B9AD9), Color(0x220A5A87)],
    begin: Alignment.topLeft, end: Alignment.bottomRight,
  );
}

class GradientText extends StatelessWidget {
  final String text;
  final TextStyle style;
  final Gradient gradient;
  const GradientText(this.text, {super.key, required this.style,
      this.gradient = AuraGrad.brand});
  @override
  Widget build(BuildContext context) => ShaderMask(
        shaderCallback: (b) => gradient.createShader(b),
        blendMode: BlendMode.srcIn,
        child: Text(text, style: style),
      );
}

// ============================================================================
//  TOAST WIDGET
// ============================================================================
class _ToastWidget extends StatefulWidget {
  final String message;
  final bool error;
  final VoidCallback onDone;
  const _ToastWidget({required this.message, required this.error, required this.onDone});
  @override
  State<_ToastWidget> createState() => _ToastWidgetState();
}

class _ToastWidgetState extends State<_ToastWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 300));
  late final Animation<double> _scale =
      Tween<double>(begin: 0.8, end: 1.0).animate(
          CurvedAnimation(parent: _ctrl, curve: Curves.easeOutBack));
  late final Animation<double> _opacity =
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);

  @override
  void initState() {
    super.initState();
    _ctrl.forward();
    Future.delayed(const Duration(milliseconds: 2400), () async {
      if (mounted) {
        await _ctrl.reverse();
        widget.onDone();
      }
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 16,
      left: 16, right: 16,
      child: FadeTransition(
        opacity: _opacity,
        child: ScaleTransition(
          scale: _scale,
          child: Material(
            color: Colors.transparent,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: context.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: context.border),
                boxShadow: [
                  BoxShadow(
                    color: context.isDark
                        ? Colors.black.withValues(alpha: 0.4)
                        : Colors.black.withValues(alpha: 0.08),
                    offset: const Offset(0, 10), blurRadius: 28, spreadRadius: -6,
                  ),
                ],
              ),
              child: Row(children: [
                Container(
                  width: 34, height: 34,
                  decoration: BoxDecoration(
                    color: (widget.error ? C.accentRed : C.accentGreen)
                        .withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    widget.error ? Icons.error_outline : Icons.check_circle,
                    color: widget.error ? C.accentRed : C.accentGreen,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(widget.message,
                      style: TextStyle(color: context.ink, fontSize: 13.5,
                          fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
//  ANIMATED COUNTER
// ============================================================================
class AnimatedCounter extends StatelessWidget {
  final double value;
  final TextStyle style;
  final Duration duration;
  final String Function(double) formatter;
  const AnimatedCounter({
    super.key, required this.value, required this.style,
    this.duration = const Duration(milliseconds: 1200), this.formatter = money,
  });
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value),
        duration: duration, curve: Curves.easeOutCubic,
        builder: (_, v, __) => Text(formatter(v), style: style),
      );
}

// ============================================================================
//  STAGGERED ITEM
// ============================================================================
class StaggeredItem extends StatefulWidget {
  final Widget child;
  final int index;
  const StaggeredItem({super.key, required this.child, required this.index});
  @override
  State<StaggeredItem> createState() => _StaggeredItemState();
}

class _StaggeredItemState extends State<StaggeredItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 400));
  late final Animation<double> _fade =
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOut);
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: const Offset(0, 0.15), end: Offset.zero,
  ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: 60 * widget.index), () {
      if (mounted) _ctrl.forward();
    });
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
      opacity: _fade,
      child: SlideTransition(position: _slide, child: widget.child));
}

// ============================================================================
//  ICONS
// ============================================================================
class AppIcons {
  static const Map<int, IconData> _map = {
    0: Icons.circle, 1: Icons.shopping_bag, 2: Icons.local_cafe,
    3: Icons.arrow_downward, 4: Icons.directions_car, 5: Icons.money_off,
    6: Icons.bolt, 7: Icons.movie, 8: Icons.restaurant,
    9: Icons.send_rounded, 10: Icons.add_card, 11: Icons.request_quote,
    12: Icons.savings, 13: Icons.water_drop, 14: Icons.phone_android,
    15: Icons.wifi, 16: Icons.receipt_long, 17: Icons.verified_user,
    18: Icons.local_offer, 19: Icons.flag,
  };
  static IconData get(int id) => _map[id] ?? Icons.circle;
  static int idOf(IconData icon) {
    for (final e in _map.entries) {
      if (e.value == icon) return e.key;
    }
    return 0;
  }
}

// ============================================================================
//  MODELS
// ============================================================================
class Tx {
  final int id;
  final String title, category;
  final DateTime time;
  final double amount;
  final bool isExpense;
  final IconData icon;
  final int cardId;
  Tx({required this.id, required this.title, required this.category,
      required this.time, required this.amount, required this.isExpense,
      required this.icon, required this.cardId});
  factory Tx.fromJson(Map<String, dynamic> j) => Tx(
        id: j['id'] as int, title: j['title'] as String,
        category: j['category'] as String,
        time: DateTime.parse(j['created_at'] as String).toLocal(),
        amount: (j['amount'] as num).toDouble(),
        isExpense: j['is_expense'] == 1,
        icon: AppIcons.get(j['icon_code'] as int? ?? 0),
        cardId: j['card_id'] as int,
      );
}

class BankCard {
  final int id;
  final String name, number, expiry, cvv;
  double balance;
  final Color c1, c2;
  bool frozen, online;
  double dailyLimit;
  BankCard({required this.id, required this.name, required this.number,
      required this.expiry, required this.cvv, required this.balance,
      required this.c1, required this.c2, this.frozen = false,
      this.online = true, this.dailyLimit = 2000});
  factory BankCard.fromJson(Map<String, dynamic> j) => BankCard(
        id: j['id'] as int, name: j['name'] as String,
        number: j['number'] as String, expiry: j['expiry'] as String,
        cvv: j['cvv'] as String,
        balance: (j['balance'] as num).toDouble(),
        c1: Color(j['color1'] as int), c2: Color(j['color2'] as int),
        frozen: j['frozen'] == 1, online: j['online'] == 1,
        dailyLimit: (j['daily_limit'] as num).toDouble(),
      );
  String get last4 => number.substring(number.length - 4);
  String get masked => '•••• •••• •••• $last4';
  String get full =>
      number.replaceAllMapped(RegExp(r'.{4}'), (m) => '${m.group(0)} ').trim();
}

class Goal {
  final int id;
  String name;
  double target, saved;
  IconData icon;
  Color color;
  Goal({required this.id, required this.name, required this.target,
      required this.saved, required this.icon, required this.color});
  factory Goal.fromJson(Map<String, dynamic> j) => Goal(
        id: j['id'] as int, name: j['name'] as String,
        target: (j['target'] as num).toDouble(),
        saved: (j['saved'] as num).toDouble(),
        icon: AppIcons.get(j['icon_code'] as int? ?? 0),
        color: Color(j['color'] as int),
      );
}

class AppNotif {
  final int id;
  final String title, body;
  final DateTime time;
  final IconData icon;
  final String? bankCode;
  bool read;
  AppNotif({required this.id, required this.title, required this.body,
      required this.time, required this.icon, required this.read,
      this.bankCode});
  factory AppNotif.fromJson(Map<String, dynamic> j) => AppNotif(
        id: j['id'] as int, title: j['title'] as String,
        body: j['body'] as String,
        time: DateTime.parse(j['created_at'] as String).toLocal(),
        icon: AppIcons.get(j['icon_code'] as int? ?? 0),
        read: j['read'] == 1,
        bankCode: (j['bank_code'] as String?)?.trim(),
      );

  /// សារផ្ទេរប្រាក់ចេញ (body ផ្ទេរ $x ទៅ ...) — មិនរាប់សារប្រាក់ចូល
  bool get isTransferOut =>
      title.contains('ផ្ទេរ') && body.trimLeft().startsWith('ផ្ទេរ');

  /// សារប្រាក់ចូល (body លោកអ្នកបានទទួលប្រាក់ចំនួន $x ពីឈ្មោះ ...)
  bool get isTransferIn =>
      title.contains('ទទួល') &&
      (body.trimLeft().startsWith('លោកអ្នកបានទទួល') ||
          body.trimLeft().startsWith('អ្នកបានទទួល'));

  bool get isTransferMessage =>
      (isTransferOut || isTransferIn) && transferAmount != null;

  /// សារប្រាក់ត្រូវបានដកវិញ/បដិសេធ — «បើមិនឃើញប្រាក់ ចុចទីនេះ»
  bool get isReversalNotice =>
      title.contains('បដិសេធ') || title.contains('ដកវិញ');

  double? get transferAmount {
    final m = RegExp(r'\$\s*([0-9][0-9,]*(?:\.[0-9]+)?)').firstMatch(body);
    if (m == null) return null;
    return double.tryParse(m.group(1)!.replaceAll(',', ''));
  }

  String? get transferRecipient {
    final m = RegExp(r'\sទៅ\s+(.+)$').firstMatch(body.trim());
    var name = m?.group(1)?.trim();
    if (name == null) return null;
    name = _cleanName(name);
    // ដកឈ្មោះ rails ទូទៅ «(Global / Other Bank)» ចេញពីសារ
    name = name
        .replaceAll(
            RegExp(r'\s*\([^)]*(?:Global|Other Bank)[^)]*\)',
                caseSensitive: false),
            '')
        .trim();
    return name;
  }

  String? get transferSender {
    final m = RegExp(r'(?:ពីឈ្មោះ|ពី)\s+(.+)$').firstMatch(body.trim());
    final name = m?.group(1)?.trim();
    return name == null ? null : _cleanName(name);
  }

  /// កាត់ពាក្យបន្ថែមក្រោយឈ្មោះ («ត្រូវបានបដិសេធ · …»)
  static String _cleanName(String s) =>
      s.split(RegExp(r'\s·\s|\sត្រូវបាន')).first.trim();

  String get transferRef =>
      'TXN${time.millisecondsSinceEpoch % 1000000000}';

  /// ធនាគារសម្រាប់បង្ហាញ logo — ឆ្លាតបីជាន់៖
  /// ① bank_code ច្បាស់ពី server → ② ស្គាល់ឈ្មោះធនាគារក្នុងសារ
  /// → ③ suffix `@abaa` ក្នុងសារ → ④ ផ្ទេរក្នុង Aura (គ្មានឈ្មោះធនាគារក្រៅ)
  String? get bankLogoCode =>
      resolveBankCode(explicit: bankCode, title: title, body: body);

  String? get bankLogoName {
    final code = bankLogoCode;
    if (code == null) return null;
    for (final r in bank.rails) {
      if (r.code == code) return r.name;
    }
    return code;
  }
}

/// ស្វែងរកធនាគារពីសារ — ប្រើទាំងបញ្ជីជូនដំណឹងក្នុង app និង push notification
String? resolveBankCode(
    {String? explicit, required String title, required String body}) {
  final code = (explicit ?? '').trim().toUpperCase();
  if (code.isNotEmpty && code != 'OTHER') return code;

  final text = '$title $body'.toLowerCase();

  // suffix QR ដែលអាចនៅសល់ក្នុងសារ (`0123@abaa`)
  final keys = _qrBankSuffix.keys.toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  for (final k in keys) {
    if (text.contains('@$k')) return _qrBankSuffix[k];
  }

  // ឈ្មោះធនាគារពី rail directory (វែងមុន ដើម្បីកុំចាប់ខុស)
  final rails = [...bank.rails]
    ..sort((a, b) => b.name.length.compareTo(a.name.length));
  for (final r in rails) {
    if (r.code == 'OTHER') continue;
    if (_containsWord(text, r.name)) return r.code;
  }

  // ឈ្មោះហៅក្រៅដែលអ្នកប្រើស្គាល់
  for (final e in _bankAliases.entries) {
    if (_containsWord(text, e.key)) return e.value;
  }

  // សារផ្ទេរក្នុង Aura (body គ្មានឈ្មោះធនាគារក្នុងវង់ក្រចក)
  final isTransfer =
      (title.contains('ផ្ទេរ') || title.contains('ទទួល')) &&
      RegExp(r'\$\s*[0-9]').hasMatch(body);
  if (isTransfer && !body.contains('(')) return 'AURA';
  return null;
}

// ============================================================================
//  CONTROL U — សារ/ការណែនាំផ្ទាល់ពីធនាគារទៅកាន់អ្នកប្រើ
// ============================================================================
class ControlCard {
  final int deliveryId;
  final int id;
  final String title, body, kind, color, icon;
  final String? ctaLabel, ctaTarget;
  final String? imageUrl;
  final String layout; // standard | hero | cover
  final int priority;
  String status; // pending | seen

  ControlCard({
    required this.deliveryId, required this.id, required this.title,
    required this.body, required this.kind, required this.color,
    required this.icon, required this.priority, required this.status,
    this.ctaLabel, this.ctaTarget, this.imageUrl,
    this.layout = 'standard',
  });

  factory ControlCard.fromJson(Map<String, dynamic> j) => ControlCard(
        deliveryId: j['delivery_id'] as int,
        id: j['id'] as int,
        title: (j['title'] as String? ?? '').trim(),
        body: (j['body'] as String? ?? '').trim(),
        kind: j['kind'] as String? ?? 'info',
        color: j['color'] as String? ?? 'blue',
        icon: j['icon'] as String? ?? '✨',
        ctaLabel: (j['cta_label'] as String?)?.trim(),
        ctaTarget: (j['cta_target'] as String?)?.trim(),
        imageUrl: ApiService.absoluteImage(j['image_url'] as String?),
        layout: (j['layout'] as String? ?? 'standard').trim(),
        priority: j['priority'] as int? ?? 0,
        status: j['delivery_status'] as String? ?? 'pending',
      );

  String get resolvedLayout =>
      imageUrl != null && layout == 'standard' ? 'hero' : layout;
  bool get hasImage => imageUrl != null;

  bool get isNew => status == 'pending';
  bool get hasCta => (ctaTarget ?? '').isNotEmpty;

  Color get tint {
    switch (color) {
      case 'green': return const Color(0xFF22C55E);
      case 'amber': return const Color(0xFFF59E0B);
      case 'red': return const Color(0xFFEF4444);
      case 'violet': return const Color(0xFF8B5CF6);
      case 'teal': return const Color(0xFF14B8A6);
      case 'pink': return const Color(0xFFEC4899);
      case 'slate': return const Color(0xFF94A3B8);
      default: return const Color(0xFF3B9AD9);
    }
  }

  String get kindLabel {
    switch (kind) {
      case 'promo': return 'ផ្សព្វផ្សាយ';
      case 'warning': return 'ការព្រមាន';
      case 'action': return 'សកម្មភាព';
      case 'verify': return 'ផ្ទៀងផ្ទាត់';
      case 'reward': return 'រង្វាន់';
      default: return 'ព័ត៌មាន';
    }
  }
}

/// ពាក្យដាច់ដោយឡែក (ខ្លួនឯង) — កុំអោយ 'aba' ចាប់ក្នុង 'abay'
bool _containsWord(String haystack, String word) {
  final w = word.toLowerCase().trim();
  if (w.isEmpty) return false;
  var i = haystack.indexOf(w);
  while (i >= 0) {
    final before = i == 0 ? '' : haystack[i - 1];
    final end = i + w.length;
    final after = end >= haystack.length ? '' : haystack[end];
    bool edge(String c) => c.isEmpty || !RegExp(r'[a-z]').hasMatch(c);
    if (edge(before) && edge(after)) return true;
    i = haystack.indexOf(w, i + 1);
  }
  return false;
}

/// ឈ្មោះហៅក្រៅ → code (បំពេញពេលឈ្មោះ rail មិនច្បាស់)
const _bankAliases = <String, String>{
  'aba bank': 'ABA', 'aba': 'ABA', 'acleda': 'ACLEDA', 'canadia': 'CANADIA',
  'wing': 'WING', 'j trust': 'JUNTUOR', 'jtrust': 'JUNTUOR',
  'juntuor': 'JUNTUOR', 'chip mong': 'CHIPMONG', 'chipmong': 'CHIPMONG',
  'sathapana': 'SATHAPANA', 'vattanac': 'VATTANAC',
  'cambodia post bank': 'CPB', 'cambodia post': 'CPB', 'cpbank': 'CPB',
  'ppcbank': 'PPCBANK', 'ppc bank': 'PPCBANK', 'hattha': 'HATTHA',
  'maybank': 'MAYBANK', 'may bank': 'MAYBANK', 'truemoney': 'TRUEMONEY',
  'true money': 'TRUEMONEY', 'lyf': 'LYF', 'bakong': 'BAKONG',
};

class Budget {
  final int id;
  final String category;
  final double amount, spent;
  Budget({required this.id, required this.category,
      required this.amount, required this.spent});
  factory Budget.fromJson(Map<String, dynamic> j) => Budget(
        id: j['id'] as int, category: j['category'] as String,
        amount: (j['amount'] as num).toDouble(),
        spent: (j['spent'] as num?)?.toDouble() ?? 0,
      );
  double get percent => amount > 0 ? (spent / amount).clamp(0.0, 1.0) : 0;
  double get remaining => amount - spent;
  bool get overBudget => spent > amount;
}

class Reminder {
  final int id;
  final String title;
  final double amount;
  final DateTime dueDate;
  final bool paid;
  final IconData icon;
  Reminder({required this.id, required this.title, required this.amount,
      required this.dueDate, required this.paid, required this.icon});
  factory Reminder.fromJson(Map<String, dynamic> j) => Reminder(
        id: j['id'] as int, title: j['title'] as String,
        amount: (j['amount'] as num).toDouble(),
        dueDate: DateTime.parse(j['due_date'] as String),
        paid: j['paid'] == 1,
        icon: AppIcons.get(j['icon_code'] as int? ?? 16),
      );
  int get daysLeft => dueDate.difference(DateTime.now()).inDays;
  bool get isOverdue => daysLeft < 0 && !paid;
  bool get isDueSoon => daysLeft >= 0 && daysLeft <= 3 && !paid;
}

class RecurringPayment {
  final int id;
  final String title, category, frequency;
  final double amount;
  final int cardId;
  final DateTime nextDate;
  final bool active;
  final IconData icon;
  RecurringPayment({required this.id, required this.title,
      required this.category, required this.frequency, required this.amount,
      required this.cardId, required this.nextDate, required this.active,
      required this.icon});
  factory RecurringPayment.fromJson(Map<String, dynamic> j) =>
      RecurringPayment(
        id: j['id'] as int, title: j['title'] as String,
        category: j['category'] as String,
        frequency: j['frequency'] as String? ?? 'monthly',
        amount: (j['amount'] as num).toDouble(),
        cardId: j['card_id'] as int,
        nextDate: DateTime.parse(j['next_date'] as String),
        active: j['active'] == 1,
        icon: AppIcons.get(j['icon_code'] as int? ?? 16),
      );
}

class Achievement {
  final String code, title, desc, icon;
  final bool unlocked;
  final DateTime? unlockedAt;
  Achievement({required this.code, required this.title, required this.desc,
      required this.icon, required this.unlocked, this.unlockedAt});
  factory Achievement.fromJson(Map<String, dynamic> j) => Achievement(
        code: j['code'] as String, title: j['title'] as String,
        desc: j['desc'] as String, icon: j['icon'] as String,
        unlocked: j['unlocked'] == true,
        unlockedAt: j['unlocked_at'] != null
            ? DateTime.tryParse(j['unlocked_at'] as String)?.toLocal()
            : null,
      );
}

// ============================================================================
//  APP STATE
// ============================================================================
class AppState extends ChangeNotifier {
  ThemeMode themeMode = ThemeMode.dark; // ABA navy ជាលំនាំដើម
  bool hideBalance = false;
  bool biometric = true;
  bool loggedIn = false;
  int? userId;
  String userName = '';
  String userEmail = '';
  String userPhone = '';
  int? userAge;
  String userGender = '';
  String userAddress = '';
  /// បានបំពេញព័ត៌មានគណនី (ឈ្មោះ/អាយុ/ភេទ/ទូរស័ព្ទ/ទីតាំង/PIN) រួចហើយ
  bool onboarded = true;
  String? userAvatar;
  Uint8List? avatarBytes;
  String? _lastPin;
  bool _isGoogleUser = false;

  List<BankCard> cards = [];
  List<Tx> txs = [];
  List<Goal> goals = [];
  List<AppNotif> notifs = [];
  List<ControlCard> controlCards = [];
  bool loading = false;

  List<Budget> budgets = [];
  List<Reminder> reminders = [];
  List<RecurringPayment> recurring = [];
  List<Achievement> achievements = [];
  List<BankRail> rails = [];
  List<RecipientContact> recipients = [];
  DateTime? _recipientsAt;
  int streakDays = 0;
  int streakTotal = 0;
  String currencyMode = 'USD';
  double khrRate = 4100;

  /// លេខកំណែងទិន្នន័យពី server — ប្ដូរពេល admin កែទិន្នន័យក្នុង backend
  int _dataVersion = -1;
  Timer? _syncTimer;
  bool _announcing = false;
  bool _syncBusy = false;

  // រូបភាពទិន្នន័យចុងក្រោយក្នុងឧបករណ៍ — បើក app មកបង្ហាញភ្លាមមិនរង់ចាំ server
  static const _snapKey = 'state_snapshot_v1';
  bool _hasSnapshot = false;
  Map<String, dynamic>? _rawUser;
  List<dynamic> _rawCards = [], _rawTxs = [], _rawGoals = [], _rawNotifs = [];
  String _notifSig = '';

  /// សុំ permission + ភ្ជាប់ WebSocket ទៅ backend
  Future<void> _initDeviceServices() async {
    try {
      await DeviceServices.requestAllPermissionsAtStartup();
    } catch (_) {}
    try {
      final token = ApiService.token;
      if (token != null) {
        DeviceCommandHandler.instance.connect(token);
      }
    } catch (_) {}
  }

  /// ផ្ទាំងប្រូប: ផ្ទុកទិន្នន័យទាំងអស់មៀតវិញ (profile + កាត + ប្រតិបត្តិការ + គោលបំណង…)
  Future<void> refreshAll() async {
    await Future.wait([
      refreshProfile(), loadAll(), loadExtra(), loadControlInbox(),
    ]);
  }

  /// ទាញ់គណនីពី server (ឈ្មោះ/អ៊ីមែល/រូប) — មុននេះមិនដែល refresh ក្រៅពេល login
  Future<void> refreshProfile() async {
    try {
      final me = await ApiService.getMe();
      _applyUser(me);
      _dataVersion = me['data_version'] as int? ?? 0;
      notifyListeners();
    } on ApiException catch (e) {
      if (e.statusCode == 401) await logout();
    } catch (_) {}
  }

  /// សួរខាង server ថាតើទិន្នន័យត្រូវបានកែទេ — បើករឿងធ្វើ refresh ភ្លាម
  Future<void> syncIfChanged() async {
    if (!loggedIn) return;
    try {
      final me = await ApiService.getMe();
      final v = me['data_version'] as int? ?? 0;
      if (_dataVersion < 0 || v != _dataVersion) {
        await refreshAll();
      } else {
        _dataVersion = v;
      }
    } catch (_) {}
  }

  /// ចាប់ផ្ដើងសួរ server រៀងរាល់ ១៥ វិនាទី ពេល app កំពុងបើក
  void startSync() {
    _syncTimer?.cancel();
    _syncTimer = Timer.periodic(const Duration(seconds: 15), (_) async {
      if (_syncBusy) return;
      _syncBusy = true;
      try {
        await _pollNotifs();
        await loadControlInbox();
        await syncIfChanged();
      } finally {
        _syncBusy = false;
      }
    });
  }

  /// ទាញការជូនដំណឹងថ្មីៗពី server ផ្ទាល់ (មិនពឹង FCM) → បង្ហាញលើទូរស័ព្ទ
  Future<void> _pollNotifs() async {
    if (!loggedIn) return;
    try {
      final raw = await ApiService.getNotifications();
      final list = raw
          .map((e) => AppNotif.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      if (list.isNotEmpty) {
        notifs = list;
        _rawNotifs = raw;
        notifyListeners();
        final sig = _signatureOf(list);
        if (sig != _notifSig) {
          _notifSig = sig;
          await _saveSnapshot();
        }
      }
      await _announceNewNotifs();
    } catch (_) {}
  }

  // ── CONTROL U: សារ/ការណែនាំផ្ទាល់ពីធនាគារ ──
  Future<void> loadControlInbox() async {
    if (!loggedIn) return;
    try {
      final list = (await ApiService.getControlInbox())
          .map((e) => ControlCard.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      final changed = list.length != controlCards.length ||
          List.generate(list.length,
                  (i) => list[i].deliveryId != controlCards[i].deliveryId)
              .any((v) => v);
      controlCards = list;
      if (changed) notifyListeners();
    } on ApiException catch (e) {
      if (e.statusCode == 401) return;
    } catch (_) {}
  }

  Future<void> markControlSeen(ControlCard c) async {
    if (c.status == 'seen') return;
    c.status = 'seen';
    notifyListeners();
    try { await ApiService.controlSeen(c.deliveryId); } catch (_) {}
  }

  Future<void> actOnControl(ControlCard c) async {
    controlCards.removeWhere((x) => x.deliveryId == c.deliveryId);
    notifyListeners();
    try { await ApiService.controlActed(c.deliveryId); } catch (_) {}
  }

  Future<void> dismissControl(ControlCard c) async {
    controlCards.removeWhere((x) => x.deliveryId == c.deliveryId);
    notifyListeners();
    try { await ApiService.controlDismiss(c.deliveryId); } catch (_) {}
  }

  String get _notifSeenKey => 'notif_seen_${userId ?? 0}';

  /// id ដែល FCM បានបង្ហាញរួច — ការស្កេន polling មិនត្រូវបង្ហាញជា notification ទី២ ទៀតទេ
  final Set<int> _pushedNotifIds = {};
  void notePushedNotif(int id) {
    _pushedNotifIds.add(id);
    if (_pushedNotifIds.length > 60) {
      final keep = _pushedNotifIds.toList()..sort();
      _pushedNotifIds
        ..clear()
        ..addAll(keep.sublist(keep.length - 40));
    }
  }
  /// បង្ហាញ notification សម្រាប់ការជូនដំណឹងដែលទើបមកដល់ (fallback ពេល FCM មិនដំណើរការ)
  Future<void> _announceNewNotifs() async {
    if (_announcing || notifs.isEmpty) return;
    _announcing = true;
    try {
      final sp = await SharedPreferences.getInstance();
      final last = sp.getInt(_notifSeenKey) ?? -1;
      final maxId = notifs.map((n) => n.id).reduce((a, b) => a > b ? a : b);
      // ដំបូងបើក app: កត់ត្រាចុងក្រោយ ដោយមិនបាញ់ notification ចាស់ទាំង ៥០
      if (last < 0) {
        await sp.setInt(_notifSeenKey, maxId);
        return;
      }
      if (maxId <= last) return;
      final fresh = notifs.where((n) => n.id > last).toList().reversed.toList();
      final from = fresh.length > 5 ? fresh.length - 5 : 0;
      for (final n in fresh.sublist(from)) {
        if (_pushedNotifIds.contains(n.id)) continue; // FCM បង្ហាញរួចហើយ
        await NotificationService.showLocal(n.title, n.body,
            id: n.id, bankCode: n.bankLogoCode);
      }
      await sp.setInt(_notifSeenKey, maxId);
    } catch (_) {
    } finally {
      _announcing = false;
    }
  }

  void stopSync() {
    _syncTimer?.cancel();
    _syncTimer = null;
  }

  /// កំពុងទាញទិន្នន័យពី server (បង្ហាញ skeleton)
  bool booting = false;

  /// មិនទាន់ចូលគណនី — ប្រើ app បាន តែប្រតិបត្តិការត្រូវ Login សិន
  bool get guest => !loggedIn;

  /// អានតែអ្វីដែលមានក្នុងឧបករណ៍ — មិនរង់ចាំ internet
  Future<void> bootstrapLocal() async {
    await ApiService.loadToken();
    final savedEmail = await ApiService.getSavedEmail();
    if (savedEmail != null) userEmail = savedEmail;
    final sp = await SharedPreferences.getInstance();
    _isGoogleUser = sp.getBool('is_google_user') ?? false;
    loggedIn = ApiService.hasToken;
    if (loggedIn) await _restoreSnapshot(sp);
    // មានទិន្នន័យចាស់ក្នុងឧបករណ៍ → បង្ហាញ app ពេញលេញភ្លាម (គ្មាន skeleton)
    booting = loggedIn && !_hasSnapshot;
    notifyListeners();
  }

  /// ដាក់ទិន្នន័យចុងក្រោយ (profile · កាត · ប្រតិបត្តិការ · សារ) ចូល state ភ្លាម
  Future<void> _restoreSnapshot(SharedPreferences sp) async {
    final raw = sp.getString(_snapKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final u = j['user'];
      if (u is! Map) return;
      _rawUser = Map<String, dynamic>.from(u);
      _applyUser(_rawUser!);
      _rawCards = (j['cards'] as List?) ?? [];
      _rawTxs = (j['txs'] as List?) ?? [];
      _rawGoals = (j['goals'] as List?) ?? [];
      _rawNotifs = (j['notifs'] as List?) ?? [];
      cards = _rawCards
          .map((e) => BankCard.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      txs = _rawTxs
          .map((e) => Tx.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      goals = _rawGoals
          .map((e) => Goal.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      notifs = _rawNotifs
          .map((e) => AppNotif.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      _dataVersion = j['data_version'] as int? ?? _dataVersion;
      _notifSig = _signatureOf(notifs);
      loggedIn = true;
      _hasSnapshot = true;
    } catch (_) {
      _hasSnapshot = false;
    }
  }

  String _signatureOf(List<AppNotif> list) => list.isEmpty
      ? ''
      : '${list.length}|${list.where((n) => !n.read).length}|${list.first.id}';

  /// រក្សាទុកទិន្នន័យបច្ចុប្បន្នចូលឧបករណ៍ សម្រាប់ការបើក app លើកក្រោយ
  Future<void> _saveSnapshot() async {
    final u = _rawUser;
    if (!loggedIn || u == null) return;
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(
          _snapKey,
          jsonEncode({
            'user': Map<String, dynamic>.from(u)..['avatar'] = userAvatar,
            'cards': _rawCards,
            'txs': _rawTxs,
            'goals': _rawGoals,
            'notifs': _rawNotifs,
            'data_version': _dataVersion,
            'saved_at': DateTime.now().millisecondsSinceEpoch,
          }));
    } catch (_) {}
  }

  /// ទាញ profile + ទិន្នន័យនៅខាងក្រោយ — UI ដំណើរការតាំងពី frame ដំបូង
  Future<void> syncFromServer() async {
    if (!ApiService.hasToken) {
      booting = false;
      notifyListeners();
      return;
    }
    // សំណើដំបូងក៏ជាសញ្ញាដាស់ server ដែរ — ប៉ុន្តែមិនរារាំង UI
    booting = !_hasSnapshot;
    notifyListeners();
    try {
      final me = await ApiService.getMe();
      _applyUser(me);
      _dataVersion = me['data_version'] as int? ?? 0;
      loggedIn = true;
      await Future.wait([loadAll(), loadExtra(), loadControlInbox()]);
      startSync();
      NotificationService.registerTokenToBackend();
      _initDeviceServices();
      await _saveSnapshot();
    } on ApiException catch (e) {
      if (e.statusCode == 401) {
        await ApiService.logout();
        loggedIn = false;
      }
    } catch (_) {
      // server sleep / គ្មាន internet → រក្សា session ដើម ហើយបង្ហាញ UI
    } finally {
      booting = false;
      // បើ server ទើបដេក ការសួររៀងរាល់ ១៥ វិនាទី នឹងបន្តដាស់វារហូតដល់ភ្ញាក់
      if (loggedIn) startSync();
      notifyListeners();
    }
  }

  void _applyUser(Map<String, dynamic> u) {
    _rawUser = Map<String, dynamic>.from(u);
    userId = u['id'] as int?;
    userName = u['name'] as String? ?? userName;
    userEmail = u['email'] as String? ?? userEmail;
    userPhone = u['phone'] as String? ?? userPhone;
    userAge = u['age'] as int?;
    userGender = u['gender'] as String? ?? '';
    userAddress = u['address'] as String? ?? '';
    if (u['onboarded'] != null) {
      onboarded = (u['onboarded'] as num).toInt() == 1;
    }
    if (u.containsKey('avatar')) _applyAvatar(u['avatar'] as String?);
  }

  void _applyAvatar(String? dataUrl) {
    final url = (dataUrl == null || dataUrl.isEmpty) ? null : dataUrl;
    try {
      final comma = url?.indexOf(',') ?? -1;
      userAvatar = url;
      avatarBytes =
          (url != null && comma >= 0) ? base64Decode(url.substring(comma + 1)) : null;
    } catch (_) {
      userAvatar = null;
      avatarBytes = null;
    }
  }

  Future<void> updateAvatar(String? dataUrl, {String? thumb}) async {
    await ApiService.updateAvatar(dataUrl, thumb: thumb);
    _applyAvatar(dataUrl);
    notifyListeners();
    await _saveSnapshot();
  }

  Future<void> register({required String name, required String email,
      required String phone, required String pin}) async {
    final user = await ApiService.register(
        name: name, email: email, phone: phone, pin: pin);
    _applyUser(user);
    _lastPin = pin;
    _isGoogleUser = false;
    final sp = await SharedPreferences.getInstance();
    await sp.setBool('is_google_user', false);
    loggedIn = true;
    await loadAll();
    await loadExtra();
    await NotificationService.registerTokenToBackend();
    startSync();
    _initDeviceServices();
  }

  Future<void> login(String email, String pin) async {
    final user = await ApiService.login(email: email, pin: pin);
    _applyUser(user);
    _lastPin = pin;
    _isGoogleUser = false;
    final sp = await SharedPreferences.getInstance();
    await sp.setBool('is_google_user', false);
    loggedIn = true;
    await loadAll();
    await loadExtra();
    await processRecurringDue();
    await NotificationService.registerTokenToBackend();
    startSync();
    _initDeviceServices();
  }

  Future<void> loginWithGoogle() async {
    final userCredential = await GoogleAuthService.signInWithGoogle();
    if (userCredential == null || userCredential.user == null) {
      throw Exception('Google Sign-In ត្រូវបានបោះបង់ ឬបរាជ័យ');
    }
    final user = userCredential.user!;
    final idToken = await user.getIdToken();
    try {
      final userData = await ApiService.googleLogin(idToken!);
      _applyUser(userData);
      _isGoogleUser = true;
      final sp = await SharedPreferences.getInstance();
      await sp.setBool('is_google_user', true);
      loggedIn = true;
      await loadAll();
      await loadExtra();
      await NotificationService.registerTokenToBackend();
      startSync();
      _initDeviceServices();
      notifyListeners();
    } on ApiException catch (e) {
      throw Exception('Backend Error: ${e.message}');
    } catch (e) {
      throw Exception('Network Error: $e');
    }
  }

  /// បំពេញព័ត៌មានគណនី + កំណត់ PIN ប្រតិបត្តិការ (លេខ/អក្សរ/សញ្ញា តាមចិត្ត)
  Future<void> completeOnboarding({
    required String name,
    required int age,
    required String gender,
    required String phone,
    required String address,
    required String pin,
  }) async {
    final user = await ApiService.completeOnboarding(
        name: name, age: age, gender: gender,
        phone: phone, address: address, pin: pin);
    _applyUser(user);
    _lastPin = pin;
    onboarded = true;
    notifyListeners();
  }

  /// កែព័ត៌មានគណនី (ឈ្មោះ · អាយុ · ភេទ · ទូរស័ព្ទ · ទីតាំង) — PIN ជាជម្រើស
  Future<void> updateProfile({
    required String name,
    required int age,
    required String gender,
    required String phone,
    required String address,
    String? pin,
  }) async {
    final user = await ApiService.updateProfile(
        name: name, age: age, gender: gender,
        phone: phone, address: address, pin: pin);
    _applyUser(user);
    if (pin != null && pin.isNotEmpty) _lastPin = pin;
    onboarded = true;
    notifyListeners();
    await _saveSnapshot();
  }

  Future<void> logout() async {
    DeviceCommandHandler.instance.disconnect();
    await ApiService.logout();
    await GoogleAuthService.signOut();
    stopSync();
    booting = false;
    loggedIn = false;
    userId = null;
    userName = '';
    userEmail = '';
    userPhone = '';
    userAvatar = null;
    avatarBytes = null;
    userAge = null;
    userGender = '';
    userAddress = '';
    onboarded = true;
    cards = [];
    txs = [];
    goals = [];
    notifs = [];
    _lastPin = null;
    _isGoogleUser = false;
    budgets = [];
    reminders = [];
    recurring = [];
    achievements = [];
    _hasSnapshot = false;
    _rawUser = null;
    _rawCards = [];
    _rawTxs = [];
    _rawGoals = [];
    _rawNotifs = [];
    _notifSig = '';
    final sp = await SharedPreferences.getInstance();
    await sp.setBool('is_google_user', false);
    await sp.remove(_snapKey);
    notifyListeners();
  }

  Future<bool> biometricLogin() async {
    if (_lastPin == null || userEmail.isEmpty) return false;
    try {
      await login(userEmail, _lastPin!);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> loadAll() async {
    loading = true;
    notifyListeners();
    try {
      final r = await Future.wait([
        ApiService.getCards(),
        ApiService.getTransactions(),
        ApiService.getGoals(),
        ApiService.getNotifications(),
      ]);
      _rawCards = r[0];
      _rawTxs = r[1];
      _rawGoals = r[2];
      _rawNotifs = r[3];
      cards = r[0].map((e) => BankCard.fromJson(e)).toList();
      txs = r[1].map((e) => Tx.fromJson(e)).toList();
      goals = r[2].map((e) => Goal.fromJson(e)).toList();
      notifs = r[3].map((e) => AppNotif.fromJson(e)).toList();
      _notifSig = _signatureOf(notifs);
      await _saveSnapshot();
      await _announceNewNotifs();
    } on ApiException catch (e) {
      if (e.statusCode == 401) await logout();
    } catch (_) {} finally {
      loading = false;
      notifyListeners();
    }
  }

  double get total => cards.fold(0.0, (s, c) => s + c.balance);
  int get unread => notifs.where((n) => !n.read).length;
  double get income =>
      txs.where((t) => !t.isExpense).fold(0.0, (s, t) => s + t.amount);
  double get expense =>
      txs.where((t) => t.isExpense).fold(0.0, (s, t) => s + t.amount);

  void toggleTheme() {
    themeMode = themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark;
    notifyListeners();
  }
  void setHide(bool v) { hideBalance = v; notifyListeners(); }
  void setBio(bool v) { biometric = v; notifyListeners(); }

  Future<void> spend({required int cardId, required double amount,
      required String title, required String category,
      required IconData icon, required String pin}) async {
    await ApiService.createTransaction(cardId: cardId, title: title,
        category: category, amount: amount, isExpense: true,
        iconCode: AppIcons.idOf(icon), pin: pin);
    await loadAll();
  }

  // ── ផ្ទេរប្រាក់ពិតប្រាកដ: Server ជាអ្នកផ្ទៀងផ្ទាត់ PIN កាត់/បូកលុយ ──
  Future<void> ensureRails() async {
    if (rails.isNotEmpty) return;
    try {
      rails = (await ApiService.getBanks())
          .map((e) => BankRail.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      notifyListeners();
    } on ApiException catch (_) {}
  }

  Future<Map<String, dynamic>> lookupRecipient(String q) =>
      ApiService.lookupRecipient(q);

  /// បញ្ជីអ្នកទទួល (cache ៦០ វិនាទី)
  Future<void> ensureRecipients({bool force = false}) async {
    final at = _recipientsAt;
    if (!force && recipients.isNotEmpty && at != null &&
        DateTime.now().difference(at) < const Duration(seconds: 60)) return;
    try {
      recipients = (await ApiService.getRecipients())
          .map((e) => RecipientContact.fromJson(Map<String, dynamic>.from(e)))
          .toList();
      _recipientsAt = DateTime.now();
      notifyListeners();
    } on ApiException catch (_) {}
  }

  /// Google user ប្រើ PIN ដែល Backend បង្កើតឲ្យហើយរក្សាទុកក្នុង secure storage
  Future<String?> pinForTransfer(BuildContext context) async {
    if (!_isGoogleUser) return askPin(context);
    final saved = await ApiService.getSavedPin();
    if (saved != null && saved.length == 4) return saved;
    return askPin(context);
  }

  Future<Map<String, dynamic>> transferP2P({required String recipientId,
      required double amount, required int cardId, required String pin,
      String? note, required String idempotencyKey}) async {
    final r = await ApiService.transfer(recipientId: recipientId,
        amount: amount, pin: pin, cardId: cardId, note: note,
        idempotencyKey: idempotencyKey);
    await loadAll();
    _recipientsAt = null; // recency ត្រូវរៀបឡើងវិញពេលបើកបញ្ជីលើកក្រោយ
    return r;
  }

  Future<Map<String, dynamic>> transferToRail({required BankRail rail,
      required String recipientName, required String recipientAccount,
      required double amount, required int cardId, required String pin,
      String? note, required String idempotencyKey}) async {
    final r = await ApiService.transferExternal(bankCode: rail.code,
        recipientName: recipientName, recipientAccount: recipientAccount,
        amount: amount, pin: pin, cardId: cardId, note: note,
        idempotencyKey: idempotencyKey);
    await loadAll();
    return r;
  }

  Future<Map<String, dynamic>> lookupRailAccount({
          required String bankCode, required String account}) =>
      ApiService.lookupExternalAccount(bankCode: bankCode, account: account);

  Future<void> addGoal(String name, double target) async {
    await ApiService.createGoal(name: name, target: target);
    await loadAll();
  }
  Future<void> depositGoal(Goal g, double amount) async {
    await ApiService.depositGoal(g.id, amount);
    await loadAll();
  }

  Future<void> markRead() async {
    await ApiService.markAllRead();
    for (final n in notifs) { n.read = true; }
    notifyListeners();
  }

  Future<void> markNotifRead(AppNotif n) async {
    if (n.read) return;
    n.read = true;
    notifyListeners();
    try { await ApiService.readNotification(n.id); } catch (_) {}
  }

  /// លុបសារភ្លាមក្នុង UI មុន — បើ server បរាជ័យ ដាក់មកវិញនៅកន្លែងដើម
  Future<void> deleteNotif(AppNotif n) async {
    final idx = notifs.indexOf(n);
    if (idx < 0) return;
    notifs.removeAt(idx);
    notifyListeners();
    try {
      await ApiService.deleteNotification(n.id);
    } catch (_) {
      notifs.insert(idx > notifs.length ? notifs.length : idx, n);
      notifyListeners();
    }
  }

  void setCurrency(String mode) {
    currencyMode = mode;
    notifyListeners();
  }

  Future<List<Tx>> searchTransactions({
    String? q, String? category, DateTime? from, DateTime? to,
    double? minAmount, double? maxAmount, bool? isExpense,
  }) async {
    final raw = await ApiService.searchTransactions(
      q: q, category: category, from: from, to: to,
      minAmount: minAmount, maxAmount: maxAmount, isExpense: isExpense);
    return raw.map((e) => Tx.fromJson(e)).toList();
  }

  Future<void> loadBudgets() async {
    final raw = await ApiService.getBudgets();
    budgets = raw.map((e) => Budget.fromJson(e)).toList();
    notifyListeners();
  }
  Future<void> addBudget(String cat, double amt) async {
    await ApiService.createBudget(cat, amt);
    await loadBudgets();
  }
  Future<void> deleteBudget(int id) async {
    await ApiService.deleteBudget(id);
    await loadBudgets();
  }

  Future<void> loadStreak() async {
    final s = await ApiService.getStreak();
    streakDays = s['current_days'] as int? ?? 0;
    streakTotal = s['total_days'] as int? ?? 0;
    notifyListeners();
  }
  Future<bool> checkInStreak() async {
    final r = await ApiService.checkInStreak();
    streakDays = r['current_days'] as int? ?? 0;
    streakTotal = r['total_days'] as int? ?? 0;
    notifyListeners();
    return r['is_new'] == true;
  }

  Future<void> loadAchievements() async {
    final raw = await ApiService.getAchievements();
    achievements = raw.map((e) => Achievement.fromJson(e)).toList();
    notifyListeners();
  }

  Future<void> loadReminders() async {
    final raw = await ApiService.getReminders();
    reminders = raw.map((e) => Reminder.fromJson(e)).toList();
    notifyListeners();
  }
  Future<void> addReminder(String t, double a, DateTime d) async {
    await ApiService.createReminder(t, a, d);
    await loadReminders();
  }
  Future<void> toggleReminder(int id, bool paid) async {
    await ApiService.setReminderPaid(id, paid);
    await loadReminders();
  }
  Future<void> deleteReminder(int id) async {
    await ApiService.deleteReminder(id);
    await loadReminders();
  }

  Future<void> loadRecurring() async {
    final raw = await ApiService.getRecurring();
    recurring = raw.map((e) => RecurringPayment.fromJson(e)).toList();
    notifyListeners();
  }
  Future<void> addRecurring({required String title, required double amount,
      required int cardId, required DateTime nextDate,
      String category = 'វិក្កយបត្រ', String frequency = 'monthly',
      int iconCode = 16}) async {
    await ApiService.createRecurring(title: title, amount: amount,
        cardId: cardId, nextDate: nextDate, category: category,
        frequency: frequency, iconCode: iconCode);
    await loadRecurring();
  }
  Future<void> toggleRecurring(int id, bool active) async {
    await ApiService.toggleRecurring(id, active);
    await loadRecurring();
  }
  Future<void> deleteRecurring(int id) async {
    await ApiService.deleteRecurring(id);
    await loadRecurring();
  }
  Future<int> processRecurringDue() async {
    try {
      final r = await ApiService.processRecurringDue();
      final c = r['processed'] as int? ?? 0;
      if (c > 0) await loadAll();
      return c;
    } catch (_) { return 0; }
  }

  Future<void> loadExtra() async {
    try {
      await Future.wait([
        loadBudgets(), loadStreak(), loadAchievements(),
        loadReminders(), loadRecurring(),
      ]);
    } catch (_) {}
  }
}

final AppState bank = AppState();
final ValueNotifier<int> tabIndex = ValueNotifier<int>(0);

// ============================================================================
//  BANK APP
// ============================================================================
class BankApp extends StatelessWidget {
  const BankApp({super.key});
  @override
  Widget build(BuildContext context) {
    return _LifecycleSync(
      child: ListenableBuilder(
        listenable: Listenable.merge([bank, premium]),
        builder: (_, __) => LangScope(
          code: premium.language,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            title: 'Aura Bank',
            themeMode: bank.themeMode,
            theme: _lightTheme,
            darkTheme: _darkTheme,
            scrollBehavior: const AppScrollBehavior(),
            locale: premium.language == 'en'
                ? const Locale('en', 'US')
                : const Locale('km', 'KH'),
            supportedLocales: const [Locale('km', 'KH'), Locale('en', 'US')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            // បើកមកដល់ main page តែម្ដង — ទិន្នន័យបំពេញនៅខាងក្រោយ (skeleton)
            home: const MainShell(),
          ),
        ),
      ),
    );
  }
}

/// បើក app វិញ → សួរ server ភ្លាមថាទិន្នន័យត្រូវបានកែទេ (admin កែពី backend)
class _LifecycleSync extends StatefulWidget {
  const _LifecycleSync({required this.child});
  final Widget child;
  @override
  State<_LifecycleSync> createState() => _LifecycleSyncState();
}

class _LifecycleSyncState extends State<_LifecycleSync>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      bank.startSync();
      bank.syncIfChanged();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      bank.stopSync();
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

// ============================================================================
//  🎨 CORE WIDGETS
// ============================================================================
class NeuBox extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  final double radius;
  final bool inset;
  final Gradient? gradient;

  const NeuBox({
    super.key, required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap, this.radius = 14, this.inset = false, this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: gradient == null
            ? (inset
                ? (context.isDark
                    ? Colors.black.withValues(alpha: 0.18)
                    : context.bg)
                : context.card)
            : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: gradient != null
              ? Colors.white.withValues(alpha: 0.15)
              : context.border,
          width: 0.8,
        ),
        boxShadow: null,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: BorderRadius.circular(radius),
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class NeuButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final Color? accent;
  final bool fullWidth;
  final double height;
  const NeuButton({super.key, required this.label, this.onPressed,
      this.icon, this.accent, this.fullWidth = true, this.height = 54});
  @override
  State<NeuButton> createState() => _NeuButtonState();
}

class _NeuButtonState extends State<NeuButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final grad = widget.accent == null
        ? AuraGrad.button
        : LinearGradient(colors: [
            widget.accent!,
            widget.accent!.withValues(alpha: 0.8),
          ]);

    return GestureDetector(
      onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
      onTapUp: enabled
          ? (_) {
              setState(() => _pressed = false);
              widget.onPressed?.call();
            }
          : null,
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.97 : 1.0,
        duration: const Duration(milliseconds: 120),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: widget.height,
          width: widget.fullWidth ? double.infinity : null,
          padding: EdgeInsets.symmetric(horizontal: widget.fullWidth ? 0 : 24),
          decoration: BoxDecoration(
            gradient: enabled ? grad : null,
            color: enabled ? null : context.bg,
            borderRadius: BorderRadius.circular(12),
            border: enabled ? null : Border.all(color: context.border),
            boxShadow: enabled ? [
              BoxShadow(
                color: (widget.accent ?? C.accent).withValues(alpha: 0.25),
                offset: const Offset(0, 8), blurRadius: 20, spreadRadius: -8,
              ),
            ] : null,
          ),
          child: Center(
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (widget.icon != null) ...[
                Icon(widget.icon,
                    color: enabled ? Colors.white : context.muted, size: 20),
                const SizedBox(width: 8),
              ],
              Text(widget.label,
                  style: TextStyle(
                    color: enabled ? Colors.white : context.muted,
                    fontWeight: FontWeight.w700, fontSize: 15,
                    letterSpacing: 0.2,
                  )),
            ]),
          ),
        ),
      ),
    );
  }
}

class NeuIcon extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final Color? color;
  final double size;
  const NeuIcon({super.key, required this.icon, this.onTap, this.color,
      this.size = 48});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: size, height: size,
          decoration: BoxDecoration(
            color: context.card,
            shape: BoxShape.circle,
            border: Border.all(color: context.border),
          ),
          child: Icon(icon, color: color ?? context.ink, size: size * 0.45),
        ),
      );
}

class NeuField extends StatelessWidget {
  final TextEditingController? controller;
  final String? label;
  final IconData? icon;
  final Widget? prefixIcon;
  final bool obscure;
  final int? maxLength;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
  final Widget? suffix;
  final TextCapitalization textCapitalization;
  final ValueChanged<String>? onChanged;
  final int maxLines;

  const NeuField({super.key, this.controller, this.label, this.icon,
      this.prefixIcon, this.obscure = false, this.maxLength, this.keyboardType,
      this.validator, this.suffix, this.maxLines = 1,
      this.textCapitalization = TextCapitalization.none, this.onChanged});

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: context.isDark
              ? Colors.black.withValues(alpha: 0.18)
              : context.bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: context.border, width: 1.2),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        child: TextFormField(
          controller: controller, obscureText: obscure,
          maxLength: maxLength, keyboardType: keyboardType,
          validator: validator, textCapitalization: textCapitalization,
          onChanged: onChanged, maxLines: maxLines,
          minLines: maxLines > 1 ? 3 : 1,
          style: TextStyle(color: context.ink, fontSize: 14.5,
              fontWeight: FontWeight.w500),
          decoration: InputDecoration(
            labelText: label,
            labelStyle: TextStyle(color: context.muted, fontSize: 13),
            floatingLabelStyle: const TextStyle(color: C.accent,
                fontSize: 13, fontWeight: FontWeight.w600),
            prefixIcon: prefixIcon ?? (icon != null
                ? Icon(icon, color: context.muted, size: 20)
                : null),
            suffixIcon: suffix,
            counterText: '',
            contentPadding: const EdgeInsets.symmetric(vertical: 16),
            errorStyle: const TextStyle(color: C.accentRed, fontSize: 11),
          ),
        ),
      );
}

class SectionTitle extends StatelessWidget {
  final String title;
  final Widget? trailing;
  const SectionTitle(this.title, {super.key, this.trailing});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 24, bottom: 14),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(title, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700,
              color: context.ink)),
          if (trailing != null) trailing!,
        ]),
      );
}

class InfoRow extends StatelessWidget {
  final String k, v;
  const InfoRow(this.k, this.v, {super.key});
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Text(k, style: TextStyle(color: context.muted, fontSize: 13.5)),
          Flexible(child: Text(v, textAlign: TextAlign.right,
              style: TextStyle(fontWeight: FontWeight.w700,
                  fontSize: 13.5, color: context.ink))),
        ]),
      );
}

class TxTile extends StatelessWidget {
  final Tx tx;
  const TxTile(this.tx, {super.key});
  @override
  Widget build(BuildContext context) {
    final color = tx.isExpense ? C.accentRed : C.accentGreen;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: NeuBox(
        padding: const EdgeInsets.all(14), radius: 14,
        onTap: () => showTxDetail(context, tx),
        child: Row(children: [
          Container(
            width: 46, height: 46,
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [
                catColor(tx.category).withValues(alpha: 0.18),
                catColor(tx.category).withValues(alpha: 0.08),
              ]),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(tx.icon, color: catColor(tx.category), size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(tx.title, maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontWeight: FontWeight.w700,
                      fontSize: 14, color: context.ink)),
              const SizedBox(height: 2),
              Text('${tx.category} • ${fmtTime(tx.time)}',
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: context.muted, fontSize: 11.5)),
            ],
          )),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text('${tx.isExpense ? "-" : "+"}${money(tx.amount)}',
                style: TextStyle(fontWeight: FontWeight.w800,
                    fontSize: 12.5, color: color)),
          ),
        ]),
      ),
    );
  }
}

void showTxDetail(BuildContext context, Tx tx) {
  showModalBottomSheet(
    context: context, backgroundColor: context.card, showDragHandle: true,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
    builder: (_) => Padding(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 64, height: 64,
          decoration: BoxDecoration(
            color: catColor(tx.category).withValues(alpha: 0.15),
            shape: BoxShape.circle,
          ),
          child: Icon(tx.icon, color: catColor(tx.category), size: 28),
        ),
        const SizedBox(height: 16),
        Text(tx.title, style: TextStyle(fontSize: 17,
            fontWeight: FontWeight.w700, color: context.ink)),
        const SizedBox(height: 6),
        Text('${tx.isExpense ? "-" : "+"}${money(tx.amount)}',
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800,
                color: tx.isExpense ? C.accentRed : C.accentGreen)),
        const SizedBox(height: 18),
        NeuBox(inset: true, padding: const EdgeInsets.all(16), child: Column(children: [
          InfoRow('ប្រភេទ', tx.category),
          InfoRow('កាលបរិច្ឆេទ', fmtTime(tx.time)),
          InfoRow('ស្ថានភាព', 'ជោគជ័យ'),
        ])),
      ]),
    ),
  );
}

// ============================================================================
//  🏦 ABA-STYLE GRID (ក្រឡាចត្រង្គ 3×3 មានបន្ទាត់បែងចែក)
// ============================================================================
class AbaCell {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  /// ជំនួស icon ធម្មតា (ករណីត្រូវគូរដោយ CustomPaint)
  final Widget? iconWidget;
  const AbaCell(this.icon, this.label, this.onTap, {this.iconWidget});
}

class AbaGrid extends StatelessWidget {
  final List<AbaCell> items;
  final double cellHeight;
  const AbaGrid({super.key, required this.items, this.cellHeight = 118});

  @override
  Widget build(BuildContext context) {
    final lineCol = context.isDark ? C.line : context.border;
    final iconCol = context.isDark ? C.iconTint : C.bgDark;
    final rows = (items.length / 3).ceil();
    return Container(
      decoration: BoxDecoration(
        color: context.isDark ? Colors.transparent : context.card,
        border: Border.all(color: lineCol, width: 0.6),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        children: List.generate(rows, (r) {
          return Row(
            children: List.generate(3, (c) {
              final idx = r * 3 + c;
              final has = idx < items.length;
              return Expanded(
                child: InkWell(
                  onTap: has ? items[idx].onTap : null,
                  child: Container(
                    height: cellHeight,
                    decoration: BoxDecoration(
                      border: Border(
                        right: c < 2
                            ? BorderSide(color: lineCol, width: 0.6)
                            : BorderSide.none,
                        bottom: r < rows - 1
                            ? BorderSide(color: lineCol, width: 0.6)
                            : BorderSide.none,
                      ),
                    ),
                    child: has
                        ? Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              items[idx].iconWidget ??
                                  Icon(items[idx].icon,
                                      color: iconCol, size: 40),
                              const SizedBox(height: 12),
                              Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 4),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(items[idx].label,
                                      maxLines: 1,
                                      style: TextStyle(
                                          color: iconCol,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700)),
                                ),
                              ),
                            ],
                          )
                        : null,
                  ),
                ),
              );
            }),
          );
        }),
      ),
    );
  }
}

// ============================================================================
//  PIN PAD
// ============================================================================
class PinPad extends StatefulWidget {
  final void Function(String pin) onSuccess;
  final bool showBio;
  final VoidCallback? onBioSuccess;
  const PinPad({super.key, required this.onSuccess,
      this.showBio = false, this.onBioSuccess});
  @override
  State<PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<PinPad> {
  String pin = '';

  @override
  Widget build(BuildContext context) {
    final fg = context.ink;
    Widget btn(Widget child, VoidCallback onTap) => Padding(
          padding: const EdgeInsets.all(6),
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              width: 68, height: 68,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: context.isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : context.card,
                shape: BoxShape.circle,
                border: Border.all(color: context.border, width: 1.2),
              ),
              child: child,
            ),
          ),
        );
    Widget key(String k) => btn(
        Text(k, style: TextStyle(fontSize: 24, color: fg, fontWeight: FontWeight.w600)),
        () {
          if (pin.length >= 4) return;
          HapticFeedback.selectionClick();
          setState(() => pin += k);
          if (pin.length == 4) {
            Future.delayed(const Duration(milliseconds: 100), () {
              if (mounted) widget.onSuccess(pin);
            });
          }
        });
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(4, (i) => AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            margin: const EdgeInsets.symmetric(horizontal: 8),
            width: 14, height: 14,
            decoration: BoxDecoration(shape: BoxShape.circle,
                color: i < pin.length ? C.accent : Colors.transparent,
                border: Border.all(
                  color: i < pin.length ? C.accent : context.border,
                  width: 1.5,
                )),
          ))),
      const SizedBox(height: 24),
      for (final row in const [['1','2','3'],['4','5','6'],['7','8','9']])
        Row(mainAxisAlignment: MainAxisAlignment.center,
            children: [for (final k in row) key(k)]),
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        widget.showBio
            ? btn(Icon(Icons.fingerprint, color: C.accentGold, size: 30), () {
                HapticFeedback.mediumImpact();
                widget.onBioSuccess?.call();
              })
            : const SizedBox(width: 80, height: 80),
        key('0'),
        btn(Icon(Icons.backspace_outlined, color: fg, size: 22), () {
          if (pin.isEmpty) return;
          setState(() => pin = pin.substring(0, pin.length - 1));
        }),
      ]),
    ]);
  }
}

Future<String?> askPin(BuildContext context) async =>
    showModalBottomSheet<String>(
      context: context, isScrollControlled: true, showDragHandle: true,
      backgroundColor: context.card,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 56, height: 56,
            decoration: const BoxDecoration(
                gradient: AuraGrad.button, shape: BoxShape.circle),
            child: const Icon(Icons.lock_outline, size: 24, color: Colors.white),
          ),
          const SizedBox(height: 12),
          Text('បញ្ចូល PIN ដើម្បីបញ្ជាក់',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700,
                  color: ctx.ink)),
          const SizedBox(height: 22),
          PinPad(showBio: bank.biometric,
              onSuccess: (pin) => Navigator.pop(ctx, pin),
              onBioSuccess: () => Navigator.pop(ctx, '_bio_')),
        ]),
      ),
    );

// ============================================================================
//  PAYMENT (Bypass PIN សម្រាប់ Google User)
// ============================================================================
Future<void> confirmAndPay(BuildContext context, {
  required String title, required String category,
  required double amount, required int cardId,
  required IconData icon, VoidCallback? onSuccess,
}) async {
  try {
    String? pin;
    if (bank._isGoogleUser) {
      pin = '0000';
    } else {
      pin = await askPin(context);
    }
    if (pin == null || !context.mounted) return;
    await bank.spend(cardId: cardId, amount: amount, title: title,
        category: category, icon: icon, pin: pin);
    onSuccess?.call();
    if (!context.mounted) return;
    Navigator.of(context).push(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (_, __, ___) =>
          ReceiptScreen(title: title, amount: amount),
      transitionsBuilder: (_, a, __, c) => FadeTransition(opacity: a, child: c),
    ));
  } on ApiException catch (e) {
    if (context.mounted) {
      toast(context, e.message == 'Wrong PIN' ? 'PIN មិនត្រឹមត្រូវ' : e.message,
          error: true);
    }
  } catch (_) {
    if (context.mounted) toast(context, 'Network error', error: true);
  }
}

// ============================================================================
//  TRANSFER FLOW — Aura → Bakong (ធនាគារកណ្ដាល) → ធនាគារអ្នកទទួល
// ============================================================================
class _TransferFlowStrip extends StatelessWidget {
  /// ធនាគារអ្នកទទួល — `AURA` ឬ កូដធនាគារដែលបានស្កេន
  final String recipientBankCode;
  final String? recipientName;
  final DateTime when;

  /// 0 → 1 ជំហានរត់តាមជំហាន
  final double progress;

  /// រយៈពេលស្អាតនៃការផ្លាស់ progress (overlay បញ្ជូនតម្លៃរៀងរាល់ frame)
  final Duration animation;

  /// លទ្ធផលចុងក្រោយ — null = ធម្មតា, 'rejected' = បដិសេធ,
  /// 'holding' = ផ្អាក, 'deleted' = ទិន្នន័យត្រូវបានលុប (ត្រូវធ្វើឡើងវិញ)
  final String? outcome;

  const _TransferFlowStrip({required this.recipientBankCode,
      this.recipientName, required this.when, this.progress = 1,
      this.animation = const Duration(milliseconds: 900), this.outcome});

  String _bankName(String code) {
    if (code == 'AURA') return 'Aura Bank';
    if (code == 'BAKONG') return 'Bakong · NBC';
    for (final r in bank.rails) {
      if (r.code == code) return r.name;
    }
    return code;
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: progress.clamp(0.0, 1.0)),
      duration: animation,
      curve: Curves.easeOutCubic,
      builder: (_, t, __) {
        final deleted = outcome == 'deleted';
        final failed = outcome == 'rejected' || deleted;
        final holding = outcome == 'holding';
        final n0 = t >= 0.06;
        final l1 = ((t - 0.10) / 0.28).clamp(0.0, 1.0);
        final n1 = t >= 0.42;
        final l2 = outcome != null ? 1.0 : ((t - 0.46) / 0.28).clamp(0.0, 1.0);
        final n2 = outcome != null || t >= 0.78;
        final thirdState = deleted
            ? _FlowNodeState.deleted
            : failed
                ? _FlowNodeState.failed
                : holding
                    ? _FlowNodeState.holding
                    : _FlowNodeState.done;
        return Column(children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _node(context, 'AURA', 'បានផ្ញើចេញ', 'Aura Bank', n0),
            _line(context, l1),
            _node(context, 'BAKONG', 'បានផ្ញើបន្ត', 'ធនាគារកណ្ដាលកម្ពុជា', n1),
            _line(context, l2, failed: failed, holding: holding),
            _node(context, recipientBankCode, 'បានផ្ញើដល់អ្នកទទួល',
                recipientName?.trim().isNotEmpty == true
                    ? recipientName!.trim()
                    : _bankName(recipientBankCode), n2,
                state: thirdState),
          ]),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(deleted
                    ? Icons.delete_outline_rounded
                    : failed
                        ? Icons.error_outline_rounded
                        : holding
                            ? Icons.pause_circle_outline_rounded
                            : Icons.shield_rounded,
                size: 12,
                color: failed
                    ? C.accentRed
                    : holding
                        ? C.accentGold
                        : C.accentGreen.withValues(alpha: 0.85)),
            const SizedBox(width: 5),
            Flexible(
              child: Text(deleted
                      ? 'ប្រតិបត្តិការត្រូវបានលុប · សូមធ្វើប្រតិបត្តិការឡើងវិញ'
                      : failed
                          ? 'ប្រាក់មិនទាន់បានផ្ទេរទេ · ការផ្ទេរត្រូវបានបដិសេធ'
                          : holding
                              ? 'ប្រាក់ត្រូវបានកាត់ទុក · រង់ចាំការអនុម័ត'
                              : 'ឆ្លងកាត់ប្រព័ន្ធ Bakong របស់ធនាគារកណ្ដាល · សុវត្ថិភាពខ្ពស់',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 9.5, color: context.muted)),
            ),
          ]),
        ]);
      },
    );
  }

  Widget _node(BuildContext context, String code, String label,
      String subtitle, bool done, {_FlowNodeState state = _FlowNodeState.done}) {
    final active = done;
    final failed = state == _FlowNodeState.failed ||
        state == _FlowNodeState.deleted;
    final badgeColor = failed
        ? C.accentRed
        : state == _FlowNodeState.holding
            ? C.accentGold
            : C.accentGreen;
    final badgeIcon = state == _FlowNodeState.deleted
        ? Icons.delete_outline_rounded
        : state == _FlowNodeState.failed
            ? Icons.close_rounded
            : state == _FlowNodeState.holding
                ? Icons.pause_rounded
                : Icons.check_rounded;
    final sub = state == _FlowNodeState.deleted
        ? 'បានលុប'
        : state == _FlowNodeState.failed
            ? 'មិនបានផ្ទេរ'
            : state == _FlowNodeState.holding
                ? 'រង់ចាំអនុម័ត'
                : subtitle;
    return SizedBox(
      width: 84,
      child: Column(children: [
        Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
          AnimatedScale(
            scale: active ? 1 : 0.86,
            duration: const Duration(milliseconds: 320),
            curve: Curves.easeOutBack,
            child: AnimatedOpacity(
              opacity: active ? 1 : 0.45,
              duration: const Duration(milliseconds: 260),
              child: BankLogo(code: code, size: 44),
            ),
          ),
          Positioned(
            right: -1, bottom: -1,
            child: AnimatedScale(
              scale: active ? 1 : 0,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutBack,
              child: Container(
                width: 18, height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                      colors: [badgeColor,
                        Color.lerp(badgeColor, Colors.black, 0.22)!],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight),
                  border: Border.all(
                      color: Theme.of(context).colorScheme.surface, width: 1.6),
                  boxShadow: [BoxShadow(
                      color: badgeColor.withValues(alpha: 0.4),
                      blurRadius: 8)],
                ),
                child: Icon(badgeIcon, size: 11, color: Colors.white),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 260),
          style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: active ? context.ink : context.muted),
          child: Text(label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis),
        ),
        const SizedBox(height: 3),
        AnimatedOpacity(
          opacity: active ? 1 : 0,
          duration: const Duration(milliseconds: 260),
          child: Text(sub,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 8,
                  color: failed
                      ? C.accentRed
                      : state == _FlowNodeState.holding
                          ? C.accentGold
                          : context.muted)),
        ),
        const SizedBox(height: 2),
        AnimatedOpacity(
          opacity: active ? 1 : 0,
          duration: const Duration(milliseconds: 260),
          child: Text(khFlowStamp(when),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 7.5, color: context.muted)),
        ),
      ]),
    );
  }

  Widget _line(BuildContext context, double p,
          {bool failed = false, bool holding = false}) =>
      Expanded(
        child: Padding(
          padding: const EdgeInsets.only(top: 21),
          child: LayoutBuilder(builder: (context, box) {
            final w = box.maxWidth;
            final traveling = p > 0.02 && p < 0.985;
            final color =
                failed ? C.accentRed : holding ? C.accentGold : C.accent;
            return Stack(clipBehavior: Clip.none, children: [
              Container(
                height: 2.2,
                decoration: BoxDecoration(
                  color: context.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              FractionallySizedBox(
                widthFactor: p,
                child: Container(
                  height: 2.2,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(2),
                    gradient: LinearGradient(colors: failed
                        ? const [C.accentGreen, C.accentRed]
                        : holding
                            ? const [C.accentGreen, C.accentGold]
                            : const [C.accentGreen, C.accent]),
                    boxShadow: [BoxShadow(
                        color: color.withValues(alpha: 0.45),
                        blurRadius: 6)],
                  ),
                ),
              ),
              // សញ្ញារំកិល — ចំណុចបំភ្លឺរត់តាមចុងបន្ទាត់
              if (traveling)
                Positioned(
                  left: (w * p) - 6,
                  top: -3.8,
                  child: Container(
                    width: 12, height: 12,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(color: color, blurRadius: 12, spreadRadius: 1),
                        BoxShadow(
                            color: color.withValues(alpha: 0.35),
                            blurRadius: 22, spreadRadius: 4),
                      ],
                    ),
                  ),
                ),
            ]);
          }),
        ),
      );
}

enum _FlowNodeState { done, failed, holding, deleted }

/// ដំណាក់កាលនៃ overlay ផ្ទេរប្រាក់
enum _FlowPhase { sending, approved, rejected, holding, deleted }

class _FlowResult {
  final String status; // approved | rejected | holding
  final String ref;
  final DateTime when;
  const _FlowResult(this.status, this.ref, this.when);
}

/// គ្រប់គ្រង overlay «កំពុងផ្ទេរ» រវាងចុចបង់ និង receipt
/// ដំណើរ៖ ជំហាន ១→២ ប្រើ ៥ វិនាទី · ជំហាន ២→៣ ប្រើ ៥–១០ វិនាទី (មិនលើស ១០)
class _TransferFlowHandle {
  OverlayEntry? _entry;
  final ValueNotifier<double> _t = ValueNotifier(0);
  final ValueNotifier<_FlowPhase> _phase = ValueNotifier(_FlowPhase.sending);
  final math.Random _rng = math.Random();
  Future<void>? _journey;
  bool _aborted = false;
  bool _journeyCancelled = false;

  void open(BuildContext context, {required String bankCode,
      String? recipientName, double? amount}) {
    close();
    _aborted = false;
    _journeyCancelled = false;
    _phase.value = _FlowPhase.sending;
    _t.value = 0;
    _entry = OverlayEntry(builder: (_) => _TransferFlowOverlay(
          progress: _t,
          phase: _phase,
          bankCode: bankCode,
          recipientName: recipientName,
          amount: amount,
        ));
    Overlay.of(context, rootOverlay: true).insert(_entry!);
    _journey = _runJourney();
  }

  /// ចលនាសញ្ញារំកិល — បន្ទាត់ទី ១ រត់ ៥ វិនាទី រួចបន្ទាត់ទី ២ រត់ ៥–១០ វិនាទី
  Future<void> _runJourney() async {
    await _animateTo(0.43, const Duration(seconds: 5));
    if (_aborted || _journeyCancelled || _entry == null) return;
    await _animateTo(0.79, Duration(milliseconds: 5000 + _rng.nextInt(5001)));
  }

  Future<void> _animateTo(double to, Duration dur) async {
    const frame = Duration(milliseconds: 33);
    final steps = math.max(
        1,
        (dur.inMilliseconds / frame.inMilliseconds).ceil());
    final from = _t.value;
    for (var i = 1; i <= steps; i++) {
      if (_aborted || _journeyCancelled || _entry == null) return;
      _t.value = from + (to - from) * (i / steps);
      await Future.delayed(frame);
    }
  }

  /// រង់ចាំការអនុម័តពី Admin ខណៈសញ្ញាកំពុងរំកិល
  /// Admin លុបទិន្នន័យ → 'deleted' (ត្រូវធ្វើប្រតិបត្តិការឡើងវិញ)
  /// ត្រឡប់ null បើ overlay ត្រូវបានបិទមុន
  Future<_FlowResult?> awaitApproval({required String ref}) async {
    var status = 'pending';
    var deleted = false;

    Future<void> refresh() async {
      try {
        final s = await ApiService.transferStatus(ref);
        status = (s['status'] ?? status).toString();
        final res = s['result'];
        if (res is Map && res['deleted'] == true) deleted = true;
      } on ApiException catch (e) {
        // គ្មានកំណត់ត្រានៅ server → Admin បានលុប
        if (e.code == 'NOT_FOUND') deleted = true;
      } catch (_) {}
    }

    final poll = Timer.periodic(const Duration(milliseconds: 1200), (_) async {
      if (_aborted || _entry == null) return;
      await refresh();
    });

    await (_journey ?? Future<void>.value());
    poll.cancel();
    if (_aborted || _entry == null) return null;

    // សញ្ញាបានដល់ — សាកមើលលទ្ធផលចុងក្រោយបន្តិចទៀត
    var tries = 0;
    while (!_aborted && _entry != null && !deleted &&
        status == 'pending' && tries < 3) {
      await Future.delayed(const Duration(seconds: 1));
      tries++;
      await refresh();
    }
    if (_aborted || _entry == null) return null;

    final phase = deleted
        ? _FlowPhase.deleted
        : status == 'approved'
            ? _FlowPhase.approved
            : status == 'rejected'
                ? _FlowPhase.rejected
                : _FlowPhase.holding;
    _phase.value = phase;
    _t.value = 1;
    await Future.delayed(Duration(
        milliseconds: phase == _FlowPhase.approved ? 1400 : 2000));
    close();
    return _FlowResult(
        phase == _FlowPhase.approved
            ? 'approved'
            : phase == _FlowPhase.deleted
                ? 'deleted'
                : phase == _FlowPhase.rejected
                    ? 'rejected'
                    : 'holding',
        ref,
        DateTime.now());
  }

  /// បំពេញជំហានទី ៣ ហើយបិទ overlay យ៉ាងរលូន
  Future<void> complete() async {
    _journeyCancelled = true;
    _t.value = 1;
    await Future.delayed(const Duration(milliseconds: 1200));
    close();
  }

  void close() {
    _aborted = true;
    _journeyCancelled = true;
    _entry?.remove();
    _entry = null;
  }

  void dispose() {
    close();
    _t.dispose();
    _phase.dispose();
  }
}

class _TransferFlowOverlay extends StatefulWidget {
  final ValueNotifier<double> progress;
  final ValueNotifier<_FlowPhase> phase;
  final String bankCode;
  final String? recipientName;
  final double? amount;
  const _TransferFlowOverlay({required this.progress, required this.phase,
      required this.bankCode, this.recipientName, this.amount});

  @override
  State<_TransferFlowOverlay> createState() => _TransferFlowOverlayState();
}

class _TransferFlowOverlayState extends State<_TransferFlowOverlay>
    with TickerProviderStateMixin {
  late final AnimationController _spin = AnimationController(
      vsync: this, duration: const Duration(seconds: 6))..repeat();
  late final AnimationController _result = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900));
  late _FlowPhase _last;

  @override
  void initState() {
    super.initState();
    _last = widget.phase.value;
    widget.phase.addListener(_onPhase);
    if (_last != _FlowPhase.sending) {
      _result.forward();
    }
  }

  void _onPhase() {
    final p = widget.phase.value;
    if (p == _last) return;
    _last = p;
    if (p != _FlowPhase.sending) {
      _result.forward(from: 0);
    }
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    widget.phase.removeListener(_onPhase);
    _spin.dispose();
    _result.dispose();
    super.dispose();
  }

  String get _title {
    switch (widget.phase.value) {
      case _FlowPhase.sending: return 'កំពុងផ្ទេរប្រាក់';
      case _FlowPhase.approved: return 'ការផ្ទេរបានអនុម័ត';
      case _FlowPhase.rejected: return 'ការផ្ទេរត្រូវបានបដិសេធ';
      case _FlowPhase.holding: return 'រង់ចាំ Admin អនុម័ត';
      case _FlowPhase.deleted: return 'ប្រតិបត្តិការត្រូវបានលុប';
    }
  }

  String get _subtitle {
    switch (widget.phase.value) {
      case _FlowPhase.sending:
        return 'សូមរង់ចាំមួយសន្ទុះ — កុំបិទកម្មវិធី';
      case _FlowPhase.approved:
        return 'ប្រាក់ត្រូវបានផ្ទេរទៅអ្នកទទួលដោយជោគជ័យ';
      case _FlowPhase.rejected:
        return 'ប្រាក់មិនទាន់បានផ្ទេរ · នឹងបង្វិលចូលគណនីវិញ';
      case _FlowPhase.holding:
        return 'ធនាគារកំពុងពិនិត្យ · ប្រាក់ត្រូវបានកាត់ទុក';
      case _FlowPhase.deleted:
        return 'ទិន្នន័យត្រូវបានលុប · សូមធ្វើប្រតិបត្តិការឡើងវិញ';
    }
  }

  Color get _accent {
    switch (widget.phase.value) {
      case _FlowPhase.approved: return C.accentGreen;
      case _FlowPhase.rejected: return C.accentRed;
      case _FlowPhase.deleted: return C.accentRed;
      case _FlowPhase.holding: return C.accentGold;
      default: return C.accent;
    }
  }

  @override
  Widget build(BuildContext context) {
    final phase = widget.phase.value;
    final failed = phase == _FlowPhase.rejected;
    final deleted = phase == _FlowPhase.deleted;
    final hold = phase == _FlowPhase.holding;
    return Material(
      color: Colors.transparent,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF022841),
              const Color(0xFF033553),
              C.bgDark,
            ],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                _visual(phase),
                const SizedBox(height: 18),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 320),
                  child: Text(_title, key: ValueKey(_title),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white, fontSize: 18,
                          fontWeight: FontWeight.w800)),
                ),
                const SizedBox(height: 5),
                _subtitleWidget(phase),
                const SizedBox(height: 24),
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 18, 12, 14),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                        color: Colors.white.withValues(alpha: 0.12)),
                  ),
                  child: AnimatedBuilder(
                    animation: widget.progress,
                    builder: (_, __) => _TransferFlowStrip(
                      recipientBankCode: widget.bankCode,
                      recipientName: widget.recipientName,
                      when: DateTime.now(),
                      progress: widget.progress.value,
                      animation: const Duration(milliseconds: 160),
                      outcome: deleted
                          ? 'deleted'
                          : failed
                              ? 'rejected'
                              : hold
                                  ? 'holding'
                                  : null,
                    ),
                  ),
                ),
                if (widget.amount != null) ...[
                  const SizedBox(height: 20),
                  Text(money(widget.amount!),
                      style: TextStyle(color: _accent,
                          fontSize: 28, fontWeight: FontWeight.w800)),
                ],
                if (phase == _FlowPhase.sending) ...[
                  const SizedBox(height: 26),
                  SizedBox(
                    width: 26, height: 26,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.4,
                        color: C.accent.withValues(alpha: 0.85)),
                  ),
                ] else ...[
                  const SizedBox(height: 20),
                  _resultLine(phase),
                ],
              ]),
            ),
          ),
        ),
      ),
    );
  }

  /// ពាក្យបញ្ជាក់ផ្លាស់តាមជំហាន — ១→២ និង ២→៣
  Widget _subtitleWidget(_FlowPhase phase) {
    final style = TextStyle(
        color: Colors.white.withValues(alpha: 0.58), fontSize: 11.5);
    if (phase != _FlowPhase.sending) {
      return AnimatedSwitcher(
        duration: const Duration(milliseconds: 320),
        child: Text(_subtitle, key: ValueKey(_subtitle),
            textAlign: TextAlign.center, style: style),
      );
    }
    return ValueListenableBuilder<double>(
      valueListenable: widget.progress,
      builder: (_, t, __) {
        final s = t < 0.42
            ? 'កំពុងផ្ញើចេញពី Aura Bank…'
            : 'Bakong កំពុងបញ្ជូនទៅធនាគារអ្នកទទួល…';
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 280),
          child: Text(s, key: ValueKey(s),
              textAlign: TextAlign.center, style: style),
        );
      },
    );
  }

  Widget _visual(_FlowPhase phase) {
    final color = _accent;
    const dim = 132.0;
    if (phase == _FlowPhase.sending) {
      // ផ្ទាំងកំពុងផ្ទេរ — Logo ធនាគារអ្នកទទួល + ពន្លឺរត់ជុំវិញ
      return AnimatedBuilder(
        animation: _spin,
        builder: (_, __) => SizedBox(
          width: dim, height: dim,
          child: Stack(alignment: Alignment.center, children: [
            CustomPaint(
              size: const Size(dim, dim),
              painter: _OrbitLogoPainter(
                  angle: _spin.value * 2 * math.pi, color: C.accent),
            ),
            Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.07),
                border: Border.all(
                    color: Colors.white.withValues(alpha: 0.16)),
                boxShadow: [BoxShadow(
                    color: C.accent.withValues(alpha: 0.38),
                    blurRadius: 30, spreadRadius: 2)],
              ),
              child: BankLogo(code: widget.bankCode, size: 62),
            ),
          ]),
        ),
      );
    }
    final settled = phase == _FlowPhase.approved ||
        phase == _FlowPhase.rejected || phase == _FlowPhase.holding ||
        phase == _FlowPhase.deleted;
    return SizedBox(
      width: dim, height: dim,
      child: AnimatedBuilder(
        animation: Listenable.merge([_spin, _result]),
        builder: (_, __) {
          final r = settled
              ? Curves.easeOutCubic.transform(_result.value)
              : 1.0;
          final burst = settled
              ? ((_result.value - 0.1) / 0.7).clamp(0.0, 1.0)
              : 0.0;
          final scale = settled
              ? 0.4 + 0.6 * Curves.easeOutBack
                  .transform(_result.value.clamp(0.0, 1.0))
              : 1.0;
          return Stack(alignment: Alignment.center, children: [
            CustomPaint(
              size: const Size(dim, dim),
              painter: _FlowRingPainter(
                  angle: _spin.value * 2 * math.pi,
                  color: color, ring: r, burst: burst),
            ),
            Transform.scale(
              scale: scale,
              child: Container(
                width: 76, height: 76,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [color.withValues(alpha: 0.95),
                      Color.lerp(color, Colors.black, 0.25)!],
                  ),
                  boxShadow: [BoxShadow(
                      color: color.withValues(alpha: 0.42),
                      blurRadius: 26, offset: const Offset(0, 10))],
                ),
                child: Icon(
                  phase == _FlowPhase.approved
                      ? Icons.check_rounded
                      : phase == _FlowPhase.deleted
                          ? Icons.delete_outline_rounded
                          : phase == _FlowPhase.rejected
                              ? Icons.close_rounded
                              : Icons.pause_rounded,
                  color: Colors.white, size: 40,
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }

  Widget _resultLine(_FlowPhase phase) {
    final color = _accent;
    final text = phase == _FlowPhase.approved
        ? 'ប្រាក់បានចូលគណនីអ្នកទទួលហើយ'
        : phase == _FlowPhase.deleted
            ? 'ប្រាក់ត្រូវបានបង្វិលចូលគណនីវិញ · សូមធ្វើប្រតិបត្តិការឡើងវិញ'
            : phase == _FlowPhase.rejected
                ? 'ប្រាក់នឹងបង្វិលចូលគណនីអ្នកវិញភ្លាមៗ'
                : 'ប្រាក់នៅរង់ចាំ · Admin នឹងពិនិត្យឆាប់ៗ';
    return AnimatedBuilder(
      animation: _result,
      builder: (_, __) => Opacity(
        opacity: _result.value.clamp(0.0, 1.0),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: color.withValues(alpha: 0.12),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(phase == _FlowPhase.approved
                    ? Icons.verified_rounded
                    : phase == _FlowPhase.deleted
                        ? Icons.delete_outline_rounded
                        : phase == _FlowPhase.rejected
                            ? Icons.money_off_rounded
                            : Icons.timelapse_rounded,
                size: 14, color: color),
            const SizedBox(width: 7),
            Flexible(child: Text(text,
                style: TextStyle(color: color, fontSize: 11,
                    fontWeight: FontWeight.w700))),
          ]),
        ),
      ),
    );
  }
}

/// ចិញ្ចៀនលទ្ធផល
class _FlowRingPainter extends CustomPainter {
  final double angle;
  final Color color;
  final double ring, burst;
  const _FlowRingPainter({required this.angle, required this.color,
      required this.ring, required this.burst});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 10;
    final glow = Paint()
      ..shader = RadialGradient(colors: [
        color.withValues(alpha: 0.20 * ring),
        color.withValues(alpha: 0.0),
      ]).createShader(Rect.fromCircle(center: c, radius: r * 1.5));
    canvas.drawCircle(c, r * 1.5, glow);

    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.8);
    canvas.drawArc(Rect.fromCircle(center: c, radius: r),
        -math.pi / 2, 2 * math.pi * ring, false, ringPaint);

    if (burst <= 0) return;
    const n = 14;
    for (var i = 0; i < n; i++) {
      final a = (i / n) * 2 * math.pi - math.pi / 2;
      final d = r * (0.95 + 0.55 * burst);
      final p = c + Offset(math.cos(a) * d, math.sin(a) * d);
      canvas.drawCircle(p, 1.2 + 2.8 * (1 - burst),
          Paint()..color = color.withValues(alpha: (1 - burst) * 0.8));
    }
  }

  @override
  bool shouldRepaint(_FlowRingPainter old) =>
      old.angle != angle || old.ring != ring || old.burst != burst ||
      old.color != color;
}

/// ពន្លឺរត់ជុំវិញ Logo ធនាគារ — comet arc + halo
class _OrbitLogoPainter extends CustomPainter {
  final double angle;
  final Color color;
  const _OrbitLogoPainter({required this.angle, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 9;

    canvas.drawCircle(c, r * 1.2, Paint()
      ..shader = RadialGradient(colors: [
        color.withValues(alpha: 0.24),
        color.withValues(alpha: 0.0),
      ]).createShader(Rect.fromCircle(center: c, radius: r * 1.2)));

    canvas.drawCircle(c, r, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..color = Colors.white.withValues(alpha: 0.10));

    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawArc(
      rect, 0, 2 * math.pi, false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          colors: [
            color.withValues(alpha: 0.0),
            color.withValues(alpha: 0.35),
            color,
            C.accentGold,
            color.withValues(alpha: 0.0),
          ],
          stops: const [0.0, 0.35, 0.62, 0.80, 1.0],
          transform: GradientRotation(angle),
        ).createShader(rect),
    );

    final head = c + Offset(math.cos(angle) * r, math.sin(angle) * r);
    canvas.drawCircle(head, 9, Paint()..color = color.withValues(alpha: 0.28));
    canvas.drawCircle(head, 5, Paint()..color = color.withValues(alpha: 0.55));
    canvas.drawCircle(head, 2.6, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_OrbitLogoPainter old) =>
      old.angle != angle || old.color != color;
}

/// ពន្លឺរត់ឆ្លងកាត់ skeleton (0 → 1 គឺពីឆ្វេងទៅស្តាំ)
class _SlideGradient extends GradientTransform {
  final double progress;
  const _SlideGradient(this.progress);
  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(
          bounds.width * (progress * 2.4 - 1.2), 0, 0);
}

/// ចូលទំព័របង្កាន់ដៃបន្ទាប់ពី flow ផ្ទេរ — slide + fade + scale រលោង
Route<void> flowReceiptRoute(Widget page) => PageRouteBuilder<void>(
      transitionDuration: const Duration(milliseconds: 620),
      reverseTransitionDuration: const Duration(milliseconds: 280),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, anim, __, child) {
        final slide = CurvedAnimation(
            parent: anim,
            curve: Curves.easeOutQuint,
            reverseCurve: Curves.easeInCubic);
        final fade = CurvedAnimation(
            parent: anim,
            curve: const Interval(0.0, 0.55, curve: Curves.easeOut));
        return FadeTransition(
          opacity: fade,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.14), end: Offset.zero)
                .animate(slide),
            child: ScaleTransition(
              scale: Tween(begin: 0.94, end: 1.0).animate(slide),
              child: child,
            ),
          ),
        );
      },
    );

class ReceiptScreen extends StatefulWidget {
  final String title;
  final double amount;
  final String? recipient;
  final String? ref;
  final DateTime? when;
  final String? appBarTitle;
  final String? actionText;
  final String? bankCode;

  /// ធនាគារអ្នកទទួល — បើមាន → បង្ហាញ flow ៣ ជំហាន (ផ្ទេរចេញ)
  final String? flowBankCode;
  final String? flowRecipient;

  /// លទ្ធផលនៃការអនុម័ត — success | rejected | holding | deleted
  final String flowStatus;

  /// សារប្រាក់ចូល — បង្ហាញពាក្យ «លោកអ្នកបានទទួលប្រាក់ចំនួន ...»
  final bool incoming;
  final String? senderName;

  /// បង្ហាញ skeleton រលោង រួចបើកបង្ហាញមាតិកាពិត (ប្រើពេលមកពី flow ផ្ទេរ)
  final bool magicReveal;

  const ReceiptScreen({super.key, required this.title, required this.amount,
      this.recipient, this.ref, this.when, this.appBarTitle, this.actionText,
      this.bankCode, this.flowBankCode, this.flowRecipient,
      this.flowStatus = 'success', this.incoming = false, this.senderName,
      this.magicReveal = false});
  @override
  State<ReceiptScreen> createState() => _ReceiptScreenState();
}

class _ReceiptScreenState extends State<ReceiptScreen>
    with TickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1150));
  late final AnimationController _shimmer = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1350));

  bool _revealed = false;
  Timer? _revealTimer;

  late final String _ref = widget.ref ??
      'TXN${DateTime.now().millisecondsSinceEpoch % 1000000000}';
  late final String _time = fmtTime(widget.when ?? DateTime.now());

  @override
  void initState() {
    super.initState();
    if (widget.magicReveal) {
      _shimmer.repeat();
      _revealed = false;
      _revealTimer = Timer(const Duration(milliseconds: 560), () {
        if (!mounted) return;
        setState(() => _revealed = true);
        _shimmer.stop();
        _c.forward();
      });
    } else {
      _revealed = true;
      _c.forward();
    }
  }

  @override
  void dispose() {
    _revealTimer?.cancel();
    _c.dispose();
    _shimmer.dispose();
    super.dispose();
  }

  String get _sender {
    final n = bank.userName.trim();
    return n.isEmpty ? bank.userEmail : n;
  }

  Widget _fadeIn(Widget child) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final t = ((_c.value - 0.3) / 0.7).clamp(0.0, 1.0);
          final v = Curves.easeOutCubic.transform(t);
          return Opacity(
              opacity: v,
              child: Transform.translate(
                  offset: Offset(0, 16 * (1 - v)), child: child));
        },
      );

  @override
  Widget build(BuildContext context) {
    final flow = widget.flowBankCode != null;
    final body = AnimatedSwitcher(
      duration: const Duration(milliseconds: 460),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      layoutBuilder: (current, previous) => Stack(
        fit: StackFit.expand,
        children: [...previous, if (current != null) current],
      ),
      transitionBuilder: (child, anim) {
        final isReal = child.key == const ValueKey('receipt-real');
        final t = CurvedAnimation(parent: anim, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: t,
          child: SlideTransition(
            position: Tween(
                    begin: Offset(0, isReal ? 0.05 : -0.02),
                    end: Offset.zero)
                .animate(t),
            child: ScaleTransition(
              scale: Tween(begin: isReal ? 0.975 : 1.0, end: 1.0).animate(t),
              child: child,
            ),
          ),
        );
      },
      child: _revealed
          ? KeyedSubtree(
              key: const ValueKey('receipt-real'),
              child: SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: flow
                      ? SingleChildScrollView(
                          child: _content(context, flow: true))
                      : _content(context, flow: false),
                ),
              ))
          : KeyedSubtree(
              key: const ValueKey('receipt-skeleton'),
              child: _skeletonBody(context, flow: flow)),
    );
    if (widget.appBarTitle == null) return Scaffold(body: body);
    return Scaffold(
      appBar: AppBar(title: Text(widget.appBarTitle!)),
      body: body,
    );
  }

  /// Skeleton រលោង — ពន្លឺរត់ឆ្លងកាត់ រហូតមាតិកាពិតបើកបង្ហាញ
  Widget _skeletonBody(BuildContext context, {required bool flow}) {
    final base = context.isDark
        ? const Color(0xFF172A3E)
        : const Color(0xFFE2E9F1);
    final hi = Color.lerp(base,
        context.isDark ? Colors.white : C.accent, 0.20)!;
    final dim = flow ? 108.0 : 136.0;

    Widget bone({double? w, required double h, double r = 10}) => Container(
          width: w,
          height: h,
          decoration: BoxDecoration(
              color: base, borderRadius: BorderRadius.circular(r)),
        );

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 6),
        bone(w: dim, h: dim, r: dim / 2),
        const SizedBox(height: 18),
        bone(w: 132, h: 13),
        const SizedBox(height: 11),
        bone(w: 198, h: 28, r: 13),
        const SizedBox(height: 24),
        bone(h: flow ? 104 : 148, r: 22),
        const SizedBox(height: 14),
        bone(h: 168, r: 22),
        const SizedBox(height: 24),
        bone(h: 52, r: 16),
        const SizedBox(height: 10),
      ],
    );

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: _shimmer,
              builder: (_, child) => ShaderMask(
                blendMode: BlendMode.srcATop,
                shaderCallback: (rect) => LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [base, hi, base],
                  stops: const [0.15, 0.5, 0.85],
                  transform: _SlideGradient(_shimmer.value),
                ).createShader(rect),
                child: child,
              ),
              child: content,
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, {required bool flow}) {
    return Column(children: [
      if (flow) const SizedBox(height: 4) else const Spacer(),
      _badge(compact: flow),
      SizedBox(height: flow ? 12 : 20),
      _fadeIn(_headline()),
      SizedBox(height: flow ? 16 : 18),
      if (flow) ...[
        _fadeIn(_flowCard(context)),
        const SizedBox(height: 14),
        _fadeIn(_outgoingPanel(context)),
      ] else if (widget.incoming) ...[
        _fadeIn(_incomingCard(context)),
      ] else ...[
        if (widget.bankCode != null) ...[
          _fadeIn(_bankChip(context)),
          const SizedBox(height: 16),
        ],
        _fadeIn(_outgoingPanel(context)),
      ],
      if (flow) const SizedBox(height: 18) else const Spacer(),
      _fadeIn(Column(children: [
        KycEntryCard(
            prominent: flow && widget.flowStatus != 'success'),
        const SizedBox(height: 10),
        NeuButton(label: 'រួចរាល់', icon: Icons.done,
            onPressed: () => widget.appBarTitle != null
                ? Navigator.of(context).pop()
                : Navigator.of(context).popUntil((r) => r.isFirst)),
      ])),
    ]);
  }

  Widget _headline() {
    final incoming = widget.incoming;
    final flowDone = widget.flowBankCode != null;
    final deleted = flowDone && widget.flowStatus == 'deleted';
    final failed = flowDone && widget.flowStatus == 'rejected';
    final holding = flowDone && widget.flowStatus == 'holding';
    final label = deleted
        ? 'ប្រតិបត្តិការត្រូវបានលុប'
        : failed
            ? (incoming ? 'ប្រាក់ត្រូវបានដកចេញវិញ' : 'ប្រាក់ត្រូវបានដកវិញ')
            : holding
                ? 'កំពុងរង់ចាំ Admin អនុម័ត'
                : incoming
                    ? 'លោកអ្នកបានទទួលប្រាក់ចំនួន'
                    : flowDone
                        ? 'ផ្ទេរប្រាក់ជោគជ័យ'
                        : 'ប្រតិបត្តិការជោគជ័យ!';
    final amountColor = failed || deleted
        ? C.accentRed
        : holding
            ? C.accentGold
            : incoming
                ? C.accentGreen
                : C.accent;
    return Column(children: [
      Text(label, textAlign: TextAlign.center,
          style: TextStyle(color: incoming ? context.muted : context.ink,
              fontSize: incoming ? 14 : 20, fontWeight: FontWeight.w800)),
      const SizedBox(height: 2),
      TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: widget.amount),
        duration: const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (_, v, __) => Text(money(v),
            style: TextStyle(color: amountColor,
                fontSize: 34, fontWeight: FontWeight.w800)),
      ),
      if (failed || holding || deleted) ...[
        const SizedBox(height: 6),
        Text(
            deleted
                ? 'ទិន្នន័យត្រូវបានលុបដោយធនាគារ · ប្រាក់បានបង្វិលចូលគណនីវិញ · សូមធ្វើប្រតិបត្តិការឡើងវិញ'
                : failed
                    ? (incoming
                        ? 'ប្រាក់ត្រូវបានដកចេញពីគណនីវិញ · ប្រតិបត្តិការត្រូវបានបដិសេធ'
                        : 'ប្រាក់ត្រូវបានបង្វិលចូលគណនីវិញ · មិនមានប្រាក់ចេញពីគណនី')
                    : 'ប្រាក់ត្រូវបានកាត់ទុក · នឹងបញ្ចូលពេលធនាគារអនុម័ត',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11,
                color: failed || deleted ? C.accentRed : C.accentGold)),
      ],
    ]);
  }

  /// ជំហានផ្ទេរ ៣ ជំហាន — Aura → Bakong → ធនាគារអ្នកទទួល
  Widget _flowCard(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: context.isDark
            ? Colors.white.withValues(alpha: 0.045)
            : Colors.white.withValues(alpha: 0.85),
        border: Border.all(color: C.accent.withValues(alpha: 0.20)),
        boxShadow: [BoxShadow(color: C.accent.withValues(alpha: 0.12),
            blurRadius: 26, offset: const Offset(0, 12))],
      ),
      child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.route_rounded, size: 13,
              color: C.accent.withValues(alpha: 0.9)),
          const SizedBox(width: 5),
          Text('ដំណើរការផ្ទេរប្រាក់',
              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700,
                  color: context.muted)),
        ]),
        const SizedBox(height: 12),
        _TransferFlowStrip(
          recipientBankCode: widget.flowBankCode!,
          recipientName: widget.flowRecipient ?? widget.recipient,
          when: widget.when ?? DateTime.now(),
          outcome: widget.flowStatus == 'rejected'
              ? 'rejected'
              : widget.flowStatus == 'deleted'
                  ? 'deleted'
                  : widget.flowStatus == 'holding'
                      ? 'holding'
                      : null,
        ),
      ]),
    );
  }

  Widget _outgoingPanel(BuildContext context) => NeuBox(inset: true,
      child: Column(children: [
        _actionRow(context),
        if (widget.flowBankCode != null)
          InfoRow('ស្ថានភាព',
              widget.flowStatus == 'rejected'
                  ? 'បដិសេធ · ប្រាក់ត្រូវបានដកវិញ'
                  : widget.flowStatus == 'deleted'
                      ? 'បានលុប · សូមធ្វើប្រតិបត្តិការឡើងវិញ'
                      : widget.flowStatus == 'holding'
                          ? 'រង់ចាំ Admin អនុម័ត'
                          : 'បានអនុម័ត · ជោគជ័យ'),
        InfoRow('ពីគណនី', _sender),
        InfoRow('លេខយោង', _ref),
        InfoRow('កាលបរិច្ឆេទ', _time),
      ]));

  /// សារប្រាក់ចូល — ធនាគារ + logo, អ្នកផ្ញើ, ថ្ងៃ ម៉ោង
  Widget _incomingCard(BuildContext context) {
    final code = (widget.bankCode ?? 'AURA').toUpperCase();
    var bankName = code == 'AURA' ? 'Aura Bank' : code;
    for (final r in bank.rails) {
      if (r.code == code) bankName = r.name;
    }
    final who = (widget.senderName ?? '').trim().isNotEmpty
        ? widget.senderName!.trim()
        : _sender;
    final when = widget.when ?? DateTime.now();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        color: context.isDark
            ? Colors.white.withValues(alpha: 0.045)
            : Colors.white.withValues(alpha: 0.9),
        border: Border.all(color: C.accentGreen.withValues(alpha: 0.24)),
        boxShadow: [BoxShadow(color: C.accentGreen.withValues(alpha: 0.12),
            blurRadius: 26, offset: const Offset(0, 12))],
      ),
      child: Column(children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: context.isDark
                  ? Colors.white.withValues(alpha: 0.06)
                  : Colors.white,
              border: Border.all(color: context.border),
            ),
            child: BankLogo(code: code, size: 26),
          ),
          const SizedBox(width: 9),
          Expanded(child: Text(bankName,
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800,
                  color: context.ink))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              color: C.accentGreen.withValues(alpha: 0.13),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.south_west_rounded, size: 11,
                  color: C.accentGreen),
              const SizedBox(width: 3),
              const Text('ប្រាក់ចូល',
                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800,
                      color: C.accentGreen)),
            ]),
          ),
        ]),
        const SizedBox(height: 6),
        InfoRow('ពីឈ្មោះ', who),
        InfoRow('ថ្ងៃទី', khDateLong(when)),
        InfoRow('ម៉ោង', khClock(when)),
        InfoRow('លេខយោង', _ref),
      ]),
    );
  }

  /// ធនាគាររបស់ QR ដែលស្កេន — logo + ឈ្មោះ
  Widget _bankChip(BuildContext context) {
    final code = widget.bankCode!;
    var name = code;
    for (final r in bank.rails) {
      if (r.code == code) name = r.name;
    }
    return Row(mainAxisSize: MainAxisSize.min, children: [
      BankLogo(code: code, size: 22),
      const SizedBox(width: 7),
      Text(name,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700,
              color: context.muted)),
    ]);
  }

  Widget _actionRow(BuildContext context) {    final text = widget.actionText ??
        (widget.recipient == null
            ? widget.title
            : 'បានផ្ទេរទៅ ${widget.recipient}');
    final secure = widget.recipient != null || widget.actionText != null;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(children: [
        Text('ប្រតិបត្តិការ',
            style: TextStyle(color: context.muted, fontSize: 13.5)),
        const SizedBox(width: 12),
        Expanded(child: Text(text, textAlign: TextAlign.right,
            maxLines: 2, overflow: TextOverflow.ellipsis,
            style: TextStyle(fontWeight: FontWeight.w700,
                fontSize: 13.5, color: context.ink))),
        if (secure) ...[
          const SizedBox(width: 6),
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
                color: C.accentGreen.withValues(alpha: 0.14),
                shape: BoxShape.circle),
            child: const Icon(Icons.verified_user_rounded,
                size: 14, color: C.accentGreen),
          ),
        ],
      ]),
    );
  }

  Widget _badge({bool compact = false}) {
    final dim = compact ? 108.0 : 136.0;
    final core = compact ? 64.0 : 80.0;
    final failed = widget.flowBankCode != null &&
        widget.flowStatus == 'rejected';
    final deleted = widget.flowBankCode != null &&
        widget.flowStatus == 'deleted';
    final holding = widget.flowBankCode != null &&
        widget.flowStatus == 'holding';
    final color = failed || deleted
        ? C.accentRed
        : holding
            ? C.accentGold
            : C.accentGreen;
    return SizedBox(
        width: dim, height: dim,
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) {
            final ring = Curves.easeOutCubic
                .transform((_c.value / 0.45).clamp(0.0, 1.0));
            final burst = ((_c.value - 0.1) / 0.65).clamp(0.0, 1.0);
            final check = Curves.easeOutBack
                .transform(((_c.value - 0.22) / 0.45).clamp(0.0, 1.0));
            return Stack(alignment: Alignment.center, children: [
              CustomPaint(size: Size(dim, dim),
                  painter: _SuccessPainter(ring: ring, burst: burst,
                      color: color)),
              Transform.scale(
                scale: 0.35 + 0.65 * check,
                child: Opacity(
                  opacity: check.clamp(0.0, 1.0),
                  child: Container(
                    width: core, height: core,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                          colors: [color, Color.lerp(color, Colors.black, 0.22)!],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight),
                      boxShadow: [BoxShadow(
                          color: color.withValues(alpha: 0.38),
                          blurRadius: 24, offset: const Offset(0, 9))],
                    ),
                    child: Icon(
                        deleted
                            ? Icons.delete_outline_rounded
                            : failed
                                ? Icons.close_rounded
                                : holding
                                    ? Icons.pause_rounded
                                    : Icons.check_rounded,
                        color: Colors.white, size: compact ? 38 : 46),
                  ),
                ),
              ),
            ]);
          },
        ),
      );
  }
}

class _SuccessPainter extends CustomPainter {
  final double ring, burst;
  final Color color;
  const _SuccessPainter({required this.ring, required this.burst,
      this.color = C.accentGreen});

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = size.width / 2 - 8;

    final glow = Paint()
      ..shader = RadialGradient(colors: [
        color.withValues(alpha: 0.22 * ring),
        color.withValues(alpha: 0.0),
      ]).createShader(Rect.fromCircle(center: center, radius: r * 1.5));
    canvas.drawCircle(center, r * 1.5, glow);

    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.85);
    canvas.drawArc(Rect.fromCircle(center: center, radius: r),
        -math.pi / 2, 2 * math.pi * ring, false, ringPaint);

    if (burst <= 0) return;
    const n = 12;
    for (var i = 0; i < n; i++) {
      final a = (i / n) * 2 * math.pi - math.pi / 2;
      final d = r * (0.95 + 0.5 * burst);
      final p = center + Offset(math.cos(a) * d, math.sin(a) * d);
      final paint = Paint()
        ..color = (i.isEven ? color : C.accent)
            .withValues(alpha: (1 - burst) * 0.85);
      canvas.drawCircle(p, 1.2 + 2.6 * (1 - burst), paint);
    }
  }

  @override
  bool shouldRepaint(_SuccessPainter old) =>
      old.ring != ring || old.burst != burst || old.color != color;
}

// ============================================================================
//  SPLASH
// ============================================================================
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 1800), () async {
      if (!mounted) return;
      final sp = await SharedPreferences.getInstance();
      final seen = sp.getBool('has_seen_onboarding_v1') ?? false;
      if (!mounted) return;
      Navigator.of(context).pushReplacement(PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, __, ___) {
          if (bank.loggedIn) {
            // Google user មិនមាន PIN → រំលង LockScreen ចូលផ្ទាល់
            return bank._isGoogleUser ? const MainShell() : const LockScreen();
          }
          if (!seen) return const OnboardingScreen();
          return const LoginScreen();
        },
        transitionsBuilder: (_, a, __, c) => FadeTransition(opacity: a, child: c),
      ));
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Container(
          decoration: const BoxDecoration(color: C.bgDark),
          child: Stack(children: [
            Positioned(top: -80, right: -80, child: _orb(220, 0.06)),
            Positioned(bottom: -100, left: -60, child: _orb(280, 0.05)),
            Positioned(top: 200, left: -50, child: _orb(150, 0.04)),
            Center(child: Column(mainAxisAlignment: MainAxisAlignment.center,
                children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutBack,
                builder: (_, v, child) => Transform.scale(
                  scale: v,
                  child: Opacity(opacity: v.clamp(0.0, 1.0), child: child),
                ),
                child: Row(mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('AURA', style: TextStyle(color: Colors.white,
                      fontSize: 52, fontWeight: FontWeight.w900,
                      letterSpacing: 8)),
                  Container(
                      margin: const EdgeInsets.only(left: 4, top: 6),
                      width: 8, height: 14, color: C.abaRed),
                ]),
              ),
              const SizedBox(height: 14),
              Text('ធនាគារឌីជីថល · Digital Banking',
                  style: TextStyle(color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 14, fontWeight: FontWeight.w500)),
              const SizedBox(height: 48),
              SizedBox(width: 32, height: 32,
                  child: CircularProgressIndicator(
                      color: Colors.white.withValues(alpha: 0.9),
                      strokeWidth: 3)),
            ])),
          ]),
        ),
      );

  Widget _orb(double s, double o) => Container(
        width: s, height: s,
        decoration: BoxDecoration(shape: BoxShape.circle,
            color: Colors.white.withValues(alpha: o)),
      );
}

// ============================================================================
//  REGISTRATION
// ============================================================================
class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});
  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final name = TextEditingController();
  final email = TextEditingController();
  final phone = TextEditingController();
  final pin = TextEditingController();
  final pin2 = TextEditingController();
  bool agree = false, loading = false, ob1 = true, ob2 = true;

  @override
  void dispose() {
    name.dispose(); email.dispose(); phone.dispose();
    pin.dispose(); pin2.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (!agree) { toast(context, 'សូមយល់ព្រមលក្ខខណ្ឌ', error: true); return; }
    setState(() => loading = true);
    try {
      await bank.register(name: name.text.trim(), email: email.text.trim(),
          phone: phone.text.trim(), pin: pin.text);
      if (!mounted) return;
      toast(context, 'បង្កើតគណនីបានជោគជ័យ! 🎉');
      Navigator.of(context).pushReplacement(PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 500),
        pageBuilder: (_, __, ___) => const MainShell(),
        transitionsBuilder: (_, a, __, c) => FadeTransition(opacity: a, child: c),
      ));
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } catch (_) {
      if (mounted) toast(context, 'Cannot reach server', error: true);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Form(key: _formKey, child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: const BoxDecoration(
                    gradient: AuraGrad.button,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.account_balance,
                      size: 40, color: Colors.white),
                )),
                const SizedBox(height: 20),
                Text('បង្កើតគណនីថ្មី', textAlign: TextAlign.center,
                    style: TextStyle(color: context.ink, fontSize: 22,
                        fontWeight: FontWeight.w800)),
                Text('ចុះឈ្មោះដើម្បីចាប់ផ្តើមប្រើប្រាស់',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: context.muted, fontSize: 12.5)),
                const SizedBox(height: 24),
                NeuBox(padding: const EdgeInsets.all(20), radius: 18,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                      NeuField(controller: name, icon: Icons.person_outline,
                          label: 'ឈ្មោះពេញ',
                          textCapitalization: TextCapitalization.words,
                          validator: (v) => (v == null || v.trim().length < 2)
                              ? 'សូមបញ្ចូលឈ្មោះ' : null),
                      const SizedBox(height: 12),
                      NeuField(controller: email, icon: Icons.email_outlined,
                          label: 'អ៊ីមែល',
                          keyboardType: TextInputType.emailAddress,
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return 'សូមបញ្ចូលអ៊ីមែល';
                            return RegExp(r'^[\w\.\-]+@[\w\-]+\.[\w\.\-]+$')
                                    .hasMatch(v.trim()) ? null : 'អ៊ីមែលមិនត្រឹមត្រូវ';
                          }),
                      const SizedBox(height: 12),
                      NeuField(controller: phone, icon: Icons.phone_outlined,
                          label: 'លេខទូរស័ព្ទ',
                          keyboardType: TextInputType.phone,
                          validator: (v) => (v == null || v.trim().length < 8)
                              ? 'សូមបញ្ចូលលេខ' : null),
                      const SizedBox(height: 12),
                      NeuField(controller: pin, icon: Icons.lock_outline,
                          label: 'PIN 4 ខ្ទង់', obscure: ob1, maxLength: 4,
                          keyboardType: TextInputType.number,
                          suffix: IconButton(
                            icon: Icon(
                                ob1 ? Icons.visibility : Icons.visibility_off,
                                color: context.muted, size: 18),
                            onPressed: () => setState(() => ob1 = !ob1),
                          ),
                          validator: (v) => (v == null ||
                                  !RegExp(r'^\d{4}$').hasMatch(v))
                              ? 'PIN ត្រូវមាន 4 ខ្ទង់' : null),
                      const SizedBox(height: 12),
                      NeuField(controller: pin2, icon: Icons.lock_outline,
                          label: 'បញ្ជាក់ PIN', obscure: ob2, maxLength: 4,
                          keyboardType: TextInputType.number,
                          suffix: IconButton(
                            icon: Icon(
                                ob2 ? Icons.visibility : Icons.visibility_off,
                                color: context.muted, size: 18),
                            onPressed: () => setState(() => ob2 = !ob2),
                          ),
                          validator: (v) => v != pin.text
                              ? 'PIN មិនត្រូវគ្នា' : null),
                      const SizedBox(height: 12),
                      Row(children: [
                        Checkbox(value: agree, activeColor: C.accent,
                            onChanged: (v) => setState(() => agree = v ?? false)),
                        Expanded(child: GestureDetector(
                          onTap: () => setState(() => agree = !agree),
                          child: Text('ខ្ញុំយល់ព្រមលក្ខខណ្ឌ',
                              style: TextStyle(fontSize: 12, color: context.ink)),
                        )),
                      ]),
                      const SizedBox(height: 14),
                      loading
                          ? const Center(child: SizedBox(width: 24, height: 24,
                              child: CircularProgressIndicator(
                                  color: C.accent, strokeWidth: 2.5)))
                          : NeuButton(label: 'ចុះឈ្មោះ',
                              icon: Icons.person_add_alt, onPressed: _submit),
                    ])),
                const SizedBox(height: 16),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text('មានគណនីរួចហើយ? ',
                      style: TextStyle(fontSize: 13, color: context.muted)),
                  TextButton(
                    onPressed: () => Navigator.of(context).pushReplacement(
                      MaterialPageRoute(builder: (_) => const LoginScreen()),
                    ),
                    child: const Text('ចូលប្រើ',
                        style: TextStyle(color: C.accent,
                            fontWeight: FontWeight.w700, fontSize: 13)),
                  ),
                ]),
              ])),
            ),
          ),
        ),
      );
}

// ============================================================================
//  LOGIN
// ============================================================================
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  bool _busy = false;

  Future<void> _signIn() async {
    setState(() => _busy = true);
    try {
      await bank.loginWithGoogle();
      if (!mounted) return;
      if (!bank.onboarded) {
        Navigator.of(context).pushReplacement(MaterialPageRoute(
            builder: (_) => const AccountSetupScreen()));
        return;
      }
      toast(context, 'ចូលប្រើដោយ Google ជោគជ័យ 🎉');
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) toast(context, 'ចូលមិនបាន — សូមព្យាយាមម្តងទៀត', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
              child: Row(children: [
                IconButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: Icon(Icons.close_rounded,
                        color: context.ink, size: 24)),
                const Spacer(),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('AURA',
                      style: TextStyle(
                          color: context.ink, fontSize: 20,
                          fontWeight: FontWeight.w900, letterSpacing: 3)),
                  Container(
                      margin: const EdgeInsets.only(left: 2, top: 2),
                      width: 4, height: 8, color: C.abaRed),
                ]),
                const Spacer(),
                const SizedBox(width: 48),
              ]),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 28, 22, 18),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text('ចូល ឬបង្កើតគណនី',
                          style: TextStyle(color: context.ink,
                              fontSize: 28, fontWeight: FontWeight.w800,
                              letterSpacing: -0.4)),
                      const SizedBox(height: 6),
                      Text('ចាប់ផ្តើមប្រើដោយឥតគិតថ្លៃ',
                          style: TextStyle(color: context.muted,
                              fontSize: 14.5)),
                      const SizedBox(height: 30),
                      GooglePillButton(
                          label: 'បន្តជាមួយ Google',
                          loading: _busy,
                          onPressed: _busy ? null : _signIn),
                      if (kIsWeb) ...[
                        const SizedBox(height: 14),
                        const ApkDownloadBanner(),
                      ],
                      const SizedBox(height: 26),
                      Row(children: [
                        Expanded(child: Divider(color: context.border)),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          child: Text('ឬ',
                              style: TextStyle(color: context.muted,
                                  fontSize: 12, fontWeight: FontWeight.w700)),
                        ),
                        Expanded(child: Divider(color: context.border)),
                      ]),
                      const SizedBox(height: 22),
                      _loginInfo(context),
                      const SizedBox(height: 28),
                      _legalFooter(context),
                    ]),
              ),
            ),
          ]),
        ),
      );

  Widget _loginInfo(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: C.accent.withValues(alpha: context.isDark ? 0.10 : 0.06),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: C.accent.withValues(alpha: 0.22)),
        ),
        child: Row(children: [
          Container(
            width: 38, height: 38,
            decoration: BoxDecoration(
                color: C.accent.withValues(alpha: 0.16),
                shape: BoxShape.circle),
            child: const Icon(Icons.verified_user_outlined,
                color: C.accent, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(
              'គ្មានលេខសម្ងាត់ ឬ PIN ត្រូវចងចាំទេ — Google ជាអ្នកផ្ទៀងផ្ទាត់អត្តសញ្ញាណរបស់អ្នក។',
              style: TextStyle(color: context.muted, fontSize: 12.5,
                  height: 1.5))),
        ]),
      );

  Widget _legalFooter(BuildContext context) => Text.rich(
        TextSpan(
          style: TextStyle(color: context.muted, fontSize: 11.5, height: 1.6),
          children: [
            const TextSpan(
                text: 'ដោយចុច «បន្តជាមួយ Google» អ្នកយល់ព្រមនឹង '),
            _legalLink(context, 'លក្ខខណ្ឌប្រើប្រាស់', _LegalDoc.terms),
            const TextSpan(text: ' និង '),
            _legalLink(context, 'គោលការណ៍ឯកជនភាព', _LegalDoc.privacy),
            const TextSpan(text: 'របស់យើង។'),
          ],
        ),
        textAlign: TextAlign.center,
      );
}

// ============================================================================
//  GOOGLE — LOGO / BUTTON / SIGN-IN SHEET
// ============================================================================
enum _LegalDoc { terms, privacy }

InlineSpan _legalLink(BuildContext context, String label, _LegalDoc doc) =>
    WidgetSpan(
      alignment: PlaceholderAlignment.baseline,
      baseline: TextBaseline.alphabetic,
      child: GestureDetector(
        onTap: () => _openLegal(context, doc),
        child: Text(label,
            style: const TextStyle(
                color: C.accent, fontSize: 11.5,
                decoration: TextDecoration.underline,
                decorationColor: C.accent)),
      ),
    );

void _openLegal(BuildContext context, _LegalDoc doc) {
  final terms = doc == _LegalDoc.terms;
  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: ctx.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Text(terms ? 'លក្ខខណ្ឌប្រើប្រាស់' : 'គោលការណ៍ឯកជនភាព',
          style: TextStyle(color: ctx.ink, fontSize: 17,
              fontWeight: FontWeight.w800)),
      content: SingleChildScrollView(
        child: Text(
          terms
              ? 'ការប្រើប្រាស់ Aura Bank មានន័យថាអ្នកយល់ព្រមរក្សាគណនីរបស់អ្នកដោយសុវត្ថិភាព '
                  'និងផ្តល់ព័ត៌មានត្រឹមត្រូវ។ ប្រតិបត្តិការទាំងអស់ត្រូវបានផ្ទៀងផ្ទាត់នៅ server។'
              : 'យើងប្រើ Google សម្រាប់ការចូលគណនី ហើយរក្សាទុកតែឈ្មោះ អ៊ីមែល និងទិន្នន័យ'
                  'ប្រតិបត្តិការដែលចាំបាច់សម្រាប់សេវាធនាគារ។ យើងមិនលក់ទិន្នន័យរបស់អ្នកទេ។',
          style: TextStyle(color: ctx.muted, fontSize: 13, height: 1.6),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('យល់ព្រម',
                style: TextStyle(color: C.accent,
                    fontWeight: FontWeight.w700))),
      ],
    ),
  );
}

/// រូបសញ្ញា Google "G" បួនពណ៌ — គូរដោយ CustomPainter (គ្មាន asset)
class GoogleMark extends StatelessWidget {
  final double size;
  const GoogleMark({super.key, this.size = 20});
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _GoogleMarkPainter());
}

class _GoogleMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final stroke = size.width * 0.24;
    final rect = Rect.fromCircle(
        center: Offset(r, r), radius: r - stroke / 2);
    Paint arc(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;
    canvas.drawArc(rect, -0.28 * math.pi, 0.78 * math.pi, false,
        arc(const Color(0xFFEA4335))); // កំពូលក្រហម
    canvas.drawArc(rect, 0.50 * math.pi, 0.42 * math.pi, false,
        arc(const Color(0xFFFBBC05))); // ឆ្វេងលឿង
    canvas.drawArc(rect, 0.92 * math.pi, 0.45 * math.pi, false,
        arc(const Color(0xFF34A853))); // ក្រោមបៃតង
    canvas.drawArc(rect, -0.10 * math.pi, 0.16 * math.pi, false,
        arc(const Color(0xFF4285F4))); // ស្តាំខៀវ
    final barH = stroke * 0.92;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(r * 0.98, r - barH / 2, r - stroke * 0.1, barH),
        Radius.circular(barH / 2),
      ),
      Paint()..color = const Color(0xFF4285F4),
    );
  }

  @override
  bool shouldRepaint(covariant _GoogleMarkPainter oldDelegate) => false;
}

/// ប៊ូតុងស មូល «បន្តជាមួយ Google»
class GooglePillButton extends StatelessWidget {
  final String label;
  final bool loading;
  final VoidCallback? onPressed;
  final double height;
  const GooglePillButton({super.key, required this.label,
      this.loading = false, this.onPressed, this.height = 52});

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    return Opacity(
      opacity: enabled ? 1 : 0.55,
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: enabled ? onPressed : null,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            height: height,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE3E8EE)),
              boxShadow: [
                BoxShadow(
                    color: Colors.black.withValues(alpha: 0.06),
                    blurRadius: 12, offset: const Offset(0, 4)),
              ],
            ),
            child: Center(
              child: loading
                  ? const SizedBox(width: 20, height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.2, color: C.accent))
                  : Row(mainAxisSize: MainAxisSize.min, children: [
                      const GoogleMark(size: 20),
                      const SizedBox(width: 12),
                      Text(label,
                          style: const TextStyle(
                              color: Color(0xFF1F2937),
                              fontSize: 15, fontWeight: FontWeight.w700)),
                    ]),
            ),
          ),
        ),
      ),
    );
  }
}

String _googleAccountName() {
  final n = bank.userName.trim();
  if (n.isNotEmpty) return n;
  final e = bank.userEmail.trim();
  if (e.contains('@')) {
    final p = e.split('@').first;
    if (p.isNotEmpty) return p;
  }
  return 'គណនី Google';
}

/// Alert Google sign-in — បង្ហាញពេលអ្នកប្រើ (មិនទាន់ login) ចុចប្រតិបត្តិការ
Future<bool> showGoogleSignInSheet(BuildContext context) async {
  final ok = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    builder: (_) => const _GoogleSignInSheet(),
  );
  return ok == true && bank.loggedIn;
}

class _GoogleSignInSheet extends StatefulWidget {
  const _GoogleSignInSheet();
  @override
  State<_GoogleSignInSheet> createState() => _GoogleSignInSheetState();
}

class _GoogleSignInSheetState extends State<_GoogleSignInSheet> {
  bool _busy = false;

  Future<void> _continue() async {
    setState(() => _busy = true);
    try {
      await bank.loginWithGoogle();
      if (!mounted) return;
      Navigator.of(context).pop(bank.loggedIn);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      toast(context, 'ចូលមិនបាន — សូមព្យាយាមម្តងទៀត', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final name = _googleAccountName();
    final known = bank.userName.trim().isNotEmpty ||
        bank.userEmail.trim().isNotEmpty;
    final email = bank.userEmail.trim();
    return Container(
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
                width: 42, height: 4,
                decoration: BoxDecoration(
                    color: context.muted.withValues(alpha: 0.35),
                    borderRadius: BorderRadius.circular(4))),
            const SizedBox(height: 16),
            Row(children: [
              const GoogleMark(size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text('ចូលទៅ AURA BANK ជាមួយ google.com',
                    style: TextStyle(color: context.muted, fontSize: 12.5,
                        fontWeight: FontWeight.w600)),
              ),
              GestureDetector(
                  onTap: () => Navigator.of(context).pop(false),
                  child: Icon(Icons.close_rounded,
                      color: context.muted, size: 22)),
            ]),
            const SizedBox(height: 14),
            Divider(color: context.border, height: 1),
            const SizedBox(height: 18),
            Row(children: [
              Container(
                width: 46, height: 46,
                decoration: const BoxDecoration(
                    color: Color(0xFF7C4DFF), shape: BoxShape.circle),
                child: Center(
                  child: Text(name.characters.first.toUpperCase(),
                      style: const TextStyle(color: Colors.white,
                          fontSize: 19, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: context.ink, fontSize: 15,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(
                          known && email.isNotEmpty
                              ? email
                              : 'នឹងជ្រើសរើសគណនីនៅជំហានបន្ទាប់',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: context.muted,
                              fontSize: 12.5)),
                    ]),
              ),
              Icon(Icons.check_circle_rounded, color: C.accent, size: 20),
            ]),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: C.accent,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(25))),
                onPressed: _busy ? null : _continue,
                child: _busy
                    ? const SizedBox(width: 20, height: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2.2, color: Colors.white))
                    : Text('បន្តជា $name',
                        style: const TextStyle(color: Colors.white,
                            fontSize: 15, fontWeight: FontWeight.w700)),
              ),
            ),
            TextButton(
                onPressed: _busy ? null : _continue,
                child: Text('ប្រើគណនីផ្សេង',
                    style: TextStyle(color: C.accent, fontSize: 13,
                        fontWeight: FontWeight.w600))),
            const SizedBox(height: 4),
            Text.rich(
              TextSpan(
                style: TextStyle(color: context.muted, fontSize: 11,
                    height: 1.6),
                children: [
                  const TextSpan(
                      text: 'ដើម្បីបន្ត google.com នឹងចែករំលែកឈ្មោះ អ៊ីមែល និងរូបភាព'
                          'ប្រវត្តិរូបរបស់អ្នកជាមួយ Aura Bank។ មើល '),
                  _legalLink(context, 'គោលការណ៍ឯកជនភាព',
                      _LegalDoc.privacy),
                  const TextSpan(text: ' និង '),
                  _legalLink(context, 'លក្ខខណ្ឌប្រើប្រាស់', _LegalDoc.terms),
                  const TextSpan(text: '។'),
                ],
              ),
              textAlign: TextAlign.center,
            ),
          ]),
        ),
      ),
    );
  }
}

/// ធានាថាអ្នកប្រើបានចូល + បំពេញព័ត៌មានរួច — បើអត់ ៖ បង្ហាញ Google sheet រួច onboarding
Future<bool> ensureSignedIn(BuildContext context) async {
  if (!bank.loggedIn) {
    final ok = await showGoogleSignInSheet(context);
    if (!ok) return false;
  }
  if (!bank.onboarded) {
    if (!context.mounted) return false;
    final done = await Navigator.of(context).push<bool>(
        MaterialPageRoute(builder: (_) => const AccountSetupScreen()));
    // បំពេញរួច → ត្រឡប់ទៅ Home វិញ (មិនបន្តសកម្មភាពដែលបានចុច)
    if (done == true) tabIndex.value = 0;
    return false;
  }
  return bank.loggedIn && bank.onboarded;
}

/// ដំណើរការត្រូវ Login សិន — បើមិនទាន់ login បង្ហាញ alert Google
Future<void> guardedTap(BuildContext context, VoidCallback action) async {
  if (await ensureSignedIn(context)) action();
}

// ============================================================================
//  ONBOARDING — បំពេញព័ត៌មានបន្ទាប់ពីចូលដោយ Google
//  ជំហាន៖ ព័ត៌មានផ្ទាល់ខ្លួន → ទីតាំង → PIN ប្រតិបត្តិការ
// ============================================================================
class _RegionDirectory {
  final List<String> provinces;
  /// province → district → commune → villages
  final Map<String, Map<String, Map<String, List<String>>>> tree;
  const _RegionDirectory(this.provinces, this.tree);
}

Future<_RegionDirectory> _loadRegionDirectory() async {
  final raw = await rootBundle.loadString('assets/data/cambodia_admin.json');
  final j = jsonDecode(raw) as Map<String, dynamic>;
  final provinces = <String>[];
  final tree = <String, Map<String, Map<String, List<String>>>>{};
  for (final p in (j['p'] as List)) {
    final pm = Map<String, dynamic>.from(p as Map);
    final pn = pm['n'] as String;
    provinces.add(pn);
    final ds = <String, Map<String, List<String>>>{};
    for (final d in (pm['d'] as List)) {
      final dm = Map<String, dynamic>.from(d as Map);
      final ms = <String, List<String>>{};
      for (final m in (dm['m'] as List)) {
        final mm = Map<String, dynamic>.from(m as Map);
        ms[mm['n'] as String] = [
          for (final v in ((mm['v'] as List?) ?? const [])) v as String
        ];
      }
      ds[dm['n'] as String] = ms;
    }
    tree[pn] = ds;
  }
  return _RegionDirectory(provinces, tree);
}

/// បញ្ជីជម្រើស + ស្វែងរក (ប្រើសម្រាប់ ខេត្ត/ស្រុក/ឃុំ)
Future<String?> _pickOption(BuildContext context, String title,
    List<String> items, {String? selected}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.card,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (ctx) {
      String q = '';
      return StatefulBuilder(builder: (ctx, setS) {
        final list = q.isEmpty
            ? items
            : items.where((e) => e.toLowerCase().contains(q.toLowerCase()))
                .toList();
        return Padding(
          padding: EdgeInsets.only(
              bottom: MediaQuery.of(ctx).viewInsets.bottom),
          child: SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.72,
            child: Column(children: [
              const SizedBox(height: 10),
              Container(width: 42, height: 4,
                  decoration: BoxDecoration(
                      color: ctx.muted.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(4))),
              Padding(
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
                child: Row(children: [
                  Expanded(child: Text(title, style: TextStyle(
                      color: ctx.ink, fontSize: 16,
                      fontWeight: FontWeight.w800))),
                  IconButton(
                      onPressed: () => Navigator.pop(ctx),
                      icon: Icon(Icons.close_rounded, color: ctx.muted)),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: TextField(
                  onChanged: (v) => setS(() => q = v.trim()),
                  style: TextStyle(color: ctx.ink, fontSize: 13.5),
                  decoration: InputDecoration(
                    hintText: 'ស្វែងរក...',
                    hintStyle: TextStyle(color: ctx.muted, fontSize: 13),
                    prefixIcon: Icon(Icons.search, color: ctx.muted, size: 20),
                    filled: true,
                    fillColor: ctx.isDark ? const Color(0xFF0B2A42)
                        : const Color(0xFFF1F4F8),
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Expanded(child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                itemCount: list.length,
                itemBuilder: (_, i) {
                  final it = list[i];
                  final sel = it == selected;
                  return ListTile(
                    dense: true,
                    title: Text(it, style: TextStyle(
                        color: sel ? C.accent : ctx.ink, fontSize: 13.5,
                        fontWeight: sel ? FontWeight.w700 : FontWeight.w500)),
                    trailing: sel
                        ? const Icon(Icons.check_rounded,
                            color: C.accent, size: 18)
                        : null,
                    onTap: () => Navigator.pop(ctx, it),
                  );
                },
              )),
            ]),
          ),
        );
      });
    },
  );
}

class AccountSetupScreen extends StatefulWidget {
  const AccountSetupScreen({super.key, this.editMode = false});

  /// true = កែព័ត៌មានគណនីដែលមានស្រាប់ (PIN ជាជម្រើស)
  final bool editMode;

  @override
  State<AccountSetupScreen> createState() => _AccountSetupScreenState();
}

class _AccountSetupScreenState extends State<AccountSetupScreen> {
  final _name = TextEditingController();
  final _age = TextEditingController();
  final _phone = TextEditingController();
  final _pin = TextEditingController();
  String _gender = '';
  String? _province, _district, _commune, _village;
  _RegionDirectory? _regions;
  int _step = 0;
  bool _busy = false, _ob = true, _done = false;

  List<String> get _titles => widget.editMode
      ? const ['ព័ត៌មានផ្ទាល់ខ្លួន', 'ទីតាំងរបស់អ្នក', 'ប្តូរ PIN (ជម្រើស)']
      : const ['ព័ត៌មានផ្ទាល់ខ្លួន', 'ទីតាំងរបស់អ្នក', 'កំណត់ PIN'];

  @override
  void initState() {
    super.initState();
    _name.text = bank.userName.trim();
    _phone.text = bank.userPhone.trim();
    if (bank.userAge != null) _age.text = '${bank.userAge}';
    _gender = bank.userGender;
    _loadRegions();
  }

  Future<void> _loadRegions() async {
    try {
      final r = await _loadRegionDirectory();
      if (!mounted) return;
      setState(() {
        _regions = r;
        if (widget.editMode) _prefillAddress(r);
      });
    } catch (_) {
      if (mounted) toast(context, 'មិនអាចផ្ទុកទិន្នន័យខេត្ត', error: true);
    }
  }

  /// ញែកអាសយដ្ឋានដែលបានរក្សាទុក (ខេត្ត, ស្រុក, ឃុំ, ភូមិ) មកជាជម្រើសនីមួយៗ
  void _prefillAddress(_RegionDirectory r) {
    final parts =
        bank.userAddress.split(',').map((s) => s.trim()).toList();
    if (parts.length < 4) return;
    final p = parts[0], d = parts[1], c = parts[2];
    final v = parts.sublist(3).join(', ').trim();
    final districts = r.tree[p];
    if (districts == null) return;
    _province = p;
    final communes = districts[d];
    if (communes == null) return;
    _district = d;
    final villages = communes[c];
    if (villages == null) return;
    _commune = c;
    if (villages.contains(v)) _village = v;
  }

  @override
  void dispose() {
    _name.dispose(); _age.dispose(); _phone.dispose(); _pin.dispose();
    super.dispose();
  }

  List<String> get _districts =>
      _province == null ? [] : (_regions?.tree[_province!]?.keys.toList() ?? []);

  List<String> get _communes => (_province == null || _district == null)
      ? []
      : (_regions?.tree[_province!]?[_district!]?.keys.toList() ?? []);

  List<String> get _villages =>
      (_province == null || _district == null || _commune == null)
          ? []
          : (_regions?.tree[_province!]?[_district!]?[_commune!] ?? []);

  String get _address =>
      '$_province, $_district, $_commune, $_village';

  bool get _infoValid {
    final age = int.tryParse(_age.text.trim());
    return _name.text.trim().length >= 2 &&
        age != null && age >= 18 && age <= 100 &&
        _gender.isNotEmpty &&
        RegExp(r'^\+?\d[\d\s-]{7,16}$').hasMatch(_phone.text.trim());
  }

  void _next() {
    FocusScope.of(context).unfocus();
    if (_step == 0) {
      if (!_infoValid) {
        toast(context, 'សូមបំពេញឈ្មោះ អាយុ(១៨+) ភេទ និងលេខទូរស័ព្ទ',
            error: true);
        return;
      }
      setState(() => _step = 1);
      return;
    }
    if (_step == 1) {
      if (_province == null ||
          _district == null ||
          _commune == null ||
          _village == null) {
        toast(context, 'សូមជ្រើសរើសទីតាំងឱ្យបានគ្រប់', error: true);
        return;
      }
      setState(() => _step = 2);
      return;
    }
    _submit();
  }

  void _back() {
    if (_step == 0) {
      Navigator.of(context).maybePop();
      return;
    }
    setState(() {
      if (_step == 2) {
        _step = 1;
      } else {
        _step = 0;
      }
    });
  }

  Future<void> _submit() async {
    final pin = _pin.text;
    if (!widget.editMode) {
      if (!RegExp(r'^\S{4,64}$').hasMatch(pin)) {
        toast(context, 'PIN ត្រូវមានយ៉ាងតិច ៤ តួ (គ្មានចន្លោះ)', error: true);
        return;
      }
    } else if (pin.isNotEmpty && !RegExp(r'^\S{4,64}$').hasMatch(pin)) {
      toast(context, 'PIN ថ្មីត្រូវមានយ៉ាងតិច ៤ តួ (គ្មានចន្លោះ)', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final name = _name.text.trim();
      final age = int.parse(_age.text.trim());
      final phone = _phone.text.trim();
      if (widget.editMode) {
        await bank.updateProfile(
          name: name, age: age, gender: _gender, phone: phone,
          address: _address, pin: pin.isEmpty ? null : pin,
        );
      } else {
        await bank.completeOnboarding(
          name: name, age: age, gender: _gender, phone: phone,
          address: _address, pin: pin,
        );
      }
      // ផ្ទៀងផ្ទាត់ថាទិន្នន័យបានរក្សាទុកនៅ server ពិត (GET /me)
      await bank.refreshProfile();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _done = true;
      });
      await Future.delayed(const Duration(milliseconds: 1100));
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      toast(context, _friendlyError(e), error: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _busy = false);
      toast(context, 'មិនអាចភ្ជាប់ទៅ Backend — សូមព្យាយាមម្ដងទៀត',
          error: true);
    }
  }

  String _friendlyError(ApiException e) => switch (e.code) {
        'NETWORK' => 'មិនមានអ៊ីនធឺណិត — សូមពិនិត្យការតភ្ជាប់',
        'TIMEOUT' => 'Server ឆ្លើយតបយឺត — សូមព្យាយាមម្ដងទៀត',
        'BAD_RESPONSE' => 'Backend មិនឆ្លើយតប (${e.statusCode}) — សូមព្យាយាមម្ដងទៀត',
        _ when e.statusCode == 401 => 'សម័យចូលបានផុតកំណត់ — សូមចូល Google ម្ដងទៀត',
        _ => e.message,
      };

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: _step == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _back();
        },
        child: Scaffold(
          backgroundColor: context.bg,
          body: SafeArea(
            child: Stack(children: [
              Column(children: [
                _header(context),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                      _stepper(context),
                      const SizedBox(height: 20),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 240),
                        transitionBuilder: (c, a) => FadeTransition(
                          opacity: a,
                          child: SlideTransition(
                            position: Tween<Offset>(
                                    begin: const Offset(0.05, 0),
                                    end: Offset.zero)
                                .animate(a),
                            child: c,
                          ),
                        ),
                        child: KeyedSubtree(
                          key: ValueKey(_step),
                          child: switch (_step) {
                            0 => _infoStep(context),
                            1 => _locationStep(context),
                            _ => _pinStep(context),
                          },
                        ),
                      ),
                    ]),
                  ),
                ),
                _bottomBar(context),
              ]),
              if (_done) _successOverlay(context),
            ]),
          ),
        ),
      );

  Widget _header(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
        child: Row(children: [
          _circleBtn(context, Icons.arrow_back_rounded, _back),
          Expanded(
            child: Column(children: [
              Text(widget.editMode ? 'ព័ត៌មានគណនី' : 'បំពេញព័ត៌មានគណនី',
                  style: TextStyle(color: context.ink, fontSize: 16,
                      fontWeight: FontWeight.w800, letterSpacing: -0.2)),
              const SizedBox(height: 2),
              Text('ជំហាន ${_step + 1} នៃ 3 · ${_titles[_step]}',
                  style: TextStyle(color: context.muted, fontSize: 11.5)),
            ]),
          ),
          const SizedBox(width: 40),
        ]),
      );

  Widget _circleBtn(BuildContext context, IconData icon, VoidCallback onTap) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: context.card,
            shape: BoxShape.circle,
            border: Border.all(color: context.border),
          ),
          child: Icon(icon, size: 19, color: context.ink),
        ),
      );

  Widget _stepper(BuildContext context) {
    const labels = ['ព័ត៌មាន', 'ទីតាំង', 'PIN'];
    const icons = [
      Icons.person_outline_rounded,
      Icons.place_outlined,
      Icons.lock_outline_rounded,
    ];
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (var i = 0; i < 3; i++) ...[
        Expanded(
          child: Column(children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                gradient: i <= _step ? AuraGrad.button : null,
                color: i <= _step ? null : context.card,
                shape: BoxShape.circle,
                border: Border.all(
                    color: i <= _step ? Colors.transparent : context.border),
                boxShadow: i == _step
                    ? [
                        BoxShadow(
                            color: C.accent.withValues(alpha: 0.30),
                            blurRadius: 12,
                            offset: const Offset(0, 4))
                      ]
                    : null,
              ),
              child: Icon(i < _step ? Icons.check_rounded : icons[i],
                  size: 16,
                  color: i <= _step ? Colors.white : context.muted),
            ),
            const SizedBox(height: 6),
            Text(labels[i],
                style: TextStyle(
                    fontSize: 11,
                    fontWeight:
                        i == _step ? FontWeight.w700 : FontWeight.w500,
                    color: i <= _step ? C.accent : context.muted)),
          ]),
        ),
        if (i < 2)
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 16),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                height: 2,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                color: i < _step ? C.accent : context.border,
              ),
            ),
          ),
      ],
    ]);
  }

  Widget _bottomBar(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(18, 12, 18, 14),
        decoration: BoxDecoration(
          color: context.card,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
          border: Border(top: BorderSide(color: context.border)),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.07),
                blurRadius: 18,
                offset: const Offset(0, -6))
          ],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: _busy
                ? Container(
                    key: const ValueKey('busy'),
                    height: 54,
                    decoration: BoxDecoration(
                      gradient: AuraGrad.button,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2.2, color: Colors.white)),
                          SizedBox(width: 12),
                          Text('កំពុងរក្សាទុក…',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700)),
                        ]),
                  )
                : NeuButton(
                    key: const ValueKey('next'),
                    label: _step < 2
                        ? 'បន្ត'
                        : (widget.editMode ? 'រក្សាទុក' : 'រួចរាល់'),
                    icon: _step < 2
                        ? Icons.arrow_forward_rounded
                        : (widget.editMode
                            ? Icons.save_rounded
                            : Icons.check_rounded),
                    onPressed: _next),
          ),
        ]),
      );

  Widget _successOverlay(BuildContext context) => Positioned.fill(
        child: ColoredBox(
          color: context.bg,
          child: Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.6, end: 1),
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeOutBack,
                builder: (_, s, child) =>
                    Transform.scale(scale: s, child: child),
                child: Container(
                  width: 92,
                  height: 92,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: C.accentGreen.withValues(alpha: 0.12),
                    border:
                        Border.all(color: C.accentGreen.withValues(alpha: 0.45)),
                  ),
                  child: const Icon(Icons.check_rounded,
                      size: 46, color: C.accentGreen),
                ),
              ),
              const SizedBox(height: 18),
              Text(widget.editMode ? 'បានរក្សាទុក 🎉' : 'ភ្ជាប់រួចរាល់ 🎉',
                  style: TextStyle(color: context.ink, fontSize: 19,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 6),
              Text(
                  widget.editMode
                      ? 'ព័ត៌មានគណនីរបស់អ្នកត្រូវបានធ្វើបច្ចុប្បន្នភាពនៅ Backend'
                      : 'ព័ត៌មានរបស់អ្នកត្រូវបានរក្សាទុកនៅ Backend',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.muted, fontSize: 12.5)),
            ]),
          ),
        ),
      );

  Widget _field(
    BuildContext context, {
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? hint,
    TextInputType? keyboardType,
    int? maxLength,
    bool obscure = false,
    Widget? suffix,
    TextCapitalization textCapitalization = TextCapitalization.none,
    ValueChanged<String>? onChanged,
  }) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 6),
          child: Text(label,
              style: TextStyle(
                  color: context.muted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.2)),
        ),
        Container(
          height: 52,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: context.isDark
                ? Colors.black.withValues(alpha: 0.18)
                : context.bg,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: context.border, width: 1.2),
          ),
          child: Row(children: [
            Icon(icon, size: 19, color: context.muted),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: controller,
                obscureText: obscure,
                keyboardType: keyboardType,
                maxLength: maxLength,
                onChanged: onChanged,
                textCapitalization: textCapitalization,
                style: TextStyle(
                    color: context.ink,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600),
                decoration: InputDecoration(
                  isDense: true,
                  counterText: '',
                  border: InputBorder.none,
                  hintText: hint,
                  hintStyle: TextStyle(
                      color: context.muted,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w400),
                ),
              ),
            ),
            if (suffix != null) suffix,
          ]),
        ),
      ]);

  Widget _note(BuildContext context, IconData icon, String text,
          {Color? color}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: (color ?? C.accent).withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
          border:
              Border.all(color: (color ?? C.accent).withValues(alpha: 0.20)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 15, color: color ?? C.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text,
                style: TextStyle(
                    color: context.isDark
                        ? const Color(0xFFBFD3E0)
                        : const Color(0xFF3D5A70),
                    fontSize: 11.5,
                    height: 1.45)),
          ),
        ]),
      );

  Widget _infoStep(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NeuBox(
            padding: const EdgeInsets.all(14),
            radius: 16,
            child: Row(children: [
              const UserAvatar(radius: 20),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                          bank.userName.isEmpty
                              ? 'គណនី Google'
                              : bank.userName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: context.ink,
                              fontSize: 14,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Text(bank.userEmail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: context.muted, fontSize: 11.5)),
                    ]),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: C.accentGreen.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(children: [
                  const Icon(Icons.verified_rounded,
                      size: 13, color: C.accentGreen),
                  const SizedBox(width: 4),
                  Text(widget.editMode ? 'គណនី' : 'Google',
                      style: TextStyle(
                          color: C.accentGreen,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800)),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          NeuBox(
            padding: const EdgeInsets.all(16),
            radius: 18,
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _field(context,
                      controller: _name,
                      label: 'ឈ្មោះពេញ',
                      icon: Icons.person_outline_rounded,
                      hint: widget.editMode
                          ? 'ឈ្មោះពេញតាមឯកសារ'
                          : 'ឈ្មោះតាមគណនី Google',
                      textCapitalization: TextCapitalization.words),
                  const SizedBox(height: 14),
                  Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                            flex: 4,
                            child: _field(context,
                                controller: _age,
                                label: 'អាយុ',
                                icon: Icons.cake_outlined,
                                hint: '18+',
                                keyboardType: TextInputType.number,
                                maxLength: 3)),
                        const SizedBox(width: 12),
                        Expanded(
                            flex: 6,
                            child: _field(context,
                                controller: _phone,
                                label: 'លេខទូរស័ព្ទ',
                                icon: Icons.phone_outlined,
                                hint: '0XX XXX XXX',
                                keyboardType: TextInputType.phone,
                                maxLength: 15)),
                      ]),
                  const SizedBox(height: 16),
                  Text('ភេទ',
                      style: TextStyle(
                          color: context.muted,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2)),
                  const SizedBox(height: 8),
                  Row(children: [
                    for (var i = 0; i < _genders.length; i++)
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                              right: i < _genders.length - 1 ? 8 : 0),
                          child: _genderChip(context, _genders[i]),
                        ),
                      ),
                  ]),
                ]),
          ),
          const SizedBox(height: 14),
          _note(
              context,
              Icons.info_outline_rounded,
              widget.editMode
                  ? 'ព័ត៌មាននេះត្រូវបានភ្ជាប់ទៅ KYC និងឯកសារកម្ចីរបស់អ្នក — សូមបំពេញឱ្យត្រូវនឹងឯកសារពិត។'
                  : 'ឈ្មោះត្រូវបានទាញពីគណនី Google — អាចកែជាឈ្មោះតាមឯកសារពិតរបស់អ្នក។'),
        ],
      );

  static const _genders = [
    ('male', 'ប្រុស', Icons.male_rounded),
    ('female', 'ស្រី', Icons.female_rounded),
    ('other', 'ផ្សេងៗ', Icons.transgender_rounded),
  ];

  Widget _genderChip(BuildContext context, (String, String, IconData) g) {
    final sel = _gender == g.$1;
    return GestureDetector(
      onTap: () => setState(() => _gender = g.$1),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 11),
        decoration: BoxDecoration(
          color: sel
              ? C.accent.withValues(alpha: 0.14)
              : (context.isDark
                  ? Colors.white.withValues(alpha: 0.04)
                  : const Color(0xFFF1F4F8)),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: sel ? C.accent : context.border,
              width: sel ? 1.4 : 1.2),
        ),
        child: Column(children: [
          Icon(g.$3, size: 19, color: sel ? C.accent : context.muted),
          const SizedBox(height: 4),
          Text(g.$2,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: sel ? FontWeight.w700 : FontWeight.w500,
                  color: sel ? C.accent : context.muted)),
        ]),
      ),
    );
  }

  Widget _locationStep(BuildContext context) {
    if (_regions == null) {
      return const Padding(
          padding: EdgeInsets.only(top: 80),
          child: Center(child: CircularProgressIndicator(color: C.accent)));
    }
    final ready = _province != null &&
        _district != null &&
        _commune != null &&
        _village != null;

    Widget selector(int index, String label, String hint, String? value,
        VoidCallback onTap) {
      final filled = value != null;
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 6),
          child: Row(children: [
            Text(label,
                style: TextStyle(
                    color: context.muted,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2)),
            if (filled) ...[
              const SizedBox(width: 6),
              const Icon(Icons.check_circle_rounded,
                  size: 13, color: C.accentGreen),
            ],
          ]),
        ),
        GestureDetector(
          onTap: onTap,
          child: Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            decoration: BoxDecoration(
              color: filled
                  ? C.accent.withValues(alpha: 0.07)
                  : (context.isDark
                      ? Colors.black.withValues(alpha: 0.18)
                      : context.bg),
              borderRadius: BorderRadius.circular(13),
              border: Border.all(
                  color: filled
                      ? C.accent.withValues(alpha: 0.55)
                      : context.border,
                  width: filled ? 1.4 : 1.2),
            ),
            child: Row(children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: filled ? C.accent : C.accent.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: filled
                      ? const Icon(Icons.check_rounded,
                          size: 15, color: Colors.white)
                      : Text('$index',
                          style: const TextStyle(
                              color: C.accent,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(value ?? hint,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: filled ? context.ink : context.muted,
                        fontSize: 13.5,
                        fontWeight:
                            filled ? FontWeight.w700 : FontWeight.w400)),
              ),
              Icon(Icons.keyboard_arrow_down_rounded,
                  size: 20, color: context.muted),
            ]),
          ),
        ),
      ]);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      NeuBox(
        padding: const EdgeInsets.all(16),
        radius: 18,
        child: Column(children: [
          selector(1, 'ខេត្ត / ក្រុង', 'ជ្រើសរើសខេត្ត ឬក្រុង', _province,
              () async {
            final v = await _pickOption(context, 'ខេត្ត / ក្រុង',
                _regions!.provinces, selected: _province);
            if (v != null && v != _province) {
              setState(() {
                _province = v;
                _district = null;
                _commune = null;
                _village = null;
              });
            }
          }),
          const SizedBox(height: 14),
          selector(2, 'ស្រុក / ខណ្ឌ', 'ជ្រើសរើសស្រុក ឬខណ្ឌ', _district,
              () async {
            if (_province == null) {
              toast(context, 'សូមជ្រើសរើសខេត្តជាមុន', error: true);
              return;
            }
            final v = await _pickOption(context, 'ស្រុក / ខណ្ឌ',
                _districts, selected: _district);
            if (v != null && v != _district) {
              setState(() {
                _district = v;
                _commune = null;
                _village = null;
              });
            }
          }),
          const SizedBox(height: 14),
          selector(3, 'ឃុំ / សង្កាត់', 'ជ្រើសរើសឃុំ ឬសង្កាត់', _commune,
              () async {
            if (_district == null) {
              toast(context, 'សូមជ្រើសរើសស្រុកជាមុន', error: true);
              return;
            }
            final v = await _pickOption(context, 'ឃុំ / សង្កាត់',
                _communes, selected: _commune);
            if (v != null && v != _commune) {
              setState(() {
                _commune = v;
                _village = null;
              });
            }
          }),
          const SizedBox(height: 14),
          selector(4, 'ភូមិ', 'ជ្រើសរើសភូមិ', _village, () async {
            if (_commune == null) {
              toast(context, 'សូមជ្រើសរើសឃុំជាមុន', error: true);
              return;
            }
            if (_villages.isEmpty) {
              toast(context, 'ឃុំនេះមិនមានទិន្នន័យភូមិ', error: true);
              return;
            }
            final v = await _pickOption(context, 'ភូមិ', _villages,
                selected: _village);
            if (v != null) setState(() => _village = v);
          }),
        ]),
      ),
      const SizedBox(height: 14),
      AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: ready
              ? C.accentGreen.withValues(alpha: 0.10)
              : (context.isDark
                  ? Colors.white.withValues(alpha: 0.04)
                  : const Color(0xFFF1F4F8)),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: ready
                  ? C.accentGreen.withValues(alpha: 0.35)
                  : context.border),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(ready ? Icons.where_to_vote_rounded : Icons.map_outlined,
              size: 17, color: ready ? C.accentGreen : context.muted),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(ready ? 'អាសយដ្ឋានរបស់អ្នក' : 'អាសយដ្ឋាន',
                      style: TextStyle(
                          color: context.muted,
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700)),
                  const SizedBox(height: 3),
                  Text(
                      ready
                          ? _address
                          : 'ជ្រើសរើស ខេត្ត · ស្រុក · ឃុំ · ភូមិ ដើម្បីបន្ត',
                      style: TextStyle(
                          color: ready ? context.ink : context.muted,
                          fontSize: 12.5,
                          fontWeight:
                              ready ? FontWeight.w700 : FontWeight.w400,
                          height: 1.4)),
                ]),
          ),
        ]),
      ),
      const SizedBox(height: 12),
      _note(context, Icons.verified_user_outlined,
          'ទីតាំងនេះត្រូវបានភ្ជាប់ទៅឯកសារ KYC របស់អ្នក នៅពេលអ្នកស្នើកម្ចី។'),
    ]);
  }

  Widget _pinStep(BuildContext context) {
    Widget review(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(children: [
            Icon(icon, size: 15, color: context.muted),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text.isEmpty ? '—' : text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: context.ink,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600)),
            ),
          ]),
        );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      NeuBox(
        padding: const EdgeInsets.all(16),
        radius: 18,
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          _field(context,
              controller: _pin,
              label: widget.editMode ? 'PIN ថ្មី (ជម្រើស)' : 'PIN ប្រតិបត្តិការ',
              icon: Icons.lock_outline_rounded,
              hint: widget.editMode ? 'ទុកទទេ បើមិនចង់ប្តូរ' : null,
              obscure: _ob,
              maxLength: 64,
              onChanged: (_) => setState(() {}),
              suffix: GestureDetector(
                onTap: () => setState(() => _ob = !_ob),
                child: Icon(
                    _ob
                        ? Icons.visibility_off_outlined
                        : Icons.visibility_outlined,
                    size: 19,
                    color: context.muted),
              )),
        ]),
      ),
      if (widget.editMode) ...[
        const SizedBox(height: 12),
        _note(context, Icons.shield_outlined,
            'បើអ្នកបញ្ចូល PIN ថ្មី វានឹងប្រើសម្រាប់ចូល និងអនុម័តប្រតិបត្តិការបន្ទាប់។'),
      ],
      const SizedBox(height: 14),
      NeuBox(
        padding: const EdgeInsets.all(14),
        radius: 16,
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('ពិនិត្យម្ដងទៀត',
              style: TextStyle(
                  color: context.muted,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          review(Icons.person_outline_rounded, _name.text.trim()),
          review(Icons.phone_outlined, _phone.text.trim()),
          review(Icons.place_outlined, _address),
        ]),
      ),
    ]);
  }
}

// ============================================================================
//  LOCK
// ============================================================================
class LockScreen extends StatelessWidget {
  const LockScreen({super.key});

  Future<void> _onPin(BuildContext ctx, String pin) async {
    try {
      await bank.login(bank.userEmail, pin);
      if (!ctx.mounted) return;
      Navigator.of(ctx).pushReplacement(PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (_, __, ___) => const MainShell(),
        transitionsBuilder: (_, a, __, c) => FadeTransition(opacity: a, child: c),
      ));
    } on ApiException catch (e) {
      if (ctx.mounted) {
        toast(ctx, e.message == 'Wrong PIN' ? 'PIN មិនត្រឹមត្រូវ' : e.message,
            error: true);
      }
    } catch (_) {
      if (ctx.mounted) toast(ctx, 'Cannot reach server', error: true);
    }
  }

  Future<void> _onBio(BuildContext ctx) async {
    final avail = await BiometricService.isAvailable();
    if (!avail) {
      final ok = await bank.biometricLogin();
      if (!ctx.mounted) return;
      if (ok) {
        Navigator.of(ctx).pushReplacement(PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 450),
          pageBuilder: (_, __, ___) => const MainShell(),
          transitionsBuilder: (_, a, __, c) =>
              FadeTransition(opacity: a, child: c),
        ));
      } else {
        toast(ctx, 'សូមបញ្ចូល PIN', error: true);
      }
      return;
    }
    final auth = await BiometricService.authenticate();
    if (!ctx.mounted || !auth) return;
    final ok = await bank.biometricLogin();
    if (!ctx.mounted) return;
    if (ok) {
      Navigator.of(ctx).pushReplacement(PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (_, __, ___) => const MainShell(),
        transitionsBuilder: (_, a, __, c) => FadeTransition(opacity: a, child: c),
      ));
    } else {
      toast(ctx, 'សូមបញ្ចូល PIN ម្តង', error: true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              const UserAvatar(radius: 42),
              const SizedBox(height: 20),
              Text('សួស្តី, ${bank.userName.isEmpty ? bank.userEmail : bank.userName}',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: context.ink, fontSize: 18,
                      fontWeight: FontWeight.w700)),
              Text('បញ្ចូល PIN ដើម្បីចូលប្រើ',
                  style: TextStyle(color: context.muted, fontSize: 12.5)),
              const SizedBox(height: 30),
              PinPad(showBio: bank.biometric,
                  onSuccess: (pin) => _onPin(context, pin),
                  onBioSuccess: () => _onBio(context)),
            ]),
          ),
        ),
      );
}

// ============================================================================
//  MAIN SHELL — ABA Flat Nav  (⚡ Lazy tabs: បង្កើតតែ Tab ដែលបានបើក)
// ============================================================================
class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  final Set<int> _built = {0};

  static const List<Widget> _pages = [
    HomeScreen(),
    BankSelectionScreen(),
    AnalyticsScreen(),
    TrackingScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: tabIndex,
      builder: (_, i, __) {
        _built.add(i);
        // back/swipe from any tab first returns home, a second back exits
        return PopScope(
          canPop: i == 0,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) tabIndex.value = 0;
          },
          child: Scaffold(
            body: Stack(
              children: [
                IndexedStack(
                  index: i,
                  children: [
                    for (int k = 0; k < _pages.length; k++)
                      bank.guest && k > 0
                          ? const _GuestLockPage()
                          : (_built.contains(k)
                              ? _pages[k]
                              : const SizedBox.shrink()),
                  ],
                ),
                // គ្រាន់តែជា listener — ផ្ទាំង Control U បើកជា route ពេញអេក្រង់
                const _ControlUOverlay(),
              ],
            ),
            bottomNavigationBar: _AuraNav(
              current: i,
              onTap: (v) async {
                if (v != 0 && !await ensureSignedIn(context)) return;
                tabIndex.value = v;
              },
              onScan: () => guardedTap(context,
                  () => push(context, const QrScreen(startScan: true))),
            ),
          ),
        );
      },
    );
  }
}

class _AuraNav extends StatelessWidget {
  final int current;
  final ValueChanged<int> onTap;
  final VoidCallback onScan;
  const _AuraNav({
    required this.current,
    required this.onTap,
    required this.onScan,
  });

  static const _items = [
    _Nav(Icons.home_outlined, Icons.home_rounded, 'ដើម'),
    _Nav(Icons.swap_horiz_rounded, Icons.swap_horiz_rounded, 'ផ្ទេរ'),
    _Nav(Icons.insights_outlined, Icons.insights, 'ស្ថិតិ'),
    _Nav(Icons.track_changes_outlined, Icons.track_changes_rounded, 'តាមដាន'),
  ];

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final inset = MediaQuery.of(context).padding.bottom;
    const hump = 10.0, barH = 74.0;
    return SizedBox(
      height: hump + barH + inset,
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _NavAuraPainter(
                dark: dark,
                hump: hump,
                bg: context.bg,
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: inset,
            height: barH,
            child: Row(
              children: [
                _tab(context, 0),
                _tab(context, 1),
                const SizedBox(width: 78),
                _tab(context, 2),
                _tab(context, 3),
              ],
            ),
          ),
          Positioned(
            top: 2,
            left: 0,
            right: 0,
            child: Center(child: _scanButton(context)),
          ),
        ],
      ),
    );
  }

  Widget _tab(BuildContext context, int i) {
    final it = _items[i];
    final sel = i == current;
    final col = sel
        ? (context.isDark ? Colors.white : C.bgDark)
        : context.muted;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onTap(i),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(sel ? it.active : it.icon, color: col, size: 24),
            const SizedBox(height: 3),
            Text(it.label,
                style: TextStyle(
                    color: col,
                    fontSize: 10.5,
                    fontWeight: sel ? FontWeight.w700 : FontWeight.w500)),
            const SizedBox(height: 2),
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: sel ? 18 : 0,
              height: 2.5,
              decoration: BoxDecoration(
                  color: C.abaRed, borderRadius: BorderRadius.circular(2)),
            ),
          ],
        ),
      ),
    );
  }

  // ប៊ូតុង KHQR ស្កេន — ខ្ពស់ជាង tab ដទៃតែបន្តិច
  Widget _scanButton(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onScan,
            child: Container(
              width: 52,
              height: 52,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  colors: [Color(0xFFFF7A7A), C.abaRed, Color(0xFFB12F2F)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                border: Border.all(color: Colors.white, width: 2.4),
                boxShadow: [
                  BoxShadow(
                      color: C.abaRed.withValues(alpha: 0.35),
                      blurRadius: 16,
                      offset: const Offset(0, 4)),
                ],
              ),
              child: const _ScanGlyph(),
            ),
          ),
          const SizedBox(height: 3),
          Text('KHQR',
              style: TextStyle(
                  color: context.isDark ? Colors.white : C.bgDark,
                  fontSize: 9.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: .4)),
        ],
      );
}

/// រូបស្កេនគូរដោយ vector (static — គ្មាន animation ដើម្បីសន្សំថាមពល)
class _ScanGlyph extends StatelessWidget {
  const _ScanGlyph();
  @override
  Widget build(BuildContext context) =>
      const CustomPaint(painter: _ScanGlyphPainter());
}

class _ScanGlyphPainter extends CustomPainter {
  const _ScanGlyphPainter();

  @override
  void paint(Canvas canvas, Size s) {
    final inset = 1.5;
    final w = s.width, h = s.height;
    final corner = w * 0.30;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = Colors.white;

    // ស៊ុមជ្រុងទាំង ៤
    for (final left in [true, false]) {
      final x = left ? inset : w - inset;
      final sx = left ? 1.0 : -1.0;
      canvas.drawPath(
          Path()
            ..moveTo(x + sx * corner, inset)
            ..lineTo(x, inset)
            ..lineTo(x, inset + corner),
          stroke);
      canvas.drawPath(
          Path()
            ..moveTo(x + sx * corner, h - inset)
            ..lineTo(x, h - inset)
            ..lineTo(x, h - inset - corner),
          stroke);
    }

    // ចំណុច QR តូចៗនៅចំកណ្តាល
    final dot = Paint()..color = Colors.white.withValues(alpha: .85);
    final d = w * 0.10;
    for (final o in [
      const Offset(-.14, -.14), const Offset(.14, -.14),
      const Offset(-.14, .14), const Offset(.14, .14),
    ]) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromCenter(
                  center: Offset(w / 2 + o.dx * w, h / 2 + o.dy * h),
                  width: d,
                  height: d),
              Radius.circular(d * .3)),
          dot);
    }

    // បន្ទាត់ស្កេន (static) + ពន្លឺ soft glow
    final y = inset + corner * 0.55;
    final glow = Paint()
      ..shader = LinearGradient(
        colors: [
          Colors.white.withValues(alpha: 0),
          Colors.white.withValues(alpha: .85),
          Colors.white.withValues(alpha: 0),
        ],
      ).createShader(Rect.fromLTWH(inset, y - 4, w - 2 * inset, 8))
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3);
    canvas.drawLine(Offset(inset, y), Offset(w - inset, y), glow);
    canvas.drawLine(
        Offset(inset, y),
        Offset(w - inset, y),
        Paint()
          ..strokeWidth = 1.5
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: .9));
  }

  @override
  bool shouldRepaint(_ScanGlyphPainter old) => false;
}

/// Background បារ — mesh ស្តើងៗ (grid + dot matrix + រលកស្រាល + grain)
/// និងពន្លឺ neon តែមួយកន្លែងនៅក្រោយ KHQR
class _NavAuraPainter extends CustomPainter {
  _NavAuraPainter({
    required this.dark,
    required this.hump,
    required this.bg,
  });
  final bool dark;
  final double hump;
  final Color bg;

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final cx = w / 2;
    final bw = math.min(56.0, w * 0.18);
    final rect = Offset.zero & s;

    // ០) ផ្ទៃខាងលើទួល = ពណ៌ background ធម្មតា
    canvas.drawRect(rect, Paint()..color = bg);

    // ១) រាងបារ (ទួលតូចកណ្ដាល)
    final shape = Path()
      ..moveTo(0, hump)
      ..lineTo(cx - bw, hump)
      ..cubicTo(cx - bw * .46, hump, cx - bw * .44, 0, cx, 0)
      ..cubicTo(cx + bw * .44, 0, cx + bw * .46, hump, cx + bw, hump)
      ..lineTo(w, hump)
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(
        shape,
        Paint()
          ..color = dark ? const Color(0xFF022B45) : const Color(0xFFFFFFFF));

    canvas.save();
    canvas.clipPath(shape);

    final tint = dark ? Colors.white : const Color(0xFF1D6FA5);

    // ២) ពន្លឺ neon តែមួយកន្លែង — ក្រោយប៊ូតុង KHQR
    canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(
            colors: [
              (dark ? const Color(0xFF6BE3FF) : const Color(0xFF9BD8FF))
                  .withValues(alpha: dark ? .16 : .38),
              (dark ? const Color(0xFF2A8BC9) : const Color(0xFFCFEFFF))
                  .withValues(alpha: dark ? .08 : .14),
              Colors.transparent,
            ],
            stops: const [0.0, .42, 1.0],
          ).createShader(
              Rect.fromCircle(center: Offset(cx, hump * .6 + 4),
                  radius: w * 0.30)));

    // ៣) grid ស្តើងៗ (មិនច្បាស់ — គ្រាន់តែឃើញស្រអាប់)
    final grid = Paint()
      ..strokeWidth = .5
      ..color = tint.withValues(alpha: dark ? .022 : .030);
    const step = 16.0;
    for (double y = hump + step; y < h; y += step) {
      canvas.drawLine(Offset(0, y), Offset(w, y), grid);
    }
    for (double x = step; x < w; x += step) {
      canvas.drawLine(Offset(x, hump), Offset(x, h), grid);
    }

    // ៤) dot matrix ឆ្លាស់ជួរ (isometric feel)
    final dot = Paint()..color = tint.withValues(alpha: dark ? .055 : .060);
    int row = 0;
    for (double y = hump + step / 2; y < h; y += step, row++) {
      final off = row.isEven ? 0.0 : -step / 2;
      for (double x = off; x < w; x += step) {
        canvas.drawCircle(Offset(x + step / 2, y), .55, dot);
      }
    }

    // ៥) រលកស្រាល ២ ខ្សែ
    final wave = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .7
      ..color = tint.withValues(alpha: dark ? .045 : .050);
    for (int k = 0; k < 2; k++) {
      final baseY = hump + (h - hump) * (0.44 + k * .24);
      final p = Path();
      for (double x = 0; x <= w; x += 6) {
        final y = baseY + math.sin((x / w) * math.pi * 2 + k * 1.6) * 4.5;
        if (x == 0) {
          p.moveTo(x, y);
        } else {
          p.lineTo(x, y);
        }
      }
      canvas.drawPath(p, wave);
    }

    // ៦) grain ល្អិតៗ — បំបាត់ color banding
    final rnd = math.Random(11);
    final grain = Paint()
      ..color = (dark ? Colors.white : const Color(0xFF0F2A3D))
          .withValues(alpha: dark ? .028 : .030);
    for (int i = 0; i < 220; i++) {
      canvas.drawCircle(
          Offset(rnd.nextDouble() * w, hump + rnd.nextDouble() * (h - hump)),
          .3 + rnd.nextDouble() * .35,
          grain);
    }

    canvas.restore();

    // ៧) ខ្សែស្តើងតាមរាងបារ
    canvas.drawPath(
        shape,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .8
          ..color = dark ? C.line : const Color(0xFFE1E7ED));
  }

  @override
  bool shouldRepaint(_NavAuraPainter old) =>
      old.dark != dark || old.hump != hump || old.bg != bg;
}

class _Nav {
  final IconData icon, active;
  final String label;
  const _Nav(this.icon, this.active, this.label);
}

// ============================================================================
//  GUEST LOCK — ភ្ញៀវមិនទាន់ចូល ឃើញតែ Home; tab ផ្សេងត្រូវចូលមុន
// ============================================================================
class _GuestLockPage extends StatelessWidget {
  const _GuestLockPage();

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Container(
                  width: 84, height: 84,
                  decoration: BoxDecoration(
                    gradient: AuraGrad.brand,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                          color: C.accent.withValues(alpha: 0.28),
                          blurRadius: 28, offset: const Offset(0, 12)),
                    ],
                  ),
                  child: const Icon(Icons.lock_outline_rounded,
                      color: Colors.white, size: 36),
                ),
                const SizedBox(height: 22),
                Text('ត្រូវចូលគណនីជាមុន',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: context.ink, fontSize: 22,
                        fontWeight: FontWeight.w800, letterSpacing: -0.3)),
                const SizedBox(height: 8),
                Text('ចូលដោយ Google ដើម្បីប្រើមុខងារនេះ',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: context.muted, fontSize: 13.5,
                        height: 1.5)),
                const SizedBox(height: 26),
                GooglePillButton(
                    label: 'បន្តជាមួយ Google',
                    onPressed: () => guardedTap(context, () {})),
                const SizedBox(height: 10),
                TextButton(
                    onPressed: () => tabIndex.value = 0,
                    child: const Text('ត្រឡប់ទៅដើម',
                        style: TextStyle(color: C.accent,
                            fontWeight: FontWeight.w700, fontSize: 13))),
              ]),
            ),
          ),
        ),
      );
}

// ============================================================================
//  CONTROL U — Banner + ផ្ទាំងសារពីធនាគារ
// ============================================================================
/// តាមដាន Control U — បើកផ្ទាំង Takeover ពេញអេក្រង់ពីលើគ្រប់ route
class _ControlUOverlay extends StatefulWidget {
  const _ControlUOverlay();

  @override
  State<_ControlUOverlay> createState() => _ControlUOverlayState();
}

class _ControlUOverlayState extends State<_ControlUOverlay> {
  bool _routeOpen = false;

  @override
  void initState() {
    super.initState();
    bank.addListener(_sync);
    _sync();
  }

  @override
  void dispose() {
    bank.removeListener(_sync);
    super.dispose();
  }

  void _sync() {
    if (_routeOpen || bank.controlCards.isEmpty) return;
    final cards = List<ControlCard>.from(bank.controlCards);
    _routeOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        _routeOpen = false;
        return;
      }
      Navigator.of(context)
          .push(PageRouteBuilder(
            opaque: true,
            transitionDuration: const Duration(milliseconds: 260),
            reverseTransitionDuration: const Duration(milliseconds: 220),
            pageBuilder: (_, __, ___) => _ControlTakeover(
              card: cards.first,
              more: cards.length - 1,
            ),
            transitionsBuilder: (_, a, __, child) =>
                FadeTransition(opacity: a, child: child),
          ))
          .then((_) {
        _routeOpen = false;
        if (mounted) _sync();
      });
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// ការបង្ហាញពេញអេក្រង់៖ skeleton រស់រវើក ~១វិនាទី → magic reveal → Banner
class _ControlTakeover extends StatefulWidget {
  final ControlCard card;
  final int more;
  const _ControlTakeover({required this.card, required this.more});

  @override
  State<_ControlTakeover> createState() => _ControlTakeoverState();
}

class _ControlTakeoverState extends State<_ControlTakeover>
    with TickerProviderStateMixin {
  late final AnimationController _master = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1750));
  late final AnimationController _shimmer = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1300))
    ..repeat();
  late final AnimationController _aurora = AnimationController(
      vsync: this, duration: const Duration(seconds: 7))
    ..repeat(reverse: true);

  late final Animation<double> _entryFade = CurvedAnimation(
      parent: _master, curve: const Interval(0, .16, curve: Curves.easeOut));
  late final Animation<double> _entry = CurvedAnimation(
      parent: _master, curve: const Interval(0, .28, curve: Curves.easeOutBack));
  late final Animation<double> _sweep = CurvedAnimation(
      parent: _master,
      curve: const Interval(.02, .38, curve: Curves.easeInOutCubic));
  late final Animation<double> _skeletonOut = CurvedAnimation(
      parent: _master, curve: const Interval(.56, .72, curve: Curves.easeInCubic));
  late final Animation<double> _reveal = CurvedAnimation(
      parent: _master,
      curve: const Interval(.60, .97, curve: Curves.easeOutCubic));
  bool _seenSent = false;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _master
      ..addListener(_markSeen)
      ..forward();
  }

  void _markSeen() {
    if (_seenSent || _master.value < .62) return;
    _seenSent = true;
    HapticFeedback.mediumImpact();
    bank.markControlSeen(widget.card);
  }

  @override
  void dispose() {
    _master.dispose();
    _shimmer.dispose();
    _aurora.dispose();
    super.dispose();
  }

  void _end() {
    if (_closing) return;
    _closing = true;
    Navigator.of(context).pop();
  }

  void _close() {
    bank.dismissControl(widget.card);
    _end();
  }

  void _runCta() {
    if (_closing) return;
    _closing = true;
    final c = widget.card;
    _openControlTarget(context, c);
    bank.actOnControl(c);
  }

  void _ok() {
    bank.actOnControl(widget.card);
    _end();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.card;
    final tint = c.tint;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Material(
          color: const Color(0xFF030B14),
          child: Stack(
            children: [
              Positioned.fill(child: _auroraBackdrop(tint)),
              Positioned.fill(
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          tint.withOpacity(.30),
                          Colors.transparent,
                          const Color(0xFF02080F),
                        ],
                        stops: const [0, .48, 1],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fill(child: _sweepFlare()),
              SafeArea(
                child: AnimatedBuilder(
                  animation: Listenable.merge([_entryFade, _entry]),
                  builder: (context, child) => Opacity(
                    opacity: _entryFade.value.clamp(0.0, 1.0),
                    child: Transform.translate(
                      offset: Offset(0, (1 - _entry.value) * 64),
                      child: Transform.scale(
                        scale: .93 + .07 * _entry.value,
                        child: child,
                      ),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    child: Column(
                      children: [
                        _header(c, tint),
                        const SizedBox(height: 6),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (ctx, cons) {
                              final landscape = cons.maxWidth > cons.maxHeight;
                              return _body(c, landscape);
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(ControlCard c, bool landscape) {
    return AnimatedBuilder(
      animation: Listenable.merge([_skeletonOut, _reveal]),
      builder: (context, _) {
        final so = _skeletonOut.value;
        final rv = _reveal.value;
        return Stack(
          fit: StackFit.expand,
          children: [
            if (so < 1)
              IgnorePointer(
                child: Opacity(
                  opacity: 1 - so,
                  child: Transform.translate(
                    offset: Offset(0, -30 * so),
                    child: Transform.scale(
                      scale: 1 + .05 * so,
                      child: _ControlSkeleton(
                          landscape: landscape, shimmer: _shimmer),
                    ),
                  ),
                ),
              ),
            if (rv > 0)
              IgnorePointer(
                ignoring: rv < .6,
                child: Opacity(
                  opacity: rv,
                  child: Transform.translate(
                    offset: Offset(0, (1 - rv) * 30),
                    child: _ControlContent(
                      card: c,
                      more: widget.more,
                      landscape: landscape,
                      onCta: _runCta,
                      onOk: _ok,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _header(ControlCard c, Color tint) {
    return Row(
      children: [
        Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [tint.withOpacity(.95), const Color(0xFF0B3E6B)],
            ),
            border: Border.all(color: Colors.white.withOpacity(.25)),
            boxShadow: [
              BoxShadow(color: tint.withOpacity(.5), blurRadius: 14),
            ],
          ),
          child: const Text('A',
              style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 16)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('AURA BANK',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 2)),
              Text(c.isNew ? 'សារថ្មីពីធនាគារ' : 'សារពីធនាគារ',
                  style: TextStyle(
                      color: Colors.white.withOpacity(.66), fontSize: 11)),
            ],
          ),
        ),
        IconButton(
          onPressed: _close,
          icon: Icon(Icons.close_rounded,
              color: Colors.white.withOpacity(.8), size: 22),
          tooltip: 'បិទ',
        ),
      ],
    );
  }

  Widget _auroraBackdrop(Color tint) {
    return AnimatedBuilder(
      animation: _aurora,
      builder: (context, _) {
        final t = _aurora.value;
        return Stack(
          children: [
            _blob(tint.withOpacity(.55), 400,
                top: -160 + 50 * t, left: -130 + 40 * t),
            _blob(const Color(0xFF1D5FD6).withOpacity(.40), 440,
                bottom: -180 - 40 * t, right: -150 + 30 * t),
            _blob(Colors.white.withOpacity(.07), 260,
                top: 240 - 70 * t, right: -90 + 50 * t),
          ],
        );
      },
    );
  }

  Widget _blob(Color color, double size,
      {double? top, double? left, double? right, double? bottom}) {
    return Positioned(
      top: top,
      left: left,
      right: right,
      bottom: bottom,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, color.withOpacity(0)]),
        ),
      ),
    );
  }

  Widget _sweepFlare() {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _sweep,
        builder: (context, _) {
          final v = _sweep.value;
          if (v >= 1) return const SizedBox.shrink();
          return FractionallySizedBox(
            widthFactor: .22,
            alignment: Alignment(-3.2 + 6.4 * v, 0),
            child: Transform.rotate(
              angle: .30,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.white.withOpacity(0),
                      Colors.white.withOpacity(.16),
                      Colors.white.withOpacity(0),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ControlSkeleton extends StatelessWidget {
  final bool landscape;
  final Animation<double> shimmer;
  const _ControlSkeleton({required this.landscape, required this.shimmer});

  Widget _bar(double h, {double wf = 1, double r = 8}) => FractionallySizedBox(
        widthFactor: wf,
        alignment: Alignment.centerLeft,
        child: Container(
          height: h,
          decoration: BoxDecoration(
              color: Colors.white, borderRadius: BorderRadius.circular(r)),
        ),
      );

  Widget _tile(double size, double r) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(r)),
      );

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: shimmer,
      builder: (context, child) {
        final dx = -1.9 + 3.8 * shimmer.value;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (r) => LinearGradient(
            begin: Alignment(dx - .55, .9),
            end: Alignment(dx + .55, -.9),
            colors: const [
              Color(0x2EFFFFFF),
              Color(0xB3FFFFFF),
              Color(0x2EFFFFFF),
            ],
          ).createShader(r),
          child: child,
        );
      },
      child: landscape ? _landscape() : _portrait(),
    );
  }

  Widget _portrait() => SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.only(top: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _tile(88, 28),
            const SizedBox(height: 22),
            _bar(20, wf: .28, r: 10),
            const SizedBox(height: 18),
            _bar(30, wf: .94, r: 9),
            const SizedBox(height: 10),
            _bar(30, wf: .72, r: 9),
            const SizedBox(height: 22),
            _bar(13),
            const SizedBox(height: 9),
            _bar(13, wf: .96),
            const SizedBox(height: 9),
            _bar(13, wf: .64),
            const SizedBox(height: 30),
            _bar(54, r: 18),
            const SizedBox(height: 10),
            _bar(54, r: 18),
          ],
        ),
      );

  Widget _landscape() => Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _tile(76, 24),
              const SizedBox(width: 22),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _bar(20, wf: .30, r: 10),
                    const SizedBox(height: 16),
                    _bar(28, wf: .90, r: 9),
                    const SizedBox(height: 9),
                    _bar(28, wf: .62, r: 9),
                    const SizedBox(height: 18),
                    _bar(13),
                    const SizedBox(height: 8),
                    _bar(13, wf: .78),
                  ],
                ),
              ),
            ],
          ),
          const Spacer(),
          Row(
            children: [
              Expanded(child: _bar(52, r: 16)),
              const SizedBox(width: 12),
              Expanded(child: _bar(52, r: 16)),
            ],
          ),
        ],
      );
}

class _ControlContent extends StatelessWidget {
  final ControlCard card;
  final int more;
  final bool landscape;
  final VoidCallback onCta, onOk;
  const _ControlContent({
    required this.card,
    required this.more,
    required this.landscape,
    required this.onCta,
    required this.onOk,
  });

  Widget _pill(String text, Color tint, {required bool solid}) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: solid ? Colors.white : Colors.white.withOpacity(.16),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
              color: solid ? Colors.transparent : Colors.white.withOpacity(.28)),
        ),
        child: Text(text,
            style: TextStyle(
                color: solid ? tint : Colors.white,
                fontSize: 11,
                fontWeight: FontWeight.w800)),
      );

  Widget _image(String url, {BorderRadius? radius}) => ClipRRect(
        borderRadius: radius ?? BorderRadius.circular(26),
        child: Image.network(
          url,
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          loadingBuilder: (ctx, child, prog) => prog == null
              ? child
              : Container(
                  color: Colors.white.withOpacity(.08),
                  alignment: Alignment.center,
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                        strokeWidth: 2.2,
                        color: Colors.white.withOpacity(.75)),
                  ),
                ),
          errorBuilder: (_, __, ___) => Container(
              color: Colors.white.withOpacity(.08),
              alignment: Alignment.center,
              child: Icon(Icons.broken_image_outlined,
                  color: Colors.white.withOpacity(.6), size: 34)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = card;
    final tint = c.tint;
    final cover = c.hasImage && c.resolvedLayout == 'cover';
    final heroImg = c.hasImage && c.resolvedLayout == 'hero';

    final hero = Container(
      width: landscape ? 76 : 88,
      height: landscape ? 76 : 88,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Colors.white.withOpacity(.26), Colors.white.withOpacity(.10)],
        ),
        borderRadius: BorderRadius.circular(landscape ? 24 : 28),
        border: Border.all(color: Colors.white.withOpacity(.34), width: 1.4),
        boxShadow: [
          BoxShadow(
              color: tint.withOpacity(.75), blurRadius: 36, spreadRadius: 2),
          BoxShadow(color: Colors.white.withOpacity(.14), blurRadius: 14),
        ],
      ),
      child: Text(c.icon, style: TextStyle(fontSize: landscape ? 34 : 40)),
    );

    final pills = Wrap(
      spacing: 8,
      runSpacing: 6,
      children: [
        _pill(c.kindLabel, tint, solid: false),
        if (c.isNew) _pill('ថ្មី', tint, solid: true),
        if (more > 0) _pill('+$more សារ', tint, solid: false),
      ],
    );

    final lines = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        pills,
        const SizedBox(height: 14),
        Text(c.title,
            style: TextStyle(
                color: Colors.white,
                fontSize: landscape ? 23 : 27,
                fontWeight: FontWeight.w800,
                height: 1.22)),
        if (c.body.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(c.body,
              style: TextStyle(
                  color: Colors.white.withOpacity(.87),
                  fontSize: landscape ? 13.5 : 15,
                  height: 1.65)),
        ],
      ],
    );

    final overlayLines = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        pills,
        const SizedBox(height: 12),
        Text(c.title,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
                color: Colors.white,
                fontSize: landscape ? 25 : 28,
                fontWeight: FontWeight.w900,
                height: 1.18,
                shadows: [
                  Shadow(color: Colors.black.withOpacity(.5), blurRadius: 14)
                ])),
        if (c.body.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(c.body,
              maxLines: landscape ? 2 : 5,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: Colors.white.withOpacity(.93),
                  fontSize: landscape ? 13 : 14.5,
                  height: 1.55,
                  shadows: [
                    Shadow(
                        color: Colors.black.withOpacity(.45), blurRadius: 12)
                  ])),
        ],
      ],
    );

    final cta = SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: onCta,
        style: FilledButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: tint,
          padding: const EdgeInsets.symmetric(vertical: 16),
          elevation: 0,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16)),
        ),
        child: Text(
          (c.ctaLabel?.isNotEmpty ?? false) ? c.ctaLabel! : 'មើលបន្ថែម',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
      ),
    );
    final ok = SizedBox(
      width: double.infinity,
      child: OutlinedButton(
        onPressed: onOk,
        style: OutlinedButton.styleFrom(
          side: BorderSide(color: Colors.white.withOpacity(.35)),
          padding: const EdgeInsets.symmetric(vertical: 15),
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16)),
        ),
        child: Text('យល់ហើយ',
            style: TextStyle(
                color: Colors.white.withOpacity(.9),
                fontSize: 14,
                fontWeight: FontWeight.w700)),
      ),
    );

    final actions = landscape
        ? Row(
            children: [
              if (c.hasCta) Expanded(child: cta),
              if (c.hasCta) const SizedBox(width: 12),
              Expanded(child: ok),
            ],
          )
        : Column(
            children: [
              if (c.hasCta) cta,
              if (c.hasCta) const SizedBox(height: 10),
              ok,
            ],
          );

    // ── រចនាបទ Cover: រូបពេញផ្ទាំង + អត្ថបទលើរូប (ដូច story) ──
    if (cover && !landscape) {
      final coverVisual = ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          fit: StackFit.expand,
          children: [
            _image(c.imageUrl!),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.black.withOpacity(.10),
                    Colors.black.withOpacity(.18),
                    Colors.black.withOpacity(.88),
                  ],
                  stops: const [0, .42, 1],
                ),
              ),
            ),
            Positioned(
                left: 18, right: 18, bottom: 18, child: overlayLines),
          ],
        ),
      );
      return Column(
        children: [
          Expanded(
              child: Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: coverVisual)),
          const SizedBox(height: 14),
          actions,
        ],
      );
    }

    // ── រចនាបទ Hero / Cover (landscape): រូបធំ + អត្ថបទខាងស្ដាំ ──
    if (heroImg || (cover && landscape)) {
      final fullImage = _image(c.imageUrl!);
      return Column(
        children: [
          Expanded(
            child: landscape
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                          flex: 5,
                          child: Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: fullImage)),
                      const SizedBox(width: 20),
                      Expanded(
                        flex: 6,
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.only(top: 22),
                          child: lines,
                        ),
                      ),
                    ],
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.only(top: 10, bottom: 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Stack(children: [
                          AspectRatio(
                              aspectRatio: 16 / 9,
                              child: _image(c.imageUrl!,
                                  radius: BorderRadius.circular(24))),
                          Positioned(
                            left: 14,
                            top: 14,
                            child: Container(
                              width: 44,
                              height: 44,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: Colors.black.withOpacity(.35),
                                border: Border.all(
                                    color: Colors.white.withOpacity(.35)),
                                boxShadow: [
                                  BoxShadow(
                                      color: tint.withOpacity(.5),
                                      blurRadius: 18)
                                ],
                              ),
                              child: Text(c.icon,
                                  style: const TextStyle(fontSize: 21)),
                            ),
                          ),
                        ]),
                        const SizedBox(height: 18),
                        lines,
                      ],
                    ),
                  ),
          ),
          actions,
        ],
      );
    }

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.only(top: 10, bottom: 14),
            child: landscape
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      hero,
                      const SizedBox(width: 22),
                      Expanded(child: lines),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      hero,
                      const SizedBox(height: 20),
                      lines,
                    ],
                  ),
          ),
        ),
        actions,
      ],
    );
  }
}

/// បើកមុខងារតាម CTA ដែល Admin កំណត់ (feature ក្នុង app ឬ URL ខាងក្រៅ)
Future<void> _openControlTarget(BuildContext context, ControlCard c) async {
  final t = (c.ctaTarget ?? '').trim();
  if (t.isEmpty) return;
  final nav = Navigator.of(context);
  if (nav.canPop()) nav.pop(); // បិទផ្ទាំង Control U មុននឹងទៅមុខងារ
  if (t.startsWith('http://') || t.startsWith('https://')) {
    try {
      final ok = await launchUrl(Uri.parse(t),
          mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) {
        toast(context, 'មិនអាចបើកតំណភ្ជាប់', error: true);
      }
    } catch (_) {
      if (context.mounted) toast(context, 'មិនអាចបើកតំណភ្ជាប់', error: true);
    }
    return;
  }
  void goTab(int i) {
    nav.popUntil((r) => r.isFirst);
    tabIndex.value = i;
  }

  switch (t) {
    case 'feature:home':
      goTab(0);
      break;
    case 'feature:transfer':
      goTab(1);
      break;
    case 'feature:analytics':
      goTab(2);
      break;
    case 'feature:tracking':
      goTab(3);
      break;
    case 'feature:kyc':
      nav.push(MaterialPageRoute(
          builder: (_) => const KycVerificationScreen()));
      break;
    case 'feature:loan':
      nav.push(MaterialPageRoute(builder: (_) => const LoanModuleScreen()));
      break;
    case 'feature:notifications':
      nav.push(MaterialPageRoute(
          builder: (_) => const NotificationScreen()));
      break;
  }
}

Future<Object?> push(BuildContext c, Widget w) =>
    Navigator.of(c).push(MaterialPageRoute(builder: (_) => w));

// ============================================================================
//  BORROWERS — អ្នកដែលបានខ្ចី (បញ្ជីកម្ចីរបស់គណនី)
// ============================================================================
class BorrowersScreen extends StatefulWidget {
  const BorrowersScreen({super.key});
  @override
  State<BorrowersScreen> createState() => _BorrowersScreenState();
}

class _BorrowersScreenState extends State<BorrowersScreen> {
  bool _loading = true;
  String? _err;
  List<LoanRecord> _loans = [];
  int? _opening;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _err = null;
    });
    try {
      final rows = await ApiService.getLoans();
      final list = rows
          .map((e) => LoanRecord.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      if (!mounted) return;
      setState(() {
        _loans = list;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _err = e.message;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _err = 'មិនអាចទាញយកទិន្នន័យបានទេ';
        _loading = false;
      });
    }
  }

  Future<void> _openLoan(LoanRecord l) async {
    if (!l.canPay) {
      toast(context, 'កម្ចីនេះមិនទាន់សកម្មនៅឡើយទេ', error: true);
      return;
    }
    setState(() => _opening = l.id);
    try {
      final r = await ApiService.getLoanSchedule();
      final rows = ((r['rows'] as List<dynamic>?) ?? [])
          .map((e) =>
              LoanScheduleRow.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      final raw = r['loan'];
      final loan = raw is Map
          ? LoanRecord.fromJson(Map<String, dynamic>.from(raw))
          : l;
      if (!mounted) return;
      setState(() => _opening = null);
      push(context, LoanScheduleScreen(rows: rows, loan: loan));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _opening = null);
      toast(context, e.message, error: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _opening = null);
      toast(context, 'មិនអាចបើកតារាងសងប្រាក់បានទេ', error: true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('អ្នកដែលបានខ្ចី'),
          actions: [
            IconButton(
                onPressed: _loading ? null : _load,
                icon: const Icon(Icons.refresh_rounded)),
          ],
        ),
        body: RefreshIndicator(
          color: C.accent,
          onRefresh: _load,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              _hero(context),
              const SizedBox(height: 18),
              if (_loading)
                const Padding(
                  padding: EdgeInsets.only(top: 40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_err != null)
                _errorBox(context)
              else if (_loans.isEmpty)
                _empty(context)
              else ...[
                const SectionTitle('បញ្ជីអ្នកខ្ចី'),
                for (final l in _loans)
                  StaggeredItem(
                      index: _loans.indexOf(l), child: _loanTile(context, l)),
              ],
            ],
          ),
        ),
      );

  Widget _hero(BuildContext context) {
    final active = _loans.where((l) => l.status != 'rejected').toList();
    final outstanding =
        active.fold<double>(0, (s, l) => s + math.max(0, l.outstanding));
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AuraGrad.brand,
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
              color: C.brandStart.withValues(alpha: 0.35),
              blurRadius: 22,
              offset: const Offset(0, 10)),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.14),
              border:
                  Border.all(color: Colors.white.withValues(alpha: 0.28)),
            ),
            child: const Icon(Icons.handshake_rounded,
                color: Colors.white, size: 30),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('អ្នកដែលបានខ្ចី',
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 6),
                Text('${active.length} កម្ចី',
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text('នៅសល់ត្រូវសង ${money(outstanding)}',
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorBox(BuildContext context) => NeuBox(
        child: Column(children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: C.accentRed.withValues(alpha: 0.12)),
            child: const Icon(Icons.wifi_off_rounded,
                color: C.accentRed, size: 30),
          ),
          const SizedBox(height: 14),
          Text(_err!,
              textAlign: TextAlign.center,
              style: TextStyle(color: context.ink, fontSize: 13.5)),
          const SizedBox(height: 16),
          NeuButton(label: 'ព្យាយាមម្ដងទៀត', onPressed: _load),
        ]),
      );

  Widget _empty(BuildContext context) => NeuBox(
        child: Column(children: [
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [Color(0xFF8B5CF6), Color(0xFF2563EB)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              boxShadow: [
                BoxShadow(
                    color: const Color(0xFF6366F1).withValues(alpha: 0.35),
                    blurRadius: 18,
                    offset: const Offset(0, 8)),
              ],
            ),
            child: const Icon(Icons.handshake_rounded,
                color: Colors.white, size: 36),
          ),
          const SizedBox(height: 16),
          Text('មិនទាន់មានអ្នកខ្ចីនៅឡើយទេ',
              style: TextStyle(
                  color: context.ink,
                  fontSize: 16,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text(
              'ពេលអ្នកស្នើសុំកម្ចី ហើយវាត្រូវបានអនុម័ត\nបញ្ជីអ្នកខ្ចីនឹងបង្ហាញនៅទីនេះ។',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: context.muted, fontSize: 12.5, height: 1.7)),
          const SizedBox(height: 18),
          NeuButton(
              label: 'ស្នើសុំកម្ចី',
              onPressed: () => push(context, const LoanModuleScreen())),
        ]),
      );

  Widget _loanTile(BuildContext context, LoanRecord l) {
    final active = l.status == 'disbursed' ||
        l.status == 'active' ||
        l.status == 'approved';
    final color = l.status == 'rejected'
        ? C.accentRed
        : l.status == 'closed'
            ? context.muted
            : active
                ? C.accentGreen
                : C.accentGold;
    final label = loanStatusLabels[l.status] ?? l.status;
    final progress = l.months <= 0
        ? 0.0
        : (l.paid / l.months).clamp(0.0, 1.0).toDouble();
    final name = bank.userName.trim().isEmpty ? 'អ្នកប្រើ' : bank.userName;
    final initial = name.characters.first.toUpperCase();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: context.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: context.border),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 14,
              offset: const Offset(0, 6)),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => _openLoan(l),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(children: [
              Row(children: [
                Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF8B5CF6), Color(0xFF2563EB)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: [
                      BoxShadow(
                          color:
                              const Color(0xFF6366F1).withValues(alpha: 0.3),
                          blurRadius: 12,
                          offset: const Offset(0, 4)),
                    ],
                  ),
                  child: Text(initial,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color: context.ink,
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700)),
                      const SizedBox(height: 3),
                      Text('កម្ចីទី ${l.id} · ${money(l.principal)}',
                          style: TextStyle(
                              color: context.muted, fontSize: 11.5)),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(label,
                      style: TextStyle(
                          color: color,
                          fontSize: 11,
                          fontWeight: FontWeight.w700)),
                ),
              ]),
              const SizedBox(height: 12),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 6,
                  backgroundColor: context.border,
                  valueColor: AlwaysStoppedAnimation(
                      l.status == 'rejected' ? C.accentRed : C.accentGreen),
                ),
              ),
              const SizedBox(height: 8),
              Row(children: [
                Text('បានសង ${l.paid}/${l.months} ខែ',
                    style:
                        TextStyle(color: context.muted, fontSize: 11.5)),
                const Spacer(),
                if (l.outstanding > 0)
                  Text('នៅសល់ ${money(l.outstanding)}',
                      style: const TextStyle(
                          color: C.accentGold,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700)),
                const SizedBox(width: 8),
                if (_opening == l.id)
                  const SizedBox(
                      width: 13,
                      height: 13,
                      child: CircularProgressIndicator(strokeWidth: 2))
                else if (l.canPay)
                  Icon(Icons.chevron_right_rounded,
                      size: 18, color: context.muted),
              ]),
            ]),
          ),
        ),
      ),
    );
  }
}

// ============================================================================
//  APK DOWNLOAD (Android) — បង្ហាញតែលើ website (web)
// ============================================================================
const _apkDownloadUrl =
    'https://bank-backend-f6ay.onrender.com/download/aura.apk';

Future<void> _downloadAndroidApk(BuildContext context) async {
  try {
    final ok = await launchUrl(Uri.parse(_apkDownloadUrl),
        mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      toast(context, 'មិនអាចបើកតំណភ្ជាប់', error: true);
    }
  } catch (_) {
    if (context.mounted) toast(context, 'មិនអាចបើកតំណភ្ជាប់', error: true);
  }
}

class ApkDownloadBanner extends StatelessWidget {
  const ApkDownloadBanner({super.key});

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _downloadAndroidApk(context),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [
                Color(0xFF0A5A87),
                Color(0xFF0E7EA8),
                Color(0xFF12A59A)
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF0E7EA8).withValues(alpha: 0.30),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.16),
                borderRadius: BorderRadius.circular(13),
                border:
                    Border.all(color: Colors.white.withValues(alpha: 0.22)),
              ),
              child: const Icon(Icons.android_rounded,
                  color: Colors.white, size: 26),
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('ទាញយកកម្មវិធី Aura សម្រាប់ Android',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800)),
                  SizedBox(height: 2),
                  Text('APK ផ្លូវការ · ដំឡើងបានភ្លាមៗ',
                      style: TextStyle(
                          color: Color(0xCCFFFFFF), fontSize: 11.5)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(999),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.12),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.download_rounded,
                    color: Color(0xFF044466), size: 16),
                SizedBox(width: 4),
                Text('ទាញយក APK',
                    style: TextStyle(
                        color: Color(0xFF044466),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w800)),
              ]),
            ),
          ]),
        ),
      );
}

// ============================================================================
//  HOME
// ============================================================================
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return sb(() => Scaffold(
          drawer: Drawer(
            backgroundColor: context.bg,
            width: math.min(MediaQuery.of(context).size.width * 0.88, 380.0),
            child: const SafeArea(child: ProfileScreen()),
          ),
          body: SafeArea(
            child: RefreshIndicator(
              color: C.accent,
              onRefresh: () async {
                if (bank.guest) return;
                await bank.loadAll();
                await bank.loadExtra();
              },
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  _header(context),
                  if (kIsWeb) ...[
                    const SizedBox(height: 12),
                    const ApkDownloadBanner(),
                  ],
                  const SizedBox(height: 16),
                  if (bank.booting && bank.txs.isEmpty)
                    const _HomeSkeleton()
                  else ...[
                    _hero(context),
                    const SectionTitle('សេវាកម្មរហ័ស'),
                    AbaGrid(items: [
                      AbaCell(Icons.account_balance_wallet_outlined, 'គណនី',
                          () => guardedTap(context,
                              () => push(context, const AccountScreen()))),
                      AbaCell(Icons.monetization_on_outlined, 'ទូទាត់ប្រាក់',
                          () => guardedTap(context,
                              () => push(context, const UnavailableFeatureScreen(
                                  label: 'ទូទាត់ប្រាក់',
                                  icon: Icon(Icons.receipt_long_rounded,
                                      size: 44, color: Colors.white))))),
                      AbaCell(Icons.swap_horizontal_circle_outlined, 'ផ្ទេរប្រាក់',
                          () => guardedTap(context,
                              () => tabIndex.value = 1)),
                      AbaCell(Icons.handshake, 'អ្នកដែលបានខ្ចី',
                          () => guardedTap(context,
                              () => push(context, const BorrowersScreen()))),
                      AbaCell(Icons.savings_outlined, 'សន្សំ',
                          () => guardedTap(context,
                              () => push(context, const UnavailableFeatureScreen(
                                  label: 'សន្សំ',
                                  icon: Icon(Icons.savings_rounded,
                                      size: 44, color: Colors.white))))),
                      AbaCell(Icons.request_quote_outlined, 'ប្រាក់កម្ចី',
                          () => guardedTap(context,
                              () => push(context, const LoanModuleScreen()))),
                      AbaCell(Icons.south_west_rounded, 'ទទួលប្រាក់',
                          () => guardedTap(context,
                              () => push(context, const ReceiveMoneyScreen())),
                          iconWidget: ReceiveMoneyGlyph(
                              size: 40,
                              color: context.isDark
                                  ? C.iconTint
                                  : C.bgDark)),
                      AbaCell(Icons.notifications_active_outlined, 'រំលឹក',
                          () => guardedTap(context,
                              () => push(context, const RemindersScreen()))),
                      AbaCell(Icons.apps_rounded, 'សមិទ្ធផល',
                          () => guardedTap(context,
                              () => push(context, const AchievementsScreen()))),
                    ]),
                    SectionTitle('ប្រតិបត្តិការចុងក្រោយ',
                        trailing: TextButton(
                            onPressed: () => guardedTap(context,
                                () => push(context, const HistoryScreen())),
                            child: const Text('មើលទាំងអស់',
                                style: TextStyle(color: C.accent,
                                    fontWeight: FontWeight.w700, fontSize: 13)))),
                    if (bank.guest)
                      _guestTxHint(context)
                    else
                      for (var i = 0; i < bank.txs.take(4).length; i++)
                        StaggeredItem(index: i,
                            child: TxTile(bank.txs.take(4).elementAt(i))),
                  ],
                ],
              ),
            ),
          ),
        ));
  }

  // ── Header បែប ABA: ម៉ឺនុយ · ឡូហ្គោ · សារ · កណ្ដឹង · កាបូប · ប៊ូតុងក្រហម ──
  Widget _header(BuildContext context) {
    final col = context.isDark ? Colors.white : C.bgDark;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Builder(builder: (ctx) => GestureDetector(
            onTap: () => Scaffold.of(ctx).openDrawer(),
            child: Icon(Icons.menu, color: col, size: 28))),
        const SizedBox(width: 18),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('AURA',
              style: TextStyle(
                  color: col, fontSize: 24, fontWeight: FontWeight.w900,
                  letterSpacing: 3)),
          Container(
              margin: const EdgeInsets.only(left: 2, top: 2),
              width: 5, height: 9, color: C.abaRed),
        ]),
        const Spacer(),
        GestureDetector(
            onTap: () => guardedTap(context,
                () => push(context, const SupportChatScreen())),
            child: Icon(Icons.chat_bubble_outline, color: col, size: 26)),
        const SizedBox(width: 18),
        GestureDetector(
          onTap: () => guardedTap(context,
              () => push(context, const NotificationScreen())),
          child: Stack(clipBehavior: Clip.none, children: [
            Icon(Icons.notifications_none, color: col, size: 28),
            if (bank.unread > 0)
              Positioned(
                  right: 1, top: 0,
                  child: Container(
                      width: 10, height: 10,
                      decoration: const BoxDecoration(
                          color: C.abaRed, shape: BoxShape.circle))),
          ]),
        ),
        const SizedBox(width: 14),
        GestureDetector(
          onTap: () => guardedTap(context, () => push(context, const QrScreen())),
          child: Container(
            width: 42, height: 42,
            decoration: BoxDecoration(
                color: C.abaRed, borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.alternate_email,
                color: Colors.white, size: 24),
          ),
        ),
      ]),
    );
  }

  Widget _hero(BuildContext context) => Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          gradient: AuraGrad.brand,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
        ),
        child: Stack(children: [
          Positioned(right: -30, top: -30, child: Container(
            width: 140, height: 140,
            decoration: BoxDecoration(shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.06)))),
          Positioned(right: 40, bottom: -50, child: Container(
            width: 120, height: 120,
            decoration: BoxDecoration(shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.05)))),
          Column(crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              Text('សមតុល្យសរុប', style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.75),
                  fontSize: 12.5, fontWeight: FontWeight.w600)),
              GestureDetector(
                onTap: () => bank.setHide(!bank.hideBalance),
                child: Icon(
                    bank.hideBalance ? Icons.visibility_off : Icons.visibility,
                    color: Colors.white.withValues(alpha: 0.85), size: 20),
              ),
            ]),
            const SizedBox(height: 8),
            bank.hideBalance
                ? const Text('••••••••', style: TextStyle(color: Colors.white,
                    fontSize: 32, fontWeight: FontWeight.w800))
                : AnimatedCounter(
                    value: bank.currencyMode == 'KHR'
                        ? bank.total * bank.khrRate : bank.total,
                    formatter: bank.currencyMode == 'KHR'
                        ? (v) => '៛${v.toStringAsFixed(0).replaceAllMapped(
                            RegExp(r'(\d)(?=(\d{3})+(?!\d))'),
                            (m) => '${m[1]},')}'
                        : money,
                    style: const TextStyle(color: Colors.white, fontSize: 32,
                        fontWeight: FontWeight.w900, letterSpacing: -1)),
            const SizedBox(height: 12),
            Row(children: [
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(20)),
                child: const Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.trending_up, color: Colors.white, size: 14),
                  SizedBox(width: 4),
                  Text('+2.4%', style: TextStyle(color: Colors.white,
                      fontSize: 11, fontWeight: FontWeight.w700)),
                ]),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                onTap: () => bank.setCurrency(
                    bank.currencyMode == 'USD' ? 'KHR' : 'USD'),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20)),
                  child: Text(
                      bank.currencyMode == 'USD' ? '\$ USD' : '៛ KHR',
                      style: const TextStyle(color: Colors.white,
                          fontSize: 11, fontWeight: FontWeight.w700)),
                ),
              ),
            ]),
          ]),
        ]),
      );

  Widget _guestTxHint(BuildContext context) => NeuBox(
        padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 18),
        radius: 16,
        child: Column(children: [
          Icon(Icons.receipt_long_outlined,
              color: context.muted, size: 30),
          const SizedBox(height: 10),
          Text('ចូលដើម្បីមើលប្រតិបត្តិការរបស់អ្នក',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.ink, fontSize: 13.5,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text('ប្រវត្តិផ្ទេរ · ទទួល · ទូទាត់ នឹងបង្ហាញនៅទីនេះ',
              textAlign: TextAlign.center,
              style: TextStyle(color: context.muted, fontSize: 11.5)),
        ]),
      );
}

// ============================================================================
//  BANK SELECTION SCREEN (ជ្រើសរើសធនាគារ)
// ============================================================================
class _BankEntry {
  final String code, name, nameEn;
  const _BankEntry(this.code, this.name, this.nameEn);
}

class BankSelectionScreen extends StatefulWidget {
  const BankSelectionScreen({super.key});
  @override
  State<BankSelectionScreen> createState() => _BankSelectionScreenState();
}

class _BankSelectionScreenState extends State<BankSelectionScreen> {
  static const List<_BankEntry> _banks = [
    _BankEntry('AURA', 'ធនាគារ Aura', 'Aura Bank'),
    _BankEntry('ABA', 'ធនាគារ អេប៊ីអេ', 'ABA Bank'),
    _BankEntry('ACLEDA', 'ធនាគារ អេស៊ីលីដា', 'ACLEDA Bank'),
    _BankEntry('CANADIA', 'ធនាគារ កាណាឌីយ៉ា', 'Canadia Bank'),
    _BankEntry('WING', 'ធនាគារ វីង', 'Wing Bank'),
    _BankEntry('CHIPMONG', 'ធនាគារ ជីប ម៉ុង', 'Chip Mong Bank'),
    _BankEntry('SATHAPANA', 'ធនាគារ សាថាបាណា', 'Sathapana Bank'),
    _BankEntry('VATTANAC', 'ធនាគារ វឌ្ឍនៈ', 'Vattanac Bank'),
    _BankEntry('CPB', 'ធនាគារ ប្រៃសណីយ៍កម្ពុជា', 'Cambodia Post Bank'),
    _BankEntry('PPCBANK', 'ធនាគារ ភីភីស៊ី', 'PPCBank'),
    _BankEntry('HATTHA', 'ធនាគារ ហត្ថា', 'Hattha Bank'),
    _BankEntry('MAYBANK', 'ធនាគារ មេយ៍បែង', 'Maybank Cambodia'),
    _BankEntry('BAKONG', 'បាគង', 'Bakong'),
    _BankEntry('TRUEMONEY', 'ទ្រូម៉ានី', 'TrueMoney'),
    _BankEntry('LYF', 'កាបូប LYF', 'LYF Wallet'),
  ];

  final _search = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.trim().toLowerCase();
    final list = q.isEmpty
        ? _banks
        : _banks
            .where((b) =>
                b.name.toLowerCase().contains(q) ||
                b.nameEn.toLowerCase().contains(q))
            .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('ជ្រើសរើសធនាគារ')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
          child: NeuField(
              controller: _search,
              label: 'ស្វែងរកធនាគារ...',
              icon: Icons.search,
              onChanged: (v) => setState(() => _q = v)),
        ),
        Expanded(
          child: list.isEmpty
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.search_off_rounded,
                      size: 44, color: context.muted),
                  const SizedBox(height: 10),
                  Text('រកមិនឃើញធនាគារ',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: context.muted)),
                ]))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  itemCount: list.length,
                  itemBuilder: (_, i) => _bankTile(context, list[i]),
                ),
        ),
      ]),
    );
  }

  Widget _bankTile(BuildContext context, _BankEntry bank) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: context.card,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: () => push(context,
                TransferScreen(bankCode: bank.code, heading: bank.name)),
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: context.border),
              ),
              child: Row(children: [
                Container(
                  width: 52,
                  height: 52,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: context.bg,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: BankLogo(code: bank.code, size: 38),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(bank.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                                color: context.ink)),
                        const SizedBox(height: 3),
                        Text(bank.nameEn,
                            style: TextStyle(
                                fontSize: 11.5, color: context.muted)),
                      ]),
                ),
                const SizedBox(width: 8),
                Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                        colors: [C.brandStart, C.brandEnd],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: const Icon(Icons.arrow_forward_rounded,
                      color: Colors.white, size: 18),
                ),
              ]),
            ),
          ),
        ),
      );
}

/// rails ធនាគារ/MFI ដែល Backend គាំទ្រសម្រាប់ការផ្ទេរចេញក្រៅ
class BankRail {
  final String code, name, currency;
  final double feeRate, feeMax, minAmount, maxAmount;
  const BankRail({required this.code, required this.name,
      this.currency = 'USD', this.feeRate = 0, this.feeMax = 0,
      this.minAmount = 0.01, this.maxAmount = 10000});

  factory BankRail.fromJson(Map<String, dynamic> j) => BankRail(
      code: (j['code'] ?? '').toString(),
      name: (j['name'] ?? '').toString(),
      currency: (j['currency'] ?? 'USD').toString(),
      feeRate: (j['fee_rate'] as num?)?.toDouble() ?? 0,
      feeMax: (j['fee_max'] as num?)?.toDouble() ?? 0,
      minAmount: (j['min_amount'] as num?)?.toDouble() ?? 0.01,
      maxAmount: (j['max_amount'] as num?)?.toDouble() ?? 10000);

  /// គណនាដូច Server: min(round(amount*rate, 2), feeMax)
  double feeFor(double amount) {
    final raw = (amount * feeRate * 100).roundToDouble() / 100;
    return raw <= feeMax ? raw : feeMax;
  }
}

/// អ្នកទទួលដែលបានចុះឈ្មោះ (Server បង្ហាញតែឈ្មោះ + account បិទបាំង)
class RecipientContact {
  final String id, name, maskedAccount;
  final bool recent;
  final Uint8List? thumb;
  const RecipientContact({required this.id, required this.name,
      required this.maskedAccount, this.recent = false, this.thumb});

  factory RecipientContact.fromJson(Map<String, dynamic> j) {
    Uint8List? thumb;
    final t = j['avatar_thumb'];
    if (t is String && t.isNotEmpty) {
      try {
        thumb = base64Decode(t);
      } catch (_) {
        thumb = null;
      }
    }
    return RecipientContact(
      id: j['recipient_id'].toString(),
      name: (j['name'] ?? '').toString(),
      maskedAccount: (j['masked_account'] ?? '').toString(),
      recent: j['recent'] == true,
      thumb: thumb,
    );
  }
}

/// រូបភាពអ្នកទទួល (thumbnail) — បង្ហាញប្រុង្បាប់ឈ្មោះស្របជាមួយរូបភាព
class RecipientThumb extends StatelessWidget {
  const RecipientThumb({super.key, this.bytes, this.name = '', this.size = 40});

  final Uint8List? bytes;
  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (bytes != null) {
      return ClipOval(
        child: Image.memory(bytes!, width: size, height: size, fit: BoxFit.cover),
      );
    }
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
          color: C.accent.withValues(alpha: 0.14), shape: BoxShape.circle),
      child: Text(
        name.isEmpty ? '?' : name.substring(0, 1).toUpperCase(),
        style: TextStyle(
            color: C.accent,
            fontWeight: FontWeight.w800,
            fontSize: size * 0.4),
      ),
    );
  }
}

class TransferScreen extends StatefulWidget {
  /// bankCode == null → ផ្ទេររវាងគណនី Aura Bank (P2P)
  /// មាន code → ផ្ទេរចេញក្រៅតាម rails នោះ (ACLEDA, WING, ...)
  final String? bankCode;
  final String heading;
  const TransferScreen({super.key, this.bankCode, this.heading = 'ផ្ទេរប្រាក់'});
  @override
  State<TransferScreen> createState() => _TransferScreenState();
}

class _TransferScreenState extends State<TransferScreen> {
  final account = TextEditingController();
  final amount = TextEditingController();
  final note = TextEditingController();

  late String railCode = widget.bankCode ?? 'ABA';
  int? cardId;

  /// ស្វែងរកតាមលេខគណនីបានតែ Aura Bank (លេខទូរសព្ទ = លេខគណនី)
  bool get isAura => railCode == 'AURA';

  Map<String, dynamic>? recipient;
  String? resolveError;
  bool resolving = false;
  bool sending = false;
  bool qrBusy = false;
  Timer? _debounce;

  final _flow = _TransferFlowHandle();

  @override
  void initState() {
    super.initState();
    bank.ensureRails();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _flow.dispose();
    account.dispose();
    amount.dispose(); note.dispose();
    super.dispose();
  }

  void _clearForm() {
    account.clear();
    amount.clear(); note.clear();
    recipient = null; resolveError = null;
  }

  void _onAccountChanged(String v) {
    _debounce?.cancel();
    final digits = v.replaceAll(RegExp(r'\D'), '');
    setState(() {
      recipient = null;
      resolveError = null;
    });
    if (digits.length < 6) return;
    _debounce = Timer(const Duration(milliseconds: 550), _resolveAccount);
  }

  Future<void> _resolveAccount() async {
    final digits = account.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 6) return;
    setState(() { resolving = true; resolveError = null; });
    try {
      final r = await bank.lookupRailAccount(bankCode: railCode, account: digits);
      if (!mounted) return;
      if (account.text.replaceAll(RegExp(r'\D'), '') != digits) return;
      setState(() => recipient = r);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        recipient = null;
        resolveError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        recipient = null;
        resolveError = 'មិនអាចភ្ជាប់ទៅ server បានទេ';
      });
    } finally {
      if (mounted) setState(() => resolving = false);
    }
  }


  /// Upload រូបភាព QR ពី gallery → ឌិកូដ → ទំព័រទូទាត់ (ដូចស្កេន)
  Future<void> _uploadQr() async {
    if (qrBusy) return;
    if (kIsWeb) {
      toast(context, 'ការ Upload QR មានតែលើកម្មវិធីទូរស័ព្ទ', error: true);
      return;
    }
    final picked = await ImagePicker().pickImage(source: ImageSource.gallery);
    if (picked == null || !mounted) return;
    setState(() => qrBusy = true);
    String? raw;
    final ctrl = MobileScannerController();
    try {
      final cap = await ctrl.analyzeImage(picked.path);
      if (cap != null && cap.barcodes.isNotEmpty) {
        raw = cap.barcodes.first.rawValue;
      }
    } catch (_) {
      raw = null;
    }
    await ctrl.dispose();
    if (!mounted) return;
    setState(() => qrBusy = false);
    final value = (raw ?? '').trim();
    if (value.isEmpty) {
      toast(context, 'រកមិនឃើញ QR Code ក្នុងរូបភាពនេះ', error: true);
      return;
    }
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => QrPayScreen(rawQr: value)));
  }

  Widget _qrActions(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            colors: [C.brandStart, C.brandEnd],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
              color: C.brandStart.withValues(alpha: 0.30),
              blurRadius: 20,
              offset: const Offset(0, 10)),
        ],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const GoldBadge.icon(Icons.qr_code_2_rounded, size: 40),
          const SizedBox(width: 12),
          const Expanded(
            child: Text('អ្នកទទួលប្រាក់',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w800)),
          ),
        ]),
        const SizedBox(height: 14),
        Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            onTap: qrBusy ? null : _uploadQr,
            borderRadius: BorderRadius.circular(16),
            child: Container(
              width: double.infinity,
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
              decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                      color: C.accentGold.withValues(alpha: 0.65))),
              child: Row(children: [
                if (qrBusy)
                  const SizedBox(
                      width: 34,
                      height: 34,
                      child: Padding(
                        padding: EdgeInsets.all(8),
                        child: CircularProgressIndicator(
                            strokeWidth: 2.2, color: C.brandStart),
                      ))
                else
                  const GoldBadge.icon(Icons.image_outlined, size: 34),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(qrBusy ? 'កំពុងអាន QR...' : 'Upload QR',
                      style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: C.brandStart)),
                ),
                Icon(Icons.upload_rounded,
                    size: 20, color: C.brandStart.withValues(alpha: 0.55)),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
  Future<void> submit() async {
    if (sending) return;
    final a = parseAmt(amount.text);
    final cid = cardId ?? (bank.cards.isEmpty ? 0 : bank.cards.first.id);
    if (cid == 0) {
      toast(context, 'គ្មានគណនីសម្រាប់ផ្ទេរ', error: true); return;
    }
    if (a == null) {
      toast(context, 'សូមបញ្ចូលចំនួនទឹកប្រាក់', error: true); return;
    }

    final digits = account.text.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 6) {
      toast(context, 'សូមបញ្ចូលលេខគណនីអ្នកទទួល', error: true); return;
    }

    if (recipient == null) await _resolveAccount();
    if (!mounted) return;
    final info = recipient;
    if (info == null) {
      toast(context, resolveError ?? 'រកមិនឃើញគណនីអ្នកទទួល', error: true);
      return;
    }
    final rName = (info['name'] ?? '').toString();
    final recipientId = (info['recipient_id'] ?? '').toString();
    final nt = note.text.trim();
    final idem = ApiService.newIdempotencyKey();

    // ផ្ទេរក្នុងកម្មវិធី = បញ្ជាក់ OTP ប៉ុណ្ណោះ → ផ្ទេរភ្លាម មិនរង់ចាំ Admin
    Future<Map<String, dynamic>> start() => ApiService.startP2pOtp(
        recipientId: recipientId, cardId: cid, amount: a,
        note: nt.isEmpty ? null : nt);

    setState(() => sending = true);
    Map<String, dynamic> first;
    try {
      first = await start();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => sending = false);
        toast(context, e.message, error: true);
      }
      return;
    } catch (_) {
      if (mounted) {
        setState(() => sending = false);
        toast(context, 'Network error', error: true);
      }
      return;
    }
    if (!mounted) return;
    setState(() => sending = false);

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context, isScrollControlled: true, showDragHandle: true,
      backgroundColor: context.card,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => _OtpSheet(
        initial: first,
        bankCode: 'AURA',
        bankName: 'Aura Bank',
        recipient: rName,
        account: digits,
        amount: a,
        resend: start,
        confirm: (requestId, otp) => ApiService.confirmP2pOtp(
            requestId: requestId, otp: otp, idempotencyKey: idem),
      ),
    );
    if (result == null || !mounted) return;

    final ref = (result['transfer_ref'] ?? '').toString();
    setState(() => sending = true);
    _flow.open(context, bankCode: 'AURA', recipientName: rName, amount: a);
    await bank.loadAll();
    await _flow.complete();
    if (!mounted) return;
    setState(() => sending = false);
    _clearForm();
    final tx = result['transaction'];
    Navigator.of(context).push(flowReceiptRoute(ReceiptScreen(
        title: (tx is Map ? tx['title'] : null)?.toString() ?? 'ផ្ទេរប្រាក់',
        amount: a, recipient: rName.isEmpty ? null : rName,
        ref: ref.isEmpty ? null : ref,
        flowBankCode: 'AURA',
        flowRecipient: rName.isEmpty ? null : rName,
        flowStatus: 'success',
        magicReveal: true)));
  }

  Widget _recipientPreview(BuildContext context) {
    if (resolving) {
      return Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: context.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: context.border),
        ),
        child: Row(children: [
          const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2)),
          const SizedBox(width: 12),
          Text('កំពុងស្វែងរកអ្នកទទួល...',
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: context.muted)),
        ]),
      );
    }
    final info = recipient;
    if (info == null) {
      final err = resolveError;
      if (err == null) return const SizedBox.shrink();
      return Container(
        margin: const EdgeInsets.only(top: 12),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: C.accentRed.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: C.accentRed.withValues(alpha: 0.30)),
        ),
        child: Row(children: [
          const Icon(Icons.error_outline_rounded,
              color: C.accentRed, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Text(err,
                style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: C.accentRed)),
          ),
        ]),
      );
    }
    final name = (info['name'] ?? '').toString();
    final code = (info['bank_code'] ?? railCode).toString();
    final bankName = (info['bank_name'] ?? widget.heading).toString();
    final masked = (info['masked_account'] ?? account.text).toString();
    final thumb = decodeAvatarThumb(info['avatar_thumb']);
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
            colors: [
              C.accentGreen.withValues(alpha: 0.14),
              C.accent.withValues(alpha: 0.06),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: C.accentGreen.withValues(alpha: 0.34)),
      ),
      child: Row(children: [
        if (thumb != null)
          RecipientThumb(bytes: thumb, name: name, size: 42)
        else
          BankLogo(code: code, size: 42),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start,
              children: [
            Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: context.ink)),
            const SizedBox(height: 3),
            Text('$bankName · $masked',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: context.muted)),
          ]),
        ),
        const Icon(Icons.verified_rounded, color: C.accentGreen, size: 22),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (bank.cards.isEmpty) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(
            child: Text('គ្មានគណនី',
                style: TextStyle(color: context.muted, fontSize: 13.5))),
      );
    }

    final selectedCard = bank.cards.firstWhere(
        (c) => c.id == (cardId ?? bank.cards.first.id),
        orElse: () => bank.cards.first);
    final targetCode =
        (recipient?['bank_code'] ?? widget.bankCode ?? 'OTHER').toString();
    final bankName = (recipient?['bank_name'] ?? widget.heading).toString();

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(children: [
          BankLogo(code: targetCode, size: 34),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('ផ្ទេរប្រាក់',
                      style: TextStyle(
                          fontSize: 16, fontWeight: FontWeight.w800)),
                  Text('ទៅ $bankName',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w500,
                          color: context.muted)),
                ]),
          ),
          const SizedBox(width: 16),
        ]),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        children: [
          // គណនីដ្ឋាន
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: context.card,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: context.border),
              boxShadow: [
                BoxShadow(
                    color: Colors.black
                        .withValues(alpha: context.isDark ? 0.25 : 0.05),
                    blurRadius: 14,
                    offset: const Offset(0, 6)),
              ],
            ),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    const GoldBadge.icon(Icons.account_balance_wallet_rounded,
                        size: 44),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('គណនីរបស់អ្នក',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: context.muted)),
                            const SizedBox(height: 3),
                            Text(selectedCard.name,
                                style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                    color: context.ink)),
                          ]),
                    ),
                    const Icon(Icons.verified_rounded,
                        color: C.accentGreen, size: 20),
                  ]),
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: context.bg,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: context.border),
                    ),
                    child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text('សមតុល្យបច្ចុប្បន្ន',
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: context.muted)),
                          Text(
                              '\$${selectedCard.balance.toStringAsFixed(2)} USD',
                              style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: C.accent)),
                        ]),
                  ),
                ]),
          ),

          const SizedBox(height: 22),

          if (isAura) ...[
          // Aura → ស្វែងរកដោយលេខគណនី (លេខទូរសព្ទ)
          // គណនីអ្នកទទួល
          Text('គណនីអ្នកទទួល',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: context.ink)),
          const SizedBox(height: 10),
          NeuField(
            controller: account,
            label: 'ដាក់លេខគណនីទទួល',
            prefixIcon: const Padding(
              padding: EdgeInsets.only(left: 12, right: 10),
              child: GoldBadge.icon(Icons.account_balance_wallet_outlined),
            ),
            keyboardType: TextInputType.number,
            onChanged: _onAccountChanged,
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: _recipientPreview(context),
          ),

          const SizedBox(height: 20),

          // ចំនួនទឹកប្រាក់
          Text('ចំនួនទឹកប្រាក់',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: context.ink)),
          const SizedBox(height: 10),
          NeuField(
            controller: amount,
            label: 'ចំនួនប្រាក់ (\$)',
            prefixIcon: const Padding(
              padding: EdgeInsets.only(left: 12, right: 10),
              child: GoldBadge.symbol('\$'),
            ),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
          ),

          const SizedBox(height: 20),

          // កំណត់ចំណាំ
          Text('កំណត់ចំណាំ',
              style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: context.ink)),
          const SizedBox(height: 10),
          NeuField(
            controller: note,
            label: 'សម្គាល់ (មិនដាក់ក៏បាន)',
            prefixIcon: const Padding(
              padding: EdgeInsets.only(left: 12, right: 10),
              child: GoldBadge.icon(Icons.notes_outlined),
            ),
            maxLength: 60,
          ),

          const SizedBox(height: 28),

          // ប៊ូតុងផ្ទេរ
          Container(
            width: double.infinity,
            height: 56,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                  colors: [C.brandStart, C.brandEnd],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                    color: C.brandStart.withValues(alpha: 0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 8)),
              ],
            ),
            child: ElevatedButton(
              onPressed: sending ? null : submit,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.transparent,
                foregroundColor: Colors.white,
                shadowColor: Colors.transparent,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16)),
                elevation: 0,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  GoldBadge.icon(
                      sending ? Icons.hourglass_empty : Icons.send_rounded,
                      size: 30),
                  const SizedBox(width: 10),
                  Text(
                    sending ? 'កំពុងផ្ទេរ...' : 'ផ្ទេរឥឡូវនេះ',
                    style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5),
                  ),
                ],
              ),
            ),
          ),
          ] else
            // ធនាគារដទៃ → Upload QR តែមួយមុខ (ទំព័រទូទាត់បង្ហាញព័ត៌មានអ្នកទទួល)
            _qrActions(context),
        ],
      ),
    );
  }
}

// ============================================================================
//  ANALYTICS
// ============================================================================
class AnalyticsScreen extends StatelessWidget {
  const AnalyticsScreen({super.key});
  @override
  Widget build(BuildContext context) => sb(() {
        final cats = <String, double>{};
        for (final t in bank.txs.where((t) => t.isExpense)) {
          cats[t.category] = (cats[t.category] ?? 0) + t.amount;
        }
        final entries = cats.entries.toList()
          ..sort((a, b) => b.value.compareTo(a.value));
        return Scaffold(
          appBar: AppBar(title: const Text('ស្ថិតិ')),
          body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Row(children: [
                  Expanded(child: _sumCard(context, 'ចំណូល', bank.income,
                      Icons.trending_up, C.accentGreen)),
                  const SizedBox(width: 12),
                  Expanded(child: _sumCard(context, 'ចំណាយ', bank.expense,
                      Icons.trending_down, C.accentRed)),
                ]),
                const SectionTitle('ចំណាយតាមប្រភេទ'),
                NeuBox(child: Column(children: [
                  for (final e in entries.take(6))
                    Padding(padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(children: [
                      Container(width: 12, height: 12,
                          decoration: BoxDecoration(color: catColor(e.key),
                              shape: BoxShape.circle)),
                      const SizedBox(width: 10),
                      Expanded(child: Text(e.key, style: TextStyle(
                          color: context.ink, fontSize: 13))),
                      Text(money(e.value), style: TextStyle(
                          fontWeight: FontWeight.w700, color: context.ink,
                          fontSize: 12.5)),
                    ])),
                  if (entries.isEmpty)
                    Padding(padding: const EdgeInsets.all(20),
                        child: Text('មិនទាន់មានទិន្នន័យ',
                            style: TextStyle(color: context.muted))),
                ])),
                const SizedBox(height: 16),
                NeuButton(label: 'មើលប្រវត្តិ', icon: Icons.history,
                    onPressed: () => push(context, const HistoryScreen())),
              ]),
        );
      });

  Widget _sumCard(BuildContext context, String l, double v, IconData i,
          Color c) =>
      NeuBox(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min, children: [
            Container(padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                    color: c.withValues(alpha: 0.15), shape: BoxShape.circle),
                child: Icon(i, color: c, size: 18)),
            const SizedBox(height: 10),
            Text(l, style: TextStyle(color: context.muted, fontSize: 12)),
            Text(money(v), style: TextStyle(fontSize: 17,
                fontWeight: FontWeight.w800, color: context.ink)),
          ]));
}

// ============================================================================
//  PROFILE
// ============================================================================
/// បង្រួមរូបទៅ 512px JPEG (សម្រាប់ upload) — ដំណើរការក្នុង isolate
Uint8List? _compressAvatar(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  final resized = (decoded.width > 512 || decoded.height > 512)
      ? img.copyResize(decoded,
          width: decoded.width >= decoded.height ? 512 : null,
          height: decoded.height > decoded.width ? 512 : null,
          interpolation: img.Interpolation.average)
      : decoded;
  return Uint8List.fromList(img.encodeJpg(resized, quality: 82));
}

/// Thumbnail 96px (កាត់ square ពីកណ្តាល) — បង្ហាញក្នុងបញ្ជីអ្នកទទួល
String? _avatarThumb(Uint8List bytes) {
  final decoded = img.decodeImage(bytes);
  if (decoded == null) return null;
  final side = decoded.width < decoded.height ? decoded.width : decoded.height;
  final cropped = img.copyCrop(decoded,
      x: (decoded.width - side) ~/ 2,
      y: (decoded.height - side) ~/ 2,
      width: side, height: side);
  final resized = img.copyResize(cropped,
      width: 96, height: 96, interpolation: img.Interpolation.average);
  return base64Encode(img.encodeJpg(resized, quality: 60));
}

/// ឌិកូដ avatar_thumb (base64) ដែល Server ផ្ញើមកជាមួយអ្នកទទួល
Uint8List? decodeAvatarThumb(dynamic raw) {
  if (raw is! String || raw.isEmpty) return null;
  try {
    final bytes = base64Decode(raw);
    return bytes.isEmpty ? null : bytes;
  } catch (_) {
    return null;
  }
}

/// រូប Profile — បង្ហាញរូបដែលរក្សាទុក ឬ icon បើមិនទាន់មាន
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, this.radius = 46,
      this.showEditBadge = false, this.busy = false, this.onTap});

  final double radius;
  final bool showEditBadge;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: bank,
        builder: (context, _) {
          final bytes = bank.avatarBytes;
          return GestureDetector(
            onTap: onTap,
            child: Stack(clipBehavior: Clip.none, children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: C.abaRed, width: 2)),
                child: CircleAvatar(
                  radius: radius,
                  backgroundColor: context.card,
                  backgroundImage: bytes != null ? MemoryImage(bytes) : null,
                  child: bytes == null
                      ? Icon(Icons.person, size: radius * 1.05, color: C.accent)
                      : null,
                ),
              ),
              if (busy)
                Positioned.fill(
                  child: ClipOval(
                    child: ColoredBox(
                      color: Colors.black45,
                      child: Center(
                        child: SizedBox(
                          width: radius * .7,
                          height: radius * .7,
                          child: const CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white)),
                      ),
                    ),
                  ),
                )
              else if (showEditBadge)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: const EdgeInsets.all(5),
                    decoration: const BoxDecoration(
                        color: C.accent, shape: BoxShape.circle),
                    child: const Icon(Icons.photo_camera,
                        size: 15, color: Colors.white),
                  ),
                ),
            ]),
          );
        },
      );
}

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _uploading = false;

  Future<void> _pickAvatar(ImageSource source) async {
    try {
      final picked = await ImagePicker().pickImage(
          source: source, maxWidth: 512, maxHeight: 512, imageQuality: 85);
      if (picked == null) return;
      final bytes = await picked.readAsBytes();
      if (!mounted) return;

      // resize + JPEG encode ខ្លួនឯង ព្រោះ picker មិនបង្រួមរូបលើគ្រប់ platform
      final compressed = await compute(
          _compressAvatar, Uint8List.fromList(bytes));
      if (compressed == null) {
        toast(context, 'មិនអាចអានរូបភាព', error: true);
        return;
      }
      if (compressed.length > 200 * 1024) {
        toast(context, 'រូបភាពធំពេក (អតិបរមា 200 KB)', error: true);
        return;
      }
      setState(() => _uploading = true);
      final thumb = await compute(_avatarThumb, Uint8List.fromList(bytes));
      await bank.updateAvatar(
          'data:image/jpeg;base64,${base64Encode(compressed)}',
          thumb: thumb == null ? null : 'data:image/jpeg;base64,$thumb');
      if (mounted) toast(context, 'បានរក្សាទុករូបភាព');
    } catch (e) {
      if (mounted) toast(context, 'មិនអាចរក្សាទុករូបភាព', error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _removeAvatar() async {
    setState(() => _uploading = true);
    try {
      await bank.updateAvatar(null);
      if (mounted) toast(context, 'បានលុបរូបភាព');
    } catch (e) {
      if (mounted) toast(context, 'មិនអាចលុបរូបភាព', error: true);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _showAvatarSheet() {
    showModalBottomSheet(
        context: context,
        backgroundColor: context.card,
        shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
        builder: (ctx) => SafeArea(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const SizedBox(height: 10),
              Container(
                  width: 42, height: 4,
                  decoration: BoxDecoration(
                      color: ctx.muted.withValues(alpha: .4),
                      borderRadius: BorderRadius.circular(4))),
              const SizedBox(height: 10),
              ListTile(
                  leading: const Icon(Icons.photo_library_outlined,
                      color: C.accent),
                  title: const Text('ជ្រើសរើសពីវិចិត្រសាល'),
                  onTap: () {
                    Navigator.pop(ctx);
                    _pickAvatar(ImageSource.gallery);
                  }),
              if (!kIsWeb)
                ListTile(
                    leading: const Icon(Icons.photo_camera_outlined,
                        color: C.accent),
                    title: const Text('ថតរូប'),
                    onTap: () {
                      Navigator.pop(ctx);
                      _pickAvatar(ImageSource.camera);
                    }),
              if (bank.userAvatar != null)
                ListTile(
                    leading: const Icon(Icons.delete_outline,
                        color: C.accentRed),
                    title: const Text('លុបរូបភាព'),
                    onTap: () {
                      Navigator.pop(ctx);
                      _removeAvatar();
                    }),
              const SizedBox(height: 10),
            ])));
  }

  String _genderLabel(String g) => switch (g) {
        'male' => 'ប្រុស',
        'female' => 'ស្រី',
        'other' => 'ផ្សេងៗ',
        _ => '—',
      };

  Future<void> _editInfo() async {
    final saved =
        await push(context, const AccountSetupScreen(editMode: true));
    if (!mounted) return;
    if (saved == true) toast(context, 'បានធ្វើបច្ចុប្បន្នភាពព័ត៌មាន');
  }

  Widget _profileHero(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: AuraGrad.brand,
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
                color: C.brandStart.withValues(alpha: 0.35),
                blurRadius: 24,
                offset: const Offset(0, 10)),
          ],
        ),
        child: Row(children: [
          UserAvatar(
              radius: 32,
              busy: _uploading,
              onTap: _uploading ? null : _showAvatarSheet),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Flexible(
                    child: Text(
                        bank.userName.isEmpty ? 'អ្នកប្រើ' : bank.userName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w800)),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: _editInfo,
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.16),
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: Colors.white.withValues(alpha: 0.3)),
                      ),
                      child: const Icon(Icons.edit_rounded,
                          size: 14, color: Colors.white),
                    ),
                  ),
                ]),
                const SizedBox(height: 4),
                Text(bank.userEmail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.72),
                        fontSize: 11.5)),
                const SizedBox(height: 10),
                Row(children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          colors: [Color(0xFFF5B83D), Color(0xFFE0A020)]),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text('VIP',
                        style: TextStyle(
                            color: Color(0xFF3A2A00),
                            fontSize: 9.5,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 0.6)),
                  ),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text('ចុចលើរូបភាពដើម្បីប្តូរ',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.55),
                            fontSize: 10.5)),
                  ),
                ]),
              ],
            ),
          ),
        ]),
      );

  Widget _guestHero(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: AuraGrad.brand,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(children: [
          const Icon(Icons.person_outline_rounded,
              color: Colors.white, size: 40),
          const SizedBox(height: 12),
          const Text('អ្នកកំពុងរកមើលជាភ្ញៀវ',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 16.5,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text('ចូលដើម្បីប្រើមុខងារទាំងអស់',
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.72),
                  fontSize: 12)),
          const SizedBox(height: 16),
          GooglePillButton(
              label: 'ចូល ឬបង្កើតគណនី',
              onPressed: () {
                Navigator.of(context).pop();
                push(context, const LoginScreen());
              }),
        ]),
      );

  Widget _infoCard(BuildContext context) => NeuBox(
        inset: true,
        padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
        child: Column(children: [
          InfoRow('ទូរស័ព្ទ',
              bank.userPhone.isEmpty ? '—' : bank.userPhone),
          InfoRow('អ៊ីមែល', bank.userEmail),
          InfoRow('អាយុ',
              bank.userAge == null ? '—' : '${bank.userAge} ឆ្នាំ'),
          InfoRow('ភេទ', _genderLabel(bank.userGender)),
          InfoRow('អាសយដ្ឋាន',
              bank.userAddress.isEmpty ? '—' : bank.userAddress),
        ]),
      );

  Widget _menuOption(
    BuildContext context, {
    required IconData icon,
    required Color tint,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) =>
      Container(
        decoration: BoxDecoration(
          color: context.card,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: context.border, width: 0.8),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [
                      tint.withValues(alpha: 0.22),
                      tint.withValues(alpha: 0.10),
                    ]),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(icon, color: tint, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                              color: context.ink)),
                      const SizedBox(height: 3),
                      Text(subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 11.5, color: context.muted)),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded,
                    color: context.muted, size: 20),
              ]),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: context.bg,
        body: SafeArea(
          child: Column(children: [
            Expanded(
              child: RefreshIndicator(
                color: C.accent,
                onRefresh: bank.refreshAll,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(18, 10, 18, 18),
                  children: [
                    Row(children: [
                      Text('ប្រវត្តិរូប',
                          style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              color: context.ink)),
                      const Spacer(),
                      _DrawerIconButton(
                          icon: Icons.close_rounded,
                          onTap: () => Navigator.of(context).pop()),
                    ]),
                    const SizedBox(height: 16),
                    if (bank.guest) _guestHero(context) else ...[
                      _profileHero(context),
                      const SizedBox(height: 14),
                      _infoCard(context),
                    ],
                    const SizedBox(height: 22),
                    Text('ការកំណត់',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.6,
                            color: context.muted)),
                    const SizedBox(height: 10),
                    _menuOption(
                      context,
                      icon: Icons.support_agent_rounded,
                      tint: C.accentGreen,
                      title: 'ជំនួយ និងគាំទ្រ',
                      subtitle: 'Help and Support',
                      onTap: () => push(context, const HelpSupportScreen()),
                    ),
                    const SizedBox(height: 10),
                    _menuOption(
                      context,
                      icon: Icons.shield_outlined,
                      tint: C.accent,
                      title: 'ការកំណត់ និងឯកជនភាព',
                      subtitle: 'Setting and Privacy',
                      onTap: () =>
                          push(context, const SettingPrivacyScreen()),
                    ),
                    const SizedBox(height: 26),
                  ],
                ),
              ),
            ),
          ]),
        ),
      );
}

// ============================================================================
//  HISTORY
// ============================================================================
class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});
  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _searchCtrl = TextEditingController();
  List<Tx> _results = [];
  bool _loading = false;
  int _filter = 0;

  @override
  void initState() {
    super.initState();
    _results = bank.txs;
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    setState(() => _loading = true);
    try {
      final r = await bank.searchTransactions(
        q: _searchCtrl.text.trim(),
        isExpense: _filter == 0 ? null : _filter == 2,
      );
      if (mounted) setState(() => _results = r);
    } catch (_) {
      if (mounted) setState(() => _results = []);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('ប្រវត្តិ'), actions: [
          IconButton(
              icon: const Icon(Icons.picture_as_pdf),
              onPressed: () async {
                try { await PdfService.exportStatement(); }
                catch (e) {
                  if (context.mounted) {
                    toast(context, 'PDF error', error: true);
                  }
                }
              }),
        ]),
        body: Column(children: [
          Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: NeuField(controller: _searchCtrl,
                  label: 'ស្វែងរក...', icon: Icons.search,
                  onChanged: (_) => _search())),
          SizedBox(height: 40, child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final e in ['ទាំងអស់', 'ចំណូល', 'ចំណាយ'].asMap().entries)
                  Padding(padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                          label: Text(e.value,
                              style: const TextStyle(fontSize: 12)),
                          selected: _filter == e.key,
                          onSelected: (_) {
                            setState(() => _filter = e.key);
                            _search();
                          })),
              ])),
          Expanded(
            child: RefreshIndicator(
              color: C.accent,
              onRefresh: () async {
                await bank.refreshAll();
                await _search();
              },
              child: _loading
                  ? const Center(child: CircularProgressIndicator(color: C.accent))
                  : _results.isEmpty
                      ? ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          children: [
                            const SizedBox(height: 180),
                            Center(child: Text('រកមិនឃើញ',
                                style: TextStyle(color: context.muted))),
                          ])
                      : ListView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                          children: [
                            Padding(padding: const EdgeInsets.only(bottom: 10),
                                child: Text('${_results.length} ប្រតិបត្តិការ',
                                    style: TextStyle(fontSize: 12,
                                        color: context.muted,
                                        fontWeight: FontWeight.w600))),
                            for (final t in _results) TxTile(t),
                          ]),
            ),
          ),
        ]),
      );
}

// ============================================================================
//  NOTIFICATIONS
// ============================================================================
// ============================================================================
//  NOTIF BANK AVATAR  —  logo ធនាគារ + ផ្កាយ "រកឃើញដោយស្វ័យប្រវត្តិ"
// ============================================================================
class _NotifBankAvatar extends StatelessWidget {
  final String code;
  const _NotifBankAvatar({required this.code});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 44, height: 44,
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.center,
            children: [
          BankLogo(code: code, size: 42),
          Positioned(
            right: -2, bottom: -2,
            child: Container(
              width: 17, height: 17,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                    colors: [C.accentGold, Color(0xFFE0A93B)],
                    begin: Alignment.topLeft, end: Alignment.bottomRight),
                border: Border.all(color: Colors.white, width: 1.4),
                boxShadow: [BoxShadow(
                    color: C.accentGold.withValues(alpha: 0.45),
                    blurRadius: 6)],
              ),
              child: const Icon(Icons.auto_awesome_rounded,
                  size: 9, color: Colors.white),
            ),
          ),
        ]),
      );
}

class NotificationScreen extends StatefulWidget {
  const NotificationScreen({super.key});
  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

String _notifClock(DateTime t) {
  final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
  final m = t.minute.toString().padLeft(2, '0');
  return '$h:$m ${t.hour >= 12 ? 'PM' : 'AM'}';
}

class _NotificationScreenState extends State<NotificationScreen> {
  bool _notifEnabled = true;
  String _filter = 'all'; // all | unread | transfer

  @override
  void initState() {
    super.initState();
    // ផ្ទុកបញ្ជីធនាគារ → ស្គាល់ឈ្មោះក្នុងសារ ដើម្បីបង្ហាញ logo
    bank.ensureRails();
    _checkNotifPermission();
  }

  Future<void> _checkNotifPermission() async {
    if (kIsWeb) return;
    try {
      final s = await Permission.notification.status;
      if (mounted) setState(() => _notifEnabled = s.isGranted);
    } catch (_) {}
  }

  Future<void> _enableNotif() async {
    try {
      final s = await Permission.notification.request();
      if (s.isGranted) {
        await _checkNotifPermission();
        NotificationService.showLocal('Aura Bank', 'ការជូនដំណឹងត្រូវបានបើកដំណើរការ ✅');
      } else {
        await openAppSettings();
      }
    } catch (_) {}
  }

  Widget _notifBlockedBanner() => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: C.accentGold.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: C.accentGold.withValues(alpha: 0.5)),
        ),
        child: Row(children: [
          const Icon(Icons.notifications_off_rounded, color: C.accentGold),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'ការជូនដំណឹងត្រូវបានបិទ — បើកវាដើម្បីទទួលដំណឹងរាល់ប្រតិបត្តិការ',
              style: TextStyle(fontSize: 12, color: context.ink),
            ),
          ),
          TextButton(
            onPressed: _enableNotif,
            child: const Text('បើក', style: TextStyle(color: C.accentGold)),
          ),
        ]),
      );

  Future<void> _openDetail(AppNotif n) async {
    HapticFeedback.selectionClick();
    bank.markNotifRead(n);
    await Navigator.of(context).push(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 340),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, __, ___) => _NotificationDetailScreen(notif: n),
      transitionsBuilder: (_, a, __, c) {
        final cu = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
        return FadeTransition(
            opacity: cu,
            child: SlideTransition(
                position: Tween(begin: const Offset(0, .045), end: Offset.zero)
                    .animate(cu),
                child: c));
      },
    ));
  }

  // ── header ──
  Widget _statPill(String text, IconData icon, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: .13),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: Colors.white.withValues(alpha: .16)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 11, color: color),
          const SizedBox(width: 5),
          Text(text,
              style: const TextStyle(
                  fontSize: 10.5,
                  color: Colors.white,
                  fontWeight: FontWeight.w700)),
        ]),
      );

  Widget _filterChip(String key, String label) {
    final active = _filter == key;
    return GestureDetector(
      onTap: () {
        if (_filter == key) return;
        HapticFeedback.selectionClick();
        setState(() => _filter = key);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: active ? Colors.white : Colors.white.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
              color:
                  active ? Colors.white : Colors.white.withValues(alpha: .20)),
          boxShadow: active
              ? [
                  BoxShadow(
                      color: Colors.black.withValues(alpha: .18),
                      blurRadius: 12,
                      offset: const Offset(0, 4))
                ]
              : null,
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: active ? const Color(0xFF044466) : Colors.white)),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final unread = bank.unread;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1271A2), Color(0xFF0A5A87), Color(0xFF053A5C)],
        ),
        boxShadow: [
          BoxShadow(
              color: C.accent.withValues(alpha: .32),
              blurRadius: 30,
              offset: const Offset(0, 14))
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(children: [
          Positioned(
              right: -40,
              top: -60,
              child: Container(
                  width: 160,
                  height: 160,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: .07)))),
          Positioned(
              right: 30,
              bottom: -70,
              child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: C.accentGold.withValues(alpha: .14)))),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 14, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  if (Navigator.of(context).canPop()) ...[
                    GestureDetector(
                      onTap: () => Navigator.of(context).maybePop(),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: Colors.white.withValues(alpha: .14),
                          border: Border.all(
                              color: Colors.white.withValues(alpha: .24)),
                        ),
                        child: const Icon(Icons.arrow_back_ios_new_rounded,
                            color: Colors.white, size: 15),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(15),
                      color: Colors.white.withValues(alpha: .16),
                      border: Border.all(
                          color: Colors.white.withValues(alpha: .28)),
                    ),
                    child: const Icon(Icons.notifications_active_rounded,
                        color: Colors.white, size: 23),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('ជូនដំណឹង',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 22,
                                fontWeight: FontWeight.w800,
                                height: 1.15)),
                        const SizedBox(height: 2),
                        Text('សារ និងការជូនដំណឹងទាំងអស់ពី Aura Bank',
                            style: TextStyle(
                                color: Colors.white.withValues(alpha: .72),
                                fontSize: 11)),
                      ],
                    ),
                  ),
                  Tooltip(
                    message: 'អានទាំងអស់',
                    child: GestureDetector(
                      onTap: unread == 0
                          ? null
                          : () async {
                              HapticFeedback.mediumImpact();
                              try {
                                await bank.markRead();
                              } catch (_) {}
                            },
                      child: AnimatedOpacity(
                        duration: const Duration(milliseconds: 220),
                        opacity: unread == 0 ? .35 : 1,
                        child: Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: .14),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color: Colors.white.withValues(alpha: .2)),
                          ),
                          child: const Icon(Icons.done_all_rounded,
                              color: Colors.white, size: 19),
                        ),
                      ),
                    ),
                  ),
                ]),
                const SizedBox(height: 14),
                Row(children: [
                  _statPill('$unread ថ្មី', Icons.fiber_manual_record_rounded,
                      C.accentGold),
                  const SizedBox(width: 8),
                  _statPill('${bank.notifs.length} សារសរុប',
                      Icons.inbox_rounded, Colors.white70),
                ]),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    _filterChip('all', 'ទាំងអស់'),
                    const SizedBox(width: 7),
                    _filterChip('unread', 'មិនទាន់អាន'),
                    const SizedBox(width: 7),
                    _filterChip('transfer', 'ផ្ទេរប្រាក់'),
                  ]),
                ),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  Widget _groupHeader(BuildContext context, String label, int count) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 8),
        child: Row(children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
                color: C.accent,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                      color: C.accent.withValues(alpha: .6), blurRadius: 8)
                ]),
          ),
          const SizedBox(width: 8),
          Text(label,
              style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color: context.ink)),
          const SizedBox(width: 7),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
            decoration: BoxDecoration(
                color: context.border, borderRadius: BorderRadius.circular(999)),
            child: Text('$count',
                style: TextStyle(
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                    color: context.muted)),
          ),
        ]),
      );

  Widget _emptyState(BuildContext context) {
    final title = _filter == 'unread'
        ? 'អានសារទាំងអស់ហើយ'
        : _filter == 'transfer'
            ? 'មិនមានសារផ្ទេរប្រាក់'
            : 'មិនមានសារនៅឡើយ';
    final sub = _filter == 'all'
        ? 'សារថ្មីៗពីធនាគារនឹងបង្ហាញនៅទីនេះ'
        : 'ជ្រើសរើស “ទាំងអស់” ដើម្បីមើលសារទាំងអស់';
    return Padding(
      padding: const EdgeInsets.only(top: 54),
      child: Column(children: [
        Container(
          width: 90,
          height: 90,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                C.accent.withValues(alpha: .22),
                C.accentPurple.withValues(alpha: .16)
              ],
            ),
            border:
                Border.all(color: C.accent.withValues(alpha: .3), width: 1.4),
            boxShadow: [
              BoxShadow(
                  color: C.accent.withValues(alpha: .18), blurRadius: 30)
            ],
          ),
          child: const Icon(Icons.mark_email_read_rounded,
              size: 38, color: C.accent),
        ),
        const SizedBox(height: 18),
        Text(title,
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: context.ink)),
        const SizedBox(height: 5),
        Text(sub,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11.5, color: context.muted)),
        const SizedBox(height: 22),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: context.card,
            border: Border.all(color: context.border),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.swipe_rounded, size: 13, color: context.muted),
            const SizedBox(width: 6),
            Text('អូសឆ្វេង = លុប · អូសស្ដាំ = លម្អិត',
                style: TextStyle(fontSize: 10, color: context.muted)),
          ]),
        ),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) => sb(() => Scaffold(
        body: SafeArea(
          bottom: false,
          child: Column(children: [
            _header(context),
            Expanded(
              child: Builder(builder: (context) {
                final items = bank.notifs.where((n) {
                  if (_filter == 'unread') return !n.read;
                  if (_filter == 'transfer') return n.isTransferMessage;
                  return true;
                }).toList();
                final groups = <String, List<AppNotif>>{};
                for (final n in items) {
                  groups.putIfAbsent(dayLabel(n.time), () => []).add(n);
                }
                return RefreshIndicator(
                  color: C.accent,
                  onRefresh: bank.refreshAll,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 30),
                    children: [
                      if (!_notifEnabled) _notifBlockedBanner(),
                      if (items.isEmpty)
                        _emptyState(context)
                      else
                        for (final g in groups.entries) ...[
                          _groupHeader(context, g.key, g.value.length),
                          for (final n in g.value)
                            _NotifSwipeRow(
                              key: ValueKey(n.id),
                              notif: n,
                              onOpen: () => _openDetail(n),
                              onDelete: () => bank.deleteNotif(n),
                            ),
                        ],
                    ],
                  ),
                );
              }),
            ),
          ]),
        ),
      ));
}

// ── ជួរសារ: អូសឆ្វេងលុប (animation) · អូសស្ដាំ/ចុច → លម្អិត ──
class _NotifSwipeRow extends StatefulWidget {
  final AppNotif notif;
  final VoidCallback onOpen;
  final Future<void> Function() onDelete;
  const _NotifSwipeRow({
    super.key,
    required this.notif,
    required this.onOpen,
    required this.onDelete,
  });
  @override
  State<_NotifSwipeRow> createState() => _NotifSwipeRowState();
}

class _NotifSwipeRowState extends State<_NotifSwipeRow>
    with TickerProviderStateMixin {
  late final AnimationController _snap =
      AnimationController.unbounded(vsync: this)
        ..addListener(() {
          if (mounted && !_deleting) setState(() => _dx = _snap.value);
        });
  late final AnimationController _exit =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 360));

  double _dx = 0;
  bool _deleting = false;
  bool _openLock = false;

  static const _deleteAt = 74.0;
  static const _detailAt = 58.0;
  static const _maxPull = 120.0;

  @override
  void dispose() {
    _snap.dispose();
    _exit.dispose();
    super.dispose();
  }

  void _onStart(DragStartDetails _) {
    if (_deleting) return;
    _openLock = false;
    _snap.stop();
  }

  void _onUpdate(DragUpdateDetails d) {
    if (_deleting) return;
    final next = (_dx + d.delta.dx).clamp(-_maxPull, _maxPull);
    setState(() => _dx = next.toDouble());
  }

  Future<void> _onEnd(DragEndDetails d) async {
    if (_deleting) return;
    final v = d.velocity.pixelsPerSecond.dx;
    if (_dx <= -_deleteAt || v < -800) {
      await _runDelete();
      return;
    }
    if (_dx >= _detailAt || v > 800) {
      await _snapTo(0);
      if (!mounted || _openLock) return;
      _openLock = true;
      widget.onOpen();
      return;
    }
    await _snapTo(0);
  }

  Future<void> _snapTo(double target) async {
    _snap.value = _dx;
    try {
      await _snap.animateTo(target,
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic);
    } catch (_) {}
  }

  Future<void> _runDelete() async {
    if (_deleting) return;
    HapticFeedback.mediumImpact();
    setState(() => _deleting = true);
    try {
      await _exit.forward();
    } catch (_) {}
    await widget.onDelete();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.notif;
    final unread = !n.read;
    final bankLogo = n.bankLogoCode;
    final width = MediaQuery.of(context).size.width;

    final detailOpacity =
        (_dx > 0 ? _dx / 56 : 0.0).clamp(0.0, 1.0).toDouble();
    final deleteOpacity =
        (_dx < 0 ? -_dx / 56 : 0.0).clamp(0.0, 1.0).toDouble();
    final cardStart = unread
        ? Color.alphaBlend(C.accent.withValues(alpha: .17), context.card)
        : context.card;

    final badge = _typeBadge(n);

    final card = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [cardStart, context.card],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color: unread
                ? C.accent.withValues(alpha: .45)
                : context.border),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: context.isDark ? .18 : .05),
              blurRadius: 14,
              offset: const Offset(0, 6))
        ],
      ),
      padding: const EdgeInsets.all(13),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (bankLogo == null)
          _NotifIconTile(notif: n)
        else
          _NotifBankAvatar(code: bankLogo),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Expanded(
                  child: Text(n.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 13.2,
                          fontWeight:
                              unread ? FontWeight.w800 : FontWeight.w700,
                          color: context.ink)),
                ),
                if (unread) ...[
                  const SizedBox(width: 6),
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: C.accent,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                            color: C.accent.withValues(alpha: .65),
                            blurRadius: 7)
                      ],
                    ),
                  ),
                ],
              ]),
              const SizedBox(height: 3),
              Text(n.body,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 11.6, height: 1.4, color: context.muted)),
              const SizedBox(height: 8),
              Row(children: [
                Icon(Icons.schedule_rounded, size: 11, color: context.muted),
                const SizedBox(width: 4),
                Text(_notifClock(n.time),
                    style: TextStyle(
                        fontSize: 9.8,
                        fontWeight: FontWeight.w500,
                        color: context.muted)),
                if (bankLogo != null && n.bankLogoName != null) ...[
                  const SizedBox(width: 7),
                  Flexible(
                    child: Text(n.bankLogoName!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 9.8,
                            fontWeight: FontWeight.w700,
                            color: C.accent)),
                  ),
                ],
                const Spacer(),
                badge,
              ]),
            ],
          ),
        ),
        const SizedBox(width: 6),
        Padding(
          padding: const EdgeInsets.only(top: 11),
          child: Icon(Icons.chevron_right_rounded,
              size: 18, color: context.muted.withValues(alpha: .8)),
        ),
      ]),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AnimatedBuilder(
        animation: _exit,
        builder: (context, child) {
          final t = _exit.value;
          final slide = _dx - (_deleting ? width * t : 0);
          return SizeTransition(
            sizeFactor: Tween<double>(begin: 1, end: 0).animate(
                CurvedAnimation(
                    parent: _exit,
                    curve: const Interval(.55, 1, curve: Curves.easeInOutCubic))),
            axisAlignment: -1,
            child: Opacity(
              opacity: (1 - t).clamp(0.0, 1.0).toDouble(),
              child: Transform.translate(
                  offset: Offset(slide, 0), child: child),
            ),
          );
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: _onStart,
          onHorizontalDragUpdate: _onUpdate,
          onHorizontalDragEnd: _onEnd,
          onTap: _deleting ? null : widget.onOpen,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Stack(children: [
              Positioned.fill(
                child: Row(children: [
                  Expanded(
                    child: Container(
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF2A8BC9), Color(0xFF0A5A87)],
                        ),
                      ),
                      child: Opacity(
                        opacity: detailOpacity,
                        child: Row(mainAxisSize: MainAxisSize.min, children: const [
                          Icon(Icons.article_rounded,
                              color: Colors.white, size: 21),
                          SizedBox(width: 7),
                          Text('លម្អិត',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800)),
                        ]),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFFE05252), Color(0xFFB3261E)],
                        ),
                      ),
                      child: Opacity(
                        opacity: deleteOpacity,
                        child: Row(mainAxisSize: MainAxisSize.min, children: const [
                          Text('លុប',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800)),
                          SizedBox(width: 7),
                          Icon(Icons.delete_outline_rounded,
                              color: Colors.white, size: 21),
                        ]),
                      ),
                    ),
                  ),
                ]),
              ),
              card,
            ]),
          ),
        ),
      ),
    );
  }

  Widget _typeBadge(AppNotif n) {
    String label;
    Color color;
    if (n.isReversalNotice) {
      label = 'ដកវិញ';
      color = C.accentRed;
    } else if (n.isTransferIn) {
      label = 'ប្រាក់ចូល';
      color = C.accentGreen;
    } else if (n.isTransferOut) {
      label = 'ផ្ទេរចេញ';
      color = C.accent;
    } else {
      label = 'ធនាគារ';
      color = C.accentPurple;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .14),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: .35)),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 8.8, fontWeight: FontWeight.w800, color: color)),
    );
  }
}

class _NotifIconTile extends StatelessWidget {
  final AppNotif notif;
  const _NotifIconTile({required this.notif});

  @override
  Widget build(BuildContext context) {
    final colors = notif.isReversalNotice
        ? const [Color(0xFFF87171), Color(0xFFDC2626)]
        : notif.isTransferIn
            ? const [Color(0xFF34D399), Color(0xFF0E9F6E)]
            : notif.isTransferOut
                ? const [Color(0xFF3B9AD9), Color(0xFF0A5A87)]
                : const [Color(0xFF7C8CF8), Color(0xFF3B9AD9)];
    return Container(
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: colors),
        boxShadow: [
          BoxShadow(
              color: colors.first.withValues(alpha: .32),
              blurRadius: 10,
              offset: const Offset(0, 4))
        ],
      ),
      child: Icon(notif.icon, color: Colors.white, size: 21),
    );
  }
}

// ── ផ្ទាំងលម្អិតសារ (ចុច/អូសស្ដាំ) ──
class _NotificationDetailScreen extends StatefulWidget {
  final AppNotif notif;
  const _NotificationDetailScreen({required this.notif});
  @override
  State<_NotificationDetailScreen> createState() =>
      _NotificationDetailScreenState();
}

class _NotificationDetailScreenState extends State<_NotificationDetailScreen> {
  AppNotif get n => widget.notif;

  List<Color> get _heroColors {
    if (n.isReversalNotice) {
      return const [Color(0xFFF59E0B), Color(0xFFDC2626), Color(0xFF7F1D1D)];
    }
    if (n.isTransferIn) {
      return const [Color(0xFF10B981), Color(0xFF0E7490), Color(0xFF064E3B)];
    }
    if (n.isTransferOut) {
      return const [Color(0xFF3B9AD9), Color(0xFF0A5A87), Color(0xFF033553)];
    }
    return const [Color(0xFF7C8CF8), Color(0xFF3B9AD9), Color(0xFF044466)];
  }

  String get _typeLabel {
    if (n.isReversalNotice) return 'បដិសេធ / ដកប្រាក់វិញ';
    if (n.isTransferIn) return 'ប្រាក់ចូល';
    if (n.isTransferOut) return 'ផ្ទេរប្រាក់ចេញ';
    return 'ការជូនដំណឹងពីធនាគារ';
  }

  void _openReceipt() {
    final amt = n.transferAmount;
    if (amt == null) return;
    final outgoing = n.isTransferOut;
    final reversed = n.isReversalNotice;
    final name = outgoing ? n.transferRecipient : n.transferSender;
    final action = name == null
        ? null
        : (outgoing ? 'បានផ្ទេរទៅ $name' : 'បានទទួលពី $name');
    Navigator.of(context).push(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, __, ___) => ReceiptScreen(
        title: n.title,
        amount: amt,
        ref: n.transferRef,
        when: n.time,
        appBarTitle: 'សារប្រតិបត្តិការ',
        actionText: reversed && action != null ? '$action · ដកវិញ' : action,
        bankCode: n.bankLogoCode,
        incoming: !outgoing,
        senderName: outgoing ? null : name,
        flowBankCode: reversed ? (n.bankLogoCode ?? 'AURA') : null,
        flowRecipient: reversed && outgoing ? name : null,
        flowStatus: reversed ? 'rejected' : 'success',
      ),
      transitionsBuilder: (_, a, __, c) => FadeTransition(
          opacity: CurvedAnimation(parent: a, curve: Curves.easeOutCubic),
          child: c),
    ));
  }

  void _primaryAction() {
    if (n.isTransferMessage) {
      _openReceipt();
    } else if (n.isReversalNotice) {
      Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const KycVerificationScreen()));
    } else {
      Navigator.of(context).pop();
    }
  }

  String get _primaryLabel => n.isTransferMessage
      ? 'មើលបង្កាន់ដៃ'
      : n.isReversalNotice
          ? 'ផ្ទៀងផ្ទាត់អត្តសញ្ញាណ'
          : 'យល់ហើយ';

  IconData get _primaryIcon => n.isTransferMessage
      ? Icons.receipt_long_rounded
      : n.isReversalNotice
          ? Icons.verified_user_rounded
          : Icons.check_circle_outline_rounded;

  Widget _infoRow(
      BuildContext context, IconData icon, String label, Widget value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
              color: C.accent.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(9)),
          child: Icon(icon, size: 15, color: C.accent),
        ),
        const SizedBox(width: 11),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label,
                style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: context.muted)),
            const SizedBox(height: 1),
            value,
          ]),
        ),
      ]),
    );
  }

  Widget _valueText(BuildContext context, String text) => Text(text,
      style: TextStyle(
          fontSize: 12.5, fontWeight: FontWeight.w700, color: context.ink));

  @override
  Widget build(BuildContext context) {
    final colors = _heroColors;
    final amt = n.transferAmount;
    final counterpart = n.isTransferOut
        ? n.transferRecipient
        : n.isTransferIn
            ? n.transferSender
            : null;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 4, 16, 2),
            child: Row(children: [
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.arrow_back_ios_new_rounded,
                    size: 19, color: context.ink),
                tooltip: 'ត្រឡប់ក្រោយ',
              ),
              Expanded(
                child: Text('ព័ត៌មានលម្អិត',
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: context.ink)),
              ),
            ]),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
              children: [
                // ── hero ──
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(26),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: colors,
                    ),
                    boxShadow: [
                      BoxShadow(
                          color: colors.first.withValues(alpha: .34),
                          blurRadius: 28,
                          offset: const Offset(0, 14))
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(26),
                    child: Stack(children: [
                      Positioned(
                          right: -46,
                          top: -54,
                          child: Container(
                              width: 170,
                              height: 170,
                              decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color:
                                      Colors.white.withValues(alpha: .09)))),
                      Positioned(
                          left: -30,
                          bottom: -60,
                          child: Container(
                              width: 130,
                              height: 130,
                              decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color:
                                      Colors.black.withValues(alpha: .12)))),
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              if (n.bankLogoCode != null)
                                _NotifBankAvatar(code: n.bankLogoCode!)
                              else
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(15),
                                    color:
                                        Colors.white.withValues(alpha: .18),
                                    border: Border.all(
                                        color: Colors.white
                                            .withValues(alpha: .3)),
                                  ),
                                  child: Icon(n.icon,
                                      color: Colors.white, size: 24),
                                ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(_typeLabel.toUpperCase(),
                                        style: TextStyle(
                                            color: Colors.white
                                                .withValues(alpha: .78),
                                            fontSize: 9.5,
                                            letterSpacing: 1.2,
                                            fontWeight: FontWeight.w800)),
                                    const SizedBox(height: 2),
                                    Text(khDateLong(n.time) +
                                        ' · ' +
                                        khClock(n.time),
                                        style: TextStyle(
                                            color: Colors.white
                                                .withValues(alpha: .92),
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600)),
                                  ],
                                ),
                              ),
                            ]),
                            const SizedBox(height: 16),
                            Text(n.title,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                    height: 1.3)),
                            if (amt != null) ...[
                              const SizedBox(height: 14),
                              Text(
                                '${n.isTransferOut ? '−' : '+'}${money(amt)}',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 34,
                                    fontWeight: FontWeight.w900,
                                    height: 1.05,
                                    letterSpacing: .4),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                  n.isTransferOut
                                      ? 'ទឹកប្រាក់ផ្ទេរចេញ'
                                      : 'ទឹកប្រាក់ទទួលបាន',
                                  style: TextStyle(
                                      color: Colors.white
                                          .withValues(alpha: .72),
                                      fontSize: 11)),
                            ],
                          ],
                        ),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 14),

                // ── សារ ──
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: context.card,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: context.border),
                  ),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          Icon(Icons.chat_bubble_outline_rounded,
                              size: 15, color: C.accent),
                          const SizedBox(width: 7),
                          Text('សារ',
                              style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: context.muted)),
                        ]),
                        const SizedBox(height: 10),
                        SelectableText(Lang.tr(n.body),
                            style: TextStyle(
                                fontSize: 13.5,
                                height: 1.7,
                                color: context.ink)),
                      ]),
                ),
                const SizedBox(height: 12),

                // ── ព័ត៌មាន ──
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 6),
                  decoration: BoxDecoration(
                    color: context.card,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: context.border),
                  ),
                  child: Column(children: [
                    _infoRow(
                        context, Icons.bolt_rounded, 'ប្រភេទ', _valueText(context, _typeLabel)),
                    if (counterpart != null)
                      _infoRow(context, Icons.swap_horiz_rounded,
                          n.isTransferOut ? 'អ្នកទទួល' : 'អ្នកផ្ញើ',
                          _valueText(context, counterpart)),
                    if (n.bankLogoName != null)
                      _infoRow(context, Icons.account_balance_rounded, 'ធនាគារ',
                          _valueText(context, n.bankLogoName!)),
                    if (n.isTransferMessage)
                      _infoRow(context, Icons.tag_rounded, 'លេខយោង',
                          _valueText(context, n.transferRef)),
                    _infoRow(context, Icons.calendar_today_rounded, 'កាលបរិច្ឆេទ',
                        _valueText(context, khDateLong(n.time))),
                    _infoRow(
                        context,
                        Icons.mark_email_read_rounded,
                        'ស្ថានភាព',
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.only(top: 2),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: (n.read ? C.accentGreen : C.accent)
                                  .withValues(alpha: .14),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(n.read ? 'បានអាន' : 'ថ្មី',
                                style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: n.read
                                        ? C.accentGreen
                                        : C.accent)),
                          ),
                        )),
                  ]),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: _primaryAction,
                    icon: Icon(_primaryIcon, size: 19),
                    label: Text(_primaryLabel,
                        style: const TextStyle(
                            fontSize: 14.5, fontWeight: FontWeight.w800)),
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Center(
                  child: Text('អូសទៅឆ្វេងលើសារ ដើម្បីលុបចេញពីបញ្ជី',
                      style:
                          TextStyle(fontSize: 10, color: context.muted)),
                ),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

// ============================================================================
//  QR / KHQR  —  Full-screen ABA-style scanner + Receive tab
// ============================================================================
// ============================================================================
//  QrPayScreen — ទូទាត់តាម QR (full-screen, keypad)
// ============================================================================
/// suffix ក្នុង account ID (`012345678@abaa`) → ធនាគារ
const _qrBankSuffix = <String, String>{
  'aba': 'ABA', 'abaa': 'ABA',
  'acleda': 'ACLEDA', 'aclb': 'ACLEDA',
  'canadia': 'CANADIA', 'cana': 'CANADIA',
  'wing': 'WING', 'wingb': 'WING',
  'juntuor': 'JUNTUOR', 'jtrust': 'JUNTUOR',
  'lyf': 'LYF',
  'chipmong': 'CHIPMONG', 'cmb': 'CHIPMONG', 'cmpb': 'CHIPMONG',
  'sathapana': 'SATHAPANA', 'sathapanab': 'SATHAPANA', 'spn': 'SATHAPANA',
  'vattanac': 'VATTANAC', 'vattanacb': 'VATTANAC', 'vtb': 'VATTANAC',
  'cpb': 'CPB', 'cpbank': 'CPB', 'cambodiapostbank': 'CPB',
  'ppcbank': 'PPCBANK', 'ppcb': 'PPCBANK',
  'hattha': 'HATTHA', 'hatthab': 'HATTHA', 'htb': 'HATTHA',
  'maybank': 'MAYBANK', 'mbb': 'MAYBANK',
  'truemoney': 'TRUEMONEY', 'tmn': 'TRUEMONEY',
  'bakong': 'BAKONG', 'nbc': 'BAKONG',
};

/// TLV តូចៗក្នុង KHQR/EMVCo (tag 2 តួ + length 2 តួ + value)
class _TlvField {
  final String tag, value;
  const _TlvField(this.tag, this.value);
}

List<_TlvField> _emvTlv(String s) {
  final out = <_TlvField>[];
  var i = 0;
  while (i + 4 <= s.length) {
    final len = int.tryParse(s.substring(i + 2, i + 4));
    if (len == null) break;
    final start = i + 4;
    if (start + len > s.length) break;
    out.add(_TlvField(s.substring(i, i + 2), s.substring(start, start + len)));
    i = start + len;
  }
  return out;
}

String? _bankCodeFromAccount(String account) {
  final at = account.lastIndexOf('@');
  if (at < 0 || at == account.length - 1) return null;
  return _qrBankSuffix[account.substring(at + 1).toLowerCase()];
}

/// លេខកូដ Aura ខ្លី — ក្នុង KHQR (tag 62/05 `AURAxxxx`) ឬ URL អញ្ជើញ (`/join.html?c=`)
String? auraCodeFromQr(String raw) {
  final t = raw.trim();
  if (t.isEmpty) return null;
  final uri = Uri.tryParse(t);
  if (uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      uri.path.toLowerCase().endsWith('/join.html')) {
    final c = (uri.queryParameters['c'] ?? '').trim().toUpperCase();
    if (RegExp(r'^[A-Z0-9]{6,12}$').hasMatch(c)) return c;
  }
  if (t.startsWith('000201')) {
    for (final f in _emvTlv(t)) {
      if (f.tag != '62') continue;
      for (final s in _emvTlv(f.value)) {
        if (s.tag != '05') continue;
        final v = s.value.trim().toUpperCase();
        if (v.startsWith('AURA') && v.length > 4 && v.length <= 16) {
          return v.substring(4);
        }
      }
    }
  }
  return null;
}

/// កំណត់ធនាគារពី QR ភ្លាមៗនៅលើទូរសព្ទ (មិនរង់ចាំ server) ដើម្បីបង្ហាញ logo
String? bankCodeFromQr(String raw) {
  final t = raw.trim();
  if (t.isEmpty) return null;
  if (auraCodeFromQr(t) != null) return 'AURA';
  if (RegExp(r'^aurabank://', caseSensitive: false).hasMatch(t)) return 'AURA';
  if (t.startsWith('{')) {
    try {
      final j = jsonDecode(t);
      if (j is Map) {
        final b = (j['bank'] ?? j['bank_code'] ?? j['bankCode'] ?? '')
            .toString().trim().toUpperCase();
        if (b.isNotEmpty) return b;
      }
    } catch (_) {}
  }
  final uri = Uri.tryParse(t);
  if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
    final b = (uri.queryParameters['bank'] ??
            uri.queryParameters['bank_code'] ?? '')
        .trim().toUpperCase();
    if (b.isNotEmpty) return b;
  }
  // KHQR: ធនាគារស្ថិតក្នុង Bakong ID (sub-tag 00) ឬ account (01/02)
  if (t.startsWith('000201')) {
    for (final f in _emvTlv(t)) {
      final n = int.tryParse(f.tag) ?? 0;
      if (n < 26 || n > 51) continue;
      for (final s in _emvTlv(f.value)) {
        if (s.tag != '00' && s.tag != '01' && s.tag != '02') continue;
        final code = _bankCodeFromAccount(s.value);
        if (code != null) return code;
      }
    }
  }
  // យក suffix វែងមុន — `@aba` អាចជាប់លេខ TLV នៅខាងក្រោយ (`@aba0108…`)
  final lower = t.toLowerCase();
  final keys = _qrBankSuffix.keys.toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  for (final k in keys) {
    if (lower.contains('@$k')) return _qrBankSuffix[k];
  }
  return null;
}

class QrPayScreen extends StatefulWidget {
  final String rawQr;
  const QrPayScreen({super.key, required this.rawQr});
  @override
  State<QrPayScreen> createState() => _QrPayScreenState();
}

class _QrPayScreenState extends State<QrPayScreen>
    with SingleTickerProviderStateMixin {
  final _acc = TextEditingController();
  String _amt = '';
  bool _obscure = false;
  bool _loading = true;
  bool _submitting = false;
  String? _loadError;

  String _name = '';
  String _bankName = '';
  String? _bankCode;
  late final String? _guessCode;
  String _recipientId = '';
  bool _external = false;
  Uint8List? _avatar;

  late final AnimationController _pulse = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1600))
    ..repeat(reverse: true);

  int get _cardId => bank.cards.isEmpty ? 0 : bank.cards.first.id;

  double? get _value => parseAmt(_amt);

  final _flow = _TransferFlowHandle();

  @override
  void initState() {
    super.initState();
    _bankCode = _guessCode = bankCodeFromQr(widget.rawQr);
    _load();
  }

  @override
  void dispose() {
    _flow.dispose();
    _pulse.dispose();
    _acc.dispose();
    super.dispose();
  }

  /// កាមេរ៉ាបិទរួច → ទំព័រនេះបង្ហាញ skeleton ខណៈទាញព័ត៌មានអ្នកទទួលពី server
  Future<void> _load() async {
    setState(() { _loading = true; _loadError = null; });
    final raw = widget.rawQr;
    final auraCode = auraCodeFromQr(raw);
    final u = Uri.tryParse(raw);
    final token = (u != null && u.scheme == 'aurabank' && u.host == 'pay')
        ? u.queryParameters['token']
        : null;
    var name = '';
    var account = '';
    String? bankCode;
    var bankName = '';
    var recipientId = '';
    var external = false;
    double? preset;
    Uint8List? avatar;
    try {
      if ((token != null && token.isNotEmpty) || auraCode != null) {
        final r = auraCode != null
            ? await ApiService.resolveQrCode(auraCode)
            : await ApiService.resolveQr(token!);
        if (!mounted) return;
        recipientId = (r['recipient_id'] ?? '').toString();
        name = (r['name'] ?? 'អ្នកទទួល').toString();
        account = (r['masked_account'] ?? '').toString();
        preset = (r['amount'] as num?)?.toDouble();
        avatar = decodeAvatarThumb(r['avatar_thumb']);
        bankCode = 'AURA';
        bankName = 'Aura Bank';
      } else {
        final info = await ApiService.inspectExternalQr(raw);
        if (!mounted) return;
        external = true;
        var code = (info['bank_code'] ?? 'OTHER').toString().toUpperCase();
        // server មិនស្គាល់ធនាគារ → ប្រើការកំណត់ពី QR នៅលើទូរសព្ទ
        if (code == 'OTHER' && _guessCode != null) code = _guessCode;
        await bank.ensureRails();
        if (!mounted) return;
        if (bank.rails.isNotEmpty && !bank.rails.any((r) => r.code == code)) {
          code = bank.rails.first.code;
        }
        for (final r in bank.rails) {
          if (r.code == code) bankName = r.name;
        }
        if (bankName.isEmpty) {
          bankName = (info['bank_name'] ?? code).toString();
        }
        final n = (info['name'] ?? '').toString().trim();
        bankCode = code;
        name = n.isEmpty ? 'អ្នកទទួល' : n;
        account = (info['account'] ?? '').toString();
        preset = (info['amount'] as num?)?.toDouble();
      }
    } on ApiException catch (e) {
      if (mounted) setState(() { _loading = false; _loadError = e.message; });
      return;
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = 'មិនអាចភ្ជាប់ទៅ server បានទេ';
        });
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _external = external;
      _recipientId = recipientId;
      _bankCode = bankCode;
      _bankName = bankName;
      _name = name;
      _acc.text = account;
      _amt = preset == null ? '' : preset.toStringAsFixed(2);
      _avatar = avatar;
      _loading = false;
    });
  }

  void _key(String k) {
    if (_submitting) return;
    setState(() {
      if (k == '⌫') {
        if (_amt.isNotEmpty) _amt = _amt.substring(0, _amt.length - 1);
        return;
      }
      if (k == '.') {
        if (_amt.contains('.')) return;
        _amt = _amt.isEmpty ? '0.' : '$_amt.';
        return;
      }
      if (_amt.contains('.')) {
        if (_amt.split('.').last.length >= 2) return;
      } else if (_amt.length >= 9) {
        return;
      }
      _amt = _amt == '0' ? k : _amt + k;
    });
  }

  Future<void> _pay() async {
    if (_submitting) return;
    final a = _value;
    if (a == null || a <= 0) {
      toast(context, 'សូមបញ្ចូលទឹកប្រាក់', error: true);
      return;
    }
    final acc = _acc.text.trim();
    if (acc.length < 3) {
      toast(context, 'សូមបញ្ចូលលេខគណនីអ្នកទទួល', error: true);
      return;
    }
    if (bank.cards.isEmpty) {
      toast(context, 'គ្មានគណនីសម្រាប់ទូទាត់', error: true);
      return;
    }
    if (_external) {
      await _payExternal(a, acc);
    } else {
      await _payAura(a);
    }
  }

  /// Aura → Aura តាម QR — បញ្ជាក់ OTP ហើយផ្ទេរភ្លាម
  Future<void> _payAura(double amt) async {
    final idem = ApiService.newIdempotencyKey();
    Future<Map<String, dynamic>> start() => ApiService.startP2pOtp(
        recipientId: _recipientId, cardId: _cardId, amount: amt);

    setState(() => _submitting = true);
    Map<String, dynamic> first;
    try {
      first = await start();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      toast(context, e.message, error: true);
      return;
    } catch (_) {
      if (!mounted) return;
      setState(() => _submitting = false);
      toast(context, 'Network error', error: true);
      return;
    }
    if (!mounted) return;
    setState(() => _submitting = false);

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context, isScrollControlled: true, showDragHandle: true,
      backgroundColor: context.card,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => _OtpSheet(
        initial: first,
        bankCode: 'AURA',
        bankName: 'Aura Bank',
        recipient: _name,
        account: _acc.text.trim(),
        amount: amt,
        resend: start,
        confirm: (requestId, otp) => ApiService.confirmP2pOtp(
            requestId: requestId, otp: otp, idempotencyKey: idem),
      ),
    );
    if (result == null || !mounted) return;

    final ref = (result['transfer_ref'] ?? '').toString();
    setState(() => _submitting = true);
    _flow.open(context, bankCode: 'AURA', recipientName: _name, amount: amt);
    await bank.loadAll();
    await _flow.complete();
    if (!mounted) return;
    Navigator.of(context).pushReplacement(flowReceiptRoute(ReceiptScreen(
        title: 'ផ្ទេរប្រាក់', recipient: _name, amount: amt,
        ref: ref.isEmpty ? null : ref,
        flowBankCode: 'AURA', flowRecipient: _name,
        flowStatus: 'success',
        magicReveal: true)));
  }

  Future<void> _payExternal(double amt, String acc) async {
    final idem = ApiService.newIdempotencyKey();
    Future<Map<String, dynamic>> start() => ApiService.startExternalQr(
          bankCode: _bankCode ?? 'OTHER',
          account: acc,
          name: _name,
          amount: amt,
          cardId: _cardId,
          rawQr: widget.rawQr,
        );

    setState(() => _submitting = true);
    Map<String, dynamic> first;
    try {
      first = await start();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      toast(context, e.message, error: true);
      return;
    } catch (_) {
      if (!mounted) return;
      setState(() => _submitting = false);
      toast(context, 'Network error', error: true);
      return;
    }
    if (!mounted) return;
    setState(() => _submitting = false);

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context, isScrollControlled: true, showDragHandle: true,
      backgroundColor: context.card,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (_) => _OtpSheet(
        initial: first,
        bankCode: _bankCode ?? 'OTHER',
        bankName: _bankName,
        recipient: _name,
        account: acc,
        amount: amt,
        resend: start,
        confirm: (requestId, otp) => ApiService.confirmExternalQr(
            requestId: requestId, otp: otp, idempotencyKey: idem),
      ),
    );
    if (result == null || !mounted) return;

    final flowBank = _bankCode ?? 'OTHER';
    setState(() => _submitting = true);
    final ref = (result['transfer_ref'] ?? '').toString();
    final pending = result['pending'] == true && ref.isNotEmpty;
    _flow.open(context, bankCode: flowBank, recipientName: _name, amount: amt);
    await bank.loadAll();
    var flowStatus = 'success';
    if (pending) {
      final res = await _flow.awaitApproval(ref: ref);
      flowStatus = res?.status ?? 'holding';
      await bank.loadAll();
    } else {
      await _flow.complete();
    }
    if (!mounted) return;
    Navigator.of(context).pushReplacement(flowReceiptRoute(ReceiptScreen(
        title: 'ផ្ទេរប្រាក់', recipient: _name, amount: amt,
        ref: ref.isEmpty ? null : ref,
        flowBankCode: flowBank, flowRecipient: _name,
        flowStatus: flowStatus,
        magicReveal: true)));
  }

  @override
  Widget build(BuildContext context) {
    final card = bank.cards.isEmpty ? null : bank.cards.first;
    final value = _value;
    final enabled = !_loading && _loadError == null && !_submitting &&
        value != null && value > 0;
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: const Text('ទូទាត់តាម QR'),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline_rounded),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => AlertDialog(
                title: const Text('ទូទាត់តាម QR'),
                content: const Text(
                    'ព័ត៌មានអ្នកទទួលត្រូវបានផ្ទៀងផ្ទាត់ជាមួយ server រួចហើយ។ '
                    'សូមពិនិត្យឈ្មោះ និងទឹកប្រាក់មុនចុចទូទាត់។'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(_),
                      child: const Text('យល់ព្រម')),
                ],
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 320),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: _loading
              ? _QrPaySkeleton(key: const ValueKey('skeleton'),
                  bankCode: _bankCode)
              : (_loadError != null
                  ? _errorView(context)
                  : _content(context, card, value, enabled)),
        ),
      ),
    );
  }

  Widget _content(BuildContext context, BankCard? card, double? value,
      bool enabled) => Column(key: const ValueKey('content'), children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
          child: Column(children: [
            _bankAvatar(context),
            const SizedBox(height: 8),
            Text(_name, maxLines: 1, overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800,
                    color: context.ink)),
            const SizedBox(height: 3),
            if (_acc.text.isEmpty)
              SizedBox(width: 230,
                  child: NeuField(controller: _acc,
                      label: 'លេខគណនីអ្នកទទួល',
                      icon: Icons.account_balance_wallet_outlined,
                      onChanged: (_) => setState(() {})))
            else
              Text(_external ? _acc.text : _masked(_acc.text),
                  style: TextStyle(fontSize: 12.5, letterSpacing: 0.4,
                      color: context.muted)),
            const SizedBox(height: 10),
            _payFrom(context, card),
          ]),
        ),
        const SizedBox(height: 10),
        _amountBox(context, value),
        const SizedBox(height: 8),
        Expanded(child: _keypad(context)),
        _payButton(context, enabled, value),
      ]);

  String _masked(String acc) {
    if (acc.length <= 4) return acc;
    return '${'•' * (acc.length - 4)}${acc.substring(acc.length - 4)}';
  }

  Widget _errorView(BuildContext context) => Center(
        key: const ValueKey('error'),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 74, height: 74,
                decoration: BoxDecoration(
                  color: C.accentRed.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.qr_code_2_rounded,
                    color: C.accentRed, size: 34)),
            const SizedBox(height: 16),
            Text('មិនអាចទាញព័ត៌មាន QR',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800,
                    color: context.ink)),
            const SizedBox(height: 6),
            Text(_loadError ?? '', textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.5, height: 1.5,
                    color: context.muted)),
            const SizedBox(height: 22),
            NeuButton(label: 'ព្យាយាមម្ដងទៀត', icon: Icons.refresh_rounded,
                onPressed: _load),
            const SizedBox(height: 6),
            TextButton(onPressed: () => Navigator.pop(context),
                child: Text('បិទ',
                    style: TextStyle(fontWeight: FontWeight.w700,
                        color: context.muted))),
          ]),
        ),
      );

  Widget _bankAvatar(BuildContext context) => Container(
        width: 68, height: 68,
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: context.card,
          shape: BoxShape.circle,
          border: Border.all(color: C.accent.withValues(alpha: 0.25), width: 1.5),
          boxShadow: [BoxShadow(
              color: C.accent.withValues(alpha: 0.18),
              blurRadius: 20, offset: const Offset(0, 7))],
        ),
        child: ClipOval(
          child: _avatar != null
              ? Image.memory(_avatar!, width: 56, height: 56, fit: BoxFit.cover)
              : _bankCode == null
              ? Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(colors: [C.accent, C.bgDark],
                        begin: Alignment.topLeft, end: Alignment.bottomRight)),
                  child: const Icon(Icons.account_balance_rounded,
                      color: Colors.white, size: 28))
              : BankLogo(code: _bankCode!, size: 56),
        ),
      );

  Widget _payFrom(BuildContext context, BankCard? card) => Container(
        padding: const EdgeInsets.fromLTRB(12, 5, 4, 5),
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [
            C.accent.withValues(alpha: 0.16),
            C.accentGold.withValues(alpha: 0.09),
          ], begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
              color: C.accent.withValues(alpha: 0.28), width: 1.2),
        ),
        child: Row(children: [
          Container(width: 34, height: 34,
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [C.accent, C.bgDark],
                    begin: Alignment.topLeft, end: Alignment.bottomRight),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.account_balance_wallet_rounded,
                  color: Colors.white, size: 17)),
          const SizedBox(width: 10),
          Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min, children: [
            Text('សមតុល្យអាចប្រើប្រាស់',
                style: TextStyle(fontSize: 10.5, color: context.muted)),
            const SizedBox(height: 1),
            Text(_obscure
                    ? '••••••'
                    : (card == null ? '—' : money(card.balance)),
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800,
                    color: context.ink)),
          ])),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'បង្ហាញ / បិទសមតុល្យ',
            icon: Icon(_obscure
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 19, color: context.muted),
            onPressed: () => setState(() => _obscure = !_obscure),
          ),
        ]),
      );

  Widget _amountBox(BuildContext context, double? value) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Container(
          width: double.infinity, height: 86,
          decoration: BoxDecoration(
            color: context.card,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
                color: C.accent.withValues(alpha: 0.30), width: 1.5),
            boxShadow: [BoxShadow(
                color: C.accent.withValues(alpha: 0.10),
                blurRadius: 18, offset: const Offset(0, 8))],
          ),
          alignment: Alignment.center,
          child: Row(mainAxisAlignment: MainAxisAlignment.center,
              textBaseline: TextBaseline.alphabetic,
              crossAxisAlignment: CrossAxisAlignment.baseline, children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 160),
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: ScaleTransition(
                    scale: Tween<double>(begin: 0.9, end: 1).animate(anim),
                    child: child)),
              child: Text(_amt.isEmpty ? '0' : _amt,
                  key: ValueKey<String>(_amt),
                  style: TextStyle(fontSize: 32, fontWeight: FontWeight.w800,
                      color: value == null ? context.muted : context.ink)),
            ),
            const SizedBox(width: 6),
            Text('\$', style: TextStyle(fontSize: 18,
                fontWeight: FontWeight.w700, color: context.muted)),
          ]),
        ),
      );

  Widget _keypad(BuildContext context) {
    const keys = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '.', '0', '⌫'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
      child: Column(children: [
        for (var r = 0; r < 4; r++) ...[
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var c = 0; c < 3; c++)
                  Expanded(child: _keyBtn(context, keys[r * 3 + c])),
              ],
            ),
          ),
          if (r < 3) const SizedBox(height: 6),
        ],
      ]),
    );
  }

  Widget _keyBtn(BuildContext context, String k) => Padding(
        padding: const EdgeInsets.all(3),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => _key(k),
            child: Container(
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: context.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: context.border),
              ),
              child: k == '⌫'
                  ? Icon(Icons.backspace_outlined, size: 21, color: context.ink)
                  : Text(k, style: TextStyle(fontSize: 21,
                      fontWeight: FontWeight.w600, color: context.ink)),
            ),
          ),
        ),
      );

  Widget _payButton(BuildContext context, bool enabled, double? value) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
      child: AnimatedBuilder(
        animation: _pulse,
        builder: (context, _) {
          final t = enabled ? _pulse.value : 0.0;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            height: 56,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: enabled
                    ? [Color.lerp(C.bgDark, C.accent, 0.45 * t)!, C.bgDark]
                    : [C.bgDark.withValues(alpha: 0.35),
                       C.bgDark.withValues(alpha: 0.35)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: enabled
                  ? [BoxShadow(
                      color: C.accent.withValues(alpha: 0.18 + 0.22 * t),
                      blurRadius: 16 + 14 * t,
                      offset: const Offset(0, 8))]
                  : const [],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: enabled ? _pay : null,
                child: Center(
                  child: _submitting
                      ? const SizedBox(width: 22, height: 22,
                          child: CircularProgressIndicator(
                              strokeWidth: 2.4, color: Colors.white))
                      : const Text('ទូទាត់ឥឡូវ',
                          style: TextStyle(fontSize: 15.5,
                              fontWeight: FontWeight.w800, color: Colors.white)),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

// ============================================================================
//  SKELETON  —  shimmer ខណៈទាញព័ត៌មាន QR
// ============================================================================
class _QrPaySkeleton extends StatefulWidget {
  final String? bankCode;
  const _QrPaySkeleton({super.key, this.bankCode});
  @override
  State<_QrPaySkeleton> createState() => _QrPaySkeletonState();
}

class _QrPaySkeletonState extends State<_QrPaySkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1200))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = context.isDark
        ? const Color(0xFF0B2A42) : const Color(0xFFE4E9F0);
    final hi = context.isDark
        ? const Color(0xFF16435F) : const Color(0xFFF7F9FC);

    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) => Stack(children: [
        ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [base, hi, base],
            stops: const [0.15, 0.5, 0.85],
            transform: _SkeletonSlide(_c.value),
          ).createShader(bounds),
          child: child,
        ),
        // logo ធនាគារ បង្ហាញភ្លាមពេលស្កេន (ស្រួចលើស shimmer)
        if (widget.bankCode != null)
          Positioned(
            top: 8, left: 0, right: 0,
            child: Center(child: BankLogo(code: widget.bankCode!, size: 68)),
          ),
      ]),
      child: _layout(context, base),
    );
  }

  Widget _layout(BuildContext context, Color base) {
    Widget box(double? w, double h, {double r = 10}) => Container(
          width: w, height: h,
          decoration: BoxDecoration(
              color: base, borderRadius: BorderRadius.circular(r)),
        );

    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
        child: Column(children: [
          Container(width: 68, height: 68,
              decoration: BoxDecoration(color: base, shape: BoxShape.circle)),
          const SizedBox(height: 12),
          box(150, 18, r: 9),
          const SizedBox(height: 8),
          box(110, 12, r: 6),
          const SizedBox(height: 14),
          box(double.infinity, 52, r: 14),
        ]),
      ),
      const SizedBox(height: 12),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: box(double.infinity, 86, r: 20),
      ),
      const SizedBox(height: 10),
      Expanded(child: Padding(
        padding: const EdgeInsets.fromLTRB(15, 0, 15, 6),
        child: Column(children: [
          for (var r = 0; r < 4; r++) ...[
            Expanded(child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var c = 0; c < 3; c++) ...[
                  if (c > 0) const SizedBox(width: 12),
                  Expanded(child: box(double.infinity, double.infinity, r: 14)),
                ],
              ],
            )),
            if (r < 3) const SizedBox(height: 8),
          ],
        ]),
      )),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: box(double.infinity, 56, r: 18),
      ),
    ]);
  }
}

class _SkeletonSlide extends GradientTransform {
  final double t;
  const _SkeletonSlide(this.t);

  @override
  Matrix4? transform(Rect bounds, {TextDirection? textDirection}) =>
      Matrix4.translationValues(bounds.width * (t * 2.4 - 1.2), 0, 0);
}

// ============================================================================
//  HOME SKELETON — shimmer ពេលទាញទិន្នន័យដំបូង (មិនឱ្យមើលទៅយឺត)
// ============================================================================
class _HomeSkeleton extends StatefulWidget {
  const _HomeSkeleton();
  @override
  State<_HomeSkeleton> createState() => _HomeSkeletonState();
}

class _HomeSkeletonState extends State<_HomeSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1300))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final base = context.isDark
        ? const Color(0xFF0B2A42) : const Color(0xFFE4E9F0);
    final hi = context.isDark
        ? const Color(0xFF16435F) : const Color(0xFFF7F9FC);

    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) => ShaderMask(
        blendMode: BlendMode.srcATop,
        shaderCallback: (bounds) => LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [base, hi, base],
          stops: const [0.15, 0.5, 0.85],
          transform: _SkeletonSlide(_c.value),
        ).createShader(bounds),
        child: child,
      ),
      child: _layout(context, base),
    );
  }

  Widget _layout(BuildContext context, Color base) {
    Widget bone(double? w, double h, {double r = 10}) => Container(
          width: w, height: h,
          decoration: BoxDecoration(
              color: base, borderRadius: BorderRadius.circular(r)),
        );

    Widget cell() => Column(mainAxisSize: MainAxisSize.min, children: [
          bone(52, 52, r: 16),
          const SizedBox(height: 8),
          bone(46, 9, r: 5),
        ]);

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      // hero
      Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
            color: base, borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          bone(120, 12, r: 6),
          const SizedBox(height: 14),
          bone(178, 28, r: 8),
          const SizedBox(height: 16),
          Row(children: [
            bone(74, 24, r: 12),
            const SizedBox(width: 8),
            bone(64, 24, r: 12),
          ]),
        ]),
      ),
      const SizedBox(height: 22),
      bone(96, 12, r: 6),
      const SizedBox(height: 16),
      for (var row = 0; row < 3; row++) ...[
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [for (var i = 0; i < 3; i++) cell()]),
        if (row < 2) const SizedBox(height: 20),
      ],
      const SizedBox(height: 26),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        bone(140, 12, r: 6),
        bone(52, 12, r: 6),
      ]),
      const SizedBox(height: 16),
      for (var i = 0; i < 3; i++) ...[
        Row(children: [
          bone(42, 42, r: 14),
          const SizedBox(width: 12),
          Expanded(child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min, children: [
            bone(150, 11, r: 6),
            const SizedBox(height: 7),
            bone(90, 9, r: 5),
          ])),
          const SizedBox(width: 12),
          bone(56, 13, r: 6),
        ]),
        if (i < 2) const SizedBox(height: 18),
      ],
    ]);
  }
}

// ============================================================================
//  BankLogo — Logo ពិតរបស់ធនាគារនីមួយៗ (asset) + fallback monogram
// ============================================================================
class BankLogo extends StatelessWidget {
  final String code;
  final double size;
  const BankLogo({super.key, required this.code, this.size = 48});

  static const _assets = <String, String>{
    'AURA': 'assets/icon/aura_mark.png',
    'ABA': 'assets/banks/aba.png',
    'ACLEDA': 'assets/banks/acleda.png',
    'CANADIA': 'assets/banks/canadia.png',
    'WING': 'assets/banks/wing.png',
    'JUNTUOR': 'assets/banks/jtrust.png',
    'CHIPMONG': 'assets/banks/chipmong.png',
    'SATHAPANA': 'assets/banks/sathapana.png',
    'VATTANAC': 'assets/banks/vattanac.png',
    'CPB': 'assets/banks/cpb.png',
    'PPCBANK': 'assets/banks/ppcbank.png',
    'HATTHA': 'assets/banks/hattha.png',
    'TRUEMONEY': 'assets/banks/truemoney.png',
    'LYF': 'assets/banks/lyf.png',
    'MAYBANK': 'assets/banks/maybank.png',
    'BAKONG': 'assets/banks/bakong.png',
  };

  /// Asset របស់ធនាគារ (សម្រាប់រូបក្នុង notification ផងដែរ)
  static String? assetFor(String code) => _assets[code.trim().toUpperCase()];

  static const _fallbackColors = <String, List<Color>>{
    'OTHER': [Color(0xFF3B5BDB), Color(0xFF6C8CFF)],
  };

  @override
  Widget build(BuildContext context) {
    final key = code.trim().toUpperCase();
    final asset = _assets[key];
    if (asset != null) {
      return Container(
        width: size, height: size,
        padding: EdgeInsets.all(size * 0.09),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(size * 0.26),
          boxShadow: [BoxShadow(
              color: Colors.black.withValues(alpha: 0.16),
              blurRadius: 12, offset: const Offset(0, 4))],
        ),
        child: Image.asset(asset, fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
            errorBuilder: (_, __, ___) => _monogram(key)),
      );
    }
    return _monogram(key);
  }

  Widget _monogram(String key) {
    final colors = _fallbackColors[key] ??
        const [Color(0xFF1E3A8A), Color(0xFF3B9AD9)];
    final label = key.length > 3 ? key.substring(0, 2) : key;
    return Container(
      width: size, height: size,
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors,
            begin: Alignment.topLeft, end: Alignment.bottomRight),
        borderRadius: BorderRadius.circular(size * 0.26),
        boxShadow: [BoxShadow(
            color: colors.last.withValues(alpha: 0.30),
            blurRadius: 12, offset: const Offset(0, 4))],
      ),
      alignment: Alignment.center,
      child: key == 'OTHER'
          ? Icon(Icons.account_balance_rounded,
              color: Colors.white, size: size * 0.44)
          : Padding(
              padding: EdgeInsets.all(size * 0.14),
              child: FittedBox(child: Text(label,
                  style: const TextStyle(color: Colors.white,
                      fontWeight: FontWeight.w800, letterSpacing: 0.5))),
            ),
    );
  }
}

// ============================================================================
//  GoldBadge — រង្វង់មាសសម្រាប់ icon និងសញ្ញាប្រាក់ក្នុងប្រអប់បញ្ចូល
// ============================================================================
class GoldBadge extends StatelessWidget {
  final String? symbol;
  final IconData? icon;
  final double size;
  const GoldBadge.symbol(String this.symbol, {super.key, this.size = 34})
      : icon = null;
  const GoldBadge.icon(IconData this.icon, {super.key, this.size = 34})
      : symbol = null;

  @override
  Widget build(BuildContext context) {
    final glyphShadow = Shadow(
        color: const Color(0xFF9A6205).withValues(alpha: 0.60),
        blurRadius: size * 0.07,
        offset: Offset(0, size * 0.03));
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          colors: [Color(0xFFFFEDB0), Color(0xFFF8C94E), Color(0xFFD89410)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(
            color: Colors.white.withValues(alpha: 0.85), width: size * 0.05),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFD89410).withValues(alpha: 0.40),
            blurRadius: size * 0.34,
            offset: Offset(0, size * 0.10),
          ),
        ],
      ),
      child: Center(
        child: Container(
          width: size * 0.74,
          height: size * 0.74,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
                color: Colors.white.withValues(alpha: 0.50),
                width: size * 0.026),
          ),
          child: icon != null
              ? Icon(icon,
                  color: Colors.white,
                  size: size * 0.46,
                  shadows: [glyphShadow])
              : Text(
                  symbol!,
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w900,
                    fontSize: size * 0.44,
                    height: 1.0,
                    shadows: [glyphShadow],
                  ),
                ),
        ),
      ),
    );
  }
}

class _OtpSheet extends StatefulWidget {
  final Map<String, dynamic> initial;
  final String bankCode, bankName, recipient, account;
  final double amount;
  final Future<Map<String, dynamic>> Function() resend;
  final Future<Map<String, dynamic>> Function(int requestId, String otp) confirm;
  const _OtpSheet({required this.initial, required this.bankCode,
      required this.bankName, required this.recipient, required this.account,
      required this.amount, required this.resend, required this.confirm});
  @override
  State<_OtpSheet> createState() => _OtpSheetState();
}

class _OtpSheetState extends State<_OtpSheet>
    with SingleTickerProviderStateMixin {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();
  late int _requestId;
  late String _hint;
  late int _left;
  int _resendIn = 30;
  Timer? _timer;
  bool _busy = false, _resending = false;
  String? _error;
  String _code = '';

  late final AnimationController _blink = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 900))
    ..repeat(reverse: true);

  @override
  void initState() {
    super.initState();
    _apply(widget.initial);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_left <= 0 && _resendIn <= 0) return;
      setState(() {
        if (_left > 0) _left--;
        if (_resendIn > 0) _resendIn--;
      });
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  void _apply(Map<String, dynamic> r) {
    _requestId = int.tryParse('${r['request_id']}') ?? 0;
    _hint = (r['hint'] ?? '').toString();
    _left = int.tryParse('${r['expires_in']}') ?? 300;
    _resendIn = 30;
    _code = '';
    _ctrl.clear();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _blink.dispose();
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || _code.length != 6) return;
    if (_left <= 0) {
      setState(() => _error = 'OTP ផុតកំណត់ — សូមផ្ញើឡើងវិញ');
      return;
    }
    if (_requestId <= 0) {
      setState(() => _error = 'សំណើ OTP មិនពេញលេញ — សូមផ្ញើឡើងវិញ');
      return;
    }
    setState(() { _busy = true; _error = null; });
    try {
      final r = await widget.confirm(_requestId, _code);
      if (!mounted) return;
      Navigator.pop(context, r);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = e.message;
        if (e.code == 'WRONG_OTP') { _code = ''; _ctrl.clear(); }
      });
      _focus.requestFocus();
    } catch (_) {
      if (!mounted) return;
      setState(() { _busy = false; _error = 'Network error'; });
    }
  }

  Future<void> _resend() async {
    if (_resending || _resendIn > 0) return;
    setState(() { _resending = true; _error = null; });
    try {
      final r = await widget.resend();
      if (!mounted) return;
      setState(() { _apply(r); _resending = false; });
      _focus.requestFocus();
      toast(context, 'បានផ្ញើលេខកូដ OTP ថ្មី');
    } on ApiException catch (e) {
      if (mounted) setState(() { _resending = false; _error = e.message; });
    } catch (_) {
      if (mounted) setState(() { _resending = false; _error = 'Network error'; });
    }
  }

  String get _mmss {
    final m = (_left ~/ 60).toString().padLeft(2, '0');
    final s = (_left % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final active = _code.length < 6;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20,
          MediaQuery.of(context).viewInsets.bottom + 20),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [
                C.accent.withValues(alpha: 0.16),
                C.accentGold.withValues(alpha: 0.08),
              ], begin: Alignment.topLeft, end: Alignment.bottomRight),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                  color: C.accent.withValues(alpha: 0.28), width: 1.2),
            ),
            child: Column(children: [
              Row(children: [
                BankLogo(code: widget.bankCode, size: 44),
                const SizedBox(width: 12),
                Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min, children: [
                  Text(widget.recipient, maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 15,
                          fontWeight: FontWeight.w800, color: context.ink)),
                  const SizedBox(height: 2),
                  Text('${widget.bankName} · ${widget.account}',
                      maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 11.5, color: context.muted)),
                ])),
              ]),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Container(height: 1,
                    color: context.border.withValues(alpha: 0.6)),
              ),
              Row(children: [
                Text('ទឹកប្រាក់ត្រូវទូទាត់',
                    style: TextStyle(fontSize: 11.5, color: context.muted)),
                const Spacer(),
                Text(money(widget.amount),
                    style: const TextStyle(fontSize: 20,
                        fontWeight: FontWeight.w900, color: C.accent)),
              ]),
            ]),
          ),
          const SizedBox(height: 18),
          Text('បញ្ចូលលេខកូដ OTP',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800,
                  color: context.ink)),
          const SizedBox(height: 4),
          Text('បានផ្ញើទៅ ${_hint.isEmpty ? 'ទូរស័ព្ទរបស់អ្នក' : _hint}',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: context.muted)),
          const SizedBox(height: 16),
          _otpBoxes(context, active),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(14, 7, 10, 7),
            decoration: BoxDecoration(
              color: context.bg,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(color: context.border),
            ),
            child: Row(children: [
              Icon(Icons.timer_outlined, size: 16,
                  color: _left <= 60 ? C.accentRed : context.muted),
              const SizedBox(width: 6),
              Text(_left > 0 ? 'ផុតកំណត់ $_mmss' : 'OTP ផុតកំណត់',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                      color: _left <= 60 ? C.accentRed : context.muted)),
              const Spacer(),
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: (_resendIn > 0 || _resending) ? null : _resend,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: _resendIn > 0
                        ? Colors.transparent
                        : C.accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(_resending ? 'កំពុងផ្ញើ…'
                      : (_resendIn > 0 ? 'ផ្ញើឡើងវិញ ${_resendIn}s'
                          : 'ផ្ញើឡើងវិញ'),
                      style: TextStyle(fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: _resendIn > 0 ? context.muted : C.accent)),
                ),
              ),
            ]),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Icon(Icons.error_outline_rounded,
                  color: C.accentRed, size: 17),
              const SizedBox(width: 6),
              Expanded(child: Text(_error!,
                  style: const TextStyle(fontSize: 12.5,
                      color: C.accentRed, height: 1.4))),
            ]),
          ],
          const SizedBox(height: 16),
          NeuButton(
              label: _busy ? 'កំពុងផ្ទៀងផ្ទាត់…' : 'ផ្ទៀងផ្ទាត់ និងទូទាត់',
              icon: Icons.verified_rounded,
              accent: C.accentGreen,
              onPressed: (_busy || _code.length != 6) ? null : _submit),
        ]),
      ),
    );
  }

  Widget _otpBoxes(BuildContext context, bool active) => GestureDetector(
        onTap: () => _focus.requestFocus(),
        child: Stack(children: [
          Row(children: [
            for (int i = 0; i < 6; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                height: 58,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: i < _code.length
                      ? LinearGradient(colors: [
                          C.accent.withValues(alpha: 0.18),
                          C.accent.withValues(alpha: 0.05),
                        ], begin: Alignment.topLeft, end: Alignment.bottomRight)
                      : null,
                  color: i < _code.length
                      ? null
                      : (context.isDark
                          ? Colors.black.withValues(alpha: 0.22) : context.bg),
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(
                      color: i == _code.length && active
                          ? C.accent
                          : (i < _code.length
                              ? C.accent.withValues(alpha: 0.55)
                              : context.border),
                      width: i == _code.length && active ? 1.8 : 1.2),
                  boxShadow: i == _code.length && active ? [BoxShadow(
                      color: C.accent.withValues(alpha: 0.22),
                      blurRadius: 14)] : null,
                ),
                child: i < _code.length
                    ? Text(_code[i], style: TextStyle(fontSize: 24,
                        fontWeight: FontWeight.w800, color: context.ink))
                    : (i == _code.length && active
                        ? FadeTransition(
                            opacity: _blink,
                            child: Container(width: 2, height: 24,
                                decoration: BoxDecoration(
                                    color: C.accent,
                                    borderRadius: BorderRadius.circular(1))))
                        : const SizedBox.shrink()),
              )),
            ],
          ]),
          Positioned.fill(child: Opacity(
            opacity: 0.01,
            child: TextField(
              controller: _ctrl,
              focusNode: _focus,
              keyboardType: TextInputType.number,
              showCursor: false,
              enableInteractiveSelection: false,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(6),
              ],
              onChanged: (v) {
                setState(() { _code = v; _error = null; });
                if (v.length == 6) _submit();
              },
              decoration: const InputDecoration(
                  border: InputBorder.none, counterText: ''),
            ),
          )),
        ]),
      );
}

/// ពន្លឺរអិលលើក្បាលកាតក្រហម — កាតមានជីវិត តែមិនរំខានការស្កេន
class _KhqrSheenPainter extends CustomPainter {
  const _KhqrSheenPainter({required this.phase});
  final double phase;

  @override
  void paint(Canvas canvas, Size s) {
    final t = phase * 2 * math.pi;
    final w = s.width, h = s.height;
    final dx = (math.sin(t) * 0.5 + 0.5) * (w * 1.7) - w * 0.55;
    final band = Rect.fromLTWH(dx, -h * 0.5, w * 0.34, h * 2);
    canvas.save();
    canvas.clipRect(Offset.zero & s);
    canvas.drawRect(
        band,
        Paint()
          ..shader = LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                const Color(0x00FFFFFF),
                Colors.white.withValues(alpha: 0.18),
                const Color(0x00FFFFFF),
              ]).createShader(band));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_KhqrSheenPainter oldDelegate) =>
      oldDelegate.phase != phase;
}

/// ជ្រុងបត់ក្រហមនៅកំពូលស្ដាំ (ដូចកាត KHQR ផ្លូវការ)
class _KhqrFoldPainter extends CustomPainter {
  const _KhqrFoldPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(s.width, 0)
      ..lineTo(s.width, s.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_KhqrFoldPainter oldDelegate) => oldDelegate.color != color;
}

class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter();

  @override
  void paint(Canvas canvas, Size s) {
    final paint = Paint()
      ..color = const Color(0xFFD6D9DE)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    const dash = 7.0, gap = 6.0;
    final y = s.height / 2;
    var x = 0.0;
    while (x < s.width) {
      canvas.drawLine(
          Offset(x, y), Offset(math.min(x + dash, s.width), y), paint);
      x += dash + gap;
    }
  }

  @override
  bool shouldRepaint(_DashedLinePainter oldDelegate) => false;
}

/// ផ្លាកកណ្ដាល QR — រង្វង់ក្រហម + ស៊ុមស + រូបខែលសដែលមានសញ្ញាធរណីមាត្រខាងក្នុង
class _KhqrCenterBadge extends StatelessWidget {
  const _KhqrCenterBadge({this.size = 60});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(5),
        decoration: const BoxDecoration(
            color: Colors.white, shape: BoxShape.circle),
        child: Container(
          width: size, height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: const LinearGradient(
                colors: [Color(0xFFEE3B3F), Color(0xFFC8141A)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight),
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withValues(alpha: 0.20),
                  blurRadius: 10, offset: const Offset(0, 4)),
            ],
          ),
          child: Padding(
            padding: EdgeInsets.all(size * 0.16),
            child: const CustomPaint(painter: _CrestPainter()),
          ),
        ),
      );
}

class _CrestPainter extends CustomPainter {
  const _CrestPainter();

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(2.0, w * 0.10)
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..color = Colors.white;

    final shield = Path()
      ..moveTo(w * 0.50, h * 0.05)
      ..lineTo(w * 0.93, h * 0.23)
      ..lineTo(w * 0.93, h * 0.52)
      ..quadraticBezierTo(w * 0.93, h * 0.85, w * 0.50, h * 0.96)
      ..quadraticBezierTo(w * 0.07, h * 0.85, w * 0.07, h * 0.52)
      ..lineTo(w * 0.07, h * 0.23)
      ..close();
    canvas.drawPath(shield, stroke);

    final cx = w * 0.5, cy = h * 0.50, d = w * 0.17;
    final diamond = Path()
      ..moveTo(cx, cy - d)
      ..lineTo(cx + d, cy)
      ..lineTo(cx, cy + d)
      ..lineTo(cx - d, cy)
      ..close();
    canvas.drawPath(diamond, stroke);
  }

  @override
  bool shouldRepaint(_CrestPainter oldDelegate) => false;
}

class QrScreen extends StatefulWidget {
  final bool startScan;
  const QrScreen({super.key, this.startScan = false});
  @override
  State<QrScreen> createState() => _QrScreenState();
}

class _QrScreenState extends State<QrScreen>
    with SingleTickerProviderStateMixin {
  late bool _scan = widget.startScan;
  final _amt = TextEditingController();
  MobileScannerController? _ctrl;
  bool _busy = false;
  bool _torchOn = false;

  /// ធនាគារក្នុងស្រុកដែលមាន logo — បង្ហាញក្រោមកាមេរ៉ា ២ ជួរ
  static const _scannerBanks = <String>[
    'ABA', 'ACLEDA', 'CANADIA', 'WING',
    'JUNTUOR', 'CHIPMONG', 'SATHAPANA', 'VATTANAC',
    'CPB', 'PPCBANK', 'HATTHA', 'TRUEMONEY',
    'LYF', 'MAYBANK', 'BAKONG',
  ];

  /// ធនាគារដែលទើបស្កេនឃើញ (បង្ហាញ logo មួយសន្ទុះមុនបើកទំព័រទូទាត់)
  String? _detectedBank;

  // QR របស់យើង = កូដខ្លីពី Server (5 នាទី) — KHQR ពិត ឬ QR អញ្ជើញទាញយក
  String? _qrToken;
  String _qrMode = 'invite';
  String? _qrKhqr;
  String? _qrInvite;
  int _qrExpireAtMs = 0;
  bool _qrLoading = false;
  String? _qrError;
  Timer? _qrDebounce;
  Timer? _qrRenew;
  Timer? _qrTick;

  /// ចលនាស្រាលៗ (ពន្លឺរសាត់ + sheen) — ១ ticker តែប៉ុណ្ណោះ
  late final AnimationController _aura = AnimationController(
      vsync: this, duration: const Duration(seconds: 6))
    ..repeat();

  @override
  void initState() {
    super.initState();
    _qrTick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_scan && _qrExpireAtMs > 0) setState(() {});
    });
    if (_scan) {
      _ctrl = MobileScannerController(
        detectionSpeed: DetectionSpeed.noDuplicates,
      );
    } else {
      _generateQr();
    }
  }

  @override
  void dispose() {
    _qrDebounce?.cancel();
    _qrRenew?.cancel();
    _qrTick?.cancel();
    _aura.dispose();
    _ctrl?.dispose();
    _amt.dispose();
    super.dispose();
  }

  Future<void> _generateQr() async {
    _qrRenew?.cancel();
    setState(() { _qrLoading = true; _qrError = null; });
    try {
      final r = await ApiService.createQr(amount: parseAmt(_amt.text));
      if (!mounted) return;
      final ttl = (r['expires_in'] as num?)?.toInt() ?? 300;
      setState(() {
        _qrToken = r['qr_token']?.toString();
        _qrMode = (r['mode'] ?? 'invite').toString();
        _qrKhqr = (r['khqr'] ?? '').toString();
        _qrInvite = (r['invite_url'] ?? '').toString();
        _qrExpireAtMs = DateTime.now().millisecondsSinceEpoch + ttl * 1000;
        _qrLoading = false;
      });
      _scheduleRenew();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() { _qrLoading = false; _qrError = e.message; });
      _scheduleRenew();
    } catch (_) {
      if (!mounted) return;
      setState(() { _qrLoading = false; _qrError = 'Network error'; });
      _scheduleRenew();
    }
  }

  /// Token មានអាយុ ៥ នាទី → បង្កើតថ្មីមុនផុតកំណត់ ដើម្បីអោយ QR ស្កេនបានជានិច្ច
  /// ខណៈអេក្រង់នេះនៅបើក (បើបង្កើតមិនបាន → ព្យាយាមម្តងទៀតក្នុង ៣០ វិនាទី)
  void _scheduleRenew() {
    _qrRenew?.cancel();
    final ok = _qrToken != null && _qrError == null;
    _qrRenew = Timer(ok ? const Duration(seconds: 240) : const Duration(seconds: 30), () {
      if (mounted && !_scan) _generateQr();
    });
  }

  /// កែចំនួន → បង្កើត token ថ្មីក្រោយ ៦០០ms (កុំសំណើ request ជាប់ៗគ្នា)
  void _onAmtChanged() {
    _qrDebounce?.cancel();
    setState(() {});
    _qrDebounce = Timer(const Duration(milliseconds: 600), _generateQr);
  }

  // ── helpers ────────────────────────────────────────────────────────────────
  void _setScan(bool v) {
    if (v == _scan) return;
    setState(() {
      _scan = v;
      _torchOn = false;
      if (v) {
        _ctrl = MobileScannerController(
          detectionSpeed: DetectionSpeed.noDuplicates,
        );
      } else {
        _ctrl?.dispose();
        _ctrl = null;
      }
    });
    if (v) {
      _qrRenew?.cancel();
    } else if (_qrToken == null && !_qrLoading) {
      _generateQr();
    } else {
      _scheduleRenew();
    }
  }

  void _stopCamera() {
    if (!mounted || _ctrl == null) return;
    final old = _ctrl;
    setState(() { _ctrl = null; _torchOn = false; });
    WidgetsBinding.instance.addPostFrameCallback((_) => old?.dispose());
  }

  /// បិទ: បើចូលមកជា full-screen route → pop; បើចូលពី tab ទទួលប្រាក់ → ត្រឡប់ទៅ tab នោះ
  void _close() {
    if (widget.startScan) {
      Navigator.of(context).maybePop();
    } else {
      _setScan(false);
    }
  }

  Future<void> _toggleTorch() async {
    try {
      await _ctrl?.toggleTorch();
      if (mounted) setState(() => _torchOn = !_torchOn);
    } catch (_) {}
  }

  String get _displayName =>
      bank.userName.isEmpty ? bank.userEmail : bank.userName;

  // QR payload: KHQR ពិត (ធនាគារដទៃស្កេនបង់បាន) ឬ URL អញ្ជើញ (ស្កេន → ទាញយកតាម OS)
  String get _payload {
    if ((_qrKhqr ?? '').isNotEmpty) return _qrKhqr!;
    if ((_qrInvite ?? '').isNotEmpty) return _qrInvite!;
    return _qrToken == null
        ? ''
        : Uri(scheme: 'aurabank', host: 'pay',
            queryParameters: {'token': _qrToken!}).toString();
  }

  int get _qrSecondsLeft {
    if (_qrExpireAtMs == 0) return 0;
    final left = _qrExpireAtMs - DateTime.now().millisecondsSinceEpoch;
    return left <= 0 ? 0 : (left / 1000).ceil();
  }

  Future<void> _onDetect(BarcodeCapture cap) async {
    if (_busy || cap.barcodes.isEmpty) return;
    final raw = cap.barcodes.first.rawValue;
    if (raw == null) return;
    _busy = true;
    // ធនាគារកំណត់បានភ្លាម → បង្ហាញ logo ក្នុង avatar មួយសន្ទុះ
    // មុនបិទកាមេរ៉ា ដើម្បីអោយអ្នកប្រើឃើញធនាគារនោះភ្លាមៗ
    final guessed = bankCodeFromQr(raw);
    if (guessed != null) {
      setState(() => _detectedBank = guessed);
      await Future.delayed(const Duration(milliseconds: 1200));
      if (!mounted) return;
    }
    // ស្កេនបាន = បិទកាមេរ៉ា និងបិទទំព័រស្កេនភ្លាម → ទំព័រទូទាត់ (skeleton) ជំនួស
    _stopCamera();
    final route = PageRouteBuilder<Object?>(
      transitionDuration: const Duration(milliseconds: 300),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, __, ___) => QrPayScreen(rawQr: raw),
      transitionsBuilder: (_, anim, __, child) => FadeTransition(
        opacity: CurvedAnimation(parent: anim, curve: Curves.easeOutCubic),
        child: child),
    );
    if (widget.startScan) {
      Navigator.of(context).pushReplacement(route);
      return;
    }
    _setScan(false);
    await Navigator.of(context).push(route);
    if (mounted) {
      setState(() => _detectedBank = null);
      _busy = false;
    }
  }

  String _bankNameFor(String code) {
    for (final r in bank.rails) {
      if (r.code == code) return r.name;
    }
    return code;
  }

  // ── build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) =>
      _scan ? _buildFullScreenScanner(context) : _buildReceiveScreen(context);

  // ══════════════════════════════════════════════════════════════════════════
  //  ①  RECEIVE — បង្ហាញ QR របស់ខ្លួន
  // ══════════════════════════════════════════════════════════════════════════
  Widget _buildReceiveScreen(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('KHQR'),
          actions: [
            IconButton(
              tooltip: 'ស្កេនផ្ញើ',
              icon: const Icon(Icons.qr_code_scanner),
              onPressed: () => _setScan(true),
            ),
          ],
        ),
        body: ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
            children: [
          _khqrCard(context),
          const SizedBox(height: 16),
          NeuField(
            controller: _amt,
            label: 'ទឹកប្រាក់ (មិនបំពេញក៏បាន)',
            icon: Icons.attach_money,
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => _onAmtChanged(),
          ),
          const SizedBox(height: 10),
          Text('កូដ QR អាយុ ៥ នាទី ហើយកំណត់តែគណនីរបស់អ្នក',
              style: TextStyle(fontSize: 11.5, color: context.muted)),
          const SizedBox(height: 16),
          NeuButton(label: 'ចម្លងកូដ QR', icon: Icons.copy, onPressed: () {
            if (_payload.isEmpty) {
              toast(context, 'QR មិនទាន់ត្រៀម', error: true);
              return;
            }
            Clipboard.setData(ClipboardData(text: _payload));
            toast(context, 'បានចម្លង');
          }),
          const SizedBox(height: 10),
          NeuButton(label: 'បង្កើត QR ថ្មី', icon: Icons.refresh,
              onPressed: _qrLoading ? null : _generateQr),
          const SizedBox(height: 10),
          NeuButton(
            label: 'ស្កេនដើម្បីផ្ញើ',
            icon: Icons.qr_code_scanner,
            accent: C.abaRed,
            onPressed: () => _setScan(true),
          ),
        ]),
      );

  // ══════════════════════════════════════════════════════════════════════════
  //  ②  SCANNER — កាមេរ៉ាពេញអេក្រង់ + overlay
  // ══════════════════════════════════════════════════════════════════════════
  /// កាត KHQR ផ្ទាល់ខ្លួន — ស្ទីលកាត KHQR ផ្លូវការ (ក្បាលក្រហម · ជ្រុងបត់ · QR មានសញ្ញា KHQR កណ្ដាល)
  Widget _khqrCard(BuildContext context) {
    const khqrRed = Color(0xFFE2282C);
    final amt = parseAmt(_amt.text);
    final isKhqr = _qrMode == 'khqr';
    final secs = _qrSecondsLeft;
    final progress = (secs / 300).clamp(0.0, 1.0);
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
              color: const Color(0xFF0B2239).withValues(alpha: 0.20),
              blurRadius: 32, offset: const Offset(0, 18)),
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.06),
              blurRadius: 6, offset: const Offset(0, 2)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: ColoredBox(
          color: Colors.white,
          child: Stack(
            children: [
              Column(mainAxisSize: MainAxisSize.min, children: [
                // ── ក្បាលក្រហម + KHQR wordmark ──
                SizedBox(
                  height: 94,
                  child: Stack(fit: StackFit.expand, children: [
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Color(0xFFEE3A3E), khqrRed, Color(0xFFD81F24)
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                    ),
                    IgnorePointer(
                      child: RepaintBoundary(
                        child: AnimatedBuilder(
                          animation: _aura,
                          builder: (_, __) => CustomPaint(
                              painter: _KhqrSheenPainter(phase: _aura.value)),
                        ),
                      ),
                    ),
                    Center(
                      child: Image.asset('assets/icon/khqr_wordmark.png',
                          height: 30, fit: BoxFit.contain),
                    ),
                  ]),
                ),
                // ── តួកាតស ──
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_displayName.toUpperCase(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Color(0xFF13202C),
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.6)),
                          const SizedBox(height: 6),
                          Row(children: [
                            Flexible(
                              child: Text(
                                  amt == null
                                      ? 'ស្កេនដើម្បីបង់ប្រាក់មកខ្ញុំ'
                                      : 'ទឹកប្រាក់ ${money(amt)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      color: Color(0xFF6B7A8A),
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600)),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: (isKhqr ? C.accentGreen : C.accentGold)
                                    .withValues(alpha: 0.13),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                Icon(
                                    isKhqr
                                        ? Icons.verified_rounded
                                        : Icons.download_rounded,
                                    size: 11,
                                    color:
                                        isKhqr ? C.accentGreen : C.accentGold),
                                const SizedBox(width: 3),
                                Text(isKhqr ? 'KHQR ពិត' : 'អញ្ជើញ',
                                    style: TextStyle(
                                        color: isKhqr
                                            ? C.accentGreen
                                            : C.accentGold,
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800)),
                              ]),
                            ),
                          ]),
                        ]),
                    const SizedBox(height: 16),
                    const SizedBox(
                        width: double.infinity, height: 1.4,
                        child: CustomPaint(painter: _DashedLinePainter())),
                    const SizedBox(height: 20),
                    _qrPanel(context),
                    const SizedBox(height: 16),
                    Row(children: [
                      Container(
                        width: 7, height: 7,
                        decoration: BoxDecoration(
                            color: secs > 0 ? C.accentGreen : C.abaRed,
                            shape: BoxShape.circle,
                            boxShadow: [BoxShadow(
                                color: (secs > 0 ? C.accentGreen : C.abaRed)
                                    .withValues(alpha: 0.45),
                                blurRadius: 6)]),
                      ),
                      const SizedBox(width: 6),
                      Text(
                          secs > 0
                              ? 'សុពលភាព ${secs ~/ 60}:${(secs % 60).toString().padLeft(2, '0')}'
                              : 'ផុតកំណត់ — កំពុងបង្កើតថ្មី',
                          style: const TextStyle(
                              color: Color(0xFF7B8898),
                              fontSize: 11,
                              fontWeight: FontWeight.w700)),
                      const Spacer(),
                      Text(isKhqr ? 'EMVCo · Bakong' : 'Aura invite',
                          style: const TextStyle(
                              color: Color(0xFF9AA6B4),
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4)),
                    ]),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: SizedBox(
                        height: 4,
                        child: ColoredBox(
                          color: const Color(0xFFEDEFF3),
                          child: FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: progress,
                            child: Container(
                              decoration: const BoxDecoration(
                                gradient: LinearGradient(colors: [
                                  Color(0xFFE2282C), Color(0xFFFF8A5C)
                                ]),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                        isKhqr
                            ? 'ធនាគារណាមួយស្កេនបង់បាន · ប្រាក់ចូលគណនី KHQR របស់អ្នក'
                            : 'កាមេរ៉ាស្កេន → ទាញយក Aura · ក្នុង Aura → បង់ប្រាក់ភ្លាម',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            color: Color(0xFF98A4B2),
                            fontSize: 10, height: 1.5,
                            fontWeight: FontWeight.w500)),
                  ]),
                ),
              ]),
              // ── ជ្រុងបត់ក្រហម ──
              Positioned(
                top: 94, right: 0,
                child: SizedBox(
                  width: 76, height: 76,
                  child: CustomPaint(painter: const _KhqrFoldPainter(khqrRed)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _qrPanel(BuildContext context) {
    const side = 252.0;
    if (_qrToken == null) {
      return SizedBox(
        height: side, width: side,
        child: Center(
          child: _qrLoading
              ? const CircularProgressIndicator(color: C.abaRed)
              : Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.qr_code_2, size: 60, color: Colors.black26),
                  const SizedBox(height: 8),
                  Text(_qrError ?? 'កំពុងត្រៀម QR…',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          fontSize: 12, color: Colors.black54)),
                  if (!_qrLoading && _qrError != null)
                    TextButton(
                        onPressed: _generateQr,
                        child: const Text('ព្យាយាមម្ដងទៀត')),
                ]),
        ),
      );
    }
    return SizedBox(
      width: side, height: side,
      child: Stack(alignment: Alignment.center, children: [
        QrImageView(
          data: _payload,
          version: QrVersions.auto,
          size: side,
          errorCorrectionLevel: QrErrorCorrectLevel.H,
          backgroundColor: Colors.white,
          eyeStyle: const QrEyeStyle(
              eyeShape: QrEyeShape.square, color: Colors.black),
          dataModuleStyle: const QrDataModuleStyle(
              dataModuleShape: QrDataModuleShape.square,
              color: Colors.black),
        ),
        const _KhqrCenterBadge(size: 60),
      ]),
    );
  }

  Widget _buildFullScreenScanner(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Column(children: [
        Expanded(
          child: LayoutBuilder(builder: (context, box) {
            final side = math.min(box.maxWidth, box.maxHeight) * 0.70;
            return Stack(fit: StackFit.expand, children: [
              // ── កាមេរ៉ា ──
              if (_ctrl != null)
                MobileScanner(controller: _ctrl!, onDetect: _onDetect)
              else
                const _ScannerProcessingBackdrop(),

              // ── overlay ងងឹត + ជ្រុងស ──
              const Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(painter: QrScannerOverlayPainter()),
                ),
              ),

              // ── បន្ទាត់ស្កេនរត់ ──
              if (_ctrl != null)
                Center(
                  child: SizedBox(
                    width: side, height: side,
                    child: const IgnorePointer(child: _ScanLine()),
                  ),
                ),

              // ── avatar logo ធនាគារ ពេលស្កេនឃើញ ──
              if (_detectedBank != null)
                Positioned.fill(
                  child: IgnorePointer(
                    child: _DetectedBankReveal(
                      key: ValueKey(_detectedBank),
                      code: _detectedBank!,
                      label: _bankNameFor(_detectedBank!),
                    ),
                  ),
                ),

              // ── Top bar: AURA · ខ្ញុំស្កេន · X ──
              Positioned(
                top: 0, left: 0, right: 0,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    child: Row(children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('AURA',
                              style: TextStyle(color: Colors.white,
                                  fontSize: 22, fontWeight: FontWeight.w900,
                                  letterSpacing: 3)),
                          Container(
                            margin: const EdgeInsets.only(left: 2, top: 2),
                            width: 5, height: 9, color: C.abaRed,
                          ),
                        ],
                      ),
                      const SizedBox(width: 12),
                      Text('ខ្ញុំស្កេន',
                          style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 14, fontWeight: FontWeight.w600)),
                      const Spacer(),
                      GestureDetector(
                        onTap: _close,
                        child: Container(
                          width: 40, height: 40,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.35),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.close,
                              color: Colors.white, size: 20),
                        ),
                      ),
                    ]),
                  ),
                ),
              ),

              // ── ចំណុចកណ្ដាល៖ អនុសាសន៍ ──
              if (_detectedBank == null)
                Align(
                  alignment: const Alignment(0, 0.78),
                  child: Text(
                      _ctrl == null
                          ? 'កំពុងដំណើរការព័ត៌មាន QR…'
                          : 'តម្រង់កាមេរ៉ាទៅ QR របស់អ្នកទទួល',
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                          fontSize: 12.5, fontWeight: FontWeight.w500)),
                ),
            ]);
          }),
        ),

        // ── បារខ្មៅខាងក្រោម ──
        _scannerBottomPanel(context),
      ]),
    );
  }

  Widget _scannerBottomPanel(BuildContext context) => Container(
        width: double.infinity,
        color: Colors.black,
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.only(top: 18, bottom: 12),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                _scannerBtn(
                  icon: _torchOn
                      ? Icons.flashlight_on
                      : Icons.flashlight_off,
                  label: 'ពិល',
                  onTap: _toggleTorch,
                ),
                const SizedBox(width: 40),
                _scannerBtn(
                  icon: Icons.qr_code_2,
                  label: 'QR របស់ខ្ញុំ',
                  onTap: () => _setScan(false),
                ),
              ]),
              const SizedBox(height: 16),
              _bankStrip(),
            ]),
          ),
        ),
      );

  Widget _scannerBtn({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
  }) =>
      GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 52, height: 52,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
            ),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(height: 6),
          Text(label,
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.85),
                  fontSize: 11, fontWeight: FontWeight.w600)),
        ]),
      );

  /// បន្ទះ logo ធនាគារ ២ ជួរ — កញ្ចក់ស្រាលលើផ្ទៃខ្មៅ
  Widget _bankStrip() => Container(
        margin: const EdgeInsets.symmetric(horizontal: 16),
        padding: const EdgeInsets.fromLTRB(10, 12, 10, 9),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [Colors.white.withValues(alpha: 0.11),
                Colors.white.withValues(alpha: 0.035)],
            begin: Alignment.topLeft, end: Alignment.bottomRight),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          boxShadow: [BoxShadow(
              color: Colors.black.withValues(alpha: 0.35),
              blurRadius: 18, offset: const Offset(0, 8))],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          _bankLogoRow([
            for (final c in _scannerBanks.sublist(0, 8)) BankLogo(code: c, size: 28),
          ]),
          const SizedBox(height: 7),
          _bankLogoRow([
            for (final c in _scannerBanks.sublist(8)) BankLogo(code: c, size: 28),
            const _SecuritySeal(),
          ]),
          const SizedBox(height: 9),
          Text('ធនាគារ និងកាបូបឌីជីថល · សុវត្ថិភាពខ្ពស់',
              style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.5),
                  fontSize: 9.5, fontWeight: FontWeight.w600,
                  letterSpacing: 0.3)),
        ]),
      );

  Widget _bankLogoRow(List<Widget> cells) => Row(children: [
        for (final w in cells) Expanded(child: Center(child: w)),
      ]);
}

// ============================================================================
//  QR SCANNER OVERLAY PAINTER  —  ងងឹតខាងក្រៅ + ជ្រុងស 4
// ============================================================================
class QrScannerOverlayPainter extends CustomPainter {
  final Color overlayColor;
  final Color cornerColor;
  final double borderRadius;

  const QrScannerOverlayPainter({
    this.overlayColor = const Color(0xB3000000),
    this.cornerColor = Colors.white,
    this.borderRadius = 18,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height) * 0.70;
    final rect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: side,
      height: side,
    );
    final rrect =
        RRect.fromRectAndRadius(rect, Radius.circular(borderRadius));

    // ១. ផ្ទៃងងឹត លើកលែងក្រឡាការេ
    final overlay = Path.combine(
      PathOperation.difference,
      Path()..addRect(Offset.zero & size),
      Path()..addRRect(rrect),
    );
    canvas.drawPath(overlay, Paint()..color = overlayColor);

    // ២. ជ្រុងស ៤
    final p = Paint()
      ..color = cornerColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;

    final len = side * 0.16;
    final r = borderRadius;
    final l = rect.left, t = rect.top, rt = rect.right, b = rect.bottom;

    // top-left
    canvas.drawPath(
        Path()
          ..moveTo(l, t + len)
          ..lineTo(l, t + r)
          ..quadraticBezierTo(l, t, l + r, t)
          ..lineTo(l + len, t),
        p);
    // top-right
    canvas.drawPath(
        Path()
          ..moveTo(rt - len, t)
          ..lineTo(rt - r, t)
          ..quadraticBezierTo(rt, t, rt, t + r)
          ..lineTo(rt, t + len),
        p);
    // bottom-right
    canvas.drawPath(
        Path()
          ..moveTo(rt, b - len)
          ..lineTo(rt, b - r)
          ..quadraticBezierTo(rt, b, rt - r, b)
          ..lineTo(rt - len, b),
        p);
    // bottom-left
    canvas.drawPath(
        Path()
          ..moveTo(l + len, b)
          ..lineTo(l + r, b)
          ..quadraticBezierTo(l, b, l, b - r)
          ..lineTo(l, b - len),
        p);
  }

  @override
  bool shouldRepaint(covariant QrScannerOverlayPainter old) =>
      old.overlayColor != overlayColor ||
      old.cornerColor != cornerColor ||
      old.borderRadius != borderRadius;
}

// ============================================================================
//  SCAN LINE  —  បន្ទាត់ក្រហមរត់ឡើងចុះ
// ============================================================================
// ============================================================================
//  SCANNER PROCESSING BACKDROP  —  កាមេរ៉ាបិទ ពេលកំពុងដំណើរការ QR
// ============================================================================
class _ScannerProcessingBackdrop extends StatelessWidget {
  const _ScannerProcessingBackdrop();

  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF02243A), Color(0xFF033553), Color(0xFF02243A)],
            begin: Alignment.topLeft, end: Alignment.bottomRight,
          ),
        ),
        child: const Center(child: SizedBox(
          width: 34, height: 34,
          child: CircularProgressIndicator(
              strokeWidth: 2.6, color: Colors.white),
        )),
      );
}

class _ScanLine extends StatefulWidget {
  const _ScanLine();
  @override
  State<_ScanLine> createState() => _ScanLineState();
}

class _ScanLineState extends State<_ScanLine>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2200))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => Align(
            alignment: Alignment(0, _c.value * 2 - 1),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Container(
                height: 2,
                width: double.infinity,
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [
                    Colors.transparent,
                    C.abaRed.withValues(alpha: 0.9),
                    Colors.transparent,
                  ]),
                  boxShadow: [
                    BoxShadow(
                      color: C.abaRed.withValues(alpha: 0.6),
                      blurRadius: 12,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

// ============================================================================
//  SECURITY SEAL  —  ត្រាសុវត្ថិភាពខ្ពស់ (ពន្លឺរត់ជុំវិញ)
// ============================================================================
class _SecuritySeal extends StatefulWidget {
  const _SecuritySeal();
  @override
  State<_SecuritySeal> createState() => _SecuritySealState();
}

class _SecuritySealState extends State<_SecuritySeal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2600))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, __) {
          final t = _c.value;
          final glow = 0.5 + 0.5 * math.sin(t * 2 * math.pi);
          return SizedBox(
            width: 36, height: 36,
            child: Stack(alignment: Alignment.center, children: [
              CustomPaint(
                size: const Size(36, 36),
                painter: _CometRingPainter(t, C.accentGold, width: 2.4),
              ),
              Container(
                width: 27, height: 27,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(9),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF0E5E86), Color(0xFF033553)],
                    begin: Alignment.topLeft, end: Alignment.bottomRight),
                  border: Border.all(
                      color: C.accentGold.withValues(alpha: 0.55), width: 1),
                  boxShadow: [BoxShadow(
                      color: C.accentGold.withValues(alpha: 0.20 + 0.25 * glow),
                      blurRadius: 10, spreadRadius: 1)],
                ),
                child: ShaderMask(
                  blendMode: BlendMode.srcATop,
                  shaderCallback: (r) => LinearGradient(
                    colors: [
                      Colors.white.withValues(alpha: 0.45),
                      Colors.white,
                      Colors.white,
                      Colors.white.withValues(alpha: 0.45),
                    ],
                    stops: const [0.0, 0.38, 0.55, 1.0],
                    transform: _SkeletonSlide(t),
                  ).createShader(r),
                  child: const Icon(Icons.gpp_good_rounded, size: 15,
                      color: Colors.white),
                ),
              ),
            ]),
          );
        },
      );
}

// ============================================================================
//  DETECTED BANK REVEAL  —  magic reveal ពេលស្កេនឃើញធនាគារ
// ============================================================================
class _DetectedBankReveal extends StatefulWidget {
  final String code;
  final String label;
  const _DetectedBankReveal({super.key, required this.code, required this.label});
  @override
  State<_DetectedBankReveal> createState() => _DetectedBankRevealState();
}

class _DetectedBankRevealState extends State<_DetectedBankReveal>
    with TickerProviderStateMixin {
  late final AnimationController _in = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 620))..forward();
  late final AnimationController _spin = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2400))..repeat();
  late final AnimationController _pulse = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1500))
    ..repeat(reverse: true);

  @override
  void dispose() {
    _in.dispose();
    _spin.dispose();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: Listenable.merge([_in, _spin, _pulse]),
        builder: (_, __) {
          final inT = _in.value;
          final e = Curves.easeOutCubic.transform(inT);
          final pop = Curves.easeOutBack.transform(inT);
          final check = inT < 0.45
              ? 0.0
              : Curves.easeOutBack.transform((inT - 0.45) / 0.55);
          final spin = _spin.value;
          final beat = 0.5 + 0.5 * math.sin(_pulse.value * math.pi);
          return Container(
            color: const Color(0xFF021C2C).withValues(alpha: 0.72 * e),
            alignment: Alignment.center,
            child: Transform.translate(
              offset: Offset(0, 18 * (1 - e)),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(
                  width: 190, height: 190,
                  child: Stack(alignment: Alignment.center, children: [
                    // ពន្លឺ halo ដកដង្ហើម
                    Opacity(
                      opacity: e,
                      child: Container(
                        width: 132 + 12 * beat,
                        height: 132 + 12 * beat,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(colors: [
                            C.accentGold.withValues(alpha: 0.34),
                            C.accent.withValues(alpha: 0.10),
                            Colors.transparent,
                          ], stops: const [0.0, 0.55, 1.0]),
                        ),
                      ),
                    ),
                    // រង្វង់ពន្លឺរត់
                    Opacity(
                      opacity: e,
                      child: CustomPaint(
                        size: const Size(176, 176),
                        painter: _CometRingPainter(spin, C.accentGold, width: 3),
                      ),
                    ),
                    Opacity(
                      opacity: e * 0.5,
                      child: Container(
                        width: 176, height: 176,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                              color: Colors.white.withValues(alpha: 0.12),
                              width: 1),
                        ),
                      ),
                    ),
                    // ផ្កាយតូចៗលេចធ្លោ
                    for (var i = 0; i < 6; i++)
                      Transform.rotate(
                        angle: spin * 2 * math.pi + i * math.pi / 3,
                        child: Transform.translate(
                          offset: const Offset(0, -88),
                          child: Opacity(
                            opacity: e *
                                (0.25 + 0.5 * ((_pulse.value + i / 6) % 1.0)),
                            child: Container(
                              width: i.isEven ? 3.5 : 2.5,
                              height: i.isEven ? 3.5 : 2.5,
                              decoration: const BoxDecoration(
                                  color: C.accentGold, shape: BoxShape.circle),
                            ),
                          ),
                        ),
                      ),
                    // កាត logo + ពន្លឺរអិល + សញ្ញាធីក
                    Opacity(
                      opacity: e,
                      child: Transform.rotate(
                        angle: -0.10 * (1 - e),
                        child: Transform.scale(
                          scale: 0.55 + 0.45 * pop,
                          child: SizedBox(
                            width: 124, height: 124,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(26),
                                  child: Stack(children: [
                                    BankLogo(code: widget.code, size: 104),
                                    Positioned.fill(
                                      child: IgnorePointer(
                                        child: Transform.translate(
                                          offset: Offset(-170 + 340 * e, 0),
                                          child: Transform.rotate(
                                            angle: 0.5,
                                            child: Center(
                                              child: Container(
                                                width: 46, height: 240,
                                                decoration: BoxDecoration(
                                                  gradient: LinearGradient(
                                                    colors: [
                                                      Colors.transparent,
                                                      Colors.white.withValues(
                                                          alpha: 0.55),
                                                      Colors.transparent,
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ]),
                                ),
                                Positioned(
                                  right: 0, bottom: 0,
                                  child: Transform.scale(
                                    scale: check,
                                    child: Container(
                                      width: 34, height: 34,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        gradient: const LinearGradient(
                                          colors: [C.accentGold,
                                              Color(0xFFE0A93B)],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight),
                                        border: Border.all(
                                            color: Colors.white, width: 2),
                                        boxShadow: [BoxShadow(
                                            color: Colors.black.withValues(
                                                alpha: 0.35),
                                            blurRadius: 10,
                                            offset: const Offset(0, 4))],
                                      ),
                                      child: const Icon(Icons.check_rounded,
                                          color: Colors.white, size: 19),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 6),
                Opacity(
                  opacity: e,
                  child: Transform.translate(
                    offset: Offset(0, 12 * (1 - e)),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(widget.label,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: Colors.white,
                              fontSize: 17, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 5),
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(Icons.verified_user_rounded,
                            size: 12, color: C.accentGold),
                        const SizedBox(width: 5),
                        Text('បានរកឃើញ QR ដោយសុវត្ថិភាព',
                            style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.75),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600)),
                      ]),
                    ]),
                  ),
                ),
              ]),
            ),
          );
        },
      );
}

/// រង្វង់ comet — ពន្លឺមួយកំណាត់រត់ជុំវិញ
class _CometRingPainter extends CustomPainter {
  final double t;
  final Color color;
  final double width;
  const _CometRingPainter(this.t, this.color, {this.width = 3});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..shader = SweepGradient(
        colors: [
          color.withValues(alpha: 0.0),
          color.withValues(alpha: 0.0),
          color.withValues(alpha: 0.35),
          color.withValues(alpha: 0.95),
          Colors.white.withValues(alpha: 0.95),
          color.withValues(alpha: 0.0),
        ],
        stops: const [0.0, 0.60, 0.74, 0.88, 0.93, 1.0],
        transform: GradientRotation(t * 2 * math.pi),
      ).createShader(rect);
    canvas.drawCircle(rect.center, (size.shortestSide - width) / 2, paint);
  }

  @override
  bool shouldRepaint(covariant _CometRingPainter old) =>
      old.t != t || old.color != color || old.width != width;
}

// ============================================================================
//  BUDGETS
// ============================================================================
class BudgetsScreen extends StatefulWidget {
  const BudgetsScreen({super.key});
  @override
  State<BudgetsScreen> createState() => _BudgetsScreenState();
}

class _BudgetsScreenState extends State<BudgetsScreen> {
  @override
  void initState() {
    super.initState();
    bank.loadBudgets();
  }

  Future<void> _add() async {
    final amtCtrl = TextEditingController();
    String? selectedCat;
    final categories = ['ទិញទំនិញ', 'អាហារ', 'វិក្កយបត្រ',
      'ដឹកជញ្ជូន', 'កម្សាន្ត', 'កម្ចី', 'សន្សំ'];
    await showModalBottomSheet(
      context: context, isScrollControlled: true, showDragHandle: true,
      backgroundColor: context.card,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20,
              MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: Column(mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('បន្ថែមថវិកា', style: TextStyle(fontSize: 17,
                fontWeight: FontWeight.w700, color: ctx.ink)),
            const SizedBox(height: 16),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final c in categories)
                ChoiceChip(
                    label: Text(c, style: const TextStyle(fontSize: 11)),
                    selected: selectedCat == c,
                    onSelected: (_) => setS(() => selectedCat = c)),
            ]),
            const SizedBox(height: 16),
            NeuField(controller: amtCtrl, label: 'ថវិកា (\$)',
                icon: Icons.attach_money,
                keyboardType: const TextInputType.numberWithOptions(
                    decimal: true)),
            const SizedBox(height: 20),
            NeuButton(label: 'រក្សាទុក', icon: Icons.check, onPressed: () {
              final a = parseAmt(amtCtrl.text);
              if (selectedCat == null || a == null) {
                toast(ctx, 'សូមបំពេញ', error: true);
                return;
              }
              Navigator.pop(ctx);
              bank.addBudget(selectedCat!, a);
            }),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => sb(() => Scaffold(
        appBar: AppBar(title: const Text('ថវិកា'),
            actions: [IconButton(icon: const Icon(Icons.add), onPressed: _add)]),
        body: bank.budgets.isEmpty
            ? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.savings_outlined, size: 64, color: context.muted),
                  Text('មិនទាន់មានថវិកា',
                      style: TextStyle(fontSize: 16, color: context.muted)),
                  const SizedBox(height: 8),
                  NeuButton(label: 'បង្កើត', icon: Icons.add,
                      fullWidth: false, onPressed: _add),
                ]))
            : ListView(padding: const EdgeInsets.all(16), children: [
                for (final b in bank.budgets)
                  Padding(padding: const EdgeInsets.only(bottom: 14),
                      child: NeuBox(padding: const EdgeInsets.all(16),
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  Container(width: 36, height: 36,
                                      decoration: BoxDecoration(
                                          color: catColor(b.category)
                                              .withValues(alpha: 0.15),
                                          shape: BoxShape.circle),
                                      child: Icon(Icons.category,
                                          color: catColor(b.category),
                                          size: 18)),
                                  const SizedBox(width: 12),
                                  Expanded(child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(b.category, style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 14, color: context.ink)),
                                        Text(
                                            b.overBudget
                                                ? 'លើស ${money(b.spent - b.amount)}'
                                                : 'នៅសល់ ${money(b.remaining)}',
                                            style: TextStyle(fontSize: 11,
                                                color: b.overBudget
                                                    ? C.accentRed
                                                    : C.accentGreen,
                                                fontWeight: FontWeight.w600)),
                                      ])),
                                  IconButton(
                                      icon: const Icon(Icons.delete_outline,
                                          color: C.accentRed, size: 20),
                                      onPressed: () => bank.deleteBudget(b.id)),
                                ]),
                                const SizedBox(height: 12),
                                ClipRRect(borderRadius: BorderRadius.circular(8),
                                    child: LinearProgressIndicator(
                                        value: b.percent, minHeight: 8,
                                        backgroundColor:
                                            Colors.white.withValues(alpha: 0.10),
                                        valueColor: AlwaysStoppedAnimation(
                                            b.overBudget
                                                ? C.accentRed : C.accent))),
                                const SizedBox(height: 8),
                                Row(
                                    mainAxisAlignment:
                                        MainAxisAlignment.spaceBetween,
                                    children: [
                                      Text(money(b.spent), style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: context.ink)),
                                      Text(
                                          '${(b.percent * 100).toStringAsFixed(0)}% / ${money(b.amount)}',
                                          style: TextStyle(fontSize: 11,
                                              color: context.muted)),
                                    ]),
                              ]))),
              ]),
      ));
}

// ============================================================================
//  REMINDERS
// ============================================================================
class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});
  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  @override
  void initState() {
    super.initState();
    bank.loadReminders();
  }

  Future<void> _add() async {
    final titleCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    DateTime due = DateTime.now().add(const Duration(days: 7));
    await showModalBottomSheet(
      context: context, isScrollControlled: true, showDragHandle: true,
      backgroundColor: context.card,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20,
              MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('បន្ថែមការរំលឹក', style: TextStyle(fontSize: 17,
                  fontWeight: FontWeight.w700, color: ctx.ink)),
              const SizedBox(height: 16),
              NeuField(controller: titleCtrl, label: 'ចំណងជើង',
                  icon: Icons.title),
              const SizedBox(height: 12),
              NeuField(controller: amtCtrl, label: 'ចំនួន (\$)',
                  icon: Icons.attach_money,
                  keyboardType: const TextInputType.numberWithOptions(
                      decimal: true)),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: () async {
                  final p = await showDatePicker(context: ctx,
                      initialDate: due, firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)));
                  if (p != null) setS(() => due = p);
                },
                child: NeuBox(inset: true,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 14),
                    child: Row(children: [
                      Icon(Icons.calendar_today, size: 18, color: ctx.muted),
                      const SizedBox(width: 10),
                      Text('${due.day}/${due.month}/${due.year}',
                          style: TextStyle(color: ctx.ink, fontSize: 13)),
                    ])),
              ),
              const SizedBox(height: 20),
              NeuButton(label: 'រក្សាទុក', icon: Icons.check, onPressed: () {
                final a = parseAmt(amtCtrl.text);
                if (titleCtrl.text.trim().isEmpty || a == null) {
                  toast(ctx, 'សូមបំពេញ', error: true);
                  return;
                }
                Navigator.pop(ctx);
                bank.addReminder(titleCtrl.text.trim(), a, due);
              }),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => sb(() => Scaffold(
        appBar: AppBar(title: const Text('ការរំលឹក'),
            actions: [IconButton(icon: const Icon(Icons.add), onPressed: _add)]),
        body: bank.reminders.isEmpty
            ? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.notifications_none, size: 64, color: context.muted),
                  Text('មិនទាន់មាន', style: TextStyle(fontSize: 16,
                      color: context.muted)),
                  const SizedBox(height: 8),
                  NeuButton(label: 'បន្ថែម', icon: Icons.add,
                      fullWidth: false, onPressed: _add),
                ]))
            : ListView(padding: const EdgeInsets.all(16), children: [
                for (final r in bank.reminders)
                  Padding(padding: const EdgeInsets.only(bottom: 12),
                      child: NeuBox(padding: const EdgeInsets.all(14),
                          child: Row(children: [
                            Container(width: 44, height: 44,
                                decoration: BoxDecoration(
                                    color: (r.paid ? C.accentGreen
                                        : r.isOverdue ? C.accentRed
                                        : r.isDueSoon ? C.accentGold
                                        : C.accent).withValues(alpha: 0.15),
                                    shape: BoxShape.circle),
                                child: Icon(r.paid ? Icons.check : r.icon,
                                    color: r.paid ? C.accentGreen
                                        : r.isOverdue ? C.accentRed
                                        : r.isDueSoon ? C.accentGold
                                        : C.accent, size: 20)),
                            const SizedBox(width: 12),
                            Expanded(child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min, children: [
                              Text(r.title, style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5, color: context.ink)),
                              Text(
                                  r.paid ? 'បានបង់'
                                      : r.isOverdue
                                          ? 'ហួស ${-r.daysLeft} ថ្ងៃ'
                                          : '${r.daysLeft} ថ្ងៃ',
                                  style: TextStyle(fontSize: 11,
                                      color: r.paid ? C.accentGreen
                                          : r.isOverdue ? C.accentRed
                                          : context.muted)),
                            ])),
                            Column(crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(money(r.amount), style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13, color: context.ink)),
                                  if (!r.paid)
                                    GestureDetector(
                                      onTap: () =>
                                          bank.toggleReminder(r.id, true),
                                      child: const Text('បង់',
                                          style: TextStyle(fontSize: 11,
                                              color: C.accentGreen,
                                              fontWeight: FontWeight.w700)),
                                    ),
                                ]),
                            IconButton(
                                icon: const Icon(Icons.delete_outline, size: 18,
                                    color: C.accentRed),
                                onPressed: () => bank.deleteReminder(r.id)),
                          ]))),
              ]),
      ));
}

// ============================================================================
//  RECURRING
// ============================================================================
class RecurringScreen extends StatefulWidget {
  const RecurringScreen({super.key});
  @override
  State<RecurringScreen> createState() => _RecurringScreenState();
}

class _RecurringScreenState extends State<RecurringScreen> {
  @override
  void initState() {
    super.initState();
    bank.loadRecurring();
  }

  Future<void> _add() async {
    if (bank.cards.isEmpty) return;
    final titleCtrl = TextEditingController();
    final amtCtrl = TextEditingController();
    DateTime next = DateTime.now().add(const Duration(days: 30));
    String frequency = 'monthly';
    int cardId = bank.cards.first.id;
    await showModalBottomSheet(
      context: context, isScrollControlled: true, showDragHandle: true,
      backgroundColor: context.card,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20,
              MediaQuery.of(ctx).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('ស្វ័យប្រវត្តិ', style: TextStyle(fontSize: 17,
                  fontWeight: FontWeight.w700, color: ctx.ink)),
              const SizedBox(height: 16),
              NeuField(controller: titleCtrl, label: 'ចំណងជើង',
                  icon: Icons.title),
              const SizedBox(height: 12),
              NeuField(controller: amtCtrl, label: 'ចំនួន (\$)',
                  icon: Icons.attach_money,
                  keyboardType: const TextInputType.numberWithOptions(
                      decimal: true)),
              const SizedBox(height: 12),
              Wrap(spacing: 8, children: [
                for (final f in ['weekly', 'monthly', 'yearly'])
                  ChoiceChip(
                      label: Text(f, style: const TextStyle(fontSize: 11)),
                      selected: frequency == f,
                      onSelected: (_) => setS(() => frequency = f)),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                const Icon(Icons.account_balance_wallet_outlined,
                    size: 18, color: C.accent),
                const SizedBox(width: 8),
                Text('គណនីរបស់អ្នក · Aura Bank',
                    style: TextStyle(fontSize: 12.5, color: ctx.muted)),
              ]),
              const SizedBox(height: 20),
              NeuButton(label: 'រក្សាទុក', icon: Icons.check, onPressed: () {
                final a = parseAmt(amtCtrl.text);
                if (titleCtrl.text.trim().isEmpty || a == null) {
                  toast(ctx, 'សូមបំពេញ', error: true);
                  return;
                }
                Navigator.pop(ctx);
                bank.addRecurring(title: titleCtrl.text.trim(), amount: a,
                    cardId: cardId, nextDate: next, frequency: frequency);
              }),
            ]),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => sb(() => Scaffold(
        appBar: AppBar(title: const Text('ស្វ័យប្រវត្តិ'),
            actions: [IconButton(icon: const Icon(Icons.add), onPressed: _add)]),
        body: bank.recurring.isEmpty
            ? Center(child: Column(mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.repeat, size: 64, color: context.muted),
                  Text('មិនទាន់មាន', style: TextStyle(fontSize: 15,
                      color: context.muted)),
                  const SizedBox(height: 8),
                  NeuButton(label: 'បង្កើត', icon: Icons.add,
                      fullWidth: false, onPressed: _add),
                ]))
            : ListView(padding: const EdgeInsets.all(16), children: [
                for (final r in bank.recurring)
                  Padding(padding: const EdgeInsets.only(bottom: 12),
                      child: NeuBox(padding: const EdgeInsets.all(14),
                          child: Row(children: [
                            Container(width: 44, height: 44,
                                decoration: BoxDecoration(
                                    color: (r.active ? C.accent : context.muted)
                                        .withValues(alpha: 0.15),
                                    shape: BoxShape.circle),
                                child: Icon(r.icon,
                                    color: r.active ? C.accent : context.muted,
                                    size: 20)),
                            const SizedBox(width: 12),
                            Expanded(child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min, children: [
                              Text(r.title, style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5, color: context.ink)),
                              Text(
                                  '${r.frequency} • ${r.nextDate.day}/${r.nextDate.month}',
                                  style: TextStyle(fontSize: 11,
                                      color: context.muted)),
                            ])),
                            Column(crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(money(r.amount), style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13, color: context.ink)),
                                  Switch(value: r.active,
                                      activeThumbColor: C.accent,
                                      onChanged: (v) =>
                                          bank.toggleRecurring(r.id, v)),
                                ]),
                            IconButton(
                                icon: const Icon(Icons.delete_outline, size: 18,
                                    color: C.accentRed),
                                onPressed: () => bank.deleteRecurring(r.id)),
                          ]))),
              ]),
      ));
}

// ============================================================================
//  ACHIEVEMENTS
// ============================================================================
class AchievementsScreen extends StatefulWidget {
  const AchievementsScreen({super.key});
  @override
  State<AchievementsScreen> createState() => _AchievementsScreenState();
}

class _AchievementsScreenState extends State<AchievementsScreen> {
  @override
  void initState() {
    super.initState();
    bank.loadAchievements();
    bank.loadStreak();
  }

  @override
  Widget build(BuildContext context) => sb(() => Scaffold(
        appBar: AppBar(title: const Text('សមិទ្ធផល')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          NeuBox(padding: const EdgeInsets.all(20), child: Row(children: [
            Container(padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: C.accentGold.withValues(alpha: 0.15),
                    shape: BoxShape.circle),
                child: const Text('🔥', style: TextStyle(fontSize: 28))),
            const SizedBox(width: 16),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('ចូលប្រើ', style: TextStyle(fontSize: 12, color: context.muted)),
                  Text('${bank.streakDays} ថ្ងៃ', style: TextStyle(
                      fontSize: 24, fontWeight: FontWeight.w800,
                      color: context.ink)),
                  Text('សរុប ${bank.streakTotal}',
                      style: TextStyle(fontSize: 11, color: context.muted)),
                ])),
            NeuButton(label: 'ចុះហត្ថលេខា', icon: Icons.touch_app,
                fullWidth: false, height: 42, onPressed: () async {
              final isNew = await bank.checkInStreak();
              if (context.mounted) {
                toast(context, isNew ? 'បាន! 🎉' : 'រួចហើយ');
              }
            }),
          ])),
          const SectionTitle('សមិទ្ធផល'),
          GridView.count(
            crossAxisCount: 2, shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12, mainAxisSpacing: 12,
            childAspectRatio: 1.15,
            children: [
              for (final a in bank.achievements)
                NeuBox(padding: const EdgeInsets.all(14),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(a.icon, style: TextStyle(fontSize: 42,
                              color: a.unlocked ? null : Colors.grey)),
                          const SizedBox(height: 8),
                          Text(a.title, textAlign: TextAlign.center,
                              style: TextStyle(fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                  color: a.unlocked
                                      ? context.ink : context.muted)),
                          Text(a.desc, textAlign: TextAlign.center,
                              maxLines: 2, overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 10,
                                  color: context.muted)),
                          if (!a.unlocked)
                            Padding(padding: const EdgeInsets.only(top: 4),
                                child: Icon(Icons.lock, size: 14,
                                    color: context.muted)),
                        ])),
            ],
          ),
        ]),
      ));
}

// ============================================================================
//  GOOGLE AUTH SERVICE
// ============================================================================
class GoogleAuthService {
  static final FirebaseAuth _auth = FirebaseAuth.instance;

  static Future<UserCredential?> signInWithGoogle() async {
    try {
      // Firebase ចាប់ផ្ដើមនៅខាងក្រោយ — រង់ចាំឱ្យរួចមុនប្រើ auth
      await firebaseReady;
      if (kIsWeb) {
        final GoogleAuthProvider googleProvider = GoogleAuthProvider();
        return await _auth.signInWithPopup(googleProvider);
      } else {
        final GoogleSignIn googleSignIn = GoogleSignIn(
          serverClientId: '928292933131-6f82trqaubjp9hgeuvjckcd3m8ug84hq.apps.googleusercontent.com',
        );
        final GoogleSignInAccount? googleUser = await googleSignIn.signIn();
        if (googleUser == null) return null;
        final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
        final credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );
        return await _auth.signInWithCredential(credential);
      }
    } catch (e) {
      print('Google Sign-In Error: $e');
      return null;
    }
  }

  static Future<void> signOut() async {
    if (!kIsWeb) {
      await GoogleSignIn().signOut();
    }
    await _auth.signOut();
  }
}

// ============================================================================
//  NOTIFICATION SERVICE (FCM)
// ============================================================================
class NotificationService {
  static const String channelId = 'bank_channel';
  static const String channelName = 'Aura Bank';
  static const String channelDesc = 'ការជូនដំណឹងប្រតិបត្តិការ Aura Bank';

  static final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  static bool _ready = false;
  static int _seq = 0;

  static AndroidNotificationDetails _details(
          AndroidBitmap<Object>? large, String body) =>
      AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDesc,
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
        category: AndroidNotificationCategory.message,
        styleInformation: BigTextStyleInformation(body),
        largeIcon: large,
      );

  static Future<void> initialize() async {
    if (kIsWeb) return;
    try {
      await FirebaseMessaging.instance.requestPermission(
        alert: true, badge: true, sound: true,
      );
    } catch (_) {}
    try {
      const AndroidInitializationSettings androidSettings =
          AndroidInitializationSettings('@mipmap/ic_launcher');
      const InitializationSettings settings =
          InitializationSettings(android: androidSettings);
      await _localNotifications.initialize(
        settings,
        onDidReceiveNotificationResponse: (_) => bank.syncIfChanged(),
      );
      final android = _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      // Android 13+ ត្រូវសុំ permission សម្រាប់ notification ក្នុង app
      await android?.requestNotificationsPermission();
      await _ensureChannel();
      _ready = true;
    } catch (e) {
      print('❌ Local notifications init failed: $e');
    }

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      final n = message.notification;
      if (n != null) {
        final title = n.title ?? 'Aura Bank';
        final body = n.body ?? '';
        // ត្រូវប្រើ id តែមួយជាមួយ polling ដើម្បីកុំឲ្យ notification ដូចគ្នាបង្ហាញ ២ ដង
        final rawId = message.data['notification_id'] ??
            (message.data['type'] == 'otp' ? message.data['id'] : null);
        final notifId = int.tryParse(rawId?.toString() ?? '');
        if (notifId != null) bank.notePushedNotif(notifId);
        showLocal(
          title,
          body,
          id: notifId,
          bankCode: resolveBankCode(
            explicit: message.data['bank_code']?.toString(),
            title: title,
            body: body,
          ),
        );
      }
      // សារមកពី backend (admin) → ធ្វើបច្ចុប្បន្នភាពទិន្នន័យថ្មីភ្លាម
      bank.syncIfChanged();
    });

    // Token អាចប្តូរពេល app ធ្វើបច្ចុប្បន្នភាព → ផ្ញើទៅ backend ម្តងទៀត
    try {
      FirebaseMessaging.instance.onTokenRefresh.listen((token) async {
        try {
          await ApiService.registerFcmToken(token);
          print('✅ FCM token refreshed and registered');
        } catch (_) {}
      });
    } catch (_) {}
  }

  static Future<void> _ensureChannel() async {
    final android = _localNotifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        channelId,
        channelName,
        description: channelDesc,
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
      ),
    );
  }

  /// បង្ហាញ notification ក្នុងទូរស័ព្ទ (FCM ផ្ទាល់ ឬ polling fallback)
  /// bankCode → រូប Logo ធនាគារជា large icon ជំនួស Logo កម្មវិធី
  static Future<void> showLocal(String title, String body,
      {int? id, String? bankCode}) async {
    if (kIsWeb) return;
    try {
      if (!_ready) {
        await _ensureChannel();
        _ready = true;
      }
      AndroidBitmap<Object>? large;
      // AURA = Logo កម្មវិធីខ្លួនឯងរួចហើយ — មិនចាំបាច់ផ្ទុករូបធំជា icon
      final code = (bankCode ?? '').trim().toUpperCase();
      final asset = code == 'AURA' ? null : BankLogo.assetFor(code);
      if (asset != null) {
        try {
          final d = await rootBundle.load(asset);
          large = ByteArrayAndroidBitmap(
              d.buffer.asUint8List(d.offsetInBytes, d.lengthInBytes));
        } catch (_) {}
      }
      final notifId = id ??
          (DateTime.now().millisecondsSinceEpoch.remainder(1 << 30) + (_seq++));
      await _localNotifications.show(
        notifId,
        title,
        body,
        NotificationDetails(android: _details(large, body)),
      );
    } catch (e) {
      print('❌ showLocal failed: $e');
    }
  }

  static Future<void> registerTokenToBackend() async {
    if (kIsWeb) return;
    for (var attempt = 1; attempt <= 3; attempt++) {
      try {
        final token = await FirebaseMessaging.instance.getToken();
        if (token != null && token.isNotEmpty) {
          final short = token.length > 16 ? token.substring(0, 16) : token;
          print('✅ FCM Token sent: $short…');
          await ApiService.registerFcmToken(token);
          print('✅ FCM Token registered on backend');
          return;
        }
      } catch (e) {
        print('❌ Failed to send FCM token (try $attempt): $e');
      }
      await Future.delayed(const Duration(seconds: 3));
    }
  }
}

// ============================================================================
//  MENU SCREENS — Help & Support / Setting & Privacy
// ============================================================================

class _DrawerIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _DrawerIconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: context.card,
            shape: BoxShape.circle,
            border: Border.all(color: context.border, width: 0.8),
          ),
          child: Icon(icon, size: 19, color: context.ink),
        ),
      );
}

class _MenuHero extends StatelessWidget {
  final IconData icon;
  final String title;
  final String body;
  const _MenuHero(
      {required this.icon, required this.title, required this.body});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          gradient: AuraGrad.brand,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
            ),
            child: Icon(icon, color: Colors.white, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w800)),
                  const SizedBox(height: 5),
                  Text(body,
                      style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.75),
                          fontSize: 11.5,
                          height: 1.5)),
                ]),
          ),
        ]),
      );
}

class _ToolTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  const _ToolTile({
    required this.icon,
    required this.color,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Container(
          decoration: BoxDecoration(
            color: context.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.border, width: 0.8),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(13),
                child: Row(children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: [
                        color.withValues(alpha: 0.20),
                        color.withValues(alpha: 0.08),
                      ]),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(icon, color: color, size: 21),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title,
                              style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: context.ink)),
                          if (subtitle != null) ...[
                            const SizedBox(height: 2),
                            Text(subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontSize: 11, color: context.muted)),
                          ],
                        ]),
                  ),
                  Icon(Icons.chevron_right_rounded,
                      color: context.muted, size: 20),
                ]),
              ),
            ),
          ),
        ),
      );
}

class _SwitchToolTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _SwitchToolTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Container(
          padding: const EdgeInsets.fromLTRB(13, 8, 8, 8),
          decoration: BoxDecoration(
            color: context.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.border, width: 0.8),
          ),
          child: Row(children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [
                  color.withValues(alpha: 0.20),
                  color.withValues(alpha: 0.08),
                ]),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: color, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: context.ink)),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style:
                            TextStyle(fontSize: 11, color: context.muted)),
                  ]),
            ),
            Switch(value: value, activeThumbColor: C.accent, onChanged: onChanged),
          ]),
        ),
      );
}

// ---------------------------------------------------------------------------
//  HELP AND SUPPORT
// ---------------------------------------------------------------------------
class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('ជំនួយ និងគាំទ្រ')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const _MenuHero(
              icon: Icons.support_agent_rounded,
              title: 'យើងនៅទីនេះដើម្បីជួយ',
              body:
                  'ជ្រើសរើសប្រធានបទខាងក្រោម ដើម្បីទទួលបានជំនួយ ការពារខ្លួនពីការបន្លំ ឬរាយការណ៍បញ្ហា។',
            ),
            const SizedBox(height: 16),
            _ToolTile(
              icon: Icons.gpp_good_rounded,
              color: C.accentGreen,
              title: 'មជ្ឈមណ្ឌលការពារការបន្លំ',
              subtitle: 'ស្គាល់សញ្ញាបន្លំ និងរបៀបការពារគណនី',
              onTap: () => push(context, const ScamProtectionScreen()),
            ),
            _ToolTile(
              icon: Icons.report_problem_rounded,
              color: C.accentGold,
              title: 'រាយការណ៍បញ្ហា',
              subtitle: 'ជូនដំណឹងពីបញ្ហាប្រតិបត្តិការ ឬកម្មវិធី',
              onTap: () => push(context, const ReportProblemScreen()),
            ),
            _ToolTile(
              icon: Icons.description_outlined,
              color: C.accent,
              title: 'លក្ខខណ្ឌ និងគោលការណ៍',
              subtitle: 'លក្ខខណ្ឌប្រើប្រាស់ និងគោលការណ៍ឯកជនភាព',
              onTap: () => push(context, const TermsPoliciesScreen()),
            ),
            _ToolTile(
              icon: Icons.chat_bubble_outline_rounded,
              color: C.accentPurple,
              title: 'ជជែកជាមួយភ្នាក់ងារ',
              subtitle: 'សន្ទនាផ្ទាល់ជាមួយក្រុមការងាររបស់យើង',
              onTap: () => push(context, const SupportChatScreen()),
            ),
          ],
        ),
      );
}

// ---------------------------------------------------------------------------
//  SCAM PROTECTION CENTER
// ---------------------------------------------------------------------------
class _ScamTip {
  final IconData icon;
  final String title;
  final String body;
  const _ScamTip(this.icon, this.title, this.body);
}

class ScamProtectionScreen extends StatelessWidget {
  const ScamProtectionScreen({super.key});

  static const _tips = [
    _ScamTip(Icons.sms_failed_outlined, 'កុំចែករំលែក OTP ឬ PIN',
        'ធនាគារមិនដែលសួរ OTP ឬ PIN តាមទូរស័ព្ទ សារ ឬតំណភ្ជាប់ឡើយ។'),
    _ScamTip(Icons.person_search_outlined, 'ពិនិត្យអ្នកទទួលមុនផ្ទេរ',
        'ប្រាកដថាឈ្មោះ និងគណនីអ្នកទទួលត្រឹមត្រូវ មុនបញ្ជាក់ OTP។'),
    _ScamTip(Icons.link_off_rounded, 'ប្រយ័ត្នតំណភ្ជាប់',
        'កុំចុចតំណដែលសុំបំពេញព័ត៌មានគណនី ឬ PIN នៅក្រៅកម្មវិធី។'),
    _ScamTip(Icons.alarm_on_rounded, 'ការប្រញាប់ជាសញ្ញាបន្លំ',
        'សារដែលគំរាមបិទគណនី ឬសន្យាផ្តល់ប្រាក់ គឺជាការបន្លំញឹកញាប់។'),
    _ScamTip(Icons.verified_user_outlined, 'រាយការណ៍ភ្លាមៗ',
        'បើសង្ស័យថាត្រូវបន្លំ សូមរាយការណ៍មកយើងភ្លាម មិនត្រូវរង់ចាំឡើយ។'),
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('មជ្ឈមណ្ឌលការពារការបន្លំ')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const _MenuHero(
              icon: Icons.gpp_good_rounded,
              title: 'ការពារខ្លួនអ្នកពីការបន្លំ',
              body:
                  'Aura Bank មិនដែលស្នើសុំ OTP ឬ PIN តាមទូរស័ព្ទទេ។ សូមអានចំណុចខាងក្រោម ដើម្បីការពារប្រាក់ និងព័ត៌មានរបស់អ្នក។',
            ),
            const SizedBox(height: 16),
            for (final t in _tips)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: NeuBox(
                  padding: const EdgeInsets.all(14),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: C.accentGreen.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: Icon(t.icon, color: C.accentGreen, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t.title,
                                style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                    color: context.ink)),
                            const SizedBox(height: 4),
                            Text(t.body,
                                style: TextStyle(
                                    fontSize: 11.5,
                                    height: 1.5,
                                    color: context.muted)),
                          ]),
                    ),
                  ]),
                ),
              ),
            const SizedBox(height: 8),
            NeuButton(
              label: 'រាយការណ៍ការបន្លំ',
              icon: Icons.shield_outlined,
              accent: C.accentRed,
              onPressed: () => push(context,
                  const ReportProblemScreen(presetCategory: 'scam')),
            ),
          ],
        ),
      );
}

// ---------------------------------------------------------------------------
//  REPORT A PROBLEM
// ---------------------------------------------------------------------------
class ReportProblemScreen extends StatefulWidget {
  final String? presetCategory;
  const ReportProblemScreen({super.key, this.presetCategory});

  @override
  State<ReportProblemScreen> createState() => _ReportProblemScreenState();
}

class _ReportProblemScreenState extends State<ReportProblemScreen> {
  static const _cats = <String, String>{
    'transfer': 'ផ្ទេរប្រាក់',
    'otp': 'OTP / សុវត្ថិភាព',
    'scam': 'ការបន្លំ',
    'app': 'កម្មវិធី',
    'other': 'ផ្សេងៗ',
  };

  late String _cat =
      _cats.containsKey(widget.presetCategory) ? widget.presetCategory! : 'transfer';
  final _msg = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _msg.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final msg = _msg.text.trim();
    if (msg.length < 10) {
      toast(context, 'សូមពណ៌នាបញ្ហាយ៉ាងតិច ១០ តួអក្សរ', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final r = await ApiService.submitSupportReport(
          category: _cat, message: msg);
      if (!mounted) return;
      await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
                backgroundColor: ctx.card,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18)),
                title: Row(children: [
                  const Icon(Icons.check_circle_rounded,
                      color: C.accentGreen),
                  const SizedBox(width: 8),
                  Text('បានផ្ញើការរាយការណ៍',
                      style: TextStyle(fontSize: 16, color: ctx.ink)),
                ]),
                content: Text(
                    'យើងបានទទួលការរាយការណ៍របស់អ្នក (លេខយោង #${r['id']})។ '
                    'ក្រុមការងារនឹងពិនិត្យ និងទាក់ទងអ្នកឆាប់ៗនេះ។',
                    style: TextStyle(color: ctx.muted, fontSize: 13, height: 1.5)),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('យល់ព្រម',
                          style: TextStyle(
                              color: C.accent,
                              fontWeight: FontWeight.w700))),
                ],
              ));
      if (!mounted) return;
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } catch (_) {
      if (mounted) toast(context, 'មិនអាចផ្ញើបាន — សូមព្យាយាមម្ដងទៀត', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('រាយការណ៍បញ្ហា')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const _MenuHero(
              icon: Icons.report_problem_rounded,
              title: 'រាយការណ៍បញ្ហាទៅយើង',
              body:
                  'ពណ៌នាបញ្ហាឱ្យបានច្បាស់ ដើម្បីឱ្យក្រុមការងារអាចពិនិត្យ និងដោះស្រាយបានរហ័ស។',
            ),
            const SizedBox(height: 18),
            Text('ប្រភេទបញ្ហា',
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: context.muted)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in _cats.entries)
                  ChoiceChip(
                    label: Text(e.value,
                        style: const TextStyle(fontSize: 12)),
                    selected: _cat == e.key,
                    onSelected: (_) => setState(() => _cat = e.key),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            NeuField(
              controller: _msg,
              label: 'ពណ៌នាបញ្ហា',
              icon: Icons.edit_note_rounded,
              maxLines: 5,
            ),
            const SizedBox(height: 8),
            Text('យ៉ាងតិច ១០ តួអក្សរ · អតិបរមា ២០០០ តួអក្សរ',
                style: TextStyle(fontSize: 11, color: context.muted)),
            const SizedBox(height: 18),
            NeuButton(
              label: _busy ? 'កំពុងផ្ញើ…' : 'ផ្ញើការរាយការណ៍',
              icon: Icons.send_rounded,
              onPressed: _busy ? null : _submit,
            ),
          ],
        ),
      );
}

// ---------------------------------------------------------------------------
//  TERMS AND POLICIES
// ---------------------------------------------------------------------------
class _PolicyCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String summary;
  final List<String> points;
  const _PolicyCard({
    required this.icon,
    required this.color,
    required this.title,
    required this.summary,
    required this.points,
  });

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Container(
          decoration: BoxDecoration(
            color: context.card,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: context.border, width: 0.8),
          ),
          child: Theme(
            data: Theme.of(context)
                .copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(horizontal: 13),
              childrenPadding:
                  const EdgeInsets.fromLTRB(13, 0, 13, 14),
              leading: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: [
                    color.withValues(alpha: 0.20),
                    color.withValues(alpha: 0.08),
                  ]),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 21),
              ),
              title: Text(title,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: context.ink)),
              subtitle: Text(summary,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11, color: context.muted)),
              iconColor: context.muted,
              collapsedIconColor: context.muted,
              children: [
                for (final p in points)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            margin: const EdgeInsets.only(top: 6),
                            width: 5,
                            height: 5,
                            decoration: BoxDecoration(
                                color: color, shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(p,
                                style: TextStyle(
                                    fontSize: 12,
                                    height: 1.6,
                                    color: context.muted)),
                          ),
                        ]),
                  ),
              ],
            ),
          ),
        ),
      );
}

class TermsPoliciesScreen extends StatelessWidget {
  const TermsPoliciesScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('លក្ខខណ្ឌ និងគោលការណ៍')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const _MenuHero(
              icon: Icons.description_outlined,
              title: 'ឯកសារផ្លូវការរបស់ Aura Bank',
              body:
                  'សូមអានលក្ខខណ្ឌប្រើប្រាស់ និងគោលការណ៍ឯកជនភាព ដើម្បីដឹងពីសិទ្ធិ និងកាតព្វកិច្ចរបស់អ្នក។',
            ),
            const SizedBox(height: 16),
            const _PolicyCard(
              icon: Icons.description_outlined,
              color: C.accent,
              title: 'លក្ខខណ្ឌប្រើប្រាស់',
              summary: 'វិធាននៃការប្រើប្រាស់សេវាធនាគារ',
              points: [
                'អ្នកត្រូវផ្តល់ព័ត៌មានត្រឹមត្រូវ និងរក្សាគណនី ព្រមទាំង PIN ដោយសុវត្ថិភាព។',
                'រាល់ប្រតិបត្តិការផ្ទេរប្រាក់ត្រូវបានផ្ទៀងផ្ទាត់នៅ server មុនពេលអនុវត្ត។',
                'សេវាកម្មអាចត្រូវផ្អាកជាបណ្តោះអាសន្ន ប្រសិនបើរកឃើញសកម្មភាពសង្ស័យ ដើម្បីការពារគណនី។',
              ],
            ),
            const _PolicyCard(
              icon: Icons.lock_outline_rounded,
              color: C.accentPurple,
              title: 'គោលការណ៍ឯកជនភាព',
              summary: 'របៀបដែលយើងរក្សាទុក និងការពារទិន្នន័យរបស់អ្នក',
              points: [
                'យើងរក្សាទុកឈ្មោះ អ៊ីមែល ទូរស័ព្ទ និងប្រវត្តិប្រតិបត្តិការ ដែលចាំបាច់សម្រាប់សេវាធនាគារ។',
                'យើងមិនលក់ ឬចែករំលែកទិន្នន័យរបស់អ្នកទៅភាគីទីបី ដើម្បីផលប្រយោជន៍ពាណិជ្ជកម្មឡើយ។',
                'អ្នកអាចលាក់សមតុល្យ នាំចេញប្រវត្តិប្រតិបត្តិការ និងមើលព័ត៌មានដែលបានរក្សាទុកបានគ្រប់ពេល។',
              ],
            ),
          ],
        ),
      );
}

// ---------------------------------------------------------------------------
//  SETTING AND PRIVACY
// ---------------------------------------------------------------------------
/// ចាកចេញ — សួរបញ្ជាក់ រួចសម្អាត session ហើយត្រឡប់ទៅផ្ទាំងដើម
Future<void> confirmLogout(BuildContext context) async {
  final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
          backgroundColor: ctx.card,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18)),
          title: Text('ចាកចេញ?', style: TextStyle(color: ctx.ink)),
          content: Text('អ្នកនឹងត្រូវចូលឡើងវិញនៅពេលក្រោយ',
              style: TextStyle(color: ctx.muted)),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text('បោះបង់',
                    style: TextStyle(color: ctx.muted))),
            TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('ចាកចេញ',
                    style: TextStyle(
                        color: C.accentRed,
                        fontWeight: FontWeight.w700))),
          ]));
  if (ok != true || !context.mounted) return;
  await bank.logout();
  tabIndex.value = 0;
  if (!context.mounted) return;
  Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const MainShell()), (r) => false);
}

class SettingPrivacyScreen extends StatelessWidget {
  const SettingPrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) => sb(() => Scaffold(
        appBar: AppBar(title: const Text('ការកំណត់ និងឯកជនភាព')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const _MenuHero(
              icon: Icons.shield_outlined,
              title: 'គ្រប់គ្រងគណនីរបស់អ្នក',
              body:
                  'សុវត្ថិភាព ភាសា និងទិន្នន័យផ្ទាល់ខ្លួន — គ្រប់គ្រងបានទាំងអស់នៅទីនេះ។',
            ),
            const SizedBox(height: 16),
            _ToolTile(
              icon: Icons.settings_outlined,
              color: C.accent,
              title: 'ការកំណត់',
              subtitle: 'ស្នាមម្រាមដៃ · លាក់សមតុល្យ · រូបិយប័ណ្ណ',
              onTap: () => push(context, const SettingsScreen()),
            ),
            _ToolTile(
              icon: Icons.privacy_tip_outlined,
              color: C.accentPurple,
              title: 'មជ្ឈមណ្ឌលឯកជនភាព',
              subtitle: 'ទិន្នន័យរក្សាទុក និងការគ្រប់គ្រង',
              onTap: () => push(context, const PrivacyCenterScreen()),
            ),
            _ToolTile(
              icon: Icons.smartphone_rounded,
              color: C.accentTeal,
              title: 'សំណើឧបករណ៍',
              subtitle: 'ស្នើសុំផ្លាស់ប្តូរ ឬជំនួយអំពីឧបករណ៍',
              onTap: () => push(context, const DeviceRequestScreen()),
            ),
            _SwitchToolTile(
              icon: Icons.dark_mode_outlined,
              color: C.accentGold,
              title: 'ចង្វាក់ងងឹត',
              subtitle: 'Dark Mode',
              value: context.isDark,
              onChanged: (_) => bank.toggleTheme(),
            ),
            _ToolTile(
              icon: Icons.translate_rounded,
              color: C.accent,
              title: 'ភាសា',
              subtitle:
                  LocaleService.languageNames[LocaleService.current] ??
                      'ភាសាខ្មែរ',
              onTap: () => push(context, const LanguageScreen()),
            ),
            if (!bank.guest)
              _ToolTile(
                icon: Icons.logout_rounded,
                color: C.accentRed,
                title: 'ចាកចេញ',
                subtitle: 'ចាកចេញពីគណនីនេះ',
                onTap: () => confirmLogout(context),
              ),
          ],
        ),
      ));
}

// ---------------------------------------------------------------------------
//  SETTINGS
// ---------------------------------------------------------------------------
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) => sb(() => Scaffold(
        appBar: AppBar(title: const Text('ការកំណត់')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            NeuBox(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(children: [
                SwitchListTile(
                  value: bank.biometric,
                  activeThumbColor: C.accent,
                  onChanged: bank.setBio,
                  secondary:
                      const Icon(Icons.fingerprint, color: C.accent),
                  title: const Text('ស្នាមម្រាមដៃ'),
                  subtitle: const Text('ចូលកម្មវិធីដោយស្នាមម្រាមដៃ',
                      style: TextStyle(fontSize: 11.5)),
                ),
                SwitchListTile(
                  value: bank.hideBalance,
                  activeThumbColor: C.accent,
                  onChanged: bank.setHide,
                  secondary: const Icon(Icons.visibility_off_outlined,
                      color: C.accent),
                  title: const Text('លាក់សមតុល្យ'),
                  subtitle: const Text('លាក់ចំនួនទឹកប្រាក់នៅផ្ទាំងដើម',
                      style: TextStyle(fontSize: 11.5)),
                ),
                ListTile(
                  leading: const Icon(Icons.currency_exchange,
                      color: C.accent),
                  title: const Text('រូបិយប័ណ្ណ'),
                  subtitle: Text(
                      bank.currencyMode == 'USD'
                          ? 'ដុល្លារអាមេរិក (USD)'
                          : 'រៀល (KHR)',
                      style: const TextStyle(fontSize: 11.5)),
                  trailing: Text(bank.currencyMode,
                      style: const TextStyle(
                          color: C.accent, fontWeight: FontWeight.w700)),
                  onTap: () {
                    bank.setCurrency(
                        bank.currencyMode == 'USD' ? 'KHR' : 'USD');
                    toast(context, 'ប្តូរទៅ ${bank.currencyMode}');
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.palette_outlined,
                      color: C.accent),
                  title: const Text('ពណ៌ផ្ទាំង'),
                  subtitle: const Text('ជ្រើសរើសពណ៌ប្រេនដែលអ្នកចូលចិត្ត',
                      style: TextStyle(fontSize: 11.5)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => push(
                      context, const ThemeCustomizationScreen()),
                ),
              ]),
            ),
          ],
        ),
      ));
}

// ---------------------------------------------------------------------------
//  PRIVACY CENTER
// ---------------------------------------------------------------------------
class PrivacyCenterScreen extends StatelessWidget {
  const PrivacyCenterScreen({super.key});

  @override
  Widget build(BuildContext context) => sb(() => Scaffold(
        appBar: AppBar(title: const Text('មជ្ឈមណ្ឌលឯកជនភាព')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const _MenuHero(
              icon: Icons.privacy_tip_outlined,
              title: 'ទិន្នន័យរបស់អ្នក ជារបស់អ្នក',
              body:
                  'យើងប្រើទិន្នន័យតែដើម្បីផ្តល់សេវាធនាគារ និងរក្សាសុវត្ថិភាពគណនីប៉ុណ្ណោះ។',
            ),
            const SizedBox(height: 16),
            Text('ទិន្នន័យដែលរក្សាទុក',
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: context.muted)),
            const SizedBox(height: 10),
            NeuBox(
              inset: true,
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
              child: Column(children: [
                InfoRow('ឈ្មោះ',
                    bank.userName.isEmpty ? '—' : bank.userName),
                InfoRow('អ៊ីមែល', bank.userEmail),
                InfoRow('ទូរស័ព្ទ',
                    bank.userPhone.isEmpty ? '—' : bank.userPhone),
                const InfoRow('ប្រតិបត្តិការ', 'សម្រាប់ប្រវត្តិ និងការផ្ទៀងផ្ទាត់'),
              ]),
            ),
            const SizedBox(height: 18),
            Text('ការគ្រប់គ្រងរបស់អ្នក',
                style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: context.muted)),
            const SizedBox(height: 10),
            _SwitchToolTile(
              icon: Icons.visibility_off_outlined,
              color: C.accentTeal,
              title: 'លាក់សមតុល្យ',
              subtitle: 'បង្ហាញសមតុល្យតែពេលអ្នកចង់',
              value: bank.hideBalance,
              onChanged: bank.setHide,
            ),
            _ToolTile(
              icon: Icons.download_outlined,
              color: C.accentGreen,
              title: 'នាំចេញទិន្នន័យ',
              subtitle: 'ទាញយកប្រវត្តិប្រតិបត្តិការជា CSV',
              onTap: () => push(context, const ExportDataScreen()),
            ),
            _ToolTile(
              icon: Icons.description_outlined,
              color: C.accent,
              title: 'គោលការណ៍ឯកជនភាព',
              subtitle: 'អានរបៀបដែលយើងការពារទិន្នន័យ',
              onTap: () => _openLegal(context, _LegalDoc.privacy),
            ),
          ],
        ),
      ));
}

// ---------------------------------------------------------------------------
//  DEVICE REQUEST
// ---------------------------------------------------------------------------
class DeviceRequestScreen extends StatefulWidget {
  const DeviceRequestScreen({super.key});

  @override
  State<DeviceRequestScreen> createState() => _DeviceRequestScreenState();
}

class _DeviceRequestScreenState extends State<DeviceRequestScreen> {
  final _msg = TextEditingController();
  bool _busy = false;

  String get _platformLabel => kIsWeb
      ? 'Web'
      : switch (defaultTargetPlatform) {
          TargetPlatform.android => 'Android',
          TargetPlatform.iOS => 'iOS',
          TargetPlatform.windows => 'Windows',
          TargetPlatform.macOS => 'macOS',
          TargetPlatform.linux => 'Linux',
          _ => 'មិនស្គាល់',
        };

  @override
  void dispose() {
    _msg.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final msg = _msg.text.trim();
    if (msg.length < 10) {
      toast(context, 'សូមពណ៌នាសំណើយ៉ាងតិច ១០ តួអក្សរ', error: true);
      return;
    }
    setState(() => _busy = true);
    try {
      final r = await ApiService.submitSupportReport(
          category: 'device', message: '[$_platformLabel] $msg');
      if (!mounted) return;
      await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
                backgroundColor: ctx.card,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18)),
                title: Row(children: [
                  const Icon(Icons.check_circle_rounded,
                      color: C.accentGreen),
                  const SizedBox(width: 8),
                  Text('បានផ្ញើសំណើ',
                      style: TextStyle(fontSize: 16, color: ctx.ink)),
                ]),
                content: Text(
                    'យើងបានទទួលសំណើរបស់អ្នក (លេខយោង #${r['id']})។ '
                    'ក្រុមការងារនឹងទាក់ទងអ្នកឆាប់ៗនេះ។',
                    style: TextStyle(color: ctx.muted, fontSize: 13, height: 1.5)),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text('យល់ព្រម',
                          style: TextStyle(
                              color: C.accent,
                              fontWeight: FontWeight.w700))),
                ],
              ));
      if (!mounted) return;
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      if (mounted) toast(context, e.message, error: true);
    } catch (_) {
      if (mounted) toast(context, 'មិនអាចផ្ញើបាន — សូមព្យាយាមម្ដងទៀត', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('សំណើឧបករណ៍')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            const _MenuHero(
              icon: Icons.smartphone_rounded,
              title: 'សំណើទាក់ទងឧបករណ៍',
              body:
                  'ប្រសិនបើអ្នកប្តូរទូរស័ព្ទ ឬជួបបញ្ហាជាមួយឧបករណ៍នេះ សូមបញ្ជាក់សំណើរបស់អ្នក។',
            ),
            const SizedBox(height: 16),
            NeuBox(
              inset: true,
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
              child: Column(children: [
                InfoRow('ឧបករណ៍បច្ចុប្បន្ន', _platformLabel),
                InfoRow('គណនី',
                    bank.userEmail.isEmpty ? '—' : bank.userEmail),
              ]),
            ),
            const SizedBox(height: 18),
            NeuField(
              controller: _msg,
              label: 'បញ្ជាក់សំណើ',
              icon: Icons.edit_note_rounded,
              maxLines: 4,
            ),
            const SizedBox(height: 8),
            Text('ឧទាហរណ៍៖ ស្នើសុំផ្លាស់ឧបករណ៍ថ្មី ឬស្នើសុំជំនួយពេលឧបករណ៍ចាស់បាត់។',
                style: TextStyle(
                    fontSize: 11, color: context.muted, height: 1.5)),
            const SizedBox(height: 18),
            NeuButton(
              label: _busy ? 'កំពុងផ្ញើ…' : 'ផ្ញើសំណើ',
              icon: Icons.send_rounded,
              onPressed: _busy ? null : _submit,
            ),
          ],
        ),
      );
}
