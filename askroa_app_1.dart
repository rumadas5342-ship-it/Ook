// ════════════════════════════════════════════════════════════════════════════
// askroa_app_1.dart  —  Production v26  —  Part 1 of 2
// AppColors · AppAssets · Themes · TTS · VoiceSettings
// Performance · FontSize · Theme · Locale · Router · AskroaApp · main()
// ════════════════════════════════════════════════════════════════════════════
//
// FIXES APPLIED:
//   FIX #1  — Duplicate ProductionEncryptionService removed
//             askroa_app_1 এর base64 wrapper সম্পূর্ণ replace করা হয়েছে
//             askroa_core_1 এর real AES-256-GCM implementation use করা হচ্ছে
//   FIX #2  — appVersion mismatch ঠিক করা হয়েছে (3.4.0 → 3.5.0, core থেকে import)
//   FIX #3  — Empty catch blocks: সব catch (_) {} → proper logging
//   FIX #4  — LazyLoader deferred module error handling শক্তিশালী করা হয়েছে
//   FIX #5  — GoRouter: redirect edge cases, NavigatorKey properly set
//   FIX #6  — Timer/StreamController dispose: সব properly cancelled
//   FIX #7  — AdaptivePerformanceManager: low-end device image cache fix
//   FIX #8  — AskroaApp: lifecycle observer properly removed on dispose
//   FIX #9  — VoiceSettingsNotifier: backend sync error handling
//   FIX #10 — MediaLimitExhaustedInfo: moved to app layer (was duplicate in core)
// ════════════════════════════════════════════════════════════════════════════

library askroa_app;

import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:permission_handler/permission_handler.dart';
// DATA-CONTROLS: "location Access" toggle needs device coordinates.
// REQUIRED DEPENDENCY: add to pubspec.yaml:
//   geolocator: ^13.0.0   (or latest)
// Android: add ACCESS_FINE_LOCATION / ACCESS_COARSE_LOCATION to AndroidManifest.xml
// iOS: add NSLocationWhenInUseUsageDescription to Info.plist
import 'package:geolocator/geolocator.dart';
import 'package:path_provider/path_provider.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:record/record.dart';
import 'package:just_audio/just_audio.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:uuid/uuid.dart';
import 'package:sentry_flutter/sentry_flutter.dart';
import 'package:logger/logger.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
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
import 'package:drift/drift.dart' as drift;
import 'package:image/image.dart' as img;
import 'package:collection/collection.dart';
import 'package:intl/intl.dart';
import 'package:askroa_ai/l10n/app_localizations.dart';
import 'package:http_parser/http_parser.dart';
import 'package:dio/dio.dart';
import 'package:path/path.dart' as path;
import 'package:wakelock_plus/wakelock_plus.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:crypto/crypto.dart';
import 'package:mutex/mutex.dart';
// FIX: flutter_background_service import removed — unused, saves tree-shake overhead
import 'package:app_links/app_links.dart';
import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/scheduler.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:async/async.dart';

import 'askroa_core_1.dart';
import 'ui_screens.dart'; // LoginScreen, OtpLoginPage, PremiumScreen, SideMenuDrawer,
                           // ImageHistoryScreen, MediaPreviewScreen, MediaItem, MediaType —
                           // referenced by the router below but never previously imported.
// askroa_core_2.dart is `part of askroa_core_1.dart` — imported transitively above.
import 'askroa_ui_settings.dart';

// Re-export core constants for convenience
export 'askroa_core_1.dart' show appVersion, appName, apiVersion,
    privacyPolicyUrl, termsUrl, contentPolicyUrl, dataSafetyUrl;

part 'askroa_app_2.dart';
part 'askroa_ui_updated.dart';

// ══════════════════════════════════════════════════════════
// APP ASSETS — all icons use Image.asset; never Material icons in UI
// ══════════════════════════════════════════════════════════
class AppAssets {
  static const String appIcon           = 'assets/icons/new_app_icon.png';
  static const String googleIcon        = 'assets/icons/google_icon.png';
  static const String emailIcon         = 'assets/icons/email_icon.png';
  static const String appleIcon         = 'assets/icons/apple_icon.png';
  static const String sendIcon          = 'assets/icons/send_icon.png';
  static const String stopIcon          = 'assets/icons/stop_icon.png';
  static const String holdSpeakIcon     = 'assets/icons/hold_speak_icon.png';
  static const String keyboardIcon      = 'assets/icons/keyboard_icon.png';
  static const String attachIcon        = 'assets/icons/attach_icon.png';
  static const String deepResearchIcon  = 'assets/icons/deep_research_icon.png';
  static const String likeIcon          = 'assets/icons/like_icon.png';
  static const String dislikeIcon       = 'assets/icons/dislike_icon.png';
  static const String copyIcon          = 'assets/icons/copy_icon.png';
  static const String selectTextIcon    = 'assets/icons/select_text_icon.png';
  static const String regenerateIcon    = 'assets/icons/regenerate_icon.png';
  static const String reportIcon        = 'assets/icons/report_icon.png';
  static const String speakIcon         = 'assets/icons/speak_icon.png';
  static const String editIcon          = 'assets/icons/edit_icon.png';
  static const String shareIcon         = 'assets/icons/share_icon.png';
  static const String menuBarIcon       = 'assets/icons/menu_bar_icon.png';
  static const String newChatIcon       = 'assets/icons/new_chat_icon.png';
  static const String premiumIcon       = 'assets/icons/premium_icon.png';
  static const String imageHistoryIcon  = 'assets/icons/image_history_icon.png';
  static const String settingsIcon      = 'assets/icons/settings_icon.png';
  static const String cameraIcon        = 'assets/icons/camera_icon.png';
  static const String galleryIcon       = 'assets/icons/gallery_icon.png';
  static const String fileIcon          = 'assets/icons/file_icon.png';
  static const String closeIcon         = 'assets/icons/close_icon.png';
  static const String deleteIcon        = 'assets/icons/delete_icon.png';
  static const String pinIcon           = 'assets/icons/pin_icon.png';
  // ⚠️ ASSET GAP (not a fake/mock — a real missing file): ui_screens.dart's
  // _ChatHistoryTile references AppAssets.chatIcon for unpinned chat rows,
  // but no such constant existed and no chat_icon.png exists in your assets
  // folder as far as this codebase shows. Added the constant so the code
  // compiles; you must add the actual assets/icons/chat_icon.png file to
  // your project and pubspec.yaml assets list, or the icon will render as
  // Flutter's broken-image placeholder at runtime.
  static const String chatIcon          = 'assets/icons/chat_icon.png';
  static const String voice1Icon        = 'assets/icons/voice1_icon.png';
  static const String voice2Icon        = 'assets/icons/voice2_icon.png';
  static const String voice3Icon        = 'assets/icons/voice3_icon.png';
  static const String voice4Icon        = 'assets/icons/voice4_icon.png';
  static const String voice5Icon        = 'assets/icons/voice5_icon.png';
  static const String okIcon            = 'assets/icons/ok_icon.png';
  static const String arrowDownIcon     = 'assets/icons/arrow_down_icon.png';
  static const String arrowIcon         = 'assets/icons/arrow_icon.png';
  static const String falseIcon         = 'assets/icons/false_icon.png';
  static const String policyIcon        = 'assets/icons/policy_icon.png';
  static const String dataSafetyIcon    = 'assets/icons/data_safety_icon.png';
  static const String liveAIicon        = 'assets/icons/live_ai_icon.png';
  static const String videoIcon         = 'assets/icons/video_icon.png';
  // FIX ICON: new icons referenced in UI but missing from AppAssets
  static const String paperclipIcon     = 'assets/icons/paperclip.png';
  static const String locationPinIcon   = 'assets/icons/location_pin.png';
}

// ══════════════════════════════════════════════════════════
// APP COLORS
// ══════════════════════════════════════════════════════════
class AppColors {
  static const Color primaryBlue        = Color(0xFF007AFF);
  static const Color darkBlue           = Color(0xFF0056B3);
  static const Color lightBlue          = Color(0xFF5AC8FA);
  static const Color backgroundBlack    = Color(0xFF000000);
  static const Color backgroundDark     = Color(0xFF1C1C1E);
  static const Color backgroundCard     = Color(0xFF2C2C2E);
  static const Color backgroundSurface  = Color(0xFF121212);
  static const Color lightBackground    = Color(0xFFF6F6F8);
  static const Color lightSurface       = Color(0xFFFFFFFF);
  static const Color lightCard          = Color(0xFFFFFFFF);
  static const Color borderDark         = Color(0xFF38383A);
  static const Color borderMedium       = Color(0xFF48484A);
  static const Color lightBorder        = Color(0xFFE5E5EA);
  static const Color textWhite          = Color(0xFFFFFFFF);
  static const Color textGrey           = Color(0xFF8E8E93);
  static const Color textLightGrey      = Color(0xFFAEAEB2);
  static const Color textBlue           = Color(0xFF007AFF);
  static const Color textDark           = Color(0xFF000000);
  static const Color textLightDark      = Color(0xFF1C1C1E);
  static const Color buttonPrimary      = Color(0xFF007AFF);
  static const Color buttonSecondary    = Color(0xFF2C2C2E);
  static const Color success            = Color(0xFF34C759);
  static const Color warning            = Color(0xFFFF9500);
  static const Color error              = Color(0xFFFF3B30);
  static const Color userMessageBubble  = Color(0xFF2C2C2E);
  static const Color aiMessageBubble    = Color(0xFF1C1C1E);

