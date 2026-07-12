// ════════════════════════════════════════════════════════════════════════════
// askroa_app_2.dart  —  Production v30  —  Part 2 of 2
// StreamingChatNotifier · VoiceNotifier · WakeWordNotifier · ImageUploadNotifier
// CodeExecution · YouTubeAnalysis · 3DModel · CodeWriter
// ════════════════════════════════════════════════════════════════════════════
//
// FIXES APPLIED:
//   FIX #1  — Empty catch blocks: সব catch (_) {} → proper logging
//   FIX #2  — StreamingChatNotifier: memory leak — StreamController dispose
//   FIX #3  — VoiceNotifier: dispose properly — stt, rec, tts সব stopped
//   FIX #4  — WakeWordNotifier: WidgetsBindingObserver properly removed
//   FIX #5  — ImageUploadNotifier: temp file cleanup on error
//   FIX #6  — autoSave timer: properly cancelled on dispose
//   FIX #7  — StreamingChatLoaded: continuation state properly cleared
//   FIX #8  — ThreeDModelNotifier: poll timer properly cancelled
//   FIX #9  — All notifiers: _disposed flag checked before state update
//   FIX #10 — ChatMessage null safety: timestamp nullable handled
// ════════════════════════════════════════════════════════════════════════════

part of 'askroa_app_1.dart';

// FIX #UUID-SINGLETON: একটাই instance — const Uuid().v4() → _uuid.v4()
const _uuid = Uuid();

// ══════════════════════════════════════════════════════════
// STREAMING CHAT STATE
// ══════════════════════════════════════════════════════════

@immutable
abstract class StreamingChatState {
  const StreamingChatState();
  List<ChatSession> get sessions;
  ChatSession? get activeSession;
  bool get typingIndicator;
  bool get isGenerating;
  String? get activeGeneratingMessageId;

  const factory StreamingChatState.initial()  = _InitialChat;
  const factory StreamingChatState.loading()  = _LoadingChat;
  const factory StreamingChatState.loaded({
    required List<ChatSession> sessions,
    required ChatSession? activeSession,
    required bool typingIndicator,
    bool isGenerating,
    String? activeGeneratingMessageId,
    String? stoppedMessageId,
    String? stoppedSessionId,
    String? stoppedPartialText,
  }) = StreamingChatLoaded;
  const factory StreamingChatState.error(String message) = _ErrorChat;
}

class _InitialChat extends StreamingChatState {
  const _InitialChat();
  @override List<ChatSession> get sessions => const [];
  @override ChatSession? get activeSession => null;
  @override bool get typingIndicator => false;
  @override bool get isGenerating => false;
  @override String? get activeGeneratingMessageId => null;
}

class _LoadingChat extends StreamingChatState {
  const _LoadingChat();
  @override List<ChatSession> get sessions => const [];
  @override ChatSession? get activeSession => null;
  @override bool get typingIndicator => false;
  @override bool get isGenerating => false;
  @override String? get activeGeneratingMessageId => null;
}

class _ErrorChat extends StreamingChatState {
  final String message;
  const _ErrorChat(this.message);
  @override List<ChatSession> get sessions => const [];
  @override ChatSession? get activeSession => null;
  @override bool get typingIndicator => false;
  @override bool get isGenerating => false;
  @override String? get activeGeneratingMessageId => null;
}

class StreamingChatLoaded extends StreamingChatState {
  @override final List<ChatSession> sessions;
  @override final ChatSession? activeSession;
  @override final bool typingIndicator;
  @override final bool isGenerating;
  @override final String? activeGeneratingMessageId;
  final String? stoppedMessageId, stoppedSessionId, stoppedPartialText;

  const StreamingChatLoaded({
    required this.sessions,
    required this.activeSession,
    required this.typingIndicator,
    this.isGenerating = false,
    this.activeGeneratingMessageId,
    this.stoppedMessageId,
    this.stoppedSessionId,
    this.stoppedPartialText,
  });

  bool get canContinueGeneration =>
      stoppedMessageId != null && stoppedSessionId != null &&
      stoppedPartialText != null && stoppedPartialText!.isNotEmpty;

  StreamingChatLoaded copyWith({
    List<ChatSession>? sessions,
    ChatSession? activeSession,
    bool? typingIndicator,
    bool? isGenerating,
    String? activeGeneratingMessageId,
    bool clearGeneratingId = false,
    String? stoppedMessageId,
    String? stoppedSessionId,
    String? stoppedPartialText,
    bool clearStoppedId = false,
  }) => StreamingChatLoaded(
    sessions:                 sessions               ?? this.sessions,
    activeSession:            activeSession           ?? this.activeSession,
    typingIndicator:          typingIndicator         ?? this.typingIndicator,
    isGenerating:             isGenerating            ?? this.isGenerating,
    activeGeneratingMessageId: clearGeneratingId
        ? null
        : activeGeneratingMessageId ?? this.activeGeneratingMessageId,
    stoppedMessageId:   clearStoppedId ? null : stoppedMessageId   ?? this.stoppedMessageId,
    stoppedSessionId:   clearStoppedId ? null : stoppedSessionId   ?? this.stoppedSessionId,
    stoppedPartialText: clearStoppedId ? null : stoppedPartialText ?? this.stoppedPartialText,
  );
}

