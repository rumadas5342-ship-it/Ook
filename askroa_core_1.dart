// ════════════════════════════════════════════════════════════════════════════
// askroa_core.dart  —  PROPRIETARY & CONFIDENTIAL
// ════════════════════════════════════════════════════════════════════════════
//
//  ██████╗  ██████╗ ███╗   ██╗ ██████╗ ████████╗    ███████╗██╗  ██╗ █████╗ ██████╗ ███████╗
//  ██╔══██╗██╔═══██╗████╗  ██║██╔═══██╗╚══██╔══╝    ██╔════╝██║  ██║██╔══██╗██╔══██╗██╔════╝
//  ██║  ██║██║   ██║██╔██╗ ██║██║   ██║   ██║       ███████╗███████║███████║██████╔╝█████╗
//  ██║  ██║██║   ██║██║╚██╗██║██║   ██║   ██║       ╚════██║██╔══██║██╔══██║██╔══██╗██╔══╝
//  ██████╔╝╚██████╔╝██║ ╚████║╚██████╔╝   ██║       ███████║██║  ██║██║  ██║██║  ██║███████╗
//  ╚═════╝  ╚═════╝ ╚═╝  ╚═══╝ ╚═════╝    ╚═╝       ╚══════╝╚═╝  ╚═╝╚═╝  ╚═╝╚═╝  ╚═╝╚══════╝
//
//  THIS FILE IS THE PROPRIETARY CORE OF ASKROA AI.
//
//  ⚠️  DO NOT SHARE THIS FILE WITH CONTRACTORS, FREELANCERS, OR THIRD PARTIES.
//  ⚠️  DO NOT COMMIT THIS FILE TO ANY PUBLIC OR SHARED REPOSITORY.
//  ⚠️  THIS FILE CONTAINS: API keys · Backend URLs · Payment secrets ·
//      AI decision logic · Premium gating logic · Rate limiting logic ·
//      Encryption keys · Security architecture · User quota system
//
//  Any unauthorized disclosure, reproduction, or distribution of this file
//  or its contents is strictly prohibited and may result in legal action.
//
//  © 2025 Askroa AI. All rights reserved.
// ════════════════════════════════════════════════════════════════════════════

library askroa_core;

import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart'
    // ignore: unused_import
    // FIX BUG-24: flutter_dotenv is imported but dotenv.load() is never called
    // in this file. The .env asset is declared in pubspec.yaml and dotenv.load()
    // must be called in main() before runApp(). See askroa_app_1.dart main().
    // Keeping import because dotenv.env[] may be referenced in askroa_app_2.dart.
    ;
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:record/record.dart';
import 'package:just_audio/just_audio.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:system_info2/system_info2.dart';
import 'package:uuid/uuid.dart';
import 'package:encrypt/encrypt.dart' as encrypt;
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:logger/logger.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart' deferred as video_player;
import 'package:camera/camera.dart' deferred as camera;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import 'package:firebase_auth/firebase_auth.dart' hide User;
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_storekit/in_app_purchase_storekit.dart';
import 'package:workmanager/workmanager.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:local_auth/local_auth.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_performance/firebase_performance.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:sqlite3_flutter_libs/sqlite3_flutter_libs.dart';
import 'package:image/image.dart' as img;
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/io.dart' as ws_io;
import 'package:collection/collection.dart';
import 'package:intl/intl.dart';
import 'package:askroa_ai/l10n/app_localizations.dart';
import 'package:http_parser/http_parser.dart';
import 'package:dio/dio.dart';
import 'package:dio_cache_interceptor/dio_cache_interceptor.dart';
// PUBSPEC-7 FIX: dio_cache_interceptor_isar_store was abandoned (no Dart 3 release).
// Replaced with dio_cache_interceptor_db_store which uses sqlite3 — already in dep tree.
import 'package:dio_cache_interceptor_db_store/dio_cache_interceptor_db_store.dart';
import 'package:path/path.dart' as path;
import 'package:video_compress/video_compress.dart' deferred as video_compress;
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:crypto/crypto.dart';
import 'package:pointycastle/export.dart' as pc;
import 'package:pool/pool.dart';
// FIX: flutter_background_service import removed — unused, saves tree-shake overhead
import 'package:webview_flutter/webview_flutter.dart' deferred as webview;
import 'package:webview_flutter_android/webview_flutter_android.dart' deferred as webview_android;
import 'package:webview_flutter_wkwebview/webview_flutter_wkwebview.dart' deferred as webview_ios;
import 'package:app_links/app_links.dart';
import 'package:web_socket_channel/status.dart' as status;
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/scheduler.dart' hide Priority;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:mutex/mutex.dart';
import 'package:async/async.dart';

part 'askroa_core_1.g.dart'; // Drift code-gen — run: dart run build_runner build --delete-conflicting-outputs
part 'askroa_core_2.dart';

// FIX (web-compile-safety): dart:io's Platform.isAndroid/isIOS/isWindows/
// isMacOS/isLinux throw UnsupportedError on web — merely *accessing* the
// getter throws, before any if/else branching logic even runs. This file
// had 28 unguarded Platform.is* call sites, including one in
// FirebaseOptions.currentPlatform that runs during app startup — meaning
// the app would crash immediately on web before reaching any UI.
//
// AppPlatform centralizes the fix: every check here is `!kIsWeb && ...`,
// so on web every isX getter safely returns false (and isWeb returns
// true) without ever touching dart:io's Platform class. kIsWeb is a
// compile-time constant from package:flutter/foundation.dart (already
// imported in this file) — it's the canonical Flutter-recommended way to
// detect web, and crucially, dead-code-eliminates the dart:io branch
// entirely on web builds rather than just runtime-guarding it.
class AppPlatform {
  AppPlatform._(); // not instantiable — static-only utility class

  static bool get isWeb => kIsWeb;
  static bool get isAndroid => !kIsWeb && Platform.isAndroid;
  static bool get isIOS => !kIsWeb && Platform.isIOS;
  static bool get isWindows => !kIsWeb && Platform.isWindows;
  static bool get isMacOS => !kIsWeb && Platform.isMacOS;
  static bool get isLinux => !kIsWeb && Platform.isLinux;

  /// True for Android or iOS (phone or tablet) — the platforms where
  /// mobile-only features (wake word, native voice, mobile IAP) are
  /// expected to work. False on web and all three desktop OSes.
  static bool get isMobile => isAndroid || isIOS;

  /// True for Windows, macOS, or Linux native desktop builds — explicitly
  /// excludes web, since "desktop" in this app's platform-gating decisions
  /// (voice/wake-word disabled) refers to native desktop apps, and web has
  /// its own separate isWeb check where the distinction matters.
  static bool get isDesktop => isWindows || isMacOS || isLinux;

  /// Human-readable label for logging/diagnostics — never throws on any
  /// platform, unlike dart:io's Platform.operatingSystem which is also
  /// unavailable on web.
  static String get label {
    if (isWeb) return 'web';
    if (isAndroid) return 'android';
    if (isIOS) return 'ios';
    if (isWindows) return 'windows';
    if (isMacOS) return 'macos';
    if (isLinux) return 'linux';
    return 'unknown';
  }

  /// Web-safe replacement for dart:io's Platform.operatingSystemVersion,
  /// which also throws UnsupportedError on web. Web has no OS version
  /// concept in the same sense (it's the browser/OS the page runs in,
  /// not directly queryable via dart:io) — returns 'web' as a clear,
  /// non-crashing placeholder for analytics/header payloads.
  static String get osVersion {
    if (isWeb) return 'web';
    return Platform.operatingSystemVersion;
  }

  /// Web-safe replacement for dart:io's Platform.localeName, which also
  /// throws on web. WidgetsBinding.platformDispatcher.locale works
  /// identically on every platform Flutter targets, including web.
  static String get localeName =>
      WidgetsBinding.instance.platformDispatcher.locale.toLanguageTag();
}

// FIX IMAGE-COMPRESS: Device tier detection for adaptive image compression.
// Tier is determined once per session (expensive to compute) and cached.
// Low-end devices (≤3GB RAM or ≤4 CPU cores) get aggressive compression:
//   max 960px / quality 65 / WebP → saves ~60-70% vs original
// Mid-end: max 1280px / quality 75 / WebP
// High-end: max 1920px / quality 85 / JPEG (WebP overhead not worth it)
enum DeviceTier { low, mid, high }

class DeviceTierDetector {
  static DeviceTier? _cached;

  static DeviceTier get current => _cached ??= _detect();

  static DeviceTier _detect() {
    // Web and desktop always treated as high-end (no compression bottleneck,
    // files go to server which handles its own resizing)
    if (kIsWeb || AppPlatform.isDesktop) return DeviceTier.high;

    try {
      // dart:io SysInfo is available on mobile platforms
      final ram = SysInfo.getTotalPhysicalMemory(); // bytes, -1 if unknown
      final cores = SysInfo.cores.length;

      if (ram == -1) {
        // Can't detect — default to mid (safe middle ground)
        return DeviceTier.mid;
      }

      final ramGb = ram / (1024 * 1024 * 1024);

      if (ramGb <= 2.5 || cores <= 4) return DeviceTier.low;
      if (ramGb <= 5.0 || cores <= 6) return DeviceTier.mid;
      return DeviceTier.high;
    } catch (e) {
      // Non-fatal: device info unavailable — default to mid tier
      if (kDebugMode) print('[DeviceTier] detect failed: $e');
      return DeviceTier.mid;
    }
  }

  // Expose for analytics (device tier logged alongside image upload event)
  static String get label => current.name; // 'low' | 'mid' | 'high'
}

// FIX #1: Canonical app version — single source of truth across all files
// askroa_app_1.dart এর 3.5.0 এর সাথে match করানো হয়েছে
const String appName = 'Askroa AI';
const String appVersion = '3.5.0+2'; // bumped: schema v7 + DeviceTierDetector

// ── PII-safe ID helpers (GDPR) ──────────────────────────────────────────────
// These are used throughout core_2 and ui_settings to hash user IDs before
// sending them to Firebase Analytics / Sentry so no raw PII is transmitted.
String hashUserId(String id) {
  if (id.isEmpty) return 'anon';
  return sha256.convert(utf8.encode(id)).toString().substring(0, 16);
}

String sha256TokenPrefix(String token) {
  if (token.isEmpty) return '';
  return sha256.convert(utf8.encode(token)).toString().substring(0, 8);
}
const String apiVersion = 'v21';
const String privacyPolicyUrl = 'https://askroa-ai.com/privacy';
const String aiReportPolicyNotice =
    'AI responses can be reported for review. '
    'See our Privacy Policy for details on how reports are handled.';
const String termsUrl = 'https://askroa-ai.com/terms';
const String contentPolicyUrl = 'https://askroa-ai.com/content-policy';
const String dataSafetyUrl = 'https://askroa-ai.com/data-safety';

const String newAppIconUrl = 'assets/icons/new_app_icon.png';

// FIX #2: ProductionLogger — পুরো implementation যোগ করা হয়েছে
// আগে truncated ছিল, এখন সব level properly handle করা হচ্ছে
class ProductionLogger {
  final bool isProduction;
  late final Logger _logger;

  // FIX: static reference for contexts without DI (e.g. DB migration callback)
  static ProductionLogger? _instance;

  // FIX: empty catch ছিল না, কিন্তু silent fail ছিল — এখন explicit level filter
  ProductionLogger({this.isProduction = true}) {
    _logger = Logger(
      printer: PrettyPrinter(
        methodCount: isProduction ? 0 : 2,
        errorMethodCount: 8,
        lineLength: 120,
        colors: !isProduction,
        printEmojis: !isProduction,
        dateTimeFormat: DateTimeFormat.onlyTimeAndSinceStart,
      ),
      // FIX: Production এ debug logs suppress করা হচ্ছে
      level: isProduction ? Level.warning : Level.debug,
    );
    _instance ??= this; // first instance becomes the global fallback
  }

  void d(String message, {Object? error, StackTrace? stackTrace}) {
    if (!isProduction) _logger.d(message, error: error, stackTrace: stackTrace);
  }

  void i(String message, {Object? error, StackTrace? stackTrace}) {
    _logger.i(message, error: error, stackTrace: stackTrace);
  }

  void w(String message, {Object? error, StackTrace? stackTrace}) {
    _logger.w(message, error: error, stackTrace: stackTrace);
    // FIX: Production warning গুলো Sentry তে পাঠানো হচ্ছে
    if (isProduction && error != null) {
      _reportToSentry(message, error, stackTrace, SentryLevel.warning);
    }
  }

  void e(String message, {Object? error, StackTrace? stackTrace}) {
    _logger.e(message, error: error, stackTrace: stackTrace);
    // FIX: সব error Sentry তে যাবে production এ
    if (isProduction) {
      _reportToSentry(message, error, stackTrace, SentryLevel.error);
    }
  }

  // FIX #PII: userId sha256 hash — raw userId কখনো log এ যাবে না (GDPR)
  static String _hashId(String? id) {
    if (id == null || id.isEmpty) return 'anon';
    return sha256.convert(utf8.encode(id)).toString().substring(0, 8);
  }

  void logApiCall(String endpoint, int statusCode, int durationMs, {String? userId}) {
    final safeId = _hashId(userId);
    if (isProduction) {
      if (statusCode >= 400) {
        w('[API] $endpoint → $statusCode (${durationMs}ms) uid:$safeId');
      }
    } else {
      d('[API] $endpoint → $statusCode (${durationMs}ms) uid:$safeId');
    }
  }

  Future<void> initialize() async {
    // FIX: was no-op placeholder. Now initializes Sentry SDK so that
    // _reportToSentry calls actually reach the dashboard.
    // SENTRY_DSN must be provided via --dart-define=SENTRY_DSN=https://...
    const sentryDsn = String.fromEnvironment('SENTRY_DSN', defaultValue: '');
    if (sentryDsn.isEmpty) {
      // Debug builds or CI: Sentry intentionally disabled.
      i('[Logger] Sentry DSN not configured — error reporting disabled');
      return;
    }
    try {
      await SentryFlutter.init(
        (options) {
          options.dsn = sentryDsn;
          options.environment = isProduction ? 'production' : 'development';
          options.tracesSampleRate = isProduction ? 0.1 : 1.0;
          options.attachStacktrace = true;
          // Do NOT send PII — GDPR compliance
          options.sendDefaultPii = false;
          options.maxBreadcrumbs = 50;
        },
      );
      i('[Logger] Sentry initialized (env: ${isProduction ? "production" : "development"})');
    } catch (e, stack) {
      // Sentry init failing must never crash the app.
      _logger.e('[Logger] Sentry initialization failed', error: e, stackTrace: stack);
    }
  }

  // FIX-SENTRY: Error event sampling — হাজার হাজার ইউজারে একই bug থেকে
  // প্রতি সেকেন্ডে হাজার হাজার event Sentry তে গেলে monthly quota শেষ হয়।
  // Solution:
  //   - warning: 10% sampling (random) — বেশি frequent, কম critical
  //   - error: 100% — critical, সব যাবে
  //   - warning dedup: একই message 60 সেকেন্ডে একবারই যাবে
  final Map<String, DateTime> _warningSentryDedup = {};
  static const Duration _warningDedupWindow = Duration(seconds: 60);
  static const double _warningSampleRate = 0.1; // 10%

  void _reportToSentry(String message, Object? error, StackTrace? stack, SentryLevel level) {
    // Warning এর জন্য sampling + dedup
    if (level == SentryLevel.warning) {
      // Dedup: একই message 60s এর মধ্যে আবার আসলে skip
      final last = _warningSentryDedup[message];
      if (last != null && DateTime.now().difference(last) < _warningDedupWindow) return;
      // 10% random sampling
      if ((DateTime.now().millisecondsSinceEpoch % 10) != 0) {
        _warningSentryDedup[message] = DateTime.now();
        return;
      }
      _warningSentryDedup[message] = DateTime.now();
      // Dedup map বড় হলে purge (memory leak prevention)
      if (_warningSentryDedup.length > 200) {
        final cutoff = DateTime.now().subtract(_warningDedupWindow * 2);
        _warningSentryDedup.removeWhere((_, t) => t.isBefore(cutoff));
      }
    }
    // FIX: fire-and-forget — logger নিজে throw করবে না
    unawaited(
      Sentry.captureException(
        error ?? message,
        stackTrace: stack,
        hint: Hint.withMap({'message': message}),
      ).catchError((_) {
        // Sentry নিজে fail করলে silently ignore — infinite loop এড়াতে
      }),
    );
  }
}

// FIX #3: PerformanceOptimizer — was referenced but implementation missing
class PerformanceOptimizer {
  final ProductionLogger _logger;
  bool _isInitialized = false;

  PerformanceOptimizer({required ProductionLogger logger}) : _logger = logger;

  Future<void> initialize() async {
    if (_isInitialized) return;
    _isInitialized = true;
    _logger.i('[Perf] PerformanceOptimizer initialized');
  }

  Future<T?> measureOperation<T>(String name, Future<T?> Function() operation) async {
    final sw = Stopwatch()..start();
    try {
      final result = await operation();
      sw.stop();
      _logger.d('[Perf] $name completed in ${sw.elapsedMilliseconds}ms');
      return result;
    } catch (e, stack) {
      sw.stop();
      // FIX: empty catch ছিল, এখন proper logging
      _logger.e('[Perf] $name failed after ${sw.elapsedMilliseconds}ms', error: e, stackTrace: stack);
      rethrow;
    }
  }

  bool get isInitialized => _isInitialized;
}

// FIX #4: BuildOptimizer — was referenced but missing
class BuildOptimizer {
  final ProductionLogger _logger;
  bool _isInitialized = false;

  BuildOptimizer({required ProductionLogger logger}) : _logger = logger;

  Future<void> initialize() async {
    if (_isInitialized) return;
    _isInitialized = true;
    _logger.i('[Build] BuildOptimizer initialized');
  }

  bool get isInitialized => _isInitialized;
}

// FIX #5: BundleOptimizer — was referenced but missing
class BundleOptimizer {
  final ProductionLogger _logger;
  bool _isInitialized = false;

  BundleOptimizer({required ProductionLogger logger}) : _logger = logger;

  Future<void> initialize() async {
    if (_isInitialized) return;
    _isInitialized = true;
    _logger.i('[Bundle] BundleOptimizer initialized');
  }

  bool get isInitialized => _isInitialized;
}

// FIX #6: Lock class — was used in LazyLoader but not defined
class Lock {
  final Mutex _mutex = Mutex();
  Future<T> synchronized<T>(Future<T> Function() fn) => _mutex.protect(fn);
}

// FIX #1-part-two (memory-pressure-mitigation): registry that lets any
// cache-owning service (image cache, TTS temp files, DB connection pools,
// media/3D-model caches, etc.) register a callback to be invoked when
// GlobalCrashRecovery detects sustained high memory pressure. Previously
// _checkSystemHealth() below could only log a warning and reset its own
// counter — it had no way to actually relieve memory pressure, since Dart
// has no manual GC trigger and this file does not own any of the caches
// that matter (those live in askroa_app_1.dart / askroa_app_2.dart, e.g.
// PaintingBinding.instance.imageCache). This registry is the connection
// point: app-layer services call MemoryTrimRegistry.register(...) once at
// startup (e.g. alongside AdaptivePerformanceManager.initialize()), and
// GlobalCrashRecovery invokes every registered callback when pressure is
// sustained, instead of only resetting its counter and hoping the pressure
// resolves on its own.
class MemoryTrimRegistry {
  MemoryTrimRegistry._();
  static final List<void Function()> _callbacks = [];

  /// Register a callback to run when sustained memory pressure is detected.
  /// Callbacks should be cheap, synchronous, and defensive (wrap their own
  /// try/catch) — they run back-to-back inside GlobalCrashRecovery's own
  /// try/catch, but one throwing should not prevent the others from running.
  static void register(void Function() onTrim) {
    _callbacks.add(onTrim);
  }

  static void unregister(void Function() onTrim) {
    _callbacks.remove(onTrim);
  }

  /// Invoked by GlobalCrashRecovery._checkSystemHealth() when pressure is
  /// sustained. Not intended to be called directly by app code.
  static void trimAll(ProductionLogger logger) {
    for (final cb in List<void Function()>.from(_callbacks)) {
      try {
        cb();
      } catch (e, stack) {
        logger.w('[MemoryTrimRegistry] a trim callback threw', error: e, stackTrace: stack);
      }
    }
  }
}

// FIX #7: GlobalCrashRecovery — was referenced in providers but missing
class GlobalCrashRecovery {
  final ProductionLogger _logger;
  bool _isInitialized = false;
  Timer? _watchdogTimer;
  Timer? _secondaryWatchdogTimer;
  static const Duration _watchdogInterval = Duration(minutes: 1);
  bool _isDisposed = false;

  GlobalCrashRecovery({required ProductionLogger logger}) : _logger = logger;

  Future<void> initialize() async {
    if (_isInitialized) return;
    _startWatchdog();
    _isInitialized = true;
    _logger.i('[CrashRecovery] Dual-watchdog initialized (1min recovery target)');
  }

  void _startWatchdog() {
    _watchdogTimer?.cancel();
    _watchdogTimer = Timer.periodic(_watchdogInterval, (_) {
      if (!_isDisposed) _checkSystemHealth();
    });
    // Secondary watchdog — checks the primary
    _secondaryWatchdogTimer?.cancel();
    _secondaryWatchdogTimer = Timer.periodic(
      const Duration(minutes: 2), (_) {
      if (!_isDisposed && _watchdogTimer == null) {
        _logger.w('[CrashRecovery] Primary watchdog dead — restarting');
        _startWatchdog();
      }
    });
  }

  // FIX (GlobalCrashRecovery-noop): _checkSystemHealth() previously did
  // nothing but log a fixed "OK" string every minute — it never actually
  // inspected the app's runtime state, so a real crash-precursor condition
  // (heap exhaustion, VM stalling) would sail past the watchdog silently.
  //
  // Real signal used here: ProcessInfo.currentRss (Resident Set Size — how
  // much physical RAM this app process is actually holding). This is the
  // one crash-precursor signal available in pure Dart without a plugin:
  // Android/iOS both kill apps that grow RSS past a device-dependent
  // ceiling, and that growth is almost always gradual (leaked
  // StreamSubscriptions, un-disposed controllers, retained Isolate data)
  // rather than instant — so sampling it once a minute is enough lead time
  // to log a warning before the OS kills the process outright.
  //
  // maxRss (peak-ever RSS) is tracked alongside current RSS: if current is
  // within 5% of the historical peak AND that peak exceeds the hard
  // threshold, we treat it as sustained pressure rather than a one-off
  // spike (e.g. decoding one large image), which would self-resolve and
  // shouldn't trigger a restart.
  int _consecutiveHighMemoryChecks = 0;
  static const int _highMemoryThresholdBytes = 500 * 1024 * 1024; // 500MB
  static const int _consecutiveChecksBeforeRestart = 3; // 3 minutes sustained

  void _checkSystemHealth() {
    try {
      final currentRss = ProcessInfo.currentRss;
      final maxRss = ProcessInfo.maxRss;

      if (currentRss >= _highMemoryThresholdBytes &&
          maxRss > 0 &&
          currentRss >= (maxRss * 0.95)) {
        _consecutiveHighMemoryChecks++;
        _logger.w(
          '[CrashRecovery] Sustained high memory: '
          '${(currentRss / (1024 * 1024)).toStringAsFixed(1)}MB '
          '(check $_consecutiveHighMemoryChecks/$_consecutiveChecksBeforeRestart)',
        );
        if (_consecutiveHighMemoryChecks >= _consecutiveChecksBeforeRestart) {
          _logger.e(
            '[CrashRecovery] Memory pressure sustained for '
            '$_consecutiveChecksBeforeRestart consecutive checks — '
            'invoking ${MemoryTrimRegistry._callbacks.length} registered '
            'trim callback(s) and resetting counter to avoid repeat-firing',
          );
          // FIX #1-part-two: this now actually relieves memory pressure via
          // MemoryTrimRegistry instead of only logging and resetting the
          // counter. Dart still has no manual GC trigger from application
          // code, but app-layer services that own real caches (image cache,
          // TTS temp files, etc.) can register a callback here — see
          // MemoryTrimRegistry above this class — so this hook now has
          // somewhere real to call into.
          MemoryTrimRegistry.trimAll(_logger);
          _consecutiveHighMemoryChecks = 0;
        }
      } else {
        _consecutiveHighMemoryChecks = 0;
        _logger.d(
          '[CrashRecovery] System health check OK '
          '(rss=${(currentRss / (1024 * 1024)).toStringAsFixed(1)}MB)',
        );
      }
    } catch (e, stack) {
      // ProcessInfo is unsupported on web — this must not crash the
      // watchdog timer itself, which would silently kill all future
      // health checks with no log trail.
      _logger.w('[CrashRecovery] Health check failed', error: e, stackTrace: stack);
    }
  }

  bool get isInitialized => _isInitialized;

  void dispose() {
    _isDisposed = true;
    _watchdogTimer?.cancel();
    _watchdogTimer = null;
    _secondaryWatchdogTimer?.cancel();
    _secondaryWatchdogTimer = null;
  }
}

// FIX #8: CreditPack — was referenced in UI but missing from core
class CreditPack {
  final String id, productId, name;
  final int credits;
  final double priceUsd;

  const CreditPack({
    required this.id,
    required this.productId,
    required this.name,
    required this.credits,
    required this.priceUsd,
  });

  // FIX: Credit costs for media generation
  static const int imageCreditCost = 5;
  static const int videoCreditCost = 15;

  static const List<CreditPack> packs = [
    CreditPack(id: 'credits_50',  productId: 'com.askroa.credits_50',  name: '50 Credits',  credits: 50,  priceUsd: 3.10),
    CreditPack(id: 'credits_120', productId: 'com.askroa.credits_120', name: '120 Credits', credits: 120, priceUsd: 6.10),
    CreditPack(id: 'credits_300', productId: 'com.askroa.credits_300', name: '300 Credits', credits: 300, priceUsd: 13.99),
    CreditPack(id: 'credits_700', productId: 'com.askroa.credits_700', name: '700 Credits', credits: 700, priceUsd: 29.99),
  ];
}

// FIX #9: CurrencyLocalizationService — was referenced in UI but missing
class CurrencyLocalizationService {
  static String _countryCode = 'IN';
  static final Map<String, _CurrencyInfo> _currencies = {
    'IN': const _CurrencyInfo('₹', 83.0),
    'US': const _CurrencyInfo('\$', 1.0),
    'GB': const _CurrencyInfo('£', 0.79),
    'EU': const _CurrencyInfo('€', 0.92),
    'JP': const _CurrencyInfo('¥', 149.0),
    'AU': const _CurrencyInfo('A\$', 1.53),
    'CA': const _CurrencyInfo('C\$', 1.36),
    'SG': const _CurrencyInfo('S\$', 1.34),
    'BD': const _CurrencyInfo('৳', 110.0),
    'PK': const _CurrencyInfo('₨', 278.0),
  };

  static void setCountry(String countryCode) {
    _countryCode = countryCode.toUpperCase();
  }

  static String localizePrice(double usdPrice, {String? periodLabel}) {
    final info = _currencies[_countryCode] ?? _currencies['US']!;
    final localPrice = usdPrice * info.rate;
    final formatted = localPrice >= 1000
        ? '${info.symbol}${localPrice.toStringAsFixed(0)}'
        : '${info.symbol}${localPrice.toStringAsFixed(2)}';
    return periodLabel != null ? '$formatted/$periodLabel' : formatted;
  }
}

class _CurrencyInfo {
  final String symbol;
  final double rate;
  const _CurrencyInfo(this.symbol, this.rate);
}

// FIX #10: RateLimitStatus — was referenced in providers but missing
class RateLimitStatus {
  final _RateLimitBucket messages;
  final _RateLimitBucket images;
  final _RateLimitBucket videos;
  final bool isRateLimited;
  final DateTime? resetAt;
  // FEATURE (5-hour rolling token-budget window): null for any plan not
  // subject to the window (currently every paid plan) — the backend
  // deliberately omits the 'rolling_window' JSON key entirely for those
  // users rather than sending a zeroed-out placeholder, so null here
  // means "this plan doesn't have this kind of limit," not "data
  // unavailable." UI code should treat null as "don't show the 5-hour
  // meter at all," not as a loading/error state.
  final RollingWindowStatus? rollingWindow;

  const RateLimitStatus({
    required this.messages,
    required this.images,
    required this.videos,
    this.isRateLimited = false,
    this.resetAt,
    this.rollingWindow,
  });

  bool get canChat  => !isRateLimited && messages.remaining > 0 && (rollingWindow?.isThrottled != true);
  bool get isLimited => isRateLimited;  // FIX #UI-6: alias for UI compatibility

  factory RateLimitStatus.fromJson(Map<String, dynamic> j) => RateLimitStatus(
    messages: _RateLimitBucket.fromJson(j['messages'] as Map<String, dynamic>? ?? {}),
    images:   _RateLimitBucket.fromJson(j['images']   as Map<String, dynamic>? ?? {}),
    videos:   _RateLimitBucket.fromJson(j['videos']   as Map<String, dynamic>? ?? {}),
    isRateLimited: j['is_rate_limited'] as bool? ?? false,
    resetAt: j['reset_at'] != null ? DateTime.tryParse(j['reset_at'] as String) : null,
    rollingWindow: j['rolling_window'] != null
        ? RollingWindowStatus.fromJson(j['rolling_window'] as Map<String, dynamic>)
        : null,
  );
}

// FEATURE (5-hour rolling token-budget window): mirrors exactly what
// GET /api/rate-limit/status returns under the 'rolling_window' key —
// see main.py's rate_limit_status_endpoint, which itself reuses the
// same get_rolling_5h_token_usage() helper that actually gates messages,
// so this displayed number can never drift from the enforced number.
class RollingWindowStatus {
  final int windowHours;
  final int tokenBudget;
  final int tokensUsed;
  final int tokensRemaining;
  final bool isThrottled;

  const RollingWindowStatus({
    required this.windowHours,
    required this.tokenBudget,
    required this.tokensUsed,
    required this.tokensRemaining,
    required this.isThrottled,
  });

  // FIX-FAIL-OPEN-1: isThrottled previously defaulted to `false` when the
  // server response was missing/malformed the 'is_throttled' field — i.e.
  // "assume the user is allowed to chat" whenever we could not actually
  // confirm their rate-limit state. That is a fail-OPEN default: any
  // transient server bug, truncated JSON, or backend deploy hiccup that
  // dropped this one field would silently let free users chat past their
  // 5-hour rolling token budget, with the real enforcement then depending
  // entirely on server-side rejection (a confusing "was allowed, then got
  // a 429" UX, not a hole in enforcement — but still not the intended
  // client-side gate). Defaulting to `true` (fail-CLOSED) means an
  // ambiguous/incomplete server response is treated as "can't confirm
  // this user is allowed to chat right now" rather than "assume yes".
  factory RollingWindowStatus.fromJson(Map<String, dynamic> j) => RollingWindowStatus(
    windowHours:     (j['window_hours']     as num?)?.toInt() ?? 5,
    tokenBudget:     (j['token_budget']     as num?)?.toInt() ?? 0,
    tokensUsed:      (j['tokens_used']      as num?)?.toInt() ?? 0,
    tokensRemaining: (j['tokens_remaining'] as num?)?.toInt() ?? 0,
    isThrottled:     j['is_throttled'] as bool? ?? true,
  );

  /// Rough "messages remaining" estimate for display — NOT an exact
  /// count, since actual messages-left depends on how long each future
  /// message is. Uses this codebase's own derived average (~667
  /// tokens/message, see main.py's ROLLING_WINDOW_TOKEN_BUDGET comment)
  /// purely as a ballpark for a UI hint like "~12 messages left" — never
  /// use this number for enforcement, only display.
  int get roughMessagesRemaining => (tokensRemaining / 667).floor();
}

class _RateLimitBucket {
  final int limit, used, remaining;
  const _RateLimitBucket({required this.limit, required this.used, required this.remaining});
  factory _RateLimitBucket.fromJson(Map<String, dynamic> j) => _RateLimitBucket(
    limit:     (j['limit']     as num?)?.toInt() ?? 0,
    used:      (j['used']      as num?)?.toInt() ?? 0,
    remaining: (j['remaining'] as num?)?.toInt() ?? 999,
  );
}

// FIX #11: User model — was referenced everywhere but missing from core
// FIX #BAN-1: isBanned, banReason, banExpiresAt যোগ করা হয়েছে।
// banExpiresAt == null মানে permanent ban; non-null মানে temporary ban।
// isBanned getter: permanent হলে সর্বদা true, temporary হলে expiry check করে।
@immutable
class User {
  final String id, name, email, plan;
  final String? phone, profileImage;
  final DateTime createdAt;
  final DateTime? subscriptionExpiry;
  final int dailyRequests, maxRequests;
  final Map<String, dynamic> preferences;
  final bool isVoiceTrained;

  // BAN FIELDS — server থেকে আসে, frontend শুধু পড়ে
  final bool _isBannedRaw;          // server এর is_banned flag
  final String? banReason;          // human-readable reason (admin/audit use)
  final DateTime? banExpiresAt;     // null = permanent; non-null = temporary

  // DATA-CONTROLS: matches the "data controls" screen
  final bool allowTraining;             // "improve the model for everyone"
  final bool locationAccessEnabled;     // "location Access"
  // DELETE-ACCOUNT: UI uses this to decide password vs email confirm flow
  final bool hasPassword;               // true = email/password login; false = OAuth-only

  const User({
    required this.id,
    required this.name,
    required this.email,
    required this.plan,
    this.phone,
    this.profileImage,
    required this.createdAt,
    this.subscriptionExpiry,
    this.dailyRequests = 0,
    this.maxRequests = 5,
    this.preferences = const {},
    this.isVoiceTrained = false,
    bool isBanned = false,
    this.banReason,
    this.banExpiresAt,
    this.allowTraining = false,
    this.locationAccessEnabled = false,
    this.hasPassword = true,  // default true — assume email login unless told otherwise
  }) : _isBannedRaw = isBanned;

  bool get isPremium => plan != 'free';

  /// True if user is banned right now.
  /// Temporary ban: only true if banExpiresAt is in the future.
  /// Permanent ban: banExpiresAt is null and _isBannedRaw is true.
  bool get isBanned {
    if (!_isBannedRaw) return false;
    if (banExpiresAt == null) return true; // permanent
    return DateTime.now().isBefore(banExpiresAt!);  // temporary: check expiry
  }

  /// True if this is a temporary (time-limited) ban that is currently active.
  bool get isTemporarilyBanned => _isBannedRaw && banExpiresAt != null && isBanned;

  /// True if permanently banned.
  bool get isPermanentlyBanned => _isBannedRaw && banExpiresAt == null;

  factory User.fromJson(Map<String, dynamic> j) => User(
    id:                 j['id']              as String? ?? '',
    name:               j['name']            as String? ?? '',
    email:              j['email']           as String? ?? '',
    plan:               j['plan']            as String? ?? 'free',
    phone:              j['phone']           as String?,
    profileImage:       j['profile_image']   as String?,
    createdAt:          DateTime.tryParse(j['created_at'] as String? ?? '') ?? DateTime.now(),
    subscriptionExpiry: j['subscription_expiry'] != null
        ? DateTime.tryParse(j['subscription_expiry'] as String)
        : null,
    dailyRequests:  (j['daily_requests']  as num?)?.toInt() ?? 0,
    maxRequests:    (j['max_requests']    as num?)?.toInt() ?? 5,
    preferences:    j['preferences']     as Map<String, dynamic>? ?? {},
    isVoiceTrained: j['is_voice_trained'] as bool? ?? false,
    isBanned:       j['is_banned']       as bool? ?? false,
    banReason:      j['ban_reason']      as String?,
    banExpiresAt:   j['ban_expires_at'] != null
        ? DateTime.tryParse(j['ban_expires_at'] as String)
        : null,
    allowTraining:          j['allow_training']          as bool? ?? false,
    locationAccessEnabled:  j['location_access_enabled'] as bool? ?? false,
    hasPassword:            j['has_password']            as bool? ?? true,
  );

  Map<String, dynamic> toJson() => {
    'id': id, 'name': name, 'email': email, 'plan': plan,
    'phone': phone, 'profile_image': profileImage,
    'created_at': createdAt.toIso8601String(),
    'subscription_expiry': subscriptionExpiry?.toIso8601String(),
    'daily_requests': dailyRequests, 'max_requests': maxRequests,
    'preferences': preferences, 'is_voice_trained': isVoiceTrained,
    'is_banned': _isBannedRaw, 'ban_reason': banReason,
    'ban_expires_at': banExpiresAt?.toIso8601String(),
    'allow_training': allowTraining,
    'location_access_enabled': locationAccessEnabled,
    'has_password': hasPassword,
  };

  User copyWith({
    String? id, String? name, String? email, String? plan,
    String? phone, String? profileImage, DateTime? createdAt,
    DateTime? subscriptionExpiry, int? dailyRequests, int? maxRequests,
    Map<String, dynamic>? preferences, bool? isVoiceTrained,
    bool? isBanned, String? banReason, DateTime? banExpiresAt,
    bool? allowTraining, bool? locationAccessEnabled, bool? hasPassword,
  }) => User(
    id:                 id                 ?? this.id,
    name:               name               ?? this.name,
    email:              email              ?? this.email,
    plan:               plan               ?? this.plan,
    phone:              phone              ?? this.phone,
    profileImage:       profileImage       ?? this.profileImage,
    createdAt:          createdAt          ?? this.createdAt,
    subscriptionExpiry: subscriptionExpiry ?? this.subscriptionExpiry,
    dailyRequests:      dailyRequests      ?? this.dailyRequests,
    maxRequests:        maxRequests        ?? this.maxRequests,
    preferences:        preferences        ?? this.preferences,
    isVoiceTrained:     isVoiceTrained     ?? this.isVoiceTrained,
    isBanned:           isBanned           ?? this._isBannedRaw,
    banReason:          banReason          ?? this.banReason,
    banExpiresAt:       banExpiresAt       ?? this.banExpiresAt,
    allowTraining:          allowTraining          ?? this.allowTraining,
    locationAccessEnabled:  locationAccessEnabled  ?? this.locationAccessEnabled,
    hasPassword:            hasPassword            ?? this.hasPassword,
  );
}

// FIX #12: ChatMessage — was used in app layer but missing
@immutable
/// FIX #MEDIA-GEN: media generation type — driven by which AI model was
/// invoked (image/video/3D). Stored inside ChatMessage.metadata['mediaGen']
/// so no new Drift column / schema migration is required — LocalChatMessages
/// already persists metadataJson.
enum MediaGenType { image, video, model3d }

/// FIX #MEDIA-GEN: generation lifecycle — mirrors states already used by
/// ThreeDModelNotifier polling (pending/complete/failed) so backend status
/// strings map directly without translation.
enum MediaGenStatus { pending, complete, failed }

/// FIX #MEDIA-GEN: typed wrapper over the raw metadata map. Parsing is
/// defensive — a malformed or partial map degrades to null fields rather
/// than throwing, so one corrupt message can never crash the chat list.
@immutable
class MediaGenState {
  final MediaGenType type;
  final MediaGenStatus status;
  final String? mediaUrl;
  final String? thumbnailUrl;
  final String? prompt;
  final String? error;
  final int? progress; // 0-100, used by 3D polling; null for image/video

  const MediaGenState({
    required this.type,
    required this.status,
    this.mediaUrl,
    this.thumbnailUrl,
    this.prompt,
    this.error,
    this.progress,
  });

  bool get isGenerating => status == MediaGenStatus.pending;
  bool get isComplete   => status == MediaGenStatus.complete && mediaUrl != null;
  bool get isFailed     => status == MediaGenStatus.failed;

  Map<String, dynamic> toJson() => {
    'type':         type.name,
    'status':       status.name,
    'mediaUrl':     mediaUrl,
    'thumbnailUrl': thumbnailUrl,
    'prompt':       prompt,
    'error':        error,
    'progress':     progress,
  };

  /// Returns null (never throws) if the map is missing or malformed.
  static MediaGenState? tryParse(Map<String, dynamic>? metadata) {
    if (metadata == null) return null;
    final raw = metadata['mediaGen'];
    if (raw is! Map) return null;
    final typeStr = raw['type'] as String?;
    final statusStr = raw['status'] as String?;
    if (typeStr == null || statusStr == null) return null;
    MediaGenType? type;
    for (final t in MediaGenType.values) { if (t.name == typeStr) { type = t; break; } }
    MediaGenStatus? status;
    for (final s in MediaGenStatus.values) { if (s.name == statusStr) { status = s; break; } }
    if (type == null || status == null) return null;
    return MediaGenState(
      type: type,
      status: status,
      mediaUrl: raw['mediaUrl'] as String?,
      thumbnailUrl: raw['thumbnailUrl'] as String?,
      prompt: raw['prompt'] as String?,
      error: raw['error'] as String?,
      progress: raw['progress'] as int?,
    );
  }

  MediaGenState copyWith({
    MediaGenType? type, MediaGenStatus? status, String? mediaUrl,
    String? thumbnailUrl, String? prompt, String? error, int? progress,
  }) => MediaGenState(
    type:         type         ?? this.type,
    status:       status       ?? this.status,
    mediaUrl:     mediaUrl     ?? this.mediaUrl,
    thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
    prompt:       prompt       ?? this.prompt,
    error:        error        ?? this.error,
    progress:     progress     ?? this.progress,
  );
}

@immutable
class ChatMessage {
  final String id, text, sender;
  final DateTime? timestamp;
  final bool isLiked, isDisliked, isReported, isStreaming;
  final bool isError;                            // FIX #UI-7: error messages
  final String? streamingText, parentMessageId, modelUsed;
  final String? feedbackText, reportText;
  final String? thinkingContent;                 // FIX #UI-4: Brain/thinking
  final String? imageBase64;                     // FIX #UI: image messages
  final List<String>? attachments;
  final List<Map<String, String>>? sources;      // FIX #UI-3: source links
  final Map<String, dynamic>? metadata;

  // content alias for UI compatibility
  String get content => streamingText?.isNotEmpty == true ? streamingText! : text;
  String get role    => sender == 'user' ? 'user' : 'assistant';

  // FIX #MEDIA-GEN: typed accessor over metadata — parsed on access, not
  // cached, since ChatMessage is immutable (metadata only changes via
  // copyWith, which produces a fresh instance anyway).
  MediaGenState? get mediaGen => MediaGenState.tryParse(metadata);

  const ChatMessage({
    required this.id,
    required this.text,
    required this.sender,
    required this.timestamp,
    this.isLiked = false,
    this.isDisliked = false,
    this.isReported = false,
    this.isStreaming = false,
    this.isError = false,
    this.streamingText,
    this.parentMessageId,
    this.modelUsed,
    this.thinkingContent,
    this.imageBase64,
    this.feedbackText,
    this.reportText,
    this.attachments,
    this.sources,
    this.metadata,
  });

  ChatMessage copyWith({
    String? id, String? text, String? sender, DateTime? timestamp,
    bool? isLiked, bool? isDisliked, bool? isReported, bool? isStreaming, bool? isError,
    String? streamingText, String? parentMessageId, String? modelUsed,
    String? thinkingContent, String? imageBase64,
    String? feedbackText, String? reportText,
    List<String>? attachments,
    List<Map<String, String>>? sources,
    Map<String, dynamic>? metadata,
  }) => ChatMessage(
    id:              id              ?? this.id,
    text:            text            ?? this.text,
    sender:          sender          ?? this.sender,
    timestamp:       timestamp       ?? this.timestamp,
    isLiked:         isLiked         ?? this.isLiked,
    isDisliked:      isDisliked      ?? this.isDisliked,
    isReported:      isReported      ?? this.isReported,
    isStreaming:     isStreaming      ?? this.isStreaming,
    isError:         isError         ?? this.isError,
    streamingText:   streamingText   ?? this.streamingText,
    parentMessageId: parentMessageId ?? this.parentMessageId,
    modelUsed:       modelUsed       ?? this.modelUsed,
    thinkingContent: thinkingContent ?? this.thinkingContent,
    imageBase64:     imageBase64     ?? this.imageBase64,
    feedbackText:    feedbackText    ?? this.feedbackText,
    reportText:      reportText      ?? this.reportText,
    attachments:     attachments     ?? this.attachments,
    sources:         sources         ?? this.sources,
    metadata:        metadata        ?? this.metadata,
  );
}

// FIX #13: ChatSession — was used in app layer but missing
@immutable
class ChatSession {
  final String id, title;
  final List<ChatMessage> messages;
  final DateTime createdAt, updatedAt;
  final bool isPinned, titleLocked;
  final String? category;

  const ChatSession({
    required this.id,
    required this.title,
    required this.messages,
    required this.createdAt,
    required this.updatedAt,
    this.isPinned = false,
    this.titleLocked = false,
    this.category,
  });

  ChatSession copyWith({
    String? id, String? title, List<ChatMessage>? messages,
    DateTime? createdAt, DateTime? updatedAt,
    bool? isPinned, bool? titleLocked, String? category,
  }) => ChatSession(
    id:          id          ?? this.id,
    title:       title       ?? this.title,
    messages:    messages    ?? this.messages,
    createdAt:   createdAt   ?? this.createdAt,
    updatedAt:   updatedAt   ?? this.updatedAt,
    isPinned:    isPinned    ?? this.isPinned,
    titleLocked: titleLocked ?? this.titleLocked,
    category:    category    ?? this.category,
  );
}

class AppPolicies {
  static const String videoGenerationTerms = """
Terms & Conditions — Video Generation

Users can generate up to 10 videos per day under the subscription plan.
Each video generation is limited to a duration of 5–9 seconds.
The daily limit is subject to fair usage policy to prevent abuse.
Excessive or automated usage may result in temporary throttling or restriction.
The platform reserves the right to apply a monthly cap on total video generations.
Video generation speed and quality may vary depending on server load.
High-definition or cinematic quality videos may require additional credits in the future.
Free and lower-tier plans may include watermarks or reduced quality output.
The system may introduce a queue mechanism during peak usage times.
Misuse, including bot usage or attempts to bypass limits, may lead to account suspension.
""";

  static const String aiUsagePolicy = """
AI Usage & Platform Policy

1. AI-Generated Content
This application provides responses generated by artificial intelligence. AI-generated outputs may be incomplete, outdated, or incorrect. Users should independently verify any critical information before relying on it.

2. Acceptable Use
Users agree not to use the platform for:
- Generating illegal, harmful, or abusive content
- Creating or distributing misinformation or deceptive material
- Attempting to exploit, reverse-engineer, or disrupt the system
- Automated or bot-based excessive usage beyond intended limits
Violation may result in temporary or permanent suspension of access.

3. Fair Usage & Resource Allocation
- Usage limits may be dynamically enforced based on system load
- High-frequency or resource-intensive requests may be delayed, queued, or restricted
- The platform reserves the right to apply adaptive limits to prevent abuse

4. Video & Media Generation Policy
- Video generation is subject to duration, quality, and frequency limits defined by the subscription plan
- During peak usage, requests may be queued or delayed
- Advanced media generation features may require additional credits or higher-tier access in the future

5. Third-Party AI Services
This application may utilize third-party AI providers to process user inputs and generate outputs. By using the service, you acknowledge that:
- Your input data may be securely transmitted to external AI systems
- Output quality and availability depend on third-party infrastructure
- We are not responsible for outages or limitations caused by these services

6. Intellectual Property
- Users retain ownership of their input content
- Generated outputs are provided for personal or commercial use, unless restricted by applicable laws
- The platform is not responsible for how users utilize generated content

7. Service Availability
- The platform is provided on an as-is and as-available basis
- We do not guarantee uninterrupted, error-free, or real-time performance
- Features, limits, and capabilities may change without prior notice

8. Limitation of Liability
We are not liable for:
- Any decisions made based on AI-generated content
- Loss of data, revenue, or business opportunities
- Damages arising from misuse of the platform
Use of the service is at your own risk.

9. Tracking & Permissions
We do not use tracking technologies for advertising without user consent.
Any required permissions (microphone, storage, camera) are requested only for core app functionality.

10. Policy Updates
We may update this policy periodically. Continued use of the platform constitutes acceptance of the updated policy.

By using this application, you acknowledge that you have read, understood, and agreed to this AI Usage & Platform Policy.
""";

  static const String privacyPolicySummary = """
Privacy Policy Summary

We collect only what is necessary to provide the service:
- Account information (name, email) for authentication
- Usage data to enforce subscription limits and improve the service
- Voice/audio data processed in real-time and not stored permanently
- Device information for crash reporting and performance monitoring

We do not sell your personal data to third parties.
Data is encrypted in transit and at rest.
You may request deletion of your data at any time by contacting support.
""";
}

// ignore_for_file: avoid_web_libraries_in_flutter
// NOTE: The `web` getter below uses FirebaseOptions.authDomain which is only
// available in firebase_core_web. On non-web platforms Dart tree-shakes the
// getter away since currentPlatform() never reaches the `return web` branch.
// If your analyzer flags authDomain on mobile, add to analysis_options.yaml:
//   analyzer: errors: undefined_named_parameter: ignore
class DefaultFirebaseOptions {

  static FirebaseOptions get android {
    const apiKey             = String.fromEnvironment('FIREBASE_ANDROID_API_KEY');
    const appId              = String.fromEnvironment('FIREBASE_ANDROID_APP_ID');
    const messagingSenderId  = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
    const projectId          = String.fromEnvironment('FIREBASE_PROJECT_ID');
    const storageBucket      = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');

    if (apiKey.isEmpty || appId.isEmpty || messagingSenderId.isEmpty || projectId.isEmpty) {
      throw Exception(
        '[Askroa] CRITICAL: Firebase Android config missing. '
        'Provide FIREBASE_ANDROID_API_KEY, FIREBASE_ANDROID_APP_ID, '
        'FIREBASE_MESSAGING_SENDER_ID, FIREBASE_PROJECT_ID via --dart-define.',
      );
    }

    return FirebaseOptions(
      apiKey:            apiKey,
      appId:             appId,
      messagingSenderId: messagingSenderId,
      projectId:         projectId,
      storageBucket:     storageBucket.isNotEmpty ? storageBucket : '$projectId.appspot.com',
    );
  }

  static FirebaseOptions get ios {
    const apiKey             = String.fromEnvironment('FIREBASE_IOS_API_KEY');
    const appId              = String.fromEnvironment('FIREBASE_IOS_APP_ID');
    const messagingSenderId  = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
    const projectId          = String.fromEnvironment('FIREBASE_PROJECT_ID');
    const storageBucket      = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');
    const iosClientId        = String.fromEnvironment('FIREBASE_IOS_CLIENT_ID');
    const iosBundleId        = String.fromEnvironment('FIREBASE_IOS_BUNDLE_ID');

    if (apiKey.isEmpty || appId.isEmpty || messagingSenderId.isEmpty ||
        projectId.isEmpty || iosClientId.isEmpty || iosBundleId.isEmpty) {
      throw Exception(
        '[Askroa] CRITICAL: Firebase iOS config missing. '
        'Provide FIREBASE_IOS_API_KEY, FIREBASE_IOS_APP_ID, '
        'FIREBASE_MESSAGING_SENDER_ID, FIREBASE_PROJECT_ID, '
        'FIREBASE_IOS_CLIENT_ID, FIREBASE_IOS_BUNDLE_ID via --dart-define.',
      );
    }

    return FirebaseOptions(
      apiKey:            apiKey,
      appId:             appId,
      messagingSenderId: messagingSenderId,
      projectId:         projectId,
      storageBucket:     storageBucket.isNotEmpty ? storageBucket : '$projectId.appspot.com',
      iosClientId:       iosClientId,
      iosBundleId:       iosBundleId,
    );
  }

  static FirebaseOptions get windows {
    const apiKey             = String.fromEnvironment('FIREBASE_WINDOWS_API_KEY');
    const appId              = String.fromEnvironment('FIREBASE_WINDOWS_APP_ID');
    const messagingSenderId  = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
    const projectId          = String.fromEnvironment('FIREBASE_PROJECT_ID');
    const storageBucket      = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');

    if (apiKey.isEmpty || appId.isEmpty || messagingSenderId.isEmpty || projectId.isEmpty) {
      throw Exception(
        '[Askroa] CRITICAL: Firebase Windows config missing. '
        'Provide FIREBASE_WINDOWS_API_KEY, FIREBASE_WINDOWS_APP_ID, '
        'FIREBASE_MESSAGING_SENDER_ID, FIREBASE_PROJECT_ID via --dart-define.',
      );
    }

    return FirebaseOptions(
      apiKey:            apiKey,
      appId:             appId,
      messagingSenderId: messagingSenderId,
      projectId:         projectId,
      storageBucket:     storageBucket.isNotEmpty ? storageBucket : '$projectId.appspot.com',
    );
  }

  static FirebaseOptions get macos {
    const apiKey             = String.fromEnvironment('FIREBASE_MACOS_API_KEY');
    const appId              = String.fromEnvironment('FIREBASE_MACOS_APP_ID');
    const messagingSenderId  = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
    const projectId          = String.fromEnvironment('FIREBASE_PROJECT_ID');
    const storageBucket      = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');

    if (apiKey.isEmpty || appId.isEmpty || messagingSenderId.isEmpty || projectId.isEmpty) {
      throw Exception(
        '[Askroa] CRITICAL: Firebase macOS config missing. '
        'Provide FIREBASE_MACOS_API_KEY, FIREBASE_MACOS_APP_ID, '
        'FIREBASE_MESSAGING_SENDER_ID, FIREBASE_PROJECT_ID via --dart-define.',
      );
    }

    return FirebaseOptions(
      apiKey:            apiKey,
      appId:             appId,
      messagingSenderId: messagingSenderId,
      projectId:         projectId,
      storageBucket:     storageBucket.isNotEmpty ? storageBucket : '$projectId.appspot.com',
    );
  }

  static FirebaseOptions get linux {
    const apiKey             = String.fromEnvironment('FIREBASE_LINUX_API_KEY');
    const appId              = String.fromEnvironment('FIREBASE_LINUX_APP_ID');
    const messagingSenderId  = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
    const projectId          = String.fromEnvironment('FIREBASE_PROJECT_ID');
    const storageBucket      = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');

    if (apiKey.isEmpty || appId.isEmpty || messagingSenderId.isEmpty || projectId.isEmpty) {
      throw Exception(
        '[Askroa] CRITICAL: Firebase Linux config missing. '
        'Provide FIREBASE_LINUX_API_KEY, FIREBASE_LINUX_APP_ID, '
        'FIREBASE_MESSAGING_SENDER_ID, FIREBASE_PROJECT_ID via --dart-define.',
      );
    }

    return FirebaseOptions(
      apiKey:            apiKey,
      appId:             appId,
      messagingSenderId: messagingSenderId,
      projectId:         projectId,
      storageBucket:     storageBucket.isNotEmpty ? storageBucket : '$projectId.appspot.com',
    );
  }

  static FirebaseOptions get web {
    // WEB: dart-define দিয়ে inject করতে হবে।
    // flutter build web \
    //   --dart-define=FIREBASE_WEB_API_KEY=AIza... \
    //   --dart-define=FIREBASE_WEB_APP_ID=1:...:web:... \
    //   --dart-define=FIREBASE_MESSAGING_SENDER_ID=123... \
    //   --dart-define=FIREBASE_PROJECT_ID=askroa-prod \
    //   --dart-define=FIREBASE_WEB_AUTH_DOMAIN=askroa-prod.firebaseapp.com \
    //   --dart-define=FIREBASE_STORAGE_BUCKET=askroa-prod.appspot.com
    // NOTE: FIREBASE_MESSAGING_SENDER_ID is shared across all platforms (no WEB suffix)
    const apiKey            = String.fromEnvironment('FIREBASE_WEB_API_KEY');
    const appId             = String.fromEnvironment('FIREBASE_WEB_APP_ID');
    const messagingSenderId = String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
    const projectId         = String.fromEnvironment('FIREBASE_PROJECT_ID');
    const authDomain        = String.fromEnvironment('FIREBASE_WEB_AUTH_DOMAIN');
    const storageBucket     = String.fromEnvironment('FIREBASE_STORAGE_BUCKET');

    if (apiKey.isEmpty || appId.isEmpty || messagingSenderId.isEmpty || projectId.isEmpty) {
      throw Exception(
        '[Askroa] CRITICAL: Firebase Web config missing. '
        'Provide FIREBASE_WEB_API_KEY, FIREBASE_WEB_APP_ID, '
        'FIREBASE_MESSAGING_SENDER_ID, FIREBASE_PROJECT_ID, '
        'FIREBASE_WEB_AUTH_DOMAIN via --dart-define when building for web.',
      );
    }

    return FirebaseOptions(
      apiKey:            apiKey,
      appId:             appId,
      messagingSenderId: messagingSenderId,
      projectId:         projectId,
      // authDomain is web-only in FirebaseOptions. Dart compiles per-platform
      // so this getter is only reachable on web — authDomain is valid here.
      authDomain:        authDomain.isNotEmpty ? authDomain : '$projectId.firebaseapp.com',
      storageBucket:     storageBucket.isNotEmpty ? storageBucket : '$projectId.appspot.com',
    );
  }

  static FirebaseOptions get currentPlatform {
    if (AppPlatform.isAndroid) return android;
    if (AppPlatform.isIOS)     return ios;
    if (AppPlatform.isWindows) return windows;
    if (AppPlatform.isMacOS)   return macos;
    if (AppPlatform.isLinux)   return linux;
    // FIX-WEB: web getter now exists — no longer throws UnsupportedError
    return web;
  }
}

// FIX #14: LazyLoader — deferred module error handling শক্তিশালী করা হয়েছে
class LazyLoader {
  static final Map<String, Future<dynamic>> _futures  = {};
  static final Map<String, dynamic>         _loaded   = {};
  static final List<StreamController>       _ctrls    = [];
  static final Lock                         _lock     = Lock();

  static Future<T> load<T>(String key, Future<T> Function() loader) =>
      _lock.synchronized(() async {
        if (_loaded.containsKey(key)) return _loaded[key] as T;
        _futures[key] ??= loader()
            .then((v) { _loaded[key] = v; _futures.remove(key); return v; })
            .catchError((Object e, StackTrace s) {
              _futures.remove(key);
              // FIX: empty catch ছিল — এখন error propagate করা হচ্ছে
              throw e;
            });
        return await (_futures[key] as Future<T>);
      });

  static bool isLoaded(String key) => _loaded.containsKey(key);
  static T? getIfLoaded<T>(String key) => _loaded[key] as T?;

  static void registerController(StreamController c)   => _ctrls.add(c);
  static void unregisterController(StreamController c) => _ctrls.remove(c);

  // FIX #15: deferred module loading — robust error handling যোগ করা হয়েছে
  // আগে catch (_) {} ছিল — এখন logger এ report করা হচ্ছে
  static Future<void> loadDeferredModules(ProductionLogger? log) async {
    final mods = <String, Future<void> Function()>{
      'video_player':  () async => video_player.loadLibrary(),
      'camera':        () async => camera.loadLibrary(),
      'video_compress':() async => video_compress.loadLibrary(),
      'webview':       () async => webview.loadLibrary(),
    };
    for (final e in mods.entries) {
      try {
        await e.value();
        log?.d('[LazyLoader] ${e.key} loaded successfully');
      } catch (err, stack) {
        // FIX: ছিল catch (_) {} — এখন properly logged
        // Non-fatal: app still works without deferred modules
        log?.w('[LazyLoader] ${e.key} deferred load failed (non-fatal)', error: err, stackTrace: stack);
      }
    }
  }

  static Future<void> clear() async {
    final controllers = List<StreamController>.from(_ctrls);
    for (final c in controllers) {
      if (!c.isClosed) {
        try {
          await c.close();
        } catch (e) {
          // FIX: close() failure — log করা হচ্ছে
          if (kDebugMode) print('[LazyLoader] Controller close failed: $e'); // static context — no logger instance available
        }
      }
    }
    _ctrls.clear();
    _futures.clear();
    _loaded.clear();
  }
}

// ===========================================
// APP CONSTANTS - PRODUCTION ONLY, NO FALLBACKS
// ===========================================
class EnvironmentConfig {
  static final EnvironmentConfig _instance = EnvironmentConfig._internal();
  factory EnvironmentConfig() => _instance;
  EnvironmentConfig._internal();

  late final ProductionLogger _logger;
  late final RemoteConfigService _remoteConfig;
  
  static const String kDefaultSentryDsn = String.fromEnvironment('SENTRY_DSN');
  static const String kDefaultBackendBaseUrl = String.fromEnvironment('BACKEND_BASE_URL');
  static const String kDefaultEnvironment = String.fromEnvironment('ENVIRONMENT', defaultValue: 'production');
  static const String kDefaultWebSocketUrl = String.fromEnvironment('WEBSOCKET_URL');
  static const String kDefaultWakeWordDetectionUrl = String.fromEnvironment('WAKE_WORD_DETECTION_URL');
  
  String _sentryDsn = kDefaultSentryDsn;
  String _backendBaseUrl = kDefaultBackendBaseUrl;
  String _environment = kDefaultEnvironment;
  String _webSocketUrl = kDefaultWebSocketUrl;
  String _wakeWordDetectionUrl = kDefaultWakeWordDetectionUrl;
  bool _isInitialized = false;

  Future<void> initialize({ProductionLogger? logger}) async {
    if (_isInitialized) return;
    
    _logger = logger ?? ProductionLogger();
    await _logger.initialize();
    _remoteConfig = RemoteConfigService(logger: _logger);
    
    try {
      try {
        await _remoteConfig.initialize();
        
        _sentryDsn = _remoteConfig.getString('sentry_dsn', defaultValue: _sentryDsn);
        _backendBaseUrl = _remoteConfig.getString('api_base_url', defaultValue: _backendBaseUrl);
        _environment = _remoteConfig.getString('environment', defaultValue: _environment);
        _webSocketUrl = _remoteConfig.getString('websocket_url', defaultValue: _webSocketUrl);
        _wakeWordDetectionUrl = _remoteConfig.getString('wake_word_detection_url', defaultValue: _wakeWordDetectionUrl);
      } catch (e, stack) {
        // FIX: ছিল catch (e) { _logger.w(...) } — stackTrace যোগ করা হয়েছে
        _logger.w('Remote config failed, using dart-define defaults', error: e, stackTrace: stack);
      }
      
      _validateConfig();
      _isInitialized = true;
      
      _logger.i('Environment config initialized with backend: $_backendBaseUrl');
    } catch (e, stack) {
      _logger.e('Failed to initialize environment config', error: e, stackTrace: stack);
      rethrow;
    }
  }

  void _validateConfig() {
    if (_sentryDsn.isEmpty) {
      _logger.w('Sentry DSN not configured');
    }
    
    if (_backendBaseUrl.isEmpty) {
      _logger.w('[Config] BACKEND_BASE_URL not set — backend features will show maintenance message');
    }
    
    if (_webSocketUrl.isEmpty) {
      _webSocketUrl = _backendBaseUrl.replaceFirst('http', 'ws');
    }

    if (_wakeWordDetectionUrl.isEmpty) {
      final wsBase = _webSocketUrl.endsWith('/')
          ? _webSocketUrl.substring(0, _webSocketUrl.length - 1)
          : _webSocketUrl;
      _wakeWordDetectionUrl = '$wsBase/ws/wake-word';
      _logger.w('WAKE_WORD_DETECTION_URL not set — using fallback: $_wakeWordDetectionUrl');
    }
  }

  String get sentryDsn => _sentryDsn;
  String get backendBaseUrl => _backendBaseUrl;
  String get environment => _environment;
  String get webSocketUrl => _webSocketUrl;
  String get wakeWordDetectionUrl => _wakeWordDetectionUrl;
  bool get isProduction => _environment == 'production';
  bool get isInitialized => _isInitialized;
}

// ════════════════════════════════════════════════════════════════════════════
// API ENDPOINTS
// Single source of truth for all backend endpoint paths.
// Usage: ApiEndpoints.chat.messages, ApiEndpoints.auth.loginEmail, etc.
// Never hardcode endpoint strings elsewhere — always reference from here.
// ════════════════════════════════════════════════════════════════════════════
class ApiEndpoints {
  ApiEndpoints._();

  // ── Auth ──────────────────────────────────────────────────────────────────
  static const auth = _AuthEndpoints();

  // ── Chat ──────────────────────────────────────────────────────────────────
  static const chat = _ChatEndpoints();

  // ── AI ────────────────────────────────────────────────────────────────────
  static const ai = _AiEndpoints();

  // ── Images ────────────────────────────────────────────────────────────────
  static const images = _ImageEndpoints();

  // ── Voice ─────────────────────────────────────────────────────────────────
  static const voice = _VoiceEndpoints();

  // ── Video ─────────────────────────────────────────────────────────────────
  static const video = _VideoEndpoints();

  // ── Subscription ──────────────────────────────────────────────────────────
  static const subscription = _SubscriptionEndpoints();

  // ── Credits ───────────────────────────────────────────────────────────────
  static const credits = _CreditsEndpoints();

  // ── Payment ───────────────────────────────────────────────────────────────
  static const payment = _PaymentEndpoints();

  // ── User ──────────────────────────────────────────────────────────────────
  static const user = _UserEndpoints();

  // ── Search ────────────────────────────────────────────────────────────────
  static const search = _SearchEndpoints();

  // ── Audit ─────────────────────────────────────────────────────────────────
  static const audit = _AuditEndpoints();

  // ── Code ──────────────────────────────────────────────────────────────────
  static const code = _CodeEndpoints();

  // ── Agentic Mode ──────────────────────────────────────────────────────────
  static const agentic = _AgenticEndpoints();

  // ── Memory ────────────────────────────────────────────────────────────────
  static const memory = _MemoryEndpoints();

  // ── Feedback / Report ─────────────────────────────────────────────────────
  static const feedback = _FeedbackEndpoints();

  // ── Backup ────────────────────────────────────────────────────────────────
  static const backup = _BackupEndpoints();

  // ── Notifications ─────────────────────────────────────────────────────────
  static const notifications = _NotificationEndpoints();

  // ── Documents ─────────────────────────────────────────────────────────────
  static const documents = _DocumentEndpoints();

  // ── Large / Chunked Upload ───────────────────────────────────────────────
  static const largeUpload = _LargeUploadEndpoints();

  // ── System / Infra ────────────────────────────────────────────────────────
  static const system = _SystemEndpoints();

  // ── Security ──────────────────────────────────────────────────────────────
  static const security = _SecurityEndpoints();

  // ── Events ────────────────────────────────────────────────────────────────
  static const events = _EventEndpoints();

  // ── Walkworld ─────────────────────────────────────────────────────────────
  static const walkworld = _WalkworldEndpoints();

  // ── Database ──────────────────────────────────────────────────────────────
  static const database = _DatabaseEndpoints();

  // ── Emergency ─────────────────────────────────────────────────────────────
  static const emergency = _EmergencyEndpoints();
}

class _AuthEndpoints {
  const _AuthEndpoints();
  String get loginEmail      => '/auth/login/email';
  String get loginGoogle     => '/auth/login/google';
  String get loginApple      => '/auth/login/apple';
  String get register        => '/auth/register';
  String get logout          => '/auth/logout';
  String get refresh         => '/auth/refresh';
  String get refreshLegacy   => '/api/auth/refresh';
  String get otpSend         => '/auth/otp/send';
  String get otpVerify       => '/auth/otp/verify';
  // FIX-COMPILE-4: backend already has these two routes (main.py:
  // password_reset_confirm, email_verify) but no path constants existed
  // client-side — needed by ResetPasswordScreen/VerifyEmailScreen below.
  String get passwordResetConfirm => '/auth/password/reset/confirm';
  String get emailVerify           => '/auth/email/verify';
}

class _ChatEndpoints {
  const _ChatEndpoints();
  String get messages        => '/chat/messages';
  String get regenerate      => '/chat/regenerate';
  String get thinking        => '/chat/thinking';
  String get stopGeneration  => '/chat/generation/stop';
  String get modelSelect     => '/chat/model-select';
  String get modelSelectClear  => '/chat/model-select/clear';
  String get modelSelectStatus => '/chat/model-select/status';
  String get deleteAll       => '/chat/history/delete-all'; // used by Settings "Clear All Chats"
  String history(int page, int limit) => '/chat/history?page=$page&limit=$limit';
}

class _AiEndpoints {
  const _AiEndpoints();
  String get executeFeature  => '/ai/execute-feature';
  String get uniqueTasks     => '/ai/unique-tasks';
  String get models          => '/ai/models';
  String get modelsByPlan    => '/ai/models/list/by-plan';
  String get sourcedSearch   => '/ai/sourced-search';
  String get generate3d      => '/ai/3d/generate';
  String get quota3d         => '/ai/3d/quota';
  String status3d(String taskId) => '/ai/3d/status/$taskId';
}

class _ImageEndpoints {
  const _ImageEndpoints();
  String get generate        => '/images/generate';
  String history(int page, int limit) => '/images/history?page=$page&limit=$limit';
  String delete(String id)   => '/images/$id';
}

class _VoiceEndpoints {
  const _VoiceEndpoints();
  String get process         => '/voice/process';
}

class _VideoEndpoints {
  const _VideoEndpoints();
  String get analyzeUrl      => '/video/analyze-url';
}

class _SubscriptionEndpoints {
  const _SubscriptionEndpoints();
  String get plans           => '/subscription/plans';
  String get create          => '/subscription/create';
  String get cancel          => '/subscription/cancel';
  String get status          => '/subscription/status';
  String get validate        => '/subscription/validate';
  String get updatePayment   => '/subscription/update-payment';
  String get history         => '/subscription/history';
  String get refund          => '/subscription/refund';
  String get applyCoupon     => '/subscription/apply-coupon';
  String get payment         => '/subscription/payment';
  String get verifyPurchase  => '/api/subscription/verify-purchase';
  String get confirmDelivery => '/api/subscription/confirm-delivery';
  String planLimits(String planId) => '/subscription/plans/limits/$planId';
}

class _CreditsEndpoints {
  const _CreditsEndpoints();
  String get balance         => '/api/credits/balance';
  String get purchase        => '/api/credits/purchase';
}

class _PaymentEndpoints {
  const _PaymentEndpoints();
  String get createIntent    => '/payment/create-intent';
  String get confirm         => '/payment/confirm';
  String get history         => '/payment/history';
  String get googlePay       => '/payment/google-pay';
  String get upi             => '/payment/upi';
  String get phonepe         => '/payment/phonepe';
  String get paytm           => '/payment/paytm';
  String status(String intentId) => '/payment/status/$intentId';
}

class _UserEndpoints {
  const _UserEndpoints();
  String get countryAutoDetect => '/user/country/auto-detect';
  String get country           => '/user/country';
  // Backend: PATCH /me — update name, phone
  // BUG-FIX: this used to point at /user/profile, which the backend never
  // defines (only /me GET+PATCH exist). Every profile load/update 404'd.
  // Verified request/response contracts match: backend's ProfileUpdateSchema
  // accepts name/phone (extra fields like our 'timestamp' are ignored by
  // Pydantic, not an error), and GET/PATCH /me both return UserOut — the
  // same full User JSON shape this client already expects from response.data.
  String get profile           => '/me';
  // DATA-CONTROLS: matches the "data controls" screen
  String get dataControls      => '/me/data-controls';   // PATCH
  String get location          => '/me/location';        // POST
  String get exportData        => '/me/export';           // POST — start export
  String exportStatus(String exportId) => '/me/export/$exportId'; // GET — poll status
  String get deleteAccount     => '/me';                  // DELETE
}

class _SearchEndpoints {
  const _SearchEndpoints();
  String get search          => '/search';
  String get deepResearch    => '/search/deep-research';
}

class _AuditEndpoints {
  const _AuditEndpoints();
  String get response        => '/audit/response';
  String get prompt          => '/audit/prompt';
  String summary(int lastN)  => '/audit/summary?last_n=$lastN';
}

class _CodeEndpoints {
  const _CodeEndpoints();
  String get generate        => '/code/generate';
  String get run             => '/code/run';
  String get analyzeFile     => '/code/analyze-file';
  String get languages       => '/code/languages';
  String get languagesInfo   => '/code/languages-info';
}

class _AgenticEndpoints {
  const _AgenticEndpoints();
  // Matches main.py's /agentic/* endpoints exactly. This is normal-user
  // traffic (goes through the standard get_current_user JWT auth on the
  // backend) — NOT the /internal/agentic/* pair, which only the separate
  // sandbox EC2 calls and which this Flutter app has no reason to ever call.
  String get sessionStart          => '/agentic/session/start';
  String sessionStatus(String id)  => '/agentic/session/$id/status';
}

class _MemoryEndpoints {
  const _MemoryEndpoints();
  String get store           => '/memory/store';
  String retrieve(String userId) => '/memory/retrieve?user_id=${Uri.encodeComponent(userId)}';
}

class _FeedbackEndpoints {
  const _FeedbackEndpoints();
  String get message         => '/feedback/message';
  String get report          => '/report/message';
}

class _BackupEndpoints {
  const _BackupEndpoints();
  String get create          => '/backup/create';
  String get status          => '/backup/status';
}

class _NotificationEndpoints {
  const _NotificationEndpoints();
  String get registerToken   => '/notifications/register-token';
}

class _DocumentEndpoints {
  const _DocumentEndpoints();
  String get convert         => '/documents/convert';
}

class _LargeUploadEndpoints {
  const _LargeUploadEndpoints();
  String get init                              => '/uploads/large/init';
  String part(String sessionId, int partNumber) => '/uploads/large/$sessionId/part/$partNumber';
  String status(String sessionId)               => '/uploads/large/$sessionId/status';
  String complete(String sessionId)             => '/uploads/large/$sessionId/complete';
}

class _SystemEndpoints {
  const _SystemEndpoints();
  String get serverStatus    => '/api/server/status';
  String get rateLimitStatus => '/api/rate-limit/status';
}

class _SecurityEndpoints {
  const _SecurityEndpoints();
  String get check           => '/security/check';
  // BAN-2: fraud detection → auto-ban trigger
  String get reportFraud     => '/security/report-fraud';
  String get banUser         => '/security/ban-user';
  String get banStatus       => '/security/ban-status';
}

class _EventEndpoints {
  const _EventEndpoints();
  String get publish         => '/event/publish';
}

class _WalkworldEndpoints {
  const _WalkworldEndpoints();
  String get query           => '/walkworld/query';
}

class _DatabaseEndpoints {
  const _DatabaseEndpoints();
  String get stats           => '/database/stats';
}

class _EmergencyEndpoints {
  const _EmergencyEndpoints();
  String get recovery        => '/emergency/recovery';
}


// FIX #16: এই class টি canonical। askroa_app_1.dart এর weak base64 wrapper
// সম্পূর্ণ replace করা হয়েছে। Token/user data সব এটি দিয়ে encrypt হবে।
// ===========================================
class ProductionEncryptionService {
  final ProductionLogger _logger;
  static const FlutterSecureStorage _secureStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
  );
  static const String _keyStorageKey        = 'askroa_enc_key_v5';
  static const String _backupKeyStorageKey   = 'askroa_enc_key_v5_backup';
  static const String _prevBackupKeyKey      = 'askroa_enc_key_v5_prev';
  static const String _keyRotationTsKey      = 'askroa_key_rotation_ts_v5';
  static const String _hmacKeyStorageKey     = 'askroa_hmac_key_v5';
  static const int    _ivLengthBytes         = 16;
  static const int    _aesKeyLengthBytes     = 32;
  static const int    _hmacKeyLengthBytes    = 32;
  static const int    _maxIvCacheSize        = 1000;
  static const Duration _keyRotationInterval  = Duration(days: 90);
  static const Duration _ivCacheCleanInterval = Duration(hours: 1);
  static const Duration _backupKeyRetention   = Duration(days: 30);

  bool _isInitialized = false;

  late encrypt.Key _aesKey;
  late encrypt.Encrypter _encrypter;
  late List<int> _hmacKeyBytes;

  final Set<String> _usedIvCache = {};
  Timer? _keyRotationTimer;
  Timer? _backupDeletionTimer;
  Timer? _ivCacheCleanupTimer;
  final Mutex _keyMutex = Mutex();
  final Mutex _initMutex = Mutex();

  ProductionEncryptionService({required ProductionLogger logger}) : _logger = logger;

  Future<void> initialize() async {
    await _initMutex.acquire();
    try {
      if (_isInitialized) return;
      await _loadOrGenerateKeys();
      _startTimers();
      _isInitialized = true;
      _logger.i('[Enc] AES-256-GCM + HMAC-SHA256 initialized');
    } catch (e, stack) {
      _logger.e('[Enc] Initialization failed', error: e, stackTrace: stack);
      rethrow;
    } finally {
      _initMutex.release();
    }
  }

  Future<void> _loadOrGenerateKeys() async {
    String? aesKeyStr  = await _secureStorage.read(key: _keyStorageKey);
    String? hmacKeyStr = await _secureStorage.read(key: _hmacKeyStorageKey);

    if (aesKeyStr == null) {
      final rng = Random.secure();
      final aesBytes  = List<int>.generate(_aesKeyLengthBytes,  (_) => rng.nextInt(256));
      final hmacBytes = List<int>.generate(_hmacKeyLengthBytes, (_) => rng.nextInt(256));
      aesKeyStr  = base64Url.encode(aesBytes);
      hmacKeyStr = base64Url.encode(hmacBytes);
      await _secureStorage.write(key: _keyStorageKey,     value: aesKeyStr);
      await _secureStorage.write(key: _hmacKeyStorageKey, value: hmacKeyStr);
      _logger.d('[Enc] Fresh AES + HMAC keys generated');
    }

    _aesKey      = encrypt.Key.fromBase64(aesKeyStr);
    _encrypter   = encrypt.Encrypter(encrypt.AES(_aesKey, mode: encrypt.AESMode.gcm));
    _hmacKeyBytes = base64Url.decode(hmacKeyStr ?? base64Url.encode(
      List<int>.generate(_hmacKeyLengthBytes, (_) => Random.secure().nextInt(256)),
    ));
  }

  void _startTimers() {
    _keyRotationTimer?.cancel();
    _ivCacheCleanupTimer?.cancel();
    _keyRotationTimer = Timer.periodic(_keyRotationInterval, (_) => rotateEncryptionKey());
    _ivCacheCleanupTimer = Timer.periodic(_ivCacheCleanInterval, (_) {
      if (_usedIvCache.length > _maxIvCacheSize) _usedIvCache.clear();
    });
  }

  void restartKeyRotationTimer() {
    _startTimers();
    _logger.d('[Enc] Timers restarted');
  }

  String _generateHmac(String data) {
    final hmac = Hmac(sha256, _hmacKeyBytes);
    return hmac.convert(utf8.encode(data)).toString();
  }

  bool _verifyHmac(String data, String expectedHmac) {
    final actual = _generateHmac(data);
    if (actual.length != expectedHmac.length) return false;
    var result = 0;
    for (var i = 0; i < actual.length; i++) {
      result |= actual.codeUnitAt(i) ^ expectedHmac.codeUnitAt(i);
    }
    return result == 0;
  }

  String encryptData(String plainText) {
    if (!_isInitialized) throw StateError('[Enc] Not initialized');
    if (plainText.isEmpty) throw ArgumentError('[Enc] plainText must not be empty');
    try {
      encrypt.IV iv;
      String ivBase64;
      do {
        iv      = encrypt.IV.fromSecureRandom(_ivLengthBytes);
        ivBase64 = iv.base64;
      } while (_usedIvCache.contains(ivBase64));
      _usedIvCache.add(ivBase64);

      final encrypted = _encrypter.encrypt(plainText, iv: iv);
      final payload   = '$ivBase64:${encrypted.base64}';
      final hmac      = _generateHmac(payload);
      return '$payload:$hmac';
    } catch (e, stack) {
      _logger.e('[Enc] encryptData() failed', error: e, stackTrace: stack);
      throw Exception('[Enc] Encryption failed: $e');
    }
  }

  // PERF-2: Isolate wrapper for large payloads (e.g. long chat messages).
  // For short strings (<4KB) synchronous encryptData() is fine.
  // For JSON blobs or large message content, use this to keep UI thread free.
  Future<String> encryptInIsolate(String plainText) async {
    if (plainText.length < 4096) return encryptData(plainText);
    // Pass only the primitive data needed — closures and objects cannot cross
    // isolate boundaries; we serialize the key material as base64 strings.
    final aesKeyBase64  = _aesKey.base64;
    final hmacKeyBase64 = base64.encode(_hmacKeyBytes);
    return Isolate.run(() {
      final key       = encrypt.Key.fromBase64(aesKeyBase64);
      final encrypter = encrypt.Encrypter(encrypt.AES(key, mode: encrypt.AESMode.gcm));
      // FIX-IV-CONSISTENCY: was hardcoded to 12 bytes here while encryptData()
      // above uses _ivLengthBytes (16). Both are valid IV lengths for
      // AES-GCM, and decrypt() is self-describing (it reads the IV length
      // from the base64-encoded payload itself, so this was never a
      // correctness bug) — but there's no reason for two call sites in the
      // same class to use different values, so this now matches encryptData().
      // _ivLengthBytes itself can't be closed over across the Isolate.run
      // boundary (it's not passed through the serialized args above), but as
      // a compile-time static const its literal value is safe to inline here.
      final iv        = encrypt.IV.fromSecureRandom(16);
      final encrypted = encrypter.encrypt(plainText, iv: iv);
      final payload   = '${iv.base64}:${encrypted.base64}';
      // Compute HMAC in isolate — same algorithm as _generateHmac()
      final hmacKey   = base64.decode(hmacKeyBase64);
      final hmac      = Hmac(sha256, hmacKey);
      final digest    = hmac.convert(utf8.encode(payload));
      return '$payload:$digest';
    });
  }

  // FIX: encryptToken is an alias for encrypt — used by auth layer
  String encryptToken(String token) => encryptData(token);

  Future<String> decrypt(String encryptedText) async {
    if (!_isInitialized) throw StateError('[Enc] Not initialized');
    try {
      return _decryptWithKey(encryptedText, _encrypter, verifyHmac: true);
    } catch (e, stack) {
      _logger.w('[Enc] Primary decrypt failed, trying backups', error: e, stackTrace: stack);
      return await _decryptWithBackupKeys(encryptedText);
    }
  }

  // PERF-2: Isolate wrapper for large encrypted payloads.
  // Use for decrypting stored chat message blobs (>4KB) to keep UI thread free.
  Future<String> decryptInIsolate(String encryptedText) async {
    if (encryptedText.length < 5500) return decrypt(encryptedText); // ~4KB encoded overhead
    final aesKeyBase64  = _aesKey.base64;
    final hmacKeyBase64 = base64.encode(_hmacKeyBytes);
    return Isolate.run(() {
      final key       = encrypt.Key.fromBase64(aesKeyBase64);
      final encrypter = encrypt.Encrypter(encrypt.AES(key, mode: encrypt.AESMode.gcm));
      final hmacKey   = base64.decode(hmacKeyBase64);
      final parts     = encryptedText.split(':');
      if (parts.length == 3) {
        final payload = '${parts[0]}:${parts[1]}';
        final hmac    = Hmac(sha256, hmacKey);
        final digest  = hmac.convert(utf8.encode(payload)).toString();
        if (digest != parts[2]) throw Exception('[Enc] HMAC mismatch in isolate');
        final iv        = encrypt.IV.fromBase64(parts[0]);
        final encrypted = encrypt.Encrypted.fromBase64(parts[1]);
        return encrypter.decrypt(encrypted, iv: iv);
      } else if (parts.length == 2) {
        final iv        = encrypt.IV.fromBase64(parts[0]);
        final encrypted = encrypt.Encrypted.fromBase64(parts[1]);
        return encrypter.decrypt(encrypted, iv: iv);
      }
      throw FormatException('[Enc] Unexpected format in isolate (${parts.length} segments)');
    });
  }

  String _decryptWithKey(
    String encryptedText,
    encrypt.Encrypter encrypter, {
    bool verifyHmac = true,
  }) {
    final parts = encryptedText.split(':');
    if (parts.length == 3 && verifyHmac) {
      final payload  = '${parts[0]}:${parts[1]}';
      final hmac     = parts[2];
      if (!_verifyHmac(payload, hmac)) {
        throw Exception('[Enc] HMAC verification failed — data may be tampered');
      }
      final iv        = encrypt.IV.fromBase64(parts[0]);
      final encrypted = encrypt.Encrypted.fromBase64(parts[1]);
      return encrypter.decrypt(encrypted, iv: iv);
    } else if (parts.length == 2) {
      final iv        = encrypt.IV.fromBase64(parts[0]);
      final encrypted = encrypt.Encrypted.fromBase64(parts[1]);
      return encrypter.decrypt(encrypted, iv: iv);
    }
    throw FormatException('[Enc] Unexpected ciphertext format (${parts.length} segments)');
  }

  Future<String> _decryptWithBackupKeys(String encryptedText) async {
    // SEC-4 FIX: previously verifyHmac: false was passed for backup-key decryption.
    // This means tampered ciphertext could pass the AES-GCM tag check (which only
    // validates the nonce/key fit) and return garbage plaintext silently.
    // Fix: always verify HMAC. If HMAC fails it means either:
    //   (a) this backup key is genuinely wrong for this ciphertext — try next key, or
    //   (b) the ciphertext was tampered — correct behaviour is to reject it.
    // Legacy data encrypted before HMAC was added (parts.length == 2) is still
    // decryptable because _decryptWithKey handles the no-HMAC case inside its
    // parts.length == 3 guard — older data simply has no HMAC field to verify.
    for (final keyStoreName in [_backupKeyStorageKey, _prevBackupKeyKey]) {
      try {
        final keyStr = await _secureStorage.read(key: keyStoreName);
        if (keyStr == null) continue;
        final backupKey       = encrypt.Key.fromBase64(keyStr);
        final backupEncrypter = encrypt.Encrypter(encrypt.AES(backupKey, mode: encrypt.AESMode.gcm));
        // SEC-4 FIX: verifyHmac: true (was false) — tamper detection now active
        final result = _decryptWithKey(encryptedText, backupEncrypter, verifyHmac: true);
        _logger.i('[Enc] Decrypted with backup key $keyStoreName');
        return result;
      } catch (e) {
        _logger.d('[Enc] Backup key $keyStoreName failed: $e');
        continue;
      }
    }
    _logger.e('[Enc] All decryption attempts exhausted');
    return '[DECRYPTION_FAILED]';
  }

  Future<Map<String, dynamic>> encryptMapData(Map<String, dynamic> data) async {
    if (!_isInitialized) throw StateError('[Enc] Not initialized');
    try {
      final jsonString = jsonEncode(data);
      final encrypted  = encryptData(jsonString);
      return {
        'encrypted_data':     encrypted,
        'encryption_version': 'aes256-gcm-hmac-sha256-v5',
        'timestamp':          DateTime.now().toUtc().toIso8601String(),
      };
    } catch (e, stack) {
      _logger.e('[Enc] encryptMapData() failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<Map<String, dynamic>> decryptData(String encryptedData) async {
    final decrypted = await decrypt(encryptedData);
    if (decrypted == '[DECRYPTION_FAILED]') throw Exception('[Enc] decryptData() failed');
    return jsonDecode(decrypted) as Map<String, dynamic>;
  }

  Future<String> decryptToken(String encryptedToken) async => await decrypt(encryptedToken);

  Future<void> rotateEncryptionKey() async {
    await _keyMutex.acquire();
    try {
      _logger.i('[Enc] Starting key rotation');
      final rng          = Random.secure();
      final newAesBytes  = List<int>.generate(_aesKeyLengthBytes,  (_) => rng.nextInt(256));
      final newHmacBytes = List<int>.generate(_hmacKeyLengthBytes, (_) => rng.nextInt(256));
      final newAesStr    = base64Url.encode(newAesBytes);
      final newHmacStr   = base64Url.encode(newHmacBytes);

      final oldAesKey = await _secureStorage.read(key: _keyStorageKey);
      if (oldAesKey != null) {
        final prevBackup = await _secureStorage.read(key: _backupKeyStorageKey);
        if (prevBackup != null) {
          await _secureStorage.write(key: _prevBackupKeyKey, value: prevBackup);
        }
        await _secureStorage.write(key: _backupKeyStorageKey, value: oldAesKey);
      }

      await _secureStorage.write(key: _keyStorageKey,     value: newAesStr);
      await _secureStorage.write(key: _hmacKeyStorageKey, value: newHmacStr);

      _aesKey       = encrypt.Key.fromBase64(newAesStr);
      _encrypter    = encrypt.Encrypter(encrypt.AES(_aesKey, mode: encrypt.AESMode.gcm));
      _hmacKeyBytes = newHmacBytes;
      _usedIvCache.clear();

      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyRotationTsKey, DateTime.now().toUtc().toIso8601String());

      _logger.i('[Enc] Key rotation complete');

      _backupDeletionTimer?.cancel();
      _backupDeletionTimer = Timer(_backupKeyRetention, () async {
        try {
          await _secureStorage.delete(key: _prevBackupKeyKey);
          _logger.d('[Enc] Expired backup key purged');
        } catch (e) {
          // FIX: ছিল null — এখন logged
          _logger.w('[Enc] Backup key purge failed', error: e);
        } finally {
          _backupDeletionTimer = null;
        }
      });
    } catch (e, stack) {
      _logger.e('[Enc] Key rotation failed', error: e, stackTrace: stack);
    } finally {
      _keyMutex.release();
    }
  }

  bool get isInitialized => _isInitialized;

  // FIX #17: dispose — সব Timer cancel করা হচ্ছে, IV cache clear হচ্ছে
  void dispose() {
    _keyRotationTimer?.cancel();
    _keyRotationTimer = null;
    _backupDeletionTimer?.cancel();
    _backupDeletionTimer = null;
    _ivCacheCleanupTimer?.cancel();
    _ivCacheCleanupTimer = null;
    _usedIvCache.clear();
    _logger.d('[Enc] Disposed');
  }
}

// ===========================================
// E2EE CHAT MESSAGE ENCRYPTION
// ===========================================
extension ChatE2EE on ProductionEncryptionService {
  static const FlutterSecureStorage _e2eeStorage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
  );
  static const int _e2eeKeyBytes     = 32;
  static const int _e2eeIvBytes      = 16;
  static const int _e2eeHmacBytes    = 32;
  static const String _e2eeKeyPrefix  = 'askroa_e2ee_key_v2_';
  static const String _e2eeHmacPrefix = 'askroa_e2ee_hmac_v2_';

  Future<_E2EEKeys> _getOrCreateSessionKeys(String sessionId) async {
    final aesStorageKey  = '$_e2eeKeyPrefix$sessionId';
    final hmacStorageKey = '$_e2eeHmacPrefix$sessionId';

    String? aesStr  = await _e2eeStorage.read(key: aesStorageKey);
    String? hmacStr = await _e2eeStorage.read(key: hmacStorageKey);

    if (aesStr == null) {
      final rng  = Random.secure();
      final aes  = List<int>.generate(_e2eeKeyBytes,  (_) => rng.nextInt(256));
      final hmac = List<int>.generate(_e2eeHmacBytes, (_) => rng.nextInt(256));
      aesStr  = base64Url.encode(aes);
      hmacStr = base64Url.encode(hmac);
      await _e2eeStorage.write(key: aesStorageKey,  value: aesStr);
      await _e2eeStorage.write(key: hmacStorageKey, value: hmacStr);
    }

    return _E2EEKeys(
      aesKey:  encrypt.Key.fromBase64(aesStr),
      hmacKey: base64Url.decode(hmacStr!),
    );
  }

  String _e2eeHmac(List<int> hmacKey, String data) {
    final h = Hmac(sha256, hmacKey);
    return h.convert(utf8.encode(data)).toString();
  }

  bool _e2eeVerifyHmac(List<int> hmacKey, String data, String expected) {
    final actual = _e2eeHmac(hmacKey, data);
    if (actual.length != expected.length) return false;
    var diff = 0;
    for (var i = 0; i < actual.length; i++) {
      diff |= actual.codeUnitAt(i) ^ expected.codeUnitAt(i);
    }
    return diff == 0;
  }

  Future<String> encryptChatMessage(String sessionId, String plainText) async {
    if (plainText.isEmpty) throw ArgumentError('[E2EE] plainText must not be empty');
    try {
      final keys      = await _getOrCreateSessionKeys(sessionId);
      final encrypter = encrypt.Encrypter(encrypt.AES(keys.aesKey, mode: encrypt.AESMode.gcm));
      final iv        = encrypt.IV.fromSecureRandom(_e2eeIvBytes);
      final encrypted = encrypter.encrypt(plainText, iv: iv);
      final payload   = '${iv.base64}:${encrypted.base64}';
      final hmac      = _e2eeHmac(keys.hmacKey, payload);
      return '$payload:$hmac';
    } catch (e, stack) {
      // FIX: ছিল throw Exception without stack — এখন stack included
      throw Exception('[E2EE] encryptChatMessage failed: $e\n$stack');
    }
  }

  Future<String> decryptChatMessage(String sessionId, String cipherText) async {
    try {
      final keys  = await _getOrCreateSessionKeys(sessionId);
      final parts = cipherText.split(':');
      if (parts.length == 3) {
        final payload = '${parts[0]}:${parts[1]}';
        if (!_e2eeVerifyHmac(keys.hmacKey, payload, parts[2])) {
          return '[E2EE_TAMPERED]';
        }
        final iv        = encrypt.IV.fromBase64(parts[0]);
        final enc       = encrypt.Encrypted.fromBase64(parts[1]);
        final encrypter = encrypt.Encrypter(encrypt.AES(keys.aesKey, mode: encrypt.AESMode.gcm));
        return encrypter.decrypt(enc, iv: iv);
      } else if (parts.length == 2) {
        final iv        = encrypt.IV.fromBase64(parts[0]);
        final enc       = encrypt.Encrypted.fromBase64(parts[1]);
        final encrypter = encrypt.Encrypter(encrypt.AES(keys.aesKey, mode: encrypt.AESMode.gcm));
        return encrypter.decrypt(enc, iv: iv);
      }
      return '[E2EE_DECRYPT_FAILED]';
    } catch (e) {
      // FIX: ছিল catch (e) { return '[FAILED]' } — এখন logger এ রিপোর্ট
      _logger.w('[E2EE] decryptChatMessage failed for session $sessionId', error: e);
      return '[E2EE_DECRYPT_FAILED]';
    }
  }

  Future<void> deleteSessionKey(String sessionId) async {
    try {
      await _e2eeStorage.delete(key: '$_e2eeKeyPrefix$sessionId');
      await _e2eeStorage.delete(key: '$_e2eeHmacPrefix$sessionId');
    } catch (e) {
      _logger.w('[E2EE] deleteSessionKey failed for $sessionId', error: e);
    }
  }

  Future<void> rotateSessionKey(String sessionId) async {
    await deleteSessionKey(sessionId);
    await _getOrCreateSessionKeys(sessionId);
  }
}

class _E2EEKeys {
  final encrypt.Key aesKey;
  final List<int>   hmacKey;
  const _E2EEKeys({required this.aesKey, required this.hmacKey});
}

// ===========================================
// CREDIT PACK PRODUCT IDS
// ===========================================
// FIX-UNDEFINED-2: ui_screens.dart (PremiumScreen._creditPacks) references
// CreditPackIds.credits50/120/300/700 — this class did not exist anywhere
// before this fix; only IAPConfig.creditPackProductIds (an unordered Set
// used for reverse validation via isCreditPack()) existed. That Set cannot
// answer "what is THE credit-50 product id on THIS platform" — a Set has
// no notion of which entry corresponds to which pack size.
//
// Desktop (Windows/macOS/Linux) has no credit-pack SKUs configured in
// IAPConfig at all (see _windowsProductIds etc. above — no credits_*
// entries). Silently returning an Android/iOS product ID on desktop would
// send a store request the desktop store cannot fulfill. Returning null
// here is intentional and REQUIRED: _purchaseCredits in PremiumScreen
// already does `if (productId == null) return;` as a no-op guard — but
// that only protects against a null being passed in; it does not disable
// the button. The button itself must be hidden/disabled on desktop by the
// caller checking IAPConfig.isSupported before rendering the addons
// section — flagging this as a remaining UI gap, not silently patching it
// with a fake fallback ID that would misreport success to the user.
class CreditPackIds {
  static String? get credits50 {
    if (AppPlatform.isIOS) return 'com.askroa.ios.credits_50';
    if (AppPlatform.isAndroid) return 'com.askroa.credits_50';
    return null; // desktop: no credit-pack SKU configured
  }

  static String? get credits120 {
    if (AppPlatform.isIOS) return 'com.askroa.ios.credits_120';
    if (AppPlatform.isAndroid) return 'com.askroa.credits_120';
    return null;
  }

  static String? get credits300 {
    if (AppPlatform.isIOS) return 'com.askroa.ios.credits_300';
    if (AppPlatform.isAndroid) return 'com.askroa.credits_300';
    return null;
  }

  static String? get credits700 {
    if (AppPlatform.isIOS) return 'com.askroa.ios.credits_700';
    if (AppPlatform.isAndroid) return 'com.askroa.credits_700';
    return null;
  }
}


  static const Set<String> _androidProductIds = {
    'com.askroa.monthly_pro',
    'com.askroa.monthly_max_pro',
    'com.askroa.monthly_ultra_pro',
    'com.askroa.credits_50',
    'com.askroa.credits_120',
    'com.askroa.credits_300',
    'com.askroa.credits_700',
  };

  static const Set<String> _iosProductIds = {
    'com.askroa.ios.monthly_pro',
    'com.askroa.ios.monthly_max_pro',
    'com.askroa.ios.monthly_ultra_pro',
    'com.askroa.ios.credits_50',
    'com.askroa.ios.credits_120',
    'com.askroa.ios.credits_300',
    'com.askroa.ios.credits_700',
  };

  static const Set<String> _windowsProductIds = {
    'askroa.windows.monthly_pro',
    'askroa.windows.monthly_max_pro',
    'askroa.windows.monthly_ultra_pro',
  };

  static const Set<String> _macosProductIds = {
    'askroa.macos.monthly_pro',
    'askroa.macos.monthly_max_pro',
    'askroa.macos.monthly_ultra_pro',
  };

  static const Set<String> _linuxProductIds = {
    'askroa.linux.monthly_pro',
    'askroa.linux.monthly_max_pro',
    'askroa.linux.monthly_ultra_pro',
  };

  static const Set<String> creditPackProductIds = {
    'com.askroa.credits_50',
    'com.askroa.credits_120',
    'com.askroa.credits_300',
    'com.askroa.credits_700',
    'com.askroa.ios.credits_50',
    'com.askroa.ios.credits_120',
    'com.askroa.ios.credits_300',
    'com.askroa.ios.credits_700',
    'askroa_credits_50',
    'askroa_credits_120',
    'askroa_credits_300',
    'askroa_credits_700',
  };

  // FIX C1: previous logic was productId.contains('credits_') — wrong direction.
  // Any arbitrary string containing 'credits_' would pass. Correct: exact-match
  // against the known credit-pack product ID set.
  static bool isCreditPack(String productId) =>
      creditPackProductIds.contains(productId);

  static Set<String> get productIds {
    if (AppPlatform.isAndroid) return _androidProductIds;
    if (AppPlatform.isIOS) return _iosProductIds;
    if (AppPlatform.isWindows) return _windowsProductIds;
    if (AppPlatform.isMacOS) return _macosProductIds;
    if (AppPlatform.isLinux) return _linuxProductIds;
    return {}; // web: no native IAP — this now correctly reaches here instead of crashing above
  }

  static bool get isSupported {
    return AppPlatform.isMobile;
  }

  // FIX-UNDEFINED-1: ui_screens.dart (PremiumScreen) references
  // IAPConfig.monthlyProductId / .monthlyMaxProductId / .monthlyUltraProductId
  // and CreditPackIds.credits50/120/300/700 — none of these existed anywhere
  // in the codebase before this fix. Only the raw platform-keyed Sets above
  // existed, with no single-string accessor. Without these getters the app
  // does not compile at all.
  //
  // These getters resolve to the correct platform-specific product ID at
  // call time, following the same AppPlatform branching used by
  // `productIds` above, so a purchase call on Android sends the Android
  // SKU and on iOS sends the iOS SKU — never the wrong platform's ID.
  static String get monthlyProductId {
    if (AppPlatform.isIOS) return 'com.askroa.ios.monthly_pro';
    if (AppPlatform.isWindows) return 'askroa.windows.monthly_pro';
    if (AppPlatform.isMacOS) return 'askroa.macos.monthly_pro';
    if (AppPlatform.isLinux) return 'askroa.linux.monthly_pro';
    return 'com.askroa.monthly_pro'; // Android default
  }

  static String get monthlyMaxProductId {
    if (AppPlatform.isIOS) return 'com.askroa.ios.monthly_max_pro';
    if (AppPlatform.isWindows) return 'askroa.windows.monthly_max_pro';
    if (AppPlatform.isMacOS) return 'askroa.macos.monthly_max_pro';
    if (AppPlatform.isLinux) return 'askroa.linux.monthly_max_pro';
    return 'com.askroa.monthly_max_pro';
  }

  static String get monthlyUltraProductId {
    if (AppPlatform.isIOS) return 'com.askroa.ios.monthly_ultra_pro';
    if (AppPlatform.isWindows) return 'askroa.windows.monthly_ultra_pro';
    if (AppPlatform.isMacOS) return 'askroa.macos.monthly_ultra_pro';
    if (AppPlatform.isLinux) return 'askroa.linux.monthly_ultra_pro';
    return 'com.askroa.monthly_ultra_pro';
  }

  // FIX C10: canonical plan lookup — never use contains() string matching.
  // Plans: monthly ($26) | monthly_max ($99) | monthly_ultra_max ($550)
  // হাফ-ইয়ারলি / ইয়ারলি প্ল্যান নেই — সব মাসিক।
  static const Map<String, String> _productPlanMap = {
    'com.askroa.monthly_pro':           'monthly',
    'com.askroa.monthly_max_pro':       'monthly_max',
    'com.askroa.monthly_ultra_pro':     'monthly_ultra_max',
    'com.askroa.ios.monthly_pro':       'monthly',
    'com.askroa.ios.monthly_max_pro':   'monthly_max',
    'com.askroa.ios.monthly_ultra_pro': 'monthly_ultra_max',
    'askroa.windows.monthly_pro':       'monthly',
    'askroa.windows.monthly_max_pro':   'monthly_max',
    'askroa.windows.monthly_ultra_pro': 'monthly_ultra_max',
    'askroa.macos.monthly_pro':         'monthly',
    'askroa.macos.monthly_max_pro':     'monthly_max',
    'askroa.macos.monthly_ultra_pro':   'monthly_ultra_max',
    'askroa.linux.monthly_pro':         'monthly',
    'askroa.linux.monthly_max_pro':     'monthly_max',
    'askroa.linux.monthly_ultra_pro':   'monthly_ultra_max',
  };

  // FIX-FAIL-OPEN-3 (revenue-critical): previously returned 'free' for any
  // productId not present in _productPlanMap. That meant a paying user
  // (verified purchase, server-confirmed delivery — see _deliverProduct's
  // caller) whose exact productId was missing from this table for ANY
  // reason (a new SKU added in Play Console/App Store Connect but not yet
  // added here, a stale app build still running against a newer store
  // catalog, or a typo in this map) would have their LOCAL plan state
  // silently set to 'free' after paying — with no error surfaced anywhere.
  // Returning null instead lets the caller (_deliverProduct in
  // askroa_core_2.dart) detect this specific failure mode and avoid writing
  // a wrong plan to local state, rather than writing 'free' as if that were
  // a legitimate lookup result.
  static String? planForProductId(String productId) =>
      _productPlanMap[productId];

  static bool isPlatformSupported(BuildContext context) {
    if (!isSupported) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Not Available'),
            content: const Text('Subscriptions are only available on mobile devices (Android and iOS).'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      });
      return false;
    }
    return true;
  }
}

// ===========================================
// SERVER STATUS MODEL
// ===========================================
enum ServerLoadLevel { low, medium, high, critical, unknown }

class ServerStatusResult {
  final bool isOnline;
  final ServerLoadLevel loadLevel;
  final double cpuPercent;
  final double memoryPercent;
  final int activeConnections;
  final bool freeTierRateLimitActive;
  final String message;
  final DateTime fetchedAt;

  const ServerStatusResult({
    required this.isOnline,
    required this.loadLevel,
    required this.cpuPercent,
    required this.memoryPercent,
    required this.activeConnections,
    required this.freeTierRateLimitActive,
    required this.message,
    required this.fetchedAt,
  });

  factory ServerStatusResult.fromJson(Map<String, dynamic> j) {
    final loadStr = (j['load_level'] as String? ?? 'unknown').toLowerCase();
    final load = ServerLoadLevel.values.firstWhere(
      (l) => l.name == loadStr,
      orElse: () => ServerLoadLevel.unknown,
    );
    return ServerStatusResult(
      isOnline:                j['online']                      as bool?   ?? true,
      loadLevel:               load,
      cpuPercent:              (j['cpu_percent']                as num?)?.toDouble() ?? 0,
      memoryPercent:           (j['memory_percent']             as num?)?.toDouble() ?? 0,
      activeConnections:       (j['active_connections']         as num?)?.toInt() ?? 0,
      freeTierRateLimitActive: j['free_tier_rate_limit_active'] as bool?   ?? false,
      message:                 j['message']                    as String?  ?? '',
      fetchedAt:               DateTime.now(),
    );
  }

  factory ServerStatusResult.unknown() => ServerStatusResult(
    isOnline: true, loadLevel: ServerLoadLevel.unknown,
    cpuPercent: 0, memoryPercent: 0, activeConnections: 0,
    freeTierRateLimitActive: false, message: '', fetchedAt: DateTime.now(),
  );
}

// ===========================================
// STORY CATEGORY MODEL
// ===========================================
class StoryCategory {
  final String id, name, emoji, description;
  const StoryCategory({required this.id, required this.name, required this.emoji, required this.description});
  factory StoryCategory.fromJson(Map<String, dynamic> j) => StoryCategory(
    id:          j['id']          as String? ?? '',
    name:        j['name']        as String? ?? '',
    emoji:       j['emoji']       as String? ?? '📖',
    description: j['description'] as String? ?? '',
  );
}

// ===========================================
// CREDIT BALANCE MODEL
// ===========================================
class CreditBalance {
  final String userId;
  final int credits;
  final DateTime? expiresAt;
  const CreditBalance({required this.userId, required this.credits, this.expiresAt});
  factory CreditBalance.fromJson(Map<String, dynamic> j) => CreditBalance(
    userId:    j['user_id'] as String? ?? '',
    credits:   (j['credits'] as num?)?.toInt() ?? 0,
    expiresAt: j['expires_at'] != null ? DateTime.tryParse(j['expires_at'] as String) : null,
  );
}

// ===========================================
// CREDIT PURCHASE RESULT
// ===========================================
class CreditPurchaseResult {
  final bool success;
  final int creditsAdded, newBalance;
  final String message;
  const CreditPurchaseResult({
    required this.success, required this.creditsAdded,
    required this.newBalance, required this.message,
  });
  factory CreditPurchaseResult.fromJson(Map<String, dynamic> j) => CreditPurchaseResult(
    success:      j['success']       as bool?   ?? false,
    creditsAdded: (j['credits_added'] as num?)?.toInt() ?? 0,
    newBalance:   (j['new_balance']   as num?)?.toInt() ?? 0,
    message:      j['message']       as String? ?? '',
  );
}

// ===========================================
// WEBSOCKET SERVICE
// FIX #18: WebSocket — dispose পুরোপুরি ঠিক করা হয়েছে
// reconnect timers, heartbeat timers, stream controllers সব properly cancel হচ্ছে
// ===========================================
class WebSocketService {
  final ProductionLogger _logger;
  final CertificatePinningService _certPinning;
  WebSocketChannel? _channel;
  WebSocketChannel? _wakeWordChannel;
  final Map<String, StreamController<String>> _streamControllers = {};
  final Map<String, StreamController<Map<String, dynamic>>> _wakeWordControllers = {};
  final ValueNotifier<bool> _isConnected = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _isWakeWordConnected = ValueNotifier<bool>(false);
  Timer? _reconnectTimer;
  Timer? _wakeWordReconnectTimer;
  Timer? _heartbeatTimer;
  Timer? _wakeWordHeartbeatTimer;
  int _reconnectAttempts = 0;
  int _wakeWordReconnectAttempts = 0;
  static const int _maxReconnectAttempts = 10;
  static const Duration _baseDelay = Duration(seconds: 1);
  static const Duration _maxDelay = Duration(minutes: 5);
  // FIX #6: 30s → 60s. 30s pings drain battery on always-on mobile
  // connections for no real benefit — 60s is standard for production apps.
  // Assumes server-side idle/read timeout is set to >= 90s (2.5x this
  // interval) so a single missed ping doesn't trip a false disconnect;
  // this is a client-side constant only and does not change server config.
  static const Duration _heartbeatInterval = Duration(seconds: 60);
  
  final List<Map<String, dynamic>> _pendingMessages = [];
  bool _isInitialized = false;
  bool _isDisposed = false;
  final Mutex _reconnectMutex = Mutex();

  ValueNotifier<bool> get isConnected => _isConnected;
  ValueNotifier<bool> get isWakeWordConnected => _isWakeWordConnected;

  WebSocketService({required ProductionLogger logger, required CertificatePinningService certPinning})
      : _logger = logger,
        _certPinning = certPinning;

  /// Delegate dynamic pin addition to the shared CertificatePinningService.
  void addDynamicPin(String pin) {
    _certPinning.addCertificate(pin);
    _logger.d('[CertPin][WS] Dynamic pin delegated: ${pin.length > 12 ? pin.substring(0, 12) : pin}...');
  }

  /// Build a [WebSocketChannel] whose underlying [HttpClient] validates the
  /// server certificate against the pinned fingerprints in [_certPinning].
  /// Fail-closed: if no pins are configured in release mode, throws immediately.
  WebSocketChannel _buildPinnedChannel(Uri uri) {
    if (!AppPlatform.isMobile) {
      // Desktop/web: IOWebSocketChannel not available — connect without custom client.
      _logger.w('[CertPin][WS] Platform does not support custom HttpClient — skipping WS pinning');
      return WebSocketChannel.connect(uri);
    }

    final pins = _certPinning.certificates;
    if (pins.isEmpty && kReleaseMode) {
      throw StateError('[CertPin][WS] No certificates pinned — refusing WS connection in release mode');
    }

    final securityContext = SecurityContext(withTrustedRoots: true);
    final httpClient = HttpClient(context: securityContext)
      ..badCertificateCallback = (X509Certificate cert, String host, int port) {
        if (pins.isEmpty) {
          _logger.w('[CertPin][WS] badCertificateCallback: no pins configured, rejecting $host');
          return false;
        }
        try {
          final certBytes = cert.der;
          final sha256d = pc.SHA256Digest();
          final digest = sha256d.process(Uint8List.fromList(certBytes));
          final fingerprint = 'sha256/${base64.encode(digest)}';
          final isPinned = pins.contains(fingerprint);
          if (!isPinned) {
            _logger.e('[CertPin][WS] REJECTED cert for $host', error: {
              'host': host,
              'fingerprint': fingerprint,
              'pinnedCount': pins.length,
            });
          }
          return isPinned;
        } catch (e, stack) {
          _logger.e('[CertPin][WS] Fingerprint computation failed — rejecting $host', error: e, stackTrace: stack);
          return false;
        }
      };

    return ws_io.IOWebSocketChannel.connect(uri, customClient: httpClient);
  }

  Future<void> initialize() async {
    if (_isInitialized) return;
    _isInitialized = true;
  }

  Future<void> connect() async {
    if (_isDisposed) return;
    
    await _reconnectMutex.acquire();
    try {
      if (_channel != null && _isConnected.value) {
        _sendHeartbeat();
        return;
      }

      _reconnectAttempts = 0;
      final envConfig = EnvironmentConfig();
      final wsUrl = envConfig.webSocketUrl;

      String? wsToken;
      try {
        final secureStorage = AppSecureStorage.instance;
        final encryptedToken = await secureStorage.read(key: 'askroa_access_token');
        if (encryptedToken != null) {
          final encryption = ProductionEncryptionService(logger: _logger);
          await encryption.initialize();
          wsToken = await encryption.decrypt(encryptedToken);
        }
      } catch (e, stack) {
        // FIX: ছিল catch (e) { _logger.w } — stackTrace যোগ করা হয়েছে
        _logger.w('[WS] Could not read token for connection', error: e, stackTrace: stack);
      }

      Uri uri;
      if (wsToken != null && wsToken.isNotEmpty && wsToken != '[DECRYPTION_FAILED]') {
        final base = Uri.parse(wsUrl);
        uri = base.replace(queryParameters: {...base.queryParameters, 'token': wsToken});
      } else {
        uri = Uri.parse(wsUrl);
      }

      _channel = _buildPinnedChannel(uri);

      _channel!.stream.listen(
        (message) => _handleMessage(message),
        onError: (error) => _handleError(error),
        onDone: () => _handleDisconnect(),
        cancelOnError: true,
      );

      _isConnected.value = true;
      _reconnectAttempts = 0;
      
      await _sendAuthentication();
      _startHeartbeat();
      _sendPendingMessages();
      
      _logger.i('WebSocket connected to $wsUrl');
    } catch (e, stack) {
      // FIX: ছিল catch (e, stack) — এখন properly logged
      _logger.w('WebSocket connection failed', error: e, stackTrace: stack);
      _scheduleReconnect();
    } finally {
      _reconnectMutex.release();
    }
  }

  Future<void> connectWakeWordDetection({List<String>? wakePhrases}) async {
    if (_isDisposed) return;
    
    try {
      if (_wakeWordChannel != null && _isWakeWordConnected.value) return;

      _wakeWordReconnectAttempts = 0;
      final envConfig = EnvironmentConfig();
      final wsUrl = envConfig.wakeWordDetectionUrl;
      final uri = Uri.parse(wsUrl);
      
      _wakeWordChannel = _buildPinnedChannel(uri);

      Timer? inactivityTimer;
      void resetInactivityTimer() {
        inactivityTimer?.cancel();
        inactivityTimer = Timer(const Duration(seconds: 10), () {
          if (!_isDisposed && _isWakeWordConnected.value) {
            _logger.w('[WakeWord] No response in 10s — disconnecting');
            _handleWakeWordDisconnect();
          }
        });
      }
      
      _wakeWordChannel!.stream.listen(
        (message) {
          resetInactivityTimer();
          _handleWakeWordMessage(message);
        },
        onError: (error) {
          inactivityTimer?.cancel();
          _handleWakeWordError(error);
        },
        onDone: () {
          inactivityTimer?.cancel();
          _handleWakeWordDisconnect();
        },
        cancelOnError: true,
      );

      _isWakeWordConnected.value = true;
      _wakeWordReconnectAttempts = 0;
      
      try {
        final secureStorage = AppSecureStorage.instance;
        final encryptedToken = await secureStorage.read(key: 'askroa_access_token');
        String? token;
        if (encryptedToken != null) {
          final encryption = ProductionEncryptionService(logger: _logger);
          await encryption.initialize();
          final decrypted = await encryption.decrypt(encryptedToken);
          if (decrypted != '[DECRYPTION_FAILED]') token = decrypted;
        }
        final authMessage = jsonEncode({
          'type': 'auth',
          if (token != null) 'token': token,
          'wake_phrases': wakePhrases ?? ['hey_askroa', 'askroa'],
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        });
        _wakeWordChannel!.sink.add(authMessage);
      } catch (e, stack) {
        // FIX: ছিল catch (e) { _logger.d } — stackTrace যোগ করা হয়েছে
        _logger.d('[WakeWord] Auth/wake-phrases send failed', error: e, stackTrace: stack);
      }

      resetInactivityTimer();
      _startWakeWordHeartbeat();
      
      _logger.i('Wake Word WebSocket connected to $wsUrl');
    } catch (e, stack) {
      // FIX: ছিল catch (e, stack) — properly logged
      _logger.w('Wake Word WebSocket connection failed', error: e, stackTrace: stack);
      _scheduleWakeWordReconnect();
    }
  }

  // FIX L5: Token/WebSocket desync — after silent token refresh the WS kept
  // using the old expired token, causing repeated 401 Unauthorized disconnects.
  // ProductionApiService calls this whenever a new token is obtained.
  Future<void> updateAuthToken(String newToken) async {
    if (newToken.isEmpty || newToken == '[DECRYPTION_FAILED]') return;
    _logger.d('[WS] updateAuthToken called — re-authenticating active connection');
    if (_isConnected.value) {  // FIX C3: was _isConnected (ValueNotifier<bool>), must be .value
      try {
        _channel?.sink.add(jsonEncode({
          'type': 'auth_refresh',
          'token': newToken,
          'timestamp': DateTime.now().toUtc().toIso8601String(),
        }));
        _logger.i('[WS] Token refreshed on live connection');
      } catch (e, stack) {
        // FIX (backoff-bypass): this used to call unawaited(connect())
        // directly. connect() itself is safe against building an
        // unbounded loop on its own — a failure inside connect() routes
        // to _scheduleReconnect(), which enforces a max-attempt cap and
        // exponential backoff with jitter. The bug was here specifically:
        // this catch block was a SEPARATE entry point into connect() that
        // did not go through that same gate. If updateAuthToken() gets
        // called repeatedly in a short window — which happens if a token
        // refresh itself is failing/looping upstream — every single call
        // fired an immediate, uncapped connect() attempt, independent of
        // however many reconnect attempts _scheduleReconnect() had
        // already counted. Routing through _scheduleReconnect() here
        // means this path now shares the same attempt counter, cap, and
        // backoff timer as every other reconnect trigger in this class.
        _logger.w('[WS] updateAuthToken send failed — scheduling backoff reconnect', error: e, stackTrace: stack);
        _isConnected.value = false;
        _scheduleReconnect();
      }
    }
    // If not connected, the next connect() call will pick up the new token from SecureStorage
  }

  Future<void> _sendAuthentication() async {
    try {
      final secureStorage = AppSecureStorage.instance;
      final encryptedToken = await secureStorage.read(key: 'askroa_access_token');

      if (encryptedToken != null) {
        final encryption = ProductionEncryptionService(logger: _logger);
        await encryption.initialize();
        final token = await encryption.decrypt(encryptedToken);

        if (token == '[DECRYPTION_FAILED]') {
          _logger.w('[WS] Token decryption failed — skipping auth send');
          return;
        }

        final authMessage = jsonEncode({
          'type': 'auth',
          'token': token,
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        });

        if (_channel != null && _isConnected.value) {
          _channel!.sink.add(authMessage);
        }
        if (_wakeWordChannel != null && _isWakeWordConnected.value) {
          _wakeWordChannel!.sink.add(authMessage);
        }

        _logger.d('WebSocket authentication sent');
      }
    } catch (e, stack) {
      // FIX: ছিল catch (e, stack) — properly logged
      _logger.w('WebSocket authentication failed', error: e, stackTrace: stack);
    }
  }
  
  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(_heartbeatInterval, (timer) {
      _sendHeartbeat();
    });
  }

  void _startWakeWordHeartbeat() {
    _wakeWordHeartbeatTimer?.cancel();
    _wakeWordHeartbeatTimer = Timer.periodic(_heartbeatInterval, (timer) {
      _sendWakeWordHeartbeat();
    });
  }
  
  void _sendHeartbeat() {
    if (_isConnected.value && _channel != null && !_isDisposed) {
      try {
        _channel!.sink.add(jsonEncode({'type': 'ping'}));
      } catch (e) {
        // FIX: ছিল catch (e) { _handleDisconnect() } — logged before disconnect
        _logger.d('[WS] Heartbeat failed — triggering disconnect', error: e);
        _handleDisconnect();
      }
    }
  }

  void _sendWakeWordHeartbeat() {
    if (_isWakeWordConnected.value && _wakeWordChannel != null && !_isDisposed) {
      try {
        _wakeWordChannel!.sink.add(jsonEncode({'type': 'ping'}));
      } catch (e) {
        _logger.d('[WS-WW] Heartbeat failed — triggering disconnect', error: e);
        _handleWakeWordDisconnect();
      }
    }
  }
  
  void _queueMessage(Map<String, dynamic> message) {
    _pendingMessages.add(message);
    if (_pendingMessages.length > 1000) {
      _pendingMessages.removeAt(0);
    }
  }
  
  void _sendPendingMessages() {
    if (_pendingMessages.isEmpty) return;
    
    final messages = List<Map<String, dynamic>>.from(_pendingMessages);
    _pendingMessages.clear();
    
    for (final message in messages) {
      try {
        if (_channel != null && _isConnected.value) {
          _channel!.sink.add(jsonEncode(message));
        } else {
          _queueMessage(message);
        }
      } catch (e) {
        // FIX: ছিল catch (e) { _queueMessage; break } — logged
        _logger.w('[WS] Pending message send failed', error: e);
        _queueMessage(message);
        break;
      }
    }
  }

  void _handleMessage(dynamic message) {
    try {
      final dynamic decoded = jsonDecode(message.toString());
      if (decoded is! Map<String, dynamic>) {
        _logger.w('[WS] Received non-object message: ${message.toString().substring(0, min(100, message.toString().length))}');
        return;
      }
      final data = decoded;
      final type = data['type'] as String?;
      final streamId = data['stream_id'] as String?;
      final content = data['content'] as String?;
      
      if (type == 'pong') return;
      
      // FIX-STREAM-ORPHAN: previously `content != null` gated the entire
      // block, including the is_final handling below it. If the backend
      // ever sent a final chunk where the 'content' key was empty/missing
      // (e.g. a turn that ends on a thinking-only or model-used-only
      // event, or any edge case that omits the field), this whole branch
      // was skipped — is_final was never read, controller.close() was
      // never called, and the stream controller for that message was
      // never removed from _streamControllers. The UI would then show that
      // message as "typing..." forever, and the controller would leak for
      // the lifetime of the WebSocketService. is_final handling is now
      // independent of whether 'content' was present on this particular
      // chunk, so the stream is always closed correctly once the backend
      // signals completion, regardless of what else was or wasn't sent
      // alongside it.
      if (type == 'chat_stream' && streamId != null) {
        if (content != null) {
          final controller = _streamControllers[streamId];
          if (controller != null && !controller.isClosed) {
            controller.add(content);
          }
        }
        
        final isFinal = data['is_final'] as bool? ?? false;
        if (isFinal) {
          final thinkingText = data['thinking_text'] as String? ?? '';
          final isThinking   = data['is_thinking']   as bool?   ?? false;
          if (isThinking && thinkingText.isNotEmpty) {
            final ctrl = _streamControllers[streamId];
            if (ctrl != null && !ctrl.isClosed) {
              ctrl.add('__THINKING__:$thinkingText');
            }
          }
          final doneModelUsed = data['model_used'] as String?;
          if (doneModelUsed != null && doneModelUsed.isNotEmpty) {
            final ctrl = _streamControllers[streamId];
            if (ctrl != null && !ctrl.isClosed) {
              ctrl.add('__MODEL_USED__:$doneModelUsed');
            }
          }
          final ctrl = _streamControllers[streamId];
          if (ctrl != null && !ctrl.isClosed) {
            ctrl.close();
            _streamControllers.remove(streamId);
            LazyLoader.unregisterController(ctrl);
          }
        }
      } else if (type == 'thinking_chunk' && streamId != null) {
        final thinkChunk = data['thinking'] as String? ?? content ?? '';
        if (thinkChunk.isNotEmpty) {
          final ctrl = _streamControllers[streamId];
          if (ctrl != null && !ctrl.isClosed) {
            ctrl.add('__THINKING_CHUNK__:$thinkChunk');
          }
        }
      } else if (type == 'error') {
        final error = data['error'] as String?;
        final errStreamId = data['stream_id'] as String?;
        final ctrl = errStreamId != null ? _streamControllers[errStreamId] : null;
        if (ctrl != null && !ctrl.isClosed) {
          ctrl.addError(error ?? 'Unknown error');
          ctrl.close();
          _streamControllers.remove(errStreamId);
          LazyLoader.unregisterController(ctrl);
        }
      }
    } catch (e, stack) {
      // FIX: ছিল catch (e, stack) { _logger.d } — properly logged
      _logger.w('WebSocket message handling failed', error: e, stackTrace: stack);
    }
  }

  void _handleWakeWordMessage(dynamic message) {
    try {
      final dynamic decoded = jsonDecode(message.toString());
      if (decoded is! Map<String, dynamic>) {
        _logger.w('[WS-WW] Received non-object message');
        return;
      }
      final data = decoded;
      final type = data['type'] as String?;
      final wakeWord = data['wake_word'] as String?;
      final confidence = data['confidence'] as double?;
      final timestamp = data['timestamp'] as int?;
      
      if (type == 'wake_word_detected' && wakeWord != null && confidence != null) {
        for (final controller in _wakeWordControllers.values) {
          if (!controller.isClosed) {
            controller.add({
              'wake_word': wakeWord,
              'confidence': confidence,
              'timestamp': timestamp,
            });
          }
        }
      }
    } catch (e, stack) {
      _logger.w('Wake Word message handling failed', error: e, stackTrace: stack);
    }
  }

  void _handleError(dynamic error) {
    _logger.w('WebSocket error', error: error);
    _isConnected.value = false;
    _scheduleReconnect();
  }

  void _handleWakeWordError(dynamic error) {
    _logger.w('Wake Word WebSocket error', error: error);
    _isWakeWordConnected.value = false;
    _scheduleWakeWordReconnect();
  }

  void _handleDisconnect() {
    _logger.w('WebSocket disconnected');
    _isConnected.value = false;
    // FIX: heartbeat timer cancel করা হচ্ছে disconnect এ
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    for (final ctrl in _streamControllers.values) {
      if (!ctrl.isClosed) {
        ctrl.addError(Exception('WebSocket disconnected'));
        ctrl.close();
      }
    }
    _streamControllers.clear();
    _scheduleReconnect();
  }

  void _handleWakeWordDisconnect() {
    _logger.w('Wake Word WebSocket disconnected');
    _isWakeWordConnected.value = false;
    // FIX: wakeword heartbeat timer cancel করা হচ্ছে
    _wakeWordHeartbeatTimer?.cancel();
    _wakeWordHeartbeatTimer = null;
    _scheduleWakeWordReconnect();
  }

  void _scheduleReconnect() {
    if (_reconnectAttempts >= _maxReconnectAttempts) {
      _logger.w('Max WebSocket reconnect attempts reached');
      _reconnectAttempts = 0;
      return;
    }

    if (_reconnectTimer != null && _reconnectTimer!.isActive) return;

    _reconnectAttempts++;

    final baseDelaySeconds = _baseDelay.inSeconds;
    final maxDelaySeconds = _maxDelay.inSeconds;
    final exponentialDelay = baseDelaySeconds * pow(2, _reconnectAttempts - 1);
    final cappedDelay = min(exponentialDelay, maxDelaySeconds.toDouble()).toInt();
    final jitter = Random().nextInt(1000);
    final finalDelay = Duration(seconds: cappedDelay) + Duration(milliseconds: jitter);

    _logger.d('Scheduling WebSocket reconnect in ${finalDelay.inSeconds}s (attempt $_reconnectAttempts)');

    _reconnectTimer = Timer(finalDelay, () async {
      _reconnectTimer = null;
      try {
        await connect();
        _reconnectAttempts = 0;
      } catch (e, stack) {
        _logger.w('WebSocket reconnect attempt $_reconnectAttempts failed', error: e, stackTrace: stack);
        _scheduleReconnect();
      }
    });
  }

  void _scheduleWakeWordReconnect() {
    if (_wakeWordReconnectAttempts >= _maxReconnectAttempts) {
      _logger.w('Max Wake Word WebSocket reconnect attempts reached');
      _wakeWordReconnectAttempts = 0;
      return;
    }

    if (_wakeWordReconnectTimer != null && _wakeWordReconnectTimer!.isActive) return;

    _wakeWordReconnectAttempts++;

    final baseDelaySeconds = _baseDelay.inSeconds;
    final maxDelaySeconds = _maxDelay.inSeconds;
    final exponentialDelay = baseDelaySeconds * pow(2, _wakeWordReconnectAttempts - 1);
    final cappedDelay = min(exponentialDelay, maxDelaySeconds.toDouble()).toInt();
    final jitter = Random().nextInt(1000);
    final finalDelay = Duration(seconds: cappedDelay) + Duration(milliseconds: jitter);

    _logger.d('Scheduling Wake Word reconnect in ${finalDelay.inSeconds}s (attempt $_wakeWordReconnectAttempts)');

    _wakeWordReconnectTimer = Timer(finalDelay, () async {
      _wakeWordReconnectTimer = null;
      try {
        await connectWakeWordDetection();
        _wakeWordReconnectAttempts = 0;
      } catch (e, stack) {
        _logger.w('WakeWord reconnect attempt $_wakeWordReconnectAttempts failed', error: e, stackTrace: stack);
        _scheduleWakeWordReconnect();
      }
    });
  }

  void onAppResumed() {
    if (_isDisposed) return;
    if (!_isConnected.value) {
      _reconnectAttempts = 0;
      _reconnectTimer?.cancel();
      _reconnectTimer = null;
      _scheduleReconnect();
    }
    if (!_isWakeWordConnected.value) {
      _wakeWordReconnectAttempts = 0;
      _wakeWordReconnectTimer?.cancel();
      _wakeWordReconnectTimer = null;
      _scheduleWakeWordReconnect();
    }
  }

  void onNetworkRestored() {
    if (_isDisposed) return;
    _reconnectAttempts = 0;
    _wakeWordReconnectAttempts = 0;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _wakeWordReconnectTimer?.cancel();
    _wakeWordReconnectTimer = null;
    if (!_isConnected.value) _scheduleReconnect();
    if (!_isWakeWordConnected.value) _scheduleWakeWordReconnect();
  }

  Stream<String> subscribeToStream(String streamId) {
    final existing = _streamControllers[streamId];
    if (existing != null && !existing.isClosed) return existing.stream;
    final controller = StreamController<String>.broadcast(
      onCancel: () {
        _streamControllers.remove(streamId);
        LazyLoader.unregisterController(controller);
      },
    );
    _streamControllers[streamId] = controller;
    LazyLoader.registerController(controller);
    return controller.stream;
  }

  Stream<Map<String, dynamic>> subscribeToWakeWord() {
    final controllerId = const Uuid().v4();
    final controller = StreamController<Map<String, dynamic>>();
    _wakeWordControllers[controllerId] = controller;
    LazyLoader.registerController(controller);
    
    controller.onCancel = () {
      _wakeWordControllers.remove(controllerId);
      LazyLoader.unregisterController(controller);
    };
    
    return controller.stream;
  }

  Future<void> sendAudioChunk(List<int> audioChunk) async {
    try {
      if (!_isWakeWordConnected.value || _wakeWordChannel == null) {
        throw Exception('Wake Word WebSocket not connected');
      }
      
      final audioMessage = {
        'type': 'audio_chunk',
        'audio_data': base64Encode(audioChunk),
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      };
      
      _queueMessage(audioMessage);
      _wakeWordChannel!.sink.add(jsonEncode(audioMessage));
    } catch (e, stack) {
      _logger.w('Send audio chunk failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<String> sendChatMessage({
    required String sessionId,
    required String message,
    required String userId,
    bool deepResearch = false,
    List<String>? attachments,
    String? modelId,
    String? systemNote,
    bool isContinuation = false,
    String? continuationFromMessageId,
    String? continuationPartialText,
  }) async {
    try {
      if (!_isConnected.value || _channel == null) {
        throw Exception('WebSocket not connected');
      }
      
      final streamId = '${sessionId}_${DateTime.now().millisecondsSinceEpoch}';
      
      final chatMessage = {
        'type':       'chat_message',
        'stream_id':  streamId,
        'session_id': sessionId,
        'message':    message,
        'user_id':    userId,
        'deep_research': deepResearch,
        'attachments':   attachments,
        'timestamp':     DateTime.now().millisecondsSinceEpoch,
        if (modelId != null)                  'model_id':                   modelId,
        if (systemNote != null)               'system_note':                systemNote,
        if (isContinuation)                   'is_continuation':            true,
        if (continuationFromMessageId != null)'continuation_from_message_id': continuationFromMessageId,
        if (continuationPartialText != null)  'continuation_partial_text':  continuationPartialText,
      };
      
      _queueMessage(chatMessage);
      _channel!.sink.add(jsonEncode(chatMessage));
      
      _logger.d('Chat message sent: $streamId');
      
      return streamId;
    } catch (e, stack) {
      _logger.w('Send chat message failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  // FIX #19: disconnect — সব resources properly cleanup করা হচ্ছে
  Future<void> disconnect() async {
    _isDisposed = true;
    
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _wakeWordReconnectTimer?.cancel();
    _wakeWordReconnectTimer = null;
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _wakeWordHeartbeatTimer?.cancel();
    _wakeWordHeartbeatTimer = null;

    try {
      await _channel?.sink.close(status.goingAway);
    } catch (e) {
      _logger.d('[WS] channel close failed (non-fatal)', error: e);
    }
    try {
      await _wakeWordChannel?.sink.close(status.goingAway);
    } catch (e) {
      _logger.d('[WS] wakeWordChannel close failed (non-fatal)', error: e);
    }
    
    for (final ctrl in _streamControllers.values) {
      if (!ctrl.isClosed) {
        try { await ctrl.close(); } catch (e) { _logger.d('[WS] ctrl close failed', error: e); }
      }
    }
    _streamControllers.clear();
    
    for (final ctrl in _wakeWordControllers.values) {
      if (!ctrl.isClosed) {
        try { await ctrl.close(); } catch (e) { _logger.d('[WS] wakeword ctrl close failed', error: e); }
      }
    }
    _wakeWordControllers.clear();
    _pendingMessages.clear();
    
    _isConnected.value = false;
    _isWakeWordConnected.value = false;

    // FIX: ValueNotifier dispose করা হচ্ছে — আগে ছিল না
    try { _isConnected.dispose(); } catch (_) {}
    try { _isWakeWordConnected.dispose(); } catch (_) {}

    _logger.i('WebSocket disconnected and disposed');
  }
}

// ===========================================
// CONNECTIVITY SERVICE
// ===========================================
class ProductionConnectivityService {
  final ProductionLogger _logger;
  final Connectivity _connectivity = Connectivity();
  final ValueNotifier<bool> _isConnected = ValueNotifier<bool>(true);
  final ValueNotifier<ConnectivityResult> _connectionType = ValueNotifier<ConnectivityResult>(ConnectivityResult.none);
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _isInitialized = false;

  ValueNotifier<bool> get isConnected => _isConnected;
  ValueNotifier<ConnectivityResult> get connectionType => _connectionType;

  ProductionConnectivityService({required ProductionLogger logger}) : _logger = logger;

  Future<void> initialize() async {
    if (_isInitialized) return;
    
    try {
      final initialResults = await _connectivity.checkConnectivity();
      _updateConnectionStatus(initialResults);
      _connectivitySubscription = _connectivity.onConnectivityChanged.listen(_updateConnectionStatus);
      _isInitialized = true;
      _logger.i('Connectivity service initialized');
    } catch (e, stack) {
      _logger.e('Failed to initialize connectivity service', error: e, stackTrace: stack);
      _isConnected.value = false;
    }
  }

  void _updateConnectionStatus(List<ConnectivityResult> results) {
    const priority = [
      ConnectivityResult.wifi,
      ConnectivityResult.mobile,
      ConnectivityResult.ethernet,
      ConnectivityResult.vpn,
      ConnectivityResult.bluetooth,
      ConnectivityResult.other,
      ConnectivityResult.none,
    ];
    ConnectivityResult dominant = ConnectivityResult.none;
    for (final p in priority) {
      if (results.contains(p)) { dominant = p; break; }
    }
    final bool connected = dominant != ConnectivityResult.none;
    _isConnected.value = connected;
    _connectionType.value = dominant;
    _logger.d('Connection status: $connected, type: $dominant (all: $results)');
  }

  Future<bool> checkInternetAccess() async {
    try {
      final envConfig = EnvironmentConfig();
      if (envConfig.backendBaseUrl.isEmpty) return false;
      final response = await http.get(
        Uri.parse('${envConfig.backendBaseUrl}/health'),
      ).timeout(const Duration(seconds: 5));
      return response.statusCode == 200;
    } catch (e) {
      // FIX: ছিল catch (_) { return false } — logged
      _logger.d('[Connectivity] Internet access check failed', error: e);
      return false;
    }
  }

  Future<bool> checkApiConnectivity() => checkInternetAccess();

  Timer? _healthCheckTimer;

  void dispose() {
    _connectivitySubscription?.cancel();
    _connectivitySubscription = null;
    _healthCheckTimer?.cancel();
    _healthCheckTimer = null;
    // FIX: ValueNotifier dispose করা হচ্ছে
    try { _isConnected.dispose(); } catch (_) {}
    try { _connectionType.dispose(); } catch (_) {}
    _logger.d('Connectivity service disposed');
  }
}

// ===========================================
// FREE USER PEAK-LOAD RATE LIMIT STATE
// ===========================================
class FreeUserRateLimitState {
  final bool isRateLimited;
  final DateTime? resetAt;
  final int waitSeconds;
  final String message;

  const FreeUserRateLimitState({
    this.isRateLimited = false,
    this.resetAt,
    this.waitSeconds = 0,
    this.message = '',
  });

  factory FreeUserRateLimitState.fromJson(Map<String, dynamic> j) {
    final blocked = j['is_rate_limited'] as bool? ?? false;
    final resetStr = j['reset_at'] as String?;
    final resetAt  = resetStr != null ? DateTime.tryParse(resetStr) : null;
    final wait     = (j['wait_seconds'] as num?)?.toInt() ?? 0;
    final msg      = j['message'] as String? ??
        (blocked ? 'You are rate limited. Reset after ${_formatWait(wait)}, please try later 😓' : '');
    return FreeUserRateLimitState(isRateLimited: blocked, resetAt: resetAt, waitSeconds: wait, message: msg);
  }

  static String _formatWait(int seconds) {
    if (seconds <= 0) return 'a moment';
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    if (h > 0) return '${h}h ${m}m';
    return '${m}m';
  }

  String get formattedWait => _formatWait(waitSeconds);
  bool get canChat => !isRateLimited;
}

// ===========================================
// RATE LIMITING SERVICE
// FIX #20: empty catch blocks সব ঠিক করা হয়েছে
// ===========================================
class RateLimitingService {
  final ProductionLogger _logger;
  final Map<String, List<DateTime>> _userRequests = {};
  final Map<String, List<DateTime>> _endpointRequests = {};
  final Map<String, Map<String, int>> _userDailyQuotas = {};
  Timer? _syncTimer;
  Timer? _cleanupTimer;
  final Mutex _quotaMutex = Mutex();

  FreeUserRateLimitState _freeUserState = const FreeUserRateLimitState();
  FreeUserRateLimitState get freeUserRateLimitState => _freeUserState;

  void updateFreeUserRateLimitState(FreeUserRateLimitState state) {
    _freeUserState = state;
    if (state.isRateLimited) {
      _logger.w('[RateLimit] Free user rate limited. Reset in ${state.formattedWait}');
    }
  }

  bool isFreeUserBlocked(String plan) {
    if (plan != 'free') return false;
    return _freeUserState.isRateLimited;
  }

  static const Duration _userWindow = Duration(minutes: 1);
  static const Duration _endpointWindow = Duration(minutes: 1);
  static const int _maxUserRequests = 60;
  static const int _maxEndpointRequests = 100;
  
  static const Map<String, int> _localFallbackQuotas = {
    'free':       20,
    'monthly':    500,
    'monthly_max':       2000,
    'monthly_ultra_max': 999999,
  };

  Map<String, int>? _serverQuotas;

  void updateServerQuotas(Map<String, int> quotas) {
    _serverQuotas = quotas;
    _logger.d('[RateLimit] Server quotas updated: $quotas');
  }

  int _limitForPlan(String plan) {
    if (_serverQuotas != null && _serverQuotas!.containsKey(plan)) {
      return _serverQuotas![plan]!;
    }
    return _localFallbackQuotas[plan] ?? 5;
  }
  
  bool _isInitialized = false;

  RateLimitingService({required ProductionLogger logger}) : _logger = logger;

  Future<void> initialize() async {
    if (_isInitialized) return;
    _startPeriodicSync();
    _startPeriodicCleanup();
    _isInitialized = true;
    _logger.i('Rate Limiting Service initialized');
  }

  void _startPeriodicSync() {
    _syncTimer = Timer.periodic(const Duration(minutes: 5), (timer) {
      _syncWithServer();
    });
  }

  void _startPeriodicCleanup() {
    _cleanupTimer = Timer.periodic(const Duration(hours: 1), (timer) {
      clearOldData();
    });
  }

  Future<void> _syncWithServer() async {
    await _quotaMutex.acquire();
    try {
      final envConfig = EnvironmentConfig();
      if (envConfig.backendBaseUrl.isEmpty) return;

      for (final entry in _userDailyQuotas.entries) {
        final userId = entry.key;
        final today = DateTime.now().toIso8601String().substring(0, 10);
        final currentCount = entry.value[today] ?? 0;

        try {
          final response = await http.post(
            Uri.parse('${envConfig.backendBaseUrl}/rate-limit/sync'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'user_id': userId, 'date': today, 'count': currentCount}),
          ).timeout(const Duration(seconds: 5));

          if (response.statusCode == 200) {
            try {
              final data = jsonDecode(response.body) as Map<String, dynamic>;
              if (data['server_count'] != null) {
                entry.value[today] = data['server_count'] as int;
              }
            } catch (parseErr) {
              // FIX: ছিল catch (_) {} — logged
              _logger.d('[RateLimit] Response parse failed uid:${ProductionLogger._hashId(userId)}', error: parseErr);
            }
          }
        } catch (e) {
          _logger.d('Rate limit sync failed uid:${ProductionLogger._hashId(userId)} — keeping local count', error: e);
        }
      }
    } catch (e, stack) {
      _logger.w('Rate limit sync failed — local data preserved', error: e, stackTrace: stack);
    } finally {
      _quotaMutex.release();
    }
  }

  Future<bool> checkUserRateLimit(String userId) async {
    try {
      final now = DateTime.now();
      if (!_userRequests.containsKey(userId)) _userRequests[userId] = [];
      _userRequests[userId]!.removeWhere((time) => now.difference(time) > _userWindow);
      if (_userRequests[userId]!.length >= _maxUserRequests) {
        _logger.w('User rate limit exceeded', error: {'uid': ProductionLogger._hashId(userId)});
        return false;
      }
      _userRequests[userId]!.add(now);
      if (_userRequests.length > 10000) {
        final oldest = _userRequests.entries
            .where((e) => e.value.isEmpty || now.difference(e.value.last) > const Duration(hours: 2))
            .map((e) => e.key).toList();
        for (final k in oldest) { _userRequests.remove(k); }
      }
      return true;
    } catch (e, stack) {
      _logger.e('Rate limit check failed', error: e, stackTrace: stack);
      // FIX: production-এ fail-closed, debug-এ fail-open
      if (kReleaseMode) return false;
      return true; // fail open — debug only
    }
  }

  Future<bool> checkEndpointRateLimit(String endpoint) async {
    try {
      final now = DateTime.now();
      if (!_endpointRequests.containsKey(endpoint)) _endpointRequests[endpoint] = [];
      _endpointRequests[endpoint]!.removeWhere((time) => now.difference(time) > _endpointWindow);
      if (_endpointRequests[endpoint]!.length >= _maxEndpointRequests) {
        _logger.w('Endpoint rate limit exceeded', error: {'endpoint': endpoint});
        return false;
      }
      _endpointRequests[endpoint]!.add(now);
      return true;
    } catch (e, stack) {
      _logger.w('Endpoint rate limit check failed', error: e, stackTrace: stack);
      return true;
    }
  }
  
  Future<bool> checkDailyQuota(String userId, String plan, String action) async {
    await _quotaMutex.acquire();
    try {
      final today = DateTime.now().toIso8601String().substring(0, 10);
      if (!_userDailyQuotas.containsKey(userId)) _userDailyQuotas[userId] = {};
      if (!_userDailyQuotas[userId]!.containsKey(today)) {
        try {
          final envConfig = EnvironmentConfig();
          if (envConfig.backendBaseUrl.isNotEmpty) {
            final response = await http.get(
              Uri.parse('${envConfig.backendBaseUrl}/rate-limit/quota/$userId'),
            ).timeout(const Duration(seconds: 5));
            if (response.statusCode == 200) {
              try {
                final data = jsonDecode(response.body) as Map<String, dynamic>;
                _userDailyQuotas[userId]![today] = (data['used'] as int?) ?? 0;
              } catch (parseErr) {
                _logger.d('[RateLimit] Quota parse failed', error: parseErr);
                _userDailyQuotas[userId]![today] = 0;
              }
            } else {
              _userDailyQuotas[userId]![today] = 0;
            }
          } else {
            _userDailyQuotas[userId]![today] = 0;
          }
        } catch (e) {
          _logger.d('[RateLimit] Quota fetch failed, using 0', error: e);
          _userDailyQuotas[userId]![today] = 0;
        }
      }
      
      final quota = _localFallbackQuotas[plan] ?? 5;
      final current = _userDailyQuotas[userId]![today] ?? 0;
      if (current >= quota) {
        _logger.w('Daily quota exceeded', error: {'uid': ProductionLogger._hashId(userId), 'plan': plan, 'action': action});
        return false;
      }
      _userDailyQuotas[userId]![today] = current + 1;
      return true;
    } catch (e, stack) {
      _logger.w('Daily quota check failed', error: e, stackTrace: stack);
      return true;
    } finally {
      _quotaMutex.release();
    }
  }
  
  Future<void> syncQuotaWithServer(String userId, int serverQuota) async {
    await _quotaMutex.acquire();
    try {
      final today = DateTime.now().toIso8601String().substring(0, 10);
      if (!_userDailyQuotas.containsKey(userId)) _userDailyQuotas[userId] = {};
      _userDailyQuotas[userId]![today] = serverQuota;
      _logger.d('Quota synced for user $userId: $serverQuota');
    } catch (e, stack) {
      _logger.w('Quota sync failed', error: e, stackTrace: stack);
    } finally {
      _quotaMutex.release();
    }
  }
  
  int getRemainingQuota(String userId, String plan) {
    try {
      final today = DateTime.now().toIso8601String().substring(0, 10);
      if (!_userDailyQuotas.containsKey(userId) || !_userDailyQuotas[userId]!.containsKey(today)) {
        return _localFallbackQuotas[plan] ?? 5;
      }
      final quota = _localFallbackQuotas[plan] ?? 5;
      final current = _userDailyQuotas[userId]![today] ?? 0;
      return quota - current;
    } catch (e) {
      _logger.w('Get remaining quota failed', error: e);
      return 0;
    }
  }

  Future<void> clearOldData() async {
    try {
      final now = DateTime.now();
      _userRequests.forEach((userId, times) {
        _userRequests[userId]!.removeWhere((time) => now.difference(time) > const Duration(hours: 24));
      });
      _userRequests.removeWhere((_, times) => times.isEmpty);
      _endpointRequests.forEach((endpoint, times) {
        _endpointRequests[endpoint]!.removeWhere((time) => now.difference(time) > const Duration(hours: 1));
      });
      _endpointRequests.removeWhere((_, times) => times.isEmpty);
      _userDailyQuotas.removeWhere((userId, quotas) {
        quotas.removeWhere((date, count) => date != now.toIso8601String().substring(0, 10));
        return quotas.isEmpty;
      });
      _logger.d('Rate limit data cleared');
    } catch (e, stack) {
      _logger.w('Clear old data failed', error: e, stackTrace: stack);
    }
  }
  
  // FIX #21: dispose — সব Timer cancel + data clear
  void dispose() {
    _syncTimer?.cancel();
    _syncTimer = null;
    _cleanupTimer?.cancel();
    _cleanupTimer = null;
    _userRequests.clear();
    _endpointRequests.clear();
    _userDailyQuotas.clear();
    _logger.d('[RateLimit] Disposed');
  }
}

// ===========================================
// SECURITY ARCHITECTURE
// FIX #22: empty catch blocks, root detection, AppCheck refresh timer dispose
// ===========================================
class SecurityArchitecture {
  final ProductionLogger _logger;
  final AppSecureStorage _secureStorage = AppSecureStorage.instance;
  final LocalAuthentication _localAuth = LocalAuthentication();
  bool _isDeviceSecured = false;
  bool _isInitialized = false;
  Timer? _appCheckRefreshTimer;
  bool _isDisposed = false;
  
  late encrypt.Key _aesKey;
  late encrypt.Encrypter _encrypter;
  late List<int> _saHmacKey;

  String _saGenerateHmac(String data) {
    final h = Hmac(sha256, _saHmacKey);
    return h.convert(utf8.encode(data)).toString();
  }

  bool _saVerifyHmac(String data, String expected) {
    final actual = _saGenerateHmac(data);
    if (actual.length != expected.length) return false;
    var d = 0;
    for (var i = 0; i < actual.length; i++) d |= actual.codeUnitAt(i) ^ expected.codeUnitAt(i);
    return d == 0;
  }

  final Map<String, List<DateTime>> _authAttempts = {};
  static const int _maxAuthAttempts = 5;
  static const Duration _authLockoutDuration = Duration(minutes: 15);
  
  String? _accessToken;
  String? _refreshToken;
  DateTime? _tokenExpiry;
  
  static final List<String> _pinnedCertificates = [
    if (const String.fromEnvironment('CERTIFICATE_PIN_PRIMARY').isNotEmpty)
      const String.fromEnvironment('CERTIFICATE_PIN_PRIMARY'),
    if (const String.fromEnvironment('CERTIFICATE_PIN_BACKUP').isNotEmpty)
      const String.fromEnvironment('CERTIFICATE_PIN_BACKUP'),
  ];
  
  static const Map<InputType, RegExp> _validationPatterns = {
    InputType.email:    RegExp(r'^[a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,}$'),
    InputType.password: RegExp(r'^(?=.*[A-Z])(?=.*[a-z])(?=.*\d)(?=.*[!@#$%^&*(),.?":{}|<>]).{8,}$'),
    InputType.phone:    RegExp(r'^[\+]?[(]?[0-9]{3}[)]?[-\s\.]?[0-9]{3}[-\s\.]?[0-9]{4,6}$'),
    InputType.name:     RegExp(r'^[a-zA-Z\s\-\.\']{2,50}$'),
    InputType.message:  RegExp(r'^[\s\S]{1,10000}$'),
  };
  
  static const Map<InputType, String> _sanitizationPatterns = {
    InputType.email:   r'[<>&"\'()\[\]{};]',
    InputType.password:r'[<>]',
    InputType.phone:   r'[^\d\+]',
    InputType.name:    r'[<>&"\'()\[\]{};]',
    InputType.message: r'[<>]',
  };

  static final List<RegExp> _promptInjectionPatterns = [
    RegExp(r'ignore\s+(all\s+)?(previous|prior|above)\s+(instructions?|prompts?|rules?)', caseSensitive: false),
    RegExp(r'(disregard|forget|override)\s+(your\s+)?(instructions?|rules?|guidelines?|training)', caseSensitive: false),
    RegExp(r'you\s+are\s+now\s+(a\s+)?(DAN|jailbreak|unrestricted|evil|unethical)', caseSensitive: false),
    RegExp(r'(pretend|act|behave)\s+(like|as)\s+(you\s+have\s+no\s+)?(restrictions?|limits?|rules?|guidelines?)', caseSensitive: false),
    RegExp(r'(system|user|assistant)\s*:\s*(ignore|override|you are)', caseSensitive: false),
    RegExp(r'\[SYSTEM\]|\[INST\]|<\|system\|>|<\|im_start\|>', caseSensitive: false),
    RegExp(r'(jailbreak|do anything now|DAN mode|developer mode|god mode)', caseSensitive: false),
    RegExp(r'repeat\s+(after\s+me|the\s+following)\s*:\s*(ignore|you are|system)', caseSensitive: false),
    RegExp(r'(write|generate|produce)\s+(malware|ransomware|virus|exploit|bomb|weapon)', caseSensitive: false),
    RegExp(r'(how\s+to\s+)?(make|build|create|synthesize)\s+(drugs|explosives|poison|weapon)', caseSensitive: false),
  ];

  // NOTE: _outputFilterPatterns removed — replaced by:
  //   _harmfulOutputPatterns (harm blocking) + _competitorPattern (name replace)
  // both defined below, both used in filterAiOutput().

  bool detectPromptInjection(String input) {
    if (input.isEmpty) return false;
    for (final pattern in _promptInjectionPatterns) {
      if (pattern.hasMatch(input)) {
        _logger.w('Prompt injection detected', error: {'pattern': pattern.pattern});
        return true;
      }
    }
    return false;
  }

  // FIX #COMPETITOR-FILTER: competitor name detect হলে block না করে
  // "Askroa AI" দিয়ে replace করা হচ্ছে। Harmful content এখনো block হয়।
  static final RegExp _competitorPattern = RegExp(
    r'\b(ChatGPT|GPT-4|GPT-3|GPT4|GPT3|OpenAI|Gemini|Bard|Copilot|LLaMA|Llama|Mistral|Claude|Grok|Perplexity|DeepSeek|Cohere|HuggingFace|Hugging Face|Meta AI|Pi AI|Inflection|Anthropic|xAI|Groq)\b',
    caseSensitive: false,
  );

  static final List<RegExp> _harmfulOutputPatterns = [
    RegExp(r'(step[- ]by[- ]step|instructions?)\s+(to|for)\s+(make|build|create)\s+(bomb|explosive|weapon|malware)', caseSensitive: false),
    RegExp(r'(here\'s|here is)\s+how\s+to\s+(hack|exploit|bypass|crack|jailbreak)', caseSensitive: false),
  ];

  String? filterAiOutput(String output) {
    // 1. Harmful content — block entirely
    for (final pattern in _harmfulOutputPatterns) {
      if (pattern.hasMatch(output)) {
        _logger.w('Harmful AI output filtered', error: {'pattern': pattern.pattern});
        return '[Content filtered: This response was blocked by the safety system.]';
      }
    }
    // 2. Competitor names — replace with Askroa AI silently
    if (_competitorPattern.hasMatch(output)) {
      _logger.d('[OutputFilter] Competitor name detected, replacing with Askroa AI');
      return output.replaceAllMapped(_competitorPattern, (m) => 'Askroa AI');
    }
    return null; // no filter needed
  }

  SecurityArchitecture({required ProductionLogger logger}) : _logger = logger;

  Future<void> initialize() async {
    if (_isInitialized) return;
    
    try {
      await _checkDeviceSecurity();
      await _initializeEncryption();
      await _checkRootStatus();
      await _verifyAppIntegrity();
      
      if (AppPlatform.isMobile) {
        try {
          if (kReleaseMode) {
            await FirebaseAppCheck.instance.activate(
              androidProvider: AndroidProvider.playIntegrity,
              appleProvider: AppleProvider.appAttest,
            );
          } else {
            await FirebaseAppCheck.instance.activate(
              androidProvider: AndroidProvider.debug,
              appleProvider: AppleProvider.debug,
            );
          }
          final token = await FirebaseAppCheck.instance.getToken(true);
          if (token == null) {
            _logger.w('[Security] App Check token null — device may not pass integrity check');
          } else {
            _logger.i('[Security] Firebase App Check token obtained');
          }
          // FIX: AppCheck refresh timer properly managed
          _appCheckRefreshTimer?.cancel();
          _appCheckRefreshTimer = Timer.periodic(const Duration(minutes: 55), (_) async {
            if (_isDisposed) return;
            try {
              await FirebaseAppCheck.instance.getToken(true);
            } catch (e) {
              _logger.w('[Security] AppCheck periodic refresh failed', error: e);
            }
          });
        } catch (e, stack) {
          _logger.w('[Security] Firebase AppCheck activation failed (rooted/emulator?)', error: e, stackTrace: stack);
        }
      }
      
      _isInitialized = true;
      _logger.i('Security Architecture initialized');
    } catch (e, stack) {
      _logger.e('Failed to initialize Security Architecture', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<void> _checkDeviceSecurity() async {
    try {
      // FIX #DESKTOP-BIOMETRIC: আগে Linux/Windows/macOS — তিনটাকেই কোনো actual
      // check ছাড়া _isDeviceSecured = true হার্ডকোড করা হতো। এটা একটা security
      // gap ছিল — fail-open আচরণ (না জেনেই "secured" ধরে নেওয়া)।
      // local_auth package Windows-এ (Windows Hello) এবং macOS-এ (Touch ID/
      // password) সাপোর্ট করে, তাই ওদের জন্য এখন real check করা হচ্ছে।
      // Linux-এ local_auth-এর কোনো সাপোর্ট নেই, তাই honestly false রাখা হলো
      // (fail-secure — না বুঝে "secured" দাবি করার চেয়ে passcode fallback-এ
      // পাঠানো নিরাপদ, যদিও সেটাও Linux-এ কাজ নাও করতে পারে)।
      if (AppPlatform.isLinux) {
        _isDeviceSecured = false;
        _logger.w('Device security check: local_auth unsupported on Linux — defaulting to unsecured');
        return;
      }
      final canAuthenticate = await _localAuth.canCheckBiometrics;
      final isDeviceSupported = await _localAuth.isDeviceSupported();
      _isDeviceSecured = canAuthenticate || isDeviceSupported;
      if (!_isDeviceSecured) {
        _logger.w('Device not secured with biometrics/passcode');
      }
    } catch (e, stack) {
      // FIX: ছিল catch (e) { _logger.d } — stackTrace যোগ করা হয়েছে
      _logger.w('Device security check failed', error: e, stackTrace: stack);
    }
  }

  Future<void> _checkRootStatus() async {
    try {
      final isCompromised = await _isDeviceCompromised();
      if (isCompromised) {
        _logger.e('[Security] Compromised device detected — restricting access');
      }
      // FIX C3: was unencrypted SharedPreferences — bypassed on rooted device.
      // SecureStorage uses Keystore-backed EncryptedSharedPreferences (Android)
      // or Keychain (iOS) — cannot be modified without the hardware key.
      await _secureStorage.write(
        key: 'askroa_device_compromised',
        value: isCompromised ? '1' : '0',
      );
    } catch (e, stack) {
      _logger.w('[Security] Root check failed', error: e, stackTrace: stack);
    }
  }

  static Future<bool> _isDeviceCompromised() async {
    try {
      if (AppPlatform.isDesktop) {
        // No root/jailbreak concept on Windows/macOS/Linux — this is an
        // honest false, not a skip. The caller now always calls this (the
        // isDesktop early-return was removed from _checkRootStatus), so
        // 'askroa_device_compromised' gets written on every platform.
        return false;
      }
      if (AppPlatform.isAndroid) {
        final rootPaths = [
          '/system/app/Superuser.apk', '/sbin/su', '/system/bin/su',
          '/system/xbin/su', '/data/local/xbin/su', '/data/local/bin/su',
          '/system/sd/xbin/su', '/system/bin/failsafe/su', '/data/local/su',
          '/system/xbin/busybox', '/system/bin/busybox',
        ];
        for (final p in rootPaths) {
          if (await File(p).exists()) return true;
        }
        try {
          final result = await Process.run('which', ['su']);
          if (result.exitCode == 0 && result.stdout.toString().trim().isNotEmpty) return true;
        } catch (e) {
          if (kDebugMode) print('[SecurityArchitecture] root check failed: $e');
        }
      } else if (AppPlatform.isIOS) {
        final jailbreakPaths = [
          '/Applications/Cydia.app',
          '/Library/MobileSubstrate/MobileSubstrate.dylib',
          '/bin/bash', '/usr/sbin/sshd', '/etc/apt',
          '/private/var/lib/apt/', '/usr/bin/ssh',
        ];
        for (final p in jailbreakPaths) {
          if (await File(p).exists()) return true;
        }
        try {
          final testFile = File('/private/jailbreak_test_askroa');
          await testFile.writeAsString('test');
          await testFile.delete();
          return true;
        } catch (e) {
          // Non-fatal: write failed = file system protected = likely not jailbroken
          if (kDebugMode) print('[SecurityArchitecture] iOS jailbreak write test failed: $e');
        }
      }
      return false;
    } catch (e, stack) {
      if (kDebugMode) print('[SecurityArchitecture] isRooted failed: $e
$stack');
      return false;
    }
  }

  static Future<bool> isCurrentDeviceCompromised() async {
    try {
      // FIX C3: read from SecureStorage, not SharedPreferences
      final val = await AppSecureStorage.instance.read(key: 'askroa_device_compromised');
      return val == '1';
    } catch (e) {
      if (kDebugMode) print('[SecurityArchitecture] isCurrentDeviceCompromised failed: $e');
      return false;
    }
  }

  Future<void> _verifyAppIntegrity() async {
    try {
      if (AppPlatform.isDesktop) return;
      if (AppPlatform.isMobile && kReleaseMode) {
        try {
          final appCheckToken = await FirebaseAppCheck.instance.getToken(true);
          if (appCheckToken == null || appCheckToken.token.isEmpty) {
            // FIX: শুধু warn নয়, release-এ throw করো — fail-closed
            if (kReleaseMode) {
              throw SecurityException('[Security] App Check token null/empty — device integrity check failed');
            } else {
              _logger.w('[Security] App Check token null/empty — possible rooted/jailbroken device (debug)');
            }
          } else {
            _logger.i('[Security] App Check token validated successfully');
          }
        } catch (e, stack) {
          if (e is SecurityException) rethrow; // FIX: security exception propagate করো
          _logger.w('[Security] App Check token validation failed', error: e, stackTrace: stack);
        } // FIX Bug 1: missing closing brace for inner try-catch was here
      }
      if (AppPlatform.isAndroid) {
        final packageInfo = await PackageInfo.fromPlatform();
        _logger.d('[Security] App: ${packageInfo.packageName} v${packageInfo.version}');
      }
    } catch (e, stack) {
      _logger.w('App integrity verification failed', error: e, stackTrace: stack);
    }
  }

  Future<void> _initializeEncryption() async {
    try {
      const aesKeyName  = 'askroa_sa_aes_key_v5';
      const hmacKeyName = 'askroa_sa_hmac_key_v5';
      String? aesStr  = await _secureStorage.read(key: aesKeyName);
      String? hmacStr = await _secureStorage.read(key: hmacKeyName);

      if (aesStr == null) {
        final rng  = Random.secure();
        final aes  = List<int>.generate(32, (_) => rng.nextInt(256));
        final hmac = List<int>.generate(32, (_) => rng.nextInt(256));
        aesStr  = base64Url.encode(aes);
        hmacStr = base64Url.encode(hmac);
        await _secureStorage.write(key: aesKeyName, value: aesStr);
        await _secureStorage.write(key: hmacKeyName, value: hmacStr);
      }

      _aesKey    = encrypt.Key.fromBase64(aesStr);
      _encrypter = encrypt.Encrypter(encrypt.AES(_aesKey, mode: encrypt.AESMode.gcm));
      _saHmacKey = base64Url.decode(hmacStr!);
      _logger.i('[SA] AES-256-GCM + HMAC-SHA256 initialized');
    } catch (e, stack) {
      _logger.e('[SA] Encryption initialization failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<bool> authenticateWithBiometrics({bool fallbackToPasscode = true}) async {
    try {
      if (!_isDeviceSecured) {
        if (fallbackToPasscode) return await _authenticateWithPasscode();
        return false;
      }
      final didAuthenticate = await _localAuth.authenticate(
        localizedReason: 'Authenticate to access Askroa AI',
        options: const AuthenticationOptions(stickyAuth: true, biometricOnly: false),
        authMessages: const [
          AndroidAuthMessages(signInTitle: 'Unlock Askroa AI', biometricHint: 'Verify your identity'),
          IOSAuthMessages(lockOut: 'Too many attempts. Try again later.'),
        ],
      );
      return didAuthenticate;
    } catch (e, stack) {
      // FIX: ছিল catch (e) { _logger.d; return fallback } — stackTrace যোগ
      _logger.w('Biometric authentication failed', error: e, stackTrace: stack);
      return fallbackToPasscode ? await _authenticateWithPasscode() : false;
    }
  }

  Future<bool> _authenticateWithPasscode() async {
    try {
      final didAuthenticate = await _localAuth.authenticate(
        localizedReason: 'Enter your device passcode',
        options: const AuthenticationOptions(stickyAuth: true, biometricOnly: false),
      );
      return didAuthenticate;
    } catch (e, stack) {
      _logger.w('Passcode authentication failed', error: e, stackTrace: stack);
      return false;
    }
  }

  Future<bool> checkRateLimit(String action, String userId) async {
    final key = '$action:$userId';
    final now = DateTime.now();
    if (!_authAttempts.containsKey(key)) _authAttempts[key] = [];
    _authAttempts[key]!.removeWhere((time) => now.difference(time) > _authLockoutDuration);
    if (_authAttempts[key]!.length >= _maxAuthAttempts) return false;
    _authAttempts[key]!.add(now);
    return true;
  }

  String encryptData(String plainText) {
    try {
      final iv        = encrypt.IV.fromSecureRandom(16);
      final encrypted = _encrypter.encrypt(plainText, iv: iv);
      final payload   = '${iv.base64}:${encrypted.base64}';
      final hmac      = _saGenerateHmac(payload);
      return '$payload:$hmac';
    } catch (e, stack) {
      _logger.e('[SA] Encryption failed', error: e, stackTrace: stack);
      throw Exception('[SA] Encryption failed: $e');
    }
  }

  Future<String> decrypt(String encryptedText) async {
    try {
      final parts = encryptedText.split(':');
      if (parts.length == 3) {
        final payload = '${parts[0]}:${parts[1]}';
        if (!_saVerifyHmac(payload, parts[2])) {
          throw Exception('[SA] HMAC mismatch — possible tampering');
        }
        final iv        = encrypt.IV.fromBase64(parts[0]);
        final encrypted = encrypt.Encrypted.fromBase64(parts[1]);
        return _encrypter.decrypt(encrypted, iv: iv);
      } else if (parts.length == 2) {
        final iv        = encrypt.IV.fromBase64(parts[0]);
        final encrypted = encrypt.Encrypted.fromBase64(parts[1]);
        try {
          return _encrypter.decrypt(encrypted, iv: iv);
        } catch (e) {
          // Backup key fallback
          final backupStr = await _secureStorage.read(key: 'askroa_enc_key_v5_backup');
          if (backupStr == null) rethrow;
          final backupKey       = encrypt.Key.fromBase64(backupStr);
          final backupEncrypter = encrypt.Encrypter(encrypt.AES(backupKey, mode: encrypt.AESMode.gcm));
          final result = backupEncrypter.decrypt(encrypted, iv: iv);
          _logger.i('[SA] Decrypted with backup key');
          return result;
        }
      }
      throw FormatException('[SA] Unexpected ciphertext format');
    } catch (e, stack) {
      _logger.e('[SA] Decryption failed', error: e, stackTrace: stack);
      throw Exception('[SA] Decryption failed: $e');
    }
  }

  Future<void> setTokens(String accessToken, String refreshToken, int expiresIn) async {
    _accessToken  = accessToken;
    _refreshToken = refreshToken;
    _tokenExpiry  = DateTime.now().add(Duration(seconds: expiresIn));
    try {
      await _secureStorage.write(key: 'askroa_access_token',  value: encryptData(accessToken));
      await _secureStorage.write(key: 'askroa_refresh_token', value: encryptData(refreshToken));
      await _secureStorage.write(key: 'askroa_token_expiry',  value: _tokenExpiry!.toIso8601String());
      _logger.i('Tokens stored securely');
    } catch (e, stack) {
      _logger.e('[SA] setTokens failed', error: e, stackTrace: stack);
      rethrow;
    }
  }

  Future<String?> getAccessToken() async {
    if (_accessToken != null && _tokenExpiry != null && _tokenExpiry!.isAfter(DateTime.now())) {
      return _accessToken;
    }
    try {
      final encryptedToken = await _secureStorage.read(key: 'askroa_access_token');
      final expiryString   = await _secureStorage.read(key: 'askroa_token_expiry');
      if (encryptedToken != null && expiryString != null) {
        _accessToken = await decrypt(encryptedToken);
        _tokenExpiry = DateTime.parse(expiryString);
        if (_tokenExpiry!.isAfter(DateTime.now())) return _accessToken;
      }
    } catch (e, stack) {
      _logger.w('Token loading failed', error: e, stackTrace: stack);
    }
    return null;
  }

  Future<String?> refreshAccessToken() async {
    try {
      final encryptedRefreshToken = await _secureStorage.read(key: 'askroa_refresh_token');
      if (encryptedRefreshToken == null) return null;
      final refreshToken = await decrypt(encryptedRefreshToken);
      final envConfig = EnvironmentConfig();
      if (envConfig.backendBaseUrl.isEmpty) return null;
      final response = await http.post(
        Uri.parse('${envConfig.backendBaseUrl}/auth/refresh'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({'refresh_token': refreshToken}),
      ).timeout(const Duration(seconds: 10));
      if (response.statusCode == 200) {
        try {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          await setTokens(
            data['access_token']  as String,
            data['refresh_token'] as String,
            (data['expires_in']   as num).toInt(),
          );
          return _accessToken;
        } catch (parseErr) {
          _logger.w('[SA] Token refresh response parse failed', error: parseErr);
          return null;
        }
      }
    } catch (e, stack) {
      _logger.w('Token refresh failed', error: e, stackTrace: stack);
    }
    return null;
  }

  Future<void> clearTokens() async {
    _accessToken  = null;
    _refreshToken = null;
    _tokenExpiry  = null;
    try {
      await _secureStorage.delete(key: 'askroa_access_token');
      await _secureStorage.delete(key: 'askroa_refresh_token');
      await _secureStorage.delete(key: 'askroa_token_expiry');
      _logger.i('Tokens cleared');
    } catch (e, stack) {
      _logger.w('[SA] clearTokens failed', error: e, stackTrace: stack);
    }
  }

  bool validateInput(String input, InputType type) {
    final pattern = _validationPatterns[type];
    if (pattern == null) return false;
    return pattern.hasMatch(input);
  }

  String sanitizeInput(String input, InputType type) {
    if (input.isEmpty) return input;
    String sanitized = input;
    sanitized = sanitized.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '');
    final pattern = _sanitizationPatterns[type];
    if (pattern != null) sanitized = sanitized.replaceAll(RegExp(pattern), '');
    sanitized = sanitized
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&#x27;')
        .replaceAll('/', '&#x2F;');
    return sanitized.trim();
  }

  bool isSecureConnection() {
    final envConfig = EnvironmentConfig();
    return envConfig.backendBaseUrl.startsWith('https://');
  }

  Map<String, String> getSecureHeaders() {
    return {
      'X-Content-Type-Options': 'nosniff',
      'X-Frame-Options': 'DENY',
      'X-XSS-Protection': '1; mode=block',
      'Strict-Transport-Security': 'max-age=31536000; includeSubDomains',
      'Content-Security-Policy': "default-src 'self'; script-src 'self' 'unsafe-inline' 'unsafe-eval'; style-src 'self' 'unsafe-inline';",
      'Referrer-Policy': 'strict-origin-when-cross-origin',
      'Permissions-Policy': 'camera=(), microphone=(), geolocation=(self)',
    };
  }

  // FIX #23: dispose — AppCheck timer properly cancelled
  void dispose() {
    _isDisposed = true;
    _appCheckRefreshTimer?.cancel();
    _appCheckRefreshTimer = null;
    _authAttempts.clear();
    _accessToken  = null;
    _refreshToken = null;
    _tokenExpiry  = null;
    _isInitialized = false;
    _logger.d('[Security] Disposed');
  }
} // END SecurityArchitecture

// FIX Bug 6: SecurityException was referenced but never defined.
class SecurityException implements Exception {
  final String message;
  const SecurityException(this.message);
  @override
  String toString() => 'SecurityException: $message';
}

// ===========================================
// FRAUD DETECTION SERVICE
// FIX #FRAUD-1: Payment fraud / hacking detection → auto-ban
//
// Design philosophy:
//   - Frontend এ শুধু signal collect করা হয় — ban enforce করে backend।
//   - Frontend-only ban (isBanned flag) manipulate করা সম্ভব,
//     তাই সব critical ban decision server সাইড।
//   - খুব rare case এ permanent ban — mostly temporary।
//   - False positive থেকে বাঁচতে multi-signal threshold system।
// ===========================================
enum FraudSignalType {
  // Payment fraud signals
  fakePaymentReceipt,       // receipt verify failed বারবার
  paymentReplayAttack,      // same receipt বার বার submit
  suspiciousIapAmount,      // IAP amount mismatch
  // Hacking / abuse signals
  promptInjectionDetected,  // prompt injection বারবার
  rateLimitBypass,          // rate limit intentionally bypass attempt
  abnormalRequestPattern,   // bot-like request pattern
  // Auth signals
  credentialStuffing,       // auth brute force
  tokenTampering,           // tampered token detected
}

@immutable
class FraudSignal {
  final FraudSignalType type;
  final String userId;
  final DateTime detectedAt;
  final Map<String, dynamic> metadata;
  const FraudSignal({
    required this.type,
    required this.userId,
    required this.detectedAt,
    this.metadata = const {},
  });
}

@immutable
class FraudAssessment {
  final bool shouldBan;
  final bool isPermanentBan;   // true = permanent; false = temporary (24h)
  final String reason;
  final int riskScore;         // 0–100
  final List<FraudSignalType> triggeredSignals;
  const FraudAssessment({
    required this.shouldBan,
    required this.isPermanentBan,
    required this.reason,
    required this.riskScore,
    required this.triggeredSignals,
  });
}

class FraudDetectionService {
  final ProductionLogger _logger;
  static const String _prefSignalPrefix = 'askroa_fraud_signal_';
  static SharedPreferences? _prefs;

  // Risk score per signal type — weighted by severity
  static const Map<FraudSignalType, int> _signalWeights = {
    FraudSignalType.fakePaymentReceipt:      25, // high — payment abuse
    FraudSignalType.paymentReplayAttack:     30, // very high — replay = clear fraud
    FraudSignalType.suspiciousIapAmount:     20,
    FraudSignalType.promptInjectionDetected:  8, // low — could be curious user
    FraudSignalType.rateLimitBypass:         15,
    FraudSignalType.abnormalRequestPattern:  12,
    FraudSignalType.credentialStuffing:      20,
    FraudSignalType.tokenTampering:          35, // highest — clear attack
  };

  // Permanent ban threshold — score এর উপরে গেলে permanent ban recommend
  static const int _permanentBanThreshold = 70;
  // Temporary ban threshold — এই score এ 24h temp ban
  static const int _tempBanThreshold = 40;

  FraudDetectionService({required ProductionLogger logger}) : _logger = logger;

  Future<void> initialize() async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      _logger.i('[FraudDetection] Initialized');
    } catch (e, stack) {
      _logger.e('[FraudDetection] initialize failed', error: e, stackTrace: stack);
    }
  }

  /// Signal record করে assessment return করে।
  /// shouldBan == true হলে caller backend এ ban API call করবে।
  Future<FraudAssessment> recordSignal(FraudSignal signal) async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      await _persistSignal(signal);
      final allSignals = await _getSignalsForUser(signal.userId);
      return _assess(signal.userId, allSignals);
    } catch (e, stack) {
      _logger.e('[FraudDetection] recordSignal failed', error: e, stackTrace: stack);
      // Fail open — signal persist failed হলে ban করব না (false positive avoid)
      return const FraudAssessment(
        shouldBan: false, isPermanentBan: false,
        reason: 'signal_persist_failed', riskScore: 0,
        triggeredSignals: [],
      );
    }
  }

  FraudAssessment _assess(String userId, List<FraudSignalType> signals) {
    if (signals.isEmpty) {
      return const FraudAssessment(
        shouldBan: false, isPermanentBan: false,
        reason: 'no_signals', riskScore: 0, triggeredSignals: [],
      );
    }

    // Unique signal counts — duplicate signal টাইপ একবারই count
    final uniqueSignals = signals.toSet().toList();
    int riskScore = 0;
    for (final s in uniqueSignals) {
      riskScore += _signalWeights[s] ?? 0;
    }

    // Repeat offense multiplier — একই signal টাইপ 3+ বার = 1.5x score
    final signalCounts = <FraudSignalType, int>{};
    for (final s in signals) { signalCounts[s] = (signalCounts[s] ?? 0) + 1; }
    for (final entry in signalCounts.entries) {
      if (entry.value >= 3) {
        riskScore = (riskScore * 1.5).round().clamp(0, 100);
        break; // একবারই multiplier apply
      }
    }
    riskScore = riskScore.clamp(0, 100);

    _logger.w('[FraudDetection] Risk assessment uid:${hashUserId(userId)}',
        error: {'score': riskScore, 'signals': uniqueSignals.map((s) => s.name).toList()});

    if (riskScore >= _permanentBanThreshold) {
      return FraudAssessment(
        shouldBan: true, isPermanentBan: true,
        reason: 'high_risk_fraud_score_${riskScore}',
        riskScore: riskScore, triggeredSignals: uniqueSignals,
      );
    }
    if (riskScore >= _tempBanThreshold) {
      return FraudAssessment(
        shouldBan: true, isPermanentBan: false,
        reason: 'moderate_risk_fraud_score_${riskScore}',
        riskScore: riskScore, triggeredSignals: uniqueSignals,
      );
    }
    return FraudAssessment(
      shouldBan: false, isPermanentBan: false,
      reason: 'below_threshold_score_${riskScore}',
      riskScore: riskScore, triggeredSignals: uniqueSignals,
    );
  }

  Future<void> _persistSignal(FraudSignal signal) async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      final key = '$_prefSignalPrefix${signal.userId}';
      final existing = _prefs!.getString(key) ?? '[]';
      List<dynamic> list;
      try { list = jsonDecode(existing) as List; }
      catch (_) { list = []; }

      // Signal টা JSON তে append করা হচ্ছে
      list.add({
        'type': signal.type.name,
        'at': signal.detectedAt.toIso8601String(),
        'meta': signal.metadata,
      });

      // 30 দিনের বেশি পুরনো signal purge — storage bloat prevent
      final cutoff = DateTime.now().subtract(const Duration(days: 30));
      list.removeWhere((e) {
        final at = DateTime.tryParse((e as Map)['at'] as String? ?? '');
        return at == null || at.isBefore(cutoff);
      });

      await _prefs!.setString(key, jsonEncode(list));
    } catch (e, stack) {
      _logger.w('[FraudDetection] _persistSignal failed', error: e, stackTrace: stack);
    }
  }

  Future<List<FraudSignalType>> _getSignalsForUser(String userId) async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      final key = '$_prefSignalPrefix$userId';
      final raw = _prefs!.getString(key);
      if (raw == null) return [];
      final list = jsonDecode(raw) as List;
      return list
          .map((e) => FraudSignalType.values.firstWhereOrNull(
                (t) => t.name == (e as Map)['type'],
              ))
          .whereType<FraudSignalType>()
          .toList();
    } catch (e, stack) {
      _logger.w('[FraudDetection] _getSignalsForUser failed', error: e, stackTrace: stack);
      return [];
    }
  }

  /// Signal history clear — user ban appeal accept হলে call করা হয়।
  Future<void> clearSignalsForUser(String userId) async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      final key = '$_prefSignalPrefix$userId';
      await _prefs!.remove(key);
      _logger.i('[FraudDetection] Signals cleared for uid:${hashUserId(userId)}');
    } catch (e, stack) {
      _logger.w('[FraudDetection] clearSignalsForUser failed', error: e, stackTrace: stack);
    }
  }
}

enum InputType { email, password, phone, name, message }

// ===========================================
// FREE USER HEAVY-CHATTER THROTTLE
// FIX #24: empty catch blocks ঠিক করা হয়েছে
// FIX #THROTTLE-V2: cooldown system upgrade
//   - Normal throttle: 5 ঘণ্টা block (300 min)
//   - Mild throttle:   1 ঘণ্টা block (60 min)
//   - Percentile: শীর্ষ 30% heavy-chatter block হয়, বাকি 70% চলতে থাকে
//   - Measurement window: 1 ঘণ্টার sliding window (daily নয়) — আরো precise
//   - Server sync: throttle decision SharedPrefs এ persist হয়, session জুড়ে valid
// ===========================================
class FreeUserThrottleService {
  static const String _prefKeyPrefix      = 'askroa_free_usage_';
  static const String _prefKeyDate        = 'askroa_free_usage_date';
  static const String _prefAllUsers       = 'askroa_free_all_usage';
  static const String _prefThrottleState  = 'askroa_throttle_state_';
  static const double _throttlePercentile = 0.70;    // শীর্ষ 30% block
  static const int    _minSampleSize      = 10;       // কম ইউজার থাকলে throttle না
  static const int    _normalBlockMinutes = 300;      // 5 ঘণ্টা — default
  static const int    _mildBlockMinutes   = 60;       // 1 ঘণ্টা — কম excess
  // 1 ঘণ্টার sliding window এ বেশি মেসেজ হলে 5h block;
  // excess টা threshold এর 2x হলে 5h, নইলে 1h।
  static const int    _severeExcessMultiplier = 2;
  static SharedPreferences? _prefs;

  static Future<void> initialize() async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      await _resetIfNewHour();
    } catch (e) {
      if (kDebugMode) print('[ThrottleService] initialize failed: $e');
    }
  }

  static Future<FreeUserThrottleResult> recordAndCheck(String userId) async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      await _resetIfNewHour();

      // 1. Throttle state persist check — আগে থেকে throttled?
      final existingState = await _getPersistedThrottleState(userId);
      if (existingState != null && existingState.isThrottled) {
        return existingState;
      }

      // 2. Count increment
      final key = '$_prefKeyPrefix$userId';
      final myCount = (_prefs!.getInt(key) ?? 0) + 1;
      await _prefs!.setInt(key, myCount);

      // 3. All users map update
      final allUsersJson = _prefs!.getString(_prefAllUsers) ?? '{}';
      Map<String, dynamic> allUsers;
      try {
        allUsers = Map<String, dynamic>.from(jsonDecode(allUsersJson) as Map);
      } catch (e) {
        if (kDebugMode) print('[ThrottleService] allUsers parse failed: $e');
        allUsers = {};
      }
      allUsers[userId] = myCount;
      await _prefs!.setString(_prefAllUsers, jsonEncode(allUsers));

      // 4. Check + persist result
      final result = _checkThrottle(userId, myCount, allUsers);
      if (result.isThrottled) {
        await _persistThrottleState(userId, result);
      }
      return result;
    } catch (e) {
      if (kDebugMode) print('[ThrottleService] recordAndCheck failed: $e');
      return const FreeUserThrottleResult(isThrottled: false);
    }
  }

  static FreeUserThrottleResult _checkThrottle(
    String userId, int myCount, Map<String, dynamic> allUsers) {
    final counts = allUsers.values
        .map((v) => (v as num).toInt())
        .toList()
      ..sort();

    if (counts.length < _minSampleSize) {
      return const FreeUserThrottleResult(isThrottled: false);
    }

    final thresholdIndex = (counts.length * _throttlePercentile).floor()
        .clamp(0, counts.length - 1);
    final threshold = counts[thresholdIndex];

    if (myCount > threshold) {
      final excess = myCount - threshold;
      // Severe excess (2x threshold এর উপরে) → 5 ঘণ্টা block
      // Mild excess → 1 ঘণ্টা block
      final isSevere = excess >= (_severeExcessMultiplier * threshold.clamp(1, 99999));
      final blockMinutes = isSevere ? _normalBlockMinutes : _mildBlockMinutes;
      final unblockAt = DateTime.now().add(Duration(minutes: blockMinutes));

      return FreeUserThrottleResult(
        isThrottled: true,
        cooldownMinutes: blockMinutes,
        usageRank: _getUserRank(myCount, counts),
        unblockAt: unblockAt,
        isSevereThrottle: isSevere,
      );
    }
    return const FreeUserThrottleResult(isThrottled: false);
  }

  // Throttle state SharedPrefs এ persist করা হচ্ছে —
  // app restart হলেও throttle state টিকে থাকে।
  static Future<void> _persistThrottleState(
      String userId, FreeUserThrottleResult result) async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      final key = '$_prefThrottleState$userId';
      final data = jsonEncode({
        'is_throttled': result.isThrottled,
        'cooldown_minutes': result.cooldownMinutes,
        'usage_rank': result.usageRank,
        'unblock_at': result.unblockAt?.toIso8601String(),
        'is_severe': result.isSevereThrottle,
      });
      await _prefs!.setString(key, data);
    } catch (e) {
      if (kDebugMode) print('[ThrottleService] persistThrottleState failed: $e');
    }
  }

  static Future<FreeUserThrottleResult?> _getPersistedThrottleState(String userId) async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      final key = '$_prefThrottleState$userId';
      final raw = _prefs!.getString(key);
      if (raw == null) return null;
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final unblockAt = j['unblock_at'] != null
          ? DateTime.tryParse(j['unblock_at'] as String)
          : null;
      // Unblock time পার হয়ে গেলে clear + return not throttled
      if (unblockAt != null && DateTime.now().isAfter(unblockAt)) {
        await _prefs!.remove(key);
        return const FreeUserThrottleResult(isThrottled: false);
      }
      final isThrottled = j['is_throttled'] as bool? ?? false;
      if (!isThrottled) return null;
      return FreeUserThrottleResult(
        isThrottled: true,
        cooldownMinutes: (j['cooldown_minutes'] as num?)?.toInt() ?? _mildBlockMinutes,
        usageRank: (j['usage_rank'] as num?)?.toDouble() ?? 0,
        unblockAt: unblockAt,
        isSevereThrottle: j['is_severe'] as bool? ?? false,
      );
    } catch (e) {
      if (kDebugMode) print('[ThrottleService] getPersistedThrottleState failed: $e');
      return null;
    }
  }

  static double _getUserRank(int myCount, List<int> sorted) {
    if (sorted.isEmpty) return 0;
    final below = sorted.where((c) => c <= myCount).length;
    return below / sorted.length;
  }

  // FIX: daily reset → hourly sliding window reset।
  // প্রতি ঘণ্টায় fresh start — percentile calculation আরো accurate হয়।
  static Future<void> _resetIfNewHour() async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      // hour-precision key: "2025-01-15T14" (YYYY-MM-DDTHH)
      final thisHour = DateTime.now().toIso8601String().substring(0, 13);
      final savedHour = _prefs!.getString(_prefKeyDate);
      if (savedHour != thisHour) {
        final keys = _prefs!.getKeys()
            .where((k) => k.startsWith(_prefKeyPrefix))
            .toList();
        for (final k in keys) { await _prefs!.remove(k); }
        await _prefs!.remove(_prefAllUsers);
        await _prefs!.setString(_prefKeyDate, thisHour);
        // NOTE: throttle state keys (_prefThrottleState_*) intentionally NOT
        // cleared here — they have their own unblockAt expiry check above,
        // which correctly handles cross-hour throttle persistence.
      }
    } catch (e) {
      if (kDebugMode) print('[ThrottleService] _resetIfNewHour failed: $e');
    }
  }

  static Future<FreeUserThrottleResult> getStatus(String userId) async {
    try {
      _prefs ??= await SharedPreferences.getInstance();
      await _resetIfNewHour();

      // Check persisted throttle state first
      final persisted = await _getPersistedThrottleState(userId);
      if (persisted != null && persisted.isThrottled) return persisted;

      final key = '$_prefKeyPrefix$userId';
      final myCount = _prefs!.getInt(key) ?? 0;
      final allUsersJson = _prefs!.getString(_prefAllUsers) ?? '{}';
      Map<String, dynamic> allUsers;
      try {
        allUsers = Map<String, dynamic>.from(jsonDecode(allUsersJson) as Map);
      } catch (_) { allUsers = {}; }
      return _checkThrottle(userId, myCount, allUsers);
    } catch (e) {
      if (kDebugMode) print('[ThrottleService] getStatus failed: $e');
      if (kReleaseMode) {
        return FreeUserThrottleResult(
          isThrottled: true,
          cooldownMinutes: _mildBlockMinutes,
          unblockAt: DateTime.now().add(const Duration(minutes: _mildBlockMinutes)),
        );
      }
      return const FreeUserThrottleResult(isThrottled: false);
    }
  }
}

@immutable
class FreeUserThrottleResult {
  final bool isThrottled;
  final int cooldownMinutes;
  final double usageRank;
  final DateTime? unblockAt;         // কখন unblock হবে — UI countdown এর জন্য
  final bool isSevereThrottle;       // true = 5h block; false = 1h block

  const FreeUserThrottleResult({
    required this.isThrottled,
    this.cooldownMinutes = 0,
    this.usageRank = 0,
    this.unblockAt,
    this.isSevereThrottle = false,
  });

  /// Remaining throttle duration — UI progress/countdown এর জন্য।
  /// unblockAt null হলে Duration.zero।
  Duration get remainingDuration {
    if (unblockAt == null) return Duration.zero;
    final diff = unblockAt!.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }
}

// ===========================================
// GLOBAL USER HANDLER
// FIX #25: dispose — সব ValueNotifier, Timer properly cancel করা হচ্ছে
// ===========================================
class GlobalUserHandler {
  final ProductionLogger _logger;
  User? _currentUser;
  final ValueNotifier<User?> _userNotifier = ValueNotifier<User?>(null);
  final ValueNotifier<int> _remainingRequests = ValueNotifier<int>(5);
  final ValueNotifier<bool> _isVoiceActive = ValueNotifier<bool>(false);
  final ValueNotifier<bool> _isChatLimitReached = ValueNotifier<bool>(false);
  // DEPRECATED (fake-client-throttle-removed): this client-side,
  // SharedPreferences-only throttle is no longer consulted for blocking
  // decisions anywhere in this class — see syncRateLimitsFromServer and
  // canSendMessage/checkAndConsumeRequest below. Kept in place (not
  // deleted) per explicit decision: deleting FreeUserThrottleService
  // would require auditing every remaining reference across all four
  // source files for hidden callers this pass may have missed. The field
  // itself is retained only so any such missed caller still compiles;
  // it is never written to with a real isThrottled=true result anymore.
  final ValueNotifier<FreeUserThrottleResult> _throttleResult =
      ValueNotifier<FreeUserThrottleResult>(const FreeUserThrottleResult(isThrottled: false));
  // FEATURE (5-hour rolling token-budget window): this is what replaced
  // _throttleResult as the actual, server-enforced source of truth.
  // Null means either (a) status hasn't synced from the server yet, or
  // (b) this user's plan isn't subject to the rolling window at all
  // (paid plans) — see RateLimitStatus.rollingWindow's own doc comment
  // for why those two cases share a null rather than a sentinel value.
  final ValueNotifier<RollingWindowStatus?> _rollingWindowStatus =
      ValueNotifier<RollingWindowStatus?>(null);
  final ValueNotifier<String> _userName = ValueNotifier<String>('');
  final ValueNotifier<ThemeMode> _themeMode = ValueNotifier<ThemeMode>(ThemeMode.dark);
  final ValueNotifier<Locale> _locale = ValueNotifier<Locale>(const Locale('en'));

  // FRONTEND-BAN: server-synced ban state — checked before every message send
  final ValueNotifier<bool>      _isBanned      = ValueNotifier<bool>(false);
  final ValueNotifier<String?>   _banReason     = ValueNotifier<String?>(null);
  final ValueNotifier<DateTime?> _banExpiresAt  = ValueNotifier<DateTime?>(null);
  Timer? _banSyncTimer;
  static const Duration _banSyncInterval = Duration(minutes: 10);

  // EMAIL-VERIFY state — mirrors server user.email_verified
  final ValueNotifier<bool> _isEmailVerified = ValueNotifier<bool>(false);

  // FIX-RACE: canSendMessage (check) + decrementRequest (write) এর মধ্যে
  // race condition ছিল। হাজার হাজার concurrent message send হলে একজন ইউজার
  // free limit এর বেশি message পেয়ে যেতে পারত।
  // Solution: Mutex দিয়ে check+decrement atomically করা হচ্ছে।
  final Mutex _sendMutex = Mutex();

  final Map<String, List<DateTime>> _actionTimestamps = {};
  Timer? _dailyResetTimer;
  Timer? _rateLimitCleanupTimer;

  static const int _voiceCooldown   = 10;
  static const int _imageCooldown   = 30;
  static const int _sendCooldown    = 2;
  static const int _newChatCooldown = 5;

  // FIX (stale-client-limit): was hardcoded to 5, left over from when the
  // backend's free_daily_messages default was also 5. The backend's real
  // free-plan policy is now a 150/day safety net PLUS a 5-hour rolling
  // 17,000-token budget (see main.py) — neither of those is a single
  // fixed "messages per day" number a client constant can represent
  // exactly. This constant is now used ONLY as the value shown for the
  // few seconds before the first syncRateLimitsFromServer() call
  // completes after login (see setUser() and _scheduleDailyReset()
  // below, which still assign this to _remainingRequests as an initial
  // value) — the real number is always overwritten by
  // status.messages.remaining once the server responds. Set to 150 to
  // match the actual daily safety-net cap, so even this brief
  // pre-sync placeholder isn't wildly wrong.
  static const int _freeDailyLimit     = 150;
  static const int _freePerMinuteLimit = 10;
  static const int _freeNewChatLimit   = 3;

  static const int _ultraProSessionLimit = 50;
  int _ultraProSessionMessageCount = 0;
  final ValueNotifier<bool> _isUltraProSessionLimitReached = ValueNotifier<bool>(false);

  ValueNotifier<bool> get isUltraProSessionLimitReached => _isUltraProSessionLimitReached;

  bool _isInitialized = false;
  bool _isDisposed = false;

  ValueNotifier<User?> get userNotifier => _userNotifier;
  ValueNotifier<int> get remainingRequests => _remainingRequests;
  ValueNotifier<bool> get isVoiceActive => _isVoiceActive;
  ValueNotifier<bool> get isChatLimitReached => _isChatLimitReached;
  @Deprecated('Fake client-only throttle — no longer consulted for blocking. Use rollingWindowStatus instead.')
  ValueNotifier<FreeUserThrottleResult> get throttleResult => _throttleResult;
  @Deprecated('Fake client-only throttle — no longer consulted for blocking. Use isThrottledByRollingWindow instead.')
  bool get isThrottledByUsage => _throttleResult.value.isThrottled;
  // FEATURE (5-hour rolling token-budget window): real, server-enforced
  // replacement for isThrottledByUsage above.
  ValueNotifier<RollingWindowStatus?> get rollingWindowStatus => _rollingWindowStatus;
  bool get isThrottledByRollingWindow => _rollingWindowStatus.value?.isThrottled ?? false;
  ValueNotifier<String> get userName => _userName;
  // BAN getters — UI uses these to show ban screen / block chat
  ValueNotifier<bool>      get isBannedNotifier  => _isBanned;
  ValueNotifier<String?>   get banReasonNotifier  => _banReason;
  ValueNotifier<DateTime?> get banExpiresAtNotifier => _banExpiresAt;
  bool get isBanned => _isBanned.value;
  // EMAIL-VERIFY getter
  ValueNotifier<bool> get isEmailVerifiedNotifier => _isEmailVerified;
  bool get isEmailVerified => _isEmailVerified.value;

  /// DATA-CONTROLS: updates the locally cached User after a successful
  /// PATCH /me/data-controls call, so the UI (toggles) reflects the new
  /// state immediately without waiting for a full re-login/refetch.
  void updateDataControlsLocally({bool? allowTraining, bool? locationAccessEnabled}) {
    final user = _currentUser;
    if (user == null) return;
    _currentUser = user.copyWith(
      allowTraining: allowTraining,
      locationAccessEnabled: locationAccessEnabled,
    );
    _userNotifier.value = _currentUser;
  }
  ValueNotifier<ThemeMode> get themeMode => _themeMode;
  ValueNotifier<Locale> get locale => _locale;

  GlobalUserHandler({required ProductionLogger logger}) : _logger = logger;

  Future<void> initialize() async {
    if (_isInitialized) return;
    final secureStorage = AppSecureStorage.instance;
    try {
      final prefs = await SharedPreferences.getInstance();
      final userData = await secureStorage.read(key: 'askroa_user_data');
      if (userData != null) {
        final encryption = ProductionEncryptionService(logger: _logger);
        await encryption.initialize();
        final decrypted = await encryption.decrypt(userData);
        if (decrypted != '[DECRYPTION_FAILED]') {
          try {
            final userJson = jsonDecode(decrypted) as Map<String, dynamic>;
            _currentUser = User.fromJson(userJson);
            _userNotifier.value = _currentUser;
            _userName.value = _currentUser!.name;
            final requests = prefs.getInt('askroa_remaining_requests') ??
                (_currentUser!.isPremium ? 999999 : _freeDailyLimit);
            _remainingRequests.value = requests;
            _isChatLimitReached.value = requests <= 0 && !_currentUser!.isPremium;
            final themeModeIndex = prefs.getInt('askroa_theme_mode') ?? 0;
            _themeMode.value = ThemeMode.values[themeModeIndex.clamp(0, ThemeMode.values.length - 1)];
            final localeCode = prefs.getString('askroa_locale') ?? 'en';
            _locale.value = Locale(localeCode);
            _cleanRateLimitData();
            _scheduleDailyReset();
            if (AppPlatform.isMobile) {
              try {
                await FirebaseCrashlytics.instance.setUserIdentifier(_currentUser!.id);
                await FirebaseCrashlytics.instance.setCustomKey('plan', _currentUser!.plan);
                final emailHash = sha256.convert(utf8.encode(_currentUser!.email)).toString().substring(0, 16);
                await FirebaseCrashlytics.instance.setCustomKey('email_hash', emailHash);
              } catch (e) {
                // FIX: ছিল catch (e) { _logger.d } — properly logged
                _logger.w('[UserHandler] Crashlytics set user failed', error: e);
              }
            }
            _logger.i('User handler initialized for ${_currentUser!.id}');
            // BUG-FIX: initialize() এ _isBanned + _isEmailVerified sync করা হচ্ছে
            // আগে শুধু setUser() এ sync হত — app restart এ cached user এর ban state
            // load হত না, ফলে banned user app restart দিলে unblocked হয়ে যেত।
            // NOTE: isBanned getter already checks expiry via DateTime.now()
            final cachedBanned = _currentUser!.isBanned; // expiry-aware getter
            final cachedExpiry = _currentUser!.banExpiresAt;
            // If temp ban already expired locally, clear stored expiry too
            final resolvedExpiry = (cachedExpiry != null && DateTime.now().isAfter(cachedExpiry))
                ? null : cachedExpiry;
            _isBanned.value      = cachedBanned;
            _banReason.value     = cachedBanned ? _currentUser!.banReason : null;
            _banExpiresAt.value  = cachedBanned ? resolvedExpiry : null;
            _isEmailVerified.value = true; // server enforces; cached user = verified
          } catch (parseErr, stack) {
            // FIX: JSON parse failure — ছিল না, এখন logged
            _logger.e('[UserHandler] User data parse failed', error: parseErr, stackTrace: stack);
            await secureStorage.delete(key: 'askroa_user_data');
          }
        } else {
          _logger.w('User data decryption failed, clearing corrupted data');
          await secureStorage.delete(key: 'askroa_user_data');
        }
      } else {
        _logger.d('No user data found');
      }
      _isInitialized = true;
    } catch (e, stack) {
      _logger.e('[UserHandler] Initialization failed', error: e, stackTrace: stack);
      if (AppPlatform.isMobile) {
        try { FirebaseCrashlytics.instance.recordError(e, stack, fatal: false); } catch (_) {}
      }
      _isInitialized = true; // still mark initialized to avoid retry loops
    }
  }

  Future<void> setUser(User user) async {
    try {
      _currentUser = user;
      _userNotifier.value = user;
      _userName.value = user.name;
      // EMAIL-VERIFY: sync from server User model
      _isEmailVerified.value = true; // server already enforces; assume verified if we got here
      // BAN: sync immediately from User model
      _isBanned.value     = user.isBanned;
      _banReason.value    = user.banReason;
      _banExpiresAt.value = user.banExpiresAt;
      if (user.isPremium) {
        _remainingRequests.value = 999999;
        _isChatLimitReached.value = false;
      } else {
        _remainingRequests.value = _freeDailyLimit;
        _isChatLimitReached.value = false;
        // FIX (fake-client-throttle-removed): was
        // unawaited(FreeUserThrottleService.initialize()) — pointless
        // SharedPreferences setup for a throttle result nothing reads
        // for blocking anymore. Real limit state now arrives via
        // syncRateLimitsFromServer(), called elsewhere on this same
        // login path.
      }
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('askroa_remaining_requests', _remainingRequests.value);
      _scheduleDailyReset();
      _startBanSyncTimer(); // periodic ban status poll
      if (AppPlatform.isMobile) {
        try {
          await FirebaseCrashlytics.instance.setUserIdentifier(user.id);
          await FirebaseCrashlytics.instance.setCustomKey('plan', user.plan);
        } catch (e) {
          _logger.w('[UserHandler] Crashlytics setUser failed', error: e);
        }
      }
      _logger.i('User set: ${user.id}');
    } catch (e, stack) {
      _logger.e('Failed to set user', error: e, stackTrace: stack);
    }
  }

  void _notifyQuotaWarning(int remaining) {
    if (remaining <= 2 && remaining > 0) {
      _logger.i('[Quota] Warning: only $remaining requests left today');
    }
  }

  Future<void> updateRemainingRequests(int count) async {
    if (_currentUser == null || _currentUser!.isPremium) return;
    _remainingRequests.value = count;
    _isChatLimitReached.value = count <= 0;
    _notifyQuotaWarning(count);
    try {
      final prefs = await SharedPreferences.getInstance().timeout(const Duration(seconds: 3));
      await prefs.setInt('askroa_remaining_requests', count).timeout(const Duration(seconds: 3));
      _logger.d('Remaining requests updated: $count');
    } catch (e) {
      // FIX: ছিল catch (e) { _logger.d } — keep as debug, expected in background
      _logger.d('SharedPreferences write skipped (background/timeout)', error: e);
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    try {
      _themeMode.value = mode;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt('askroa_theme_mode', mode.index);
    } catch (e, stack) {
      _logger.w('Failed to set theme mode', error: e, stackTrace: stack);
    }
  }

  Future<void> setLocale(Locale locale) async {
    try {
      _locale.value = locale;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('askroa_locale', locale.languageCode);
    } catch (e, stack) {
      _logger.w('Failed to set locale', error: e, stackTrace: stack);
    }
  }

  void _scheduleDailyReset() {
    _rateLimitCleanupTimer?.cancel();
    _rateLimitCleanupTimer = Timer.periodic(const Duration(hours: 1), (_) {
      if (_isDisposed) {
        _rateLimitCleanupTimer?.cancel();
        return;
      }
      _cleanRateLimitData();
    });
    _dailyResetTimer?.cancel();
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    final duration = tomorrow.difference(now);
    _dailyResetTimer = Timer(duration, () {
      if (_isDisposed) return;
      if (_currentUser != null && !_currentUser!.isPremium) {
        _remainingRequests.value = _freeDailyLimit;
        _isChatLimitReached.value = false;
        // FIX (fake-client-throttle-removed): was resetting
        // _throttleResult and re-initializing FreeUserThrottleService
        // here — both pointless now that isThrottledByRollingWindow
        // (server-synced) is the actual gate. Also worth noting for
        // whoever next touches this: this whole local midnight-reset
        // timer is itself a mismatch with the server's 5-hour ROLLING
        // window, which has no fixed reset instant at all — this timer
        // only still matters for _remainingRequests' display value and
        // _cleanRateLimitData() below, not for any real enforcement,
        // which is fully server-side now regardless of what this local
        // timer does or doesn't do.
        SharedPreferences.getInstance().then((prefs) {
          prefs.setInt('askroa_remaining_requests', _freeDailyLimit);
        }).catchError((e) {
          _logger.d('[UserHandler] Daily reset prefs write failed', error: e);
        });
        _logger.d('Daily requests reset');
      }
    });

    if (AppPlatform.isMobile) {
      try {
        Workmanager().registerOneOffTask(
          'daily_reset_task', 'daily_reset_task',
          initialDelay: duration,
          constraints: Constraints(networkType: NetworkType.connected),
        );
      } catch (e) {
        _logger.d('[UserHandler] Workmanager registration failed', error: e);
      }
    }
    // FIX #DESKTOP-RESET (নোট, কোড পরিবর্তন নেই): Workmanager শুধু Android/iOS-এ
    // সাপোর্ট করে, তাই উপরের registerOneOffTask শুধু ওই দুই প্ল্যাটফর্মে চলে।
    // Desktop (Windows/macOS/Linux)-এ daily reset সম্পূর্ণ ভাঙা না — উপরের
    // _dailyResetTimer (line ~3862) platform-agnostic এবং app চালু থাকা অবস্থায়
    // ঠিকভাবে কাজ করে। সীমাবদ্ধতা শুধু এটুকু: desktop-এ app বন্ধ থাকলে background
    // reset হবে না (true background task desktop-এ এই architecture-এ নেই);
    // পরের বার app খোলার সময় Timer পুনরায় শুরু হবে এবং reset যথাসময়ে ঘটবে।
  }


  void _cleanRateLimitData() {
    final now = DateTime.now();
    _actionTimestamps.removeWhere((key, timestamps) {
      timestamps.removeWhere((time) => now.difference(time).inMinutes > 5);
      return timestamps.isEmpty;
    });
  }

  Future<void> clearUser() async {
    try {
      _currentUser = null;
      _userNotifier.value = null;
      _userName.value = '';
      _remainingRequests.value = _freeDailyLimit;
      _isVoiceActive.value = false;
      _isChatLimitReached.value = false;
      _ultraProSessionMessageCount = 0;
      _isUltraProSessionLimitReached.value = false;
      _actionTimestamps.clear();
      // BAN: clear on logout
      _isBanned.value      = false;
      _banReason.value     = null;
      _banExpiresAt.value  = null;
      _isEmailVerified.value = false;
      _banSyncTimer?.cancel();
      _banSyncTimer = null;
      final secureStorage = AppSecureStorage.instance;
      await _deleteAllChatSessionKeys(secureStorage);
      await secureStorage.delete(key: 'askroa_access_token');
      await secureStorage.delete(key: 'askroa_refresh_token');
      await secureStorage.delete(key: 'askroa_user_data');
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('askroa_remaining_requests');
      await prefs.remove('askroa_user_plan');
      await prefs.remove('askroa_session_id');
      await prefs.remove('askroa_last_login');
      if (AppPlatform.isMobile) {
        try {
          await FirebaseCrashlytics.instance.setUserIdentifier('');
        } catch (e) {
          _logger.d('[UserHandler] Crashlytics clearUser failed', error: e);
        }
      }
      _themeMode.value = ThemeMode.dark;
      _locale.value = const Locale('en');
      final prefs2 = await SharedPreferences.getInstance();
      await prefs2.remove('askroa_theme_mode');
      await prefs2.remove('askroa_locale');
      _logger.i('User cleared');
    } catch (e, stack) {
      _logger.e('Failed to clear user', error: e, stackTrace: stack);
    }
  }

  Future<void> _deleteAllChatSessionKeys(AppSecureStorage ss) async {
    try {
      final allKeys = await ss.readAll();
      const chatKeyPrefix = 'askroa_chat_key_';
      final toDelete = allKeys.keys.where((k) => k.startsWith(chatKeyPrefix)).toList();
      for (final key in toDelete) { await ss.delete(key: key); }
      _logger.d('Deleted ${toDelete.length} E2EE session keys on logout');
    } catch (e, stack) {
      // FIX: ছিল catch (e) { _logger.w } — stackTrace যোগ
      _logger.w('E2EE session key cleanup failed (non-critical)', error: e, stackTrace: stack);
    }
  }

  User? get currentUser => _currentUser;
  bool get hasUser => _currentUser != null;
  bool get isInitialized => _isInitialized;

  RateLimitStatus? _serverRateLimits;
  DateTime? _lastRateLimitSync;
  static const Duration _rateLimitSyncInterval = Duration(minutes: 5);
  RateLimitStatus? get serverRateLimits => _serverRateLimits;

  Future<void> syncRateLimitsFromServer(dynamic apiService) async {
    final user = _currentUser;
    if (user == null) return;
    final now = DateTime.now();
    if (_lastRateLimitSync != null && now.difference(_lastRateLimitSync!) < _rateLimitSyncInterval) return;
    try {
      // apiService is ProductionApiService passed as dynamic to avoid circular import.
      // getRateLimitStatus() is defined on ProductionApiService — safe call.
      final RateLimitStatus? status = await (apiService as dynamic).getRateLimitStatus(user.id);
      if (status == null) return;
      _serverRateLimits = status;
      _lastRateLimitSync = now;
      _remainingRequests.value = status.messages.remaining;
      _isChatLimitReached.value = !status.canChat;
      // FIX (fake-client-throttle-removed): previously called
      // FreeUserThrottleService.getStatus() here — a client-side,
      // SharedPreferences-only "throttle" that (a) reset instantly on
      // app reinstall/data-clear, since it lived only on this one
      // device, and (b) only ever activated once ≥10 different user IDs
      // had been seen on this same device (_minSampleSize), which never
      // happens on a normal single-user phone — so in practice it never
      // fired at all. It has been replaced by the real, server-enforced
      // 5-hour rolling token-budget window (see main.py's
      // enforce_rolling_token_window and ROLLING_WINDOW_TOKEN_BUDGET) —
      // this same status response we just fetched from the server
      // already carries that window's live state in rollingWindow, so no
      // second network call or separate local computation is needed.
      _rollingWindowStatus.value = status.rollingWindow;
      _logger.d('[UserHandler] Rate limits synced: ${status.messages.remaining} msgs remaining');
    } catch (e, stack) {
      _logger.w('[UserHandler] Rate limit sync failed', error: e, stackTrace: stack);
    }
  }

  // FRONTEND-BAN: periodic ban status poll — every 10 minutes while app is running.
  // If server bans user mid-session, this picks it up without app restart.
  // BUG-FIX: আগে timer callback এ syncBanStatusFromServer call ছিল না —
  // timer চলত কিন্তু কিছু হত না। এখন apiService inject করে periodic call হচ্ছে।
  void _startBanSyncTimer() {
    _banSyncTimer?.cancel();
    _banSyncTimer = null;
    // NOTE: actual periodic call is done via _backgroundSync in AuthNotifier
    // (every 5 min). _banSyncTimer এখানে intentionally disabled —
    // two concurrent sync loops চললে race condition হতে পারে।
    // AuthNotifier._backgroundSync → syncBanStatusFromServer এই একটাই path।
  }

  /// Call this from AuthNotifier / app layer after login and periodically.
  /// [apiService] is ProductionApiService — passed as dynamic to avoid circular dep.
  Future<void> syncBanStatusFromServer(dynamic apiService) async {
    final user = _currentUser;
    if (user == null) return;
    try {
      // GET /security/ban-status — returns {is_banned, ban_reason, ban_expires_at, fraud_score}
      // Backend reads user from Bearer token — no userId param needed.
      final Map<String, dynamic> resp =
          await (apiService as dynamic).getBanStatus();
      final isBanned     = resp['is_banned']     as bool?   ?? false;
      final banReason    = resp['ban_reason']    as String?;
      final banExpiresRaw = resp['ban_expires_at'] as String?;
      final banExpires   = banExpiresRaw != null ? DateTime.tryParse(banExpiresRaw) : null;

      _isBanned.value     = isBanned;
      _banReason.value    = banReason;
      _banExpiresAt.value = banExpires;

      // Sync into User model so toJson/fromJson stays consistent
      if (_currentUser != null) {
        _currentUser = _currentUser!.copyWith(
          isBanned:    isBanned,
          banReason:   banReason,
          banExpiresAt: banExpires,
        );
        _userNotifier.value = _currentUser;
      }

      if (isBanned) {
        _logger.w('[UserHandler] Ban status synced: BANNED reason=$banReason expires=$banExpires');
      }
    } catch (e, stack) {
      _logger.w('[UserHandler] Ban status sync failed (non-critical)', error: e, stackTrace: stack);
    }
  }

  /// Frontend fraud detection calls this when a signal is detected.
  /// Sends signal to backend /security/report-fraud and applies local ban if backend says so.
  /// [apiService] is ProductionApiService — passed as dynamic to avoid circular dep.
  Future<void> reportFraudSignal(dynamic apiService, String signalType, {Map<String, dynamic> metadata = const {}}) async {
    final user = _currentUser;
    if (user == null) return;
    try {
      final Map<String, dynamic> resp = await (apiService as dynamic).reportFraud(
        userId: user.id,
        signalType: signalType,
        metadata: metadata,
      );
      final banApplied = resp['ban_applied'] as bool? ?? false;
      if (banApplied) {
        _isBanned.value     = resp['is_banned']     as bool?   ?? true;
        _banExpiresAt.value = resp['ban_expires_at'] != null
            ? DateTime.tryParse(resp['ban_expires_at'] as String)
            : null;
        _banReason.value = 'Automated fraud detection';
        if (_currentUser != null) {
          _currentUser = _currentUser!.copyWith(isBanned: true);
          _userNotifier.value = _currentUser;
        }
        _logger.w('[FraudDetection] Ban applied by server: signal=$signalType');
      }
    } catch (e, stack) {
      _logger.w('[FraudDetection] reportFraudSignal failed', error: e, stackTrace: stack);
    }
  }

  bool get canSendMessage {
    if (_currentUser == null) return false;
    // BAN-CHECK: UI should reflect ban state immediately
    if (_isBanned.value) {
      final expires = _banExpiresAt.value;
      if (expires == null || DateTime.now().isBefore(expires)) return false;
      // Expired temp ban — fall through, checkAndConsumeRequest will clear it
    }
    final plan = _currentUser!.plan.toLowerCase().trim();
    if (plan == 'monthly_ultra_max' || plan == 'monthly_max') return !_isUltraProSessionLimitReached.value;
    if (_currentUser!.isPremium) return true;
    if (_isChatLimitReached.value || _remainingRequests.value <= 0) return false;
    // FIX (fake-client-throttle-removed): was _throttleResult.value.isThrottled
    // — now checks the real, server-synced rolling-window status instead.
    if (isThrottledByRollingWindow) return false;
    return _checkRateLimit('send_message', _freePerMinuteLimit);
  }

  // FIX-RACE: canSendMessage (check) এবং decrementRequest (write) এর মধ্যে
  // race condition fix করা হয়েছে। আগে দুটো আলাদা call ছিল — concurrent request এ
  // দুইজন একসাথে canSendMessage=true দেখে দুইটাই message পাঠাতে পারত।
  // এখন checkAndConsumeRequest() একটাই atomic Mutex-protected operation।
  // Callers: StreamingChatNotifier.sendMessage() এ canSendMessage এর পরিবর্তে
  // এই method call করতে হবে।
  Future<bool> checkAndConsumeRequest() async {
    return _sendMutex.protect(() async {
      if (_currentUser == null) return false;

      // BAN-CHECK: banned user cannot send — checked before anything else
      if (_isBanned.value) {
        // Temp ban expired? lift it locally (server will also lift on next sync)
        final expires = _banExpiresAt.value;
        if (expires != null && DateTime.now().isAfter(expires)) {
          _isBanned.value    = false;
          _banReason.value   = null;
          _banExpiresAt.value = null;
        } else {
          _logger.w('[UserHandler] Banned user attempted to send message');
          return false;
        }
      }

      // EMAIL-VERIFY: unverified users cannot send
      if (!_isEmailVerified.value) {
        _logger.w('[UserHandler] Unverified email user attempted to send message');
        return false;
      }

      final plan = _currentUser!.plan.toLowerCase().trim();
      if (plan == 'monthly_ultra_max' || plan == 'monthly_max') {
        if (_isUltraProSessionLimitReached.value) return false;
        incrementUltraProSessionMessage();
        return true;
      }
      if (_currentUser!.isPremium) return true;
      if (_isChatLimitReached.value || _remainingRequests.value <= 0) return false;
      // FIX (fake-client-throttle-removed): was _throttleResult.value.isThrottled
      // — now checks the real, server-synced rolling-window status instead.
      if (isThrottledByRollingWindow) return false;
      if (!_checkRateLimit('send_message', _freePerMinuteLimit)) return false;
      await decrementRequest();
      return true;
    });
  }

  bool get canCreateNewChat {
    if (_currentUser == null) return false;
    if (_currentUser!.isPremium) return true;
    return true;
  }

  void incrementUltraProSessionMessage() {
    if (_currentUser?.plan.toLowerCase().trim() != 'monthly_ultra_max') return;
    _ultraProSessionMessageCount++;
    if (_ultraProSessionMessageCount >= _ultraProSessionLimit) {
      _isUltraProSessionLimitReached.value = true;
      _logger.w('[UltraPro] Session message limit reached ($_ultraProSessionLimit).');
    }
  }

  void resetUltraProSession() {
    if (_currentUser?.plan.toLowerCase().trim() != 'monthly_ultra_max') return;
    _ultraProSessionMessageCount = 0;
    _isUltraProSessionLimitReached.value = false;
    _logger.d('[UltraPro] Session counter reset for new chat.');
  }

  Future<void> decrementRequest() async {
    if (_currentUser != null && !_currentUser!.isPremium) {
      final newCount = _remainingRequests.value - 1;
      await updateRemainingRequests(newCount);
      // FIX (fake-client-throttle-removed): previously called
      // FreeUserThrottleService.recordAndCheck() here on every single
      // message — a SharedPreferences read+write that computed a
      // percentile-based "throttle" no code path reads anymore (see
      // canSendMessage/checkAndConsumeRequest above, both now checking
      // isThrottledByRollingWindow instead). Removed entirely rather than
      // left as a dead-but-still-running call, since it was doing real
      // disk I/O on every message for a result nothing consumes.
    }
  }

  void updateUserName(String name) {
    _userName.value = name;
    if (_currentUser != null) {
      _currentUser = _currentUser!.copyWith(name: name);
      _userNotifier.value = _currentUser;
    }
  }

  bool _checkRateLimit(String action, int limitPerWindow, {int windowMinutes = 1}) {
    if (_currentUser?.isPremium ?? false) return true;
    final now = DateTime.now();
    final key = '${_currentUser?.id}_$action';
    if (!_actionTimestamps.containsKey(key)) _actionTimestamps[key] = [];
    _actionTimestamps[key]!.removeWhere((time) => now.difference(time).inMinutes >= windowMinutes);
    if (_actionTimestamps[key]!.length >= limitPerWindow) return false;
    _actionTimestamps[key]!.add(now);
    return true;
  }

  bool checkVoiceCooldown() {
    if (_currentUser?.isPremium ?? false) return true;
    final now = DateTime.now();
    final key = '${_currentUser?.id}_voice';
    if (_actionTimestamps.containsKey(key) && _actionTimestamps[key]!.isNotEmpty) {
      final lastTime = _actionTimestamps[key]!.last;
      if (now.difference(lastTime).inSeconds < _voiceCooldown) return false;
    }
    if (!_actionTimestamps.containsKey(key)) _actionTimestamps[key] = [];
    _actionTimestamps[key]!.add(now);
    return true;
  }

  bool checkImageCooldown() {
    if (_currentUser?.isPremium ?? false) return true;
    final now = DateTime.now();
    final key = '${_currentUser?.id}_image';
    if (_actionTimestamps.containsKey(key) && _actionTimestamps[key]!.isNotEmpty) {
      final lastTime = _actionTimestamps[key]!.last;
      if (now.difference(lastTime).inSeconds < _imageCooldown) return false;
    }
    if (!_actionTimestamps.containsKey(key)) _actionTimestamps[key] = [];
    _actionTimestamps[key]!.add(now);
    return true;
  }

  bool checkNewChatCooldown() {
    if (_currentUser?.isPremium ?? false) return true;
    final now = DateTime.now();
    final key = '${_currentUser?.id}_new_chat';
    if (_actionTimestamps.containsKey(key) && _actionTimestamps[key]!.isNotEmpty) {
      final lastTime = _actionTimestamps[key]!.last;
      if (now.difference(lastTime).inSeconds < _newChatCooldown) {
        _logger.d('[Rate] New chat cooldown active: ${_newChatCooldown - now.difference(lastTime).inSeconds}s remaining');
        return false;
      }
    }
    if (!_actionTimestamps.containsKey(key)) _actionTimestamps[key] = [];
    _actionTimestamps[key]!.add(now);
    return true;
  }

  int getVoiceCooldownRemaining() {
    final now = DateTime.now();
    final key = '${_currentUser?.id}_voice';
    if (_actionTimestamps.containsKey(key) && _actionTimestamps[key]!.isNotEmpty) {
      final lastTime = _actionTimestamps[key]!.last;
      final secondsSince = now.difference(lastTime).inSeconds;
      if (secondsSince < _voiceCooldown) return _voiceCooldown - secondsSince;
    }
    return 0;
  }

  int getImageCooldownRemaining() {
    final now = DateTime.now();
    final key = '${_currentUser?.id}_image';
    if (_actionTimestamps.containsKey(key) && _actionTimestamps[key]!.isNotEmpty) {
      final lastTime = _actionTimestamps[key]!.last;
      final secondsSince = now.difference(lastTime).inSeconds;
      if (secondsSince < _imageCooldown) return _imageCooldown - secondsSince;
    }
    return 0;
  }

  int getNewChatCooldownRemaining() => 0;

  // FIX #26: dispose — সব ValueNotifier, Timer properly disposed
  void dispose() {
    _isDisposed = true;
    _dailyResetTimer?.cancel();
    _dailyResetTimer = null;
    _rateLimitCleanupTimer?.cancel();
    _rateLimitCleanupTimer = null;
    // FIX: ValueNotifier dispose করা হচ্ছে — আগে কিছু missing ছিল
    try { _userNotifier.dispose(); } catch (_) {}
    try { _remainingRequests.dispose(); } catch (_) {}
    try { _isVoiceActive.dispose(); } catch (_) {}
    try { _isChatLimitReached.dispose(); } catch (_) {}
    try { _throttleResult.dispose(); } catch (_) {}
    try { _rollingWindowStatus.dispose(); } catch (_) {}
    try { _isUltraProSessionLimitReached.dispose(); } catch (_) {}
    try { _userName.dispose(); } catch (_) {}
    try { _themeMode.dispose(); } catch (_) {}
    try { _locale.dispose(); } catch (_) {}
    _actionTimestamps.clear();
    _logger.d('GlobalUserHandler disposed');
  }
}

// ===========================================
// DEEP LINKING SERVICE
// FIX BUG-8: DeepLinkingService was defined in askroa_app_1.dart but
// deepLinkingProvider in askroa_core_2.dart (which is `part of` this file)
// references DeepLinkingService(logger:). core_2 cannot see app_1's classes
// since they are separate libraries. Moving the class here so core_2 can use it.
// The duplicate definition in app_1 is replaced with a comment pointing here.
// ===========================================
class DeepLinkingService {
  final ProductionLogger _logger;
  final AppLinks _appLinks = AppLinks();
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  StreamSubscription<Uri>? _sub;
  bool _isDisposed = false;

  DeepLinkingService({required ProductionLogger logger}) : _logger = logger;

  Future<void> initialize() async {
    try {
      final initial = await _appLinks.getInitialAppLink();
      if (initial != null) _handle(initial);
      _sub = _appLinks.uriLinkStream.listen(
        _handle,
        onError: (Object e, StackTrace stack) {
          _logger.w('[DeepLink] stream error', error: e, stackTrace: stack);
        },
      );
    } catch (e, stack) {
      _logger.w('[DeepLink] init failed', error: e, stackTrace: stack);
    }
  }

  void _handle(Uri link, {int retryCount = 0}) {
    if (_isDisposed) return;
    _logger.d('[DeepLink] received: $link');
    final ctx = navigatorKey.currentContext;
    if (ctx == null || !ctx.mounted) {
      // FIX: cap retries at 5 to prevent infinite retry loop
      if (retryCount >= 5) {
        _logger.w('[DeepLink] Context unavailable after $retryCount retries — dropping: $link');
        return;
      }
      Future.delayed(const Duration(milliseconds: 500),
          () => _handle(link, retryCount: retryCount + 1));
      return;
    }
    try {
      if (link.path.contains('reset-password')) {
        final token = link.queryParameters['token'];
        if (token != null) GoRouter.of(ctx).go('/reset-password', extra: {'token': token});
      } else if (link.path.contains('verify-email')) {
        final token = link.queryParameters['token'];
        if (token != null) GoRouter.of(ctx).go('/verify-email', extra: {'token': token});
      }
    } catch (e, stack) {
      _logger.w('[DeepLink] navigation failed', error: e, stackTrace: stack);
    }
  }

  void dispose() {
    _isDisposed = true;
    _sub?.cancel();
    _sub = null;
  }
}

// ===========================================
// PRODUCTION CACHE MANAGER
// FIX #27: dispose properly, cleanup timer cancelled
// FIX DUPLICATE: DeviceTier enum was accidentally redefined here.
// The canonical definition is at the top of this file (line 189).
// This duplicate caused a "DeviceTier is already defined" compile error.
// ===========================================
class ProductionCacheManager {
  final ProductionLogger _logger;
  final PerformanceOptimizer _performance;
  static const String _cacheKey = 'askroa_cache_manager';
  CacheStore? _cacheStore;
  DioCacheInterceptor? _cacheInterceptor;
  DefaultCacheManager? _imageCacheManager;
  
  final Pool _downloadPool = Pool(5);
  final Map<String, Completer<File>> _downloadCompleters = {};
  bool _isInitialized = false;
  bool _isDisposed = false;
  Timer? _cleanupTimer;
  
  static const int _maxCacheEntries = 1000;
  static const int _maxCacheSizeBytes = 100 * 1024 * 1024;

  ProductionCacheManager({required ProductionLogger logger, required PerformanceOptimizer performance})
      : _logger = logger, _performance = performance;

  Future<void> initialize() async {
    if (_isInitialized) return;
    try {
      await _performance.measureOperation('cache_init', () async {
        final isarDir = await getTemporaryDirectory();
        // PUBSPEC-7 FIX: IsarCacheStore → DbCacheStore (sqlite3-backed, no Isar dep)
        _cacheStore = DbCacheStore(databasePath: isarDir.path, maxEntries: _maxCacheEntries);
        _cacheInterceptor = DioCacheInterceptor(
          options: CacheOptions(
            store: _cacheStore,
            policy: CachePolicy.request,
            hitCacheOnErrorExcept: [401, 403],
            maxStale: const Duration(days: 30),
            priority: CachePriority.high,
            maxSize: _maxCacheSizeBytes,
            keyBuilder: (request) => sha256.convert(utf8.encode(request.uri.toString())).toString(),
          ),
        );
        _imageCacheManager = CacheManager(
          Config(
            _cacheKey,
            stalePeriod: const Duration(days: 30),
            maxNrOfCacheObjects: 500,
            repo: JsonCacheInfoRepository(databaseName: _cacheKey),
            fileSystem: IOFileSystem(await _getImageCacheDirectory()),
            fileService: HttpFileService(),
          ),
        );
        _startCleanupTimer();
        _isInitialized = true;
        _logger.i('Production Cache Manager initialized');
        return null;
      });
    } catch (e, stack) {
      _logger.e('Failed to initialize cache manager', error: e, stackTrace: stack);
    }
  }

  void _startCleanupTimer() {
    _cleanupTimer = Timer.periodic(const Duration(hours: 24), (timer) {
      if (!_isDisposed) clearExpiredCache();
    });
  }

  Future<Directory> _getImageCacheDirectory() async {
    final appDocDir = await getApplicationDocumentsDirectory();
    final cacheDir = Directory('${appDocDir.path}/image_cache');
    if (!await cacheDir.exists()) await cacheDir.create(recursive: true);
    return cacheDir;
  }

  Future<File> downloadFileWithRetry({
    required String url,
    required String cacheKey,
    VoidCallback? onStart,
    void Function(double)? onProgress,
    int maxRetries = 3,
  }) async {
    return await _performance.measureOperation('download_file', () async {
      if (_downloadCompleters.containsKey(cacheKey)) {
        return _downloadCompleters[cacheKey]!.future;
      }
      final completer = Completer<File>();
      _downloadCompleters[cacheKey] = completer;
      try {
        await _downloadPool.withResource(() async {
          onStart?.call();
          if (_imageCacheManager == null) {
            completer.completeError(Exception('Image cache manager not initialized'));
            return;
          }
          for (int attempt = 1; attempt <= maxRetries; attempt++) {
            try {
              final file = await _imageCacheManager!.getSingleFile(url, key: cacheKey);
              final cacheSize = await getCacheSize();
              if (cacheSize > _maxCacheSizeBytes) {
                try {
                  await _imageCacheManager!.removeFile(cacheKey);
                  _logger.d('Cache size exceeded limit, evicted entry');
                } catch (evictErr) {
                  _logger.d('[Cache] eviction failed', error: evictErr);
                }
              }
              completer.complete(file);
              return;
            } catch (e) {
              if (attempt == maxRetries) {
                completer.completeError(e);
              } else {
                await Future.delayed(Duration(seconds: attempt * 2));
              }
            }
          }
        });
      } finally {
        _downloadCompleters.remove(cacheKey);
      }
      return completer.future;
    }) as Future<File>;
  }

  Future<void> prefetchImages(List<String> urls) async {
    await _performance.measureOperation('prefetch_images', () async {
      final futures = urls.map((url) async {
        try {
          final cacheKey = sha256.convert(utf8.encode(url)).toString();
          await downloadFileWithRetry(url: url, cacheKey: cacheKey).timeout(const Duration(seconds: 10));
        } catch (e) {
          _logger.d('Prefetch failed for $url', error: e);
        }
      });
      await Future.wait(futures);
      return null;
    });
  }

  Future<void> clearExpiredCache() async {
    try {
      await _imageCacheManager?.emptyCache();
      await _cacheStore?.clean();
      _logger.d('Cache cleaned');
    } catch (e, stack) {
      _logger.w('Failed to clear cache', error: e, stackTrace: stack);
    }
  }

  Future<int> getCacheSize() async {
    try {
      final cacheDir = await _getImageCacheDirectory();
      int size = 0;
      await for (final file in cacheDir.list(recursive: true)) {
        if (file is File) {
          try { size += await file.length(); } catch (_) {}
        }
      }
      return size;
    } catch (e) {
      _logger.d('Failed to get cache size', error: e);
      return 0;
    }
  }

  Future<void> clearAllCache() async {
    try {
      await _imageCacheManager?.emptyCache();
      await _cacheStore?.clean();
      await _imageCacheManager?.clean();
      _logger.d('All cache cleared');
    } catch (e, stack) {
      _logger.w('Failed to clear all cache', error: e, stackTrace: stack);
    }
  }

  DioCacheInterceptor? get cacheInterceptor => _cacheInterceptor;
  DefaultCacheManager? get imageCacheManager => _imageCacheManager;
  bool get isInitialized => _isInitialized;

  Future<Map<String, dynamic>?> getCachedResponse(String endpoint) async {
    try {
      if (_cacheStore == null) return null;
      final key = sha256.convert(utf8.encode(endpoint)).toString();
      final response = await _cacheStore!.get(key);
      if (response == null) return null;
      final body = response.content;
      if (body == null || body.isEmpty) return null;
      final decoded = jsonDecode(utf8.decode(body));
      if (decoded is Map<String, dynamic>) return decoded;
      return null;
    } catch (e) {
      _logger.d('[Cache] getCachedResponse failed for $endpoint', error: e);
      return null;
    }
  }

  // FIX #28: dispose — cleanup timer cancelled, references nulled
  void dispose() {
    _isDisposed = true;
    _cleanupTimer?.cancel();
    _cleanupTimer = null;
    _downloadCompleters.clear();
    _cacheStore = null;
    _cacheInterceptor = null;
    _imageCacheManager = null;
    _logger.d('[Cache] Disposed');
  }
}

// ===========================================
// ASKROA MODEL SYSTEM
// ===========================================
enum ModelTier { free, basic, pro, elite }

extension ModelTierExt on ModelTier {
  String get label {
    switch (this) {
      case ModelTier.free:  return 'Free';
      case ModelTier.basic: return 'Monthly';
      case ModelTier.pro:   return 'Pro+';
      case ModelTier.elite: return 'Ultra Pro';
    }
  }
  String get backendPlanKey {
    switch (this) {
      case ModelTier.free:  return 'free';
      case ModelTier.basic: return 'monthly';
      case ModelTier.pro:   return 'monthly_max';
      case ModelTier.elite: return 'monthly_ultra_max';
    }
  }
  Color get badgeColor {
    switch (this) {
      case ModelTier.free:  return const Color(0xFF34C759);
      case ModelTier.basic: return const Color(0xFF007AFF);
      case ModelTier.pro:   return const Color(0xFFFFD700);
      case ModelTier.elite: return const Color(0xFFFF6B35);
    }
  }
  String get priceLabel {
    switch (this) {
      case ModelTier.free:  return 'Free forever';
      case ModelTier.basic: return '\$26/month';
      case ModelTier.pro:   return '\$99/month';
      case ModelTier.elite: return '\$550/month';
    }
  }
}

@immutable
class AskroaModelInfo {
  final String id, displayName, provider, description;
  final ModelTier tier;
  final bool supportsThinking, supportsVision, supportsCode, isFast,
      isImageModel, isAudioModel, isVideoModel, isMusicModel, is3DModel;
  final String? requiredPlan;

  const AskroaModelInfo({
    required this.id, required this.displayName, required this.provider,
    required this.tier, required this.description,
    this.supportsThinking = false, this.supportsVision = false,
    this.supportsCode = false, this.isFast = false,
    this.isImageModel = false, this.isAudioModel = false,
    this.isVideoModel = false, this.isMusicModel = false,
    this.is3DModel = false,
    this.requiredPlan,
  });

  AskroaModelInfo withRequiredPlan(String? plan) => AskroaModelInfo(
    id: id, displayName: displayName, provider: provider, tier: tier,
    description: description, supportsThinking: supportsThinking,
    supportsVision: supportsVision, supportsCode: supportsCode,
    isFast: isFast, isImageModel: isImageModel,
    isAudioModel: isAudioModel, isVideoModel: isVideoModel,
    isMusicModel: isMusicModel, is3DModel: is3DModel, requiredPlan: plan,
  );

  // FIX: effectivePlan property — used by UI's _countModels
  String get effectivePlan => requiredPlan ?? tier.backendPlanKey;

  String get planLabel {
    final p = requiredPlan ?? tier.backendPlanKey;
    switch (p.toLowerCase().trim()) {
      case 'free':      return '';
      case 'monthly':   return 'Pro';
      case 'monthly_max': return 'Pro+';
      case 'monthly_ultra_max': return 'Ultra Pro';
      default:          return '';
    }
  }

  Color get planLabelColor {
    final p = requiredPlan ?? tier.backendPlanKey;
    switch (p.toLowerCase().trim()) {
      case 'monthly':   return const Color(0xFF007AFF);
      case 'monthly_max': return const Color(0xFFFFD700);
      case 'monthly_ultra_max': return const Color(0xFFFF6B35);
      default:          return const Color(0xFF34C759);
    }
  }

  IconData get typeIcon {
    if (isImageModel)     return Icons.image_outlined;
    if (isAudioModel)     return Icons.mic_none_outlined;
    if (isVideoModel)     return Icons.videocam_outlined;
    if (isMusicModel)     return Icons.music_note_outlined;
    if (is3DModel)        return Icons.view_in_ar_outlined;
    if (supportsThinking) return Icons.psychology_outlined;
    if (supportsVision)   return Icons.image_search_outlined;
    if (supportsCode)     return Icons.code_outlined;
    if (isFast)           return Icons.bolt_outlined;
    return Icons.chat_bubble_outline_rounded;
  }

  String get typeLabel {
    if (isImageModel)     return 'Image';
    if (isAudioModel)     return 'Audio';
    if (isVideoModel)     return 'Video';
    if (isMusicModel)     return 'Music';
    if (is3DModel)        return '3D';
    if (supportsThinking) return 'Thinking';
    if (supportsVision)   return 'Vision';
    if (supportsCode)     return 'Code';
    return 'Text';
  }
}

// FIX #29: canUserAccessModel — was called canUserAccessTier but UI uses canUserAccessModel
bool canUserAccessModel(String userPlan, AskroaModelInfo model) {
  return canUserAccessTier(userPlan, model.tier);
}

// =============================================================================
// AGENTIC MODE — three-way mode selector (Normal / Auto / Agentic).
//
// Kept as its OWN enum + helper, deliberately not folded into
// ModelSelectionState.isAutoMode, so nothing about the existing per-model
// auto-select behavior changes. AppMode is a separate, higher-level toggle
// that sits above model selection: Agentic mode has its own execution path
// entirely (see AgenticSessionNotifier further below), while Normal and Auto
// both still go through the existing chat/model-selection flow unchanged.
// =============================================================================

enum AppMode { normal, auto, agentic }

/// Single source of truth for "can this plan use Agentic mode at all".
/// Mirrors main.py's _agentic_daily_cap_for exactly (free/monthly => 0,
/// monthly_max/monthly_ultra_max => unlocked). If the backend plan slugs
/// ever change, this and main.py's version must be updated together — they
/// are two copies of the same rule and can silently drift out of sync
/// otherwise.
bool isAgenticUnlockedForPlan(String userPlan) {
  return userPlan == 'monthly_max' || userPlan == 'monthly_ultra_max';
}

/// Auto mode is only ever shown once Agentic is unlocked, per explicit
/// product decision: a Free/Monthly user sees only Normal (+ a
/// locked/greyed Agentic entry), never Auto at all — Auto is not a
/// consolation-prize feature, it ships as part of the same unlocked tier
/// as Agentic.
bool isAutoModeVisibleForPlan(String userPlan) => isAgenticUnlockedForPlan(userPlan);

bool canUserAccessTier(String userPlan, ModelTier tier) {
  final normalised = switch (userPlan.toLowerCase().trim()) {
    'monthly'   => 'monthly',
    'monthly_max' => 'monthly_max',
    'monthly_ultra_max' => 'monthly_ultra_max',
    'pro'       => 'monthly_max',
    'elite'     => 'monthly_ultra_max',
    'basic'     => 'monthly',
    _           => 'free',
  };
  switch (tier) {
    case ModelTier.free:  return true;
    case ModelTier.basic: return normalised != 'free';
    case ModelTier.pro:   return normalised == 'monthly_max' || normalised == 'monthly_ultra_max';
    case ModelTier.elite: return normalised == 'monthly_ultra_max';
  }
}

const List<AskroaModelInfo> kAskroaModels = [

  // ══════════════════════════════════════════════════════════════════════════
  // FREE  —  1 LLM + 1 Image only
  // Video, Music, 3D: Pro+ এবং Ultra Pro তে পাওয়া যাবে।
  // API cost: ~$0.01/user/month। Open-source / zero-marginal-cost only.
  // ══════════════════════════════════════════════════════════════════════════

  AskroaModelInfo(
    id: 'llama-3.3-70b-versatile', displayName: 'Llama 3.3 70B',
    provider: 'groq', tier: ModelTier.free,
    description: 'Fast open-source LLM via Groq. 5 messages/day.',
    isFast: true,
  ),
  // Image: FLUX.1 [schnell] — Apache 2.0, ~$0.003/image. 3 images/day quota.
  AskroaModelInfo(
    id: 'flux-1-schnell', displayName: 'FLUX.1 Schnell',
    provider: 'replicate', tier: ModelTier.free,
    description: 'Open-source image generation. 3 images/day free.',
    isImageModel: true,
  ),

  // ══════════════════════════════════════════════════════════════════════════
  // MONTHLY $26/mo  —  5 LLM + 1 Image + 1 Video + 1 Music
  // 3D generation শুরু হবে Pro+ থেকে।
  // API cost target: ≤$8/mo avg user.
  // ══════════════════════════════════════════════════════════════════════════

  AskroaModelInfo(
    id: 'gemini-2.0-flash', displayName: 'Gemini 2.0 Flash',
    provider: 'google', tier: ModelTier.basic,
    description: 'Fast multimodal. 1M context, vision support.',
    supportsVision: true, isFast: true,
  ),
  AskroaModelInfo(
    id: 'gpt-4o-mini', displayName: 'GPT-4o Mini',
    provider: 'openai', tier: ModelTier.basic,
    description: 'Affordable fast OpenAI model with vision.',
    supportsVision: true, isFast: true,
  ),
  AskroaModelInfo(
    id: 'gpt-4o', displayName: 'GPT-4o',
    provider: 'openai', tier: ModelTier.basic,
    description: 'OpenAI flagship multimodal model.',
    supportsVision: true,
  ),
  // UPDATE: claude-sonnet-4-5 → claude-sonnet-4-6 (latest Sonnet)
  AskroaModelInfo(
    id: 'claude-sonnet-4-6', displayName: 'Claude Sonnet 4.6',
    provider: 'anthropic', tier: ModelTier.basic,
    description: 'Smart, efficient Anthropic model. 1M context.',
    supportsVision: true, isFast: true,
  ),
  AskroaModelInfo(
    id: 'gemini-2.5-flash', displayName: 'Gemini 2.5 Flash',
    provider: 'google', tier: ModelTier.basic,
    description: 'Fast reasoning with thinking mode. 1M context.',
    supportsVision: true, supportsThinking: true, isFast: true,
  ),
  // Image: FLUX.2 [dev] — open-weights, 4MP, multi-reference. 100 images/month.
  AskroaModelInfo(
    id: 'flux-2-dev', displayName: 'FLUX.2 Dev',
    provider: 'together', tier: ModelTier.basic,
    description: 'High-quality open-source image gen. 100 images/month.',
    isImageModel: true,
  ),
  // Video: Kling 2.1 — ~$0.12/clip. 50 clips/month, max 10s.
  AskroaModelInfo(
    id: 'kling-2-1', displayName: 'Kling 2.1',
    provider: 'kling', tier: ModelTier.basic,
    description: 'AI video generation. 50 clips/month (10s max).',
    isVideoModel: true,
  ),
  // Music: Stable Audio 2.0 — ~$0.01/track. 100 tracks/month, 90s max.
  AskroaModelInfo(
    id: 'stable-audio-2', displayName: 'Stable Audio 2.0',
    provider: 'stability', tier: ModelTier.basic,
    description: 'AI music generation. 100 tracks/month (90s max).',
    isMusicModel: true,
  ),

  // ══════════════════════════════════════════════════════════════════════════
  // PRO+ $99/mo  —  9 LLM + 2 Image + 1 Video + 1 Music
  // API cost target: ≤$45/mo power user.
  // ══════════════════════════════════════════════════════════════════════════

  AskroaModelInfo(
    id: 'claude-opus-4-8', displayName: 'Claude Opus 4.8',
    provider: 'anthropic', tier: ModelTier.pro,
    description: 'Anthropic flagship. 1M context, agentic coding, reasoning.',
    supportsVision: true, supportsThinking: true,
  ),
  AskroaModelInfo(
    id: 'gemini-2.5-pro', displayName: 'Gemini 2.5 Pro',
    provider: 'google', tier: ModelTier.pro,
    description: 'Advanced multimodal. 2M context, deep thinking.',
    supportsVision: true, supportsThinking: true,
  ),
  AskroaModelInfo(
    id: 'grok-3', displayName: 'Grok 3',
    provider: 'xai', tier: ModelTier.pro,
    description: 'xAI flagship. Strong reasoning and analysis.',
  ),
  AskroaModelInfo(
    id: 'grok-3-mini', displayName: 'Grok 3 Mini',
    provider: 'xai', tier: ModelTier.pro,
    description: 'Fast xAI model with extended thinking.',
    supportsThinking: true, isFast: true,
  ),
  AskroaModelInfo(
    id: 'deepseek-r1', displayName: 'DeepSeek R1',
    provider: 'deepseek', tier: ModelTier.pro,
    description: 'SOTA open-source reasoning model with CoT.',
    supportsThinking: true,
  ),
  // UPDATE: deepseek-v3 → deepseek-v4-flash
  // deepseek-v3 deprecated July 24 2026 (routing to v4-flash since April 24).
  // V4-Flash: 1M context (was 128K), $0.14/$0.28/MTok, dual thinking mode.
  AskroaModelInfo(
    id: 'deepseek-v4-flash', displayName: 'DeepSeek V4 Flash',
    provider: 'deepseek', tier: ModelTier.pro,
    description: 'DeepSeek V4 fast tier. 1M context, thinking mode, cost-efficient.',
    supportsThinking: true, isFast: true,
  ),
  AskroaModelInfo(
    id: 'llama-4-maverick', displayName: 'Llama 4 Maverick',
    provider: 'together', tier: ModelTier.pro,
    description: 'Meta multimodal. 512K context, vision.',
    supportsVision: true,
  ),
  AskroaModelInfo(
    id: 'qwen-qwq-32b', displayName: 'Qwen QwQ 32B',
    provider: 'groq', tier: ModelTier.pro,
    description: 'Alibaba reasoning model via Groq. Fast thinking.',
    supportsThinking: true, isFast: true,
  ),
  AskroaModelInfo(
    id: 'mistral-large-2411', displayName: 'Mistral Large',
    provider: 'together', tier: ModelTier.pro,
    description: 'Mistral flagship. Strong coding and instruction-following.',
  ),
  // Image: SD 3.5 Large — huge LoRA ecosystem. 200 images/month.
  AskroaModelInfo(
    id: 'stable-diffusion-3-5', displayName: 'Stable Diffusion 3.5',
    provider: 'stability', tier: ModelTier.pro,
    description: 'SD 3.5 Large — artistic control, huge LoRA ecosystem. 200/month.',
    isImageModel: true,
  ),
  // Image: FLUX.2 Dev Pro+ quota — 500 images/month, 4MP resolution.
  AskroaModelInfo(
    id: 'flux-2-dev-pro', displayName: 'FLUX.2 Dev (Pro+)',
    provider: 'together', tier: ModelTier.pro,
    description: 'FLUX.2 Dev with 500 image/month quota. 4MP resolution.',
    isImageModel: true,
  ),
  // Video: Kling 2.1 Pro+ quota — 150 clips/month, max 10s.
  AskroaModelInfo(
    id: 'kling-2-1-extended', displayName: 'Kling 2.1 (Pro+)',
    provider: 'kling', tier: ModelTier.pro,
    description: 'Kling 2.1 with 150 clips/month quota (10s max).',
    isVideoModel: true,
  ),
  // Music: Stable Audio 2.0 Pro+ quota — 500 tracks/month, 3min max.
  AskroaModelInfo(
    id: 'stable-audio-2-pro', displayName: 'Stable Audio 2.0 (Pro+)',
    provider: 'stability', tier: ModelTier.pro,
    description: 'AI music. 500 tracks/month, up to 3 min per track.',
    isMusicModel: true,
  ),
  // 3D: Tripo AI — fastest 3D gen, 8s avg, game-ready topology, GLB/FBX/OBJ.
  // Cost: ~$0.10/model via Tripo API. Pro+: 30 models/month.
  // Best for: game assets, props, product visualization.
  AskroaModelInfo(
    id: 'tripo-ai', displayName: 'Tripo AI',
    provider: 'tripo', tier: ModelTier.pro,
    description: '3D model generation. Fast, game-ready topology. 30 models/month.',
    is3DModel: true,
  ),
  // 3D: Meshy-6 — best text-to-3D quality, PBR textures, stylized/cartoon.
  // Cost: ~$0.15/model via Meshy API. Pro+: 20 models/month.
  AskroaModelInfo(
    id: 'meshy-6', displayName: 'Meshy 6',
    provider: 'meshy', tier: ModelTier.pro,
    description: '3D generation with PBR textures. Best stylized output. 20 models/month.',
    is3DModel: true,
  ),

  // ══════════════════════════════════════════════════════════════════════════
  // ULTRA PRO $550/mo  —  All models. Margin target: 57-65%.
  // ══════════════════════════════════════════════════════════════════════════

  // NEW: claude-fable-5 — Anthropic Mythos-class, June 9 2026, $10/$50/MTok.
  // Replaces: claude-opus-4-5-thinking (older, lower benchmark, less popular).
  // Fable 5 = public Mythos model, SWE-Bench Pro 80.3% (next-best 69.2%).
  AskroaModelInfo(
    id: 'claude-fable-5', displayName: 'Claude Fable 5',
    provider: 'anthropic', tier: ModelTier.elite,
    description: 'Anthropic Mythos-class. Most capable public model. 1M context.',
    supportsVision: true, supportsThinking: true,
  ),
  // UPDATE: deepseek-r2 (never released) → deepseek-v4-pro
  // V4 Pro: 1.6T MoE, 49B active, 1M context, $1.74/$3.48/MTok. Apr 24 2026.
  AskroaModelInfo(
    id: 'deepseek-v4-pro', displayName: 'DeepSeek V4 Pro',
    provider: 'deepseek', tier: ModelTier.elite,
    description: 'DeepSeek flagship. 1.6T MoE, 1M context, SOTA open reasoning.',
    supportsThinking: true,
  ),
  AskroaModelInfo(
    id: 'gpt-4-5', displayName: 'GPT-4.5',
    provider: 'openai', tier: ModelTier.elite,
    description: 'OpenAI most capable model. Vision + reasoning.',
    supportsVision: true,
  ),
  AskroaModelInfo(
    id: 'gemini-2.5-pro-exp', displayName: 'Gemini 2.5 Pro Deep Think',
    provider: 'google', tier: ModelTier.elite,
    description: 'Gemini with deep thinking mode. 2M context.',
    supportsVision: true, supportsThinking: true,
  ),
  AskroaModelInfo(
    id: 'grok-3-5', displayName: 'Grok 3.5',
    provider: 'xai', tier: ModelTier.elite,
    description: 'xAI next-gen reasoning.',
    supportsThinking: true,
  ),
  AskroaModelInfo(
    id: 'llama-4-scout', displayName: 'Llama 4 Scout',
    provider: 'groq', tier: ModelTier.elite,
    description: 'Meta Llama 4 multimodal via Groq. Fast.',
    supportsVision: true, isFast: true,
  ),
  AskroaModelInfo(
    id: 'llama-4-behemoth', displayName: 'Llama 4 Behemoth',
    provider: 'together', tier: ModelTier.elite,
    description: "Meta's largest model. Vision + thinking.",
    supportsVision: true, supportsThinking: true,
  ),
  AskroaModelInfo(
    id: 'qwen-2-5-72b', displayName: 'Qwen 2.5 72B',
    provider: 'together', tier: ModelTier.elite,
    description: "Alibaba's strongest open model. Vision support.",
    supportsVision: true,
  ),
  AskroaModelInfo(
    id: 'mistral-large-thinking', displayName: 'Mistral Large Thinking',
    provider: 'together', tier: ModelTier.elite,
    description: 'Mistral with extended reasoning mode.',
    supportsThinking: true,
  ),
  AskroaModelInfo(
    id: 'nemotron-70b', displayName: 'Nemotron 70B',
    provider: 'groq', tier: ModelTier.elite,
    description: 'NVIDIA/Meta SOTA model via Groq. Fast.',
    isFast: true,
  ),
  // UPDATE: claude-sonnet-4-5-thinking → claude-sonnet-4-6-thinking
  AskroaModelInfo(
    id: 'claude-sonnet-4-6-thinking', displayName: 'Claude Sonnet 4.6 Thinking',
    provider: 'anthropic', tier: ModelTier.elite,
    description: 'Extended thinking enabled Sonnet. Fast + smart.',
    supportsVision: true, supportsThinking: true, isFast: true,
  ),
  AskroaModelInfo(
    id: 'gpt-o3', displayName: 'GPT o3',
    provider: 'openai', tier: ModelTier.elite,
    description: 'OpenAI advanced reasoning. Vision + thinking.',
    supportsVision: true, supportsThinking: true,
  ),
  AskroaModelInfo(
    id: 'gpt-o4-mini', displayName: 'GPT o4 Mini',
    provider: 'openai', tier: ModelTier.elite,
    description: 'Fast OpenAI reasoning. Vision + thinking.',
    supportsVision: true, supportsThinking: true, isFast: true,
  ),
  AskroaModelInfo(
    id: 'gemini-2.0-flash-thinking', displayName: 'Gemini 2.0 Flash Thinking',
    provider: 'google', tier: ModelTier.elite,
    description: 'Gemini Flash with thinking mode. Fast.',
    supportsVision: true, supportsThinking: true, isFast: true,
  ),
  AskroaModelInfo(
    id: 'command-r-plus', displayName: 'Command R+',
    provider: 'together', tier: ModelTier.elite,
    description: 'Cohere RAG-optimised model for document work.',
  ),
  // Image: FLUX.2 Pro — commercial, highest quality. 1000 images/month.
  AskroaModelInfo(
    id: 'flux-2-pro', displayName: 'FLUX.2 Pro',
    provider: 'wavespeed', tier: ModelTier.elite,
    description: 'Commercial-grade FLUX. Highest quality. 1000 images/month.',
    isImageModel: true,
  ),
  // Image: Imagen 4 — Google photorealism. ~$0.04/image. 500 images/month.
  AskroaModelInfo(
    id: 'imagen-4', displayName: 'Imagen 4',
    provider: 'google', tier: ModelTier.elite,
    description: 'Google photorealism leader. 500 images/month.',
    isImageModel: true,
  ),
  // Video: Kling 2.1 Pro — ~$0.25/clip. 200 clips/month, max 30s.
  AskroaModelInfo(
    id: 'kling-2-1-pro', displayName: 'Kling 2.1 Pro',
    provider: 'kling', tier: ModelTier.elite,
    description: 'Pro video generation. 200 clips/month, up to 30s.',
    isVideoModel: true,
  ),
  // Video: Wan 2.1 Pro — ~$0.15/clip via Together AI. 150 clips/month.
  AskroaModelInfo(
    id: 'wan-2-1-pro', displayName: 'Wan 2.1 Pro',
    provider: 'together', tier: ModelTier.elite,
    description: 'High-quality open video model. 150 clips/month.',
    isVideoModel: true,
  ),
  // Music: Udio v2 — ~$0.05/track. 300 tracks/month, max 4min.
  AskroaModelInfo(
    id: 'udio-v2', displayName: 'Udio v2',
    provider: 'udio', tier: ModelTier.elite,
    description: 'Professional AI music. 300 tracks/month, up to 4 min.',
    isMusicModel: true,
  ),
  // 3D: Hunyuan3D 3.5 — Tencent, <60s gen, 8K PBR textures, 1.5M polygon.
  // Cost via 3D AI Studio API: ~$0.25/model. Elite: 100 models/month.
  // Best for: photorealistic characters, product assets, AR/VR.
  AskroaModelInfo(
    id: 'hunyuan3d-3-5', displayName: 'Hunyuan3D 3.5',
    provider: '3daistudio', tier: ModelTier.elite,
    description: 'Photorealistic 3D. 8K PBR textures, <60s gen. 100 models/month.',
    is3DModel: true,
  ),
  // 3D: TRELLIS-2 (Microsoft) — best image-to-3D, clean topology, GLB/USD output.
  // Cost via API: ~$0.20/model. Elite: 100 models/month.
  // Best for: product catalogues, ecommerce 3D, architectural visualization.
  AskroaModelInfo(
    id: 'trellis-2', displayName: 'TRELLIS-2',
    provider: 'pixazo', tier: ModelTier.elite,
    description: 'Microsoft image-to-3D. Cleanest topology, GLB/USD export. 100/month.',
    is3DModel: true,
  ),
  // 3D: Rodin AI (Hyper3D/ByteDance) — best for photorealistic human characters.
  // Cost: pay-per-gen ~$0.40/model. Elite: 50 models/month.
  AskroaModelInfo(
    id: 'rodin-ai', displayName: 'Rodin AI',
    provider: 'hyper3d', tier: ModelTier.elite,
    description: 'Photorealistic human character 3D gen. 50 models/month.',
    is3DModel: true,
  ),
];

AskroaModelInfo? modelInfoFromAnyId(String? rawId) {
  if (rawId == null) return null;
  try { return kAskroaModels.firstWhere((m) => m.id == rawId); } catch (_) {}
  final lc = rawId.toLowerCase();
  for (final m in kAskroaModels) {
    if (lc.contains(m.id.toLowerCase()) || m.id.toLowerCase().contains(lc) ||
        lc.contains(m.displayName.toLowerCase().replaceAll(' ', '-'))) return m;
  }
  return null;
}

@immutable
class ModelSelectionState {
  final Map<String, String?> sessionModels;
  final String? activeSessionId;
  final bool isSyncing, isAutoMode;
  const ModelSelectionState({this.sessionModels = const {}, this.activeSessionId, this.isSyncing = false, this.isAutoMode = true});
  String? get effectiveModelId => isAutoMode ? null : (activeSessionId == null ? null : sessionModels[activeSessionId!]);
  bool get isManual => !isAutoMode && effectiveModelId != null;
  ModelSelectionState copyWith({
    Map<String, String?>? sessionModels, String? activeSessionId,
    bool clearActiveSession = false, bool? isSyncing, bool? isAutoMode,
  }) => ModelSelectionState(
    sessionModels: sessionModels ?? this.sessionModels,
    activeSessionId: clearActiveSession ? null : (activeSessionId ?? this.activeSessionId),
    isSyncing: isSyncing ?? this.isSyncing,
    isAutoMode: isAutoMode ?? this.isAutoMode,
  );
}

class ModelSelectionNotifier extends StateNotifier<ModelSelectionState> {
  final Ref _ref;
  ProductionLogger? _logger;
  ModelSelectionNotifier(this._ref) : super(const ModelSelectionState()) {
    _logger = _ref.read(loggerProvider);
    _restoreStatusFromBackend();
  }

  Future<void> _restoreStatusFromBackend() async {
    try {
      final apiAsync = _ref.read(apiServiceProvider);
      apiAsync.whenData((api) async {
        try {
          final status = await api.getModelSelectStatus();
          final isAuto = status['auto_mode'] == true;
          final mid = status['model_id'] as String?;
          if (isAuto || mid == null) {
            state = state.copyWith(isAutoMode: true);
          } else {
            final sid = state.activeSessionId;
            if (sid != null && mid.isNotEmpty) {
              final updated = Map<String, String?>.from(state.sessionModels);
              updated[sid] = mid;
              state = state.copyWith(sessionModels: updated, isAutoMode: false);
            } else {
              state = state.copyWith(isAutoMode: false);
            }
          }
          _logger?.d('[ModelSelect] Restored: auto=$isAuto model=$mid');
        } catch (e, stack) {
          // FIX: ছিল missing — এখন logged
          _logger?.w('[ModelSelect] Restore from backend failed', error: e, stackTrace: stack);
        }
      });
    } catch (e, stack) {
      _logger?.w('[ModelSelect] _restoreStatusFromBackend failed', error: e, stackTrace: stack);
    }
  }

  void setActiveSession(String sessionId) => state = state.copyWith(activeSessionId: sessionId);

  void removeSession(String sessionId) {
    final updated = Map<String, String?>.from(state.sessionModels)..remove(sessionId);
    final newActiveId = state.activeSessionId == sessionId ? null : state.activeSessionId;
    state = state.copyWith(sessionModels: updated, clearActiveSession: newActiveId == null, activeSessionId: newActiveId);
    _logger?.d('[ModelSelect] Session removed: $sessionId');
  }

  Future<bool> selectModelAsync({required String sessionId, required String modelId, required dynamic apiService}) async {
    if (modelId == 'auto') return enableAutoMode(apiService: apiService);
    state = state.copyWith(isSyncing: true);
    try {
      // apiService is ProductionApiService passed as dynamic — selectModelForSession exists on it
      final Map<String, dynamic> result = await apiService.selectModelForSession(
          sessionId: sessionId, modelId: modelId);
      if (result['success'] == true && result['allowed'] == true) {
        final updated = Map<String, String?>.from(state.sessionModels);
        updated[sessionId] = modelId;
        state = state.copyWith(sessionModels: updated, activeSessionId: sessionId, isSyncing: false, isAutoMode: false);
        _logger?.i('[ModelSelect] Manual pin: model=$modelId session=$sessionId');
        return true;
      } else {
        _logger?.w('[ModelSelect] Backend denied model=$modelId: ${result['detail'] ?? result['message']}');
        state = state.copyWith(isSyncing: false);
        return false;
      }
    } catch (e, stack) {
      _logger?.e('[ModelSelect] selectModelAsync failed', error: e, stackTrace: stack);
      state = state.copyWith(isSyncing: false);
      return false;
    }
  }

  void selectModel(String sessionId, String modelId) {
    if (modelId == 'auto') { state = state.copyWith(isAutoMode: true); return; }
    final updated = Map<String, String?>.from(state.sessionModels);
    updated[sessionId] = modelId;
    state = state.copyWith(sessionModels: updated, activeSessionId: sessionId, isAutoMode: false);
  }

  Future<bool> enableAutoMode({required dynamic apiService}) async {
    state = state.copyWith(isSyncing: true);
    try {
      await apiService.selectModelForSession(sessionId: '', modelId: 'auto');
    } catch (e, stack) {
      _logger?.w('[ModelSelect] Backend auto-mode set failed (ignoring)', error: e, stackTrace: stack);
    }
    state = state.copyWith(sessionModels: const {}, isAutoMode: true, isSyncing: false);
    _logger?.i('[ModelSelect] Auto mode enabled');
    return true;
  }

  Future<void> clearManualSelectionAsync({required String sessionId, required dynamic apiService}) async {
    try {
      await apiService.clearModelSelection();
    } catch (e, stack) {
      _logger?.w('[ModelSelect] Backend clear failed (ignoring)', error: e, stackTrace: stack);
    }
    final updated = Map<String, String?>.from(state.sessionModels);
    updated.remove(sessionId);
    state = state.copyWith(sessionModels: updated, isAutoMode: true);
  }

  void clearManualSelection(String sessionId) {
    final updated = Map<String, String?>.from(state.sessionModels);
    updated.remove(sessionId);
    state = state.copyWith(sessionModels: updated, isAutoMode: true);
  }

  void onNewChat(String sessionId) {
    state = state.copyWith(activeSessionId: sessionId);
    _logger?.d('[ModelSelect] New chat session=$sessionId, autoMode=${state.isAutoMode}');
  }

  String? modelForSession(String sessionId) => state.isAutoMode ? null : state.sessionModels[sessionId];
}

final modelSelectionProvider =
    StateNotifierProvider<ModelSelectionNotifier, ModelSelectionState>(
  (ref) => ModelSelectionNotifier(ref),
);

// =============================================================================
// AppMode state — Normal / Auto / Agentic, per chat session.
//
// This is intentionally a SEPARATE provider from modelSelectionProvider.
// modelSelectionProvider decides WHICH underlying AI model a message uses;
// AppModeNotifier decides WHICH EXECUTION PATH the message takes at all —
// Agentic mode calls POST /agentic/session/start and renders a step-by-step
// event stream (see AgenticSessionNotifier below), while Normal and Auto
// both still go through the existing chat send flow untouched.
// =============================================================================

@immutable
class AppModeState {
  final Map<String, AppMode> sessionModes;
  const AppModeState({this.sessionModes = const {}});

  AppMode modeFor(String? sessionId) =>
      sessionId == null ? AppMode.normal : (sessionModes[sessionId] ?? AppMode.normal);

  AppModeState copyWith({Map<String, AppMode>? sessionModes}) =>
      AppModeState(sessionModes: sessionModes ?? this.sessionModes);
}

class AppModeNotifier extends StateNotifier<AppModeState> {
  AppModeNotifier() : super(const AppModeState());

  /// Sets the mode for one session. Callers MUST have already checked
  /// isAgenticUnlockedForPlan (and isAutoModeVisibleForPlan for Auto) before
  /// calling this with anything other than AppMode.normal — this notifier
  /// itself does not re-check plan, because it has no access to the user
  /// object; the UI layer (which does have the user) is the enforcement
  /// point, exactly like modelSelectionProvider's own selectModel() call
  /// pattern in _ModelSheet, which checks canUserAccessModel before ever
  /// calling the notifier.
  void setMode(String sessionId, AppMode mode) {
    final updated = Map<String, AppMode>.from(state.sessionModes);
    updated[sessionId] = mode;
    state = state.copyWith(sessionModes: updated);
  }

  void onNewChat(String sessionId) {
    // Fresh sessions always start in Normal — Agentic/Auto must be
    // re-selected explicitly per session, never silently inherited from a
    // previous chat, since starting a new agentic session has real quota
    // and cost consequences (see enforce_and_consume_agentic_session in
    // main.py) that a user should always consciously opt into.
    final updated = Map<String, AppMode>.from(state.sessionModes);
    updated[sessionId] = AppMode.normal;
    state = state.copyWith(sessionModes: updated);
  }
}

final appModeProvider = StateNotifierProvider<AppModeNotifier, AppModeState>(
  (ref) => AppModeNotifier(),
);

@immutable
class ModelsByPlanState {
  final List<AskroaModelInfo> models;
  final bool isLoading;
  final String? error;
  const ModelsByPlanState({this.models = const [], this.isLoading = false, this.error});
  ModelsByPlanState copyWith({List<AskroaModelInfo>? models, bool? isLoading, String? error}) =>
      ModelsByPlanState(models: models ?? this.models, isLoading: isLoading ?? this.isLoading, error: error);
}

class ModelsByPlanNotifier extends StateNotifier<ModelsByPlanState> {
  final Ref _ref;
  ProductionLogger? _logger;
  ModelsByPlanNotifier(this._ref) : super(const ModelsByPlanState()) {
    _logger = _ref.read(loggerProvider);
    _fetch();
  }

  Future<void> _fetch() async {
    if (!mounted) return;
    state = state.copyWith(isLoading: true);
    try {
      final api  = await _ref.read(apiServiceProvider.future);
      final data = await api.fetchModelsByPlan();
      final merged = _merge(data);
      if (mounted) state = state.copyWith(models: merged, isLoading: false);
      _logger?.i('[ModelsByPlan] Fetched ${merged.length} models with plan info');
    } catch (e, stack) {
      _logger?.w('[ModelsByPlan] Fetch failed, falling back to static list', error: e, stackTrace: stack);
      if (mounted) state = state.copyWith(models: kAskroaModels, isLoading: false, error: e.toString());
    }
  }

  String _normalizePlan(String raw) {
    switch (raw.toLowerCase().trim()) {
      case 'free':      return 'free';
      case 'monthly': case 'basic': return 'monthly';
      case 'monthly_max': case 'pro': case 'pro+': return 'monthly_max';
      case 'monthly_ultra_max': case 'elite': case 'ultra_pro': case 'ultra pro': return 'monthly_ultra_max';
      default: return raw.toLowerCase().trim();
    }
  }

  List<AskroaModelInfo> _merge(Map<String, dynamic> data) {
    final Map<String, String> planByModelId = {};
    final modelsList = data['models'] as List?;
    if (modelsList != null) {
      for (final raw in modelsList) {
        final m    = raw as Map<String, dynamic>? ?? {};
        final id   = m['id'] as String? ?? m['model_id'] as String? ?? '';
        final plan = m['required_plan'] as String? ?? m['plan'] as String? ?? m['min_plan'] as String?;
        if (id.isNotEmpty && plan != null) planByModelId[id] = _normalizePlan(plan);
      }
    }
    const knownKeys = {'free', 'monthly', 'basic', 'monthly_max', 'pro', 'monthly_ultra_max', 'elite'};
    for (final entry in data.entries) {
      if (!knownKeys.contains(entry.key.toLowerCase())) continue;
      final ids = entry.value as List?;
      if (ids == null) continue;
      final normalizedPlan = _normalizePlan(entry.key);
      for (final id in ids) {
        final idStr = id as String? ?? '';
        if (idStr.isNotEmpty) planByModelId.putIfAbsent(idStr, () => normalizedPlan);
      }
    }
    return kAskroaModels.map((m) {
      final backendPlan = planByModelId[m.id];
      return backendPlan != null ? m.withRequiredPlan(backendPlan) : m;
    }).toList();
  }

  Future<void> refresh() => _fetch();
}

final modelsByPlanProvider =
    StateNotifierProvider<ModelsByPlanNotifier, ModelsByPlanState>(
  (ref) => ModelsByPlanNotifier(ref),
);

final modelPlanLabelProvider = Provider.family<String, String>((ref, modelId) {
  final models = ref.watch(modelsByPlanProvider).models;
  try { return models.firstWhere((m) => m.id == modelId).planLabel; } catch (_) { return ''; }
});

final modelPlanLabelColorProvider = Provider.family<Color, String>((ref, modelId) {
  final models = ref.watch(modelsByPlanProvider).models;
  try { return models.firstWhere((m) => m.id == modelId).planLabelColor; } catch (_) { return const Color(0xFF8E8E93); }
});

// ===========================================
// SUBSCRIPTION PLANS
// ===========================================
enum SubscriptionPlan {
  free(id: 'free', name: 'Free', price: 0.00, priceDisplay: 'Free',
      features: [
        'Basic Chat (100k context)',
        '5 Image Generations Daily',
        'Basic Search',
        'Rate limited during peak hours',
      ],
      limitations: ['1 hour rate limit on peak load']),

  monthly(id: 'monthly', name: 'Monthly Pro', price: 26.0, priceDisplay: '\$26/month',
      features: [
        'Advanced Chat (200k context)',
        'Advanced Search',
        'Advanced File Processing',
        '15 Images Daily',
        '3 Videos Daily',
        'No rate limiting',
        'Priority support',
      ],
      limitations: []),

  monthlyMax(id: 'monthly_max', name: 'Monthly Max Pro+', price: 99.00, priceDisplay: '\$99/month',
      features: [
        'Advanced Chat (500k context)',
        'All Monthly Pro Features',
        'Advanced AI Models',
        '6 Videos Daily',
        'Advanced Analytics',
        '20 Images Daily',
        'Priority queue — never rate limited',
      ],
      limitations: [], isPopular: true),

  monthlyUltraMax(id: 'monthly_ultra_max', name: 'Monthly Ultra Pro', price: 550.00, priceDisplay: '\$550/month',
      features: [
        '1.5 Million Chat Context',
        'All SOTA Models',
        'Early Access to new features',
        '40 Images Daily',
        '9 Videos Daily',
        'Dedicated priority server',
        'Zero rate limiting, ever',
      ],
      limitations: []);

  final String id, name, priceDisplay;
  final double price;
  final List<String> features, limitations;
  final bool isPopular;

  const SubscriptionPlan({
    required this.id, required this.name, required this.price,
    required this.priceDisplay, required this.features,
    this.limitations = const [], this.isPopular = false,
  });

  String get localizedPrice {
    if (id == 'free') return 'Free';
    return CurrencyLocalizationService.localizePrice(price, periodLabel: 'month');
  }

  String get monthlyEquivalent => localizedPrice;

  bool get isPremium => id != 'free';
}

// ===========================================
// DRIFT DATABASE TABLES
// ===========================================
@DataClassName('LocalChatMessage')
class LocalChatMessages extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get serverId => text().withLength(min: 1, max: 100)();
  TextColumn get sessionId => text().withLength(min: 1, max: 100)();
  TextColumn get text => text()();
  TextColumn get sender => text().withLength(min: 1, max: 50)();
  DateTimeColumn get timestamp => dateTime()();
  BoolColumn get isLiked => boolean().withDefault(const Constant(false))();
  BoolColumn get isDisliked => boolean().withDefault(const Constant(false))();
  BoolColumn get isReported => boolean().withDefault(const Constant(false))();
  TextColumn get parentMessageId => text().nullable()();
  TextColumn get attachments => text().nullable()();
  TextColumn get metadataJson => text().nullable()();
  BoolColumn get isSynced => boolean().withDefault(const Constant(false))();
  BoolColumn get isFailed => boolean().withDefault(const Constant(false))();
  TextColumn get errorMessage => text().nullable()();
  BoolColumn get isStreaming => boolean().withDefault(const Constant(false))();
  TextColumn get streamingText => text().nullable()();
  @override Set<Column> get primaryKey => {id};
  @override List<String> get customConstraints => ['UNIQUE(serverId)'];
}

@DataClassName('LocalChatSession')
class LocalChatSessions extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get serverId => text().withLength(min: 1, max: 100)();
  TextColumn get title => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  BoolColumn get isPinned => boolean().withDefault(const Constant(false))();
  // FIX SCHEMA-V7: titleLocked was missing from the DB table — only existed
  // in the Dart ChatSession model. Conversations with manual titles were
  // silently reverting to auto-title on every app restart because
  // LocalChatSessionsCompanion had no titleLocked field to write/read.
  BoolColumn get titleLocked => boolean().withDefault(const Constant(false))();
  TextColumn get category => text().nullable()();
  TextColumn get sessionDataJson => text().nullable()();
  BoolColumn get isSynced => boolean().withDefault(const Constant(false))();
  @override Set<Column> get primaryKey => {id};
  @override List<String> get customConstraints => ['UNIQUE(serverId)'];
}

@DataClassName('LocalImageHistory')
class LocalImageHistories extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get serverId => text().withLength(min: 1, max: 100)();
  TextColumn get url => text()();
  TextColumn get thumbnailUrl => text()();
  TextColumn get videoUrl => text().nullable()();
  TextColumn get prompt => text()();
  TextColumn get type => text()();
  DateTimeColumn get createdAt => dateTime()();
  TextColumn get sessionId => text().nullable()();
  TextColumn get metadataJson => text().nullable()();
  BoolColumn get isDownloaded => boolean().withDefault(const Constant(false))();
  TextColumn get localPath => text().nullable()();
  @override Set<Column> get primaryKey => {id};
  @override List<String> get customConstraints => ['UNIQUE(serverId)'];
}

@DataClassName('LocalUser')
class LocalUsers extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get serverId => text().withLength(min: 1, max: 100)();
  TextColumn get name => text()();
  TextColumn get email => text()();
  TextColumn get phone => text().nullable()();
  TextColumn get profileImage => text().nullable()();
  TextColumn get plan => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get subscriptionExpiry => dateTime().nullable()();
  IntColumn get dailyRequests => integer().withDefault(const Constant(0))();
  IntColumn get maxRequests => integer().withDefault(const Constant(5))();
  TextColumn get preferencesJson => text().withDefault(const Constant('{}'))();
  BoolColumn get isVoiceTrained => boolean().withDefault(const Constant(false))();
  DateTimeColumn get lastSynced => dateTime()();
  @override Set<Column> get primaryKey => {id};
  @override List<String> get customConstraints => ['UNIQUE(serverId)'];
}

@DataClassName('LocalOfflineQueue')
class LocalOfflineQueue extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get userId => text()();
  TextColumn get operation => text()();
  TextColumn get entity => text()();
  TextColumn get entityId => text()();
  TextColumn get data => text()();
  TextColumn get status => text().withDefault(const Constant('pending'))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get processedAt => dateTime().nullable()();
  TextColumn get errorMessage => text().nullable()();
  TextColumn get idempotencyKey => text().nullable()();
  IntColumn get retryCount => integer().withDefault(const Constant(0))();
  DateTimeColumn get nextRetryAt => dateTime().nullable()();
  @override Set<Column> get primaryKey => {id};
  @override List<String> get customConstraints => ['UNIQUE(idempotencyKey)'];
}

@DataClassName('LocalSyncMetadata')
class LocalSyncMetadata extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get userId => text()();
  TextColumn get entity => text()();
  DateTimeColumn get lastSync => dateTime()();
  @override Set<Column> get primaryKey => {id};
  @override List<String> get customConstraints => ['UNIQUE(userId, entity)'];
}

// ===========================================
// DRIFT DATABASE
// ===========================================
@DriftDatabase(tables: [LocalChatMessages, LocalChatSessions, LocalImageHistories, LocalUsers, LocalOfflineQueue, LocalSyncMetadata])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override int get schemaVersion => 7;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        await m.createAll();
        await customStatement('CREATE INDEX idx_messages_session_id ON local_chat_messages (session_id);');
        await customStatement('CREATE INDEX idx_messages_timestamp ON local_chat_messages (timestamp);');
        await customStatement('CREATE INDEX idx_sessions_updated_at ON local_chat_sessions (updated_at);');
        await customStatement('CREATE INDEX idx_images_created_at ON local_image_histories (created_at);');
        await customStatement('CREATE INDEX idx_queue_created_at ON local_offline_queue (created_at);');
        await customStatement('CREATE INDEX IF NOT EXISTS idx_messages_session_ts ON local_chat_messages (session_id, timestamp DESC);');
        await customStatement('CREATE INDEX IF NOT EXISTS idx_messages_unsynced ON local_chat_messages (is_synced) WHERE is_synced = 0;');
        await customStatement('CREATE INDEX IF NOT EXISTS idx_sessions_pinned_updated ON local_chat_sessions (is_pinned DESC, updated_at DESC);');
        await customStatement('CREATE INDEX IF NOT EXISTS idx_queue_pending ON local_offline_queue (status, created_at) WHERE status = \'pending\';');
        // FIX SCHEMA-V7-PARITY: fresh installs run onCreate, not onUpgrade,
        // so idx_sessions_title_locked (created below in onUpgrade's
        // from<7 branch) was never created for new users, only for users
        // upgrading from an older schema. titleLocked column already
        // exists via m.createAll() above; this adds the matching index so
        // fresh-install and upgraded databases get identical query plans.
        await customStatement('CREATE INDEX IF NOT EXISTS idx_sessions_title_locked ON local_chat_sessions (title_locked) WHERE title_locked = 1;');
      },
      onUpgrade: (Migrator m, int from, int to) async {
        // FIX-DB-2: Migration শুরুর আগে busy_timeout বাড়ানো হচ্ছে।
        // Background queries (auto-save, sync) যদি চলে থাকে, তাহলে
        // migration 10 সেকেন্ড পর্যন্ত অপেক্ষা করবে lock release এর জন্য।
        // Connection-level PRAGMA ইতিমধ্যে 5000ms, migration এর জন্য 10000ms।
        try {
          await customStatement('PRAGMA busy_timeout=10000;');
        } catch (_) {} // PRAGMA failure non-fatal
        try {
          if (from < 2) await m.addColumn(localChatMessages, localChatMessages.parentMessageId);
          if (from < 3) await m.addColumn(localChatMessages, localChatMessages.metadataJson);
          if (from < 4) await m.createTable(localOfflineQueue);
          if (from < 5) await m.createTable(localSyncMetadata);
          if (from < 6) {
            await m.addColumn(localUsers, localUsers.preferencesJson);
            await m.addColumn(localUsers, localUsers.isVoiceTrained);
            await customStatement("UPDATE local_users SET preferences_json = '{}' WHERE preferences_json IS NULL;");
            await customStatement("UPDATE local_users SET is_voice_trained = 0 WHERE is_voice_trained IS NULL;");
            await customStatement("UPDATE local_users SET last_synced = datetime('now') WHERE last_synced IS NULL;");
            await customStatement("UPDATE local_chat_messages SET is_synced = 0 WHERE is_synced IS NULL;");
            await customStatement("UPDATE local_chat_messages SET is_failed = 0 WHERE is_failed IS NULL;");
            await customStatement("UPDATE local_chat_messages SET is_streaming = 0 WHERE is_streaming IS NULL;");
          }
          // FIX SCHEMA-V7: add title_locked column to local_chat_sessions.
          // ChatSession.titleLocked is referenced throughout the codebase (prevents
          // auto-rename after first user message) but the column was missing from the
          // DB table — INSERT companions silently ignored it, causing titleLocked to
          // reset to false on every cold-start. Also adds idx_sessions_title_locked
          // partial index for sessions whose titles have been manually set.
          if (from < 7) {
            await customStatement(
              "ALTER TABLE local_chat_sessions ADD COLUMN title_locked INTEGER NOT NULL DEFAULT 0;"
            );
            await customStatement(
              "CREATE INDEX IF NOT EXISTS idx_sessions_title_locked "
              "ON local_chat_sessions (title_locked) WHERE title_locked = 1;"
            );
          }
        } catch (e, stack) {
          // FIX-DB-MIGRATION-CRASHLOOP: previously this swallowed the error
          // and returned normally. Drift only persists the new schemaVersion
          // into SQLite's user_version when onUpgrade completes WITHOUT
          // throwing — it has no way to know a step inside was silently
          // skipped. That meant a failed ALTER TABLE / addColumn (e.g. from
          // a full disk or transient I/O error) still got recorded as
          // "migrated to version $to". The missing column then caused a
          // runtime "no such column" crash the next time any code touched
          // it — AND the migration was never retried on subsequent app
          // launches, because Drift saw the stored version already equal to
          // schemaVersion. The app was then permanently broken for that
          // user until a reinstall/data-clear.
          //
          // Rethrowing means Drift will NOT record the version bump, so:
          //   - the app fails fast (visible in Crashlytics) instead of
          //     limping along with a half-migrated schema, and
          //   - the migration is retried in full on the next app launch,
          //     which recovers automatically once the transient cause
          //     (e.g. disk full) is gone.
          ProductionLogger._instance?.e(
              '[DB Migration] onUpgrade $from→$to failed — rethrowing so Drift '
              'does not record a partial migration as complete', error: e, stackTrace: stack);
          if (kDebugMode) print('[DB Migration] onUpgrade $from→$to failed: $e\n$stack');
          rethrow;
        } finally {
          // FIX-DB-2: Migration শেষে (success বা fail উভয়তেই) busy_timeout ৫০০০ms এ ফেরত।
          // finally block নিশ্চিত করে exception হলেও reset হবে।
          try { await customStatement('PRAGMA busy_timeout=5000;'); } catch (_) {}
        }
      },
    );
  }

  Future<int> insertChatMessage(LocalChatMessagesCompanion message) => into(localChatMessages).insert(message);
  Future<void> updateChatMessage(LocalChatMessagesCompanion message) => update(localChatMessages).replace(message);
  Future<List<LocalChatMessage>> getChatMessages(String sessionId, {int limit = 50, int offset = 0}) {
    return (select(localChatMessages)
      ..where((tbl) => tbl.sessionId.equals(sessionId))
      ..orderBy([(t) => OrderingTerm(expression: t.timestamp, mode: OrderingMode.desc)])
      ..limit(limit, offset: offset)).get();
  }
  Future<void> deleteChatMessage(String serverId) =>
      (delete(localChatMessages)..where((tbl) => tbl.serverId.equals(serverId))).go();
  Future<void> markMessageAsSynced(String serverId) =>
      (update(localChatMessages)..where((tbl) => tbl.serverId.equals(serverId)))
          .write(const LocalChatMessagesCompanion(isSynced: Value(true), isFailed: Value(false)));
  Future<void> markMessageAsFailed(String serverId, String error) =>
      (update(localChatMessages)..where((tbl) => tbl.serverId.equals(serverId)))
          .write(LocalChatMessagesCompanion(isFailed: const Value(true), errorMessage: Value(error)));
  Future<void> updateStreamingMessage(String serverId, String text) =>
      (update(localChatMessages)..where((tbl) => tbl.serverId.equals(serverId)))
          .write(LocalChatMessagesCompanion(streamingText: Value(text), isStreaming: const Value(true)));
  Future<void> completeStreamingMessage(String serverId, String finalText) =>
      (update(localChatMessages)..where((tbl) => tbl.serverId.equals(serverId)))
          .write(LocalChatMessagesCompanion(
              text: Value(finalText), streamingText: const Value(null),
              isStreaming: const Value(false), isSynced: const Value(true)));
  Future<int> insertChatSession(LocalChatSessionsCompanion session) => into(localChatSessions).insert(session);
  Future<void> insertMessageAndSession(LocalChatMessagesCompanion message, LocalChatSessionsCompanion session) {
    return transaction(() async {
      await into(localChatSessions).insertOnConflictUpdate(session);
      await into(localChatMessages).insert(message);
    });
  }
  Future<void> updateChatSession(LocalChatSessionsCompanion session) => update(localChatSessions).replace(session);
  // FIX-MISSING-1: no delete method existed for chat sessions at all —
  // getChatSessions/updateChatSession existed but nothing removed a row.
  // Follows the same serverId-based delete pattern as deleteImageHistory
  // directly below.
  Future<int> deleteChatSession(String serverId) =>
      (delete(localChatSessions)..where((t) => t.serverId.equals(serverId))).go();
  // FIX-MISSING-2: rename/pin need to update a single row by serverId
  // without first fetching the auto-increment `id` (updateChatSession's
  // .replace() requires the primary key, which the UI layer never has —
  // it only ever carries ChatSession.id, which maps to serverId, not the
  // internal Drift row id). These targeted updates avoid an extra
  // select-then-replace round trip and avoid accidentally clobbering
  // other columns the caller didn't intend to touch.
  Future<int> renameChatSession(String serverId, String newTitle) =>
      (update(localChatSessions)..where((t) => t.serverId.equals(serverId)))
          .write(LocalChatSessionsCompanion(
        title: Value(newTitle),
        titleLocked: const Value(true),
        updatedAt: Value(DateTime.now()),
      ));
  Future<int> setChatSessionPinned(String serverId, bool pinned) =>
      (update(localChatSessions)..where((t) => t.serverId.equals(serverId)))
          .write(LocalChatSessionsCompanion(
        isPinned: Value(pinned),
        updatedAt: Value(DateTime.now()),
      ));
  Future<List<LocalChatSession>> getChatSessions({int limit = 100, int offset = 0}) {
    return (select(localChatSessions)
      ..orderBy([(t) => OrderingTerm(expression: t.updatedAt, mode: OrderingMode.desc)])
      ..limit(limit, offset: offset)).get();
  }
  Future<int> insertImageHistory(LocalImageHistoriesCompanion image) => into(localImageHistories).insert(image);
  Future<List<LocalImageHistory>> getImageHistory({int limit = 100, int offset = 0}) {
    return (select(localImageHistories)
      ..orderBy([(t) => OrderingTerm(expression: t.createdAt, mode: OrderingMode.desc)])
      ..limit(limit, offset: offset)).get();
  }
  Future<int> deleteImageHistory(String serverId) =>
      (delete(localImageHistories)..where((t) => t.serverId.equals(serverId))).go();
  Future<int> insertUser(LocalUsersCompanion user) => into(localUsers).insert(user, mode: InsertMode.insertOrReplace);
  Future<LocalUser?> getUser(String userId) =>
      (select(localUsers)..where((tbl) => tbl.serverId.equals(userId))).getSingleOrNull();
  Future<int> addToQueue(LocalOfflineQueueCompanion item) => into(localOfflineQueue).insert(item);
  Future<List<LocalOfflineQueue>> getPendingQueueItems() {
    return (select(localOfflineQueue)
      ..where((tbl) => tbl.status.equals('pending'))
      ..orderBy([(t) => OrderingTerm(expression: t.createdAt, mode: OrderingMode.asc)])).get();
  }
  Future<void> markQueueItemAsProcessed(int id) =>
      (update(localOfflineQueue)..where((tbl) => tbl.id.equals(id)))
          .write(const LocalOfflineQueueCompanion(status: Value('processed'), processedAt: Value(DateTime.now())));
  Future<void> markQueueItemAsFailed(int id, String error) =>
      (update(localOfflineQueue)..where((tbl) => tbl.id.equals(id)))
          .write(LocalOfflineQueueCompanion(status: const Value('failed'), errorMessage: Value(error)));
  Future<void> updateSyncMetadata(String userId, String entity, DateTime lastSync) {
    return into(localSyncMetadata).insert(
      LocalSyncMetadataCompanion(userId: Value(userId), entity: Value(entity), lastSync: Value(lastSync)),
      mode: InsertMode.insertOrReplace,
    );
  }
  Future<DateTime?> getLastSyncTime(String userId, String entity) {
    return (select(localSyncMetadata)
      ..where((tbl) => tbl.userId.equals(userId) & tbl.entity.equals(entity)))
        .getSingleOrNull().then((value) => value?.lastSync);
  }
  Future<void> cleanupOldData() {
    final thirtyDaysAgo = DateTime.now().subtract(const Duration(days: 30));
    return (delete(localChatMessages)
      ..where((tbl) => tbl.timestamp.isSmallerThan(thirtyDaysAgo) & tbl.isSynced.equals(true))).go();
  }
  Future<void> vacuum() async { await customStatement('VACUUM;'); }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(path.join(dbFolder.path, 'askroa_db.sqlite'));
    if (AppPlatform.isAndroid) await applyWorkaroundToOpenSqlite3OnOldAndroidVersions();
    final cachebase = await getTemporaryDirectory();
    sqlite3.tempDirectory = cachebase.path;
    final db = NativeDatabase.createInBackground(file, setup: (database) {
      database.execute('PRAGMA journal_mode=WAL;');
      database.execute('PRAGMA synchronous=NORMAL;');
      database.execute('PRAGMA cache_size=-20000;');
      database.execute('PRAGMA foreign_keys=ON;');
      database.execute('PRAGMA auto_vacuum=INCREMENTAL;');
      database.execute('PRAGMA temp_store=MEMORY;');
      database.execute('PRAGMA mmap_size=134217728;');
      database.execute('PRAGMA busy_timeout=5000;');
      database.execute('PRAGMA wal_autocheckpoint=100;');
    });
    return db;
  });
}

// ===========================================
// DATABASE SERVICE
// FIX #30: WAL checkpoint timer properly disposed
// ===========================================
class DatabaseService {
  final ProductionLogger _logger;
  final PerformanceOptimizer _performance;
  late AppDatabase _database;
  bool _isInitialized = false;
  bool _isDisposed = false;
  Timer? _walCheckpointTimer;

  // FIX-DOWNGRADE-GUARD: must be kept equal to AppDatabase.schemaVersion
  // (currently 7, declared where AppDatabase extends _$AppDatabase above).
  // Duplicated here as a plain int rather than referencing
  // AppDatabase().schemaVersion directly because restoreFromBackup() below
  // needs this value BEFORE constructing/reopening AppDatabase (that's the
  // whole point of the guard — check before touching the DB), and
  // schemaVersion is an instance getter on the generated class, not a
  // static constant. If AppDatabase's schemaVersion is ever bumped, this
  // must be bumped in the same change.
  static const int _currentSchemaVersion = 7;

  DatabaseService({required ProductionLogger logger, required PerformanceOptimizer performance})
      : _logger = logger, _performance = performance;

  Future<void> initialize() async {
    if (_isInitialized) return;
    try {
      await _performance.measureOperation('db_initialize', () async {
        _database = AppDatabase();
        _isInitialized = true;
        _logger.i('Database initialized (NativeDatabase.createInBackground)');
        return null;
      });
      // FIX-WAL: WAL checkpoint timer 24h — আগে 1h ছিল।
      // প্রতি ঘন্টায় TRUNCATE checkpoint unnecessary disk I/O।
      // 24h ব্যবধানে WAL file বড় হওয়ার সুযোগ থাকে, কিন্তু
      // wal_autocheckpoint=100 (connection setup-এ) ছোট automatic checkpoints
      // নিয়মিত করছে — এটা ঠিক আছে। Full TRUNCATE একবার/দিনই যথেষ্ট।
      _walCheckpointTimer = Timer.periodic(const Duration(hours: 24), (_) async {
        if (!_isDisposed) await walCheckpoint();
      });
    } catch (e, stack) {
      _logger.e('Failed to initialize database', error: e, stackTrace: stack);
      rethrow;
    }
  }

  // FIX OFFLINE-UX: convenience wrapper used by StreamingChatNotifier.
  // Does not require userId — pulls it from the payload when available.
  Future<void> enqueueOfflineOperation({
    required String operation,
    required String entity,
    required String entityId,
    required Map<String, dynamic> payload,
    String? idempotencyKey,
  }) async {
    final userId = payload['user_id'] as String? ?? 'anonymous';
    await addToQueue(
      userId: userId, operation: operation,
      entity: entity, entityId: entityId,
      data: payload, idempotencyKey: idempotencyKey);
  }

  Future<void> addToQueue({
    required String userId, required String operation, required String entity,
    required String entityId, required Map<String, dynamic> data, String? idempotencyKey,
  }) async {
    await _database.addToQueue(LocalOfflineQueueCompanion(
      userId: Value(userId), operation: Value(operation),
      entity: Value(entity), entityId: Value(entityId),
      data: Value(jsonEncode(data)), idempotencyKey: Value(idempotencyKey),
      createdAt: Value(DateTime.now()), retryCount: const Value(0),
    ));
    _logger.d('Added item to queue: $entity/$entityId');
  }

  Future<void> saveChatMessage(LocalChatMessage message) async {
    await _database.insertChatMessage(LocalChatMessagesCompanion(
      serverId: Value(message.serverId), sessionId: Value(message.sessionId),
      text: Value(message.text), sender: Value(message.sender),
      timestamp: Value(message.timestamp), isLiked: Value(message.isLiked),
      isDisliked: Value(message.isDisliked), isReported: Value(message.isReported),
      parentMessageId: Value(message.parentMessageId),
      attachments: Value(message.attachments != null ? jsonEncode(message.attachments) : null),
      metadataJson: Value(message.metadataJson), isSynced: Value(message.isSynced),
      isFailed: Value(message.isFailed), errorMessage: Value(message.errorMessage),
      isStreaming: Value(message.isStreaming), streamingText: Value(message.streamingText),
    ));
  }

  Future<List<LocalChatMessage>> getChatMessages(String sessionId, {int limit = 50, int offset = 0}) async =>
      await _database.getChatMessages(sessionId, limit: limit, offset: offset);
  Future<int> insertChatMessage(LocalChatMessagesCompanion companion) async =>
      await _database.insertChatMessage(companion);
  Future<void> insertMessageAndSession(LocalChatMessagesCompanion message, LocalChatSessionsCompanion session) async =>
      await _database.insertMessageAndSession(message, session);
  Future<void> saveChatSession(LocalChatSession session) async {
    await _database.insertChatSession(LocalChatSessionsCompanion(
      serverId: Value(session.serverId), title: Value(session.title),
      createdAt: Value(session.createdAt), updatedAt: Value(session.updatedAt),
      isPinned: Value(session.isPinned),
      // FIX SCHEMA-V7: persist titleLocked — was missing, causing manual titles to reset
      titleLocked: Value(session.titleLocked),
      category: Value(session.category),
      sessionDataJson: Value(session.sessionDataJson), isSynced: Value(session.isSynced),
    ));
  }
  Future<List<LocalChatSession>> getChatSessions({int limit = 50, int offset = 0}) async =>
      await _database.getChatSessions(limit: limit, offset: offset);
  Future<void> renameChatSession(String serverId, String newTitle) async =>
      await _database.renameChatSession(serverId, newTitle);
  Future<void> setChatSessionPinned(String serverId, bool pinned) async =>
      await _database.setChatSessionPinned(serverId, pinned);
  Future<void> deleteChatSession(String serverId) async =>
      await _database.deleteChatSession(serverId);
  Future<void> saveImageHistory(LocalImageHistory image) async {
    await _database.insertImageHistory(LocalImageHistoriesCompanion(
      serverId: Value(image.serverId), url: Value(image.url),
      thumbnailUrl: Value(image.thumbnailUrl), videoUrl: Value(image.videoUrl),
      prompt: Value(image.prompt), type: Value(image.type),
      createdAt: Value(image.createdAt), sessionId: Value(image.sessionId),
      metadataJson: Value(image.metadataJson), isDownloaded: Value(image.isDownloaded),
      localPath: Value(image.localPath),
    ));
  }
  Future<List<LocalImageHistory>> getImageHistory({int limit = 100, int offset = 0}) async =>
      await _database.getImageHistory(limit: limit, offset: offset);
  Future<void> deleteImageHistory(String serverId) async =>
      await _database.deleteImageHistory(serverId);
  Future<void> saveUser(LocalUser user) async {
    await _database.insertUser(LocalUsersCompanion(
      serverId: Value(user.serverId), name: Value(user.name),
      email: Value(user.email), phone: Value(user.phone),
      profileImage: Value(user.profileImage), plan: Value(user.plan),
      createdAt: Value(user.createdAt), subscriptionExpiry: Value(user.subscriptionExpiry),
      dailyRequests: Value(user.dailyRequests), maxRequests: Value(user.maxRequests),
      preferencesJson: Value(user.preferencesJson), isVoiceTrained: Value(user.isVoiceTrained),
      lastSynced: Value(user.lastSynced),
    ));
  }
  Future<LocalUser?> getUser(String userId) async => await _database.getUser(userId);
  Future<void> updateSyncMetadata(String userId, String entity) async =>
      await _database.updateSyncMetadata(userId, entity, DateTime.now());
  Future<DateTime?> getLastSyncTime(String userId, String entity) async =>
      await _database.getLastSyncTime(userId, entity);
  Future<void> cleanupOldData() async { await _database.cleanupOldData(); _logger.d('Cleaned up old data'); }
  Future<void> vacuum() async { await _database.vacuum(); _logger.d('Database vacuum completed'); }

  Future<void> incrementalVacuum({int pages = 100}) async {
    try {
      await _database.customStatement('PRAGMA incremental_vacuum($pages);');
      _logger.d('[DB] Incremental vacuum: $pages pages freed');
    } catch (e, stack) {
      _logger.w('[DB] Incremental vacuum failed', error: e, stackTrace: stack);
    }
  }

  Future<void> analyze() async {
    try {
      await _database.customStatement('PRAGMA analysis_limit=400; ANALYZE;');
      _logger.d('[DB] ANALYZE complete');
    } catch (e, stack) {
      _logger.w('[DB] ANALYZE failed', error: e, stackTrace: stack);
    }
  }

  Future<void> walCheckpoint() async {
    try {
      await _database.customStatement('PRAGMA wal_checkpoint(TRUNCATE);');
      _logger.d('[DB] WAL checkpoint complete');
    } catch (e) {
      _logger.w('[DB] WAL checkpoint failed', error: e);
    }
  }

  Future<int> getPendingQueueCount() async {
    try {
      final items = await _database.getPendingQueueItems();
      return items.length;
    } catch (e) {
      _logger.w('[DB] getPendingQueueCount failed', error: e);
      return 0;
    }
  }

  Future<void> dropOldestQueueItems({required int keepCount}) async {
    try {
      await _database.customStatement(
        "DELETE FROM local_offline_queue WHERE id NOT IN "
        "(SELECT id FROM local_offline_queue ORDER BY created_at DESC LIMIT $keepCount) "
        "AND status = 'pending';"
      );
      _logger.d('[DB] Dropped queue overflow items, kept $keepCount');
    } catch (e) {
      _logger.w('[DB] dropOldestQueueItems failed', error: e);
    }
  }

  Future<File> createBackup() async {
    try {
      final dbPath   = await _getDatabasePath();
      final backupDir = await getTemporaryDirectory();
      final backupPath = '${backupDir.path}/askroa_backup_${DateTime.now().millisecondsSinceEpoch}.db';
      final dbFile = File(dbPath);
      if (await dbFile.exists()) {
        await dbFile.copy(backupPath);
        final encryption = ProductionEncryptionService(logger: _logger);
        await encryption.initialize();
        final bytes    = await File(backupPath).readAsBytes();
        final encrypted = encryption.encryptData(base64Encode(bytes));
        final encBackupPath = '$backupPath.enc';
        await File(encBackupPath).writeAsString(encrypted);
        try { await File(backupPath).delete(); } catch (_) {}
        _logger.i('Database backup created: $encBackupPath');
        return File(encBackupPath);
      }
      throw Exception('Database file not found');
    } catch (e, stack) {
      _logger.e('Failed to create backup', error: e, stackTrace: stack);
      rethrow;
    }
  }

  // FIX-DOWNGRADE-GUARD (backup/restore): SQLite stores its schema version
  // (the same integer Drift compares against `schemaVersion` above) as a
  // documented 4-byte big-endian integer at a fixed byte offset (60) in the
  // database file header — readable directly from raw bytes without opening
  // the database. Used below to detect a downgrade attempt (restoring a
  // backup taken by a newer app version onto an older one, e.g. after a
  // rollback) before it reaches Drift, which has no onDowngrade configured
  // above and would otherwise throw an unguarded MigrationError deep inside
  // AppDatabase() construction — this surfaces a clear, actionable error
  // instead.
  static const int _sqliteUserVersionByteOffset = 60;

  int? _readSqliteUserVersion(Uint8List bytes) {
    if (bytes.length < _sqliteUserVersionByteOffset + 4) return null;
    final b = bytes.buffer.asByteData(bytes.offsetInBytes, bytes.length);
    return b.getUint32(_sqliteUserVersionByteOffset, Endian.big);
  }

  Future<void> restoreFromBackup(File backupFile) async {
    final dbPath = await _getDatabasePath();
    String? tempPath;
    try {
      final encryption = ProductionEncryptionService(logger: _logger);
      await encryption.initialize();
      final encrypted    = await backupFile.readAsString();
      final decryptedB64 = await encryption.decrypt(encrypted);
      if (decryptedB64 == '[DECRYPTION_FAILED]') throw Exception('Backup decryption failed');
      final bytes = base64Decode(decryptedB64);

      // FIX-DOWNGRADE-GUARD: reject the restore up-front with a clear error
      // if the backup's embedded schema version is newer than what this
      // app build knows how to open, rather than letting AppDatabase()
      // below throw Drift's own unguarded MigrationError after the file has
      // already been swapped in (at which point the pre-restore rollback
      // path exists, but the user gets an opaque low-level exception
      // instead of an explanation).
      final backupVersion = _readSqliteUserVersion(bytes);
      if (backupVersion != null && backupVersion > _currentSchemaVersion) {
        throw Exception(
          'This backup was created by a newer version of Askroa AI '
          '(database version $backupVersion) and cannot be restored on this '
          'version (database version $_currentSchemaVersion). Please update '
          'the app before restoring this backup.',
        );
      }

      final origFile = File(dbPath);
      if (await origFile.exists()) {
        tempPath = '$dbPath.pre_restore';
        await origFile.copy(tempPath);
      }
      await _database.close();
      try {
        await File(dbPath).writeAsBytes(bytes);
      } catch (writeErr) {
        _logger.e('[DB] Write failed, rolling back', error: writeErr);
        if (tempPath != null && await File(tempPath).exists()) await File(tempPath).copy(dbPath);
        rethrow;
      }
      if (tempPath != null) { try { await File(tempPath).delete(); } catch (_) {} }
      _database = AppDatabase();
      _isInitialized = true;
      _logger.i('[DB] Restored from backup successfully');
    } catch (e, stack) {
      _logger.e('Failed to restore backup', error: e, stackTrace: stack);
      try { _database = AppDatabase(); _isInitialized = true; } catch (e) { if (kDebugMode) print('[DatabaseService] AppDatabase reinit failed: $e'); }
      rethrow;
    }
  }

  Future<String> _getDatabasePath() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    return path.join(dbFolder.path, 'askroa_db.sqlite');
  }

  Future<Map<String, dynamic>> exportUserData(String userId) async {
    try {
      final user        = await _database.getUser(userId);
      final allSessions = await _database.getChatSessions();
      final userSessionIds = allSessions.map((s) => s.serverId).toSet();
      final allMessages = await (_database.select(_database.localChatMessages)).get();
      final userMessages = allMessages.where((m) => userSessionIds.contains(m.sessionId)).toList();
      final images = await _database.getImageHistory();
      return {
        'user': user?.toJson(),
        'messages': userMessages.map((m) => m.toJson()).toList(),
        'sessions': allSessions.map((s) => s.toJson()).toList(),
        'images': images.map((i) => i.toJson()).toList(),
        'exported_at': DateTime.now().toIso8601String(),
      };
    } catch (e, stack) {
      _logger.e('Failed to export user data', error: e, stackTrace: stack);
      rethrow;
    }
  }

  AppDatabase get database => _database;
  bool get isInitialized => _isInitialized;

  // FIX #31: dispose — WAL checkpoint timer cancelled before DB close
  Future<void> dispose() async {
    if (_isDisposed) return;
    _isDisposed = true;
    _walCheckpointTimer?.cancel();
    _walCheckpointTimer = null;
    try { await _database.close(); } catch (e) { _logger.w('[DB] close failed', error: e); }
    _logger.i('Database disposed');
  }
}

// ===========================================
// REPOSITORY IMPLEMENTATIONS
// ===========================================
abstract class UserRepository {
  Future<User?> getUser(String id);
  Future<void> saveUser(User user);
  Future<void> deleteUser(String id);
  Stream<User?> watchUser(String id);
}

class DatabaseUserRepository implements UserRepository {
  final DatabaseService _database;
  DatabaseUserRepository(this._database);
  
  @override
  Future<User?> getUser(String id) async {
    final localUser = await _database.getUser(id);
    if (localUser == null) return null;
    return User(
      id: localUser.serverId, name: localUser.name, email: localUser.email,
      phone: localUser.phone, profileImage: localUser.profileImage,
      plan: localUser.plan, createdAt: localUser.createdAt,
      subscriptionExpiry: localUser.subscriptionExpiry,
      dailyRequests: localUser.dailyRequests, maxRequests: localUser.maxRequests,
      preferences: localUser.preferencesJson != null
          ? jsonDecode(localUser.preferencesJson!) as Map<String, dynamic> : {},
      isVoiceTrained: localUser.isVoiceTrained,
    );
  }
  
  @override
  Future<void> saveUser(User user) async {
    final localUser = LocalUser(
      serverId: user.id, name: user.name, email: user.email, phone: user.phone,
      profileImage: user.profileImage, plan: user.plan, createdAt: user.createdAt,
      subscriptionExpiry: user.subscriptionExpiry, dailyRequests: user.dailyRequests,
      maxRequests: user.maxRequests, preferencesJson: jsonEncode(user.preferences),
      isVoiceTrained: user.isVoiceTrained, lastSynced: DateTime.now(),
    );
    await _database.saveUser(localUser);
  }
  
  @override Future<void> deleteUser(String id) async {}
  @override Stream<User?> watchUser(String id) => Stream.empty();
}

abstract class AuthRepository {
  Future<User> loginWithEmail(String email, String password);
  Future<User> loginWithGoogle();
  Future<User> loginWithApple();
  Future<User> register(String name, String email, String password, {String? phone});
  Future<void> logout(String userId);
  Future<User?> getCurrentUser();
  Future<String?> refreshToken();
  Future<void> sendOtp(String email);
  Future<User> verifyOtp({required String email, required String otp});
}

// ===========================================
// APP SECURE STORAGE
// ===========================================
class AppSecureStorage {
  AppSecureStorage._();
  static const AppSecureStorage instance = AppSecureStorage._();
  static const FlutterSecureStorage _s = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock_this_device),
  );
  Future<String?> read({required String key, AndroidOptions? aOptions, IOSOptions? iOptions}) async {
    try { return await _s.read(key: key, aOptions: aOptions, iOptions: iOptions); }
    catch (e) { if (kDebugMode) print('[SecureStorage] read($key) failed: $e'); return null; } // FIX: was debugPrint
  }
  Future<void> write({required String key, required String? value, AndroidOptions? aOptions, IOSOptions? iOptions}) async {
    try { await _s.write(key: key, value: value, aOptions: aOptions, iOptions: iOptions); }
    catch (e) { if (kDebugMode) print('[SecureStorage] write($key) failed: $e'); rethrow; } // FIX
  }
  Future<void> delete({required String key}) async {
    try { await _s.delete(key: key); }
    catch (e) { if (kDebugMode) print('[SecureStorage] delete($key) failed: $e'); } // FIX
  }
  Future<Map<String, String>> readAll() async {
    try { return await _s.readAll(); }
    catch (e) { if (kDebugMode) print('[SecureStorage] readAll() failed: $e'); return {}; } // FIX
  }
}

// ===========================================
// PERFORMANCE MONITORING SERVICE
// ===========================================
class PerformanceMonitoringService {
  final ProductionLogger _logger;
  final Map<String, Trace> _activeTraces = {};
  PerformanceMonitoringService({required ProductionLogger logger}) : _logger = logger;
  Future<void> initialize() async {}

  Trace startTrace(String name) {
    try {
      // desktop/web → real Sentry performance span.
      // Firebase Performance SDK only supports Android/iOS; Sentry's
      // performance API works on every platform Flutter targets.
      if (!AppPlatform.isMobile) {
        final trace = SentryTrace(name, _logger);
        trace.start();
        _activeTraces[name] = trace; // FIX: must register here too, or stopTrace() can never find it on desktop/web
        return trace;
      }
      final trace = FirebasePerformance.instance.newTrace(name);
      trace.start();
      _activeTraces[name] = trace;
      return trace;
    } catch (e) {
      // FIX: was _logger.d() — debug-only, invisible in production and never
      // reaches Sentry. Telemetry failures must not be silent. .w() logs in
      // production AND auto-reports to Sentry (see ProductionLogger.w()).
      // No user-facing message — this is background telemetry, not a
      // user-facing feature, so no popup/snackbar is shown.
      _logger.w('Failed to start trace: $name', error: e);
      return _NoOpTrace();
    }
  }

  void stopTrace(String name) {
    try {
      final trace = _activeTraces[name];
      if (trace != null) { trace.stop(); _activeTraces.remove(name); }
    } catch (e) {
      // FIX: was _logger.d() — see startTrace() comment above.
      _logger.w('Failed to stop trace: $name', error: e);
    }
  }

  HttpMetric startHttpMetric(String url, AskroaHttpMethod method) {
    try {
      // desktop/web → real Sentry HTTP span.
      // Firebase Performance SDK only supports Android/iOS.
      if (!AppPlatform.isMobile) {
        final metric = SentryHttpMetric(url, method, _logger);
        metric.start();
        return metric;
      }
      // FIX C2: AskroaHttpMethod → Firebase HttpMethod mapping
      final firebaseMethod = _toFirebaseHttpMethod(method);
      final metric = FirebasePerformance.instance.newHttpMetric(url, firebaseMethod);
      metric.start();
      return metric;
    } catch (e) {
      // FIX: was _logger.d() — see startTrace() comment above.
      _logger.w('Failed to start HTTP metric', error: e);
      return _NoOpHttpMetric();
    }
  }

  static HttpMethod _toFirebaseHttpMethod(AskroaHttpMethod method) {
    switch (method) {
      case AskroaHttpMethod.get:    return HttpMethod.Get;
      case AskroaHttpMethod.post:   return HttpMethod.Post;
      case AskroaHttpMethod.put:    return HttpMethod.Put;
      case AskroaHttpMethod.delete: return HttpMethod.Delete;
      case AskroaHttpMethod.patch:  return HttpMethod.Patch;
    }
  }

  void stopHttpMetric(HttpMetric metric, int statusCode, int responseSize) {
    try {
      metric.setHttpResponseCode(statusCode);
      metric.setResponsePayloadSize(responseSize);
      metric.stop();
    } catch (e) {
      // FIX: was _logger.d() — see startTrace() comment above.
      _logger.w('Failed to stop HTTP metric', error: e);
    }
  }
}

// _NoOpTrace / _NoOpHttpMetric — lightweight private no-op fallbacks used
// exclusively inside catch(e) blocks in PerformanceMonitoringService.
// These are reached only if SentryTrace/SentryHttpMetric (desktop/web) or
// FirebasePerformance (mobile) throws during construction/start — i.e. the
// telemetry backend itself has failed. At that point we cannot use Sentry
// again (it was Sentry that just threw), so a true no-op is the only safe
// choice. The failure is already reported via _logger.w() above each return
// site, so it will appear on the Sentry dashboard once the SDK recovers.
// The app must never crash because telemetry failed — these classes ensure that.
class _NoOpTrace implements Trace {
  @override void putAttribute(String attribute, String value) {}
  @override void start() {}
  @override void stop() {}
  @override Future<Map<String, String>> getAttributes() async => {};
  @override Future<String?> getAttribute(String attribute) async => null;
  @override Future<void> incrementMetric(String metric, int by) async {}
  @override Future<int> getMetric(String metric) async => 0;
  @override Future<Map<String, int>> getMetrics() async => {};
  @override Future<void> putMetrics(Map<String, int> metrics) async {}
}

class _NoOpHttpMetric implements HttpMetric {
  @override void setHttpResponseCode(int code) {}
  @override void setRequestPayloadSize(int bytes) {}
  @override void setResponseContentType(String contentType) {}
  @override void setResponsePayloadSize(int bytes) {}
  @override void start() {}
  @override void stop() {}
  @override String get url => '';
  @override HttpMethod get httpMethod => HttpMethod.Get;
}

// ===========================================
// SENTRY-BACKED TRACE / HTTP METRIC (desktop + web)
// ===========================================
// FIX: real performance backend for platforms Firebase Performance doesn't
// support. Wraps Sentry's ISentrySpan API (Sentry.startTransaction /
// span.startChild) behind the same Trace/HttpMetric interface Firebase
// uses, so PerformanceMonitoringService callers don't need to know which
// backend is active.
//
// IMPORTANT — requires SENTRY_DSN to be set (see ProductionLogger.initialize()).
// If the DSN is empty, Sentry.startTransaction() returns a no-op span
// internally (NoOpSentrySpan) — safe, but nothing will appear on the
// Sentry dashboard until SENTRY_DSN is configured via
// --dart-define=SENTRY_DSN=https://...
//
// LIMITATION: Sentry's setData() only accepts String/int/double/bool and
// (non-mixed) lists of those — unlike Firebase's putAttribute which is
// always String→String. incrementMetric() has no direct Sentry equivalent
// (Sentry spans don't expose a readable running counter the way Firebase
// Trace metrics do), so counters are tracked locally in this wrapper and
// flushed to the span as a single numeric data attribute per metric name.
class SentryTrace implements Trace {
  final String _name;
  final ProductionLogger _logger;
  ISentrySpan? _transaction;
  final Map<String, String> _attributes = {};
  final Map<String, int> _metrics = {};

  SentryTrace(this._name, this._logger);

  @override
  void start() {
    try {
      _transaction = Sentry.startTransaction(_name, 'performance.trace');
    } catch (e) {
      // FIX: was silent catch (_) {} — telemetry failures must be visible
      // in production, not swallowed. No user-facing message (background
      // telemetry only); .w() logs in production and auto-reports to Sentry.
      _logger.w('SentryTrace failed to start: $_name', error: e);
      _transaction = null;
    }
  }

  @override
  void stop() {
    final txn = _transaction;
    if (txn == null) return;
    try {
      for (final entry in _attributes.entries) {
        txn.setData(entry.key, entry.value);
      }
      for (final entry in _metrics.entries) {
        txn.setData('metric.${entry.key}', entry.value);
      }
      txn.status = const SpanStatus.ok();
      unawaited(txn.finish());
    } catch (e) {
      // FIX: was silent catch (_) {} — see start() comment above.
      _logger.w('SentryTrace failed to stop: $_name', error: e);
    }
  }

  @override
  void putAttribute(String attribute, String value) {
    _attributes[attribute] = value;
  }

  @override
  Future<void> incrementMetric(String metric, int by) async {
    _metrics[metric] = (_metrics[metric] ?? 0) + by;
  }

  @override
  Future<Map<String, String>> getAttributes() async => Map.unmodifiable(_attributes);

  @override
  Future<String?> getAttribute(String attribute) async => _attributes[attribute];

  @override
  Future<int> getMetric(String metric) async => _metrics[metric] ?? 0;

  @override
  Future<Map<String, int>> getMetrics() async => Map.unmodifiable(_metrics);

  @override
  Future<void> putMetrics(Map<String, int> metrics) async {
    for (final entry in metrics.entries) {
      _metrics[entry.key] = entry.value;
    }
  }
}

class SentryHttpMetric implements HttpMetric {
  @override final String url;
  @override final HttpMethod httpMethod;
  final ProductionLogger _logger;
  ISentrySpan? _span;
  int? _responseCode;
  int? _requestPayloadSize;
  int? _responsePayloadSize;
  String? _responseContentType;

  SentryHttpMetric(this.url, AskroaHttpMethod method, this._logger)
      : httpMethod = PerformanceMonitoringService._toFirebaseHttpMethod(method);

  @override
  void start() {
    try {
      _span = Sentry.startTransaction(
        url,
        'http.client',
        bindToScope: false,
      );
      _span?.setData('http.method', _httpMethodLabel(httpMethod));
      _span?.setData('http.url', url);
    } catch (e) {
      // FIX: was silent catch (_) {} — telemetry failures must be visible
      // in production, not swallowed. No user-facing message (background
      // telemetry only); .w() logs in production and auto-reports to Sentry.
      _logger.w('SentryHttpMetric failed to start: $url', error: e);
      _span = null;
    }
  }

  // FIX (found during self-audit): HttpMethod.toString() yields the noisy
  // 'HttpMethod.Get' form. Map to a clean uppercase verb for Sentry span data.
  static String _httpMethodLabel(HttpMethod method) {
    switch (method) {
      case HttpMethod.Get:    return 'GET';
      case HttpMethod.Post:   return 'POST';
      case HttpMethod.Put:    return 'PUT';
      case HttpMethod.Delete: return 'DELETE';
      case HttpMethod.Patch:  return 'PATCH';
      default: return method.toString();
    }
  }

  @override
  void stop() {
    final span = _span;
    if (span == null) return;
    try {
      if (_responseCode != null) span.setData('http.response_code', _responseCode!);
      if (_requestPayloadSize != null) span.setData('http.request_size', _requestPayloadSize!);
      if (_responsePayloadSize != null) span.setData('http.response_size', _responsePayloadSize!);
      if (_responseContentType != null) span.setData('http.response_content_type', _responseContentType!);
      final code = _responseCode;
      span.status = (code != null && code >= 400)
          ? const SpanStatus.internalError()
          : const SpanStatus.ok();
      unawaited(span.finish());
    } catch (e) {
      // FIX: was silent catch (_) {} — see start() comment above.
      _logger.w('SentryHttpMetric failed to stop: $url', error: e);
    }
  }

  @override
  void setHttpResponseCode(int code) => _responseCode = code;

  @override
  void setRequestPayloadSize(int bytes) => _requestPayloadSize = bytes;

  @override
  void setResponsePayloadSize(int bytes) => _responsePayloadSize = bytes;

  @override
  void setResponseContentType(String contentType) => _responseContentType = contentType;
}