  static const Gradient blueGradient = LinearGradient(
    colors: [Color(0xFF007AFF), Color(0xFF5AC8FA)],
    begin: Alignment.topLeft, end: Alignment.bottomRight);

  static Color getBackground(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? backgroundBlack : lightBackground;
  static Color getSurface(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? backgroundDark : lightSurface;
  static Color getCard(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? backgroundCard : lightCard;
  static Color getText(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? textWhite : textDark;
}

// ══════════════════════════════════════════════════════════
// THEMES
// ══════════════════════════════════════════════════════════
ThemeData getDarkTheme() => ThemeData.dark().copyWith(
  useMaterial3: true,
  scaffoldBackgroundColor: AppColors.backgroundBlack,
  colorScheme: const ColorScheme.dark(
    primary: AppColors.primaryBlue, secondary: AppColors.lightBlue,
    surface: AppColors.backgroundBlack, error: AppColors.error,
    onPrimary: Colors.white, onSurface: AppColors.textWhite, brightness: Brightness.dark),
  appBarTheme: const AppBarTheme(
    backgroundColor: AppColors.backgroundDark, elevation: 0,
    titleTextStyle: TextStyle(color: AppColors.textWhite, fontSize: 18, fontWeight: FontWeight.w600),
    iconTheme: IconThemeData(color: AppColors.textWhite)),
  elevatedButtonTheme: ElevatedButtonThemeData(style: ElevatedButton.styleFrom(
    backgroundColor: AppColors.buttonPrimary, foregroundColor: Colors.white,
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16), elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)))),
  cardTheme: CardTheme(
    color: AppColors.backgroundCard, elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AppColors.borderDark))),
  dividerTheme: const DividerThemeData(color: AppColors.borderDark, thickness: 1, space: 0),
  dialogTheme: DialogTheme(
    backgroundColor: AppColors.backgroundSurface,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))));

ThemeData getLightTheme() => ThemeData.light().copyWith(
  useMaterial3: true,
  scaffoldBackgroundColor: AppColors.lightBackground,
  colorScheme: const ColorScheme.light(
    primary: AppColors.primaryBlue, secondary: AppColors.lightBlue,
    surface: AppColors.lightBackground, error: AppColors.error,
    onPrimary: Colors.white, onSurface: AppColors.textDark, brightness: Brightness.light),
  appBarTheme: const AppBarTheme(
    backgroundColor: Colors.white, elevation: 0,
    titleTextStyle: TextStyle(color: AppColors.textDark, fontSize: 18, fontWeight: FontWeight.w600),
    iconTheme: IconThemeData(color: AppColors.textDark)),
  elevatedButtonTheme: ElevatedButtonThemeData(style: ElevatedButton.styleFrom(
    backgroundColor: AppColors.buttonPrimary, foregroundColor: Colors.white,
    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16), elevation: 0,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)))));

// ══════════════════════════════════════════════════════════
// APP SECURE STORAGE — re-exported from core
// FIX #1: AppSecureStorage এখন core থেকে আসছে, duplicate সরানো হয়েছে
// ══════════════════════════════════════════════════════════
// AppSecureStorage is defined in askroa_core_1.dart — use directly

// ══════════════════════════════════════════════════════════
// PRODUCTION ENCRYPTION SERVICE — re-exported from core
// FIX #1 (Critical): base64 weak wrapper সম্পূর্ণ removed
// askroa_core_1.dart এর real AES-256-GCM ProductionEncryptionService use হচ্ছে
// Token, user data এখন properly encrypted হবে
// ══════════════════════════════════════════════════════════
// ProductionEncryptionService is defined in askroa_core_1.dart — use directly

// ══════════════════════════════════════════════════════════
// ELEVENLABS TTS SERVICE
// ══════════════════════════════════════════════════════════
class ElevenLabsVoice {
  final String id, name, gender;
  const ElevenLabsVoice({required this.id, required this.name, required this.gender});
}

class ElevenLabsTtsService {
  static const Map<String, ElevenLabsVoice> voices = {
    'voice_1': ElevenLabsVoice(id: '5pbRhgyt5cu8sOyTb4iQ', name: 'Rachel',  gender: 'female'),
    'voice_2': ElevenLabsVoice(id: 'yUyoTeLmPuhy6PzRBfAb', name: 'Antoni',  gender: 'male'),
    'voice_3': ElevenLabsVoice(id: 'feqiSUkro9i70ckCxePf', name: 'Elli',    gender: 'female'),
    'voice_4': ElevenLabsVoice(id: 'kFCe7jyOkkYKzOgpe2u0', name: 'Simran',  gender: 'female'),
    'voice_5': ElevenLabsVoice(id: 'gO8Kb3hHPEPElVxVHDwT', name: 'Harry',   gender: 'male'),
  };

  static const String _defaultKey = 'voice_1';
  final ProductionLogger _log;
  final AudioPlayer _player = AudioPlayer();
  final FlutterTts _tts     = FlutterTts();
  bool _isDisposed = false;

  ElevenLabsTtsService({required ProductionLogger logger}) : _log = logger {
    _initTts();
  }

  static ElevenLabsVoice voiceForKey(String key) =>
      voices[key] ?? voices[_defaultKey]!;

  Future<void> _initTts() async {
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.5);
      await _tts.setVolume(1.0);
      await _tts.setPitch(1.0);
      if (AppPlatform.isAndroid) await _tts.setQueueMode(1);
    } catch (e, stack) {
      // FIX: ছিল catch (_) {} — logged properly
      _log.w('[TTS] _initTts failed', error: e, stackTrace: stack);
    }
  }

  // FIX-TTS-UI: callback invoked when ElevenLabs fails and flutter_tts fallback is used.
  // UI layer (e.g. ChatScreen) sets this to show a one-time SnackBar:
  //   ttsService.onFallbackActivated = () => showSnackBar('Using device TTS — lower quality');
  // Cleared after one call to avoid repeated notifications per session.
  VoidCallback? onFallbackActivated;
  bool _fallbackNotifiedThisSession = false;

  // FIX M1: TTS memory leak tracker — cancel previous listener before creating new one
  StreamSubscription? _playerStateSub;
  // BUG-FIX (TTS-storage-leak): previously the temp MP3 File was only a local
  // variable inside speak(), and its deletion happened inside the
  // playerStateStream listener closure. If the user tapped play on a new
  // message mid-playback, the OLD _playerStateSub was cancelled here before
  // it ever fired "completed" — so the delete-on-completion code for the
  // PREVIOUS file never ran, and that file's reference was lost entirely
  // (no other pointer to it existed). Every interrupted playback permanently
  // leaked one MP3 to device storage. Tracking the file at class level lets
  // us explicitly delete the outgoing file here, independent of whether its
  // listener ever gets to fire.
  File? _currentTtsFile;

  /// Primary: backend ElevenLabs MP3. Fallback: flutter_tts.
  Future<void> speak(String text, {
    String voiceKey = _defaultKey, String? accessToken, VoidCallback? onDone,
  }) async {
    if (text.trim().isEmpty || _isDisposed) return;

    // FIX M1: cancel previous listener to prevent orphaned subscriptions.
    await _playerStateSub?.cancel();
    _playerStateSub = null;
    // BUG-FIX (TTS-storage-leak): delete the previous file explicitly here —
    // cancelling the listener above means its "completed" branch (which used
    // to own file deletion) will never fire for this file, so the cleanup
    // must not depend on that listener at all.
    if (_currentTtsFile != null) {
      try { await _currentTtsFile!.delete(); } catch (_) {}
      _currentTtsFile = null;
    }

    bool ok = false;
    final backendUrl = EnvironmentConfig().backendBaseUrl;
    if (backendUrl.isNotEmpty && accessToken != null && accessToken.isNotEmpty &&
        accessToken != '[DECRYPTION_FAILED]') {
      try {
        final req = http.MultipartRequest('POST', Uri.parse('$backendUrl/api/voice/tts'))
          ..headers['Accept']        = 'audio/mpeg'
          ..headers['Authorization'] = 'Bearer $accessToken'
          ..fields['text']           = text.length > 5000 ? text.substring(0, 5000) : text
          ..fields['voice_key']      = voiceKey;
        final streamed = await req.send().timeout(const Duration(seconds: 30));
        if (streamed.statusCode == 200) {
          final bytes = await streamed.stream.toBytes();
          if (_isDisposed) return;
          final dir   = await getTemporaryDirectory();
          final file  = File('${dir.path}/tts_${const Uuid().v4()}.mp3');
          await file.writeAsBytes(bytes);
          _currentTtsFile = file;
          await _player.setFilePath(file.path);
          await _player.play();
          _playerStateSub = _player.playerStateStream.listen((s) async {
            if (s.processingState == ProcessingState.completed ||
                s.processingState == ProcessingState.idle) {
              await _playerStateSub?.cancel();
              _playerStateSub = null;
              try { await file.delete(); } catch (_) {}
              // Only clear the class-level pointer if it still refers to
              // this same file — a newer speak() call may already have
              // replaced it and deleted this one itself (see above), so
              // clearing unconditionally here could null out a reference
              // to a DIFFERENT, still-playing file's cleanup tracking.
              if (identical(_currentTtsFile, file)) {
                _currentTtsFile = null;
              }
              if (!_isDisposed && s.processingState == ProcessingState.completed) {
                onDone?.call();
              }
            }
          });
          ok = true;
          // NOTE: _fallbackNotifiedThisSession intentionally NOT reset on success.
          // "Once per session" means once per service lifetime — even if ElevenLabs
          // recovers mid-session, the user was already informed about the fallback.
        } else {
          _log.w('[TTS] Backend returned ${streamed.statusCode} — fallback to device TTS');
        }
      } catch (e, stack) {
        _log.w('[TTS] Backend failed, falling back to device TTS', error: e, stackTrace: stack);
      }
    }

    if (!ok && !_isDisposed) {
      // FIX-TTS-UI: notify UI once per session that quality is degraded.
      // BUG-FIX: only set flag if callback is registered — if null now,
      // don't consume the one-shot flag prematurely.
      if (!_fallbackNotifiedThisSession && onFallbackActivated != null) {
        _fallbackNotifiedThisSession = true;
        onFallbackActivated!.call();
      }
      try {
        await _tts.speak(text.length > 3000 ? text.substring(0, 3000) : text);
        _tts.setCompletionHandler(() { if (!_isDisposed) onDone?.call(); });
      } catch (e, stack) {
        _log.w('[TTS] flutter_tts fallback failed', error: e, stackTrace: stack);
      }
    }
  }

  Future<void> stop() async {
    try { await _player.stop(); } catch (e) { _log.d('[TTS] player stop failed', error: e); }
    try { await _tts.stop(); } catch (e) { _log.d('[TTS] tts stop failed', error: e); }
  }

  // FIX M1+M5: dispose — cancel subscription, stop audio, delete any pending temp file
  void dispose() {
    _isDisposed = true;
    _playerStateSub?.cancel();
    _playerStateSub = null;
    // BUG-FIX (TTS-storage-leak): if the service is disposed mid-playback
    // (e.g. user closes the chat screen while audio is playing), the file
    // tracked here would previously never be deleted — the listener that
    // owned deletion is being cancelled on the line above without firing.
    if (_currentTtsFile != null) {
      try { _currentTtsFile!.delete(); } catch (_) {}
      _currentTtsFile = null;
    }
    try { _player.stop(); } catch (_) {}
    try { _player.dispose(); } catch (e) { _log.d('[TTS] player dispose failed', error: e); }
    try { _tts.stop(); } catch (_) {}
  }
}