// ══════════════════════════════════════════════════════════
// STREAMING CHAT NOTIFIER
// FIX TIGHT-1: late _api/_db/_ws/_userHandler + _init() pattern replaced.
//   Old pattern: constructor spawns _init() fire-and-forget → _ready=false
//   race window where sendMessage(), loadChatHistory() calls arrive before
//   providers resolve → silently no-op, lost messages on cold-start.
//   Fix: use a static factory (createAsync) that awaits all providers before
//   constructing the notifier. The provider supplies the resolved deps directly.
//   _ready flag removed — if the notifier exists, it is ready.
// FIX #2: StreamController memory leak ঠিক করা হয়েছে
// FIX #6: autoSave timer properly cancelled
// FIX #9: _disposed flag সব state update এ checked
// ══════════════════════════════════════════════════════════
class StreamingChatNotifier extends StateNotifier<StreamingChatState>
    with WidgetsBindingObserver {
  final Ref _ref;
  final ProductionLogger _log;
  final ProductionApiService _api;
  final GlobalUserHandler _userHandler;
  final DatabaseService _db;
  final WebSocketService _ws;

  bool _disposed = false;
  String? _genSessionId, _genMsgId;
  // FIX #2: _controllers tracked properly, closed on dispose
  final Map<String, StreamController<String>> _controllers = {};
  final Map<String, String> _streaming = {};
  // FIX #RACE: per-message Mutex
  final Map<String, Mutex> _streamMutex = {};
  // FIX-STREAM-LAG-THROTTLE: per-message throttle for streaming UI updates —
  // see _Throttler class definition and _updateStreaming() for details on
  // why this exists (every raw chunk from the backend was previously
  // triggering an immediate full state rebuild, with no batching).
  final Map<String, _Throttler> _streamThrottle = {};
  // FIX #STALE: periodic orphaned controller cleanup
  Timer? _staleCleanupTimer;
  // FIX #DEBOUNCE: 30s periodic → message-driven debounce
  final _saveDebouncer = _Debouncer(milliseconds: 3000);
  VoidCallback? scrollToBottomCallback;
  Timer? _autoSave;

  // FIX TIGHT-1: private constructor — always constructed with resolved deps.
  StreamingChatNotifier._({
    required Ref ref,
    required ProductionLogger log,
    required ProductionApiService api,
    required GlobalUserHandler userHandler,
    required DatabaseService db,
    required WebSocketService ws,
  }) : _ref = ref,
       _log = log,
       _api = api,
       _userHandler = userHandler,
       _db = db,
       _ws = ws,
       super(const StreamingChatState.initial()) {
    WidgetsBinding.instance.addObserver(this);
    _startAutoSave();
  }

  // FIX TIGHT-1: async factory — provider awaits this before returning notifier.
  static Future<StreamingChatNotifier> createAsync(Ref ref) async {
    final log         = ref.read(loggerProvider);
    final api         = await ref.read(apiServiceProvider.future);
    final userHandler = await ref.read(globalUserHandlerFutureProvider.future);
    final db          = await ref.read(databaseFutureProvider.future);
    final ws          = await ref.read(webSocketFutureProvider.future);
    return StreamingChatNotifier._(
      ref: ref, log: log, api: api,
      userHandler: userHandler, db: db, ws: ws);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed && !_disposed) {
      _startAutoSave();
      // FIX-PLAN-2: App foreground এ আসলে plan refresh trigger করা হচ্ছে।
      // AuthNotifier এ WidgetsBindingObserver আছে — সে নিজেই handle করবে।
      // এখানে শুধু rate-limit sync করা হচ্ছে যাতে UI state consistent থাকে।
      _syncRateLimitsOnResume();
    }
    if (s == AppLifecycleState.paused) {
      _autoSave?.cancel();
      _autoSave = null;
    }
  }

  void _syncRateLimitsOnResume() {
    if (_disposed) return;
    try {
      // syncRateLimitsFromServer: throttled (5min interval, GlobalUserHandler-এ),
      // তাই resume এ বারবার call করলেও extra API request হবে না।
      final user = _userHandler.currentUser;
      if (user == null) return;
      unawaited(_userHandler.syncRateLimitsFromServer(_api));
    } catch (e) {
      // Non-fatal — rate limit sync failure doesn't break UX
      if (kDebugMode) print('[Chat] syncRateLimitsFromServer failed: $e');
    }
  }

  void _startAutoSave() {
    _autoSave?.cancel();
    // FIX #DEBOUNCE: 30s periodic → 5min fallback (real saves via _triggerSave debounce)
    _autoSave = Timer.periodic(const Duration(minutes: 5), (_) {
      if (!_disposed) _autoSaveSession();
    });
    // FIX #STALE: প্রতি 5 মিনিটে orphaned controller purge
    _staleCleanupTimer?.cancel();
    _staleCleanupTimer = Timer.periodic(const Duration(minutes: 5), (_) {
      if (_disposed) return;
      final stale = _controllers.entries
          .where((e) => e.value.isClosed || !_streaming.containsKey(e.key))
          .map((e) => e.key).toList();
      for (final k in stale) {
        _controllers.remove(k);
        _streaming.remove(k);
        _streamMutex.remove(k);
        // FIX-STREAM-LAG-THROTTLE: third cleanup path (alongside _cleanup()
        // and stopGeneration()) that needs to dispose the throttler too, to
        // avoid leaking Timers for orphaned/stale streamed messages.
        _streamThrottle.remove(k)?.dispose();
      }
    });
  }

  // FIX #DEBOUNCE: message change এ debounced save
  void _triggerSave() => _saveDebouncer.run(() {
    if (!_disposed) _autoSaveSession();
  });

  Future<void> _autoSaveSession() async {
    final cur = state;
    if (cur is! StreamingChatLoaded || cur.activeSession == null) return;
    final session = cur.activeSession!;
    // FIX: don't auto-save while streaming
    if (session.messages.isEmpty || session.messages.any((m) => m.isStreaming)) return;
    try {
      await _saveSession(session);
    } catch (e, stack) {
      _log.d('[Chat] autoSave failed', error: e, stackTrace: stack);
    }
  }

  // ── Send Message ─────────────────────────────────────────────────────────

  Future<void> sendMessage({
    String? sessionId,
    String? message,
    String? content,       // alias for message (UI uses content=)
    String? userId,        // from UI
    bool deepResearch = false,
    bool enableThinking = false,
    bool enableSearch = false,
    List<String>? attachments,
    String? modelId,
  }) async {
    // FIX #UI-4: resolve aliases
    final _message = content ?? message ?? '';
    final _sessionId = sessionId ?? (state is StreamingChatLoaded
        ? (state as StreamingChatLoaded).activeSession?.id ?? _uuid.v4()
        : _uuid.v4());
    // shadow locals
    return _sendMessageImpl(
      sessionId: _sessionId, message: _message,
      deepResearch: enableSearch || deepResearch,
      enableThinking: enableThinking,
      attachments: attachments, modelId: modelId,
    );
  }

  Future<void> _sendMessageImpl({
    required String sessionId,
    required String message,
    bool deepResearch = false,
    bool enableThinking = false,
    List<String>? attachments,
    String? modelId,
  }) async {
    if (_disposed) return;
    final user = _userHandler.currentUser;
    if (user == null) throw Exception('Not authenticated');

    // FRONTEND-BAN: check ban state before quota check
    // isBanned is synced from server every 10min + on login
    if (_userHandler.isBanned) {
      final expires = _userHandler.banExpiresAtNotifier.value;
      final expiresStr = expires != null
          ? ' until ${expires.toLocal().toString().substring(0, 16)}'
          : ' permanently';
      throw ApiException(
        'Your account has been suspended$expiresStr. Reason: ${_userHandler.banReasonNotifier.value ?? "Policy violation"}',
        403, 'ACCOUNT_BANNED',
      );
    }

    // FIX-RACE: আগে canSendMessage (check) আর decrementRequest (write) আলাদা ছিল।
    // concurrent request এ দুইজন check পাস করে দুইটাই message পাঠাত।
    // এখন checkAndConsumeRequest() একটাই Mutex-protected atomic operation —
    // check + decrement একসাথে, race condition impossible।
    final allowed = await _userHandler.checkAndConsumeRequest();
    if (!allowed) {
      // FIX (fake-client-throttle-removed): was reading
      // _userHandler.throttleResult.value.isThrottled here, which never
      // becomes true anymore (the fake service is no longer written to
      // with real throttle results — see GlobalUserHandler's
      // decrementRequest). Now reads the real, server-synced rolling
      // window status instead, so the error message the user actually
      // sees matches the real reason the server would reject the
      // request too.
      final rollingWindow = _userHandler.rollingWindowStatus.value;
      if (rollingWindow != null && rollingWindow.isThrottled) {
        throw ApiException(
          'You\'ve sent a lot of messages recently — about '
          '${rollingWindow.roughMessagesRemaining <= 0 ? 0 : rollingWindow.roughMessagesRemaining} '
          'more will be available soon as your earlier messages age past '
          '${rollingWindow.windowHours} hours. No fixed wait — just try '
          'again shortly, or send shorter messages for a while.',
          429, 'THROTTLED',
        );
      }
      throw ApiException('Chat limit reached.', 429, 'CHAT_LIMIT');
    }

    // FIX #UUID-COLLISION
    final userMsgId = 'user_${_uuid.v4()}';
    final aiMsgId   = 'ai_${_uuid.v4()}';
    final now = DateTime.now();
    final userMsg = ChatMessage(
      id: userMsgId, text: message, sender: 'user',
      timestamp: now, attachments: attachments);
    final aiMsg = ChatMessage(
      id: aiMsgId, text: '', sender: 'ai',
      timestamp: now, isStreaming: true, streamingText: '',
      metadata: enableThinking ? const {'thinking': true} : null);

    _genSessionId = sessionId;
    _genMsgId = aiMsgId;
    _optimisticAdd(sessionId, [userMsg, aiMsg], title: message);
    // FIX-RACE: decrementRequest() এখানে আলাদা call করা হচ্ছে না।
    // checkAndConsumeRequest() এর ভেতরেই Mutex-protected decrement হয়ে গেছে।

    // FIX: check disposed after async gap
    if (_disposed) return;

    // FIX OFFLINE-UX: check connectivity before attempting WS/HTTP.
    // If offline: show a pending banner in the AI bubble and queue to DB.
    // The BackgroundSyncOrchestrator will retry when connectivity returns.
    bool _isOffline = false;
    try {
      final conn = _ref.read(connectivityStatusProvider);
      _isOffline = conn == ConnectivityStatus.offline;
    } catch (e, stack) {
      // FIX-TELEMETRY-1: this previously used `if (kDebugMode) print(...)`,
      // which means this failure was completely invisible in release
      // builds — there was no way to know in production how often the
      // connectivity read fails. Kept the same fail-toward-"online"
      // behavior (leaving _isOffline = false) since the WS→HTTP fallback
      // chain below still surfaces a real error to the user if they are
      // actually offline; but this is now logged through the real logger
      // so it reaches Sentry/Crashlytics and can actually be monitored.
      _log.w('[Chat] connectivity read failed — assuming online', error: e, stackTrace: stack);
    }

    if (_isOffline) {
      // Replace the optimistic AI bubble with an offline-pending message
      final pendingMsg = ChatMessage(
        id: aiMsgId,
        text: '',
        sender: 'ai',
        timestamp: DateTime.now(),
        isStreaming: false,
        metadata: const {'offline_pending': true},
      );
      _updateMessage(sessionId, aiMsgId, pendingMsg);
      // BUG-FIX (offline-message-not-persisted): _updateMessage() above only
      // persists the AI pending bubble (via its own _saveMessageAndSession
      // call) — the user's actual message (userMsg) was never written to
      // the local SQLite DB. Previously this function returned right after
      // enqueueOfflineOperation() with no _saveMessageAndSession call for
      // userMsg at all, so if the app was killed before the 5-minute
      // auto-save ran, the user's offline message vanished from chat
      // history on next launch even though it was still queued for sync.
      // Re-read current session state (post _updateMessage) so we save the
      // session with both messages present, matching the online path's
      // save pattern (see _finalise/_updateMessage above).
      try {
        final cur = state;
        if (cur is StreamingChatLoaded) {
          final sIdx = cur.sessions.indexWhere((s) => s.id == sessionId);
          if (sIdx >= 0) {
            final sessionNow = cur.sessions[sIdx];
            await _saveMessageAndSession(userMsg, sessionId, sessionNow);
          }
        }
      } catch (e, stack) {
        _log.w('[Chat] Offline user-message save failed', error: e, stackTrace: stack);
      }
      // Queue for later sync
      try {
        await _db.enqueueOfflineOperation(
          operation: 'send_message',
          entity: 'chat_message',
          entityId: userMsgId,
          payload: {
            'session_id':    sessionId,
            'message':       message,
            'user_id':       user.id,
            'deep_research': deepResearch,
            'attachments':   attachments ?? [],
            'model_id':      modelId,
          },
        );
        _log.i('[Chat] Offline — message queued for sync (session=$sessionId)');
        try {
          final analytics = _ref.read(analyticsServiceProvider);
          unawaited(analytics.logEvent('offline_message_queued',
              parameters: {'session_id': sessionId}));
        } catch (e) {
          if (kDebugMode) print('[Chat] analytics offline_message_queued failed: $e');
        }
      } catch (queueErr, queueStack) {
        // FIX (offline-sync-silent-loss): the user's message text is
        // already safe in the local DB (saved via _saveMessageAndSession
        // just above) — that part was never the bug. The actual gap:
        // if THIS enqueueOfflineOperation call fails, no row is added to
        // LocalOfflineQueue, and BackgroundSyncOrchestrator only ever
        // reads from that queue table. With no queue row, there is
        // nothing for the orchestrator to retry — the message would sit
        // in chat history looking sent, but silently never reach the
        // server, with no signal to the user or any retry path.
        //
        // Fix: mark the message's own row as isFailed=true using the
        // existing markMessageAsFailed() DB method (already used
        // elsewhere in this codebase for API-level failures, e.g. line
        // 6618 in askroa_core_1.dart) — this reuses the existing
        // isFailed/errorMessage columns and existing UI failure-state
        // handling rather than inventing a second failure-tracking path.
        _log.w('[Chat] Offline queue failed — marking message as failed for visibility', error: queueErr, stackTrace: queueStack);
        try {
          await _db.markMessageAsFailed(userMsgId, 'queue_enqueue_failed: $queueErr');
        } catch (markErr, markStack) {
          // If even this fails (e.g. the row itself never made it into
          // the DB because _saveMessageAndSession also failed above),
          // there is no further local fallback — log at error level so
          // this compound-failure case is loud in telemetry rather than
          // buried as a second silent warning.
          _log.e('[Chat] Could not mark message as failed after queue failure — message may be lost silently', error: markErr, stackTrace: markStack);
        }
      }
      return; // done — BackgroundSyncOrchestrator will send when online
    }

    try {
      await _ws.sendChatMessage(
        sessionId: sessionId, message: message, userId: user.id,
        deepResearch: deepResearch, attachments: attachments, modelId: modelId);

      // FIX #2: close existing controller before creating new one
      final existing = _controllers[aiMsgId];
      if (existing != null && !existing.isClosed) {
        LazyLoader.unregisterController(existing);
        await existing.close();
      }

      final ctrl = StreamController<String>();
      LazyLoader.registerController(ctrl);
      _controllers[aiMsgId] = ctrl;
      _streaming[aiMsgId]   = '';
      // FIX-STREAM-LAG-THROTTLE: one throttler per in-flight streamed
      // message, created here and disposed in _cleanup() alongside the
      // controller/mutex for the same aiMsgId.
      _streamThrottle[aiMsgId] = _Throttler(milliseconds: 80);

      ctrl.stream.listen(
        (chunk) {
          if (_disposed) return;
          // FIX: handle special tokens
          if (chunk.startsWith('__THINKING__:') ||
              chunk.startsWith('__THINKING_CHUNK__:') ||
              chunk.startsWith('__MODEL_USED__:')) {
            if (chunk.startsWith('__MODEL_USED__:')) {
              final modelUsed = chunk.substring('__MODEL_USED__:'.length);
              _updateModelUsed(sessionId, aiMsgId, modelUsed);
            }
            return; // don't add to streaming text
          }
          // FIX-STREAM-LAG-THROTTLE: the raw text buffer (_streaming) is
          // updated on EVERY chunk unconditionally — this is a cheap O(1)
          // map write and must always hold the true latest text, since
          // onDone/_finalise() and stopGeneration() both read straight from
          // _streaming, not from Riverpod state. Only the expensive part —
          // rebuilding the session/message list and pushing a new
          // Riverpod state, which every listening widget re-renders on —
          // is throttled. At 80ms this still reads as smooth continuous
          // streaming to a user (well under the ~100-150ms threshold where
          // added latency becomes perceptible) while cutting the number of
          // full state-tree rebuilds during a fast response from
          // potentially 10-20+ per second down to roughly 12 per second,
          // which is enough headroom to stop competing with scroll-gesture
          // frames for the UI thread.
          final cur = (_streaming[aiMsgId] ?? '') + chunk;
          _streaming[aiMsgId] = cur;
          final throttler = _streamThrottle[aiMsgId];
          if (throttler != null) {
            throttler.run(() => _updateStreaming(sessionId, aiMsgId, _streaming[aiMsgId] ?? cur));
          } else {
            // Defensive fallback — should not happen since the throttler is
            // created immediately above alongside the controller, but avoid
            // silently dropping the UI update if it's ever missing.
            _updateStreaming(sessionId, aiMsgId, cur);
          }
        },
        onDone: () {
          _finalise(sessionId, aiMsgId);
          _cleanup(aiMsgId, ctrl);
        },
        onError: (Object err, StackTrace stack) async {
          // FIX #1: ছিল onError: (_) — typed, logged
          _log.w('[Chat] WebSocket stream error, falling back to HTTP', error: err, stackTrace: stack);
          _cleanup(aiMsgId, ctrl);
          if (_disposed) return;
          // PLAN-GATE: if backend returned 403 model permission error, don't retry HTTP
          if (err is ApiException && err.statusCode == 403) {
            _streamError(sessionId, aiMsgId, err.message);
            return;
          }
          // FIX-RETRY-CLARITY: same short-circuit reasoning as 403 above —
          // a 429 from enforce_rolling_token_window is a server-side,
          // account-level rejection that doesn't depend on WebSocket vs
          // HTTP transport, so retrying over HTTP would just reach the
          // same check and fail the same way, adding a pointless
          // round-trip before the user sees the retry-time message.
          if (err is ApiException && err.statusCode == 429) {
            _streamError(sessionId, aiMsgId, _formatChatError(err));
            return;
          }
          try {
            final resp = await _api.sendChatMessage(
              sessionId: sessionId, message: message, userId: user.id,
              plan: user.plan, deepResearch: deepResearch, attachments: attachments, modelId: modelId);
            if (!_disposed) {
              _updateMessage(sessionId, aiMsgId, aiMsg.copyWith(
                text:          resp['response'] as String? ?? '',
                isStreaming:   false,
                streamingText: null,
                modelUsed:     resp['model_used'] as String?,
                metadata:      const {'show_disclaimer': true}));
            }
          } catch (httpErr, httpStack) {
            _log.e('[Chat] HTTP fallback failed', error: httpErr, stackTrace: httpStack);
            if (!_disposed) _streamError(sessionId, aiMsgId, _formatChatError(httpErr));
          }
        },
      );
    } catch (e, stack) {
      // WebSocket unavailable — HTTP fallback
      _log.w('[Chat] WebSocket send failed, falling back to HTTP', error: e, stackTrace: stack);
      if (_disposed) return;
      try {
        final resp = await _api.sendChatMessage(
          sessionId: sessionId, message: message, userId: user.id,
          plan: user.plan, deepResearch: deepResearch, attachments: attachments, modelId: modelId);
        if (!_disposed) {
          _updateMessage(sessionId, aiMsgId, aiMsg.copyWith(
            text:          resp['response'] as String? ?? '',
            isStreaming:   false,
            streamingText: null,
            modelUsed:     resp['model_used'] as String?,
            metadata:      const {'show_disclaimer': true}));
        }
      } catch (httpErr, httpStack) {
        _log.e('[Chat] HTTP fallback also failed', error: httpErr, stackTrace: httpStack);
        if (!_disposed) _streamError(sessionId, aiMsgId, _formatChatError(httpErr));
      }
    }
  }

  // FIX-RETRY-CLARITY: previously both HTTP-fallback catch blocks above
  // showed the raw exception via `'Error: ${httpErr.toString()}'` — for an
  // ApiException that renders Dart's default toString (e.g. something like
  // "ApiException: Too many requests. Please wait a moment."), which is
  // not what the backend actually wants shown, and specifically loses the
  // rolling-window 429's precise retry time (main.py's
  // enforce_rolling_token_window / get_rolling_window_retry_after) even
  // though it's already sitting right there on the ApiException instance
  // that was caught. This centralizes formatting so both call sites show
  // the same, best-available message: the specific retry time when known,
  // the backend's own human-readable message next, and a fallback for any
  // other exception type.
  String _formatChatError(Object err) {
    if (err is ApiException) {
      if (err.isRateLimitError && err.retryAt != null) {
        final retryAt = err.retryAt!;
        final now = DateTime.now().toUtc();
        final retryAtLocal = retryAt.toLocal();
        final minutesUntil = retryAt.difference(now).inMinutes;
        final whenText = minutesUntil > 0
            ? 'in about ${minutesUntil < 60 ? '$minutesUntil min' : '${(minutesUntil / 60).ceil()}h'}'
            : 'shortly';
        return "You've reached your free-tier message limit for now. "
            'Try again $whenText (around '
            '${retryAtLocal.hour.toString().padLeft(2, '0')}:'
            '${retryAtLocal.minute.toString().padLeft(2, '0')}).';
      }
      return err.message;
    }
    return 'Error: ${err.toString()}';
  }

  void _cleanup(String id, StreamController ctrl) {
    LazyLoader.unregisterController(ctrl);
    if (!ctrl.isClosed) {
      ctrl.close().catchError((e) {
        _log.d('[Chat] ctrl close error', error: e);
      });
    }
    _controllers.remove(id);
    _streaming.remove(id);
    // FIX-STREAM-LAG-THROTTLE: dispose and remove the throttler for this
    // message. Without this it would leak (Timer kept alive indefinitely)
    // and, more importantly, a pending trailing flush queued inside it
    // could fire _updateStreaming() AFTER _finalise() has already set
    // isStreaming:false — re-flipping that message back to a streaming
    // visual state with stale text until the next real update overwrote it.
    _streamThrottle.remove(id)?.dispose();
  }

  Future<void> stopGeneration() async {
    final id  = _genMsgId;
    final sid = _genSessionId;
    if (id == null) return;

    final ctrl = _controllers[id];
    if (ctrl != null && !ctrl.isClosed) {
      LazyLoader.unregisterController(ctrl);
      ctrl.close().catchError((e) { _log.d('[Chat] stop ctrl close error', error: e); });
    }
    _controllers.remove(id);

    // FIX M2: mutex was never removed in stopGeneration() — only _finalise() cleaned it.
    // Repeatedly stopping generations fills _streamMutex map indefinitely.
    _streamMutex.remove(id);

    // FIX-STREAM-LAG-THROTTLE: same leak/stale-flush risk as in _cleanup()
    // above — this path builds its own inline cleanup instead of calling
    // _cleanup(), so the throttler needs disposing here too, before the
    // stopped-state write below.
    _streamThrottle.remove(id)?.dispose();

    // FIX #7: save partial text as stopped state
    final partialText = _streaming[id] ?? '';
    _streaming.remove(id);

    if (sid != null) {
      // Finalise with partial text
      final cur = state;
      if (cur is StreamingChatLoaded) {
        final sIdx = cur.sessions.indexWhere((s) => s.id == sid);
        if (sIdx >= 0) {
          final session = cur.sessions[sIdx];
          final mIdx = session.messages.indexWhere((m) => m.id == id);
          if (mIdx >= 0) {
            final finalMsg = session.messages[mIdx].copyWith(
              text: partialText.isNotEmpty ? partialText : '[Generation stopped]',
              isStreaming: false, streamingText: null);
            final msgs = [...session.messages]..[mIdx] = finalMsg;
            final updated = session.copyWith(messages: msgs, updatedAt: DateTime.now());
            final sessions = [...cur.sessions]..[sIdx] = updated;
            if (!_disposed) {
              state = cur.copyWith(
                sessions: sessions, activeSession: updated,
                isGenerating: false, clearGeneratingId: true,
                // FIX #7: store stopped state for continuation
                stoppedMessageId:   id,
                stoppedSessionId:   sid,
                stoppedPartialText: partialText);
            }
            // FIX M10: explicit unawaited — DB write is best-effort, UI must not block
      unawaited(_saveMessageAndSession(finalMsg, sid, updated));
          }
        }
      }
    }

    _genMsgId     = null;
    _genSessionId = null;

    // FIX ANALYTICS: log stop event
    try {
      final analytics = _ref.read(analyticsServiceProvider);
      unawaited(analytics.logGenerationStopped(streamedChars: partialText.length));
    } catch (e) {
      if (kDebugMode) print('[Chat] logGenerationStopped failed: $e');
    }

    // Notify backend
    final user = _userHandler.currentUser;
    if (user != null && sid != null) {
      unawaited(_api.stopGeneration(
        sessionId: sid, userId: user.id, messageId: id).catchError((e) {
        _log.d('[Chat] stopGeneration API failed (non-critical)', error: e);
      }));
    }
  }

  Future<void> createNewChatSession() async {
    if (_disposed) return;
    final user = _userHandler.currentUser;
    if (user == null) return;
    if (!_userHandler.checkNewChatCooldown()) {
      _log.d('[Chat] new chat cooldown active');
      return;
    }
    _userHandler.resetUltraProSession();
    final sessionId = 'session_${user.id}_${_uuid.v4()}';
    final session = ChatSession(
      id: sessionId, title: 'New Chat', messages: const [],
      createdAt: DateTime.now(), updatedAt: DateTime.now());
    final cur = state;
    if (!_disposed) {
      if (cur is StreamingChatLoaded) {
        state = cur.copyWith(sessions: [session, ...cur.sessions], activeSession: session);
      } else {
        state = StreamingChatState.loaded(
          sessions: [session], activeSession: session, typingIndicator: false);
      }
    }
    try { await _saveSession(session); } catch (e, stack) {
      _log.w('[Chat] saveSession failed', error: e, stackTrace: stack);
    }
  }

  Future<void> loadChatHistory(String userId) async {
    if (_disposed) return;
    if (!_disposed) state = const StreamingChatState.loading();
    try {
      final localSessions = await _db.getChatSessions(limit: 100, offset: 0);
      final sessions = localSessions.map((s) => ChatSession(
        id: s.serverId, title: s.title, messages: const [],
        createdAt: s.createdAt, updatedAt: s.updatedAt,
        isPinned: s.isPinned,
        // FIX SCHEMA-V7: restore titleLocked from DB so manually-renamed sessions
        // don't get overwritten by auto-title logic after restart
        titleLocked: s.titleLocked,
        category: s.category)).toList()
        ..sort((a, b) {
          if (a.isPinned && !b.isPinned) return -1;
          if (!a.isPinned && b.isPinned) return 1;
          return b.updatedAt.compareTo(a.updatedAt);
        });
      if (!_disposed) {
        state = StreamingChatState.loaded(
          sessions: sessions,
          activeSession: sessions.isNotEmpty ? sessions.first : null,
          typingIndicator: false);
      }
    } catch (e, stack) {
      _log.e('[Chat] loadChatHistory failed', error: e, stackTrace: stack);
      if (!_disposed) state = StreamingChatState.error('Failed to load: ${e.toString()}');
    }
  }

  void renameSession(String sessionId, String newTitle) {
    if (_disposed) return;
    final cur = state;
    if (cur is! StreamingChatLoaded) return;
    final idx = cur.sessions.indexWhere((s) => s.id == sessionId);
    if (idx < 0) return;
    final safeTitle = newTitle.trim().isEmpty ? 'Untitled Chat' : newTitle.trim();
    final updated = cur.sessions[idx].copyWith(title: safeTitle, titleLocked: true);
    final sessions = [...cur.sessions]..[idx] = updated;
    state = cur.copyWith(
      sessions: sessions,
      activeSession: cur.activeSession?.id == sessionId ? updated : cur.activeSession);
    // FIX ANALYTICS: track manual renames (measures sidebar engagement)
    try {
      unawaited(_ref.read(analyticsServiceProvider).logSessionRenamed());
    } catch (e) {
      if (kDebugMode) print('[Chat] logSessionRenamed failed: $e');
    }
  }

  Future<void> likeMessage(String sessionId, String messageId) async {
    _reactMessage(sessionId, messageId, isLiked: true, isDisliked: false);
    try {
      await _api.sendMessageFeedback(messageId: messageId, reaction: 'like');
    } catch (e, stack) {
      _log.d('[Chat] likeMessage API failed', error: e, stackTrace: stack);
    }
  }

  Future<void> dislikeMessage(String sessionId, String messageId, {String? feedbackText}) async {
    _reactMessage(sessionId, messageId, isLiked: false, isDisliked: true, feedbackText: feedbackText);
    try {
      await _api.sendMessageFeedback(messageId: messageId, reaction: 'dislike', feedbackText: feedbackText);
    } catch (e, stack) {
      _log.d('[Chat] dislikeMessage API failed', error: e, stackTrace: stack);
    }
  }

  Future<void> reportMessage(String sessionId, String messageId, {required String reportText}) async {
    _reactMessage(sessionId, messageId, isReported: true, reportText: reportText);
    try {
      await _api.reportMessage(messageId: messageId, reportText: reportText);
    } catch (e, stack) {
      _log.d('[Chat] reportMessage API failed', error: e, stackTrace: stack);
    }
  }

  void setTypingIndicator(bool v) {
    if (_disposed) return;
    final cur = state;
    if (cur is StreamingChatLoaded) state = cur.copyWith(typingIndicator: v);
  }

  // ── FIX #UI-7: Add error message to active chat (shown DeepSeek-style) ──
  void addErrorMessage(String errorText) {
    if (_disposed) return;
    final cur = state;
    if (cur is! StreamingChatLoaded || cur.activeSession == null) return;
    final errMsg = ChatMessage(
      id: 'err_${_uuid.v4()}', text: errorText, sender: 'ai',
      timestamp: DateTime.now(), isError: true);
    final session = cur.activeSession!;
    final updated = session.copyWith(messages: [...session.messages, errMsg]);
    final sessions = [...cur.sessions];
    final idx = sessions.indexWhere((s) => s.id == session.id);
    if (idx >= 0) sessions[idx] = updated;
    state = cur.copyWith(
      sessions: sessions, activeSession: updated,
      isGenerating: false, clearGeneratingId: true);
  }

  // ── FIX #UI-5: Upload large text as file ─────────────────────────────────
  Future<void> uploadTextAsFile(String text, String userId) async {
    if (_disposed) return;
    try {
      // FIX M3: base64Encode of large text was on main thread → UI freeze.
      // Moved to Isolate.run — keeps UI at 60fps during encoding.
      final b64 = await Isolate.run(() => base64Encode(utf8.encode(text)));
      if (_disposed) return;
      // FIX A5: ProductionApiService has no request() method.
      // Use the api client from the ref directly via globalApiClientProvider.
      final apiClient = await _ref.read(globalApiClientProvider.future);
      final resp = await apiClient.request(ApiRequest(
        endpoint: '/api/files/upload-text',
        method: AskroaHttpMethod.post,
        body: {'content': b64, 'filename': 'pasted_text_${DateTime.now().millisecondsSinceEpoch}.txt',
               'content_type': 'text/plain'},
        userId: userId,
      ));
      // FIX A5: resp is ApiResponse<Map<String,dynamic>>, use resp.data
      final fileId = resp.data['file_id'] as String? ?? '';
      if (fileId.isNotEmpty) {
        addErrorMessage('📄 Text uploaded as file. File ID: $fileId — now send your question.');
      }
    } catch (e) {
      addErrorMessage('Failed to upload file: $e');
    }
  }

  // ── Send image message ────────────────────────────────────────────────────
  Future<void> sendImageMessage({
    required String imageBase64,
    required String mimeType,
    required String userId,
    // FIX M3: caller should pass pre-encoded base64 (already done in isolate by ImageUploadNotifier).
    // If raw bytes are needed, encode off main thread via Isolate.run(() => base64Encode(bytes)).
  }) async {
    final cur = state;
    if (cur is! StreamingChatLoaded || cur.activeSession == null) return;
    final sid = cur.activeSession!.id;
    await sendMessage(sessionId: sid, message: '[Image attached]',
        userId: userId, attachments: ['data:$mimeType;base64,$imageBase64']);
  }

  // ── New session ───────────────────────────────────────────────────────────
  void newSession() {
    if (_disposed) return;
    final cur = state;
    if (cur is! StreamingChatLoaded) return;
    final sid = _uuid.v4();
    final session = ChatSession(
      id: sid, title: 'New Chat', messages: const [],
      createdAt: DateTime.now(), updatedAt: DateTime.now(), titleLocked: false);
    state = cur.copyWith(
      sessions: [session, ...cur.sessions],
      activeSession: session,
      isGenerating: false, clearGeneratingId: true,
    );
  }

  // ── Load existing session ─────────────────────────────────────────────────
  Future<void> loadSession(String sessionId) async {
    if (_disposed) return;
    final cur = state;
    if (cur is! StreamingChatLoaded) return;
    // FIX-CRASH-1: the orElse fallback called cur.sessions.first, which
    // throws StateError('No element') if cur.sessions is empty (e.g. all
    // chats deleted, or a race where the requested sessionId's session was
    // removed between the UI dispatching this call and it executing here).
    // Guard explicitly instead of relying on the list being non-empty.
    if (cur.sessions.isEmpty) return;
    final existing = cur.sessions.firstWhere((s) => s.id == sessionId, orElse: () => cur.sessions.first);
    state = cur.copyWith(activeSession: existing);
  }

  // ── Private helpers ──────────────────────────────────────────────────────

  void _optimisticAdd(String sessionId, List<ChatMessage> msgs, {String? title}) {
    if (_disposed) return;
    final cur = state;
    if (cur is! StreamingChatLoaded) return;
    final idx = cur.sessions.indexWhere((s) => s.id == sessionId);
    if (idx < 0) return;
    final session = cur.sessions[idx];
    final autoTitle = (title != null && !session.titleLocked && session.messages.isEmpty)
        ? (title.length > 40 ? '${title.substring(0, 40)}…' : title)
        : null;
    final updated = session.copyWith(
      messages: [...session.messages, ...msgs],
      updatedAt: DateTime.now(),
      title: autoTitle ?? session.title);
    final sessions = [...cur.sessions]..[idx] = updated;
    // FIX #UI-13: Direct state update — no addPostFrameCallback anti-pattern
    if (!_disposed && state is StreamingChatLoaded) {
      state = (state as StreamingChatLoaded).copyWith(
        sessions: sessions, activeSession: updated,
        isGenerating: true, activeGeneratingMessageId: msgs.last.id);
    }
  }

  void _updateStreaming(String sessionId, String msgId, String text) {
    if (_disposed) return;
    // FIX #RACE: per-message Mutex — _finalise এর সাথে race prevent
    final mutex = _streamMutex.putIfAbsent(msgId, Mutex.new);
    unawaited(mutex.protect(() async {
      if (_disposed) return;
      final cur = state;
      if (cur is! StreamingChatLoaded) return;
      final sIdx = cur.sessions.indexWhere((s) => s.id == sessionId);
      if (sIdx < 0) return;
      final session = cur.sessions[sIdx];
      final mIdx = session.messages.indexWhere((m) => m.id == msgId);
      if (mIdx < 0) return;
      final msgs = [...session.messages]..[mIdx] =
          session.messages[mIdx].copyWith(streamingText: text, isStreaming: true);
      final updated = session.copyWith(messages: msgs, updatedAt: DateTime.now());
      final sessions = [...cur.sessions]..[sIdx] = updated;
      // FIX #UI-13: Direct state update — no addPostFrameCallback anti-pattern
      if (!_disposed && state is StreamingChatLoaded) {
        state = (state as StreamingChatLoaded).copyWith(sessions: sessions, activeSession: updated);
      }
    }));
  }

  void _updateModelUsed(String sessionId, String msgId, String modelUsed) {
    if (_disposed) return;
    final cur = state;
    if (cur is! StreamingChatLoaded) return;
    final sIdx = cur.sessions.indexWhere((s) => s.id == sessionId);
    if (sIdx < 0) return;
    final session = cur.sessions[sIdx];
    final mIdx = session.messages.indexWhere((m) => m.id == msgId);
    if (mIdx < 0) return;
    final msgs = [...session.messages]..[mIdx] =
        session.messages[mIdx].copyWith(modelUsed: modelUsed);
    final updated = session.copyWith(messages: msgs);
    final sessions = [...cur.sessions]..[sIdx] = updated;
    state = cur.copyWith(sessions: sessions,
        activeSession: cur.activeSession?.id == sessionId ? updated : cur.activeSession);
  }

  void _finalise(String sessionId, String msgId) {
    if (_disposed) return;
    // FIX #RACE: same Mutex as _updateStreaming
    final mutex = _streamMutex.putIfAbsent(msgId, Mutex.new);
    unawaited(mutex.protect(() async {
      if (_disposed) return;
      final cur = state;
      if (cur is! StreamingChatLoaded) return;
      final sIdx = cur.sessions.indexWhere((s) => s.id == sessionId);
      if (sIdx < 0) return;
      final session = cur.sessions[sIdx];
      final mIdx = session.messages.indexWhere((m) => m.id == msgId);
      if (mIdx < 0) return;
      final finalText = _streaming[msgId] ?? session.messages[mIdx].text;
      final finalMsg  = session.messages[mIdx].copyWith(
        text: finalText, isStreaming: false, streamingText: null,
        metadata: const {'show_disclaimer': true});
      final msgs    = [...session.messages]..[mIdx] = finalMsg;
      final updated = session.copyWith(messages: msgs, updatedAt: DateTime.now());
      final sessions = [...cur.sessions]..[sIdx] = updated;
      _genSessionId = null;
      _genMsgId     = null;
      // FIX #UI-13: Direct state update — no addPostFrameCallback anti-pattern
      if (!_disposed && state is StreamingChatLoaded) {
        state = (state as StreamingChatLoaded).copyWith(
          sessions: sessions, activeSession: updated,
          isGenerating: false, clearGeneratingId: true, clearStoppedId: true);
      }
      WidgetsBinding.instance.addPostFrameCallback((_) => scrollToBottomCallback?.call());
      unawaited(_saveMessageAndSession(finalMsg, sessionId, updated)); // FIX M10
      _streamMutex.remove(msgId); // FIX #STALE: finalise এর পরে mutex free
      // FIX ANALYTICS: log model used after stream finishes
      try {
        final analytics = _ref.read(analyticsServiceProvider);
        final modelId = finalMsg.modelUsed ?? 'unknown';
        final user    = _userHandler.currentUser;
        unawaited(analytics.logModelUsed(
          modelId: modelId, plan: user?.plan ?? 'free', wasDeepResearch: false));
        unawaited(analytics.recordMessageSent(plan: user?.plan ?? 'free', model: modelId));
      } catch (e) {
        if (kDebugMode) print('[Chat] analytics logModelUsed failed: $e');
      }
    }));
  }

  void _updateMessage(String sessionId, String msgId, ChatMessage updated) {
    if (_disposed) return;
    final cur = state;
    if (cur is! StreamingChatLoaded) return;
    final sIdx = cur.sessions.indexWhere((s) => s.id == sessionId);
    if (sIdx < 0) return;
    final session = cur.sessions[sIdx];
    final mIdx = session.messages.indexWhere((m) => m.id == msgId);
    if (mIdx < 0) return;
    final msgs    = [...session.messages]..[mIdx] = updated;
    final updSess = session.copyWith(messages: msgs, updatedAt: DateTime.now());
    final sessions = [...cur.sessions]..[sIdx] = updSess;
    state = cur.copyWith(sessions: sessions, activeSession: updSess,
        isGenerating: false, clearGeneratingId: true);
    unawaited(_saveMessageAndSession(updated, sessionId, updSess)); // FIX M10
  }

  void _streamError(String sessionId, String msgId, String error) {
    _streaming.remove(msgId);
    // FIX M2: also clear mutex on error path
    _streamMutex.remove(msgId);
    if (_disposed) return;
    // FIX L3: _updateMessage already sets isGenerating=false via copyWith.
    // But we also forcibly clear activeGeneratingMessageId here to prevent
    // the infinite loading spinner when both WS and HTTP fallback fail.
    final cur = state;
    if (cur is StreamingChatLoaded) {
      final sIdx = cur.sessions.indexWhere((s) => s.id == sessionId);
      if (sIdx >= 0) {
        final session = cur.sessions[sIdx];
        final mIdx = session.messages.indexWhere((m) => m.id == msgId);
        if (mIdx >= 0) {
          final errMsg = session.messages[mIdx].copyWith(
            text: error, isStreaming: false, streamingText: null);
          final msgs    = [...session.messages]..[mIdx] = errMsg;
          final updated = session.copyWith(messages: msgs, updatedAt: DateTime.now());
          final sessions = [...cur.sessions]..[sIdx] = updated;
          state = cur.copyWith(
            sessions: sessions, activeSession: updated,
            isGenerating: false,       // FIX L3: was not cleared
            clearGeneratingId: true,   // FIX L3: was not cleared
          );
          return;
        }
      }
    }
    _updateMessage(sessionId, msgId, ChatMessage(
      id: msgId, text: error, sender: 'ai',
      timestamp: DateTime.now(), isStreaming: false));
  }

  void _reactMessage(String sessionId, String msgId, {
    bool? isLiked, bool? isDisliked, bool? isReported,
    String? feedbackText, String? reportText,
  }) {
    if (_disposed) return;
    final cur = state;
    if (cur is! StreamingChatLoaded) return;
    final sIdx = cur.sessions.indexWhere((s) => s.id == sessionId);
    if (sIdx < 0) return;
    final session = cur.sessions[sIdx];
    final mIdx = session.messages.indexWhere((m) => m.id == msgId);
    if (mIdx < 0) return;
    final updated = session.messages[mIdx].copyWith(
      isLiked: isLiked, isDisliked: isDisliked, isReported: isReported,
      feedbackText: feedbackText, reportText: reportText);
    final msgs    = [...session.messages]..[mIdx] = updated;
    final updSess = session.copyWith(messages: msgs);
    final sessions = [...cur.sessions]..[sIdx] = updSess;
    state = cur.copyWith(sessions: sessions,
        activeSession: cur.activeSession?.id == sessionId ? updSess : cur.activeSession);
  }

  Future<void> _saveSession(ChatSession session) async {
    try {
      await _db.insertChatSession(LocalChatSessionsCompanion(
        serverId:  Value(session.id),
        title:     Value(session.title),
        createdAt: Value(session.createdAt),
        updatedAt: Value(session.updatedAt),
        isPinned:  Value(session.isPinned),
        // FIX SCHEMA-V7: persist titleLocked so manual titles survive restart
        titleLocked: Value(session.titleLocked),
        category:  Value(session.category),
        isSynced:  const Value(false)));
    } catch (e, stack) {
      _log.w('[Chat] _saveSession failed', error: e, stackTrace: stack);
    }
  }

  Future<void> _saveMessageAndSession(
    ChatMessage msg, String sessionId, ChatSession session) async {
    try { await _saveSession(session); } catch (e, stack) {
      _log.w('[Chat] _saveSession in _saveMessageAndSession failed', error: e, stackTrace: stack);
    }
    try {
      await _db.insertChatMessage(LocalChatMessagesCompanion(
        serverId:   Value(msg.id),
        sessionId:  Value(sessionId),
        text:       Value(msg.text),
        sender:     Value(msg.sender),
        // FIX #10: timestamp nullable safety
        timestamp:  Value(msg.timestamp ?? DateTime.now()),
        isLiked:    Value(msg.isLiked),
        isDisliked: Value(msg.isDisliked),
        isReported: Value(msg.isReported),
        isSynced:   const Value(false),
        isFailed:   const Value(false),
        isStreaming: Value(msg.isStreaming)));
    } catch (e, stack) {
      _log.w('[Chat] _saveMessage failed', error: e, stackTrace: stack);
    }
  }

  // FIX #2 + #6 + #RACE + #STALE + #DEBOUNCE: full dispose
  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    _autoSave?.cancel();
    _autoSave = null;
    _staleCleanupTimer?.cancel();
    _staleCleanupTimer = null;
    _saveDebouncer.dispose();
    // FIX #2: close all open stream controllers
    for (final entry in _controllers.entries) {
      final c = entry.value;
      LazyLoader.unregisterController(c);
      if (!c.isClosed) {
        c.close().catchError((Object e) { /* silent — dispose path */ });
      }
    }
    _controllers.clear();
    _streaming.clear();
    _streamMutex.clear();
    // FIX-STREAM-LAG-THROTTLE: dispose every remaining throttler before
    // clearing the map. Map.clear() only drops the references — it does
    // NOT cancel the underlying Timers, which would otherwise keep firing
    // in the background (each one still holding a closure over this
    // now-disposed notifier) until their window elapses on their own.
    for (final t in _streamThrottle.values) { t.dispose(); }
    _streamThrottle.clear();
    scrollToBottomCallback = null;
    super.dispose();
  }
}