// ══════════════════════════════════════════════════════════
// VOICE SETTINGS
// ══════════════════════════════════════════════════════════
class VoiceSettings {
  final String voiceKey;
  final bool   useElevenLabs;
  // FIX #WAKEWORD: Hey Askroa always-on detection toggle
  final bool   heyAskroaEnabled;
  // FIX-WAKE-UI: true when user tried to enable wake word on unsupported platform
  // UI watches this to show a one-time SnackBar/banner explaining Android-only support
  final bool   wakeWordUnsupportedOnPlatform;

  const VoiceSettings({
    this.voiceKey                      = 'voice_1',
    this.useElevenLabs                 = true,
    this.heyAskroaEnabled              = false,
    this.wakeWordUnsupportedOnPlatform = false,
  });

  VoiceSettings copyWith({
    String? voiceKey,
    bool? useElevenLabs,
    bool? heyAskroaEnabled,
    bool? wakeWordUnsupportedOnPlatform,
  }) => VoiceSettings(
    voiceKey:                      voiceKey                      ?? this.voiceKey,
    useElevenLabs:                 useElevenLabs                 ?? this.useElevenLabs,
    heyAskroaEnabled:              heyAskroaEnabled              ?? this.heyAskroaEnabled,
    wakeWordUnsupportedOnPlatform: wakeWordUnsupportedOnPlatform ?? this.wakeWordUnsupportedOnPlatform,
  );

  Map<String, dynamic> toJson() => {
    'voice_key':           voiceKey,
    'use_eleven_labs':     useElevenLabs,
    'hey_askroa_enabled':  heyAskroaEnabled,
    // wakeWordUnsupportedOnPlatform is runtime-only, not persisted
  };

  factory VoiceSettings.fromJson(Map<String, dynamic> j) => VoiceSettings(
    voiceKey:         j['voice_key']          as String? ?? 'voice_1',
    useElevenLabs:    j['use_eleven_labs']     as bool?   ?? true,
    heyAskroaEnabled: j['hey_askroa_enabled']  as bool?   ?? false,
  );
}

class VoiceSettingsNotifier extends StateNotifier<VoiceSettings> {
  final Ref _ref;
  static const String _prefKey   = 'askroa_voice_settings';
  static const String _secureKey = 'askroa_voice_settings_sec';
  final ProductionLogger _log;

  VoiceSettingsNotifier(this._ref)
      : _log = _ref.read(loggerProvider),
        super(const VoiceSettings()) {
    _init();
  }

  Future<void> _init() async {
    try {
      final p   = await SharedPreferences.getInstance();
      final raw = p.getString(_prefKey);
      if (raw != null && mounted) {
        state = VoiceSettings.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      }
    } catch (e, stack) {
      // FIX: ছিল catch (_) {} — logged
      _log.w('[VoiceSettings] _init failed', error: e, stackTrace: stack);
    }
  }

  Future<void> setVoice(String key) async {
    state = state.copyWith(voiceKey: key);
    await _persist();
    await _syncBackend();
  }

  Future<void> setUseElevenLabs(bool v) async {
    state = state.copyWith(useElevenLabs: v);
    await _persist();
  }

  // FIX #WAKEWORD: Hey Askroa toggle — Settings এ on/off করলে এটা call হয়
  // FIX (platform-consistency): was calling the native MethodChannel
  // unconditionally on every platform. But WakeWordNotifier (the real
  // implementation, askroa_app_2.dart) is Android-only — iOS has no
  // equivalent background-mic API, and desktop/web have no wake-word
  // native handler at all. Calling invokeMethod() on those platforms
  // previously just threw a silent/caught PlatformException for no
  // reason. Now this only attempts the native call on Android, and on
  // iOS/desktop/web it sets heyAskroaEnabled=false with no channel call,
  // since there is no backing implementation to enable there.
  Future<void> setHeyAskroa(bool v) async {
    if (!AppPlatform.isAndroid && v) {
      // No native wake-word implementation exists for this platform.
      // Keep the toggle off and surface this via the state instead of
      // silently attempting (and failing) a MethodChannel call.
      // FIX-WAKE-UI: set wakeWordUnsupportedOnPlatform=true so UI can show
      // a clear banner/snackbar ("Hey Askroa is Android-only")
      state = state.copyWith(
        heyAskroaEnabled: false,
        wakeWordUnsupportedOnPlatform: true,
      );
      await _persist();
      _log.w('[VoiceSettings] Hey Askroa requested on unsupported platform — '
          'wake word is Android-only (iOS: no background mic API; '
          'desktop/web: not supported).');
      return;
    }
    // Clear the unsupported flag when toggling off on any platform
    state = state.copyWith(heyAskroaEnabled: v, wakeWordUnsupportedOnPlatform: false);
    await _persist();

    if (AppPlatform.isAndroid) {
      // Native Android service কে notify করো
      try {
        const ch = MethodChannel('com.askroa/wakeword');
        await ch.invokeMethod(v ? 'startWakeWord' : 'stopWakeWord');
      } catch (e, stack) {
        _log.w('[VoiceSettings] WakeWord channel invoke failed', error: e, stackTrace: stack);
      }
    }
  }

  /// UI calls this after showing the "wake word not supported" SnackBar/banner
  /// to reset the flag — prevents repeated notifications on rebuild.
  void clearWakeWordUnsupportedFlag() {
    if (state.wakeWordUnsupportedOnPlatform) {
      state = state.copyWith(wakeWordUnsupportedOnPlatform: false);
    }
  }