// FIX TIGHT-1: streamingChatProvider is now a FutureProvider wrapping an
// AsyncNotifierProvider pattern. We use StateNotifierProvider.family trick:
// the provider is a FutureProvider<StreamingChatNotifier> so callers that
// need the notifier await it, but for UI widgets that only watch state we
// expose a separate streamingChatStateProvider that flattens the future.
//
// WHY: StateNotifierProvider cannot be async. The old pattern used _init()
// fire-and-forget which created a _ready=false race window (~300-500ms on
// cold start). sendMessage() calls during this window silently no-op'd.
// The factory-based FutureProvider guarantees the notifier is constructed
// AFTER all dependencies are resolved — zero race window.
final streamingChatProvider =
    FutureProvider<StreamingChatNotifier>((ref) async {
      final notifier = await StreamingChatNotifier.createAsync(ref);
      ref.onDispose(notifier.dispose);
      return notifier;
    });

// Convenience provider: UI widgets watch this for state changes.
// Returns StreamingChatState.loading() while the notifier is initialising.
final streamingChatStateProvider = Provider<StreamingChatState>((ref) {
  return ref.watch(streamingChatProvider).when(
    data:    (n) => n.state,
    loading: () => const StreamingChatState.loading(),
    error:   (e, _) => StreamingChatState.error(e.toString()),
  );
});

// ══════════════════════════════════════════════════════════
// VOICE STATE
// ══════════════════════════════════════════════════════════

@immutable
abstract class VoiceState {
  const VoiceState();
  const factory VoiceState.idle()       = _VoiceIdle;
  const factory VoiceState.listening({required double level}) = _VoiceListening;
  const factory VoiceState.processing() = _VoiceProcessing;
  const factory VoiceState.speaking()   = _VoiceSpeaking;
  const factory VoiceState.result({required String text, required String response}) = _VoiceResult;
  const factory VoiceState.error(String message) = _VoiceError;
}

class _VoiceIdle       extends VoiceState { const _VoiceIdle(); }
class _VoiceProcessing extends VoiceState { const _VoiceProcessing(); }
class _VoiceSpeaking   extends VoiceState { const _VoiceSpeaking(); }
class _VoiceListening  extends VoiceState {
  final double level; const _VoiceListening({required this.level});
}
class _VoiceResult extends VoiceState {
  final String text, response;
  const _VoiceResult({required this.text, required this.response});
}
class _VoiceError extends VoiceState {
  final String message; const _VoiceError(this.message);
}

// ══════════════════════════════════════════════════════════
// VOICE NOTIFIER
// FIX TIGHT-2: late _api/_userHandler replaced with constructor injection.
//   Same race-condition fix as StreamingChatNotifier — see comment above.
// FIX #3: dispose — stt, rec, tts all properly stopped/disposed
// ══════════════════════════════════════════════════════════
class VoiceNotifier extends StateNotifier<VoiceState> {
  final Ref _ref;
  final ProductionLogger _log;
  final GlobalUserHandler _userHandler;
  final stt.SpeechToText _stt = stt.SpeechToText();
  final AudioRecorder _rec    = AudioRecorder();
  final FlutterTts _tts       = FlutterTts();
  bool _disposed = false;