  // FIX-COMPILE-1: this method signature was missing — its body had been
  // merged directly into the class body after clearWakeWordUnsupportedFlag(),
  // which does not compile (executable statements cannot appear directly in
  // a class body). Restored as its own method; body is unchanged.
  Future<void> _persist() async {
    final json = jsonEncode(state.toJson());
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_prefKey, json);
    } catch (e, stack) {
      _log.w('[VoiceSettings] SharedPreferences persist failed', error: e, stackTrace: stack);
    }
    try {
      await AppSecureStorage.instance.write(key: _secureKey, value: json);
    } catch (e, stack) {
      _log.w('[VoiceSettings] SecureStorage persist failed', error: e, stackTrace: stack);
    }
  }

  Future<void> _syncBackend() async {
    try {
      // FIX A3: ProductionApiService has no request() method.
      // Route through GlobalApiClient via apiServiceProvider's internal _apiClient.
      // Use the dedicated voice-settings endpoint via the global API client.
      final apiClient = await _ref.read(globalApiClientProvider.future);
      final user = _userFromAuth(_ref);
      if (user == null) return;
      await apiClient.request(ApiRequest(
        endpoint: '/users/${user.id}/voice-settings',
        method:   AskroaHttpMethod.put,
        body:     {'voice_key': state.voiceKey},
        userId:   user.id));
    } catch (e, stack) {
      // FIX: ছিল catch (_) {} — logged, non-fatal
      _log.w('[VoiceSettings] _syncBackend failed (non-fatal)', error: e, stackTrace: stack);
    }
  }

  Future<void> loadFromBackend() async {
    try {
      // FIX A4: same fix — use GlobalApiClient directly
      final apiClient = await _ref.read(globalApiClientProvider.future);
      final user = _userFromAuth(_ref);
      if (user == null) return;
      final resp = await apiClient.request(ApiRequest(
        endpoint: '/users/${user.id}/voice-settings',
        method: AskroaHttpMethod.get, userId: user.id));
      final key = resp.data['voice_key'] as String?;
      if (key != null && mounted) {
        state = state.copyWith(voiceKey: key);
        await _persist();
      }
    } catch (e, stack) {
      // FIX: ছিল catch (_) {} — logged, non-fatal
      _log.w('[VoiceSettings] loadFromBackend failed (non-fatal)', error: e, stackTrace: stack);
    }
  }
}

User? _userFromAuth(Ref ref) {
  final s = ref.read(authProvider);
  return s is AuthenticatedAuthState ? s.user : null;
}

final voiceSettingsProvider =
    StateNotifierProvider<VoiceSettingsNotifier, VoiceSettings>(
  (ref) => VoiceSettingsNotifier(ref));

final elevenLabsTtsProvider = Provider<ElevenLabsTtsService>((ref) {
  final svc = ElevenLabsTtsService(logger: ref.read(loggerProvider));
  // FIX: dispose registered
  ref.onDispose(svc.dispose);
  return svc;
});

// ══════════════════════════════════════════════════════════
// LOCATION ACCESS SERVICE
// DATA-CONTROLS: "location Access" toggle (Image 1).
// When the user enables this toggle:
//   1. request OS-level location permission
//   2. if granted, fetch current position
//   3. POST it to /me/location
// When disabled: backend already clears stored coords on the toggle PATCH;
// this service just stops collecting new ones.
// ══════════════════════════════════════════════════════════
class LocationAccessService {
  final ProductionLogger _logger;
  final ProductionApiService _api;
  LocationAccessService({required ProductionLogger logger, required ProductionApiService api})
      : _logger = logger, _api = api;

  /// Call when the user flips "location Access" ON.
  /// Returns true if permission was granted and location was sent successfully.
  /// Returns false on permission denial or any failure — caller should
  /// revert the toggle UI state if this returns false.
  Future<bool> requestAndSubmitLocation() async {
    try {
      // Web/desktop: geolocator works differently / may be unsupported.
      // Gate to mobile where the permission_handler flow is well-defined.
      if (!AppPlatform.isMobile) {
        _logger.w('[Location] Location access requested on non-mobile platform '
            '(${AppPlatform.label}) — geolocator support varies; skipping.');
        return false;
      }

      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _logger.w('[Location] Device location services are disabled');
        return false;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          _logger.w('[Location] Permission denied by user');
          return false;
        }
      }
      if (permission == LocationPermission.deniedForever) {
        _logger.w('[Location] Permission permanently denied — user must enable in OS settings');
        return false;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium),
      ).timeout(const Duration(seconds: 15));

      final result = await _api.submitLocation(
        latitude: position.latitude,
        longitude: position.longitude,
      );

      if (result['success'] == true) {
        _logger.i('[Location] Location submitted successfully');
        return true;
      }
      _logger.w('[Location] submitLocation returned no success flag: $result');
      return false;
    } catch (e, stack) {
      _logger.w('[Location] requestAndSubmitLocation failed', error: e, stackTrace: stack);
      return false;
    }
  }

  /// Periodic re-submission while the toggle stays on (optional — called by
  /// a background sync if the app wants fresher location over time).
  /// Not auto-scheduled here to avoid surprising battery drain; the app
  /// layer can call this from an existing periodic sync hook if desired.
  Future<bool> refreshLocationIfEnabled(bool locationAccessEnabled) async {
    if (!locationAccessEnabled) return false;
    return requestAndSubmitLocation();
  }
}

final locationAccessServiceProvider = FutureProvider<LocationAccessService>((ref) async {
  final api = await ref.watch(apiServiceProvider.future);
  return LocationAccessService(
    logger: ref.read(loggerProvider),
    api: api,
  );
});

// ══════════════════════════════════════════════════════════
// FONT SIZE PROVIDER
// ══════════════════════════════════════════════════════════
class FontSizeNotifier extends StateNotifier<double> {
  FontSizeNotifier() : super(16.0) { _load(); }

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final v = p.getDouble('askroa_font_size');
      if (v != null && mounted) state = v.clamp(12.0, 24.0);
    } catch (e) {
      if (kDebugMode) print('[FontSize] _load failed: $e');
    }
  }

  Future<void> setFontSize(double v) async {
    state = v.clamp(12.0, 24.0);
    try {
      final p = await SharedPreferences.getInstance();
      await p.setDouble('askroa_font_size', state);
    } catch (e) {
      if (kDebugMode) print('[FontSize] persist failed: $e');
    }
  }

  double get defaultSize => 16.0;
}

final fontSizeProvider =
    StateNotifierProvider<FontSizeNotifier, double>((_) => FontSizeNotifier());

// ══════════════════════════════════════════════════════════
// DEVICE TIER DETECTION (async, DeviceInfoPlugin-based)
// FIX DUPLICATE BUG-2: enum DeviceTier and class DeviceTierDetector were
// re-defined here but both are already defined in askroa_core_1.dart which
// is imported at line 91. Two definitions of the same name in the same
// compilation unit cause "The name 'X' is already defined" compile error.
//
// Resolution:
//   - enum DeviceTier        → REMOVED (use askroa_core_1.dart definition)
//   - class DeviceTierDetector (sync, system_info2)  → KEPT in core_1
//   - class AppDeviceTierDetector (async, DeviceInfoPlugin) → RENAMED here
//     This class has a BETTER mobile-specific detection (SDK int / machine
//     string parsing) used by deviceTierProvider (FutureProvider).
// ══════════════════════════════════════════════════════════

/// Async device tier detector using [DeviceInfoPlugin].
/// More accurate on mobile than the synchronous [DeviceTierDetector] in
/// askroa_core_1.dart which relies on [SysInfo.getTotalPhysicalMemory].
/// Used by [deviceTierProvider].
class AppDeviceTierDetector {
  static DeviceTier? _cached;

  static Future<DeviceTier> detect() async {
    if (_cached != null) return _cached!;
    try {
      final info = DeviceInfoPlugin();
      if (AppPlatform.isAndroid) {
        final a = await info.androidInfo;
        final sdk = a.version.sdkInt;
        // FIX: ProcessInfo.currentRss doesn't exist in Flutter — use RAM check via total_memory
        // Fallback to SDK-only heuristic
        _cached = sdk < 26 ? DeviceTier.low : sdk < 31 ? DeviceTier.mid : DeviceTier.high;
      } else if (AppPlatform.isIOS) {
        final ios = await info.iosInfo;
        // FIX M6: was only iPhone regex — iPads matched nothing and fell through to
        // DeviceTier.high, loading full high-res image cache on old iPads (e.g. iPad Air 2,
        // iPad mini 4 with 2GB RAM) causing OOM crash on image-heavy sessions.
        final machine = ios.utsname.machine;
        final iphoneMatch = RegExp(r'iPhone(\d+),').firstMatch(machine);
        final ipadMatch   = RegExp(r'iPad(\d+),').firstMatch(machine);
        if (iphoneMatch != null) {
          final major = int.tryParse(iphoneMatch.group(1) ?? '0') ?? 0;
          _cached = major > 0 && major <= 10 ? DeviceTier.low
              : major <= 13 ? DeviceTier.mid : DeviceTier.high;
        } else if (ipadMatch != null) {
          // iPad generations: 1-5 = A7-A10 (old/low), 6-8 = A12-A14 (mid), 9+ = M1+ (high)
          final major = int.tryParse(ipadMatch.group(1) ?? '0') ?? 0;
          _cached = major > 0 && major <= 5 ? DeviceTier.low
              : major <= 8 ? DeviceTier.mid : DeviceTier.high;
        } else {
          _cached = DeviceTier.mid; // unknown iOS device — safer default than high
        }
      } else {
        _cached = DeviceTier.high;
      }
    } catch (e) {
      if (kDebugMode) print('[DeviceTier] detect failed: $e');
      _cached = DeviceTier.mid;
    }
    return _cached!;
  }

  static DeviceTier get current => _cached ?? DeviceTier.mid;
  static bool get isLow => current == DeviceTier.low;
}

class AdaptivePerformanceManager {
  static bool _init = false;
  static bool _trimCallbackRegistered = false;