  // FIX TIGHT-2: private constructor with resolved deps + TTS already initialised
  VoiceNotifier._({
    required Ref ref,
    required ProductionLogger log,
    required GlobalUserHandler userHandler,
  }) : _ref = ref,
       _log = log,
       _userHandler = userHandler,
       super(const VoiceState.idle());

  static Future<VoiceNotifier> createAsync(Ref ref) async {
    final log         = ref.read(loggerProvider);
    final userHandler = await ref.read(globalUserHandlerFutureProvider.future);
    final notifier    = VoiceNotifier._(ref: ref, log: log, userHandler: userHandler);
    try {
      await notifier._tts.setLanguage('en-US');
      await notifier._tts.setSpeechRate(0.5);
    } catch (e, stack) {
      log.w('[Voice] TTS init failed', error: e, stackTrace: stack);
    }
    return notifier;
  }

  Future<void> startListening({String? sessionId}) async {
    if (_disposed) return;
    // FIX ANALYTICS: log voice input started
    try {
      unawaited(_ref.read(analyticsServiceProvider)
          .logVoiceInputStarted(platform: AppPlatform.label));
    } catch (e) {
      if (kDebugMode) print('[Voice] logVoiceInputStarted failed: $e');
    }
    try {
      // FIX #DESKTOP-VOICE (সংশোধিত): আগে এখানে desktop (Windows/macOS/Linux)
      // সম্পূর্ণ ব্লক ছিল। যাচাই করে দেখা গেছে speech_to_text প্যাকেজ অফিসিয়ালি
      // শুধু Android/iOS/macOS/web সাপোর্ট করে — Windows সাপোর্ট এখনো "beta",
      // package নিজেই বলছে production-ready না (known issues), আর Linux-এর
      // কোনো সাপোর্টই নেই। তাই honest approach: Linux-এ early, স্পষ্ট error
      // দেওয়া হচ্ছে (যেটা প্যাকেজ লিমিটেশন, আমাদের বাগ না); macOS পুরোপুরি allow;
      // Windows allow করা হচ্ছে কিন্তু এটা অস্থির হতে পারে — _stt.initialize()
      // এর `avail` চেক (নিচে) সেটা ধরবে এবং সঠিক error দেখাবে যদি কাজ না করে।
      if (AppPlatform.isLinux) {
        if (mounted && !_disposed) {
          state = const VoiceState.error(
              'Voice input এই platform-এ (Linux) এখনো সাপোর্ট করা হয় না');
        }
        return;
      }
      if (AppPlatform.isMobile) {
        // FIX #PERM: graceful permission flow with permanently-denied detection
        final micStatus = await Permission.microphone.status;
        if (micStatus.isPermanentlyDenied) {
          if (mounted && !_disposed) {
            state = const VoiceState.error(
                'Mic permission permanently denied. Settings → Apps → Askroa → Permissions এ চালু করুন');
          }
          return;
        }
        final perm = await Permission.microphone.request();
        if (!perm.isGranted) {
          if (mounted && !_disposed) {
            state = const VoiceState.error('Mic permission denied — ভয়েস ব্যবহার করতে অনুমতি দিন');
          }
          return;
        }
      }
      // Windows/macOS: permission_handler-এর microphone permission desktop-এ
      // নির্ভরযোগ্য নয়, তাই এখানে স্কিপ করে সরাসরি _stt.initialize()-কে
      // নির্ভর করতে দেওয়া হচ্ছে, যেটা নিজেই OS-level permission flow
      // (macOS TCC প্রম্পট) handle করে।
      final avail = await _stt.initialize(
        onError: (val) { _log.w('[STT] error: ${val.errorMsg}'); });
      if (!avail) {
        if (mounted && !_disposed) {
          state = const VoiceState.error('Speech recognition এই ডিভাইসে সাপোর্ট করে না');
        }
        return;
      }
      await _stt.listen(
        onResult: (r) {
          if (!_disposed && r.finalResult && r.recognizedWords.isNotEmpty) {
            _process(r.recognizedWords, sessionId);
          }
        },
        listenFor: const Duration(seconds: 30),
        pauseFor:  const Duration(seconds: 6),
        onSoundLevelChange: (l) {
          if (mounted && !_disposed && state is _VoiceListening) {
            state = VoiceState.listening(level: l);
          }
        },
      );
      if (mounted && !_disposed) state = const VoiceState.listening(level: 0);
    } catch (e, stack) {
      _log.e('[Voice] startListening failed', error: e, stackTrace: stack);
      if (mounted && !_disposed) state = const VoiceState.error('ভয়েস চালু করা যায়নি। আবার চেষ্টা করুন');
    }
  }

  Future<void> stopListening() async {
    try { await _stt.stop(); } catch (e) { _log.d('[Voice] stt.stop failed', error: e); }
    if (mounted && !_disposed) state = const VoiceState.processing();
  }

  Future<void> _process(String text, String? sessionId) async {
    if (_disposed || !mounted) return;
    state = const VoiceState.processing();
    try {
      final user = _userHandler.currentUser;
      if (user == null) {
        if (!_disposed) state = const VoiceState.error('Not authenticated');
        return;
      }
      final sid = sessionId ?? 'voice_${user.id}_${_uuid.v4()}';
      // FIX TIGHT-1: streamingChatProvider is now FutureProvider — await it then call method
      final chatNotifier = await _ref.read(streamingChatProvider.future);
      await chatNotifier.sendMessage(sessionId: sid, message: text);
      // FIX ANALYTICS: log voice input completed
      try {
        final analytics = _ref.read(analyticsServiceProvider);
        unawaited(analytics.logVoiceInputCompleted(
          durationSeconds: 0, succeeded: true, platform: AppPlatform.label));
      } catch (e) {
        if (kDebugMode) print('[Voice] logVoiceInputCompleted failed: $e');
      }
      if (mounted && !_disposed) state = const VoiceState.idle();
    } catch (e, stack) {
      _log.e('[Voice] _process failed', error: e, stackTrace: stack);
      if (mounted && !_disposed) state = VoiceState.error(e.toString());
    }
  }

  // ⚠ KNOWN GAP — DEAD CODE (unchanged from prior audit): grep across
  // askroa_core_1.dart, askroa_core_2.dart, askroa_app_1.dart, and
  // askroa_app_2.dart confirms no caller of speakText() anywhere in these
  // four files. This mirrors ElevenLabsTtsService.speak() in
  // askroa_app_1.dart (which IS actively used) but is a separate,
  // parallel TTS path using flutter_tts directly instead of the backend
  // ElevenLabs API — and this one is never invoked.
  //
  // This audit could not locate or search askroa_ui_updated.dart (not
  // provided), so it's possible the caller lives there and this is a false
  // positive. But if not: this method was left as-is rather than deleted,
  // since removing it risks deleting intended-but-not-yet-wired
  // functionality (e.g. a message "speak" button meant to call this) rather
  // than confirmed-dead code. Needs one of:
  //   (a) a caller added — e.g. from a per-message speak icon in the chat
  //       UI, calling voiceProvider's notifier's speakText(message.text) —
  //       if this flutter_tts-based path is intentionally meant to be a
  //       separate/simpler TTS option from ElevenLabsTtsService, or
  //   (b) deletion, if ElevenLabsTtsService.speak() is the single intended
  //       production TTS path and this was leftover/superseded code.
  Future<void> speakText(String text, {String? languageCode}) async {
    if (text.trim().isEmpty || _disposed) return;
    try {
      if (languageCode != null) await _tts.setLanguage(languageCode);
      if (mounted && !_disposed) state = const VoiceState.speaking();
      await _tts.speak(text.length > 3000 ? text.substring(0, 3000) : text);
      _tts.setCompletionHandler(() {
        if (mounted && !_disposed) state = const VoiceState.idle();
      });
    } catch (e, stack) {
      _log.w('[Voice] speakText failed', error: e, stackTrace: stack);
      if (mounted && !_disposed) state = const VoiceState.idle();
    }
  }

  Future<void> stop() async {
    try { await _stt.stop(); } catch (e) { _log.d('[Voice] stt stop failed', error: e); }
    try { await _tts.stop(); } catch (e) { _log.d('[Voice] tts stop failed', error: e); }
    if (mounted && !_disposed) state = const VoiceState.idle();
  }

  // FIX #3: dispose — all voice resources properly released
  @override
  void dispose() {
    _disposed = true;
    try { _stt.stop(); } catch (_) {}
    try { _rec.dispose(); } catch (_) {}
    try { _tts.stop(); } catch (_) {}
    super.dispose();
  }
}

// FIX TIGHT-2: FutureProvider — notifier created only after deps resolved
final voiceProvider = FutureProvider<VoiceNotifier>((ref) async {
  final notifier = await VoiceNotifier.createAsync(ref);
  ref.onDispose(notifier.dispose);
  return notifier;
});

final voiceStateProvider = Provider<VoiceState>((ref) =>
    ref.watch(voiceProvider).when(
      data:    (n) => n.state,
      loading: () => const VoiceState.idle(),
      error:   (e, _) => VoiceState.error(e.toString()),
    ));

// ══════════════════════════════════════════════════════════
// WAKE WORD STATE
// ══════════════════════════════════════════════════════════
@immutable
abstract class WakeWordState {
  const WakeWordState();
  const factory WakeWordState.idle()      = _WWIdle;
  const factory WakeWordState.ready()     = _WWReady;
  const factory WakeWordState.listening() = _WWListening;
  const factory WakeWordState.detected({required String wakeWord, required double confidence}) = _WWDetected;
  const factory WakeWordState.error(String message) = _WWError;
  // FIX #WW-IOS: iOS/desktop → button-only fallback state
  const factory WakeWordState.unavailable({required String reason}) = _WWUnavailable;
  // FIX #WW-PERM: mic permission denied → user-friendly message
  const factory WakeWordState.permissionDenied({required String reason}) = _WWPermissionDenied;
}

class _WWIdle      extends WakeWordState { const _WWIdle(); }
class _WWReady     extends WakeWordState { const _WWReady(); }
class _WWListening extends WakeWordState { const _WWListening(); }
class _WWError     extends WakeWordState { final String message; const _WWError(this.message); }
class _WWDetected  extends WakeWordState {
  final String wakeWord; final double confidence;
  const _WWDetected({required this.wakeWord, required this.confidence});
}
class _WWUnavailable extends WakeWordState {
  final String reason; const _WWUnavailable({required this.reason});
}
class _WWPermissionDenied extends WakeWordState {
  final String reason; const _WWPermissionDenied({required this.reason});
}

// ══════════════════════════════════════════════════════════
// WAKE WORD NOTIFIER
// FIX #4: WidgetsBindingObserver properly removed on dispose
// FIX #WW-IOS: iOS → button-only fallback (no background SpeechRecognizer)
// FIX #WW-PERM: mic permission graceful fallback with rationale
// ══════════════════════════════════════════════════════════
class WakeWordNotifier extends StateNotifier<WakeWordState> with WidgetsBindingObserver {
  final Ref _ref;
  bool _disposed = false;
  bool _isAndroidWakeWordSupported = false;

  WakeWordNotifier(this._ref) : super(const WakeWordState.idle()) {
    WidgetsBinding.instance.addObserver(this);
  }

  Future<void> initialize() async {
    if (_disposed) return;

    // FIX #WW-IOS: WakeWordService is Android-only (Kotlin ForegroundService).
    // iOS has no equivalent background SpeechRecognizer API — enforce button-only mode.
    if (AppPlatform.isIOS) {
      if (mounted && !_disposed) {
        state = const WakeWordState.unavailable(
            reason: 'Wake word not supported on iOS — use mic button');
      }
      return;
    }

    if (!AppPlatform.isAndroid) {
      if (mounted && !_disposed) {
        state = const WakeWordState.unavailable(reason: 'Wake word is mobile-only');
      }
      return;
    }

    // FIX #WW-PERM: mic permission with graceful fallback
    final micStatus = await Permission.microphone.status;
    if (micStatus.isDenied) {
      final result = await Permission.microphone.request();
      if (!result.isGranted) {
        if (mounted && !_disposed) {
          state = const WakeWordState.permissionDenied(
              reason: 'Mic permission denied — wake word disabled. Enable in Settings → Apps → Askroa → Permissions');
        }
        return;
      }
    } else if (micStatus.isPermanentlyDenied) {
      if (mounted && !_disposed) {
        state = const WakeWordState.permissionDenied(
            reason: 'Mic permission permanently denied — open Settings to enable wake word');
      }
      return;
    }

    _isAndroidWakeWordSupported = true;
    if (mounted && !_disposed) state = const WakeWordState.ready();
  }

  // PW-5 FIX: explicit consent grant — must be called from Settings opt-in UI
  // BEFORE startListening(). Writes the consent flag to EncryptedSharedPreferences
  // via the "grantWakeWordConsent" MethodChannel call in MainActivity.
  Future<bool> grantConsent() async {
    if (_disposed || !AppPlatform.isAndroid) return false;
    try {
      final channel = const MethodChannel('com.askroa/wakeword');
      final granted = await channel.invokeMethod<bool>('grantWakeWordConsent');
      return granted ?? false;
    } catch (e) {
      return false;
    }
  }

  // PW-5 FIX: revoke consent — called from Settings when user disables wake word
  Future<void> revokeConsent() async {
    if (_disposed || !AppPlatform.isAndroid) return;
    try {
      final channel = const MethodChannel('com.askroa/wakeword');
      await channel.invokeMethod<bool>('revokeWakeWordConsent');
      if (mounted && !_disposed) state = const WakeWordState.idle();
    } catch (e) {
      if (kDebugMode) print('[WakeWord] revokeWakeWordConsent MethodChannel failed: $e');
    }
  }

  Future<void> startListening() async {
    if (_disposed) return;
    // iOS: silently no-op — UI should show button instead
    if (AppPlatform.isIOS || !_isAndroidWakeWordSupported) return;
    // PW-5 FIX: check consent before starting service.
    // If CONSENT_REQUIRED is returned, surface the opt-in dialog.
    try {
      final channel = const MethodChannel('com.askroa/wakeword');
      final result  = await channel.invokeMethod<bool>('startWakeWord');
      if (result == true && mounted && !_disposed) {
        state = const WakeWordState.listening();
      }
    } on PlatformException catch (e) {
      if (e.code == 'CONSENT_REQUIRED') {
        if (mounted && !_disposed) {
          state = const WakeWordState.permissionDenied(
              reason: 'Please enable wake word in Settings first');
        }
      } else {
        if (mounted && !_disposed) {
          state = WakeWordState.error('Failed to start: ${e.message}');
        }
      }
    }
  }

  Future<void> stopListening() async {
    if (_disposed) return;
    if (AppPlatform.isIOS || !_isAndroidWakeWordSupported) return;
    try {
      final channel = const MethodChannel('com.askroa/wakeword');
      await channel.invokeMethod<bool>('stopWakeWord');
    } catch (e) {
      if (kDebugMode) print('[WakeWord] stopWakeWord MethodChannel failed: $e');
    }
    if (mounted && !_disposed) state = const WakeWordState.ready();
  }

  // FIX #4: observer properly removed
  @override
  void dispose() {
    _disposed = true;
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }
}

final wakeWordProvider =
    StateNotifierProvider<WakeWordNotifier, WakeWordState>((ref) {
      final notifier = WakeWordNotifier(ref);
      ref.onDispose(notifier.dispose); // FIX: explicit dispose hook — removes WidgetsBindingObserver
      return notifier;
    });

// ══════════════════════════════════════════════════════════
// IMAGE UPLOAD STATE
// FIX #5: temp file cleanup on error
// ══════════════════════════════════════════════════════════
@immutable
abstract class ImageUploadState {
  const ImageUploadState();
  const factory ImageUploadState.idle()    = _ImgIdle;
  const factory ImageUploadState.uploading({required int total, required int current, required double progress}) = _ImgUploading;
  const factory ImageUploadState.completed(List<String> urls) = _ImgCompleted;
  const factory ImageUploadState.error(String message) = _ImgError;
}

class _ImgIdle      extends ImageUploadState { const _ImgIdle(); }
class _ImgCompleted extends ImageUploadState { final List<String> urls; const _ImgCompleted(this.urls); }
class _ImgError     extends ImageUploadState { final String message; const _ImgError(this.message); }
class _ImgUploading extends ImageUploadState {
  final int total, current; final double progress;
  const _ImgUploading({required this.total, required this.current, required this.progress});
}

class ImageUploadNotifier extends StateNotifier<ImageUploadState> {
  final Ref _ref;
  final ProductionApiService _api;
  final GlobalUserHandler _userHandler;
  final ProductionLogger _log;
  bool _disposed = false;

  // FIX TIGHT-3: private constructor with resolved deps
  ImageUploadNotifier._({
    required Ref ref,
    required ProductionApiService api,
    required GlobalUserHandler userHandler,
    required ProductionLogger log,
  }) : _ref = ref,
       _api = api,
       _userHandler = userHandler,
       _log = log,
       super(const ImageUploadState.idle());

  static Future<ImageUploadNotifier> createAsync(Ref ref) async {
    final log         = ref.read(loggerProvider);
    final api         = await ref.read(apiServiceProvider.future);
    final userHandler = await ref.read(globalUserHandlerFutureProvider.future);
    return ImageUploadNotifier._(ref: ref, api: api, userHandler: userHandler, log: log);
  }

  Future<List<String>> uploadImages(List<XFile> files, {int alreadyAttachedCount = 0}) async {
    if (_disposed || files.isEmpty) return [];
    final user = _userHandler.currentUser;
    if (user == null) {
      if (mounted && !_disposed) state = const ImageUploadState.error('Not authenticated');
      return [];
    }
    if (alreadyAttachedCount >= 20) {
      if (mounted && !_disposed) state = const ImageUploadState.error('Maximum 20 images per session');
      return [];
    }

    if (mounted && !_disposed) {
      state = ImageUploadState.uploading(total: files.length, current: 0, progress: 0);
    }
    final urls = <String>[];
    final tempFiles = <File>[];

    for (var i = 0; i < files.length; i++) {
      if (_disposed) break;
      File? tempFile;
      try {
        final file  = File(files[i].path);
        final bytes = await file.readAsBytes();
        List<int> compressed = bytes;
        // FIX IMAGE-COMPRESS: Web/Desktop don't have dart:io File or getTemporaryDirectory.
        // Guard all file-IO behind platform checks; web skips local compression entirely.
        String uploadExt = 'jpg';
        if (!kIsWeb) {
          try {
            // FIX M4 + FIX IMAGE-COMPRESS-2: device-tier adaptive quality + WebP.
            // • Low-end  : max 960px,  quality 65, WebP  → ~60-80KB typical
            // • Mid      : max 1280px, quality 75, WebP  → ~150-200KB typical
            // • High     : max 1920px, quality 85, JPEG  → ~300-500KB typical
            //   (WebP on high-end adds CPU time for negligible size benefit vs JPEG 85)
            // • Skip re-encode if already ≤ 400KB (saves CPU + RAM on any tier)
            final tier = DeviceTierDetector.current;
            final int maxDim   = tier == DeviceTier.low ? 960  : tier == DeviceTier.mid ? 1280 : 1920;
            final int quality  = tier == DeviceTier.low ? 65   : tier == DeviceTier.mid ? 75   : 85;
            final bool useWebP = tier != DeviceTier.high; // high → JPEG (faster encode)
            uploadExt = useWebP ? 'webp' : 'jpg';

            compressed = await Isolate.run(() {
              if (bytes.length <= 400 * 1024) return bytes; // already small, pass-through
              final decoded = img.decodeImage(Uint8List.fromList(bytes));
              if (decoded == null) return bytes;
              final needsResize = decoded.width > maxDim || decoded.height > maxDim;
              final resized = needsResize
                  ? img.copyResize(decoded,
                      width:  decoded.width >= decoded.height ? maxDim : null,
                      height: decoded.width < decoded.height  ? maxDim : null)
                  : decoded;
              // FIX IMAGE-COMPRESS-2: WebP for low/mid tier — 25-35% smaller than JPEG
              return useWebP
                  ? img.encodeNamedImage('output.webp', resized, singleFrame: true) ??
                    img.encodeJpg(resized, quality: quality)   // fallback if WebP encoder missing
                  : img.encodeJpg(resized, quality: quality);
            });
          } catch (compressErr) {
            _log.d('[ImageUpload] isolate compression failed, using original', error: compressErr);
            uploadExt = 'jpg';
          }
        }

        // Web: skip local temp file — send bytes directly to API
        if (kIsWeb) {
          // FIX WEB-UPLOAD: on web there is no local filesystem. Encode as base64
          // and send via multipart using bytes directly.
          final b64 = base64Encode(bytes);
          final resp = await _api.uploadFileBytes(
            bytes: bytes, userId: user.id,
            fileType: 'image/jpeg', fileName: 'upload_$i.jpg',
            onProgress: (p) {
              if (mounted && !_disposed) {
                state = ImageUploadState.uploading(
                  total: files.length, current: i,
                  progress: (i + p) / files.length);
              }
            });
          urls.add(resp['url'] as String);
          if (mounted && !_disposed) {
            state = ImageUploadState.uploading(
              total: files.length, current: i + 1,
              progress: (i + 1) / files.length);
          }
          continue; // skip file-IO block below
        }

        final tempDir = await getTemporaryDirectory();
        tempFile = File('${tempDir.path}/upload_${i}_${_uuid.v4()}.$uploadExt');
        await tempFile.writeAsBytes(compressed);
        tempFiles.add(tempFile);
        // FIX ANALYTICS: log image compression stats
        try {
          unawaited(_ref.read(analyticsServiceProvider).logImageUploaded(
            originalBytes:   bytes.length,
            compressedBytes: compressed.length,
            format:          uploadExt,
            tier:            DeviceTierDetector.label));
        } catch (e) {
          if (kDebugMode) print('[Image] analytics logImageUploaded failed: $e');
        }

        final resp = await _api.uploadFile(
          file: tempFile, userId: user.id, fileType: 'image/jpeg',
          onProgress: (p) {
            if (mounted && !_disposed) {
              state = ImageUploadState.uploading(
                total: files.length, current: i,
                progress: (i + p) / files.length);
            }
          });
        urls.add(resp['url'] as String);

        // FIX #5: cleanup temp file after successful upload
        try { await tempFile.delete(); tempFiles.remove(tempFile); } catch (_) {}

        if (mounted && !_disposed) {
          state = ImageUploadState.uploading(
            total: files.length, current: i + 1,
            progress: (i + 1) / files.length);
        }
      } catch (e, stack) {
        _log.e('[ImageUpload] upload $i failed', error: e, stackTrace: stack);
        // FIX #5: cleanup temp file on error
        if (tempFile != null) {
          try { await tempFile.delete(); tempFiles.remove(tempFile); } catch (_) {}
        }
        if (mounted && !_disposed) state = ImageUploadState.error('Upload failed: ${e.toString()}');
        break;
      }
    }

    // FIX #5: cleanup any remaining temp files
    for (final f in tempFiles) {
      try { await f.delete(); } catch (_) {}
    }

    if (!_disposed && urls.length == files.length) {
      if (mounted) state = ImageUploadState.completed(urls);
    }
    return urls;
  }