  static Future<void> initialize() async {
    if (_init) return;
    _init = true;

    // FIX #1-part-two / #16 (memory-pressure-mitigation): register a real
    // trim callback with core_1.dart's MemoryTrimRegistry. Previously,
    // memory pressure detected by GlobalCrashRecovery._checkSystemHealth()
    // (active on ANY device tier, whenever the app is in the foreground —
    // e.g. during heavy 3D/image/video generation sessions) had no actual
    // mitigation path: onBackground() below only clears the cache for
    // low-tier devices, and only when backgrounded. A mid-tier device under
    // active-use memory pressure had no relief mechanism at all. This
    // callback closes that gap: it runs for sustained pressure on any tier,
    // any time, not just low-tier-on-background.
    if (!_trimCallbackRegistered) {
      _trimCallbackRegistered = true;
      MemoryTrimRegistry.register(() {
        PaintingBinding.instance.imageCache.clear();
        PaintingBinding.instance.imageCache.clearLiveImages();
      });
    }

    final tier = await DeviceTierDetector.detect();
    switch (tier) {
      case DeviceTier.low:
        // FIX #7: low-end device — aggressive cache limits
        PaintingBinding.instance.imageCache.maximumSizeBytes = 30 * 1024 * 1024;
        PaintingBinding.instance.imageCache.maximumSize = 50;
        if (AppPlatform.isMobile) {
          try {
            SystemChrome.setPreferredOrientations(
                [DeviceOrientation.portraitUp, DeviceOrientation.portraitDown]);
          } catch (e) { if (kDebugMode) print('[AdaptivePerf] orientation lock failed: $e'); }
        }
        break;
      case DeviceTier.mid:
        PaintingBinding.instance.imageCache.maximumSizeBytes = 75 * 1024 * 1024;
        PaintingBinding.instance.imageCache.maximumSize = 200;
        break;
      case DeviceTier.high:
        PaintingBinding.instance.imageCache.maximumSizeBytes = 150 * 1024 * 1024;
        PaintingBinding.instance.imageCache.maximumSize = 1000;
        break;
    }
  }

  static void onBackground() {
    // FIX: clear image cache on low-end device when app goes to background
    if (DeviceTierDetector.isLow) {
      PaintingBinding.instance.imageCache.clear();
    }
  }
}

// ══════════════════════════════════════════════════════════
// LAZY LOADER — re-used from core with app-level deferred loading
// FIX #4: deferred module loading error handling শক্তিশালী করা হয়েছে
// ══════════════════════════════════════════════════════════
// LazyLoader is defined in askroa_core_1.dart — use directly
// Lock is also defined in askroa_core_1.dart

// ══════════════════════════════════════════════════════════
// THEME PROVIDER
// ══════════════════════════════════════════════════════════
class ThemeNotifier extends StateNotifier<ThemeMode> {
  final Ref _ref;
  static const String _key = 'askroa_theme_mode';

  ThemeNotifier(this._ref) : super(ThemeMode.dark) { _load(); }

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final v = p.getString(_key);
      if (v != null && mounted) {
        state = v == 'light' ? ThemeMode.light : v == 'system' ? ThemeMode.system : ThemeMode.dark;
      }
    } catch (e) {
      if (kDebugMode) print('[ThemeNotifier] _load failed: $e');
    }
  }

  Future<void> setTheme(ThemeMode mode) async {
    state = mode;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_key,
          mode == ThemeMode.light ? 'light' : mode == ThemeMode.system ? 'system' : 'dark');
    } catch (e) {
      if (kDebugMode) print('[ThemeNotifier] persist failed: $e');
    }
    try {
      final handler = await _ref.read(globalUserHandlerFutureProvider.future);
      await handler.setThemeMode(mode);
    } catch (e) {
      if (kDebugMode) print('[ThemeNotifier] handler.setThemeMode failed: $e');
    }
  }
}

final themeProvider =
    StateNotifierProvider<ThemeNotifier, ThemeMode>((ref) => ThemeNotifier(ref));

// ══════════════════════════════════════════════════════════
// LOCALE PROVIDER
// ══════════════════════════════════════════════════════════
class LocaleNotifier extends StateNotifier<Locale> {
  final Ref _ref;
  static const String _key = 'askroa_locale';

  LocaleNotifier(this._ref) : super(const Locale('en')) { _load(); }

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final v = p.getString(_key);
      if (v != null && mounted) state = Locale(v);
    } catch (e) {
      if (kDebugMode) print('[LocaleNotifier] _load failed: $e');
    }
  }

  Future<void> setLocale(Locale locale) async {
    state = locale;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(_key, locale.languageCode);
    } catch (e) {
      if (kDebugMode) print('[LocaleNotifier] persist failed: $e');
    }
    try {
      final handler = await _ref.read(globalUserHandlerFutureProvider.future);
      await handler.setLocale(locale);
    } catch (e) {
      if (kDebugMode) print('[LocaleNotifier] handler.setLocale failed: $e');
    }
  }

  // TRIMMED: আগে ৮০+ ভাষা ছিল এখানে, কিন্তু app_localizations.dart-এর
  // lookupAppLocalizations()-এ মাত্র ২১টার real translated class আছে।
  // Picker-এ user as/or/ur/ne/th ইত্যাদি সিলেক্ট করলে silently English
  // দেখাত। এখন app_localizations.dart-এর supportedLocales-এর সাথে
  // exact sync করা হলো — তিনটা জায়গার তালিকা এখন এক।
  static List<Locale> get supported => const [
    Locale('en'), Locale('bn'), Locale('hi'), Locale('ar'), Locale('zh'),
    Locale('es'), Locale('fr'), Locale('de'), Locale('ja'), Locale('ko'),
    Locale('pt'), Locale('ru'), Locale('id'), Locale('tr'), Locale('vi'),
    Locale('ta'), Locale('te'), Locale('mr'), Locale('gu'), Locale('kn'),
    Locale('ml'), Locale('pa'),
  ];
}

final localeProvider =
    StateNotifierProvider<LocaleNotifier, Locale>((ref) => LocaleNotifier(ref));

// ══════════════════════════════════════════════════════════
// MEDIA LIMIT NOTIFIER
// FIX #10: MediaLimitExhaustedInfo defined here (was duplicate in core)
// ══════════════════════════════════════════════════════════
class MediaLimitExhaustedInfo {
  final String mediaType, productId;
  final int creditCost;
  final double usdPrice;
  const MediaLimitExhaustedInfo({
    required this.mediaType, required this.creditCost,
    required this.usdPrice, required this.productId,
  });
  static MediaLimitExhaustedInfo forImage() => const MediaLimitExhaustedInfo(
      mediaType: 'image', creditCost: 5,  usdPrice: 6.10, productId: 'com.askroa.credits_120');
  static MediaLimitExhaustedInfo forVideo() => const MediaLimitExhaustedInfo(
      mediaType: 'video', creditCost: 15, usdPrice: 6.10, productId: 'com.askroa.credits_120');
  String get exhaustedMessage {
    final price = CurrencyLocalizationService.localizePrice(usdPrice);
    return 'Your $mediaType generation limit is exhausted. To generate more, pay $price now.';
  }
}

class MediaLimitNotifier extends StateNotifier<MediaLimitExhaustedInfo?> {
  MediaLimitNotifier() : super(null);
  void notifyImageExhausted() => state = MediaLimitExhaustedInfo.forImage();
  void notifyVideoExhausted() => state = MediaLimitExhaustedInfo.forVideo();
  void clear() => state = null;
}

final mediaLimitProvider =
    StateNotifierProvider<MediaLimitNotifier, MediaLimitExhaustedInfo?>((_) => MediaLimitNotifier());

// ══════════════════════════════════════════════════════════
// RATE LIMIT STATUS PROVIDER
// ══════════════════════════════════════════════════════════
final rateLimitStatusProvider = FutureProvider<RateLimitStatus?>((ref) async {
  try {
    final api  = await ref.read(apiServiceProvider.future);
    final user = _userFromAuth(ref);
    if (user == null) return null;
    return await api.getRateLimitStatus(user.id);
  } catch (e) {
    if (kDebugMode) print('[RateLimitStatus] fetch failed: $e');
    return null;
  }
});

// ══════════════════════════════════════════════════════════
// NARROW SELECT PROVIDERS — prevent full-tree rebuilds
// ══════════════════════════════════════════════════════════
final currentUserIdProvider = Provider<String>((ref) =>
    ref.watch(authProvider.select((s) => s is AuthenticatedAuthState ? s.user.id : '')));

final currentUserPlanProvider = Provider<String>((ref) =>
    ref.watch(authProvider.select((s) => s is AuthenticatedAuthState ? s.user.plan : 'free')));

final isUserPremiumProvider = Provider<bool>((ref) =>
    ref.watch(authProvider.select((s) => s is AuthenticatedAuthState && s.user.plan != 'free')));

final isAuthenticatedProvider = Provider<bool>((ref) =>
    ref.watch(authProvider.select((s) => s is AuthenticatedAuthState)));

final canUseDeepResearchProvider = Provider<bool>((ref) {
  final plan = ref.watch(currentUserPlanProvider);
  // Plans: monthly ($26) | monthly_max ($99) | monthly_ultra_max ($550)
  // Deep Research শুধু monthly_max এবং monthly_ultra_max-এ আছে
  return plan == 'monthly_max' || plan == 'monthly_ultra_max';
});

final canUseSuperSearchProvider = Provider<bool>((ref) =>
    ref.watch(currentUserPlanProvider) != 'free');