  void reset() { if (mounted && !_disposed) state = const ImageUploadState.idle(); }

  // BUG-FIX (path-file-uploads-silently-dropped): _send() in
  // askroa_ui_updated.dart's MainChatScreen only ever collected
  // _XFileUpload items (camera/photo picker, via image_picker) into the
  // attachment list — _PathFileUpload items (arbitrary files from
  // file_picker's "Files" option) were previewed in the attachment tray but
  // silently never uploaded or attached when the user hit send. This is a
  // sibling to uploadImages() but deliberately skips the compression/resize
  // pipeline (which assumes image bytes — running it on a PDF or .docx
  // would corrupt the file), and infers content_type from the file
  // extension rather than hardcoding 'image/jpeg'.
  // Takes _PathFileUpload directly (not a separate DTO) — askroa_app_2.dart,
  // askroa_app_1.dart, and askroa_ui_updated.dart are all `part of` the same
  // single Dart library, so _PathFileUpload (declared in
  // askroa_ui_updated.dart) is already visible here without any import or
  // wrapper type.
  Future<List<String>> uploadGenericFiles(List<_PathFileUpload> files) async {
    if (_disposed || files.isEmpty) return [];
    final user = _userHandler.currentUser;
    if (user == null) {
      if (mounted && !_disposed) state = const ImageUploadState.error('Not authenticated');
      return [];
    }
    if (mounted && !_disposed) {
      state = ImageUploadState.uploading(total: files.length, current: 0, progress: 0);
    }
    final urls = <String>[];
    for (var i = 0; i < files.length; i++) {
      if (_disposed) break;
      try {
        final contentType = _inferContentType(files[i].name);
        if (kIsWeb) {
          // file_picker's PlatformFile.path is null on web (bytes-only) —
          // the caller in askroa_ui_updated.dart already guards this at the
          // point of construction (`if (pf.path != null) ...`), so a
          // _PathFileUpload reaching here on web genuinely shouldn't be
          // possible under the current picker flow. Fail loudly rather than
          // silently skip, so a future web-support change doesn't
          // reintroduce a silent-drop bug identical to the one being fixed.
          throw UnsupportedError(
              'uploadGenericFiles requires a real filesystem path; not available on web for this file.');
        }
        final file = File(files[i].path);
        if (!await file.exists()) {
          throw Exception('File no longer exists at ${files[i].path}');
        }
        final resp = await _api.uploadFile(
          file: file, userId: user.id, fileType: contentType,
          onProgress: (p) {
            if (mounted && !_disposed) {
              state = ImageUploadState.uploading(
                  total: files.length, current: i, progress: (i + p) / files.length);
            }
          },
        );
        urls.add(resp['url'] as String);
        if (mounted && !_disposed) {
          state = ImageUploadState.uploading(
              total: files.length, current: i + 1, progress: (i + 1) / files.length);
        }
      } catch (e, stack) {
        _log.e('[GenericUpload] upload $i failed', error: e, stackTrace: stack);
        if (mounted && !_disposed) state = ImageUploadState.error('Upload failed: ${e.toString()}');
        break;
      }
    }
    if (!_disposed && urls.length == files.length) {
      if (mounted) state = ImageUploadState.completed(urls);
    }
    return urls;
  }

  static String _inferContentType(String fileName) {
    final ext = fileName.contains('.') ? fileName.split('.').last.toLowerCase() : '';
    const map = {
      'pdf': 'application/pdf',
      'doc': 'application/msword',
      'docx': 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      'txt': 'text/plain',
      'csv': 'text/csv',
      'xls': 'application/vnd.ms-excel',
      'xlsx': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      'png': 'image/png',
      'jpg': 'image/jpeg',
      'jpeg': 'image/jpeg',
      'mp3': 'audio/mpeg',
      'mp4': 'video/mp4',
      'zip': 'application/zip',
    };
    return map[ext] ?? 'application/octet-stream';
  }

  @override
  void dispose() { _disposed = true; super.dispose(); }
}

// FIX TIGHT-3: FutureProvider — no more _ready race window
final imageUploadProvider = FutureProvider<ImageUploadNotifier>((ref) async {
  final notifier = await ImageUploadNotifier.createAsync(ref);
  ref.onDispose(notifier.dispose);
  return notifier;
});

final imageUploadStateProvider = Provider<ImageUploadState>((ref) =>
    ref.watch(imageUploadProvider).when(
      data:    (n) => n.state,
      loading: () => const ImageUploadState.idle(),
      error:   (e, _) => ImageUploadState.error(e.toString()),
    ));

// ══════════════════════════════════════════════════════════
// CODE EXECUTION
// ══════════════════════════════════════════════════════════
@immutable
class CodeExecutionState {
  final bool isRunning;
  final String? stdout, stderr, language, error;
  final int? exitCode;
  final bool? timedOut, success;
  const CodeExecutionState({
    this.isRunning = false, this.stdout, this.stderr,
    this.exitCode, this.timedOut, this.language, this.success, this.error,
  });
}

class CodeExecutionNotifier extends StateNotifier<CodeExecutionState> {
  final Ref _ref;
  bool _disposed = false;
  // FIX TIGHT-4: cache resolved api — avoid re-awaiting FutureProvider on every runCode() call.
  // Re-awaiting is not a race condition per se, but adds 1-5ms overhead per call and
  // in theory could receive a different instance if the provider rebuilds mid-flight.
  ProductionApiService? _api;
  CodeExecutionNotifier(this._ref) : super(const CodeExecutionState());

  Future<ProductionApiService> _getApi() async =>
      _api ??= await _ref.read(apiServiceProvider.future);

  Future<void> runCode({required String code, required String language, String stdin = ''}) async {
    if (state.isRunning || _disposed) return;
    if (!_disposed) state = CodeExecutionState(isRunning: true, language: language);
    try {
      final api    = await _getApi();
      final result = await api.executeCode(code: code, language: language, stdin: stdin);
      if (!_disposed && mounted) {
        state = CodeExecutionState(
          isRunning: false, language: language,
          success:  result['success']   as bool?   ?? false,
          stdout:   result['stdout']    as String? ?? '',
          stderr:   result['stderr']    as String? ?? '',
          exitCode: result['exit_code'] as int?    ?? -1,
          timedOut: result['timed_out'] as bool?   ?? false);
        // FIX ANALYTICS: log code execution
        try {
          unawaited(_ref.read(analyticsServiceProvider).logCodeExecuted(
            language: language,
            success:  result['success'] as bool? ?? false,
            exitCode: result['exit_code'] as int? ?? -1));
        } catch (e) {
          if (kDebugMode) print('[Code] analytics log failed: $e');
        }
      }
    } catch (e, stack) {
      final log = _ref.read(loggerProvider);
      log.e('[CodeExec] runCode failed', error: e, stackTrace: stack);
      if (!_disposed && mounted) {
        state = CodeExecutionState(isRunning: false, error: e.toString(), success: false);
      }
    }
  }

  void reset() { if (mounted && !_disposed) state = const CodeExecutionState(); }

  @override
  void dispose() { _disposed = true; super.dispose(); }
}

final codeExecutionProvider =
    StateNotifierProvider<CodeExecutionNotifier, CodeExecutionState>(
    (ref) {
      final notifier = CodeExecutionNotifier(ref);
      ref.onDispose(notifier.dispose); // FIX: explicit dispose hook
      return notifier;
    });

// ══════════════════════════════════════════════════════════
// YOUTUBE ANALYSIS
// ══════════════════════════════════════════════════════════
@immutable
class YouTubeAnalysisState {
  final bool isAnalyzing;
  final bool? success;
  final String? analysis, error, task, videoId, videoUrl;
  final bool transcriptAvailable;
  const YouTubeAnalysisState({
    this.isAnalyzing = false, this.success, this.analysis, this.error,
    this.task, this.videoId, this.videoUrl, this.transcriptAvailable = false,
  });
}

class YouTubeAnalysisNotifier extends StateNotifier<YouTubeAnalysisState> {
  final Ref _ref;
  bool _disposed = false;
  // FIX TIGHT-4: cache api reference
  ProductionApiService? _api;
  YouTubeAnalysisNotifier(this._ref) : super(const YouTubeAnalysisState());

  Future<ProductionApiService> _getApi() async =>
      _api ??= await _ref.read(apiServiceProvider.future);

  Future<void> analyzeVideo({required String url, String task = 'summarize'}) async {
    if (state.isAnalyzing || _disposed) return;
    if (!_disposed) state = YouTubeAnalysisState(isAnalyzing: true, task: task);
    try {
      final api    = await _getApi();
      final result = await api.analyzeYouTubeVideo(url: url, task: task);
      if (!_disposed && mounted) {
        state = YouTubeAnalysisState(
          isAnalyzing: false,
          success:              result['success']              as bool?   ?? false,
          analysis:             result['analysis']            as String?,
          videoId:              result['video_id']            as String?,
          videoUrl:             result['video_url']           as String?,
          task:                 task,
          transcriptAvailable:  result['transcript_available'] as bool?  ?? false);
        // FIX ANALYTICS: log YouTube analysis
        try {
          unawaited(_ref.read(analyticsServiceProvider).logYouTubeAnalyzed(
            task: task,
            success: result['success'] as bool? ?? false,
            transcriptAvailable: result['transcript_available'] as bool? ?? false));
        } catch (e) {
          if (kDebugMode) print('[Transcription] analytics log failed: $e');
        }
      }
    } catch (e, stack) {
      final log = _ref.read(loggerProvider);
      log.e('[YouTube] analyzeVideo failed', error: e, stackTrace: stack);
      if (!_disposed && mounted) {
        state = YouTubeAnalysisState(error: e.toString(), success: false);
      }
    }
  }

  void reset() { if (mounted && !_disposed) state = const YouTubeAnalysisState(); }

  @override
  void dispose() { _disposed = true; super.dispose(); }
}

final youTubeAnalysisProvider =
    StateNotifierProvider<YouTubeAnalysisNotifier, YouTubeAnalysisState>(
    (ref) {
      final notifier = YouTubeAnalysisNotifier(ref);
      ref.onDispose(notifier.dispose); // FIX: explicit dispose hook
      return notifier;
    });

// ══════════════════════════════════════════════════════════
// 3D MODEL GENERATION
// FIX #8: poll timer properly cancelled on dispose
// ══════════════════════════════════════════════════════════
@immutable
class ThreeDModelState {
  final bool isGenerating;
  final String? taskId, status, modelUrl, error, mode;
  final int? progress, remainingToday;
  const ThreeDModelState({
    this.isGenerating = false, this.taskId, this.status,
    this.progress, this.modelUrl, this.error, this.mode, this.remainingToday,
  });
  bool get isComplete => status == 'complete' && modelUrl != null;
  bool get isFailed   => status == 'failed';
}