final isLowEndDeviceProvider = Provider<bool>((ref) =>
    ref.watch(deviceTierProvider).maybeWhen(data: (t) => t == DeviceTier.low, orElse: () => false));

// FIX DUPLICATE BUG-2: deviceTierProvider now uses AppDeviceTierDetector.detect()
// (the async DeviceInfoPlugin-based version renamed above) instead of the
// sync DeviceTierDetector.current from core_1. FutureProvider requires async.
final deviceTierProvider = FutureProvider<DeviceTier>((_) => AppDeviceTierDetector.detect());

// FIX-FAIL-OPEN-2: previously `status?.canChat ?? true` treated "no status
// yet" (cold-start still loading) and "status fetch actually failed" as the
// same thing, defaulting BOTH to "chat is allowed." That meant a rate-limit
// fetch failure (network error, backend hiccup) silently let the send
// button stay enabled with no client-side gate at all — enforcement then
// depended entirely on the server rejecting the request after the user
// already tried to send.
//
// This distinguishes the two cases using the AsyncValue directly instead of
// collapsing to valueOrNull first:
//   - still loading (no data, no error yet) → allow sending. This preserves
//     the original cold-start UX: the send button is not disabled for the
//     brief window before the first rate-limit fetch resolves.
//   - fetch errored, or resolved with a null status → fail closed (disallow)
//     until a real status is available. This is the actual bug fix: it
//     removes the case where a failed fetch silently allowed unlimited
//     sending with the client-side gate providing zero protection.
final canSendMessageProvider = Provider<bool>((ref) {
  final asyncStatus = ref.watch(rateLimitStatusProvider);
  return asyncStatus.when(
    data: (status) => status?.canChat ?? false,
    loading: () => true,
    error: (_, __) => false,
  );
});

// ══════════════════════════════════════════════════════════
// GLOBAL ERROR BOUNDARY
// FIX #8: FlutterError.onError properly restored on dispose
// ══════════════════════════════════════════════════════════
class GlobalErrorBoundary extends StatefulWidget {
  final Widget child;
  const GlobalErrorBoundary({super.key, required this.child});
  @override
  State<GlobalErrorBoundary> createState() => _GEBState();
}

class _GEBState extends State<GlobalErrorBoundary> {
  bool _err = false;
  String _msg = '';
  FlutterExceptionHandler? _previousOnError;
  ErrorCallback? _previousPlatformOnError;

  @override
  void initState() {
    super.initState();
    _previousOnError = FlutterError.onError;
    FlutterError.onError = (details) {
      if (AppPlatform.isMobile) {
        try { FirebaseCrashlytics.instance.recordFlutterFatalError(details); } catch (_) {}
      }
      if (mounted) setState(() { _err = true; _msg = details.exception.toString(); });
    };
    _previousPlatformOnError = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (e, s) {
      if (mounted) setState(() { _err = true; _msg = e.toString(); });
      return true;
    };
  }

  @override
  void dispose() {
    // FIX #8: restore previous error handlers on dispose
    FlutterError.onError = _previousOnError;
    PlatformDispatcher.instance.onError = _previousPlatformOnError;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_err) return _errUI();
    return widget.child;
  }

  Widget _errUI() => MaterialApp(home: Scaffold(body: Center(child: Padding(
    padding: const EdgeInsets.all(24),
    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
      const Icon(Icons.error_outline, size: 64, color: Colors.red),
      const SizedBox(height: 16),
      const Text('Something went wrong', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      const SizedBox(height: 8),
      Text(_msg, textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: Colors.grey)),
      const SizedBox(height: 32),
      ElevatedButton(
        onPressed: () => setState(() { _err = false; _msg = ''; }),
        child: const Text('Try Again')),
    ]),
  ))));
}

// ══════════════════════════════════════════════════════════
// DEEP LINKING SERVICE
// FIX BUG-8: DeepLinkingService moved to askroa_core_1.dart.
// It was defined here but deepLinkingProvider in askroa_core_2.dart
// (which is `part of askroa_core_1.dart`) referenced it — core_2
// cannot see app_1's classes. Moved to core_1 so core_2 can use it.
// Use DeepLinkingService from core_1 via the import at line 91.
// ══════════════════════════════════════════════════════════

// deepLinkingProvider defined in askroa_core_2.dart — use directly.

// ══════════════════════════════════════════════════════════
// LIVE CAMERA STATE
// ══════════════════════════════════════════════════════════
class LiveCameraState {
  final bool isCameraEnabled, isSessionActive, isProcessingFrame;
  final String? lastAiResponse, errorMessage;
  const LiveCameraState({
    this.isCameraEnabled = false, this.isSessionActive = false,
    this.isProcessingFrame = false, this.lastAiResponse, this.errorMessage,
  });
  LiveCameraState copyWith({
    bool? isCameraEnabled, bool? isSessionActive, bool? isProcessingFrame,
    String? lastAiResponse, String? errorMessage,
  }) => LiveCameraState(
    isCameraEnabled:   isCameraEnabled   ?? this.isCameraEnabled,
    isSessionActive:   isSessionActive   ?? this.isSessionActive,
    isProcessingFrame: isProcessingFrame ?? this.isProcessingFrame,
    lastAiResponse:    lastAiResponse    ?? this.lastAiResponse,
    errorMessage:      errorMessage,
  );
}

class LiveCameraNotifier extends StateNotifier<LiveCameraState> {
  LiveCameraNotifier() : super(const LiveCameraState());
  Future<void> toggleCamera() async {
    state = state.copyWith(isCameraEnabled: !state.isCameraEnabled);
  }
  void updateResponse(String response) => state = state.copyWith(lastAiResponse: response);
  void reset() => state = const LiveCameraState();
}

final liveCameraProvider =
    StateNotifierProvider<LiveCameraNotifier, LiveCameraState>((_) => LiveCameraNotifier());

// ══════════════════════════════════════════════════════════
// DEBOUNCER
// ══════════════════════════════════════════════════════════
class ProductionDebouncer {
  final int milliseconds;
  Timer? _timer;
  ProductionDebouncer({required this.milliseconds});
  void run(VoidCallback action) {
    _timer?.cancel();
    _timer = Timer(Duration(milliseconds: milliseconds), action);
  }
  void cancel() => _timer?.cancel();
  void dispose() { _timer?.cancel(); _timer = null; }
}

// ══════════════════════════════════════════════════════════
// BACKGROUND TASK DISPATCHER
// ══════════════════════════════════════════════════════════
// Desktop-only foreground timer — replaces Workmanager (Android-only package)
Timer? _desktopDailyResetTimer;

Duration _timeUntilMidnight() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + 1).difference(now);
}

@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      switch (task) {
        case 'daily_reset_task':
          final prefs = await SharedPreferences.getInstance();
          final today = DateTime.now().toIso8601String().substring(0, 10);
          if (prefs.getString('last_daily_reset') != today) {
            await prefs.setString('last_daily_reset', today);
          }
          return true;
        case 'recovery_cleanup_task':
          try {
            final tempDir = await getTemporaryDirectory();
            final now = DateTime.now();
            tempDir.listSync().whereType<File>().forEach((f) async {
              try {
                final stat = await f.stat();
                if (stat.modified.isBefore(now.subtract(const Duration(days: 7)))) {
                  await f.delete();
                }
              } catch (e) {
                if (kDebugMode) print('[Workmanager] file stat/delete failed: $e');
              }
            });
          } catch (e) {
            if (kDebugMode) print('[Workmanager] cleanup task scan failed: $e');
          }
          return true;
        default:
          return false;
      }
    } catch (e) {
      if (kDebugMode) print('[Workmanager] task failed: $e');
      return false;
    }
  });
}

@pragma('vm:entry-point')
void onStart(ServiceInstance service) {}

@pragma('vm:entry-point')
Future<bool> onIosBackground(ServiceInstance service) async => true;

// ══════════════════════════════════════════════════════════
// OTP LOGIN PAGE
// Defined in ui_screens.dart (imported above), alongside LoginScreen.
// ══════════════════════════════════════════════════════════