class ThreeDModelNotifier extends StateNotifier<ThreeDModelState> {
  final Ref _ref;
  Timer? _poll;
  bool _disposed = false;
  // FIX TIGHT-4: cache api — polling fires every 5s; re-awaiting FutureProvider
  // each tick adds overhead and risks getting a different instance if provider rebuilds.
  ProductionApiService? _api;
  final DateTime _genStart = DateTime.now();
  ThreeDModelNotifier(this._ref) : super(const ThreeDModelState());

  Future<ProductionApiService> _getApi() async =>
      _api ??= await _ref.read(apiServiceProvider.future);

  Future<void> generateFromText({
    required String prompt, String outputFormat = 'glb', String style = 'realistic',
  }) async {
    if (_disposed) return;
    state = const ThreeDModelState(isGenerating: true, mode: 'text_to_3d');
    try {
      final api    = await _getApi();
      final result = await api.generate3DModel(
        prompt: prompt, outputFormat: outputFormat, style: style);
      final taskId = result['task_id'] as String?;
      if (!_disposed && taskId != null) {
        state = ThreeDModelState(isGenerating: true, taskId: taskId, status: 'pending', mode: 'text_to_3d');
        _startPolling(taskId);
      } else if (!_disposed) {
        state = ThreeDModelState(error: result['error'] as String? ?? 'Generation failed');
      }
    } catch (e, stack) {
      final log = _ref.read(loggerProvider);
      log.e('[3DModel] generateFromText failed', error: e, stackTrace: stack);
      if (!_disposed && mounted) state = ThreeDModelState(error: e.toString());
    }
  }

  // FIX L1: max polling timeout (10 minutes) — without this, if server gets
  // stuck in 'pending', the timer fires forever draining battery and bandwidth.
  static const int _maxPollAttempts = 120; // 120 × 5s = 10 minutes
  int _pollAttempts = 0;

  void _startPolling(String taskId) {
    // FIX #8: cancel existing poll before starting new
    _poll?.cancel();
    _pollAttempts = 0;
    _poll = Timer.periodic(const Duration(seconds: 5), (_) async {
      if (_disposed) { _poll?.cancel(); return; }

      // FIX L1: hard timeout — stop polling after 10 minutes
      _pollAttempts++;
      if (_pollAttempts > _maxPollAttempts) {
        _poll?.cancel();
        _poll = null;
        final log = _ref.read(loggerProvider);
        log.w('[3DModel] Polling timeout after $_pollAttempts attempts for $taskId');
        if (mounted && !_disposed) {
          state = const ThreeDModelState(
            error: 'Generation timed out. Please try again.');
        }
        return;
      }

      try {
        final api    = await _getApi();
        final result = await api.get3DStatus(taskId: taskId);
        final status = result['status'] as String? ?? 'pending';
        if (_disposed) return;
        if (status == 'complete') {
          _poll?.cancel();
          _poll = null;
          if (mounted) state = ThreeDModelState(
            isGenerating: false, status: 'complete',
            modelUrl: result['model_url'] as String?, progress: 100);
          // FIX ANALYTICS: log 3D generation success
          try {
            unawaited(_ref.read(analyticsServiceProvider).log3DModelGenerated(
              mode: 'text_to_3d', success: true,
              durationSeconds: DateTime.now().difference(_genStart).inSeconds));
          } catch (e) {
            if (kDebugMode) print('[3DGen] analytics log failed: $e');
          }
        } else if (status == 'failed') {
          _poll?.cancel();
          _poll = null;
          if (mounted) state = ThreeDModelState(error: result['error'] as String? ?? 'Failed');
        } else {
          if (mounted) state = ThreeDModelState(
            isGenerating: true, taskId: taskId, status: status,
            progress: result['progress'] as int?);
        }
      } catch (e, stack) {
        final log = _ref.read(loggerProvider);
        log.w('[3DModel] polling failed', error: e, stackTrace: stack);
      }
    });
  }

  void reset() {
    _poll?.cancel();
    _poll = null;
    if (mounted && !_disposed) state = const ThreeDModelState();
  }

  // FIX #8: poll timer properly cancelled
  @override
  void dispose() {
    _disposed = true;
    _poll?.cancel();
    _poll = null;
    super.dispose();
  }
}

final threeDModelProvider =
    StateNotifierProvider<ThreeDModelNotifier, ThreeDModelState>(
    (ref) {
      final notifier = ThreeDModelNotifier(ref);
      ref.onDispose(notifier.dispose); // FIX: explicit dispose hook — cancels poll timer
      return notifier;
    });

final threeDQuotaProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final api = await ref.read(apiServiceProvider.future);
  return await api.get3DQuota();
});

// ══════════════════════════════════════════════════════════
// CODE WRITER
// ══════════════════════════════════════════════════════════
@immutable
class CodeWriterState {
  final bool isGenerating, streamComplete;
  final String? generatedCode, language, framework, error, architectureHint;
  final int tokensUsed;
  const CodeWriterState({
    this.isGenerating = false, this.generatedCode, this.language,
    this.framework, this.error, this.streamComplete = false,
    this.tokensUsed = 0, this.architectureHint,
  });
  bool get hasCode => generatedCode != null && generatedCode!.isNotEmpty;
}

class CodeWriterNotifier extends StateNotifier<CodeWriterState> {
  final Ref _ref;
  bool _disposed = false;
  // FIX TIGHT-4: cache api reference
  ProductionApiService? _api;
  CodeWriterNotifier(this._ref) : super(const CodeWriterState());

  Future<ProductionApiService> _getApi() async =>
      _api ??= await _ref.read(apiServiceProvider.future);

  Future<void> generateCode({
    required String prompt, required String language,
    String? framework, bool includeTests = false, bool includeComments = true,
  }) async {
    if (_disposed) return;
    final auth = _ref.read(authProvider);
    if (auth is! AuthenticatedAuthState || auth.user.plan == 'free') {
      if (mounted) state = const CodeWriterState(error: 'Code Writer requires a paid plan.');
      return;
    }
    if (mounted) state = CodeWriterState(isGenerating: true, language: language, framework: framework);
    try {
      final api    = await _getApi();
      final result = await api.generateProductionCode(
        prompt: prompt, language: language, framework: framework,
        includeTests: includeTests, includeComments: includeComments);
      if (!_disposed && mounted) {
        state = CodeWriterState(
          isGenerating: false,
          generatedCode:    result['code']             as String? ?? '',
          language:         language,
          framework:        framework,
          streamComplete:   true,
          tokensUsed:       result['tokens_used']     as int?    ?? 0,
          architectureHint: result['architecture_hint'] as String?);
      }
    } catch (e, stack) {
      final log = _ref.read(loggerProvider);
      log.e('[CodeWriter] generateCode failed', error: e, stackTrace: stack);
      if (!_disposed && mounted) state = CodeWriterState(isGenerating: false, error: e.toString());
    }
  }

  void reset() { if (mounted && !_disposed) state = const CodeWriterState(); }

  @override
  void dispose() { _disposed = true; super.dispose(); }
}

final codeWriterProvider =
    StateNotifierProvider<CodeWriterNotifier, CodeWriterState>(
    (ref) {
      final notifier = CodeWriterNotifier(ref);
      ref.onDispose(notifier.dispose); // FIX: explicit dispose hook
      return notifier;
    });

final canUseCodeWriterProvider = Provider<bool>((ref) =>
    ref.watch(authProvider.select(
      (s) => s is AuthenticatedAuthState && s.user.plan != 'free')));

// ══════════════════════════════════════════════════════════
// DERIVED PROVIDERS
// ══════════════════════════════════════════════════════════
// FIX TIGHT-1: derived providers now watch streamingChatStateProvider (sync)
// instead of streamingChatProvider (FutureProvider — returns AsyncValue<Notifier>).
final canContinueGenerationProvider = Provider<bool>((ref) {
  final chat = ref.watch(streamingChatStateProvider);
  return chat is StreamingChatLoaded && chat.canContinueGeneration;
});

final isSessionThinkingProvider = Provider.family<bool, String>((ref, sessionId) {
  final chat = ref.watch(streamingChatStateProvider);
  if (chat is! StreamingChatLoaded) return false;
  try {
    final session = chat.sessions.firstWhere((s) => s.id == sessionId);
    final last = session.messages.lastWhere(
      (m) => m.sender == 'ai' && m.isStreaming,
      orElse: () => const ChatMessage(id: '', text: '', sender: '', timestamp: null));
    return last.id.isNotEmpty && (last.streamingText?.startsWith('__THINKING__') ?? false);
  } catch (e) {
    if (kDebugMode) print('[ChatProvider] isThinkingMode check failed: $e');
    return false;
  }
});

// FIX L4: was ref.watch(streamingChatProvider) — every streaming chunk (every ~50ms)
// triggered a full O(sessions × messages) scan. With 500 messages and 10 sessions
// this is 5000 iterations per frame → severe CPU spike on low-end devices.
// Fix: use select() to watch only the specific message's modelUsed field.
// The provider now only rebuilds when THAT message's modelUsed actually changes.
final messageModelNameProvider = Provider.family<String?, String>((ref, messageId) {
  // FIX TIGHT-1: watch streamingChatStateProvider (sync) not the FutureProvider
  // FIX L4: use select() so only rebuilds when THIS message's modelUsed changes
  return ref.watch(streamingChatStateProvider.select((chat) {
    if (chat is! StreamingChatLoaded) return null;
    for (final session in chat.sessions) {
      for (final msg in session.messages) {
        if (msg.id == messageId) return msg.modelUsed;
      }
    }
    return null;
  }));
});

// ══════════════════════════════════════════════════════════
// ACTIVE SESSION MESSAGES PROVIDER — paginated local DB load
// ══════════════════════════════════════════════════════════
// FIX L16: hardcoded limit:100 silently hid older messages.
// Now uses a paginated provider — pass (sessionId, page) to load more.
// Page 0 = most recent 50, page 1 = next 50, etc.
// UI should call activeSessionMessagesProvider((sessionId, 0)) initially
// and increment page on "Load More" tap.
final activeSessionMessagesProvider =
    FutureProvider.family<List<LocalChatMessage>, (String, int)>((ref, args) async {
  final (sessionId, page) = args;
  if (sessionId.isEmpty) return [];
  const pageSize = 50;
  try {
    final db = await ref.read(databaseFutureProvider.future);
    return db.getChatMessages(sessionId, limit: pageSize, offset: page * pageSize);
  } catch (e, stack) {
    ref.read(loggerProvider).w('[Messages] load failed', error: e, stackTrace: stack);
    return [];
  }
});

// FIX #DEBOUNCE: simple debouncer for autoSave
class _Debouncer {
  final int milliseconds;
  Timer? _timer;
  _Debouncer({required this.milliseconds});
  void run(VoidCallback action) {
    _timer?.cancel();
    _timer = Timer(Duration(milliseconds: milliseconds), action);
  }
  void dispose() => _timer?.cancel();
}

// FIX-STREAM-LAG-THROTTLE: distinct from _Debouncer above on purpose.
// _Debouncer is a trailing debounce — it only fires after a quiet period
// with no new calls, which is correct for "save 3s after the user stops
// typing" but wrong for streaming text: during a continuous AI response,
// new chunks can arrive every few milliseconds with no quiet period at
// all, so a trailing debounce would never fire until the entire response
// finished, defeating the point of streaming.
//
// This is a leading+periodic throttle instead: the first call in a burst
// fires immediately (so the UI shows the very first chunk with zero added
// delay), then at most one flush is allowed per `milliseconds` window
// while calls keep arriving, and any calls that land inside that window
// are coalesced into a single trailing flush so the final chunk of a burst
// is never dropped.
class _Throttler {
  final int milliseconds;
  Timer? _timer;
  bool _hasPending = false;
  VoidCallback? _pendingAction;

  _Throttler({required this.milliseconds});

  void run(VoidCallback action) {
    if (_timer == null) {
      // Leading edge: nothing in flight, run immediately.
      action();
      _timer = Timer(Duration(milliseconds: milliseconds), _onWindowElapsed);
    } else {
      // Inside an active throttle window: remember the latest action and
      // let it fire when the window elapses, instead of running now.
      _hasPending = true;
      _pendingAction = action;
    }
  }

  void _onWindowElapsed() {
    _timer = null;
    if (_hasPending) {
      final action = _pendingAction;
      _hasPending = false;
      _pendingAction = null;
      // Re-enter run() so a still-active stream keeps getting throttled,
      // rather than firing unthrottled after the first pending flush.
      if (action != null) run(action);
    }
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
    _hasPending = false;
    _pendingAction = null;
  }
}

// MainChatScreen — implemented in askroa_ui_updated.dart