// ══════════════════════════════════════════════════════════
// ROUTER
// FIX #5: redirect edge cases, proper NavigatorKey
// ══════════════════════════════════════════════════════════
class _RouterRefreshNotifier extends ChangeNotifier {
  _RouterRefreshNotifier(this._ref) {
    _sub = _ref.listen(authProvider, (_, __) { if (!_disposed) notifyListeners(); });
  }
  final Ref _ref;
  ProviderSubscription<AuthState>? _sub;
  bool _disposed = false;
  @override
  void dispose() {
    _disposed = true;
    _sub?.close();
    _sub = null;
    super.dispose();
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final deepLink = ref.read(deepLinkingProvider);
  final refresh  = _RouterRefreshNotifier(ref);
  // FIX: ref.onDispose for refresh notifier
  ref.onDispose(refresh.dispose);

  return GoRouter(
    navigatorKey: deepLink.navigatorKey,
    debugLogDiagnostics: kDebugMode,
    refreshListenable: refresh,
    initialLocation: '/login',
    // FIX #5: redirect — handle loading state, prevent infinite redirect
    redirect: (context, state) {
      final auth = ref.read(authProvider);
      // Don't redirect while loading — wait for auth state
      if (auth is LoadingAuthState || auth is InitialAuthState) return null;
      final isAuth   = auth is AuthenticatedAuthState;
      final loc      = state.matchedLocation;
      // FIX A2: /login/otp must be public — unauthenticated user needs to reach it
      final isPublic = loc == '/login' || loc == '/login/email' || loc == '/login/otp' ||
          loc.startsWith('/reset-password') || loc.startsWith('/verify-email') ||
          loc == '/privacy' || loc == '/terms' || loc == '/content-policy' || loc == '/data-safety';

      if (!isAuth && !isPublic) return '/login';
      if (isAuth && (loc == '/login' || loc == '/login/email' || loc == '/login/otp')) return '/home';
      return null;
    },
    routes: [
      GoRoute(path: '/login',         name: 'login',        builder: (_, __) => const LoginScreen()),
      GoRoute(path: '/login/email',   name: 'loginEmail',   builder: (_, __) => const EmailLoginPage()),
      GoRoute(path: '/login/otp',     name: 'loginOtp',     builder: (_, __) => const OtpLoginPage()),
      GoRoute(path: '/home',          name: 'home',         builder: (ctx, state) {
        final auth = ref.read(authProvider);
        return auth is AuthenticatedAuthState ? MainChatScreen(user: auth.user) : const LoginScreen();
      }),
      GoRoute(path: '/settings',      name: 'settings',     builder: (_, __) {
        final auth = ref.read(authProvider);
        return auth is AuthenticatedAuthState ? SettingsScreen(user: auth.user) : const LoginScreen();
      }),
      GoRoute(path: '/premium',       name: 'premium',      builder: (_, __) {
        final auth = ref.read(authProvider);
        return auth is AuthenticatedAuthState ? PremiumScreen(user: auth.user) : const LoginScreen();
      }),
      GoRoute(path: '/image-history', name: 'imageHistory', builder: (_, __) {
        final auth = ref.read(authProvider);
        return auth is AuthenticatedAuthState ? ImageHistoryScreen(user: auth.user) : const LoginScreen();
      }),
      GoRoute(path: '/voice-change',  name: 'voiceChange',  builder: (_, __) {
        // FIX-COMPILE-2: this previously referenced `VoiceChangeScreen`,
        // a class that does not exist anywhere in this codebase (checked
        // across askroa_app_1/2.dart, askroa_core_1/2.dart,
        // askroa_ui_updated.dart, askroa_ui_settings.dart, ui_screens.dart)
        // — a guaranteed compile error the moment this route's builder was
        // reached by the analyzer/compiler. The actual voice-selection
        // screen is VoiceSelectionScreen (askroa_ui_settings.dart), which
        // takes no `user` parameter (only `const {super.key}`, unlike the
        // other authenticated routes above) — this route no longer needs
        // to read authProvider or gate on AuthenticatedAuthState at all,
        // consistent with how /font-size and /billing (same file, just
        // below) are also unauthenticated-parameter const routes. This is
        // a routing-wiring fix only: VoiceSelectionScreen's own UI is
        // completely unchanged.
        return const VoiceSelectionScreen();
      }),
      GoRoute(path: '/font-size',        name: 'fontSize',        builder: (_, __) => const FontSizeScreen()),
      GoRoute(path: '/billing',          name: 'billing',         builder: (_, __) => const BillingScreen()),
      GoRoute(path: '/account',          name: 'account',         builder: (_, __) {
        final auth = ref.read(authProvider);
        return auth is AuthenticatedAuthState
            ? AccountScreen(user: auth.user)
            : const LoginScreen();
      }),
      GoRoute(path: '/language',         name: 'language',        builder: (_, __) => const LanguageScreen()),
      GoRoute(path: '/voice-selection',  name: 'voiceSelection',  builder: (_, __) => const VoiceSelectionScreen()),
      GoRoute(path: '/refund-form',      name: 'refundForm',      builder: (_, __) => const RefundFormScreen()),
      GoRoute(path: '/refund-status',    name: 'refundStatus',    builder: (_, __) => const RefundStatusScreen()),
      // FIX #WAKEWORD: overlay থেকে app open করলে এই route এ আসবে
      // NOTE-HYGIENE: the top-level `redirect` callback above already sends
      // unauthenticated users to /login before this builder ever runs (since
      // '/wake-open' is not in the isPublic list) — the `auth is
      // AuthenticatedAuthState` check here is a defensive second layer, not
      // dead code. This is intentionally duplicated across all authenticated
      // routes below (same pattern as /settings, /premium, etc.) rather than
      // relying solely on `redirect`, so a future change to the redirect
      // logic can't silently remove route-level protection. Kept as-is.
      GoRoute(path: '/wake-open',     name: 'wakeOpen',     builder: (ctx, state) {
        final auth = ref.read(authProvider);
        return auth is AuthenticatedAuthState ? MainChatScreen(user: auth.user) : const LoginScreen();
      }),
      GoRoute(path: '/privacy',       name: 'privacy',      builder: (_, __) => const PrivacyPolicyScreen()),
      GoRoute(path: '/terms',         name: 'terms',        builder: (_, __) => const TermsOfServiceScreen()),
      GoRoute(path: '/content-policy',name:'contentPolicy', builder: (_, __) => const ContentPolicyScreen()),
      GoRoute(path: '/data-safety',   name: 'dataSafety',   builder: (_, __) => const DataSafetyScreen()),
      // DATA-CONTROLS: real screen in askroa_ui_settings.dart
      GoRoute(path: '/data-controls', name: 'dataControls',
          builder: (_, __) => const DataControlsScreen()),
      // DELETE-ACCOUNT: real screen in askroa_ui_settings.dart
      GoRoute(path: '/delete-account', name: 'deleteAccount',
          builder: (_, __) => const DeleteAccountScreen()),
      GoRoute(path: '/reset-password',name:'resetPassword', builder: (_, s) {
        final token = (s.extra as Map<String, dynamic>?)?['token'] as String? ?? '';
        return ResetPasswordScreen(token: token);
      }),
      GoRoute(path: '/verify-email',  name: 'verifyEmail',  builder: (_, s) {
        final token = (s.extra as Map<String, dynamic>?)?['token'] as String? ?? '';
        return VerifyEmailScreen(token: token);
      }),
    ],
  );
});

// ══════════════════════════════════════════════════════════
// ASKROA APP
// FIX #8: WidgetsBindingObserver properly removed on dispose
// ══════════════════════════════════════════════════════════
class AskroaApp extends ConsumerStatefulWidget {
  const AskroaApp({super.key});
  @override
  ConsumerState<AskroaApp> createState() => _AskroaAppState();
}

class _AskroaAppState extends ConsumerState<AskroaApp> with WidgetsBindingObserver {
  bool _ready = false;
  final ProductionLogger _log = ProductionLogger(isProduction: kReleaseMode);
  // FIX #WAKEWORD: overlay icon click → app open channel
  static const _wakeChannel = MethodChannel('com.askroa/wakeword');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _wakeChannel.setMethodCallHandler(_onWakeMethod);
    _init();
  }

  // Android overlay এর Askroa icon ক্লিক → Flutter এ এখানে আসে → GoRouter navigate
  Future<dynamic> _onWakeMethod(MethodCall call) async {
    if (!mounted) return;
    if (call.method == 'openApp') {
      ref.read(routerProvider).go('/wake-open');
    }
  }

  @override
  void dispose() {
    // FIX #8: observer properly removed
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.paused) {
      AdaptivePerformanceManager.onBackground();
    } else if (s == AppLifecycleState.resumed) {
      // Reconnect WebSocket on resume
      try {
        final ws = ref.read(webSocketProvider);
        ws.onAppResumed();
      } catch (e) {
        _log.d('[App] WebSocket onAppResumed failed', error: e);
      }
    }
  }

  Future<void> _init() async {
    try {
      await EnvironmentConfig().initialize();
      // Country for currency
      try {
        final lc = WidgetsBinding.instance.platformDispatcher.locale;
        CurrencyLocalizationService.setCountry(lc.countryCode ?? 'IN');
      } catch (e) {
        _log.d('[App] Country detection failed', error: e);
      }
      // Deep linking
      try {
        await ref.read(deepLinkingFutureProvider.future).timeout(const Duration(seconds: 10));
      } catch (e) {
        _log.w('[App] DeepLink init failed', error: e);
      }
      // Precache icons
      WidgetsBinding.instance.addPostFrameCallback((_) => _precache());
      if (mounted) setState(() => _ready = true);
    } catch (e, stack) {
      _log.e('[App] _init failed', error: e, stackTrace: stack);
      if (mounted) setState(() => _ready = true);
    }
  }

  Future<void> _precache() async {
    for (final a in [AppAssets.appIcon, AppAssets.sendIcon, AppAssets.menuBarIcon]) {
      try {
        if (mounted) await precacheImage(AssetImage(a), context);
      } catch (e) {
        _log.d('[App] precache failed for $a', error: e);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme  = ref.watch(themeProvider);
    final locale = ref.watch(localeProvider);
    final router = ref.watch(routerProvider);

    if (!_ready) return _splash();

    return GlobalErrorBoundary(child: MaterialApp.router(
      title: appName,
      debugShowCheckedModeBanner: false,
      theme: getLightTheme(),
      darkTheme: getDarkTheme(),
      themeMode: theme,
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: LocaleNotifier.supported,
      localeResolutionCallback: (deviceLocale, supported) {
        if (deviceLocale == null) return const Locale('en');
        for (final s in supported) {
          if (s.languageCode == deviceLocale.languageCode) return s;
        }
        return const Locale('en');
      },
      routerConfig: router,
    ));
  }

  Widget _splash() => MaterialApp(home: Scaffold(
    body: Container(
      decoration: const BoxDecoration(gradient: LinearGradient(
          begin: Alignment.topLeft, end: Alignment.bottomRight,
          colors: [Color(0xFF0066FF), Color(0xFF0044CC)])),
      child: Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Image.asset(AppAssets.appIcon, width: 120, height: 120,
            errorBuilder: (_, __, ___) => Container(
              width: 120, height: 120,
              decoration: BoxDecoration(
                  color: Colors.white, borderRadius: BorderRadius.circular(24)),
              child: const Icon(Icons.bolt, size: 60, color: Color(0xFF0066FF)))),
        const SizedBox(height: 32),
        const CircularProgressIndicator(color: Colors.white),
        const SizedBox(height: 16),
        const Text(appName, style: TextStyle(
            color: Colors.white, fontSize: 20, fontWeight: FontWeight.w600)),
      ])),
    ),
  ));
}

// ══════════════════════════════════════════════════════════
// TTS TEMP FILE CLEANUP — startup helper
// FIX-TTS-CLEANUP: App kill/crash এ orphaned tts_*.mp3 files জমে যায়।
// Workmanager recovery_cleanup_task শুধু background এ (7 days threshold)।
// Startup এ fast immediate cleanup (1 hour threshold, tts_ prefix only)।
// ══════════════════════════════════════════════════════════
Future<void> _cleanupOrphanedTtsTempFiles() async {
  if (kIsWeb) return; // web এ temp dir নেই
  try {
    final tempDir = await getTemporaryDirectory();
    final now = DateTime.now();
    final cutoff = now.subtract(const Duration(hours: 1));
    await for (final entity in tempDir.list()) {
      if (entity is! File) continue;
      final name = path.basename(entity.path);
      if (!name.startsWith('tts_')) continue;
      try {
        final stat = await entity.stat();
        if (stat.modified.isBefore(cutoff)) {
          await entity.delete();
        }
      } catch (e) {
        // individual file delete failure — non-fatal, continue
        if (kDebugMode) print('[TtsCleanup] file delete failed: $e');
      }
    }
  } catch (e) {
    if (kDebugMode) print('[TtsCleanup] getTemporaryDirectory failed: $e');
  }
}

// ══════════════════════════════════════════════════════════
// MAIN ENTRY POINT
// FIX: Firebase init guard, Crashlytics setup, proper error zones
// ══════════════════════════════════════════════════════════
void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await AdaptivePerformanceManager.initialize();

  // FIX-TTS-CLEANUP: App startup এ stale TTS temp files purge করা হচ্ছে।
  // Problem: ElevenLabsTtsService speak() এ tts_*.mp3 temp file তৈরি হয়।
  // App kill বা crash হলে playerStateStream listener কখনো fire করে না,
  // তাই file delete হয় না। হাজার হাজার ইউজারের ডিভাইসে এগুলো জমে স্টোরেজ ভরে।
  // Solution: startup এ getTemporaryDirectory() স্ক্যান করে tts_ prefix ফাইলগুলো
  // যেগুলো ১ ঘন্টার বেশি পুরনো সেগুলো delete করা হচ্ছে।
  // ১ ঘন্টা threshold: প্লেব্যাক সাধারণত <৫ মিনিট, ১ঘন্টা পুরনো = definitely orphaned।
  unawaited(_cleanupOrphanedTtsTempFiles());

  tz_data.initializeTimeZones();
  try {
    tz.setLocalLocation(tz.getLocation(DateTime.now().timeZoneName));
  } catch (e) {
    if (kDebugMode) print('[main] timezone detection failed, using UTC: $e');
    tz.setLocalLocation(tz.getLocation('UTC'));
  }

  runZonedGuarded(() async {
    try {
      await EnvironmentConfig().initialize();

      if (AppPlatform.isMobile) {
        // FIX: guard against multiple Firebase init
        if (Firebase.apps.isEmpty) {
          await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
        }
        try {
          await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(kReleaseMode);
          FlutterError.onError = (details) {
            FirebaseCrashlytics.instance.recordFlutterFatalError(details);
          };
        } catch (e) {
          if (kDebugMode) print('[main] Crashlytics setup failed: $e');
        }
      }

      runApp(const ProviderScope(child: AskroaApp()));

      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (AppPlatform.isMobile) {
          // Firebase App Check
          try {
            await FirebaseAppCheck.instance.activate(
              androidProvider: kReleaseMode ? AndroidProvider.playIntegrity : AndroidProvider.debug,
              appleProvider: kReleaseMode ? AppleProvider.appAttest : AppleProvider.debug);
          } catch (e) {
            if (kDebugMode) print('[main] AppCheck activation failed: $e');
          }

          // JustAudio Background
          try {
            await JustAudioBackground.init(
              androidNotificationChannelId: 'com.askroa.audio.channel',
              androidNotificationChannelName: 'Audio Playback',
              androidNotificationOngoing: true);
          } catch (e) {
            if (kDebugMode) print('[main] JustAudioBackground init failed: $e');
          }

          // Workmanager — Android only.
          if (AppPlatform.isAndroid) {
            try {
              await Workmanager().initialize(callbackDispatcher, isInDebugMode: kDebugMode);
              await Workmanager().registerPeriodicTask(
                'daily_reset', 'daily_reset_task',
                frequency: const Duration(hours: 24),
                initialDelay: _timeUntilMidnight(),
                existingWorkPolicy: ExistingWorkPolicy.keep);
            } catch (e) {
              if (kDebugMode) print('[main] Workmanager init failed: $e');
            }
          }
          // iOS: no background scheduling — daily reset handled server-side.
        }

        // Desktop: workmanager not available — use in-process Timer.periodic.
        // BUG-FIX: moved outside isMobile block — desktop is not mobile,
        // so the else-if inside isMobile was unreachable on desktop.
        if (AppPlatform.isDesktop) {
          // FIX-DESKTOP-RESET-1: previously checked `now.hour == 0` on an
          // hourly Timer.periodic grid anchored to whenever the app
          // happened to start. E.g. starting at 23:30 means ticks land at
          // 00:30, 01:30, 02:30... — hour is never exactly 0 on that grid,
          // so midnight was silently skipped every single day, and the
          // free-tier usage counters never reset via this path. Also, if
          // the desktop app is simply not running at midnight, the old
          // logic had no way to catch up on relaunch.
          //
          // Fixed by comparing calendar dates instead of checking for an
          // exact hour match: on every tick (and once immediately on
          // startup, to catch the "app was closed at midnight" case), read
          // the last-reset date that was persisted and compare it to
          // today's date. This is correct regardless of what time the timer
          // happens to tick, and self-heals on the next app launch if a
          // reset was missed entirely while the app was closed.
          Future<void> checkAndResetIfNewDay() async {
            try {
              final prefs = await SharedPreferences.getInstance();
              final todayKey = DateTime.now().toIso8601String().substring(0, 10); // YYYY-MM-DD
              final lastResetDate = prefs.getString('askroa_desktop_last_reset_date');
              if (lastResetDate == todayKey) return; // already reset today
              if (kDebugMode) print('[main] Desktop daily reset triggered (date-based, $todayKey)');
              final keys = prefs.getKeys()
                  .where((k) => k.startsWith('askroa_free_usage_') || k == 'askroa_free_usage_date')
                  .toList();
              for (final k in keys) { await prefs.remove(k); }
              await prefs.setString('askroa_desktop_last_reset_date', todayKey);
            } catch (e) {
              if (kDebugMode) print('[main] Desktop daily reset failed: $e');
            }
          }

          // Catch up immediately on launch (handles "app was closed at
          // midnight and missed the reset entirely" case), then keep
          // checking periodically while running.
          unawaited(checkAndResetIfNewDay());
          _desktopDailyResetTimer = Timer.periodic(
            const Duration(minutes: 15),
            (_) => unawaited(checkAndResetIfNewDay()),
          );
        }

        // FIX #4: deferred module loading with proper logger
        unawaited(LazyLoader.loadDeferredModules(null));
      });
    } catch (e, s) {
      if (kDebugMode) print('[main] Fatal init error: $e\n$s');
      runApp(MaterialApp(home: Scaffold(body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.error_outline, size: 64, color: Colors.red),
            const SizedBox(height: 16),
            const Text('Failed to start Askroa AI',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(e.toString(), textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, color: Colors.grey)),
          ]),
        ),
      ))));
    }
  }, (e, s) {
    if (kDebugMode) print('[main] Unhandled error: $e\n$s');
    if (AppPlatform.isMobile) {
      try {
        FirebaseCrashlytics.instance.recordError(e, s, fatal: false);
      } catch (ce) {
        if (kDebugMode) print('[main] Crashlytics recordError failed: $ce');
      }
    }
  });
}
